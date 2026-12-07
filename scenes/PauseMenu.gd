extends Control

const DESIGN_SIZE := Vector2(1920.0, 1080.0)

@onready var menu_panel: Panel = $MenuPanel
@onready var resume_button: Button = $MenuPanel/VBoxContainer/ResumeButton
@onready var restart_button: Button = $MenuPanel/VBoxContainer/RestartButton
@onready var settings_button: Button = $MenuPanel/VBoxContainer/SettingsButton
@onready var quit_button: Button = $MenuPanel/VBoxContainer/QuitButton

func _ready() -> void:
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

func _fit_to_viewport() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return
	size = DESIGN_SIZE
	var factor: float = clamp(min(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y), 0.25, 4.0)
	scale = Vector2(factor, factor)
	position = (viewport_size - DESIGN_SIZE * factor) * 0.5

func _on_resume_pressed() -> void:
	Global.game_paused = false
	hide()
	if Global.has_signal("game_resumed"):
		Global.emit_signal("game_resumed")

func _on_restart_pressed() -> void:
	Global.game_paused = false
	if Global.has_signal("game_resumed"):
		Global.emit_signal("game_resumed")
	get_tree().reload_current_scene()

func _on_settings_pressed() -> void:
	Global.game_paused = false
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

func _on_quit_pressed() -> void:
	Global.game_paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
