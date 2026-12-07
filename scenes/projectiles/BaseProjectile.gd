extends Node2D

class_name BaseProjectile

@onready var sprite: Sprite2D = $Sprite

var target: Node2D = null
var damage: float = 0
var speed: float = 300
var should_remove: bool = false
var special_effect: String = ""

func setup(start_pos: Vector2, target_node: Node2D, dmg: float, effect: String = ""):
	position = start_pos
	target = target_node
	damage = dmg
	special_effect = effect
	should_remove = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT

func _process(delta):
	if should_remove:
		return

	if not target or not is_instance_valid(target):
		_release_to_pool()
		return

	# Move toward target
	var direction = (target.position - position).normalized()
	position += direction * speed * delta

	# Check hit
	if position.distance_to(target.position) < 10:
		_hit_target()
		if not should_remove:
			should_remove = true
		_release_to_pool()

func _hit_target():
	if target and is_instance_valid(target):
		var hit = target.take_damage(damage)

		# Apply special effects
		if hit and special_effect:
			match special_effect:
				"stun":
					if target.has_method("apply_stun"):
						target.apply_stun(1.0)
				"slow":
					if target.has_method("apply_slow"):
						target.apply_slow(0.3, 3.0)

func _release_to_pool() -> void:
	should_remove = true
	target = null
	PerformanceOptimizer.release_projectile(self)

func _draw():
	# Draw projectile
	draw_circle(Vector2.ZERO, 5, Color(1, 1, 0.5))
