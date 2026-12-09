extends Node2D

@onready var sprite = $Sprite
@onready var health_bar = $HealthBar

const FX_DIR: String = "res://assets/art/unified/shared/fx/"
const ENEMY_PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/EnemyProjectile.tscn")
const RANGED_ATTACK_VISUALS := {
	"comment_spammer_gull": {"projectile": "projectile_note.png", "hit_fx": "fx_hit_star.png"},
	"persona_loader_squid": {"projectile": "projectile_sardine.png", "hit_fx": "fx_hit_star.png"}
}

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
var attack_frames: Array = []
var attack_active: bool = false
var attack_target: Node2D = null
var attack_cooldown: float = 0.0
var attack_frame: int = 0
var attack_frame_t: float = 0.0
var strike_resolved: bool = false
var attack_damage: float = 0.0
var attack_interval: float = 0.0
var attack_range: float = 170.0
var attack_projectile_texture: String = ""
var attack_hit_fx: String = "fx_hit_star.png"
var _shell_broken: bool = false
var _boss_shards_fired: bool = false
var _phase_two: bool = false
var _shard_timer: float = 0.0
var _spoil_timer: float = 0.0
var _hire_timer: float = 0.0
var _eat_timer: float = 0.0
var _aura_timer: float = 0.0
var _rice_eaten: int = 0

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

    var asset: Dictionary = GameData.get_unified_enemy_asset(enemy_type)
    var tex_path: String = "res://assets/art/unified/" + str(asset.get("static", ""))
    if not _texture_cache.has(enemy_type) and ResourceLoader.exists(tex_path):
        _texture_cache[enemy_type] = load(tex_path)
    sprite_texture = _texture_cache.get(enemy_type, null)
    if sprite_texture != null and sprite != null:
        sprite.texture = sprite_texture
        var target_height: float = 140.0 if enemy_type.begins_with("boss_") else 78.0
        var s: float = target_height / max(sprite_texture.get_height(), 1)
        sprite.scale = Vector2(s, s)

    _load_walk_sets()
    if walk_sets.size() > 0 and sprite != null:
        walk_view = "side"
        sprite.texture = walk_sets["side"][0]
        sprite.scale = Vector2(float(walk_scales["side"]), float(walk_scales["side"]))

    attack_frames.clear()
    attack_active = false
    attack_target = null
    attack_cooldown = 0.0
    attack_frame = 0
    attack_frame_t = 0.0
    strike_resolved = false
    _shell_broken = false
    _boss_shards_fired = false
    _phase_two = false
    _shard_timer = 0.0
    _spoil_timer = 0.0
    _hire_timer = 0.0
    _eat_timer = 0.0
    _aura_timer = 0.0
    _rice_eaten = 0
    attack_projectile_texture = ""
    attack_hit_fx = "fx_hit_star.png"
    var attack_asset: String = "res://assets/art/unified/" + str(asset.get("attack", ""))
    if ResourceLoader.exists(attack_asset):
        var attack_resource := load(attack_asset) as SpriteFrames
        var anim_name: String = _pick_animation(attack_resource, "attack")
        if attack_resource != null and not anim_name.is_empty():
            for i in range(attack_resource.get_frame_count(anim_name)):
                attack_frames.append(attack_resource.get_frame_texture(anim_name, i))
    _configure_attack_stats()

    if health_bar != null:
        health_bar.max_value = max_hp
        health_bar.value = current_hp
        health_bar.visible = false
    add_to_group("enemies")

func _load_walk_sets() -> void:
    if not _walk_cache.has(enemy_type):
        var cached_sets: Dictionary = {}
        var cached_scales: Dictionary = {}
        var asset: Dictionary = GameData.get_unified_enemy_asset(enemy_type)
        var walk_path: String = "res://assets/art/unified/" + str(asset.get("walk", ""))
        if ResourceLoader.exists(walk_path):
            var frames_resource := load(walk_path) as SpriteFrames
            var anim_name: String = _pick_animation(frames_resource, "walk")
            if frames_resource != null and not anim_name.is_empty():
                var frames: Array = []
                for i in range(frames_resource.get_frame_count(anim_name)):
                    frames.append(frames_resource.get_frame_texture(anim_name, i))
                if not frames.is_empty():
                    cached_sets["side"] = frames
                    var target_height: float = 140.0 if enemy_type.begins_with("boss_") else 78.0
                    cached_scales["side"] = target_height / max(float(frames[0].get_height()), 1.0)
        _walk_cache[enemy_type] = cached_sets
        _walk_scale_cache[enemy_type] = cached_scales
    walk_sets = _walk_cache[enemy_type]
    walk_scales = _walk_scale_cache[enemy_type]

