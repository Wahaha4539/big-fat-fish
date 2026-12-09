"""Headless batch runner and report generator.

    python -m sim.run --level L1 --seed 42 --runs 100 --out out/

Writes out/runs.csv (one row per run, all metrics) and out/report.md.
Output contains no timestamps or other wall-clock data, so two invocations
with the same arguments are byte-identical.
"""
from __future__ import annotations

import argparse
import csv
import dataclasses
import os
import sys

from . import metrics
from .engine import SimOptions, simulate
from .loader import DataError, load_all


def _f(value, nd=6):
    return f"{value:.{nd}f}"


def _pct(value):
    return f"{value * 100.0:.2f}%"


def _quantile(values, q):
    """Linear-interpolation quantile on an already sorted list."""
    if not values:
        return 0.0
    pos = (len(values) - 1) * q
    lo = int(pos)
    hi = min(lo + 1, len(values) - 1)
    return values[lo] + (values[hi] - values[lo]) * (pos - lo)


def _mean(values):
    return sum(values) / len(values) if values else 0.0


def _run_seed(seed, run_idx):
    return seed + run_idx


def _collect(level, towers, enemies, wave_rows, seed, runs, options):
    # Slots = every slot a tower ever stood on (opening placements plus
    # mid-game build-plan purchases), in fixed ascending order.
    records = []
    slot_set = set(level.default_placements)
    for i in range(runs):
        run_seed = _run_seed(seed, i)
        result = simulate(level, towers, enemies, wave_rows,
                          level.default_placements, seed=run_seed,
                          options=options)
        slot_set.update(result.per_tower)
        total_damage = sum(st.damage for st in result.per_tower.values())
        towers_row = {}
        for slot in sorted(result.per_tower):
            st = result.per_tower[slot]
            eff = result.trace.effective.get(slot)
            towers_row[slot] = {
                "tower": eff.tower_id if eff else level.default_placements.get(slot, ""),
                "damage": st.damage,
                "share": (st.damage / total_damage) if total_damage > 0 else 0.0,
                "kills": st.kills,
            }
        economy = ";".join(
            f"{idx}:{_f(start, 1)}/{_f(end, 1)}"
            for idx, start, end in result.trace.wave_rice
        )
        records.append({
            "run": i + 1,
            "seed": run_seed,
            "outcome": result.outcome,
            "end_wave": result.end_wave,
            "rice": result.rice,
            "duration_s": result.duration_s,
            "leaks": result.leaks,
            "total_damage": total_damage,
            "peak_stun_uptime": metrics.peak_stun_uptime(result.trace),
            "min_speed_ratio": result.trace.min_speed_ratio,
            "economy": economy,
            "towers": towers_row,
        })
    slots = sorted(slot_set)
    for rec in records:  # normalise: every record carries every slot
        for slot in slots:
            rec["towers"].setdefault(slot, {
                "tower": level.default_placements.get(slot, ""),
                "damage": 0.0, "share": 0.0, "kills": 0})
    return records, slots


def _csv_fieldnames(slots):
    names = ["run", "seed", "level", "outcome", "end_wave", "rice",
             "duration_s", "leaks", "total_damage", "peak_stun_uptime",
             "min_speed_ratio", "economy"]
    for slot in slots:
        names += [f"slot_{slot}_tower", f"slot_{slot}_damage",
                  f"slot_{slot}_damage_share", f"slot_{slot}_kills"]
    return names


