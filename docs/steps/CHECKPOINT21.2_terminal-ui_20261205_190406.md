# CHECKPOINT 21.2 — Abyss Atlas Terminal UI (`terminal-ui`)

- **Timestamp:** 2026-12-05 19:04:06
- **Authority:** GDD §21.2 (Abyss Atlas & sonar charting), §23 (M7 Atlas 50%/100% milestones)

## Deliverables Created
1. `scripts/ui/atlas_screen.gd` (`extends Control`):
   - Toggled via `"atlas"` input action (`[M]`) or `open()` / `close()` / `toggle()`, using `PROCESS_MODE_ALWAYS`, `MOUSE_FILTER_IGNORE` when closed, `MOUSE_FILTER_STOP` when open, `blocked_nodes` / `Game.docked` guard, and `_paused_by_me`-safe tree pause/unpause.
   - Draws a fullscreen framed terminal window (`UiText.draw_window_bg`, `Palette.NAVY`, `Palette.TEAL`).
   - Left polar Abyss Disc viewport (`±1500 m`):
     - Polar range rings (`500 m`, `1000 m`, `1500 m` Disc Rim) and Eye crosshair.
     - Sonar-painted dithered teal sectors read from `Game.get("charted_sectors")` (`"tier_sublevel" -> {"a_bin,r_bin": true}`).
     - Fixed `Game.layout` landmarks (`landing_basins` `○`, `up_currents` `△`, `dive_trenches` `▽` + channel axis, `great_trench` `◎`, `habitation_pods` `H`, `station_pos` `P`).
     - Known `deposits` (`◆`), ghost `last_deposits` (`◇`), and live deposit respawn timers (`12s` etc. or `TIDAL`) when timer metadata is present on mined deposits or Wildcard `atlas_respawn_timers` (`sonar` rank >= 3) is unlocked.
     - Last expedition ghost path (`Game.last_route`), current route (`Game.route`), last deaths (`x`), and current sub position (`@`).
     - Sutherland-Hodgman polygon clipping & Liang-Barsky segment clipping keep all map geometry inside `_map_rect` at `1.0x`, `1.5x`, and `2.0x` zoom (with mouse-drag and arrow-key panning).
   - Right-hand telemetry sidebar (`UiText.draw_fit` & `UiText.draw_wrapped_scrolled` + `UiText.handle_wheel_zones`):
     - Current Tier/Sublevel & biome title, depth, Tide counter.
     - Tier Charting % (`Game.call("tier_chart_pct", tier)`), sector count (`N / 48`), and 50% Blueprint / 100% Rare Gear milestone status.
     - Interactive Zoom selector (`1.0x`, `1.5x`, `2.0x` + mouse wheel zoom + `[R]` reset view), scrollable signals/legend directory, and `[M / ESC] CLOSE` button.
   - Safe null / `has_method` guards for standalone headless `_draw()` and empty `Game.layout`.

## Verification
- `Godot --headless --check-only --script res://scripts/ui/atlas_screen.gd`: exited `0` (0 syntax/type errors).
- Headless SceneTree smoke check (`smoke_atlas.gd`): `DONE fails=0` (24/24 checks passed across empty `Game.layout` open/draw/close, pause state, `blocked_nodes`, `[M]`/`ESC` toggle, charted sectors, mined deposit respawn timer, `1.0x`/`1.5x`/`2.0x` wheel zoom, and sidebar `atlas_directory` wheel scroll).
- No other repo files were edited.
