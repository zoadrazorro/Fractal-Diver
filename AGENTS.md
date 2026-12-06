# Fractal Diver: Agent Guide

A tiny pilot in a subatomic submarine dives into an endlessly zooming oceanic fractal. Godot 4.7 (GL Compatibility renderer), GDScript only. The design document is `GDD.md`, and it is the source of truth for game design. The roadmap is in §23.

## Current state (2026-12-05)

Every roadmap milestone (GDD §23, M1–M7) is built, and M2–M7 each have a checked-in test. **The human playtest gate (GDD §23.2) still has not passed.** M3.2–M7 were built by an agent swarm on 2026-12-05 in one afternoon (commits `2ce8b62`..`7ad2334`; per-agent logs in `docs/steps/`), so most of it has never been played by a person.

- **M1, Look & Feel:** done.
- **M2, First Expedition (GDD §23.1):** the loop is built and playable.
  1. Leave Station Primus.
  2. Use sonar to find a deposit.
  3. Phase-Lock mine it; Koch Krill and the Bayesian Barracuda come *after* the lock.
  4. Get home with the cargo.
  5. Choose between the Lattice Drill Mk II and the Pilotfish drone.
  6. The Tide turns, and the player flies the route again.

  **Gate status:** the only human pass (`docs/playtests/2026-12-05_m2_gate.md`) **failed**: 1 of 5 locks completed, the upgrade was never bought, and about 88% of income came from killing krill. The loop was retuned afterwards. GDD §23 marks M2 ✅ on the strength of `tests/test_m2_gate_bot.gd` and `tools/playtest/lock_bot.gd`, but a bot can't answer the §23.2 questions, which are about what a player recognises and feels.
- **M3, Widen the loop (M3.2):** Dive Trenches, the Descent and the Cantor Drop biome; 5 minerals and Data Crystals; full fitting (PG, Logic, Engine Charge, Desperation Curve); Dart, Pulse Laser and Sonic weapons; enemies 1–6 with Champion and Named Unique variants; Standard to Rare loot with Salvage Find, 2-socket crafting and the Upgrade Bench; pilot level, XP and 4 attributes (`pilot_stats.gd`); the Great Trench **Depth Warden** miniboss.
- **M4, Artifact Dives:** 10 fractal families, 4 topologies, 16 run modifiers, Substations, Stratum and Jump Gates, Restore Beacons (`artifact_system.gd`, `artifact_layout.gd`, `artifact_controller.gd`). `artifact_dive_stub.gd` is no longer a stub: it still holds the shared data tables (services, modifiers) that the layout and dock read.
- **M5, Depth & Mastery:** Tiers II–V; Corvette, Frigate and Cruiser hulls with Core and Graft bays; 3×5 skill trees and module mastery (`skill_trees.gd`); 14 weapons and 4 drones; bestiary #7–19; Uniques, Sets and Theorems; Recursion Forge; Corsairs, Warlords, the Outlaw alignment and Mindvirus hull devour.
- **M6, Endgame:** #20 The Diver Below (3-phase Seed boss), NG+ / Recursion, 89 Lore Archive chips, 100 Cryptic Figures in the 10×10 Reliquary, the secret `ALEPH-NULL` run and its boss, and the Singularity Drive.
- **M7, Polish:** the `[M]` Abyss Atlas with charting rewards, the Bestiary Codex, `1–5` module hotkeys and `Ctrl+1–5` Overdrive toggles, CRT and accessibility toggles, endgame music and SFX.
- **Tier I extras:** a main menu with 3 save slots, Agent Vesper's Contract 00 tutorial, the station contract board (Honor Guard, VIP hub), Drifter NPCs, the Apollonian Grouper, Habitation Pods, the `[I]` inventory and Warp Home.

