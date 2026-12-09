#!/usr/bin/env python3
"""Build tuning variant datasets from data_game/ by editing levels.json only.
Variants:
  baseline : untouched copy (sanity check, expect 21/48)
  hp125    : chapter HP growth 1.35 -> 1.25
  hp122    : chapter HP growth 1.35 -> 1.22
  rice80   : start_rice 150+40*(ch-1)+10*(lv-1) -> 150+80*(ch-1)+10*(lv-1)
  combo    : hp125 + rice80
"""
import json, os, shutil

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(BASE, "data_game")
TUN = os.path.join(BASE, "tuning")

def chapter_of(g):
    k = int(g[1:])
    return (k - 1) // 8 + 1, (k - 1) % 8 + 1

def build(name, hp_growth=None, rice_per_chapter=None):
    dst = os.path.join(TUN, f"data_{name}")
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(SRC, dst)
    p = os.path.join(dst, "levels.json")
    lv = json.load(open(p))
    for g, v in lv.items():
        ch, lvn = chapter_of(g)
        if hp_growth is not None:
            f = (hp_growth / 1.35) ** (ch - 1)
            v["hp_mult_by_wave"] = [round(x * f, 6) for x in v["hp_mult_by_wave"]]
        if rice_per_chapter is not None:
            v["start_rice"] = 150 + rice_per_chapter * (ch - 1) + 10 * (lvn - 1)
    json.dump(lv, open(p, "w"), ensure_ascii=False, indent=1)
    print("built", name)

build("baseline")
build("hp125", hp_growth=1.25)
build("hp122", hp_growth=1.22)
build("rice80", rice_per_chapter=80)
build("combo", hp_growth=1.25, rice_per_chapter=80)
