# CHECKPOINT 6.2 — M4 Terminal UI Support

- **Timestamp**: `20261205_173316`
- **Role**: Terminal UI (`GDD §5, §6.2, §7.4, §21`)
- **Edited Files**:
  1. `scripts/ui/inventory_screen.gd`
  2. `scripts/ui/dock_screen.gd`
  3. `scripts/ui/depth_meter.gd`

## Summary of Changes

### 1. `scripts/ui/inventory_screen.gd`
- Added `signal dive_artifact_requested(idx: int)`.
- Preloaded `ArtifactSystemScript` (`res://scripts/world/artifact_system.gd`).
- Added `show_artifacts := false` and `selected_art_idx := 0` (reset in `open()` so `MODULE STORAGE VAULT` remains visible and wheel-scrollable on open).
- Updated left column consumables readout to display `Temporal Anchors: %d` alongside `Charge Cells` and `Analysis Pings`.
- Added `[VAULT (%d)]` and `[A] ARTIFACT KEYS (%d)` toggle buttons in the right column plus `[A]` key handling in `_input(event)`.
- In Artifact Keys view:
  - Renders scrollable cards (`inv_artifacts` wheel zone) displaying each key's tier, rarity (`ArtifactSystemScript.rarity_color`), elite re-diveable tag, title, topology, strata count, run depth, and modifier summary (`ArtifactSystemScript.sonar_modifier_summary`).
  - Supports `UP/DOWN` and click selection, plus `[ENTER] DIVE ARTIFACT` button (`_dive_selected_artifact()`) emitting `dive_artifact_requested(idx)` and closing Inventory.
- Kept all text within column bounds via `_txt` (`UiText.draw_fit`) and `UiText.draw_wrapped`.

### 2. `scripts/ui/dock_screen.gd`
- Preloaded `ArtifactSystemScript` (`res://scripts/world/artifact_system.gd`).
- Added Substation terminal mode (`_substation_mode`, `_substation_data`, `open_substation(station_data: Dictionary)`), resetting `_substation_mode` cleanly in `open()` and `open_pod()`.
- Added `_draw_substation_body()` displaying `ARTIFACT SUBSTATION · <NAME> · STRATUM <N>`, active artifact sector/tier, Wallet & Bank Qbits, cargo summary & manifest, consumables/darts/anchors, Restore Beacon status, and up to 3 numbered `[1..3]` service buttons executing `ArtifactSystemScript.execute_substation_service(svc_id, Game, sub, art_tier, free_flag)`.
- Handled `[1..3]` (`InputSetup.choice_index`), `[ESC]` (`menu_back`), and `[ENTER / F]` (`undock` / `interact`) in Substation mode; `_undock_now()` clears `Game.docked = false` and `get_tree().paused = false` without turning the Abyss Tide.
- Added Station `TAB_MARKET` controls below rows `0..2` (leaving `choice_1..3` intact for Darts, Charge Cell, Analysis Ping):
  - `Buy Temporal Anchor (45 qb)` (`_market_buy_consumable("temporal_anchor", 45, "Temporal Anchor")`)
  - `Buy Common Artifact Key (260 qb)` (`_market_buy_artifact_key()`)
  - Updated Market top readout to include `ANCHORS` and `KEYS` counts.

### 3. `scripts/ui/depth_meter.gd`
- Added optional `var artifact_ctrl: Node = null` and `ArtifactSystemScript` preload.
- Retained `MOUSE_FILTER_IGNORE` across `DepthMeter`, `_bg_layer`, and `_alert`.
- When `Game.in_artifact()` is true:
  - Replaces the top Abyss line with `ART: %s · STRATUM %d/%d · %s · MODS: %s` (clipped cleanly via `UiText.clip`).
  - Displays `BEACON: SET ([B] OVERWRITE)` when `Game.restore_beacon` is populated, else `[B] PLANT BEACON (%d ANCHORS)`.
  - Uses `artifact_ctrl.prompt(world_pos)` when nearby (`[F] DOCK SUBSTATION`, `[F / Q] DESCEND TO STRATUM`, `[F] EARLY JUMP GATE`, `[F] JUMP GATE`, `[F] ENTER RECURSIVE ARTIFACT SEED`, or fallback `[B] PLANT RESTORE BEACON`).
  - Updates high-cargo alert inside artifacts to `CARGO %d ore — EXTRACT AT JUMP GATE`.

## Verification Results

All commands run in `/home/zoadrazorro/Documents/Fractal Diver` with `/home/zoadrazorro/Documents/Godot_v4.7.2-stable_linux.x86_64 --headless --path .`:
- `tests/test_input_actions.gd`: **PASS** (`DONE fails=0`)
- `tests/test_ui_scroll.gd`: **PASS** (`DONE fails=0`)
- `tests/test_ui_text.gd`: **PASS** (`DONE fails=0`)
- Standalone M4 UI verification (`verify_m4_ui.gd` in scratch): **PASS** (`DONE fails=0`)
