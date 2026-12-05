# Step Note — Sprint A: Dive Trenches & World Portals (GDD §4.6–4.7)

- **Agent:** `abyss-architect`
- **Timestamp:** `20261204_190543`
- **GDD Section:** §4.6–4.7

## Completed Reading / Analysis
1. Reviewed `docs/M3_CONTRACTS.md` for Sprint A interfaces (`TrenchMarkers`, `Depth.next_biome()`).
2. Reviewed `scripts/autoload/depth.gd`, `scripts/world/disc_layout.gd`, `scripts/world/world_laws.gd`, `scripts/world/biome_def.gd`, `scripts/world/current_ribbons.gd`, `scripts/world/abyss_field.gd`, `scripts/autoload/palette.gd`, and `scripts/world/station.gd`.
3. Confirmed `DiscLayout` units are in **metres** (`dive_trenches`, `up_currents`, `landing_basins`, `great_trench_pos_m`), whereas world space is in **pixels** (`AbyssField.PX_PER_M = 18.0`).

## Next Actions
- Inspect `BiomeDef.for_sublevel`, `Game.layout`, and `main.gd` lighting/layer conventions.
- Implement `Depth.next_biome()` in `scripts/autoload/depth.gd`.
- Create `scripts/world/trench_markers.gd` with vector rendering, lights (`abyss_light`), `nearest_portal`, `nearest_any_trench`, and `prompt`.
- Verify headless boot (`--quit-after 120`) and `tests/test_world_laws.gd`.
