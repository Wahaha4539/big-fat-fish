#!/usr/bin/env python3
"""Extract ch2-6 sand-road centerlines for ChapterMapData.

Method: build a sand/stone-road mask from each background's colours, provide a
coarse hand-read polyline per drawn lane, then snap each sample to the local
distance-transform ridge (the middle of the painted road).  Coordinates are
converted to the game's 1920x1080 design space with the same cover transform the
Godot TextureRect uses.
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "assets/art/unified")
OUT_DIR = os.path.join(ROOT, "tools/chapter_route_data")
OVERLAY_DIR = os.path.join(ROOT, "docs/art-diagnosis/chapter_routes")
DESIGN_W, DESIGN_H = 1920.0, 1080.0

COARSE = {
    2: {
        "lanes": [
            [(0, 460), (100, 470), (200, 515), (300, 515), (400, 478), (500, 381),
             (600, 373), (700, 358), (800, 401), (900, 469), (1000, 539),
             (1100, 530), (1200, 531), (1300, 458), (1400, 450), (1500, 407),
             (1600, 426), (1672, 430)],
        ],
    },
    3: {
        "lanes": [
            [(0, 285), (100, 290), (200, 335), (300, 358), (400, 337), (500, 304),
             (600, 264), (700, 239), (800, 208), (900, 233), (1000, 277),
             (1100, 341), (1200, 360), (1300, 332), (1400, 294), (1500, 268),
             (1600, 249), (1672, 255)],
            [(0, 690), (100, 681), (200, 733), (300, 717), (400, 700), (500, 656),
             (600, 614), (700, 598), (800, 623), (900, 667), (1000, 707),
             (1100, 715), (1200, 668), (1300, 633), (1400, 604), (1500, 593),
             (1600, 609), (1672, 615)],
        ],
    },
    4: {
        "lanes": [
            [(0, 465), (100, 464), (200, 492), (300, 473), (400, 430), (500, 419),
             (600, 440), (700, 474), (800, 470), (900, 468), (1000, 470),
             (1100, 512), (1200, 509), (1300, 474), (1400, 436), (1500, 425),
             (1600, 423), (1672, 430)],
            [(855, 0), (855, 100), (832, 150), (819, 200), (840, 250), (869, 300),
             (866, 350), (820, 400), (811, 500), (796, 550), (778, 600),
             (795, 650), (823, 700), (831, 750), (806, 800), (788, 850),
             (745, 900), (720, 941)],
        ],
    },
    5: {
        "lanes": [
            [(0, 230), (100, 242), (200, 279), (300, 286), (400, 240), (500, 219),
             (600, 216), (700, 251), (800, 285), (850, 287), (900, 205),
             (1000, 207), (1100, 205), (1200, 233), (1300, 299), (1400, 266),
             (1500, 234), (1600, 220), (1672, 220)],
            [(0, 660), (100, 659), (200, 708), (300, 715), (400, 672), (500, 629),
             (600, 623), (700, 668), (800, 670), (900, 678), (1000, 657),
             (1100, 633), (1200, 640), (1300, 697), (1400, 726), (1500, 693),
             (1600, 668), (1672, 665)],
            [(825, 0), (792, 100), (807, 150), (830, 200), (763, 250), (848, 300),
             (839, 350), (811, 400), (786, 450), (759, 500), (793, 550),
             (832, 600), (825, 650), (822, 700), (830, 750), (804, 800),
             (776, 850), (787, 900), (790, 941)],
        ],
    },
    6: {
        "lanes": [
            [(0, 200), (100, 244), (200, 275), (300, 273), (400, 207), (500, 170),
             (600, 185), (700, 247), (800, 257), (900, 269), (1000, 201),
             (1100, 170), (1200, 198), (1300, 243), (1400, 277), (1500, 257),
             (1600, 199), (1672, 180)],
            [(0, 580), (100, 592), (200, 658), (300, 682), (400, 648), (500, 585),
             (600, 605), (700, 643), (800, 682), (900, 676), (1000, 671),
             (1100, 615), (1200, 606), (1300, 636), (1400, 675), (1500, 671),
             (1600, 618), (1672, 600)],
            [(828, 0), (798, 100), (813, 150), (854, 200), (789, 250), (847, 300),
             (824, 350), (751, 400), (747, 450), (736, 500), (828, 550),
             (855, 600), (850, 650), (845, 700), (823, 750), (759, 800),
             (749, 850), (787, 900), (780, 941)],
        ],
    },
}


def path_mask(img, chapter):
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    bright = (r + g + b) / 3.0
    mx, mn = a.max(2), a.min(2)
    if chapter == 6:
        mask = ((bright > 115) & (bright < 225) & ((mx - mn) < 42)
                & (g > r - 22) & (b < g + 28) & (b > g - 45))
    else:
        mask = (r > 165) & (g > 145) & (b > 95) & ((r - b) > 30) & ((g - b) > 15)
    mask = ndi.binary_opening(mask, structure=np.ones((5, 5)))
    mask = ndi.binary_closing(mask, structure=np.ones((9, 9)))
    lab, n = ndi.label(mask)
    if n:
        sizes = ndi.sum(mask, lab, range(1, n + 1))
        keep = np.zeros_like(mask)
        for i, s in enumerate(sizes, 1):
            if s > 8000:
                keep |= lab == i
        mask = keep
    return mask


def densify(points, step=12.0):
    out = []
    for i in range(len(points) - 1):
        a = np.array(points[i], dtype=float)
        b = np.array(points[i + 1], dtype=float)
        d = np.linalg.norm(b - a)
        n = max(1, int(d / step))
        for k in range(n):
            out.append(a + (b - a) * (k / n))
    out.append(np.array(points[-1], dtype=float))
    return out


def snap(points, dist, horizontal):
    """Snap dense samples to the local ridge of the distance transform."""
    h, w = dist.shape
    snapped = []
    for p in points:
        if horizontal:
            x = int(round(p[0]))
            y0 = int(round(p[1]))
            best_y, best_d = y0, -1.0
            for dy in range(-62, 63):
                y = y0 + dy
                if 0 <= y < h and 0 <= x < w and dist[y, x] > best_d:
                    best_d, best_y = dist[y, x], y
            snapped.append(np.array([p[0], float(best_y)]))
        else:
            y = int(round(p[1]))
            x0 = int(round(p[0]))
            best_x, best_d = x0, -1.0
            for dx in range(-62, 63):
                x = x0 + dx
                if 0 <= y < h and 0 <= x < w and dist[y, x] > best_d:
                    best_d, best_x = dist[y, x], x
            snapped.append(np.array([float(best_x), p[1]]))
    return snapped


def smooth(points, window=9):
    arr = np.array(points)
    if len(arr) < window:
        return arr
    k = np.ones(window) / window
    out = arr.copy()
    for axis in (0, 1):
        out[:, axis] = np.convolve(arr[:, axis], k, mode="same")
        out[: window // 2, axis] = arr[: window // 2, axis]
        out[-(window // 2):, axis] = arr[-(window // 2):, axis]
    return out


def reduce_polyline(points, step=95.0):
    out = [points[0]]
    for p in points[1:]:
        if np.linalg.norm(p - out[-1]) >= step:
            out.append(p)
    if np.linalg.norm(points[-1] - out[-1]) > 1.0:
        out.append(points[-1])
    return out


def to_design(src_w, src_h, p):
    scale = max(DESIGN_W / src_w, DESIGN_H / src_h)
    ox = (DESIGN_W - src_w * scale) / 2.0
    oy = (DESIGN_H - src_h * scale) / 2.0
    return [p[0] * scale + ox, p[1] * scale + oy]


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(OVERLAY_DIR, exist_ok=True)
    result = {}
    for ch in range(2, 7):
        img = Image.open(os.path.join(SRC_DIR, f"ch{ch}/bg/bg_ch{ch}.webp"))
        w, h = img.size
        mask = path_mask(img, ch)
        dist = ndi.distance_transform_edt(mask)
        lanes_design = []
        lanes_source = []
        for lane in COARSE[ch]["lanes"]:
            horizontal = abs(lane[-1][0] - lane[0][0]) >= abs(lane[-1][1] - lane[0][1])
            dense = densify(lane, 12.0)
            snapped = snap(dense, dist, horizontal)
            smoothed = smooth(snapped, 9)
            reduced = reduce_polyline(smoothed, 95.0)
            # exact edge endpoints
            if horizontal:
                reduced[0][0] = 0.0
                reduced[-1][0] = w - 1.0
            else:
                reduced[0][1] = 0.0
                reduced[-1][1] = h - 1.0
            lanes_source.append(reduced)
            design = [to_design(w, h, p) for p in reduced]
            if horizontal:
                design[0][0] = 0.0
                design[-1][0] = DESIGN_W
            else:
                design[0][1] = 0.0
                design[-1][1] = DESIGN_H
            lanes_design.append([[round(x, 1), round(y, 1)] for x, y in design])
        result[ch] = {"source_size": [w, h], "lanes": lanes_design, "source_lanes": [[[round(float(v), 1) for v in p] for p in lane] for lane in lanes_source]}
        print(f"ch{ch}: {len(lanes_design)} lanes, points={[len(l) for l in lanes_design]}")

        # overlay
        canvas = img.convert("RGB").copy()
        draw = ImageDraw.Draw(canvas)
        colors = [(255, 40, 40), (30, 120, 255), (30, 200, 80)]
        for idx, lane in enumerate(lanes_source):
            src = [(float(p[0]), float(p[1])) for p in lane]
            draw.line(src, fill=colors[idx % len(colors)], width=5, joint="curve")
            for p in src[::2]:
                draw.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=colors[idx % len(colors)])
        canvas.save(os.path.join(OVERLAY_DIR, f"codex_ch{ch}_overlay.png"))
    with open(os.path.join(OUT_DIR, "lanes.json"), "w") as f:
        json.dump(result, f, indent=2)


if __name__ == "__main__":
    main()
