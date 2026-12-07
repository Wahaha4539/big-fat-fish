extends Node2D

const TILE_SIZE: int = 64
const LANE_MIN_TILES: int = 24
const LANE_BUILD_TRIES: int = 10

# 出生/饭锅固定配色
const COL_SPAWN := Color(0.95, 0.42, 0.38, 0.85)
const COL_COOKER := Color(0.82, 0.86, 0.9, 1.0)
const COL_GRID_ALPHA := 0.05

# 每章路线原型：lanes=路线数，styles=每条路线的折线原型，
# density=可建密度，specials=特殊格数量（种类 → 个数）
const CHAPTER_SPECS := {
	1: {  # 镜子浅滩
		"lanes": 1,
		"styles": ["h_s"],
		"density": 0.78,
		"specials": {"mirror": 5}
	},
	2: {  # 稻田礁
		"lanes": 1,
		"styles": ["h_ss"],
		"density": 0.74,
		"specials": {"paddy": 8}
	},
	3: {  # 剩饭冰箱沟
		"lanes": 2,
		"styles": ["h_s", "h_s"],
		"density": 0.70,
		"specials": {"fridge_vent": 6}
	},
	4: {  # 外包海带办公室
		"lanes": 2,
		"styles": ["h_s", "v_s"],
		"density": 0.68,
		"specials": {"paddy": 3, "mirror": 3}
	},
	5: {  # 评论区溪流
		"lanes": 3,
		"styles": ["h_s", "h_s", "v_s"],
		"density": 0.64,
		"specials": {"mirror": 5}
	},
	6: {  # 无底上下文
		"lanes": 3,
		"styles": ["h_ss", "v_ss", "h_ss"],
		"density": 0.62,
		"specials": {"mirror": 3, "paddy": 3, "fridge_vent": 2}
	}
}

# 每章沙土色系（路径填充/路径边缘）+ 可建格青蓝系（填充/描边）
const CHAPTER_PALETTE := {
	1: {
		"path_fill": Color(0.87, 0.76, 0.53, 0.92),
		"path_edge": Color(0.55, 0.42, 0.25, 0.95),
		"build_fill": Color(0.09, 0.38, 0.42, 0.2),
		"build_line": Color(0.52, 0.88, 0.86, 0.14),
		"grid": Color(0.62, 0.86, 0.92, 0.05)
	},
	2: {
		"path_fill": Color(0.78, 0.82, 0.58, 0.92),
		"path_edge": Color(0.42, 0.48, 0.28, 0.95),
		"build_fill": Color(0.1, 0.38, 0.44, 0.2),
		"build_line": Color(0.5, 0.88, 0.82, 0.14),
		"grid": Color(0.66, 0.9, 0.78, 0.05)
	},
	3: {
		"path_fill": Color(0.85, 0.92, 0.96, 0.92),
		"path_edge": Color(0.45, 0.58, 0.7, 0.95),
		"build_fill": Color(0.1, 0.34, 0.48, 0.2),
		"build_line": Color(0.5, 0.84, 0.94, 0.14),
		"grid": Color(0.62, 0.86, 0.96, 0.05)
	},
	4: {
		"path_fill": Color(0.93, 0.86, 0.7, 0.92),
		"path_edge": Color(0.6, 0.5, 0.32, 0.95),
		"build_fill": Color(0.12, 0.3, 0.48, 0.2),
		"build_line": Color(0.52, 0.8, 0.92, 0.14),
		"grid": Color(0.74, 0.86, 0.9, 0.05)
	},
	5: {
		"path_fill": Color(0.86, 0.8, 0.92, 0.92),
		"path_edge": Color(0.52, 0.44, 0.64, 0.95),
		"build_fill": Color(0.2, 0.28, 0.52, 0.2),
		"build_line": Color(0.66, 0.76, 0.98, 0.14),
		"grid": Color(0.8, 0.76, 0.96, 0.05)
	},
	6: {
		"path_fill": Color(0.8, 0.7, 0.88, 0.92),
		"path_edge": Color(0.48, 0.34, 0.62, 0.95),
		"build_fill": Color(0.26, 0.24, 0.54, 0.2),
		"build_line": Color(0.76, 0.66, 0.98, 0.14),
		"grid": Color(0.82, 0.72, 0.98, 0.05)
	}
}

