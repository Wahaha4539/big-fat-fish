extends Node2D

@export var tower_type: String = "rice_ball_launcher"
@export var level: int = 1
@export var branch: String = ""
@export var chibi_texture: Texture2D

const TILE_SIZE: float = 64.0
const CHIBI_TARGET_WIDTH: float = 56.0
const CHIBI_TARGET_HEIGHT: float = 88.0

var tower_data: Dictionary = {}
var current_target: Node2D = null
var buffs: Dictionary = {}
var attack_cooldown: float = 0.0
var range_px: float = 224.0

var _bob_time: float = 0.0
var _bob_phase: float = 0.0
var _hop: float = 0.0
var _body_height: float = 56.0
var _body_base_y: float = 4.0
var _body_scale: float = 1.0
var _tint: Color = Color(1, 1, 1)
var _job_frames: Array[Texture2D] = []
var _anim_idx: int = 0
var _anim_t: float = 0.0
var _idle_t: float = 0.0
var _attack_frames: Array[Texture2D] = []
var _attack_body_height: float = 0.0
var _throw_angles: Array = []
var _attack_active: bool = false
var _attack_strike_done: bool = false
var _attack_target: Node2D = null
var _attack_frame_t: float = 0.0
var _view: String = "front"
var _face_left: bool = false
var _buff_fire_mult: float = 1.0
var _passive_tick_cooldown: float = 0.0
var _lure_cooldown: float = 0.0
var max_hp: float = 100.0
var current_hp: float = 100.0
var disabled_remaining: float = 0.0
var is_disabled: bool = false
var confusion_timer: float = 0.0
var helpers_away_timer: float = 0.0
var original_cost: int = 0
var projectile_spawn_local: Vector2 = Vector2(0, -48)
var repaired_this_wave: bool = false  # 每波修理限制
@onready var badge_texture: TextureRect = $BadgeTexture

static var _frame_cache: Dictionary = {}

@onready var body: Sprite2D = $Body
@onready var badge: Label = $Badge
@onready var range_circle: Node2D = $RangeCircle
@onready var target_detector: Area2D = $TargetDetector
@onready var target_shape: CollisionShape2D = $TargetDetector/CollisionShape2D

func _ready() -> void:
	add_to_group("towers")
	PerformanceOptimizer.register_tower(self)
	if tower_data.is_empty():
		tower_data = GameData.get_tower_data(tower_type).duplicate(true)
	_original_setup_hp()
	_apply_stats()
	_refresh_visuals()

func _exit_tree() -> void:
	# 如果是冰箱，减少全局冰箱计数
	if tower_type == "leftover_fridge":
		Global.update_fridge_count(Global.fridge_count - 1)
	
	PerformanceOptimizer.unregister_tower(self)

# 获取修理信息
func get_repair_info() -> Dictionary:
	var repair_cost = GameBalance.get_repair_cost(original_cost)
	var leftover_available = Global.get_leftover_available()
	var leftover_used = min(repair_cost, leftover_available)
	var rice_needed = repair_cost - leftover_used
	
	return {
		"can_repair": is_disabled and not repaired_this_wave,
		"cost": repair_cost,
		"leftover_used": leftover_used,
		"rice_needed": rice_needed,
		"wait_time": 8.0 if is_disabled else 0.0,
		"has_leftover": leftover_available > 0
	}

# 当塔被禁用时调用
func disable() -> void:
	if current_hp <= 0:
		return
	is_disabled = true
	disabled_remaining = 8.0
	_refresh_body()
	if Global.has_signal("tower_disabled"):
		Global.emit_signal("tower_disabled", tower_type)

func setup(type: String, pos: Vector2) -> void:
	tower_type = type
	position = pos
	
	# 如果是冰箱，更新全局冰箱计数
	if tower_type == "leftover_fridge":
		Global.update_fridge_count(Global.fridge_count + 1)
	
	tower_data = GameData.get_tower_data(tower_type).duplicate(true)
	_original_setup_hp()
	_bob_phase = _phase_for(tower_type, pos)
	_apply_stats()
	if is_inside_tree():
		_refresh_visuals()

