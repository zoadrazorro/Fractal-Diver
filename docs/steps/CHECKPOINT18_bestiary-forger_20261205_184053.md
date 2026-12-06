# CHECKPOINT 18 — Bestiary Forger (Final Bosses: The Diver Below & ALEPH)

Timestamp: `2026-12-05 18:40:53`
Authority: GDD §7.3, §16, §18.1, §19.4, §20

## Summary of Changes

1. **`scripts/creatures/the_diver_below.gd`** (created, extends `enemy_base.gd`)
   - Implements **#20 The Diver Below** (`enemy_id() == "the_diver_below"`, `is_boss() == true`), mirroring the player's fitted `AsciiSub` hull class (`diver` / `corvette` / `frigate` / `cruiser`) and glyph rows at `2.4x` scale in inverted Mindvirus magenta (`#ff2e88`) & gold (`Palette.AMBER`) chromatic vector outlines with an always-amber fractal core (`_draw_amber_core`).
   - Exposes `spawn_seed_boss(arena_center_px: Vector2, tier_override: int = -1) -> Dictionary`, `has_active_seed() -> bool`, `on_player_sonar_ping(origin_px: Vector2, radius_px: float) -> void`, `reveal_sonar(origin_px: Vector2, radius_px: float) -> void`, plus Contract D helpers (`nearest`, `damage_area`, `damage_area_typed`, `stun_area`, `spawn_near`, `spawn_variant`, `target_candidates`, `try_hit`, `take_damage`).
   - Three boss phases signaled via `phase_changed(phase: int, label: String)`:
     - **Phase I — Echo (`100% -> 66%` HP):** Mirrors player movement across `arena_center` (via reef-safe `_advect_move`), responds to `on_player_sonar_ping` with expanding `"Phase I Echo"` counter-sonar attack rings, and fires radial fractal projectiles.
     - **Phase II — Mirror (`66% -> 33%` HP):** Reads `Game.equipped` / `Game.active_weapon` / `Game.equipped_weapon` / `Game.fitted_modules` and `sub.desperation_mult()` to fire sonic bursts, arc tethers (`mirror_tethers`), and torpedo salvos while launching 2 orbiting `"mirror_drone"` escorts.
     - **Phase III — Recursion (`33% -> 0%` HP):** Sets `recursion_zoom_req` metadata on self and `Game`, displays `"RECURSION DETECTED"` banner and converging cockpit `o` cue, spawns 1/2-scale (`1.2x`) `"diver_mini_clone"` Fractals, and spirals inward shrinking toward sub-pixel threshold.
   - On defeat: records bestiary (`record_bestiary("the_diver_below", false, true)`), calls `Game.collect_figure("fig_seed_01")` if present, drops a Seed Relic (`relics` + `LootDrops` crystal/artifact), and emits `seed_boss_defeated`.

2. **`scripts/creatures/aleph_boss.gd`** (created, extends `enemy_base.gd`)
   - Implements **ALEPH, the Metafractal Heart** (`enemy_id() == "aleph_heart"`, `is_boss() == true`, `is_mindvirus_innate() == true`) for `ALEPH-NULL` Stratum 9.
   - Renders living crystalline multi-ring Metafractal geometry around an always-amber fractal core (`_draw_amber_core`) with three interlocking rotating glyph crowns (`א`, `∅`, `∞`).
   - Cycles through all four boss archetypes on timed `12.0 s` rotations (signaled via `archetype_changed(archetype_idx, archetype_name)`), escalating speed by `Game.recursion_bonus()`:
     0. **Kraken Slam:** telegraphing & sweeping vector tentacles (`tentacles`).
     1. **Leviathan Wells:** gravity wells (`gravity_wells`) + `"aleph_bulb"` breakaway minions.
     2. **Voidwhale Pulse:** expanding dark-void eclipse pulses (`darkness_pulses`) + entropic volleys.
     3. **Diver Mirror:** chromatic counter-sonar rings and chevron salvos.
   - Exposes `spawn_aleph(arena_center_px: Vector2, ng_cycle: int = 0) -> Dictionary`, `has_active_aleph() -> bool`, `current_archetype(e: Dictionary = {}) -> String`, Contract D helpers, top-tier drops (`_grant_voidic_gas(6)`, crystals, Elite artifact), and emits `aleph_defeated` on kill.

## Verification

- Headless Godot `4.7.2` SceneTree smoke script (`smoke_bosses.gd`) with `Game`, `Depth`, `Palette`, `Audio` autoloads verified script loading, `spawn_seed_boss`, `has_active_seed`, `on_player_sonar_ping`, Phase I -> II -> III `phase_changed` transitions, 2 mirror drones, `recursion_zoom_req` metadata, 1/2-scale mini-clones, Seed Relic + `seed_boss_defeated` + `bestiary_log["the_diver_below"]`, `spawn_aleph` with `recursion_bonus()`, 12s 4-archetype rotation, and `aleph_defeated`: **`SMOKE DONE fails=0`**, `exit=0`.
- Verified via `git status -s` that no existing project files were modified.
