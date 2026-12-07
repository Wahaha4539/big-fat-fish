extends Node

var current_wave: int = 1
var wave_choice_timer: Timer = Timer.new()
var choice_available: bool = false

func _ready():
    wave_choice_timer.wait_time = 10.0  # Show choice every 10 waves
    wave_choice_timer.connect("timeout", Callable(self, "_on_choice_timeout"))
    add_child(wave_choice_timer)

func _on_wave_completed():
    current_wave += 1
    
    if current_wave % 10 == 0:
        _show_overtime_choice()

func _show_overtime_choice():
    choice_available = true
    # Show popup with choices
    var popup = preload("res://scenes/EndlessChoicePopup.tscn").instantiate()
    popup.connect("choice_made", Callable(self, "_on_choice_made"))
    get_parent().add_child(popup)

func _on_choice_made(choice: String):
    choice_available = false
    
    match choice:
        "clock_out":
            Global.set_rice(Global.rice + 100)
            # Apply tower buff for next wave
            var towers = PerformanceOptimizer.get_active_towers()
            for tower in towers:
                tower.apply_buff("clock_out", 1.15)  # 15% faster
        
        "overtime":
            # Apply mascot buff
            var towers = PerformanceOptimizer.get_active_towers()
            for tower in towers:
                tower.apply_buff("overtime", 1.2)  # 20% more damage
            
            # Halve rice income for 5 waves
            wave_choice_timer.wait_time = 50.0  # 5 waves at 10 waves each
            wave_choice_timer.start()

func _on_choice_timeout():
    wave_choice_timer.wait_time = 10.0  # Reset to normal