# 特殊格按种类上色（不是按章节），图例一致
const SPECIAL_STYLE := {
	"mirror": {
		"fill": Color(0.72, 0.86, 0.98, 0.24),
		"line": Color(0.55, 0.78, 1.0, 0.6)
	},
	"paddy": {
		"fill": Color(0.72, 0.94, 0.62, 0.24),
		"line": Color(0.48, 0.85, 0.42, 0.6)
	},
	"fridge_vent": {
		"fill": Color(0.66, 0.92, 0.98, 0.24),
		"line": Color(0.42, 0.85, 0.95, 0.6)
	}
}

var map_size: Vector2i = Vector2i(30, 15)
var buildable_tiles: Array = []
var special_tiles: Dictionary = {}
var paths: Array = []

var _path_tiles: Dictionary = {}
var _chapter: int = 1
var _palette: Dictionary = {}
var _decor: Array = []
var _pad_boxes: Dictionary = {}

func _ready() -> void:
	_palette = CHAPTER_PALETTE[1]
	queue_redraw()

# ---------------------------------------------------------------------------
# 对外接口
# ---------------------------------------------------------------------------

func generate_map(level: int) -> void:
	clear_map()
	_chapter = Global.get_level_chapter(level)
	_palette = CHAPTER_PALETTE.get(_chapter, CHAPTER_PALETTE[1])

	var spec: Dictionary = CHAPTER_SPECS.get(_chapter, CHAPTER_SPECS[1])
	var styles: Array = (spec["styles"] as Array).duplicate()
	var lane_count: int = int(spec["lanes"])
	var density: float = float(spec["density"])

	# Boss 关（每章第 8 关）：+1 条路线（上限 3），密度 -0.04
	var in_chapter: int = Global.get_level_in_chapter(level)
	var is_boss_level: bool = (level % 8 == 0) or (in_chapter == 8)
	if is_boss_level:
		lane_count = min(3, lane_count + 1)
		density -= 0.04
		while styles.size() < lane_count:
			styles.append(styles[styles.size() - 1])

	# 章内递进：第 5 关起密度再 -0.03
	if in_chapter >= 5:
		density -= 0.03

	density = clamp(density, 0.35, 0.85)

	var rng := RandomNumberGenerator.new()
	rng.seed = level * 1000 + _chapter * 17

	paths = _build_lanes(rng, styles, lane_count)
	for lane in paths:
		_mark_path_tiles(lane)

	_build_buildable_tiles(rng, density)
	_generate_special_tiles(rng, spec["specials"] as Dictionary)
	_build_decor(rng)
	queue_redraw()

func clear_map() -> void:
	buildable_tiles.clear()
	special_tiles.clear()
	paths.clear()
	_path_tiles.clear()
	queue_redraw()

func _build_decor(rng: RandomNumberGenerator) -> void:
	_decor.clear()
	var decor_kinds: Array[String] = [
		"seagrass", "seagrass", "coral", "shell", "pebble", "bubble", "sand_ripple", "star"
	]
	var target_count: int = rng.randi_range(180, 240)
	var attempts: int = 0
	while _decor.size() < target_count and attempts < target_count * 8:
		attempts += 1
		var tile: Vector2i = Vector2i(rng.randi_range(1, map_size.x - 2), rng.randi_range(1, map_size.y - 2))
		if _path_tiles.has(tile) or special_tiles.has(tile):
			continue
		var on_buildable: bool = buildable_tiles.has(tile)
		var local_x: float = rng.randf_range(8.0, 56.0)
		var local_y: float = rng.randf_range(8.0, 56.0)
		# Keep buildable centers readable: place decoration near a tile edge instead.
		if on_buildable:
			local_x = 10.0 if rng.randf() < 0.5 else 54.0
			local_y = rng.randf_range(12.0, 52.0)
		_decor.append({
			"kind": decor_kinds[rng.randi_range(0, decor_kinds.size() - 1)],
			"pos": Vector2(tile.x * TILE_SIZE + local_x, tile.y * TILE_SIZE + local_y),
			"r": rng.randf_range(2.0, 5.0),
			"alpha": rng.randf_range(0.25, 0.6),
			"scale": rng.randf_range(0.75, 1.25),
			"angle": rng.randf_range(-0.35, 0.35)
			})

