extends Node2D

@export var ellipse_size := Vector2(24.0, 9.0)
@export var shadow_color := Color(0.12, 0.08, 0.06, 0.22)

func _draw() -> void:
	var points := PackedVector2Array()
	for i in range(32):
		var angle := TAU * float(i) / 32.0
		points.append(Vector2(cos(angle) * ellipse_size.x, sin(angle) * ellipse_size.y))
	draw_colored_polygon(points, shadow_color)
