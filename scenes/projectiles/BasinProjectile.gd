extends Node2D

var should_remove: bool = false
var stun_duration: float = 2.0
var speed: float = 760.0
var origin: Vector2 = Vector2.ZERO
var destination: Vector2 = Vector2.ZERO
var direction: Vector2 = Vector2.RIGHT
var phase: int = 0
var spin: float = 0.0
var hit_ids: Dictionary = {}

func setup_basin(from_pos: Vector2, to_pos: Vector2, stun: float) -> void:
	origin = from_pos
	destination = to_pos
	stun_duration = stun
	global_position = from_pos
	direction = (to_pos - from_pos)
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	direction = direction.normalized()
	phase = 0
	spin = 0.0
	hit_ids.clear()
	should_remove = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT

func _process(delta: float) -> void:
	if should_remove:
		return

	spin += delta * 14.0
	var target_point: Vector2 = destination if phase == 0 else origin
	var toward: Vector2 = target_point - global_position
	var step: float = speed * delta

	if toward.length() <= step:
		global_position = target_point
		if phase == 0:
			phase = 1
			hit_ids.clear()
		else:
			_release_to_pool()
			return
	else:
		global_position += toward.normalized() * step

	_apply_stun_to_nearby()
	queue_redraw()

func _apply_stun_to_nearby() -> void:
	for enemy in PerformanceOptimizer.get_active_enemies():
		if enemy == null or not is_instance_valid(enemy):
			continue
		var id: int = enemy.get_instance_id()
		if hit_ids.has(id):
			continue
		if global_position.distance_to(enemy.global_position) < 44.0:
			hit_ids[id] = true
			if enemy.has_method("apply_stun"):
				enemy.apply_stun(stun_duration)
			elif enemy.has_method("apply_slow"):
				enemy.apply_slow(1.0, stun_duration)

func _release_to_pool() -> void:
	should_remove = true
	PerformanceOptimizer.release_projectile(self)

func _draw() -> void:
	var tint: Color = Color(0.72, 0.82, 0.92, 0.95)
	draw_set_transform(Vector2.ZERO, spin, Vector2.ONE)
	draw_circle(Vector2.ZERO, 16.0, tint)
	draw_circle(Vector2.ZERO, 12.0, tint.darkened(0.35))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(0.95, 0.97, 1.0, 0.9), 2.5)
	draw_line(Vector2(14, 0), Vector2(24, 0), tint, 3.0)
