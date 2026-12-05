# CHECKPOINT11 — Hull Smith (M5 Hull Classes, Skill Trees, Core/Grafts & AsciiSub)

Timestamp: `2026-12-05 18:21:45`
Scope: GDD §10–11, §12–13, §14.5–14.7, §15, §20

## Files Created & Modified

### 1. Hull Classes & Definitions
- `scripts/fitting/hull_def.gd`
  - Extended `HullDef` with `@export` properties: `core_slots = 1`, `graft_slots = 1`, `drone_capacity = 0`, `agility = 1.0`, `cargo_cap = 120.0` (preserving backward defaults on `diver_mk1.tres` and `diver_mk2.tres`).
  - Updated `slot_count(slot_type)` to support `"core"` and `"graft"`.
  - Added `static func get_scaled_hull(hull_id: String, mk: int = 1) -> HullDef` scaling HP layers (`max_shield`, `max_armor`, `max_struct`) by `1.38^(mk-1)` and `pg`, `logic`, `max_charge`, `charge_regen` by `1.30^(mk-1)`.
- `data/hulls/corvette_mk1.tres`: Corvette Diver Mk I (`high 3, mid 3, low 2, grafts 2, core 1, pg 55, logic 170, max_charge 380, max_shield 280, max_armor 380, max_struct 350, max_speed 535, agility 0.85, cargo_cap 250, rating 2`).
- `data/hulls/frigate_mk1.tres`: Frigate Diver Mk I (`high 4, mid 3, low 4, grafts 2, core 1, drone_capacity 2, pg 95, logic 260, max_charge 600, max_shield 520, max_armor 750, max_struct 650, max_speed 440, agility 0.60, cargo_cap 450, rating 3`).
- `data/hulls/cruiser_mk1.tres`: Cruiser Diver Mk I (`high 6, mid 5, low 5, grafts 3, core 2, drone_capacity 5, pg 180, logic 420, max_charge 1100, max_shield 1100, max_armor 1600, max_struct 1400, max_speed 340, agility 0.35, cargo_cap 1000, rating 4`).

### 2. Module Definitions & GDD §12–13 Data Resources
- `scripts/fitting/module_def.gd`
  - Extended `slot` enum to `("high", "mid", "low", "core", "graft")` and added `weapon_size`, `tree`, `mod_type`, plus neutral-default exports (`armor_flat`, `armor_bonus`, `shield_flat`, `struct_flat`, `agility_bonus`, `sonar_bonus`, `lock_band_bonus`, `dps`, `weapon_range`, `damage_type`).
- Created 27 `.tres` resources in `data/modules/`:
  - Weapons: `lattice_torpedo.tres`, `railspike_driver.tres`, `depth_charge.tres`, `harpoon_gun.tres`, `plasma_lance.tres`, `julia_projector.tres`, `resonance_cannon.tres`, `arc_tether.tres`, `entropy_ray.tres`, `recursion_cannon.tres`, `voidic_siphon.tres`.
  - Modules/Core/Grafts/Drones: `neural_firewall.tres`, `kelp_net.tres`, `ink_cloud.tres`, `anchor_hook.tres`, `survey_scanner.tres`, `nanoweave_repairer.tres`, `ablative_plating.tres`, `qad_drive.tres`, `voidic_reactor.tres`, `wormhole_gen.tres`, `recursion_engine.tres`, `deep_keel_graft.tres`, `echo_organ_graft.tres`, `remora_drone.tres`, `wrasse_drone.tres`, `lantern_drone.tres`.

### 3. Skill Trees & Mastery Math
- `scripts/fitting/skill_trees.gd` (`class_name SkillTrees extends RefCounted`):
  - `tree_def()` defining all 3 trees (`weapons`, `armor`, `wildcard`) × 5 branches × 5 rows + Keystones + NG+ recursive rows (`6+`), plus `recursive_node_def()` and `max_row_for_cycle()`.
  - `xp_for_mastery_level(lv)` (`100 * lv^1.8`).
  - `compute_bonuses(skill_ranks, module_mastery, hull_class, ng_cycle)` computing weapon group multipliers, crit/tracking, defence layer multipliers, pressure headroom, speed/sonar/Phase-Lock/QAD/drone bonuses, certifications (`corvette`, `frigate`, `cruiser`, `medium_weapons`, `heavy_weapons`), all 15 Keystones, hull class mastery & role bonuses (§11.2), `+2%/lv` module mastery multipliers, and `1.07^ng_cycle` recursion scaling.

### 4. Fitting Engine
- `scripts/fitting/fitting.gd`:
  - Added `core_used` / `graft_used` slot validation alongside `high`/`mid`/`low`.
  - Added optional `skill_ranks`, `module_mastery`, `ng_cycle` args (default `{}` / `0` preserving deterministic unit tests).
  - Computed Core Bay flags (`has_qad`, `has_voidic_reactor`, `has_wormhole`, `has_recursion_engine`), `has_neural_firewall`, `has_drones`, Set bonuses (`Fibonacci's Spiral`, `Euler's Path`, `Noether's Symmetry`, `Mandelbrot's Bounds`), Theorem / Unique flags & bonuses, `recursion_mult = 1.07^ng_cycle`, and Voidic Reactor Tier V gating (`voidic_gated`, capping T5 modules at T4 unless `voidic_reactor` is fitted).

### 5. AsciiSub Silhouettes, Hardpoints, Skins & Survival Hooks
- `scripts/player/ascii_sub.gd`:
  - Added `HULL_SILHOUETTES` and matching `HULL_PROBES_BY_CLASS` for `diver`, `corvette`, `frigate`, `cruiser`, plus generalized `_draw_backing(w, h)` and `exhaust_point()`, preserving no-deeper sliding collision and rim chirality wrapping.
  - Added fitted weapon hardpoint glyphs (`[>]`, `[~]`, `[*]`), Outlaw `☠` / Explorer foam / Aleph `ℵ` hull skins.
  - Added lethal-save hooks (`Neural Firewall` for Mindvirus with 300 s cooldown scaled by `firewall_cd_mult`, `Last Bulkhead` per dock cycle, `Recursion Engine` once per run full revive + cooldown reset), plus `Nanoweave Resurrection`, `Penrose Plating`, `Abyssal Keel`, `Supercavitation Veil`, `Shoal Mind`, `Redline`, and hull/skill multipliers.

## Verification
- `--check-only`: `hull_def.gd`, `module_def.gd`, `skill_trees.gd`, `fitting.gd` all exited 0.
- Headless smoke test (`--quit-after 30`): exited 0 with no script errors.
- `tests/test_pilot_stats.gd`: `DONE fails=0`, exited 0.
- `tests/test_sonic_weapon.gd`: `DONE fails=0`, exited 0.
- `tests/test_m3_slice.gd`: `PASS`, exited 0.
- Scratchpad M5 suite (`verify_m5_hulls.gd`): 21/21 checks passed (`DONE fails=0`), exited 0.