func tile_to_pixel(t: Vector2) -> Vector2:
	return Vector2(t.x * TILE_SIZE + TILE_SIZE * 0.5, t.y * TILE_SIZE + TILE_SIZE * 0.5)

func is_buildable(tile_pos: Vector2i) -> bool:
	return buildable_tiles.has(tile_pos)

func get_tile_type(tile_pos: Vector2i) -> String:
	return str(special_tiles.get(tile_pos, "normal"))

func get_paths() -> Array:
	return paths

# ---------------------------------------------------------------------------
# 路线生成：每章一种原型，确定性随机，长度下限 LANE_MIN_TILES
# ---------------------------------------------------------------------------

func _build_lanes(rng: RandomNumberGenerator, styles: Array, lane_count: int) -> Array:
	var lanes: Array = []

	var h_count: int = 0
	var v_count: int = 0
	for i in range(lane_count):
		var style: String = str(styles[i])
		if style.begins_with("h"):
			h_count += 1
		else:
			v_count += 1

	var h_index: int = 0
	var v_index: int = 0

	for i in range(lane_count):
		var style: String = str(styles[i])
		var row_band := Vector2i(2, 12)
		var col_band := Vector2i(2, 27)

		if style.begins_with("h"):
			row_band = _row_band(h_index, h_count)
			h_index += 1
		else:
			col_band = _col_band(v_index, v_count)
			v_index += 1

		var lane: Array = _build_lane_with_length(rng, style, row_band, col_band)
		lanes.append(lane)

	return lanes

func _row_band(index: int, count: int) -> Vector2i:
	if count <= 1:
		return Vector2i(2, 12)
	if count == 2:
		return Vector2i(2, 5) if index == 0 else Vector2i(9, 12)
	if index == 0:
		return Vector2i(2, 4)
	elif index == 1:
		return Vector2i(6, 8)
	return Vector2i(10, 12)

func _col_band(index: int, count: int) -> Vector2i:
	if count <= 1:
		return Vector2i(2, 27)
	return Vector2i(2, 13) if index == 0 else Vector2i(16, 27)

func _build_lane_with_length(rng: RandomNumberGenerator, style: String,
		row_band: Vector2i, col_band: Vector2i) -> Array:
	var lane: Array = []

	# 最多重抽 LANE_BUILD_TRIES 次以命中长度下限
	for attempt in range(LANE_BUILD_TRIES):
		lane = _make_lane(rng, style, row_band, col_band, attempt)
		if _lane_length(lane) >= LANE_MIN_TILES:
			return lane

	# 兜底：拉满整幅地图的确定性长路线
	return _make_fallback_lane(style)

func _make_lane(rng: RandomNumberGenerator, style: String,
		row_band: Vector2i, col_band: Vector2i, attempt: int) -> Array:
	match style:
		"h_s":
			return _make_h_single(rng, row_band, attempt)
		"h_ss":
			return _make_h_double(rng, row_band, attempt)
		"v_s":
			return _make_v_single(rng, col_band, attempt)
		"v_ss":
			return _make_v_double(rng, col_band, attempt)
		_:
			return _make_h_single(rng, row_band, attempt)

# 水平：起点 x=1 → 终点 x=28，一个 S 弯（两个转折点）
func _make_h_single(rng: RandomNumberGenerator, band: Vector2i, attempt: int) -> Array:
	var y0: int = rng.randi_range(band.x, band.y)
	var y1: int = rng.randi_range(band.x, band.y)
	if y1 == y0:
		y1 = clamp(y0 + (3 if band.x + 3 <= band.y else -3), 1, 13)

	var spread: int = attempt * 2
	var mid_lo: int = clamp(11 - spread, 6, 20)
	var mid_hi: int = clamp(18 + spread, mid_lo + 2, 23)
	var mid_x: int = rng.randi_range(mid_lo, mid_hi)

	return [
		Vector2(1, y0),
		Vector2(mid_x, y0),
		Vector2(mid_x, y1),
		Vector2(28, y1)
	]

