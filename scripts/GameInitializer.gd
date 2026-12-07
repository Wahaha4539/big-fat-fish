extends Node

# This script initializes the game when it starts

func _ready():
    # Initialize global systems
    Global.load_game()
    
    # Setup audio buses
    _setup_audio_buses()
    
    # Initialize achievement system
    var achievement_system = AchievementSystem.new()
    get_node("/root").add_child(achievement_system)
    achievement_system.name = "AchievementSystem"
    
    # Connect global signals
    _connect_global_signals()
    
    # Show splash screen or go directly to main menu
    get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _setup_audio_buses():
    # Ensure audio buses exist
    if not AudioServer.get_bus_count() >= 3:
        AudioServer.add_bus()  # Master
        AudioServer.add_bus()  # Music
        AudioServer.add_bus()  # SFX
        
        AudioServer.set_bus_name(0, "Master")
        AudioServer.set_bus_name(1, "Music")
        AudioServer.set_bus_name(2, "SFX")

func _connect_global_signals():
    Global.connect("wave_completed", Callable(self, "_on_wave_completed"))
    Global.connect("game_paused", Callable(self, "_on_game_paused"))
    Global.connect("game_resumed", Callable(self, "_on_game_resumed"))

func _on_wave_completed(wave_num: int):
    # Check achievements
    var achievement_system = get_node("/root/AchievementSystem")
    if achievement_system:
        # Check for endless wave achievement
        if Global.current_level == -1 and wave_num >= 50:
            achievement_system.check_endless_wave(wave_num)

func _on_game_paused():
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), -10.0)

func _on_game_resumed():
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), 0.0)
