extends Node

class_name EnemySpawner

static func create_enemy(enemy_type: String, position: Vector2, path: Array) -> Node2D:
    var enemy_scene = preload("res://scenes/enemies/BaseEnemy.tscn")
    var enemy = enemy_scene.instantiate()
    enemy.setup(enemy_type)
    enemy.position = position
    enemy.path_points = path
    return enemy

static func spawn_wave(wave_data: Dictionary, spawn_position: Vector2, path: Array) -> Array:
    var enemies = []
    for enemy_type in wave_data:
        var count = wave_data[enemy_type]
        for i in range(count):
            var enemy = create_enemy(enemy_type, spawn_position, path)
            enemies.append(enemy)
    return enemies