def _write_csv(path, level_id, slots, records):
    fieldnames = _csv_fieldnames(slots)
    with open(path, "w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames,
                                lineterminator="\n")
        writer.writeheader()
        for rec in records:
            row = {
                "run": rec["run"],
                "seed": rec["seed"],
                "level": level_id,
                "outcome": rec["outcome"],
                "end_wave": rec["end_wave"],
                "rice": _f(rec["rice"]),
                "duration_s": _f(rec["duration_s"]),
                "leaks": rec["leaks"],
                "total_damage": _f(rec["total_damage"]),
                "peak_stun_uptime": _f(rec["peak_stun_uptime"]),
                "min_speed_ratio": _f(rec["min_speed_ratio"]),
                "economy": rec["economy"],
            }
            for slot in slots:
                info = rec["towers"][slot]
                row[f"slot_{slot}_tower"] = info["tower"]
                row[f"slot_{slot}_damage"] = _f(info["damage"])
                row[f"slot_{slot}_damage_share"] = _f(info["share"])
                row[f"slot_{slot}_kills"] = info["kills"]
            writer.writerow(row)


def _write_report(path, level, towers, records, seed, runs, slots=None):
    if slots is None:
        slots = sorted(level.default_placements)
    slot_tower = {}
    for rec in records:
        for slot in slots:
            tid = rec["towers"][slot]["tower"]
            if tid:
                slot_tower[slot] = tid
    n = len(records)
    outcomes = {}
    end_waves = {}
    rice = []
    stun = []
    min_speed = []
    tower_damage = {slot: 0.0 for slot in slots}
    tower_kills = {slot: 0 for slot in slots}
    wave_start = {}
    wave_end = {}
    total_damage_all = 0.0
    for rec in records:
        outcomes[rec["outcome"]] = outcomes.get(rec["outcome"], 0) + 1
        end_waves[rec["end_wave"]] = end_waves.get(rec["end_wave"], 0) + 1
        rice.append(rec["rice"])
        stun.append(rec["peak_stun_uptime"])
        min_speed.append(rec["min_speed_ratio"])
        total_damage_all += rec["total_damage"]
        for slot in slots:
            tower_damage[slot] += rec["towers"][slot]["damage"]
            tower_kills[slot] += rec["towers"][slot]["kills"]
        for part in rec["economy"].split(";"):
            idx_s, pair = part.split(":")
            start_s, end_s = pair.split("/")
            idx = int(idx_s)
            wave_start.setdefault(idx, []).append(float(start_s))
            wave_end.setdefault(idx, []).append(float(end_s))

    rice_sorted = sorted(rice)
    stun_sorted = sorted(stun)
    speed_sorted = sorted(min_speed)
    wins = outcomes.get("win", 0)

    lines = [
        f"# {level.id} 平衡仿真报告",
        "",
        "## 运行配置",
        f"- 关卡: {level.id}",
        "- 塔位: " + ", ".join(
            f"{slot}={towers[slot_tower[slot]].name}"
            for slot in slots),
        f"- seed: {seed} (第 i 次运行使用 seed+i-1, i=1..{runs})",
        f"- 运行次数: {runs}",
        f"- 起始白饭: {_f(level.start_rice, 1)}; 建塔花费: "
        f"{_f(sum(towers[tid].cost_rice for tid in level.default_placements.values()), 1)}",
        "",
        "## 通关率",
        f"- 通关 {wins}/{n} = {_pct(wins / n if n else 0.0)}",
        "- 结局分布: " + ", ".join(
            f"{k}={outcomes[k]}" for k in sorted(outcomes)),
        "",
        "## 结束时波次分布",
        "| 波次 | 次数 | 占比 |",
        "| --- | --- | --- |",
    ]
    for wave in sorted(end_waves):
        count = end_waves[wave]
        lines.append(f"| {wave} | {count} | {_pct(count / n if n else 0.0)} |")
    lines += [
        "",
        "## 剩余白饭",
        "| 均值 | p10 | p50 | p90 | 最小 | 最大 |",
        "| --- | --- | --- | --- | --- | --- |",
        f"| {_f(_mean(rice), 2)} | {_f(_quantile(rice_sorted, 0.10), 2)} | "
        f"{_f(_quantile(rice_sorted, 0.50), 2)} | "
        f"{_f(_quantile(rice_sorted, 0.90), 2)} | "
        f"{_f(rice_sorted[0], 2)} | {_f(rice_sorted[-1], 2)} |",
        "",
        "## 每塔伤害占比",
        "| 塔位 | 塔 | 平均伤害 | 伤害占比 | 平均击杀 |",
        "| --- | --- | --- | --- | --- |",
    ]
    for slot in slots:
        tower = towers[slot_tower.get(slot, "")]
        share = (tower_damage[slot] / total_damage_all
                 if total_damage_all > 0 else 0.0)
        lines.append(
            f"| {slot} | {tower.name} | {_f(tower_damage[slot] / n, 2)} | "
            f"{_pct(share)} | {_f(tower_kills[slot] / n, 2)} |")
    lines += [
        "",
        "## 控制指标",
        "| 指标 | 均值 | 最小 | p50 | 最大 | 说明 |",
        "| --- | --- | --- | --- | --- | --- |",
        f"| 峰值眩晕 uptime | {_pct(_mean(stun))} | "
        f"{_pct(stun_sorted[0])} | "
        f"{_pct(_quantile(stun_sorted, 0.50))} | "
        f"{_pct(stun_sorted[-1])} | 不变式上限 60% |",
        f"| 最低移速比例 | {_f(_mean(min_speed), 4)} | "
        f"{_f(speed_sorted[0], 4)} | "
        f"{_f(_quantile(speed_sorted, 0.50), 4)} | "
        f"{_f(speed_sorted[-1], 4)} | 越快越强；减速下限 0.35 |",
        "",
        "## 经济序列（每波开始/结束白饭均值）",
        "| 波次 | 开始 | 结束 | 净增 |",
        "| --- | --- | --- | --- |",
    ]
    for idx in sorted(wave_start):
        start = _mean(wave_start[idx])
        end = _mean(wave_end[idx])
        lines.append(f"| {idx} | {_f(start, 2)} | {_f(end, 2)} | "
                     f"{_f(end - start, 2)} |")
    lines.append("")
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))


