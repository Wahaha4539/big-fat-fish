extends Node

class_name DifficultyScaler

# 关卡全局难度：从 1.0 平滑升到第 48 关约 2.6
# 1.0 + (48 - 1) * 0.034 = 1.0 + 1.598 = 2.598 ≈ 2.6
static func get_difficulty_multiplier(level: int) -> float:
	var clamped_level: int = clamp(level, 1, 48)
	return 1.0 + float(clamped_level - 1) * 0.034

# 波内敌人数量倍率：每波 +6%，上限 1.8
static func get_enemy_count_multiplier(wave: int, level: int) -> float:
	var clamped_wave: int = max(1, wave)
	var value: float = 1.0 + float(clamped_wave - 1) * 0.06
	return min(value, 1.8)

# Boss 倍率：每章 +0.35（第 1 章 1.0 → 第 6 章 2.75）
static func get_boss_multiplier(chapter: int) -> float:
	var clamped_chapter: int = clamp(chapter, 1, 6)
	return 1.0 + float(clamped_chapter - 1) * 0.35

# 经济倍率：沿用原实现（每章 -5%，即后期收入略紧），本次不调整
static func get_income_multiplier(chapter: int) -> float:
	return 1.0 - (chapter - 1) * 0.05

# 塔效率倍率：沿用原实现（每章 -3%，抵消部分塔成长），本次不调整
static func get_tower_effectiveness(chapter: int) -> float:
	return 1.0 - (chapter - 1) * 0.03
