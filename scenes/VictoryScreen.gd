extends Control

const STAR_ON := Color(0.95, 0.65, 0.2, 1.0)
const STAR_OFF := Color(0.62, 0.7, 0.76, 1.0)

@onready var victory_label: Label = $VictoryPanel/VictoryLabel
@onready var stars: Array = [
	$VictoryPanel/StarsPanel/StarsContainer/Star1,
	$VictoryPanel/StarsPanel/StarsContainer/Star2,
	$VictoryPanel/StarsPanel/StarsContainer/Star3
]
@onready var reward_label: Label = $VictoryPanel/RewardLabel
@onready var next_button: Button = $VictoryPanel/ButtonContainer/NextButton
@onready var menu_button: Button = $VictoryPanel/ButtonContainer/MenuButton

var stars_earned: int = 0

func _ready() -> void:
	next_button.pressed.connect(_on_next_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

func show_screen(stars_count: int) -> void:
	stars_earned = stars_count
	visible = true

	for i in range(3):
		var star: Label = stars[i]
		star.visible = true
		if i < stars_count:
			star.text = "★"
			star.add_theme_color_override("font_color", STAR_ON)
		else:
			star.text = "☆"
			star.add_theme_color_override("font_color", STAR_OFF)

	reward_label.text = "你获得了 %d 颗星！" % stars_count

	if Global.current_level >= 48:
		next_button.visible = false
		menu_button.text = "完成！"

	AudioManager.play_sound("victory")

func _on_next_pressed() -> void:
	Global.current_level += 1
	if Global.current_level <= 48:
		get_tree().change_scene_to_file("res://scenes/Game.tscn")
	else:
		_on_menu_pressed()

func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
