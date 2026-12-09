extends Node

func _ready() -> void:
	var ids := [
		"rice_thief_crab", "token_nibbler_sardine", "mirror_mullet", "mold_blob",
		"rate_limit_snail", "persona_loader_squid", "clock_out_clam",
		"comment_spammer_gull", "clone_flood", "overtime_lobster",
		"boss_1", "boss_2", "boss_3", "boss_4", "boss_5", "boss_6"
	]
	for id in ids:
		var enemy: Node2D = load("res://scenes/enemies/BaseEnemy.tscn").instantiate()
		add_child(enemy)
		enemy.setup(id)
		print(id, " hp=", enemy.max_hp, " walk=", enemy.walk_sets.size(), " attack_frames=", enemy.attack_frames.size())
		enemy.queue_free()
	get_tree().quit()
