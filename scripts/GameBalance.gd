extends Node

class_name GameBalance

const NORMAL_BOWLS := 3
const BOSS_BOWLS := 5

static func starting_bowls(level: int) -> int:
    return BOSS_BOWLS if level > 0 and level % 8 == 0 else NORMAL_BOWLS

# Helper: ceiling division for integers
static func ceili(value: float) -> int:
    return int(ceil(value))

# Starting rice formula
static func get_starting_rice(chapter: int, level_in_chapter: int) -> int:
    # 140 + 60×(章-1) + 8×(章内关-1)
    return 140 + 60 * (chapter - 1) + 8 * (level_in_chapter - 1)

# Wave income formula
static func get_wave_income(wave: int) -> int:
    # 24 + 4×wave
    return 24 + 4 * wave

# Early call bonus
static func get_early_call_bonus(wave: int) -> int:
    var income = get_wave_income(wave)
    # 波次收入的 20%，向下取整
    return int(income * 0.2)

# Kill reward scaling
static func get_scaled_reward(base_reward: int, chapter: int) -> int:
    # 基础奖励 × (1 + 0.20×(chapter-1))，向下取整
    return int(base_reward * (1.0 + 0.20 * (chapter - 1)))

# Tower upgrade costs
static func get_upgrade_cost(base_cost: int, level: int) -> int:
    match level:
        1: return ceili(base_cost * 1.25)  # ceil(base_cost × 1.25)
        2: return ceili(base_cost * 1.75)  # ceil(base_cost × 1.75)
        3: return ceili(base_cost * 2.25)  # ceil(base_cost × 2.25)
        _: return 0

# Repair cost
static func get_repair_cost(base_cost: int) -> int:
    # ceil(original_cost × 0.20)
    return ceili(base_cost * 0.20)

# Tower stat scaling
static func get_scaled_damage(base_damage: float, level: int) -> float:
    match level:
        1: return base_damage * 1.5
        2: return base_damage * 1.7
        3: return base_damage * 2.0
        _: return base_damage

static func get_scaled_fire_rate(base_rate: float, level: int) -> float:
    match level:
        1: return base_rate * 0.9
        2: return base_rate * 0.85
        3: return base_rate * 0.8
        _: return base_rate

static func get_scaled_range(base_range: float, level: int) -> float:
    return base_range + (level - 1) * 0.5

# Enemy stat scaling
static func get_scaled_hp(base_hp: float, chapter: int) -> float:
    return base_hp * pow(1.10, chapter - 1)

static func get_scaled_speed(base_speed: float, chapter: int) -> float:
    return base_speed * pow(1.03, chapter - 1)

# Star calculation
static func calculate_stars(bowls_left: int, capacity: int) -> int:
    if bowls_left * 10 >= capacity * 9:
        return 3
    elif bowls_left * 2 >= capacity:
        return 2
    elif bowls_left >= 1:
        return 1
    else:
        return 0

# Meal ticket rewards
static func get_meal_tickets_for_stars(stars: int) -> int:
    return stars  # 1 ticket per star
