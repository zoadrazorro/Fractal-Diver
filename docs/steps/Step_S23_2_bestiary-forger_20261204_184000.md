# Step_S23_2 — Bestiary Forger: Koch Krill Threat & Noise Escalation

- **Agent:** `bestiary-forger` (coordinated via orchestrator)
- **Timestamp:** `2026-12-04 18:40:00`
- **GDD Scope:** §23.2 M2 Playtest Gate (Krill Noise Pressure & Cargo Return Tension)

## Actions 1–5 Summary
1. Audited `scripts/creatures/krill_swarm.gd`, `scripts/player/ascii_sub.gd`, and `scripts/autoload/game_state.gd` against M2 shield/armor survivability (`150` shield, `14/s` regen, `200` armor).
2. Tuned Koch Krill combat stats in `scripts/creatures/krill_swarm.gd`: `HP = 8.0`, `SPEED = 315.0`, `BITE = 7.0`, `BITE_CD = 0.85`.
3. Escalated Phase-Lock noise spawns: `LOCK_GRACE_S = 1.0`, `LOCK_SPAWN_EVERY = 1.25` (spawning `2` krill, escalating to `3` after `4.0 s` continuous drilling).
4. Added cargo-return ambient pressure (`CARGO_AMBIENT_EVERY = 9.0`, `CARGO_AMBIENT_CAP = 8` when `Game.cargo_ore >= 20`).
5. Added `0.14 s` bite windup lunge and `Palette.AMBER` aggro/telegraph cross without altering creature scale.
