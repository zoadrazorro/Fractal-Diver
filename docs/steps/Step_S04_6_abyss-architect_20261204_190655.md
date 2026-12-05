# Step Note — Sprint A: Implemented Depth.next_biome() & TrenchMarkers (GDD §4.6–4.7)

- **Agent:** `abyss-architect`
- **Timestamp:** `20261204_190655`
- **GDD Section:** §4.6–4.7

## Implemented Changes
1. **`scripts/autoload/depth.gd`:** Added `func next_biome() -> BiomeDefScript`, returning `BiomeDefScript.for_sublevel(current_tier, current_sublevel + 1)` when deeper sublevels remain in `current_tier`, or `BiomeDefScript.for_sublevel(current_tier + 1, 0)` at the deepest sublevel, falling back to `biome` if unavailable.
2. **`scripts/world/trench_markers.gd` (NEW):** Created `TrenchMarkers` (`extends Node2D`) with `var sub: Node2D`:
   - Renders `dive_trenches` (`120 m` corridor, next sublevel biome wall bleed using `next_biome().rim` & `.reef`, inward chevrons, dark vanishing point at `tail`, amber entry beacons, `DIVE TRENCH` label).
   - Renders `has_great_trench` at the Eye `(0, 0)` (concentric descending vortex rings with next tier's biome rim glow, `GREAT TRENCH` label).
   - Renders `up_currents` (rising spiral teal/foam vents, `UP-CURRENT [E]` label).
   - Renders `landing_basins` (subtle concentric ring markers, `BASIN` label).
   - Implements `nearest_portal(world_pos)` (`65 m` Dive/Great trench mouth, `42 m` Up-current), `nearest_any_trench(world_pos)`, and `prompt(world_pos)`.

## Next Actions
- Inspect headless smoke test output and `tests/test_world_laws.gd` results.
- Run a scratch verification check in `/tmp` exercising `Depth.next_biome()` and `TrenchMarkers` API across sublevels.
