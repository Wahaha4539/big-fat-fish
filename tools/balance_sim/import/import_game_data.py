#!/usr/bin/env python3
"""Convert the Godot dump (game_data.json, produced by qa/dump_game_data.gd
inside the real game) into a simulator dataset under data_game/.

Unit mapping (verified against game code):
- TILE = 64 px: tower range/splash/slow radii = game tiles x 64
  (BaseTower.gd TILE_SIZE, range_px = range * TILE_SIZE).
- Enemy speed px/s = game speed x 64 (BaseEnemy.gd movement x 64),
  chapter speed scaling 1.03^(chapter-1) is a per-level multiplier,
  stored in levels.json (speed_mult), NOT baked into enemies.csv.
- Enemy HP chapter scaling 1.35^(chapter-1) x per-wave multiplier is
  applied via levels.json hp_mult_by_wave (wave list already includes
  GameData.get_enemy_hp_multiplier; the 1.35^chapter factor is folded
  into the same list by this converter).
- Kill reward chapter scaling 1 + 0.2 x (chapter-1) -> levels.json
  reward_mult.
- Wave spawn interval 0.8 s flat (Game.tscn SpawnTimer), first spawn
  immediate; composition order = roster order (WaveSpawner queue order);
  lanes are dealt round-robin by a cursor that persists across waves
  (WaveSpawner.lane_cursor), mirrored by the engine.
- Wave completion income 30 + 5 x wave (Game.gd _on_wave_completed)
  -> levels.json wave_income_base / wave_income_per_wave.
- Chef adjacency uses the game's own rule: towers within 96 px
  (BaseTower._strongest_adjacent_tower_damage). Chapter slot pads are
  >= 150 px apart, so adjacency is expected to be ~empty: that is a
  finding about the game, not a converter bug.
"""
import csv
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SIM_DIR = os.path.dirname(HERE)
OUT = os.path.join(SIM_DIR, "data_game")
TILE = 64.0
CHEF_ADJ_PX = 280.0  # decided 2026-12-09 (was 96, unreachable: slots >=150 apart)
# Chapter HP growth, folded into hp_mult_by_wave. Must match
# GameBalance.get_scaled_hp / LevelGenerator boss scaling in the game.
# Tunable via env for balance sweeps; the committed value is the tuned one.
CHAPTER_HP_GROWTH = float(os.environ.get("BFF_HP_GROWTH", "1.10"))
OUT = os.environ.get("BFF_OUT", OUT)
PROBE_RANGE = 3.5 * TILE  # pitcher range, used to score slot coverage

# tower id -> (tier, projectile_speed, notes). All combat numbers come
# from the dump; approximations are flagged in notes.
TOWER_META = {
    "rice_ball_launcher": (1, 600, "基础单体投掷 游戏本体数值"),
    "iron_basin_gong": (2, 0, "瞬发范围眩晕 游戏本体数值"),
    "rice_cooker_turret": (2, 0, "近似:游戏为4秒持续伤害 此处按瞬时20/4秒计"),
    "pufferfish_mine": (2, 0, "近似:地雷按瞬发范围伤害计 不计手动引爆时机"),
    "jellyfish_coil": (3, 0, "近似:链式闪电3跳以64px溅射半径代替"),
    "leftover_fridge": (2, 0, "近似:常驻光环以每1秒刷新减速1.2秒计 剩饭储存未建模"),
    "outsource_fish_office": (3, 550, "近似:3名帮手鱼伤害合并为单体24 帮手打盹未建模"),
    "anglerfish_lamp": (1, 0, "未建模:伤害光环+10%与显形为纯功能位 仿真中不产生伤害"),
    "bait_rice_bowl": (1, 0, "近似:引诱=100%减速3秒 游戏内每8秒一轮 此处以眩晕3秒/8秒计 30秒寿命未建模"),
    "distillation_tower": (3, 550, "主厨:复制系数0.8(2026-12-09定 本体原0.5已同步改)"),
}

RANGES = {}  # filled in main() from the dump: game range (tiles) x 64
DMGS = {}  # filled in main(): effective sim damage per tower (tower_row)

