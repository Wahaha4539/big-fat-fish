extends Node

class_name VisualEffects

# Keep combat art proportional to units regardless of the source canvas size.
static func fit_sprite(sprite: Sprite2D, long_edge_px: float) -> void:
    var size := sprite.texture.get_size()
    sprite.scale = Vector2.ONE * (long_edge_px / maxf(size.x, size.y))

static var _circle_polygon_cache: Dictionary = {}

# Particle effects for different game events
static func create_damage_popup(position: Vector2, damage: float) -> Node2D:
    var label = Label.new()
    label.text = str(int(damage))
    label.position = position
    label.modulate = Color(1, 0.3, 0.3)
    
    # Animate
    var tween = label.create_tween()
    tween.tween_property(label, "position", position + Vector2(0, -50), 0.5)
    tween.parallel().tween_property(label, "modulate", Color(1, 0.3, 0.3, 0), 0.5)
    tween.tween_callback(label.queue_free)
    
    return label

static func create_heal_effect(position: Vector2, amount: float) -> Node2D:
    var label = Label.new()
    label.text = "+" + str(int(amount))
    label.position = position
    label.modulate = Color(0.3, 1, 0.3)
    
    # Animate
    var tween = label.create_tween()
    tween.tween_property(label, "position", position + Vector2(0, -50), 0.5)
    tween.parallel().tween_property(label, "modulate", Color(0.3, 1, 0.3, 0), 0.5)
    tween.tween_callback(label.queue_free)
    
    return label

static func create_stun_effect(position: Vector2) -> Node2D:
    var circle = Polygon2D.new()
    circle.polygon = _create_circle_polygon(20, 16)
    circle.position = position
    circle.modulate = Color(0.8, 0.8, 1, 0.5)
    
    # Animate
    var tween = circle.create_tween()
    tween.tween_property(circle, "scale", Vector2(1.5, 1.5), 0.3)
    tween.parallel().tween_property(circle, "modulate", Color(0.8, 0.8, 1, 0), 0.3)
    tween.tween_callback(circle.queue_free)
    
    return circle

static func create_explosion_effect(position: Vector2, radius: float) -> Node2D:
    var explosion = Polygon2D.new()
    explosion.polygon = _create_circle_polygon(radius, 32)
    explosion.position = position
    explosion.modulate = Color(1, 0.6, 0.2, 0.7)
    
    # Animate
    var tween = explosion.create_tween()
    tween.tween_property(explosion, "scale", Vector2(2, 2), 0.4)
    tween.parallel().tween_property(explosion, "modulate", Color(1, 0.3, 0.1, 0), 0.4)
    tween.tween_callback(explosion.queue_free)
    
    return explosion

static func create_text_effect(position: Vector2, text: String, color: Color = Color.WHITE) -> Node2D:
    var label = Label.new()
    label.text = text
    label.position = position
    label.modulate = color
    
    # Animate
    var tween = label.create_tween()
    tween.tween_property(label, "position", position + Vector2(0, -30), 0.8)
    tween.parallel().tween_property(label, "modulate", Color(color.r, color.g, color.b, 0), 0.8)
    tween.tween_callback(label.queue_free)
    
    return label

static func _create_circle_polygon(radius: float, points: int) -> PackedVector2Array:
    var key := "%s:%d" % [radius, points]
    if _circle_polygon_cache.has(key):
        return _circle_polygon_cache[key]
    var polygon = PackedVector2Array()
    for i in range(points):
        var angle = 2 * PI * i / points
        polygon.append(Vector2(cos(angle) * radius, sin(angle) * radius))
    _circle_polygon_cache[key] = polygon
    return polygon
