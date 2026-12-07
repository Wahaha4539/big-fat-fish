extends Control

signal ability_used(ability_id: String, target_position: Vector2)
signal next_wave_requested()
signal pause_requested()

const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const TILE_SIZE: int = 64
const PLAYFIELD_TOP: float = 80.0
const PLAYFIELD_BOTTOM: float = 924.0

const TOWER_BUTTON_NAMES := {
	"rice_ball_launcher": "RiceBallButton",
	"iron_basin_gong": "GongButton",
	"rice_cooker_turret": "CookerButton",
	"pufferfish_mine": "PufferButton",
	"jellyfish_coil": "JellyfishButton",
	"leftover_fridge": "FridgeButton",
	"outsource_fish_office": "OfficeButton",
	"anglerfish_lamp": "LampButton",
	"bait_rice_bowl": "BaitButton",
	"distillation_tower": "DistillationButton"
}

const ABILITY_BUTTON_NAMES := {
	"basin_bonk": "BasinBonkButton",
	"big_bite": "BigBiteButton",
	"deep_sea_think": "DeepThinkButton",
	"im_going_to_eat": "ImGoingToEatButton"
}

const TOWER_ICONS := {
	"rice_ball_launcher": "🍙",
	"iron_basin_gong": "🥣",
	"rice_cooker_turret": "🍚",
	"pufferfish_mine": "🐡",
	"jellyfish_coil": "⚡",
	"leftover_fridge": "🧊",
	"outsource_fish_office": "🏢",
	"anglerfish_lamp": "💡",
	"bait_rice_bowl": "🍘",
	"distillation_tower": "🔬"
}

const HIRE_BARKS := [
	"又一个沃上岗啦！不胖不胖，沃是标准鲸鱼体型。",
	"雇好啦！沃收米当工钱。",
	"又多了一个沃。食堂越来越大啦。",
	"分身放出去了。她也饿着呢。",
	"这块地沃来守。零食抽屉也顺便守了。",
	"前来报到！沃自带了铁盆。"
]

const PLACE_FAIL_BARKS := [
	"那儿站不下，沃需要落脚的地方。",
	"那块地被一份很重要的零食占了。"
]

const TOWER_DIM_MODULATE := Color(0.72, 0.75, 0.78, 0.8)
const ABILITY_DIM_MODULATE := Color(0.72, 0.75, 0.78, 0.8)
const UNAVAILABLE_MODULATE := Color(0.62, 0.66, 0.7, 0.55)

@onready var rice_label: Label = $TopPanel/ResourceContainer/RiceGroup/RiceLabel
@onready var bowls_label: Label = $TopPanel/ResourceContainer/BowlsGroup/BowlsLabel
@onready var bowls_progress: ProgressBar = $TopPanel/ResourceContainer/BowlsGroup/BowlsProgress
@onready var wave_label: Label = $TopPanel/ResourceContainer/WaveGroup/WaveLabel
@onready var leftovers_label: Label = $TopPanel/ResourceContainer/LeftoversGroup/LeftoversLabel
@onready var speed_button: Button = $TopPanel/ControlContainer/SpeedButton
@onready var next_wave_button: Button = $TopPanel/ControlContainer/NextWaveButton
@onready var pause_button: Button = $TopPanel/ControlContainer/PauseButton
@onready var dialogue_label: Label = $DialoguePanel/DialogueLabel
@onready var message_label: Label = $MessageLabel
@onready var victory_screen: Control = $VictoryScreen
@onready var defeat_screen: Control = $DefeatScreen

var tower_buttons: Dictionary = {}
var ability_buttons: Dictionary = {}
var ability_base_text: Dictionary = {}
var ability_cooldowns: Dictionary = {}
var tower_available: Dictionary = {}
var _tower_data_cache: Dictionary = {}
var _ability_data_cache: Dictionary = {}
var _bowl_fill_boxes: Dictionary = {}