func _pick_animation(frames: SpriteFrames, preferred: String) -> String:
    if frames == null:
        return ""
    if frames.has_animation(preferred):
        return preferred
    if frames.has_animation("default"):
        return "default"
    var names: PackedStringArray = frames.get_animation_names()
    return str(names[0]) if names.size() > 0 else ""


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
    
    # Unified assets use one top-down view; horizontal flip follows movement.
    if walk_sets.size() > 0 and sprite != null:
        var frames_now: Array = walk_sets["side"]
        walk_t += delta
        if walk_t >= 0.125:
            walk_t = 0.0
            walk_idx = (walk_idx + 1) % frames_now.size()
            sprite.texture = frames_now[walk_idx]
        sprite.flip_h = _facing_dir.x < 0.0
    
    # Enemy attack state runs independently from movement and special abilities.
    _process_enemy_attack(delta)
    _process_snail_aura(delta)
    _process_boss_mechanics(delta)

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

func _configure_attack_stats() -> void:
    attack_damage = 0.0
    attack_interval = 0.0
    attack_range = 170.0
    match enemy_type:
        "rice_thief_crab":
            attack_damage = 4.0; attack_interval = 2.0
        "mirror_mullet":
            attack_damage = 5.0; attack_interval = 2.5
        "mold_blob":
            attack_damage = 6.0; attack_interval = 3.0
        "persona_loader_squid":
            attack_damage = 3.0; attack_interval = 4.0; attack_range = 256.0
        "clock_out_clam":
            attack_damage = 8.0; attack_interval = 3.5
        "comment_spammer_gull":
            attack_damage = 4.0; attack_interval = 1.8; attack_range = 256.0
        "overtime_lobster":
            attack_damage = 5.0; attack_interval = 3.0
        "boss_1":
            attack_damage = 10.0; attack_interval = 3.0; attack_range = 200.0
        "boss_2":
            attack_damage = 10.0; attack_interval = 3.5; attack_range = 200.0
        "boss_3":
            attack_damage = 18.0; attack_interval = 4.0; attack_range = 200.0
        "boss_4":
            attack_damage = 15.0; attack_interval = 3.0; attack_range = 200.0
        "boss_5":
            attack_damage = 12.0; attack_interval = 4.0; attack_range = 9999.0
        "boss_6":
            attack_damage = 22.0; attack_interval = 4.0; attack_range = 200.0
    var visuals: Dictionary = RANGED_ATTACK_VISUALS.get(enemy_type, {})
    attack_projectile_texture = str(visuals.get("projectile", ""))
    attack_hit_fx = str(visuals.get("hit_fx", "fx_hit_star.png"))

func _process_enemy_attack(delta: float) -> void:
    if attack_damage <= 0.0 or attack_frames.is_empty():
        return
    attack_cooldown = max(0.0, attack_cooldown - delta)
    if attack_active:
        attack_frame_t += delta
        if attack_frame_t >= 1.0 / 7.0:
            attack_frame_t = 0.0
            attack_frame += 1
            if attack_frame < attack_frames.size() and sprite != null:
                sprite.texture = attack_frames[attack_frame]
            if attack_frame == 3 and not strike_resolved:
                strike_resolved = true
                _resolve_enemy_attack()
            if attack_frame >= attack_frames.size():
                attack_active = false
                attack_cooldown = attack_interval
                attack_frame = 0
                if sprite != null and walk_sets.has("side"):
                    sprite.texture = walk_sets["side"][walk_idx]
        return
    if attack_cooldown > 0.0:
        return
    attack_target = _select_attack_target()
    if attack_target == null:
        return
    attack_active = true
    strike_resolved = false
    attack_frame = 0
    attack_frame_t = 0.0
    if sprite != null:
        sprite.texture = attack_frames[0]
        sprite.flip_h = attack_target.global_position.x < global_position.x

func _select_attack_target() -> Node2D:
    if enemy_type == "boss_5":
        # Kraken tentacles/ink strike random towers anywhere on the field.
        var candidates: Array[Node2D] = []
        for tower in PerformanceOptimizer.get_active_towers():
            if tower != null and is_instance_valid(tower) and tower.visible and tower.get("is_disabled") != true:
                candidates.append(tower)
        if candidates.is_empty():
            return null
        return candidates[randi() % candidates.size()]
    var best: Node2D = null
    var best_priority: int = 99
    var best_distance := INF
    var lamps_only: bool = enemy_type == "comment_spammer_gull"
    for tower in PerformanceOptimizer.get_active_towers():
        if tower == null or not is_instance_valid(tower):
            continue
        if not tower.visible or tower.get("is_disabled") == true:
            continue
        var tower_type: String = str(tower.get("tower_type"))
        if lamps_only and tower_type != "anglerfish_lamp":
            continue
        var distance: float = global_position.distance_to(tower.global_position)
        if distance > attack_range:
            continue
        var priority: int = _tower_attack_priority(tower)
        if priority < best_priority or (priority == best_priority and distance < best_distance):
            best = tower
            best_priority = priority
            best_distance = distance
    if best != null:
        return best
    if lamps_only:
        return null
    var pot: Node2D = _get_pot_target()
    if pot != null and global_position.distance_to(pot.global_position) <= attack_range + 32.0:
        return pot
    return null

