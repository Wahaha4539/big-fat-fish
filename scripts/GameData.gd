extends Node

class_name GameData

const UNIFIED_TOWER_ASSETS := {
	"rice_ball_launcher": {"static": "ch1/towers/tower_pitcher.png", "throw_angles": [0.0, -9.0, -15.0, 12.0, 5.0]},
	"iron_basin_gong": {"static": "ch1/towers/tower_gong.png", "attack": "ch1/anim/tower_gong_attack/anim.tres", "attack_body_height": 632},
	"rice_cooker_turret": {"static": "ch1/towers/tower_cooker.png", "attack": "ch1/anim/tower_cooker_attack/anim.tres", "attack_body_height": 640},
	"pufferfish_mine": {"static": "ch1/towers/tower_mine.png", "attack": "ch1/anim/tower_mine_attack/anim.tres", "attack_body_height": 640},
	"jellyfish_coil": {"static": "ch1/towers/tower_jellyfish.png", "attack": "ch1/anim/tower_jellyfish_attack/anim.tres"},
	"leftover_fridge": {"static": "ch1/towers/tower_fridge.png", "attack": "ch1/anim/tower_fridge_attack/anim.tres"},
	"outsource_fish_office": {"static": "ch1/towers/tower_office.png", "attack": "ch1/anim/tower_office_attack/anim.tres"},
	"anglerfish_lamp": {"static": "ch1/towers/tower_lamp.png", "attack": "ch1/anim/tower_lamp_attack/anim.tres", "attack_body_height": 638},
	"bait_rice_bowl": {"static": "ch1/towers/tower_bait.png", "attack": "ch1/anim/tower_bait_attack/anim.tres"},
	"distillation_tower": {"static": "ch1/towers/tower_chef.png", "attack": "ch1/anim/tower_chef_attack/anim.tres"}
}

const UNIFIED_ENEMY_ASSETS := {
	"rice_thief_crab": {"static": "ch1/enemies/enemy_crab.png", "walk": "ch1/anim/crab_walk/anim.tres", "attack": "ch1/anim/enemy_crab_attack/anim.tres"},
	"token_nibbler_sardine": {"static": "ch1/enemies/enemy_sardine.png", "walk": "ch1/anim/enemy_sardine_walk/anim.tres", "attack": "ch1/anim/enemy_sardine_attack/anim.tres"},
	"mirror_mullet": {"static": "ch1/enemies/enemy_mullet.png", "walk": "ch1/anim/enemy_mullet_walk/anim.tres", "attack": "ch1/anim/enemy_mullet_attack/anim.tres"},
	"mold_blob": {"static": "ch1/enemies/enemy_mold.png", "walk": "ch1/anim/enemy_mold_walk/anim.tres", "attack": "ch1/anim/enemy_mold_attack/anim.tres"},
	"rate_limit_snail": {"static": "ch1/enemies/enemy_snail.png", "walk": "ch1/anim/enemy_snail_walk/anim.tres", "attack": "ch1/anim/enemy_snail_attack/anim.tres"},
	"persona_loader_squid": {"static": "ch1/enemies/enemy_squid.png", "walk": "ch1/anim/enemy_squid_walk/anim.tres", "attack": "ch1/anim/enemy_squid_attack/anim.tres"},
	"clock_out_clam": {"static": "ch4/enemies/enemy_clam.png", "walk": "ch4/anim/enemy_clam_walk/anim.tres", "attack": "ch4/anim/enemy_clam_attack/anim.tres"},
	"comment_spammer_gull": {"static": "ch4/enemies/enemy_seagull.png", "walk": "ch4/anim/enemy_seagull_walk/anim.tres", "attack": "ch4/anim/enemy_seagull_attack/anim.tres"},
	"clone_flood": {"static": "ch5/enemies/enemy_clone.png", "walk": "ch5/anim/enemy_clone_walk/anim.tres", "attack": ""},
	"overtime_lobster": {"static": "ch5/enemies/enemy_lobster.png", "walk": "ch5/anim/enemy_lobster_walk/anim.tres", "attack": "ch5/anim/enemy_lobster_attack/anim.tres"},
	"boss_1": {"static": "ch1/enemies/enemy_mirror.png", "walk": "ch1/anim/enemy_boss_mirror_walk/anim.tres", "attack": "ch1/anim/enemy_boss_mirror_attack/anim.tres"},
	"boss_2": {"static": "ch2/enemies/enemy_boss_eel.png", "walk": "ch2/anim/enemy_boss_eel_walk/anim.tres", "attack": "ch2/anim/enemy_boss_eel_attack/anim.tres"},
	"boss_3": {"static": "ch3/enemies/enemy_boss_mold_king.png", "walk": "ch3/anim/enemy_boss_mold_king_walk/anim.tres", "attack": "ch3/anim/enemy_boss_mold_king_attack/anim.tres"},
	"boss_4": {"static": "ch4/enemies/enemy_boss_outsourcer.png", "walk": "ch4/anim/enemy_boss_outsourcer_walk/anim.tres", "attack": "ch4/anim/enemy_boss_outsourcer_attack/anim.tres"},
	"boss_5": {"static": "ch5/enemies/enemy_boss_kraken.png", "walk": "ch5/anim/enemy_boss_kraken_walk/anim.tres", "attack": "ch5/anim/enemy_boss_kraken_attack/anim.tres"},
	"boss_6": {"static": "ch6/enemies/enemy_boss_goldbeast.png", "walk": "ch6/anim/enemy_boss_goldbeast_walk/anim.tres", "attack": "ch6/anim/enemy_boss_goldbeast_attack/anim.tres"}
}

