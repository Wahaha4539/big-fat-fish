extends Node2D

@onready var map = $Map
@onready var hud = $HUD
@onready var wave_spawner = $WaveSpawner
@onready var enemy_container = $EnemyContainer
@onready var tower_container = $TowerContainer
@onready var projectiles_container = $ProjectilesContainer
@onready var pause_menu = $PauseMenu

const CHAPTER_BACKGROUNDS: Dictionary = {
	1: preload("res://assets/art/bg_ch1.png"),
	2: preload("res://assets/art/bg_ch2.png"),
	3: preload("res://assets/art/bg_ch3.png"),
	4: preload("res://assets/art/bg_ch4.png"),
	5: preload("res://assets/art/bg_ch5.png"),
	6: preload("res://assets/art/bg_ch6.png")
}

var current_wave_data: Dictionary = {}
var enemies: Array = []
var towers: Array = []
var projectiles: Array = []
var wave_in_progress: bool = false
var leftover_timer: Timer = Timer.new()
var game_speed: float = 1.0
var _tutorial_wave_started: bool = false
var _tutorial_pending_first_wave: bool = false

func _ready() -> void:
	leftover_timer.wait_time = 10.0
	leftover_timer.timeout.connect(_update_leftovers)
	add_child(leftover_timer)
	leftover_timer.start()

	# Enemy leaks must reach the bowl counter. The signal is registered defensively
	# so this scene never hard-crashes if Global does not declare it.
	if not Global.has_signal("enemy_leaked"):
		Global.add_user_signal("enemy_leaked")
	Global.connect("enemy_leaked", _on_enemy_leaked)

	hud.ability_used.connect(_on_ability_used)
	hud.next_wave_requested.connect(_on_next_wave_requested)
	hud.pause_requested.connect(_on_pause_requested)
	hud.tutorial_finished.connect(_on_tutorial_finished)

	var chapter: int = Global.get_level_chapter(Global.current_level)
	var chapter_data: Dictionary = ChapterMapData.get_chapter(chapter)
	var bg_path: String = str(chapter_data.get("background", ""))
	if bg_path != "" and ResourceLoader.exists(bg_path):
		$BackgroundLayer/Background.texture = load(bg_path)
	elif CHAPTER_BACKGROUNDS.has(chapter):
		$BackgroundLayer/Background.texture = CHAPTER_BACKGROUNDS[chapter]

	var level_data: Dictionary = LevelGenerator.generate_level_data(Global.current_level)
	Global.set_rice(int(level_data["starting_rice"]))
	Global.set_bowls(int(level_data["bowls"]))

	map.generate_map(Global.current_level)
	_place_pots(int(level_data["bowls"]))
	if Global.current_level == 1 and not hud.is_tutorial_done():
		_tutorial_pending_first_wave = true
		hud.start_tutorial(true)
	else:
		_start_wave(1)
	_play_music("gameplay")

func _place_pots(bowls: int) -> void:
	var pot_node: Node2D = $PotTarget
	pot_node.position = map.get_pot_position()
	if pot_node.has_method("setup"):
		pot_node.setup(bowls)
	for extra in map.get_extra_pots():
		var extra_pot: Node2D = preload("res://scenes/PotTarget.tscn").instantiate()
		add_child(extra_pot)
		extra_pot.position = extra.get("pos", Vector2.ZERO)
		if extra_pot.has_method("setup_linked"):
			extra_pot.setup_linked(pot_node)

func _on_tutorial_finished() -> void:
	_tutorial_pending_first_wave = false
	if _tutorial_wave_started:
		return
	_tutorial_wave_started = true
	_start_wave(1)

