# CHECKPOINT 15 — Terminal UI (M5 Skill Trees, Expanded Fabricator / Cube / Forge, Alignment Pricing & Tier II–III+ NPC Comms)

**Date**: 2026-12-05 18:32:00  
**GDD Authority**: §14.7, §15, §17.2–17.7, §20.4, §21

## Implemented Changes

1. **Updated `scripts/ui/fitting_screen.gd`**:
   - Added 3rd mode tab `[S] SKILL TREES` (`_view_mode == "skills"`, `_tab_skills_rect`, `KEY_S` toggle) next to `[C] SHIP BAY` and `[P] PILOT SHEET`.
   - Implemented `_draw_skills_tab`, `_handle_skills_key`, and `_try_unlock_skill`:
     - Renders **WEAPONS**, **ARMOR**, and **WILDCARD** tree selector tabs (`_skill_tree_rects`) with live `Game.synapse_points` counters.
     - Displays all 5 branches × 5 rows (`SkillTrees.tree_def()`) plus NG+ Recursive row 6+ (`SkillTrees.max_row_for_cycle`, `SkillTrees.recursive_node_def`) with `[UNLOCKED]`, `[NEXT]`, `[LOCKED · TIER]`, and `NG+ RECURSIVE` status labels rendered via `UiText.draw_fit`.
     - Supports both mouse click (`_skill_node_rects`) and keyboard `[1–5]` (`_handle_skills_key`) node unlocking via `Game.unlock_skill_node(...)`, plus `[LEFT/RIGHT]` tree switching.
     - Displays scrollable `Game.module_mastery` list (`_mastery_rect`, `_mastery_scroll`).
   - Updated `_build_slots_data()` to include `hull.core_slots` (`CORE BAY`) and `hull.graft_slots` (`BIO GRAFT`) in slot cards and `slots` total (respecting Cruiser's 2 Core and 3 Graft slots), read `hull.cargo_cap`, and pass `Game.skill_ranks`, `_mastery_levels()`, and `Game.ng_cycle` into `Fitting.from_ids`.
   - Added `_available_weapons()`, `_weapon_label()`, `_weapon_short_label()`, and `_mastery_levels()` so Ship Bay weapon cycling supports all fitted bow weapons cleanly.

2. **Updated `scripts/ui/dock_screen.gd`**:
   - Expanded `BLUEPRINT_CATALOG` while preserving indices `0..7` untouched (`drill2`, `pulse_laser`, `sonic_emitter`, `drone`, `shield_booster`, `pressure_bulkhead`, `overdrive_cap`, `diver_mk2`), appending `corvette_mk1`, `frigate_mk1`, `cruiser_mk1`, `plasma_lance`, `julia_projector`, `railspike_driver`, `harpoon_gun`, `neural_firewall`, `qad_drive`, `voidic_reactor`, `wormhole_gen` (19 entries total, scrollable via `fab_blueprints`).
   - Added Recursion Forge & Cube controls in `TAB_FABRICATOR` right column (`[RE-TIER T+5]` -> `_forge_re_tier_selected()`, `[TRANSMUTE 3 LEMMAS]` -> `_transmute_selected_lemmas()`, `[ADD SOCKET]` -> `_add_socket_selected()`) calling `LootGen.re_tier_module`, `LootGen.transmute_lemmas`, and `LootGen.add_socket_to_item`, and updated owned Lemma rendering to use `LootGen.lemma_spec(lid)`.
   - Surfaced `Game.alignment_rank()` in `TAB_SUMMARY`, `TAB_AGENTS`, and `TAB_MARKET`; applied `Game.price_multiplier()` via `_market_price()` to Market buys (preserving exact neutral `alignment == 0` 1.0x behavior); added clickable `[CLEAR WANTED BOUNTY]` button (`_clear_wanted_bounty()` -> `Game.pay_bounty(false)`) in `TAB_SUMMARY` and `TAB_MARKET` whenever `Game.wanted_bounty > 0`.
   - Added `_is_bow_weapon_id()`, `_available_weapons()`, `_weapon_label()`, `_weapon_short_label()` in `dock_screen.gd` to cycle all fitted weapons cleanly in Summary & Hangar, and updated `_fit_stored_index` / `_draw_hangar_tab` to include `core_slots` and `graft_slots` in slot capacity checks and telemetry.

3. **Updated `scripts/ui/npc_comms.gd`**:
   - Added **Surveyor** (`role == "surveyor"`): `[1]` buys Atlas survey chart & reveals up to 3 unmined veins via `deposits.reveal` (`_build_surveyor_brief`, `_surveyor_action`), `[2]` logs lore & trench hints.
   - Added **Salvager** (`role == "salvager"`): `[1]` bulk-identifies `???` modules (`_salvager_action`), `[2]` bulk-sells identified Standard/Uncommon salvage at 35% to Wallet, `[3]` sells cargo ore.
   - Added **Brine Corsair Parley** (`role == "corsair"` or `"pirate_captain"`, mapping `"pirate_captain"` portrait to `"corsair"`): `[1] Pay Toll`, `[2] Refuse & Fight` (closes comms into combat), `[3] Black Market Trade / Pirate Fence / Siphon`, `[4] Recruit Wingman` when `Game.alignment_rank() == "Outlaw"` (`_corsair_action`).
   - Added **Outlaw Piracy** (`_piracy_demand_toll()`, `_piracy_siphon_cargo()`) on hailed Drifters (`peddler`, `contractor`, `wanderer`, `surveyor`, `salvager`) when `Outlaw`, plus clickable option rects (`_option_rects`) and `[1–6]` key selection.

## Verification

- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_ui_scroll.gd` -> `DONE fails=0` (16/16 PASS)
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_ui_text.gd` -> `DONE fails=0` (19/19 PASS)
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_input_actions.gd` -> `DONE fails=0` (44/44 PASS)
- `Godot_v4.7.2-stable_linux.x86_64 --headless --path "/home/zoadrazorro/Documents/Fractal Diver" -s tests/test_rare_loot.gd` -> `DONE fails=0` (12/12 PASS)
- Scratch verification `verify_m5_ui.gd` exercising Skill Trees UI, Cruiser Core/Graft slots, expanded Blueprint Catalog, Recursion Cube/Forge buttons, Alignment pricing, Bounty clearing, Weapon cycling, Surveyor/Salvager/Corsair Parley/Outlaw Piracy -> `DONE fails=0` (21/21 PASS). Note: during scratch testing with a Dictionary entry in `Game.module_mastery`, pre-existing `scripts/player/ascii_sub.gd` -> `scripts/fitting/skill_trees.gd:471` logs `Invalid call. Nonexistent 'int' constructor` when `ascii_sub.gd` forwards `Game.module_mastery` directly instead of level ints; our UI scripts sanitize via `_mastery_levels()`.