# 水平：双 S 弯（中段多一个转折）
func _make_h_double(rng: RandomNumberGenerator, band: Vector2i, attempt: int) -> Array:
	var y0: int = rng.randi_range(band.x, band.y)
	var y1: int = rng.randi_range(band.x, band.y)
	var y2: int = rng.randi_range(band.x, band.y)
	if y1 == y0:
		y1 = clamp(y0 + 2, 1, 13)
	if y2 == y1:
		y2 = clamp(y1 + 2, 1, 13)

	var spread: int = attempt
	var m1: int = rng.randi_range(clamp(9 - spread, 5, 16), clamp(13 + spread, 8, 20))
	var m2: int = rng.randi_range(clamp(18 - spread, 12, 22), clamp(22 + spread, 16, 26))
	if m2 <= m1 + 2:
		m2 = min(26, m1 + 3)

	return [
		Vector2(1, y0),
		Vector2(m1, y0),
		Vector2(m1, y1),
		Vector2(m2, y1),
		Vector2(m2, y2),
		Vector2(28, y2)
	]

# 垂直：起点 y=1 → 终点 y=13，一个 S 弯；横向跨度保证总长 ≥ 24
func _make_v_single(rng: RandomNumberGenerator, band: Vector2i, attempt: int) -> Array:
	var lo: int = band.x
	var hi: int = band.y
	var min_gap: int = 12

	if hi - lo < min_gap:
		lo = clamp(lo, 3, 8)
		hi = clamp(hi, 21, 26)

	var x0: int = rng.randi_range(clamp(lo, 3, 8), clamp(lo + 4, 3, 10))
	var x1: int = rng.randi_range(clamp(hi - 4, 18, 22), clamp(hi, 21, 26))
	if x1 - x0 < min_gap:
		x1 = min(26, x0 + min_gap)

	var mid_y: int = rng.randi_range(clamp(5 - attempt, 3, 9), clamp(9 + attempt, 6, 11))

	return [
		Vector2(x0, 1),
		Vector2(x0, mid_y),
		Vector2(x1, mid_y),
		Vector2(x1, 13)
	]

# 垂直：双 S 弯，横向两段跨度都足够
func _make_v_double(rng: RandomNumberGenerator, band: Vector2i, attempt: int) -> Array:
	var x0: int = rng.randi_range(3, 7)
	var x1: int = rng.randi_range(11, 16)
	var x2: int = rng.randi_range(22, 27)
	if x1 <= x0 + 3:
		x1 = min(16, x0 + 4)
	if x2 <= x1 + 5:
		x2 = min(27, x1 + 6)

	var y_a: int = rng.randi_range(clamp(3 - attempt, 2, 4), clamp(5, 4, 6))
	var y_b: int = rng.randi_range(clamp(9, 8, 10), clamp(11 + attempt, 10, 12))

	return [
		Vector2(x0, 1),
		Vector2(x0, y_a),
		Vector2(x1, y_a),
		Vector2(x1, y_b),
		Vector2(x2, y_b),
		Vector2(x2, 13)
	]

# 长度兜底（极少数情况下重抽 10 次仍不达标时使用）
func _make_fallback_lane(style: String) -> Array:
	if style.begins_with("v"):
		return [
			Vector2(3, 1),
			Vector2(3, 6),
			Vector2(26, 6),
			Vector2(26, 13)
		]
	return [
		Vector2(1, 3),
		Vector2(14, 3),
		Vector2(14, 11),
		Vector2(28, 11)
	]

func _lane_length(lane: Array) -> int:
	var total: int = 1
	for i in range(lane.size() - 1):
		var a: Vector2 = lane[i]
		var b: Vector2 = lane[i + 1]
		total += int(abs(b.x - a.x) + abs(b.y - a.y))
	return total

