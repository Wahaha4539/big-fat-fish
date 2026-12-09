"""Strategy sweep over a converted dataset (survives in-repo, unlike /tmp).

    python3 tuning/sweep.py <data_dir> [<data_dir2> ...]
Prints combo/damage/spam totals + per-chapter wins per dataset, and a
best-of line when two datasets are given (per-level OR of wins).
"""
import dataclasses
import os
import sys

SIM = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, SIM)
from sim.loader import load_all
from sim.engine import simulate


def wins_for(data_dir):
    towers, enemies, waves, levels = load_all(data_dir)
    out = {}
    for name in ('combo', 'damage', 'spam'):
        w = {}
        for n in range(1, 49):
            lv = levels[f'G{n}']
            if name != 'combo':
                named = {nm: (pl, bp) for nm, pl, bp in lv.plans}
                pl, bp = named[name]
                lv = dataclasses.replace(lv, default_placements=pl,
                                         build_plan=bp)
            r = simulate(lv, towers, enemies, waves[f'G{n}'],
                         lv.default_placements, seed=42)
            w[f'G{n}'] = (r.outcome == 'win')
        out[name] = w
    return out


def show(label, res):
    for name in ('combo', 'damage', 'spam'):
        w = res[name]
        per = [sum(1 for n in range((c - 1) * 8 + 1, c * 8 + 1)
                   if w[f'G{n}']) for c in range(1, 7)]
        print(f"  {label} {name:7s} {sum(w.values())}/48 {per}")


if __name__ == '__main__':
    results = []
    for d in sys.argv[1:]:
        r = wins_for(d)
        results.append(r)
        show(os.path.basename(d), r)
    if len(results) == 2:
        merged = {name: {g: results[0][name][g] or results[1][name][g]
                         for g in results[0][name]}
                  for name in results[0]}
        show('best-of', merged)