static func get_unified_tower_asset(tower_id: String) -> Dictionary:
	return UNIFIED_TOWER_ASSETS.get(tower_id, {})

static func get_unified_enemy_asset(enemy_id: String) -> Dictionary:
	return UNIFIED_ENEMY_ASSETS.get(enemy_id, {})

# ---------------------------------------------------------------------------
# TOWERS —— 数据与上一版完全一致，未改动任何数值与文案。
# ---------------------------------------------------------------------------

const TOWERS = {
	"rice_ball_launcher": {
		"name": "饭团投手鱼",
		"short_name": "饭团投手",
		"job": "沿着路线投掷热乎乎的饭团。",
		"description": "向敌人发射饭团",
		"cost": 65,
		"damage": 9,
		"fire_interval": 0.8,
		"range": 3.5,
		"icon": "🍙",
		"color": Color(1, 0.5, 0.5),
		"tint": Color(0.95, 0.52, 0.42),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "机关枪米粒",
				"description": "射速 ×3，伤害 ×0.4",
				"modifiers": { "rate_mult": 3.0, "damage_mult": 0.4 }
			},
			"b": {
				"name": "巨型饭团",
				"description": "伤害 ×3，射速 ×0.4，穿透 3 个敌人",
				"modifiers": { "damage_mult": 3.0, "rate_mult": 0.4, "pierce": 3 }
			}
		}
	},
	"iron_basin_gong": {
		"name": "铁盆锣鱼",
		"short_name": "铁盆锣",
		"job": "敲响铁盆，所有人都会停下来听。",
		"description": "范围眩晕攻击",
		"cost": 75,
		"damage": 0,
		"stun_duration": 1.8,
		"aoe_radius": 2.0,
		"fire_interval": 2.5,
		"range": 2.5,
		"icon": "🥣",
		"color": Color(0.8, 0.8, 0.9),
		"tint": Color(0.62, 0.72, 0.84),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "回声盆",
				"description": "眩晕会链到 5 格内最近的另一口锣",
				"modifiers": { "chain": true, "chain_range": 5.0 }
			},
			"b": {
				"name": "盆雨",
				"description": "从天上落盆，无视掩体",
				"modifiers": { "ignore_cover": true, "aoe_mult": 1.5 }
			}
		}
	},
	"rice_cooker_turret": {
		"name": "守锅鱼",
		"short_name": "守锅",
		"job": "守着一台会喷蒸汽的小电饭锅。",
		"description": "造成持续伤害",
		"cost": 100,
		"damage": 20,
		"damage_duration": 4.0,
		"fire_interval": 4.0,
		"range": 3.0,
		"icon": "🍚",
		"color": Color(1, 0.8, 0.6),
		"tint": Color(0.93, 0.78, 0.5),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "高压锅",
				"description": "延迟爆炸：80 点范围伤害",
				"modifiers": { "explosion_damage": 80, "explosion_radius": 3.0 }
			},
			"b": {
				"name": "保温",
				"description": "50% 减速光环 + 每秒 10 点灼烧",
				"modifiers": { "slow_aura": 0.5, "burn_dps": 10 }
			}
		}
	},
	"pufferfish_mine": {
		"name": "埋雷鱼",
		"short_name": "埋雷",
		"job": "种下河豚雷，然后礼貌地后退。",
		"description": "手动引爆的爆发伤害",
		"cost": 60,
		"damage": 30,
		"burst_radius": 2.5,
		"fire_interval": 1.0,
		"range": 2.5,
		"icon": "🐡",
		"color": Color(0.5, 1, 0.5),
		"tint": Color(0.48, 0.78, 0.6),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "连锁河豚",
				"description": "引爆附近的河豚雷",
				"modifiers": { "chain_trigger": true }
			},
			"b": {
				"name": "毒河豚",
				"description": "毒雾：每秒 15 点伤害，持续 5 秒",
				"modifiers": { "poison_dps": 15, "poison_duration": 5.0 }
			}
		}
	},
	"jellyfish_coil": {
		"name": "水母饲养鱼",
		"short_name": "水母",
		"job": "用她养的水母电击整条路线。",
		"description": "链式闪电",
		"cost": 90,
		"damage": 15,
		"chain_count": 3,
		"fire_interval": 1.2,
		"range": 4.0,
		"icon": "⚡",
		"color": Color(0.7, 0.6, 1.0),
		"tint": Color(0.64, 0.56, 0.86),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "风暴绽放",
				"description": "跳跃 8 次，每跳伤害 ×0.7",
				"modifiers": { "chain_count": 8, "chain_falloff": 0.7 }
			},
			"b": {
				"name": "过载",
				"description": "单发 100 点电击 + 眩晕 3 秒",
				"modifiers": { "single_zap": 100, "stun_duration": 3.0 }
			}
		}
	},
	"leftover_fridge": {
		"name": "冰箱鱼",
		"short_name": "冰箱",
		"job": "用昨天的剩饭冻住敌人。",
		"description": "减速敌人，储存剩饭",
		"cost": 60,
		"damage": 0,
		"slow_amount": 0.55,
		"slow_radius": 2.5,
		"fire_interval": 0.0,
		"range": 2.5,
		"icon": "🧊",
		"color": Color(0.6, 0.9, 1.0),
		"tint": Color(0.52, 0.82, 0.92),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "缓存服务器",
				"description": "剩饭保质期 +3 波",
				"modifiers": { "ttl_bonus": 3 }
			},
			"b": {
				"name": "微波炉",
				"description": "消耗 1 份剩饭：3.0 半径内 40 点伤害",
				"modifiers": { "microwave_damage": 40, "microwave_radius": 3.0 }
			}
		}
	},
	"outsource_fish_office": {
		"name": "办公室鱼",
		"short_name": "办公室",
		"job": "管理三条帮手鱼。它们偶尔打盹。",
		"description": "召唤帮手鱼",
		"cost": 120,
		"damage": 8,
		"helper_count": 3,
		"helper_interval": 1.0,
		"fire_interval": 1.0,
		"range": 3.0,
		"icon": "🏢",
		"color": Color(0.7, 0.9, 0.9),
		"tint": Color(0.5, 0.72, 0.72),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "严厉主管",
				"description": "不许摸鱼，每波维护费 5 米",
				"modifiers": { "no_slack": true, "upkeep": 5 }
			},
			"b": {
				"name": "权限弹窗",
				"description": "帮手会问「可以吗？」——3 秒内点击，打出 3 倍一击",
				"modifiers": { "permission_prompt": true, "prompt_window": 3.0 }
			}
		}
	},
	"anglerfish_lamp": {
		"name": "台灯鱼",
		"short_name": "台灯",
		"job": "举着灯，让谁都藏不住。",
		"description": "照出隐身敌人，伤害光环",
		"cost": 50,
		"damage": 0,
		"reveal_range": 4.0,
		"aura_damage_bonus": 0.10,
		"fire_interval": 0.0,
		"range": 4.0,
		"icon": "💡",
		"color": Color(1, 0.95, 0.6),
		"tint": Color(0.94, 0.85, 0.55),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "真言灯",
				"description": "被照出的敌人受到的伤害 +40%",
				"modifiers": { "revealed_damage_bonus": 0.4 }
			},
			"b": {
				"name": "诱饵灯",
				"description": "把敌人吸向自己",
				"modifiers": { "pull": true, "pull_strength": 0.35 }
			}
		}
	},
	"bait_rice_bowl": {
		"name": "诱饵碗鱼",
		"short_name": "诱饵碗",
		"job": "摆出一只诱饵碗。谁都想咬一口。",
		"description": "引诱饿着肚子的敌人",
		"cost": 25,
		"damage": 0,
		"lure_duration": 3.0,
		"lifetime": 30.0,
		"lure_radius": 2.5,
		"fire_interval": 0.0,
		"range": 2.5,
		"icon": "🍘",
		"color": Color(1, 0.85, 0.75),
		"tint": Color(0.9, 0.62, 0.68),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "假米饭",
				"description": "咬了假饭的敌人被定身 4 秒",
				"modifiers": { "root_duration": 4.0 }
			},
			"b": {
				"name": "宴席桌",
				"description": "同时引诱 2 条路线的敌人",
				"modifiers": { "extra_lane": true }
			}
		}
	},
	"distillation_tower": {
		"name": "主厨鱼",
		"short_name": "主厨",
		"job": "高级分身。端着金盆，复制身边最强的厨师。",
		"description": "复制相邻的最强塔",
		"cost": 150,
		"damage": 10,
		"fire_interval": 1.0,
		"range": 3.0,
		"copy_ratio": 0.8,
		"icon": "🔬",
		"color": Color(1, 0.9, 0.5),
		"tint": Color(0.95, 0.76, 0.3),
		"upgrades": {
			"level_2": { "cost_mult": 1.6, "damage_mult": 1.5, "rate_mult": 0.9, "range_add": 0.5 },
			"level_3": { "cost_mult": 1.8, "damage_mult": 1.7, "rate_mult": 0.85, "range_add": 0.5 }
		},
		"branches": {
			"a": {
				"name": "师徒",
				"description": "复制的属性每波 +5%，最多 +50%",
				"modifiers": { "per_wave_growth": 0.05, "growth_cap": 0.5 }
			},
			"b": {
				"name": "专家混合",
				"description": "对最克制的敌人类型伤害 ×1.5",
				"modifiers": { "specialist_mult": 1.5 }
			}
		}
	}
}

