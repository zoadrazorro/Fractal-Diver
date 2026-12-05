# CHECKPOINT12 — Arsenal Engineer (M5 Full Arsenal, Drones & First Contact Sonar)

Timestamp: `2026-12-05 18:31:19`
Authority: GDD §8.1, §9, §12, §19.1, §20

## Summary of Changes

1. **`scripts/player/weapons.gd`**
   - Preserved exact compatibility for `"dart"` (`_fire_dart`, `darts`), `"pulse_laser"` (`_fire_pulse_laser`, `beams`), and `"sonic_emitter"` (`_sonic_stats`, `_fire_sonic_pulse`, `sonic_pulses`), ordering `_stun_all_enemies` before `_damage_all_enemies` in `_fire_sonic_pulse` so critical hits on low-HP krill still register stun.
   - Added GDD §12 weapon firing & simulation support keyed off `Game.equipped_weapon` (and `[V]` cycling via `_available_weapons_list()`):
     - `"lattice_torpedo"` (`_fire_lattice_torpedo`, `_spawn_split_children`): Sierpiński splitting torpedo (`1 -> 3` bomblets, `1 -> 3 -> 9` at T3+ or with `Sierpinski Cascade`).
     - `"railspike_driver"` (`_fire_railspike_driver`): High-speed piercing kinetic slug (`damage_type = "kinetic"`, `pierce = 1 + tier / 2 + railspike_pierce_bonus`, or full pierce with `Fermat's Last Theorem`).
     - `"depth_charge"` (`_fire_depth_charge`): Trailing timed/proximity AoE explosive mine (`depth_charges`, homing with `Acoustic Seeker`).
     - `"harpoon_gun"` (`_fire_harpoon_gun`, `_anchor_all_enemies`): Kinetic tether that calls `anchor_lock` (`3.0 s`) on `Weierstrass Hammerhead` / `Mandelbrot Leviathan`, interrupts dashes (`dash`/`lunge`/`telegraph`/`charge`/`dive_heal`), and drags light targets or pulls the sub toward heavy targets (`harpoon_targets = 2` with `Twin Winch`).
     - `"plasma_lance"` (`_fire_plasma_lance`): Continuous Thermal beam ramping up to `+50%` over `3.0 s` (`* plasma_ramp_mult`).
     - `"julia_projector"` (`_fire_julia_projector`): Spread volley scaling `3..7` bolts smoothly with `sub.desperation_mult()` (`+1` base bolt with `Julia Branching`).
     - `"resonance_cannon"` (`_fire_resonance_cannon`): Frontal Resonance cone (`+50%` vs shelled/crystalline targets, `Wide Aperture` cone scaling, marks nearby deposits `cracked = true`).
     - `"arc_tether"` (`_fire_arc_tether`, `_trigger_arc_chain`): Chain lightning jumping up to `2 + tier / 2 + arc_chain_bonus` enemies (`ionic` damage + stun + severs Corsair siphon tethers).
     - `"entropy_ray"` (`_fire_entropy_ray`) & `"recursion_cannon"` (`_fire_recursion_cannon`): Tier IV–V Entropic beams (lingering `entropy_debuff_t` resist strip) and `1 -> 3 -> 9` recursive splitting projectiles (`0.40` child scale), spending small `Game.voidic_gas` when available or falling back to Engine Charge (`_consume_voidic_gas_or_ec`).
     - `"voidic_siphon"` (`_fire_voidic_siphon`): Locks onto nearby `deep_bosses` Voidwhale blowholes (`nearest_blowhole`, `siphon_blowhole`) to extract `voidic_gas` safely while steady (`voidic_siphon_yield_mult` applied).
   - Typed damage & progression integration:
     - `_damage_manager` prefers `mgr.call("damage_area_typed", pos, r, dmg, dmg_type)` and falls back to `damage_area(...)`.
     - Grants mastery XP via `Game.grant_mastery_xp(mode, xp)` (`_grant_mastery`).
     - Honors `roll_crit_mult()`, `SkillTrees` keystones (`Swarm Doctrine`, `Momentum Transfer`, `Redline`, `Harmonic Cascade`, `Fractal Focus`), Sets (`Euler's Path`), Theorems/Uniques (`Fundamental Theorem`, `Fermat's Last`, `Euler's Identity`, `Ouroboros Coil`), and `ArtifactSystem` modifier flags (`module_stat_mult`, `crit_chance_mult`, `crit_dmg_mult`, `echo_split_chance`).

2. **`scripts/player/sonar.gd`**
   - Added `effective_max_radius()` applying `Fitting.sonar_range_mult` and `SkillTrees` `sonar_range_mult` (`+15%` Long Ping, Diver hull mastery, recursive scaling).
   - Added `effective_cooldown()` applying `ArtifactSystem` cooldown modifiers with `Lightless` at `-50%` cooldown (`0.50x`).
   - Added `trigger_ping()` and `_sweep_ping_enemies()` to notify `reveal_sonar(origin, radius)` (or 1-arg `reveal_sonar(3.5)` for `descent_cryptids`) as the ring expands, reveal stealthed Julia Anglers / Collatz Cuttlefish, apply `Concussive Ping` fauna stun and `Deep Echo` blips, and grant First Contact Bestiary scan credit via `Game.record_bestiary(eid, true, false)` (deduped per entity per ping).

3. **`scripts/player/pilotfish.gd`**
   - Preserved Pilotfish combat escort (`ORBIT_R`, `RANGE`, `FIRE_EVERY`, `ESCORT_FIRE_EVERY`, `DAMAGE`, `_cd`, `_target`, `_tracer`) and added `drone_dmg_mult` scaling.
   - Added `"remora_drone"` (`_step_remora`): auto-mines nearest unmined `deposits` within `360 px` at `40%-60%` yield (`remora_yield_rate`).
   - Added `"wrasse_drone"` (`_step_wrasse`): regenerates `sub.armor` by `+4.0 * delta` (`x1.25` with `wrasse_repair_mult` Repair mastery).
   - Added `"lantern_drone"` (`_step_lantern`): reveals stealthed enemies within `400 px`.

## Invariants Preserved

- Strict `Palette` colors (`NAVY`, `NAVY_DEEP`, `VIOLET_DEEP`, `VIOLET`, `TEAL`, `FOAM`; `AMBER` reserved for targets/warnings/detonation flashes).
- Tabs and static typing used across all edited scripts.
- Phase-Lock behavior untouched and non-overlapping with spawn swarms.
- Note observed outside owned scope: `SkillTrees.compute_bonuses` (`scripts/fitting/skill_trees.gd:471`) expects integer values in `module_mastery`, whereas `Game.grant_mastery_xp` (`scripts/autoload/game_state.gd:601`) stores `{"level", "xp", "tree"}` Dictionaries; fallback helpers in `sonar.gd` and `pilotfish.gd` sanitize Dictionary entries when computing `SkillTrees` bonuses directly.

## Verification

- `tests/test_sonic_weapon.gd`: `DONE fails=0` (exit 0)
- `tests/test_m2_gate_bot.gd`: `DONE fails=0` (exit 0)
- `tests/test_m3_slice.gd`: `PASS: M3 Sprint A+B+C full integration verified...` (exit 0)
- `tests/test_input_actions.gd`: `DONE fails=0` (exit 0)
- Scratchpad M5 Arsenal suite (`verify_m5_arsenal.gd`, 26 checks): `DONE fails=0` (exit 0)