BUILD_PRIORITY = [
    # Combo archetype: damage core first (two pitchers + mine +
    # cooker), then control (gong stun, fridge slow), then office,
    # bait and the chef (who needs a strong neighbour to copy). The
    # pre-economy order bought the bait 3rd and control 8th-9th; under
    # the redesigned economy (start 140 + 60/chapter, income 24 + 4/w)
    # that starved the early board and lost G1/G2 outright, so utility
    # purchases moved behind a survivable damage core (economy round,
    # 2026-12-09). The bait's SLOT is still assigned first (phase 1);
    # only its purchase timing moved.
    "rice_ball_launcher", "jellyfish_coil", "rice_ball_launcher",
    "pufferfish_mine", "rice_cooker_turret", "iron_basin_gong",
    "leftover_fridge", "outsource_fish_office", "bait_rice_bowl",
    "distillation_tower", "rice_ball_launcher",
]


def tower_row(tid, t):
    tier, proj, notes = TOWER_META[tid]
    rng = float(t.get("range", 0)) * TILE
    splash = 0.0
    slow_pct = slow_dur = stun_dur = stun_cd = 0.0
    dmg = float(t.get("damage", 0))
    interval = float(t.get("fire_interval", 1.0))
    copy_coeff = copy_layers = 0
    if tid == "iron_basin_gong":
        splash = float(t["aoe_radius"]) * TILE
        stun_dur = float(t["stun_duration"])
        stun_cd = interval
    elif tid == "pufferfish_mine":
        splash = float(t["burst_radius"]) * TILE
    elif tid == "jellyfish_coil":
        splash = 1.0 * TILE
    elif tid == "leftover_fridge":
        splash = float(t["slow_radius"]) * TILE
        slow_pct = float(t["slow_amount"]) * 100.0
        slow_dur = 1.2
        interval = 1.0
    elif tid == "outsource_fish_office":
        dmg = float(t["damage"]) * int(t["helper_count"])
    elif tid == "bait_rice_bowl":
        splash = float(t["lure_radius"]) * TILE
        stun_dur = float(t["lure_duration"])
        stun_cd = 8.0  # game lure cooldown (_lure_cooldown in BaseTower)
        interval = 8.0
    elif tid == "distillation_tower":
        copy_coeff = float(t["copy_ratio"])
        copy_layers = 2
    return [tid, t["name"], tier, t["cost"], dmg, interval, rng, proj,
            splash, slow_pct, slow_dur, stun_dur, stun_cd, copy_coeff,
            copy_layers, notes]


def coverage(slot, lanes, radius):
    """Path length (px, sampled) within radius of the slot."""
    sx, sy = slot
    hits = 0
    for lane in lanes:
        for (x1, y1), (x2, y2) in zip(lane, lane[1:]):
            seg = math.hypot(x2 - x1, y2 - y1)
            steps = max(1, int(seg / 8.0))
            for i in range(steps + 1):
                px = x1 + (x2 - x1) * i / steps
                py = y1 + (y2 - y1) * i / steps
                if (px - sx) ** 2 + (py - sy) ** 2 <= radius ** 2:
                    hits += 1
    return hits


FILLER_CYCLE = ["rice_ball_launcher", "jellyfish_coil",
                "pufferfish_mine", "rice_cooker_turret"]

# Strategy profiles for balance verification. "combo" is the default
# plan (damage + slow + stun + chef copy synergy); "damage" never buys
# control/chef/bait; "spam" is the no-brain baseline: basic tower only.
STRATEGIES = {
    "combo": (BUILD_PRIORITY, FILLER_CYCLE),
    "damage": (["rice_ball_launcher", "jellyfish_coil",
                "rice_ball_launcher", "pufferfish_mine",
                "rice_cooker_turret", "outsource_fish_office",
                "rice_ball_launcher"],
               ["rice_ball_launcher", "jellyfish_coil",
                "pufferfish_mine", "rice_cooker_turret",
                "outsource_fish_office"]),
    "spam": (["rice_ball_launcher"] * 12, ["rice_ball_launcher"]),
}


