extends "res://qa/visual_capture.gd"

const DEFENSE := "jellyfish_coil"
const SLOT_ORDER := [0, 1, 7, 2, 8, 4, 10, 5, 11, 3, 6, 9]
var next_slot := 0
var waves_cleared: Array[int] = []

func purchase_defenses(game: Node) -> bool:
	var cost := int(GameData.get_tower_data(DEFENSE).cost)
	while next_slot < SLOT_ORDER.size() and Global.rice >= cost:
		var slot: Dictionary = game.map.get_slots()[SLOT_ORDER[next_slot]]
		await click(center(game.hud.tower_buttons[DEFENSE]))
		if not check(game.hud.pending_tower == DEFENSE, "selected affordable coil"): return false
		var before := Global.rice
		await click(game.map.get_global_transform_with_canvas() * Vector2(slot.pos))
		if not check(game.map.get_slot_owner(slot.id) != null and Global.rice == before - cost, "bought %s at %s rice=%d->%d" % [DEFENSE, slot.id, before, Global.rice]): return false
		next_slot += 1
	return true

func press_action(action: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		get_viewport().push_input(event, true)
	await get_tree().process_frame

func match_state(game: Node) -> Array:
	return [Global.current_wave, Global.rice, Global.bowls, Global.meal_tickets, game.towers.size(),
		game.wave_spawner.spawn_index, PerformanceOptimizer.get_active_enemies().size(),
		game.hud.pending_tower, game.hud.selected_ability, Global.game_speed, game.wave_in_progress]

func play() -> void:
	var win := OS.get_environment("PLAYTEST_MODE") == "full-level"
	var outcome := "victory" if win else "defeat"
	var tree := get_tree()
	var game := await open_first_level()
	if game == null: return
	var hud = game.hud
	Global.wave_completed.connect(func(wave: int): waves_cleared.append(wave))
	await click(center(hud.tutorial_skip_button))
	if not check(game.wave_in_progress and Global.current_wave == 1 and not hud._tutorial_active, "skip tutorial starts first wave"): return
	if win and not await purchase_defenses(game): return
	var deadline := Time.get_ticks_msec() + 275000
	while not hud.victory_screen.visible and not hud.defeat_screen.visible:
		await tree.process_frame
		if Time.get_ticks_msec() >= deadline:
			check(false, "timed out on wave %d" % Global.current_wave)
			return
		if not game.wave_in_progress and not hud.victory_screen.visible and not hud.defeat_screen.visible:
			var previous := Global.current_wave
			if not check(waves_cleared.back() == previous and PerformanceOptimizer.get_active_enemies().is_empty(), "cleared wave %d rice=%d bowls=%d" % [previous, Global.rice, Global.bowls]): return
			if win and not await purchase_defenses(game): return
			await click(center(hud.next_wave_button))
			if not check(game.wave_in_progress and Global.current_wave == previous + 1, "next wave click starts %d" % [previous + 1]): return
			if Global.current_wave == 2:
				await tree.create_timer(3.0).timeout
				if not await snapshot("wave-2"): return
	var screen = hud.victory_screen if win else hud.defeat_screen
	if not await snapshot(outcome): return
	if not check(screen.visible and hud.victory_screen.visible != hud.defeat_screen.visible and not game.wave_in_progress and (Global.bowls > 0 if win else Global.bowls == 0), "%s wave=%d rice=%d bowls=%d completed=%s" % [outcome, Global.current_wave, Global.rice, Global.bowls, waves_cleared]): return
	var expected_waves := GameData.get_wave_count(1) if win else Global.current_wave - 1
	if not check(waves_cleared == range(1, expected_waves + 1), "all completed waves settled once"): return
	var save := ConfigFile.new()
	if not check(save.load(Global.SAVE_PATH) == OK, "read isolated progress"): return
	var stars := GameBalance.calculate_stars(Global.bowls, game.get_node("PotTarget").max_hp)
	if not check((stars > 0) == win and save.get_value("stars", "level_1", 0) == stars and save.get_value("player", "meal_tickets", 0) == stars and save.get_value("progress", "level_2", false) == win, "saved stars=%d tickets=%d next unlocked=%s" % [stars, Global.meal_tickets, win]): return
	if win and not check(screen.stars_earned == stars, "screen shows earned stars"): return
	var before := match_state(game)
	await click(center(hud.tower_buttons[DEFENSE]))
	await click(game.map.get_global_transform_with_canvas() * Vector2(game.map.get_slots()[1].pos))
	await click(center(hud.next_wave_button))
	await click(center(hud.speed_button))
	await press_action("next_wave")
	await press_action("pause")
	await tree.create_timer(game.wave_spawner.spawn_timer.wait_time * 2).timeout
	if not check(screen.visible and not game.pause_menu.visible and before == match_state(game), "terminal input and two spawn intervals preserve %s" % [before]): return
	var old_game := game.get_instance_id()
	await click(center(screen.next_button if win else screen.restart_button))
	game = tree.current_scene
	var level := 2 if win else 1
	var fresh := LevelGenerator.generate_level_data(level)
	if not check(game != null and game.name == "Game" and game.get_instance_id() != old_game and Global.current_level == level and Global.current_wave == 1 and game.wave_in_progress and not Global.game_paused and game.towers.is_empty() and Global.rice == fresh.starting_rice and Global.bowls == fresh.bowls, "fresh level=%d wave=%d rice=%d bowls=%d" % [Global.current_level, Global.current_wave, Global.rice, Global.bowls]): return
	var initial_index := int(game.wave_spawner.spawn_index)
	await tree.create_timer(game.wave_spawner.spawn_timer.wait_time * 1.5).timeout
	if not check(game.wave_spawner.spawn_index > initial_index, "fresh level spawns after transition"): return
	if not await snapshot("next-level" if win else "restarted"): return
	print("FULL MATCH PASS ", outcome)
	tree.quit()
