extends Node2D

@onready var spawn_timer = $SpawnTimer

var current_wave_data: Dictionary = {}
var enemies_to_spawn: Array = []
var spawn_index: int = 0
var is_spawning: bool = false
var lane_cursor: int = 0

func start_spawn(wave_data: Dictionary):
    current_wave_data = wave_data
    enemies_to_spawn = []
    spawn_index = 0
    is_spawning = true
    
    # Convert wave data to spawn queue
    for enemy_type in wave_data:
        var count = wave_data[enemy_type]
        for i in range(count):
            enemies_to_spawn.append(enemy_type)
    
    # Start spawning
    spawn_timer.start()
    _spawn_next_enemy()

func _spawn_next_enemy():
    if spawn_index >= enemies_to_spawn.size():
        is_spawning = false
        spawn_timer.stop()
        get_parent()._on_wave_completed()
        return
    
    var enemy_type = enemies_to_spawn[spawn_index]
    spawn_index += 1
    
    # Spawn on lanes round-robin so multi-lane maps actually split the attack
    var spawn_pos = Vector2.ZERO
    var paths = get_parent().map.get_paths()
    var lane: Array = []
    if paths.size() > 0:
        lane = paths[lane_cursor % paths.size()]
        lane_cursor += 1
    if lane.size() > 0:
        spawn_pos = lane[0] * 64 + Vector2(32, 32)  # Center of tile

    # Acquire and reset a reusable enemy instance.
    var enemy: Node2D = PerformanceOptimizer.acquire_enemy(get_parent().enemy_container)
    enemy.setup(enemy_type)
    enemy.position = spawn_pos

    # Set path
    enemy.path_points = _convert_path_to_pixels(lane)
    if not get_parent().enemies.has(enemy):
        get_parent().enemies.append(enemy)

func _convert_path_to_pixels(path: Array) -> Array:
    var pixel_path = []
    for point in path:
        pixel_path.append(point * 64 + Vector2(32, 32))
    return pixel_path

func _on_spawn_timer_timeout():
    _spawn_next_enemy()
