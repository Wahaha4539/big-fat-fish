#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
optimize_textures.py
《大肥鱼守饭锅》贴图体积优化：只缩小、或无损重压缩；路径与文件名保持不变。

规则
  sprites/enemies/**.png                    高度上限 192px（宽等比）
  sprites/jobs/**.png, sprites/towers/**.png,
  sprites/mascot_chibi.png                  高度上限 256px（宽等比）
  menu_keyart.png, game_bg.png,
  mascot_avatar.png                         不缩放，只做无损 PNG 重压缩

用法
  python optimize_textures.py                    # 处理 <脚本目录>/assets/art
  python optimize_textures.py --dry-run          # 只打印计划，不写任何文件
  python optimize_textures.py --root some/dir    # 相对路径以脚本所在目录为基准

说明
  * 同一目录下的动画帧共用一个缩放系数（按该目录最高帧计算），保持帧间相对大小。
  * 幂等：清单文件记录原始尺寸/处理后尺寸/字节数/修改时间，重复运行不会二次有损处理。
  * 无损重压缩会回读逐像素校验，且只在体积变小时替换。
  * 不触碰任何 .import 文件。
  * 需要 Pillow（建议 9.1+；RGBA 缩放时 Pillow 内部按预乘 alpha 处理，避免黑边）。
"""

from __future__ import annotations

import argparse
import json
import os
import struct
import sys
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

try:
    import PIL
    from PIL import Image, PngImagePlugin
except ImportError:
    sys.stderr.write("缺少 Pillow，请先执行：pip install Pillow\n")
    sys.exit(2)

try:
    LANCZOS = Image.Resampling.LANCZOS
except AttributeError:  # Pillow < 9.1
    LANCZOS = Image.LANCZOS

SCRIPT_DIR = Path(__file__).resolve().parent
TMP_SUFFIX = ".opt_tmp"
MANIFEST_VERSION = 1
MANIFEST_SAVE_EVERY = 200
PROGRESS_EVERY = 100

CATEGORY_ORDER = ["enemies", "jobs", "towers", "fullscreen"]
CATEGORY_LABELS = {
    "enemies": "敌人帧",
    "jobs": "塔职业帧",
    "towers": "塔静态图+吉祥物",
    "fullscreen": "全屏图",
}
# dir：同目录帧共用缩放系数（动画帧）；file：每张单独计算
GROUP_MODE = {"enemies": "dir", "jobs": "dir", "towers": "file", "fullscreen": "file"}
FULLSCREEN_FILES = {"menu_keyart.png", "game_bg.png", "mascot_avatar.png"}
ALPHA_MODES = {"RGBA", "LA", "PA", "RGBa", "La"}


class SkipFile(Exception):
    """可预期的跳过（例如 APNG 多帧动图），记为警告而不是失败。"""


class Context:
    def __init__(self, root: Path, manifest_path: Path, dry_run: bool) -> None:
        self.root = root
        self.manifest_path = manifest_path
        self.dry_run = dry_run
        self.manifest: Dict[str, dict] = {}
        self.failures: List[Tuple[str, str]] = []
        self.warnings: List[Tuple[str, str]] = []
        self.done = 0
        self.total = 0
        self.since_save = 0
        self.stats: Dict[str, Dict[str, int]] = {
            k: {
                "files": 0, "before": 0, "after": 0,
                "resized": 0, "recompressed": 0, "unchanged": 0,
                "skipped": 0, "warned": 0, "failed": 0,
            }
            for k in CATEGORY_ORDER
        }


# --------------------------------------------------------------------------- #
# 路径 / 分类 / 扫描
# --------------------------------------------------------------------------- #

def resolve_path(value: str) -> Path:
    p = Path(value).expanduser()
    if not p.is_absolute():
        p = SCRIPT_DIR / p
    return p.resolve()


def classify(rel: str) -> Optional[str]:
    low = rel.lower()
    if low.startswith("sprites/enemies/"):
        return "enemies"
    if low.startswith("sprites/jobs/"):
        return "jobs"
    if low.startswith("sprites/towers/") or low == "sprites/mascot_chibi.png":
        return "towers"
    if low in FULLSCREEN_FILES:
        return "fullscreen"
    return None


def scan(root: Path):
    by_cat: Dict[str, List[Path]] = {k: [] for k in CATEGORY_ORDER}
    uncategorized: List[Path] = []
    stale_tmp: List[Path] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if not d.startswith("."))
        for name in sorted(filenames):
            p = Path(dirpath) / name
            if name.startswith(".") and name.endswith(TMP_SUFFIX):
                stale_tmp.append(p)
                continue
            if name.startswith("."):
                continue
            if p.suffix.lower() != ".png":
                continue
            rel = p.relative_to(root).as_posix()
            cat = classify(rel)
            if cat is None:
                uncategorized.append(p)
            else:
                by_cat[cat].append(p)
    return by_cat, uncategorized, stale_tmp


# --------------------------------------------------------------------------- #
# 清单（幂等依据）
# --------------------------------------------------------------------------- #

def load_manifest(path: Path) -> Dict[str, dict]:
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if data.get("version") == MANIFEST_VERSION and isinstance(data.get("files"), dict):
            return data["files"]
        print(f"[警告] 清单版本不匹配，忽略：{path}")
    except Exception as exc:  # noqa: BLE001
        print(f"[警告] 清单读取失败，忽略：{path}（{exc}）")
    return {}


def save_manifest(ctx: Context) -> None:
    if ctx.dry_run:
        return
    payload = {
        "version": MANIFEST_VERSION,
        "root": str(ctx.root),
        "updated": time.strftime("%Y-%m-%d %H:%M:%S"),
        "files": ctx.manifest,
    }
    tmp = ctx.manifest_path.with_name(ctx.manifest_path.name + TMP_SUFFIX)
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=1, sort_keys=True), encoding="utf-8")
    os.replace(tmp, ctx.manifest_path)
    ctx.since_save = 0


def resolve_orig(entry: Optional[dict], cur: Tuple[int, int]) -> Tuple[int, int]:
    """若清单记录的处理后尺寸与当前一致，则返回记录的原始尺寸，否则视当前为原图。"""
    if entry and (entry.get("w"), entry.get("h")) == cur and entry.get("orig_w") and entry.get("orig_h"):
        return int(entry["orig_w"]), int(entry["orig_h"])
    return cur


# --------------------------------------------------------------------------- #
# PNG 读写
# --------------------------------------------------------------------------- #

def check_still(im: Image.Image) -> None:
    if getattr(im, "is_animated", False) and getattr(im, "n_frames", 1) > 1:
        raise SkipFile("APNG 多帧动图，跳过（缩放会丢帧）")


def read_size(path: Path) -> Tuple[int, int]:
    with Image.open(path) as im:
        check_still(im)
        return int(im.size[0]), int(im.size[1])


def build_save_params(info: dict, keep_transparency: bool) -> dict:
    params: dict = {"format": "PNG", "optimize": True}
    icc = info.get("icc_profile")
    if icc:
        params["icc_profile"] = icc
    if keep_transparency and "transparency" in info:
        params["transparency"] = info["transparency"]

    # 保留色彩解释相关块（像素不变，避免个别解码器按 gAMA 做伽马校正时颜色偏移）
    pnginfo = PngImagePlugin.PngInfo()
    has_chunk = False
    gamma = info.get("gamma")
    if gamma:
        try:
            pnginfo.add(b"gAMA", struct.pack(">I", int(round(float(gamma) * 100000))))
            has_chunk = True
        except (TypeError, ValueError, struct.error):
            pass
    if "srgb" in info and not icc:
        try:
            pnginfo.add(b"sRGB", bytes([int(info["srgb"]) & 0xFF]))
            has_chunk = True
        except (TypeError, ValueError):
            pass
    if has_chunk:
        params["pnginfo"] = pnginfo
    return params


def tmp_path_for(dest: Path) -> Path:
    return dest.with_name("." + dest.name + TMP_SUFFIX)


def write_tmp(img: Image.Image, dest: Path, params: dict) -> Path:
    tmp = tmp_path_for(dest)
    try:
        img.save(tmp, **params)
    except Exception:
        if tmp.exists():
            tmp.unlink()
        raise
    return tmp


def to_working_mode(im: Image.Image) -> Image.Image:
    has_alpha = im.mode in ALPHA_MODES or "transparency" in im.info
    if has_alpha:
        return im if im.mode == "RGBA" else im.convert("RGBA")
    if im.mode in ("RGB", "L"):
        return im
    return im.convert("RGBA")


def pixels_equal(a: Image.Image, b: Image.Image) -> bool:
    if a.size != b.size or a.mode != b.mode:
        return False
    if a.mode == "P":
        return a.convert("RGBA").tobytes() == b.convert("RGBA").tobytes()
    return a.tobytes() == b.tobytes()


def do_resize(path: Path, target: Tuple[int, int]) -> None:
    with Image.open(path) as im:
        check_still(im)
        im.load()
        info = dict(im.info)
        src = to_working_mode(im)
        out = src.resize(target, LANCZOS)  # Pillow 对 RGBA/LA 内部用预乘 alpha 重采样
    if out.mode == "RGBA":
        out.info.pop("transparency", None)
    params = build_save_params(info, keep_transparency=(out.mode != "RGBA"))
    tmp = write_tmp(out, path, params)
    try:
        os.replace(tmp, path)
    except Exception:
        if tmp.exists():
            tmp.unlink()
        raise


def do_lossless(path: Path) -> bool:
    """无损重压缩。返回 True 表示已替换（更小且像素一致）。"""
    before = path.stat().st_size
    ok = False
    with Image.open(path) as im:
        check_still(im)
        im.load()
        params = build_save_params(dict(im.info), keep_transparency=True)
        tmp = write_tmp(im, path, params)
        try:
            if tmp.stat().st_size >= before:
                tmp.unlink()
                return False
            with Image.open(tmp) as again:
                again.load()
                ok = pixels_equal(im, again)
        except Exception:
            if tmp.exists():
                tmp.unlink()
            raise
    if not ok:
        tmp.unlink()
        raise RuntimeError("无损校验失败：重压缩后像素不一致，已保留原文件")
    try:
        os.replace(tmp, path)
    except Exception:
        if tmp.exists():
            tmp.unlink()
        raise
    return True


# --------------------------------------------------------------------------- #
# 单文件处理
# --------------------------------------------------------------------------- #

def compute_target(orig: Tuple[int, int], factor: float, cap: int) -> Tuple[int, int]:
    ow, oh = orig
    if factor >= 1.0:
        return orig
    tw = max(1, int(round(ow * factor)))
    th = max(1, min(cap, int(round(oh * factor))))
    return tw, th


def handle_file(ctx: Context, cat: str, path: Path, cur: Tuple[int, int],
                orig: Tuple[int, int], target: Tuple[int, int]) -> int:
    """返回处理后的文件字节数。"""
    rel = path.relative_to(ctx.root).as_posix()
    st = path.stat()
    before = st.st_size
    cw, ch = cur
    tw, th = min(target[0], cw), min(target[1], ch)  # 绝不放大
    need_resize = th < ch
    entry = ctx.manifest.get(rel)
    stats = ctx.stats[cat]

    already_done = (
        not need_resize
        and entry is not None
        and entry.get("bytes") == before
        and entry.get("mtime_ns") == st.st_mtime_ns
        and (entry.get("w"), entry.get("h")) == cur
    )
    if already_done:
        stats["skipped"] += 1
        return before

    if ctx.dry_run:
        if need_resize:
            print(f"  [计划缩放] {rel}: {cw}x{ch} -> {tw}x{th}")
            stats["resized"] += 1
        else:
            stats["recompressed"] += 1
        return before

    if need_resize:
        do_resize(path, (tw, th))
        new_size = (tw, th)
        stats["resized"] += 1
    else:
        replaced = do_lossless(path)
        new_size = cur
        stats["recompressed" if replaced else "unchanged"] += 1

    st2 = path.stat()
    ctx.manifest[rel] = {
        "orig_w": orig[0], "orig_h": orig[1],
        "w": new_size[0], "h": new_size[1],
        "bytes": st2.st_size, "mtime_ns": st2.st_mtime_ns,
    }
    ctx.since_save += 1
    if ctx.since_save >= MANIFEST_SAVE_EVERY:
        save_manifest(ctx)
    return st2.st_size


def safe_handle(ctx: Context, cat: str, path: Path, before: int,
                cur: Tuple[int, int], orig: Tuple[int, int], target: Tuple[int, int]) -> None:
    rel = path.relative_to(ctx.root).as_posix()
    stats = ctx.stats[cat]
    try:
        after = handle_file(ctx, cat, path, cur, orig, target)
    except SkipFile as exc:
        ctx.warnings.append((rel, str(exc)))
        stats["warned"] += 1
        after = before
    except Exception as exc:  # noqa: BLE001
        ctx.failures.append((rel, f"{type(exc).__name__}: {exc}"))
        stats["failed"] += 1
        print(f"  [失败] {rel}: {type(exc).__name__}: {exc}")
        after = path.stat().st_size if path.exists() else before
    stats["after"] += after
    tick(ctx)


def tick(ctx: Context) -> None:
    ctx.done += 1
    if ctx.done % PROGRESS_EVERY == 0 or ctx.done == ctx.total:
        print(f"  进度 {ctx.done}/{ctx.total}", flush=True)


# --------------------------------------------------------------------------- #
# 分类处理
# --------------------------------------------------------------------------- #

def process_category(ctx: Context, cat: str, files: List[Path], cap: Optional[int]) -> None:
    stats = ctx.stats[cat]
    print(f"\n== {CATEGORY_LABELS[cat]}（{len(files)} 张，"
          f"{'无损重压缩' if cap is None else f'高度上限 {cap}px'}）==", flush=True)

    items = []  # (path, before, cur, orig)
    for path in files:
        before = path.stat().st_size
        stats["files"] += 1
        stats["before"] += before
        rel = path.relative_to(ctx.root).as_posix()
        try:
            cur = read_size(path)
        except SkipFile as exc:
            ctx.warnings.append((rel, str(exc)))
            stats["warned"] += 1
            stats["after"] += before
            tick(ctx)
            continue
        except Exception as exc:  # noqa: BLE001
            ctx.failures.append((rel, f"读取失败 {type(exc).__name__}: {exc}"))
            stats["failed"] += 1
            stats["after"] += before
            print(f"  [失败] {rel}: 读取失败 {type(exc).__name__}: {exc}")
            tick(ctx)
            continue
        orig = resolve_orig(ctx.manifest.get(rel), cur)
        items.append((path, before, cur, orig))

    if cap is None:
        for path, before, cur, orig in items:
            safe_handle(ctx, cat, path, before, cur, cur, cur)
        return

    groups: Dict[str, list] = {}
    for item in items:
        key = str(item[0].parent) if GROUP_MODE[cat] == "dir" else str(item[0])
        groups.setdefault(key, []).append(item)

    for key in sorted(groups):
        group = groups[key]
        max_oh = max(it[3][1] for it in group)
        factor = min(1.0, cap / float(max_oh)) if max_oh > 0 else 1.0
        for path, before, cur, orig in group:
            target = compute_target(orig, factor, cap)
            safe_handle(ctx, cat, path, before, cur, orig, target)


# --------------------------------------------------------------------------- #
# 报告
# --------------------------------------------------------------------------- #

def human(n: int) -> str:
    return f"{n / 1024 / 1024:,.2f} MB"


def ratio_text(before: int, after: int) -> str:
    if before <= 0:
        return "—"
    pct = after * 100.0 / before
    if after <= 0:
        return f"{pct:.1f}%"
    return f"{pct:.1f}%（{before / after:.2f}:1）"


def print_report(ctx: Context, uncategorized: List[Path], elapsed: float) -> None:
    title = "预演结果（未写入任何文件）" if ctx.dry_run else "处理结果"
    print("\n" + "=" * 72)
    print(title)
    print("=" * 72)
    total_files = total_before = total_after = 0
    for cat in CATEGORY_ORDER:
        s = ctx.stats[cat]
        total_files += s["files"]
        total_before += s["before"]
        total_after += s["after"]
        print(f"{CATEGORY_LABELS[cat]}")
        print(f"  文件数 {s['files']:>5}   处理前 {human(s['before']):>14}   "
              f"处理后 {human(s['after']):>14}   体积比 {ratio_text(s['before'], s['after'])}")
        if ctx.dry_run:
            print(f"  计划缩放 {s['resized']}，待无损检查 {s['recompressed']}，"
                  f"已处理跳过 {s['skipped']}，警告 {s['warned']}，失败 {s['failed']}")
        else:
            print(f"  已缩放 {s['resized']}，无损重压缩 {s['recompressed']}，无收益保持原样 {s['unchanged']}，"
                  f"已处理跳过 {s['skipped']}，警告 {s['warned']}，失败 {s['failed']}")
    print("-" * 72)
    print(f"总计  文件数 {total_files}   处理前 {human(total_before)}   处理后 {human(total_after)}")
    print(f"      压缩比 {ratio_text(total_before, total_after)}，"
          f"节省 {human(max(0, total_before - total_after))}，耗时 {elapsed:.1f}s")
    if ctx.dry_run:
        print("      （预演模式下“处理后”等于处理前，仅供核对文件分类与缩放计划）")

    if uncategorized:
        print(f"\n未归类的 PNG（未处理）{len(uncategorized)} 张：")
        for p in uncategorized[:20]:
            print(f"  - {p.relative_to(ctx.root).as_posix()}")
        if len(uncategorized) > 20:
            print(f"  ……另有 {len(uncategorized) - 20} 张")

    if ctx.warnings:
        print(f"\n警告（已跳过）{len(ctx.warnings)} 个：")
        for rel, msg in ctx.warnings:
            print(f"  - {rel}: {msg}")

    if ctx.failures:
        print(f"\n失败 {len(ctx.failures)} 个（原文件均未被修改）：")
        for rel, msg in ctx.failures:
            print(f"  - {rel}: {msg}")
    else:
        print("\n失败 0 个。")


# --------------------------------------------------------------------------- #
# 入口
# --------------------------------------------------------------------------- #

def parse_args(argv: Optional[List[str]]) -> argparse.Namespace:
    ap = argparse.ArgumentParser(description="《大肥鱼守饭锅》贴图体积优化（只缩小 / 无损重压缩）")
    ap.add_argument("--root", default="assets/art",
                    help="素材根目录，相对路径以脚本所在目录为基准（默认 assets/art）")
    ap.add_argument("--manifest", default=".texture_opt_manifest.json",
                    help="幂等清单文件，相对路径以脚本所在目录为基准")
    ap.add_argument("--enemy-cap", type=int, default=192, help="敌人帧高度上限（默认 192）")
    ap.add_argument("--sprite-cap", type=int, default=256,
                    help="职业帧/塔静态图/吉祥物高度上限（默认 256）")
    ap.add_argument("--dry-run", action="store_true", help="只打印计划，不写任何文件")
    return ap.parse_args(argv)


def main(argv: Optional[List[str]] = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        except Exception:  # noqa: BLE001
            pass

    args = parse_args(argv)
    if args.enemy_cap < 1 or args.sprite_cap < 1:
        print("上限必须为正整数", file=sys.stderr)
        return 2

    root = resolve_path(args.root)
    if not root.is_dir():
        print(f"素材目录不存在：{root}", file=sys.stderr)
        return 2

    try:
        major = int(str(PIL.__version__).split(".")[0])
        if major < 8:
            print(f"[警告] Pillow {PIL.__version__} 版本较旧，建议升级到 9.1+")
    except ValueError:
        pass

    ctx = Context(root, resolve_path(args.manifest), args.dry_run)
    ctx.manifest = load_manifest(ctx.manifest_path)

    print(f"素材目录：{root}")
    print(f"清单文件：{ctx.manifest_path}")
    print(f"模式：{'预演（不写文件）' if ctx.dry_run else '正式处理'}")

    by_cat, uncategorized, stale_tmp = scan(root)
    if stale_tmp:
        if ctx.dry_run:
            print(f"发现 {len(stale_tmp)} 个上次中断遗留的临时文件（预演模式不删除）")
        else:
            for p in stale_tmp:
                try:
                    p.unlink()
                except OSError as exc:
                    print(f"[警告] 无法删除临时文件 {p}: {exc}")
            print(f"已清理 {len(stale_tmp)} 个上次中断遗留的临时文件")

    caps: Dict[str, Optional[int]] = {
        "enemies": args.enemy_cap,
        "jobs": args.sprite_cap,
        "towers": args.sprite_cap,
        "fullscreen": None,
    }
    ctx.total = sum(len(by_cat[c]) for c in CATEGORY_ORDER)

    start = time.time()
    try:
        for cat in CATEGORY_ORDER:
            process_category(ctx, cat, by_cat[cat], caps[cat])
    except KeyboardInterrupt:
        print("\n[中断] 用户取消，已完成的文件保持处理后状态，可直接重新运行续做。")
        save_manifest(ctx)
        print_report(ctx, uncategorized, time.time() - start)
        return 130
    finally:
        save_manifest(ctx)

    print_report(ctx, uncategorized, time.time() - start)
    return 1 if ctx.failures else 0


if __name__ == "__main__":
    sys.exit(main())
