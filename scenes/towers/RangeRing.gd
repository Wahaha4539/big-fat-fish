extends Node2D

@export var radius: float = 224.0:
	set(value):
		radius = max(0.0, value)
		queue_redraw()

@export var ring_color: Color = Color(0.55, 0.9, 0.95, 0.5):
	set(value):
		ring_color = value
		queue_redraw()

func _draw() -> void:
	if radius <= 1.0:
		return
	var soft := Color(ring_color.r, ring_color.g, ring_color.b, ring_color.a * 0.35)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, soft, 2.0)
	draw_arc(Vector2.ZERO, radius - 2.0, PI * 0.15, PI * 0.85, 28, ring_color, 1.5)