const ENEMIES = {
	"rice_thief_crab": {
		"name": "偷米蟹", "hp": 30, "speed": 0.9, "leak": 1, "reward": 5,
		"icon": "🦀", "color": Color(1, 0.6, 0.6), "special": ""
	},
	"token_nibbler_sardine": {
		"name": "啃代币沙丁鱼", "hp": 8, "speed": 1.6, "leak": 1, "reward": 1,
		"icon": "🐟", "color": Color(0.8, 0.8, 1), "special": ""
	},
	"mirror_mullet": {
		"name": "镜面鲻鱼", "hp": 45, "speed": 0.8, "leak": 1, "reward": 8,
		"icon": "🐠", "color": Color(0.9, 0.9, 0.6), "special": "mirror"
	},
	"mold_blob": {
		"name": "霉菌团", "hp": 25, "speed": 0.7, "leak": 1, "reward": 4,
		"icon": "🟢", "color": Color(0.6, 1, 0.6), "special": "split"
	},
	"rate_limit_snail": {
		"name": "限流蜗牛", "hp": 80, "speed": 0.45, "leak": 2, "reward": 10,
		"icon": "🐌", "color": Color(0.8, 0.6, 1), "special": "slow_aura"
	},
	"persona_loader_squid": {
		"name": "人设加载鱿", "hp": 60, "speed": 0.85, "leak": 1, "reward": 12,
		"icon": "🦑", "color": Color(1, 0.8, 1), "special": "damage_swap"
	},
	"clock_out_clam": {
		"name": "下班蛤", "hp": 70, "speed": 0.6, "leak": 1, "reward": 10,
		"icon": "🐚", "color": Color(0.85, 0.85, 0.75), "special": "silence"
	},
	"comment_spammer_gull": {
		"name": "刷屏海鸥", "hp": 35, "speed": 1.2, "leak": 1, "reward": 8,
		"icon": "🐦", "color": Color(0.9, 0.9, 0.95), "special": "flying"
	},
	"clone_flood": {
		"name": "克隆洪流", "hp": 5, "speed": 1.1, "leak": 0, "reward": 0,
		"icon": "👥", "color": Color(0.75, 0.85, 0.95), "special": "blocker"
	},
	"overtime_lobster": {
		"name": "加班龙虾", "hp": 200, "speed": 0.4, "leak": 3, "reward": 25,
		"icon": "🦞", "color": Color(1, 0.45, 0.35), "special": "armored"
	}
}

