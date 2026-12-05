# Fractal Diver — M3 Inter-Agent Contracts (Sprints A, B, C)

All 8 agents MUST adhere strictly to these shared interfaces so parallel work integrates with zero file conflicts.

## 1. File Ownership for Parallel Sprint A + B + C
- `abyss-architect`: `scripts/world/trench_markers.gd`, `scripts/autoload/depth.gd` (only adding helper `next_biome()`)
- `descent-director`: `scripts/descent/descent_mode.gd`, `scripts/descent/descent_shelves.gd`, `tests/test_m3_slice.gd` (DO NOT edit `main.gd` until Wave 2 integration!)
- `bestiary-forger`: `scripts/creatures/enemy_base.gd`, `scripts/creatures/sierpinski_ray.gd`, `scripts/creatures/menger_cube.gd`, `scripts/creatures/julia_angler.gd`, `scripts/creatures/cantor_jelly.gd`, `scripts/creatures/hilbert_eel.gd`, `scripts/creatures/descent_cryptids.gd`
- `hull-smith`: `scripts/fitting/hull_def.gd`, `scripts/fitting/module_def.gd`, `scripts/fitting/fitting.gd`, `scripts/player/ascii_sub.gd`
- `arsenal-engineer`: `scripts/world/deposits.gd`, `scripts/player/phase_lock.gd`, `scripts/player/weapons.gd`, `scripts/player/pilotfish.gd`
- `expedition-quartermaster`: `scripts/economy/mineral_db.gd`, `scripts/autoload/game_state.gd`, `scripts/world/station.gd`
- `terminal-ui`: `scripts/ui/depth_meter.gd`, `scripts/ui/minimap.gd`, `scripts/ui/dock_screen.gd`, `scripts/ui/fitting_screen.gd`, `data/zone_titles.gd`
- `chiptune-composer`: `tools/audio/gen_audio.py`, `audio/music/cantor_drop.wav`, `audio/music/descent_rush.wav`, `audio/sfx/trench_dive.wav`, `audio/sfx/up_current.wav`, `audio/sfx/laser_pulse.wav`, `audio/sfx/crystal_drop.wav`, `scripts/autoload/audio.gd`

## 2. Shared Data & API Contracts

### A. Trench & Sublevel Transitions (`abyss-architect` ↔ `descent-director` ↔ `terminal-ui`)
- `TrenchMarkers` (`scripts/world/trench_markers.gd`, `extends Node2D`):
  - Property `var sub: Node2D`
  - Method `nearest_portal(world_pos: Vector2) -> Dictionary`: returns `{kind: "dive"|"great"|"up", pos: Vector2, dist_m: float, data: Dictionary}` if within entry radius (`65 m` for Dive/Great trench mouth, `42 m` for Up-current), else `{}`.
  - Method `nearest_any_trench(world_pos: Vector2) -> Dictionary`: returns `{kind: String, pos: Vector2, dist_m: float}` for HUD pointer.
  - Method `prompt(world_pos: Vector2) -> String`: returns `[Q] DIVE TRENCH`, `[Q] ENTER GREAT TRENCH`, `[E] RIDE UP-CURRENT`, or `DIVE LOCKED: NO TRENCH`.