func _phase_for(type: String, pos: Vector2) -> float:
	var seed_value: int = abs(type.hash()) + int(pos.x) * 7 + int(pos.y) * 13
	return float(seed_value % 628) / 100.0

func _original_setup_hp() -> void:
	original_cost = int(tower_data.get("cost", 0))
	if original_cost <= 50:
		max_hp = 60.0
	elif original_cost <= 100:
		max_hp = 100.0
	else:
		max_hp = 150.0
	current_hp = max_hp
	disabled_remaining = 0.0
	is_disabled = false

func take_damage(amount: float) -> void:
	if is_disabled:
		return
	current_hp = max(0.0, current_hp - max(amount, 0.0))
	_tint = Color(1.0, 0.65, 0.65)
	if current_hp <= 0.0:
		_disable_tower()
	else:
		_refresh_body()

func _disable_tower() -> void:
	is_disabled = true
	disabled_remaining = 8.0
	current_target = null
	_reset_attack_animation()
	if body != null:
		body.modulate = Color(0.42, 0.42, 0.42, 1.0)

func repair_immediately() -> bool:
	if not is_disabled or repaired_this_wave:
		return false
	
	var repair_cost = GameBalance.get_repair_cost(original_cost)
	
	# 优先使用剩饭支付
	var leftover_available = Global.get_leftover_available()
	var leftover_used = min(repair_cost, leftover_available)
	var rice_needed = repair_cost - leftover_used
	
	if rice_needed > 0 and Global.rice < rice_needed:
		return false
	
	# 支付
	if leftover_used > 0:
		Global.spend_leftover(leftover_used)
	if rice_needed > 0:
		Global.set_rice(Global.rice - rice_needed)
	
	# 修理完成
	current_hp = max_hp
	disabled_remaining = 0.0
	is_disabled = false
	repaired_this_wave = true
	_refresh_body()
	
	# 发送修理统计信号
	if Global.has_signal("tower_repaired"):
		Global.emit_signal("tower_repaired", original_cost, leftover_used, rice_needed)
	
	return true


func _apply_stats() -> void:
	if tower_data.is_empty():
		return

	range_px = float(tower_data.get("range", 2.0)) * TILE_SIZE
	if range_circle != null:
		range_circle.set("radius", range_px)
		range_circle.position = Vector2.ZERO
	if target_shape != null:
		var circle: Shape2D = target_shape.shape
		if circle is CircleShape2D:
			(circle as CircleShape2D).radius = range_px

	var interval: float = float(tower_data.get("fire_interval", 0.0))
	_buff_fire_mult = 1.0
	for buff in buffs.values():
		_buff_fire_mult *= float(buff.get("fire_rate_mult", 1.0))
	_buff_fire_mult = clamp(_buff_fire_mult, 0.15, 3.0)
	if interval <= 0.0:
		attack_cooldown = 0.0
		return
	attack_cooldown = min(attack_cooldown, _fire_interval_scaled())

func _fire_interval_scaled() -> float:
	var interval: float = float(tower_data.get("fire_interval", 0.0))
	if interval <= 0.0:
		return 0.0
	var fire_mult: float = _buff_fire_mult
	if Global.rice < 20:
		fire_mult *= 0.9
	return max(0.08, interval * clamp(fire_mult, 0.15, 3.0))

func _process(delta: float) -> void:
	if Global.game_paused:
		return

	if is_disabled:
		disabled_remaining = max(0.0, disabled_remaining - delta)
		if disabled_remaining <= 0.0:
			is_disabled = false
			current_hp = max_hp * 0.5
			_refresh_body()
		else:
			return

	if confusion_timer > 0.0:
		confusion_timer = max(0.0, confusion_timer - delta)
	if helpers_away_timer > 0.0:
		helpers_away_timer = max(0.0, helpers_away_timer - delta)
	_tick_buff_ttls(delta)
	_bob_time += delta
	_update_body_motion(delta)
	_validate_current_target()
	_update_attack_anim(delta)
	_process_passive_effects(delta)

	var interval: float = _fire_interval_scaled()
	if interval <= 0.0:
		return

	attack_cooldown = max(0.0, attack_cooldown - delta)

	if current_target == null:
		current_target = _find_target()

	if current_target != null:
		_update_facing(current_target.global_position - global_position)
	if current_target != null and attack_cooldown <= 0.0:
		_fire_at_target(current_target)

