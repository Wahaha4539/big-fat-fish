extends Node

class_name LevelProgression

static func unlock_next_level(current_level: int):
    var next_level = current_level + 1
    if next_level <= 48:  # Total levels: 6 chapters × 8 levels
        Global.unlocked_levels[next_level] = true
        Global.save_game()
        
        # Show notification
        GameEventBus.emit_show_message("第 %d 关解锁！" % next_level)
        
        return true
    return false

static func award_stars(level: int, bowls_left: int):
    var stars = GameBalance.calculate_stars(bowls_left, GameBalance.starting_bowls(level))
    var current_stars = Global.stars.get(level, 0)
    
    if stars > current_stars:
        Global.stars[level] = stars
        Global.meal_tickets += stars - current_stars  # Award difference in tickets
        Global.save_game()
        
        # Show star gain
        GameEventBus.emit_show_message("获得 %d 颗星！（+%d 饭票）" % [stars, stars - current_stars])
        
        return stars - current_stars  # Return new stars earned
    return 0

static func get_level_progress() -> Dictionary:
    var progress = {
        "total_levels": 48,
        "unlocked_levels": Global.unlocked_levels.size(),
        "total_stars": 0,
        "max_stars": 144,  # 48 levels × 3 stars
        "meal_tickets": Global.meal_tickets
    }
    
    # Count total stars
    for level in Global.stars:
        progress.total_stars += Global.stars[level]
    
    return progress

static func get_chapter_progress(chapter: int) -> Dictionary:
    var start_level = (chapter - 1) * 8 + 1
    var end_level = start_level + 7
    
    var progress = {
        "chapter": chapter,
        "levels_unlocked": 0,
        "stars_earned": 0,
        "max_stars": 24,  # 8 levels × 3 stars
        "completed": false
    }
    
    for level in range(start_level, end_level + 1):
        if Global.unlocked_levels.get(level, false):
            progress.levels_unlocked += 1
        
        if Global.stars.has(level):
            progress.stars_earned += Global.stars[level]
    
    # Chapter completed if all levels have at least 1 star
    progress.completed = progress.stars_earned >= 8
    
    return progress
