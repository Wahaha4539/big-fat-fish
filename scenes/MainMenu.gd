extends Control

const HOVER_SCALE: float = 1.035
const INTRO_TIME: float = 0.35

@onready var campaign_button: Button = $ButtonPanel/ButtonContainer/CampaignButton
@onready var endless_button: Button = $ButtonPanel/ButtonContainer/EndlessButton
@onready var deep_dive_button: Button = $ButtonPanel/ButtonContainer/DeepDiveButton
@onready var comment_fishing_button: Button = $ButtonPanel/ButtonContainer/CommentFishingButton
@onready var settings_button: Button = $ButtonPanel/ButtonContainer/SettingsButton
@onready var quit_button: Button = $ButtonPanel/ButtonContainer/QuitButton
@onready var version_label: Label = $VersionLabel

func _ready() -> void:
	campaign_button.pressed.connect(_on_campaign_pressed)
	endless_button.pressed.connect(_on_endless_pressed)
	deep_dive_button.pressed.connect(_on_deep_dive_pressed)
	comment_fishing_button.pressed.connect(_on_comment_fishing_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	version_label.text = "v1.0.0"
	_play_music("main_menu")
	_setup_button_motion()
	_play_intro()

func _play_music(track: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_music(track)

# --- 纯视觉：按钮悬停轻微缩放 + 整页淡入 ---

func _setup_button_motion() -> void:
	var buttons: Array[Button] = [
		campaign_button,
		endless_button,
		deep_dive_button,
		comment_fishing_button,
		settings_button,
		quit_button
	]
	for button in buttons:
		button.mouse_entered.connect(_on_button_hover.bind(button, true))
		button.mouse_exited.connect(_on_button_hover.bind(button, false))
		button.resized.connect(_refresh_pivot.bind(button))
		_refresh_pivot(button)

func _refresh_pivot(button: Button) -> void:
	button.pivot_offset = button.size * 0.5

func _on_button_hover(button: Button, entering: bool) -> void:
	if button.disabled:
		return
	var target: float = HOVER_SCALE if entering else 1.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", Vector2(target, target), 0.12)

func _play_intro() -> void:
	modulate.a = 0.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, INTRO_TIME)

# --- 原有回调，逻辑不变 ---

func _on_campaign_pressed() -> void:
	if Global.has_signal("menu_navigation"):
		Global.emit_signal("menu_navigation", "level_select")
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

func _on_endless_pressed() -> void:
	Global.current_level = -1
	get_tree().change_scene_to_file("res://scenes/Game.tscn")

func _on_deep_dive_pressed() -> void:
	Global.current_level = -2
	get_tree().change_scene_to_file("res://scenes/DeepDiveStart.tscn")

func _on_comment_fishing_pressed() -> void:
	Global.current_level = -3
	get_tree().change_scene_to_file("res://scenes/CommentFishing.tscn")

func _on_settings_pressed() -> void:
	if Global.has_signal("menu_navigation"):
		Global.emit_signal("menu_navigation", "settings")
	get_tree().change_scene_to_file("res://scenes/Settings.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
