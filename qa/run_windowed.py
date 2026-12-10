"""Run the campaign playtest (or --placement) with fresh Godot user data on Windows."""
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
parser.add_argument("--placement", action="store_true", help="run the shorter headless placement checks")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
output = root / ".100x"
output.mkdir(exist_ok=True)
run = Path(tempfile.mkdtemp(prefix="placement-" if args.placement else "playtest-", dir=output))
userdata = Path(os.environ["APPDATA"]) / run.name
if userdata.exists():
    raise SystemExit(f"Test data directory already exists: {userdata}")
project = run / "project"
project.mkdir()
print(run, flush=True)
try:
    for name in (".godot", "assets", "audio", "scenes", "scripts", "qa"):
        subprocess.run(["cmd", "/c", "mklink", "/J", project / name, root / name],
                       check=True, stdout=subprocess.DEVNULL)
    config = (root / "project.godot").read_text(encoding="utf-8")
    config = config.replace("[application]", f'[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{run.name}"', 1)
    (project / "project.godot").write_text(config, encoding="utf-8")
    display = ["--headless"] if args.placement else ["--windowed", "--resolution", "1280x720"]
    scene = "placement_check" if args.placement else "visual_capture"
    command = [args.engine, "--path", project, *display, "--audio-driver", "Dummy",
               "--log-file", run / "engine.log", f"res://qa/{scene}.tscn"]
    if args.verbose:
        command.append("--verbose")
    console = run / "console.log"
    with console.open("w", encoding="utf-8") as log:
        result = subprocess.run(command, env={**os.environ, "PLAYTEST_OUTPUT": str(run)},
                                stdout=log, stderr=subprocess.STDOUT, timeout=160)
    text = console.read_text(encoding="utf-8", errors="replace")
    marker = "PLACEMENT_CHECK failures=0" if args.placement else "PLAYTEST PASS"
    if result.returncode or marker not in text.splitlines() or re.search(r"^\s*(?:SCRIPT )?ERROR:", text, re.M):
        raise SystemExit(f"Playtest failed. See {console}")
    print(marker)
finally:
    # Python 3.8+ removes Windows junctions without following them.
    shutil.rmtree(project)
    if userdata.exists():
        shutil.rmtree(userdata)
