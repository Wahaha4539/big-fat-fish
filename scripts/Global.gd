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
var bowls: int = GameBalance.NORMAL_BOWLS
var game_paused: bool = false
var game_speed: float = 1.0
var is_in_game: bool = false
var leftover_batches: Array = []
var current_leftover_ttl: int = 3
var unlocked_levels: Dictionary = {}
var stars: Dictionary = {}
var meal_tickets: int = 0
var talents: Dictionary = {}

# 剩饭相关的新变量
var fridge_count: int = 0
var storage_capacity: int = 40  # 基础上限 40，每个冰箱 +10
var leftover_storage: Array = []  # 格式: {"amount": int, "ttl": int, "wave_created": int}
var rice_at_wave_start: int = 0  # 用于计算波净新增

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

# 剩饭机制相关函数

func update_fridge_count(count: int) -> void:
    fridge_count = count
    # 容量按任务书第 4 节：1 台 40、2 台 60、3 台及以上 80
    if count <= 1:
        storage_capacity = 40
    elif count == 2:
        storage_capacity = 60
    else:
        storage_capacity = 80

func record_wave_start_rice() -> void:
    rice_at_wave_start = rice

# 波次结束时存储剩饭
func store_leftovers_from_wave() -> void:
    if fridge_count <= 0:
        return
    
    # 计算本波净新增
    var wave_net_gain = rice - rice_at_wave_start
    if wave_net_gain <= 0:
        return
    
    # 净新增的 25% 转为剩饭
    var leftover_amount = int(wave_net_gain * 0.25)
    if leftover_amount <= 0:
        return
    
    # 检查存储容量
    var current_total = get_total_leftovers()
    var available_space = storage_capacity - current_total
    
    if available_space > 0:
        var actual_store = min(leftover_amount, available_space)
        leftover_storage.append({
            "amount": actual_store,
            "ttl": current_leftover_ttl,  # 基础 TTL 3 波
            "wave_created": current_wave
        })
        # 真转移（2026-12-10 Sato 拍板，按任务书原设计）：存入剩饭仓的
        # 白饭从即时白饭中扣除，不再凭空铸造。actual_store 不超过
        # 本波净增的 25%，扣除不会使余额为负。
        set_rice(max(0, rice - actual_store))

# 获取可用的剩饭总量
func get_total_leftovers() -> int:
    var total = 0
    for batch in leftover_storage:
        total += batch.amount
    return total

# 获取可用的剩饭（用于显示）
func get_leftover_available() -> int:
    return get_total_leftovers()

# 消费剩饭
func spend_leftover(amount: int) -> bool:
    if get_total_leftovers() < amount:
        return false
    
    var remaining = amount
    # 从最早创建的批次开始消费
    leftover_storage.sort_custom(func(a, b): return a.wave_created < b.wave_created)
    
    for i in range(leftover_storage.size() - 1, -1, -1):
        var batch = leftover_storage[i]
        if batch.amount <= remaining:
            remaining -= batch.amount
            leftover_storage.remove_at(i)
        else:
            batch.amount -= remaining
            remaining = 0
            break
    
    return remaining == 0

# 更新剩饭TTL（每波结束时调用）
func update_leftovers() -> void:
    for i in range(leftover_storage.size() - 1, -1, -1):
        leftover_storage[i].ttl -= 1
        if leftover_storage[i].ttl <= 0:
            # 过期，生成霉菌
            var batch = leftover_storage.pop_at(i)
            emit_signal("mold_spawned", batch.amount / 10)  # 简化生成率

# 章节切换时结转剩饭
func carry_over_leftovers() -> void:
    # 只结转未过期的剩饭，最多40
    var carried = 0
    var new_storage = []
    
    for batch in leftover_storage:
        if batch.ttl > 0 and carried + batch.amount <= 40:
            new_storage.append(batch)
            carried += batch.amount
    
    leftover_storage = new_storage

# Boss关结束后清除剩饭
func clear_leftovers_after_boss() -> void:
    leftover_storage.clear()

# 兼容旧的剩饭函数（暂时保留）
func add_leftover_batch(amount: int):
    # 新的剩饭机制使用store_leftovers_from_wave
    # 此函数保留兼容性
    pass

# 获取最早的过期波次（用于显示）
func get_earliest_expiry_wave() -> int:
    var earliest = 999
    for batch in leftover_storage:
        earliest = min(earliest, batch.ttl)
    return earliest if earliest != 999 else 0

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
