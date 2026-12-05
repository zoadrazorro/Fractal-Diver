# Step Checkpoint — §8 / Sprint C (`expedition-quartermaster`)

- **Agent:** `expedition-quartermaster` (`gemini-4-hydrogen-medium`)
- **Active GDD Section & Task:** GDD §6, §8, §20 — Sprint C (Multi-Mineral Economy, Data Crystals & Station Services)
- **Actions 11–15 Summary:**
  - Read `GDD.md` §6 (Benthic Stations & Substations), §8 (Minerals, Data Crystals, Qbits, §20 scaling), and §20 (Scaling Laws).
  - Read `scripts/ui/dock_screen.gd` to confirm how `Game.finish_expedition()` summary fields (`ore_mined`, `qbits_earned`, `expedition`, `outcome`, `duration_s`, `max_dist_m`, `damage_by_source`, etc.) and `Game.qbits` / `Game.darts` / `Game.undock()` are consumed.
  - Read `scripts/world/disc_layout.gd` to confirm `has_station` and `station_pos_m` generation across Tier 1..N.
- **Invariants Verified:**
  - `dock_screen.gd` relies on `Game.qbits`, `Game.darts`, `Game.MAX_DARTS`, `Game.UPGRADES`, `Game.upgrade`, `Game.buy_upgrade`, `Game.can_afford_upgrade`, `Game.undock()`, and `summary` keys `outcome`, `expedition`, `duration_s`, `damage_by_source`, `ore_mined`, `qbits_earned`, `max_dist_m`, `locks_*`, `damage_taken`, `krill_killed`, `darts_fired`, `sonar_pings`. All must remain intact.
  - `WorldLaws.price_mult(tier)` implements `1.55^(T-1)` cleanly; `WorldLaws.tier_in_cycle(tier)` and `WorldLaws.tier_cycle(tier)` give `k` and `c`.
- **Verification Outputs:** None run yet (ready to implement).
- **Next 5-Action Plan:**
  1. Check `scripts/main.gd` (read-only) to verify station wiring and any references to `Game` / `Station`.
  2. Create `scripts/economy/mineral_db.gd` (`class_name MineralDB`).
  3. Update `scripts/autoload/game_state.gd` with Sprint C economy, crystals, blueprints, weapon toggle, fitting fields, and JSON telemetry.
  4. Verify/update `scripts/world/station.gd` for station visibility & Tier 1..5 stations.
  5. Run headless verification (`--quit-after 120` and `tests/test_world_laws.gd`) plus a quick SceneTree check of `MineralDB` and `Game` Sprint C APIs.
