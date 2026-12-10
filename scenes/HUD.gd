extends Control

signal ability_used(ability_id: String, target_position: Vector2)
signal next_wave_requested()
signal pause_requested()
signal tutorial_finished()

const TUTORIAL_STEPS: Array[Dictionary] = [
	{"title": "守住饭锅！", "body": "敌人会沿着这条路来抢饭锅，守住它！", "target": "road", "finger": "up"},
	{"title": "米和碗", "body": "这是米和碗：米用来建塔，碗没了就输了。", "target": "resources", "finger": "up"},
	{"title": "选一座塔", "body": "点一下「饭团投手」，先选一座塔。", "target": "rice_button", "finger": "down"},
	{"title": "把塔放下", "body": "再点这块亮起来的槽位，把塔放下。", "target": "slot", "finger": "down"},
	{"title": "开波！", "body": "点「下一波」，让第一波敌人出发！", "target": "next_wave", "finger": "up"},
	{"title": "技能救场", "body": "技能在这里：点一个技能，再点目标就能放。", "target": "abilities", "finger": "down"},
	{"title": "准备开饭", "body": "守住 8 波就赢啦，祝开饭顺利！", "target": "none", "finger": "none"}
]
const TUTORIAL_SAVE_PATH: String = "user://tutorial_done.cfg"

const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const TILE_SIZE: int = 64
const PLAYFIELD_TOP: float = 80.0
const PLAYFIELD_BOTTOM: float = 924.0

const TOWER_BUTTON_NAMES := {
	"rice_ball_launcher": "RiceBallButton",
	"iron_basin_gong": "GongButton",
	"rice_cooker_turret": "CookerButton",
	"pufferfish_mine": "PufferButton",
	"jellyfish_coil": "JellyfishButton",
	"leftover_fridge": "FridgeButton",
	"outsource_fish_office": "OfficeButton",
	"anglerfish_lamp": "LampButton",
	"bait_rice_bowl": "BaitButton",
	"distillation_tower": "DistillationButton"
}

const ABILITY_BUTTON_NAMES := {
	"basin_bonk": "BasinBonkButton",
	"big_bite": "BigBiteButton",
	"deep_sea_think": "DeepThinkButton",
	"im_going_to_eat": "ImGoingToEatButton"
}

const UNIFIED_ABILITY_ICONS := {
	"basin_bonk": "res://assets/art/unified/shared/ui/icons/skill_gong.png",
	"big_bite": "res://assets/art/unified/shared/ui/icons/skill_bite.png",
	"deep_sea_think": "res://assets/art/unified/shared/ui/icons/skill_think.png",
	"im_going_to_eat": "res://assets/art/unified/shared/ui/icons/skill_eat.png"
}
const UNIFIED_TOWER_ICONS := {
	"rice_ball_launcher": "tower_pitcher.png", "iron_basin_gong": "tower_gong.png",
	"rice_cooker_turret": "tower_cooker.png", "pufferfish_mine": "tower_mine.png",
	"jellyfish_coil": "tower_jellyfish.png", "leftover_fridge": "tower_fridge.png",
	"outsource_fish_office": "tower_office.png", "anglerfish_lamp": "tower_lamp.png",
	"bait_rice_bowl": "tower_bait.png", "distillation_tower": "tower_chef.png"
}

const TOWER_ICONS := {
	"rice_ball_launcher": "🍙",
	"iron_basin_gong": "🥣",
	"rice_cooker_turret": "🍚",
	"pufferfish_mine": "🐡",
	"jellyfish_coil": "⚡",
	"leftover_fridge": "🧊",
	"outsource_fish_office": "🏢",
	"anglerfish_lamp": "💡",
	"bait_rice_bowl": "🍘",
	"distillation_tower": "🔬"
}

const HIRE_BARKS := [
	"又一个沃上岗啦！不胖不胖，沃是标准鲸鱼体型。",
	"雇好啦！沃收米当工钱。",
	"又多了一个沃。食堂越来越大啦。",
	"分身放出去了。她也饿着呢。",
	"这块地沃来守。零食抽屉也顺便守了。",
	"前来报到！沃自带了铁盆。"
]

const PLACE_FAIL_BARKS := [
	"那儿站不下，沃需要落脚的地方。",
	"那块地被一份很重要的零食占了。"
]

