extends Node

func _ready() -> void:
	var screen: Node = load("res://scenes/LevelSelect.tscn").instantiate()
	add_child(screen)
	await get_tree().process_frame
	var icon: Node = screen.get_node("TicketsPanel/TicketIcon")
	print("TicketIcon class=", icon.get_class())
	if icon is TextureRect:
		var texture: Texture2D = (icon as TextureRect).texture
		print("TicketIcon texture=", texture.resource_path if texture != null else "MISSING")
	else:
		print("TicketIcon is not TextureRect")
	var panel: Control = screen.get_node("TicketsPanel") as Control
	print("TicketsPanel rect=", panel.get_global_rect())
	var icon_rect: Control = icon as Control
	print("TicketIcon rect=", icon_rect.get_global_rect())
	var label: Label = screen.get_node("TicketsPanel/MealTicketsLabel") as Label
	print("MealTicketsLabel text=", label.text)
	print("MealTicketsLabel font=", label.get_theme_font("font").resource_path)
	print("MealTicketsLabel rect=", label.get_global_rect())
	var emoji_labels: Array = []
	_scan(screen, emoji_labels)
	print("labels_with_emoji=", emoji_labels)
	get_tree().quit()

func _scan(node: Node, found: Array) -> void:
	var text: String = ""
	if node is Label:
		text = (node as Label).text
	elif node is Button:
		text = (node as Button).text
	for i in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF):
			found.append([str(node.get_path()), text])
			break
	for child in node.get_children():
		_scan(child, found)
