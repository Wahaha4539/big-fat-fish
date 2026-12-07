extends Node

class_name InputManager

var tower_selection_mode: bool = false
var selected_tower_type: String = ""
var ability_selection_mode: bool = false
var selected_ability: String = ""

func _input(event):
    if Global.game_paused:
        return
    
    # Tower placement
    if tower_selection_mode and event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            var mouse_pos = get_viewport().get_mouse_position()
            var tile_pos = _pixel_to_tile(mouse_pos)
            
            if _is_buildable(tile_pos):
                _place_tower(selected_tower_type, mouse_pos)
                tower_selection_mode = false
            else:
                AudioManager.play_sound("error")
        
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            tower_selection_mode = false
    
    # Ability usage
    elif ability_selection_mode and event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            var mouse_pos = get_viewport().get_mouse_position()
            _use_ability(selected_ability, mouse_pos)
            ability_selection_mode = false
        
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            ability_selection_mode = false
    
    # Hotkeys
    elif event is InputEventKey and event.pressed:
        match event.keycode:
            KEY_1:
                _select_ability("basin_bonk")
            KEY_2:
                _select_ability("big_bite")
            KEY_3:
                _select_ability("deep_sea_think")
            KEY_4:
                _select_ability("im_going_to_eat")
            KEY_SPACE:
                _request_next_wave()
            KEY_T:
                _toggle_game_speed()
            KEY_ESCAPE:
                _toggle_pause()

func _pixel_to_tile(pixel_pos: Vector2) -> Vector2i:
    return Vector2i(int(pixel_pos.x / 64), int(pixel_pos.y / 64))

func _is_buildable(tile_pos: Vector2i) -> bool:
    var map = get_tree().root.find_child("Map", true, false)
    if map:
        return map.is_buildable(tile_pos)
    return false

func _place_tower(tower_type: String, position: Vector2):
    var game = get_tree().root.find_child("Game", true, false)
    if game:
        game.add_tower(tower_type, position)

func _use_ability(ability_id: String, position: Vector2):
    var hud = get_tree().root.find_child("HUD", true, false)
    if hud:
        hud.ability_used.emit(ability_id, position)

func _select_ability(ability_id: String):
    ability_selection_mode = true
    selected_ability = ability_id
    
    var hud = get_tree().root.find_child("HUD", true, false)
    if hud:
        hud.show_message("为 %s 选择目标" % GameData.get_ability_data(ability_id).name)

func _request_next_wave():
    var hud = get_tree().root.find_child("HUD", true, false)
    if hud:
        hud.next_wave_requested.emit()

func _toggle_game_speed():
    Global.game_speed = 1.0 if Global.game_speed == 2.0 else 2.0
    
    var hud = get_tree().root.find_child("HUD", true, false)
    if hud:
        hud.find_child("SpeedButton", true, false).text = "速度 %dx" % Global.game_speed

func _toggle_pause():
    Global.game_paused = not Global.game_paused
    
    if Global.game_paused:
        Global.emit_signal("game_paused")
    else:
        Global.emit_signal("game_resumed")
