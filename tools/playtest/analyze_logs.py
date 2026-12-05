#!/usr/bin/env python3
"""M2 gate log table (GDD §23.2). Reads expedition logs and a tide_probe JSON.

    python3 tools/playtest/analyze_logs.py tides.json [expeditions_dir]

expeditions_dir defaults to Godot's user:// for this project on Linux.
Per run: Tide, duration, sonar pings, locks (attempted/completed/timed out/
abandoned), ore, Qbits banked, damage, krill killed, furthest distance, closest
approach to a landmark (recognition without sonar), and Tide veins visited.
The tide JSON must come from the same code the logs were played on.
"""
import glob, json, math, os, sys

tides = json.load(open(sys.argv[1]))
logdir = sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser(
    "~/.local/share/godot/app_userdata/Fractal Diver/expeditions")
print("exp tide dur_s sonar  locks a/c/t/ab  ore wallet   dmg krill max_m  landmark_m  veins upgrade")
for f in sorted(glob.glob(os.path.join(logdir, "exp_*.json"))):
    e = json.load(open(f))
    deps = tides["tides"][min(int(e["tide"]), len(tides["tides"]) - 1)]["deposits"]
    path = e.get("path_m") or []
    def closest(d):
        return min((math.hypot(p[0] - d["x"], p[1] - d["y"]) for p in path), default=float("inf"))
    lm = min((closest(d) for d in deps if d["landmark"]), default=float("inf"))
    veins = sum(1 for d in deps if not d["landmark"] and closest(d) < 20)
    print(f"{e['expedition']:>3} {e['tide']:>4} {e['duration_s']:5.0f} {int(e['sonar_pings']):>5}"
          f"  {int(e['locks_attempted'])}/{int(e['locks_completed'])}/{int(e['locks_timed_out'])}/{int(e['locks_abandoned'])}"
          f"       {e['ore_mined']:>4} {e['wallet_banked']:>6} {e['damage_taken']:5.0f} {int(e['krill_killed']):>5}"
          f" {e['max_dist_m']:5.0f} {lm:10.0f} {veins:>6}  {e.get('upgrade') or '-'}")
