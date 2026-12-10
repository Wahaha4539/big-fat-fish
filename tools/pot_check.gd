extends Node

# Run with an isolated profile: each leak uses the same signal as an enemy at the cooker.
func _ready() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "done", true)
	config.save("user://tutorial_done.cfg")
	var failures := 0
	for level in [1, 8, 9, 17, 25, 33, 41, 48]:
		Global.current_level = level
		var game = preload("res://scenes/Game.tscn").instantiate()
		add_child(game)
		var primary: PotTarget = game.get_node("PotTarget")
		var pots := game.find_children("*", "PotTarget", true, false)
		if pots.size() != (2 if level >= 25 else 1): failures += 1
		var money := Global.rice
		var expected := 5 if level % 8 == 0 else 3
		if primary.max_hp != expected: failures += 1
		for bite in [0, 1, 1, 2, 99]:
			if bite > 0: Global.emit_signal("enemy_leaked", {"leak": bite})
			expected = maxi(0, expected - bite)
			if Global.bowls != expected or Global.rice != money: failures += 1
			for pot in pots:
				if pot.current_hp != expected or pot.get_hp_source() != primary: failures += 1
				if not is_equal_approx(pot.rice.scale.y, float(expected) / primary.max_hp): failures += 1
				if pot.rice.visible != (expected > 0): failures += 1
				if pot.remaining.text != "锅中 %d/%d 碗" % [expected, primary.max_hp]: failures += 1
			if level == 1 and OS.has_environment("PLAYTEST_OUTPUT"):
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				var path := OS.get_environment("PLAYTEST_OUTPUT").path_join("rice-%d.png" % expected)
				if image.save_png(path) != OK: failures += 1
		print("level=", level, " pots=", pots.size(), " failures=", failures)
		game.queue_free()
		await get_tree().process_frame
	print("POT_RESULT=", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(1 if failures else 0)