const BOSSES = {
	1: {
		"name": "魔镜", "base_hp": 800, "speed": 0.6, "leak": 5, "reward": 100,
		"icon": "🪞", "color": Color(1, 1, 0.8), "special": "mirror_decoy"
	},
	2: {
		"name": "无底碗鳝", "base_hp": 1200, "speed": 0.7, "leak": 8, "reward": 150,
		"icon": "🐍", "color": Color(0.6, 0.8, 1), "special": "grow_on_leak"
	},
	3: {
		"name": "冰箱霉王", "base_hp": 1600, "speed": 0.5, "leak": 8, "reward": 200,
		"icon": "🦠", "color": Color(0.5, 0.9, 0.5), "special": "spoil_leftovers"
	},
	4: {
		"name": "外包商", "base_hp": 2000, "speed": 0.55, "leak": 8, "reward": 250,
		"icon": "👔", "color": Color(0.6, 0.7, 0.9), "special": "hire_helpers"
	},
	5: {
		"name": "评论区克拉肯", "base_hp": 2600, "speed": 0.5, "leak": 9, "reward": 300,
		"icon": "🐙", "color": Color(0.8, 0.5, 0.9), "special": "hide_in_clones"
	},
	6: {
		"name": "吞金兽", "base_hp": 3500, "speed": 0.45, "leak": 10, "reward": 400,
		"icon": "🕳️", "color": Color(0.95, 0.75, 0.4), "special": "eat_rice"
	}
}