const TOWER_DIM_MODULATE := Color(1, 1, 1, 1)
const ABILITY_DIM_MODULATE := Color(1, 1, 1, 1)
const UNAVAILABLE_MODULATE := Color(1, 1, 1, 1)
const TOWER_TEXT_COLOR := Color(0.08, 0.23, 0.33, 1)
const TOWER_DISABLED_TEXT_COLOR := Color(0.32, 0.36, 0.4, 1)

@onready var rice_label: Label = $TopPanel/ResourceContainer/RiceGroup/RiceLabel
@onready var bowls_label: Label = $TopPanel/ResourceContainer/BowlsGroup/BowlsLabel
@onready var bowls_progress: ProgressBar = $TopPanel/ResourceContainer/BowlsGroup/BowlsProgress
@onready var wave_label: Label = $TopPanel/ResourceContainer/WaveGroup/WaveLabel
@onready var leftovers_label: Label = $TopPanel/ResourceContainer/LeftoversGroup/LeftoversLabel
@onready var speed_button: Button = $TopPanel/ControlContainer/SpeedButton
@onready var next_wave_button: Button = $TopPanel/ControlContainer/NextWaveButton
@onready var pause_button: Button = $TopPanel/ControlContainer/PauseButton
@onready var dialogue_label: Label = $DialoguePanel/DialogueLabel
@onready var message_label: Label = $MessageLabel
@onready var victory_screen: Control = $VictoryScreen
@onready var defeat_screen: Control = $DefeatScreen
@onready var tutorial_layer: CanvasLayer = $TutorialLayer
@onready var tutorial_highlight: Panel = $TutorialLayer/TutorialRoot/HighlightBox
@onready var tutorial_card: Panel = $TutorialLayer/TutorialRoot/TutorialCard
@onready var tutorial_title: Label = $TutorialLayer/TutorialRoot/TutorialCard/Title
@onready var tutorial_body: Label = $TutorialLayer/TutorialRoot/TutorialCard/Body
@onready var tutorial_step_label: Label = $TutorialLayer/TutorialRoot/TutorialCard/Footer/StepLabel
@onready var tutorial_skip_button: Button = $TutorialLayer/TutorialRoot/TutorialCard/Footer/SkipButton
@onready var tutorial_next_button: Button = $TutorialLayer/TutorialRoot/TutorialCard/Footer/NextButton
@onready var tutorial_mask_top: ColorRect = $TutorialLayer/TutorialRoot/MaskTop
@onready var tutorial_mask_bottom: ColorRect = $TutorialLayer/TutorialRoot/MaskBottom
@onready var tutorial_mask_left: ColorRect = $TutorialLayer/TutorialRoot/MaskLeft
@onready var tutorial_mask_right: ColorRect = $TutorialLayer/TutorialRoot/MaskRight
@onready var tutorial_finger: TextureRect = $TutorialLayer/TutorialRoot/Finger

var tower_buttons: Dictionary = {}
var ability_buttons: Dictionary = {}
var ability_base_text: Dictionary = {}
var ability_cooldowns: Dictionary = {}
var tower_available: Dictionary = {}
var _tower_data_cache: Dictionary = {}
var _ability_data_cache: Dictionary = {}
var _bowl_fill_boxes: Dictionary = {}

var selected_ability: String = ""
var pending_tower: String = ""
var eat_used: bool = false
var _dialogue_token: int = 0
var _tutorial_active: bool = false
var _tutorial_blocking: bool = false
var _tutorial_step: int = 0
var _tutorial_anim_t: float = 0.0
var _finger_base_pos: Vector2 = Vector2.ZERO
var _finger_dir: Vector2 = Vector2.ZERO
var _tutorial_tile_rect: Rect2 = Rect2()