**Known issues:**
- **S is overloaded in the Fitting screen.** `fitting_view_skills` is checked before `menu_down`, so S toggles the skill trees instead of moving the cursor (the down arrow still works).
- **Gamepad gaps:** opening the Atlas (`M`) or Codex (`K`), Overdrive (`Ctrl`), the Fitting views (`C`/`P`/`S`/`R`) and the inventory artifact list (`A`) are keyboard-only, along with the numbered rows below.
- **Unverified visuals:** the M4–M7 screenshots show overlap the swarm's checkpoint missed. In `docs/screenshots/m4_m7/16_the_seed_diver_below.png` the boss covers its own phase banner and the player, and the Cruiser draws as a plain `XXXX` glyph grid.

**Next:** the roadmap has nothing left to add, so work is verification, tuning and bug fixes. Run the human §23.2 playtest on this build, covering both the bare M2 loop and the full build, and tune with its levers. Fix the known issues above. New features belong in the GDD roadmap first, not the code.

## Running

```bash
GODOT=~/Documents/Godot_v4.7.2-stable_linux.x86_64   # adjust to your install
$GODOT --path .                                       # play (main scene: scenes/main.tscn)
$GODOT --headless --path . --quit-after 120           # smoke test: parse + run 120 frames
```

The scene is assembled in code (`scripts/main.gd`), so `main.tscn` looks empty in the editor. That is expected. The main menu opens first; it is skipped under `--headless` or with `--skip-menu`.

**Controls** (keyboard / gamepad). Every binding is an action in `scripts/autoload/input_setup.gd`.
- **Flight:**
  - WASD/arrows or left stick to move, mouse or right stick to aim, Shift/LB to boost.
  - LMB/RT fires. Space/RMB/RB pings sonar.
  - F/X does Phase-Lock, docks, or hails a Drifter.
  - V/Y toggles Dart/Laser. C/R3 uses a Charge Cell. T/L3 warps home (10 s spool, cancelled by damage).
  - 1–5 use the module fitted in that slot (slot 1 falls back to a Charge Cell); Ctrl+1–5 toggles Overdrive on the slot.
  - At a trench: Q dives, E rides an up-current. In the Descent, Q plunges and E brakes.
  - In an Artifact Dive, B plants a Restore Beacon.
  - F1 skips the tutorial.
- **Panels:**
  - Tab/Back opens Fitting (read-only away from a dock). In it, P toggles the pilot sheet (1–4 spend attribute points, R respecs at a station), S toggles the skill trees, and C returns to fitting.
  - I/Start opens Inventory. There, U/Y uses an Analysis Ping and A toggles the stored-artifact list.
  - M opens the Abyss Atlas: wheel, Z, 1–3, +/− or LB/RB zoom; drag, arrows or d-pad pan; R/Y resets the view.
  - K opens the Reliquary / Codex (Reliquary, Lore Archive, Bestiary Codex, Singularity / NG+). 1–4 or left/right switch tabs.
  - Inside every menu: arrows/WASD/d-pad move, Enter/Space/A confirm, Esc/B go back, and 1–9 pick numbered rows.
- **Dock screen:**
  - Station tabs are SUMMARY, AGENTS, MARKET, BANK, FABRICATOR, HANGAR and VIP HUB. Pods have HANGAR and POD BAY. Left/right switches tabs.
  - On SUMMARY, 1/LB and 2/RB buy the M2 upgrade, and S saves.
  - On AGENTS, Space/Y accepts and T/B turns in.
  - On MARKET, U identifies stored items. On HANGAR, H cycles the hull.
  - On BANK, up/down picks the transfer size, 1/LB deposits and 2/RB withdraws. 3 and 4 move everything.
  - Station tabs are named by the `TAB_*` constants in `dock_screen.gd`. Don't compare `active_tab` to raw numbers.
  - Enter/A or F/X undocks. M saves and returns to the main menu.
- **Main menu:** N/Y starts a new game. Backspace/X erases a slot (press twice).
- **Debug:** H damages the hull, R repairs it.

**Input rules:**
- Never read raw `KEY_*` codes in gameplay or UI scripts. Add an action in `InputSetup` and use `is_action_pressed`.
- For numbered rows, use `InputSetup.choice_index(event)`.
- A button may sit in several actions when their contexts can't overlap. Every modal screen pauses the tree or sets `Game.docked`, and in-flight handlers ignore input then.
- Gamepad gap: numbered rows (market items, stored modules, comms options) still need a number key. Making them gamepad-friendly needs a cursor UI.

