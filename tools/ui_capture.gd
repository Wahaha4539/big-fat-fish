extends Node

func _ready() -> void:
	var screen := load("res://scenes/LevelSelect.tscn").instantiate()
	get_tree().root.add_child(screen)
	for i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: int = image.save_png("res://docs/art-diagnosis/ui/levelselect_ticket_fix.png")
	print("capture err=", err, " size=", image.get_size())
	get_tree().quit()