func _process_passive_effects(delta: float) -> void:
	if tower_type == "leftover_fridge" or tower_type == "anglerfish_lamp":
		_passive_tick_cooldown = max(0.0, _passive_tick_cooldown - delta)
		if _passive_tick_cooldown > 0.0:
			return
		_passive_tick_cooldown = 0.5
		for enemy in PerformanceOptimizer.get_active_enemies():
			if enemy == null or not is_instance_valid(enemy):
				continue
			var distance: float = global_position.distance_to(enemy.global_position)
			if tower_type == "leftover_fridge":
				var slow_radius: float = float(tower_data.get("slow_radius", 0.0)) * TILE_SIZE
				if distance <= slow_radius and enemy.has_method("apply_slow"):
					enemy.apply_slow(float(tower_data.get("slow_amount", 0.0)), 0.7)
			elif distance <= float(tower_data.get("reveal_range", 0.0)) * TILE_SIZE:
				if enemy.has_method("set"):
					enemy.set("revealed", true)
					enemy.set("reveal_damage_bonus", max(float(enemy.get("reveal_damage_bonus")), float(tower_data.get("aura_damage_bonus", 0.0))))
	elif tower_type == "bait_rice_bowl":
		_lure_cooldown = max(0.0, _lure_cooldown - delta)
		if _lure_cooldown > 0.0:
			return
		var lure_radius: float = float(tower_data.get("lure_radius", 0.0)) * TILE_SIZE
		var nearby: Array[Node2D] = []
		for enemy in PerformanceOptimizer.get_active_enemies():
			if enemy != null and is_instance_valid(enemy) and global_position.distance_to(enemy.global_position) <= lure_radius:
				nearby.append(enemy)
		if nearby.is_empty():
			return
		for enemy in nearby:
			if enemy.has_method("apply_slow"):
				enemy.apply_slow(1.0, float(tower_data.get("lure_duration", 0.0)))
		_lure_cooldown = 8.0
		_hop = 1.0
		_start_attack_anim()
		_play_tower_fire_sound()

func _play_tower_fire_sound() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound("tower_fire")

func _is_target_valid(target_node: Node2D) -> bool:
	if target_node == null or not is_instance_valid(target_node):
		return false
	if not target_node.visible or target_node.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	if not PerformanceOptimizer.get_active_enemies().has(target_node):
		return false
	var target_hp: Variant = target_node.get("current_hp")
	if target_hp != null and float(target_hp) <= 0.0:
		return false
	return global_position.distance_to(target_node.global_position) <= range_px

func _reset_attack_animation() -> void:
	_attack_active = false
	_attack_target = null
	body.rotation = 0.0
	_anim_idx = 0
	_anim_t = 0.0
	if not _job_frames.is_empty():
		_set_body_frame(_job_frames[0])

func _clear_target_and_reset_attack() -> void:
	current_target = null
	_reset_attack_animation()

func _validate_current_target() -> void:
	if current_target != null and not _is_target_valid(current_target):
		_clear_target_and_reset_attack()

func _update_facing(d: Vector2) -> void:
	_face_left = d.x < 0.0
	if body != null:
		body.flip_h = _face_left

func _update_body_motion(delta: float) -> void:
	if body == null:
		return

	var bob: float = sin(_bob_time * 2.4 + _bob_phase) * 2.0
	var hop_offset: float = 0.0
	var squash: float = 1.0

	if _hop > 0.0:
		_hop = max(0.0, _hop - delta * 3.6)
		var t: float = 1.0 - _hop
		hop_offset = -sin(t * PI) * 7.0
		squash = 1.0 + sin(t * PI) * 0.14
		if _hop <= 0.0:
			squash = 0.92
	elif squash < 1.0:
		squash = min(1.0, squash + delta * 3.0)

	body.position = Vector2(0.0, _body_base_y + bob + hop_offset)
	body.scale = Vector2(_body_scale / max(squash, 0.4), _body_scale * max(squash, 0.4))
	if badge != null:
		badge.position.y = 11.0 + bob * 0.25

