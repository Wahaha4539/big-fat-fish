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
var special_cooldown: float = 0
var max_hp: float = 30
var sprite_texture: Texture2D = null
var walk_sets: Dictionary = {}
var walk_scales: Dictionary = {}
var walk_view: String = ""
var walk_t: float = 0.0
var walk_idx: int = 0
var _facing_dir: Vector2 = Vector2.RIGHT

func _ready():
    setup(enemy_type)

func setup(type: String):
    enemy_type = type
    enemy_data = GameData.get_enemy_data(enemy_type)
    max_hp = enemy_data.hp * pow(1.35, Global.get_level_chapter(Global.current_level) - 1) * GameData.get_enemy_hp_multiplier(Global.current_level, Global.current_wave)
    current_hp = max_hp
    speed = enemy_data.speed * pow(1.03, Global.get_level_chapter(Global.current_level) - 1)
    var tex_path = "res://assets/art/sprites/enemies/" + enemy_type + ".png"
    if FileAccess.file_exists(tex_path):
        sprite_texture = load(tex_path)
        var spr = get_node_or_null("Sprite")
        if spr != null:
            spr.texture = sprite_texture
            var s = 44.0 / max(sprite_texture.get_width(), sprite_texture.get_height())
            spr.scale = Vector2(s, s)
    # Walk animation frames (video-extracted, per view) take precedence over the static sprite
    walk_sets.clear()
    walk_scales.clear()
    walk_view = ""
    var view_suffixes = {"side": "_walk", "front": "_walk_front", "back": "_walk_back"}
    for view in view_suffixes:
        var frames: Array = []
        for i in range(16):
            var fp = "res://assets/art/sprites/enemies/" + enemy_type + view_suffixes[view] + "/frame_" + str(i) + ".png"
            if FileAccess.file_exists(fp):
                frames.append(load(fp))
            else:
                break
        if frames.size() >= 4:
            walk_sets[view] = frames
            walk_scales[view] = 44.0 / max(frames[0].get_width(), frames[0].get_height())
    if walk_sets.size() > 0:
        var first_view = "side" if walk_sets.has("side") else walk_sets.keys()[0]
        walk_view = first_view
        walk_idx = 0
        var spr2 = get_node_or_null("Sprite")
        if spr2 != null:
            spr2.texture = walk_sets[first_view][0]
            var sc = walk_scales[first_view]
            spr2.scale = Vector2(sc, sc)
    
    # Setup health bar
    var hb = get_node_or_null("HealthBar")
    if hb:
        hb.max_value = max_hp
        hb.value = current_hp
        hb.visible = false  # Only show when damaged
    
    add_to_group("enemies")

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
    
    # Move along path
    if path_points.size() > path_index:
        var target_point = path_points[path_index]
        var direction = (target_point - position).normalized()
        var movement = direction * speed * slow_multiplier * 64 * delta  # Convert to pixels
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

func _use_special_ability():
    match enemy_data.get("special", ""):
        "mirror":
            # Mirror mullet: create decoy
            if randf() < 0.2:  # 20% chance per shot to be misidentified
                var decoy = duplicate()
                decoy.position = position + Vector2(randf_range(-50, 50), randf_range(-50, 50))
                get_parent().add_child(decoy)
                
        "split":
            # Mold blob: split on death handled in take_damage
            pass
        
        "slow_aura":
            # Rate-Limit Snail: slow nearby towers
            if randf() < 0.1:  # Every 10 seconds roughly
                var towers = get_tree().get_nodes_in_group("towers")
                for tower in towers:
                    if position.distance_to(tower.position) < 2.5 * 64:
                        tower.apply_buff("slow_aura", 0.8)  # 20% slower
        
        "damage_swap":
            # Persona Loader Squid: swap tower damage types
            if randf() < 0.08:  # Every 12 seconds roughly
                var towers = get_tree().get_nodes_in_group("towers")
                if towers.size() > 0:
                    var tower = towers[randi() % towers.size()]
                    tower.apply_buff("damage_swap", 0.5)  # 50% damage reduction
    
    special_cooldown = randf_range(10, 15)  # Random cooldown

func take_damage(damage: float):
    current_hp -= damage
    health_bar.value = current_hp
    
    # Show health bar when damaged
    if not health_bar.visible:
        health_bar.visible = true
    
    if current_hp <= 0:
        _die()
        return true
    
    return false

func apply_slow(amount: float, duration: float):
    slow_multiplier = 1.0 - amount
    slow_duration = duration

func _die():
    # Grant reward
    var reward = enemy_data.reward
    var chapter_mult = 1.0 + (Global.get_level_chapter(Global.current_level) - 1) * 0.2
    Global.set_rice(Global.rice + int(reward * chapter_mult))
    
    # Handle special death effects
    if enemy_data.get("special") == "split":
        # Spawn mini blobs
        for i in range(2):
            var mini = duplicate()
            mini.current_hp = 8
            mini.speed = speed * 1.2
            mini.position = position + Vector2(randf_range(-20, 20), randf_range(-20, 20))
            get_parent().add_child(mini)
    
    queue_free()

func _reach_end():
    Global.emit_signal("enemy_leaked", {
        "type": enemy_type,
        "leak": enemy_data.leak
    })
    queue_free()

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