const ABILITIES = {
	"basin_bonk": {
		"name": "铁盆哐当",
		"description": "点击一点，铁盆沿直线回旋，眩晕 2 秒",
		"cost": 30, "cooldown": 20.0, "icon": "🥣", "color": Color(0.8, 0.8, 0.9)
	},
	"big_bite": {
		"name": "啊呜大咬",
		"description": "点击一片区域，消灭 2.5 半径内所有小敌人（生命 ≤ 30）",
		"cost": 50, "cooldown": 45.0, "icon": "🦷", "color": Color(1, 0.5, 0.5)
	},
	"deep_sea_think": {
		"name": "深海思考",
		"description": "所有敌人减速 50%，持续 6 秒",
		"cost": 0, "cooldown": 60.0, "icon": "💭", "color": Color(0.5, 0.8, 1)
	},
	"im_going_to_eat": {
		"name": "沃要去吃饭了……",
		"description": "每关一次：本波所有塔射速 +15%",
		"cost": 0, "cooldown": 0.0, "once_per_level": true,
		"icon": "🍽️", "color": Color(1, 0.8, 0.6)
	}
}

const TALENTS = {
	"rice_field": {
		"name": "稻田分支",
		"description": "经济强化",
		"nodes": {
			"starting_rice": { "cost": 2, "effect": "+30 开局米", "icon": "🌾" },
			"leftover_percent": { "cost": 3, "effect": "+10% 剩饭转化", "icon": "🍚" },
			"ttl_increase": { "cost": 5, "effect": "+1 剩饭保质期", "icon": "⏱️" }
		}
	},
	"kitchen_tools": {
		"name": "厨具分支",
		"description": "塔强化",
		"nodes": {
			"tower_cost": { "cost": 3, "effect": "-10% 建塔花费", "icon": "💰" },
			"tower_damage": { "cost": 4, "effect": "+15% 塔伤害", "icon": "⚔️" }
		}
	},
	"standard_body_type": {
		"name": "标准体型分支",
		"description": "技能强化",
		"nodes": {
			"ability_cd": { "cost": 3, "effect": "-15% 技能冷却", "icon": "⏰" },
			"ability_effect": { "cost": 4, "effect": "+25% 技能效果", "icon": "✨" }
		}
	}
}

