extends Node2D

# A controlled formation, separate from the no-cheats campaign run.
var errors := 0

func check(ok: bool, detail: String) -> void:
	print("PASS " if ok else "FAIL ", detail)
	if not ok:
		errors += 1

func tower(id: String, at: Vector2) -> Node2D:
	var t = preload("res://scenes/towers/BaseTower.tscn").instantiate()
	add_child(t)
	t.setup(id, at)
	t.set_process(false)
	return t

func attack(t, enemy) -> void:
	t._attack_target = enemy
	t._resolve_tower_attack()

func volley() -> Array:
	var values := []
	for p in PerformanceOptimizer.get_active_projectiles().duplicate():
		values.append(p.damage)
		p._release_to_pool()
	return values

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var bg := Sprite2D.new()
	bg.texture = load(ChapterMapData.get_chapter(1).background)
	bg.centered = false
	bg.scale = Vector2(1920,1080) / bg.texture.get_size()
	bg.z_index = -1
	add_child(bg)
	var targets := []
	for at in [Vector2(750,520), Vector2(850,555), Vector2(950,550)]:
		var enemy = PerformanceOptimizer.acquire_enemy(self)
		enemy.setup("rice_thief_crab")
		enemy.position = at
		enemy.set_process(false)
		targets.append(enemy)
	var chef = tower("distillation_tower", Vector2(700,440))
	var idle_height: float = chef.body.texture.get_height() * chef.body.scale.y
	chef._start_attack_anim()
	check(chef._attack_active and chef.body.texture is AtlasTexture, "actual attack frames loaded")
	var firing_height: float = chef.body.texture.get_height() * chef.body.scale.y
	check(absf(idle_height - firing_height) < 1.0, "chef idle/firing heights %.1f/%.1f" % [idle_height, firing_height])
	attack(chef,targets[0]); var solo := volley()
	check(solo == [10.0], "chef alone: %s" % [solo])
	var helper = tower("rice_ball_launcher", Vector2(635,450))
	var portrait = helper.body.texture
	helper._fire_at_target(targets[0])
	var poses := []
	for i in 5:
		check(helper.body.texture == portrait and portrait.resource_path.ends_with("/towers/tower_pitcher.png"), "pitcher uses fish-hat art at pose %d" % i)
		poses.append(helper.body.rotation_degrees)
		helper._update_attack_anim(1.0 / 7.0)
	check(poses[1] != poses[3] and is_zero_approx(helper.body.rotation) and not helper._attack_active and volley().size() == 1, "single body throw: one release, recovered to idle")
	helper.apply_buff("qa", 1.15)
	var strong = tower("pufferfish_mine", Vector2(795,450))
	var expected := maxf(strong.tower_data.damage, helper.tower_data.damage * 1.15) * float(chef.tower_data.copy_ratio)
	attack(chef,targets[0]); var pair := volley()
	check(pair.size() == 2 and is_equal_approx(pair[1],expected), "chef with two neighbors: %s expected copied %.2f" % [pair,expected])
	var coil = tower("jellyfish_coil", Vector2(750,420))
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var hp := []
	for e in targets: hp.append(e.current_hp)
	attack(coil,targets[0])
	for i in targets.size(): check(targets[i].current_hp < hp[i], "chain damaged target %d" % i)
	var lines := $ProjectilesContainer.find_children("*", "Line2D", false, false)
	check(lines.size() == 3, "visible lightning segments: %d/3" % lines.size())
	attack(strong,targets[0])
	var projectiles := PerformanceOptimizer.get_active_projectiles()
	var mine = projectiles.back()
	check(mine.sprite.texture.resource_path.ends_with("projectile_puffer_mine.png"), "mine art: " + mine.sprite.texture.resource_path)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("PLAYTEST_OUTPUT").path_join("combo.png")
	check(get_viewport().get_texture().get_image().save_png(path) == OK,"capture " + path)
	await audit_towers()
	if not errors: print("COMBO PASS")
	get_tree().quit(1 if errors else 0)

# Capture the actual Body displayed by the game, one column per attack pose.
func audit_towers() -> void:
	for child in get_children():
		if child is CanvasItem: child.hide()
	var row := 0
	for id in GameData.UNIFIED_TOWER_ASSETS:
		var label := Label.new()
		label.text = GameData.get_tower_data(id).name
		label.position = Vector2(70, 30 + 105 * row)
		add_child(label)
		var correct := true
		for col in 6:
			var t = tower(id, Vector2(360 + col * 246, 65 + row * 105))
			var idle: Texture2D = t.body.texture
			var asset: Dictionary = GameData.get_unified_tower_asset(id)
			correct = correct and idle.resource_path == "res://assets/art/unified/" + str(asset.static)
			if col:
				t._start_attack_anim()
				for step in range(col - 1): t._update_attack_anim(1.0 / 7.0)
				if id == "rice_ball_launcher":
					correct = correct and t.body.texture == idle
				else:
					var frame := t.body.texture as AtlasTexture
					correct = correct and frame != null and frame.atlas.resource_path == "res://assets/art/unified/" + str(asset.attack).get_base_dir() + "/sheet.png" and t._anim_idx == col - 1
			var figure_height: float = float(asset.get("attack_body_height", t.body.texture.get_height())) if col else float(idle.get_height())
			correct = correct and not t.badge.visible and is_equal_approx(figure_height * t.body.scale.y, 88.0)
		check(correct, "%s idle + 5 poses: own art, single body, constant height" % id)
		row += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("PLAYTEST_OUTPUT").path_join("tower-poses.png")
	check(get_viewport().get_texture().get_image().save_png(path) == OK, path)
	await audit_idle()

func audit_idle() -> void:
	for child in get_children():
		if child is CanvasItem: child.hide()
	var towers := []
	for id in GameData.UNIFIED_TOWER_ASSETS:
		var i := towers.size()
		var at := Vector2(260 + (i % 5) * 350, 355 + floori(i / 5.0) * 415)
		var t = tower(id, at)
		var idle = t.body.texture
		t._start_attack_anim()
		for frame in 5: t._update_attack_anim(1.0 / 7.0)
		t._update_attack_anim(0.1)
		var start: Transform2D = t.body.transform
		t._update_attack_anim(0.5)
		check(not t._attack_active and t.body.texture == idle and not t.body.transform.is_equal_approx(start), "%s moves in idle after attack completion" % id)
		t._start_attack_anim()
		t.current_target = t  # Invalid enemy: exercise the normal loss-of-target transition.
		t._validate_current_target()
		t._update_attack_anim(0.25)
		check(not t._attack_active and t.body.texture == idle, "%s returns to idle on target loss" % id)
		towers.append(t)
		var label := Label.new()
		label.text = t.get_display_name()
		label.position = at + Vector2(-75,70)
		label.add_theme_font_size_override("font_size",30)
		add_child(label)
	for frame in 12:
		for t in towers: t._update_attack_anim(2.0 / 12.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var file := OS.get_environment("PLAYTEST_OUTPUT").path_join("idle-%02d.png" % frame)
		if get_viewport().get_texture().get_image().save_png(file) != OK:
			check(false, "cannot save " + file)
			return
