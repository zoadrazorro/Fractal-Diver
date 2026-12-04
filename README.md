# Fractal Diver

A tiny pilot in a subatomic submarine dives into an endlessly zooming oceanic fractal. Mine strange minerals, fit your sub, and get home before the abyss eats you.

It looks like a vintage sonar terminal peering into infinity. The game has three art layers, tied together by one palette and a CRT post pass:

- **Fractal abyss:** chunky, dithered pixels that zoom forever.
- **Creatures:** razor-thin vector lines with glowing amber fractal cores.
- **Your sub:** made of ASCII glyphs.

> **Status:** early prototype. The visual and movement milestone (M1) is done. The first playable vertical slice, **The First Expedition** (M2), is in and being playtested.

## The First Expedition

One short loop that tests mining, fitting and extraction together:

1. Leave **Benthic Station Primus**.
2. **Ping sonar** to reveal Primeite deposits.
3. **Phase-Lock** to mine. Drilling makes noise, and noise draws **Koch Krill**.
4. **Get home** with your cargo. If you die, you lose it.
5. **Dock**: sell, repair, and choose between a **Lattice Drill Mk II** and a **Pilotfish drone**.
6. **The Tide turns.** The reef's large shapes and the landmark deposits stay where they are, while the fine detail, veins and krill re-roll. Fly it again.

The radar shows a ghost of your last route, where you died and the deposits you found. Each expedition writes a JSON log to `user://expeditions/`.

## Running

You need [Godot 4.7](https://godotengine.org/) (standard build; GDScript only, no .NET).

```bash
git clone https://github.com/zoadrazorro/Fractal-Diver.git
cd Fractal-Diver
godot --path .            # or open project.godot in the editor and press F5
```

The main scene is built in code (`scripts/main.gd`), so `scenes/main.tscn` looks empty in the editor. That's expected.

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Aim | Mouse | Right stick |
| Fire dart torpedoes | Left click | RT |
| Sonar ping | Space / right click | RB |
| Boost | Shift | LB |
| Phase-Lock (hold to raise the marker) / dock | F | X |
| Buy upgrade (dock screen) | 1 / 2 | D-pad left / right |
| Undock | Enter | A |
| Debug: damage / repair hull | H / R | n/a |

## Project layout

```
GDD.md              Game design document (the full vision + roadmap, §23)
AGENTS.md           Guide for coding agents: architecture, invariants, testing
project.godot
scenes/main.tscn    Root node; everything is assembled in scripts/main.gd
scripts/
  autoload/         InputSetup, Palette, Game (economy, Tide, logs), Depth (zoom, field queries)
  world/            AbyssField (CPU twin of the reef shader), deposits, station, current ribbons
  player/           ASCII sub, sonar, bubbles, Phase-Lock, weapons, Pilotfish drone
  creatures/        Nautilus, Koch Krill swarm
  ui/               HUD, radar, title card, dock screen
shaders/            Abyss reef, shared field math (flow.gdshaderinc), Julia core, CRT
data/               ASCII block font, zone title banners
```

## How it works (briefly)

- **Endless zoom:** the reef is built from layers of fractal detail. As you dive, each layer slides seamlessly into the next, so there's no Mandelbrot-style precision collapse and depth is just a counter.
- **Collision matches the pixels:** the same reef math runs in the shader and in GDScript. It uses integer hashing and per-layer offsets computed on the CPU, so the reef you see is exactly the reef you hit.
- **The Abyss Disc:** the map is 3,000 m across, and its edge is glued to the opposite side (a real projective plane). Cross it and you come back mirrored.

## Roadmap

| Milestone | Scope |
|---|---|
| M1: Look & Feel ✅ | Render stack, endless zoom, Abyss Disc, ASCII sub, sonar |
| **M2: First Expedition** ⏳ | Vertical slice across mining, fitting and extraction, gated by playtest |
| M3: Widen the loop | More minerals, full fitting, weapons, loot generator, pilot stats |
| M4: Artifact Dives | Procedural artifact runs, Substations, Jump Gates |
| M5: Depth & Mastery | Tiers II–V, hulls, skill trees, Mindvirus, NPC factions |
| M6: Endgame | Voidwhales, bosses, NG+, Cryptic Figures, Singularity Drive |
| M7: Polish | Audio, accessibility, balancing |

The full details are in [`GDD.md`](GDD.md).
