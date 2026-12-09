extends Node

class_name TowerFactory

static func create_tower(tower_type: String, position: Vector2) -> Node2D:
    var tower_scene = preload("res://scenes/towers/BaseTower.tscn")
    var tower = tower_scene.instantiate()
    tower.setup(tower_type, position)
    return tower

static func get_tower_cost(tower_type: String) -> int:
    var data = GameData.get_tower_data(tower_type)
    return data.cost if data else 0

static func get_tower_upgrade_cost(tower_type: String, current_level: int) -> int:
    var data = GameData.get_tower_data(tower_type)
    if not data or current_level >= 3:
        return 0
    
    # Use GameBalance's new upgrade cost formula: 1.25 for level 1, 1.75 for level 2
    return GameBalance.get_upgrade_cost(data.cost, current_level + 1)
