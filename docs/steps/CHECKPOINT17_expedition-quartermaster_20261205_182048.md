# CHECKPOINT 17 — Expedition Quartermaster (M5 Progression, Uniques/Sets/Theorems/Recursion Cube Loot & Tier II–V NPCs)

**Date**: 2026-12-05 18:20:48  
**GDD Authority**: §7.3, §14.5–14.7, §15, §17.3–17.7, §18.2, §20.4, §24

## Implemented Changes

1. **Updated `scripts/autoload/game_state.gd`**:
   - Added and wired M5–M6 state into `reset_new_game`, `save_slot` (preserving atomic temp-file + rename and `persist_enabled = false` guard for `-s`/`--script` runs), and `load_slot`:
     - `skill_ranks`, `synapse_points` (`weapons`/`armor`/`wildcard`), `module_mastery`, `bestiary_log`
     - `ng_cycle`, `discovered_tiers`, `defeated_warlords`, `mindvirus_spores`, `voidic_gas`, `recursion_cube_unlocked`, `singularity_drive_mk`, `hull_skin` (`default`/`explorer`/`outlaw`/`aleph`)
     - `faction_standing` (`drifters`, `corsairs`, `recursive_dominion`, `null_covenant`, `voidbound_clans`) and `wanted_bounty`
   - Implemented `record_bestiary(eid, scanned, killed)` (unlocking weaknesses at 3 scans or 5 kills per §19.1), `clearance_tier()`, `grant_mastery_xp(family_id, xp_amt)` (+2% primary stat & +1 Synapse Point per level capped at Clearance Tier), `unlock_skill_node(tree, branch, row)`, `has_skill_node(...)`.
   - Implemented `alignment_rank()` (`Explorer` / `Pathfinder` / `Diver` / `Corsair` / `Outlaw`), `adjust_alignment(delta)` (respecting `faction_pirate_locked`), `price_multiplier()` (`0.85` / `0.93` / `1.0` / `1.15`), `adjust_faction_standing(...)`, `add_wanted_bounty(...)`, `pay_bounty(...)`, and `recursion_bonus()` (`pow(1.07, ng_cycle)`).
   - Implemented Mindvirus hull-devouring in `finish_expedition("died")` when `last_damage_source == "mindvirus"` (`hull_devoured = true`, removes destroyed non-`diver_mk1` hull or restores emergency `diver_mk1`, and clears `fitted_modules` / `fitted_items` per §7.3 & §24).

2. **Updated `scripts/economy/loot_gen.gd`**:
   - Added **all 12 GDD §14.5 Unique modules** (`UNIQUE_IDS`, `UNIQUE_SPECS`, `roll_unique`) and **all 4 GDD §14.6 Sets** (`SET_IDS`, `SET_SPECS`, `roll_set_piece`, `evaluate_set_bonuses`).
   - Added **all 24 Axioms** (`AXIOM_ORDER`: `∅`..`Ω`, `AXIOM_SPECS`, `normalize_axiom`), **all 8 Theorems** (`THEOREM_IDS`, `THEOREM_SPECS`: `Pythagorean` .. `Omega Point`), and 5 mineral Lemma grades (`chipped`..`perfect` via `lemma_spec`).
   - Added **Corrupted** Mindvirus implicit items (`corrupt_item`: `+40%` primary stat, `#ff2e88` color) and **Tuned / Elite** base qualities (`roll_base_quality`, `upgrade_base_quality`: `+12%` / `+25%` + `+1` socket cap for Elite).
   - Implemented **Recursion Cube** methods (`transmute_lemmas`, `transmute_axioms` with Lemma catalyst gate at `π`+, `upgrade_base_quality`, `add_socket_to_item`, `apply_axiom`, `detect_theorem`) and **Recursion Forge** (`re_tier_module` keeping affixes, sockets, and history).

3. **Updated `scripts/creatures/npc_diver.gd`**:
   - Preserved Tier I–II+ Drifters (`peddler`, `contractor`, `wanderer`, `surveyor`, `salvager`) with Outlaw flee behavior.
   - Added **Tier II–III Brine Corsairs** (`spawn_corsair_band`, `resolve_parley`, `_spawn_pirate_havens`): Champion Pirate Captains (`1.75x` HP, 1–2 affixes), Kelp Nets, Ink Clouds, Cargo Siphon tethers (`5%/s` with cargo restoration on thief kill and `break_siphon_tethers()`), Parley hail resolution (`pay_toll`, `refuse`, `open_fire`, `buy_stolen`), and seeded Pirate Havens.
   - Added **Tier IV–V Warbands + Radiant Named Warlords** (`spawn_warband_patrol`) for `recursive_dominion`, `null_covenant` (`Mindvirus` damage source + Corrupted drops), and `voidbound_clans` (`Voidic Gas` drops), with Cruiser flagships, rarity beams, 3–4 affixes, phases, Unique/Set/Rare drops, and stronghold liberation (`Game.defeated_warlords`).
   - Added **Bounty Hunters** (`spawn_bounty_hunter` when `Game.wanted_bounty > 0`), **Grudge Hunters** (`_spawn_grudge_hunters` returning stolen modules & clearing `Game.grudges` on kill), and **Player Piracy** (`player_siphon_cargo`, `player_demand_toll`) pushing Outlaw alignment and Wanted bounty.

## Verification

- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" --check-only -s scripts/autoload/game_state.gd` -> exit 0
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" --check-only -s scripts/economy/loot_gen.gd` -> exit 0
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_rare_loot.gd` -> `DONE fails=0` (12/12 PASS, exit 0)
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_pilot_stats.gd` -> `DONE fails=0` (16/16 PASS, exit 0)
- Scratch verification `verify_m5_quartermaster.gd` (also runtime-compiling & exercising `scripts/creatures/npc_diver.gd` inside SceneTree) -> `DONE fails=0` (37/37 PASS, exit 0)
