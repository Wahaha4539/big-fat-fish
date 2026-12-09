#!/usr/bin/env python3
"""Balance verification for 《大肥鱼守饭锅》 (run from tools/balance_sim/).

Design goal (Sato, 2026-12-09): a player must NOT be able to clear the
game mindlessly - they have to combine towers (damage + slow + stun +
chef copy + upgrades). This script encodes that goal as assertions over
three strategy archetypes, simulated on the real game data (data_game/):

  combo   full roster, control bought early, upgrades - must clear
          ALL 48 levels (Sato, 2026-12-09: the bare combo build must
          be able to finish the game).
  damage  damage towers only (no slow/stun/chef/bait) - must not beat
          combo. Since the third tuning round the sim models enemies
          attacking towers, and since the economy redesign round it
          also models the player's counterplay: immediate repair of
          key towers (20% of base cost, leftovers first, once per
          tower per wave) and the fridge leftover economy (transferred
          at 25% of a wave's net rice gain out of the instant balance,
          fridge only, caps 40/60/80, TTL 3 waves, boss levels clear
          it; true transfer since Sato's 2026-12-10 ruling). The economy task book
          (docs/economy_redesign_taskbook.md §9) sets the targets this
          script asserts: damage <= 36/48 with at least 2 losses in
          each of chapters 4-6, and combo's disable count and repair
          spend BELOW damage's. Still unmodelled: the lamp's reveal
          vs mirror decoys, skills/abilities, branch evolutions.
  spam    the no-brain baseline: basic tower only - must FAIL hard:
          no chapter boss level at all, and a minority overall.

Plans in data_game are per-level best-of layouts from the two
planner generations (see import/merge_bestof.py): a competent player
rearranges after a failed attempt, so each archetype gets the best
layout its planner family found. Thresholds were set from the
2026-12-09 third tuning round's measured values, with the enemy
tower-attack system live (combo 48/48, damage 48/48, spam 21/48
with 0 boss-level wins).

    python3 verify_balance.py            # exit 0 = design goal holds
    python3 verify_balance.py --verbose  # per-level matrix
"""
from __future__ import annotations

import dataclasses
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from sim.loader import load_all
from sim.engine import simulate, SimOptions

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data_game")

# --- thresholds (see docstring) ---
COMBO_MIN_TOTAL = 48          # measured 48: bare combo must full-clear
COMBO_MIN_PER_CHAPTER = {1: 8, 2: 8, 3: 8, 4: 8, 5: 8, 6: 8}
SPAM_MAX_TOTAL = 22           # measured 21
SPAM_MAX_LATE = 10            # spam wins in ch4+ch5+ch6, measured 2+2+5=9
SPAM_MAX_CH6 = 5              # measured 5 (early levels only)
BOSS_LEVELS = [f"G{n}" for n in (8, 16, 24, 32, 40, 48)]
# Economy redesign targets (task book §9): pure damage must fall back
# to <= 36/48 with at least 2 losses in each of chapters 4-6.
DAMAGE_MAX_TOTAL = 36
DAMAGE_MAX_PER_CHAPTER_LATE = 6  # chapters 4, 5, 6: wins <= 6 of 8

# Repair policy per archetype: combo and damage are competent players
# who repair key towers; spam never repairs (it is the no-brain line).
ARCHETYPE_OPTIONS = {
    "combo": SimOptions(repair_mode="key"),
    "damage": SimOptions(repair_mode="key"),
    "spam": SimOptions(repair_mode="none"),
}


