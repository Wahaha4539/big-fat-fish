"""Invariant assertions for the balance simulator.

Any violation raises InvariantViolation with a minimal repro (config + seed)
and the CLI exits non-zero. `--self-test` builds 4 deliberately broken
scenarios; every one of them MUST raise, otherwise the assertion is wrong
and the self-test itself fails.
"""
from __future__ import annotations

import argparse
import os
import sys

from . import metrics
from .chef import CHEF_ID
from .engine import SimOptions, simulate
from .loader import load_all

STUN_UPTIME_CAP = 0.60
SPEED_FLOOR = 0.35
EXPO_RATIO = 1.3  # sustained per-wave gain ratio at/above this = exponential


class InvariantViolation(Exception):
    def __init__(self, rule, detail, scenario):
        super().__init__(f"[{rule}] {detail} | repro: {scenario}")
        self.rule = rule
        self.detail = detail
        self.scenario = scenario


def _scenario(seed, placements, extra=""):
    return f"seed={seed} placements={placements} {extra}".strip()


def check_stun_uptime(result, placements):
    for uid, (stunned, alive) in sorted(result.trace.stun_by_enemy.items()):
        if alive < 60:  # need >=1s of life for a meaningful uptime
            continue
        uptime = stunned / alive
        if uptime > STUN_UPTIME_CAP + 1e-9:
            raise InvariantViolation(
                "stun_uptime", f"enemy {uid} stunned {uptime:.1%} of its life "
                f"(cap {STUN_UPTIME_CAP:.0%})", _scenario(result.seed, placements))


def check_slow(result, placements):
    if result.trace.min_speed_ratio < SPEED_FLOOR - 1e-9:
        raise InvariantViolation(
            "slow_floor", f"min speed ratio {result.trace.min_speed_ratio:.3f} "
            f"< floor {SPEED_FLOOR}", _scenario(result.seed, placements))
    if result.trace.slow_mismatch_count > 0:
        raise InvariantViolation(
            "slow_no_stack", f"applied slow differed from the strongest single "
            f"source on {result.trace.slow_mismatch_count} ticks (stacking bug)",
            _scenario(result.seed, placements))


def check_chef(result, placements):
    for slot_id, eff in sorted(result.trace.effective.items()):
        if eff.tower_id != CHEF_ID:
            continue
        if eff.source_id == CHEF_ID:
            raise InvariantViolation(
                "chef_no_mutual_copy", f"chef at {slot_id} copied chef at "
                f"{eff.source_slot}", _scenario(result.seed, placements))
        if eff.layers > 2:
            raise InvariantViolation(
                "chef_layers", f"chef at {slot_id} copy depth {eff.layers} > 2",
                _scenario(result.seed, placements))


def check_economy(result, placements):
    gains = metrics.wave_net_gains(result.trace)
    for start in range(0, len(gains) - 4):
        window = gains[start:start + 5]
        if all(g > 0 for g in window) and all(
                window[i + 1] / window[i] >= EXPO_RATIO for i in range(4)):
            raise InvariantViolation(
                "economy_not_exponential",
                f"waves {start + 1}-{start + 5} net gains {window} grow "
                f">= {EXPO_RATIO}x per wave (exponential)",
                _scenario(result.seed, placements))


def run_all(result, placements):
    check_stun_uptime(result, placements)
    check_slow(result, placements)
    check_chef(result, placements)
    check_economy(result, placements)


# ---------------------------------------------------------------- self-test

def _mini_level(base_level, placements):
    import dataclasses
    return dataclasses.replace(base_level, default_placements=placements)


def _one_wave(level_id, enemy_id, count=1):
    from .model import WaveRow
    return [WaveRow(level_id, 1, enemy_id, count, 1.0, 0.0)]


