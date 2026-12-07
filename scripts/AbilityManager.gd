extends Node

class_name AbilityManager

var abilities: Dictionary = {}
var cooldowns: Dictionary = {}

func _init():
    # Initialize all abilities
    for ability_id in GameData.ABILITIES:
        var ability_data = GameData.get_ability_data(ability_id)
        abilities[ability_id] = ability_data
        cooldowns[ability_id] = 0.0

func can_use_ability(ability_id: String, rice: int) -> bool:
    if not abilities.has(ability_id):
        return false
    
    if cooldowns[ability_id] > 0:
        return false
    
    var ability_data = abilities[ability_id]
    if rice < ability_data.cost:
        return false
    
    return true

func use_ability(ability_id: String):
    if not can_use_ability(ability_id, Global.rice):
        return false
    
    var ability_data = abilities[ability_id]
    cooldowns[ability_id] = ability_data.cooldown
    Global.set_rice(Global.rice - ability_data.cost)
    
    return true

func update_cooldowns(delta: float):
    for ability_id in cooldowns:
        if cooldowns[ability_id] > 0:
            cooldowns[ability_id] = max(0, cooldowns[ability_id] - delta)

func get_ability_cooldown(ability_id: String) -> float:
    return cooldowns.get(ability_id, 0.0)
