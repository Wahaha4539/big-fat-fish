extends Node
class_name ChapterMapData

const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const PATH_WIDTH := 150.0

const CHAPTERS := {
	1: {
		"background": "res://assets/art/unified/ch1/bg/bg_ch1_v2.webp",
		"background_source_size": Vector2(2048, 1152),
		"design_size": DESIGN_SIZE,
		"lanes": [[
			Vector2(0, 590), Vector2(210, 575), Vector2(390, 520),
			Vector2(600, 455), Vector2(820, 420), Vector2(1030, 475),
			Vector2(1190, 565), Vector2(1390, 580), Vector2(1580, 540),
			Vector2(1760, 485), Vector2(1920, 490)
		]],
		"slots": [
			{"id": "ch1_slot_01", "pos": Vector2(281, 402), "pad": "sand"},
			{"id": "ch1_slot_02", "pos": Vector2(489, 317), "pad": "shell"},
			{"id": "ch1_slot_03", "pos": Vector2(718, 249), "pad": "sand"},
			{"id": "ch1_slot_04", "pos": Vector2(968, 254), "pad": "stone"},
			{"id": "ch1_slot_05", "pos": Vector2(1184, 384), "pad": "shell"},
			{"id": "ch1_slot_06", "pos": Vector2(1550, 366), "pad": "sand"},
			{"id": "ch1_slot_07", "pos": Vector2(303, 751), "pad": "shell"},
			{"id": "ch1_slot_08", "pos": Vector2(531, 633), "pad": "sand"},
			{"id": "ch1_slot_09", "pos": Vector2(881, 612), "pad": "stone"},
			{"id": "ch1_slot_10", "pos": Vector2(1125, 744), "pad": "sand"},
			{"id": "ch1_slot_11", "pos": Vector2(1448, 731), "pad": "shell"},
			{"id": "ch1_slot_12", "pos": Vector2(1725, 684), "pad": "stone"}
		],
		"pot": {"pos": Vector2(1840, 480), "anchor": "center", "hp": 20},
		"roster": ["mirror_mullet", "rice_thief_crab", "token_nibbler_sardine", "mold_blob", "rate_limit_snail", "persona_loader_squid", "clock_out_clam", "comment_spammer_gull", "clone_flood"],
		"boss_id": "boss_1"
	},
	2: {
		"background": "res://assets/art/unified/ch2/bg/bg_ch2.webp",
		"background_source_size": Vector2(1672, 941),
		"design_size": DESIGN_SIZE,
		"lanes": [
			[Vector2(0, 457), Vector2(86, 539), Vector2(192, 578), Vector2(301, 588), Vector2(416, 582), Vector2(501, 511), Vector2(591, 440), Vector2(703, 421), Vector2(816, 413), Vector2(917, 456), Vector2(1010, 520), Vector2(1102, 593), Vector2(1220, 611), Vector2(1335, 614), Vector2(1447, 580), Vector2(1550, 528), Vector2(1659, 486), Vector2(1780, 474), Vector2(1892, 484), Vector2(1920, 494)]
		],
		"slots": [
			{"id": "ch2_slot_01", "pos": Vector2(428, 385), "pad": "sand"},
			{"id": "ch2_slot_02", "pos": Vector2(538, 281), "pad": "stone"},
			{"id": "ch2_slot_03", "pos": Vector2(896, 246), "pad": "shell"},
			{"id": "ch2_slot_04", "pos": Vector2(1099, 341), "pad": "sand"},
			{"id": "ch2_slot_05", "pos": Vector2(1492, 385), "pad": "stone"},
			{"id": "ch2_slot_06", "pos": Vector2(1625, 314), "pad": "shell"},
			{"id": "ch2_slot_07", "pos": Vector2(147, 768), "pad": "sand"},
			{"id": "ch2_slot_08", "pos": Vector2(511, 698), "pad": "stone"},
			{"id": "ch2_slot_09", "pos": Vector2(935, 676), "pad": "shell"},
			{"id": "ch2_slot_10", "pos": Vector2(1047, 776), "pad": "sand"},
			{"id": "ch2_slot_11", "pos": Vector2(1486, 735), "pad": "stone"},
			{"id": "ch2_slot_12", "pos": Vector2(1805, 657), "pad": "shell"}
		],
		"pot": {"pos": Vector2(1840, 483), "anchor": "center", "hp": 20},
		"roster": ["mold_blob", "rice_thief_crab", "token_nibbler_sardine", "mirror_mullet", "rate_limit_snail", "persona_loader_squid", "clock_out_clam", "comment_spammer_gull", "clone_flood"],
		"boss_id": "boss_2"
	},
	3: {
		"background": "res://assets/art/unified/ch3/bg/bg_ch3.webp",
		"background_source_size": Vector2(1672, 941),
		"design_size": DESIGN_SIZE,
		"lanes": [
			[Vector2(0, 256), Vector2(99, 328), Vector2(205, 374), Vector2(316, 401), Vector2(431, 387), Vector2(546, 363), Vector2(646, 317), Vector2(761, 280), Vector2(876, 250), Vector2(990, 251), Vector2(1097, 300), Vector2(1199, 355), Vector2(1306, 400), Vector2(1421, 409), Vector2(1536, 371), Vector2(1636, 324), Vector2(1751, 292), Vector2(1865, 283), Vector2(1920, 292)],
			[Vector2(0, 721), Vector2(99, 776), Vector2(205, 822), Vector2(316, 832), Vector2(430, 807), Vector2(536, 764), Vector2(651, 722), Vector2(761, 686), Vector2(875, 709), Vector2(982, 752), Vector2(1091, 781), Vector2(1206, 818), Vector2(1314, 804), Vector2(1421, 751), Vector2(1536, 719), Vector2(1651, 685), Vector2(1766, 688), Vector2(1879, 713), Vector2(1920, 706)]
		],
		"slots": [
			{"id": "ch3_slot_01", "pos": Vector2(301, 248), "pad": "sand"},
			{"id": "ch3_slot_02", "pos": Vector2(523, 192), "pad": "stone"},
			{"id": "ch3_slot_03", "pos": Vector2(932, 533), "pad": "shell"},
			{"id": "ch3_slot_04", "pos": Vector2(1235, 149), "pad": "sand"},
			{"id": "ch3_slot_05", "pos": Vector2(1446, 238), "pad": "stone"},
			{"id": "ch3_slot_06", "pos": Vector2(1583, 157), "pad": "shell"},
			{"id": "ch3_slot_07", "pos": Vector2(247, 628), "pad": "sand"},
			{"id": "ch3_slot_08", "pos": Vector2(408, 541), "pad": "stone"},
			{"id": "ch3_slot_09", "pos": Vector2(680, 534), "pad": "shell"},
			{"id": "ch3_slot_10", "pos": Vector2(1109, 523), "pad": "sand"},
			{"id": "ch3_slot_11", "pos": Vector2(1269, 556), "pad": "stone"},
			{"id": "ch3_slot_12", "pos": Vector2(1633, 524), "pad": "shell"}
		],
		"pot": {"pos": Vector2(1840, 500), "anchor": "center", "hp": 20},
		"roster": ["rate_limit_snail", "token_nibbler_sardine", "mold_blob", "rice_thief_crab", "mirror_mullet", "clock_out_clam", "persona_loader_squid", "comment_spammer_gull", "clone_flood"],
		"boss_id": "boss_3"
	},
	4: {
		"background": "res://assets/art/unified/ch4/bg/bg_ch4.webp",
		"background_source_size": Vector2(1672, 941),
		"design_size": DESIGN_SIZE,
		"lanes": [
			[Vector2(0, 462), Vector2(100, 534), Vector2(215, 562), Vector2(329, 544), Vector2(434, 500), Vector2(546, 484), Vector2(660, 503), Vector2(775, 532), Vector2(890, 547), Vector2(1005, 536), Vector2(1119, 537), Vector2(1225, 571), Vector2(1335, 583), Vector2(1450, 565), Vector2(1550, 517), Vector2(1665, 489), Vector2(1780, 491), Vector2(1892, 483), Vector2(1920, 494)],
			[Vector2(911, 0), Vector2(1013, 43), Vector2(964, 158), Vector2(961, 272), Vector2(987, 385), Vector2(940, 489), Vector2(923, 603), Vector2(904, 717), Vector2(946, 832), Vector2(916, 946), Vector2(894, 968)]
		],
		"slots": [
			{"id": "ch4_slot_01", "pos": Vector2(325, 388), "pad": "sand"},
			{"id": "ch4_slot_02", "pos": Vector2(463, 328), "pad": "stone"},
			{"id": "ch4_slot_03", "pos": Vector2(778, 178), "pad": "shell"},
			{"id": "ch4_slot_04", "pos": Vector2(1160, 233), "pad": "sand"},
			{"id": "ch4_slot_05", "pos": Vector2(1493, 373), "pad": "stone"},
			{"id": "ch4_slot_06", "pos": Vector2(1632, 316), "pad": "shell"},
			{"id": "ch4_slot_07", "pos": Vector2(353, 738), "pad": "sand"},
			{"id": "ch4_slot_08", "pos": Vector2(510, 641), "pad": "stone"},
			{"id": "ch4_slot_09", "pos": Vector2(735, 737), "pad": "shell"},
			{"id": "ch4_slot_10", "pos": Vector2(1134, 862), "pad": "sand"},
			{"id": "ch4_slot_11", "pos": Vector2(1489, 720), "pad": "stone"},
			{"id": "ch4_slot_12", "pos": Vector2(1713, 670), "pad": "shell"}
		],
		"pot": {"pos": Vector2(1840, 484), "anchor": "center", "hp": 20},
		"extra_pots": [
			{"pos": Vector2(894, 968), "anchor": "center", "lane": 1}
		],
		"roster": ["persona_loader_squid", "rice_thief_crab", "clock_out_clam", "mold_blob", "token_nibbler_sardine", "mirror_mullet", "rate_limit_snail", "comment_spammer_gull", "clone_flood"],
		"boss_id": "boss_4"
	},
	5: {
		"background": "res://assets/art/unified/ch5/bg/bg_ch5.webp",
		"background_source_size": Vector2(1672, 941),
		"design_size": DESIGN_SIZE,
		"lanes": [
			[Vector2(0, 193), Vector2(86, 265), Vector2(201, 308), Vector2(315, 338), Vector2(421, 295), Vector2(531, 261), Vector2(646, 240), Vector2(761, 275), Vector2(876, 296), Vector2(988, 291), Vector2(1105, 253), Vector2(1220, 229), Vector2(1335, 248), Vector2(1442, 310), Vector2(1550, 328), Vector2(1665, 290), Vector2(1780, 258), Vector2(1892, 244), Vector2(1920, 252)],
			[Vector2(0, 686), Vector2(86, 757), Vector2(192, 795), Vector2(301, 832), Vector2(408, 787), Vector2(523, 745), Vector2(632, 720), Vector2(740, 736), Vector2(847, 768), Vector2(962, 774), Vector2(1077, 779), Vector2(1191, 738), Vector2(1306, 732), Vector2(1416, 759), Vector2(1522, 817), Vector2(1636, 820), Vector2(1751, 791), Vector2(1865, 761), Vector2(1920, 763)],
			[Vector2(876, 0), Vector2(926, 100), Vector2(950, 212), Vector2(949, 324), Vector2(940, 445), Vector2(890, 544), Vector2(928, 655), Vector2(947, 775), Vector2(938, 890), Vector2(906, 968)]
		],
		"slots": [
			{"id": "ch5_slot_01", "pos": Vector2(286, 181), "pad": "sand"},
			{"id": "ch5_slot_02", "pos": Vector2(565, 423), "pad": "stone"},
			{"id": "ch5_slot_03", "pos": Vector2(714, 488), "pad": "shell"},
			{"id": "ch5_slot_04", "pos": Vector2(1220, 534), "pad": "sand"},
			{"id": "ch5_slot_05", "pos": Vector2(141, 451), "pad": "stone"},
			{"id": "ch5_slot_06", "pos": Vector2(266, 635), "pad": "shell"},
			{"id": "ch5_slot_07", "pos": Vector2(445, 566), "pad": "sand"},
			{"id": "ch5_slot_08", "pos": Vector2(675, 878), "pad": "stone"},
			{"id": "ch5_slot_09", "pos": Vector2(1086, 603), "pad": "shell"},
			{"id": "ch5_slot_10", "pos": Vector2(1361, 482), "pad": "sand"},
			{"id": "ch5_slot_11", "pos": Vector2(1499, 622), "pad": "stone"},
			{"id": "ch5_slot_12", "pos": Vector2(1671, 478), "pad": "shell"}
		],
		"pot": {"pos": Vector2(1840, 510), "anchor": "center", "hp": 20},
		"extra_pots": [
			{"pos": Vector2(906, 968), "anchor": "center", "lane": 2}
		],
		"roster": ["comment_spammer_gull", "token_nibbler_sardine", "clone_flood", "rice_thief_crab", "mirror_mullet", "mold_blob", "rate_limit_snail", "persona_loader_squid", "clock_out_clam"],
		"boss_id": "boss_5"
	},
	6: {
		"background": "res://assets/art/unified/ch6/bg/bg_ch6.webp",
		"background_source_size": Vector2(1672, 941),
		"design_size": DESIGN_SIZE,
		"lanes": [
			[Vector2(0, 158), Vector2(77, 248), Vector2(187, 303), Vector2(301, 313), Vector2(408, 266), Vector2(517, 212), Vector2(632, 207), Vector2(740, 236), Vector2(847, 284), Vector2(962, 298), Vector2(1079, 292), Vector2(1178, 234), Vector2(1292, 196), Vector2(1403, 228), Vector2(1508, 288), Vector2(1622, 321), Vector2(1734, 301), Vector2(1838, 234), Vector2(1920, 206)],
			[Vector2(0, 594), Vector2(72, 677), Vector2(179, 718), Vector2(287, 774), Vector2(402, 761), Vector2(510, 723), Vector2(617, 676), Vector2(732, 703), Vector2(847, 748), Vector2(947, 791), Vector2(1062, 773), Vector2(1173, 753), Vector2(1279, 702), Vector2(1392, 694), Vector2(1507, 740), Vector2(1608, 786), Vector2(1721, 768), Vector2(1825, 722), Vector2(1920, 689)],
			[Vector2(880, 0), Vector2(931, 100), Vector2(955, 217), Vector2(959, 327), Vector2(902, 435), Vector2(855, 543), Vector2(940, 629), Vector2(981, 732), Vector2(949, 843), Vector2(874, 936), Vector2(879, 968)]
		],
		"slots": [
			{"id": "ch6_slot_01", "pos": Vector2(267, 164), "pad": "sand"},
			{"id": "ch6_slot_02", "pos": Vector2(655, 534), "pad": "stone"},
			{"id": "ch6_slot_03", "pos": Vector2(729, 402), "pad": "shell"},
			{"id": "ch6_slot_04", "pos": Vector2(1246, 507), "pad": "sand"},
			{"id": "ch6_slot_05", "pos": Vector2(1427, 420), "pad": "stone"},
			{"id": "ch6_slot_06", "pos": Vector2(1637, 141), "pad": "shell"},
			{"id": "ch6_slot_07", "pos": Vector2(210, 521), "pad": "sand"},
			{"id": "ch6_slot_08", "pos": Vector2(355, 453), "pad": "stone"},
			{"id": "ch6_slot_09", "pos": Vector2(685, 869), "pad": "shell"},
			{"id": "ch6_slot_10", "pos": Vector2(1082, 531), "pad": "sand"},
			{"id": "ch6_slot_11", "pos": Vector2(1525, 575), "pad": "stone"},
			{"id": "ch6_slot_12", "pos": Vector2(1692, 491), "pad": "shell"}
		],
		"pot": {"pos": Vector2(1840, 450), "anchor": "center", "hp": 20},
		"extra_pots": [
			{"pos": Vector2(879, 968), "anchor": "center", "lane": 2}
		],
		"roster": ["overtime_lobster", "token_nibbler_sardine", "rice_thief_crab", "clone_flood", "mirror_mullet", "mold_blob", "comment_spammer_gull", "rate_limit_snail", "persona_loader_squid"],
		"boss_id": "boss_6"
	}
}

static func get_chapter(chapter: int) -> Dictionary:
	return CHAPTERS.get(clamp(chapter, 1, 6), CHAPTERS[1])