func _tower_attack_priority(tower: Node2D) -> int:
    var tower_type: String = str(tower.get("tower_type"))
    if tower_type == "bait_rice_bowl":
        return 0
    if tower_type == "anglerfish_lamp" or tower.get("revealed") == true:
        return 1
    return 2

func _get_pot_target() -> Node2D:
    var scene := get_tree().current_scene
    if scene == null:
        return null
    var pot := scene.get_node_or_null("PotTarget")
    if pot is Node2D:
        return pot as Node2D
    return null

func _resolve_enemy_attack() -> void:
    if attack_target == null or not is_instance_valid(attack_target):
        return
    if attack_target == _get_pot_target():
        # Lowest-priority fallback: the cooker bite uses the existing leak path.
        _reach_end()
        return
    if not attack_projectile_texture.is_empty():
        _spawn_enemy_projectile(attack_target)
        return
    if attack_target.has_method("take_damage"):
        attack_target.take_damage(attack_damage)
    if enemy_type == "boss_2":
        _eel_consume_rice()
    if enemy_type == "boss_5" and _phase_two and attack_target.has_method("apply_confusion"):
        attack_target.apply_confusion(3.0)
    _play_attack_fx("fx_slash.png", attack_target.global_position, 0.8, 0.22)

func _spawn_enemy_projectile(target_node: Node2D) -> void:
    var projectile: Node2D = ENEMY_PROJECTILE_SCENE.instantiate()
    _projectile_parent().add_child(projectile)
    projectile.setup(global_position + Vector2(0, -18), target_node, attack_damage,
        attack_projectile_texture, attack_hit_fx)

func _projectile_parent() -> Node:
    var scene := get_tree().current_scene
    if scene != null:
        var container := scene.get_node_or_null("ProjectilesContainer")
        if container != null:
            return container
    return get_parent()

func _play_attack_fx(texture_name: String, at: Vector2, scale_value: float = 1.0, duration: float = 0.3) -> void:
    var path: String = FX_DIR + texture_name
    if not ResourceLoader.exists(path):
        return
    var fx := Sprite2D.new()
    fx.texture = load(path)
    fx.global_position = at
    fx.scale = Vector2(scale_value, scale_value)
    _projectile_parent().add_child(fx)
    var tween := fx.create_tween()
    tween.tween_property(fx, "modulate:a", 0.0, duration)
    tween.tween_callback(fx.queue_free)

func apply_stun(duration: float) -> void:
    slow_multiplier = 0.0
    slow_duration = max(slow_duration, duration)
    attack_active = false
    attack_target = null
    attack_cooldown = attack_interval
    if sprite != null and walk_sets.has("side"):
        sprite.texture = walk_sets["side"][walk_idx]

func _process_snail_aura(delta: float) -> void:
    # Rate-Limit Snail aura: towers within 192px fire 30% slower.
    # (Radius raised 128 -> 192 by Sato 2026-12-10: fixed slots sit
    # >=144px from the path, so 128px could never reach any tower.)
    # Refreshed every 0.5s; the buff itself lasts 0.6s, so leaving the
    # radius (or the snail dying) restores full speed. Same buff id for
    # every snail, so multiple auras never stack.
    if enemy_data.get("special", "") != "slow_aura":
        return
    _aura_timer -= delta
    if _aura_timer > 0.0:
        return
    _aura_timer = 0.5
    for tower in PerformanceOptimizer.get_active_towers():
        if tower == null or not is_instance_valid(tower) or not tower.visible:
            continue
        if tower.get("is_disabled") == true:
            continue
        if global_position.distance_to(tower.global_position) <= 192.0 and tower.has_method("apply_aura"):
            tower.apply_aura("slow_aura", 1.0 / 0.7, 0.6)

func _process_boss_mechanics(delta: float) -> void:
    match enemy_type:
        "boss_1":
            if _phase_two:
                _shard_timer -= delta
                if _shard_timer <= 0.0:
                    _shard_timer = 4.0
                    _spawn_boss_shards()
        "boss_3":
            _spoil_timer += delta
            if _spoil_timer >= 20.0:
                _spoil_timer = 0.0
                _mold_king_spoil()
        "boss_4":
            _hire_timer += delta
            if _hire_timer >= 15.0:
                _hire_timer = 0.0
                _contractor_hire_away()
        "boss_6":
            _eat_timer += delta
            while _eat_timer >= 1.0:
                _eat_timer -= 1.0
                if Global.rice > 0:
                    Global.set_rice(max(0, Global.rice - 3))

