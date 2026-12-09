extends Node

func _ready() -> void:
	var level: int = int(OS.get_environment("SMOKE_LEVEL")) if OS.get_environment("SMOKE_LEVEL") != "" else 9
	Global.current_level = level
	Global.current_wave = 1
	var scene: Node = load("res://scenes/Game.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.8).timeout
	var map: Node = scene.get_node("Map")
	print("SMOKE level=%d chapter=%d lanes=%d slots=%d pot=%s enemies=%d towers=%d" % [
		level, Global.get_level_chapter(level), map.get_paths().size(), map.get_slots().size(),
		str(map.get_pot_position()), (scene.enemies as Array).size(), (scene.towers as Array).size()])
	get_tree().quit()
