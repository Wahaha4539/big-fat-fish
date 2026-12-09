extends Node

# Headless mechanic checks for the enemy-attack completion round.
# Spawns real towers/enemies and lets the live _process loops run.

var failures: Array = []

func _check(name: String, ok: bool, detail: String = "") -> void:
	print("CHECK %s: %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		failures.append(name)

func _spawn_tower(type: String, pos: Vector2) -> Node2D:
	var tower: Node2D = load("res://scenes/towers/BaseTower.tscn").instantiate()
	add_child(tower)
	tower.setup(type, pos)
	return tower

func _spawn_enemy(type: String, pos: Vector2) -> Node2D:
	var enemy: Node2D = PerformanceOptimizer.acquire_enemy(self)
	enemy.setup(type)
	enemy.path_points = [pos, pos + Vector2(6000, 0)]
	enemy.path_index = 1
	enemy.position = pos
	return enemy

func _ready() -> void:
	Global.current_level = 16
	Global.current_wave = 1
	Global.set_rice(500)

	# --- Snail aura: fridge tower within 128px must slow to 1/0.7 interval ---
	var fridge: Node2D = _spawn_tower("leftover_fridge", Vector2(200, 700))
	_spawn_enemy("rate_limit_snail", Vector2(120, 640))
	await get_tree().create_timer(1.6).timeout
	_check("snail_aura_applies", abs(float(fridge.get("_buff_fire_mult")) - 1.0 / 0.7) < 0.05,
		"fire_mult=%s" % str(fridge.get("_buff_fire_mult")))

	# --- Eel bites: pitcher in 200px takes damage, rice is eaten, damage grows ---
	var pitcher: Node2D = _spawn_tower("rice_ball_launcher", Vector2(200, 300))
	var eel: Node2D = _spawn_enemy("boss_2", Vector2(80, 200))
	var rice_before: int = Global.rice
	await get_tree().create_timer(11.0).timeout
	_check("eel_bites_tower", float(pitcher.get("current_hp")) < float(pitcher.get("max_hp")),
		"pitcher_hp=%s/%s" % [str(pitcher.get("current_hp")), str(pitcher.get("max_hp"))])
	_check("eel_eats_rice", Global.rice < rice_before and int(eel.get("_rice_eaten")) >= 3,
		"rice %d->%d eaten=%s dmg=%s" % [rice_before, Global.rice, str(eel.get("_rice_eaten")), str(eel.get("attack_damage"))])

	# --- Glutton drains 3 rice/s ---
	var rice_mid: int = Global.rice
	_spawn_enemy("boss_6", Vector2(1500, 200))
	await get_tree().create_timer(3.4).timeout
	_check("glutton_drains_rice", Global.rice <= rice_mid - 9,
		"rice %d->%d" % [rice_mid, Global.rice])

	# --- Mold King spoil: clears leftovers, spawns 2 mold blobs ---
	Global.leftover_storage = [{"amount": 30, "ttl": 3, "wave_created": 1}]
	var mold: Node2D = _spawn_enemy("boss_3", Vector2(2500, 200))
	mold.set("_spoil_timer", 19.7)
	var enemies_before: int = PerformanceOptimizer.get_active_enemies().size()
	await get_tree().create_timer(1.2).timeout
	_check("mold_king_spoils", Global.leftover_storage.is_empty()
		and PerformanceOptimizer.get_active_enemies().size() >= enemies_before + 2,
		"leftovers=%s enemies %d->%d" % [str(Global.leftover_storage.size()), enemies_before, PerformanceOptimizer.get_active_enemies().size()])

	# --- Contractor hires away office helpers ---
	var office: Node2D = _spawn_tower("outsource_fish_office", Vector2(3200, 320))
	var contractor: Node2D = _spawn_enemy("boss_4", Vector2(3300, 200))
	contractor.set("_hire_timer", 14.7)
	await get_tree().create_timer(1.2).timeout
	_check("contractor_hires", float(office.get("helpers_away_timer")) > 0.0,
		"helpers_away=%s" % str(office.get("helpers_away_timer")))

	# --- Kraken phase 1 random-tower whip + phase 2 transition ---
	var kraken: Node2D = _spawn_enemy("boss_5", Vector2(4500, 200))
	var hp_sum_before: float = 0.0
	for t in PerformanceOptimizer.get_active_towers():
		hp_sum_before += float(t.get("current_hp"))
	await get_tree().create_timer(5.5).timeout
	var hp_sum_after: float = 0.0
	for t in PerformanceOptimizer.get_active_towers():
		hp_sum_after += float(t.get("current_hp"))
	_check("kraken_whips_random_tower", hp_sum_after < hp_sum_before,
		"tower_hp_sum %.0f->%.0f" % [hp_sum_before, hp_sum_after])
	kraken.take_damage(float(kraken.get("max_hp")) * 0.6)
	_check("kraken_phase2", bool(kraken.get("_phase_two")) and float(kraken.get("attack_damage")) == 20.0,
		"dmg=%s interval=%s" % [str(kraken.get("attack_damage")), str(kraken.get("attack_interval"))])

	# --- Mirror phase 2: melee stops, shards fly periodically ---
	var mirror: Node2D = _spawn_enemy("boss_1", Vector2(5500, 200))
	mirror.take_damage(float(mirror.get("max_hp")) * 0.6)
	_check("mirror_phase2_stops_melee", bool(mirror.get("_phase_two")) and float(mirror.get("attack_damage")) == 0.0,
		"dmg=%s" % str(mirror.get("attack_damage")))
	mirror.set("_shard_timer", 0.2)
	var hp_sum2_before: float = 0.0
	for t in PerformanceOptimizer.get_active_towers():
		hp_sum2_before += float(t.get("current_hp"))
	await get_tree().create_timer(9.0).timeout
	var hp_sum2_after: float = 0.0
	for t in PerformanceOptimizer.get_active_towers():
		hp_sum2_after += float(t.get("current_hp"))
	_check("mirror_shards_hit", hp_sum2_after < hp_sum2_before,
		"tower_hp_sum %.0f->%.0f" % [hp_sum2_before, hp_sum2_after])

	print("BOSS_CHECK failures=%d %s" % [failures.size(), str(failures)])
	get_tree().quit()
