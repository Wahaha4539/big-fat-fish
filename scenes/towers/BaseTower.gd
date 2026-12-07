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
var _idle_frames: Array[Texture2D] = []
var _idle_t: float = 0.0
var _idle_idx: int = -1
var _frames_by_view: Dictionary = {}
var _idle_by_view: Dictionary = {}
var _view: String = "front"
var _face_left: bool = false
var _ambient_t: float = 0.0
var _buff_fire_mult: float = 1.0

static var _frame_cache: Dictionary = {}

@onready var body: Sprite2D = $Body
@onready var badge: Label = $Badge
@onready var range_circle: Node2D = $RangeCircle
@onready var fire_timer: Timer = $FireTimer
@onready var target_detector: Area2D = $TargetDetector
@onready var target_shape: CollisionShape2D = $TargetDetector/CollisionShape2D

func _ready() -> void:
	add_to_group("towers")
	PerformanceOptimizer.register_tower(self)
	if tower_data.is_empty():
		tower_data = GameData.get_tower_data(tower_type)
	_apply_stats()
	_refresh_visuals()

func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	PerformanceOptimizer.unregister_tower(self)

func setup(type: String, pos: Vector2) -> void:
	tower_type = type
	position = pos
	tower_data = GameData.get_tower_data(tower_type)
	_bob_phase = _phase_for(tower_type, pos)
	_apply_stats()
	if is_inside_tree():
		_refresh_visuals()

func _phase_for(type: String, pos: Vector2) -> float:
	var seed_value: int = abs(type.hash()) + int(pos.x) * 7 + int(pos.y) * 13
	return float(seed_value % 628) / 100.0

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

	_bob_time += delta
	_update_body_motion(delta)
	_update_attack_anim(delta)

	var interval: float = _fire_interval_scaled()
	if interval <= 0.0:
		return

	attack_cooldown = max(0.0, attack_cooldown - delta)

	if current_target != null and not is_instance_valid(current_target):
		current_target = null
	if current_target == null:
		current_target = _find_target()

	if current_target != null:
		_update_facing(current_target.global_position - global_position)
	if current_target != null and attack_cooldown <= 0.0:
		_fire_at_target(current_target)

func _update_facing(d: Vector2) -> void:
	var want: String = "front"
	if d.y < -absf(d.x) * 0.8:
		want = "back"
	elif absf(d.x) > absf(d.y):
		want = "side"
	if want == "side":
		var left: bool = d.x < 0.0
		if left != _face_left:
			_face_left = left
			if body != null and _view == "side":
				body.flip_h = left
	if want != _view and _frames_by_view.has(want):
		_apply_view(want)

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

func _start_attack_anim() -> void:
	if _job_frames.size() >= 4:
		_anim_idx = 1
		_anim_t = 0.0
		body.texture = _job_frames[1]

func _update_attack_anim(delta: float) -> void:
	if _anim_idx > 0:
		if _job_frames.size() < 4:
			_anim_idx = 0
			return
		_anim_t += delta
		var last: int = _job_frames.size() - 1
		var step_time: float = 0.12 if _job_frames.size() <= 4 else 0.08
		var step: int = int(_anim_t / step_time)
		if step >= last:
			_anim_idx = 0
			body.texture = _job_frames[0]
		else:
			body.texture = _job_frames[1 + step]
		return
	# Not attacking: play the idle loop if this job has one.
	_update_idle(delta)
	if _fire_interval_scaled() <= 0.0 and _job_frames.size() >= 4:
		# Support towers (no firing cycle) show their action as an ambient flourish.
		_ambient_t += delta
		if _ambient_t >= 7.0:
			_ambient_t = 0.0
			_start_attack_anim()

func _update_idle(delta: float) -> void:
	if _idle_frames.size() < 2 or body == null:
		return
	_idle_t += delta
	var n: int = _idle_frames.size()
	var period: int = 2 * (n - 1)
	var k: int = int(_idle_t / 0.14) % period
	var idx: int = k if k < n else period - k
	if idx != _idle_idx:
		_idle_idx = idx
		body.texture = _idle_frames[idx]