func _find_target() -> Node2D:
	if confusion_timer > 0.0:
		var candidates: Array = []
		for enemy in PerformanceOptimizer.get_active_enemies():
			if enemy == null or not is_instance_valid(enemy):
				continue
			if global_position.distance_to(enemy.global_position) <= range_px:
				candidates.append(enemy)
		if candidates.is_empty():
			return null
		return candidates[randi() % candidates.size()]
	var closest: Node2D = null
	var closest_dist: float = INF
	for enemy in PerformanceOptimizer.get_active_enemies():
		if enemy == null or not is_instance_valid(enemy):
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist <= range_px and dist < closest_dist:
			closest = enemy
			closest_dist = dist
	return closest

func _set_body_frame(frame: Texture2D) -> void:
	body.texture = frame
	var source_height := float(frame.get_height())
	var body_height := _attack_body_height if _attack_body_height > 0.0 and frame is AtlasTexture else source_height
	_body_scale = CHIBI_TARGET_HEIGHT / body_height
	_body_base_y = 32.0 - source_height * _body_scale * 0.5
	body.position.y = _body_base_y
	body.scale = Vector2.ONE * _body_scale

func _attack_frame_count() -> int:
	return _throw_angles.size() if not _throw_angles.is_empty() else _attack_frames.size()

func _show_attack_pose(index: int) -> void:
	if not _throw_angles.is_empty():
		body.rotation_degrees = float(_throw_angles[index]) * (-1.0 if _face_left else 1.0)
	else:
		_set_body_frame(_attack_frames[index])

func _start_attack_anim() -> void:
	if _attack_frame_count() == 0 or _attack_active:
		return
	_attack_active = true
	_attack_strike_done = false
	body.rotation = 0.0
	body.position = Vector2(0.0, _body_base_y)
	body.scale = Vector2.ONE * _body_scale
	_attack_frame_t = 0.0
	_anim_idx = 0
	_show_attack_pose(0)

func _update_attack_anim(delta: float) -> void:
	if _attack_active:
		_attack_frame_t += delta
		while _attack_active and _attack_frame_t >= 1.0 / 7.0:
			_attack_frame_t -= 1.0 / 7.0
			_anim_idx += 1
			if _anim_idx < _attack_frame_count():
				_show_attack_pose(_anim_idx)
			if _anim_idx == 3 and not _attack_strike_done:
				_attack_strike_done = true
				_resolve_tower_attack()
			if _anim_idx >= _attack_frame_count():
				body.rotation = 0.0
				_attack_active = false
				_anim_idx = 0
				if not _job_frames.is_empty():
					_set_body_frame(_job_frames[0])
		return
	_update_idle(delta)

func _update_idle(delta: float) -> void:
	# One continuous breath and weight shift on the current character art.
	# The transform belongs only to idle; an attack starts in its own neutral pose.
	_idle_t = fmod(_idle_t + delta, 2.0)
	var phase := _idle_t * PI + _bob_phase
	var breath := sin(phase)
	var stretch := 1.0 + 0.045 * breath
	body.scale = Vector2(_body_scale / stretch, _body_scale * stretch)
	body.rotation = deg_to_rad(3.5) * sin(phase + PI / 3.0)
	body.position = Vector2(1.5 * sin(phase), _body_base_y - CHIBI_TARGET_HEIGHT * (stretch - 1.0) * 0.5 - 1.5 * breath)

func _fire_at_target(target_node: Node2D) -> void:
	if _attack_active or not _is_target_valid(target_node):
		return
	attack_cooldown = _fire_interval_scaled()
	_hop = 1.0
	_attack_target = target_node
	_start_attack_anim()
	if _attack_frame_count() == 0:
		_resolve_tower_attack()

