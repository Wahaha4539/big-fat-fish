#!/usr/bin/env python3
"""Generate slot candidates + diagnostic overlays for ch2-6 map data."""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANES_JSON = os.path.join(ROOT, "tools/chapter_route_data/lanes.json")
OUT_JSON = os.path.join(ROOT, "tools/chapter_route_data/mapdata.json")
OVERLAY_DIR = os.path.join(ROOT, "docs/art-diagnosis/chapter_routes")

POT = {
    2: [1840, 483],
    3: [1840, 500],
    4: [1840, 484],
    5: [1840, 510],
    6: [1840, 450],
}
EXTRA_POTS = {
    4: [[894, 968]],
    5: [[906, 968]],
    6: [[879, 968]],
}
ROSTER = {
    2: ["mold_blob", "rice_thief_crab", "token_nibbler_sardine", "mirror_mullet",
        "rate_limit_snail", "persona_loader_squid", "clock_out_clam",
        "comment_spammer_gull", "clone_flood"],
    3: ["rate_limit_snail", "token_nibbler_sardine", "mold_blob", "rice_thief_crab",
        "mirror_mullet", "clock_out_clam", "persona_loader_squid",
        "comment_spammer_gull", "clone_flood"],
    4: ["persona_loader_squid", "rice_thief_crab", "clock_out_clam", "mold_blob",
        "token_nibbler_sardine", "mirror_mullet", "rate_limit_snail",
        "comment_spammer_gull", "clone_flood"],
    5: ["comment_spammer_gull", "token_nibbler_sardine", "clone_flood",
        "rice_thief_crab", "mirror_mullet", "mold_blob", "rate_limit_snail",
        "persona_loader_squid", "clock_out_clam"],
    6: ["overtime_lobster", "token_nibbler_sardine", "rice_thief_crab",
        "clone_flood", "mirror_mullet", "mold_blob", "comment_spammer_gull",
        "rate_limit_snail", "persona_loader_squid"],
}


def seg_dist(p, a, b):
    p = np.array(p, dtype=float)
    a = np.array(a, dtype=float)
    b = np.array(b, dtype=float)
    ab = b - a
    if np.dot(ab, ab) < 1e-9:
        return np.linalg.norm(p - a)
    t = max(0.0, min(1.0, np.dot(p - a, ab) / np.dot(ab, ab)))
    return np.linalg.norm(p - (a + ab * t))


def lane_dist(p, lanes):
    best = 1e9
    for lane in lanes:
        for i in range(len(lane) - 1):
            best = min(best, seg_dist(p, lane[i], lane[i + 1]))
    return best


def pick_slots(lanes, pot, chapter):
    cands = []
    for x in range(120, 1801, 15):
        for y in range(130, 881, 15):
            p = (x, y)
            d = lane_dist(p, lanes)
            if d < 140:
                continue
            if math.dist(p, pot) < 150:
                continue
            cands.append((x, y, d))
    # Score favours road clearance + a little central preference.
    def score(c):
        x, y, d = c
        edge_penalty = max(0.0, 90.0 - min(x, 1920 - x)) * 0.4
        edge_penalty += max(0.0, 140.0 - min(y, 880 - y)) * 0.4
        return d * 1.0 - edge_penalty

    cands.sort(key=score, reverse=True)
    chosen = []
    min_gap = 160.0
    # Alternate upper/lower rows, spread over six x bands.
    bands = 6
    for band in range(bands):
        x0 = 100 + band * (1720 / bands)
        x1 = 100 + (band + 1) * (1720 / bands)
        for want_upper in (True, False):
            pool = [c for c in cands if x0 <= c[0] < x1
                    and ((c[1] < 520) if want_upper else (c[1] >= 520))]
            pool.sort(key=score, reverse=True)
            for c in pool:
                if all(math.dist((c[0], c[1]), (s[0], s[1])) >= min_gap for s in chosen):
                    chosen.append(c)
                    break
    # Fill to 12 if some bands had no candidate.
    for c in cands:
        if len(chosen) >= 12:
            break
        if all(math.dist((c[0], c[1]), (s[0], s[1])) >= min_gap for s in chosen):
            chosen.append(c)
    chosen.sort(key=lambda c: (c[1] > 500, c[0]))
    pads = ["sand", "stone", "shell"]
    slots = []
    for i, c in enumerate(chosen):
        slots.append({
            "id": f"ch{chapter}_slot_{i+1:02d}",
            "pos": [int(round(c[0])), int(round(c[1]))],
            "pad": pads[i % 3],
            "dist": round(c[2], 1),
        })
    return slots


def main():
    data = json.load(open(LANES_JSON))
    out = {}
    os.makedirs(OVERLAY_DIR, exist_ok=True)
    for ch in range(2, 7):
        chs = str(ch)
        lanes = data[chs]["lanes"]
        src_w, src_h = data[chs]["source_size"]
        pot = POT[ch]
        slots = pick_slots(lanes, pot, ch)
        out[chs] = {
            "background_source_size": data[chs]["source_size"],
            "lanes": lanes,
            "slots": slots,
            "pot": {"pos": pot, "anchor": "center", "hp": 20},
            "roster": ROSTER[ch],
            "boss_id": f"boss_{ch}",
        }
        print(f"ch{ch}: {len(slots)} slots, min dist {min(s['dist'] for s in slots):.1f}")

        # overlay on the source image (design -> source inverse cover transform)
        img = Image.open(os.path.join(ROOT, f"assets/art/unified/ch{ch}/bg/bg_ch{ch}.webp"))
        scale = max(1920.0 / src_w, 1080.0 / src_h)
        ox = (1920.0 - src_w * scale) / 2.0
        oy = (1080.0 - src_h * scale) / 2.0
        def to_src(p):
            return ((p[0] - ox) / scale, (p[1] - oy) / scale)
        canvas = img.convert("RGB")
        draw = ImageDraw.Draw(canvas)
        colors = [(255, 40, 40), (30, 120, 255), (30, 200, 80)]
        for idx, lane in enumerate(lanes):
            draw.line([to_src(p) for p in lane], fill=colors[idx % 3], width=5, joint="curve")
        for s in slots:
            x, y = to_src(s["pos"])
            r = 128 / 2 / scale
            draw.ellipse([x - r, y - r, x + r, y + r], outline=(255, 210, 20), width=4)
            draw.text((x - 8, y - 8), "+", fill=(255, 240, 120))
        px, py = to_src(pot)
        r = 20
        draw.ellipse([px - r, py - r, px + r, py + r], fill=(255, 80, 80), outline=(80, 0, 0), width=3)
        for index, extra_pot in enumerate(EXTRA_POTS.get(ch, [])):
            ex, ey = to_src(extra_pot)
            r = 20
            draw.ellipse([ex - r, ey - r, ex + r, ey + r], fill=(255, 166, 0), outline=(70, 35, 0), width=4)
            draw.text((ex - 8, ey - 8), f"P{index + 2}", fill=(30, 15, 0))
        canvas.save(os.path.join(OVERLAY_DIR, f"codex_ch{ch}_overlay.png"))
    with open(OUT_JSON, "w") as f:
        json.dump(out, f, indent=2)


if __name__ == "__main__":
    main()
