# Step Checkpoint — §8 / Sprint C (`expedition-quartermaster`)

- **Agent:** `expedition-quartermaster` (`gemini-4-hydrogen-medium`)
- **Active GDD Section & Task:** GDD §6, §8, §20 — Sprint C (Multi-Mineral Economy, Data Crystals & Station Services)
- **Actions 1–5 Summary:**
  1. Read `docs/M3_CONTRACTS.md` to confirm shared interfaces for `MineralDB`, `Game`, `cargo_minerals`, `data_crystals`, `equipped_weapon`, `hull_id`, `fitted_modules`, `descent_active`, and station/trench contracts.
  2. Read `scripts/autoload/game_state.gd` to inspect existing M2 variables (`qbits`, `cargo_ore`, `darts`, `upgrade`, `stats`), `seed_key()`/`tide_key()`, `build_disc()`, `set_deposit_coves()`, `finish_expedition()`, and `user://expeditions` JSON logging.
  3. Read `scripts/world/station.gd` to inspect `disc_built` visibility logic (`has_station`), docking range/prompt (`WorldLawsScript.station_name`), and vector drawing.
  4. Read `.agents/agents/expedition-quartermaster.md` for role invariants and 5-action checkpoint protocol.
  5. Read `scripts/autoload/palette.gd` to confirm strict Palette colours (`NAVY`, `NAVY_DEEP`, `VIOLET_DEEP`, `VIOLET`, `TEAL`, `AMBER`, `FOAM`).
- **Invariants Verified:**
  - Strict Palette constants confirmed; `Game.seed_key()` / `tide_key()` [0, 10) and `user://expeditions/exp_###.json` schema located.
- **Verification Outputs:** None run yet (discovery phase).
- **Next 5-Action Plan:**
  1. Search & read relevant GDD §6, §8, §20 sections and `scripts/world/world_laws.gd` / `scripts/world/deposits.gd` / `scripts/ui/dock_screen.gd` (read-only) to ensure full compatibility.
  2. Create `scripts/economy/mineral_db.gd` (`class_name MineralDB`).
  3. Update `scripts/autoload/game_state.gd` with Sprint C economy, crystal, blueprint, weapon toggle, and telemetry fields.
  4. Verify/refine `scripts/world/station.gd` for station visibility and Tier 1..5 station names.
  5. Run Godot headless smoke test and `tests/test_world_laws.gd`.
