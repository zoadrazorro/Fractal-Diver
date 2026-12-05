# Step Checkpoint — S04.6 (`descent-director`)

- **Agent:** `descent-director` (`gemini-4-hydrogen-medium`)
- **Active GDD section:** §4.6 (The Descent Shoot-'Em-Up)
- **Delegated task:** Sprint A — implement `scripts/descent/descent_shelves.gd` and `scripts/descent/descent_mode.gd` per `docs/M3_CONTRACTS.md` and GDD §4.6 (without editing `scripts/main.gd`).

## Summary of Last 5 Actions
1. Read `docs/M3_CONTRACTS.md` to confirm file ownership and exact signal/method/property contracts for `DescentMode`, `DescentCryptids`, `Depth`, `Game`, and `Audio`.
2. Read `.agents/agents/descent-director.md` to verify role constraints, depth-fog legibility law, and checkpoint protocol.
3. Ran `rg` check (not installed) on `GDD.md`.
4. Listed `scripts/`, `scripts/autoload/`, and `docs/steps/` to inspect existing project layout.
5. Located §4.6 in `GDD.md` at lines 214–360+ using `grep -n`.

## Invariants Verified
- `scripts/descent/` does not exist yet; will create `descent_shelves.gd` and `descent_mode.gd` only.
- `scripts/main.gd` left untouched per Wave 1 Sprint A instructions.

## Next 5-Action Plan
1. Read `GDD.md` §4.6 (lines 214–360) for exact Descent gameplay, legibility rule, shelves, sonar reveal, plunge/brake, and Landing Basin specs.
2. Read `scripts/autoload/depth.gd`, `scripts/autoload/game_state.gd`, `scripts/autoload/input_setup.gd`, `scripts/autoload/palette.gd`, and `scripts/data/biomes.gd` (or `biomes` data) to match existing types, signals, and inputs.
3. Read `scripts/player/ascii_sub.gd` (relevant sections) and `scripts/main.gd` (relevant sections) to understand how sub position, damage, aiming/firing, sonar, and camera work in world/local space.
4. Design `descent_shelves.gd` and `descent_mode.gd` cleanly.
5. Write `descent_shelves.gd` and `descent_mode.gd`.
