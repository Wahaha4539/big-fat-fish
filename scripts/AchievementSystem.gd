extends Node

class_name AchievementSystem

const ACHIEVEMENTS = {
    "first_blood": {
        "name": "第一滴血",
        "description": "完成第 1 关",
        "icon": "🩸"
    },
    "rice_master": {
        "name": "米饭大师",
        "description": "单局攒到 1000 米",
        "icon": "🍚"
    },
    "perfect_defense": {
        "name": "完美防守",
        "description": "不丢任何碗完成一关",
        "icon": "🛡️"
    },
    "tower_tycoon": {
        "name": "塔防大亨",
        "description": "单局放下 50 座塔",
        "icon": "🏗️"
    },
    "boss_slayer": {
        "name": "Boss 猎手",
        "description": "击败全部 6 个章节 Boss",
        "icon": "⚔️"
    },
    "endless_champion": {
        "name": "无尽冠军",
        "description": "在无尽加班中打到第 50 波",
        "icon": "🏆"
    },
    "deep_diver": {
        "name": "深潜者",
        "description": "完成深潜模式",
        "icon": "🌊"
    },
    "comment_fisher": {
        "name": "评论钓手",
        "description": "在评论钓鱼中拿到 100 分",
        "icon": "🎣"
    },
    "talent_unlocked": {
        "name": "天赋鱼",
        "description": "解锁 10 个天赋节点",
        "icon": "🌟"
    },
    "completionist": {
        "name": "全收集",
        "description": "全部 48 关拿到 3 星",
        "icon": "💯"
    }
}

var unlocked_achievements: Dictionary = {}

func _init():
    load_achievements()

func load_achievements():
    var config = ConfigFile.new()
    if config.load("user://achievements.cfg") == OK:
        for achievement_id in ACHIEVEMENTS:
            unlocked_achievements[achievement_id] = config.get_value("achievements", achievement_id, false)

func save_achievements():
    var config = ConfigFile.new()
    for achievement_id in unlocked_achievements:
        config.set_value("achievements", achievement_id, unlocked_achievements[achievement_id])
    config.save("user://achievements.cfg")

func unlock_achievement(achievement_id: String):
    if not unlocked_achievements.get(achievement_id, false):
        unlocked_achievements[achievement_id] = true
        save_achievements()
        
        var achievement = ACHIEVEMENTS[achievement_id]
        GameEventBus.emit_show_message("成就解锁：%s - %s" % [achievement.name, achievement.description], 4.0)
        
        return true
    return false

func check_level_completion(level: int, bowls_left: int):
    if level == 1:
        unlock_achievement("first_blood")
    
    if bowls_left >= 20:  # Perfect defense
        unlock_achievement("perfect_defense")

func check_rice_amount(rice: int):
    if rice >= 1000:
        unlock_achievement("rice_master")

func check_tower_count(count: int):
    if count >= 50:
        unlock_achievement("tower_tycoon")

func check_boss_defeat(chapter: int):
    if chapter == 6:
        unlock_achievement("boss_slayer")

func check_endless_wave(wave: int):
    if wave >= 50:
        unlock_achievement("endless_champion")

func check_deep_dive_completion():
    unlock_achievement("deep_diver")

func check_comment_fishing_score(score: int):
    if score >= 100:
        unlock_achievement("comment_fisher")

func check_talent_count(count: int):
    if count >= 10:
        unlock_achievement("talent_unlocked")

func check_all_stars():
    var total_stars = 0
    for level in Global.stars:
        total_stars += Global.stars[level]
    
    if total_stars >= 144:  # 48 levels × 3 stars
        unlock_achievement("completionist")
