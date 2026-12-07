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
    
    var base_cost = data.cost
    var total_mult = 1.0
    
    for level in range(1, current_level + 1):
        if level == 1:
            total_mult *= 1.6
        elif level == 2:
            total_mult *= 1.8
    
    return int(base_cost * total_mult * 0.5)  # Upgrade cost is half of next level cost