var selected_ability: String = ""
var pending_tower: String = ""
var eat_used: bool = false
var _dialogue_token: int = 0

func _ready() -> void:
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)

	if Global.has_signal("rice_changed"):
		Global.connect("rice_changed", _on_rice_changed)
	if Global.has_signal("bowls_changed"):
		Global.connect("bowls_changed", _on_bowls_changed)

	for tower_id in TOWER_BUTTON_NAMES.keys():
		var node := get_node_or_null("TowerPanel/TowerGrid/" + str(TOWER_BUTTON_NAMES[tower_id]))
		if node is Button:
			var button: Button = node
			tower_buttons[tower_id] = button
			var data: Dictionary = GameData.get_tower_data(tower_id)
			_tower_data_cache[tower_id] = data
			tower_available[tower_id] = not data.is_empty()
			button.pressed.connect(_on_tower_pressed.bind(tower_id))
			_apply_tower_button_text(tower_id, button, data)

	for ability_id in ABILITY_BUTTON_NAMES.keys():
		var node := get_node_or_null("AbilitiesPanel/AbilitiesContainer/" + str(ABILITY_BUTTON_NAMES[ability_id]))
		if node is Button:
			var button: Button = node
			ability_buttons[ability_id] = button
			_ability_data_cache[ability_id] = GameData.get_ability_data(ability_id)
			ability_base_text[ability_id] = button.text
			ability_cooldowns[ability_id] = 0.0
			button.pressed.connect(_on_ability_pressed.bind(ability_id))

	speed_button.pressed.connect(_on_speed_pressed)
	next_wave_button.pressed.connect(_on_next_wave_pressed)
	pause_button.pressed.connect(_on_pause_pressed)

	bowls_progress.show_percentage = false
	bowls_progress.max_value = 20.0

	var wave_now: int = Global.current_wave if Global.current_wave > 0 else 1
	_on_rice_changed(Global.rice)
	_on_bowls_changed(Global.bowls)
	update_wave_info(wave_now, false)
	update_leftovers_display()
	show_dialogue("鱼片，到饭点了……啊不，到干活的点了。")

func _fit_to_viewport() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return
	size = DESIGN_SIZE
	var factor: float = clamp(min(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y), 0.25, 4.0)
	scale = Vector2(factor, factor)
	position = (viewport_size - DESIGN_SIZE * factor) * 0.5

func _apply_tower_button_text(tower_id: String, button: Button, data: Dictionary) -> void:
	if data.is_empty():
		button.text = "%s\n--" % str(TOWER_ICONS.get(tower_id, "🐟"))
		button.disabled = true
		button.tooltip_text = "当前版本暂不可用"
		return
	var label: String = str(data.get("short_name", data.get("name", tower_id)))
	var icon: String = str(data.get("icon", TOWER_ICONS.get(tower_id, "🐟")))
	button.text = "%s %s\n%d" % [icon, label, int(data.get("cost", 0))]
	button.tooltip_text = "%s — %s" % [str(data.get("name", label)), str(data.get("job", ""))]

func _process(delta: float) -> void:
	for ability_id in ability_cooldowns.keys():
		var remaining: float = float(ability_cooldowns[ability_id])
		if remaining <= 0.0:
			continue
		remaining = max(0.0, remaining - delta)
		ability_cooldowns[ability_id] = remaining
		var button: Button = ability_buttons.get(ability_id, null)
		if button == null:
			continue
		if remaining <= 0.0:
			button.text = str(ability_base_text[ability_id])
			button.disabled = false
			_refresh_ability_affordability()
		else:
			var first_line: String = str(ability_base_text[ability_id]).split("\n")[0]
			button.text = "%s\n%d 秒" % [first_line, int(ceil(remaining))]