func _ready() -> void:
	_fit_to_viewport()
	get_viewport().size_changed.connect(_fit_to_viewport)

	if Global.has_signal("rice_changed"):
		Global.connect("rice_changed", _on_rice_changed)
	if Global.has_signal("bowls_changed"):
		Global.connect("bowls_changed", _on_bowls_changed)

	for tower_id in TOWER_BUTTON_NAMES.keys():
		var node := get_node_or_null("TowerPanel/TowerGrid/" + str(TOWER_BUTTON_NAMES[tower_id]))
		if node is Button:
			var button: Button = node
			tower_buttons[tower_id] = button
			var data: Dictionary = GameData.get_tower_data(tower_id)
			_tower_data_cache[tower_id] = data
			tower_available[tower_id] = not data.is_empty()
			button.pressed.connect(_on_tower_pressed.bind(tower_id))
			_apply_tower_button_icon(button, tower_id)
			_apply_tower_button_text(tower_id, button, data)

	for ability_id in ABILITY_BUTTON_NAMES.keys():
		var node := get_node_or_null("AbilitiesPanel/AbilitiesContainer/" + str(ABILITY_BUTTON_NAMES[ability_id]))
		if node is Button:
			var button: Button = node
			ability_buttons[ability_id] = button
			_ability_data_cache[ability_id] = GameData.get_ability_data(ability_id)
			_configure_big_button(button)
			_apply_ability_button_icon(button, ability_id)
			ability_base_text[ability_id] = button.text
			ability_cooldowns[ability_id] = 0.0
			button.pressed.connect(_on_ability_pressed.bind(ability_id))

	speed_button.pressed.connect(_on_speed_pressed)
	next_wave_button.pressed.connect(_on_next_wave_pressed)
	pause_button.pressed.connect(_on_pause_pressed)
	get_node("TopPanel/ControlContainer/TutorialButton").pressed.connect(func() -> void: start_tutorial(false))
	tutorial_skip_button.pressed.connect(_on_tutorial_skip_pressed)
	tutorial_next_button.pressed.connect(_on_tutorial_next_pressed)
	_configure_big_button(tutorial_skip_button)
	_configure_big_button(tutorial_next_button)

	bowls_progress.show_percentage = false
	bowls_progress.max_value = 20.0

	var wave_now: int = Global.current_wave if Global.current_wave > 0 else 1
	_on_rice_changed(Global.rice)
	_on_bowls_changed(Global.bowls)
	update_wave_info(wave_now, false)
	update_leftovers_display()
	show_dialogue("鱼片，到饭点了……啊不，到干活的点了。")

func _fit_to_viewport() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return
	size = DESIGN_SIZE
	var factor: float = clamp(min(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y), 0.25, 4.0)
	scale = Vector2(factor, factor)
	position = (viewport_size - DESIGN_SIZE * factor) * 0.5

func _configure_big_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", TOWER_TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", TOWER_TEXT_COLOR)
	button.add_theme_color_override("font_pressed_color", TOWER_TEXT_COLOR)
	button.add_theme_color_override("font_disabled_color", TOWER_DISABLED_TEXT_COLOR)
	button.add_theme_stylebox_override("normal", _tower_style(Color(0.97, 0.94, 0.86, 1), Color(0.2, 0.52, 0.66, 1), 2, 3))
	button.add_theme_stylebox_override("hover", _tower_style(Color(1.0, 0.97, 0.9, 1), Color(0.95, 0.65, 0.2, 1), 3, 5))
	button.add_theme_stylebox_override("pressed", _tower_style(Color(0.98, 0.76, 0.35, 1), Color(0.95, 0.65, 0.2, 1), 3, 2))
	button.add_theme_stylebox_override("disabled", _tower_style(Color(0.88, 0.87, 0.82, 1), Color(0.42, 0.48, 0.5, 1), 2, 2))