## Testing

There is no unit-test framework. Verify with headless `SceneTree` scripts and rendered frames.

**Checked-in regression tests.** Run them all before and after any sprint; every one should exit 0 and print `fails=0` (`test_world_laws` prints `failures: 0`). Leak warnings at exit are normal. Run each as `$GODOT --headless --path . -s tests/<name>.gd`, or all of them with `for t in tests/test_*.gd; do $GODOT --headless --path . -s $t >/dev/null 2>&1 || echo "FAIL $t"; done`. `test_world_laws` is the slow one (a few minutes).

| Test | Checks |
|---|---|
| `test_world_laws` | Tier/sublevel laws and disc navigability across 120 discs. |
| `test_m2_gate_bot` | Automated M2 pre-gate: landmarks persist across Tides, lock completion, Drill Mk II gap, Pilotfish escort. Not a substitute for the human §23.2 gate. |
| `test_m3_slice` | M3 integration: trenches, Descent, every enemy manager in `main.enemy_nodes`, fitting, minerals, audio. |
| `test_m4_artifacts` | Artifact Dives, modifiers, Jump Gates, Beacons, death rollback. |
| `test_m5_depth` | Hulls, skill trees, arsenal, deep bestiary, Mindvirus, alignment, Warbands. |
| `test_m6_endgame` | Lore and Figure counts, The Diver Below, NG+, ALEPH-NULL, Singularity Drive, and the endgame music switching. Prints `M6_GATE fails=0`. |
| `test_m7_polish` | Atlas, Codex, hotkeys, accessibility, endgame audio files. Prints `M7_GATE fails=0`. |
| `test_input_actions` | Sends key and joypad events through the input map and checks the HUD, Fitting, Inventory, Atlas, Reliquary and dock react. |
| `test_krill_noise` | Post-lock krill swarms and the Bayesian Barracuda. |
| `test_descent_boss` | The Depth Warden blocks and then allows the Great Trench breach. |
| `test_pilot_stats` | Attributes, respec, abyssal resist, derived sheet. |
| `test_rare_loot` | Named Uniques, guaranteed drops, the Upgrade Bench. |
| `test_sonic_weapon` | Sonic stun, stunlock, Descent latch break. |
| `test_audio_sfx` | Ambient and turbine SFX, dock fade-out. |
| `test_ui_scroll` | Mouse-wheel scroll zones in Fitting and comms. |
| `test_ui_text` | `UiText` wrapping, shrinking and clipping. |
| `test_station_contracts` | Every station's own 6-agent roster, that each objective can be finished on its tier (checked against the enemy managers' real spawn tiers), contract event matching, and the upgrade of pre-2026-12-05 saved rosters. |

Make a failed check count, never `quit(1)` mid-frame: `quit()` only takes effect at the end of the frame, so a later `quit(0)` overwrites it. Count failures and finish with `quit(0 if fails == 0 else 1)`.

Throwaway checks go in the scratchpad. When one guards something worth keeping, promote it into `tests/`.

**Scripted runs never write player data.** Any `-s`/`--script` launch, or a `--no-persist` user arg, sets `Game.persist_enabled = false`, so no save slots are written or deleted and no expedition logs are written. Keep it that way: a render that docks through `main._on_dock()` once overwrote a real `exp_001.json`.

