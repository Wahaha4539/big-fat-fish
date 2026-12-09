#!/usr/bin/env python3
"""Validate ChapterMapData ch2-6 geometry and roster ids."""
import math
import re

ROOT = "."
data_text = open("scripts/ChapterMapData.gd").read()


def seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    l2 = dx * dx + dy * dy
    if l2 == 0:
        return math.hypot(p[0] - ax, p[1] - ay)
    t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / l2))
    return math.hypot(p[0] - (ax + t * dx), p[1] - (ay + t * dy))


def lane_dist(p, lanes):
    return min(seg_dist(p, lane[i], lane[i + 1])
               for lane in lanes for i in range(len(lane) - 1))


gd = open("scripts/GameData.gd").read()
rosters = {}
for ch in range(2, 7):
    m = re.search(r"\n\t%d: \[\n(.*?)\n\t\]" % ch, gd, re.S)
    rosters[ch] = re.findall(r'\["([a-z0-9_]+)"', m.group(1)) if m else []

ok = True
for ch in range(2, 7):
    start = data_text.index("\n\t%d: {" % ch)
    end = data_text.find("\n\t%d: {" % (ch + 1))
    if end == -1:
        end = data_text.index("\n}\n\nstatic func", start)
    block = data_text[start:end]
    lanes_part = block[block.index('"lanes": ['):block.index('"slots": [')]
    lanes = []
    for line in lanes_part.splitlines():
        pts = re.findall(r"Vector2\((-?[\d.]+), (-?[\d.]+)\)", line)
        if pts:
            lanes.append([(float(x), float(y)) for x, y in pts])
    slots_part = block[block.index('"slots": ['):block.index('"pot":')]
    slots = [(float(x), float(y)) for x, y in re.findall(r'"pos": Vector2\((-?[\d.]+), (-?[\d.]+)\)', slots_part)]
    pot_m = re.search(r'"pot": \{"pos": Vector2\((-?[\d.]+), (-?[\d.]+)\)', block)
    pot = (float(pot_m.group(1)), float(pot_m.group(2)))
    roster_start = block.index('"roster": [') + len('"roster": [')
    roster = re.findall(r'"([a-z0-9_]+)"', block[roster_start:block.index('"boss_id"')])
    in_frame = all(0 <= x <= 1920 and 0 <= y <= 1080 for lane in lanes for x, y in lane)
    edge_ok = True
    for lane in lanes:
        horizontal = abs(lane[-1][0] - lane[0][0]) >= abs(lane[-1][1] - lane[0][1])
        if horizontal:
            edge_ok &= lane[0][0] == 0 and lane[-1][0] == 1920
        else:
            edge_ok &= lane[0][1] == 0 and lane[-1][1] == 1080
    dists = [lane_dist(s, lanes) for s in slots]
    min_d = min(dists)
    roster_ok = roster == rosters[ch]
    ok &= in_frame and edge_ok and min_d >= 110 and roster_ok
    print(f"ch{ch}: lanes={len(lanes)} slots={len(slots)} pot=({pot[0]:.0f},{pot[1]:.0f}) "
          f"min_slot_dist={min_d:.1f} all_points_in_frame={in_frame} edges_ok={edge_ok} roster_ok={roster_ok}")
    for i, (s, d) in enumerate(zip(slots, dists), 1):
        print(f"  slot_{i:02d} ({s[0]:.0f},{s[1]:.0f}) -> {d:.1f}px")
print("RESULT:", "PASS" if ok else "FAIL")