def run_strategy(levels, waves, towers, enemies, name):
    """Returns (wins, metrics, results) for one archetype."""
    wins = {}
    results = {}
    metrics = {"times_disabled": 0, "repairs_paid": 0, "repair_rice": 0.0,
               "disabled_seconds": 0.0, "leftover_peak": 0.0,
               "chef_copied_damage": 0.0}
    for n in range(1, 49):
        lv = levels[f"G{n}"]
        if name != "combo":
            named = {nm: (pl, bp) for nm, pl, bp in lv.plans}
            pl, bp = named[name]
            lv = dataclasses.replace(lv, default_placements=pl,
                                     build_plan=bp)
        r = simulate(lv, towers, enemies, waves[f"G{n}"],
                     lv.default_placements, seed=42,
                     options=ARCHETYPE_OPTIONS[name])
        wins[f"G{n}"] = (r.outcome == "win")
        results[f"G{n}"] = r
        metrics["times_disabled"] += sum(
            s.times_disabled for s in r.per_tower.values())
        metrics["repairs_paid"] += r.total_repairs_paid
        metrics["repair_rice"] += r.total_repair_rice
        metrics["disabled_seconds"] += r.total_disabled_seconds
        metrics["leftover_peak"] = max(metrics["leftover_peak"],
                                       r.leftover_peak)
        metrics["chef_copied_damage"] += r.total_chef_copied_damage
    return wins, metrics, results


def per_chapter(wins):
    return [sum(1 for n in range((c - 1) * 8 + 1, c * 8 + 1)
                if wins[f"G{n}"]) for c in range(1, 7)]


def econ_invariant_failures(results):
    """Economy invariants over one archetype's 48 SimResults (task
    book §8D): the leftover ledger balances per level, capacity is
    never exceeded, boss levels end with an empty store, and no
    5-wave window of net gains grows exponentially (>= 1.3x/wave)."""
    out = []
    for g, r in results.items():
        lhs = (r.econ_spent_leftover + r.econ_expired + r.econ_cleared
               + r.leftover_rice)
        if abs(r.econ_transferred - lhs) > 1e-6:
            out.append(f"{g}: 剩饭账目不平 transferred={r.econ_transferred:.1f} "
                       f"!= spent {r.econ_spent_leftover:.1f} + expired "
                       f"{r.econ_expired:.1f} + cleared {r.econ_cleared:.1f}"
                       f" + final {r.leftover_rice:.1f}")
        if r.leftover_peak > 80.0 + 1e-9:
            out.append(f"{g}: 剩饭峰值 {r.leftover_peak:.1f} 超过容量上限 80")
        if g in BOSS_LEVELS and r.leftover_rice > 1e-9:
            out.append(f"{g}: Boss 关结束剩饭未清空 ({r.leftover_rice:.1f})")
        # Net gain per wave = instant-rice delta + leftover delta.
        gains = []
        prev_lo = 0.0
        lo_by_wave = dict(r.trace.wave_econ)
        for wave_idx, r_start, r_end in r.trace.wave_rice:
            lo_end = lo_by_wave.get(wave_idx, prev_lo)
            gains.append((r_end + lo_end) - (r_start + prev_lo))
            prev_lo = lo_end
        for i in range(len(gains) - 4):
            win = gains[i:i + 5]
            if all(v > 0 for v in win) and all(
                    win[k + 1] >= 1.3 * win[k] for k in range(4)):
                out.append(f"{g}: 第 {i + 1}-{i + 5} 波净收入指数增长 "
                           f"{[round(v, 1) for v in win]}")
    return out


