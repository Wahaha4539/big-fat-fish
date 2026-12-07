extends Node

class_name GameBalance

# Wave income formula
static func get_wave_income(wave: int) -> int:
    return 30 + (5 * wave)

# Early call bonus
static func get_early_call_bonus(wave: int) -> int:
    var income = get_wave_income(wave)
    return int(income * 0.2)

# Kill reward scaling
static func get_scaled_reward(base_reward: int, chapter: int) -> int:
    return int(base_reward * (1.0 + (chapter - 1) * 0.2))

# Tower upgrade costs
static func get_upgrade_cost(base_cost: int, level: int) -> int:
    match level:
        1: return int(base_cost * 1.6)
        2: return int(base_cost * 1.8)
        3: return int(base_cost * 2.0)
        _: return 0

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
    return base_hp * pow(1.35, chapter - 1)

static func get_scaled_speed(base_speed: float, chapter: int) -> float:
    return base_speed * pow(1.03, chapter - 1)

# Star calculation
static func calculate_stars(bowls_left: int) -> int:
    if bowls_left >= 18:
        return 3
    elif bowls_left >= 10:
        return 2
    elif bowls_left >= 1:
        return 1
    else:
        return 0

# Meal ticket rewards
static func get_meal_tickets_for_stars(stars: int) -> int:
    return stars  # 1 ticket per star
