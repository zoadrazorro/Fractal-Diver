# CHECKPOINT 16 — Bestiary Forger (M5 Complete Bestiary & Mindvirus)

Timestamp: `2026-12-05 18:22:15`
Authority: GDD §7.3, §16.1–16.3, §19.1, §20

## Summary of Changes

1. **`scripts/creatures/enemy_base.gd`** (edited)
   - Added **Mindvirus enchantment** (`MINDVIRUS_MAGENTA := Color("#ff2e88")`, `MINDVIRUS_GLYPHS := ["¿", "¤", "§"]`):
     - `mindvirus_chance(tier)` uses `WorldLawsScript.mindvirus_chance(tier)` (`max(0.0, 0.03 * (k - 2 + c))`) and scales `3x` under `mindvirus_bloom` (`mindvirus_mult`) or `1.0` under `the_infection` (`all_mindvirus`).
     - `is_mindvirus_innate()` hook for naturally infected species.
     - `_draw_mindvirus_overlay(e)` renders magenta `#ff2e88` jittering fractal vectors, branching glitch lines, and `¿¤§` glyph static.
     - `_apply_mindvirus_hit` / `_damage_sub_resolved` / `_damage_sub` / `_step_projectiles` pass `"mindvirus"` to `sub.take_damage` (unless `_is_sub_mindvirus_immune()` is active), and respect Neural Firewall (`neural_firewall` module / `try_neural_firewall` with `FIREWALL_COOLDOWN_MS := 300000`) to preserve 1 structure once per cooldown.
   - Added kill tracking & loot hooks in `_record_kill_and_loot`:
     - Calls `Game.record_bestiary(eid, false, true)` when available using `enemy_id_for_entity(e)`.
     - Grants `mindvirus_spores` (`_grant_mindvirus_spores`) on Mindvirus kills and `voidic_gas` (`_grant_voidic_gas`) / `_drop_special_loot` / `spawn_artifact` on minibosses & bosses (`is_miniboss_entity`, `is_boss_entity`).
   - Kept Contract D 3-arg `damage_area(at, radius, amount)` signature (for existing subclasses like `hilbert_eel.gd`) and added `damage_area_typed(at, radius, amount, dmg_type)` + `_effective_damage(...)`.

2. **`scripts/creatures/tier3_fauna.gd`** (created, extends `EnemyBase`)
   - Cycles Bestiary **#7 Dragon-Curve Squid** (`"dragon_curve_squid"` — folded frontal shield, Kinetic-weak, Thermal boiling `ink_clouds`), **#8 Menger Urchin** (`"menger_urchin"` — rotating Menger hole spine volleys, Resonance-weak, Kinetic/Thermal-resistant), **#9 Julia Anglerfish** (`"julia_anglerfish"` — stealthed ambush with crystal-mimic Julia lure, optional real crystal drop), and **#10 Mindvirus Lamprey** (`"mindvirus_lamprey"` — innate `mindvirus = true`, hull latch draining Engine Charge and passing `"mindvirus"` hull damage, shaken off by boost speed or stun).

3. **`scripts/creatures/tier4_fauna.gd`** (created, extends `EnemyBase`)
   - Cycles Bestiary **#11 Lorenz Shoal** (`"lorenz_shoal"` — Lorenz strange-attractor butterfly motion with chaotic dodge vs single-target fire, vulnerable to AoE/Resonance/stun), **#12 Penrose Crab** (`"penrose_crab"` — +20% all resist +10% adaptive stack per damage type used, Entropic pierces half, Ionic bonus), and **#13 Fractal Barracuda** (`"fractal_barracuda"` — encircling pack-hunter bands of 5–9 darting in sequence, Ionic/AoE weak).

4. **`scripts/creatures/tier3_4_minibosses.gd`** (created, extends `EnemyBase`)
   - Spawns Minibosses **#15 Weierstrass Hammerhead** (`"weierstrass_hammerhead"` — nowhere-differentiable twitching dash locked into a straight window by `anchor_lock` / `stun_area` / `"anchor"` / `"harpoon"`), **#16 Peano Hydra** (`"peano_hydra"` — 3 heads alternating Ionic/Thermal breath; severed `"stump"` regrows into 2 heads after `3.0 s` unless seared via Thermal/blast via `cauterize_stump`; core exposed once 3 stumps cauterized), and **#17 Collatz Cuttlefish** (`"collatz_cuttlefish"` — `3n+1` state machine flipping size/stealth/resistances between odd/even/`n=1` vulnerable with live `n=<val> [MODE]` HUD readout).

5. **`scripts/creatures/deep_bosses.gd`** (created, extends `EnemyBase`)
   - Implements **#18 Mandelbrot Leviathan** (`"mandelbrot_leviathan"` — Tier III+ roaming cardioid-and-bulb boss with breakaway `"mandelbrot_bulb"` minions, velocity-safe fractal pull, Dive-Heal below 35% HP interrupted by `anchor_lock`/`stun_area`, and Artifact + crystal loot) and **#19 Voidwhale Matriarch & Pod** (`"voidwhale_matriarch"` + `"voidwhale_calf"` — Tier V neutral pod with `nearest_blowhole` and `siphon_blowhole` for Voidic Gas extraction; over-siphoning/attacking enrages the pod into inverted void-violet vectors + black Julia core, Entropic sonar booms & `gravity_wells`, dropping Voidic Gas, Voidic blueprints, and Tier V Artifacts).

6. **`scripts/creatures/descent_cryptids.gd`** (edited)
   - Added Tier II–V Descent Cryptids from GDD §16.3:
     - `"lacuna_eel"` (Tier II): wall-spiraling eel (`_step_lacuna_eel`) with sonar-chirp telegraph before inward lunge.
     - `"mirror_mites"` / `"mirror_mite"` (Tier III): chiral pair with `pair_id`; killing one starts a `1.0 s` (`partner_dead_t`) countdown on its partner before `_split_mirror_mite`, prevented if both are killed within 1 s.
     - `"null_moth"` (Tier IV): shrouded in depth fog (`vis = 0.04`) until within lamp radius or outlined via `reveal_sonar(3.5)` (`sonar_outline_t`).

## Verification

- Headless SceneTree script (`verify_bestiary.gd`) with `Game`, `Depth`, `Palette`, `Audio` autoloads loaded all 12 creature scripts, exercised `spawn_near`, `nearest`, `damage_area`, `damage_area_typed`, `stun_area`, Mindvirus frequency/bloom/Firewall/immunity/spores, Peano Hydra stump cauterization, Collatz `3n+1` flip, Weierstrass `anchor_lock`, Mandelbrot Leviathan bulbs, Voidwhale blowhole siphon/enrage/blueprint+artifact drop, and Tier II–V Descent Cryptids: **`DONE fails=0`**, `exit=0`.
- `timeout 15 $GODOT --headless --path "$PROJ" -s tests/test_m3_slice.gd`: **`PASS: M3 Sprint A+B+C full integration verified...`**, `exit=0`.
- `timeout 15 $GODOT --headless --path "$PROJ" -s tests/test_descent_boss.gd`: **`DONE fails=0`**, `exit=0`.
