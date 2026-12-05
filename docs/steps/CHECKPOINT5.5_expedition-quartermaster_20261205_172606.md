# CHECKPOINT 5.5 — Expedition Quartermaster (M4 Artifact Keys, Run Modifiers, Substation Services, Restore Beacons & Persistence)

**Date**: 2026-12-05 17:26:06  
**GDD Authority**: §5, §6.2, §7.2, §7.4  

## Implemented Changes

1. **Created `scripts/world/artifact_system.gd`** (`class_name ArtifactSystem extends RefCounted`):
   - Preserved `FRACTAL_FAMILIES`, `FORMATIONS`, `TOPOLOGIES` (`torus`, `klein_bottle`, `mobius`, `sphere`), `SUBSTATION_SERVICES` (all 9 §6.2 services), and all 16 `RUN_MODIFIERS` from GDD §5.5 (`voidic_tide`, `strange_attractor`, `bioluminescent_bloom`, `lightless`, `prime_vein`, `brittle_lattice`, `golden_ratio`, `recursive_echo`, `overpressure`, `entropic_drift`, `siren_song`, `kelp_labyrinth`, `mindvirus_bloom`, `silent_running`, `temporal_fray`, `voidic_storm`).
   - Added `roll_artifact(tier, elite, seed_val, forced_rarity)` mapping tiers 1..5 to `common`/`uncommon`/`rare`/`epic`/`legendary` (or `elite` re-diveable), `strata_count = 3 + clampi(tier, 1, 5)`, `run_depth_m` `[1000, 1800, 3000, 4500, 7000]`, modifier counts per GDD §5.2 (`1`, `1-2`, `2`, `2-3`, `3` + 1 hostile at T5) filtered by `min_tier <= tier`, plus `describe_artifact(art)` and `sonar_modifier_summary(mods)`.
   - Added `modifier_summary(mods)` returning the 20 combined gameplay multipliers and flags.
   - Added `roll_substation_services(tier, seed_val, modifiers)` rolling 2-3 weighted non-duplicate services (`black_market` gated `tier >= 3`, `beacon_shrine` weight boosted 4x and flagged free under `temporal_fray`).
   - Added `make_restore_snapshot` and `restore_snapshot_to_game`.
   - Added `execute_substation_service` covering all 9 §6.2 Substation services (`repair_dock`, `trading_post`, `munitions_depot`, `upgrade_bench`, `charge_well`, `beacon_shrine`, `blueprint_archive` with 25% crystal discount, `black_market` Tier III+ Mindvirus tainted module with +40% stats and `"tainted": true`, and `refit_cradle`).

2. **Updated `scripts/autoload/game_state.gd`**:
   - Added `stored_artifacts`, `active_artifact`, `artifact_stack`, `restore_beacon`, `artifact_entry_snapshot`, `"temporal_anchor": 1` in `consumables`, and `signal artifact_changed`.
   - Persisted `stored_artifacts` and `temporal_anchor` across `reset_new_game`, `save_slot` (atomic temp-file + rename preserving `persist_enabled` guard), and `load_slot`.
   - Implemented `grant_artifact`, `in_artifact`, `enter_artifact` (supporting nested stack), `plant_restore_beacon`, `extract_artifact`, and `handle_artifact_death` (restoring from `restore_beacon` if present, otherwise reverting run gains to `artifact_entry_snapshot` while preserving entry loadout/meta and consuming non-Elite artifact keys per GDD §7.2).

3. **Updated `scripts/world/loot_drops.gd`**:
   - Added `spawn_artifact(pos, tier, elite)` and `_collect` `"artifact"` handling via `Game.grant_artifact(...)`, plus drop label rendering.

## Verification

- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" --check-only -s scripts/world/artifact_system.gd` -> exit 0
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" --check-only -s scripts/autoload/game_state.gd` -> exit 0
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_rare_loot.gd` -> `DONE fails=0` (12/12 PASS)
- Scratch verification `verify_m4_artifacts.gd` -> `DONE fails=0` (37/37 PASS covering all 16 modifiers, T1-T5 + elite rolls, all 9 Substation services, Restore Beacon vs Entry Snapshot death, nested extraction, and `LootDrops.spawn_artifact`).
