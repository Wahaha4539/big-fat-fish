"""Chef tower copy resolution, done once at build time.

Rules (design intent, do not 'optimise'):
- a tower is a copier iff its towers.csv row has copy_max_layers > 0
  (data-driven: 'chef' in data/, 'distillation_tower' in data_game/);
- copy coefficient comes from the copier's own towers.csv row;
- a copier never copies a copier (unless the engine is deliberately run
  in the broken allow_chef_copy mode used by the self-test);
- copy depth is capped by copy_max_layers and never recurses.
"""
from __future__ import annotations

from .model import EffectiveTower

CHEF_ID = "chef"  # legacy name; detection is by copy_max_layers, not id


def _is_copier(tdef):
    return tdef.copy_max_layers > 0


def nominal_power(t):
    """Deterministic 'strongest' ranking. Damage DPS first; pure-control
    towers get a control score so they are copyable in principle."""
    if t.dmg > 0:
        return t.dmg / t.atk_interval
    control = 0.0
    if t.stun_dur > 0:
        control += 10.0 * t.stun_dur / max(t.stun_cd, t.atk_interval)
    control += 0.2 * t.slow_pct
    return control


def _own(slot_id, t):
    return EffectiveTower(
        slot_id=slot_id, tower_id=t.id, source_id=t.id, source_slot=slot_id,
        dmg=t.dmg, atk_interval=t.atk_interval, range=t.range,
        projectile_speed=t.projectile_speed, splash_radius=t.splash_radius,
        slow_pct=t.slow_pct, slow_dur=t.slow_dur, stun_dur=t.stun_dur,
        stun_cd=t.stun_cd, layers=0,
    )


def _zeroed(slot_id, t):
    eff = _own(slot_id, t)
    eff.dmg = 0.0
    eff.slow_pct = 0.0
    eff.slow_dur = 0.0
    eff.stun_dur = 0.0
    eff.splash_radius = 0.0
    return eff


def resolve_placements(placements, towers, adjacency, allow_chef_copy=False,
                       levels=None, upgrade_spec=()):
    """placements: {slot_id: tower_id}. Returns {slot_id: EffectiveTower}
    in ascending slot_id order (fixed traversal = reproducibility).

    levels: optional {slot_id: upgrade_level 1..3}; upgrade_spec is the
    level's (cost_mults, dmg_mults, interval_mults, range_adds). A chef
    copies its neighbour's *upgraded* stats, mirroring the game reading
    the neighbour's current damage at fire time."""
    levels = levels or {}

    def own(slot_id, t):
        eff = _own(slot_id, t)
        lvl = levels.get(slot_id, 0)
        if lvl and upgrade_spec:
            _cm, dmg_m, int_m, rng_a = upgrade_spec
            eff.dmg *= dmg_m[lvl - 1]
            eff.atk_interval *= int_m[lvl - 1]
            eff.range += rng_a[lvl - 1]
        return eff

    out = {}
    for slot_id in sorted(placements):
        tid = placements[slot_id]
        tdef = towers[tid]
        if not _is_copier(tdef):
            out[slot_id] = own(slot_id, tdef)
            continue
        # Chef: scan neighbours in adjacency order, pick strongest by
        # (power, then lowest slot_id) -- fully deterministic.
        best = None  # (power, slot_id, EffectiveTower of source)
        for n_slot in adjacency.get(slot_id, []):
            if n_slot not in placements:
                continue
            n_tid = placements[n_slot]
            if _is_copier(towers[n_tid]) and not allow_chef_copy:
                continue
            src_eff = out.get(n_slot)
            if src_eff is None:
                src_eff = own(n_slot, towers[n_tid])
            power = nominal_power(src_eff)
            if best is None or power > best[0] or (power == best[0] and n_slot < best[1]):
                best = (power, n_slot, src_eff, n_tid)
        if best is None:
            out[slot_id] = _zeroed(slot_id, tdef)
            continue
        _, src_slot, src, src_tid = best
        coeff = tdef.copy_coeff
        layers = src.layers + 1
        if layers > tdef.copy_max_layers:  # cap: fall back to inert
            out[slot_id] = _zeroed(slot_id, tdef)
            continue
        out[slot_id] = EffectiveTower(
            slot_id=slot_id, tower_id=tid, source_id=src_tid,
            source_slot=src_slot,
            dmg=src.dmg * coeff,
            atk_interval=src.atk_interval,
            range=src.range,
            projectile_speed=src.projectile_speed,
            splash_radius=src.splash_radius,
            slow_pct=src.slow_pct * coeff,
            slow_dur=src.slow_dur * coeff,
            stun_dur=src.stun_dur * coeff,
            stun_cd=src.stun_cd,
            layers=layers,
        )
    return out