func _fire_at_target(target_node: Node2D) -> void:
	var damage: float = float(tower_data.get("damage", 0.0))
	attack_cooldown = _fire_interval_scaled()
	_hop = 1.0
	_start_attack_anim()
	if damage <= 0.0:
		return

	var damage_mult: float = 1.0
	for buff in buffs.values():
		damage_mult *= float(buff.get("damage_mult", 1.0))

	var projectile_parent: Node = get_tree().current_scene.get_node_or_null("ProjectilesContainer")
	if projectile_parent == null:
		projectile_parent = get_parent()
	var projectile: Node2D = PerformanceOptimizer.acquire_rice_ball(projectile_parent)
	projectile.setup(global_position + Vector2(0, -10), target_node, damage * damage_mult, str(tower_data.get("special", "")))

	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound("tower_fire")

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
	_apply_stats()
	_refresh_visuals()

func choose_branch(branch_choice: String) -> void:
	var branches: Dictionary = tower_data.get("branches", {})
	if not branches.has(branch_choice):
		return
	branch = branch_choice
	var branch_data: Dictionary = branches[branch_choice]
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
		if _job_frames.size() >= 4:
			# Job art already carries its own prop identity; the emoji badge would clutter it.
			badge.visible = false
		else:
			badge.visible = true
			badge.text = str(tower_data.get("icon", "🐟"))
			badge.add_theme_color_override("font_color", Color(0.06, 0.1, 0.16, 1))
	queue_redraw()

func _load_view_frames(view: String, idle: bool) -> Array[Texture2D]:
	var cache_key: String = "%s:%s:%s" % [tower_type, view, idle]
	if _frame_cache.has(cache_key):
		return _frame_cache[cache_key]
	var out: Array[Texture2D] = []
	var suffix: String = "" if view == "front" else "_" + view
	if idle:
		for i in range(8):
			var p: String = "res://assets/art/sprites/jobs/" + tower_type + "_idle" + suffix + "/frame_" + str(i) + ".png"
			if ResourceLoader.exists(p):
				out.append(load(p) as Texture2D)
	else:
		# Prefer the 8-frame video-extracted set (one complete action cycle) when present.
		for i in range(8):
			var p2: String = "res://assets/art/sprites/jobs/" + tower_type + "_video" + suffix + "/frame_" + str(i) + ".png"
			if ResourceLoader.exists(p2):
				out.append(load(p2) as Texture2D)
		if out.size() < 8 and view == "front":
			out.clear()
			for i in range(4):
				var p3: String = "res://assets/art/sprites/jobs/" + tower_type + "/f" + str(i) + ".png"
				if ResourceLoader.exists(p3):
					out.append(load(p3) as Texture2D)
	_frame_cache[cache_key] = out
	return out

func _apply_view(view: String) -> void:
	if not _frames_by_view.has(view):
		view = "front"
	_view = view
	_job_frames = _frames_by_view.get(view, [])
	_idle_frames = _idle_by_view.get(view, [])
	_anim_idx = 0
	_anim_t = 0.0
	_idle_idx = -1
	if body == null or _job_frames.size() < 1:
		return
	var tex: Texture2D = _job_frames[0]
	body.texture = tex
	var fh: float = float(tex.get_height())
	if fh > 0.0:
		_body_scale = CHIBI_TARGET_HEIGHT / fh
		_body_height = float(tex.get_height()) * _body_scale
		_body_base_y = 32.0 - _body_height * 0.5
		body.scale = Vector2(_body_scale, _body_scale)
	body.flip_h = (_view == "side" and _face_left)

func _refresh_body() -> void:
	if body == null:
		return

	_frames_by_view.clear()
	_idle_by_view.clear()
	for view in ["front", "side", "back"]:
		var af: Array[Texture2D] = _load_view_frames(view, false)
		if af.size() >= 4:
			_frames_by_view[view] = af
		var idf: Array[Texture2D] = _load_view_frames(view, true)
		if idf.size() >= 2:
			_idle_by_view[view] = idf
	if _frames_by_view.has("front"):
		_apply_view(_view)
		body.visible = true
		body.modulate = Color(1, 1, 1)
		return

	_job_frames = []
	_idle_frames = []
	if chibi_texture != null:
		body.texture = chibi_texture
	var tex: Texture2D = body.texture
	if tex == null:
		body.visible = false
		_body_height = 56.0
		_body_base_y = 4.0
		return

	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	if w <= 0.0:
		body.visible = false
		return

	_body_scale = CHIBI_TARGET_WIDTH / w
	_body_height = h * _body_scale
	_body_base_y = 32.0 - _body_height * 0.5
	body.visible = true
	body.position = Vector2(0.0, _body_base_y)
	body.scale = Vector2(_body_scale, _body_scale)
	body.modulate = _tint.lerp(Color(1, 1, 1), 0.45)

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
