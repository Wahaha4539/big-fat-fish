extends Panel

signal choice_made(choice: String)

@onready var clock_out_button = $VBoxContainer/ClockOutButton
@onready var overtime_button = $VBoxContainer/OvertimeButton

func _ready():
    clock_out_button.connect("pressed", Callable(self, "_on_clock_out_pressed"))
    overtime_button.connect("pressed", Callable(self, "_on_overtime_pressed"))

func _on_clock_out_pressed():
    choice_made.emit("clock_out")
    queue_free()

func _on_overtime_pressed():
    choice_made.emit("overtime")
    queue_free()