func _tower_style(fill: Color, border: Color, border_width: int, shadow_size: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(11)
	style.shadow_color = Color(0.35, 0.3, 0.2, 0.28)
	style.shadow_size = shadow_size
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 8.0
	style.content_margin_top = 6.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 6.0
	return style

func _apply_tower_button_icon(button: Button, tower_id: String) -> void:
	var path := "res://assets/art/unified/ch1/towers/" + str(UNIFIED_TOWER_ICONS.get(tower_id, ""))
	if ResourceLoader.exists(path):
		button.icon = load(path)
		button.expand_icon = true

func _apply_ability_button_icon(button: Button, ability_id: String) -> void:
	var path: String = str(UNIFIED_ABILITY_ICONS.get(ability_id, ""))
	if ResourceLoader.exists(path):
		button.icon = load(path)
		button.expand_icon = true

func _apply_tower_button_text(tower_id: String, button: Button, data: Dictionary) -> void:
	if data.is_empty():
		button.text = "暂不可用\n暂不可用"
		button.disabled = true
		button.tooltip_text = "当前版本暂不可用"
		return
	var label: String = str(data.get("short_name", data.get("name", tower_id)))
	button.text = "%s\n%d 米" % [label, int(data.get("cost", 0))]
	button.tooltip_text = "%s — %s" % [str(data.get("name", label)), str(data.get("job", ""))]

func _process(delta: float) -> void:
	if _tutorial_active:
		_tutorial_anim_t += delta
		tutorial_highlight.modulate.a = 0.72 + 0.28 * sin(_tutorial_anim_t * 4.0)
		if tutorial_finger.visible:
			tutorial_finger.position = _finger_base_pos + _finger_dir * (sin(_tutorial_anim_t * TAU / 0.7) * 8.0)
	for ability_id in ability_cooldowns.keys():
		var remaining: float = float(ability_cooldowns[ability_id])
		if remaining <= 0.0:
			continue
		remaining = max(0.0, remaining - delta)
		ability_cooldowns[ability_id] = remaining
		var button: Button = ability_buttons.get(ability_id, null)
		if button == null:
			continue
		if remaining <= 0.0:
			button.text = str(ability_base_text[ability_id])
			button.disabled = false
			_refresh_ability_affordability()
		else:
			var first_line: String = str(ability_base_text[ability_id]).split("\n")[0]
			button.text = "%s\n%d 秒" % [first_line, int(ceil(remaining))]

func _sfx(name: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").play_sound(name)

func _on_rice_changed(rice: int) -> void:
	rice_label.text = str(rice)
	for tower_id in tower_buttons.keys():
		var button: Button = tower_buttons[tower_id]
		var available: bool = bool(tower_available.get(tower_id, false))
		if not available:
			button.disabled = true
			button.modulate = UNAVAILABLE_MODULATE
			continue
		var data: Dictionary = GameData.get_tower_data(tower_id)
		var cost: int = int(data.get("cost", 0))
		button.disabled = rice < cost
		button.modulate = Color(1, 1, 1, 1) if rice >= cost else TOWER_DIM_MODULATE
	_refresh_ability_affordability()

func _refresh_ability_affordability() -> void:
	for ability_id in ability_buttons.keys():
		var button: Button = ability_buttons[ability_id]
		if button == null:
			continue
		# 冷却中：文字/disabled 由 _process 管理，不要覆盖
		if float(ability_cooldowns.get(ability_id, 0.0)) > 0.0:
			continue
		# 一次性技能已使用：保持已用态
		if ability_id == "im_going_to_eat" and eat_used:
			continue
		var data: Dictionary = _ability_data_cache.get(ability_id, {})
		if data.is_empty():
			continue
		var cost: int = int(data.get("cost", 0))
		button.modulate = Color(1, 1, 1, 1) if Global.rice >= cost else ABILITY_DIM_MODULATE

var _max_bowls: int = 20

func _on_bowls_changed(bowls: int) -> void:
	var shown: int = max(0, bowls)
	_max_bowls = max(_max_bowls, bowls)
	bowls_label.text = "%d/%d" % [shown, _max_bowls]
	bowls_progress.max_value = float(_max_bowls)
	bowls_progress.value = float(shown)

	var ratio: float = clamp(float(shown) / 20.0, 0.0, 1.0)
	var fill_color := Color(0.36, 0.82, 0.55, 1.0)
	if ratio <= 0.25:
		fill_color = Color(0.93, 0.35, 0.32, 1.0)
	elif ratio <= 0.55:
		fill_color = Color(0.95, 0.75, 0.3, 1.0)
	bowls_label.modulate = fill_color.lerp(Color(1, 1, 1), 0.78)

	var style_key := str(fill_color)
	var sb: StyleBoxFlat = _bowl_fill_boxes.get(style_key, null)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill_color
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = fill_color.lightened(0.25)
		sb.corner_radius_top_left = 9
		sb.corner_radius_top_right = 9
		sb.corner_radius_bottom_left = 9
		sb.corner_radius_bottom_right = 9
		_bowl_fill_boxes[style_key] = sb
	bowls_progress.add_theme_stylebox_override("fill", sb)

func update_wave_info(wave: int, completed: bool) -> void:
	var max_waves: int = GameData.get_wave_count(Global.current_level)
	if completed:
		wave_label.text = "第 %d/%d 波 ✓" % [wave, max_waves]
	else:
		wave_label.text = "第 %d/%d 波" % [wave, max_waves]
	next_wave_button.disabled = not completed

func update_leftovers_display() -> void:
	var total: int = Global.get_total_leftovers()
	var capacity: int = Global.storage_capacity
	var fridge_count: int = Global.fridge_count
	
	if fridge_count > 0 and capacity > 0:
		# 显示：剩饭/容量 (冰箱数)
		leftovers_label.text = "剩饭: %d/%d (%d冰箱)" % [total, capacity, fridge_count]
		
		# 显示过期信息
		var expiry_wave = Global.get_earliest_expiry_wave() if Global.has_method("get_earliest_expiry_wave") else 0
		if expiry_wave > 0:
			leftovers_label.text += "\n过期: %d波后" % expiry_wave
	else:
		leftovers_label.text = "剩饭: %d" % total
	
	leftovers_label.modulate = Color(0.72, 1, 0.76, 1) if total > 0 else Color(1, 1, 1, 1)

func show_dialogue(text: String) -> void:
	_dialogue_token += 1
	var token: int = _dialogue_token
	dialogue_label.text = text
	dialogue_label.modulate = Color(1, 1, 1, 1)

	var timer := get_tree().create_timer(4.5)
	timer.timeout.connect(func() -> void:
		if token == _dialogue_token:
			dialogue_label.modulate = Color(1, 1, 1, 0.6)
	)

func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = true

	var timer := get_tree().create_timer(duration)
	timer.timeout.connect(func() -> void:
		if message_label.text == text:
			message_label.visible = false
	)

func show_victory(stars: int) -> void:
	if victory_screen.has_method("show_screen"):
		victory_screen.show_screen(stars)

func show_defeat() -> void:
	if defeat_screen.has_method("show_screen"):
		defeat_screen.show_screen()

func _hire_bark() -> String:
	return str(HIRE_BARKS[randi() % HIRE_BARKS.size()])

func is_tutorial_done() -> bool:
	var config := ConfigFile.new()
	if config.load(TUTORIAL_SAVE_PATH) != OK:
		return false
	return bool(config.get_value("tutorial", "done", false))

func _save_tutorial_done() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "done", true)
	config.save(TUTORIAL_SAVE_PATH)

func start_tutorial(blocking: bool) -> void:
	_tutorial_active = true
	_tutorial_blocking = blocking
	_tutorial_step = 0
	_tutorial_anim_t = 0.0
	_tutorial_tile_rect = _find_tutorial_tile_rect()
	tutorial_layer.visible = true
	_render_tutorial_step()

func _finish_tutorial() -> void:
	_save_tutorial_done()
	_tutorial_active = false
	tutorial_layer.visible = false
	tutorial_finger.visible = false
	if _tutorial_blocking:
		_tutorial_blocking = false
		tutorial_finished.emit()

func _on_tutorial_skip_pressed() -> void:
	if _tutorial_active:
		_finish_tutorial()

func _on_tutorial_next_pressed() -> void:
	_tutorial_advance()

func _tutorial_advance() -> void:
	if not _tutorial_active:
		return
	if _tutorial_step >= TUTORIAL_STEPS.size() - 1:
		_finish_tutorial()
	else:
		_tutorial_step += 1
		_render_tutorial_step()

func notify_wave_started() -> void:
	if _tutorial_active and _tutorial_step == 4:
		_tutorial_advance()

func _design_rect(control: Control) -> Rect2:
	var global_rect: Rect2 = control.get_global_rect()
	return Rect2((global_rect.position - position) / scale.x, global_rect.size / scale.x)

func _tutorial_target_rect(target: String) -> Rect2:
	match target:
		"resources":
			return Rect2(0, 0, 1150, 80)
		"rice_button":
			return _design_rect(tower_buttons["rice_ball_launcher"] as Control) if tower_buttons.has("rice_ball_launcher") else Rect2(12, 890, 130, 76)
		"next_wave":
			return _design_rect(next_wave_button)
		"abilities":
			return _design_rect(get_node("AbilitiesPanel") as Control)
		"road":
			return _tutorial_road_rect()
		"slot":
			return _tutorial_tile_rect
		"none":
			return Rect2()
	return Rect2()

func _tutorial_road_rect() -> Rect2:
	var map: Node = get_parent().get_node_or_null("Map")
	var map_paths: Array = map.get_paths() if map != null and map.has_method("get_paths") else []
	if map_paths.is_empty():
		return Rect2(60, 250, 1800, 500)
	var bounds := Rect2()
	var has_point: bool = false
	for lane in map_paths:
		for tile in lane:
			var point: Vector2 = tile
			if not has_point:
				bounds = Rect2(point, Vector2.ZERO)
				has_point = true
			else:
				bounds = bounds.expand(point)
	if not has_point:
		return Rect2(60, 250, 1800, 500)
	bounds = bounds.grow(48.0)
	return bounds.intersection(Rect2(0, 80, 1920, 844))

func _find_tutorial_tile_rect() -> Rect2:
	var map: Node = get_parent().get_node_or_null("Map")
	var slots: Array = map.get_slots() if map != null and map.has_method("get_slots") else []
	if slots.is_empty():
		return Rect2(832, 444, 256, 192)
	var slot_pos: Vector2 = slots[0].get("pos", Vector2(960, 540))
	return Rect2(slot_pos - Vector2(64, 64), Vector2(128, 128))

func _cooker_point() -> Vector2:
	var map: Node = get_parent().get_node_or_null("Map")
	var map_paths: Array = map.get_paths() if map != null and map.has_method("get_paths") else []
	if not map_paths.is_empty() and not map_paths[0].is_empty():
		return map.get_pot_position()
	return Vector2(1824, 700)

func _set_tutorial_masks(rect: Rect2) -> void:
	var hole: Rect2 = rect.grow(6.0)
	if rect == Rect2():
		tutorial_mask_top.position = Vector2.ZERO
		tutorial_mask_top.size = DESIGN_SIZE
		tutorial_mask_bottom.size = Vector2.ZERO
		tutorial_mask_left.size = Vector2.ZERO
		tutorial_mask_right.size = Vector2.ZERO
		return
	tutorial_mask_top.position = Vector2.ZERO
	tutorial_mask_top.size = Vector2(1920.0, hole.position.y)
	tutorial_mask_bottom.position = Vector2(0, hole.end.y)
	tutorial_mask_bottom.size = Vector2(1920.0, 1080.0 - hole.end.y)
	tutorial_mask_left.position = Vector2(0, hole.position.y)
	tutorial_mask_left.size = Vector2(hole.position.x, hole.size.y)
	tutorial_mask_right.position = Vector2(hole.end.x, hole.position.y)
	tutorial_mask_right.size = Vector2(1920.0 - hole.end.x, hole.size.y)

func _render_tutorial_step() -> void:
	var step: Dictionary = TUTORIAL_STEPS[_tutorial_step]
	var target: String = str(step["target"])
	var target_rect: Rect2 = _tutorial_target_rect(target)
	tutorial_title.text = str(step["title"])
	tutorial_body.text = str(step["body"])
	tutorial_step_label.text = "第 %d/7 步" % [_tutorial_step + 1]
	tutorial_next_button.text = "开始守锅！" if _tutorial_step == TUTORIAL_STEPS.size() - 1 else "下一步"
	_set_tutorial_masks(target_rect)
	tutorial_highlight.visible = target != "none"
	if tutorial_highlight.visible:
		tutorial_highlight.position = target_rect.position
		tutorial_highlight.size = target_rect.size
	var card_position: Vector2 = Vector2(600, 110)
	if _tutorial_step == 1 or _tutorial_step == 4:
		card_position = Vector2(600, 430)
	elif _tutorial_step == 3 and _tutorial_tile_rect.position.y < 400.0:
		card_position = Vector2(600, 700)
	elif _tutorial_step == 6:
		card_position = Vector2(600, 420)
	tutorial_card.position = card_position
	var finger_mode: String = str(step["finger"])
	tutorial_finger.visible = finger_mode != "none"
	_finger_dir = Vector2.ZERO
	if tutorial_finger.visible:
		tutorial_finger.size = Vector2(72, 120)
		tutorial_finger.pivot_offset = Vector2(36, 4)
		var anchor: Vector2
		if _tutorial_step == 0:
			anchor = Vector2(_cooker_point().x, _cooker_point().y + 44.0)
		elif finger_mode == "up":
			anchor = Vector2(target_rect.get_center().x, target_rect.end.y + 6.0)
		else:
			anchor = Vector2(target_rect.get_center().x, target_rect.position.y - 6.0)
		tutorial_finger.rotation = 0.0 if finger_mode == "up" else PI
		_finger_base_pos = anchor - tutorial_finger.pivot_offset
		tutorial_finger.position = _finger_base_pos
		_finger_dir = Vector2(0, -1) if finger_mode == "up" else Vector2(0, 1)
	if _tutorial_blocking:
		next_wave_button.disabled = not (_tutorial_step == 4)

func _on_tutorial_button_pressed() -> void:
	start_tutorial(false)

func _on_tower_pressed(tower_id: String) -> void:
	if not bool(tower_available.get(tower_id, false)):
		show_message("当前版本暂不可用")
		return
	selected_ability = ""
	pending_tower = tower_id
	if _tutorial_active and _tutorial_step == 2:
		_tutorial_advance()
	show_message("放置 %s —— 点一个固定槽位" % GameData.get_tower_short_name(tower_id))

func _on_ability_pressed(ability_id: String) -> void:
	var data: Dictionary = _ability_data_cache.get(ability_id, {})
	if data.is_empty():
		return
	if float(ability_cooldowns.get(ability_id, 0.0)) > 0.0:
		return

	var cost: int = int(data.get("cost", 0))
	if Global.rice < cost:
		show_message("米不够啦！")
		_sfx("error")
		return

	if ability_id == "im_going_to_eat":
		if eat_used:
			show_message("本关已经用过了")
			return
		eat_used = true
		Global.set_rice(Global.rice - cost)
		if ability_buttons.has(ability_id):
			ability_buttons[ability_id].disabled = true
			ability_buttons[ability_id].modulate = Color(1, 1, 1, 1)
			ability_buttons[ability_id].text = "吃饭\n已用"
		ability_used.emit(ability_id, Vector2.ZERO)
		show_dialogue("沃要去吃饭了，测试做完叫沃。")
		return

	selected_ability = ability_id
	pending_tower = ""
	show_message("点一个目标释放：%s" % str(data.get("name", "ability")))

func _execute_ability(ability_id: String, world_position: Vector2) -> void:
	var data: Dictionary = _ability_data_cache.get(ability_id, {})
	if data.is_empty():
		return
	var cost: int = int(data.get("cost", 0))
	if Global.rice < cost:
		show_message("米不够啦！")
		_sfx("error")
		selected_ability = ""
		return

	Global.set_rice(Global.rice - cost)
	ability_cooldowns[ability_id] = float(data.get("cooldown", 0.0))
	if ability_buttons.has(ability_id):
		ability_buttons[ability_id].disabled = true

	ability_used.emit(ability_id, world_position)
	selected_ability = ""

func _try_place_tower(world_position: Vector2) -> void:
	var map := get_parent().get_node_or_null("Map")
	var slot: Dictionary = map.get_slot_at(world_position) if map != null else {}
	if slot.is_empty():
		show_message("请点击空的固定槽位")
		_sfx("error")
		show_dialogue(str(PLACE_FAIL_BARKS[randi() % PLACE_FAIL_BARKS.size()]))
		return
	var placed: bool = false
	if get_parent().has_method("add_tower"):
		placed = get_parent().add_tower(pending_tower, str(slot.get("id", "")))
	if placed:
		pending_tower = ""
		show_dialogue(_hire_bark())
		if _tutorial_active and _tutorial_step == 3:
			_tutorial_advance()

func _on_speed_pressed() -> void:
	Global.game_speed = 1.0 if Global.game_speed >= 2.0 else 2.0
	speed_button.text = "速度 %dx" % int(Global.game_speed)
	if get_parent() != null:
		get_parent().set("game_speed", Global.game_speed)

func _on_next_wave_pressed() -> void:
	next_wave_requested.emit()
	notify_wave_started()

func _on_pause_pressed() -> void:
	pause_requested.emit()

func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if not mb.pressed:
		return

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		pending_tower = ""
		selected_ability = ""
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if get_viewport().gui_get_hovered_control() != null:
		return

	var pos: Vector2 = get_canvas_transform().affine_inverse() * mb.position
	if pending_tower != "":
		_try_place_tower(pos)
		return
	if selected_ability != "":
		_execute_ability(selected_ability, pos)
		return
	var map := get_parent().get_node_or_null("Map")
	if map != null and not map.get_slot_at(pos).is_empty():
		show_message("先选一座塔，再点槽位放下")