func _mark_path_tiles(lane: Array) -> void:
	for i in range(lane.size() - 1):
		var a: Vector2 = lane[i]
		var b: Vector2 = lane[i + 1]
		var cx: int = int(a.x)
		var cy: int = int(a.y)
		var ex: int = int(b.x)
		var ey: int = int(b.y)

		_path_tiles[Vector2i(cx, cy)] = true
		while cx != ex or cy != ey:
			if cx != ex:
				cx += 1 if ex > cx else -1
			elif cy != ey:
				cy += 1 if ey > cy else -1
			_path_tiles[Vector2i(cx, cy)] = true

func _is_next_to_path(t: Vector2i) -> bool:
	return _path_tiles.has(t + Vector2i(1, 0)) \
		or _path_tiles.has(t + Vector2i(-1, 0)) \
		or _path_tiles.has(t + Vector2i(0, 1)) \
		or _path_tiles.has(t + Vector2i(0, -1))

# ---------------------------------------------------------------------------
# 可建格 / 特殊格
# ---------------------------------------------------------------------------

func _build_buildable_tiles(rng: RandomNumberGenerator, density: float) -> void:
	buildable_tiles.clear()
	for x in range(1, map_size.x - 1):
		for y in range(1, map_size.y - 1):
			var t := Vector2i(x, y)
			# foot room 规则：路径格及其上下左右相邻格不可建
			if _path_tiles.has(t):
				continue
			if _is_next_to_path(t):
				continue
			if rng.randf() < density:
				buildable_tiles.append(t)

func _generate_special_tiles(rng: RandomNumberGenerator, specials: Dictionary) -> void:
	special_tiles.clear()
	if buildable_tiles.is_empty() or specials.is_empty():
		return

	# 只在非边缘、且未被占用的可建格里挑
	var pool: Array = []
	for tile in buildable_tiles:
		var t: Vector2i = tile
		if t.x >= 2 and t.x <= map_size.x - 3 and t.y >= 2 and t.y <= map_size.y - 3:
			pool.append(t)
	if pool.is_empty():
		pool = buildable_tiles.duplicate()

	pool.shuffle()

	var cursor: int = 0
	for kind in specials.keys():
		var amount: int = int(specials[kind])
		for i in range(amount):
			if cursor >= pool.size():
				return
			var t: Vector2i = pool[cursor]
			cursor += 1
			special_tiles[t] = str(kind)

# ---------------------------------------------------------------------------
# 绘制
# ---------------------------------------------------------------------------

func _pad_box(fill: Color, line: Color, border: int, radius: int, key: String) -> StyleBoxFlat:
	if _pad_boxes.has(key):
		return _pad_boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	_pad_boxes[key] = sb
	return sb

func _draw() -> void:
	_draw_grid()
	_draw_decor()
	_draw_buildable()
	_draw_specials()
	for i in range(paths.size()):
		var lane: Array = paths[i]
		_draw_lane(lane)
		if not lane.is_empty():
			_draw_spawn(lane[0], lane)
			if i > 0 and lane.size() > 1:
				_draw_lane_end(lane[lane.size() - 1])
	if not paths.is_empty() and not paths[0].is_empty():
		_draw_cooker(paths[0][paths[0].size() - 1])

func _draw_grid() -> void:
	var w: float = map_size.x * TILE_SIZE
	var h: float = map_size.y * TILE_SIZE
	var grid_color: Color = _palette.get("grid", Color(0.62, 0.86, 0.92, COL_GRID_ALPHA))
	for x in range(map_size.x + 1):
		draw_line(Vector2(x * TILE_SIZE, 0), Vector2(x * TILE_SIZE, h), grid_color, 1.0)
	for y in range(map_size.y + 1):
		draw_line(Vector2(0, y * TILE_SIZE), Vector2(w, y * TILE_SIZE), grid_color, 1.0)

