# Step Checkpoint — S04.6 (`descent-director`)

- **Agent:** `descent-director` (`gemini-4-hydrogen-medium`)
- **Active GDD section:** §4.6 (The Descent Shoot-'Em-Up)
- **Delegated task:** Sprint A — implement `scripts/descent/descent_shelves.gd` and `scripts/descent/descent_mode.gd`.

## Summary of Last 5 Actions
1. Read `GDD.md` §4.6–§4.7 (lines 214–360) covering Dive Trenches, Descent depth-fog legibility (`exp(-|z|/fog_len)`), shelves, sonar reveal, Cryptids, Landing Basins, and biome transitions.
2. Read `scripts/autoload/depth.gd`, `input_setup.gd`, and `palette.gd`.
3. Read `scripts/world/biome_def.gd`, `scripts/autoload/game_state.gd`, and `scripts/main.gd`.
4. Listed `scripts/creatures/`, `scripts/player/`, and `scripts/world/`.
5. Read `scripts/player/ascii_sub.gd`, `sonar.gd`, and `weapons.gd`.

## Invariants Verified
- `InputSetup` defines `move_left/right/up/down`, `dive` (`Q` / RT), `ascend` (`E` / LT), `sonar` (`Space` / RMB / RB), `fire` (`LMB` / RT), `aim_*`.
- `BiomeDef` defines `fog_len`, `water`, `deep_water`, `reef_shadow`, `reef`, `rim`, `highlight`, and `BiomeDef.lerp_biomes(a, b, t)`.
- `main.gd` wires `camera` as a child of `sub`.

## Next 5-Action Plan
1. Read `scripts/autoload/audio.gd`, `scripts/world/disc_layout.gd`, and `scripts/world/world_laws.gd`.
2. Check if `scripts/creatures/descent_cryptids.gd` or `tests/test_world_laws.gd` exist/how they work.
3. Implement `scripts/descent/descent_shelves.gd`.
4. Implement `scripts/descent/descent_mode.gd`.
5. Run Godot headless smoke test (`--quit-after 120`) and `tests/test_world_laws.gd` + a custom headless test for DescentMode/DescentShelves.