func _resolve_tower_attack() -> void:
	var target_node: Node2D = _attack_target
	if not _is_target_valid(target_node):
		_attack_target = null
		return
	var damage_mult: float = _damage_multiplier()
	var damage: float = float(tower_data.get("damage", 0.0)) * damage_mult
	var projectile_parent: Node = _projectile_parent()

	match tower_type:
		"iron_basin_gong":
			var aoe_radius: float = float(tower_data.get("aoe_radius", 0.0)) * TILE_SIZE
			for enemy in PerformanceOptimizer.get_active_enemies():
				if enemy != null and is_instance_valid(enemy) and target_node.global_position.distance_to(enemy.global_position) <= aoe_radius:
					if enemy.has_method("apply_slow"):
						enemy.apply_slow(1.0, float(tower_data.get("stun_duration", 0.0)))
			var basin: Node2D = PerformanceOptimizer.acquire_basin(projectile_parent)
			basin.setup_basin(global_position, target_node.global_position, float(tower_data.get("stun_duration", 0.0)))
			_play_tower_fire_sound()
		"rice_cooker_turret":
			var duration: float = float(tower_data.get("damage_duration", 0.0))
			if duration > 0.0 and target_node.has_method("apply_burn"):
				target_node.apply_burn(damage / duration, duration)
			_spawn_rice_ball(target_node, 0.0)
			_play_unified_fx("fx_steam.png", global_position + Vector2(0, -48), 64.0)
			_play_tower_fire_sound()
		"pufferfish_mine":
			var mine: Node2D = _spawn_rice_ball(target_node, damage)
			if mine.has_method("set_burst"):
				mine.set_burst(float(tower_data.get("burst_radius", 0.0)) * TILE_SIZE)
			_play_tower_fire_sound()
		"jellyfish_coil":
			_fire_chain(target_node, damage, projectile_parent)
			_play_unified_fx("fx_arc.png", target_node.global_position, 64.0)
			_play_tower_fire_sound()
		"outsource_fish_office":
			_spawn_rice_ball(target_node, damage)
			var selected: Array[Node2D] = []
			var helper_count: int = int(tower_data.get("helper_count", 0)) if helpers_away_timer <= 0.0 else 0
			for i in range(helper_count):
				var helper_target: Node2D = _nearest_other_target(selected, target_node)
				if helper_target == null:
					helper_target = target_node
				_spawn_rice_ball(helper_target, damage * 0.5)
				if helper_target != target_node:
					selected.append(helper_target)
			_play_tower_fire_sound()
		"anglerfish_lamp":
			_play_unified_fx("projectile_light_beam.png", global_position + Vector2(0, -48), 88.0)
			_play_tower_fire_sound()
		"leftover_fridge":
			_play_unified_fx("fx_frost.png", target_node.global_position, 72.0)
			_play_tower_fire_sound()
		"distillation_tower":
			_spawn_rice_ball(target_node, damage)
			var copied_damage: float = _strongest_adjacent_tower_damage()
			if copied_damage > 0.0:
				_spawn_rice_ball(target_node, copied_damage * float(tower_data.get("copy_ratio", 0.0)) * damage_mult)
			_play_tower_fire_sound()
		_:
			if damage > 0.0:
				_spawn_rice_ball(target_node, damage)
			_play_tower_fire_sound()

func _damage_multiplier() -> float:
	var damage_mult: float = 1.0
	for buff in buffs.values():
		damage_mult *= float(buff.get("damage_mult", 1.0))
	return damage_mult

func _play_unified_fx(texture_name: String, at: Vector2, long_edge_px: float, duration: float = 0.35) -> void:
	var fx := Sprite2D.new()
	var path := "res://assets/art/unified/shared/fx/" + texture_name
	if not ResourceLoader.exists(path):
		return
	fx.texture = load(path)
	fx.global_position = at
	VisualEffects.fit_sprite(fx, long_edge_px)
	_projectile_parent().add_child(fx)
	var tween := fx.create_tween()
	tween.tween_property(fx, "modulate:a", 0.0, duration)
	tween.tween_callback(fx.queue_free)
func _projectile_parent() -> Node:
	var projectile_parent: Node = get_tree().current_scene.get_node_or_null("ProjectilesContainer")
	if projectile_parent == null:
		projectile_parent = get_parent()
	return projectile_parent

func _spawn_rice_ball(target_node: Node2D, amount: float) -> Node2D:
	var projectile: Node2D = PerformanceOptimizer.acquire_rice_ball(_projectile_parent())
	var spawn_offset := projectile_spawn_local
	if _face_left:
		spawn_offset.x = -spawn_offset.x
	projectile.setup(global_position + spawn_offset, target_node, amount)
	return projectile