def main():
    verbose = "--verbose" in sys.argv
    towers, enemies, waves, levels = load_all(DATA)
    runs = {name: run_strategy(levels, waves, towers, enemies, name)
            for name in ("combo", "damage", "spam")}
    results = {name: runs[name][0] for name in runs}
    metrics = {name: runs[name][1] for name in runs}

    print("== 平衡验证：无脑不能通关，组合才能通关 ==")
    for name in ("combo", "damage", "spam"):
        w = results[name]
        print(f"{name:7s} 通关 {sum(w.values()):2d}/48  "
              f"分章 {per_chapter(w)}")
    print("== 经济指标（48 关合计） ==")
    for name in ("combo", "damage", "spam"):
        m = metrics[name]
        print(f"{name:7s} 被禁用 {m['times_disabled']:4d} 次  "
              f"修理 {m['repairs_paid']:3d} 次/{m['repair_rice']:6.0f} 米  "
              f"禁用时长 {m['disabled_seconds']:7.1f}s  "
              f"剩饭峰值 {m['leftover_peak']:.0f}  "
              f"主厨复制伤害 {m['chef_copied_damage']:.0f}")
    if verbose:
        for n in range(1, 49):
            g = f"G{n}"
            print(f"  {g}: combo={'W' if results['combo'][g] else '.'} "
                  f"damage={'W' if results['damage'][g] else '.'} "
                  f"spam={'W' if results['spam'][g] else '.'}")

    failures = []
    combo = results["combo"]
    damage = results["damage"]
    spam = results["spam"]
    if sum(combo.values()) < COMBO_MIN_TOTAL:
        failures.append(
            f"combo 通关 {sum(combo.values())} < {COMBO_MIN_TOTAL}："
            "组合打法整体过不了关")
    for ch, need in COMBO_MIN_PER_CHAPTER.items():
        got = per_chapter(combo)[ch - 1]
        if got < need:
            failures.append(f"combo 第{ch}章 {got}/8 < {need}/8")
    if sum(damage.values()) > sum(combo.values()):
        failures.append(
            f"纯伤害 {sum(damage.values())} 反超组合 {sum(combo.values())}："
            "控制/主厨毫无价值")
    if sum(damage.values()) > DAMAGE_MAX_TOTAL:
        failures.append(
            f"纯伤害 {sum(damage.values())} > {DAMAGE_MAX_TOTAL}："
            "经济重构目标未达成（任务书第 9 节）")
    for ch in (4, 5, 6):
        got = per_chapter(damage)[ch - 1]
        if got > DAMAGE_MAX_PER_CHAPTER_LATE:
            failures.append(
                f"纯伤害第{ch}章 {got}/8 > {DAMAGE_MAX_PER_CHAPTER_LATE}/8："
                "该章至少要输 2 关（任务书第 9 节）")
    cm, dm = metrics["combo"], metrics["damage"]
    if cm["times_disabled"] >= dm["times_disabled"]:
        failures.append(
            f"组合被禁用 {cm['times_disabled']} 次 >= 纯伤害 "
            f"{dm['times_disabled']} 次：控制没能护住塔（任务书第 9 节）")
    if cm["repair_rice"] >= dm["repair_rice"]:
        failures.append(
            f"组合修理花费 {cm['repair_rice']:.0f} >= 纯伤害 "
            f"{dm['repair_rice']:.0f}：剩饭修理没有形成优势（任务书第 9 节）")
    failures.extend(econ_invariant_failures(runs["combo"][2]))
    if sum(spam.values()) > SPAM_MAX_TOTAL:
        failures.append(
            f"无脑单塔 {sum(spam.values())} > {SPAM_MAX_TOTAL}："
            "只造一种塔也能通太多关")
    late = sum(per_chapter(spam)[c] for c in (3, 4, 5))
    if late > SPAM_MAX_LATE:
        failures.append(f"无脑单塔在第4-6章赢了 {late} 关 > {SPAM_MAX_LATE}")
    if per_chapter(spam)[5] > SPAM_MAX_CH6:
        failures.append(
            f"无脑单塔在第6章赢了 {per_chapter(spam)[5]} 关 > {SPAM_MAX_CH6}")
    boss_wins = [g for g in BOSS_LEVELS if spam[g]]
    if boss_wins:
        failures.append(
            f"无脑单塔打过了守关 Boss 关 {boss_wins}：无脑不能过任何一章的守关")

    if failures:
        print("\n验证失败：")
        for f in failures:
            print(f"  ✗ {f}")
        return 1
    print("\n验证通过：组合打法全通 48 关，无脑单塔过不了任何一章的"
          "守关，纯伤害不反超组合。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
