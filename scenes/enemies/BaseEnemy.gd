extends Node2D

@onready var sprite = $Sprite
@onready var health_bar = $HealthBar

@export var enemy_type: String = "rice_thief_crab"
@export var current_hp: float = 30
@export var speed: float = 0.9
@export var path_index: int = 0

var enemy_data: Dictionary = {}
var path_points: Array = []
var slow_multiplier: float = 1.0
var slow_duration: float = 0
var burn_dps: float = 0.0
var burn_duration: float = 0.0
var revealed: bool = false
var reveal_damage_bonus: float = 0.0
var special_cooldown: float = 0
var max_hp: float = 30
var _death_processed: bool = false
var sprite_texture: Texture2D = null
var walk_sets: Dictionary = {}
var walk_scales: Dictionary = {}
var walk_view: String = ""
var walk_t: float = 0.0
var walk_idx: int = 0
var _facing_dir: Vector2 = Vector2.RIGHT

static var _texture_cache: Dictionary = {}
static var _walk_cache: Dictionary = {}
static var _walk_scale_cache: Dictionary = {}

func _ready():
    setup(enemy_type)

func setup(type: String):
    enemy_type = type
    enemy_data = GameData.get_enemy_data(enemy_type)
    max_hp = enemy_data.hp * pow(1.35, Global.get_level_chapter(Global.current_level) - 1) * GameData.get_enemy_hp_multiplier(Global.current_level, Global.current_wave)
    current_hp = max_hp
    speed = enemy_data.speed * pow(1.03, Global.get_level_chapter(Global.current_level) - 1)
    path_index = 0
    path_points = []
    slow_multiplier = 1.0
    slow_duration = 0.0
    burn_dps = 0.0
    burn_duration = 0.0
    revealed = false
    reveal_damage_bonus = 0.0
    special_cooldown = 0.0
    _death_processed = false
    walk_t = 0.0
    walk_idx = 0
    _facing_dir = Vector2.RIGHT
    visible = true
    process_mode = Node.PROCESS_MODE_INHERIT

    var tex_path: String = "res://assets/art/sprites/enemies/" + enemy_type + ".png"
    if not _texture_cache.has(enemy_type) and FileAccess.file_exists(tex_path):
        _texture_cache[enemy_type] = load(tex_path)
    sprite_texture = _texture_cache.get(enemy_type, null)
    if sprite_texture != null and sprite != null:
        sprite.texture = sprite_texture
        var s: float = 44.0 / max(sprite_texture.get_width(), sprite_texture.get_height())
        sprite.scale = Vector2(s, s)

    _load_walk_sets()
    if walk_sets.size() > 0:
        var first_view: String = "side" if walk_sets.has("side") else str(walk_sets.keys()[0])
        walk_view = first_view
        if sprite != null:
            sprite.texture = walk_sets[first_view][0]
            var sc: float = float(walk_scales[first_view])
            sprite.scale = Vector2(sc, sc)

    if health_bar != null:
        health_bar.max_value = max_hp
        health_bar.value = current_hp
        health_bar.visible = false
    add_to_group("enemies")

func _load_walk_sets() -> void:
    if not _walk_cache.has(enemy_type):
        var cached_sets: Dictionary = {}
        var cached_scales: Dictionary = {}
        var view_suffixes: Dictionary = {"side": "_walk", "front": "_walk_front", "back": "_walk_back"}
        for view in view_suffixes:
            var frames: Array = []
            for i in range(16):
                var fp: String = "res://assets/art/sprites/enemies/" + enemy_type + str(view_suffixes[view]) + "/frame_" + str(i) + ".png"
                if FileAccess.file_exists(fp):
                    frames.append(load(fp))
                else:
                    break
            if frames.size() >= 4:
                cached_sets[view] = frames
                cached_scales[view] = 44.0 / max(frames[0].get_width(), frames[0].get_height())
        _walk_cache[enemy_type] = cached_sets
        _walk_scale_cache[enemy_type] = cached_scales
    walk_sets = _walk_cache[enemy_type]
    walk_scales = _walk_scale_cache[enemy_type]


