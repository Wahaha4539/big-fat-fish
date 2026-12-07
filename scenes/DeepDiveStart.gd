extends Control

@onready var patches_container = $Panel/PatchesContainer
@onready var start_button = $Panel/StartButton

var selected_patch: String = ""
var available_patches: Array = []

func _ready():
    start_button.connect("pressed", Callable(self, "_on_start_pressed"))
    generate_patches()

func generate_patches():
    available_patches = [
        "extra_bowl",
        "fried_rice",
        "plain_rice_only",
        "chain_of_thought",
        "second_basin",
        "big_appetite"
    ].duplicate()
    
    # Shuffle and take 3
    available_patches.shuffle()
    available_patches = available_patches.slice(0, 3)
    
    # Create patch buttons
    for i in range(available_patches.size()):
        var patch_id = available_patches[i]
        var patch_data = get_patch_data(patch_id)
        
        var button = Button.new()
        button.text = patch_data.name + "\n" + patch_data.description
        button.position = Vector2(50 + i * 200, 50)
        button.size = Vector2(180, 100)
        button.connect("pressed", Callable(self, "_on_patch_selected").bind(patch_id))
        patches_container.add_child(button)

func get_patch_data(patch_id: String) -> Dictionary:
    match patch_id:
        "extra_bowl":
            return { "name": "多一个碗", "description": "饭锅 +1 个碗，最多 +5" }
        "fried_rice":
            return { "name": "炒饭", "description": "剩饭永不变质" }
        "plain_rice_only":
            return { "name": "只有白米饭", "description": "塔花费 -40%，伤害 -20%" }
        "chain_of_thought":
            return { "name": "思维链", "description": "塔每第 5 发射击造成 ×3 伤害" }
        "second_basin":
            return { "name": "第二口盆", "description": "铁盆哐当冷却减半" }
        "big_appetite":
            return { "name": "大胃口", "description": "击杀奖励 +25%" }
        _:
            return { "name": "未知", "description": "" }

func _on_patch_selected(patch_id: String):
    selected_patch = patch_id
    start_button.disabled = false

func _on_start_pressed():
    if selected_patch:
        Global.talents["deep_dive_patch"] = selected_patch
        Global.current_level = 1
        get_tree().change_scene_to_file("res://scenes/Game.tscn")
