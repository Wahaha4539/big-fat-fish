"""Fixed-timestep (1/60s) deterministic combat kernel.

No wall clock, no system randomness: the only entropy source is the seed,
fed to a private random.Random (currently no stochastic mechanics exist,
so runs are seed-stable by construction). All iteration orders are fixed:
slots ascending, enemies by spawn id, waves by wave_idx then file order.
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass, field

from .chef import resolve_placements

DT = 1.0 / 60.0
SPEED_FLOOR = 0.35  # slowed enemies never go below 35% base speed


@dataclass
class SimOptions:
    slow_stacking: str = "max"  # 'max' (design) or 'mult' (broken, self-test only)
    stun_dr: bool = True  # diminishing returns on repeated stuns
    allow_chef_copy: bool = False  # broken mode for self-test scenario 3
    batch_movement: bool = True  # skip event-free tick blocks (same 1/60 model)
    range_span: bool = True  # restrict tower scans to path progress in range
    max_ticks: int = 60 * 60 * 30  # 30 sim-minutes hard stop -> 'timeout'
    # Economy redesign (docs/economy_redesign_taskbook.md): immediate
    # repair of key towers when disabled ('key') or no repairs ('none');
    # fridge leftover storage at wave end (game Global rules).
    repair_mode: str = "key"  # 'key' | 'none'
    storage: bool = True


@dataclass
class Trace:
    stun_by_enemy: dict = field(default_factory=dict)  # eid -> [stunned_ticks, alive_ticks]
    min_speed_ratio: float = 1.0
    slow_mismatch_count: int = 0  # ticks where applied slow != strongest source
    slow_samples: int = 0
    wave_rice: list = field(default_factory=list)  # (wave_idx, rice_start, rice_end)
    wave_econ: list = field(default_factory=list)  # (wave_idx, leftover_end)
    effective: dict = field(default_factory=dict)  # slot_id -> EffectiveTower


@dataclass
class TowerStats:
    damage: float = 0.0
    kills: int = 0
    times_disabled: int = 0  # enemy attacks knocked this tower out
    repairs_paid: int = 0  # 修理次数
    repair_rice: float = 0.0  # 修理花费的白饭
    disabled_seconds: float = 0.0  # 禁用总秒数
    chef_copied_damage: float = 0.0  # 主厨复制的伤害


@dataclass
class SimResult:
    outcome: str  # 'win' | 'fail' | 'timeout'
    end_wave: int
    rice: float
    duration_s: float
    leaks: int
    per_tower: dict  # slot_id -> TowerStats
    trace: Trace
    seed: int
    leftover_rice: float = 0.0  # 剩饭余额
    leftover_peak: float = 0.0  # 剩饭峰值
    leftover_capacity: float = 0.0  # 剩饭容量
    total_repairs_paid: int = 0  # 总修理次数
    total_repair_rice: float = 0.0  # 总修理花费
    total_disabled_seconds: float = 0.0  # 总禁用秒数
    total_chef_copied_damage: float = 0.0  # 总主厨复制伤害
    # Leftover ledger (identity: transferred == spent_leftover +
    # expired + cleared + final leftover_rice; checked by
    # verify_balance.py). Since 2026-12-10 the fridge store is a
    # true transfer out of instant rice (Sato's ruling), not a mint.
    econ_transferred: float = 0.0
    econ_expired: float = 0.0
    econ_cleared: float = 0.0  # cleared after a boss level
    econ_spent_leftover: float = 0.0  # repair share paid from leftovers
    econ_spent_rice: float = 0.0  # repair share paid from instant rice


class _Enemy:
    __slots__ = ("uid", "def_id", "hp", "speed", "armor", "reward", "s",
                 "x", "y", "seg_i", "rec", "slows", "stun_until",
                 "slow_min", "last_stun_end", "stun_chain", "alive",
                 "lane", "leak", "atk_dmg", "atk_int_ticks", "atk_range2",
                 "lamps_only", "atk_ready", "strike_at", "strike_tower",
                 "hp0", "phase2", "eat_acc", "next_fx")

    def __init__(self, uid, edef, x, y, lane=0, hp_mult=1.0,
                 speed_mult=1.0, reward_mult=1.0):
        self.uid = uid
        self.def_id = edef.id
        self.hp = edef.hp * hp_mult
        self.hp0 = self.hp
        self.phase2 = False
        self.eat_acc = 0.0
        self.next_fx = 0
        self.speed = edef.speed * speed_mult
        self.armor = edef.armor
        self.reward = edef.reward_rice * reward_mult
        self.lane = lane
        self.leak = edef.leak
        self.s = 0.0
        self.x = x
        self.y = y
        self.seg_i = 0
        self.rec = None
        self.slows = []  # [(expire_tick, pct)]
        self.slow_min = 10 ** 18  # earliest slow expiry tick
        self.stun_until = -1
        self.last_stun_end = -10 ** 9
        self.stun_chain = 0
        self.alive = True
        # Enemy -> tower attack state (BaseEnemy rules): wind-up strike
        # lands 26 ticks after the attack starts; the next attack may
        # start atk_int_ticks after the remaining ~34 ticks of swing.
        self.atk_dmg = edef.atk_dmg
        self.atk_int_ticks = int(round(edef.atk_interval * 60))
        self.atk_range2 = edef.atk_range * edef.atk_range
        self.lamps_only = edef.lamps_only
        self.atk_ready = 0
        self.strike_at = -1
        self.strike_tower = None


class _Projectile:
    __slots__ = ("x", "y", "target", "speed", "slot_id", "eff")

    def __init__(self, x, y, target, eff, slot_id):
        self.x, self.y = x, y
        self.target = target
        self.speed = eff.projectile_speed
        self.slot_id = slot_id
        self.eff = eff


def _path_geometry(path):
    segs = []
    total = 0.0
    for (x1, y1), (x2, y2) in zip(path, path[1:]):
        length = math.hypot(x2 - x1, y2 - y1)
        segs.append((x1, y1, x2, y2, length, total))
        total += length
    return segs, total


def _pos_at(segs, total, s):
    if s >= total:
        x1, y1, x2, y2, length, _ = segs[-1]
        return x2, y2
    for x1, y1, x2, y2, length, start in segs:
        if s <= start + length:
            t = 0.0 if length == 0 else (s - start) / length
            return x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
    return segs[-1][2], segs[-1][3]


def _range_span(segs, tx, ty, radius):
    """Earliest/latest path distance s whose point lies inside the tower
    circle. Enemies move forward monotonically, so s outside this span can
    never be in range. Returns None when the path never enters the circle."""
    lo = None
    hi = None
    r2 = radius * radius
    for x1, y1, x2, y2, length, start in segs:
        dx = x2 - x1
        dy = y2 - y1
        a = dx * dx + dy * dy
        if a == 0.0:
            if (x1 - tx) ** 2 + (y1 - ty) ** 2 <= r2:
                lo = start if lo is None else min(lo, start)
                hi = start if hi is None else max(hi, start)
            continue
        c = (x1 - tx) ** 2 + (y1 - ty) ** 2 - r2
        b = 2.0 * ((x1 - tx) * dx + (y1 - ty) * dy)
        disc = b * b - 4.0 * a * c
        if disc < 0.0:
            continue
        root = math.sqrt(disc)
        t1 = max(0.0, (-b - root) / (2.0 * a))
        t2 = min(1.0, (-b + root) / (2.0 * a))
        if t2 >= t1:
            s1 = start + t1 * length
            s2 = start + t2 * length
            lo = s1 if lo is None else min(lo, s1)
            hi = s2 if hi is None else max(hi, s2)
    if lo is None:
        return None
    return lo - 1e-6, hi + 1e-6


def _apply_damage(e, raw, stats, slot_id, copied=False):
    if raw <= 0 or not e.alive or e.hp <= 0:
        return False
    dealt = max(1.0, raw - e.armor)
    dealt = min(dealt, e.hp)
    e.hp -= dealt
    # Boss phase changes (game BaseEnemy._check_phase_change, 50% HP):
    # Mirror stops melee and switches to periodic glass shards (fired
    # from the wave loop); Kraken switches to ink blast 20 / 5.0 s
    # (confusion unmodeled).
    if not e.phase2 and e.hp > 0:
        if e.def_id == "boss_1" and e.hp <= e.hp0 * 0.5:
            e.phase2 = True
            e.atk_dmg = 0.0
            e.strike_at = -1
            e.strike_tower = None
            e.next_fx = -1
        elif e.def_id == "boss_5" and e.hp <= e.hp0 * 0.5:
            e.phase2 = True
            e.atk_dmg = 20.0
            e.atk_int_ticks = 300
    stats[slot_id].damage += dealt
    if copied:
        # The firing tower's stats come from a chef copy: its whole
        # output is copied damage (chef.resolve_placements semantics).
        stats[slot_id].chef_copied_damage += dealt
    if e.hp <= 0:
        stats[slot_id].kills += 1  # reward is settled in uid order by caller
        return True
    return False


def _apply_stun(e, dur, tick, options):
    if dur <= 0:
        return
    factor = 1.0
    if options.stun_dr:
        if tick <= e.last_stun_end + 60:  # re-stunned within 1s of last end
            e.stun_chain += 1
        else:
            e.stun_chain = 0
        factor = max(0.25, 0.5 ** e.stun_chain)
    end = tick + int(round(dur * factor * 60))
    if end > e.stun_until:
        e.stun_until = end
    # A stun cancels a tower-attack wind-up (game: apply_stun clears
    # attack_active, so the telegraphed strike never lands).
    if e.strike_at >= 0:
        e.strike_at = -1
        e.strike_tower = None


def _apply_slow(e, pct, dur, tick):
    if pct <= 0 or dur <= 0:
        return
    exp = tick + int(round(dur * 60))
    e.slows.append((exp, pct))
    if exp < e.slow_min:
        e.slow_min = exp


def simulate(level, towers, enemies, wave_rows, placements, seed=42,
             options=None, tower_overrides=None):
    """tower_overrides: {tower_id: {field: value}} applied to defs in memory
    (self-test scenario construction only; data files are never touched)."""
    options = options or SimOptions()
    rng = random.Random(seed)  # reserved: no stochastic mechanics yet
    _ = rng

    defs = dict(towers)
    if tower_overrides:
        import dataclasses
        for tid, changes in tower_overrides.items():
            defs[tid] = dataclasses.replace(defs[tid], **changes)

    placements = dict(placements)
    tstate = {}  # slot_id -> tower HP/disable state, persists per level
    # Economy state (game Global rules): leftover batches are a separate
    # ledger from instant rice. The game MINTS leftovers at wave end
    # (25% of the wave's net rice gain, fridge only) without deducting
    # instant rice; leftovers pay for repairs before instant rice does.
    econ = {"batches": [], "leftover": 0.0, "transferred": 0.0, "expired": 0.0,
            "cleared": 0.0, "spent_leftover": 0.0, "spent_rice": 0.0,
            "peak": 0.0, "capacity": 0.0, "repaired": set()}
    copier_ids = {tid for tid, d in defs.items() if d.copy_max_layers > 0}
    slot_levels = {}  # slot_id -> upgrade level 1..3 (game GameBalance)
    effective = resolve_placements(
        placements, defs, level.adjacency,
        allow_chef_copy=options.allow_chef_copy,
        levels=slot_levels, upgrade_spec=level.upgrades)
    trace = Trace(effective=effective)
    stats = {slot: TowerStats() for slot in sorted(placements)}

    # Build cost is paid up front from the level's starting rice.
    rice = level.start_rice - sum(defs[tid].cost_rice for tid in placements.values())
    pot_hp = level.pot_hp
    lane_geoms = [_path_geometry(p) for p in level.lanes()]
    spans = None

    def _compute_spans():
        if not options.range_span:
            return None
        out = {}
        for slot_id, eff in effective.items():
            tx, ty = level.slots[slot_id]
            out[slot_id] = [
                _range_span(segs, tx, ty, eff.range)
                for segs, _total in lane_geoms
            ]
        return out

    spans = _compute_spans()

    # Mid-game building: whenever the rice on hand covers a plan item,
    # buy it (plan order; unaffordable items are deferred, not dropped).
    # Purchases are attempted between waves AND every 2 s during a wave
    # (the real player builds with kill income mid-wave too). Chef
    # resolution re-runs on the full placement set after each purchase
    # round, mirroring the game's per-shot dynamic copy.
    pending = list(level.build_plan)
    version = 0  # increments on every purchase/upgrade

    def _buy(rice_now):
        nonlocal effective, spans, version
        bought = False
        # Buy every affordable plan item, in plan order, deferring (not
        # dropping) items that are not yet affordable. A strict
        # head-of-line rule deadlocked every combo plan behind the
        # 200-rice chef: rice hovered ~100, nothing was ever bought
        # again, and chapters 4-6 starved with 4 slots empty.
        progress = True
        while progress:
            progress = False
            for item in list(pending):
                slot_id, tid = item
                cost = defs[tid].cost_rice
                if cost <= rice_now:
                    rice_now -= cost
                    placements[slot_id] = tid
                    stats.setdefault(slot_id, TowerStats())
                    pending.remove(item)
                    bought = True
                    progress = True
        # Upgrades (game GameBalance scaling) once nothing in the plan
        # is currently affordable: repeatedly upgrade the
        # highest-damage non-copier tower that is not yet level 3 and
        # is affordable. Deterministic.
        if not bought and level.upgrades:
            cost_m = level.upgrades[0]
            while True:
                cands = [s for s in sorted(placements)
                         if slot_levels.get(s, 0) < 3
                         and defs[placements[s]].copy_max_layers <= 0]
                if not cands:
                    break
                target = max(cands, key=lambda s: stats[s].damage)
                nxt = slot_levels.get(target, 0)
                cost = defs[placements[target]].cost_rice * cost_m[nxt]
                if cost > rice_now:
                    break
                rice_now -= cost
                slot_levels[target] = nxt + 1
                bought = True
        if bought:
            version += 1
            effective = resolve_placements(
                placements, defs, level.adjacency,
                allow_chef_copy=options.allow_chef_copy,
                levels=slot_levels, upgrade_spec=level.upgrades)
            trace.effective = effective
            spans = _compute_spans()
        return rice_now, bought

    def _hook(rice_now):
        rice_now, _b = _buy(rice_now)
        return rice_now, effective, spans, version

    rice, _ = _buy(rice)

    waves = {}
    for row in wave_rows:
        if row.level_id == level.id:
            waves.setdefault(row.wave_idx, []).append(row)
    wave_order = sorted(waves)

    tick = 0
    leaks = 0
    next_uid = 0
    lane_cursor = 0  # round-robin lane cursor, persists across waves
    outcome = "win"
    end_wave = wave_order[-1] if wave_order else 0

    for wave_idx in wave_order:
        rice_start = rice
        econ["repaired"] = set()  # one immediate repair per tower per wave
        # Deterministic spawn schedule: (tick_offset, file_order, enemy_id)
        schedule = []
        order = 0
        for row in waves[wave_idx]:
            base = int(round(row.spawn_delay * 60))
            for k in range(row.count):
                schedule.append((base + int(round(k * row.interval * 60)), order, row.enemy_id))
                order += 1
        schedule.sort()
        res = _run_wave(
            level, enemies, effective, stats, trace, options,
            schedule, lane_geoms, spans, rice, pot_hp, tick, next_uid,
            leaks, lane_cursor, level.hp_mult(wave_idx),
            buy_hook=_hook,
            tower_costs={tid: d.cost_rice for tid, d in defs.items()},
            tstate=tstate, econ=econ, copier_ids=copier_ids,
            rng=rng,
        )
        rice, pot_hp, tick, next_uid, leaks, lane_cursor, wave_outcome = res
        if wave_outcome == "continue":
            # Wave-clear income (game rule; 0 for the placeholder dataset).
            rice += level.wave_income_base + level.wave_income_per_wave * wave_idx
            if options.storage:
                # Fridge leftover storage (game Global order: TTL tick
                # first, then store this wave's share). Fridge count is
                # recounted from the live placements, as in Game.gd.
                for b in econ["batches"]:
                    b[1] -= 1
                kept = []
                for b in econ["batches"]:
                    if b[1] <= 0:
                        econ["expired"] += b[0]
                        econ["leftover"] -= b[0]
                    else:
                        kept.append(b)
                econ["batches"] = kept
                n_fridge = sum(1 for t in placements.values()
                               if t == "leftover_fridge")
                if n_fridge > 0:
                    econ["capacity"] = (40.0 if n_fridge == 1 else
                                        60.0 if n_fridge == 2 else 80.0)
                    net = rice - rice_start
                    store = int(max(0.0, net) * 0.25)
                    store = min(store, int(econ["capacity"]
                                           - econ["leftover"]))
                    if store > 0:
                        # True transfer: the stored rice leaves the
                        # instant balance (game Global rule since
                        # 2026-12-10); nothing is minted.
                        rice -= store
                        econ["batches"].append([float(store), 3])
                        econ["leftover"] += store
                        econ["transferred"] += store
                        if econ["leftover"] > econ["peak"]:
                            econ["peak"] = econ["leftover"]
            trace.wave_econ.append((wave_idx, econ["leftover"]))
        trace.wave_rice.append((wave_idx, rice_start, rice))
        if wave_outcome == "continue":
            rice, _ = _buy(rice)
        end_wave = wave_idx
        if wave_outcome != "continue":
            outcome = wave_outcome
            break

    # Boss levels clear unused leftovers at level end (game rule).
    if level.id.startswith("G") and level.id[1:].isdigit() \
            and int(level.id[1:]) % 8 == 0 and econ["leftover"] > 0:
        econ["cleared"] += econ["leftover"]
        econ["leftover"] = 0.0
        econ["batches"] = []

    return SimResult(
        outcome=outcome, end_wave=end_wave, rice=rice,
        leftover_rice=econ["leftover"], leftover_peak=econ["peak"],
        leftover_capacity=econ["capacity"],
        duration_s=tick * DT, leaks=leaks, per_tower=stats,
        trace=trace, seed=seed,
        total_repairs_paid=sum(s.repairs_paid for s in stats.values()),
        total_repair_rice=sum(s.repair_rice for s in stats.values()),
        total_disabled_seconds=sum(s.disabled_seconds
                                   for s in stats.values()),
        total_chef_copied_damage=sum(s.chef_copied_damage
                                     for s in stats.values()),
        econ_transferred=econ["transferred"], econ_expired=econ["expired"],
        econ_cleared=econ["cleared"],
        econ_spent_leftover=econ["spent_leftover"],
        econ_spent_rice=econ["spent_rice"],
    )


def _run_wave(level, enemies, effective, stats, trace, options,
              schedule, lane_geoms, spans, rice, pot_hp, tick0,
              next_uid, leaks, lane_cursor, hp_mult, buy_hook=None,
              tower_costs=None, tstate=None, econ=None, copier_ids=None,
              rng=None):
    """Run one wave. Returns (rice, pot_hp, tick, next_uid, leaks,
    lane_cursor, outcome) where outcome is
    'continue' | 'fail' | 'timeout'."""
    tick = tick0
    wave_tick = 0
    spawn_ptr = 0
    if rng is None:
        rng = random.Random(42)
    live = []
    projectiles = []
    slot_pos = level.slots
    dt = DT
    n_sched = len(schedule)
    n_lanes = len(lane_geoms)
    # Per-lane segment arrays: (segs, total, x1, y1, dx, dy, len, start)
    lane_arr = []
    for segs, total_len in lane_geoms:
        lane_arr.append((
            segs, total_len,
            [s[0] for s in segs], [s[1] for s in segs],
            [s[2] - s[0] for s in segs], [s[3] - s[1] for s in segs],
            [s[4] for s in segs], [s[5] for s in segs],
        ))
    lane_starts = [_pos_at(segs, total, 0.0) for segs, total in lane_geoms]
    speed_mult = level.speed_mult
    reward_mult = level.reward_mult
    slow_mode = options.slow_stacking
    min_ratio = trace.min_speed_ratio
    slow_samples = trace.slow_samples
    slow_mismatch = trace.slow_mismatch_count
    stun_map = trace.stun_by_enemy
    apply_damage = _apply_damage
    apply_slow = _apply_slow
    apply_stun = _apply_stun
    fmax = max
    fceil = math.ceil

    # Fixed ascending slot order. Towers that can do nothing at all are
    # dropped (they never acquire a cooldown either). Rebuilt whenever
    # the buy hook reports a purchase/upgrade (mid-wave building).
    def _build_active(eff_map, span_map, prev_cd):
        act = []
        cds = []
        for slot_id in sorted(eff_map):
            eff = eff_map[slot_id]
            if eff.dmg <= 0 and eff.stun_dur <= 0 and eff.slow_pct <= 0:
                continue
            tx, ty = slot_pos[slot_id]
            cd_ticks = int(round(eff.atk_interval * 60))
            if cd_ticks < 1:
                cd_ticks = 1
            if span_map is not None:
                lane_spans = span_map.get(slot_id)
            else:
                lane_spans = [(0.0, total) for _segs, total in lane_geoms]
            if lane_spans is None or all(s is None for s in lane_spans):
                continue  # tower circle never touches any lane
            act.append((slot_id, eff, tx, ty, eff.range,
                        eff.range * eff.range, eff.projectile_speed > 0,
                        cd_ticks, lane_spans))
            # Existing towers keep their remaining cooldown; a tower
            # built mid-wave starts at half charge.
            cds.append(prev_cd.get(slot_id, cd_ticks // 2))
        return act, cds

    # Tower HP / disable state (game BaseTower rules): HP by cost tier
    # (<=50 -> 60, <=100 -> 100, else 150); at 0 HP a tower is disabled
    # for 480 ticks (8 s) and returns at 50% HP. Keyed by slot so state
    # survives mid-wave rebuilds; timers use the GLOBAL tick because
    # towers persist across waves while wave_tick resets.
    tower_costs = tower_costs or {}
    if tstate is None:
        tstate = {}
    # tstate: slot_id -> [hp, max_hp, disabled_until_global_tick,
    # disabled_since_global_tick]; owned by simulate() so tower damage
    # persists across waves.

    def _sync_tstate(act):
        for slot_id, eff, *_rest in act:
            if slot_id not in tstate:
                cost = tower_costs.get(eff.tower_id, 100.0)
                max_hp = (60.0 if cost <= 50 else
                          100.0 if cost <= 100 else 150.0)
                tstate[slot_id] = [max_hp, max_hp, -1, -1]

    wave_has_attackers = any(enemies[eid].atk_dmg > 0
                             for _t, _o, eid in schedule)

    active, cooldowns = _build_active(effective, spans,
                                      {s: 0 for s in effective})
    _sync_tstate(active)
    n_active = len(active)
    hook_version = -1
    next_buy_tick = 120  # first mid-wave purchase check at t = 2 s

    def _aura_cd(base_cd, tx, ty):
        # Rate-Limit Snail aura (game M1): a live snail within 192 px
        # stretches the tower's next cooldown by 1/0.7 (fire rate -30%).
        # One aura only, never stacks. (Radius 192 per Sato 2026-12-10;
        # the design's 128 px reached 0% of fixed slots, min dist 144.)
        for e in live:
            if e.alive and e.def_id == "rate_limit_snail":
                dx = e.x - tx
                dy = e.y - ty
                if dx * dx + dy * dy <= 36864:
                    return int(round(base_cd / 0.7))
        return base_cd

    while True:
        if tick >= options.max_ticks:
            trace.min_speed_ratio = min_ratio
            trace.slow_samples = slow_samples
            trace.slow_mismatch_count = slow_mismatch
            return rice, pot_hp, tick, next_uid, leaks, lane_cursor, "timeout"
        # Mid-wave purchase check (every 2 s of wave time): the hook
        # spends kill income on the build plan / upgrades, as a player
        # would. On a version change the tower set is rebuilt, keeping
        # each existing tower's remaining cooldown.
        if buy_hook is not None and wave_tick >= next_buy_tick:
            next_buy_tick = (wave_tick // 120 + 1) * 120
            rice, new_eff, new_spans, ver = buy_hook(rice)
            if ver != hook_version:
                hook_version = ver
                prev = {a[0]: cooldowns[i]
                        for i, a in enumerate(active)}
                effective = new_eff
                spans = new_spans
                active, cooldowns = _build_active(effective, spans, prev)
                _sync_tstate(active)
                n_active = len(active)
        # Nothing can happen while the lane is empty: jump straight to the
        # next scheduled spawn and age cooldowns by the skipped ticks.
        if not live and spawn_ptr < n_sched:
            target_tick = schedule[spawn_ptr][0]
            if target_tick > wave_tick:
                delta = target_tick - wave_tick
                if tick + delta >= options.max_ticks:
                    trace.min_speed_ratio = min_ratio
                    trace.slow_samples = slow_samples
                    trace.slow_mismatch_count = slow_mismatch
                    return rice, pot_hp, options.max_ticks, next_uid, leaks, lane_cursor, "timeout"
                tick += delta
                wave_tick = target_tick
                for i in range(n_active):
                    cd = cooldowns[i] - delta
                    cooldowns[i] = cd if cd > 0 else 0
        # spawn (wave-local offsets), lanes dealt round-robin by a cursor
        # that persists across waves (mirrors the game's WaveSpawner)
        while spawn_ptr < n_sched and schedule[spawn_ptr][0] <= wave_tick:
            _, _, eid = schedule[spawn_ptr]
            lane = lane_cursor % n_lanes
            lane_cursor += 1
            sx, sy = lane_starts[lane]
            e = _Enemy(next_uid, enemies[eid], sx, sy, lane=lane,
                       hp_mult=hp_mult, speed_mult=speed_mult,
                       reward_mult=reward_mult)
            next_uid += 1
            live.append(e)
            rec = [0, 0]
            stun_map[e.uid] = rec
            e.rec = rec
            if eid == "boss_3":
                e.next_fx = wave_tick + 1200  # spoil every 20 s
            elif eid == "boss_6":
                e.next_fx = wave_tick + 60  # drain every 1 s
            spawn_ptr += 1

        # While every tower is reloading and no projectile is in the air no
        # attack can happen. Movement is linear between slow/stun expiries,
        # so advance a whole block of 1/60 steps up to the next real event.
        if (options.batch_movement and slow_mode == "max" and live
                and not projectiles and n_active):
            delta = options.max_ticks - tick
            for ti in range(n_active):
                cd = cooldowns[ti]
                if cd > 0:
                    if cd < delta:
                        delta = cd
                    continue
                # Tower is ready but (if it had a target) would fire right
                # now. It may only be skipped if every live enemy is still
                # outside its range; a straight-line closing bound is safe.
                (_slot, _eff, tx, ty, trange, range2, _proj, _cd,
                 lane_spans) = active[ti]
                for e in live:
                    span = lane_spans[e.lane]
                    if span is None:
                        continue
                    lo_s, hi_s = span
                    if e.s < lo_s:
                        d = int((lo_s - e.s) / (e.speed * dt))
                        if d < delta:
                            delta = d
                        if delta <= 0:
                            break
                        continue
                    if e.s > hi_s:
                        continue
                    dx = e.x - tx
                    dy = e.y - ty
                    d2 = dx * dx + dy * dy
                    if d2 <= range2:
                        delta = 0
                        break
                    d = int((math.sqrt(d2) - trange) / (e.speed * dt))
                    if d < delta:
                        delta = d
                if delta <= 0:
                    break
            if delta > 0:
                if spawn_ptr < n_sched:
                    nxt = schedule[spawn_ptr][0] - wave_tick
                    if nxt < delta:
                        delta = nxt
                for e in live:
                    if e.stun_until >= 0:
                        d = e.stun_until - wave_tick
                        if d < delta:
                            delta = d
                    if e.slows:
                        d = e.slow_min - wave_tick
                        if d < delta:
                            delta = d
                    if e.strike_at >= 0:
                        d = e.strike_at - wave_tick
                        if d < delta:
                            delta = d
                    elif e.atk_dmg > 0:
                        d = e.atk_ready - wave_tick
                        if d < delta:
                            delta = d
                if wave_has_attackers:
                    for _ts in tstate.values():
                        if _ts[2] >= 0:
                            d = _ts[2] - tick
                            if d < delta:
                                delta = d
                    stunned = e.stun_until >= 0 and wave_tick < e.stun_until
                    if stunned:
                        ratio = 0.0
                    elif e.slows:
                        sl = e.slows
                        applied = (sl[0][1] if len(sl) == 1
                                   else fmax(p for _, p in sl))
                        ratio = 1.0 - applied / 100.0
                        if ratio < SPEED_FLOOR:
                            ratio = SPEED_FLOOR
                    else:
                        ratio = 1.0
                    if ratio > 0.0:
                        d = int(fceil((lane_arr[e.lane][1] - e.s) /
                                      (e.speed * ratio * dt))) - 1
                        if d < delta:
                            delta = d
                if delta > 0:
                    for i in range(n_active):
                        cooldowns[i] -= delta
                    next_wt = wave_tick + delta
                    for e in live:
                        rec = e.rec
                        rec[1] += delta
                        if e.stun_until >= 0 and wave_tick < e.stun_until:
                            rec[0] += delta
                            ratio = 0.0
                        else:
                            if e.slows:
                                sl = e.slows
                                applied = (sl[0][1] if len(sl) == 1
                                           else fmax(p for _, p in sl))
                                slow_samples += delta
                                ratio = 1.0 - applied / 100.0
                                if ratio < SPEED_FLOOR:
                                    ratio = SPEED_FLOOR
                            else:
                                ratio = 1.0
                            if ratio < min_ratio:
                                min_ratio = ratio
                        e.s += e.speed * ratio * dt * delta
                        (_sg, _tl, seg_x1, seg_y1, seg_dx, seg_dy,
                         seg_len, seg_start) = lane_arr[e.lane]
                        nseg = len(seg_len)
                        si = e.seg_i
                        while si + 1 < nseg and e.s > seg_start[si + 1]:
                            si += 1
                        e.seg_i = si
                        length = seg_len[si]
                        t = 0.0 if length == 0 else (e.s - seg_start[si]) / length
                        e.x = seg_x1[si] + seg_dx[si] * t
                        e.y = seg_y1[si] + seg_dy[si] * t
                    tick += delta
                    wave_tick = next_wt
                    # Apply the start-of-tick expiries we skipped over.
                    for e in live:
                        if e.stun_until >= 0 and e.stun_until <= wave_tick:
                            e.last_stun_end = e.stun_until
                            e.stun_until = -1
                        if e.slows and e.slow_min <= wave_tick:
                            kept = []
                            mn = 10 ** 18
                            for exp, pct in e.slows:
                                if exp > wave_tick:
                                    kept.append((exp, pct))
                                    if exp < mn:
                                        mn = exp
                            e.slows = kept
                            e.slow_min = mn
                    continue

        killed_any = False
        # towers fire (slot order fixed); a disabled tower is inert and
        # its cooldown stays frozen, exactly as in the game.
        for ti in range(n_active):
            if wave_has_attackers:
                _ts = tstate.get(active[ti][0])
                if _ts is not None and _ts[2] >= 0:
                    continue
            if cooldowns[ti] > 0:
                cooldowns[ti] -= 1
                continue
            (slot_id, eff, tx, ty, _trange, range2, is_projectile,
             cd_ticks, lane_spans) = active[ti]
            if is_projectile:
                target = None
                best_key = None
                for e in live:
                    span = lane_spans[e.lane]
                    if span is None or e.s < span[0] or e.s > span[1]:
                        continue
                    dx = e.x - tx
                    dy = e.y - ty
                    if dx * dx + dy * dy <= range2:
                        key = (e.s, -e.uid)
                        if best_key is None or key > best_key:
                            best_key = key
                            target = e
                if target is None:
                    continue
                cooldowns[ti] = _aura_cd(cd_ticks, tx, ty)
                projectiles.append(_Projectile(tx, ty, target, eff, slot_id))
            else:
                hit_any = False
                for e in live:
                    span = lane_spans[e.lane]
                    if span is None or e.s < span[0] or e.s > span[1]:
                        continue
                    dx = e.x - tx
                    dy = e.y - ty
                    if dx * dx + dy * dy <= range2:
                        hit_any = True
                        if apply_damage(e, eff.dmg, stats, slot_id,
                                        copied=eff.layers > 0):
                            killed_any = True
                        apply_slow(e, eff.slow_pct, eff.slow_dur, wave_tick)
                        apply_stun(e, eff.stun_dur, wave_tick, options)
                if not hit_any:
                    continue
                cooldowns[ti] = _aura_cd(cd_ticks, tx, ty)

        # projectiles step
        flying = 0
        for p in projectiles:
            tgt = p.target
            if not tgt.alive:
                continue
            ex, ey = tgt.x, tgt.y
            dx, dy = ex - p.x, ey - p.y
            dist = math.hypot(dx, dy)
            step = p.speed * dt
            if dist <= step:
                if apply_damage(tgt, p.eff.dmg, stats, p.slot_id,
                                copied=p.eff.layers > 0):
                    killed_any = True
                apply_slow(tgt, p.eff.slow_pct, p.eff.slow_dur, wave_tick)
                apply_stun(tgt, p.eff.stun_dur, wave_tick, options)
                if p.eff.splash_radius > 0:
                    splash2 = p.eff.splash_radius ** 2
                    for e in live:
                        if e is tgt or not e.alive:
                            continue
                        ox = e.x - ex
                        oy = e.y - ey
                        if ox * ox + oy * oy <= splash2:
                            if apply_damage(e, p.eff.dmg, stats, p.slot_id,
                                            copied=p.eff.layers > 0):
                                killed_any = True
            else:
                p.x += dx / dist * step
                p.y += dy / dist * step
                projectiles[flying] = p
                flying += 1
        del projectiles[flying:]

        # deaths settle in uid order (live is append-ordered by uid)
        if killed_any:
            for e in live:
                if e.alive and e.hp <= 0:
                    e.alive = False
                    rice += e.reward
        # Boss mechanics (game BaseEnemy._process_boss_mechanics):
        # Mirror phase-2 shards (damage + disable; the instant-repair
        # branch of a melee strike is not applied to shards), Mold King
        # leftover spoilage (blob spawns unmodeled, like mold split),
        # Glutton rice drain. Periodic effects key off e.next_fx
        # (absolute wave_tick) so fast-forward blocks stay exact.
        for e in live:
            if not e.alive:
                continue
            if e.def_id == "boss_1" and e.phase2:
                if e.next_fx < 0:
                    e.next_fx = wave_tick + 120
                while e.next_fx <= wave_tick:
                    e.next_fx += 240
                    _targets = [s for s in sorted(tstate)
                                if tstate[s][2] < 0 and s in effective]
                    rng.shuffle(_targets)
                    for _slot in _targets[:3]:
                        _ts = tstate[_slot]
                        _ts[0] -= 8.0
                        if _ts[0] <= 0:
                            _ts[0] = 0.0
                            _ts[2] = tick + 480
                            _ts[3] = tick
                            stats[_slot].times_disabled += 1
            elif e.def_id == "boss_3":
                while e.next_fx <= wave_tick:
                    e.next_fx += 1200
                    if econ is not None and econ["leftover"] > 0:
                        econ["expired"] += econ["leftover"]
                        econ["leftover"] = 0.0
                        econ["batches"] = []
            elif e.def_id == "boss_6":
                while e.next_fx <= wave_tick:
                    e.next_fx += 60
                    if rice > 0:
                        rice = max(0.0, rice - 3.0)
        # Enemy -> tower attacks (game BaseEnemy rules): attacks run
        # independently of movement; targeting prefers the bait bowl,
        # then lamps, then the nearest other tower in range; a strike
        # lands 26 ticks after the wind-up starts unless a stun cancels
        # it first (see _apply_stun). Disabled towers are not targeted
        # and take no further damage until they return at 50% HP.
        if wave_has_attackers:
            for _slot, _ts in tstate.items():
                if _ts[2] >= 0 and tick >= _ts[2]:
                    if _ts[3] >= 0:
                        stats[_slot].disabled_seconds += \
                            (_ts[2] - _ts[3]) * dt
                        _ts[3] = -1
                    _ts[0] = _ts[1] * 0.5
                    _ts[2] = -1
            for e in live:
                if not e.alive:
                    continue
                if e.strike_at >= 0 and wave_tick >= e.strike_at:
                    _ts = tstate.get(e.strike_tower)
                    e.strike_at = -1
                    if _ts is not None and _ts[2] < 0:
                        _ts[0] -= e.atk_dmg
                        if e.def_id == "boss_2":
                            # Bottomless Eel: each landed bite eats 3
                            # rice from stock; +1 bite dmg per 10 eaten.
                            _eat = min(3.0, rice)
                            rice -= _eat
                            e.eat_acc += _eat
                            e.atk_dmg = 10.0 + int(e.eat_acc // 10)
                        if _ts[0] <= 0:
                            _ts[0] = 0.0
                            _ts[2] = tick + 480
                            _ts[3] = tick
                            stats[e.strike_tower].times_disabled += 1
                            # Immediate repair (economy redesign): a
                            # competent player repairs a KEY tower at
                            # once — control, copier, bait, or one of
                            # the two strongest damage towers on the
                            # board — once per tower per wave, leftovers
                            # first, ceil(20% of base cost), full HP.
                            if (econ is not None
                                    and options.repair_mode == "key"
                                    and e.strike_tower
                                    not in econ["repaired"]):
                                _slot = e.strike_tower
                                _eff = effective[_slot]
                                _key = (
                                    _eff.slow_pct > 0 or _eff.stun_dur > 0
                                    or _eff.layers > 0
                                    or _eff.tower_id in (copier_ids or ())
                                    or _eff.tower_id == "bait_rice_bowl")
                                if not _key:
                                    _by_dmg = sorted(
                                        (s2 for s2 in effective
                                         if effective[s2].dmg > 0),
                                        key=lambda s2: (
                                            -effective[s2].dmg, s2))
                                    _key = _slot in _by_dmg[:2]
                                if _key:
                                    _cost = fceil(tower_costs.get(
                                        _eff.tower_id, 100.0) * 0.20)
                                    _from_lo = min(float(_cost),
                                                   econ["leftover"])
                                    _from_rice = _cost - _from_lo
                                    if rice >= _from_rice:
                                        rice -= _from_rice
                                        _need = _from_lo
                                        for _b in econ["batches"]:
                                            if _need <= 0:
                                                break
                                            _take = min(_b[0], _need)
                                            _b[0] -= _take
                                            _need -= _take
                                        econ["batches"] = [
                                            _b for _b in econ["batches"]
                                            if _b[0] > 0]
                                        econ["leftover"] -= _from_lo
                                        econ["spent_leftover"] += _from_lo
                                        econ["spent_rice"] += _from_rice
                                        _ts[0] = _ts[1]
                                        _ts[2] = -1
                                        _ts[3] = -1
                                        stats[_slot].repairs_paid += 1
                                        stats[_slot].repair_rice += _cost
                                        econ["repaired"].add(_slot)
                    e.strike_tower = None
                if (e.atk_dmg > 0 and e.strike_at < 0
                        and wave_tick >= e.atk_ready):
                    best = None
                    best_key = None
                    # All placed towers are targetable in the game, not
                    # just the ones that can shoot back (a lamp or an
                    # idle chef still draws attacks).
                    for slot_id in sorted(effective):
                        eff = effective[slot_id]
                        tx, ty = slot_pos[slot_id]
                        _ts = tstate.get(slot_id)
                        if _ts is not None and _ts[2] >= 0:
                            continue
                        tid = eff.tower_id
                        if e.lamps_only and tid != "anglerfish_lamp":
                            continue
                        dx = e.x - tx
                        dy = e.y - ty
                        d2 = dx * dx + dy * dy
                        if d2 > e.atk_range2:
                            continue
                        prio = (0 if tid == "bait_rice_bowl" else
                                1 if tid == "anglerfish_lamp" else 2)
                        key = (prio, d2)
                        if best_key is None or key < best_key:
                            best_key = key
                            best = slot_id
                    if best is not None:
                        e.strike_at = wave_tick + 26
                        e.strike_tower = best
                        e.atk_ready = e.strike_at + 34 + e.atk_int_ticks
                    else:
                        e.atk_ready = wave_tick + 15
        # movement + trace
        w = 0
        next_tick = wave_tick + 1
        for e in live:
            if not e.alive:
                continue
            rec = e.rec
            rec[1] += 1
            stunned = e.stun_until >= 0 and wave_tick < e.stun_until
            if stunned:
                rec[0] += 1
                ratio = 0.0
            else:
                if e.slows:
                    if slow_mode == "mult":
                        applied = 100.0 * (1.0 - math.prod(
                            1.0 - p / 100.0 for _, p in e.slows))
                        slow_samples += 1
                        if abs(applied - fmax(p for _, p in e.slows)) > 1e-9:
                            slow_mismatch += 1
                    else:
                        sl = e.slows
                        applied = (sl[0][1] if len(sl) == 1
                                   else fmax(p for _, p in sl))
                        slow_samples += 1
                    ratio = 1.0 - applied / 100.0
                    if ratio < SPEED_FLOOR:
                        ratio = SPEED_FLOOR
                else:
                    ratio = 1.0
                if ratio < min_ratio:
                    min_ratio = ratio
            e.s += e.speed * ratio * dt
            (_sg, lane_total, seg_x1, seg_y1, seg_dx, seg_dy,
             seg_len, seg_start) = lane_arr[e.lane]
            if e.s >= lane_total:
                leaks += 1
                pot_hp -= e.leak
                e.alive = False
                if pot_hp <= 0:
                    trace.min_speed_ratio = min_ratio
                    trace.slow_samples = slow_samples
                    trace.slow_mismatch_count = slow_mismatch
                    return rice, pot_hp, tick + 1, next_uid, leaks, lane_cursor, "fail"
                continue
            nseg = len(seg_len)
            si = e.seg_i
            while si + 1 < nseg and e.s > seg_start[si + 1]:
                si += 1
            e.seg_i = si
            length = seg_len[si]
            t = 0.0 if length == 0 else (e.s - seg_start[si]) / length
            e.x = seg_x1[si] + seg_dx[si] * t
            e.y = seg_y1[si] + seg_dy[si] * t
            # Prepare the start-of-next-tick stun/slow bookkeeping here so
            # the hot loop is walked once, not twice.
            if e.stun_until >= 0 and e.stun_until <= next_tick:
                e.last_stun_end = e.stun_until
                e.stun_until = -1
            if e.slows and e.slow_min <= next_tick:
                kept = []
                mn = 10 ** 18
                for exp, pct in e.slows:
                    if exp > next_tick:
                        kept.append((exp, pct))
                        if exp < mn:
                            mn = exp
                e.slows = kept
                e.slow_min = mn
            live[w] = e
            w += 1
        del live[w:]

        tick += 1
        wave_tick += 1
        if spawn_ptr >= n_sched and not live and not projectiles:
            trace.min_speed_ratio = min_ratio
            trace.slow_samples = slow_samples
            trace.slow_mismatch_count = slow_mismatch
            # Flush still-open disable episodes at the wave boundary so
            # disabled_seconds covers cross-wave downtime exactly once.
            for _slot, _ts in tstate.items():
                if _ts[2] >= 0 and _ts[3] >= 0:
                    stats[_slot].disabled_seconds += (tick - _ts[3]) * dt
                    _ts[3] = tick
            return rice, pot_hp, tick, next_uid, leaks, lane_cursor, "continue"
