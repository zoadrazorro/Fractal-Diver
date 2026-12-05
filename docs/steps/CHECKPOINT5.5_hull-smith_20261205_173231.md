# CHECKPOINT 5.5 — Hull Smith (`hull-smith`)

Timestamp: `2026-12-05 17:32:31`
Scope: GDD §4.5, §5.5, §7.4 — Artifact Topologies, Run Modifiers, and Restore Beacon module integration.

## Changes

1. **`data/modules/restore_beacon.tres`** (created)
   - `ModuleDef` resource: `id = "restore_beacon"`, `name = "Restore Beacon Projector"`, `slot = "mid"`, `stack_group = "beacon"`, `pg = 6.0`, `logic = 6.0`, `charge_cost = 6.0`, `rating = 1`, `desc = "Plants a Restore Beacon in Artifact Dives [B] consuming 1 Temporal Anchor."`.

2. **`scripts/autoload/input_setup.gd`** (edited)
   - Added `_action("plant_beacon", 0.5, [_key(KEY_B)])` in `_init()`.

3. **`scripts/player/ascii_sub.gd`** (edited)
   - Preloaded `ArtifactLayoutScript` (`res://scripts/world/artifact_layout.gd`).
   - Added Artifact Dive chamber properties: `artifact_radius_px := 0.0`, `artifact_topology := "sphere"`, `artifact_mods: Dictionary = {}`.
   - Added `effective_visibility_mult() -> float` returning `float(artifact_mods.get("vis_mult", 1.0))` when `Game.in_artifact()` and `artifact_mods` is non-empty, else `1.0`.
   - Updated `desperation_mult()` to scale the desperation bonus (`0.85 * pow(t, 1.5)`) by `float(artifact_mods.get("desp_mult", 1.0))` while in an Artifact Dive.
   - Updated `_tick_charge(delta, in_descent)` to scale `charge_regen` by `float(artifact_mods.get("charge_regen_mult", 1.0))` and drain `1.5 * delta` when `bool(artifact_mods.get("voidic_storm", false))` is active in an Artifact Dive.
   - Updated `_tick_pressure(delta)` to apply `float(artifact_mods.get("pressure_tick_per_s", 0.0)) * 0.005 * _effective_max_struct() * delta` (Overpressure) and `0.005 * _effective_max_struct() * delta` when `bool(artifact_mods.get("temporal_fray_overtime", false))` is set in an Artifact Dive, while preserving standard Abyss pressure behavior.
   - Updated `_handle_movement(delta)` rim wrapping: when `Game.in_artifact() and artifact_radius_px > 0.0`, delegates to `ArtifactLayoutScript.wrap_topology(position, artifact_radius_px, artifact_topology, velocity)`, emitting `rim_crossed(chirality)` and calling `Audio.play_sfx("rim_flip", 0.03, 0.0)` when `chirality_flip` occurs; preserves `AbyssField.wrap_disc` + `mirror_velocity` outside Artifacts.

## Verification

- `$GODOT --headless --path "$PROJECT" --check-only --script scripts/autoload/input_setup.gd`: passed (`exit=0`).
- `$GODOT --headless --path "$PROJECT" --check-only --script scripts/player/ascii_sub.gd`: `--check-only` standalone failed at pre-existing autoload symbol `Palette` (`Identifier not found: Palette` at line 88) because `--check-only --script` does not initialize autoloads; loading `res://scripts/player/ascii_sub.gd` inside a `SceneTree` with autoloads compiled and executed with 0 script errors.
- Scratch `SceneTree` verification (`verify_hull_smith.gd`): 23/23 checks passed (`VERIFY fails=0`, `exit=0`), covering `ModuleDef.get_module("restore_beacon")`, `plant_beacon` (`KEY_B`), `effective_visibility_mult()`, `desperation_mult()`, `_tick_charge()` (`entropic_drift`, `voidic_storm`), `_tick_pressure()` (`overpressure`, `temporal_fray_overtime`), standard Abyss disc wrap, and Artifact `torus` / `sphere` topology wraps.
- `tests/test_input_actions.gd` & `tests/test_m3_slice.gd`: timed out (`exit=124` under 25s timeout) due to an external parse error in `scripts/world/deposits.gd:199` (`Identifier "p" not declared in the current scope` — unowned file) preventing `scripts/main.gd` from compiling.