func _draw_decor() -> void:
	for d in _decor:
		var pos: Vector2 = d["pos"]
		var kind: String = str(d["kind"])
		var radius: float = float(d["r"])
		var alpha: float = float(d["alpha"])
		var scale: float = float(d["scale"])
		var angle: float = float(d["angle"])
		match kind:
			"seagrass":
				var grass_color: Color = Color(0.25, 0.78, 0.5, alpha)
				for blade in range(3):
					var base: Vector2 = pos + Vector2((blade - 1) * 4.0, 8.0) * scale
					var lean: float = (blade - 1) * 3.0
					var tip: Vector2 = base + Vector2(lean, -rngf_for_decor(radius, scale) * 5.0 - 20.0 * scale)
					draw_line(base, tip, grass_color, 2.0 * scale, true)
					draw_arc(base + (tip - base) * 0.48, 7.0 * scale, -PI * 0.78, -PI * 0.08, 8, grass_color, 1.5 * scale)
			"coral":
				var coral_color: Color = Color(1.0, 0.42, 0.36, alpha)
				if int(radius * 10.0) % 2 == 0:
					coral_color = Color(1.0, 0.62, 0.3, alpha)
				draw_circle(pos, 5.0 * scale, coral_color)
				draw_circle(pos + Vector2(7, -3) * scale, 3.5 * scale, coral_color.lightened(0.12))
				draw_circle(pos + Vector2(-6, 2) * scale, 3.0 * scale, coral_color.darkened(0.08))
			"shell":
				var shell_color: Color = Color(1.0, 0.86, 0.68, alpha)
				var shell_center: Vector2 = pos + Vector2(0, 3) * scale
				draw_arc(shell_center, 8.0 * scale, PI, TAU, 12, shell_color, 2.0 * scale)
				for rib in range(3):
					var x: float = (rib - 1) * 4.0 * scale
					draw_line(shell_center, shell_center + Vector2(x, -7.0 * scale), shell_color, 1.0 * scale)
			"pebble":
				var pebble_color: Color = Color(0.38, 0.55, 0.64, alpha)
				var pebble_size: Vector2 = Vector2(8.0, 4.5) * scale
				var pebble_points: PackedVector2Array = PackedVector2Array([
					pos + Vector2(-pebble_size.x, 0), pos + Vector2(-pebble_size.x * 0.45, -pebble_size.y),
					pos + Vector2(pebble_size.x * 0.65, -pebble_size.y * 0.75), pos + Vector2(pebble_size.x, 0),
					pos + Vector2(pebble_size.x * 0.45, pebble_size.y), pos + Vector2(-pebble_size.x * 0.65, pebble_size.y * 0.75)
				])
				draw_colored_polygon(pebble_points, pebble_color)
				draw_polyline(pebble_points, pebble_color.lightened(0.25), 1.0)
			"bubble":
				var bubble_color: Color = Color(0.72, 0.92, 1.0, alpha * 0.65)
				draw_arc(pos, radius * 2.0, 0.0, TAU, 14, bubble_color, 1.4)
				draw_arc(pos + Vector2(radius * 2.6, -radius * 1.7), radius, 0.0, TAU, 12, bubble_color, 1.0)
			"sand_ripple":
				var ripple_color: Color = Color(1.0, 0.9, 0.7, alpha * 0.7)
				for ripple in range(2):
					var offset: Vector2 = Vector2(0, float(ripple) * 5.0 * scale)
					draw_arc(pos + offset, 9.0 * scale, PI * 0.12 + angle, PI * 0.88 + angle, 10, ripple_color, 1.3 * scale)
			"star":
				var star_color: Color = Color(1.0, 0.94, 0.7, alpha * 0.8)
				var star: PackedVector2Array = PackedVector2Array([
					pos + Vector2(0, -radius * 2.2), pos + Vector2(radius * 0.7, -radius * 0.7),
					pos + Vector2(radius * 2.2, 0), pos + Vector2(radius * 0.7, radius * 0.7),
					pos + Vector2(0, radius * 2.2), pos + Vector2(-radius * 0.7, radius * 0.7),
					pos + Vector2(-radius * 2.2, 0), pos + Vector2(-radius * 0.7, -radius * 0.7)
				])
				draw_colored_polygon(star, star_color)

func rngf_for_decor(radius: float, scale: float) -> float:
	return radius * 2.0 + scale * 4.0

