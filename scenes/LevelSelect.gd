extends Control

const CHAPTER_COLORS: Array[Color] = [
	Color(0.6, 0.8, 1.0),
	Color(0.5, 0.9, 0.7),
	Color(0.8, 0.7, 1.0),
	Color(1.0, 0.8, 0.6),
	Color(0.9, 0.6, 0.8),
	Color(0.7, 0.9, 0.9)
]

@onready var chapter_label: Label = $ChapterPanel/ChapterLabel
@onready var chapter_kicker: Label = $ChapterPanel/KickerLabel
@onready var chapter_accent: ColorRect = $ChapterPanel/AccentBar
@onready var meal_tickets_label: Label = $TicketsPanel/MealTicketsLabel
@onready var level_grid: GridContainer = $LevelGrid
@onready var prev_button: Button = $NavigationPanel/NavigationContainer/PrevButton
@onready var back_button: Button = $NavigationPanel/NavigationContainer/BackButton
@onready var next_button: Button = $NavigationPanel/NavigationContainer/NextButton

var current_chapter: int = 1
var level_buttons: Array = []

func _ready() -> void:
	prev_button.pressed.connect(_on_prev_pressed)
	back_button.pressed.connect(_on_back_pressed)
	next_button.pressed.connect(_on_next_pressed)
	update_display()
	AudioManager.play_music("level_select")

func _chapter_color(chapter: int) -> Color:
	return CHAPTER_COLORS[clampi(chapter - 1, 0, CHAPTER_COLORS.size() - 1)]

func update_display() -> void:
	for button in level_buttons:
		button.queue_free()
	level_buttons.clear()

	var chapter_color: Color = _chapter_color(current_chapter)

	chapter_label.text = "第 %d 章：%s" % [current_chapter, Global.get_chapter_name(current_chapter)]
	chapter_label.modulate = chapter_color.lerp(Color(1, 1, 1), 0.35)
	if chapter_kicker != null:
		chapter_kicker.text = "第 %02d / 06 章" % current_chapter
		chapter_kicker.modulate = chapter_color.lerp(Color(1, 1, 1), 0.55)
	if chapter_accent != null:
		chapter_accent.color = chapter_color

	meal_tickets_label.text = str(Global.meal_tickets)

	var start_level: int = (current_chapter - 1) * 8 + 1
	for i in range(start_level, start_level + 8):
		var level_button = preload("res://scenes/LevelButton.tscn").instantiate()
		level_button.level = i
		level_button.connect("level_selected", Callable(self, "_on_level_selected"))
		level_grid.add_child(level_button)
		level_buttons.append(level_button)

	prev_button.visible = current_chapter > 1
	next_button.visible = current_chapter < 6

func _on_level_selected(level: int) -> void:
	Global.current_level = level
	Global.current_wave = 1
	Global.rice = GameBalance.get_starting_rice(Global.get_level_chapter(level), Global.get_level_in_chapter(level))
	Global.bowls = 20
	Global.leftover_batches.clear()
	get_tree().change_scene_to_file("res://scenes/Game.tscn")

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_prev_pressed() -> void:
	current_chapter = max(1, current_chapter - 1)
	update_display()

func _on_next_pressed() -> void:
	current_chapter = min(6, current_chapter + 1)
	update_display()