func _load_spawn_point(asset: Dictionary) -> void:
	projectile_spawn_local = Vector2(0, -48)
	var attack_path := "res://assets/art/unified/" + str(asset.get("attack", ""))
	var json_path := attack_path.replace("anim.tres", "anim.json")
	if not FileAccess.file_exists(json_path):
		return
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary and parsed.get("spawn_px") is Array and parsed.spawn_px.size() >= 2:
		var cell: Array = parsed.get("cell", [460, 560])
		var spawn: Array = parsed.spawn_px
		var anchor: Array = parsed.get("anchor_px", [cell[0] / 2, cell[1]])
		projectile_spawn_local = Vector2(float(spawn[0]) - float(anchor[0]), float(spawn[1]) - float(anchor[1])) * (CHIBI_TARGET_HEIGHT / (_attack_body_height if _attack_body_height > 0 else float(cell[1]))) + Vector2(0, 32)

func _fire_chain(first_target: Node2D, amount: float, projectile_parent: Node) -> void:
	var hit_targets: Array[Node2D] = []
	var arc_start := global_position + Vector2(0, -32)
	var previous: Node2D = first_target
	var chain_count: int = int(tower_data.get("chain_count", 0))
	for i in range(chain_count):
		if previous == null or not is_instance_valid(previous):
			break
		hit_targets.append(previous)
		previous.take_damage(amount)
		var arc := Line2D.new()
		projectile_parent.add_child(arc)
		var start := arc.to_local(arc_start)
		var end := arc.to_local(previous.global_position)
		var bend := start.direction_to(end).orthogonal() * 5.0
		arc.points = PackedVector2Array([start, start.lerp(end, 0.4) + bend, start.lerp(end, 0.65) - bend, end])
		arc.width = 3.0
		arc.default_color = Color("9cecff")
		arc.antialiased = true
		var flash := arc.create_tween()
		flash.tween_property(arc, "modulate:a", 0.0, 0.16)
		flash.tween_callback(arc.queue_free)
		arc_start = previous.global_position
		amount *= float(tower_data.get("chain_falloff", 1.0))

		var closest: Node2D = null
		var closest_distance: float = INF
		for enemy in PerformanceOptimizer.get_active_enemies():
			if enemy == null or not is_instance_valid(enemy) or hit_targets.has(enemy):
				continue
			var distance: float = previous.global_position.distance_to(enemy.global_position)
			if distance <= 160.0 and distance < closest_distance:
				closest = enemy
				closest_distance = distance
		previous = closest

func _nearest_other_target(excluded: Array[Node2D], original: Node2D) -> Node2D:
	var closest: Node2D = null
	var closest_distance: float = INF
	for enemy in PerformanceOptimizer.get_active_enemies():
		if enemy == null or not is_instance_valid(enemy) or enemy == original or excluded.has(enemy):
			continue
		if global_position.distance_to(enemy.global_position) > range_px:
			continue
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance < closest_distance:
			closest = enemy
			closest_distance = distance
	return closest

func _strongest_adjacent_tower_damage() -> float:
	var strongest: float = 0.0
	for other in PerformanceOptimizer.get_active_towers():
		if other == null or not is_instance_valid(other) or other == self:
			continue
		if global_position.distance_to(other.global_position) > 280.0:
			continue
		var other_data: Variant = other.get("tower_data")
		if not other_data is Dictionary:
			continue
		var other_damage: float = float(other_data.get("damage", 0.0))
		var other_buffs: Variant = other.get("buffs")
		if other_buffs is Dictionary:
			for buff in other_buffs.values():
				other_damage *= float(buff.get("damage_mult", 1.0))
		strongest = max(strongest, other_damage)
	return strongest

func _tick_buff_ttls(delta: float) -> void:
	if buffs.is_empty():
		return
	var expired: Array = []
	for buff_id in buffs.keys():
		var buff: Dictionary = buffs[buff_id]
		if buff.has("ttl"):
			buff["ttl"] = float(buff["ttl"]) - delta
			if float(buff["ttl"]) <= 0.0:
				expired.append(buff_id)
	if not expired.is_empty():
		for buff_id in expired:
			buffs.erase(buff_id)
		_apply_stats()