**Screenshot suite:** `$GODOT --path . -s tools/screenshots/capture_suite.gd [-- --out=/abs/dir]`.
- Needs a display. It takes about two minutes and writes 22 PNGs plus `00_contact_sheet.png` to `docs/screenshots/`.
- It stages each feature through real code paths: menu, title card, sonar, krill, Phase-Lock, bestiary, Grouper, comms, fitting, inventory, trench, Descent, three biomes, and the dock tabs.
- Biome shots use `scenic_spot()`, which picks reef-framed open water from `Depth.density_at`.
- Rerun it after visual changes and compare the contact sheet.
- `tools/screenshots/capture_m4_m7_suite.gd` stages M4–M7 features (artifacts, substations, hulls, deep fauna and bosses, Atlas, Reliquary, ALEPH-NULL) into 18 PNGs plus a contact sheet in `docs/screenshots/m4_m7/`.
- `tools/screenshots/capture_hulls.gd` parks each of the 5 hulls in open water of its tier and writes one PNG each plus a contact sheet to `docs/screenshots/hulls/`.
- `tools/screenshots/capture_biomes.gd` takes one shot per biome (all 11) into `docs/screenshots/biomes/`, with the sub parked on a channel centreline and its hull overlap checked to be 0. Use it after biome, palette or surface changes.

- **Logic tests:** write a script that `extends SceneTree`, run it with `$GODOT --headless --path . -s path/to/test.gd`, and `print` the results.
  - Autoloads are **not ready in `_init`**. Instantiate `res://scenes/main.tscn` on the first `_process` frame, and reach autoloads with `root.get_node("Game")` / `root.get_node("Depth")`.
  - In a `SceneTree` script, `_process` must be declared `-> bool`.
- **Visual checks:** `$GODOT --path . -s test.gd --write-movie out/frame_.png --fixed-fps 30 --quit-after N` writes PNG frames. Movie Maker is slow, so it is not a measure of real frame rate.
- Put throwaway test scripts and frames outside the repo.
- After changing reef, collision, or shader math, compare a rendered frame against the CPU collision map (`Depth.density_at` vs. the drawn pixels). Away from reef edges they should agree on about 100% of samples. CRT curvature causes small mismatches right at edges.

## Architecture

**Render stack, bottom to top:**
1. **Pixel abyss:** a SubViewport at 1/4 resolution, nearest filtering, Bayer-dithered to the palette. Shader: `shaders/abyss.gdshader`.
2. **Vector layer:** creatures (krill, the bestiary, minibosses and bosses, NPC Divers, Corsairs and Warlords), drones, ribbons, deposits, loot drops, the station, Habitation Pods, trench markers and Artifact Dive structures (Substations, gates, beacons), drawn with `_draw` and usually additive blending.
3. **ASCII layer:** the sub (glyph grid on a filled vector backing), bubbles and sonar.
4. **UI CanvasLayer:**
   - HUD (`depth_meter.gd`), radar (`minimap.gd`) and the Phase-Lock panel.
   - The dock screen, fitting screen, inventory, NPC comms and the Contract 00 panel.
   - The Abyss Atlas (`atlas_screen.gd`) and the Reliquary / Codex (`reliquary_archive_screen.gd`). Both pause the tree while open.
   - The main menu and title cards.
5. **CRT post pass:** `shaders/crt.gdshader`.

**Autoloads:**
- `InputSetup`: builds the input map in code. Add new actions there, not in `project.godot`.
- `Palette`: the colour constants and the monospace font. Use only these colours.
- `Game` (`scripts/autoload/game_state.gd`) holds most of the game state:
  - World seed, Tide, and the current `DiscLayout` and `ChannelNet`.
  - Bank and wallet Qbits, multi-mineral cargo, Data Crystals and consumables.
  - Hull, fitted and stored modules, and the equipped weapon.
  - The M2 upgrade, contracts and standing.
  - Pilot level, attributes, skill ranks and module mastery; alignment, grudges and Warlords.
  - Artifact Dive state (`active_artifact`, `in_artifact()`), charting, lore, Cryptic Figures, NG+ cycle and the Singularity Drive.
  - Display and accessibility settings (CRT, screen shake, high-contrast HUD), saved per slot.
  - Expedition stats, route memory, JSON logs (`user://expeditions/`) and save slots (`user://saves/slot_N.json`).
- `Depth`:
  - Zoom and depth state, with `current_tier`, `current_sublevel` and the active `BiomeDef`.
  - `set_sublevel()`, `apply_external_biome()` for Artifact Dive strata, plus the field queries `density_at`, `flow_at`, `view_rect` and `bloom`.
