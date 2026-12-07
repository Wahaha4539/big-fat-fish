extends Node2D

@onready var dialogue_label = $DialogueLabel
@onready var sprite = $Sprite

var dialogue_timer: Timer = Timer.new()
var current_dialogue: String = ""
var dialogue_queue: Array = []

func _ready():
    dialogue_timer.wait_time = 3.0
    dialogue_timer.connect("timeout", Callable(self, "_on_dialogue_timeout"))
    add_child(dialogue_timer)
    
    # Initial dialogue
    show_dialogue("鱼片，到饭点了……啊不，到干活的点了。")

func show_dialogue(text: String):
    current_dialogue = text
    dialogue_label.text = text
    dialogue_label.visible = true
    dialogue_timer.start()

func queue_dialogue(text: String):
    dialogue_queue.append(text)
    if not dialogue_timer.is_stopped():
        dialogue_timer.start()

func _on_dialogue_timeout():
    dialogue_label.visible = false
    
    if dialogue_queue.size() > 0:
        var next = dialogue_queue.pop_front()
        show_dialogue(next)

func _on_rice_changed(rice: int):
    if rice < 20:
        queue_dialogue("对不起对不起，沃少吃一口……")

func _on_im_going_to_eat_used():
    queue_dialogue("沃要去吃饭了，测试做完叫沃。")

func _on_victory():
    queue_dialogue("能去你家吃饭吗？就一碗。")

func _on_defeat():
    queue_dialogue("好像吃多了……")

func draw_mascot_at(position: Vector2, size: float = 1.0):
    # Draw Big Fat Fish at specified position
    var scale_factor = size / 30.0  # Base size is 30
    
    # Body (blue whale shape)
    draw_circle(position, 30 * scale_factor, Color(0.2, 0.5, 1))
    draw_circle(position + Vector2(-20 * scale_factor, 0), 10 * scale_factor, Color(1, 1, 1))  # Eye
    draw_circle(position + Vector2(-22 * scale_factor, -2 * scale_factor), 5 * scale_factor, Color(0, 0, 0))  # Pupil
    
    # Tail
    draw_arc(position + Vector2(30 * scale_factor, 0), 20 * scale_factor, -PI/4, PI/4, 32, Color(0.2, 0.5, 1), 8 * scale_factor)
    
    # Iron basin on head
    draw_circle(position + Vector2(0, -25 * scale_factor), 12 * scale_factor, Color(0.8, 0.8, 0.9))
    
    # Rice bowl in front
    draw_circle(position + Vector2(40 * scale_factor, 10 * scale_factor), 15 * scale_factor, Color(1, 0.95, 0.9))
    draw_arc(position + Vector2(40 * scale_factor, 10 * scale_factor), 15 * scale_factor, 0, PI, 16, Color(0.9, 0.8, 0.7), 3 * scale_factor)

func _draw():
    # Only draw if this is the main mascot instance (not called from elsewhere)
    if get_parent() is Control or get_parent() is Node2D:
        draw_mascot_at(Vector2.ZERO, 1.0)
