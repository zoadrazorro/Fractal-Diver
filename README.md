<div align="center">

<img src="docs/screenshots/02_title_card_entering_the_abyss.png" alt="Fractal Diver: the Sunlit Lattice Shelf title card" width="100%">

# FRACTAL DIVER

**A tiny pilot in a subatomic submarine dives into an endlessly zooming oceanic fractal.**<br>
Mine strange minerals, fit your sub like a warship, and get home before the abyss eats you.

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![GDScript](https://img.shields.io/badge/GDScript-only-2de2c4?style=for-the-badge&logo=godotengine&logoColor=060b1f)](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/)
[![Renderer](https://img.shields.io/badge/Renderer-GL_Compatibility-3b1f5c?style=for-the-badge)](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)
[![Status](https://img.shields.io/badge/Status-Playable_prototype-ffb000?style=for-the-badge)](#-roadmap)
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
3. **Persistent ocean, roguelite pockets.** The Abyss is a fixed world you learn; Artifact Dives *(planned)* are random, high-stakes runs carved out of it.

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
<summary><b>📸 Full gallery: all 22 shots</b></summary>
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

> [!TIP]
> Every shot is staged automatically by [`tools/screenshots/capture_suite.gd`](tools/screenshots/capture_suite.gd) through the game's real code paths. See [Screenshot suite](#-screenshot-suite).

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
- Each shot shows the sub parked on a channel centreline, clear of the reef. Tiers IV and V generate in full and can be flown; their creatures arrive in later milestones.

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

### 🦑 Combat and the bestiary

Creatures are thin vector bodies drawn outward from glowing amber fractal cores. **The core is always the weak point.**

| Creature | Role | Signature |
|---|---|---|
| **Koch Krill** | Swarm | Snowflake-edged schools that arrive after you drill |
| **Bayesian Barracuda** | Hunter | Called by mining; tracks where it *thinks* you are, and a sonar ping gives you away |
| **Cantor Jelly** | Common | Rides currents, sheds shock rings, splits on death |
| **Sierpiński Ray** | Glider | Wide swoops, subdividing afterimages, chevron stings |
| **Menger Cube** | Sentry | Armoured nested squares that block channels and fire 4-way pulses |
| **Julia Angler** | Ambusher | A bright Julia-set lure, then a sudden lunge |
| **Hilbert Eel** | Elite | Space-filling segmented body that coils and constricts |
| **Apollonian Grouper** | **Miniboss** | Circle-packed body that sheds a brood of circle-fish |
| **Logarithmic Nautilus** | Ambient | A razor-wire spiral shell around a boiling Julia eye |

**Weapons**

- **Dart Tube** (kinetic): ammo-based torpedoes, restocked at stations.
- **Pulse Laser** (energy): draws on Engine Charge and follows the **Desperation Curve**, hitting harder as your hull fails.
- **Charge Cells** refill Engine Charge in a pinch; **Warp Home** spools for 10 s and is cancelled by damage.

<p align="center"><img src="docs/screenshots/07_bestiary_and_pulse_laser.png" alt="Bestiary and Pulse Laser" width="80%"></p>

### 🔧 Ship fitting and loot

<table>
<tr>
<td width="50%"><img src="docs/screenshots/10_ship_fitting_bay.png" alt="Fitting bay"></td>
<td width="50%"><img src="docs/screenshots/11_inventory.png" alt="Inventory"></td>
</tr>
</table>

- **High, Mid and Low slots** constrained by **Power Grid**, **Logic** and **Engine Charge**. Modules in the same stacking group give diminishing returns.
- **Hulls:** Diver Mk I and Mk II. Each has a **pressure rating**: dive past it and the hull starts to crush.
- **Modules:** Lattice Drill Mk II, Pulse Laser, Pilotfish Drone, Cavitation Shield Booster, Overdrive Capacitor, Pressure Bulkhead.
- **Tier I loot:** Standard, Uncommon and Magic rarities with rolled affixes. Magic items drop unidentified (`???`) until you identify them at a market or with an Analysis Ping.
- **Crafting:** two-socket modules at the station Fabricator.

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

### 🔊 Sound

Original chiptune music for exploring, docking, the Cantor Drop and the Descent, plus generated SFX. Everything is produced by [`tools/audio/gen_audio.py`](tools/audio/gen_audio.py).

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
| Toggle Dart / Laser | <kbd>V</kbd> | Y |
| Use a Charge Cell | <kbd>C</kbd> | R3 |
| Warp home (10 s spool) | <kbd>T</kbd> | L3 |
| Fitting (read-only away from a dock) | <kbd>Tab</kbd> | Back |
| Inventory | <kbd>I</kbd> | Start |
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
| **M2** First Expedition | Mining, fitting and extraction in one loop | 🟡 Built; playtest gate pending |
| **M3** Widen the loop | Trenches, the Descent, 5 minerals, full fitting, enemies 1–6, Tier I loot | 🟡 Mostly built (pilot stats and deeper affixes to come) |
| **M4** Artifact Dives | Procedural roguelite runs, Substations, Jump Gates | 📝 Data stubs only |
| **M5** Depth & Mastery | Tiers II–V content, hulls, skill trees, Mindvirus, NPC factions | 🟠 Saves, contracts, Drifters and pods pulled forward |
| **M6** Endgame | Voidwhales, bosses, NG+, the Diver Below | 📝 Design |
| **M7** Polish | Audio, accessibility, balancing | 📝 Design |

> [!IMPORTANT]
> The next step is the **M2 playtest gate** ([GDD §23.2](GDD.md#23-roadmap)): play the loop, tune its levers, and only then open new breadth.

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
  autoload/          InputSetup, Palette, Game (state, economy, saves), Depth (zoom, field queries), Audio
  world/             Field twin, world laws, discs, channels, biomes, deposits, station, pods, trenches, loot
  creatures/         Enemy base + one manager per enemy, NPC Divers, Descent Cryptids
  descent/           The Descent shoot-'em-up
  player/            ASCII sub, weapons, Phase-Lock, sonar, Pilotfish
  fitting/           HullDef, ModuleDef, Fitting
  economy/           MineralDB, LootGen
  quests/            Agents and contracts
  ui/                HUD, radar, dock, fitting, inventory, comms, menus, title cards
shaders/             Abyss reef, shared field math, CRT
data/                Hull and module .tres files, ASCII font, zone titles
audio/               Chiptune music and SFX
tests/               Headless regression tests
tools/               Audio generator, screenshot suite
docs/                Contracts, swarm notes, screenshots
```

</details>

---

## 🧪 Testing

There's no unit-test framework; the game is checked with headless `SceneTree` scripts and rendered frames.

```bash
GODOT=/path/to/Godot_v4.7.x
$GODOT --headless --path . --quit-after 120            # smoke test
$GODOT --headless --path . -s tests/test_world_laws.gd   # tier laws, disc navigability
$GODOT --headless --path . -s tests/test_m3_slice.gd     # trenches, Descent, enemies, fitting, audio
$GODOT --headless --path . -s tests/test_input_actions.gd  # keyboard + gamepad through every screen
```

Scripted runs never touch your saves or expedition logs.

### 📸 Screenshot suite

```bash
$GODOT --path . -s tools/screenshots/capture_suite.gd [-- --out=/abs/dir]
```

Needs a display and takes about two minutes. It writes 22 PNGs and a contact sheet to [`docs/screenshots/`](docs/screenshots):

<p align="center"><img src="docs/screenshots/00_contact_sheet.png" alt="Contact sheet" width="90%"></p>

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
