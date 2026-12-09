#!/usr/bin/env python3
"""Merge two converted datasets into one, keeping the better plan.

The converter's greedy planner is a *player archetype*, not game
data: a competent player tries a layout and, if the level fails,
rearranges. Two planner generations exist (the per-tower order in the
git-era converter backup and the global-greedy in the current one);
neither dominates - each clears a few levels the other cannot.

This script takes the primary dataset (default: data_game/, already
converted by the current converter) and an alternate dataset whose
levels.json was produced from the SAME game dump by the other
planner, simulates every level's plan for both, and keeps the
winning plan per level and strategy (ties keep the primary's).
Only levels.json is rewritten; towers/enemies/waves are identical
by construction (same dump) and are not touched.

Fallback (2026-12-10): when NEITHER planner's combo/damage plan
clears a level, a bounded deterministic local search rearranges
that plan - moving/swapping placed towers and build-order entries,
which is exactly what a player does between attempts - and keeps
the first rearrangement that clears the level (fewest leaks wins).
This exists because both greedy planners mis-assign the premium
central slots on 3-lane maps (G40: the jellyfish/mine AoE core ended
up off-centre while zero-damage pieces took the crossroads), and no
composition tuning can fix a plan that never fires its best towers
from the right ground. Spam is excluded on purpose: it is the
no-brain baseline and is supposed to fail. All judging uses the
same per-strategy SimOptions as verify_balance.py.

    python3 import/merge_bestof.py /tmp/final_old            # alt dir
    python3 import/merge_bestof.py /tmp/final_old --into data_game
"""
from __future__ import annotations

import dataclasses
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SIM_DIR = os.path.dirname(HERE)
sys.path.insert(0, SIM_DIR)

from sim.loader import load_all
from sim.engine import simulate, SimOptions

STRATEGIES = ("combo", "damage", "spam")

# Same judging rules as verify_balance.py: competent archetypes
# repair key towers; spam never repairs.
OPTIONS = {"combo": SimOptions(repair_mode="key"),
           "damage": SimOptions(repair_mode="key"),
           "spam": SimOptions(repair_mode="none")}


def plan_of(level, name):
    if name == "combo":
        return level.default_placements, level.build_plan
    named = {nm: (pl, bp) for nm, pl, bp in level.plans}
    return named[name]


def run_plan(level, waves_for, towers, enemies, name, pl, bp):
    lv = dataclasses.replace(level, default_placements=pl, build_plan=bp)
    return simulate(lv, towers, enemies, waves_for, pl, seed=42,
                    options=OPTIONS[name])


def wins(level, waves_for, towers, enemies, name):
    pl, bp = plan_of(level, name)
    return run_plan(level, waves_for, towers, enemies, name,
                    pl, bp).outcome == "win"


def variants(pl, bp, slots):
    """Deterministic rearrangements of one plan: move a placed tower
    to another slot (or swap two placed towers), swap the slots of
    two build entries, or trade a placed tower with a build entry.
    Yields (placements, build_plan) pairs in a fixed order."""
    placed = sorted(pl)
    seen = set()

    def emit(npl, nbp):
        key = (tuple(sorted(npl.items())),
               tuple(tuple(x) for x in nbp))
        if key not in seen:
            seen.add(key)
            return npl, nbp
        return None

    # Move / swap placed towers.
    for s1 in placed:
        for s2 in slots:
            if s2 == s1:
                continue
            npl = dict(pl)
            t1 = npl.pop(s1)
            if s2 in npl:
                npl[s1] = npl.pop(s2)
            npl[s2] = t1
            out = emit(npl, [list(x) for x in bp])
            if out:
                yield out
    # Swap build-entry slots.
    bp_l = [list(x) for x in bp]
    for i in range(len(bp_l)):
        for j in range(i + 1, len(bp_l)):
            nbp = [list(x) for x in bp_l]
            nbp[i][0], nbp[j][0] = nbp[j][0], nbp[i][0]
            out = emit(dict(pl), nbp)
            if out:
                yield out
    # Trade a placed tower with a build entry on the same slot set.
    for s1 in placed:
        for j, (s2, _t2) in enumerate(bp_l):
            npl = dict(pl)
            nbp = [list(x) for x in bp_l]
            npl[s1], nbp[j][1] = nbp[j][1], npl[s1]
            out = emit(npl, nbp)
            if out:
                yield out


def search_plan(level, waves_for, towers, enemies, name, candidates):
    """Bounded local search over rearrangements of the candidate
    plans; returns the winning (placements, build_plan) with the
    fewest leaks, or None."""
    slots = sorted(level.slots)
    best = None
    for pl, bp in candidates:
        for npl, nbp in variants(pl, bp, slots):
            r = run_plan(level, waves_for, towers, enemies, name,
                         npl, tuple(tuple(x) for x in nbp))
            if r.outcome == "win" and (best is None
                                       or r.leaks < best[0]):
                best = (r.leaks, npl, nbp)
                if r.leaks == 0:
                    return npl, nbp
    if best is not None:
        return best[1], best[2]
    return None


def main():
    alt_dir = sys.argv[1]
    into = sys.argv[sys.argv.index("--into") + 1] if "--into" in sys.argv \
        else os.path.join(SIM_DIR, "data_game")
    towers, enemies, waves, primary = load_all(into)
    _t, _e, _w, alt = load_all(alt_dir)

    levels_path = os.path.join(into, "levels.json")
    with open(levels_path, encoding="utf-8") as fh:
        raw = json.load(fh)
    alt_path = os.path.join(alt_dir, "levels.json")
    with open(alt_path, encoding="utf-8") as fh:
        alt_raw = json.load(fh)

    changed = []
    searched = []
    for n in range(1, 49):
        gid = f"G{n}"
        for name in STRATEGIES:
            if wins(primary[gid], waves[gid], towers, enemies, name):
                continue  # primary already clears it; keep primary
            if wins(alt[gid], waves[gid], towers, enemies, name):
                # take the alternate's plan for this strategy
                if name == "combo":
                    raw[gid]["default_placements"] = \
                        alt_raw[gid]["default_placements"]
                    raw[gid]["build_plan"] = alt_raw[gid]["build_plan"]
                else:
                    raw[gid]["plans"][name] = alt_raw[gid]["plans"][name]
                changed.append(f"{gid}:{name}")
                continue
            if name == "spam":
                continue  # no-brain baseline: supposed to fail
            # Neither planner clears it: bounded rearrangement search
            # over both candidate plans (see module docstring).
            found = search_plan(
                primary[gid], waves[gid], towers, enemies, name,
                [plan_of(primary[gid], name), plan_of(alt[gid], name)])
            if found is None:
                continue
            npl, nbp = found
            if name == "combo":
                raw[gid]["default_placements"] = npl
                raw[gid]["build_plan"] = nbp
            else:
                raw[gid]["plans"][name] = {
                    "placements": npl, "build_plan": nbp}
            searched.append(f"{gid}:{name}")
    with open(levels_path, "w", encoding="utf-8") as fh:
        json.dump(raw, fh, ensure_ascii=False, indent=1)
    print(f"merged: took alternate plan for {len(changed)} "
          f"level-strategies: {changed}")
    if searched:
        print(f"merged: local search found a clearing plan for "
              f"{len(searched)} level-strategies: {searched}")


if __name__ == "__main__":
    main()
