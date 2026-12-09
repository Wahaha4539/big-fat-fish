#!/usr/bin/env bash
# Run all 48 levels for one variant dataset, 1 run each (engine is deterministic).
set -u
cd "$(dirname "$0")/.."
variant="$1"
for i in $(seq 1 48); do
  python3 -m sim.run --level "G$i" --seed 42 --runs 1 \
    --data "tuning/data_$variant" --out "tuning/out_$variant/G$i" >/dev/null 2>&1 \
    || echo "FAIL G$i variant $variant"
done
python3 - "$variant" <<'PY'
import csv, sys, glob, os
variant = sys.argv[1]
wins = 0; per_ch = {}
fails = {}
for i in range(1, 49):
    p = f"tuning/out_{variant}/G{i}/runs.csv"
    with open(p) as f:
        r = list(csv.DictReader(f))[0]
    ch = (i - 1) // 8 + 1
    if r["outcome"] == "win":
        wins += 1
        per_ch[ch] = per_ch.get(ch, 0) + 1
    else:
        fails.setdefault(ch, []).append(int(r["end_wave"]))
print(f"== {variant}: {wins}/48 ==", {f"ch{c}": per_ch.get(c, 0) for c in range(1, 7)})
for c in sorted(fails):
    print(f"  ch{c} fail waves: {fails[c]}")
PY