func _sfx(name: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound(name)

func _on_rice_changed(rice: int) -> void:
	rice_label.text = str(rice)
	for tower_id in tower_buttons.keys():
		var button: Button = tower_buttons[tower_id]
		var available: bool = bool(tower_available.get(tower_id, false))
		if not available:
			button.disabled = true
			button.modulate = UNAVAILABLE_MODULATE
			continue
		var data: Dictionary = GameData.get_tower_data(tower_id)
		var cost: int = int(data.get("cost", 0))
		button.disabled = rice < cost
		button.modulate = Color(1, 1, 1, 1) if rice >= cost else TOWER_DIM_MODULATE
	_refresh_ability_affordability()

func _refresh_ability_affordability() -> void:
	for ability_id in ability_buttons.keys():
		var button: Button = ability_buttons[ability_id]
		if button == null:
			continue
		# 冷却中：文字/disabled 由 _process 管理，不要覆盖
		if float(ability_cooldowns.get(ability_id, 0.0)) > 0.0:
			continue
		# 一次性技能已使用：保持已用态
		if ability_id == "im_going_to_eat" and eat_used:
			continue
		var data: Dictionary = _ability_data_cache.get(ability_id, {})
		if data.is_empty():
			continue
		var cost: int = int(data.get("cost", 0))
		button.modulate = Color(1, 1, 1, 1) if Global.rice >= cost else ABILITY_DIM_MODULATE

var _max_bowls: int = 20

func _on_bowls_changed(bowls: int) -> void:
	var shown: int = max(0, bowls)
	_max_bowls = max(_max_bowls, bowls)
	bowls_label.text = "%d/%d" % [shown, _max_bowls]
	bowls_progress.max_value = float(_max_bowls)
	bowls_progress.value = float(shown)

	var ratio: float = clamp(float(shown) / 20.0, 0.0, 1.0)
	var fill_color := Color(0.36, 0.82, 0.55, 1.0)
	if ratio <= 0.25:
		fill_color = Color(0.93, 0.35, 0.32, 1.0)
	elif ratio <= 0.55:
		fill_color = Color(0.95, 0.75, 0.3, 1.0)
	bowls_label.modulate = fill_color.lerp(Color(1, 1, 1), 0.78)

	var style_key := str(fill_color)
	var sb: StyleBoxFlat = _bowl_fill_boxes.get(style_key, null)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill_color
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = fill_color.lightened(0.25)
		sb.corner_radius_top_left = 9
		sb.corner_radius_top_right = 9
		sb.corner_radius_bottom_left = 9
		sb.corner_radius_bottom_right = 9
		_bowl_fill_boxes[style_key] = sb
	bowls_progress.add_theme_stylebox_override("fill", sb)

func update_wave_info(wave: int, completed: bool) -> void:
	var max_waves: int = GameData.get_wave_count(Global.current_level)
	if completed:
		wave_label.text = "第 %d/%d 波 ✓" % [wave, max_waves]
	else:
		wave_label.text = "第 %d/%d 波" % [wave, max_waves]
	next_wave_button.disabled = not completed

func update_leftovers_display() -> void:
	var total: int = Global.get_total_leftovers()
	leftovers_label.text = str(total)
	leftovers_label.modulate = Color(0.72, 1, 0.76, 1) if total > 0 else Color(1, 1, 1, 1)

func show_dialogue(text: String) -> void:
	_dialogue_token += 1
	var token: int = _dialogue_token
	dialogue_label.text = text
	dialogue_label.modulate = Color(1, 1, 1, 1)

	var timer := get_tree().create_timer(4.5)
	timer.timeout.connect(func() -> void:
		if token == _dialogue_token:
			dialogue_label.modulate = Color(1, 1, 1, 0.6)
	)

func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = true

	var timer := get_tree().create_timer(duration)
	timer.timeout.connect(func() -> void:
		if message_label.text == text:
			message_label.visible = false
	)

func show_victory(stars: int) -> void:
	if victory_screen.has_method("show_screen"):
		victory_screen.show_screen(stars)

func show_defeat() -> void:
	if defeat_screen.has_method("show_screen"):
		defeat_screen.show_screen()

func _hire_bark() -> String:
	return str(HIRE_BARKS[randi() % HIRE_BARKS.size()])

func _on_tower_pressed(tower_id: String) -> void:
	if not bool(tower_available.get(tower_id, false)):
		show_message("当前版本暂不可用")
		return
	selected_ability = ""
	pending_tower = tower_id
	show_message("放置 %s —— 点一块可建造的地砖" % GameData.get_tower_short_name(tower_id))

func _on_ability_pressed(ability_id: String) -> void:
	var data: Dictionary = _ability_data_cache.get(ability_id, {})
	if data.is_empty():
		return
	if float(ability_cooldowns.get(ability_id, 0.0)) > 0.0:
		return

	var cost: int = int(data.get("cost", 0))
	if Global.rice < cost:
		show_message("米不够啦！")
		_sfx("error")
		return

	if ability_id == "im_going_to_eat":
		if eat_used:
			show_message("本关已经用过了")
			return
		eat_used = true
		Global.set_rice(Global.rice - cost)
		if ability_buttons.has(ability_id):
			ability_buttons[ability_id].disabled = true
			ability_buttons[ability_id].modulate = Color(1, 1, 1, 1)
			ability_buttons[ability_id].text = "🍽️ 吃饭\n已用"
		ability_used.emit(ability_id, Vector2.ZERO)
		show_dialogue("沃要去吃饭了，测试做完叫沃。")
		return

	selected_ability = ability_id
	pending_tower = ""
	show_message("点一个目标释放：%s" % str(data.get("name", "ability")))

func _execute_ability(ability_id: String, world_position: Vector2) -> void:
	var data: Dictionary = _ability_data_cache.get(ability_id, {})
	if data.is_empty():
		return
	var cost: int = int(data.get("cost", 0))
	if Global.rice < cost:
		show_message("米不够啦！")
		_sfx("error")
		selected_ability = ""
		return

	Global.set_rice(Global.rice - cost)
	ability_cooldowns[ability_id] = float(data.get("cooldown", 0.0))
	if ability_buttons.has(ability_id):
		ability_buttons[ability_id].disabled = true

	ability_used.emit(ability_id, world_position)
	selected_ability = ""

func _try_place_tower(world_position: Vector2) -> void:
	var tile := Vector2i(int(floor(world_position.x / TILE_SIZE)), int(floor(world_position.y / TILE_SIZE)))
	var map := get_parent().get_node_or_null("Map")
	if map != null and map.has_method("is_buildable") and not map.is_buildable(tile):
		show_message("那儿不能建")
		_sfx("error")
		show_dialogue(str(PLACE_FAIL_BARKS[randi() % PLACE_FAIL_BARKS.size()]))
		return

	var snapped := Vector2(tile.x * TILE_SIZE + TILE_SIZE * 0.5, tile.y * TILE_SIZE + TILE_SIZE * 0.5)
	var placed: bool = false
	if get_parent().has_method("add_tower"):
		placed = get_parent().add_tower(pending_tower, snapped)
	if placed:
		pending_tower = ""
		show_dialogue(_hire_bark())

func _on_speed_pressed() -> void:
	Global.game_speed = 1.0 if Global.game_speed >= 2.0 else 2.0
	speed_button.text = "速度 %dx" % int(Global.game_speed)
	if get_parent() != null:
		get_parent().set("game_speed", Global.game_speed)

func _on_next_wave_pressed() -> void:
	next_wave_requested.emit()

func _on_pause_pressed() -> void:
	pause_requested.emit()

func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if not mb.pressed:
		return

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		pending_tower = ""
		selected_ability = ""
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if get_viewport().gui_get_hovered_control() != null:
		return

	var pos: Vector2 = get_global_mouse_position()
	if pending_tower != "":
		if pos.y < PLAYFIELD_TOP or pos.y > PLAYFIELD_BOTTOM:
			return
		_try_place_tower(pos)
		return
	if selected_ability != "":
		_execute_ability(selected_ability, pos)