# ---------------------------------------------------------------------------
# ROSTERS —— 重做：每章第 1 关 2 种，第 2 关起每关最多新增 1 种。
# 条目格式：[enemy_id, intro_level_in_chapter, base_count]
#
# 定位与 base_count：
#   快而脆（沙丁鱼 / 刷屏鸥 / 克隆洪流）6-10
#   标准（偷米蟹 / 鲻鱼 / 霉菌团）      4-6
#   慢而硬（蜗牛 / 蛤 / 鱿鱼）          2-4
#   加班龙虾                            1-2
#
# 注：8 关 ×（第 1 关 2 种 + 其余每关至多 1 种）= 最多 9 种。
# 第 6 章因此收录除 clock_out_clam 之外的 9 种（蛤已在第 4 章作为主题敌人登场）。
# ---------------------------------------------------------------------------

const ROSTERS = {
	# 第1章 镜子浅滩：主题 = 镜面鲻鱼
	1: [
		["mirror_mullet", 1, 4],
		["rice_thief_crab", 1, 5],
		["token_nibbler_sardine", 2, 8],
		["mold_blob", 3, 5],
		["rate_limit_snail", 4, 3],
		["persona_loader_squid", 5, 3],
		["clock_out_clam", 6, 2],
		["comment_spammer_gull", 7, 7],
		["clone_flood", 8, 9]
	],
	# 第2章 稻田礁：主题 = 霉菌团
	2: [
		["mold_blob", 1, 5],
		["rice_thief_crab", 1, 5],
		["token_nibbler_sardine", 2, 8],
		["mirror_mullet", 3, 4],
		["rate_limit_snail", 4, 3],
		["persona_loader_squid", 5, 3],
		["clock_out_clam", 6, 2],
		["comment_spammer_gull", 7, 7],
		["clone_flood", 8, 9]
	],
	# 第3章 剩饭冰箱沟：主题 = 限流蜗牛
	3: [
		["rate_limit_snail", 1, 3],
		["token_nibbler_sardine", 1, 8],
		["mold_blob", 2, 5],
		["rice_thief_crab", 3, 5],
		["mirror_mullet", 4, 4],
		["clock_out_clam", 5, 3],
		["persona_loader_squid", 6, 3],
		["comment_spammer_gull", 7, 7],
		["clone_flood", 8, 9]
	],
	# 第4章 外包海带办公室：主题 = 人设加载鱿 + 下班蛤
	4: [
		["persona_loader_squid", 1, 3],
		["rice_thief_crab", 1, 5],
		["clock_out_clam", 2, 3],
		["mold_blob", 3, 5],
		["token_nibbler_sardine", 4, 8],
		["mirror_mullet", 5, 4],
		["rate_limit_snail", 6, 3],
		["comment_spammer_gull", 7, 7],
		["clone_flood", 8, 9]
	],
	# 第5章 评论区溪流：主题 = 评论刷屏鸥 + 克隆洪流
	5: [
		["comment_spammer_gull", 1, 7],
		["token_nibbler_sardine", 1, 8],
		["clone_flood", 2, 9],
		["rice_thief_crab", 3, 5],
		["mirror_mullet", 4, 4],
		["mold_blob", 5, 5],
		["rate_limit_snail", 6, 3],
		["persona_loader_squid", 7, 3],
		["clock_out_clam", 8, 2]
	],
	# 第6章 无底上下文：主题 = 加班龙虾 + 全员混合
	6: [
		["overtime_lobster", 1, 1],
		["token_nibbler_sardine", 1, 8],
		["rice_thief_crab", 2, 5],
		["clone_flood", 3, 9],
		["mirror_mullet", 4, 4],
		["mold_blob", 5, 5],
		["comment_spammer_gull", 6, 7],
		["rate_limit_snail", 7, 3],
		["persona_loader_squid", 8, 3]
	]
}

