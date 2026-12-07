extends BaseProjectile

var pierce_count: int = 0
var current_pierce: int = 0

func setup(start_pos: Vector2, target_node: Node2D, dmg: float, effect: String = ""):
	super.setup(start_pos, target_node, dmg, effect)
	speed = 500
	pierce_count = 0
	current_pierce = 0

func _hit_target():
	if target and is_instance_valid(target):
		var hit = target.take_damage(damage)

		if hit:
			current_pierce += 1

			# Find next target if piercing
			if current_pierce < pierce_count:
				var enemies: Array[Node2D] = PerformanceOptimizer.get_active_enemies()
				var closest: Node2D = null
				var closest_dist: float = INF

				for enemy in enemies:
					if enemy != target:
						var dist: float = position.distance_to(enemy.position)
						if dist < closest_dist:
							closest = enemy
							closest_dist = dist

				if closest != null:
					target = closest
					return

		# Apply special effects
		if special_effect:
			match special_effect:
				"stun":
					if target.has_method("apply_stun"):
						target.apply_stun(1.0)
				"burn":
					if target.has_method("apply_burn"):
						target.apply_burn(damage * 0.5, 4.0)

	_release_to_pool()

func set_pierce(count: int):
	pierce_count = count

func _draw():
	draw_circle(Vector2.ZERO, 8, Color(1, 0.9, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(-6, 4), "🍙", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