func _draw_buildable() -> void:
	var fill: Color = _palette.get("build_fill", Color(0.09, 0.38, 0.42, 0.2))
	fill.a *= 0.5
	var line: Color = _palette.get("build_line", Color(0.52, 0.88, 0.86, 0.14))
	var sb := _pad_box(fill, line, 1, 12, "build_%d" % _chapter)
	var dot := Color(line.r, line.g, line.b, min(0.28, line.a * 1.6))
	for tile in buildable_tiles:
		var p: Vector2 = Vector2(tile.x * TILE_SIZE, tile.y * TILE_SIZE)
		var rect := Rect2(p + Vector2(8, 8), Vector2(TILE_SIZE - 16, TILE_SIZE - 16))
		draw_style_box(sb, rect)
		draw_circle(p + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5), 1.5, dot)

func _draw_specials() -> void:
	for tile in special_tiles.keys():
		var kind: String = str(special_tiles[tile])
		var style: Dictionary = SPECIAL_STYLE.get(kind, SPECIAL_STYLE["mirror"])
		var fill: Color = style["fill"]
		var line: Color = style["line"]

		var p: Vector2 = Vector2(tile.x * TILE_SIZE, tile.y * TILE_SIZE)
		var rect := Rect2(p + Vector2(4, 4), Vector2(TILE_SIZE - 8, TILE_SIZE - 8))
		draw_style_box(_pad_box(fill, line, 2, 12, "special_" + kind), rect)

		var c: Vector2 = tile_to_pixel(tile)
		match kind:
			"mirror":
				var diamond := PackedVector2Array([
					c + Vector2(0, -14), c + Vector2(12, 0),
					c + Vector2(0, 14), c + Vector2(-12, 0)
				])
				draw_colored_polygon(diamond, Color(0.85, 0.93, 1.0, 0.55))
				draw_polyline(PackedVector2Array([
					diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]
				]), line, 2.0)
				var inner := PackedVector2Array([
					c + Vector2(0, -6), c + Vector2(5, 0),
					c + Vector2(0, 6), c + Vector2(-5, 0)
				])
				draw_colored_polygon(inner, Color(1, 1, 1, 0.85))
			"paddy":
				for i in range(3):
					var x: float = c.x - 12.0 + i * 12.0
					draw_line(Vector2(x, c.y + 9), Vector2(x, c.y - 11),
						Color(0.72, 0.95, 0.55, 0.75), 2.5)
					draw_line(Vector2(x, c.y - 11), Vector2(x - 4, c.y - 15),
						Color(0.72, 0.95, 0.55, 0.6), 2.0)
					draw_line(Vector2(x, c.y - 11), Vector2(x + 4, c.y - 15),
						Color(0.72, 0.95, 0.55, 0.6), 2.0)
				draw_line(Vector2(c.x - 14, c.y + 11), Vector2(c.x + 14, c.y + 11),
					Color(0.85, 0.95, 0.6, 0.6), 2.0)
			_:
				var snow := Color(0.75, 0.96, 1.0, 0.8)
				for k in range(3):
					var dir := Vector2(cos(k * PI / 3.0), sin(k * PI / 3.0))
					draw_line(c - dir * 12.0, c + dir * 12.0, snow, 2.0)
				draw_circle(c, 2.5, snow)

func _draw_lane(lane: Array) -> void:
	var fill: Color = _palette.get("path_fill", Color(0.87, 0.76, 0.53, 0.92))
	var edge: Color = _palette.get("path_edge", Color(0.55, 0.42, 0.25, 0.95))

	# 柔和投影 → 描边带 → 内芯带 → 圆头拐点 → 中央虚点小径
	for i in range(lane.size() - 1):
		var a0: Vector2 = tile_to_pixel(lane[i])
		var b0: Vector2 = tile_to_pixel(lane[i + 1])
		var d0: Vector2 = b0 - a0
		if d0.length() < 0.01:
			continue
		var n0 := Vector2(-d0.normalized().y, d0.normalized().x)
		_draw_ribbon(a0 + Vector2(0, 4), b0 + Vector2(0, 4), n0, 62.0, Color(0.05, 0.1, 0.14, 0.10))

	for i in range(lane.size() - 1):
		var a: Vector2 = tile_to_pixel(lane[i])
		var b: Vector2 = tile_to_pixel(lane[i + 1])
		var d: Vector2 = b - a
		if d.length() < 0.01:
			continue
		d = d.normalized()
		var n := Vector2(-d.y, d.x)
		_draw_ribbon(a, b, n, 58.0, edge)
		_draw_ribbon(a, b, n, 50.0, fill)

	for point in lane:
		var pc: Vector2 = tile_to_pixel(point)
		draw_circle(pc, 29.0, edge)
		draw_circle(pc, 25.0, fill)

	var dot_col := Color(min(1.0, fill.r + 0.18), min(1.0, fill.g + 0.18), min(1.0, fill.b + 0.18), 0.55)
	for i in range(lane.size() - 1):
		var a: Vector2 = tile_to_pixel(lane[i])
		var b: Vector2 = tile_to_pixel(lane[i + 1])
		var seg: Vector2 = b - a
		var steps: int = int(seg.length() / 48.0)
		for s in range(1, steps + 1):
			draw_circle(a + seg * (float(s) / float(steps + 1)), 3.5, dot_col)