func _eel_consume_rice() -> void:
    # Bottomless Bowl Eel: each landed bite eats 3 rice from stock;
    # every 10 rice eaten adds +1 bite damage.
    var eaten: int = min(3, Global.rice)
    if eaten > 0:
        Global.set_rice(Global.rice - eaten)
        _rice_eaten += eaten
        attack_damage = 10.0 + float(_rice_eaten / 10)

func _mold_king_spoil() -> void:
    # Fridge Mold King: spoils ALL stored leftovers, spawns 2 mold blobs.
    Global.leftover_storage.clear()
    for i in range(2):
        var blob: Node2D = PerformanceOptimizer.acquire_enemy(get_parent())
        blob.setup("mold_blob")
        blob.path_points = path_points.duplicate()
        blob.path_index = path_index
        blob.position = _project_onto_segment(position, blob.path_points, blob.path_index)
    _play_attack_fx("fx_splash.png", global_position, 0.9, 0.35)

func _contractor_hire_away() -> void:
    # Outsourcing Contractor: hires away the helper fish of up to 2
    # nearest office towers for 15s (their helper shots stop).
    var offices: Array = []
    for tower in PerformanceOptimizer.get_active_towers():
        if tower != null and is_instance_valid(tower) and tower.visible and tower.get("is_disabled") != true and str(tower.get("tower_type")) == "outsource_fish_office":
            offices.append(tower)
    offices.sort_custom(func(a, b): return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
    var count: int = min(2, offices.size())
    for i in range(count):
        if offices[i].has_method("apply_helpers_away"):
            offices[i].apply_helpers_away(15.0)
    if count > 0:
        _play_attack_fx("fx_hit_star.png", global_position, 0.9, 0.3)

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
            # Rate-Limit Snail: continuous aura handled in _process_snail_aura.
            pass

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
    _check_phase_change()

    # Show health bar when damaged
    if not health_bar.visible:
        health_bar.visible = true

    if current_hp <= 0:
        _die()
        return true

    return false

func _check_phase_change() -> void:
    if enemy_type == "overtime_lobster" and not _shell_broken and current_hp <= max_hp * 0.5:
        _shell_broken = true
        attack_damage = 12.0
        attack_interval = 2.0
        attack_cooldown = min(attack_cooldown, 1.0)
        _play_attack_fx("fx_splash.png", global_position, 0.7, 0.35)
    if enemy_type == "boss_1" and not _phase_two and current_hp <= max_hp * 0.5:
        # Magic Mirror phase 2: melee stops, glass shards every 4s instead.
        _phase_two = true
        attack_damage = 0.0
        attack_active = false
        attack_target = null
        _shard_timer = 2.0
        _play_attack_fx("fx_splash.png", global_position, 0.7, 0.35)
    if enemy_type == "boss_5" and not _phase_two and current_hp <= max_hp * 0.5:
        # Kraken phase 2: ink blast, heavier hits plus confusion.
        _phase_two = true
        attack_damage = 20.0
        attack_interval = 5.0
        attack_cooldown = min(attack_cooldown, 1.0)
        _play_attack_fx("fx_splash.png", global_position, 0.9, 0.35)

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
    var chapter = Global.get_level_chapter(Global.current_level)
    var scaled_reward = GameBalance.get_scaled_reward(reward, chapter)
    Global.set_rice(Global.rice + scaled_reward)
    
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

func _spawn_boss_shards() -> void:
    var targets: Array[Node2D] = []
    for tower in PerformanceOptimizer.get_active_towers():
        if tower != null and is_instance_valid(tower) and tower.visible and tower.get("is_disabled") != true:
            targets.append(tower)
    targets.shuffle()
    var count: int = min(3, targets.size())
    for i in range(count):
        var projectile: Node2D = ENEMY_PROJECTILE_SCENE.instantiate()
        _projectile_parent().add_child(projectile)
        projectile.setup(global_position + Vector2(0, -24), targets[i], 8.0,
            "projectile_paper.png", "fx_hit_star.png", 520.0)

func _release_to_pool() -> void:
    PerformanceOptimizer.release_enemy(self)

func _reach_end():
    Global.emit_signal("enemy_leaked", {
        "type": enemy_type,
        "leak": enemy_data.leak
    })
    _release_to_pool()

func _draw():
    # ContactShadow child owns the unit shadow.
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
