extends Node2D

@onready var lifetime_timer = $LifetimeTimer

func _ready():
    lifetime_timer.wait_time = 30.0
    lifetime_timer.connect("timeout", Callable(self, "_on_lifetime_timeout"))
    lifetime_timer.start()

func _draw():
    draw_circle(Vector2.ZERO, 20, Color(1, 1, 0.8))
    draw_string(ThemeDB.fallback_font, Vector2(-10, 4), "🍚", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _on_lifetime_timeout():
    queue_free()
