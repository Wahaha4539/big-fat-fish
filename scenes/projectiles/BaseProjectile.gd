extends Node2D

class_name BaseProjectile

@onready var sprite = $Sprite

var target: Node2D = null
var damage: float = 0
var speed: float = 300
var should_remove: bool = false
var special_effect: String = ""

func setup(start_pos: Vector2, target_node: Node2D, dmg: float, effect: String = ""):
    position = start_pos
    target = target_node
    damage = dmg
    special_effect = effect

func _process(delta):
    if should_remove:
        return
    
    if not target or not is_instance_valid(target):
        should_remove = true
        return
    
    # Move toward target
    var direction = (target.position - position).normalized()
    position += direction * speed * delta
    
    # Check hit
    if position.distance_to(target.position) < 10:
        _hit_target()
        should_remove = true
        return

func _hit_target():
    if target and is_instance_valid(target):
        var hit = target.take_damage(damage)
        
        # Apply special effects
        if hit and special_effect:
            match special_effect:
                "stun":
                    if target.has_method("apply_stun"):
                        target.apply_stun(1.0)  # 1 second stun
                "slow":
                    if target.has_method("apply_slow"):
                        target.apply_slow(0.3, 3.0)  # 30% slow for 3s

func _draw():
    # Draw projectile
    draw_circle(Vector2.ZERO, 5, Color(1, 1, 0.5))
