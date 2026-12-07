extends Node

signal mold_spawned(count: int)
signal enemy_leaked(enemy_data: Dictionary)
signal wave_completed(wave_num: int)
signal rice_changed(rice: int)
signal bowls_changed(bowls: int)
signal ability_used(ability_id: String)

# Game state
var current_level: int = 1
var current_wave: int = 1
var rice: int = 150
var bowls: int = 20
var game_paused: bool = false
var game_speed: float = 1.0
var is_in_game: bool = false
var leftover_batches: Array = []
var current_leftover_ttl: int = 3
var unlocked_levels: Dictionary = {}
var stars: Dictionary = {}
var meal_tickets: int = 0
var talents: Dictionary = {}

# Save/load
const SAVE_PATH = "user://save.cfg"

func _ready():
    load_game()

func save_game():
    var config = ConfigFile.new()
    
    # Save unlocked levels and stars
    for level in unlocked_levels:
        config.set_value("progress", "level_" + str(level), unlocked_levels[level])
    
    for level in stars:
        config.set_value("stars", "level_" + str(level), stars[level])
    
    config.set_value("player", "meal_tickets", meal_tickets)
    
    # Save talents
    for talent in talents:
        config.set_value("talents", talent, talents[talent])
    
    config.save(SAVE_PATH)

func load_game():
    var config = ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        # First play - unlock level 1
        unlocked_levels[1] = true
        save_game()
        return
    
    # Load unlocked levels
    for section in config.get_sections():
        if section == "progress":
            for key in config.get_section_keys(section):
                var level = int(key.replace("level_", ""))
                unlocked_levels[level] = config.get_value(section, key)
        elif section == "stars":
            for key in config.get_section_keys(section):
                var level = int(key.replace("level_", ""))
                stars[level] = config.get_value(section, key)
        elif section == "player":
            meal_tickets = config.get_value(section, "meal_tickets", 0)
        elif section == "talents":
            for key in config.get_section_keys(section):
                talents[key] = config.get_value(section, key)

func set_rice(value: int):
    rice = value
    emit_signal("rice_changed", rice)
    save_game()

func set_bowls(value: int):
    bowls = value
    emit_signal("bowls_changed", bowls)
    save_game()

func add_leftover_batch(amount: int):
    leftover_batches.append({
        "amount": amount,
        "ttl": current_leftover_ttl
    })

func update_leftovers():
    for i in range(leftover_batches.size() - 1, -1, -1):
        leftover_batches[i].ttl -= 1
        if leftover_batches[i].ttl <= 0:
            # Spawn mold blob
            var batch = leftover_batches.pop_at(i)
            emit_signal("mold_spawned", batch.amount / 10)  # Simplified spawn rate

func get_total_leftovers() -> int:
    var total = 0
    for batch in leftover_batches:
        total += batch.amount
    return total

static func get_level_chapter(level: int) -> int:
    return int(ceil(float(level) / 8.0))

static func get_level_in_chapter(level: int) -> int:
    var chapter = get_level_chapter(level)
    return level - ((chapter - 1) * 8)

static func get_chapter_name(chapter: int) -> String:
    match chapter:
        1: return "镜子浅滩"
        2: return "稻田礁"
        3: return "剩饭冰箱沟"
        4: return "外包海带办公室"
        5: return "评论区溪流"
        6: return "无底上下文"
        _: return "未知章节"
