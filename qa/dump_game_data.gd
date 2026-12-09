extends Node

# Mirror of BaseEnemy._configure_attack_stats (melee range 170 after the
# 2026-12-09 root fix; squid/gull are ranged at 256; gull targets lamps only).
const ENEMY_ATTACKS := {
	"rice_thief_crab": {"dmg": 4.0, "interval": 2.0},
	"mirror_mullet": {"dmg": 5.0, "interval": 2.5},
	"mold_blob": {"dmg": 6.0, "interval": 3.0},
	"persona_loader_squid": {"dmg": 3.0, "interval": 4.0, "range": 256.0},
	"clock_out_clam": {"dmg": 8.0, "interval": 3.5},
	"comment_spammer_gull": {"dmg": 4.0, "interval": 1.8, "range": 256.0, "lamps_only": true},
	"overtime_lobster": {"dmg": 5.0, "interval": 3.0},
	"boss_1": {"dmg": 10.0, "interval": 3.0},
	"boss_2": {"dmg": 10.0, "interval": 3.5, "range": 200.0},
	"boss_3": {"dmg": 18.0, "interval": 4.0, "range": 200.0},
	"boss_4": {"dmg": 15.0, "interval": 3.0, "range": 200.0},
	"boss_5": {"dmg": 12.0, "interval": 4.0, "range": 9999.0},
	"boss_6": {"dmg": 22.0, "interval": 4.0, "range": 200.0},
}

func _pick(d: Dictionary, keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		if d.has(k):
			out[k] = d[k]
	return out

func _ready():
	var data := {}
	# towers
	var towers := {}
	var tkeys = ["name", "cost", "damage", "fire_interval", "range",
		"stun_duration", "aoe_radius", "damage_duration", "burst_radius",
		"chain_count", "slow_amount", "slow_radius", "helper_count",
		"helper_interval", "reveal_range", "aura_damage_bonus",
		"lure_duration", "lure_radius", "lifetime", "copy_ratio"]
	for tid in GameData.TOWERS:
		towers[tid] = _pick(GameData.TOWERS[tid], tkeys)
	data["towers"] = towers
	# enemies + bosses
	var enemies := {}
	for eid in GameData.ENEMIES:
		enemies[eid] = _pick(GameData.ENEMIES[eid], ["name", "hp", "speed", "leak", "reward", "special"])
		# Enemy tower-attack stats live in BaseEnemy._configure_attack_stats
		# (code, not data); this table mirrors it - keep the two in sync.
		var atk: Dictionary = ENEMY_ATTACKS.get(eid, {})
		enemies[eid]["atk_dmg"] = float(atk.get("dmg", 0.0))
		enemies[eid]["atk_interval"] = float(atk.get("interval", 0.0))
		enemies[eid]["atk_range"] = float(atk.get("range", 170.0))
		enemies[eid]["lamps_only"] = bool(atk.get("lamps_only", false))
	data["enemies"] = enemies
	var bosses := {}
	for ch in GameData.BOSSES:
		bosses[str(ch)] = _pick(GameData.BOSSES[ch], ["name", "base_hp", "speed", "leak", "reward", "special"])
		var batk: Dictionary = ENEMY_ATTACKS.get("boss_" + str(ch), {})
		bosses[str(ch)]["atk_dmg"] = float(batk.get("dmg", 0.0))
		bosses[str(ch)]["atk_interval"] = float(batk.get("interval", 0.0))
		bosses[str(ch)]["atk_range"] = float(batk.get("range", 200.0))
		bosses[str(ch)]["lamps_only"] = bool(batk.get("lamps_only", false))
	data["bosses"] = bosses
	# levels 1..48 with wave compositions in roster order
	var levels := {}
	for level in range(1, 49):
		var ch = Global.get_level_chapter(level)
		var ic = Global.get_level_in_chapter(level)
		var wc = GameData.get_wave_count(level)
		var waves := []
		for w in range(1, wc + 1):
			var comp = GameData.generate_wave_composition(level, w)
			var pairs := []
			for eid in comp:
				pairs.append([eid, comp[eid]])
			waves.append({"wave": w, "hp_mult": GameData.get_enemy_hp_multiplier(level, w), "composition": pairs})
		levels[str(level)] = {"chapter": ch, "in_chapter": ic, "wave_count": wc,
			"starting_rice": 140 + (ch - 1) * 60 + (ic - 1) * 8, "waves": waves}
	data["levels"] = levels
	# chapter maps
	var chapters := {}
	for ch in ChapterMapData.CHAPTERS:
		var cd = ChapterMapData.CHAPTERS[ch]
		var lanes := []
		for lane in cd["lanes"]:
			var pts := []
			for p in lane:
				pts.append([p.x, p.y])
			lanes.append(pts)
		var slots := []
		for s in cd["slots"]:
			slots.append({"id": s["id"], "pos": [s["pos"].x, s["pos"].y]})
		chapters[str(ch)] = {"lanes": lanes, "slots": slots,
			"pot_hp": cd["pot"]["hp"], "extra_pots": cd.get("extra_pots", []).size()}
	data["chapters"] = chapters
	var f = FileAccess.open("res://tools/balance_sim/import/game_data.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("DUMP_OK towers=", towers.size(), " enemies=", enemies.size(),
		" bosses=", bosses.size(), " levels=", levels.size(), " chapters=", chapters.size())
	print("DUMP_CHECK L1W1=", GameData.generate_wave_composition(1, 1),
		" L8W12=", GameData.generate_wave_composition(8, 12))
	get_tree().quit()
