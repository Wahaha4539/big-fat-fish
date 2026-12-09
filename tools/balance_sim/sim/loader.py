"""Loaders for data/. Every gameplay number comes from these files.

Validation is strict on purpose: a missing/empty numeric cell (e.g. deleting
a tower's cost_rice) is a startup error, never a silent default.
"""
from __future__ import annotations

import csv
import json
import os

from .model import EnemyDef, Level, TowerDef, WaveRow

TOWER_COLUMNS = [
    "id", "name", "tier", "cost_rice", "dmg", "atk_interval", "range",
    "projectile_speed", "splash_radius", "slow_pct", "slow_dur",
    "stun_dur", "stun_cd", "copy_coeff", "copy_max_layers", "notes",
]
ENEMY_COLUMNS = ["id", "hp", "speed", "armor", "reward_rice", "leak", "traits"]
WAVE_COLUMNS = ["level_id", "wave_idx", "enemy_id", "count", "interval", "spawn_delay"]


class DataError(Exception):
    pass


def _num(row, col, ctx, integer=False):
    raw = row.get(col)
    if raw is None or str(raw).strip() == "":
        raise DataError(f"{ctx}: missing value for '{col}'")
    try:
        val = float(raw)
    except (TypeError, ValueError):
        raise DataError(f"{ctx}: '{col}' is not a number: {raw!r}")
    return int(val) if integer else val


def _opt_num(row, col, default=0.0):
    """Optional numeric column: absent/empty cells yield the default
    (used for columns added after a dataset was first generated)."""
    raw = row.get(col)
    if raw is None or str(raw).strip() == "":
        return default
    return float(raw)


def _check_header(fieldnames, required, ctx):
    if fieldnames is None:
        raise DataError(f"{ctx}: empty file")
    missing = [c for c in required if c not in fieldnames]
    if missing:
        raise DataError(f"{ctx}: missing columns {missing}")


