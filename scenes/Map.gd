extends Node2D

const PATH_WIDTH: float = 150.0
const SLOT_RADIUS: float = 64.0
const PAD_ALPHA: float = 0.42
const PAD_PATHS := {
	"sand": "res://assets/art/unified/shared/pads/pad_sand.png",
	"stone": "res://assets/art/unified/shared/pads/pad_stone.png",
	"shell": "res://assets/art/unified/shared/pads/pad_shell.png"
}

var map_size: Vector2i = Vector2i(1920, 1080)
var buildable_tiles: Array = []
var special_tiles: Dictionary = {}
var paths: Array = []
var slots: Array = []
var slot_state: Dictionary = {}
var pot_position: Vector2 = Vector2.ZERO
var extra_pots: Array = []
var _chapter: int = 1
var _slot_textures: Dictionary = {}
var _debug_paths: bool = false

func _ready() -> void:
	queue_redraw()

func generate_map(level: int) -> void:
	clear_map()
	_chapter = Global.get_level_chapter(level)
	var chapter_data: Dictionary = ChapterMapData.get_chapter(_chapter)
	paths = (chapter_data.get("lanes", []) as Array).duplicate(true)
	slots = (chapter_data.get("slots", []) as Array).duplicate(true)
	pot_position = chapter_data.get("pot", {}).get("pos", Vector2.ZERO)
	extra_pots = (chapter_data.get("extra_pots", []) as Array).duplicate(true)
	for slot in slots:
		slot_state[str(slot.get("id", ""))] = null
		var pad: String = str(slot.get("pad", "sand"))
		if not _slot_textures.has(pad) and ResourceLoader.exists(PAD_PATHS.get(pad, PAD_PATHS["sand"])):
			_slot_textures[pad] = load(PAD_PATHS.get(pad, PAD_PATHS["sand"]))
	queue_redraw()

func clear_map() -> void:
	buildable_tiles.clear()
	special_tiles.clear()
	paths.clear()
	slots.clear()
	slot_state.clear()
	pot_position = Vector2.ZERO
	extra_pots.clear()
	queue_redraw()

func get_paths() -> Array:
	return paths

func get_spawn_position(lane_index: int = 0) -> Vector2:
	if lane_index >= 0 and lane_index < paths.size() and not paths[lane_index].is_empty():
		return paths[lane_index][0]
	return Vector2.ZERO

func get_pot_position() -> Vector2:
	return pot_position

func get_extra_pots() -> Array:
	return extra_pots

func get_slots() -> Array:
	return slots

func get_slot_by_id(slot_id: String) -> Dictionary:
	for slot in slots:
		if str(slot.get("id", "")) == slot_id:
			return slot
	return {}

func get_path_width() -> float:
	return PATH_WIDTH

func is_buildable(world_position: Vector2) -> bool:
	return not get_slot_at(world_position).is_empty()

func get_slot_at(world_position: Vector2) -> Dictionary:
	var closest: Dictionary = {}
	var closest_distance := SLOT_RADIUS
	for slot in slots:
		var id := str(slot.get("id", ""))
		if slot_state.get(id) != null:
			continue
		var distance: float = world_position.distance_to(slot.get("pos", Vector2.ZERO))
		if distance <= closest_distance:
			closest_distance = distance
			closest = slot
	if not closest.is_empty() and _distance_to_path(world_position) < PATH_WIDTH * 0.5:
		return {}
	return closest

func occupy_slot(slot_id: String, tower: Node) -> bool:
	if not slot_state.has(slot_id) or slot_state[slot_id] != null:
		return false
	slot_state[slot_id] = tower
	queue_redraw()
	return true

func release_slot(slot_id: String) -> void:
	if slot_state.has(slot_id):
		slot_state[slot_id] = null
		queue_redraw()

func get_slot_owner(slot_id: String) -> Node:
	return slot_state.get(slot_id, null)

func get_tile_type(tile_pos: Vector2i) -> String:
	return "normal"

func tile_to_pixel(point: Vector2) -> Vector2:
	return point

func _distance_to_path(point: Vector2) -> float:
	var best := INF
	for lane in paths:
		for i in range(lane.size() - 1):
			best = min(best, _distance_to_segment(point, lane[i], lane[i + 1]))
	return best

func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var segment := b - a
	if segment.length_squared() <= 0.001:
		return point.distance_to(a)
	var t: float = clampf((point - a).dot(segment) / segment.length_squared(), 0.0, 1.0)
	return point.distance_to(a + segment * t)

func _draw() -> void:
	# The road itself is painted into the unified chapter background; the
	# lane data was measured from that painting, so enemies walk on it.
	# Map only draws the slot pads (and debug lanes when enabled).
	for slot in slots:
		var id := str(slot.get("id", ""))
		if slot_state.get(id) != null:
			continue
		var pos: Vector2 = slot.get("pos", Vector2.ZERO)
		var pad: String = str(slot.get("pad", "sand"))
		var texture: Texture2D = _slot_textures.get(pad, null)
		if texture != null:
			var size := Vector2(128, 128)
			draw_set_transform(pos, 0.0, Vector2(size.x / texture.get_width(), size.y / texture.get_height()))
			draw_texture(texture, -size * 0.5, Color(1, 1, 1, PAD_ALPHA))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-7, 8), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.35, 0.22, 0.12, 0.72))
	if _debug_paths:
		for lane in paths:
			for i in range(lane.size() - 1):
				draw_line(lane[i], lane[i + 1], Color(1, 0.1, 0.1, 0.5), 3.0)
