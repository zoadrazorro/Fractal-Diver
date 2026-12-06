# CHECKPOINT 19.2 — Terminal UI (`ReliquaryArchiveScreen`)

- **Role:** Terminal UI (`terminal-ui`)
- **Date:** 2026-12-05 18:52:00
- **Owned Files Created:**
  - `scripts/ui/reliquary_archive_screen.gd`
  - `docs/steps/CHECKPOINT19.2_terminal-ui_20261205_185200.md`
- **Untouched Restricted Files:** `game_state.gd`, `dock_screen.gd`, `inventory_screen.gd`, `main.gd`, `input_setup.gd`

## Implemented (`scripts/ui/reliquary_archive_screen.gd`)

- **Overlay & Input Architecture:**
  - `extends Control`, `PROCESS_MODE_ALWAYS`, `mouse_filter = Control.MOUSE_FILTER_IGNORE` when closed and `Control.MOUSE_FILTER_STOP` while visible.
  - Toggled via `"codex"` (`[K]`) or `open()` / `close()` / `toggle()` with `blocked_nodes` and `Game.docked` guards matching `InventoryScreen`.
  - Pauses the `SceneTree` on `open()` only if not already paused (`_paused_by_me`), restoring pause state on `close()`.
  - Uses `UiText.draw_window_bg`, `UiText.draw_fit`, `UiText.draw_wrapped`, `UiText.draw_wrapped_scrolled`, `UiText.draw_scrollbar`, and `UiText.handle_wheel_zones` so zero text overflows.
  - Safe `get_node_or_null("/root/Game")` + `get(...)` / `has_method(...)` guards so standalone SceneTree checks never crash when `Game` is absent.
  - Keyboard (`[1..4]`, `[LEFT]/[RIGHT]` tabs, `[UP]/[DOWN]` navigation, `[ENTER]` action, `[ESC]` / `[K]` close), mouse click buttons, and mouse wheel scrolling.
- **Signals:**
  - `closed`
  - `aleph_run_requested`
  - `singularity_tier_warp_requested(target_tier: int)`
  - `singularity_artifact_warp_requested(art_idx: int)`
  - `ng_plus_requested`
- **4 Tabs (`const TABS := ["RELIQUARY 10x10", "LORE ARCHIVE", "BESTIARY CODEX", "SINGULARITY / NG+"]`):**
  1. **Tab 0 (`RELIQUARY 10x10`):** Interactive `10x10` grid (`0..99`) mapping all 100 `LoreReliquary.CRYPTIC_FIGURES`, color-coded by category (`abyss` TEAL, `artifact` CORAL/AMBER, `bestiary` MINT, `riddle` GOLD, `seed` MAGENTA `#ff2e88`), bright glyph + neighbor connection lines when collected in `Game.collected_figures` and dim `·` when missing; right pane with `collected / 100` & `55 Abyss / 21 Artifact / 13 Bestiary / 8 Riddle / 3 Seed` breakdown, selected figure Title, Category badge, Tier, Collected status, scrollable Clue/Hint, and `"ENTER ALEPH-NULL"` (using `Game.aleph_title()`) action button enabled when `Game.is_aleph_unlocked()` (emits `aleph_run_requested` and closes).
  2. **Tab 1 (`LORE ARCHIVE`):** Tier filter pills (`ALL`, `T1 Fib`, `T2 Pi-ku`, `T3 Golden`, `T4 Sestina`, `T5 Mirror`, `Seed Ouroboros`), scrollable chip list (`lore_01`..`lore_89`), right-pane poem reader via `UiText.draw_wrapped_scrolled` (or `[LOCKED — Explore Tier X]` placeholder), and `X / 89 UNLOCKED` counter.
  3. **Tab 2 (`BESTIARY CODEX`):** Scrollable list of all 20 GDD §16 species plus `aleph_heart` (`21` total entries) with display names, Tier, Scans, and Kills; detail panel unlocks Weaknesses, Resistances, Damage Type, Threat, Behavior & Counter-Tactics, and Drops once `scans >= 3` or `kills >= 5` in `Game.bestiary_log`.
  4. **Tab 3 (`SINGULARITY / NG+`):** Singularity Drive status (`Mk N`, cooldown remaining, readiness via `Game.can_singularity_warp()`), clickable list of `Game.discovered_tiers` emitting `singularity_tier_warp_requested(t)`, clickable list of `Game.stored_artifacts` gated behind `Mk II+` emitting `singularity_artifact_warp_requested(idx)`, Hull Skin selector (`default`, `explorer`, `outlaw`, `aleph`) with alignment/Aleph unlock gating, and Cycle / NG+ Recursion status (`NG+ Cycle: c`, `1.07^c`, `Mineral Order N`) with `"BEGIN RECURSION (NG+)"` trigger enabled when `Game.seed_defeated` is `true` (emits `ng_plus_requested` and closes).

## Verification

- `Godot_v4.7.2-stable_linux.x86_64 --headless --check-only --script scripts/ui/reliquary_archive_screen.gd`: exited `0`.
- Headless `SceneTree` smoke check (`smoke_reliquary_archive.gd`): verified closed/open pause & `mouse_filter` lifecycle, `blocked_nodes` & `Game.docked` guards, `[K]` / `[ESC]` / `[1..4]` / `[LEFT]/[RIGHT]` / `[UP]/[DOWN]` / `[ENTER]` inputs, mouse wheel scrolling, all 4 tabs `_draw()`, Bestiary 21 entries & 3-scan/5-kill weakness threshold, Hull Skin gating, signal emission (`closed`, `aleph_run_requested`, `singularity_tier_warp_requested`, `singularity_artifact_warp_requested`, `ng_plus_requested`), and null-`Game` standalone drawing across all 4 tabs — `DONE fails=0`, exited `0`.
