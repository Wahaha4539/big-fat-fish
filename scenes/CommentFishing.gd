extends Node2D

@onready var map = $Map
@onready var bait_container = $BaitContainer
@onready var score_label = $ScoreLabel
@onready var timer_label = $TimerLabel

var score: int = 0
var wave_timer: Timer = Timer.new()
var current_wave: int = 1
var max_waves: int = 5
var bait_cooldown: float = 0

func _ready():
    wave_timer.wait_time = 30.0  # 30 seconds per wave
    wave_timer.connect("timeout", Callable(self, "_on_wave_timeout"))
    add_child(wave_timer)
    wave_timer.start()
    
    # Generate daily seed
    var today = Time.get_date_dict_from_system()
    var seed_str = "%d-%d-%d" % [today.year, today.month, today.day]
    seed(seed_str.hash())
    
    update_display()

func _process(delta):
    if Global.game_paused:
        return
    
    bait_cooldown = max(0, bait_cooldown - delta)
    
    if Input.is_action_just_pressed("ability_1") and bait_cooldown <= 0:
        place_bait(get_global_mouse_position())
        bait_cooldown = 5.0
    
    update_timer_display()

func update_timer_display():
    var time_left = wave_timer.time_left
    timer_label.text = "第 %d/%d 波 - 时间：%.1f 秒" % [current_wave, max_waves, time_left]

func place_bait(position: Vector2):
    var bait = preload("res://scenes/BaitRice.tscn").instantiate()
    bait.position = position
    bait_container.add_child(bait)
    
    # Check for nearby clone floods
    var enemies = get_tree().get_nodes_in_group("enemies")
    for enemy in enemies:
        if enemy.enemy_type == "clone_flood":
            if enemy.position.distance_to(position) < 100:
                score += 1
                enemy.queue_free()
                update_display()

func update_display():
    score_label.text = "分数：%d" % score

func _on_wave_timeout():
    current_wave += 1
    
    if current_wave > max_waves:
        _end_game()
    else:
        # Spawn more clone floods
        spawn_clone_floods(10 + current_wave * 5)
        wave_timer.start()

func spawn_clone_floods(count: int):
    for i in range(count):
        var enemy = preload("res://scenes/enemies/BaseEnemy.tscn").instantiate()
        enemy.setup("clone_flood")
        enemy.position = Vector2(
            randf_range(100, get_viewport().size.x - 100),
            randf_range(100, get_viewport().size.y - 100)
        )
        add_child(enemy)

func _end_game():
    # Save best score
    var config = ConfigFile.new()
    var best_score = config.get_value("comment_fishing", "best_score", 0)
    
    if score > best_score:
        config.set_value("comment_fishing", "best_score", score)
        config.save("user://comment_fishing.cfg")
    
    get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