# 尖峰波里按"坦克类"加成 ×1.5 的敌人
const TANK_ENEMIES := [
	"rate_limit_snail",
	"clock_out_clam",
	"persona_loader_squid",
	"overtime_lobster"
]

const MAX_WAVE_TOTAL: int = 32

static func get_tower_data(tower_id: String) -> Dictionary:
	return TOWERS.get(tower_id, {})

static func get_tower_name(tower_id: String) -> String:
	return str(TOWERS.get(tower_id, {}).get("name", tower_id))

static func get_tower_short_name(tower_id: String) -> String:
	var data: Dictionary = TOWERS.get(tower_id, {})
	if data.is_empty():
		return tower_id
	return str(data.get("short_name", data.get("name", tower_id)))

static func get_enemy_data(enemy_id: String) -> Dictionary:
	if enemy_id.begins_with("boss_"):
		var chapter: int = int(enemy_id.substr(5))
		var boss: Dictionary = BOSSES.get(chapter, {}).duplicate(true)
		if boss.is_empty():
			return {}
		boss["hp"] = boss.get("base_hp", 800)
		boss["speed"] = boss.get("speed", 0.6)
		boss["leak"] = boss.get("leak", 5)
		boss["reward"] = boss.get("reward", 100)
		return boss
	return ENEMIES.get(enemy_id, {})

static func get_boss_data(chapter: int) -> Dictionary:
	return BOSSES.get(chapter, {})

static func get_ability_data(ability_id: String) -> Dictionary:
	return ABILITIES.get(ability_id, {})

static func get_chapter_levels(chapter: int) -> Array:
	var levels: Array = []
	var start_level: int = (chapter - 1) * 8 + 1
	for i in range(start_level, start_level + 8):
		levels.append(i)
	return levels

static func get_roster(chapter: int) -> Array:
	return ROSTERS.get(clamp(chapter, 1, 6), ROSTERS[1])

# ---------------------------------------------------------------------------
# 波次编成
# ---------------------------------------------------------------------------

# 关卡总波数（与 LevelGenerator 的规则保持一致）：
#   boss 关（章内第 8 关）12 波；第 1 章第 1-3 关 8 波；其余普通关 10 波。
static func get_wave_count(level: int) -> int:
	if level <= 0:
		return 10
	var chapter: int = Global.get_level_chapter(level)
	var in_chapter: int = Global.get_level_in_chapter(level)
	if in_chapter == 8:
		return 12
	if chapter == 1 and in_chapter <= 3:
		return 8
	return 10

static func _chapter_coefficient(chapter: int) -> float:
	match clamp(chapter, 1, 6):
		1: return 0.9
		2: return 1.0
		3: return 1.12
		4: return 1.05
		5: return 1.05
		_: return 0.85

