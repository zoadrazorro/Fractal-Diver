# CHECKPOINT19.4 — Abyss Architect: The Seed Arena & Secret Run ALEPH-NULL

- **Agent:** `abyss-architect`
- **Timestamp:** `2026-12-05 18:43:04`
- **GDD Scope:** §18.1 (The Seed at 10,000 m), §19.4–19.5 (Secret Run `ALEPH-NULL` / `ALEPH-ONE` / `ALEPH-TWO` 10 trial strata 0–9), §20 (Scaling)

## Owned Files Created / Modified
1. `scripts/world/aleph_null_run.gd` (`class_name AlephNullRun extends RefCounted`):
   - `static func aleph_title(ng_cycle: int) -> String`: returns `"ALEPH-NULL"`, `"ALEPH-ONE"`, `"ALEPH-TWO"`, etc. per `ng_cycle`.
   - `static func format_title_banner(art_or_cycle: Variant, s_idx: int) -> String`: formats `ALEPH-NULL // STRATUM N — <TITLE>` (scaled per `ng_cycle`).
   - `static func build_seed_arena(w_seed: int, ng_cycle: int) -> Dictionary`: deterministic integer-hashed (`WorldLaws.u32_mix` / `WorldLaws.mul32`) 10,000 m Tier V Low₂ boss arena (`radius_m = 720.0`, `altar_pos_m = Vector2.ZERO`, 12 obsidian/gold crystalline `pillars`, `cryptic_figures` for `["fig_seed_01", "fig_seed_02", "fig_seed_03"]` around perimeter before/during encounter, `seedbed`-derived `BiomeDef` with `enforce_contrast(1.95)`).
   - `static func build_aleph_artifact(ng_cycle: int = 0) -> Dictionary`: builds Tier V+ (`tier = 5 * cycle + 6`) elite re-diveable artifact with `strata_count = 10`, `max_beacons = 1`, `is_aleph_null = true`, and 5 deterministic modifiers including `"mindvirus_bloom"`.
   - `static func build_trial_stratum(art: Dictionary, s_idx: int) -> Dictionary`: deterministic layouts for all 10 trial strata (`0` *Strange Currents* `"currents"`, `1` *Lightless* `"blackwater"` + `vis_mult_override = 0.25` + `stealth_predators = true`, `2` *The Five Ores* 5 mineral seams at `k = 5` with `locks_required = 5`, `3` *Hangar Gate* no Substations + `destructible_gate`, `4` *Redline* `all_mindvirus` + `volatile_krill`, `5` *Ordnance* 10 fractal barrage turrets in 2 rings, `6` *Bestiary Echoes* Tier I–IV `echo_waves`, `7` *The Infection* dense Mindvirus Bloom, `8` *Old Gods* `["mandelbrot_leviathan", "voidwhale_matriarch"]` dual boss arena, `9` *The Metafractal Heart* `is_aleph_heart = true` / `is_boss_stratum = true`), with WCAG contrast enforced (`enforce_contrast(1.95)`).
2. `scripts/world/artifact_controller.gd`:
   - Added `AlephNullRunScript` preload and `var aleph_boss: Node2D`, `trial_locks_completed`, `trial_locks_required`, `beacons_used`, `break_in_gate`.
   - Added `func begin_aleph_null_run(bypass_unlock_check: bool = false) -> Dictionary` (checks `Game.has_method("is_aleph_unlocked")` unless bypassed, builds `ALEPH-NULL`, enters via `begin_artifact_run`, loads stratum `0`).
   - Extended `load_stratum(s_idx: int, spawn_pos_override: Variant = null) -> void` to dispatch `AlephNullRunScript.build_trial_stratum(art, stratum_idx)` when `art.get("is_aleph_null", false)` is true, apply per-stratum `topology`, enforce `k = 5` tier-in-cycle on Stratum 2, apply `blackwater` visibility and `all_mindvirus` overrides, register `ZoneTitles` stratum banner, and populate Stratum 0–9 trials (`deep_bosses.spawn_species("mandelbrot_leviathan", ...)` + `deep_bosses.spawn_voidwhale_pod(...)` on Stratum 8; `aleph_boss.spawn_aleph(pos, ng_cycle)` on Stratum 9 guarded by `has_method`).
   - Enforced `max_beacons = 1` in `plant_beacon_here()`.
   - Added `func notify_trial_lock(perfect: bool) -> void` and `deposits.deposit_mined` hook for Stratum 2 `5/5` perfect lock gate unlocking.
   - Added `func damage_break_in_gate(amount: float) -> bool` plus hull-ram & weapon projectile collision checks for Stratum 3 Hangar Gate breach.
   - Added Stratum 0 swirl ring push, Stratum 5 turret ring barrage stepping/rendering, Stratum 8 `deep_bosses` dual-boss defeat check, and Stratum 9 `aleph_boss` defeat check (`has_active_aleph` / `is_defeated` / `enemies` guarded).
   - On clearing Stratum 9 Jump Gate (`clean_done` on `is_aleph_null` stratum `9`), extracts via `Game.extract_artifact`, invokes `Game.complete_aleph_run()` (guarded by `has_method`), deactivates, and emits `dive_ended.emit("aleph_complete", out)`.

## Verified Invariants & Command Output
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" --check-only -s scripts/world/aleph_null_run.gd`: exited `0`.
- `verify_aleph_null.gd` (headless `SceneTree` on `res://scenes/main.tscn`, using real `res://scripts/creatures/aleph_boss.gd`): exited `0`, `VERIFY_ALEPH_NULL fails=0` (28/28 `PASS`):
  - Seed arena deterministic at 10,000 m Tier V (20,000 m Tier X in NG+1), 12 obsidian/gold pillars, 3 `fig_seed_01..03` perimeter nodes, WCAG CR >= 1.8.
  - `ALEPH-NULL` / `ALEPH-ONE` / `ALEPH-TWO` titles, 5 modifiers incl. `"mindvirus_bloom"`, `max_beacons = 1`, all 10 trial strata (`0..9`) kinds, banners, and WCAG CR >= 1.8 verified.
  - Runtime Stratum 0–9 mechanics verified: unlock check gating, `max_beacons = 1`, Stratum 1 `vis_mult <= 0.25` + stealth predators, Stratum 2 `5` deposits at `k = 5` + `notify_trial_lock` perfect-only gating, Stratum 3 `0` substations + `damage_break_in_gate`, Stratum 4 Mindvirus volatile krill, Stratum 5 Ordnance turret barrage projectiles, Stratum 6 Bestiary Echoes, Stratum 7 Infection Mindvirus forcing, Stratum 8 Mandelbrot Leviathan + Voidwhale Matriarch dual boss spawn & defeat gate unlock, Stratum 9 real `aleph_boss.spawn_aleph` at tier 6, Jump Gate extraction calling `Game.complete_aleph_run()`, and emitting `dive_ended("aleph_complete", ...)`.
- `tests/test_m4_artifacts.gd`: exited `0` (`DONE fails=0`, all 20 assertions passed).
- `tests/test_world_laws.gd`: exited `0` (`Total disc checks: 120, failures: 0`).
- **Observed cross-module note (outside owned files):** during Stratum 9 `Game.complete_aleph_run()` -> `Game.unlock_lore("lore_89")`, `audio.gd::_on_lore_unlocked` logged a signal arg-count mismatch (`Expected 1 argument, called with 2`) from `lore_unlocked.emit(lid, lore_count())` in `game_state.gd`.