func _draw_ribbon(a: Vector2, b: Vector2, n: Vector2, width: float, color: Color) -> void:
	var half: float = width * 0.5
	var quad := PackedVector2Array([
		a + n * half, b + n * half, b - n * half, a - n * half
	])
	draw_colored_polygon(quad, color)

func _draw_spawn(tile: Vector2, lane: Array) -> void:
	var c: Vector2 = tile_to_pixel(tile)
	draw_circle(c, 30.0, Color(0.05, 0.08, 0.12, 0.35))
	draw_circle(c, 23.0, COL_SPAWN)
	draw_arc(c, 27.0, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.5)

	var arrow_dir: Vector2 = Vector2.RIGHT
	if lane.size() > 1:
		arrow_dir = (tile_to_pixel(lane[1]) - c).normalized()
	var tip: Vector2 = c + arrow_dir * 29.0
	var side: Vector2 = Vector2(-arrow_dir.y, arrow_dir.x)
	var tri := PackedVector2Array([tip, c + side * 13.0, c - side * 13.0])
	draw_colored_polygon(tri, Color(1.0, 0.9, 0.85, 0.95))

func _draw_lane_end(tile: Vector2) -> void:
	var c: Vector2 = tile_to_pixel(tile)
	draw_circle(c, 25.0, Color(0.05, 0.08, 0.12, 0.28))
	draw_arc(c, 21.0, 0.0, TAU, 32, COL_SPAWN, 4.0)
	draw_arc(c, 14.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.72, 0.9), 2.0)
	draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), Color(1.0, 0.9, 0.72, 0.85), 2.0)

func _draw_cooker(tile: Vector2) -> void:
	var c: Vector2 = tile_to_pixel(tile)
	draw_circle(c + Vector2(0, 16), 34.0, Color(0.03, 0.06, 0.1, 0.3))
	draw_circle(c + Vector2(0, 6), 28.0, COL_COOKER.darkened(0.25))
	draw_circle(c + Vector2(0, 2), 24.0, COL_COOKER)
	draw_rect(Rect2(c + Vector2(-28, 2), Vector2(56, 8)), Color(0.55, 0.6, 0.68, 1.0), true)
	draw_circle(c + Vector2(0, -14), 20.0, Color(0.66, 0.72, 0.8, 1.0))
	draw_circle(c + Vector2(0, -18), 6.0, Color(0.4, 0.45, 0.52, 1.0))
	draw_circle(c + Vector2(0, -6), 15.0, Color(1.0, 0.97, 0.9, 0.95))

	# 静态蒸汽团（不在 _process 里持续重绘整张地图）
	var puffs := [
		{"offset": Vector2(-6, -36), "radius": 6.0, "alpha": 0.45},
		{"offset": Vector2(2, -48), "radius": 8.0, "alpha": 0.32},
		{"offset": Vector2(-3, -62), "radius": 10.0, "alpha": 0.2}
	]
	for puff in puffs:
		draw_circle(c + (puff["offset"] as Vector2), float(puff["radius"]),
			Color(1, 1, 1, float(puff["alpha"])))

func _ellipse(center: Vector2, size: Vector2, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(points):
		var angle: float = TAU * float(i) / float(points)
		out.append(center + Vector2(cos(angle) * size.x, sin(angle) * size.y))
	return out
