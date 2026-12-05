# Step Checkpoint — §8 / Sprint C (`expedition-quartermaster`)

- **Agent:** `expedition-quartermaster` (`gemini-4-hydrogen-medium`)
- **Active GDD Section & Task:** GDD §6, §8, §20 — Sprint C (Multi-Mineral Economy, Data Crystals & Station Services)
- **Actions 16–20 Summary:**
  - Read `scripts/main.gd` (lines 1–220) to verify how `station`, `deposits`, `dock_screen`, and `Game` interact on dock/death and during `_process`.
  - Read `scripts/autoload/depth.gd` (lines 1–120) to confirm `Depth.set_sublevel()` and `Depth.current_tier` / `Game.build_disc()` sync order.
- **Invariants Verified:**
  - `Game.build_disc()` runs in `Game._ready()` before `Station._ready()`, so `station.gd` must initialize `visible` on `_ready()` as well as on `Game.disc_built`, and return `0.0` from `light_energy()` when hidden.
  - `main.gd` passes `Game.finish_expedition("docked" | "died")` directly to `dock_screen.open(summary)`.
- **Verification Outputs:** None run yet (ready to write code).
- **Next 5-Action Plan:**
  1. Write `scripts/economy/mineral_db.gd` (`class_name MineralDB`).
  2. Edit `scripts/autoload/game_state.gd` to add Sprint C economy, data crystals, blueprints, weapon toggle, fitting fields, and JSON telemetry.
  3. Edit `scripts/world/station.gd` to cleanly enforce `has_station` visibility & light gating across all Tiers I–V+.
  4. Run `--headless --path . --quit-after 120` smoke test.
  5. Run `--headless --path . -s tests/test_world_laws.gd` and verify all assertions pass.