- `Audio`: chiptune music states and SFX. `set_music_state()` accepts any key of `MUSIC_FILES` (`explore`, `dock`, `cantor_drop`, `descent`, `seed_boss`, `aleph_null`) or `silent`. Open-water music follows `_ambient_state_for_biome()`, so disc changes keep `aleph_null` for every ALEPH-NULL stratum and `seed_boss` in the Seed arena until the boss falls. Add a track to `MUSIC_FILES`, not to a separate list. The audio files come from `tools/audio/gen_audio.py`.

**Code map:**
- `scripts/world/`: the field twin, world laws, discs, channels, biomes, deposits, the station, pods, trenches and loot drops.
  - Artifact Dives: `artifact_system.gd` (families, modifiers, keys), `artifact_layout.gd` (strata), `artifact_controller.gd` (runtime), `aleph_null_run.gd` (the secret run).
  - `lore_reliquary.gd`: the 89 lore chips and 100 Cryptic Figures.
- `scripts/creatures/`: `enemy_base.gd` plus one manager per enemy, NPC Divers and Descent Cryptids. Every manager is listed in `main.enemy_nodes`, which weapons and the Pilotfish target.
  - Tiers III–IV: `tier3_fauna.gd`, `tier4_fauna.gd`, `tier3_4_minibosses.gd`. Bosses: `deep_bosses.gd`, `the_diver_below.gd` (the Seed), `aleph_boss.gd`.
- `scripts/descent/`: the Descent shoot-'em-up.
- `scripts/fitting/`: `HullDef`, `ModuleDef`, `Fitting`, `PilotStats` and `SkillTrees`.
  - Hull and module data are `Resource` files, one per id, in `data/hulls/` and `data/modules/`. Add a hull or module by adding a `.tres`; its `id` field is the lookup key.
  - The script defaults are deliberately 0 or empty, so every real value lives in the data file.
  - `get_hull` / `get_module` return copies.
- `scripts/economy/`: `MineralDB` and `LootGen`.
- `scripts/quests/`: agents and contracts. `contract_db.gd` holds Primus's agents and builds every chain; `data/station_agents.gd` holds the Fibonacci, Euler, Mandel and Riemann rosters, each tier's objective profile, and their glyph portraits.
  - Contract progress comes from `AgentSystem.record_event(type, amt, set_max, subject)`. A contract with a `subject` (mineral id, enemy id) only advances on matching events. When adding an objective type, emit it from the gameplay code and add it to `KNOWN_TYPES` in `test_station_contracts`.
  - Changing saved roster content means bumping `ContractDB.ROSTER_VERSION`; `AgentSystem._upgrade_roster` rebuilds older rosters and keeps progress slot by slot.
- `scripts/player/`: the sub, weapons, Phase-Lock, sonar and Pilotfish.
- `scripts/ui/`: screens and the HUD.

**Wiring and docs:**
- The swarm's file ownership and API contracts are in `docs/M3_CONTRACTS.md` and `docs/SWARM_ORCHESTRATION.md`.
- Per-agent checkpoint logs are in `docs/steps/`.
- Session recaps are `SESSIONSUMMARY.md` (2026-12-04) and `SUMMARY2.md` (2026-12-05, morning). The afternoon M3.2–M7 work is recorded only in the `docs/steps/CHECKPOINT*` logs and commit messages.

**Wiring:** nodes are wired by `main.gd` through `set("sub", …)`. Gameplay nodes report stats with `Game.note(key)` and `Game.note_damage(amount, source)`.

**World space:**
- Pixels, with the origin at the map centre ("the Eye"). `AbyssField.PX_PER_M = 18`.
- Field space: 1 unit = 540 px = 30 m.
- The map is the **Abyss Disc**: radius 1500 m, rim glued to its antipode (a real projective plane). Crossing the rim mirrors the tangential velocity and flips `chirality`.
- Every tier and sublevel is its own disc. `WorldLaws`, `DiscLayout`, `ChannelNet` and `BiomeDef` build it deterministically from the seed. Moving between discs (Dive Trench, Descent, Up-current) goes through `Depth.set_sublevel()`.

## Invariants (break these and you get invisible walls)

