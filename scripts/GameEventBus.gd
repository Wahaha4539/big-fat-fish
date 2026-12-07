extends Node

class_name GameEventBus

# Game events
signal enemy_spawned(enemy: Node2D)
signal enemy_died(enemy: Node2D, reward: int)
signal enemy_leaked(enemy: Node2D, leak_amount: int)
signal tower_placed(tower: Node2D)
signal tower_sold(tower: Node2D, refund: int)
signal tower_upgraded(tower: Node2D, new_level: int)
signal ability_used(ability_id: String, position: Vector2)
signal wave_started(wave_number: int)
signal wave_completed(wave_number: int)
signal level_completed(level: int, stars: int)
signal level_failed(level: int)
signal rice_changed(new_amount: int)
signal bowls_changed(new_amount: int)
signal game_paused()
signal game_resumed()
signal game_speed_changed(new_speed: float)

# UI events
signal show_message(text: String, duration: float)
signal show_victory(stars: int)
signal show_defeat()
signal show_pause_menu()
signal hide_pause_menu()

# Mascot events
signal mascot_dialogue(text: String)
signal mascot_emotion(emotion: String)

static var instance: GameEventBus

func _init():
    instance = self

static func get_instance() -> GameEventBus:
    if not instance:
        instance = GameEventBus.new()
    return instance

# Helper methods
static func emit_enemy_spawned(enemy: Node2D):
    get_instance().enemy_spawned.emit(enemy)

static func emit_enemy_died(enemy: Node2D, reward: int):
    get_instance().enemy_died.emit(enemy, reward)

static func emit_tower_placed(tower: Node2D):
    get_instance().tower_placed.emit(tower)

static func emit_ability_used(ability_id: String, position: Vector2):
    get_instance().ability_used.emit(ability_id, position)

static func emit_show_message(text: String, duration: float = 2.0):
    get_instance().show_message.emit(text, duration)

static func emit_mascot_dialogue(text: String):
    get_instance().mascot_dialogue.emit(text)
