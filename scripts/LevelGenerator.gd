extends Node

class_name LevelGenerator

# 每章描述与特殊地砖对应保持原样，不改文案。
const CHAPTER_DESCRIPTIONS := {
	1: "小心镜面地砖，会变出假身！",
	2: "稻田地砖空着能多产米。",
	3: "冰箱风口能延长剩饭保质期。",
	4: "帮手鱼可能会摸鱼，或者向你请示。",
	5: "弹幕滚动路线每 3 波变换一次。",
	6: "所有敌人类型大混战！"
}

const CHAPTER_SPECIAL_TILES := {
	1: ["mirror"],
	2: ["paddy"],
	3: ["fridge_vent"],
	4: [],
	5: [],
	6: []
}

static func generate_level_data(level: int) -> Dictionary:
	var chapter: int = Global.get_level_chapter(level)
	var level_in_chapter: int = Global.get_level_in_chapter(level)
	var is_boss_level: bool = level_in_chapter == 8

	var data: Dictionary = {
		"level": level,
		"chapter": chapter,
		"level_in_chapter": level_in_chapter,
		"starting_rice": GameBalance.get_starting_rice(chapter, level_in_chapter),
		"bowls": GameBalance.starting_bowls(level),
		"waves": _wave_count(chapter, level_in_chapter, is_boss_level),
		"is_boss_level": is_boss_level
	}

	# 波次编成由 GameData 统一生成，保证确定性
	data.wave_compositions = []
	for wave in range(1, int(data["waves"]) + 1):
		data.wave_compositions.append(GameData.generate_wave_composition(level, wave))

	data.special_tiles = (CHAPTER_SPECIAL_TILES.get(chapter, []) as Array).duplicate()
	data.description = str(CHAPTER_DESCRIPTIONS.get(chapter, ""))

	return data

# 波数规则：boss 关 12 波；第 1 章第 1-3 关 8 波；其余普通关 10 波。
static func _wave_count(chapter: int, level_in_chapter: int, is_boss_level: bool) -> int:
	if is_boss_level:
		return 12
	if chapter == 1 and level_in_chapter <= 3:
		return 8
	return 10

static func get_boss_data_for_level(level: int) -> Dictionary:
	var chapter: int = Global.get_level_chapter(level)
	var boss_data: Dictionary = GameData.get_boss_data(chapter).duplicate(true)

	if not boss_data.is_empty():
		# 缩放逻辑：血量随章节 1.10^(ch-1)（2026-12-09 调优，原 1.35），奖励 +20%/章
		boss_data["hp"] = int(int(boss_data.get("base_hp", 0)) * pow(1.10, chapter - 1))
		boss_data["reward"] = int(int(boss_data.get("reward", 0)) * (1.0 + (chapter - 1) * 0.2))

	return boss_data
