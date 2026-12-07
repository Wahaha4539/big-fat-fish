extends Control

@onready var music_slider: HSlider = $Panel/VBoxContainer/MusicSlider
@onready var sfx_slider: HSlider = $Panel/VBoxContainer/SFXSlider
@onready var back_button: Button = $Panel/VBoxContainer/BackButton

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") == OK:
		music_slider.value = float(config.get_value("audio", "music_volume", 0.7))
		sfx_slider.value = float(config.get_value("audio", "sfx_volume", 0.8))

	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	back_button.pressed.connect(_on_back_pressed)

func _on_music_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(value))

	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("audio", "music_volume", value)
	config.save("user://settings.cfg")

func _on_sfx_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(value))

	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("audio", "sfx_volume", value)
	config.save("user://settings.cfg")

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
