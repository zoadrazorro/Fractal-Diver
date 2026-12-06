# CHECKPOINT 19 — Expedition Quartermaster (89 Lore Archive Chips, 100-Figure Reliquary, ALEPH-NULL, Singularity Drive & NG+)

**Date**: 2026-12-05 18:45:23  
**GDD Authority**: §18.2, §19.1–19.5, §24

## Implemented Changes

1. **Created `scripts/world/lore_reliquary.gd` (`class_name LoreReliquary extends RefCounted`)**:
   - `LORE_CHIPS`: **89 Lore Archive chips** (`"lore_01"`..`"lore_89"`, `index` `1..89`, `tier` `1..6` where `6` = Seed):
     - `13` Tier I (`fib`, syllable cadence `1-1-2-3-5-8`) — *Part I: The Sinking of the First Survey Vessel*
     - `13` Tier II (`pi_ku`, syllable cadence `3-1-4-1-5-9`) — *Part II: The Discovery of the Reef-Mind*
     - `21` Tier III (`golden`, 4-line paired Golden Couplets) — *Part III: First Contact with the Diver Below*
     - `21` Tier IV (`sestina`, 6-line stanzas rotating end-words via the exact `6 1 5 2 4 3` spiral permutation across 3 cycles + 3 envois) — *Part IV: The Turning of the Tides & Mindvirus*
     - `13` Tier V (`mirror`, line-palindromic stanzas) — *Part V: What Waits at 10,000 m*
     - `8` Seed (`ouroboros`, circular opening == closing line) — *Part VI: Why You Are Still Diving*
   - `CRYPTIC_FIGURES`: **100 Cryptic Figures** mapped to the `10x10` Reliquary Cabinet (`index` `0..99`, `row` `0..9`, `col` `0..9`):
     - `55` `"abyss"` (11 per tier I..V with deterministic `sublevel` & `landmark` affinity)
     - `21` `"artifact"` (with `stratum_affinity` & `modifier_affinity`)
     - `13` `"bestiary"` (linked to creature scan/kill milestones across `#1`–`#19`)
     - `8` `"riddle"` (`silent_kraken`, `low2_no_armor`, `clean_siphon`, `perfect_lock_streak`, `sonar_echo_riddle`, `desperation_redline`, `hull_glyph_cipher`, `zero_cargo_deep`)
     - `3` `"seed"` (inside The Seed 10,000 m arena: `approach`, `echo_mirror`, `victory`)
   - Helpers: `get_lore(idx_or_id)`, `get_figure(idx_or_id)`, `check_riddle_unlocks(game_state) -> Array[String]`.

2. **Created `data/modules/singularity_drive.tres`**:
   - Core Bay module resource (`id = "singularity_drive"`, `slot = "core"`, `stack_group = "core_singularity"`, `tree = "wildcard"`, `mod_type = "core_singularity"`, `pg = 0.0`, `logic = 0.0`, `rating = 6`), validated cleanly in `ModuleDef` and `Fitting`.

3. **Updated `scripts/autoload/game_state.gd`**:
   - Added persistent meta fields (preserved across `start_ng_plus()`, cleared in `reset_new_game()`):
     - `collected_figures`, `unlocked_lore`, `seed_defeated`, `seed_defeated_count`, `aleph_clears`, `has_aleph_skin`, `bestiary_riddle_flags`
   - Added transient drive state & property aliases:
     - `singularity_spool_remaining_s`, `singularity_cd_remaining_s` (decremented in `_process(delta)`), `pending_tier_warp`
     - `world_tier` / `world_sublevel` aliases forwarding to `current_tier` / `current_sublevel`; `aleph_skin` / `aleph_cleared` properties; `is_in_artifact()` alias
   - Added signals: `figure_collected`, `lore_unlocked`, `ng_plus_started`, `singularity_warped`.
   - Added methods:
     - `collect_figure(fid, silent)`, `collect_figure_by_category(category, tier, rng_seed)`, `unlock_lore(lid, silent)`, `unlock_next_lore_for_tier(tier)`, `figure_count()`, `lore_count()`, `is_aleph_unlocked()`, `aleph_title()`, `evaluate_riddle_unlocks()`
     - `complete_seed_boss()`, `complete_aleph_run()`, `start_ng_plus()`, `mineral_order()`, `mineral_display_name(id)`, `cycle_mindvirus_chance(tier)`
     - `has_singularity_drive()`, `can_singularity_warp()`, `singularity_warp_to_tier(target_tier)`, `singularity_warp_to_artifact(art_idx)`
   - Preserved `persist_enabled = false` guard for `-s`/`--script` runs and backward-compatible `save_slot`/`load_slot` defaults for all new fields.

## Verification

- `Godot_v4.7.2-stable_linux.x86_64 --headless --check-only -s scripts/world/lore_reliquary.gd` -> exit `0`
- `Godot_v4.7.2-stable_linux.x86_64 --headless --check-only -s scripts/autoload/game_state.gd` -> exit `0`
- Scratch verification `verify_quartermaster.gd` (`SceneTree` headless) -> `VERIFY DONE fails=0` (40/40 checks PASS)
- `tests/test_m5_depth.gd` -> `DONE fails=0`
- `tests/test_m4_artifacts.gd` -> `DONE fails=0`
- `tests/test_rare_loot.gd` -> `DONE fails=0`
- `tests/test_pilot_stats.gd` -> `DONE fails=0`