def greedy_plan(slots, adjacency, lanes, costs, ranges,
                priority=None, filler=None, dmgs=None):
    """Full purchase order for all 12 slots.

    Slot assignment scores BALANCED per-lane coverage: enemies split
    evenly across lanes (round-robin), so a plan that maximises total
    coverage can still leave one lane (e.g. the short vertical lane in
    ch4-6) completely undefended - the original planner did exactly
    that and those chapters leaked from wave 1 regardless of enemy HP.
    Score = sum over lanes of sqrt(covered fraction), which rewards
    covering the worst lane first and stacking damage after.

    Assignment is a GLOBAL greedy over (tower, slot) pairs by marginal
    gain, and the covered set tracks DAMAGE coverage only. The older
    per-tower order let 0-damage control towers (fridge/gong) "cover"
    samples on paper and exiled the damage towers: in ch6 the
    jellyfish ended up in the far east while the vertical lane leaked
    18 of 19 (2026-12-09). Control towers are scored on their own
    window at a discount and never enter the covered set."""
    if priority is None:
        priority = BUILD_PRIORITY
    if filler is None:
        filler = FILLER_CYCLE
    free = list(slots)

    # Per-lane sample points (every 8 px) and per-slot hit lists.
    lane_pts = []
    for lane in lanes:
        pts = []
        for (x1, y1), (x2, y2) in zip(lane, lane[1:]):
            seg = math.hypot(x2 - x1, y2 - y1)
            steps = max(1, int(seg / 8.0))
            for i in range(steps):
                pts.append((x1 + (x2 - x1) * i / steps,
                            y1 + (y2 - y1) * i / steps))
        lane_pts.append(pts)
    lane_total = [len(p) for p in lane_pts]
    covered = [bytearray(t) for t in lane_total]
    covered_count = [0] * len(lanes)
    hit_cache = {}

    def hits(slot, radius):
        key = (slot, radius)
        if key not in hit_cache:
            sx, sy = slots[slot]
            r2 = radius * radius
            hit_cache[key] = [
                [i for i, (px, py) in enumerate(pts)
                 if (px - sx) ** 2 + (py - sy) ** 2 <= r2]
                for pts in lane_pts]
        return hit_cache[key]

    def total_hits(slot, radius):
        return sum(len(x) for x in hits(slot, radius))

    # Lane weights: a short lane (the vertical sprint lane in ch4-6,
    # ~half the length of a horizontal) gives enemies half the exposure
    # time, so equal coverage *fractions* are not equal defence. Weight
    # each lane by mean_length/length so the planner stacks more towers
    # per metre on short lanes.
    mean_total = sum(lane_total) / len(lane_total) if lane_total else 1.0
    lane_w = [(mean_total / t) if t else 0.0 for t in lane_total]

    def score_after(slot, radius):
        per = hits(slot, radius)
        tot = 0.0
        for li, idxs in enumerate(per):
            if not lane_total[li]:
                continue
            new = sum(1 for i in idxs if not covered[li][i])
            tot += lane_w[li] * math.sqrt(
                (covered_count[li] + new) / lane_total[li])
        return tot

    def apply_cov(slot, radius):
        for li, idxs in enumerate(hits(slot, radius)):
            for i in idxs:
                if not covered[li][i]:
                    covered[li][i] = 1
                    covered_count[li] += 1

    def best_slot(tid, candidates):
        radius = ranges[tid]
        best = None
        best_key = None
        for s in sorted(candidates, key=lambda s: int(s[1:])):
            key = (round(score_after(s, radius), 9), total_hits(s, radius))
            if best_key is None or key > best_key:
                best_key = key
                best = s
        return best

    # Tower multiset to place: the priority list, topped up with the
    # filler cycle until every slot could be filled.
    wanted = list(priority)
    i = 0
    while len(wanted) < len(slots):
        wanted.append(filler[i % len(filler)])
        i += 1

    # Phase 1 - slot assignment: global greedy. Repeatedly place the
    # (tower, slot) pair with the highest marginal gain. Damage towers
    # gain by newly damage-covered lane fraction; control towers
    # (dmg == 0) gain by their own window at a discount, so they take
    # good-but-not-premium slots and never block a damage tower's
    # claim on a premium one. Chefs go last (they need neighbours).
    if dmgs is None:
        dmgs = {}
    assigned = {}  # slot -> tower_id
    dropped = []
    chefs = [t for t in wanted if t == "distillation_tower"]
    baits = [t for t in wanted if t == "bait_rice_bowl"]
    others = [t for t in wanted
              if t not in ("distillation_tower", "bait_rice_bowl")]

    def gain(tid, slot):
        radius = ranges[tid]
        per = hits(slot, radius)
        if dmgs.get(tid, 1.0) > 0:
            tot = 0.0
            for li, idxs in enumerate(per):
                if not lane_total[li]:
                    continue
                new = sum(1 for i in idxs if not covered[li][i])
                tot += lane_w[li] * (
                    math.sqrt((covered_count[li] + new) / lane_total[li])
                    - math.sqrt(covered_count[li] / lane_total[li]))
            return tot
        # Control: value is overlap with DAMAGE coverage - a slow or
        # stun where nothing shoots is worthless. (The own-window
        # scoring used before parked the fridge on segments no damage
        # tower covered, and control looked useless in every sweep.)
        tot = 0.0
        for li, idxs in enumerate(per):
            if lane_total[li]:
                overlap = sum(1 for i in idxs if covered[li][i])
                tot += lane_w[li] * math.sqrt(overlap / lane_total[li])
        return 0.5 * tot

    # The bait is placed FIRST, before the greedy eats the hot slots:
    # its job is to soak enemy tower-attacks (it is every attacker's
    # top-priority target), which only works on the highest-traffic
    # slot inside enemy attack range (170). Placed later it was
    # repeatedly dropped or parked on a cold slot and never targeted.
    for tid in baits:
        cand = [s for s in free if total_hits(s, 170.0) > 0]
        if cand:
            slot = max(cand, key=lambda s: (total_hits(s, 170.0),
                                            -int(s[1:])))
            free.remove(slot)
            assigned[slot] = tid
            apply_cov(slot, ranges[tid])
        else:
            dropped.append(tid)
    pending = list(enumerate(others))  # (wanted index, tower_id)
    while pending and free:
        best = None
        best_key = None
        for wi, tid in pending:
            for s in free:
                key = (round(gain(tid, s), 9), total_hits(s, ranges[tid]),
                       -wi, -int(s[1:]))
                if best_key is None or key > best_key:
                    best_key = key
                    best = (wi, tid, s)
        wi, tid, slot = best
        if total_hits(slot, ranges[tid]) <= 0:
            dropped.append(tid)
            pending.remove((wi, tid))
            continue
        pending.remove((wi, tid))
        free.remove(slot)
        assigned[slot] = tid
        if dmgs.get(tid, 1.0) > 0:
            apply_cov(slot, ranges[tid])
    dropped.extend(tid for _wi, tid in pending)
    def chef_score(slot):
        # The chef copies its strongest neighbour: place it where the
        # best adjacent damage tower is strong AND its own window is
        # wide. (Coverage-only scoring once parked it next to a
        # 74-damage cooker while the jellyfish fought alone.)
        nbr = [assigned[n] for n in adjacency.get(slot, [])
               if n in assigned]
        if not nbr:
            return 0.0
        best_dmg = max(dmgs.get(t, 0.0) for t in nbr)
        cov = 0.0
        for li, idxs in enumerate(hits(slot, ranges[tid])):
            if lane_total[li]:
                cov += lane_w[li] * math.sqrt(len(idxs) / lane_total[li])
        return best_dmg * cov

    for tid in chefs:
        cand = [s for s in free
                if any(n in assigned for n in adjacency.get(s, []))]
        slot = None
        best_key = None
        for s in cand:
            key = (round(chef_score(s), 9), total_hits(s, ranges[tid]))
            if best_key is None or key > best_key:
                best_key = key
                slot = s
        if slot is not None and total_hits(slot, ranges[tid]) > 0:
            free.remove(slot)
            assigned[slot] = tid
            apply_cov(slot, ranges[tid])
        else:
            dropped.append(tid)
    # Slots left over because their intended tower was dropped get the
    # first dropped tower that can reach them, if any.
    for slot in list(free):
        for tid in list(dropped):
            if total_hits(slot, ranges[tid]) > 0:
                assigned[slot] = tid
                dropped.remove(tid)
                free.remove(slot)
                apply_cov(slot, ranges[tid])
                break

    # Phase 2 - purchase order: walk the priority list entry by entry
    # (duplicate tower ids keep their list positions). Each entry
    # claims the best-scoring remaining slot assigned to its tower;
    # coverage state is reset first so claims score like assignments.
    covered = [bytearray(t) for t in lane_total]
    covered_count = [0] * len(lanes)
    by_tid = {}
    for slot, tid in assigned.items():
        by_tid.setdefault(tid, []).append(slot)
    seq = []

    def claim(tid):
        if not by_tid.get(tid):
            return
        slot = best_slot(tid, by_tid[tid])
        by_tid[tid].remove(slot)
        seq.append((slot, tid))
        apply_cov(slot, ranges[tid])

    for tid in priority:
        claim(tid)
    for tid in filler:
        claim(tid)
    for tid in sorted(by_tid):  # anything unclaimed (paranoia)
        while by_tid[tid]:
            claim(tid)
    return seq


