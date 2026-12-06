<div align="center">

<img src="docs/screenshots/02_title_card_entering_the_abyss.png" alt="Fractal Diver: the Sunlit Lattice Shelf title card" width="100%">

# FRACTAL DIVER

**A tiny pilot in a subatomic submarine dives into an endlessly zooming oceanic fractal.**<br>
Mine strange minerals, fit your sub like a warship, and get home before the abyss eats you.

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![GDScript](https://img.shields.io/badge/GDScript-only-2de2c4?style=for-the-badge&logo=godotengine&logoColor=060b1f)](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/)
[![Renderer](https://img.shields.io/badge/Renderer-GL_Compatibility-3b1f5c?style=for-the-badge)](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
[![Status](https://img.shields.io/badge/Status-Full_GDD_Complete_(M1--M7)-2de2c4?style=for-the-badge)](#-roadmap)
[![Gamepad](https://img.shields.io/badge/Gamepad-Supported-d8fff6?style=for-the-badge&logo=steamdeck&logoColor=060b1f)](#-controls)

[![Last commit](https://img.shields.io/github/last-commit/zoadrazorro/Fractal-Diver?style=flat-square&color=2de2c4&labelColor=060b1f)](https://github.com/zoadrazorro/Fractal-Diver/commits/main)
[![Repo size](https://img.shields.io/github/repo-size/zoadrazorro/Fractal-Diver?style=flat-square&color=3b1f5c&labelColor=060b1f)](https://github.com/zoadrazorro/Fractal-Diver)
[![Open issues](https://img.shields.io/github/issues/zoadrazorro/Fractal-Diver?style=flat-square&color=ffb000&labelColor=060b1f)](https://github.com/zoadrazorro/Fractal-Diver/issues)

[**▶ Play it**](#-getting-started) &nbsp;·&nbsp;
[**🖼 Screenshots**](#-screenshots) &nbsp;·&nbsp;
[**🌈 Biomes**](#-biomes) &nbsp;·&nbsp;
[**🌊 What you can play**](#-what-you-can-play-today) &nbsp;·&nbsp;
[**🎮 Controls**](#-controls) &nbsp;·&nbsp;
[**🧭 Roadmap**](#-roadmap) &nbsp;·&nbsp;
[**📜 Design doc**](GDD.md)

</div>

---

## 🌌 About

Fractal Diver is a top-down 2D **semi-roguelite** about exploration, mining, ship fitting and combat. The world **zooms inward forever**, and depth *is* the zoom: every metre down is harder, stranger and better paid.

It looks like a **vintage sonar terminal peering into infinity**. Three art layers, each with its own mathematical language, are held together by one strict palette and a CRT post pass:

| Layer | Look | Used for |
|---|---|---|
| 🟪 **Pixel fractal abyss** | Quarter-resolution, Bayer-dithered, palette-locked | Reefs, terrain, deposits |
| ✳️ **Vector life** | Razor-thin glowing lines around amber fractal cores | Creatures, currents, stations, projectiles |
| 🔤 **ASCII humans** | Monospace glyph grids on a solid vector backing | Your sub, NPC subs, bubbles, sonar, HUD, title cards |

<div align="center">

![Abyssal Navy](https://img.shields.io/badge/Abyssal_Navy-%23060b1f-060b1f?style=flat-square)
![Deep Violet](https://img.shields.io/badge/Deep_Violet-%2324123f-24123f?style=flat-square)
![Bruised Violet](https://img.shields.io/badge/Bruised_Violet-%233b1f5c-3b1f5c?style=flat-square)
![Phosphor Teal](https://img.shields.io/badge/Phosphor_Teal-%232de2c4-2de2c4?style=flat-square)
![Warning Amber](https://img.shields.io/badge/Warning_Amber-%23ffb000-ffb000?style=flat-square)
![Foam White](https://img.shields.io/badge/Foam_White-%23d8fff6-d8fff6?style=flat-square)

<sub>The whole game is drawn in this palette. Amber is reserved for weak points, interactables and danger.</sub>

</div>

**Design pillars**

1. **Depth is difficulty.** You are literally going *into* the math.
2. **Fit your sub like a warship.** Slot fitting under Power Grid, Logic and Engine Charge budgets. Every module is a trade-off.
3. **Persistent ocean, roguelite pockets.** The Abyss is a fixed world you learn across Tiers I–V (and NG+ Cycles VI–X+); **Artifact Dives** are procedural multi-stratum roguelite runs carved from fractal keys, culminating in the 10-stratum **`ALEPH-NULL`** endgame gauntlet.

---

## 🖼 Screenshots

<div align="center">

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/01_main_menu.png" alt="Main menu"><br><sub><b>Abyssal Expedition Terminal.</b> Three save slots.</sub></td>
    <td width="50%"><img src="docs/screenshots/03_station_primus_and_tutorial.png" alt="Station Primus and tutorial"><br><sub><b>Benthic Station Primus.</b> Agent Vesper's Contract 00 walks you through the basics.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/05_combat_koch_krill_darts.png" alt="Koch Krill combat"><br><sub><b>Koch Krill swarm.</b> Dart torpedoes versus small fry.</sub></td>
    <td><img src="docs/screenshots/06_phase_lock_mining_minigame.png" alt="Phase-Lock mining"><br><sub><b>Phase-Lock mining.</b> Hold the drill phase in the resonance band. The noise calls krill once you stop.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/08_miniboss_apollonian_grouper.png" alt="Apollonian Grouper miniboss"><br><sub><b>Apollonian Grouper.</b> The Tier I miniboss and its circle-packed brood.</sub></td>
    <td><img src="docs/screenshots/13_descent_shoot_em_up.png" alt="The Descent"><br><sub><b>The Descent.</b> A pseudo-3D shoot-'em-up down a Dive Trench, with Cryptids rising out of the fog.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/biomes/biome_05_leviathan_rift.png" alt="Leviathan Rift biome"><br><sub><b>Leviathan Rift.</b> Tier III: oxblood canyons and jet-stream currents.</sub></td>
    <td><img src="docs/screenshots/biomes/biome_06_menger_halls.png" alt="Menger Halls biome"><br><sub><b>Menger Halls.</b> Tier IV: brutalist halls etched with masonry grid lines.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/19_dock_agents_contract_board.png" alt="Agents contract board"><br><sub><b>Contract board.</b> Six agents with five-step contract chains, plus the Honor Guard.</sub></td>
    <td><img src="docs/screenshots/20_dock_market.png" alt="Station market"><br><sub><b>Station market.</b> Ammo, Charge Cells, Analysis Pings and rolled modules.</sub></td>
  </tr>
</table>

</div>

<details>
<summary><b>📸 Full gallery — Core & Biomes (M1–M3, 22 shots)</b></summary>
<br>

| | |
|---|---|
| ![](docs/screenshots/01_main_menu.png) **01** Main menu | ![](docs/screenshots/02_title_card_entering_the_abyss.png) **02** Title card on entering the world |
| ![](docs/screenshots/03_station_primus_and_tutorial.png) **03** Station Primus and Contract 00 | ![](docs/screenshots/04_sonar_ping_reveals_deposits.png) **04** Sonar reveals a Primeite vein |
| ![](docs/screenshots/05_combat_koch_krill_darts.png) **05** Koch Krill and dart torpedoes | ![](docs/screenshots/06_phase_lock_mining_minigame.png) **06** Phase-Lock mining |
| ![](docs/screenshots/07_bestiary_and_pulse_laser.png) **07** Bestiary and the Pulse Laser | ![](docs/screenshots/08_miniboss_apollonian_grouper.png) **08** Apollonian Grouper |
| ![](docs/screenshots/09_drifter_comms_peddler.png) **09** Drifter Peddler comms | ![](docs/screenshots/10_ship_fitting_bay.png) **10** Ship fitting bay |
| ![](docs/screenshots/11_inventory.png) **11** Inventory | ![](docs/screenshots/12_dive_trench_mouth.png) **12** Dive Trench mouth |
| ![](docs/screenshots/13_descent_shoot_em_up.png) **13** The Descent | ![](docs/screenshots/14_cantor_drop_title_card.png) **14** Cantor Drop title card |
| ![](docs/screenshots/15_biome_cantor_drop.png) **15** Cantor Drop biome | ![](docs/screenshots/16_biome_twilight_spiral_tier_ii.png) **16** Twilight Spiral Reefs |
| ![](docs/screenshots/17_biome_midnight_julia_tier_iii.png) **17** Midnight Julia Gardens | ![](docs/screenshots/18_dock_expedition_summary.png) **18** Dock: expedition summary |
| ![](docs/screenshots/19_dock_agents_contract_board.png) **19** Dock: agents | ![](docs/screenshots/20_dock_market.png) **20** Dock: market |
| ![](docs/screenshots/21_dock_bank_teller.png) **21** Dock: bank | ![](docs/screenshots/22_dock_hangar.png) **22** Dock: hangar |

</details>

### ✨ M4–M7 Showcase: Artifact Dives, Classes, Skill Trees, Deep Bosses & `ALEPH-NULL`

<div align="center">

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/m4_m7/02_artifact_dive_stratum.png" alt="Artifact Dive Stratum"><br><sub><b>Artifact Dives (§5).</b> 10 fractal families, 4 topologies (torus, Klein bottle, Möbius, sphere), 16 modifiers, Substations & Restore Beacons.</sub></td>
    <td width="50%"><img src="docs/screenshots/m4_m7/05_fitting_core_and_skills.png" alt="Skill Trees & Mastery"><br><sub><b>Skill Trees & Module Mastery (§11).</b> 3×5 specialization trees (Weapons, Armor, Wildcard) + 15 Keystones & NG+ rows.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/m4_m7/11_abyss_atlas_m.png" alt="Abyss Atlas"><br><sub><b>Abyss Atlas [M] (§21.2).</b> Sonar-painted sector charting (50% Blueprint / 100% Rare milestones), landmarks & deposit respawn timers.</sub></td>
    <td width="50%"><img src="docs/screenshots/m4_m7/12_reliquary_10x10_cabinet.png" alt="10x10 Reliquary Cabinet"><br><sub><b>10×10 Reliquary & 89 Lore Archive (§19).</b> 100 Cryptic Figures (55/21/13/8/3) unlocking <code>ALEPH-NULL</code>, paired with 89 mathematical poems.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/m4_m7/16_the_seed_diver_below.png" alt="The Seed and The Diver Below"><br><sub><b>The Seed (10,000 m) — #20 The Diver Below (§18.1).</b> Mirrors your fitted hull at 2.4× scale across Echo, Mirror & Recursion phases.</sub></td>
    <td width="50%"><img src="docs/screenshots/m4_m7/18_aleph_null_stratum_9_heart.png" alt="ALEPH-NULL Stratum 9 Heart"><br><sub><b>ALEPH-NULL Stratum 9 — The Metafractal Heart (§19.4).</b> 10-trial endgame run rewarding the Singularity Drive & <i>the Aleph</i> hull skin.</sub></td>
  </tr>
</table>

</div>

<details>
<summary><b>📸 Full gallery — M4–M7 Systems (18 shots)</b></summary>
<br>

| | |
|---|---|
| ![](docs/screenshots/m4_m7/01_artifact_key_inventory.png) **01** Artifact Keys in Inventory `[A]` | ![](docs/screenshots/m4_m7/02_artifact_dive_stratum.png) **02** Artifact Dive Stratum (Klein bottle) |
| ![](docs/screenshots/m4_m7/03_substation_services.png) **03** Artifact Substation Services | ![](docs/screenshots/m4_m7/04_hull_cruiser_and_drones.png) **04** Cruiser Diver Mk I, Drones & Plasma Lance |
| ![](docs/screenshots/m4_m7/05_fitting_core_and_skills.png) **05** `[S]` Skill Trees & Mastery | ![](docs/screenshots/m4_m7/06_dock_recursion_forge.png) **06** Fabricator & Recursion Cube / Forge |
| ![](docs/screenshots/m4_m7/07_tier4_fauna_and_miniboss.png) **07** Tier IV Menger Halls Fauna & Mindvirus | ![](docs/screenshots/m4_m7/08_mandelbrot_leviathan.png) **08** `#18` Mandelbrot Leviathan |
| ![](docs/screenshots/m4_m7/09_voidwhale_matriarch_pod.png) **09** Warband Escorts & Tier V Encounter | ![](docs/screenshots/m4_m7/10_corsairs_and_warlord.png) **10** Brine Corsair Parley & Black Market |
| ![](docs/screenshots/m4_m7/11_abyss_atlas_m.png) **11** Abyss Atlas `[M]` | ![](docs/screenshots/m4_m7/12_reliquary_10x10_cabinet.png) **12** `10×10` Reliquary Cabinet |
| ![](docs/screenshots/m4_m7/13_lore_archive_89_chips.png) **13** `89` Lore Archive Reader | ![](docs/screenshots/m4_m7/14_bestiary_codex.png) **14** Bestiary Codex (`21` Entries) |
| ![](docs/screenshots/m4_m7/15_singularity_accessibility_ng.png) **15** Singularity Drive, Accessibility & NG+ | ![](docs/screenshots/m4_m7/16_the_seed_diver_below.png) **16** `#20 The Diver Below` at *The Seed* |
| ![](docs/screenshots/m4_m7/17_aleph_null_stratum_8_old_gods.png) **17** `ALEPH-NULL` Stratum 8: Old Gods | ![](docs/screenshots/m4_m7/18_aleph_null_stratum_9_heart.png) **18** `ALEPH-NULL` Stratum 9: `ALEPH` |

</details>

> [!TIP]
> Every shot is staged automatically through the game's real code paths by [`tools/screenshots/capture_suite.gd`](tools/screenshots/capture_suite.gd) and [`tools/screenshots/capture_m4_m7_suite.gd`](tools/screenshots/capture_m4_m7_suite.gd). See [Screenshot suites](#-screenshot-suites).

---

## 🌈 Biomes

**Depth defines the biome.** Every tier is split into sublevels, each its own seeded disc, and each biome gives its discs their own reef shape, colours, surface texture and currents. Sink into a new one through a Dive Trench and its palette fades in around you.

<div align="center">

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_01_sunlit_lattice.png" alt="Sunlit Lattice Shelf"><br><sub><b>Sunlit Lattice Shelf</b> · Tier I · 0–667 m<br>Emerald water and jade coral pockets under a drifting caustic shimmer. Home of Station Primus.</sub></td>
    <td width="50%"><img src="docs/screenshots/biomes/biome_02_cantor_drop.png" alt="Cantor Drop"><br><sub><b>Cantor Drop</b> · Tier I · 667–1,000 m<br>Pitch-slate water and chalk-rimmed Cantor-dust islands in sheared strata. The first strong currents.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_03_twilight_spiral.png" alt="Twilight Spiral Reefs"><br><sub><b>Twilight Spiral Reefs</b> · Tier II · 1,000–2,500 m<br>Magenta spirals traced with glowing contour lines. A gyre current pulls you around the Eye.</sub></td>
    <td width="50%"><img src="docs/screenshots/biomes/biome_04_midnight_julia.png" alt="Midnight Julia Gardens"><br><sub><b>Midnight Julia Gardens</b> · Tier III · 2,500–3,833 m<br>Near-black water, violet reef and full-strength bioluminescent Julia filigree.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_05_leviathan_rift.png" alt="Leviathan Rift"><br><sub><b>Leviathan Rift</b> · Tier III · 3,833–4,500 m<br>Oxblood canyon walls with bone-pale rims. Alternating jet streams you can ride or fight.</sub></td>
    <td width="50%"><img src="docs/screenshots/biomes/biome_06_menger_halls.png" alt="Menger Halls"><br><sub><b>Menger Halls</b> · Tier IV · 4,500–5,750 m<br>Brutalist concrete halls with masonry grid lines and ice-blue edges. Right angles everywhere.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_07_koch_glacier.png" alt="Koch Glacier"><br><sub><b>Koch Glacier</b> · Tier IV · 5,750–6,167 m<br>Ice-blue shelves cut into crystalline facets, with wide frosty rims and almost no filigree.</sub></td>
    <td width="50%"><img src="docs/screenshots/biomes/biome_08_hilbert_labyrinth.png" alt="Hilbert Labyrinth"><br><sub><b>Hilbert Labyrinth</b> · Tier IV · 6,167–7,000 m<br>Green-teal space-filling corridors etched with circuit lines.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_09_hadal_void.png" alt="Hadal Void"><br><sub><b>Hadal Void</b> · Tier V · 7,000–8,000 m<br>Sparse blue-black reef islands with periwinkle rims, adrift in huge open dark.</sub></td>
    <td width="50%"><img src="docs/screenshots/biomes/biome_10_voidwhale_commons.png" alt="Voidwhale Commons"><br><sub><b>Voidwhale Commons</b> · Tier V · 8,000–9,500 m<br>Zeta-violet cavern chambers carved by cellular basins, turning in a slow gyre.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/biomes/biome_11_seedbed.png" alt="The Seedbed"><br><sub><b>The Seedbed</b> · Tier V · 9,500–10,000 m<br>Monochrome foam on navy, contour-lined, converging on the Eye.</sub></td>
    <td width="50%" align="center"><img src="docs/screenshots/biomes/biomes_contact_sheet.png" alt="All 11 biomes"><br><sub><b>All eleven</b>, from the surface to the Seedbed.</sub></td>
  </tr>
</table>

</div>

| Biome | Reef shape | Surface | Current |
|---|---|---|---|
| Sunlit Lattice Shelf | Lattice plates with cellular coral pockets | Noise grain, caustics in open water | Gentle |
| Cantor Drop | Cantor-dust islands | Sheared strata | Strong |
| Twilight Spiral Reefs | Spirals that tighten with depth | Bathymetric contours | **Gyre** around the Eye |
| Midnight Julia Gardens | Julia-bloom gardens | Noise grain, full Julia filigree | Moderate |
| Leviathan Rift | Long stretched canyons | Sheared strata | **Shear** jet streams |
| Menger Halls | Square voids and corridors | Masonry grid, thin rims | Moderate |
| Koch Glacier | Snowflake-edged hex shelves | Crystalline facets, icy rims | Moderate |
| Hilbert Labyrinth | Space-filling corridors | Circuit grid, thin rims | Strong |
| Hadal Void | Sparse islands | Noise grain, faint filigree | Strong |
| Voidwhale Commons | Cellular cavern chambers | Noise grain | Slow **gyre** |
| The Seedbed | Rings and spokes around the Eye | Bathymetric contours | Moderate |

- **What you see is still what you hit.** Surface textures, caustics and filigree are cosmetic; the reef shapes are computed identically in the shader and on the CPU, so walls are exactly where they're drawn.
- **Every biome stays readable.** Reef and water keep at least 1.8:1 contrast, amber stays reserved for things you can interact with, and you can always out-swim a current.
- Each shot shows the sub parked on a channel centreline, clear of the reef. Tiers I–V generate in full across every cycle (`NG+` Cycles VI–X+), complete with native fauna, bosses, Warbands, and *The Seed*.

---

## ▶ Getting started

> [!NOTE]
> You need **[Godot 4.7](https://godotengine.org/download/)**, the standard build. The project is GDScript only, so the .NET build is not required.

```bash
git clone https://github.com/zoadrazorro/Fractal-Diver.git
cd Fractal-Diver
godot --path .            # or open project.godot in the editor and press F5
```

- The main menu opens first. Press **N** (or **Y** on a gamepad) to start a new game in the selected slot.
- Add `-- --skip-menu` to jump straight into the water.
- The scene is assembled in code (`scripts/main.gd`), so `scenes/main.tscn` looks empty in the editor. That's expected.

**Where your data lives:** saves go to `user://saves/slot_N.json` and expedition logs to `user://expeditions/`. On Linux that is `~/.local/share/godot/app_userdata/Fractal Diver/`.

---

## 🌊 What you can play today

### The First Expedition: the core loop

<table>
<tr>
<td width="55%">

1. **Leave Benthic Station Primus.**
2. **Ping sonar** to reveal deposits in the reef.
3. **Phase-Lock** a deposit to mine it. Drilling makes noise, and once the lock ends the noise calls a **Koch Krill** swarm, and a long lock also calls a **Bayesian Barracuda** to hunt you home. Shorter locks call smaller swarms.
4. **Get home** with the cargo. Die and you lose it.
5. **Dock:** sell, repair, and choose between the **Lattice Drill Mk II** and the **Pilotfish drone**.
6. **The Tide turns.** The reef's big shapes and landmark deposits stay put; fine detail, veins and krill re-roll. Fly it again.

The radar remembers a ghost of your last route, where you died, and the deposits you found.

</td>
<td width="45%">
<img src="docs/screenshots/04_sonar_ping_reveals_deposits.png" alt="Sonar reveals a deposit">
</td>
</tr>
</table>

### 🗺 The world

- **The Abyss Disc.** Each map is a 3,000 m disc whose rim is glued to its opposite point: a real projective plane. Cross the edge and you come back mirrored, with your **chirality** flipped.
- **Endless zoom.** The reef is built from octaves of fractal detail that slide seamlessly into one another as you sink, so depth is just a counter and precision never collapses.
- **What you see is what you hit.** The reef shader and the collision code run the same math with integer hashing, so the drawn reef and the solid reef match pixel for pixel.
- **Tiers and sublevels.** Every tier is split into High, Mid and Low sublevels, each its own seeded disc with a guaranteed-navigable channel network.
- **Eleven biomes defined by depth**, each with its own reef shape, surface texture, currents and colour ramp. See [Biomes](#-biomes).

### ⬇ Dive Trenches and the Descent

<table>
<tr>
<td width="45%"><img src="docs/screenshots/12_dive_trench_mouth.png" alt="Dive Trench mouth"></td>
<td width="55%">

Moving between sublevels is a mode change. Fly to a **Dive Trench** and press **Q**, and the game becomes a **pseudo-3D shoot-'em-up** down the trench:

- Shelves rise out of the depth fog; dodge between the left, centre and right basins or take knockback.
- **Cryptids** (Depth Lampreys and Trench Spines) climb toward you and latch on to drag your descent.
- **Q** plunges faster, **E** brakes. The palette crossfades into the next biome as you sink.
- **Up-currents** (**E** at a marker) carry you back to shallower sublevels.

</td>
</tr>
</table>

### ⛏ Mining and minerals

Phase-Lock is an alignment minigame: hold to raise your drill-phase marker, release to let it sink, and keep it inside the ore's moving **resonance band** until Yield fills. Stay inside the whole time for a **Perfect Lock** bonus. It runs in real time, so you're exposed while you drill.

| Mineral | Tier | Band pattern | Base value |
|---|---|---|---|
| 🟦 **Primeite** | I | Jumps at prime-numbered intervals | 8 qb |
| 🟨 **Fibonite** | II | Accelerates by φ each cycle | 22 qb |
| 🟩 **Eulerium** | III | Exponential drift | 60 qb |
| ⬛ **Mandelbrite** | IV | Nested jitter | 160 qb |
| 🟪 **Zetacite** | V | Teleports between "zeros" | 420 qb |

**Data Crystals** also drop from deposits and fights; they are the currency of blueprints and crafting.

### 🦑 Combat, bestiary & endgame bosses

Creatures across Tiers I–V (`#1`–`#20` plus **`ALEPH`**) are thin vector bodies drawn outward from glowing amber fractal cores (**the core is always the weak point**), including Mindvirus-infected variants in deeper waters and NG+. Scan `3×` or defeat `5×` of any species to decode its weaknesses in the **Bestiary Codex (`[K]`)**.

- **Tier I–II Fauna & Minibosses (`#1`–`#6`, `#14`):** Koch Krill, Cantor Jelly, Logarithmic Nautilus, Sierpiński Ray, Menger Cube, Julia Angler, Hilbert Eel, Bayesian Barracuda, Apollonian Grouper.
- **Tier III–V Fauna & Deep Bosses (`#7`–`#19`):** Dragon-Curve Squid, Menger Urchin, Mindvirus Lamprey (`#ff2e88` corruption + hull/fitting devour on death), Lorenz Shoal, Penrose Crab, Weierstrass Hammerhead, Peano Hydra, Collatz Cuttlefish, **`#18` Mandelbrot Leviathan** (gravity wells & cardioid bulbs), and **`#19` Voidwhale Matriarch & Pod** (blowhole Voidic Gas siphoning vs enraged pursuit).
- **Brine Corsairs, Pirate Havens & Radiant Warbands (§17):** Hail Brine Corsairs for Parley/Black Market trades, push the **Explorer ↔ Outlaw** alignment meter, trigger **Grudge** bounties, and liberate **Recursive Dominion**, **Null Covenant**, and **Voidbound Clans** Warlord territories.
- **10,000 m Final Boss (`#20` The Diver Below):** Inside Tier V Low₂ (*The Seed*), faces a 2.4× inverted mirror of your fitted hull across **Phase I: Echo** (counter-sonar rings), **Phase II: Mirror** (copies your weapons & drones), and **Phase III: Recursion** (`RECURSION DETECTED` zoom collapse) -> **`OCEANIC FRACTAL ABYSS :: ORDER 2`**, unlocking **NG+ / Recursion** (`1.07^c` scaling, `Primeite²`, Tiers VI–X+).

**Arsenal & Drones (14 Weapons + 4 Drones)**

- **Bow & Mount Weapons (§12):** Kinetic Dart Tube, Pulse Laser, Sonic Emitter (stun AoE), Plasma Lance, Julia Projector, Railspike Driver, Harpoon Gun, Depth Charge, Arc Tether, Entropy Ray, Lattice Torpedo, Resonance Cannon, Recursion Cannon, Voidic Siphon — scaling with Engine Charge and the **Desperation Curve**.
- **Autonomous Drones (§13):** Pilotfish, Remora, Wrasse, and Lantern drones orbiting and assisting in combat/mining/repairs.
- **Tactical Utility:** In-flight module hotkeys `<kbd>1</kbd>–<kbd>5</kbd>`, `<kbd>Ctrl</kbd>+<kbd>1</kbd>–<kbd>5</kbd>` **Overdrive** surge, Charge Cells (`<kbd>C</kbd>`), and 10 s Warp Home (`<kbd>T</kbd>`).

<p align="center"><img src="docs/screenshots/07_bestiary_and_pulse_laser.png" alt="Bestiary and Pulse Laser" width="80%"></p>

### ❖ Artifact Dives, `10×10` Reliquary, `89` Lore & `ALEPH-NULL`

- **Procedural Artifact Dives (§5–6):** Roll and dive Common–Elite re-diveable Artifact Keys from your Inventory (`[I]` → `[A]`) across **10 fractal families**, **4 non-Euclidean topologies** (`torus`, `klein_bottle`, `mobius`, `sphere`), **16 Run Modifiers** (incl. *Silent Running*, *Temporal Fray*, *Mindvirus Bloom*, *Voidic Storm*), mid-run **Substations** (`9` services), **Restore Beacons (`[B]`)**, and nested **Recursive Seeds**.
- **`89` Lore Archive Chips & `100` Cryptic Figures (§19):** Recover `89` mathematically structured poems (`13` Fibonacci / `13` Pi-ku / `21` Golden Couplets / `21` Sestina / `13` Mirror / `8` Ouroboros) and `100` persistent Cryptic Figures (`55` Abyss / `21` Artifact / `13` Bestiary / `8` Riddle / `3` Seed) inside the `[K]` **Reliquary & Archive Codex**.
- **Secret Endgame Gauntlet (`ALEPH-NULL`):** Assembling `100/100` Cryptic Figures unlocks **Strata 0–9** (*Strange Currents* through *Old Gods* and `ALEPH`, the Metafractal Heart) — awarding the **Singularity Drive** (`Mk I–III` discovered-Tier & Artifact-to-Artifact warping) and the *Aleph* hull livery.

### 🔧 Ship fitting, skill trees & economy

<table>
<tr>
<td width="50%"><img src="docs/screenshots/m4_m7/05_fitting_core_and_skills.png" alt="Skill Trees and Mastery"></td>
<td width="50%"><img src="docs/screenshots/m4_m7/11_abyss_atlas_m.png" alt="Abyss Atlas"></td>
</tr>
</table>

- **Hull Classes & Hardpoints:** **Diver (Mk I–II)**, **Corvette**, **Frigate**, and **Cruiser** with **High, Mid, Low, Core Bay, and Graft** slots constrained by **Power Grid**, **Logic**, **Engine Charge**, and diminishing stacking groups. Dive past Pressure Rating and the hull crushes.
- **3×5 Skill Trees & Module Mastery (§11):** Firing weapons, mining, and surviving hits earns **Module Mastery XP**, yielding **Synapse Points** for **Weapons**, **Armor**, and **Wildcard** trees (`5` branches × `5` rows + `15` Keystones + `NG+` rows `6+`).
- **Full Loot & Forge:** Standard, Uncommon, Magic, **Rare**, **Set** (`4` sets), **Unique** (`12` named artifacts), and **Corrupted** drops; **24 Axioms → 8 Theorems** (`√`, `2`, `=`, etc.) in Fabricator sockets; plus the **Recursion Cube & Forge** to re-tier gear across cycles (`T` → `T+5` / `T+6`).
- **Abyss Atlas (`[M]`):** Fullscreen sonar-painted polar disc chart tracking **50% (Blueprint)** and **100% (Rare Tier+1)** exploration milestones plus live deposit respawn timers.

### 🏛 Stations, pods and people

<table>
<tr>
<td width="50%"><img src="docs/screenshots/18_dock_expedition_summary.png" alt="Expedition summary"></td>
<td width="50%"><img src="docs/screenshots/21_dock_bank_teller.png" alt="Bank tab"></td>
</tr>
</table>

Docking at a **Benthic Station** opens seven tabs:

| Tab | What it does |
|---|---|
| **SUMMARY** | Expedition report, the M2 upgrade choice, saving |
| **AGENTS** | The contract board: six specialists with five-step chains, plus Honor Guard missions |
| **MARKET** | Buy ammo, Charge Cells, Analysis Pings and modules; sell minerals; identify `???` items |
| **BANK** | Move Qbits between your **wallet** (lost on death) and the **bank** (safe) |
| **FABRICATOR** | Socket crafting |
| **HANGAR** | Swap hulls, review cargo hold and stored modules |
| **VIP HUB** | Unlocked by finishing every agent chain |

- **Habitation Pods** are field moorings on other sublevels with a hangar and a pod bay.
- **Drifters** are friendly NPC subs you can hail: Peddlers sell rolled modules, Contractors offer side jobs, Wanderers trade rumours.
- **Agent Vesper's Contract 00** is an in-world tutorial; **F1** skips it.

<p align="center"><img src="docs/screenshots/09_drifter_comms_peddler.png" alt="Drifter comms" width="80%"></p>

### 🔊 Sound & Accessibility

Original chiptune music loops for **explore**, **dock**, **Cantor Drop**, **Descent Rush**, **`#20 The Diver Below` (`seed_boss.wav`)**, and **`ALEPH-NULL` (`aleph_null.wav`)**, plus **39** procedural SFX (including Silent Running mute mode, Singularity Warp, and Overdrive burst), generated by [`tools/audio/gen_audio.py`](tools/audio/gen_audio.py).

Inside **`[K]` → Singularity / NG+**, toggle **CRT Post-Pass (`ON/OFF`)**, **CRT Intensity (`0–100%`)**, **Screen Shake (`ON/OFF`)**, and **High-Contrast HUD (`ON/OFF`)** live.

---

## 🎮 Controls

Every binding is an action in [`scripts/autoload/input_setup.gd`](scripts/autoload/input_setup.gd), and **every screen works on a gamepad**.

<details open>
<summary><b>In flight</b></summary>

| Action | ⌨️ Keyboard / 🖱 mouse | 🎮 Gamepad |
|---|:---:|:---:|
| Move | <kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd> / arrows | Left stick |
| Aim | Mouse | Right stick |
| Boost | <kbd>Shift</kbd> | LB |
| Fire | <kbd>LMB</kbd> | RT |
| Sonar ping | <kbd>Space</kbd> / <kbd>RMB</kbd> | RB |
| Phase-Lock · dock · hail a Drifter | <kbd>F</kbd> | X |
| Toggle active weapon | <kbd>V</kbd> | Y |
| Module hotkeys · Overdrive surge | <kbd>1</kbd>–<kbd>5</kbd> · <kbd>Ctrl</kbd>+<kbd>1</kbd>–<kbd>5</kbd> | — |
| Plant Restore Beacon (in Artifact) | <kbd>B</kbd> | — |
| Use a Charge Cell | <kbd>C</kbd> | R3 |
| Warp home (10 s spool) | <kbd>T</kbd> | L3 |
| Fitting & Skill Trees (`[S]`) | <kbd>Tab</kbd> | Back |
| Inventory & Artifact Keys (`[A]`) | <kbd>I</kbd> | Start |
| Abyss Atlas (Chart & Timers) | <kbd>M</kbd> | — |
| Reliquary `10×10` · Lore · Bestiary · Singularity | <kbd>K</kbd> | — |
| Skip the tutorial | <kbd>F1</kbd> | — |

</details>

<details open>
<summary><b>Trenches and the Descent</b></summary>

| Action | ⌨️ | 🎮 |
|---|:---:|:---:|
| Dive into a trench | <kbd>Q</kbd> | — |
| Ride an up-current | <kbd>E</kbd> | — |
| Plunge (Descent) | <kbd>Q</kbd> | — |
| Brake (Descent) | <kbd>E</kbd> | — |

</details>

<details>
<summary><b>Menus and the dock</b></summary>

| Context | Action | ⌨️ | 🎮 |
|---|---|:---:|:---:|
| Any menu | Move | Arrows / <kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd> | D-pad |
| Any menu | Confirm | <kbd>Enter</kbd> / <kbd>Space</kbd> | A |
| Any menu | Back | <kbd>Esc</kbd> | B |
| Any menu | Pick a numbered row | <kbd>1</kbd>–<kbd>9</kbd> | — |
| Main menu | New game · erase slot (press twice) | <kbd>N</kbd> · <kbd>Backspace</kbd> | Y · X |
| Dock | Switch tab | <kbd>←</kbd> <kbd>→</kbd> | D-pad |
| Dock | Undock | <kbd>Enter</kbd> / <kbd>F</kbd> | A / X |
| Dock | Save and return to main menu | <kbd>M</kbd> | — |
| Summary | Buy upgrade 1 / 2 · save | <kbd>1</kbd> / <kbd>2</kbd> · <kbd>S</kbd> | LB / RB |
| Agents | Accept · turn in | <kbd>Space</kbd> · <kbd>T</kbd> | Y · B |
| Market | Identify `???` items | <kbd>U</kbd> | — |
| Bank | Step size · deposit · withdraw | <kbd>↑</kbd><kbd>↓</kbd> · <kbd>1</kbd> · <kbd>2</kbd> | D-pad · LB · RB |
| Bank | Deposit all · withdraw all | <kbd>3</kbd> · <kbd>4</kbd> | — |
| Hangar | Cycle hull | <kbd>H</kbd> | — |
| Inventory | Use an Analysis Ping | <kbd>U</kbd> | Y |

</details>

> [!NOTE]
> Numbered rows (market items, stored modules, comms options) still need a number key; a cursor UI for gamepads is planned. Debug keys **H** / **R** damage and repair the hull.

---

## 🧭 Roadmap

| Milestone | Scope | Status |
|---|---|:---:|
| **M1** Look & Feel | Render stack, endless zoom, Abyss Disc, ASCII sub, sonar | ✅ Done |
| **M2** First Expedition | Mining, fitting, extraction loop & automated bot gate (`tests/test_m2_gate_bot.gd`) | ✅ Done |
| **M3** Widen the loop | Trenches, Descent, Depth Warden, 5 minerals, fitting, enemies 1–6, loot/crafting, Pilot stats | ✅ Done |
| **M4** Artifact Dives | 10 fractal families, 4 topologies, 16 modifiers, Substations, Jump Gates, Restore Beacons (`tests/test_m4_artifacts.gd`) | ✅ Done |
| **M5** Depth & Mastery | Tiers II–V, Corvette/Frigate/Cruiser, 3×5 Skill Trees/Mastery, 14 weapons/4 drones, Bestiary 7–19, Uniques/Sets/Theorems, Corsairs/Warlords/Mindvirus (`tests/test_m5_depth.gd`) | ✅ Done |
| **M6** Endgame | `#20 The Diver Below` (The Seed), NG+ (`VI–X`), `89` Lore chips, `100` Cryptic Figures, `ALEPH-NULL` (`0–9`), Singularity Drive (`tests/test_m6_endgame.gd`) | ✅ Done |
| **M7** Polish | `[M]` Abyss Atlas, Bestiary Codex, `[1..5]`/Overdrive hotkeys, CRT & accessibility toggles, endgame audio (`tests/test_m7_polish.gd`) | ✅ Done |

> [!NOTE]
> All GDD milestones (**M1–M7**) are implemented and gated behind 16 automated headless `SceneTree` test suites and X11 visual inspection captures. See [`docs/steps/`](docs/steps) for milestone checkpoints and [`GDD.md`](GDD.md#23-roadmap) for full specs.

---

## 🛠 Under the hood

```
 ┌──────────────────────────────────────────────────────────────┐
 │ 5  CRT post pass         curvature · aberration · scanlines   │
 │ 4  UI CanvasLayer        HUD · radar · dock · menus · cards   │
 │ 3  ASCII layer           the sub · bubbles · sonar            │
 │ 2  Vector layer          creatures · ribbons · stations       │
 │ 1  Pixel abyss           ¼-res SubViewport, Bayer-dithered    │
 └──────────────────────────────────────────────────────────────┘
```

- **Twin field.** [`shaders/flow.gdshaderinc`](shaders/flow.gdshaderinc) draws the reef; [`scripts/world/abyss_field.gd`](scripts/world/abyss_field.gd) is its exact CPU twin for collision, currents and deposit placement.
- **No-deeper collision.** A move is accepted only if it doesn't increase hull-probe overlap, so you slide along walls, and a squeeze assist means you can never be wedged in a breathing reef.
- **Deterministic worlds.** `WorldLaws`, `DiscLayout`, `ChannelNet` and `BiomeDef` build every disc from the seed, and a reachability check guarantees every disc can be navigated.
- **Data-driven gear.** Hulls and modules are `.tres` resources in [`data/hulls/`](data/hulls) and [`data/modules/`](data/modules); add one by adding a file.

<details>
<summary><b>📁 Project layout</b></summary>

```
GDD.md               Game design document: the full vision and roadmap (§23)
AGENTS.md            Guide for contributors and coding agents: architecture, invariants, testing
project.godot
scenes/main.tscn     Root node; everything is assembled in scripts/main.gd
scripts/
  autoload/          InputSetup, Palette, Game (state, economy, saves, NG+, charting), Depth (zoom, field), Audio
  world/             Field twin, world laws, discs, channels, biomes, Artifact System/Layout/Controller, LoreReliquary, AlephNullRun
  creatures/         Enemy base, Tier I-V Fauna & Minibosses, Leviathan, Voidwhales, The Diver Below, ALEPH, Corsairs/Warlords
  descent/           The Descent shoot-'em-up
  player/            ASCII sub, 14 weapons, Phase-Lock, sonar, Pilotfish/Remora/Wrasse/Lantern drones
  fitting/           HullDef, ModuleDef, Fitting, PilotStats, SkillTrees
  economy/           MineralDB, LootGen (Standard-Elite, Uniques, Sets, Axioms, Theorems, Recursion Forge)
  quests/            Agents and contracts
  ui/                HUD, radar, dock, fitting/skills, inventory/artifacts, Atlas [M], Reliquary/Lore/Bestiary/Singularity [K], comms, menus
shaders/             Abyss reef, shared field math, CRT
data/                Hull & Module .tres files, ASCII font, zone titles, portraits
audio/               6 chiptune music loops & 39 SFX
tests/               16 headless SceneTree test & gate suites
tools/               Audio generator, M1-M3 & M4-M7 screenshot suites, portrait importer
docs/                Contracts, swarm notes, milestone checkpoints, M1-M7 screenshots
```

</details>

---

## 🧪 Testing

There's no unit-test framework; the entire game is verified end-to-end across **16 headless `SceneTree` test suites** plus X11 visual verification captures.

```bash
GODOT=/path/to/Godot_v4.7.x
for t in tests/test_*.gd; do $GODOT --headless --path . -s "$t" || exit 1; done
```

Key milestone gates:
- `tests/test_m2_gate_bot.gd` — Automated Phase-Lock & haul bot gate (§23.2)
- `tests/test_m3_slice.gd` — Trenches, Descent, enemies 1–6, fitting, audio
- `tests/test_m4_artifacts.gd` — Artifact Dives, topologies, 16 modifiers, Substations, Restore Beacons
- `tests/test_m5_depth.gd` — Corvette/Frigate/Cruiser hulls, Skill Trees, Uniques/Sets/Theorems, Bestiary 7–19, Corsairs/Warlords
- `tests/test_m6_endgame.gd` — 89 Lore, 100 Figures, `#20 The Diver Below`, NG+ (`VI–X`), `ALEPH-NULL` (`0–9`), Singularity Drive
- `tests/test_m7_polish.gd` — Abyss Atlas (`[M]`), charting 50%/100%, live CRT/accessibility, hotkeys/Overdrive, Bestiary Codex, audio

Scripted runs never touch your saves or expedition logs (`Game.persist_enabled = false`).

### 📸 Screenshot suites

```bash
$GODOT --path . -s tools/screenshots/capture_suite.gd [-- --out=/abs/dir]
$GODOT --path . -s tools/screenshots/capture_m4_m7_suite.gd [-- --out=/abs/dir]
```

Needs an active display. [`tools/screenshots/capture_suite.gd`](tools/screenshots/capture_suite.gd) saves 22 core PNGs + contact sheet to [`docs/screenshots/`](docs/screenshots), and [`tools/screenshots/capture_m4_m7_suite.gd`](tools/screenshots/capture_m4_m7_suite.gd) saves 18 M4–M7 showcase PNGs + contact sheet to [`docs/screenshots/m4_m7/`](docs/screenshots/m4_m7):

<p align="center"><img src="docs/screenshots/m4_m7/00_contact_sheet.png" alt="M4-M7 Contact sheet" width="90%"></p>

The biome tour is a separate tool. It parks the sub on a channel centreline in each of the 11 biomes, checks its hull touches no reef, and writes `docs/screenshots/biomes/`:

```bash
$GODOT --path . -s tools/screenshots/capture_biomes.gd [-- --out=/abs/dir]
```

---

## 🤝 Contributing

- Read [`AGENTS.md`](AGENTS.md) first. It lists the invariants that, if broken, cause invisible walls.
- [`GDD.md`](GDD.md) is the source of truth for design. When gameplay changes, update the matching section.
- Add input through `InputSetup` actions, never raw key codes, and use only the `Palette` colours.

<div align="center">
<br>
<sub><code>// SIGNAL LOST BELOW 10,000 m · THE DIVER BELOW IS WAITING //</code></sub>
</div>
