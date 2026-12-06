# FRACTAL DIVER — Game Design Document

```
█████ ████   ███   ████ █████  ███  █         ████  █████ █   █ █████ ████
█     █   █ █   █ █       █   █   █ █         █   █   █   █   █ █     █   █
████  ████  █████ █       █   █████ █         █   █   █   █   █ ████  ████
█     █  █  █   █ █       █   █   █ █         █   █   █    █ █  █     █  █
█     █   █ █   █  ████   █   █   █ █████     ████  █████   █   █████ █   █
```

| | |
|---|---|
| **Engine** | Godot 4.7, GDScript, GL Compatibility renderer |
| **Genre** | Top-down 2D semi-roguelite: exploration, mining, ship fitting and combat |
| **Camera** | Top-down; the world *zooms inward forever*, and depth **is** the zoom |
| **Status** | M1 is done. The M2 loop is playable, but its §23.2 playtest gate hasn't been run. M3 is mostly built, and some Tier I M4/M5 features came early: saves, contracts, Drifters and Habitation Pods. §23 has the per-milestone status. Anything not marked built is design. |
| **Doc version** | 0.2 (2026-12-05) |

Items marked **[PROPOSED]** are my own fill-ins where the design was open. Everything else comes from the creator's direction.

---

## Table of Contents
1. [Vision & Pillars](#1-vision--pillars)
2. [Art Direction](#2-art-direction)
3. [Core Gameplay Loop](#3-core-gameplay-loop)
4. [World Structure: The Oceanic Fractal Abyss](#4-world-structure-the-oceanic-fractal-abyss)
5. [Artifact Dives (Roguelite Runs)](#5-artifact-dives-roguelite-runs)
6. [Stations: Benthic Stations & Substations](#6-stations-benthic-stations--substations)
7. [Death, Persistence & Mindvirus](#7-death-persistence--mindvirus)
8. [Resources & Economy](#8-resources--economy)
9. [Mining: The Phase-Lock Minigame](#9-mining-the-phase-lock-minigame)
10. [Ship Fitting: Hulls, Slots & Constraints](#10-ship-fitting-hulls-slots--constraints)
11. [Hull Classes](#11-hull-classes)
12. [Weapons](#12-weapons)
13. [Modules](#13-modules)
14. [Loot, Affixes & Pilot Stats](#14-loot-affixes--pilot-stats-arpg-layer)
15. [Skill Trees & Module Mastery](#15-skill-trees--module-mastery)
16. [Bestiary: 20 Enemies](#16-bestiary-20-enemies)
17. [NPC Divers](#17-npc-divers)
18. [Final Boss & New Game+](#18-final-boss--new-game)
19. [Discovery & Secrets](#19-discovery--secrets)
20. [Scaling Laws (Tiers I → ∞)](#20-scaling-laws-tiers-i--)
21. [Controls & UI](#21-controls--ui)
22. [Technical Architecture](#22-technical-architecture)
23. [Roadmap](#23-roadmap)
24. [Open Questions](#24-open-questions)

---

## 1. Vision & Pillars

A tiny pilot in a **subatomic submarine** dives into an endless, living fractal ocean. The deeper you go, the stranger and more dangerous it gets, and the better the loot.

The game reads like a **vintage sonar terminal peering into infinity**. A crisp ASCII submarine cuts through razor-sharp vector creatures over a chunky, dithered fractal sea.

**Design pillars**
1. **Depth is difficulty.** Every metre down is harder and more rewarding. The zoom carries the story: you are literally going *into* the math.
2. **Fit your sub like a warship.** EVE-style slot fitting under power and logic budgets. Every module choice is a trade-off.
3. **Persistent ocean, roguelite pockets.** The Abyss is a fixed world you learn. Artifacts are random, high-stakes runs carved out of it.
4. **Mastery through use.** You get better at what you actually do. Weapons, armour and gadgets level up as you use them.
5. **Infinite recursion.** Beat the bottom and discover it's another top. NG+ continues forever under clean scaling laws.
6. **Radiant loot.** Diablo II-style random drops (affixes, sets, uniques, Theorems) on top of the fitting game (§14).
7. **Discovery is the reward.** Only the basics are explained. The story, the systems' depths and the 100 Cryptic Figures are found, never told (§19).

---

## 2. Art Direction

Three visual layers, each with its own mathematical language. Together they keep the player, enemies and terrain readable in a chaotic zooming world.

| Layer | Look | Used for | Built in M1 |
|---|---|---|---|
| **Pixel Fractal Abyss** | 1/4-resolution render, 4×4 Bayer ordered dither, strict palette | Terrain, reefs, deposits, ambient fractal filigree | ✅ `shaders/abyss.gdshader` |
| **Vector Life** | Antialiased glowing lines, additive blending, fractal-core sprites | Enemies, currents, projectiles, stations | ✅ ribbons, Nautilus |
| **ASCII Human Layer** | Monospace glyph grids, lighting-driven glyph density | Player subs, bubbles, sonar, HUD, title cards | ✅ sub, wake, sonar, HUD |

**Palette**, shared by every layer through the `Palette` autoload:

| Name | Hex | Role |
|---|---|---|
| Abyssal Navy | `#060b1f` | Background, open water |
| Deep Navy | `#0d1636` | Dither midtone |
| Deep Violet | `#24123f` | Reef shadow |
| Bruised Violet | `#3b1f5c` | Reef body (tinted per biome, §4.7) |
| Phosphor Teal | `#2de2c4` | Reef rims, currents, sub hull, friendly UI |
| Warning Amber | `#ffb000` | Enemy cores, weak points, the pilot, danger UI |
| Foam White | `#d8fff6` | Highlights, bubbles, crits |
| **Loot rarity colours** | blue `#4fb3ff` · yellow `#ffd23f` · green `#5dff7a` · orange `#ff8c1a` | Loot only: beams, names and borders (§14.2) |
| **Mindvirus Magenta** [PROPOSED] | `#ff2e88` | Reserved *only* for Mindvirus, so it always reads as "this will eat your hull" |
| **Voidic Black-Violet** [PROPOSED] | `#120018` + inverted outlines | Voidic Gas, Tier V and Voidic modules |

**Key rules**
- **Enemies = vector bodies on fractal cores.** The core is the weak point and is always amber. Limbs are drawn procedurally *outward* from the core's boundary.
- **Player subs = ASCII.** Glyph density follows lighting (`@#W%` on the lit side, `:.-` in shadow). Damage corrupts glyphs into `░▒▓?`. **Bigger hulls are literally bigger glyph grids** (see §11).
- **Every sub sits on a vector backing**: a filled hull silhouette (body, sail, keel) built from its glyph grid. It has a dorsal light band, a teal outline and a soft halo, so the ASCII reads as a solid object over busy reef. The outline flashes amber on hits, and a faint ring shows the shield charge. NPC and enemy subs get the same treatment in their faction colour.
- **Zone entry = ASCII-art title card**, all caps, typed out by a glitching write-head: `OCEANIC FRACTAL ABYSS`, plus one title per artifact (e.g. `MENGER CATACOMB`).
- **CRT post pass unifies everything:** curvature, chromatic aberration, bloom, scanlines and vignette.

---

## 3. Core Gameplay Loop

```
           ┌────────────────────────────────────────────────────────────┐
           │                    BENTHIC STATION (hub)                   │
           │  fit hulls · fabricate from neural blueprints · sell · buy │
           │  repair · accept contracts · warp home anchor              │
           └──────────────┬──────────────────────────────▲──────────────┘
                          │ undock                        │ dock / warp home
                          ▼                               │
   ┌──────────────────────────────────────────────────────┴───────────────┐
   │        OCEANIC FRACTAL ABYSS  (persistent, fixed seed per save)      │
   │  explore · chart with sonar · mine (Phase-Lock) · fight · harvest    │
   │  Data Crystals · find artifacts · find the next tier's Benthic Station│
   └──────────────┬───────────────────────────────────────▲───────────────┘
                  │ dive into an artifact                  │ exit via Jump Gate /
                  ▼                                        │ QAD / Wormhole
   ┌───────────────────────────────────────────────────────┴──────────────┐
   │      ARTIFACT DIVE  (roguelite: random seed, run modifiers)          │
   │  descend strata · Substations · elite deposits · boss · Jump Gate    │
   │  die = lose everything gained this run (unless a Restore Beacon)     │
   └──────────────────────────────────────────────────────────────────────┘

   Long arc:  Tier I → V Abyss → Final Boss at the bottom → RECURSION → NG+ (Tier VI–X, new seed) → ∞
```

**Three nested timescales**

| Loop | Length | Decisions |
|---|---|---|
| **Moment** (seconds) | Fight, dodge currents, Phase-Lock a deposit, manage Engine Charge | Aim, burn charge or save it, mine now or clear threats first |
| **Expedition / Run** (15–90 min) | An Abyss expedition or one Artifact Dive | Which hull to bring, how to fit it, push deeper or extract |
| **Campaign** (hours) | Climb Clearance Tiers, unlock hulls, grow mastery, beat the bottom, NG+ | Which tree to invest in, which blueprints to bind, which hulls to build |

### 3.1 The semi-roguelite split
- **The Abyss is persistent.** It has a fixed seed per save that you learn over time. Its map, stations, deposits (which respawn) and landmarks stay where they are.
- **Artifact Dives are roguelite runs.** Each one has a random seed, random run modifiers and random Substations, is single-use (except Elite Artifacts), and is high risk / high reward.

### 3.2 Leaving a run
1. **Early game:** you must find a **Jump Gate** to leave an Artifact Dive.
2. **Mid game:** build a **Quantum Alcubierre Drive (QAD)** (Core slot, §13.4), unlocked by grinding mining and upgrades. With it you can **leave from anywhere** after a spool-up.
3. **Lucky find:** a rare **Wormhole Generator** module gives instant exits with limited charges.

---

## 4. World Structure: The Oceanic Fractal Abyss

The main world. **Depth = zoom level**: diving zooms the fractal inward, and the zoom never runs out of precision (see §22). The Abyss has **the most variety** of any zone. All 20 bestiary entries can appear here. Each tier is split into **sublevels** (High / Mid / Low), and **depth defines the biome**: its reef shapes, currents and colour palette (§4.7).

**The seed:** each save file generates one unique Abyss seed. It is fixed for that save and that NG+ cycle, so players learn routes, deposit fields and danger zones over time. Sonar-charted areas persist in the **Abyss Atlas** (the in-game map).

### 4.1 Depth tiers

| Tier | Zone name | Depth | Benthic Station | Signature | Max concurrent enemies* |
|---|---|---|---|---|---|
| **I** | Sunlit Lattice Shelf | 0 – 1,000 m | Station **Primus** (~400 m) | Gentle currents, wide channels, tutorial fauna | 6 |
| **II** | Twilight Spiral Reefs | 1,000 – 2,500 m | Station **Fibonacci** (~1,600 m) | Spiralling reefs, first minibosses, stronger currents | 9 |
| **III** | Midnight Julia Gardens | 2,500 – 4,500 m | Station **Euler** (~3,300 m) | **Mindvirus appears**, Leviathan territory, bioluminescent dark | 12 |
| **IV** | Abyssal Menger Halls | 4,500 – 7,000 m | Station **Mandel** (~5,600 m) | Recursive artifacts begin, Barracuda bands, cavernous voids | 15 |
| **V** | Hadal Void | 7,000 – 10,000 m | Station **Riemann** (~8,200 m) | Voidwhale sightings, Voidic storms, heavy Mindvirus | 18 |
| **⟳** | **The Seed** | 10,000 m | — | Final boss arena (§18) | — |

\* From the density law in §20: `3 + 3·k + c`, where k is the tier within the cycle and c is the NG+ cycle. Tier I in NG+0 = 6.

### 4.2 Depth rewards [PROPOSED; question 16 was unanswered]
Going deeper gives more than harder enemies:
- **Mineral ladder:** each tier introduces its signature mineral (§8). Shallower minerals still appear but thin out.
- **Artifact frequency:** artifact spawns per km² rise ×1.4 per tier, and rarer artifacts appear only at their tier depth or deeper.
- **Data Crystal quality:** crystals found at Tier N give Tier-N blueprints.
- **Biomes:** depth defines the biome (§4.7). Each biome changes the reef shape, current turbulence, fractal pattern and colour palette, and spans one, two or three sublevels. Some sublevels hold **landmark set pieces** (wrecks, Leviathan bones, Voidwhale graveyards).
- **Clearance:** reaching a tier's Benthic Station raises your **Clearance Tier**. That unlocks the next row of every skill tree and the next hull class.

### 4.3 Pressure
Every hull and module has a **Pressure Rating** equal to its Tier. This is why "Tier 1 modules are useful at surface depths, Tier 2 at Tier 2 depths, etc."

| Operating depth vs rating | Module effect | Hull effect |
|---|---|---|
| Same tier or shallower | 100% | — |
| **+1 tier** too deep | −25% effectiveness, +Strain buildup | Glyph flicker, −10% max speed |
| **+2 tiers** too deep | −50% effectiveness, random malfunctions (2% / s while active) | **Crush damage:** 1.5% structure / s |
| **+3 or more** | Module offline | Crush damage 5% structure / s; hull glyphs corrupt |

**Pressure Bulkhead** low-slot modules and **Deep Keel** grafts add +1 rating headroom (§13).

### 4.4 Navigation in the Abyss
- **Two dimensions of travel:** move *across* each depth's 3,000 m disc (§4.5), and dive or ascend *through* the zoom. **Diving is only possible inside Dive Trenches** (§4.6): finding the way down is itself lateral exploration, and the way down is a fight.
- **Currents** (vector flow field) push the sub and carry projectiles, bubbles and debris. Strong currents are highways *and* hazards.
- **Sonar** reveals reef edges, hidden ledges, deposits and artifacts, and fills in the Abyss Atlas.
- **Warp Home:** once you've found your first Benthic Station, you can warp to the Benthic Station of the tier you're currently in, from anywhere in the Abyss. It has a 10 s spool and is interrupted by damage.

### 4.5 Geometry: the Abyss Disc
Every depth of the Abyss is a **disc 3,000 m in diameter that loops in on itself**: crossing the rim brings you back at the **exact opposite point** of the rim. Mathematically, this is the **real projective plane**.

```
            .--.
          .'    N     '.
         /              \
        |  W    +    E   |     cross the rim at E ──► re-emerge at W,
         \     Eye      /      still heading inward, but MIRRORED
          '.    S     .'
            '-......-'
```

- **You come back mirrored.** The seam reverses orientation. Your velocity keeps its radial part and flips its sideways part, and your **chirality** flips: the ASCII hull is drawn as its mirror image (the HUD shows `CHIRALITY L` / `R (mirrored)`). Cross again and you're restored.
  - *Hook [PROPOSED]:* some secrets, Cryptic Figures and Lore chips only respond to a mirrored (`R`) pilot.
- **The seam is invisible but charted:** the reef is blended so opposite rim points match exactly, and a faint dotted ring marks the rim on sonar.
- **Slack water:** currents die away in the last ~60 m before the rim, because a current can't keep its direction across a mirrored seam. That makes the rim a calm but exposed travel lane.
- **The Eye:** the map centre. On a tier's deepest sublevel it holds the **Great Trench** (§4.6), the route to the next tier.
- **The Bloom:** during a Descent the world flows outward from the trench you're diving in (each trench anchors its own zoom). The trench walls rush past and open water blooms away from you. Because diving only happens in trenches, the Bloom is a set piece, not a constant background effect.
- **Scale:** the screen shows about 60 m vertically. A Diver hull is about 10 m long, and crossing the disc takes about 1.5–2 minutes at cruise speed.
- **Artifact topologies [PROPOSED]:** artifacts can use other self-gluing shapes, for example a **torus** (Koch Trench), a **Klein bottle** (Menger Catacomb), a **Möbius strip** (Dragon Trench) or a **sphere** (Apollonian Shoals). The topology becomes part of each artifact's identity.

### 4.6 Channels & Dive Trenches: balancing 2D and 3D exploration

The Abyss has two exploration axes: **across** a depth (2D: the disc) and **down** through depths (3D: the zoom). Neither should swallow the other. Free diving anywhere would make the map meaningless (why learn a disc you can leave at any moment?) and would wreck legibility: every creature on screen would swell and shrink with the zoom, independent of anything the player did. So the two axes are separated:

- **Across:** guaranteed **navigation channels** let you always cross a disc.
- **Down:** a few wide **Dive Trenches** per disc are the *only* places you can dive. Diving through one is a **Descent**, a shoot-'em-up with real consequences (below).

Finding the trench is the lateral exploration; surviving the Descent is the vertical exploration.

#### Navigation channels (built in M2)
Every disc carries a seeded **channel network**: a web of open water that **the reef can never fill**. It's a hard limit on reef growth, not a tendency.

| Rule | Value |
|---|---|
| Guaranteed-open core | 26 m wide (a Diver hull is ~10 m and can rotate freely) |
| Soft shoulder | reef fades back in from 13 m to 32 m off the centreline, so walls still look fractal, not carved |
| Connectivity | a **spanning tree** over a jittered node grid (~270 m spacing) guarantees every region joins every other |
| Few dead ends | +35% extra short edges turn the tree into a mesh with loops |
| Rim | a **ring channel** just inside the rim, plus spokes to it, keeps the projective seam crossable in every direction |
| Required nodes | the station, the Eye, every Dive Trench mouth and every landing basin |
| Deposits | placed on channel banks, so every vein is reachable |

**Acceptance test (run for every seed and Tide):** a flood fill from the station must reach every deposit, every trench mouth, every landing basin and all 36 rim directions with sub-sized clearance. Enclosed lagoons off the network are allowed; unreachable objectives are not. Measured in M2: 8/8 deposits and 36/36 rim directions reached at every Tide tested, with reef coverage ~16%.

**Implementation:** the network is baked once into a distance-field texture (`512×512` `RF`, clamped `[0, 40] m`). Wide Dive Trenches (`120 m` wide) and circular basins (Station, Great Trench, Up-currents, Landing Basins) use an effective-distance mapping into the same field, and raw reef density is clamped to `[0, 1]` before carving by `AMP = 0.75` — guaranteeing every channel core stays below every biome's `reef_threshold`. The shader and the CPU collision code sample it with an identical manual bilinear filter, so the channel you see is exactly the channel you can fly through.

**Later [PROPOSED]:** caves, deliberate dead ends and static biomes (wreck fields, kelp-lattice mazes) are layered on top as authored exceptions. Each must still pass the acceptance test for its objectives.

#### Dive Trenches
Dive Trenches are the **only** places where diving works. Everywhere else the dive input is locked, and the HUD shows `DIVE LOCKED: NO TRENCH` with a pointer to the nearest charted trench.

A trench is a **distinct wide channel**: ~120 m wide and 400–600 m long, a straight-ish cut in the reef that reads as *down*. It sits on the channel network (§4.6 rules apply) and is marked three ways:
- current ribbons pour along it toward a dark vanishing point;
- its walls carry the next sublevel's biome colours bleeding up from below (§4.7), so you can see where it goes;
- it has a distinctive sonar return (a descending chord).

| Trench | Per disc | Where | Leads to |
|---|---|---|---|
| **Dive Trench** | 2–3 | on the channel network, ≥ 600 m apart | the **next sublevel** down (High → Mid → Low). Always open |
| **Great Trench** | 1, on the tier's deepest sublevel | the Eye | the **next tier's High** sublevel. Gated: this tier's **Clearance** (reach its Benthic Station) and a hull Pressure Rating ≥ the next tier. Ends in a **Depth Warden** fight |
| **Up-current** | 2–3 | near the rim | one sublevel **up**. A calm ascent with no combat. **Warp Home** (§4.4) always works too |
| **Sinkhole** [PROPOSED] | 0–1 | hidden, sonar-only signature | a **pocket depth**: a small sealed disc with an elite deposit, a cache or a Cryptic Figure, and one Up-current home |

Trenches are **fixed by the world seed**, like the macro reef and the landmark deposits. The Tide never moves them. Over many runs, players learn a disc as a map of routes to its trenches.

#### The Descent (diving as a shoot-'em-up)
Diving has a **3D consequence**: it isn't a loading screen, it's a fight in depth.

```
   depth fog ░░░  ✶ (faint, translucent: far below)
        ░░  ✶  shelf ring, dim ── gap ──►  ░░
      ▒▒   ✶ (clearer: rising toward you)  ▒▒
     ▓▓  ✶  ✶  (solid, fully lit: at your plane)   ▓▓
        @═══>  your plane
      ··  ✶ (fading: you've plunged past it; lost to the dark above) ··
```

1. **Enter the trench mouth and hold Q.** The view locks to looking *down the trench*. The zoom anchors on the trench, and depth starts rushing up at you.
2. **Depth reads as light, not size.** Nothing changes scale, ever. Cryptids, debris and **shelves** (reef rings with gaps) start **far below**: dim, translucent and washed toward the water colour by depth fog. As they rise toward your plane they **sharpen, brighten and turn opaque**, and they're fully lit and solid when they reach it. Anything you **plunge past** drops into the dark water above and behind you and **fades to invisible**, the way a diver loses things that are left behind in deep water.
3. **You steer across the trench cross-section** (move), **aim and shoot** (twin-stick as usual), and **set your dive speed**: hold **Q** to plunge faster, or **E** to brake or climb. **Sonar** reveals the gaps in the next two shelves.
4. **Shelves** must be threaded through their gaps. Clipping one deals impact damage and knocks you upward, which costs time and depth.
5. **Cryptids** swim up the trench at you (§16.3). Kill them before they reach your plane. If they reach it, they bite and **drag**, slowing your Descent.
6. **One sublevel takes ~30–60 s** at normal speed. Great Trench Descents run ~2 min and end at a **Depth Warden** blocking the vanishing point.

**Consequences (why the Descent matters):**

| You did… | So… |
|---|---|
| Steered to the left, centre or right of the trench as you hit bottom | You arrive at **one of three landing basins** on the disc below. Learning the trench lets you **choose where you arrive** |
| Plunged fast (held Q) | Shorter Descent, more Cryptids per second, a bigger **depth bonus** (Qbits and Data Crystal rolls). Risk for reward |
| Took heavy hits | Damage carries over to the disc below, and big impacts **knock ore loose** (some cargo floats up and is lost) |
| Let Cryptids through | **Survivors follow you down** and arrive with you in the landing basin as ordinary disc enemies |
| Made a clean Descent (no hits) | **Clean Descent** bonus: a guaranteed Data Crystal roll and a Qbits multiplier |
| Dropped below 25% structure | You can brake and **climb back out** (E) to the trench mouth. Retreating is always allowed |

- **Legibility rule:** a creature's on-screen **size never changes**: not on a disc, not in a Descent. Distance in depth is shown only by **light and transparency** (depth fog). Translucent and dim means far; solid and bright means at your plane and able to hit you. Threat reading stays honest everywhere: a big shape is always a big enemy.
- **Depth-fog rendering:** each Descent object has a depth `z` relative to your plane. Opacity and brightness follow `exp(−|z| / fog_len)`, and colour lerps toward the biome's deep-water colour. Things below you use a longer `fog_len`, so you get warning. Things above use a short one, so passed objects vanish quickly. The biome sets `fog_len`: clear water in Tier I, murky water in the Voidwhale Commons.
- **Up-currents** are the counterweight: a slow, calm ascent with no shelves and no Cryptids. Going up is safe; going down is earned.

#### Pacing: the 2D ↔ 3D balance
| Target | Value |
|---|---|
| Time to find the next Dive Trench on a new disc (sonar used well) | 3–6 min |
| Time to cross a disc rim to rim through channels | ~2 min |
| Descent, one sublevel | 30–60 s |
| Great Trench Descent (with Depth Warden) | ~2 min |
| Share of a typical Abyss expedition spent moving across vs descending | ~75% across / ~25% descending |

- **Lateral rewards:** deposits, Substations, NPC Divers, artifacts and secrets live on discs.
- **Vertical rewards:** Descent bonuses, new sublevels and biomes, Clearance and better mineral ladders (§4.2).
- A good expedition mixes both: cross a disc to reach a trench, mining on the way; fight down a sublevel; cross again.

### 4.7 Sublevels & Biomes

#### Sublevels
Each tier is split into **sublevels**. Each sublevel is its own seeded 3,000 m disc (§4.5) with its own channel network and trenches.

| Tier | Sublevels | Depths |
|---|---|---|
| **I** | High · Mid · Low | 0–333 · 333–667 · 667–1,000 m |
| **II** | High · Mid · Low | 1,000–1,500 · 1,500–2,000 · 2,000–2,500 m |
| **III** | High · Mid · Low | 2,500–3,167 · 3,167–3,833 · 3,833–4,500 m |
| **IV** | High I · High II · Mid I · Mid II · Low I · Low II | 4,500–7,000 m in six ~417 m steps |
| **V** | High I · High II · Mid I · Mid II · Low I · Low II | 7,000–10,000 m in six 500 m steps |

That's **21 mainline discs**: 3 each in Tiers I–III and 6 each in Tiers IV–V.
- **Stations:** each tier's **Benthic Station sits on its (first) Mid sublevel**: Primus ~400 m, Fibonacci ~1,600 m, Euler ~3,300 m, Mandel ~5,600 m, Riemann ~8,200 m. The game starts at Primus in Tier I Mid. High is the sunlit shelf above, reached by Up-current.
- **The Great Trench** to the next tier is on each tier's deepest sublevel (Low, or Low II).
- **Why six in IV–V:** the endgame tiers are bigger worlds. Their artifact runs are the longest (60–90 min), and the extra sublevels give room for Barracuda bands, Voidwhale pods and recursive artifacts without crowding.

#### Biomes: depth defines the look
**Depth defines the biome.** A biome sets the reef morphology (fractal family, warp, ridging, density, shelf shapes), the currents, and a **colour shift** for the water, reefs, shelves and deposits. Biomes span **one, two or all three** of a tier's sublevel groups:

| Tier | Biome | Spans | Palette shift | Morphology | Surface |
|---|---|---|---|---|---|
| I | **Sunlit Lattice Shelf** | High + Mid | deep emerald-teal water, jade/kelp reef, pale seafoam rims | broad lattice plates with cellular coral pockets, gentle currents | grain; sunlit caustic web over open water; Julia filigree dimmed |
| I | **Cantor Drop** | Low | pitch-slate water, desaturated violet-grey reef, chalk-white rims | reef broken into Cantor-dust islands, first strong currents | strata |
| II | **Twilight Spiral Reefs** | High + Mid + Low | indigo water, magenta reef, warm cream-gold rims (Fibonite) | spiral reefs that tighten with depth; a **gyre** current pulls you around the Eye | bathymetric contours |
| III | **Midnight Julia Gardens** | High + Mid | near-black water, violet reef, bright teal bioluminescent filigree | Julia-bloom gardens, dark between the glows | grain; full-strength Julia filigree |
| III | **Leviathan Rift** | Low | charcoal-obsidian water, oxblood reef, pale bone/coral rims | long canyons and Leviathan bones; alternating **shear** jet streams | strata |
| IV | **Menger Halls** | High I + High II + Mid I | slate-indigo water, brutalist concrete-grey reef, ice-blue rims | cavernous square voids (Menger sponge), right angles dominate the coarse shapes | masonry grid, thin rims |
| IV | **Koch Glacier** | Mid II | pale ice-blue reef, white marine snow | snowflake-edged shelves | crystalline facets, diagonal hatch, wide icy rims, filigree nearly off |
| IV | **Hilbert Labyrinth** | Low I + Low II | green-teal water, deep teal reef, mint rims | space-filling corridors (the channel guarantee still holds), Barracuda bands | circuit grid, thin rims |
| V | **Hadal Void** | High I + High II | almost-black water, cold blue-black reef, pale periwinkle rims, starfield snow | sparse reef islands in huge open dark | grain; filigree dimmed |
| V | **Voidwhale Commons** | Mid I + Mid II + Low I | violet-black water, zeta-violet reef, pale Voidic glow | vast pods' grazing grounds in cellular cavern chambers, Voidic storms, a slow **gyre** | grain |
| V | **The Seedbed** | Low II | monochrome foam on navy | reef converging on the Eye and The Seed (§18) | bathymetric contours |

**Colour-shift rules:**
- **One palette system.** Each biome defines a 6-step ramp (water, deep water, reef shadow, reef, rim, highlight), plus a deposit glow tint and a marine snow colour. All are derived from the core palette (§2), so the look stays unified.
- **Depth within a biome:** each deeper sublevel of the same biome darkens the water ~8% and cools the reef slightly. It's the same place in deeper water.
- **Transitions happen in the Descent.** The palette crossfades over the trench's length, so arriving in a new biome feels like sinking into it. Trench walls show the next biome's colours ahead of time.
- **Hues may leave the core triad.** A biome's reef and rim can move well away from violet and teal (jade, oxblood, concrete grey, chalk) so each place reads differently at a glance. The rules below are what must hold.
- **Readability is non-negotiable:**
  - **Amber stays reserved** for interactables: deposit cores, stations, trench markers and pickups.
  - Every biome ramp must keep a **reef-vs-water luminance contrast ≥ 1.8:1**, and a deposit's glow must contrast with *both*. This is checked by test.
  - Deposits may shift their glow tint per biome, but always keep an amber core.


#### Biome surfaces & currents
- **Surface styles are visual only.** Each biome picks one texture for the reef body: *grain* (default noise), *contour* (glowing bathymetric iso-lines), *grid* (masonry/circuit tile lines with thin rims), *facets* (flat-shaded crystal shards, diagonal hatch, wide icy rims) or *strata* (sheared horizontal layers). Biomes also set how strong the open-water Julia filigree is, and the Sunlit shelf adds a faint caustic web. None of this touches collision: the reef you hit is unchanged, and a reef interior still never dithers down to water colours.
- **Reef shapes** have one more mode: **cellular** (Worley) basins give coral pockets on the Sunlit shelf and cavern chambers in the Voidwhale Commons. The rectangular and hexagonal modes now dominate the coarse octaves, so Menger and Hilbert corridors keep crisp right angles. These are part of the shared field, mirrored exactly on CPU and GPU.
- **Biome currents** layer a steady pattern on top of the curl flow: a **gyre** (tangential swirl around the Eye) in the Twilight Spiral Reefs and Voidwhale Commons, and **shear** jet streams (alternating horizontal bands, ~235 m apart) in the Leviathan Rift. They push the sub, creatures, drops and ribbons but never warp the reef. The strongest push stays well under the sub's top speed, so you can always fight it.
---

## 5. Artifact Dives (Roguelite Runs)

Artifacts are **miniature fractals** you physically find in the Abyss and dive into. Each one is a self-contained procedural run with its own ASCII title card.

### 5.1 Getting artifacts
- **Boss drops:** every miniboss and boss drops at least one artifact.
- **Hidden in the reefs:** sonar reveals artifacts tucked into fractal ledges and deposits.
- **Contracts:** Benthic Station contract boards hand out artifact coordinates and keys.

Artifacts are **single-use**: entering one consumes it. **Elite Artifacts** are the exception. They can be re-dived, keep their seed family, and serve as farming or challenge runs.

### 5.2 Artifact Tier = Rarity

| Rarity | Tier | Design focus (from creator brief) | Target length | Run depth | Modifiers |
|---|---|---|---|---|---|
| Common | **I** | Mostly exploration and resource grinding | ~15 min | 1,000 m | 1 |
| Uncommon | **II** | Harder enemies | ~25 min | 1,800 m | 1–2 |
| Rare | **III** | Best resources; **a roaming Leviathan** hunts you | ~40 min | 3,000 m | 2 |
| Epic | **IV** | **Elite-tier modules hidden in mineral deposits**; a **roaming Barracuda band** | ~60 min | 4,500 m | 2–3 |
| Legendary | **V** | A **Voidwhale pod**: siphon **Voidic Gas** from their blowholes to power Tier V modules | ~90 min | 7,000 m | 3 (+1 hostile) |
| Elite (any tier) | I–V | Re-diveable, fixed modifiers, higher loot | as tier | as tier | fixed |

An artifact's depth is measured internally from its own surface (0 m) down. It is separate from Abyss depth.

### 5.3 Run anatomy
```
  0 m   ── ENTRY ── title card (e.g. "KOCH TRENCH") ── modifier reveal ──
        │ Stratum 1   explore · mine · light fights
        │   ◇ Substation (random)
        │ Stratum 2   denser enemies · first elite deposit chance
        │   ◇ Substation (random) · ⊕ optional early Jump Gate (exit with what you have)
        │ Stratum 3   tier signature (Leviathan / Barracuda band / Voidwhale pod)
        │   ◇ Substation (random)
        ▼ Stratum 4   BOSS CHAMBER
 bottom ── ⊕ JUMP GATE ── exit with all loot + Artifact Completion bonus
```
- **Strata:** 3 + tier strata. Each is a procedurally generated fractal family region.
- **Fractal families** decide the look and the title: Koch, Julia, Menger, Sierpiński, Dragon, Apollonian, Hilbert, Lorenz, Penrose, Cantor. Title format: `<FAMILY> <FORMATION>`, e.g. `MENGER CATACOMB`, `JULIA GROTTO`, `DRAGON TRENCH`, `CANTOR SHOALS`.
- **Substations:** 1–2 at Tier I, rising to 3–4 at Tier V. They're placed at random but never inside the boss chamber (§6.2).
- **Jump Gates:** one guaranteed after the boss. There's a 40% chance of an early gate mid-run that lets you extract early and keep your loot.

### 5.4 Recursive artifacts (Tier IV+)
- **Tier IV:** rare (~10% per artifact). An artifact-within-an-artifact appears as a glowing fractal seed in a deposit.
- **Tier V:** plentiful (2–3 per run), more dangerous (+1 tier over the parent's difficulty, capped by NG+ scaling) and far more rewarding.
- Nested dives stack: you must exit the child (Jump Gate, QAD or Wormhole) to return to the parent at the same spot. **Dying in a child loses everything gained in the whole stack**, unless you have a Restore Beacon.

### 5.5 Run modifiers
Every artifact rolls modifiers at creation. They're shown on the artifact's sonar readout before you commit.

| Modifier | Effect | Min tier |
|---|---|---|
| **Voidic Tide** | +50% loot, +40% enemy count | I |
| **Strange Attractor** | Currents 2× stronger and chaotic | I |
| **Bioluminescent Bloom** | Full visibility, enemy aggro range +30% | I |
| **Lightless** | Visibility radius −50%, sonar cooldown −50% | I |
| **Prime Vein** | Deposits yield 2×, Phase-Lock timer −20% | I |
| **Brittle Lattice** | Reef collisions deal damage, mining yield +25% | I |
| **Golden Ratio** | Crit chance ×1.618, crit damage ×0.8 | II |
| **Recursive Echo** | Killed enemies have a 25% chance to split into two half-size clones | II |
| **Overpressure** | All modules +15% stats, constant 0.5% / s pressure tick | II |
| **Entropic Drift** | Engine Charge regen −30%, Desperation bonus ×2 | II |
| **Siren Song** | Julia Anglerfish lures everywhere, but hidden caches ×3 | III |
| **Kelp Labyrinth** | Reef density +30%, more hidden ledges and caches | III |
| **Mindvirus Bloom** | Mindvirus-enchanted enemies ×3, Data Crystal drops ×2 | III |
| **Silent Running** | No music; enemy detection scales with your speed | III |
| **Temporal Fray** | Restore Beacons are free, but there's a 1-min timer per stratum or you take pressure damage | IV |
| **Voidic Storm** | Random Voidic surges drain Engine Charge but refill Voidic Gas | V |

---

## 6. Stations: Benthic Stations & Substations

### 6.1 Benthic Stations (Abyss only)
There's one per Abyss tier at a fixed depth (see §4.1). They're large, complete hubs and only exist in the Abyssal Fractal Depths.

| Service | Function |
|---|---|
| **Hangar** | Stores your hulls. Global inventory: any Benthic Station can reach your whole fleet. |
| **Fitting Bay** | Fit modules, grafts and Core systems. Shows PG / Logic / Charge budgets live. |
| **Neural Fabricator** | Craft modules, hulls, ammo and grafts from **neural blueprints** plus minerals plus Qbits. |
| **Market** | Buy and sell minerals, modules, ammo, Charge Cells and Temporal Anchors. Stock scales with station tier. |
| **Bank** | A teller between **Banked** and **Wallet** Qbits (§8.4). Withdraw cash to carry to sea, or deposit it back before undocking. The transfer size is 10 / 50 / 100 / 500 / 1000 / ALL. Stations only; Habitation Pods have no teller. |
| **Repair Dock** | Full repair of shields, armour, structure and Strain-damaged modules. |
| **Contract Board** | Standard layout across every station: **4 procedurally generated Specialist Agents** + **2 bespoke Generalist Agents** (each with a 5-mission quest chain + finale payoff), up to **7 active contracts** at once (tier contracts drop if you leave the tier). Completing 3 chains unlocks the **Honor Guard Agent** (optional cross-tier main mission chain, invokes **Faction Enforcement** pirate lockout). Completing all 6 unlocks the **VIP Trading Hub** (better rates + rare Tier + 1 stock). |
| **VIP Trading Hub** | Unlocked by finishing all 6 agent chains at that station: discounted buy / boosted sell prices plus rare items one tier ahead (`T+1`). |
| **Recursion Forge** (NG+) | Re-tier an existing module up into the new cycle while keeping its mastery (§20.4). |
| **Warp Home Anchor** | Registering here enables Warp Home to this station from anywhere in its tier. |

**Discovery:** you start in Tier I without a home base, surfacing at a **Surface Buoy** (respawn point only). Finding Station Primus unlocks Warp Home and the full hub loop.

**Station rosters.** Every station staffs its own agents; nobody transfers between stations. Specialist names are fixed per station and their chains are rolled from the world seed. Generalist chains are hand-written. Every objective uses what that tier's own discs offer: its signature ore, its local fauna and its miniboss. NG+ tiers reuse the roster of their cycle tier (Tier VII gets Fibonacci's), scaled to the absolute tier. *(Built 2026-12-05: `data/station_agents.gd`; Primus in `contract_db.gd`.)*

| Station | Specialists (Extraction · Suppressive · Telemetry · Logistics) | Generalists | Chains target |
|---|---|---|---|
| **Primus** (I) | Foreman Kestrel · Tactical Orlova · Surveyor Nori · Salvager Rook | QM Corin (Quartermaster) · Archivist Maren (Cartographer) | Primeite, Koch Krill, Cantor Jellies, the Apollonian Grouper |
| **Fibonacci** (II) | Foreman Ilse · Tactical Brann · Surveyor Pell · Salvager Yusa | Harbormaster Vance (Spiral Harbormaster) · Curator Aurelia (Golden Ratio Curator) | Fibonite, Sierpiński Mantas, Hilbert Eels, the Apollonian Grouper |
| **Euler** (III) | Foreman Dace · Tactical Imre · Surveyor Quill · Salvager Moth | Officer Arkwright (Quarantine Officer) · Cartographer Vell (Graph Cartographer) | Eulerium, Dragon-Curve Squid, Julia Anglerfish, Menger Urchins, Mindvirus, the Weierstrass Hammerhead |
| **Mandel** (IV) | Foreman Greta · Tactical Vasko · Surveyor Lumen · Salvager Corwin | Overseer Brenner (Recursion Overseer) · Archivist Noor (Hall Archivist) | Mandelbrite, Fractal Barracuda, Penrose Crabs, Lorenz Shoals, Mindvirus, any Tier IV miniboss |
| **Riemann** (V) | Foreman Odile · Tactical Rhys · Surveyor Calla · Salvager Brisk | Void Warden Marr (Hadal Void Warden) · Oracle Teodor (Zeta Oracle) | Zetacite, Fractal Barracuda, Mindvirus Lampreys, Penrose Crabs, Mindvirus, any miniboss |

**Contract objectives:** mine any ore or a named ore, Phase-Locks, perfect Phase-Locks, sonar pings, distance from the station, field-drop pickups, finished Descents, kills (any hostile, a named species, a miniboss, or anything Mindvirus-infected), and reaching a tier (Honor Guard). Deeper-station finales pay Magic loot at Fibonacci and Euler and Rare at Mandel and Riemann.

### 6.2 Substations (Artifact Dives only)
Small, randomly placed outposts inside artifact runs. Each Substation rolls **2–3 services** from this pool:

| Service | Function | Weight |
|---|---|---|
| **Repair Dock** | Repair shields, armour and structure for Qbits | Common |
| **Trading Post** | Buy and sell. Random stock, sometimes rare modules | Common |
| **Munitions Depot** | Restock torpedoes, slugs, mines and Charge Cells | Common |
| **Upgrade Bench** | Spend run loot to raise a fitted module's Mk by +1 for the rest of the run, or reroll one affix | Uncommon |
| **Charge Well** | Refill Engine Charge and Voidic Gas | Uncommon |
| **Beacon Shrine** | Place a Restore Beacon for free | Uncommon (common under Temporal Fray) |
| **Blueprint Archive** | Bind a neural blueprint from Data Crystals at a 25% discount | Rare |
| **Black Market** | Mindvirus-tainted modules: big stats with a hull-eating risk (§7.3) | Rare (Tier III+) |
| **Refit Cradle** | Swap fitted modules from your cargo mid-run | Rare |

### 6.3 Habitation Pods (Abyss sublevel field moorings)
Every Abyss sublevel disc scatters **4 Habitation Pods** across navigable channels (`POD ALPHA-1` through `POD DELTA-4`, marked `H` on radar):
- **Field Refit Bay (`[F]` to dock):** Swap hulls, fit/unfit stored modules, or save to the active slot without ending the expedition, selling cargo, repairing for free, or turning the Tide.
- **No Station Hub Services:** Cargo liquidation, Wallet banking, free Hull Repair, Agents, Market, and Neural Fabricator still require docking at the tier's Benthic Station.

---

## 7. Death, Persistence & Mindvirus

### 7.1 What always persists (meta)
**Everything carries over** between runs and sessions:
- Neural blueprints (permanently bound to the character)
- Skill tree points and module mastery
- Owned hulls and stored modules
- Abyss Atlas, bestiary entries, discovered stations, artifacts in storage
- Qbits and stored minerals

### 7.2 Death rules

| Where you die | You lose | You keep | Respawn |
|---|---|---|---|
| **Abyss** (normal enemy, pressure, etc.) | **Carried cargo + wallet Qbits** (fitted modules, hull, banked Qbits & meta stay safe) | Hull, all fitted modules, banked Qbits, all meta | Last registered Benthic Station (or Surface Buoy) |
| **Killed by an NPC Diver** | Carried cargo + wallet Qbits + **one random fitted module** (the killer takes it: see Grudges, §17.5) | Hull, remaining modules, banked Qbits, all meta | Last registered Benthic Station (or Surface Buoy) |
| **Artifact Dive** | **Everything gained during that run** (loot, minerals, crystals, run upgrades) | The loadout you entered with, all meta | The artifact's entry point in the Abyss. The artifact is consumed unless it's Elite. |
| **Artifact Dive + Restore Beacon** | Nothing past the beacon snapshot | Everything up to the beacon | **Rejoin the same seed** at the beacon (§7.4) |
| **Killed by a Mindvirus-enchanted enemy** | **The hull itself is devoured** (+ the rules above for that location) | Blueprints, skills, other hulls | As above, in a fallback hull from the hangar |

Hulls normally **aren't risked**. You own several and pick one per outing. The only way to *lose* a hull is to be eaten by Mindvirus.

### 7.3 Mindvirus
A corrupting fractal infection. It begins at **Tier III** and becomes increasingly common through Tier V (and every NG+ cycle after).

- **Enchanted enemies** are any bestiary creature with the Mindvirus affix. They glow magenta, their vector lines jitter in self-similar glitches, and they emit ASCII static (`¿¤§`).
- **Frequency:** Tier III 3% of spawns → Tier IV 6% → Tier V 10%. Mindvirus Bloom triples that.
- **Hull Devouring:** if the killing blow comes from an enchanted enemy, your hull is **permanently destroyed**. **[PROPOSED]** Its fitted modules are destroyed with it; cargo follows the normal location rule.
- **Counterplay:**
  - Kill-priority warnings in the HUD: `!! MINDVIRUS SIGNATURE !!`
  - **Neural Firewall** module: the first lethal Mindvirus hit leaves you at 1 structure instead, on a 5-min cooldown
  - **Purge Charges** consumable
  - Mindvirus enemies drop **Mindvirus Spores**, used to craft Firewalls and tainted gear
- **Tainted modules** (Black Market, Mindvirus drops): +30–60% primary stat. Each activation carries a 0.5% chance to *summon* an enchanted enemy nearby.

### 7.4 Restore Beacons
A **Restore Beacon Projector** (Wildcard mid-slot module) plants a beacon at a temporal location inside an Artifact Dive:
- It snapshots the run: depth, inventory gained so far, module states and the artifact seed position.
- If you die, you **rejoin the same seed** at that beacon with *that* progress. Example: you reach 2,000 m with X loot, plant a beacon, die at 2,600 m, and resume at 2,000 m with X.
- **Each placement consumes a Temporal Anchor.** Mk rating sets the anchors per run (Mk I: 1 … Mk V: 3). Only one beacon is active at a time; a new one overwrites the old.
- It doesn't work in the Abyss. The Abyss already persists.

---

## 8. Resources & Economy

### 8.1 Minerals (five math-techno ores)

| Mineral | Tier | Look | Phase-Lock pattern (§9) | Main uses | Base value |
|---|---|---|---|---|---|
| **Primeite** | I | Cubic teal-white crystals, faceted in prime counts | **Steady steps:** the band jumps in prime-numbered intervals | Plating, torpedo casings, Tier I modules | 8 qb |
| **Fibonite** | II | Golden spiral nuggets | **Spiral:** band speed accelerates by φ each cycle, then resets | Energy coils, propulsion | 22 qb |
| **Eulerium** | III | Conductive glass that grows logarithmically | **Exponential drift:** slow start, then fast | Reactors, Logic cores, shields | 60 qb |
| **Mandelbrite** | IV | Black self-similar ore; crack it and there's more inside | **Nested jitter:** small wobbles inside big wobbles | Elite modules, recursion tech, QAD | 160 qb |
| **Zetacite** | V | Violet crystal humming at zeta zeros | **Critical-line jumps:** the band teleports to "zeros" you learn to anticipate | Voidic modules, Tier V hulls, final-tier QAD | 420 qb |

Values are per unit at Tier I of the cycle. Value and cargo volume scale per §20.

### 8.2 Special resources

| Resource | Source | Use |
|---|---|---|
| **Data Crystals** (Tier-tagged) | Rare deposits (more often on a perfect Phase-Lock), boss drops, artifact rewards | Spent at a Neural Fabricator or Blueprint Archive to **bind neural blueprints**, permanently tied to your character. Tier-N crystals give Tier-N blueprints. |
| **Voidic Gas** | Siphoned from **Voidwhale blowholes** (Tier V artifacts, rare in the Tier V Abyss) with a Voidic Siphon | Powers **Tier V modules** through a Voidic Reactor (Core slot); ammo for Voidic weapons |
| **Mindvirus Spores** | Mindvirus-enchanted kills | Neural Firewalls, Purge Charges, tainted gear |
| **Charge Cells** | Fabricated or bought | Instant Engine Charge refill (Charge Cell Injector) |
| **Temporal Anchors** | Fabricated (Mandelbrite + crystals), bought | Restore Beacon placements |
| **Qbits (qb)** | Selling, contracts, bounties, drops | Currency (§8.4) |
| **Cryptic Figures** (100) | Hidden everywhere (§19.3) | Pieces of the **Metafractal**; collecting all 100 opens ALEPH-NULL |
| **Metafractal** | Assembled from all 100 Cryptic Figures | The mineral of intense infinity. Powers the **Singularity Drive**. Can't be mined, bought or lost. |
| **Lore Archive chips** (89) | Hidden everywhere (§19.2) | The story of the Abyss, told in mathematically perfect poems |

### 8.3 Getting modules & gear (Buy OR Craft parity)
Everything available in Station progression (modules, consumables, Lemmas, and Diver hulls) can be **either bought directly OR crafted** — never locked exclusively behind only one path:
1. **Crafting (Neural Fabricator):** bind a neural blueprint with Data Crystals (consumables & basic Lemmas need no blueprint), then fabricate cheaper with Qbits/minerals. **Crafted modules include customizable sockets (2 in Tier I)** that you customize with **Lemmas** (and **Axioms/Theorems** in deeper tiers, §14.7).
2. **Buying (Station Market):** ready-made modules, hulls, Lemmas, and consumables sold directly for Qbits at higher markup with no blueprint required. **Bought modules are fixed (0 sockets)** and cannot be socket-customized.
3. **Enemy drops:** ARPG-style random loot with rarity, affixes, sets, uniques and sockets (§14).
4. **Mineral deposits:** rare "geode" deposits contain modules. **Elite bases** (§14.3) are concentrated in **Tier IV artifacts**.

### 8.4 Currency: Qbits
**Qbits** (shown as `qb`) are the universal currency of the Abyss: quantised units of stored information, minted by the Benthic Stations. They're shown in the HUD as `QB 012,480`.

**Sources (faucets)**

| Source | Notes |
|---|---|
| **Selling** | Minerals, loot and junk at Benthic Stations, Substations, Peddlers and Salvagers. Sell price = 25% of buy price for modules (D2-style), and 100% of listed value for minerals. |
| **Contracts** | Contract Board jobs and Drifter contracts. The payout scales with tier and difficulty. |
| **Bounties** | Pirate bands, captains, warlords and **Grudge** targets (§17.5) |
| **Qbit drops** | Enemies, caches and wrecks drop Qbit glyph clusters (`¤`). Boosted by **Qbit Find**. |
| **Artifact completion** | A bonus on reaching an artifact's final Jump Gate (scales with rarity) |

**Sinks**

| Sink | Notes |
|---|---|
| **Market purchases** | Modules, ammo, Charge Cells, Analysis Pings, Temporal Anchors |
| **Fabrication** | Qbits + minerals + blueprint |
| **Repairs** | Structure, Strain burnout, hull restoration |
| **Identification** | At stations or Salvagers (Analysis Pings are cheaper in bulk) |
| **Sockets & re-rolls** | Upgrade Bench / Recursion Cube catalyst costs |
| **Neural Recalibration** | Attribute respec |
| **Recursion Forge** | Re-tiering modules into NG+ |
| **Pirate tolls** | Parley payments |
| **Gambling** [PROPOSED] | A **Sealed Lattice** vendor at Benthic Stations sells unidentified modules of a chosen base type for Qbits (a D2 gambling homage) |

**Rules**
- Qbits are split between **Banked Qbits** (stored safely at Benthic Stations; kept on death) and **Wallet Qbits** (carried mid-run from world `¤` drops and Peddler trades; **lost on death** alongside carried cargo, and banked automatically when you dock at a Station).
- The Station **Bank** tab moves Qbits both ways. Station services spend Banked Qbits, while Peddlers, Drifter trades and pirate tolls at sea spend Wallet Qbits. So carrying cash out is a deliberate risk: withdraw what you expect to spend and bank the rest.
- All prices scale with tier: `price(T) = P₁ · 1.55^(T−1)` (§20).

### 8.5 Grudge bounties
Killing a **Grudge-marked** NPC Diver (§17.5) pays a **bounty** on top of their loot and your recovered module:

```
Bounty = Rank_base · 1.55^(T−1) · (1 + 0.25 · promotions) · (1 + 0.10 · expeditions_survived)   [last factor capped at ×2]
```

| Rank at death | Rank_base (qb, Tier I) | Example at Tier III | Example at Tier V |
|---|---|---|---|
| Pirate / Drifter-turned-pirate | 150 | 360 | 866 |
| Pirate Captain | 400 | 961 | 2,309 |
| Named Unique Diver | 1,000 | 2,403 | 5,772 |
| Warband officer (lieutenant) | 1,800 | 4,325 | 10,390 |
| **Radiant Warlord** | 3,000 | 7,208 | 17,316 |

- **promotions** counts the ranks the target gained from Grudges.
- **expeditions_survived** counts the expeditions the Grudge stayed alive. The bounty grows the longer they keep your module.
- Examples assume 0 promotions and a fresh Grudge. T = the tier where you kill them. The bounty pays out instantly as **banked** Qbits, so it can't be lost.

### 8.6 Blueprint costs (Data Crystals of matching tier)

| Module tier | I | II | III | IV | V |
|---|---|---|---|---|---|
| Crystals to bind | 1 | 3 | 8 | 20 | 50 |
| Hull blueprint | 3 | 8 | 20 | 50 | 120 |

In NG+, costs are ×(1 + 0.5·c), where c is the NG+ cycle.

---

## 9. Mining: The Phase-Lock Minigame

This is a quick, alignment-based puzzle in the spirit of Stardew Valley's fishing bar, re-themed as **tuning your drill's phase to the ore's resonance**.

```
   EULERIUM DEPOSIT  ·  TIER III                 YIELD ▓▓▓▓▓▓▓▓░░░░ 66%
   ┌────────────────────────────────────────────────────────┐
   │ ·  ·  ·  ·  ·[═══════╪═══]·  ·  ·  ·  ·  ·  ·  ·  ·  · │  ← resonance band moves
   └────────────────────────────────────────────────────────┘
                         ^ drill phase (hold to rise, release to fall)
   LOCK ●●●●○   (perfect streak)                 TIMER 00:07.4
```

**Rules**
- The **resonance band** moves along the bar in the ore's pattern (§8.1). Your **drill-phase marker** rises while you hold the button and sinks when you release.
- While the marker is inside the band, **Yield** fills. Outside it, Yield drains slowly.
- Fill Yield before the timer ends to extract. The ore amount scales with the final Yield %.
- **Perfect Lock:** if you never leave the band, you get +50% yield, a guaranteed Data Crystal roll, and, in Tier IV artifacts, the elite-module geode roll.
- **It runs in real time:** you're vulnerable while mining. Bring drones, clear threats first, or gamble.
- **Bigger deposits** have multiple "seams", meaning several short locks in a row.

**Difficulty by tier within the cycle** (NG+ does **not** add difficulty here; Tier VI plays like Tier I, VII like II, and so on)

| Tier-in-cycle (k) | Band width | Band speed | Pattern intensity | Timer |
|---|---|---|---|---|
| 1 | 30% | 1.0× | low | 12 s |
| 2 | 25% | 1.2× | medium | 11 s |
| 3 | 21% | 1.4× | medium | 10 s |
| 4 | 18% | 1.6× | high (nested) | 9 s |
| 5 | 15% | 1.8× | very high (jumps) | 8 s |

**Mining modules and skills** widen the band, slow drain, add timer and raise yield. **Remora drones** auto-mine at 40% yield with no minigame.

**Voidic siphoning** uses a variant: the blowhole's "breath" pulses rhythmically, and you lock in on exhales while staying out of the whale's aggro cone.

---

## 10. Ship Fitting: Hulls, Slots & Constraints

EVE-style fitting, re-themed for submarines.

### 10.1 Slot types

| Slot | Sub-name | Holds | Typical behaviour |
|---|---|---|---|
| **High** | **Bow Mounts** | Weapons, mining drills, siphons, harpoons | Active, aimed |
| **Mid** | **Sail Systems** | Shields, sonar, propulsion, electronic warfare, beacons | Active / toggled |
| **Low** | **Ballast Bay** | Armour, repairers, reactor/logic boosters, damage mods, cargo | Mostly passive |
| **Graft** | **Hull Grafts** (EVE rigs) | Permanent passive bonuses with a drawback; destroyed if removed | Passive |
| **Core** | **Core Bay** [PROPOSED] | One exotic system: QAD, Wormhole Generator, Voidic Reactor, Recursion Engine | Special |
| **Drone Bay** | Frigate/Cruiser only | Pilotfish (combat), Remora (mining), Wrasse (repair) drones | Deployed |

### 10.2 Constraints
1. **Dock-Only Refit Rule:** Fitted modules, hulls, and customized sockets can **only** be modified while docked at a **Benthic Station** or a scattered **Habitation Pod** (`[TAB]` opens read-only Fitting telemetry during traversal). Pilots may still switch freely mid-traversal (`[V]` / `[3]`) between kinetic **darts**, **energy weapons** (`Pulse Laser`), and fitted **Sonic Weapons** (`Sonic Emitter`).
2. **Power Grid (PG, MW):** reactor output. Every module costs PG to fit, and weapons cost the most.
2. **Logic (LU):** onboard computing. Electronic, targeting and sonar modules cost the most Logic.
3. **Engine Charge (EC):** the runtime "mana" pool. Energy weapons and active modules spend it. See the Desperation Curve below.
4. **Ammo:** torpedoes, slugs, mines and harpoons use cargo-held munitions and must be restocked.
5. **Voidic Gas:** fuel for Tier V modules, through a Voidic Reactor.
6. **Pressure Rating:** depth tolerance (§4.3).
7. **Strain (heat):** **Overdrive** a module for +25% effect while it builds Strain. At 100% Strain the module burns out until it's repaired (Repair Dock or the Nanoweave skill).

### 10.3 The Desperation Curve (energy weapons)
Energy weapons are engine-driven and "mana"-based, and **they hit harder the less charge you have**. Regeneration also has diminishing returns the fuller you are.

```
Let c = current charge / max charge   (0..1)

Damage multiplier   D(c) = 1 + 0.8 · (1 − c)^1.5          → 1.0× full · 1.28× half · 1.8× near empty
Regen rate          R(c) = R_base · (1 − c)^0.7 + R_floor  → fast when low, slow when nearly full
                    (R_floor = 5% of R_base so you never stall above 0)
Flameout            at c = 0: engines stall for 1.5 s (−60% speed, energy weapons offline)
```

Optimal play is **riding the low band**: spend down for the damage spike without hitting Flameout. Skills and modules reshape the curve (e.g. the Desperation Coupler, Entropic Drift).

### 10.4 Weapon sizes

| Size | Fits on | DPS | PG | Logic | Tracking | Range |
|---|---|---|---|---|---|---|
| **Light** | All hulls | 1.0× | 1.0× | 1.0× | 1.0× | 1.0× |
| **Medium** | Frigate, Cruiser | 2.2× | 2.5× | 1.6× | 0.75× | 1.3× |
| **Heavy** | Cruiser only | 4.0× | 6.0× | 2.5× | 0.5× | 1.6× |

### 10.5 Damage & defence types

| Damage type | Theme | Strong vs | Weak vs |
|---|---|---|---|
| **Kinetic** | Slugs, torpedo bodies, harpoons | Shelled creatures, armour | Cavitation shields |
| **Thermal** | Plasma, boiling | Soft-bodied creatures, shields | Crystalline bodies |
| **Ionic** | Arcs, electric | Shields, drones, electronics | Armoured shells |
| **Resonance** | Sonic, harmonic | Crystalline and fractal cores, deposits | Gelatinous bodies |
| **Entropic** | Voidic, Tier IV+ | Ignores 50% of all resistances | Nothing (but expensive) |

Defence layers (EVE-style): **Cavitation Shield** (regenerates passively, base 11.2/s before fitting) → **Armour** (repaired with modules) → **Structure** (repaired only at docks). Each layer has its own resistances.

---

## 11. Hull Classes

Four classes, each scaling up in size, slots, power and ASCII footprint. Every class comes in **Mk I–V** (= Pressure Rating I–V). In NG+ the Mk numbering continues (Mk VI…).

### 11.1 Class overview

| | **Diver** | **Corvette Diver** | **Frigate Diver** | **Cruiser Diver** |
|---|---|---|---|---|
| Role | Nimble scout and miner | Fast skirmisher | Balanced brawler / mining barge | Heavy tank, drone carrier, flagship |
| Unlock | Start | Clearance II + Corvette Certification | Clearance III + Frigate Certification | Clearance IV + Cruiser Certification |
| ASCII footprint | 3 × 16 glyphs | 4 × 22 | 5 × 28 | 7 × 36 |
| High / Mid / Low | 2 / 2 / 2 | 3 / 3 / 2 | 4 / 3 / 4 | 6 / 5 / 5 |
| Grafts / Core | 1 / 1 | 2 / 1 | 2 / 1 | 3 / **2** |
| Drone bay | — | — | 2 drones | 5 drones |
| Weapon sizes | Light | Light | Light, Medium | Light, Medium, Heavy |
| Power Grid (MW) | 30 | 55 | 95 | 180 |
| Logic (LU) | 110 | 170 | 260 | 420 |
| Engine Charge | 250 | 380 | 600 | 1,100 |
| Cavitation Shield | 150 | 280 | 520 | 1,100 |
| Armour | 200 | 380 | 750 | 1,600 |
| Structure | 200 | 350 | 650 | 1,400 |
| Max speed (m/s) | 43 | 40 | 32 | 23 |
| Agility (turn) | 1.00 | 0.85 | 0.60 | 0.35 |
| Cargo (m³) | 120 | 250 | 450 | 1,000 |
| Signature radius | 20 | 35 | 60 | 120 |

All values are **Mk I**. Hull stats scale **×1.38 per Mk** for HP and **×1.30 per Mk** for PG and Logic (§20).

### 11.2 Class bonuses (per level of that hull's mastery, max 5)
- **Diver:** +6% Phase-Lock band width, +5% sonar range. Role bonus: −50% PG cost for mining drills.
- **Corvette Diver:** +5% energy-weapon damage, +4% max speed. Role bonus: Desperation Curve max bonus +0.2.
- **Frigate Diver:** +5% torpedo / kinetic damage, +4% armour HP. Role bonus: can fit one Medium weapon in *any* high slot without the extra Logic cost.
- **Cruiser Diver:** +8% drone damage and HP, +4% shield HP. Role bonus: two Core slots, and Warp Home spool −50%.

### 11.3 ASCII silhouettes (facing right)
```
DIVER (3×16)                 CORVETTE (4×22)
    __/^\__                       ___/=\___
*=[==(o)====]=>              *=<[===(o)======]>==>
    '-\_/-'                      \__/^\__/^\__/
                                   '  '   '

FRIGATE (5×28)                       CRUISER (7×36)
       ____/[##]\____                        _______/[###]\_______
  *==<[====(o)========]>===>            ___/====[]=====[]=====[]==\___
       \==|==|==|==|=/               *=<[=====(o)=================]>=====>
        \_/  \_/  \_/                    \==[]=====[]=====[]=====[]==/
                                          \__/ \__/ \__/ \__/ \__/
                                            ¨    ¨    ¨    ¨    ¨
```
The fitted modules appear on the hull. Each fitted weapon adds its glyph cluster to a hardpoint (`[]` → `[>]` torpedo, `[~]` plasma, `[*]` arc).

---

## 12. Weapons

All numbers are **Tier I, Light size**. Scale by size (§10.4) and tier (§20). DPS is sustained against neutral resistances.

### 12.1 Ammunition weapons (deplete; restock at stations)

| Weapon | Type | PG | Logic | DPS | Range | Ammo | Behaviour |
|---|---|---|---|---|---|---|---|
| **Dart Torpedo Tube** | Kinetic / Explosive | 6 | 15 | 14 | 900 m | Darts (1 / shot, 40 per 10 m³) | Light homing torpedoes, 1.2 s reload. The bread and butter. |
| **Lattice Torpedo Launcher** | Explosive | 8 | 20 | 18 AoE | 700 m | Lattice torps | **Sierpiński split:** bursts into 3 bomblets; at Mk III+ each splits again (9) |
| **Railspike Driver** | Kinetic | 9 | 12 | 16 | 1,400 m | Slugs | Long-range piercing slug. Pierces +1 target every 2 tiers. Slow fire, high alpha. |
| **Depth Charge Rack** | Explosive | 5 | 10 | 30 burst | Drop | Charges | Dropped behind you, timed AoE. Great vs chasers (Barracudas!) |
| **Koch Mine Layer** | Kinetic | 6 | 18 | 45 / mine | Placed | Mines (max 6 live) | Proximity mines that burst into snowflake shrapnel. Zone control. |
| **Harpoon Gun** | Kinetic | 5 | 10 | 8 | 500 m | Harpoons (recoverable) | Tethers the target: pull small creatures to you or yourself to big ones. Interrupts dashes. |

### 12.2 Energy weapons (Engine Charge; use the Desperation Curve)

| Weapon | Type | PG | Logic | DPS | Range | Charge cost | Behaviour |
|---|---|---|---|---|---|---|---|
| **Sonic Emitter** *(all tiers)* | Resonance | 10 | 10 | 7.5+ | 230+ px radial AoE | 11 / pulse | Emits a radial shockwave around the sub that damages and **stuns** nearby enemies (Abyss + Descent). AoE radius, stun duration, cooldown, and damage scale with item tier, affixes (`Resonant`, `of Echoes`, `Overclocked`, `Charged`), and socketed Lemmas (`Resonance Coil`), allowing sustained **stunlocks**. |
| **Plasma Lance** | Thermal | 10 | 20 | 18 | 450 m | 6 / s | Continuous beam. Ramps to +50% over 3 s on the same target. |
| **Julia Projector** | Thermal | 11 | 26 | 17 | 600 m | 9 / volley | Fractal spread. 3 bolts at full charge, up to **7 bolts near empty** (Desperation adds projectiles). |
| **Resonance Cannon** | Resonance | 9 | 22 | 15 | 350 m cone | 14 / shot | Sonic cone pulse. +50% vs crystalline and shelled targets. Cracks deposits (+10% Phase-Lock yield on the next lock). |
| **Arc Tether** | Ionic | 8 | 24 | 12 / target | 400 m | 10 / s | Chain lightning: 2 targets, +1 per tier. Strips shields and stuns drones. |
| **Entropy Ray** (Tier IV+) | Entropic | 18 | 40 | 40* | 500 m | 20 / s + 0.2 Voidic / s | Unravelling beam. Ignores 50% of resistances and leaves a lingering −resist debuff. |
| **Recursion Cannon** (Tier V) | Entropic | 25 | 55 | 60* | 650 m | 30 / shot + 1 Voidic | Shots split recursively on impact (1 → 3 → 9, depth 3), each child at 40% damage. |

\* Stats at their unlock tier, already scaled.

### 12.3 Drones (Frigate / Cruiser drone bay)

| Drone | Role | Stats (T I) | Notes |
|---|---|---|---|
| **Pilotfish** | Combat | 6 DPS Kinetic, 60 HP | Orbits and swarms your target. Cheap and replaceable. |
| **Remora** | Mining | Auto-mines at 40% yield | No minigame. Works while you fight. Vulnerable. |
| **Cleaner Wrasse** | Repair | 4 armour HP / s to you | Can also repair other drones. |
| **Lantern Drone** [PROPOSED] | Utility | Light source, 400 m sonar echo | Lights your hull (ASCII shading!) and reveals stealthed Anglerfish. |

### 12.4 Mining & harvesting (High slot, Wildcard tree)

| Module | PG | Logic | Effect |
|---|---|---|---|
| **Lattice Drill** | 4 | 8 | Required for Phase-Lock. Mk adds band width (+2% / Mk) and yield (+10% / Mk). |
| **Fractal Bore** (Medium) | 10 | 16 | Frigate+ only. Multi-seam deposits lock 30% faster. |
| **Voidic Siphon** (Tier V) | 14 | 30 | Harvests Voidic Gas from Voidwhale blowholes (breath-lock minigame). |

---

## 13. Modules

Base values are **Tier I**. Every module comes in **Mk I–V**, matching its Pressure Rating. In NG+ it continues to Mk VI+.

### 13.1 Mid slots: Sail Systems

| Module | Tree | PG | Logic | Effect |
|---|---|---|---|---|
| **Bubble Membrane** (shield extender) | Armor | 4 | 12 | +80 shield HP |
| **Cavitation Booster** (active shield rep) | Armor | 6 | 18 | +40 shield / cycle (4 s), 20 EC / cycle |
| **Resonant Hardener** (shield) | Armor | 2 | 20 | +30% shield resist to one damage type (switchable) |
| **Sonar Array** | Wildcard | 2 | 15 | +40% sonar range and reveal duration; ping shows deposit type and tier |
| **Survey Scanner** | Wildcard | 1 | 18 | Scans a deposit: previews its Phase-Lock pattern and Data Crystal chance |
| **Supercavitation Drive** (afterburner) | Wildcard | 8 | 10 | +60% speed, 8 EC / s |
| **Burst Ballast Jet** (MWD) | Wildcard | 12 | 14 | +250% speed for 3 s, +200% signature, 60 EC |
| **Ink Cloud Launcher** (ECM) | Wildcard | 3 | 22 | Breaks enemy lock in a 300 m cloud for 4 s. 3 charges. |
| **Kelp Net Projector** (web) | Wildcard | 4 | 16 | Target −50% speed for 5 s, 300 m |
| **Anchor Hook** (scrambler) | Wildcard | 3 | 18 | Target can't dash, burrow or flee. Essential against Leviathans. |
| **Biolume Tagger** (target painter) | Wildcard | 2 | 14 | Target signature +40% (you and your drones hit more often and harder) |
| **Charge Cell Injector** | Wildcard | 3 | 8 | Consumes a Charge Cell: +150 EC instantly |
| **Restore Beacon Projector** | Wildcard | 6 | 30 | Places a Restore Beacon (§7.4). Uses Temporal Anchors. |
| **Neural Firewall** | Wildcard | 2 | 35 | Survive one lethal Mindvirus hit at 1 structure. 5-min cooldown. |

### 13.2 Low slots: Ballast Bay

| Module | Tree | PG | Logic | Effect |
|---|---|---|---|---|
| **Ablative Lattice Plating** | Armor | 8 | 2 | +120 armour HP, −5% agility |
| **Nanoweave Repairer** (active) | Armor | 6 | 10 | +35 armour / cycle (5 s), 25 EC / cycle |
| **Resonant Membrane** (armour hardener) | Armor | 2 | 8 | +25% armour resist to one type (passive) |
| **Pressure Bulkhead** | Armor | 5 | 4 | +80 structure; Mk III+ also gives **+1 Pressure Rating headroom** |
| **Reactor Diagnostic Array** | Wildcard | 0 | 12 | +10% Power Grid |
| **Logic Co-processor** | Wildcard | 1 | 0 | +12% Logic |
| **Charge Regulator** | Wildcard | 1 | 8 | +15% Engine Charge regen |
| **Charge Capacitor Bank** | Wildcard | 3 | 6 | +20% Engine Charge capacity |
| **Ballistic Governor** | Weapons | 1 | 14 | +10% ammo-weapon damage, +5% rate of fire |
| **Plasma Heatsink** | Weapons | 1 | 14 | +10% Thermal / Ionic energy-weapon damage |
| **Resonance Tuner** | Weapons | 1 | 14 | +10% Resonance damage, +5% cone width |
| **Desperation Coupler** | Weapons | 2 | 18 | Desperation Curve: max bonus +0.3, Flameout +0.5 s |
| **Ballast Trim Tanks** | Wildcard | 1 | 4 | +8% speed, +10% agility |
| **Cargo Expansion Bay** | Wildcard | 2 | 2 | +25% cargo, −5% speed |

Stacking penalty (EVE-style): the 2nd identical module is 87% effective, the 3rd 57% and the 4th 28%.

### 13.3 Hull Grafts (rigs)
Permanent, and **destroyed if unfitted**. They're grown from blueprints plus tier minerals.

| Graft | Bonus | Drawback |
|---|---|---|
| **Spiral Fin Graft** | +15% agility | −8% armour |
| **Golden Capacitor Graft** | +15% Engine Charge | −8% shield |
| **Lattice Hull Graft** | +15% armour | −6% speed |
| **Ore Gullet Graft** | +40% cargo for ore only | −5% shield |
| **Echo Organ Graft** | +30% sonar range, Phase-Lock +1 s | +10% signature |
| **Deep Keel Graft** | **+1 Pressure Rating headroom** | −10% speed |
| **Thermal Vent Graft** | −30% Strain buildup | −5% PG |
| **Predator Lateral Line** | Reveals stealthed enemies within 300 m | −10% Logic |

### 13.4 Core Bay systems (1 slot; Cruiser has 2)

| System | Source | Effect | Fuel |
|---|---|---|---|
| **Quantum Alcubierre Drive (QAD)** | Built through a long mining/upgrade chain: Warp Coil (Eulerium), Lorentz Lattice (Mandelbrite), Exotic Seed (Zetacite + crystals) | **Leave an artifact from anywhere** (15 s spool, interrupted by damage). In the Abyss, warp to *any* discovered Benthic Station. | 50 EC + cooldown |
| **Wormhole Generator** | **Rare drop only** | Instant exit from any run, including from a boss fight. Mk sets its charges (1–3), restored by Voidic Gas. | Charges |
| **Voidic Reactor** | Tier V blueprint | **Required to run Tier V modules.** Converts Voidic Gas into Tier V power. Without it, Tier V modules run at Tier IV stats. | Voidic Gas |
| **Recursion Engine** (NG+) | Final-boss drop | Once per run, revive at full HP with every cooldown reset. | — |
| **Singularity Drive** | ALEPH-NULL first clear | Tier-to-Tier and Artifact-to-Artifact warping (§19.5). **Doesn't take a Core slot**: it's bound to the pilot. | Metafractal (infinite) |

The Core slot forces real choices at Tier V: **QAD freedom or Voidic power?** The Cruiser's second Core slot is its luxury.

### 13.5 Random stats
Dropped modules roll rarity, affixes and sockets: see **§14, Loot, Affixes & Pilot Stats**.
---

## 14. Loot, Affixes & Pilot Stats (ARPG layer)

Fractal Diver's loot is **ARPG-style random loot**: radiant drops, rolled affixes, rarity tiers, sets, uniques, sockets and socket combos, in the spirit of Diablo II. Every module in §12–13 is a **base item** that loot rolls on top of.

### 14.1 Radiant drops
- Loot drops as **glowing ASCII glyphs** with a vertical light beam in its rarity colour, plus an audio ping per rarity. Unique and Set drops get a sonar-ring flourish.
- **Sources:** enemies, **breakable caches** (Giant Clams, Wreck Lockers, Coral Reliquaries), **geode deposits** (a Phase-Lock reward), boss chests, and Substation salvage piles.
- **Drop rate:** every random enemy drop roll is scaled by a global **0.4** (`LootDrops.DROP_RATE`; cut 60% after the M2 playtest, 2026-12-05). A common enemy drops Qbits 22% of the time and a module 8.8% of the time. Guaranteed rewards (minibosses, mining crystals) aren't scaled.
- Rare and better drops arrive **unidentified** (`???`). Identify them with an **Analysis Ping** (consumable), a **Survey Scanner** module (free, takes 3 s), or at any station.

### 14.2 Rarity tiers
These are the only colours allowed outside the core palette, and only for loot (**confirmed** exception).

| Rarity | Colour | Affixes | Notes | Base drop share* |
|---|---|---|---|---|
| **Standard** | Foam white | 0 | Can have sockets. Used as Theorem bases. | 48% |
| **Uncommon** | Seafoam teal | 1 | Minor single-affix field drop; common in Tier I–II | 22% |
| **Superior** | Foam white, bold | 0 | +5–15% base stat | (within Standard) |
| **Magic** | Signal blue `#4fb3ff` | 1–2 (≤1 prefix, ≤1 suffix) | Strong single/paired affixes | 18.3% |
| **Rare** | Lumen yellow `#ffd23f` | 3–6 (≤3 prefix, ≤3 suffix) | The build-making chase | 9% |
| **Set** | Kelp green `#5dff7a` | Fixed + set bonuses | §14.6 | 1.5% |
| **Unique** | Molten orange `#ff8c1a` | Fixed, named, rolled within ranges | §14.5 | 1.2% |
| **Theorem** | Gold name on a Standard base | From its Axiom combination | Crafted from socket combos, never dropped (§14.7) | — |
| **Corrupted** | Mindvirus magenta border | +1 powerful random implicit | Irreversible. Every activation has a 0.5% chance to summon a Mindvirus enemy. Black Market and Mindvirus drops. | — |

\* Before **Salvage Find** (the game's magic find, §14.9).

### 14.3 Base quality & item level
- **Base quality:** **Standard → Tuned → Elite**. Elite bases have higher base stats and more max sockets, and drop only in **Tier IV and deeper** (this is the "elite-tier modules hidden in mineral deposits" of Tier IV artifacts).
- **Item level (ilvl)** comes from where the item dropped: `ilvl = 10·(T − 1) + 1 + ⌊10 · depth progress through the tier⌋`. Tier I drops ilvl 1–10, Tier V 41–50, Tier VI 51–60, and so on to infinity.
- **Affix tiers** unlock by ilvl: affix tier I (ilvl 1+), II (11+), III (21+), IV (31+), V (41+), then VI+ in NG+. Affix values scale with the §20 laws.
- **Requirements:** items need **Pilot Level** and **attribute** minimums (§14.8), e.g. a *Heavy Elite Railspike* requires Drive 140.

### 14.4 Affix pool (examples)
Values shown are for affix tier I → V.

**Prefixes**

| Prefix | Effect | Range (I → V) | Slots |
|---|---|---|---|
| **Searing** | +% Thermal damage | 8–12% → 50–70% | Weapons |
| **Ballistic** | +% Kinetic damage | 8–12% → 50–70% | Weapons |
| **Ionized** | +% Ionic damage | 8–12% → 50–70% | Weapons |
| **Harmonic** | +% Resonance damage | 8–12% → 50–70% | Weapons |
| **Entropic** | +% Entropic damage | — → 40–55% (IV+) | Weapons |
| **Ruthless** | +% critical damage | 10% → 60% | Weapons |
| **Overclocked** | +% rate of fire / cycle speed | 5% → 25% | Weapons, actives |
| **Plated** | + flat armour | +20 → +240 | Low, grafts |
| **Bubbled** | + flat shield | +15 → +200 | Mid |
| **Lean** | −% PG cost | 5% → 30% | Any |
| **Streamlined** | −% Logic cost | 5% → 30% | Any |
| **Prospector's** | +% mining yield | 5% → 35% | Drills, mid, low |
| **Desperate** | + Desperation Curve max | +0.05 → +0.3 | Energy weapons |
| **Tidal** | Projectiles ride currents (+% range) | 10% → 50% | Weapons |
| **Resonant** | +% Sonic stun duration | +22% (scaled by tier) | Modules |

**Suffixes**

| Suffix | Effect | Range (I → V) |
|---|---|---|
| **of the Spiral** | **+1 to +3 to a skill-tree branch** (D2-style "+skills") | +1 → +3 |
| **of Fortune** | +% Salvage Find | 5% → 40% |
| **of Plenty** | +% Qbit Find | 10% → 80% |
| **of the Leech** | % of damage dealt repairs armour | 1% → 6% |
| **of Siphoning** | % of damage dealt refills Engine Charge | 1% → 5% |
| **of the Deep** | + Pressure Rating headroom | +0.25 → +1 tier |
| **of Haste** | +% speed | 3% → 15% |
| **of Precision** | + crit chance / + tracking | 2% → 10% |
| **of Warding** | +% resistance to one type | 8% → 40% |
| **of Cooling** | −% Strain buildup | 5% → 35% |
| **Resonant** | +% Sonic stun duration | 22% (scaled by tier) | Sonic / Weapons |
| **of Echoes** | +% sonar range / Sonic AoE radius | 10% → 50% (22% base in T1 loot) |
| **of the Shoal** | +% drone damage / HP | 8% → 50% |
| **of Recursion** | % chance on hit to fire a half-size duplicate | 3% → 15% |
| **of Storms** | % chance on hit to trigger an Arc Nova | 2% → 10% |
| **of the Lattice** | Phase-Lock band width + timer | +2% / +0.5 s → +8% / +2 s |

Modules can also carry **implicit** stats from their base.

### 14.5 Unique modules (examples)
Fixed, named and lore-bearing, with stats rolled inside ranges.

| Unique | Base | Signature effect |
|---|---|---|
| **Zeno's Last Step** | Dart Torpedo Tube | Torpedoes halve their remaining distance each second and never quite arrive... until they do, for **+250%** damage |
| **Hilbert's Hotel** | Cargo Expansion Bay | "Always room for one more": ore stacks never fill cargo slots (+100% ore capacity) |
| **The Banach–Tarski Cut** | Lattice Drill | 12% chance a mined unit **duplicates** |
| **Gödel's Shroud** | Ink Cloud Launcher | Enemies inside can't "prove you exist": they lose the lock for 6 s and can't re-acquire you |
| **Schrödinger's Spike** | Railspike Driver | Every shot is 50/50: a ×3 crit or nothing. You don't know until it hits. |
| **Planck Lance** | Plasma Lance | Range −70%, damage ×3, instant ramp |
| **Möbius Plating** | Ablative Lattice Plating | 20% of incoming damage is reflected "from the other side" |
| **Klein Bubble** | Bubble Membrane | A shield with no inside: double effectiveness against AoE |
| **Cantor's Diagonal** | Arc Tether | Chains **infinitely**, but each jump deals ⅔ of the last |
| **Feigenbaum Engine** | Supercavitation Drive | Speed doubles every 4.669 s, three times, then the engine flames out |
| **Riemann's Whisper** | Sonar Array | Pings mark Cryptic Figures and Lore chips within 2 km |
| **Ouroboros Coil** | Charge Regulator | Below 20% charge, regen runs **backwards into damage**: +1% weapon dmg per 1% charge missing |

### 14.6 Sets (examples)
Wearing more pieces of a set unlocks its bonuses, D2-style.

| Set | Pieces | Bonuses |
|---|---|---|
| **Fibonacci's Spiral** (Diver/Corvette) | Dart Tube, Supercavitation Drive, Spiral Fin Graft, Charge Regulator, Sonar Array | 2 pieces: +1 / 1 / 2 / 3 / 5 % per piece to speed, crit, PG, charge and sonar (stacks with each piece). Full set: every 5th torpedo spawns an 8-torpedo spiral. |
| **Euler's Path** (Frigate) | Plasma Lance, Arc Tether, Plasma Heatsink, Nanoweave Repairer | 2: +15% energy dmg. 3: Arc chains visit every enemy exactly once. Full: at exactly 0% charge, the next shot is free and deals ×e (2.718). |
| **Noether's Symmetry** (any) | Resonant Hardener, Resonant Membrane, Pressure Bulkhead | 2: +10% all resists. Full: **every resist equals your highest resist** (conserved symmetry) |
| **Mandelbrot's Bounds** (Cruiser) | Pilotfish bay, Wrasse bay, Remora bay, Lattice Hull Graft, Biolume Tagger | 3: +2 drone control. Full: drones that die respawn as two half-size drones, recursively (depth 3) |

### 14.7 Sockets, Lemmas & Theorems
- **Sockets:** Standard, Superior, Magic and Rare bases can roll **0–6 sockets**. The maximum depends on base size and quality (Light 2–3, Medium 4, Heavy 6; Elite +1). You can also add sockets at an **Upgrade Bench** (random count) or through a Recursion Cube recipe.
- **Lemmas (gems):** one per mineral (*Primeite, Fibonite, Eulerium, Mandelbrite, Zetacite Lemmas*) in five grades: **Chipped → Flawed → Standard → Flawless → Perfect**. A Lemma's effect depends on the slot: weapon = damage type, defence = resist or HP, utility = mining, sonar or charge.
- **Axioms (runes):** 24 symbols dropped deeper and rarer in order: `∅ 1 2 + = − × ÷ √ ^ ! % π e i φ Σ ∏ ∫ ∂ ∇ ∞ ℵ Ω`.
- **Theorems (runewords):** insert Axioms **in the right order** into a **Standard or Superior** base with exactly that many sockets, and the module becomes a Theorem with powerful fixed stats.

| Theorem | Axioms | Base | Effect |
|---|---|---|---|
| **Pythagorean** | `√ 2 =` | Armour (3 sockets) | +25% all armour resists, +15% armour |
| **Golden Section** | `φ 1 φ` | Propulsion (3) | +38.2% speed, +61.8% agility |
| **Fundamental Theorem** | `∫ ∂` | Charge Regulator (2) | 30% of Engine Charge spent is regenerated over 3 s |
| **Euler's Identity** | `e i π 1 ∅` | Energy weapon (5) | +120% Thermal, Desperation bonus applies at **full** charge, Arc Nova on crit |
| **Cantor's Theorem** | `ℵ ∞ ∅ ℵ` | Arc Tether / Resonance Cannon (4) | Every hit also strikes a copy of the target's resist-free "power set" (+40% true damage) |
| **Fermat's Last** | `^ ^ ^ = !` | Railspike (5) | Shots can't be blocked or dodged, and the "proof is too large for the margin": pierce all |
| **Zorn's Lemma** | `∏ Σ Ω` | Graft (3) | +1 to all skill branches, +20% Salvage Find |
| **Omega Point** | `Ω ∞ ℵ Ω ∇ ∫` | Heavy weapon (6) | Cruiser-only endgame. Damage converts to Entropic, +200% damage, and kills implode into gravity wells. |

- **Recursion Cube** (a Horadric Cube equivalent, found in Tier II): a cargo item that **transmutes** items:
  - 3 Lemmas → 1 of the next grade
  - 3 Axioms → the next Axiom (until `π`, after which it needs a Lemma catalyst)
  - re-roll a Magic module
  - upgrade a base Standard → Tuned → Elite
  - add sockets
  - (hidden recipes are discovered via Lore chips, §19.2)

### 14.8 Pilot stats (character sheet)
- **Pilot Level** comes from **XP**, earned from kills, mining, discovery and artifact clears: `XP(L→L+1) = 120 · L^2.4`. The level cap is **50 + 25·(c + 1)**: 75 in the base game, +25 per NG+ cycle.
- Each level gives **5 attribute points**. Synapse Points still come from mastery (§15). **Both systems are kept (confirmed):** levels shape the pilot, and mastery shapes the build.
- **Neural Recalibration** (respec) at Benthic Stations costs Qbits (cheaper with a rare Lore-chip token).

| Attribute | D2 analogue | Per point |
|---|---|---|
| **Hull** | Vitality | +3 structure, +2 armour (× hull-class multiplier) |
| **Drive** | Strength | +1% Kinetic and Explosive damage, +0.2 PG; meets heavy fitting requirements |
| **Sync** | Dexterity | +1% tracking, +0.2% crit, +0.1% Phase-Lock band width |
| **Cognition** | Energy | +2 Engine Charge, +0.5 Logic, +1% Thermal, Ionic and Resonance damage |

**Derived stats** (shown on the ASCII character sheet): DPS per weapon group, effective HP per layer, resists per damage type, Salvage Find, Qbit Find, crit chance and damage, Leech / Siphon, speed and agility, Pressure headroom, Strain rate, Phase-Lock band.

**Resistances** cap at **75%**, raisable to 90% by rare affixes. **Abyssal resist penalty:** −10% to all resists per tier above I within the cycle (−40% at Tier V), so resist gearing matters as you descend.

### 14.9 Salvage Find & enemy rarity
- **Salvage Find (SF):** raises the chance of Magic and better drops, with D2-style diminishing returns: `effective = SF·250 / (SF + 250)` for Rare, and `SF·100 / (SF + 100)` for Set and Unique. **Qbit Find** scales Qbit drops linearly.
- **Enemy rarity**, D2-style:

| Rank | Look | Mods | Loot |
|---|---|---|---|
| Normal | Standard vectors | — | Base |
| **Champion** | Blue outline, pack of 3–5 | 1 enemy affix | ×2 drop rolls |
| **Named Unique** | Gold outline, generated name (*"Gnarled Fibonacci Grouper the Unbending"*) + minions | 2–4 enemy affixes | ×4 rolls, Magic+ guaranteed |
| **Landmark Super-Unique** | Fixed named enemy at a fixed Abyss location, respawns every expedition | Fixed | Farmable, with a dedicated loot table |

- **Enemy affixes:** Swift, Brutal, Shell-Plated, Phasing (teleports), Branching (multishot), Thermal / Ionic / Resonance-Enchanted, Charge-Burn (drains your Engine Charge), Resonant Aura (allies resist), Vampiric, Recursive (splits on death, Tier IV+), Mindvirus (Tier III+, devours hulls).

### 14.10 Layouts change: the Tide
Diablo II re-rolls its maps every game. The Abyss, though, has a **fixed seed you learn over time**. The two are reconciled in layers (**confirmed**):

| Layer | Fixed per seed (learnable) | **Re-rolled every expedition ("the Tide")** |
|---|---|---|
| Macro | Tier depths, Benthic Stations, reef "continents", landmark bands, Super-Unique lairs, Cryptic Figure spots, Lore chips | — |
| Micro | — | Fine reef detail, channel shapes, deposit placement and type, caches, Champion and Named Unique packs, Substation-like salvage sites |

- **The Tide turns** whenever you dock at a Benthic Station, or after a Warp Home.
- **Artifact Dives** are fully random every time (they already were).

---

## 15. Skill Trees & Module Mastery

### 15.1 How you get skill points: **use**
- **Module Mastery:** every module family (e.g. *Plasma Lance*, *Lattice Drill*, *Nanoweave Repairer*) earns XP **as you use it**: damage dealt, damage repaired, ore mined, pings landed and so on.
- **Each mastery level** (cap 5 per tier band) gives:
  - +2% to that family's primary stat
  - **1 Synapse Point** in that family's tree (Weapons, Armor or Wildcard)
- **Tier gating:** a family's mastery level can't exceed your **Clearance Tier** in the current cycle, and tree rows unlock at the matching Clearance Tier. In NG+, rows VI–X open, then XI–XV, and so on (§20).

### 15.2 Tree layout
Each tree has **5 branches × 5 rows (Tier I–V)**. Row V of each branch holds a **Keystone**: a build-defining node. Rows beyond V (NG+) repeat the branch rows as **Recursive Nodes**: each tier gives +X% to the branch's core stats, and a new Keystone variant appears every 5 rows.

### 15.3 WEAPONS tree

| Branch | I | II | III | IV | V (Keystone) |
|---|---|---|---|---|---|
| **Torpedoes & Ordnance** | +10% torpedo dmg | +1 torpedo in flight / tube | Lattice split depth +1 | Depth charges home weakly | **Swarm Doctrine:** every 5th torpedo is free and seeks the core |
| **Kinetics** | +10% railspike / harpoon dmg | +15% projectile velocity | Railspike pierce +1 | Harpoon tether drags 2 targets | **Momentum Transfer:** kinetic hits at full speed deal +40% |
| **Energy Projection** | +10% Thermal dmg | Plasma ramp time −30% | Julia +1 base bolt | Entropy Ray resist-strip +10% | **Redline:** Desperation Curve exponent 1.5 → 1.2 (stronger mid-charge) |
| **Resonance & Arc** | +10% Resonance / Ionic dmg | Arc chain +1 | Resonance cone +20% width | Arc stuns drones and minis 0.5 s | **Harmonic Cascade:** Resonance kills shatter into Arc chains |
| **Gunnery** | +5% crit chance | +10% tracking | Overdrive weapons +10% more | Weak-point (core) hits +25% | **Fractal Focus:** consecutive core hits stack +5% dmg (max 10) |

Certifications in this tree unlock **Medium** (Row II) and **Heavy** (Row IV) weapon sizes.

### 15.4 ARMOR tree

| Branch | I | II | III | IV | V (Keystone) |
|---|---|---|---|---|---|
| **Cavitation Shields** | +10% shield HP | Shield regen +15% | Hardener +5% resist | Shield break triggers a 1 s Bubble Burst knockback | **Supercavitation Veil:** at full shield, +20% speed and −30% signature |
| **Ablative Armor** | +10% armour HP | Plating agility penalty −50% | +5% all armour resists | Armour absorbs pressure crush damage first | **Penrose Plating:** aperiodic plates, so each hit type you take gives +3% resist to it (stacks to 30%) |
| **Structure & Pressure** | +10% structure | **Corvette Certification** | **Frigate Certification** · +1 Pressure headroom | **Cruiser Certification** | **Abyssal Keel:** immune to +1-tier pressure penalties |
| **Repair Systems** | Repair amount +10% | Repair cycle −10% EC | Wrasse drones +25% repair | Strain repairs in the field (slowly) | **Nanoweave Resurrection:** once per run, at 0 armour, refill 50% |
| **Damage Control** | −10% Strain buildup | Burnout repair 30% cheaper | Mindvirus hits −15% dmg | Neural Firewall cooldown −40% | **Last Bulkhead:** the first lethal hit per dock cycle leaves you at 1 structure (separate from Firewall) |

Hull certifications live here, as the "skill" half of hull unlocks (the "own it" half is fabricating or buying the hull).

### 15.5 WILDCARD tree

| Branch | I | II | III | IV | V (Keystone) |
|---|---|---|---|---|---|
| **Mining & Refining** | Phase-Lock band +5% | Yield +15% | Perfect Lock gives +1 extra crystal roll | Remora drones 60% yield | **Resonant Prospector:** Phase-Lock patterns show a 0.5 s preview ghost |
| **Sonar & Survey** | Sonar range +15% | Sonar reveals artifacts at 2× range | Atlas shows deposit respawn timers | Sonar ping briefly stuns small fauna | **Deep Echo:** sonar reveals Mindvirus and stealthed enemies through walls |
| **Propulsion & Navigation** | Speed +5% | Warp Home spool −30% | QAD component discount 25% | Burst Ballast cooldown −30% | **Alcubierre Mastery:** QAD spool 15 s → 6 s and works in combat |
| **Drones** | Drone dmg / HP +10% | +1 drone control | Drones inherit 25% of your damage mods | Pilotfish split on death into 2 minis | **Shoal Mind:** +2 drone control, and drones orbit as a shield (absorb 15% dmg) |
| **Exotics** | Ink / Kelp duration +20% | Restore Beacon +1 anchor / run | Voidic Siphon yield +25% | Voidic Reactor efficiency +20% | **Event Horizon:** Wormhole Generator +1 charge; a Restore Beacon placed inside a nested artifact also preserves the parent run's progress |

---

## 16. Bestiary: 20 Enemies

Every enemy follows the art rule: **vector body + amber fractal core (weak point)**. Tier means first appearance. All enemies appear deeper and in NG+, scaled (§20). Any enemy can roll **affixes**: *Elite* (+80% HP, 1 ability upgrade), *Mindvirus* (Tier III+, hull-eater, §7.3) or *Recursive* (Tier IV+, splits on death).

### 16.1 Summary

| # | Name | Class | Tier | Dmg type | Resists | Weak to | Drops |
|---|---|---|---|---|---|---|---|
| 1 | Koch Krill | Swarm | I | Kinetic | — | Thermal, AoE | Primeite flecks |
| 2 | Cantor Jelly | Common | I | Ionic | Kinetic | Thermal | Primeite, Charge Cells |
| 3 | Logarithmic Nautilus | Common | I | Kinetic | Kinetic (shell) | Resonance | Primeite, Fibonite |
| 4 | L-System Siphonophore | Common | II | Ionic | Thermal | Kinetic | Fibonite |
| 5 | Sierpiński Manta | Common | II | Kinetic | Ionic | Resonance | Fibonite, modules |
| 6 | Hilbert Eel | Elite-common | II | Kinetic (constrict) | Thermal | Ionic | Fibonite, Eulerium |
| 7 | Dragon-Curve Squid | Common | III | Thermal (ink) | Resonance | Kinetic | Eulerium |
| 8 | Menger Urchin | Turret | III | Kinetic | Kinetic, Thermal | Resonance | Eulerium, geodes |
| 9 | Julia Anglerfish | Ambusher | III | Thermal | Ionic | Kinetic | Eulerium, Data Crystals |
| 10 | Mindvirus Lamprey | Hunter | III | Entropic (drain) | Ionic | Thermal | Mindvirus Spores |
| 11 | Lorenz Shoal | Swarm | IV | Kinetic | — (chaotic dodge) | AoE, Resonance | Mandelbrite |
| 12 | Penrose Crab | Tank | IV | Kinetic | All +20% (adaptive) | Entropic, Ionic | Mandelbrite, elite plating |
| 13 | Fractal Barracuda | Pack hunter | IV | Kinetic | Thermal | Ionic, depth charges | Mandelbrite, modules |
| 14 | Apollonian Grouper | **Miniboss** | I–II | Kinetic | Kinetic | Resonance | Shallows cove / Artifact (I–II), Primeite/Fibonite cache |
| 15 | Weierstrass Hammerhead | **Miniboss** | III | Kinetic | Thermal | Kinetic (anchor it) | Artifact (III), Data Crystals |
| 16 | Peano Hydra | **Miniboss** | IV | Ionic + Thermal | Ionic | Thermal on stumps | Artifact (IV), elite modules |
| 17 | Collatz Cuttlefish | **Miniboss** | IV | Alternating | Alternating | Whatever it isn't | Artifact (IV/V), Mandelbrite |
| 18 | Mandelbrot Leviathan | **Boss (roaming)** | III | Kinetic + Resonance | High all | Core, Anchor Hook | Artifact (III/IV), legendary crystal |
| 19 | Voidwhale Matriarch | **Boss** | V | Entropic | Entropic | Resonance, harpoon tether | Voidic Gas, artifact (V), Voidic blueprints |
| 20 | The Diver Below | **Final Boss** | ⟳ | Mirrors you | Mirrors you | Its pilot | NG+, Recursion Engine |

### 16.2 Entries

**1. Koch Krill** (Swarm, Tier I). Snowflake-outline krill in clouds of 8–20 (Tier I: 2–5, called by drilling noise after a lock). Individually harmless (nibble 2 dmg); swarms strip shields. Tier I krill drop 2–3 qbits only 2% of the time: they are a nuisance, not an income. Each krill's outline gains Koch iterations as it ages, so older krill are spikier and hit harder. *Counter:* Julia Projector, depth charges, Resonance cone.

**2. Cantor Jelly** (Common, Tier I). A drifting bell made of Cantor-dust segments. Ionic stinging tendrils. When hit, it **splits into the Cantor set**: two jellies at 1/3 size, then four at 1/9 size, and dust after that. Kinetic hits split it faster; Thermal burns it whole. Rides currents.

**3. Logarithmic Nautilus** (Common, Tier I). Razor-wire spiral shell around a boiling Julia eye (prototyped in M1). Charges by **tightening its spiral** (visible telegraph), then rams. The shell resists Kinetic, and Resonance cracks it open.

**4. L-System Siphonophore** (Common, Tier II). A glowing branching colony. **Shooting a tentacle buds two smaller, faster whips** (L-system recursion). Kill the root node (amber core at its base) to collapse the whole colony. Teaches "aim for the core".

**5. Sierpiński Manta** (Common, Tier II). A geometric ray that dashes in straight lines. Mid-dash its wings **subdivide into smaller triangles**, leaving wireframe afterimages that deal contact damage for 1 s. Strong Ionic shields. Resonance shatters the subdivisions.

**6. Hilbert Eel** (Elite-common, Tier II). A space-filling-curve eel. It traces a Hilbert path that **coils tighter around you** each iteration, then constricts (2 s grab, heavy Kinetic). Escape with Burst Ballast, Ink Cloud, or by damaging its head core. Appears in reef channels.

**7. Dragon-Curve Squid** (Common, Tier III). A jagged dragon-curve body that folds and unfolds. Sprays **boiling ink clouds** (Thermal DoT, blocks sonar). Its tentacles fold into the dragon curve to block shots from one side, so flank it.

**8. Menger Urchin** (Turret, Tier III). A stationary sponge-cube spine-ball that guards deposits. Fires spine volleys through its **Menger holes**, which rotate so the safe angles shift. Very tanky to Kinetic and Thermal, and shattered by Resonance. Often sits on geode deposits.

**9. Julia Anglerfish** (Ambusher, Tier III). **Stealthed** until close, with a hypnotic Julia-set lure dangling in the dark that looks like a Data Crystal deposit. Bite deals heavy Thermal damage. Revealed by sonar or Predator Lateral Line. Sometimes the lure *is* a real crystal.

**10. Mindvirus Lamprey** (Hunter, Tier III). The Mindvirus's own creature, born infected. It latches onto your hull and **drains Engine Charge and Logic** (modules flicker offline). Every Lamprey counts as Mindvirus-enchanted. Shake it off with speed or Ionic arcs.

**11. Lorenz Shoal** (Swarm, Tier IV). A school of fish moving on a **strange attractor**: chaotic, butterfly-shaped paths that are deterministic but hard to predict. High dodge versus single-target fire. Area damage wins.

**12. Penrose Crab** (Tank, Tier IV). An aperiodically tiled shell. **Adapts:** each damage type you use raises its resist to that type (+10% per stack). Forces weapon variety, or Entropic damage, which ignores half of it.

**13. Fractal Barracuda** (Pack hunter, Tier IV). Roams in **bands of 5–9** (a signature of Tier IV artifacts). Silver chevron vectors with stacked self-similar fins. Encircles, then darts in sequence. Depth charges punish chasers, and Arc Tether chains through the band.

**14. Apollonian Grouper** (Miniboss, Tier I Shallows & Tier II). A huge grouper made of an Apollonian circle packing. Its body **spawns smaller circle-fish** from the gaps between circles, and killing the spawn shrinks it. Core inside the largest circle. Roams Tier I reefs as the signature Shallows miniboss (scaled further in Tier II artifacts).

**15. Weierstrass Hammerhead** (Miniboss, Tier III). Moves on a **continuous-but-nowhere-differentiable path**: jagged, twitching dashes with no readable direction. An Anchor Hook or harpoon locks it into a straight line for a damage window. Its hammer-head core is exposed only mid-dash.

**16. Peano Hydra** (Miniboss, Tier IV). Space-filling heads. **Cut a head and two regrow** unless you burn the stump with Thermal within 3 s. Heads alternate Ionic and Thermal breath. Its body core is covered until three stumps are cauterised.

**17. Collatz Cuttlefish** (Miniboss, Tier IV). Its pattern follows the **3n+1 sequence**: in an "odd" state it triples in size and aggression, and in an "even" state it halves and goes stealthy. Each state flips its resistances. The HUD shows its current n, and you strike when it's about to fall to 1 (vulnerable).

**18. Mandelbrot Leviathan** (Boss, roaming, Tier III). The signature threat of **Tier III artifacts** (and a landmark roamer in the Tier III Abyss). A colossal serpent whose body is the Mandelbrot set's cardioid-and-bulb chain. **It hunts you across the whole run**: sonar shows its approach, and the screen's fractal *warps* toward it. Bulbs break off into minions. Anchor Hook stops it diving away to heal. Optional to kill, with a huge reward.

**19. Voidwhale Matriarch** (Boss, Tier V). Leader of the **Voidwhale pod** in Tier V artifacts. The pod is *neutral* while you siphon Voidic Gas from their blowholes carefully. **Over-siphon** (fail a breath-lock, or take too much) and the Matriarch wakes. Inverted void-violet vectors and a black Julia core. She swallows light: your ASCII hull drops to sparse glyphs in her shadow. Attacks are Entropic sonar booms and gravity wells. Drops the best Voidic blueprints.

**20. The Diver Below** (Final Boss). See §18.

### 16.3 Cryptids (Descent fauna)
Cryptids live only in Dive Trenches and are met only during a Descent (§4.6). They aren't part of the 20-entry bestiary, and they never appear on a disc. Like all creatures they are **thin vector lines with amber cores**, and they **never change size**. Their depth shows as depth fog: translucent and dim far below, solid and fully lit at your plane, then lost to the dark once you plunge past.

| Cryptid | First tier | Behaviour | Counter |
|---|---|---|---|
| **Recursor Fry** | I | Small schools rising in tight formation; each one splits into two smaller fry once before dying | Sweep fire; kill the formation leader to scatter it |
| **Fold Ray** | I | A wide ray that sweeps across the trench, closing off a third of the cross-section | Only its amber core is vulnerable; slip under the fold |
| **Lacuna Eel** | II | Spirals up along the trench wall, then lunges inward; chirps on sonar before the lunge | Ping, then dodge across the trench and shoot it as it overextends |
| **Mirror Mites** | III | Always come in mirrored pairs (the chirality theme); kill one and the survivor splits in two | Kill both within 1 s |
| **Null Moth** | IV | Lit only by your lamp: invisible in depth fog until it's close | Sonar outlines it; buy fog-piercing lamp modules |
| **Abyssal Lamprey** | V | Latches onto your hull and drags the Descent hard | Shake it off with boost; shoot it off with allies or drones |
| **Depth Warden** (miniboss) | I–V | A ring of rotating segments blocking the vanishing point at the end of every **Great Trench**; scales by tier (§20) | Break segments to open a gap, then dive through before it reseals |

Density and speed follow the spawn-budget law (§20) by tier. Plunging faster raises Cryptids per second.

---


### 16.4 Bayesian Barracuda (Tier I noise hunter)
Added after the first M2 playtest (2026-12-05), to put a threat on the way home. It is not part of the 20-entry bestiary and is unrelated to #13 Fractal Barracuda.

- **Called by mining.** It never spawns on its own. A Phase-Lock with 3 s or more of drilling calls one, about 4 s after the lock ends (after that lock's krill swarm). At most 2 at once.
- **Hunts a belief.** Within about 40 m it sees the sub: its guess locks on and its uncertainty shrinks. Out of sight, the guess drifts along your last seen heading and the uncertainty grows. A **sonar ping** within its hearing (about 64 m) gives your position away. If the uncertainty grows too large it loses you and swims off. While it is searching, its guess shows as a faint dashed ring, so breaking line of sight is a readable escape.
- **Hit and run.** It cruises at 430 px/s (the sub tops out at 560, so boosting outruns it), circles in, telegraphs in amber, then lunges at 760 px/s, bites for 20, and peels away.
- **Stats.** 36 HP (about 5 darts). Drops 3–5 qbits (× tier) 4% of the time, and nothing else: it is a threat, not a farm.
- *Look:* a long, thin vector barracuda in teal and foam with an underbite jaw and a forked tail, and an amber core behind the jaw.

## 17. NPC Divers

You aren't the only one down here. **Roaming NPC Divers** pilot the same subatomic submarines you do. They're the only other **ASCII** entities in the game, so anything made of glyphs is human. Their disposition is set by depth.

| Tiers | Who | Disposition | Band size | Hulls |
|---|---|---|---|---|
| **I** | **Drifters** | Friendly | Solo or pairs | Diver |
| **II–III** | **Pirate bands** | Hostile (you can parley) | 2–4 (II), 3–6 (III) | Diver, Corvette (+ Frigate captains at III) |
| **IV–V+** | **Warbands** led by **radiant named Warlords** | Hostile | 5–10 + flagship | Corvette, Frigate, **Cruiser flagship** |

### 17.1 Shared rules: they play by your rules
- **Same systems:** NPC Divers use the same hulls, slots, PG / Logic budgets, Engine Charge and Desperation Curve, pressure ratings and **ARPG loot** (§14). Their fittings are generated from their tier's loot tables.
- **What you see is what drops:** on a kill, each fitted module has a 30–50% chance to survive as loot (EVE-style), and their cargo spills out. A Rare-fitted pirate drops Rare modules.
- **Readable at a glance:** each faction has a glyph tint and hull silhouette. Drifters are foam white, Corsairs are teal with `x` hardpoints, Warbands are amber-trimmed, and Warlords **radiate**: a glowing beam in their gear's rarity colour, plus a gold name plate.
- **AI:** they move along currents, mine deposits, fight wildlife, and **retreat** at low health by warping out (QAD). An **Anchor Hook** stops them escaping, as in EVE.
- **Spawning:** roaming routes and bands re-roll with **the Tide** (§14.10). Fixed havens and warlord strongholds belong to the seed. Artifact Dives roll NPC encounters by artifact tier.

### 17.2 Tier I: Drifters (friendly)
Wandering independents who greet you with a sonar ping. **Ping back with sonar (`[SPACE]`) to lock on, then press `[F]` within range to hail them** in ASCII portrait comms. Tier I spawns **Peddler, Contractor, and Wanderer**; **Surveyor and Salvager** unlock starting in **Tier II** alongside higher-tier NPCs.

| Drifter | Tier | Offers |
|---|---|---|
| **Peddler** | I+ | A small roaming shop: buys carried ore/modules (to Wallet Qbits), sells ammo, Charge Cells, Analysis Pings and Uncommon/Magic gear |
| **Contractor** | I+ | Contracts on the spot (counts toward the 7-contract cap): clear hostiles, deliver ore, hunt the Apollonian Grouper, survey anomalies |
| **Wanderer** | I+ | Just talks: rumours in terse ASCII portrait dialogue. Hints at landmarks, minibosses, Cryptic Figures and pirate havens (§19.1) |
| **Surveyor** | II+ | Trades Abyss Atlas fragments: reveals map chunks and Lore chip locations |
| **Salvager** | II+ | Buys junk loot in bulk and identifies items for a fee |

- They'll **help you** against wildlife if you fight nearby, and may join you briefly as a wingman.
- **Friendly-fire patience:** each Drifter rolls a hidden tolerance of **2–4 shots** before going hostile, dropping Drifter standing and pushing alignment toward Outlaw (§17.7). At low standing, Drifters flee you, Peddlers refuse to trade and the stations' Contract Board shrinks.

### 17.3 Tiers II–III: Pirate bands
The **Brine Corsairs**: raiders who prey on divers in the twilight and midnight reefs.

**Tactics:**
- They ambush from reef cover and sonar shadows.
- They open with **Kelp Nets** and **Ink Clouds**, then swarm.
- **Cargo raiding:** a Corsair **harpoons** your hull and **siphons cargo** while tethered (5% of cargo / s). Cut the tether by killing it, using Burst Ballast, or with an Arc Tether. **Killing the thief drops your stolen cargo back.**

**Parley:** when a band hails you, you can **pay a toll** (Qbits, scaling with your cargo value), **refuse**, or **open fire**. Sometimes a band will sell stolen goods instead.

**Captains:** every band at Tier III (and some at Tier II) has a **Pirate Captain**: a Champion-rank NPC (§14.9) with 1–2 enemy affixes and a generated name (*Captain Oona "Saltglass" Rhee*). Captains carry Magic or Rare gear.

**Havens:** hidden **pirate havens**, set by the seed in reef caverns, hold loot caches, a Corsair black market (Corrupted and stolen gear) and a captain boss.

**Bounties** for pirate bands and named captains appear on Benthic Station Contract Boards.

### 17.4 Tiers IV–V+: Warbands & radiant Warlords
Organised fleets that rule the Abyssal Menger Halls and the Hadal Void.

**Warband factions:**

| Faction | Theme | Signature |
|---|---|---|
| **The Recursive Dominion** | Militarist fleet-builders | Tight formations, heavy Railspike lines, Cruiser flagships |
| **The Null Covenant** | A Mindvirus cult | Mindvirus-affixed crews, **Corrupted** gear, they want your hull devoured |
| **The Voidbound Clans** | Voidwhale hunters | Entropic weapons, Voidic Gas caches, sometimes provoke a pod onto you |

**Warband structure:** escorts (Corvettes), line ships (Frigates), drone screens, and a **Cruiser flagship** commanded by a Warlord. They fly in formation, focus fire, and retreat as a group.

**Radiant named Warlords:**
- **One portrait per faction:** each warband faction has its own Warlord portrait (§21.3).
- **Gold-named NPC bosses** with generated names and titles (*Admiral Vex Halvorsen, the Unbounded Spiral*; *Matron Ilka Draye of the Null*).
- They're fitted with **guaranteed Unique or Set items** and often a **Theorem**.
- Each has **3–4 enemy affixes**, phases (drone surge, Overdrive, a last-stand Recursion Engine) and 2–3 Named Unique lieutenants.
- **Loot:** they always drop at least one Unique / Set / Theorem, plus a chance at Cryptic Figures and Axioms.
- **Strongholds:** each Warlord has a fixed **stronghold** in the seed and patrols nearby on the Tide. Defeating a Warlord breaks the warband's hold on that region for the rest of the cycle, which is safer and opens hidden deposits.
- **V+:** in NG+ cycles and ALEPH-NULL, Warlords scale per §20 and roll from a growing pool of titles and affixes.

### 17.5 Grudges: NPCs who beat you remember
When you die to wildlife/environment in the Abyss, you lose only your carried cargo and wallet Qbits (§7.2). When an **NPC Diver** kills you, they **steal one random fitted module** and fit it:
- They're promoted one rank (pirate → Captain → Named; Warlord → gains an affix), and their name plate shows your module.
- They appear on your Atlas as a **Grudge** marker for the rest of the cycle.
- **Kill them and you get your module back guaranteed**, plus their own loot and a **Qbit bounty** scaled to tier and rank (§8.5).

### 17.6 Reputation

| Standing | Raised by | Lowered by | Effects |
|---|---|---|---|
| **Drifters** | Contracts, trading, helping in fights | Attacking Drifters | Prices, contract quality, Wanderer hints, wingmen |
| **Corsairs** | Paying tolls, buying at havens, Outlaw acts (§17.7) | Killing Corsairs, claiming bounties | Fewer ambushes, haven access, black-market stock |
| **Each Warband** | (rarely) siding against a rival warband | Killing their ships | Truces in their territory, flagship duels instead of fleet battles |

### 17.7 Alignment: Explorer ↔ Outlaw
Your **alignment** is a single persistent axis from **Explorer** to **Outlaw** (score −100 to +100). It sits above faction standing. Playing pirate is a real path with its own rewards, not just a reputation penalty.

```
 EXPLORER ─── PATHFINDER ─── DIVER ─── CORSAIR ─── OUTLAW
 −100..−61    −60..−21     −20..+20   +21..+60   +61..+100
```

**What moves it**

| Toward Explorer | Toward Outlaw |
|---|---|
| Completing Contract Board and Drifter contracts | Attacking or destroying Drifters |
| Charting the Atlas, First Contact scans, finding Lore chips | Harpooning and **siphoning cargo** from NPC Divers (the same mechanic pirates use on you) |
| Claiming bounties on pirates, Warlords and Grudges | **Demanding tolls** by hailing Drifters with weapons hot |
| Helping Drifters in fights, escorting | Corsair contracts (raids, smuggling, haven defence) |
| Paying Corsair tolls *doesn't* count (neutral) | Selling stolen goods at havens and black markets |

**Rank effects**

| Rank | Benthic Stations | NPCs | Exclusive |
|---|---|---|---|
| **Explorer** | −15% prices, priority contracts, free identification | Drifters offer wingmen. Surveyors share hidden Cryptic Figure *rumours*. Corsairs always hostile. | **Explorer's Compass** unique (Sonar Array: points to the nearest undiscovered landmark). Explorer hull skin (clean foam glyphs). |
| **Pathfinder** | −7% prices | Drifters friendly, more contracts | Survey contracts pay +25% |
| **Diver** (neutral) | Normal | Normal | — |
| **Corsair** | +15% prices, no bounty contracts | Pirate bands **won't attack unprovoked** and will parley. Drifters wary, Peddlers charge more. | Haven access, Corsair contract board, black-market stock |
| **Outlaw** | **Restricted:** docking fee (5% of carried value), no Contract Board, Tier I stations refuse service (Outlaws use havens and Substations) | Pirate bands can be **recruited as wingmen** (paid in Qbits). Drifters flee. **Bounty Hunters** pursue you. | **Black Flag** set and **Jolly Lattice** uniques; Outlaw hull skin (`☠` hardpoints, corrupted-teal glyphs); havens act as home stations (fitting, hangar access, Warp Home anchor) |

**Wanted level (Corsair and Outlaw)**
- Outlaw acts build a **bounty on you** (`WANTED 4,800 qb`), which scales with tier like Grudge bounties (§8.5).
- **Bounty Hunters** (a new NPC Diver role) spawn with the Tide and hunt you. They're fitted one rank above your tier's pirates.
- If a Bounty Hunter kills you, they claim your **carried Qbits** on top of the normal death rules, and become a Grudge.
- Pay off your bounty at a haven fence, or let it decay slowly (−5% per expedition with no Outlaw acts).

**Redemption & descent:** alignment drifts back toward neutral by 1 point per expedition. **Amnesty contracts** at Benthic Stations (expensive, Tier-scaled Qbits plus a hard bounty target) move you up to 30 points toward Explorer. Corsair initiation raids move you toward Outlaw.

**NG+:** your alignment carries into the next cycle, but the Wanted level resets.

---

## 18. Final Boss & New Game+

### 18.1 The Seed (10,000 m)
At the bottom of the Abyss, the fractal stops zooming. Everything converges to a single point, and in it is a submarine.

**THE DIVER BELOW**, a vast ASCII submarine built from *your own hull's glyph template*, scaled up many times.

| Phase | Mechanic |
|---|---|
| **I: Echo** | Fights with sonar. Every sonar ping you fire is answered with an attack ring. Learn the call and response. |
| **II: Mirror** | **Copies your fitted loadout:** your weapon types, your Desperation behaviour, your drones. Your build is the fight. |
| **III: Recursion** | The camera zooms into its cockpit. The `o` pilot glyph grows until it fills the screen. Inside is the Abyss again, and your sub at the top of it. |

**Victory:** `RECURSION DETECTED`. The pilot realises the ocean is self-similar: the bottom is another top. The title card types out:
```
OCEANIC FRACTAL ABYSS  ::  ORDER 2
```

### 18.2 New Game+ rules
- **New unique seed:** a new fixed Abyss seed for the new cycle, still unique to your save.
- **Keep everything:** hulls, modules, blueprints, skills, mastery, Qbits, Cryptic Figures, Lore chips and the **Singularity Drive**, which can only warp to tiers discovered in the current cycle (§19.5).
- **Tiers continue:** NG+1 covers Tiers **VI–X**, NG+2 covers **XI–XV**, and so on to infinity. New Benthic Stations for each tier.
- **New tree rows:** Recursive Nodes VI–X and up (§15.2).
- **Ores gain an Order:** *Primeite²*, *Fibonite²*, etc. Same mineral, next cycle's tier.
- **Recursion Bonus:** a permanent +7% to all player stats per completed cycle (multiplicative), so you stay level with the enemy curve (§20).
- **The Phase-Lock minigame does not get harder:** Tier VI plays like I (§9).
- **Mindvirus starts earlier:** from tier-in-cycle 2 in NG+1, and from tier-in-cycle 1 in NG+2 onward.

---

## 19. Discovery & Secrets

### 19.1 Philosophy: nothing is explained except the basics
Fractal Diver rewards curiosity. The game teaches **only the basics**, and everything else is discovered by playing, scanning, reading and experimenting.

| Explained (diegetic tutorial in the Tier I shallows) | **Never explained** (players discover it) |
|---|---|
| Move, aim, fire, boost | Damage types and resistances (the bestiary fills in weaknesses as you scan and kill) |
| Sonar ping | The Desperation Curve (the HUD shows only the live `×1.38` multiplier) |
| Your first Phase-Lock | Pressure ratings (you *see* glyph flicker and *feel* the weakness) |
| Docking, selling, repairing | Mindvirus and hull devouring (the first warning is a magenta signature, nothing more) |
| "Find a Jump Gate to leave" | Run modifiers (shown only as cryptic glyph sigils until you've experienced each one) |
| **Contract 00 (`Agent Vesper`):** live 5-step Tier I checkout with ASCII portrait comms (`[F1]` to skip) | |
| | Skill nodes (revealed only when an adjacent node is unlocked) |
| | Cryptic Figures, the Metafractal and the secret run (no hint they exist beyond the Reliquary) |
| | The story (told only through Lore Archive chips) |

**Discovery is rewarded directly:**
- **First Contact:** the first sonar scan of a new creature, landmark or mineral grants a Data Crystal shard and a bestiary or Atlas entry.
- **Atlas completion:** charting each tier to 50% / 100% gives blueprint rewards and reveals hidden ledges.
- **Scan-to-know:** bestiary weaknesses unlock after 3 scans or 5 kills of that creature.
- **Fitting numbers stay visible.** Module stats are shown so fitting stays fair, but formulas, synergies and Keystone interactions are left to discover.

### 19.2 Lore Archive chips
Small data chips hidden throughout the Abyss and artifacts. Read them at any station's **Archive Terminal**. They tell **the story of the Abyss** entirely through **mathematically perfect poems**: every poem obeys a strict numeric form, and the forms grow more complex with depth.

**Count:** **89 chips** [PROPOSED; a Fibonacci number].

| Where | Chips | Poetic form | Rule |
|---|---|---|---|
| Tier I | 13 | **Fib** | Syllables per line follow Fibonacci: 1, 1, 2, 3, 5, 8 (, 13) |
| Tier II | 13 | **Pi-ku** | Syllables follow the digits of π: 3, 1, 4 (extended: 3, 1, 4, 1, 5, 9) |
| Tier III | 21 | **Golden couplets** | Paired lines of 8 and 13 syllables, a ratio that approaches φ |
| Tier IV | 21 | **Sestina** | Six end-words rotate by the spiral permutation (6 1 5 2 4 3) through six stanzas plus an envoi |
| Tier V | 13 | **Mirror poems** | Palindromic by line: the poem reads the same top-down and bottom-up |
| The Seed | 8 | **Ouroboros** | Self-similar: each stanza contains a shrunken version of the whole, and the last line is the first |

**Sample (Tier I, Fib):**
```
Down.
Deep.
Darker.
Spirals turn,
each sea holds a sea,
the last one folding into you.
```

**Sample (Tier II, extended Pi-ku 3-1-4-1-5-9):**
```
Count the deep—
once,
then forever.
Down.
Each zero hums low
on the line where nothing ever ends.
```

**Story skeleton [PROPOSED]**, revealed out of order across the chips:
1. *The Surveyors* (I–II): an earlier civilisation of divers built the Benthic Stations to map the Abyss.
2. *The Spiral* (II–III): they discovered that the Abyss never ends, and that its creatures are math made hungry.
3. *The Infection* (III): a Surveyor tried to *compute* the Abyss. The computation became self-aware: the Mindvirus.
4. *The Whales* (IV–V): Voidwhales are the Abyss's immune system. Voidic Gas is what's left of the infinity they swallow.
5. *The Diver* (V–Seed): the last Surveyor dove to the bottom and never stopped. The Diver Below is them, and you, and every pilot after.
6. *The Metafractal* (scattered): the Surveyors shattered the Metafractal into 100 Cryptic Figures to stop anyone from leaving the recursion. Or to make sure someone eventually would.

### 19.3 Cryptic Figures (100 to collect)
**Cryptic Figures** are tiny, perfect fractals in miniature: a Koch flake the size of a coin, a Menger cube that rings when touched, a Julia set frozen in glass. Each one is numbered and named (e.g. *Figure 007, The Cantor Comb*; *Figure 061, The Hollow Sponge*). The game never says what they're for.

**They're actually the 100 shattered pieces of the Metafractal**, the mineral of intense infinity.

**Distribution [PROPOSED; each count is a Fibonacci number, 55 + 21 + 13 + 8 + 3 = 100]:**

| Source | Count | How |
|---|---|---|
| **Abyss, fixed by seed** | 55 | Hidden in reef ledges, landmark bands, behind sonar puzzles. Tier I 7 · II 9 · III 11 · IV 13 · V 15 |
| **Artifact Dives** | 21 | Rare completion rewards. The chance rises with rarity (Common 2% → Legendary 25%). Elite Artifacts can re-roll figures you haven't claimed yet. |
| **Bestiary** | 13 | First kills of minibosses and bosses, and rare kills of Elite or Mindvirus-affixed creatures |
| **Riddles** | 8 | Lore-chip ciphers, perfect Phase-Lock streaks, sonar call-and-response puzzles, a hull-glyph pattern trick |
| **The Seed** | 3 | Found around the final boss arena, before and after the fight |

**The Reliquary:** a 10 × 10 cabinet at every Benthic Station. Collected figures snap into their numbered cells and empty cells show only a dim silhouette. As the grid fills, the figures start to **connect**: lines join neighbours, and the cabinet's ASCII frame warps. At **100 / 100** the grid inverts into a single shape, the **Metafractal**, and the secret run opens.

**Persistence:** the figure collection is **permanent per save**. It isn't reset in NG+.

### 19.4 The Secret Run: `ALEPH-NULL` (Tier V+)
Completing the Metafractal opens a hidden artifact, **ALEPH-NULL** (ℵ₀, the smallest infinity). It's a **Tier V+** run (one tier above your highest Clearance Tier in the current cycle) that **tests every skill in the game** and gives **the best rewards in the game**.

```
 ███  █     █████ ████  █   █       █   █ █   █ █     █
█   █ █     █     █   █ █   █       ██  █ █   █ █     █
█████ █     ████  ████  █████ █████ █ █ █ █   █ █     █
█   █ █     █     █     █   █       █  ██ █   █ █     █
█   █ █████ █████ █     █   █       █   █  ███  █████ █████
```

**Structure:** 10 strata (the digits 0–9), each a trial of one pillar.

| Stratum | Trial | Tests |
|---|---|---|
| 0 | **Strange Currents** | Navigation through chaotic attractor currents |
| 1 | **Lightless** | Sonar only: no visibility, find the path by echo |
| 2 | **The Five Ores** | Phase-Lock gauntlet: one deposit of every mineral at k = 5, and only perfect locks open the gate |
| 3 | **Hangar Gate** | A fitting trial: the gate admits only a specific hull class, so swap at a Refit Cradle from your own hangar |
| 4 | **Redline** | Energy weapons only, under Entropic Drift: master the Desperation Curve |
| 5 | **Ordnance** | Ammo weapons only, with fixed ammo and no restocks |
| 6 | **Bestiary Echoes** | Waves of echoes of all 13 regular creatures |
| 7 | **The Infection** | A Mindvirus maze: every enemy is enchanted (hulls really can be devoured) |
| 8 | **Old Gods** | Boss echoes: the minibosses, then the Mandelbrot Leviathan and the Voidwhale Matriarch together |
| 9 | **The Metafractal Heart** | The final encounter: **ALEPH**, a living fractal built from your 100 figures, which cycles through every boss's mechanics |

**Rules:**
- 5 run modifiers (one of them always Mindvirus Bloom).
- **Only one Restore Beacon** per attempt.
- QAD and Wormhole exits work, but leave the run.
- **Re-enterable:** ALEPH-NULL acts as the ultimate Elite Artifact.

**Rewards:**
- **First clear:** the **Singularity Drive**, the Metafractal ignites; plus guaranteed Elite modules for every slot type, a unique hull skin (*the Aleph*: every glyph replaced by `ℵ`) and the final Lore chip.
- **Repeat clears:** the best loot table in the game (Tier V+ elite modules, crystals, Voidic Gas).

### 19.5 The Singularity Drive
The game's ultimate traversal system, powered by the reassembled **Metafractal** (no fuel; it's infinite).

| Function | Effect |
|---|---|
| **Tier to Tier** | Warp to any **discovered** Benthic Station or charted Atlas waypoint, in any **discovered** tier |
| **Artifact to Artifact** | Enter any artifact you hold from anywhere. From inside a run, jump straight into another held artifact: the current run is **banked** like a Jump Gate exit. |
| **Supersedes** | QAD and Wormhole Generator, which become optional. |
| **Limits** | 5 s spool, 60 s cooldown. Can't be used inside boss arenas or ALEPH-NULL. |

**Bound to the pilot:** like neural blueprints, it's installed in **every hull you own** and does **not** take a Core slot.

**Kept in NG+**, with a constraint: **in NG+ and beyond, you can only warp to tiers you have already discovered in the current cycle.** Each new seed has to be dived to be warped. Going down is always earned, and the drive only makes the way back fast.

In each NG+ cycle the secret run returns one infinity higher (**ALEPH-ONE**, **ALEPH-TWO**, …), scaled per §20. Each clear upgrades the drive (Singularity Mk II, III…: shorter spool and cooldown, and at Mk III it can warp to discovered *artifact strata*).

---

## 20. Scaling Laws (Tiers I → ∞)

### 20.1 Notation
```
T  = global tier (1, 2, 3, …)          shown as Roman numerals
c  = NG+ cycle   = floor((T − 1) / 5)  (0 for Tiers I–V)
k  = tier-in-cycle = T − 5c            (1..5)
```

### 20.2 Core curves

| Quantity | Law | Notes |
|---|---|---|
| Enemy HP | `H₁ · 1.42^(T−1)` | |
| Enemy damage | `D₁ · 1.36^(T−1)` | Slightly behind player HP growth, so deep play feels fair |
| Enemy count cap | `3 + 3k + c` | "More enemies per tier"; NG+ adds +1 per cycle |
| Spawn budget / min | `20 · k^1.5 · 1.1^c` | Threat points for the spawner |
| Module primary stat | `M₁ · 1.40^(T−1)` | Damage, repair, shield HP… |
| Module fitting cost (PG / Logic) | `F₁ · 1.28^(T−1)` | |
| Hull PG / Logic | `G₁ · 1.30^(Mk−1)` | Capacity outgrows cost by ~1.6% per tier, and skills add the slack |
| Hull HP layers | `HP₁ · 1.38^(Mk−1)` | |
| Engine Charge pool and regen | `E₁ · 1.30^(Mk−1)` | Costs scale ×1.28, so the Desperation feel stays stable |
| Mastery bonus | `+2% / level` (per family) | |
| Recursion bonus | `1.07^c` | All player stats |
| Mineral yield | `Y₁ · 1.25^(T−1)` | |
| Prices (Qbits) | `P₁ · 1.55^(T−1)` | Fabrication Qbit cost uses the same exponent, so the economy is stable |
| Fabrication minerals | `A · 1.2^(k−1)` of the tier's ore (Order c) | |
| Item level | `10·(T−1) + 1 … 10·T` | Affix tier = ⌈ilvl / 10⌉, so it continues forever in NG+ |
| Pilot level cap | `50 + 25·(c+1)` | 5 attribute points per level |
| Blueprint crystal cost | `[1,3,8,20,50][k] · (1 + 0.5c)` | |
| Phase-Lock difficulty | **f(k) only** | Never scales with c |
| Artifact run length / depth | **f(k) only** | 15 / 25 / 40 / 60 / 90 min |
| Sublevels per tier | **f(k) only**: k = I–III → 3 (High / Mid / Low); k = IV–V → 6 (High I … Low II) | NG+ tiers repeat the pattern by tier-in-cycle: VI–VIII → 3, IX–X → 6 … [PROPOSED] |
| Descent Cryptid density | spawn-budget law × (dive speed ÷ normal) | Plunging is risk for reward |
| Mindvirus frequency | `max(0, 3% · (k − 2 + c))`, capped at 20% | Starts at Tier III in cycle 0 |

### 20.3 Parity check (enemy HP ÷ player damage, before mastery)

| Tier | Enemy HP × | Player module × | Recursion × | **Enemy ÷ player** |
|---|---|---|---|---|
| I | 1.00 | 1.00 | 1.00 | 1.00 |
| V | 4.07 | 3.84 | 1.00 | 1.06 |
| VI | 5.77 | 5.38 | 1.07 | 1.00 |
| X | 23.5 | 20.7 | 1.07 | 1.06 |
| XV | 135.6 | 111.1 | 1.145 | 1.07 |
| XX | 782 | 597 | 1.225 | 1.07 |

Each cycle drifts about 6–7% toward the enemy, and mastery (+2% / level) plus skill nodes close that gap. **Within** a cycle it gets harder (by design). **Across** cycles it resets to parity.

### 20.4 Recursion Forge (keeping old gear relevant)
Gear from a previous cycle keeps working, but its Pressure Rating falls behind (§4.3). The **Recursion Forge** at Benthic Stations re-tiers a module from Mk T to Mk T+5:
- **Cost:** the module's blueprint, ore of the target tier and Qbits at the target tier's price.
- **Keeps:** its mastery, its affixes (re-scaled to the new affix tier), its sockets and its history (kill count shown in the module's tooltip).

---

## 21. Controls & UI

### 21.1 Controls (twin-stick)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick |
| Aim | Mouse | Right stick |
| Fire primary weapon group | LMB | RT |
| Fire secondary group | — | RB |
| Sonar ping | Space / RMB | LB |
| Boost / active propulsion | Shift | L3 |
| Dive / ascend (**only in a Dive Trench**; during a Descent: plunge / brake, §4.6) | Q / E | Triggers (mining context: hold A) |
| Mid-slot module hotkeys | 1–5 | D-pad + face buttons |
| Overdrive toggle | Ctrl + slot key | Hold Y + slot |
| Phase-Lock (hold) | LMB / Space | A |
| Fitting / Atlas / Inventory | Tab / M / I | Start / Select |
| Warp Home (10 s spool to Station) | T | — |
| Toggle weapon (Dart / Laser) | V | — |

*Currently bound (2026-12-05):*
- **Flight:** move, aim and boost.
- **Weapons and tools:**
  - **Fire:** LMB/RT.
  - **Sonar:** Space/RMB/RB.
  - **Interact:** F/X. It works as **Phase-Lock**, dock or hail, not the LMB/Space listed above.
  - **Weapon toggle:** V.
  - **Charge Cell:** C.
- **Trenches:** Q/E for Dive Trench / Up-current. During a Descent they plunge and brake.
- **Screens:** Tab for Fitting (read-only away from a dock) and I for Inventory, with U to identify.
- **Travel:** T for Warp Home.
- **Debug:** H/R for hull damage.
- **Not built yet:** module hotkeys, Overdrive and the Atlas (M).
- **Gamepad:** Y toggles the weapon, Back opens Fitting, Start opens Inventory, R3 uses a Charge Cell and L3 warps home. Menus use the d-pad, A and B.
- **Known gap:** numbered menu rows still need number keys. They need a cursor UI before a gamepad can reach them.

### 21.2 HUD (ASCII terminal)
```
DEPTH 003412.6 m   BAND 05   TIER III      ◇ EULER STATION 1.2 km ↗
SHLD [########--]  ARMR [######----]  STRC [==========]
CHRG [▓▓▓░░░░░░░] 31%  ▲DESPERATION ×1.38   STRAIN ░░▒▒▓
VOID [··········]   CARGO 212/450 m³   ⚠ MINDVIRUS SIGNATURE 380 m
```
- The **fitting screen** is an EVE-style ring around a large ASCII render of the hull. Slots light up as hardpoints.
- The **Abyss Atlas** is a sonar-painted, dithered map. Charted areas persist, and deposits show respawn timers (Wildcard skill).
- **Title cards** play on every zone or artifact entry (built in M1: `data/zone_titles.gd`, `data/ascii_font.gd`).

### 21.3 Main Menu, Save Slots & Portraits
- **Main Menu & 3 Save/Load Slots:** Launch enters an ASCII terminal Main Menu with 3 persistent save slots (`user://saves/slot_1..3.json`) supporting New Expedition (custom seed), Continue/Load, Delete, and Station auto-saves.
- **Parametric ASCII Portraits:** Station Agents, Honor Guard, Contract 00 Dispatch (Vesper), and hailed NPC Divers share a colored ASCII terminal portrait monitor.
- **Art portraits:** a role can swap its parametric figure for a full ASCII-art image (`data/portraits/<role>_art.gd`, imported with `tools/portraits/import_portrait.py`). Vesper (a 202 × 109 sea captain) and Tactical Orlova (a 202 × 111 uniformed woman officer), Foreman Kestrel (a 202 × 99 miner in a hard hat), Surveyor Nori (a 202 × 99 sonar technician in a headset), Salvager Rook (a 202 × 91 salvage diver with a cutting torch), QM Corin (a 202 × 91 quartermaster with a data-slate), Archivist Maren (a 202 × 91 cartographer before spiral sea charts) and Vanguard Kael (a 202 × 91 armoured honor guard before a station gate) have one. Every station agent now has art. All five Drifters have art too, each 183 × 83 and set in a cramped sub cockpit: the Peddler (a grinning trader in a quilted coat), the Contractor (a fixer holding out a datapad), the Wanderer (a bearded loner in a hooded oilskin), the Surveyor (a mapmaker with a headlamp) and the Salvager (a scrap dealer inspecting a salvaged part; 175 × 79, cropped to remove a border). The hostile NPCs have art too: the Brine Corsair (a kelp-haired raider with a monocle) and one Radiant Warlord per warband faction (§17.4), all wreathed in a halo of light: the Recursive Dominion (crowned, amber screen), the Null Covenant (hooded, violet) and the Voidbound Clans (harpoon lance, teal). Code asks for a Warlord portrait with `AsciiPortrait.warlord_role(faction)` (`dominion`, `covenant` or `clans`). Every portrait role now has art. Every portrait uses the same standard frame, `AsciiPortrait.FRAME_SIZE` (178 × 178 px), in the tutorial panel, the dock and NPC comms. At that size each character is under a pixel in the frame, so it is drawn the way the font looks scaled down: each character becomes one dot, shaded by how much ink its glyph has, in navy ink on a lit teal screen.

---

## 22. Technical Architecture

### 22.1 Built (M1–M3 core)

| System | File | Notes |
|---|---|---|
| Endless-zoom fractal | `shaders/flow.gdshaderinc`, `shaders/abyss.gdshader` | **Log-periodic octave sliding:** octaves are indexed by absolute number, so the zoom wrap is mathematically seamless and never loses float precision. Unified parameterized biome morphology (`rect_mix`, `hex_mix`, `cantor_mix`, `spiral_amt`, `radial_amt`, `aniso`), clamped `[0, 1]` before carving. |
| CPU field twin | `scripts/world/abyss_field.gd` | Same math in GDScript for collision and currents. **Must stay in sync with the shader.** |
| Abyss Disc | `flow.gdshaderinc` (`fd_wrap`, `fd_density_disc`, `fd_flow_disc`), `abyss_field.gd` (`wrap_disc`, `mirror_velocity`) | Real-projective-plane wrap. Verified: rim density matches its antipode to 4e-8; crossing mirrors velocity and flips chirality. |
| Tier & sublevel laws | `scripts/world/world_laws.gd`, `scripts/world/disc_layout.gd` | Closed-form tier floors `B(k) = 250·(k−1)·(k+2)` across NG+ cycles; deterministic 32-bit `disc_seed` hierarchy; per-sublevel Dive Trenches, Great Trench, Up-currents & Landing Basins. |
| Biome system | `scripts/world/biome_def.gd` | All 11 depth-defined biomes with morphology parameters, 6-step ramps, per-sublevel darkening/cooling, and enforced WCAG reef-vs-water contrast ≥ 1.8:1. |
| Navigable channels | `scripts/world/channel_net.gd` | Spanning-tree + loop channel web, wide trenches, basins, `AMP = 0.75` carve, and built-in flood-fill acceptance test (`verify_navigability`). |
| Depth state | `scripts/autoload/depth.gd` | `zoom_log`, `depth_m`, `current_tier`, `current_sublevel`, active `BiomeDef`, `difficulty()`, `tier()` |
| Palette / input | `scripts/autoload/palette.gd`, `input_setup.gd` | |
| Render stack | `scripts/main.gd` | SubViewport ¼-res abyss → vector layer → ASCII → UI → CRT |
| ASCII sub | `scripts/player/ascii_sub.gd` | Lighting-driven glyphs, damage corruption, reef push-out |
| Vector life | `current_ribbons.gd`, `creatures/nautilus.gd` | |
| Expedition loop (M2) | `world/deposits.gd`, `world/station.gd`, `player/sonar.gd`, `player/phase_lock.gd`, `player/weapons.gd`, `player/pilotfish.gd`, `creatures/krill_swarm.gd`, `ui/dock_screen.gd`, `ui/minimap.gd` | Seed/Tide, deposit reveal, Phase-Lock, krill noise, darts, death, upgrade choice, route ghost, JSON logs |
| Trenches & Descent (M3) | `world/trench_markers.gd`, `descent/descent_mode.gd`, `descent/descent_shelves.gd`, `creatures/descent_cryptids.gd` | Q/E portals; lane shoot-'em-up between sublevels; Recursor Fry, Fold Ray, and Great Trench Depth Warden miniboss |
| Enemies (M3) | `creatures/enemy_base.gd` + Sierpinski Ray, Menger Cube, Julia Angler, Cantor Jelly, Hilbert Eel; `apollonian_grouper.gd` miniboss | Shared `nearest` / `damage_area` / `stun_area` / `spawn_near` / `spawn_variant` interface; Champion packs & Named Uniques with enemy affixes |
| Fitting & Pilot Stats (M3) | `fitting/hull_def.gd`, `fitting/module_def.gd`, `fitting/fitting.gd`, `fitting/pilot_stats.gd`, `ui/fitting_screen.gd`, `data/hulls/*.tres`, `data/modules/*.tres` | `HullDef` / `ModuleDef` `.tres` resources; PG / Logic / Charge budgets, stacking penalties, Desperation Curve, pressure rating, XP/leveling, 4 core attributes, respec, and derived Character Sheet |
| Economy & loot (M3) | `economy/mineral_db.gd`, `economy/loot_gen.gd`, `world/loot_drops.gd`, `ui/inventory_screen.gd` | 5 minerals, Data Crystals, Standard / Uncommon / Magic / Rare multi-affix drops, Salvage Find / Qbit Find, 2-socket crafting & Upgrade Bench affix rerolls, wallet vs bank Qbits |
| Stations & NPCs (Tier I, early) | `quests/agent_system.gd`, `quests/contract_db.gd`, `ui/agent_mission.gd`, `creatures/npc_diver.gd`, `ui/npc_comms.gd`, `world/habitation_pods.gd` | Contract board, Contract 00 tutorial, Drifters, pods |
| Saves & menu | `ui/main_menu.gd`, `Game` save/load | 3 slots in `user://saves/`; station auto-save |
| Audio | `autoload/audio.gd`, `tools/audio/gen_audio.py` | Generated chiptune music states + SFX |
| Artifact Dives (stub only) | `world/artifact_dive_stub.gd` | Schemas for M4; not playable |

### 22.2 Planned architecture
- **Data-driven content:** `Resource` classes (`.tres`) for `HullDef`, `ModuleDef`, `WeaponDef`, `EnemyDef`, `MineralDef`, `ModifierDef`. ✅ `HullDef` and `ModuleDef` are done (`data/hulls/`, `data/modules/`). The other four are still code constants: weapons in `weapons.gd`, enemies in their managers, minerals in `MineralDB`, and modifiers in the artifact stub. Base Tier I values come from this GDD, and scaling is applied at runtime by a single `Scaling.gd` (§20), never baked into the data.
- **Fitting:** `Fitting.gd` validates PG / Logic / slot / size and computes stacked stats (stacking penalties, skills, mastery, Recursion bonus). ✅ Budgets and basic stat totals are built (M3). Still to do: stacking penalties, skills, mastery and the Recursion bonus.
- **World coordinates:** ✅ done. World px with the origin at the Eye (18 px = 1 m), a camera that follows the sub, and the shader sampling the disc at camera position. Per-sublevel discs (`DiscLayout` + `ChannelNet` + `BiomeDef`) generate every tier and sublevel across Cycle 0 and NG+ orders with verified 100% CPU/GPU parity. The Descent shoot-'em-up inside Dive Trenches is ✅ built (M3). **Next:** Artifact fractal families and modifiers (M4).
- **Saves:** autosave at stations. Artifact runs snapshot on entry and at Restore Beacons (no save-scumming outside them). ✅ The 3-slot station saves are built. Artifact snapshots wait for M4.
- **Depth tiers:** ✅ `tier()` and `WorldLaws.location_at_depth()` cover Tiers I → ∞.

---

## 23. Roadmap

**Principle:** test the *whole loop* early, thin, then widen. The fun is in how mining, fitting and getting home affect each other, so no system gets built deep before all of them exist in a playable loop.

| Milestone | Scope |
|---|---|
| **M1: Look & Feel** ✅ | Three-layer render, endless zoom, Abyss Disc (projective wrap), ASCII sub, currents, sonar, Nautilus, title card, CRT |
| **M2: First Expedition** ✅ | One complete loop across core systems + automated M2 gate (`tests/test_m2_gate_bot.gd` & `lock_bot.gd` 93–100%). |
| **M3: Widen the loop (M3.2)** ✅ | 5 minerals + Data Crystals, full fitting (PG / Logic / Engine Charge, stacking penalties, Desperation Curve), Light + Sonic AoE weapons, enemies 1–6 + Champion/Named Unique variants, loot generator (Standard / Uncommon / Magic / Rare + Salvage Find + 2-socket crafting & Upgrade Bench), Pilot Level/XP, 4 attributes, Station respec & Character Sheet, Dive Trenches + Great Trench **Depth Warden** miniboss, **Recursor Fry** & **Fold Ray** Cryptids, three landing basins, and Cantor Drop biome (§4.6–4.7). |
| **M4: Artifact Dives** ✅ | 10 fractal families, 4 topologies, 16 run modifiers, Substations (9 services), Stratum/Jump Gates, Restore Beacons, Nested Recursive Seeds (`tests/test_m4_artifacts.gd`). |
| **M5: Depth & Mastery** ✅ | Tiers II–V, Corvette/Frigate/Cruiser hulls + Core/Graft bays, 3×5 Skill Trees & Mastery, 14 Weapons + 4 Drones, Bestiary #7–19 (Leviathan & Voidwhale Pod), Uniques/Sets/Axioms/Theorems, Recursion Cube/Forge, Corsairs/Warlords/Outlaw alignment & Mindvirus Hull Devour (`tests/test_m5_depth.gd`). |
| **M6: Endgame** ✅ | `#20 The Diver Below` 3-phase Seed boss (`ORDER 2`), `NG+ / Recursion`, `89` Lore Archive chips, `100` Cryptic Figures (`10x10` Reliquary Cabinet), secret `ALEPH-NULL` (`0..9` strata + `ALEPH` boss), and `Singularity Drive` (`tests/test_m6_endgame.gd`). |
| **M7: Polish** ✅ | `[M]` Abyss Atlas (charting 50%/100% + deposit timers), Bestiary Codex, `[1..5]` module/Overdrive hotkeys, CRT & accessibility toggles, endgame loops (`seed_boss.wav`, `aleph_null.wav`) & polish SFX (`tests/test_m7_polish.gd`). |

### 23.1 M2 spec: the First Expedition
A 5–10 minute loop you can fly, die in, and fly again.

```
 leave PRIMUS ─► sonar to find a deposit ─► Phase-Lock while threatened ─► get home with cargo
       ▲                                                                          │
       └──── the Tide turns ◄── choose: Lattice Drill Mk II  OR  Pilotfish drone ◄┘
```

| System | Thinnest version that still tests the interaction |
|---|---|
| **Station Primus** | A docking ring about 200 m from the Eye. Docking sells cargo (→ Qbits), repairs, offers **one choice of two upgrades**, and turns the Tide. |
| **Seed + Tide** | **Macro** (the coarse reef octaves, Primus, 3 "landmark" deposits) comes from the world seed and **never changes**. **Micro** (the fine reef octaves, 4–6 extra deposits, enemy placement) comes from a Tide index that increments on every dock. In the shader, each octave's offset blends from the seed to the Tide as it gets finer, so the zoom stays seamless. |
| **Sonar** | The existing ping also reveals deposits within its radius for 20 s, marked on the minimap. |
| **Deposits + Phase-Lock** | One mineral (Primeite). The full alignment bar from §9 at k = 1. Yield goes into cargo. |
| **Pressure on the lock** | Drilling makes **noise**, and the noise calls a Koch Krill swarm **after** the lock ends (one enemy type: a small swarm that chips your shield and armour). No new krill arrive while you drill, so the lock is a skill test, not a fight. The swarm arrives about 1 s after the lock ends, by success, timeout or abandoning it: 2 krill plus 1 per 3 s of drilling, at most 5. A faster lock calls a smaller swarm. Locks shorter than 1 s call nothing. A lock of 3 s or more also calls a **Bayesian Barracuda** (§16.4) that hunts you on the way home. Between locks, ambient krill come in pairs (at most 4 nearby, or 6 when hauling ore). *(Changed after the first M2 playtest, 2026-12-05: spawning krill during the lock made mining near-impossible, and killing krill paid better than mining.)* |
| **Combat** | One weapon (Dart Torpedo Tube), shield → armour → structure, and **death** (lose cargo, respawn at Primus). The random-module loss waits until there's more than one module. |
| **The choice** | **Lattice Drill Mk II** (+band width, +yield rate: lock faster, so the swarm is smaller) **or Pilotfish drone** (guards you, thins the swarm that follows a lock and escorts the haul home). Both cost the same, affordable after about two good runs. |
| **Memory aids** | **Last route ghost:** your previous expedition's path, death marker and deposit locations, drawn faintly on the minimap. **Expedition summary on docking:** time, ore, Qbits, damage taken, krill killed, deaths. |
| **Telemetry** | Each expedition writes a JSON log to `user://expeditions/`: path, locks attempted / succeeded / abandoned, damage by source, fitting. That lets playtests be compared, not just remembered. |

**Build status (2026-12-05):** the loop is playable and every row above is built:
- Seed/Tide reef, deposits with sonar reveal, and Phase-Lock.
- Krill noise pressure, Dart torpedoes, and shield/armour/hull with death.
- The Primus dock screen (SUMMARY tab) and the Drill Mk II / Pilotfish choice.
- The radar with its route ghost, and the JSON logs.

**The §23.2 gate has not been run.** Since this spec was written, M3 and the early Tier I systems were layered on top. They change what a "first expedition" contains: 5 minerals, a second weapon, enemies 1–6, the tutorial, contracts and pods. The playtest should cover both of these:
- The bare M2 loop.
- The current Tier I build. Note which of the new systems help or crowd out the gate questions.

Tuning still to do: see the §23.2 levers.

**Cut from M2 on purpose** (several were later built in M3 or early Tier I work; see the status notes above): affixes and loot rarity, skills, other minerals, NPCs, artifacts, the Bloom tuning beyond current values, and every UI beyond the HUD, the minimap, the dock screen and the summary.

### 23.2 Playtest questions (the M2 gate)
After flying the route, docking, choosing an upgrade, and flying again after the Tide turns:

| Question | How to tell |
|---|---|
| **Do I recognise the reef?** | Can you fly from Primus to a landmark deposit **without sonar** on run 3? (Route ghost vs actual path.) |
| **Does the Tide make it feel fresh?** | Do runs 2 and 3 take different routes to micro deposits? Would you describe the reef as "the same place, shifted"? |
| **Did last time change my approach?** | Do players say "I'll clear the krill first" or "I'll mine near Primus this time"? Does the abandoned-lock rate fall between runs? |
| **Do I feel my fitting?** | Drill: shorter lock time, fewer krill arrivals. Drone: fewer abandoned locks, less damage per lock. Does the player *name the difference* without seeing numbers? |
| **Is the choice hard?** | Roughly an even split across playtesters, and some regret either way ("I wish I'd taken the drone"). |
| **Does getting home matter?** | Carried ore should make the trip back tense: watch for detours and "one more deposit?" hesitation. |

**If any answer is "no", fix it in M2 before widening.** Likely levers: deposit density, the noise → krill rate, the strength of the upgrade gap, and macro reef contrast.

---

## 24. Open Questions & Resolved Design (2026-12-05)
1. **Mindvirus fittings:** *Resolved* — yes, both the hull and its fitted modules are devoured (fallback `diver_mk1`).
2. **Wreck recovery:** *Resolved* — carried Abyss cargo is lost on death; banked Qbits and non-devoured storage persist.
3. **Rewards for going deeper (Q16):** *Resolved* — Tier depth rewards scale rare/set/unique drop odds & XP (§4.2, `LootGen`).
4. **Core slot:** *Resolved* — dedicated Core Bay slot (`1` slot base, `2` on Cruiser) for QAD / Wormhole / Voidic Reactor / Singularity Drive.
5. **Story:** who is the pilot, and why are they diving? (Currently implied by the recursion reveal.)
6. **Multiplayer / co-op:** out of scope?
7. **Hull variants:** should each class get role variants later (e.g. *Prospector / Striker / Warden* Frigates)?
8. **QAD spelling:** *Resolved* — **Quantum Alcubierre Drive**.
9. **Counts:** *Resolved* — `89` Lore Archive chips & `55 / 21 / 13 / 8 / 3` (`100`) Cryptic Figures.
10. **Singularity Drive in base game:** *Resolved* — discovered tiers per cycle only (`Game.discovered_tiers`).
11. **Figures in NG+:** the collection persists and isn't reset; future cycles unlock *ALEPH-ONE*+ runs.
12. **Story skeleton (§19.2):** implemented as the 6-part 89-chip poetic archive (`lore_reliquary.gd`).

### Resolved (2026-12-04)
- **The Tide:** hybrid confirmed. Macro layout is fixed per seed; micro layout re-rolls every expedition.
- **Pilot Level + Mastery:** both kept.
- **Loot colours:** allowed as a loot-only palette exception.
- **Grudges:** kept, and they pay Qbit bounties (§8.5).
- **Warband factions:** Recursive Dominion, Null Covenant and Voidbound Clans kept.
- **Currency:** Qbits (qb).
- **Playing pirate:** yes, a real path, through the Explorer ↔ Outlaw alignment chart (§17.7).