func _process(delta):
    if Global.game_paused:
        return
    
    # Update slow duration
    if slow_duration > 0:
        slow_duration -= delta
        if slow_duration <= 0:
            slow_multiplier = 1.0
    
    # Update special cooldown
    if special_cooldown > 0:
        special_cooldown -= delta

    # Apply damage over time for the remaining active burn duration.
    if burn_duration > 0 and burn_dps > 0:
        var burn_tick_duration: float = min(delta, burn_duration)
        burn_duration -= delta
        if take_damage(burn_dps * burn_tick_duration):
            return
        if burn_duration <= 0:
            burn_dps = 0.0

    # Move along path. Correct any lateral drift before calculating direction so
    # enemies stay on the route center line instead of cutting across corners.
    _snap_to_current_segment()
    if path_points.size() > path_index:
        var target_point: Vector2 = path_points[path_index]
        var direction: Vector2 = (target_point - position).normalized()
        var movement: Vector2 = direction * speed * slow_multiplier * 64 * delta  # Convert to pixels
        _facing_dir = direction

        position += movement

        if position.distance_to(target_point) < 5:
            path_index += 1
            
            # Reached end of path
            if path_index >= path_points.size():
                _reach_end()
                return
    
    # Walk animation (per-view sets, chosen by movement direction)
    if walk_sets.size() > 0 and sprite != null:
        var desired = walk_view
        if _facing_dir.y < -absf(_facing_dir.x) * 0.8:
            desired = "back"
        elif _facing_dir.y > absf(_facing_dir.x) * 0.8:
            desired = "front"
        elif absf(_facing_dir.x) > 0.1:
            desired = "side"
        if desired != walk_view and walk_sets.has(desired):
            walk_view = desired
            walk_idx = 0
            var sc2 = walk_scales[walk_view]
            sprite.scale = Vector2(sc2, sc2)
        var frames_now = walk_sets[walk_view]
        walk_t += delta
        if walk_t >= 0.11:
            walk_t = 0.0
            walk_idx = (walk_idx + 1) % 8
            sprite.texture = frames_now[walk_idx]
        sprite.flip_h = (walk_view == "side" and _facing_dir.x < 0.0)
    
    # Special ability
    if special_cooldown <= 0:
        _use_special_ability()

func _snap_to_current_segment() -> void:
    var projected: Vector2 = _project_onto_segment(position, path_points, path_index)
    if position.distance_to(projected) > 2.0:
        position = projected

func _project_onto_segment(point: Vector2, points: Array, index: int) -> Vector2:
    if points.size() < 2:
        return point
    var segment_index: int = 0
    if index > 0:
        segment_index = min(index - 1, points.size() - 2)
    var segment_start: Vector2 = points[segment_index]
    var segment_end: Vector2 = points[segment_index + 1]
    var segment: Vector2 = segment_end - segment_start
    var length_squared: float = segment.length_squared()
    if length_squared <= 0.0:
        return segment_start
    var progress: float = clamp((point - segment_start).dot(segment) / length_squared, 0.0, 1.0)
    return segment_start + segment * progress