def load_towers(path):
    towers = {}
    with open(path, newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        _check_header(reader.fieldnames, TOWER_COLUMNS, "towers.csv")
        for lineno, row in enumerate(reader, start=2):
            ctx = f"towers.csv:{lineno}"
            tid = (row.get("id") or "").strip()
            if not tid:
                raise DataError(f"{ctx}: missing id")
            if tid in towers:
                raise DataError(f"{ctx}: duplicate tower id {tid!r}")
            towers[tid] = TowerDef(
                id=tid,
                name=(row.get("name") or "").strip(),
                tier=_num(row, "tier", ctx, integer=True),
                cost_rice=_num(row, "cost_rice", ctx),
                dmg=_num(row, "dmg", ctx),
                atk_interval=_num(row, "atk_interval", ctx),
                range=_num(row, "range", ctx),
                projectile_speed=_num(row, "projectile_speed", ctx),
                splash_radius=_num(row, "splash_radius", ctx),
                slow_pct=_num(row, "slow_pct", ctx),
                slow_dur=_num(row, "slow_dur", ctx),
                stun_dur=_num(row, "stun_dur", ctx),
                stun_cd=_num(row, "stun_cd", ctx),
                copy_coeff=_num(row, "copy_coeff", ctx),
                copy_max_layers=_num(row, "copy_max_layers", ctx, integer=True),
                notes=(row.get("notes") or "").strip(),
            )
    if not towers:
        raise DataError("towers.csv: no towers defined")
    return towers


def load_enemies(path):
    enemies = {}
    with open(path, newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        _check_header(reader.fieldnames, ENEMY_COLUMNS, "enemies.csv")
        for lineno, row in enumerate(reader, start=2):
            ctx = f"enemies.csv:{lineno}"
            eid = (row.get("id") or "").strip()
            if not eid:
                raise DataError(f"{ctx}: missing id")
            if eid in enemies:
                raise DataError(f"{ctx}: duplicate enemy id {eid!r}")
            enemies[eid] = EnemyDef(
                id=eid,
                hp=_num(row, "hp", ctx),
                speed=_num(row, "speed", ctx),
                armor=_num(row, "armor", ctx),
                reward_rice=_num(row, "reward_rice", ctx),
                leak=_num(row, "leak", ctx),
                traits=(row.get("traits") or "none").strip(),
                atk_dmg=_opt_num(row, "atk_dmg"),
                atk_interval=_opt_num(row, "atk_interval"),
                atk_range=_opt_num(row, "atk_range"),
                lamps_only=(row.get("lamps_only") or "0").strip()
                in ("1", "true", "True"),
            )
    if not enemies:
        raise DataError("enemies.csv: no enemies defined")
    return enemies


def load_waves(path):
    waves = {}  # level_id -> [WaveRow] in file order
    with open(path, newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        _check_header(reader.fieldnames, WAVE_COLUMNS, "waves.csv")
        for lineno, row in enumerate(reader, start=2):
            ctx = f"waves.csv:{lineno}"
            wr = WaveRow(
                level_id=(row.get("level_id") or "").strip(),
                wave_idx=_num(row, "wave_idx", ctx, integer=True),
                enemy_id=(row.get("enemy_id") or "").strip(),
                count=_num(row, "count", ctx, integer=True),
                interval=_num(row, "interval", ctx),
                spawn_delay=_num(row, "spawn_delay", ctx),
            )
            if not wr.level_id or not wr.enemy_id:
                raise DataError(f"{ctx}: missing level_id/enemy_id")
            waves.setdefault(wr.level_id, []).append(wr)
    return waves


def load_levels(path):
    with open(path, encoding="utf-8") as fh:
        raw = json.load(fh)
    levels = {}
    for lid, spec in raw.items():
        slots = {sid: (float(x), float(y)) for sid, (x, y) in spec["slots"].items()}
        adjacency = {sid: list(ns) for sid, ns in spec.get("adjacency", {}).items()}
        for sid, ns in adjacency.items():
            if sid not in slots:
                raise DataError(f"levels.json:{lid}: adjacency for unknown slot {sid!r}")
            for n in ns:
                if n not in slots:
                    raise DataError(f"levels.json:{lid}: slot {sid!r} adjacent to unknown {n!r}")
        levels[lid] = Level(
            id=lid,
            slots=slots,
            adjacency=adjacency,
            path=[(float(x), float(y)) for x, y in spec["path"]],
            start_rice=float(spec.get("start_rice", 0)),
            pot_hp=int(spec.get("pot_hp", 10)),
            default_placements=dict(spec.get("default_placements", {})),
            paths=tuple(
                [(float(x), float(y)) for x, y in lane]
                for lane in spec.get("paths", [])),
            build_plan=tuple(
                (str(s), str(t)) for s, t in spec.get("build_plan", [])),
            plans=tuple(
                (str(name),
                 {str(s): str(t)
                  for s, t in p.get("placements", {}).items()},
                 tuple((str(s), str(t)) for s, t in p.get("build_plan", [])))
                for name, p in spec.get("plans", {}).items()),
            upgrades=_parse_upgrades(spec.get("upgrades")),
            hp_mult_by_wave=tuple(
                float(v) for v in spec.get("hp_mult_by_wave", [])),
            speed_mult=float(spec.get("speed_mult", 1.0)),
            reward_mult=float(spec.get("reward_mult", 1.0)),
            wave_income_base=float(spec.get("wave_income_base", 0.0)),
            wave_income_per_wave=float(spec.get("wave_income_per_wave", 0.0)),
        )
    return levels


def _parse_upgrades(spec):
    if not spec:
        return ()
    return (
        tuple(float(x) for x in spec["cost_mult"]),
        tuple(float(x) for x in spec["dmg_mult"]),
        tuple(float(x) for x in spec["interval_mult"]),
        tuple(float(x) for x in spec["range_add"]),
    )


def load_all(data_dir):
    towers = load_towers(os.path.join(data_dir, "towers.csv"))
    enemies = load_enemies(os.path.join(data_dir, "enemies.csv"))
    waves = load_waves(os.path.join(data_dir, "waves.csv"))
    levels = load_levels(os.path.join(data_dir, "levels.json"))
    for lid, rows in waves.items():
        if lid not in levels:
            raise DataError(f"waves.csv: unknown level {lid!r}")
        for r in rows:
            if r.enemy_id not in enemies:
                raise DataError(f"waves.csv: unknown enemy {r.enemy_id!r}")
    for lvl in levels.values():
        for slot, tid in lvl.default_placements.items():
            if slot not in lvl.slots:
                raise DataError(f"levels.json:{lvl.id}: placement on unknown slot {slot!r}")
            if tid not in towers:
                raise DataError(f"levels.json:{lvl.id}: placement of unknown tower {tid!r}")
        for slot, tid in lvl.build_plan:
            if slot not in lvl.slots:
                raise DataError(f"levels.json:{lvl.id}: build plan on unknown slot {slot!r}")
            if tid not in towers:
                raise DataError(f"levels.json:{lvl.id}: build plan of unknown tower {tid!r}")
            if slot in lvl.default_placements:
                raise DataError(f"levels.json:{lvl.id}: build plan slot {slot!r} already placed")
        for name, placements, plan in lvl.plans:
            for slot, tid in list(placements.items()) + list(plan):
                if slot not in lvl.slots:
                    raise DataError(f"levels.json:{lvl.id}: plan {name!r} on unknown slot {slot!r}")
                if tid not in towers:
                    raise DataError(f"levels.json:{lvl.id}: plan {name!r} of unknown tower {tid!r}")
    return towers, enemies, waves, levels