func apply_aura(buff_id: String, fire_rate_mult: float, duration: float) -> void:
	buffs[buff_id] = { "damage_mult": 1.0, "fire_rate_mult": fire_rate_mult, "ttl": duration }
	_apply_stats()

func apply_confusion(duration: float) -> void:
	confusion_timer = max(confusion_timer, duration)

func apply_helpers_away(duration: float) -> void:
	helpers_away_timer = max(helpers_away_timer, duration)

func apply_buff(buff_id: String, multiplier: float) -> void:
	buffs[buff_id] = { "damage_mult": multiplier, "fire_rate_mult": 1.0 / max(multiplier, 0.05) }
	_apply_stats()

func clear_buff(buff_id: String) -> void:
	buffs.erase(buff_id)
	_apply_stats()

func get_cost() -> int:
	return int(tower_data.get("cost", 0))

func get_display_name() -> String:
	return str(tower_data.get("name", tower_type))

func set_range_ring_visible(value: bool) -> void:
	if range_circle != null:
		range_circle.visible = value

func upgrade() -> void:
	if level >= 4:
		return

	if level >= 3:
		level = 4
		_refresh_visuals()
		return

	level += 1
	var key: String = "level_%d" % level
	var upgrades: Dictionary = tower_data.get("upgrades", {})
	if upgrades.has(key):
		var up: Dictionary = upgrades[key]
		tower_data["damage"] = float(tower_data.get("damage", 0.0)) * float(up.get("damage_mult", 1.0))
		tower_data["fire_interval"] = float(tower_data.get("fire_interval", 0.0)) * float(up.get("rate_mult", 1.0))
		tower_data["range"] = float(tower_data.get("range", 0.0)) + float(up.get("range_add", 0.0))
		if tower_data.has("stun_duration"):
			tower_data["stun_duration"] = float(tower_data["stun_duration"]) * 1.25
		if tower_data.has("slow_amount"):
			tower_data["slow_amount"] = min(0.50, float(tower_data["slow_amount"]) + 0.05)
		if tower_data.has("lure_duration"):
			tower_data["lure_duration"] = float(tower_data["lure_duration"]) * 1.25
		if tower_data.has("aura_damage_bonus"):
			tower_data["aura_damage_bonus"] = float(tower_data["aura_damage_bonus"]) + 0.05
	_apply_stats()
	_refresh_visuals()

func choose_branch(branch_choice: String) -> void:
	var branches: Dictionary = tower_data.get("branches", {})
	if not branches.has(branch_choice):
		return
	branch = branch_choice
	var branch_data: Dictionary = branches[branch_choice]
	if badge_texture != null:
		var badge_path := "res://assets/art/unified/shared/ui/badges/badge_%s_%s.png" % [tower_type, branch_choice]
		badge_texture.texture = load(badge_path) if ResourceLoader.exists(badge_path) else null
		badge_texture.visible = ResourceLoader.exists(badge_path)

	var modifiers: Dictionary = branch_data.get("modifiers", {})
	for key in modifiers.keys():
		tower_data[key] = modifiers[key]
	_refresh_visuals()

func _refresh_visuals() -> void:
	if tower_data.is_empty():
		return

	_tint = tower_data.get("tint", tower_data.get("color", Color(1, 1, 1)))
	_refresh_body()

	if badge != null:
		if body.texture != chibi_texture:
			# Job art already carries its own prop identity; the emoji badge would clutter it.
			badge.visible = false
		else:
			badge.visible = true
			badge.text = str(tower_data.get("icon", "🐟"))
			badge.add_theme_color_override("font_color", Color(0.06, 0.1, 0.16, 1))
	queue_redraw()

