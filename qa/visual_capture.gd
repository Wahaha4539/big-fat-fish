extends Node

const TOWER := "rice_ball_launcher"
var output := OS.get_environment("PLAYTEST_OUTPUT")

func _ready() -> void:
	play.call_deferred()

func check(ok: bool, detail: String) -> bool:
	print("CHECK ", "PASS " if ok else "FAIL ", detail)
	if not ok:
		get_tree().quit(1)
	return ok

func click(pos: Vector2) -> void:
	var viewport := get_viewport()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	viewport.push_input(motion, true)
	var hovered := viewport.gui_get_hovered_control()
	print("CLICK pos=", pos, " hover=", hovered.get_path() if hovered else "world", " cursor=", viewport.get_mouse_position())
	for down in [true, false]:
		var button := InputEventMouseButton.new()
		button.position = pos
		button.global_position = pos
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		viewport.push_input(button, true)
	await get_tree().process_frame
	await get_tree().process_frame

func center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size / 2.0)

func snapshot(name_: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := output.path_join(name_ + ".png")
	return check(image.save_png(path) == OK, "%s %s" % [path, image.get_size()])

func open_first_level() -> Node:
	var tree := get_tree()
	if not check(not output.is_empty() and OS.get_user_data_dir().get_file() == output.get_file(), "isolated user:// " + OS.get_user_data_dir()): return null
	if not check(DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() == "Dummy", "display=%s audio=%s" % [DisplayServer.get_name(), AudioServer.get_driver_name()]): return null
	# Keep this observer alive while the normal menu handlers change scenes.
	tree.current_scene = null
	tree.change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await tree.scene_changed
	await tree.create_timer(0.5).timeout
	await click(center(tree.current_scene.campaign_button))
	if not check(tree.current_scene != null and tree.current_scene.name == "LevelSelect", "campaign click opens level select"): return null
	await click(center(tree.current_scene.level_buttons[0]))
	var game := tree.current_scene
	if not check(game != null and game.name == "Game" and Global.current_level == 1, "level 1 click opens game"): return null
	return game

func play() -> void:
	var tree := get_tree()
	var game := await open_first_level()
	if game == null: return
	var hud = game.get_node("HUD")
	if not check(hud._tutorial_active and not game.wave_in_progress, "fresh tutorial before wave 1"): return
	for step in [1, 2]:
		await click(center(hud.tutorial_next_button))
		if not check(hud._tutorial_step == step, "tutorial step %d" % step): return
	await click(center(hud.tower_buttons[TOWER]))
	if not check(hud.pending_tower == TOWER and hud._tutorial_step == 3, "tower button selected"): return
	var map = game.get_node("Map")
	var slot: Dictionary = map.get_slots()[0]
	var before := int(Global.rice)
	var cost := int(GameData.get_tower_data(TOWER).cost)
	await click(map.get_global_transform_with_canvas() * Vector2(slot.pos))
	if not check(game.towers.size() == 1 and map.get_slot_owner(slot.id) == game.towers[0] and game.towers[0].position.is_equal_approx(slot.pos) and Global.rice == before - cost, "slot=%s towers=%d rice=%d->%d cost=%d" % [slot.id, game.towers.size(), before, Global.rice, cost]): return
	await click(center(hud.next_wave_button))
	if not check(game.wave_in_progress and Global.current_wave == 1 and hud._tutorial_step == 5, "wave 1 launched by click"): return
	for i in 2:
		await click(center(hud.tutorial_next_button))
	if not check(not hud._tutorial_active and hud.is_tutorial_done(), "tutorial completed"): return
	await click(center(hud.pause_button))
	var paused_index := int(game.wave_spawner.spawn_index)
	await tree.create_timer(game.wave_spawner.spawn_timer.wait_time * 2.0).timeout
	if not check(Global.game_paused and game.wave_spawner.spawn_index == paused_index, "spawn queue held at %d while paused" % paused_index): return
	await click(center(game.pause_menu.resume_button))
	if not check(not Global.game_paused, "resumed battle"): return
	var started := Time.get_ticks_msec()
	var previous := {}
	var distance := 0.0
	var hits := 0
	var peak := 0
	var elapsed := 0.0
	var first_wave_drained := false
	var captured := false
	while elapsed < 60.0:
		await tree.process_frame
		elapsed = (Time.get_ticks_msec() - started) / 1000.0
		if tree.current_scene != game:
			check(false, "battle ended early at %.2fs" % elapsed)
			return
		var spawner = game.wave_spawner
		if not first_wave_drained and Global.current_wave == 1 and not spawner.is_spawning:
			if not check(spawner.spawn_index == spawner.enemies_to_spawn.size(), "first wave spawned %d/%d" % [spawner.spawn_index, spawner.enemies_to_spawn.size()]): return
			first_wave_drained = true
		if not game.wave_in_progress:
			if not check(PerformanceOptimizer.get_active_enemies().is_empty(), "wave %d settled after enemies cleared" % Global.current_wave): return
			var completed_wave := int(Global.current_wave)
			await click(center(hud.next_wave_button))
			if not check(game.wave_in_progress and Global.current_wave == completed_wave + 1, "continued into wave %d" % Global.current_wave): return
		var current := {}
		for enemy in PerformanceOptimizer.get_active_enemies():
			var id: int = enemy.get_instance_id()
			var pos: Vector2 = enemy.global_position
			var hp := float(enemy.current_hp)
			if previous.has(id):
				distance = maxf(distance, pos.distance_to(previous[id].start))
				if hp < previous[id].hp:
					hits += 1
					if hits == 1: print("First hit at %.2fs: %.1f -> %.1f" % [elapsed, previous[id].hp, hp])
			current[id] = {"hp": hp, "start": previous[id].start if previous.has(id) else pos}
		previous = current
		peak = maxi(peak, current.size())
		if not captured and hits > 0 and not current.is_empty():
			captured = await snapshot("battle")
			if not captured: return
	if not await snapshot("after-60s"): return
	if not check(first_wave_drained and captured and hits > 0 and distance > 20.0, "elapsed=%.2fs peak_enemies=%d displacement=%.1f hp_drops=%d wave=%d bowls=%d" % [elapsed, peak, distance, hits, Global.current_wave, Global.bowls]): return
	print("PLAYTEST PASS")
	tree.quit()
