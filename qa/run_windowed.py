"""Run a Godot playtest with fresh user data on Windows."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("engine", nargs="?", default=os.environ.get("GODOT", "godot"))
parser.add_argument("--verbose", action="store_true", help="include engine shutdown and driver diagnostics")
modes = parser.add_mutually_exclusive_group()
for option, help_text in [
    ("placement", "run the shorter headless placement checks"),
    ("full-level", "play level one through victory and enter level two"),
    ("defeat", "lose level one and restart it"),
    ("pot", "check rice depletion and linked cookers across all six chapters"),
    ("combo", "run the windowed tower combination test"),
]:
    modes.add_argument(f"--{option}", dest="mode", action="store_const", const=option, help=help_text)
parser.set_defaults(mode="playtest")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
output = root / ".100x"
output.mkdir(exist_ok=True)
run = Path(tempfile.mkdtemp(prefix=f"{args.mode}-", dir=output))
userdata = Path(os.environ["APPDATA"]) / run.name
if userdata.exists():
    raise SystemExit(f"Test data directory already exists: {userdata}")
project = run / "project"
project.mkdir()
print(run, flush=True)
try:
    for name in (".godot", "assets", "audio", "scenes", "scripts", "qa", "tools"):
        subprocess.run(["cmd", "/c", "mklink", "/J", project / name, root / name],
                       check=True, stdout=subprocess.DEVNULL)
    config = (root / "project.godot").read_text(encoding="utf-8")
    config = config.replace("[application]", f'[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{run.name}"', 1)
    (project / "project.godot").write_text(config, encoding="utf-8")
    display = ["--headless"] if args.mode == "placement" else ["--windowed", "--resolution", "1280x720"]
    scene, marker = {
        "placement": ("placement_check", "PLACEMENT_CHECK failures=0"),
        "playtest": ("visual_capture", "PLAYTEST PASS"),
        "full-level": ("full_match", "FULL MATCH PASS victory"),
        "defeat": ("full_match", "FULL MATCH PASS defeat"),
        "pot": ("pot_check", "POT_RESULT=PASS"),
        "combo": ("combo_fx", "COMBO PASS"),
    }[args.mode]
    command = [args.engine, "--path", project, *display, "--audio-driver", "Dummy",
               "--log-file", run / "engine.log", f"res://{'tools' if args.mode == 'pot' else 'qa'}/{scene}.tscn"]
    if scene == "full_match":
        command.extend(["--fixed-fps", "60"])
    if args.verbose:
        command.append("--verbose")
    console = run / "console.log"
    with console.open("w", encoding="utf-8") as log:
        result = subprocess.run(command, env={**os.environ, "PLAYTEST_OUTPUT": str(run), "PLAYTEST_MODE": args.mode},
                                stdout=log, stderr=subprocess.STDOUT, timeout=320 if scene == "full_match" else 160)
    text = console.read_text(encoding="utf-8", errors="replace")
    if result.returncode or marker not in text.splitlines() or re.search(r"^\s*(?:SCRIPT )?ERROR:", text, re.M):
        raise SystemExit(f"Playtest failed. See {console}")
    print(marker)
finally:
    # Python 3.8+ removes Windows junctions without following them.
    shutil.rmtree(project)
    if userdata.exists():
        shutil.rmtree(userdata)