def _case_permastun(ctx):
    towers, enemies, _w, levels = ctx
    level = levels["L1"]
    placements = {"S3": "gong"}  # gong sits by the path
    result = simulate(
        level, towers, enemies, _one_wave("L1", "mullet"), placements,
        seed=42, options=SimOptions(stun_dr=False, max_ticks=60 * 30),
        tower_overrides={"gong": {"stun_dur": 5.0, "atk_interval": 1.0,
                                  "stun_cd": 1.0, "range": 400.0}},
    )
    # mullet cannot die here (gong deals 0 damage), so it stays in range
    # being re-stunned for the whole scenario.
    check_stun_uptime(result, placements)


def _case_slow_stack(ctx):
    towers, enemies, _w, levels = ctx
    level = levels["L1"]
    placements = {"S2": "fridge", "S5": "fridge"}
    result = simulate(
        level, towers, enemies, _one_wave("L1", "mullet"), placements,
        seed=42, options=SimOptions(slow_stacking="mult", max_ticks=60 * 30),
        tower_overrides={"fridge": {"slow_pct": 50.0, "range": 400.0,
                                    "splash_radius": 400.0, "dmg": 0.0}},
    )
    check_slow(result, placements)


def _case_chef_mutual(ctx):
    towers, enemies, _w, levels = ctx
    level = levels["L1"]
    placements = {"S2": "chef", "S5": "chef"}  # S2 and S5 are adjacent
    result = simulate(
        level, towers, enemies, _one_wave("L1", "crab"), placements,
        seed=42, options=SimOptions(allow_chef_copy=True, max_ticks=60 * 30),
    )
    check_chef(result, placements)


def _case_exponential_economy(ctx):
    from .engine import Trace
    from .engine import SimResult, TowerStats
    # Constructed config: kill income doubling every wave for 5 waves.
    gains = [10.0, 20.0, 40.0, 80.0, 160.0]
    trace = Trace()
    rice = 100.0
    for i, g in enumerate(gains, start=1):
        trace.wave_rice.append((i, rice, rice + g))
        rice += g
    result = SimResult(outcome="win", end_wave=5, rice=rice, duration_s=0.0,
                       leaks=0, per_tower={}, trace=trace, seed=42)
    check_economy(result, {"config": "income=10*2^(wave-1)"})


_SELF_TESTS = [
    ("permastun", _case_permastun),
    ("slow_stacking_mult", _case_slow_stack),
    ("chef_mutual_copy", _case_chef_mutual),
    ("exponential_economy", _case_exponential_economy),
]


def self_test(data_dir):
    ctx = load_all(data_dir)
    failed = []
    for name, fn in _SELF_TESTS:
        try:
            fn(ctx)
        except InvariantViolation as exc:
            print(f"self-test {name}: correctly rejected -> {exc}")
        except Exception as exc:  # wrong kind of failure still counts as detection? no: report
            failed.append(name)
            print(f"self-test {name}: ERROR (not an invariant violation): {exc!r}")
        else:
            failed.append(name)
            print(f"self-test {name}: NOT REJECTED -- assertion is broken")
    if failed:
        print(f"SELF-TEST FAILED: {failed}")
        return 1
    print("SELF-TEST PASSED: all 4 broken scenarios were rejected")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(prog="sim.asserts")
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--data", default=os.path.join(os.path.dirname(__file__), "..", "data"))
    args = ap.parse_args(argv)
    if args.self_test:
        return self_test(os.path.normpath(args.data))
    # Default: run the stock L1 config through every invariant.
    towers, enemies, waves, levels = load_all(os.path.normpath(args.data))
    level = levels["L1"]
    result = simulate(level, towers, enemies, waves["L1"],
                      level.default_placements, seed=42)
    try:
        run_all(result, level.default_placements)
    except InvariantViolation as exc:
        print(f"INVARIANT VIOLATION: {exc}")
        return 1
    print(f"all invariants hold for L1 default config "
          f"(outcome={result.outcome}, peak stun uptime="
          f"{metrics.peak_stun_uptime(result.trace):.1%}, "
          f"min speed ratio={result.trace.min_speed_ratio:.2f})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