func _play_music(track: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_music(track)

func _sfx(name: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound(name)

func _process(delta: float) -> void:
	if Global.game_paused:
		return
	if wave_in_progress and not wave_spawner.is_spawning and PerformanceOptimizer.get_active_enemies().is_empty():
		_on_wave_completed()
	for i in range(projectiles.size() - 1, -1, -1):
		var p = projectiles[i]
		if p == null or not is_instance_valid(p) or p.should_remove:
			projectiles.remove_at(i)

func _start_wave(wave_num: int) -> void:
	Global.current_wave = wave_num
	wave_in_progress = true
	Global.record_wave_start_rice()
	for tower in towers:
		if is_instance_valid(tower) and tower.has_method("reset_repair_limit"):
			tower.reset_repair_limit()
	current_wave_data = GameData.generate_wave_composition(Global.current_level, wave_num)
	wave_spawner.start_spawn(current_wave_data)
	hud.update_wave_info(wave_num, false)
	hud.show_dialogue("第 %d 波来了！" % wave_num)
	_sfx("wave_start")

func _on_wave_completed() -> void:
	wave_in_progress = false
	if Global.has_signal("wave_completed"):
		Global.emit_signal("wave_completed", Global.current_wave)

	var income: int = GameBalance.get_wave_income(Global.current_wave)
	if Global.talents.get("rice_income", false):
		income = int(income * 1.2)
	Global.set_rice(Global.rice + income)

	# 剩饭储蓄（经济任务书第 4 节）：先结算旧批次 TTL，再存本波的份。
	# 只有场上有冰箱才存：存量 = 本波净新增的 25%，受容量上限约束。
	Global.update_leftovers()
	var fridge_count_now: int = 0
	for tower in towers:
		if is_instance_valid(tower) and tower.tower_type == "leftover_fridge":
			fridge_count_now += 1
	Global.update_fridge_count(fridge_count_now)
	var leftovers_before: int = Global.get_total_leftovers()
	Global.store_leftovers_from_wave()
	var stored: int = Global.get_total_leftovers() - leftovers_before
	if stored > 0:
		hud.show_message("剩饭存入冰箱：+%d 米" % stored)
	hud.update_leftovers_display()

	hud.update_wave_info(Global.current_wave, true)
	hud.show_dialogue("这波守住了！+%d 米" % income)

	if Global.current_wave >= GameData.get_wave_count(Global.current_level):
		_victory()

func _on_enemy_leaked(enemy_data: Dictionary) -> void:
	Global.set_bowls(maxi(0, Global.bowls - int(enemy_data.get("leak", 1))))
	if Global.bowls <= 5 and Global.bowls > 0:
		hud.show_dialogue("只剩 %d 个碗了！小心！" % Global.bowls)
	if Global.bowls <= 0:
		_defeat()

func _finish_match(screen: Control) -> void:
	wave_in_progress = false
	Global.game_paused = true
	# Stop combat timers, HUD input and shortcuts while the result buttons stay live.
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_DISABLED

func _exit_tree() -> void:
	Global.game_paused = false

func _victory() -> void:
	_finish_match(hud.victory_screen)
	var stars: int = 1
	if Global.bowls >= 10:
		stars = 2
	if Global.bowls >= 18:
		stars = 3

	# 剩饭跨关结算（经济任务书第 4 节）：Boss 关清空，其余关结转（上限 40）。
	if Global.current_level % 8 == 0:
		Global.clear_leftovers_after_boss()
	else:
		Global.carry_over_leftovers()

	Global.unlocked_levels[Global.current_level + 1] = true
	Global.stars[Global.current_level] = max(Global.stars.get(Global.current_level, 0), stars)
	Global.meal_tickets += stars
	Global.save_game()

	hud.show_victory(stars)
	hud.show_dialogue("能去你家吃饭吗？就一碗。")

func _defeat() -> void:
	_finish_match(hud.defeat_screen)
	hud.show_defeat()
	hud.show_dialogue("好像吃多了……")

func _update_leftovers() -> void:
	# TTL 按波结算（在 _on_wave_completed 里），这里只刷新显示。
	hud.update_leftovers_display()

func _on_ability_used(ability_id: String, target_position: Vector2) -> void:
	match ability_id:
		"basin_bonk":
			var basin: Node2D = PerformanceOptimizer.acquire_basin(projectiles_container)
			basin.setup_basin(Vector2.ZERO, target_position, 2.0)
			projectiles.append(basin)
			hud.show_dialogue("哐！")
		"big_bite":
			var radius: float = 2.5 * 64.0
			for enemy in PerformanceOptimizer.get_active_enemies():
				if enemy != null and is_instance_valid(enemy):
					if enemy.global_position.distance_to(target_position) < radius and enemy.current_hp <= 30:
						enemy.take_damage(9999)
			hud.show_dialogue("啊呜！")
		"deep_sea_think":
			for enemy in PerformanceOptimizer.get_active_enemies():
				if enemy != null and is_instance_valid(enemy):
					enemy.apply_slow(0.5, 6.0)
			hud.show_dialogue("唔……")
		"im_going_to_eat":
			for tower in towers:
				if tower != null and is_instance_valid(tower):
					tower.apply_buff("im_going_to_eat", 1.15)
			hud.show_dialogue("沃要去吃饭了，测试做完叫沃。")
	_sfx("ability_use")

func _on_next_wave_requested() -> void:
	if _tutorial_pending_first_wave:
		_tutorial_pending_first_wave = false
		_tutorial_wave_started = true
		_start_wave(1)
		hud.notify_wave_started()
		return
	if not Global.game_paused and Global.bowls > 0 and not wave_in_progress and Global.current_wave < GameData.get_wave_count(Global.current_level):
		var bonus: int = GameBalance.get_early_call_bonus(Global.current_wave)
		Global.set_rice(Global.rice + bonus)
		_start_wave(Global.current_wave + 1)
		hud.show_dialogue("提前开波！+%d 米" % bonus)

func _on_pause_requested() -> void:
	Global.game_paused = true
	pause_menu.show()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_pause_requested()
	elif event.is_action_pressed("next_wave"):
		_on_next_wave_requested()

var tower_slots: Dictionary = {}

func add_tower(tower_type: String, slot_id: String) -> bool:
	var tower_data: Dictionary = GameData.get_tower_data(tower_type)
	if tower_data.is_empty():
		return false
	var slot: Dictionary = map.get_slot_by_id(slot_id)
	if slot.is_empty() or map.get_slot_owner(slot_id) != null:
		return false
	var cost: int = int(tower_data.get("cost", 0))
	if Global.rice < cost:
		_sfx("error")
		hud.show_dialogue("米不够啦！")
		return false

	Global.set_rice(Global.rice - cost)
	var tower = preload("res://scenes/towers/BaseTower.tscn").instantiate()
	tower_container.add_child(tower)
	tower.setup(tower_type, slot.get("pos", Vector2.ZERO))
	if not map.occupy_slot(slot_id, tower):
		tower.queue_free()
		Global.set_rice(Global.rice + cost)
		return false
	tower_slots[tower.get_instance_id()] = slot_id
	towers.append(tower)
	_sfx("tower_place")
	hud.show_dialogue("%s 就位！" % str(tower_data.get("name", "Tower")))
	return true

func sell_tower(tower: Node2D) -> void:
	var refund: int = int(tower.get_cost() * 0.7)
	Global.set_rice(Global.rice + refund)
	var sold_slot: String = str(tower_slots.get(tower.get_instance_id(), ""))
	if sold_slot != "":
		map.release_slot(sold_slot)
		tower_slots.erase(tower.get_instance_id())
	towers.erase(tower)
	tower.queue_free()
	_sfx("tower_sell")
	hud.show_dialogue("塔卖掉了，+%d 米" % refund)
