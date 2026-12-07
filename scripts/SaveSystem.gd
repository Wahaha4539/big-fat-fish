extends Node

class_name SaveSystem

const SAVE_VERSION = 1

static func save_game():
    var config = ConfigFile.new()
    
    # Save version
    config.set_value("meta", "version", SAVE_VERSION)
    
    # Save game state
    config.set_value("game", "meal_tickets", Global.meal_tickets)
    config.set_value("game", "current_level", Global.current_level)
    
    # Save unlocked levels
    for level in Global.unlocked_levels:
        config.set_value("progress", "level_" + str(level), Global.unlocked_levels[level])
    
    # Save stars
    for level in Global.stars:
        config.set_value("stars", "level_" + str(level), Global.stars[level])
    
    # Save talents
    for talent in Global.talents:
        config.set_value("talents", talent, Global.talents[talent])
    
    # Save comment fishing high score
    var comment_config = ConfigFile.new()
    if comment_config.load("user://comment_fishing.cfg") == OK:
        var best_score = comment_config.get_value("comment_fishing", "best_score", 0)
        config.set_value("comment_fishing", "best_score", best_score)
    
    var error = config.save(Global.SAVE_PATH)
    return error == OK

static func load_game():
    var config = ConfigFile.new()
    if config.load(Global.SAVE_PATH) != OK:
        return false
    
    # Check version
    var version = config.get_value("meta", "version", 0)
    if version != SAVE_VERSION:
        return false
    
    # Load game state
    Global.meal_tickets = config.get_value("game", "meal_tickets", 0)
    Global.current_level = config.get_value("game", "current_level", 1)
    
    # Load unlocked levels
    Global.unlocked_levels.clear()
    if config.has_section("progress"):
        for key in config.get_section_keys("progress"):
            var level = int(key.replace("level_", ""))
            Global.unlocked_levels[level] = config.get_value("progress", key)
    
    # Load stars
    Global.stars.clear()
    if config.has_section("stars"):
        for key in config.get_section_keys("stars"):
            var level = int(key.replace("level_", ""))
            Global.stars[level] = config.get_value("stars", key)
    
    # Load talents
    Global.talents.clear()
    if config.has_section("talents"):
        for key in config.get_section_keys("talents"):
            Global.talents[key] = config.get_value("talents", key)
    
    return true

static func reset_save():
    Global.unlocked_levels = {1: true}
    Global.stars = {}
    Global.meal_tickets = 0
    Global.talents = {}
    Global.current_level = 1
    
    return save_game()