def split_plan(plan, start_rice, costs):
    """Opening = longest affordable prefix; the rest is the build plan."""
    opening = {}
    rest = []
    spent = 0.0
    for slot, tid in plan:
        if not rest and spent + costs[tid] <= start_rice:
            opening[slot] = tid
            spent += costs[tid]
        else:
            rest.append([slot, tid])
    return opening, rest


def main():
    with open(os.path.join(HERE, "game_data.json"), encoding="utf-8") as fh:
        g = json.load(fh)
    os.makedirs(OUT, exist_ok=True)

    # ---- towers.csv ----
    with open(os.path.join(OUT, "towers.csv"), "w", newline="",
              encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(["id", "name", "tier", "cost_rice", "dmg", "atk_interval",
                    "range", "projectile_speed", "splash_radius", "slow_pct",
                    "slow_dur", "stun_dur", "stun_cd", "copy_coeff",
                    "copy_max_layers", "notes"])
        for tid, t in g["towers"].items():
            w.writerow(tower_row(tid, t))
    costs = {tid: float(t["cost"]) for tid, t in g["towers"].items()}
    global RANGES, DMGS
    RANGES = {tid: float(t.get("range", 0)) * TILE
              for tid, t in g["towers"].items()}
    DMGS = {tid: float(tower_row(tid, t)[4])
            for tid, t in g["towers"].items()}

    # ---- enemies.csv (base stats; scaling lives in levels.json) ----
    with open(os.path.join(OUT, "enemies.csv"), "w", newline="",
              encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(["id", "hp", "speed", "armor", "reward_rice", "leak",
                    "traits", "atk_dmg", "atk_interval", "atk_range",
                    "lamps_only"])
        for eid, e in g["enemies"].items():
            w.writerow([eid, e["hp"], round(float(e["speed"]) * TILE, 4), 0,
                        e["reward"], e["leak"], e.get("special") or "none",
                        e.get("atk_dmg", 0.0), e.get("atk_interval", 0.0),
                        e.get("atk_range", 0.0),
                        1 if e.get("lamps_only") else 0])
        for ch, b in sorted(g["bosses"].items(), key=lambda kv: int(kv[0])):
            w.writerow([f"boss_{ch}", b["base_hp"],
                        round(float(b["speed"]) * TILE, 4), 0, b["reward"],
                        b["leak"], b.get("special") or "boss",
                        b.get("atk_dmg", 0.0), b.get("atk_interval", 0.0),
                        b.get("atk_range", 0.0),
                        1 if b.get("lamps_only") else 0])

    # ---- levels.json + waves.csv ----
    levels = {}
    wave_rows = []
    adj_report = {}
    for n in range(1, 49):
        lv = g["levels"][str(n)]
        ch = lv["chapter"]
        cmap = g["chapters"][str(ch)]
        slots = {}
        for i, s in enumerate(cmap["slots"], start=1):
            slots[f"S{i}"] = [float(s["pos"][0]), float(s["pos"][1])]
        adjacency = {sid: [] for sid in slots}
        sids = list(slots)
        for i, a in enumerate(sids):
            for b in sids[i + 1:]:
                d = math.dist(slots[a], slots[b])
                if d <= CHEF_ADJ_PX:
                    adjacency[a].append(b)
                    adjacency[b].append(a)
        adj_report[f"G{n}"] = sum(len(v) for v in adjacency.values()) // 2
        hp_mults = [round(w["hp_mult"] * (CHAPTER_HP_GROWTH ** (ch - 1)), 6)
                    for w in lv["waves"]]
        start_rice = float(lv["starting_rice"])
        opening, rest = split_plan(
            greedy_plan(slots, adjacency, cmap["lanes"], costs, RANGES, dmgs=DMGS),
            start_rice, costs)
        placements = opening
        plans = {}
        for name, (prio, fill) in STRATEGIES.items():
            if name == "combo":
                continue  # combo == default_placements/build_plan
            o2, r2 = split_plan(
                greedy_plan(slots, adjacency, cmap["lanes"], costs, RANGES,
                            priority=prio, filler=fill, dmgs=DMGS),
                start_rice, costs)
            plans[name] = {"placements": o2, "build_plan": r2}
        levels[f"G{n}"] = {
            "name": f"第{ch}章第{lv['in_chapter']}关(游戏本体)",
            "slots": slots,
            "adjacency": adjacency,
            "path": cmap["lanes"][0],
            "paths": cmap["lanes"],
            "start_rice": float(lv["starting_rice"]),
            "pot_hp": int(cmap["pot_hp"]),
            "hp_mult_by_wave": hp_mults,
            "speed_mult": round(float(os.environ.get("BFF_SPEED_GROWTH", "1.03")) ** (ch - 1), 6),
            "reward_mult": round(1.0 + 0.2 * (ch - 1), 6),
            "wave_income_base": 24,
            "wave_income_per_wave": 4,
            # GameBalance.gd upgrade table (cost x1.25/1.75/2.25 of base,
            # damage x1.5/1.7/2.0, interval x0.9/0.85/0.8,
            # range +0/+0.5/+1.0 tiles).
            "upgrades": {
                "cost_mult": [1.25, 1.75, 2.25],
                "dmg_mult": [1.5, 1.7, 2.0],
                "interval_mult": [0.9, 0.85, 0.8],
                "range_add": [0, 32, 64],
            },
            "default_placements": placements,
            "build_plan": rest,
            "plans": plans,
        }
        for wv in lv["waves"]:
            for eid, count in wv["composition"]:
                wave_rows.append([f"G{n}", wv["wave"], eid, count, 0.8, 0])
    with open(os.path.join(OUT, "levels.json"), "w", encoding="utf-8") as fh:
        json.dump(levels, fh, ensure_ascii=False, indent=1)
    with open(os.path.join(OUT, "waves.csv"), "w", newline="",
              encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(["level_id", "wave_idx", "enemy_id", "count", "interval",
                    "spawn_delay"])
        w.writerows(wave_rows)

    nonempty_adj = {k: v for k, v in adj_report.items() if v}
    print(f"towers=10 enemies={10 + 6} levels=48 wave_rows={len(wave_rows)}")
    print(f"levels with any chef adjacency (<= {CHEF_ADJ_PX:.0f}px): "
          f"{nonempty_adj if nonempty_adj else 'NONE'}")
    spent = {lid: sum(costs[t] for t in lv['default_placements'].values())
             for lid, lv in levels.items()}
    print("G1 build:", levels["G1"]["default_placements"],
          "spent", spent["G1"], "/", levels["G1"]["start_rice"])
    print("G48 build:", levels["G48"]["default_placements"],
          "spent", spent["G48"], "/", levels["G48"]["start_rice"])


if __name__ == "__main__":
    main()