func _refresh_body() -> void:
	if body == null:
		return
	var asset: Dictionary = GameData.get_unified_tower_asset(tower_type)
	_attack_body_height = float(asset.get("attack_body_height", 0))
	_throw_angles = asset.get("throw_angles", [])
	if _throw_angles.is_empty():
		_load_spawn_point(asset)
	else:
		# Raised rice ball on the current pitcher portrait, relative to its feet.
		projectile_spawn_local = Vector2(-22, -40)
	if badge_texture != null:
		badge_texture.visible = false
	var static_path := "res://assets/art/unified/" + str(asset.get("static", ""))
	var attack_path := "res://assets/art/unified/" + str(asset.get("attack", ""))
	_job_frames.clear()
	_attack_frames.clear()
	if ResourceLoader.exists(static_path):
		_job_frames.append(load(static_path) as Texture2D)
	if asset.has("attack") and ResourceLoader.exists(attack_path):
		var sf := load(attack_path) as SpriteFrames
		if sf != null and sf.has_animation("attack"):
			for i in range(sf.get_frame_count("attack")):
				_attack_frames.append(sf.get_frame_texture("attack", i))
	if _job_frames.is_empty() and chibi_texture != null:
		_job_frames.append(chibi_texture)
	if _job_frames.is_empty():
		body.visible = false
		return
	var tex: Texture2D = _job_frames[0]
	body.texture = tex
	_body_scale = CHIBI_TARGET_HEIGHT / max(float(tex.get_height()), 1.0)
	_body_height = float(tex.get_height()) * _body_scale
	_body_base_y = 32.0 - _body_height * 0.5
	body.position = Vector2(0.0, _body_base_y)
	body.scale = Vector2(_body_scale, _body_scale)
	body.visible = true
	body.modulate = Color.WHITE
	body.flip_h = _face_left

func _branch_color() -> Color:
	if branch == "a":
		return Color(0.55, 0.95, 0.85, 0.9)
	elif branch == "b":
		return Color(1.0, 0.78, 0.35, 0.95)
	return _tint.lightened(0.3)

func _draw() -> void:
	var shadow := _ellipse(Vector2(0, 26), Vector2(26, 9), 26)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.28))

	if body == null or not body.visible:
		_draw_fallback_chibi()

	draw_circle(Vector2(0, 25), 15.0, Color(0.06, 0.11, 0.17, 0.88))
	draw_arc(Vector2(0, 25), 15.0, 0.0, TAU, 28, _tint.lightened(0.35), 2.0)
	if branch != "":
		draw_arc(Vector2(0, 25), 19.0, 0.0, TAU, 32, _branch_color(), 2.0)

	var head_y: float = _body_base_y - _body_height * 0.5 - 9.0
	for i in range(level):
		var px: float = (float(i) - float(level - 1) * 0.5) * 12.0
		draw_circle(Vector2(px, head_y), 4.2, Color(1.0, 0.86, 0.42, 1.0))
		draw_arc(Vector2(px, head_y), 4.2, 0.0, TAU, 12, Color(0.28, 0.2, 0.05, 0.9), 1.0)

func _draw_fallback_chibi() -> void:
	var base_y: float = 4.0
	var tinted: Color = _tint.lerp(Color(0.25, 0.55, 1.0), 0.45)

	draw_colored_polygon(_ellipse(Vector2(0, base_y - 40), Vector2(26, 34), 26), tinted)
	draw_colored_polygon(_ellipse(Vector2(22, base_y - 22), Vector2(12, 16), 18), tinted.darkened(0.1))
	draw_circle(Vector2(-9, base_y - 48), 7.0, Color(1, 1, 1, 0.95))
	draw_circle(Vector2(-10, base_y - 49), 3.2, Color(0.05, 0.07, 0.12, 1.0))
	draw_circle(Vector2(0, base_y - 74), 13.0, Color(0.74, 0.8, 0.88, 1.0))
	draw_arc(Vector2(0, base_y - 74), 13.0, PI, TAU, 20, Color(0.55, 0.62, 0.72, 1.0), 3.0)
	draw_colored_polygon(_ellipse(Vector2(14, base_y - 14), Vector2(11, 8), 16), Color(1, 0.97, 0.9, 0.95))

func _ellipse(center: Vector2, size: Vector2, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(points):
		var angle: float = TAU * float(i) / float(points)
		out.append(center + Vector2(cos(angle) * size.x, sin(angle) * size.y))
	return out
