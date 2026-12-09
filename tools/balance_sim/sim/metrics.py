"""Derived metrics from a SimResult (used by asserts and the reporter)."""
from __future__ import annotations


def peak_stun_uptime(trace):
    peak = 0.0
    for _uid, (stunned, alive) in trace.stun_by_enemy.items():
        if alive > 0:
            peak = max(peak, stunned / alive)
    return peak


def wave_net_gains(trace):
    """Net rice gained per wave (end - start). Build costs are paid before
    wave 1, so wave gains reflect kill income only."""
    return [end - start for _idx, start, end in trace.wave_rice]
