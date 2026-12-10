extends Node

# Headless checks for the fixed-slot placement path (HUD click -> Game.add_tower)
# and the component-map wiring (unified background, pot placement).

var failures: Array = []

func _check(name: String, ok: bool, detail: String = "") -> void:
	print("CHECK %s: %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		failures.append(name)

func _ready() -> void:
	# Mark the tutorial done so Game._ready starts wave 1 directly.
	var config := ConfigFile.new()
	config.set_value("tutorial", "done", true)
	config.save("user://tutorial_done.cfg")

	Global.current_level = 1
	Global.current_wave = 1
	var scene: Node = load("res://scenes/Game.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout

	var map: Node = scene.get_node("Map")
	var hud: Node = scene.get_node("HUD")

	# Background must be the unified chapter background, not the legacy art.
	var bg: TextureRect = scene.get_node("BackgroundLayer/Background")
	var bg_path: String = bg.texture.resource_path if bg.texture != null else ""
	_check("unified_background", bg_path.contains("unified"), bg_path)

	# Pot must sit at the map's pot position.
	var pot: Node2D = scene.get_node("PotTarget")
	_check("pot_placed", pot.position.distance_to(map.get_pot_position()) < 1.0,
		"pot=%s want=%s" % [str(pot.position), str(map.get_pot_position())])

	# A click at a slot centre must resolve to that slot.
	var slot: Dictionary = map.get_slots()[2]
	var slot_id: String = str(slot.get("id", ""))
	var slot_pos: Vector2 = slot.get("pos", Vector2.ZERO)
	_check("slot_hit_test", not map.get_slot_at(slot_pos).is_empty(), slot_id)

	# Full placement through the HUD click path.
	Global.set_rice(500)
	var rice_before: int = Global.rice
	hud.set("pending_tower", "rice_ball_launcher")
	hud._try_place_tower(slot_pos)
	_check("tower_placed", scene.towers.size() == 1, "towers=%d" % scene.towers.size())
	if scene.towers.size() == 1:
		var tower: Node2D = scene.towers[0]
		_check("tower_on_slot", tower.position.distance_to(slot_pos) < 1.0, str(tower.position))
		_check("slot_occupied", map.get_slot_owner(slot_id) == tower)
		var cost: int = GameData.get_tower_data("rice_ball_launcher").cost
		_check("rice_deducted", Global.rice == rice_before - cost, "rice=%d cost=%d" % [Global.rice, cost])

		# Occupied slot must refuse a second tower.
		var paid_balance: int = Global.rice
		hud.set("pending_tower", "iron_basin_gong")
		hud._try_place_tower(slot_pos)
		_check("occupied_slot_refused", scene.towers.size() == 1 and map.get_slot_owner(slot_id) == tower)
		_check("occupied_slot_no_charge", Global.rice == paid_balance, "rice=%d" % Global.rice)

		# Selling frees the slot and returns 70% of the purchase cost, rounded down.
		scene.sell_tower(tower)
		_check("sale_refund", Global.rice == paid_balance + floori(0.7 * cost), "refund=%d" % (Global.rice - paid_balance))
		_check("slot_freed_on_sell", map.get_slot_owner(slot_id) == null)
		hud.set("pending_tower", "iron_basin_gong")
		hud._try_place_tower(slot_pos)
		_check("replace_after_sell", scene.towers.size() == 1)

	print("PLACEMENT_CHECK failures=%d" % failures.size())
	get_tree().quit(1 if failures.size() > 0 else 0)