- `Depth`:
  - Existing: `set_sublevel(t: int, s: int, rebuild_world := true)`, `current_tier`, `current_sublevel`, `biome`
  - Add: `func next_biome() -> BiomeDefScript` (returns next sublevel's biome or `biome` if at end).

### B. Multi-Mineral Economy (`expedition-quartermaster` ↔ `arsenal-engineer` ↔ `terminal-ui`)
- `MineralDB` (`scripts/economy/mineral_db.gd`, `class_name MineralDB`):
  - IDs: `"primeite"`, `"fibonite"`, `"eulerium"`, `"mandelbrite"`, `"zetacite"` (tiers 1..5, base prices `[4, 11, 30, 80, 210]`).
  - `static func tier_for(id: String) -> int`, `static func name_for(id: String) -> String`, `static func value_for(id: String, tier: int) -> int`, `static func color_for(id: String) -> Color`, `static func pick_for_sublevel(rng: RandomNumberGenerator, tier: int, sublevel: int) -> String`.
- `Game` (`scripts/autoload/game_state.gd`):
  - Existing `cargo_ore: int` remains total carried ore count (kept in sync with `cargo_minerals`).
  - Add `var cargo_minerals := {"primeite": 0, "fibonite": 0, "eulerium": 0, "mandelbrite": 0, "zetacite": 0}`
  - Add `var data_crystals := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}`
  - Add `var equipped_weapon := "dart"` (`"dart"` or `"pulse_laser"`), `var hull_id := "diver_mk1"`, `var fitted_modules: Array[String] = []`
  - Add `func add_mineral(id: String, amount: int) -> void` (calls `add_ore` logic internally so `cargo_changed` & `stats.ore_mined` stay accurate).
  - Add `func add_crystal(tier: int, count: int = 1) -> void`
  - Add `var descent_active := false` (true while inside Descent mode so normal disc movement/collisions pause cleanly).

### C. Submarine Charge, Desperation & Fitting (`hull-smith` ↔ `arsenal-engineer` ↔ `terminal-ui`)
- `ascii_sub.gd`:
  - Add `var max_charge := 100.0`, `var charge := 100.0`, `var charge_regen := 16.0`
  - Add `var hull_rating := 1` (adjusted by fitted `pressure_bulkhead` / hull tier)
  - Add `func charge_ratio() -> float`, `func consume_charge(amt: float) -> bool`, `func desperation_mult() -> float` (`1.0` above `50%` charge, ramping smoothly up to `1.85` as charge nears `0%`).
  - Pressure tick in `_process`: if `Depth.current_tier > hull_rating + 1`, deal crush damage (`1.5%` structure/s at `+2`, `5%` at `+3+`, per GDD §4.3).
  - Respect `Game.descent_active`: skip disc movement/collision while Descent controller owns sub motion.
- `Fitting` (`scripts/fitting/fitting.gd`, `class_name Fitting`):
  - Validates PG / Logic / Charge budgets for `HullDef` + `ModuleDef` array and computes stat totals (`shield_mult`, `speed_mult`, `pressure_bonus`, `weapon_damage_mult`).

### D. Bestiary & Cryptids (`bestiary-forger` ↔ `arsenal-engineer` ↔ `descent-director`)
- Every disc enemy manager (`krill_swarm.gd`, `sierpinski_ray.gd`, `menger_cube.gd`, `julia_angler.gd`, `cantor_jelly.gd`, `hilbert_eel.gd`) exposes:
  - `var sub: Node2D`
  - `func nearest(at: Vector2, max_dist: float) -> Dictionary` (returns `{pos: Vector2, hp: float, hit: float, ...}` or `{}`)
  - `func damage_area(at: Vector2, radius: float, amount: float) -> int`
  - `func spawn_near(center: Vector2, n: int) -> void`
- `weapons.gd` and `pilotfish.gd` support `var enemy_nodes: Array[Node2D] = []` (falling back to `[krill]` if `enemy_nodes` is empty so existing M2 code never breaks!).
- `DescentCryptids` (`scripts/creatures/descent_cryptids.gd`, `extends Node2D`):
  - `func reset() -> void`
  - `func step_descent(delta: float, sub_local: Vector2, dive_speed: float, tier: int, fog_len: float, deep_col: Color) -> float` (returns drag slowdown / bite damage applied).
  - `func damage_local(pos: Vector2, radius: float, amount: float) -> int`
  - `func pop_survivors() -> int`

### E. Descent Mode (`descent-director` ↔ `terminal-ui` ↔ `chiptune-composer`)
- `DescentMode` (`scripts/descent/descent_mode.gd`, `extends Node2D`):
  - `signal descent_finished(target_tier: int, target_sublevel: int, lane: int, survivors: int, clean: bool)`
  - `signal descent_aborted`
  - `func start_descent(portal: Dictionary, from_tier: int, from_sublevel: int) -> void`
  - `var active := false`, `var progress := 0.0` (`0..1`), `var lane := 1` (`0=left, 1=center, 2=right`), `var speed_ratio := 1.0`, `var clean := true`

### F. Audio (`chiptune-composer` ↔ all)
- `Audio.set_music_state(state)` supports `"explore"`, `"dock"`, `"cantor_drop"`, `"descent"`, `"silent"`.
- New SFX IDs: `"trench_dive"`, `"up_current"`, `"laser_pulse"`, `"crystal_drop"`.
