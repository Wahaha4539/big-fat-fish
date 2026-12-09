extends Node

const LEVELS := {1: 1, 2: 9, 3: 17, 4: 25, 5: 33, 6: 41}
const EXPECTED_COUNTS := {1: 1, 2: 1, 3: 1, 4: 2, 5: 2, 6: 2}

func _ready() -> void:
	var all_ok: bool = true
	for chapter in [1, 2, 3, 4, 5, 6]:
		var level: int = int(LEVELS[chapter])
		Global.current_level = level
		Global.current_wave = 1
		var scene: Node = load("res://scenes/Game.tscn").instantiate()
		add_child(scene)
		await get_tree().process_frame

		var pots: Array = scene.get("pots")
		var coords: Array = []
		var sources: Array = []
		for pot in pots:
			coords.append("%s@(%.1f,%.1f)" % [pot.name, pot.position.x, pot.position.y])
			sources.append(pot.get_hp_source())

		var same_source: bool = not sources.is_empty()
		for source in sources:
			if source != sources[0]:
				same_source = false

		var hp_sync: bool = true
		var texture_sync: bool = true
		if chapter >= 4 and pots.size() >= 2:
			scene.pot.take_leak_damage(10)
			await get_tree().process_frame
			hp_sync = int(pots[1].current_hp) == int(scene.pot.current_hp)
			texture_sync = pots[1].get_node("Sprite").texture == scene.pot.get_node("Sprite").texture

		var count_ok: bool = pots.size() == int(EXPECTED_COUNTS[chapter])
		var ok: bool = count_ok and same_source and hp_sync and texture_sync
		all_ok = all_ok and ok
		print("POT_CHECK ch%d level=%d count=%d coords=%s same_hp_source=%s hp_sync=%s texture_sync=%s -> %s" % [
			chapter, level, pots.size(), str(coords), str(same_source), str(hp_sync),
			str(texture_sync), "PASS" if ok else "FAIL"])

		scene.queue_free()
		await get_tree().process_frame

	print("POT_RESULT=", "PASS" if all_ok else "FAIL")
	get_tree().quit()
