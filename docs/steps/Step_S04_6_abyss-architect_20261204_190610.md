# Step Note — Sprint A: API & World Coordinate Verification (GDD §4.6–4.7)

- **Agent:** `abyss-architect`
- **Timestamp:** `20261204_190610`
- **GDD Section:** §4.6–4.7

## Completed Analysis
1. Verified `BiomeDef.for_sublevel(tier, sublevel)` and `WorldLawsScript.sublevel_count(tier)` for `Depth.next_biome()`.
2. Checked `main.gd` prompt assembly (`prompt_label`), `station.gd`, `depth_meter.gd`, and `GDD.md` §4.6.
3. Verified `DiscLayout` coordinates are in metres (`*_m` / `mouth`, `mid`, `tail`, `up_currents[i].pos`, `landing_basins[i].pos`) while world-space queries (`sub.position`, `Game.station_pos`) are in pixels (`metres * AbyssField.PX_PER_M`).

## Next Actions
- Confirm `minimap.gd` and `deposits.gd` coordinate conventions.
- Edit `scripts/autoload/depth.gd` to add `next_biome()`.
- Create `scripts/world/trench_markers.gd`.
- Run verification checks.