func _use_special_ability():
    match enemy_data.get("special", ""):
        "mirror":
            # Mirror mullet: create decoy unless revealed by a lamp.
            if not revealed and randf() < 0.2:  # 20% chance per shot to be misidentified
                var decoy: Node2D = PerformanceOptimizer.acquire_enemy(get_parent())
                decoy.setup(enemy_type)
                decoy.path_points = path_points.duplicate()
                decoy.path_index = path_index
                decoy.position = _project_onto_segment(position, decoy.path_points, decoy.path_index)
                decoy.current_hp = current_hp
                
        "split":
            # Mold blob: split on death handled in take_damage
            pass
        
        "slow_aura":
            # Rate-Limit Snail: slow nearby towers
            if randf() < 0.1:  # Every 10 seconds roughly
                var towers: Array[Node2D] = PerformanceOptimizer.get_active_towers()
                for tower in towers:
                    if position.distance_to(tower.position) < 2.5 * 64:
                        tower.apply_buff("slow_aura", 0.8)  # 20% slower
        
        "damage_swap":
            # Persona Loader Squid: swap tower damage types
            if randf() < 0.08:  # Every 12 seconds roughly
                var towers: Array[Node2D] = PerformanceOptimizer.get_active_towers()
                if towers.size() > 0:
                    var tower = towers[randi() % towers.size()]
                    tower.apply_buff("damage_swap", 0.5)  # 50% damage reduction
    
    special_cooldown = randf_range(10, 15)  # Random cooldown

func take_damage(damage: float):
    if _death_processed:
        return true
    current_hp -= damage * _incoming_damage_factor() * (1.0 + reveal_damage_bonus if revealed else 1.0)
    health_bar.value = current_hp

    # Show health bar when damaged
    if not health_bar.visible:
        health_bar.visible = true

    if current_hp <= 0:
        _die()
        return true

    return false

func _incoming_damage_factor() -> float:
    if enemy_data.get("special", "") == "armored":
        return 0.70
    return 1.0

func apply_burn(dps: float, duration: float) -> void:
    burn_dps = max(burn_dps, dps)
    burn_duration = duration

func apply_slow(amount: float, duration: float):
    var current_amount: float = 1.0 - slow_multiplier
    if slow_duration > 0 and amount < current_amount:
        return
    slow_multiplier = clamp(1.0 - amount, 0.0, 1.0)
    slow_duration = max(slow_duration, duration) if amount == current_amount else duration

func _die():
    if _death_processed:
        return
    _death_processed = true
    # Grant reward
    var reward = enemy_data.reward
    var chapter_mult = 1.0 + (Global.get_level_chapter(Global.current_level) - 1) * 0.2
    Global.set_rice(Global.rice + int(reward * chapter_mult))
    
    # Handle special death effects
    if enemy_data.get("special") == "split":
        # Spawn mini blobs
        for i in range(2):
            var mini: Node2D = PerformanceOptimizer.acquire_enemy(get_parent())
            mini.setup(enemy_type)
            mini.current_hp = 8
            mini.speed = speed * 1.2
            mini.path_points = path_points.duplicate()
            mini.path_index = path_index
            mini.position = _project_onto_segment(position, mini.path_points, mini.path_index)

    _release_to_pool()

func _release_to_pool() -> void:
    PerformanceOptimizer.release_enemy(self)

func _reach_end():
    Global.emit_signal("enemy_leaked", {
        "type": enemy_type,
        "leak": enemy_data.leak
    })
    _release_to_pool()

func _draw():
    # Draw shadow ellipse
    var shadow_color = Color(0, 0, 0, 0.3)
    var shadow_size = Vector2(25, 10)
    draw_shadow_ellipse(position, shadow_size, shadow_color)
    
    # Draw enemy body (skipped when a sprite texture is used)
    if sprite_texture == null:
        var body_color = enemy_data.color
        var body_radius = 15.0
        draw_circle(Vector2.ZERO, body_radius, body_color)
        
        # Draw enemy icon
        var font = ThemeDB.fallback_font
        var icon_pos = Vector2(-10, -10)
        draw_string(font, icon_pos, enemy_data.icon, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)

func draw_shadow_ellipse(center: Vector2, size: Vector2, color: Color):
    var points = 32
    var point_array = PackedVector2Array()
    
    for i in range(points):
        var angle = 2 * PI * i / points
        point_array.append(center + Vector2(cos(angle) * size.x, sin(angle) * size.y))
    
    draw_polygon(point_array, PackedColorArray([color]))
