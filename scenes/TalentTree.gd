extends Control

@onready var tree_container = $ScrollContainer/TreeContainer
@onready var tickets_label = $TicketsLabel
@onready var back_button = $BackButton

var talent_nodes: Dictionary = {}

func _ready():
    back_button.connect("pressed", Callable(self, "_on_back_pressed"))
    update_display()

func update_display():
    tickets_label.text = "饭票：%d" % Global.meal_tickets
    
    # Clear existing
    for node in talent_nodes.values():
        node.queue_free()
    talent_nodes.clear()
    
    # Create talent tree UI
    var y_pos = 0
    
    for branch_id in GameData.TALENTS:
        var branch_data = GameData.TALENTS[branch_id]
        
        # Branch header
        var header = Label.new()
        header.text = branch_data.name
        header.position = Vector2(50, y_pos)
        tree_container.add_child(header)
        y_pos += 40
        
        # Branch description
        var desc = Label.new()
        desc.text = branch_data.description
        desc.position = Vector2(70, y_pos)
        tree_container.add_child(desc)
        y_pos += 30
        
        # Talent nodes
        var x_pos = 50
        for talent_id in branch_data.nodes:
            var talent_data = branch_data.nodes[talent_id]
            
            var button = Button.new()
            button.text = talent_data.icon + "\n" + talent_data.effect
            button.position = Vector2(x_pos, y_pos)
            button.size = Vector2(80, 60)
            button.connect("pressed", Callable(self, "_on_talent_pressed").bind(branch_id + "_" + talent_id, talent_data))
            
            # Check if already purchased
            var full_id = branch_id + "_" + talent_id
            if Global.talents.get(full_id, false):
                button.disabled = true
                button.modulate = Color(0.5, 1, 0.5)
            elif Global.meal_tickets < talent_data.cost:
                button.disabled = true
            
            tree_container.add_child(button)
            talent_nodes[full_id] = button
            x_pos += 100
        
        y_pos += 100

func _on_talent_pressed(talent_id: String, talent_data: Dictionary):
    if Global.meal_tickets >= talent_data.cost:
        Global.meal_tickets -= talent_data.cost
        Global.talents[talent_id] = true
        Global.save_game()
        update_display()

func _on_back_pressed():
    get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
