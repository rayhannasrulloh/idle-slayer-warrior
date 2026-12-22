#!/usr/bin/env python3
"""Run the headless balance simulator over several seeds and judge the median.

Gacha luck moves a single run a lot (an early legendary weapon can halve the
time to the next promotion), so the pacing gate uses the median of N seeds.

  python scripts/balance_check.py --godot <godot-binary> [--seeds 6] [--check]

The Ascension profile is slower to simulate, so CI splits its seeds over
several jobs and judges the merged results:

  python scripts/balance_check.py --godot <bin> --ascend 110 --days 30 \
      --first-seed 5 --seeds 4 --json-out part2.json
  python scripts/balance_check.py --merge part1.json part2.json --check

Exit code 1 with --check when a median promotion time is outside the
tolerance declared in godot/tests/balance_sim.gd, or when the hero dies too
often (survivability gate). Runs are deterministic per seed, so a failure is
caused by a code or data change, not by chance; if an unrelated change trips
the gate, confirm with more seeds (--seeds 32) before retuning.
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT_DIR = os.path.join(ROOT, "godot")
MAX_DEATH_SHARE = 0.5
MAX_FARM_DEATHS_PER_HOUR = 3.0


def run_seed(godot: str, seed: int, days: int, ascend: int) -> dict:
    cmd = [godot, "--headless", "--path", GODOT_DIR, "-s", "res://tests/balance_sim.gd",
           "--", f"--seed={seed}", f"--days={days}"]
    if ascend > 0:
        cmd += [f"--ascend={ascend}", "--stop-at-mythril"]
    out = subprocess.run(cmd, capture_output=True, text=True, timeout=2400)
    for line in out.stdout.splitlines():
        if line.startswith("BALANCE_JSON "):
            return json.loads(line[len("BALANCE_JSON "):])
    sys.stderr.write(out.stdout[-3000:] + out.stderr[-3000:])
    raise RuntimeError(f"seed {seed}: simulator printed no BALANCE_JSON line")


def fmt(hours):
    if hours is None:
        return "-"
    if hours < 1:
        return f"{hours * 60:.0f}m"
    if hours < 48:
        return f"{hours:.1f}h"
    return f"{hours / 24:.1f}d"


def ascension_gate(runs: list, tol: float) -> bool:
    """First Ascension time and the share of the first run needed to regain it."""
    targets = runs[0].get("ascension_targets") or {}
    if not targets:
        return True
    inf = float("inf")
    first, regain = [], []
    for r in runs:
        log = r["ascensions"]
        first.append(log[0]["cal"] / 3600 if log else inf)
        regain.append(log[0]["regain_cal"] / log[0]["cal"] if log and "regain_cal" in log[0] else inf)
    ok = True
    for name, vals, target, show in (
        ("first Ascension", first, float(targets["first_hours"]), fmt),
        ("regain / first run", regain, float(targets["regain_ratio"]), lambda v: f"{v:.2f}"),
    ):
        med = statistics.median(vals)
        good = target * (1 - tol) <= med <= target * (1 + tol)
        ok &= good
        text = "NOT REACHED" if med == inf else f"median {show(med)}"
        print(f"{name}: target {show(target)}, {text} -> {'OK' if good else 'FAIL'}")
    counts = statistics.median(len(r["ascensions"]) for r in runs)
    print(f"Ascensions per run (median): {counts:.0f}")
    return ok


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--seeds", type=int, default=6)
    ap.add_argument("--first-seed", type=int, default=1)
    ap.add_argument("--days", type=int, default=35)
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--ascend", type=int, default=0, help="first Ascension stage; 0 = the profile without Ascension")
    ap.add_argument("--json-out", help="write the raw runs here and skip the verdict")
    ap.add_argument("--merge", nargs="+", help="judge runs saved with --json-out instead of simulating")
    args = ap.parse_args()

    if args.merge:
        runs = []
        for path in args.merge:
            with open(path, encoding="utf-8") as fh:
                runs += json.load(fh)
    else:
        seeds = list(range(args.first_seed, args.first_seed + args.seeds))
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            runs = list(pool.map(lambda s: run_seed(args.godot, s, args.days, args.ascend), seeds))
    if args.json_out:
        with open(args.json_out, "w", encoding="utf-8") as fh:
            json.dump(runs, fh)
        print(f"wrote {len(runs)} runs to {args.json_out}")
        return 0

    targets = runs[0]["targets"]
    tol = float(runs[0]["tolerance"])
    print(f"Balance sim: {len(runs)} seeds, {runs[0]['days']} days, "
          f"max stage median {statistics.median(r['max_stage'] for r in runs):.0f}, "
          f"cpu/run max {max(r['cpu_sec'] for r in runs):.0f}s")
    print(f"{'promotion':<9} | {'target':>6} | {'median':>6} | {'min':>6} | {'max':>6} | verdict (median within +/-{tol:.0%})")
    ok = True
    for t in targets:
        rank = str(t["rank"])
        vals = [r["promo_hours"].get(rank) for r in runs]
        reached = sorted(v for v in vals if v is not None)
        # Unreached runs count as infinitely slow for the median.
        ordered = reached + [float("inf")] * (len(vals) - len(reached))
        med = statistics.median(ordered)
        target = float(t["hours"])
        if med == float("inf"):
            verdict, good = "NOT REACHED", False
        else:
            ratio = med / target
            good = (1 - tol) <= ratio <= (1 + tol)
            verdict = ("OK" if good else ("TOO FAST" if ratio < 1 else "TOO SLOW")) + f" (x{ratio:.2f})"
        ok &= good
        print(f"{t['name']:<9} | {fmt(target):>6} | {fmt(None if med == float('inf') else med):>6} | "
              f"{fmt(reached[0] if reached else None):>6} | {fmt(reached[-1] if len(reached) == len(vals) else None):>6} | {verdict}")
    ok &= ascension_gate(runs, tol)
    print("PACING:", "PASS" if ok else "FAIL")

    # Survivability: walls should come from damage (boss timer), not from a
    # hero who can no longer survive (v0.2 died in 100% of lost fights at ~60).
    death_share = statistics.median(r["survival"]["death_share"] for r in runs)
    farm_deaths = statistics.median(r["survival"]["farm_deaths_per_hour"] for r in runs)
    surv_ok = death_share <= MAX_DEATH_SHARE and farm_deaths <= MAX_FARM_DEATHS_PER_HOUR
    print(f"survivability: lost boss fights ending in death {death_share:.0%} (max {MAX_DEATH_SHARE:.0%}), "
          f"farming deaths {farm_deaths:.2f}/h (max {MAX_FARM_DEATHS_PER_HOUR}) -> {'PASS' if surv_ok else 'FAIL'}")
    ok &= surv_ok
    return 1 if (args.check and not ok) else 0


if __name__ == "__main__":
    sys.exit(main())
