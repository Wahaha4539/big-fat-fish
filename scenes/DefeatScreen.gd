extends Control

@onready var restart_button: Button = $DefeatPanel/ButtonContainer/RestartButton
@onready var menu_button: Button = $DefeatPanel/ButtonContainer/MenuButton
@onready var message_label: Label = $DefeatPanel/MessageLabel

func _ready() -> void:
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

func show_screen() -> void:
	visible = true
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound("defeat")

func _on_restart_pressed() -> void:
	Global.game_paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	Global.game_paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
