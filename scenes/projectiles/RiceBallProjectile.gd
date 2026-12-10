extends BaseProjectile

var pierce_count: int = 0
var current_pierce: int = 0
var burst_radius_px: float = 0.0

func setup(start_pos: Vector2, target_node: Node2D, dmg: float, effect: String = ""):
	super.setup(start_pos, target_node, dmg, effect)
	speed = 500
	if sprite != null:
		sprite.texture = load("res://assets/art/unified/shared/fx/projectile_rice.png")
		VisualEffects.fit_sprite(sprite, 20.0)
	pierce_count = 0
	current_pierce = 0
	burst_radius_px = 0.0

func _hit_target():
	if target and is_instance_valid(target):
		if burst_radius_px > 0.0:
			var hit_position: Vector2 = global_position
			for enemy in PerformanceOptimizer.get_active_enemies():
				if enemy == null or not is_instance_valid(enemy):
					continue
				if hit_position.distance_to(enemy.global_position) <= burst_radius_px:
					enemy.take_damage(damage)
			_release_to_pool()
			return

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
						var dist: float = global_position.distance_to(enemy.global_position)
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

func set_burst(radius_px: float) -> void:
	burst_radius_px = max(0.0, radius_px)
	sprite.texture = preload("res://assets/art/unified/shared/fx/projectile_puffer_mine.png")
	VisualEffects.fit_sprite(sprite, 30.0)
