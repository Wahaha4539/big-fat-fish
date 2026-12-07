extends Node

class_name PerformanceOptimizer

# Settings for different performance levels
const SETTINGS = {
    "low": {
        "msaa": 0,
        "max_enemies": 50,
        "max_projectiles": 30,
        "particle_quality": 0.5,
        "shadow_quality": 0
    },
    "medium": {
        "msaa": 1,
        "max_enemies": 100,
        "max_projectiles": 60,
        "particle_quality": 0.8,
        "shadow_quality": 1
    },
    "high": {
        "msaa": 2,
        "max_enemies": 200,
        "max_projectiles": 120,
        "particle_quality": 1.0,
        "shadow_quality": 2
    }
}

var current_settings: String = "medium"
var enemy_count: int = 0
var projectile_count: int = 0

func _ready():
    detect_performance_level()
    apply_settings(current_settings)

func detect_performance_level():
    # Simple performance detection
    var fps = Engine.get_frames_per_second()
    
    if fps < 30:
        current_settings = "low"
    elif fps < 60:
        current_settings = "medium"
    else:
        current_settings = "high"

func apply_settings(level: String):
    var settings = SETTINGS[level]
    
    # Apply rendering settings
    get_viewport().msaa_2d = settings.msaa
    
    # Store limits
    ProjectSettings.set_setting("performance/max_enemies", settings.max_enemies)
    ProjectSettings.set_setting("performance/max_projectiles", settings.max_projectiles)

func check_enemy_limit() -> bool:
    return enemy_count < ProjectSettings.get_setting("performance/max_enemies", 100)

func check_projectile_limit() -> bool:
    return projectile_count < ProjectSettings.get_setting("performance/max_projectiles", 60)

func increment_enemy_count():
    enemy_count += 1

func decrement_enemy_count():
    enemy_count = max(0, enemy_count - 1)

func increment_projectile_count():
    projectile_count += 1

func decrement_projectile_count():
    projectile_count = max(0, projectile_count - 1)

func cleanup_old_objects():
    # Clean up old projectiles and particles
    var projectiles = get_tree().get_nodes_in_group("projectiles")
    if projectiles.size() > ProjectSettings.get_setting("performance/max_projectiles", 60):
        # Remove oldest projectiles
        projectiles.sort_custom(_sort_by_age)
        var to_remove = projectiles.size() - ProjectSettings.get_setting("performance/max_projectiles", 60)
        for i in range(to_remove):
            projectiles[i].queue_free()

func _sort_by_age(a, b):
    # Sort by creation time (simplified)
    return a.get_instance_id() < b.get_instance_id()
