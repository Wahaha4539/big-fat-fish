extends Node

class TowerStub extends Node2D:
	var tower_type: String = "rice_ball_launcher"
	var is_disabled: bool = false
	var revealed: bool = false
	func take_damage(_amount: float) -> void:
		pass

func _ready() -> void:
	var container := Node2D.new()
	container.name = "ProjectilesContainer"
	add_child(container)

	var lamp := TowerStub.new()
	lamp.tower_type = "anglerfish_lamp"
	lamp.position = Vector2(20, 0)
	add_child(lamp)
	PerformanceOptimizer.register_tower(lamp)
	var normal := TowerStub.new()
	normal.tower_type = "rice_ball_launcher"
	normal.position = Vector2(10, 0)
	add_child(normal)
	PerformanceOptimizer.register_tower(normal)

	var gull: Node2D = load("res://scenes/enemies/BaseEnemy.tscn").instantiate()
	add_child(gull)
	gull.setup("comment_spammer_gull")
	gull.position = Vector2.ZERO
	var gull_target: Node2D = gull._select_attack_target()
	print("gull_target_is_lamp=", gull_target == lamp)

	var crab: Node2D = load("res://scenes/enemies/BaseEnemy.tscn").instantiate()
	add_child(crab)
	crab.setup("rice_thief_crab")
	crab.position = Vector2.ZERO
	var bait := TowerStub.new()
	bait.tower_type = "bait_rice_bowl"
	bait.position = Vector2(40, 0)
	add_child(bait)
	PerformanceOptimizer.register_tower(bait)
	var crab_target: Node2D = crab._select_attack_target()
	print("crab_target_is_bait=", crab_target == bait)

	var lobster: Node2D = load("res://scenes/enemies/BaseEnemy.tscn").instantiate()
	add_child(lobster)
	lobster.setup("overtime_lobster")
	lobster.current_hp = lobster.max_hp * 0.6
	lobster.take_damage(lobster.max_hp * 0.15)
	print("lobster_phase2_damage=", lobster.attack_damage, " interval=", lobster.attack_interval,
		" broken=", lobster._shell_broken)

	var boss: Node2D = load("res://scenes/enemies/BaseEnemy.tscn").instantiate()
	add_child(boss)
	boss.setup("boss_1")
	boss.position = Vector2.ZERO
	boss._die()
	await get_tree().process_frame
	var shards: int = 0
	for child in container.get_children():
		if child is EnemyProjectile:
			shards += 1
	print("boss_shards_spawned=", shards)

	var proj: Node2D = load("res://scenes/projectiles/EnemyProjectile.tscn").instantiate()
	add_child(proj)
	proj.setup(Vector2.ZERO, normal, 7.0, "projectile_note.png", "fx_hit_star.png", 500.0)
	print("enemy_projectile_ok=", proj.visible)
	proj.queue_free()
	get_tree().quit()