1. **`shaders/flow.gdshaderinc` and `scripts/world/abyss_field.gd` are twins.** The shader draws the reef; the GDScript copy drives collision, currents and deposit placement. Any change to one must be mirrored exactly in the other.
2. **No float hashes in anything that defines the reef.** Lattice noise uses the integer hash (`fd_ihash` / `AbyssField.ihash`), which is bit-identical on CPU and GPU. Float hashes in 32-bit GPU precision drift, so the drawn reef stops matching the collision reef.
3. **Per-octave offsets are computed on the CPU** (`AbyssField.octave_offsets`) and uploaded each frame as the `fd_oct_off` uniform. Don't hash them in the shader.
4. **Seed and Tide reach the field only as small keys** (`Game.seed_key()` / `Game.tide_key()`, range 0–10), never as raw large numbers.
5. **Collision threshold equals the drawn edge** (`Depth.reef_threshold`). Hull probes (`ascii_sub.gd` `HULL_PROBES`) must match the silhouette drawn in `_draw_backing`.
   - Collision follows a **no-deeper rule**. A move or turn is accepted only if it doesn't increase total probe overlap; blocked moves slide along the wall.
   - Always measure overlap fresh each frame. The reef breathes, so a cached overlap goes stale and traps the sub.
   - The **squeeze assist** shrinks the collision hull while the player pushes without moving, so the sub can never be wedged.
   - Don't replace this with a push-out-only solver. That is what caused wedging.
6. **Reef interiors render in the biome's reef ramp (steps 2–3) and open water in its water ramp (steps 0–1).** Never let a reef interior dither down to water colours; the shader clamps reef `v` to at least 0.47.
   - Biome surface styles (`surface_style`, `julia_amt`, `caustics` in `abyss.gdshader`) are cosmetic and need no CPU twin. `fd_cell_mix` and the coarse-octave rect/hex weighting are part of the field and do.
   - Biome currents (`AbyssField.biome_current`, gyre/shear) are CPU-only gameplay. They are added in `flow_disc`, never in `flow`, because the shader's `fd_flow` warps the reef.
7. **Carving must be applied identically on both sides.**
   - **Coves:** `Game.coves` feeds the `clear_pts`/`clear_amp` uniforms, with `Game.cove_clearing` on the CPU.
   - **Channels:** the `ChannelNet` distance field is uploaded as `channel_tex`, with `Game.channels.carve_field` on the CPU.
   - Coves clear space around the station and deposits. The channel field also stamps the basins for trenches and pods.
   - `channel_net.gd` `verify_navigability` and `tests/test_world_laws.gd` guard reachability.
8. **The zoom is log-periodic octave sliding,** indexed by the absolute octave `n = z_floor + i`. Keep it seamless: anything per-octave must be a function of `n` and `k`, not of screen position.

## Conventions

- **UI text:** `draw_string` never wraps or clips, so long values (module names, damage logs, dialogue) run past panel edges. Draw any text that isn't a short fixed label with `UiText` (`scripts/ui/ui_text.gd`): `draw_wrapped` for prose and lists, `draw_fit` for one line that must stay one line (it shrinks, then ellipsizes). The dock's `_line` and `_add_button`, and the inventory's `_txt`, already do this. After layout changes, check screens with long content, not only the empty ones the screenshot suite shows.
- **GDScript:** static typing where it can be inferred, tabs for indentation, `##` doc comments on non-obvious functions. `wrap` is a GDScript built-in, so don't shadow it (hence `wrap_disc`).
- **Art direction (GDD §2):**
  - Palette only: navy, violet, teal, amber, foam.
  - Player and NPC subs are ASCII glyph grids on a vector backing.
  - Creatures are thin vector lines with amber fractal cores.
  - Zone entries get an ASCII-art all-caps title card (`data/zone_titles.gd`).
- **Design changes:** when gameplay changes, update the matching `GDD.md` section and keep section numbering consistent (the `###` numbers follow their `##` parent).
- **Commits:** don't commit unless asked. Commit `.uid` files; never commit `.godot/`.
