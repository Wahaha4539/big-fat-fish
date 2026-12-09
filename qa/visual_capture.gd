extends Node

# Renders the real Game scene (level 1) under a display server, places one
# tower through the HUD click path, lets the first wave walk in, and saves a
# viewport screenshot for visual verification.

func _ready() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "done", true)
	config.save("user://tutorial_done.cfg")

	Global.current_level = 1
	Global.current_wave = 1
	var scene: Node = load("res://scenes/Game.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.6).timeout

	var map: Node = scene.get_node("Map")
	var hud: Node = scene.get_node("HUD")
	Global.set_rice(500)
	var slot: Dictionary = map.get_slots()[2]
	hud.set("pending_tower", "rice_ball_launcher")
	hud._try_place_tower(slot.get("pos", Vector2.ZERO))
	var slot2: Dictionary = map.get_slots()[7]
	hud.set("pending_tower", "iron_basin_gong")
	hud._try_place_tower(slot2.get("pos", Vector2.ZERO))

	await get_tree().create_timer(4.0).timeout
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: int = image.save_png("/home/hatch/workspace/your_files/map_fix_check_v5.png")
	print("capture err=", err, " size=", image.get_size(), " towers=", scene.towers.size())
	get_tree().quit()