def main(argv=None):
    ap = argparse.ArgumentParser(prog="sim.run")
    ap.add_argument("--level", default="L1")
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--runs", type=int, default=100)
    ap.add_argument("--out", default="out")
    ap.add_argument("--data", default=None)
    ap.add_argument("--strategy", default="combo",
                    help="named build strategy from levels.json plans "
                         "(combo = the level's default plan)")
    args = ap.parse_args(argv)
    if args.runs < 1:
        ap.error("--runs must be >= 1")
    data_dir = os.path.normpath(
        args.data or os.path.join(os.path.dirname(__file__), "..", "data"))
    try:
        towers, enemies, waves, levels = load_all(data_dir)
    except (DataError, OSError, ValueError, KeyError) as exc:
        print(f"data error: {exc}", file=sys.stderr)
        return 2
    if args.level not in levels:
        print(f"data error: unknown level {args.level!r}", file=sys.stderr)
        return 2
    level = levels[args.level]
    if args.level not in waves:
        print(f"data error: no waves for level {args.level!r}", file=sys.stderr)
        return 2
    if not level.default_placements:
        print(f"data error: level {args.level!r} has no default placements",
              file=sys.stderr)
        return 2
    if args.strategy != "combo":
        named = {name: (pl, bp) for name, pl, bp in level.plans}
        if args.strategy not in named:
            print(f"data error: level {args.level!r} has no strategy "
                  f"{args.strategy!r} (has: {sorted(named)})",
                  file=sys.stderr)
            return 2
        placements, plan = named[args.strategy]
        level = dataclasses.replace(
            level, default_placements=placements, build_plan=plan)

    records, slots = _collect(level, towers, enemies, waves[args.level],
                              args.seed, args.runs, SimOptions())
    os.makedirs(args.out, exist_ok=True)
    csv_path = os.path.join(args.out, "runs.csv")
    report_path = os.path.join(args.out, "report.md")
    _write_csv(csv_path, level.id, slots, records)
    _write_report(report_path, level, towers, records, args.seed, args.runs,
                  slots=slots)
    print(f"wrote {csv_path} and {report_path} ({args.runs} runs)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