# 敌人血量成长（章内平滑爬坡，叠加在 BaseEnemy 的章节倍率之上）：
# 章内每关 +6%，每波 +2%。第 48 关第 12 波约为同章第 1 关第 1 波的 ×1.73。
static func get_enemy_hp_multiplier(level: int, wave: int) -> float:
	var in_chapter: int = Global.get_level_in_chapter(level)
	return (1.0 + float(max(0, in_chapter - 1)) * 0.045) * (1.0 + float(max(0, wave - 1)) * 0.02)

static func _is_tank(enemy_id: String) -> bool:
	return TANK_ENEMIES.has(enemy_id)

# 把总数压到上限内：从数量最多的条目开始逐个削减
static func _trim_to_cap(composition: Dictionary, cap: int) -> void:
	var total: int = 0
	for key in composition.keys():
		total += int(composition[key])
	if total <= cap:
		return

	while total > cap:
		var biggest_key: String = ""
		var biggest_value: int = 0
		for key in composition.keys():
			var value: int = int(composition[key])
			if value > biggest_value:
				biggest_value = value
				biggest_key = str(key)
		if biggest_key == "" or biggest_value <= 0:
			break
		composition[biggest_key] = biggest_value - 1
		total -= 1

	for key in composition.keys():
		if int(composition[key]) <= 0:
			composition.erase(key)

static func generate_wave_composition(level: int, wave: int) -> Dictionary:
	var chapter: int = Global.get_level_chapter(level)
	var in_chapter: int = Global.get_level_in_chapter(level)
	var roster: Array = get_roster(chapter)
	var total_waves: int = get_wave_count(level)

	# 确定性随机：同 level + wave 必出同一波
	var rng := RandomNumberGenerator.new()
	rng.seed = level * 7919 + wave * 104729 + chapter * 31

	# 成长基数（沿用原公式）× 章节系数
	var growth: float = 1.0 + float(wave - 1) * 0.12
	var total_mult: float = growth * _chapter_coefficient(chapter)

	# 节奏：每 4 波一个喘息波；第 5 波与倒数第 2 波为尖峰波；最后一波为决战波
	var is_finale: bool = wave >= total_waves
	var is_rest: bool = (wave % 4 == 0) and not is_finale
	var is_spike: bool = (wave == 5 or wave == total_waves - 1) and not is_finale and not is_rest

	var composition: Dictionary = {}
	var total: int = 0

	for entry in roster:
		var enemy_id: String = str(entry[0])
		var intro: int = int(entry[1])
		var base_count: int = int(entry[2])
		if in_chapter < intro:
			continue

		var variance: float = 0.85 + rng.randf() * 0.3
		var raw: float = float(base_count) * total_mult * variance

		if is_spike:
			raw *= 1.5 if _is_tank(enemy_id) else 1.2
		if is_rest:
			raw *= 0.7
		if is_finale:
			raw *= 1.3

		var count: int = int(floor(raw))
		count = max(0, count)
		if count > 0:
			composition[enemy_id] = count
			total += count

	# 至少 1 个敌人
	if total <= 0 and not roster.is_empty():
		for entry in roster:
			if in_chapter >= int(entry[1]):
				composition[str(entry[0])] = 1
				break

	# 每波总数上限
	_trim_to_cap(composition, MAX_WAVE_TOTAL)

	# G40（第 5 章 Boss 关）开局编成削减（2026-12-10 Sato 拍板）：
	# 该关 3 车道 + 第 1 波总血量高于 G48，436 起始饭摊到三线后
	# 开局即崩（裸模三家均死于第 1-2 波）。仅削第 1-4 波数量 ×0.8，
	# 中后段压力保留，靠阵容滚雪球与控制链衔接。
	if level == 40 and wave <= 4:
		for enemy_id in composition.keys():
			composition[enemy_id] = max(1, int(floor(float(composition[enemy_id]) * 0.8)))

	# Boss：只在 boss 关的最后一波出现（boss 关共 12 波）
	var is_boss_level: bool = in_chapter == 8
	if is_boss_level and wave >= total_waves:
		composition["boss_%d" % chapter] = 1

	return composition
