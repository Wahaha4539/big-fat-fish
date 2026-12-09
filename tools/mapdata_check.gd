extends Node

func _ready() -> void:
	var all_ok: bool = true
	for ch in range(2, 7):
		var data: Dictionary = ChapterMapData.get_chapter(ch)
		var lanes: Array = data.get("lanes", [])
		var slots: Array = data.get("slots", [])
		var extra_pots: Array = data.get("extra_pots", [])
		var in_frame: bool = true
		var edges_ok: bool = true
		for lane in lanes:
			for p in lane:
				in_frame = in_frame and p.x >= 0.0 and p.x <= 1920.0 and p.y >= 0.0 and p.y <= 1080.0
			if lane.is_empty():
				continue
			var horizontal: bool = abs(lane[-1].x - lane[0].x) >= abs(lane[-1].y - lane[0].y)
			if horizontal:
				edges_ok = edges_ok and lane[0].x == 0.0 and lane[-1].x == 1920.0
			else:
				var end_ok: bool = lane[-1].y == 1080.0
				for extra in extra_pots:
					if lane[-1].distance_to(extra.get("pos", Vector2.ZERO)) <= 1.0:
						end_ok = true
				edges_ok = edges_ok and lane[0].y == 0.0 and end_ok
		var min_dist: float = 1e9
		var dists: Array = []
		for slot in slots:
			var d: float = _lane_distance(slot.get("pos", Vector2.ZERO), lanes)
			dists.append(d)
			min_dist = min(min_dist, d)
		for extra in extra_pots:
			var extra_pos: Vector2 = extra.get("pos", Vector2.ZERO)
			in_frame = in_frame and extra_pos.x >= 0.0 and extra_pos.x <= 1920.0 and extra_pos.y >= 0.0 and extra_pos.y <= 1080.0
			var lane_index: int = int(extra.get("lane", -1))
			var aligns: bool = lane_index >= 0 and lane_index < lanes.size() and lanes[lane_index][-1].distance_to(extra_pos) <= 1.0
			edges_ok = edges_ok and aligns
		var ok: bool = in_frame and edges_ok and min_dist >= 110.0
		all_ok = all_ok and ok
		print("ch%d lanes=%d slots=%d pot=%s extra_pots=%d min_slot_dist=%.1f in_frame=%s edges=%s roster=%d boss=%s -> %s" % [
			ch, lanes.size(), slots.size(), str(data.get("pot", {}).get("pos", Vector2.ZERO)),
			extra_pots.size(), min_dist, str(in_frame), str(edges_ok), (data.get("roster", []) as Array).size(),
			str(data.get("boss_id", "")), "OK" if ok else "FAIL"])
		for i in range(slots.size()):
			print("  %s %s %.1fpx" % [str(slots[i].get("id")), str(slots[i].get("pos")), dists[i]])
	print("MAPDATA_RESULT=", "PASS" if all_ok else "FAIL")
	get_tree().quit()

func _lane_distance(point: Vector2, lanes: Array) -> float:
	var best: float = 1e9
	for lane in lanes:
		for i in range(lane.size() - 1):
			best = min(best, _seg_distance(point, lane[i], lane[i + 1]))
	return best

func _seg_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
