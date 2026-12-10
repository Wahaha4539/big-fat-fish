extends Node2D
class_name EnemyProjectile

const FX_DIR: String = "res://assets/art/unified/shared/fx/"

@onready var sprite: Sprite2D = $Sprite

var target: Node2D = null
var damage: float = 0.0
var speed: float = 420.0
var hit_fx: String = "fx_hit_star.png"

func setup(start_pos: Vector2, target_node: Node2D, dmg: float, texture_name: String,
        hit_fx_name: String = "fx_hit_star.png", travel_speed: float = 420.0) -> void:
    global_position = start_pos
    target = target_node
    damage = dmg
    hit_fx = hit_fx_name
    speed = travel_speed
    visible = true
    process_mode = Node.PROCESS_MODE_INHERIT
    var path: String = FX_DIR + texture_name
    if sprite != null and not texture_name.is_empty() and ResourceLoader.exists(path):
        sprite.texture = load(path)
        VisualEffects.fit_sprite(sprite, 24.0)

func _process(delta: float) -> void:
    if target == null or not is_instance_valid(target):
        queue_free()
        return
    var toward: Vector2 = target.global_position - global_position
    var step: float = speed * delta
    if toward.length() <= step + 8.0:
        if target.has_method("take_damage"):
            target.take_damage(damage)
        _play_hit_fx()
        queue_free()
        return
    global_position += toward.normalized() * step
    rotation = toward.angle()

func _play_hit_fx() -> void:
    var path: String = FX_DIR + hit_fx
    if not ResourceLoader.exists(path):
        return
    var fx := Sprite2D.new()
    fx.texture = load(path)
    fx.global_position = global_position
    VisualEffects.fit_sprite(fx, 40.0)
    var parent := get_parent()
    if parent == null:
        return
    parent.add_child(fx)
    var tween := fx.create_tween()
    tween.tween_property(fx, "modulate:a", 0.0, 0.25)
    tween.tween_callback(fx.queue_free)
