# Fractal Diver: Agent Guide

A tiny pilot in a subatomic submarine dives into an endlessly zooming oceanic fractal. Godot 4.7 (GL Compatibility renderer), GDScript only. The design document is `GDD.md`, and it is the source of truth for game design. The roadmap is in §23.

## Current focus

**M2: First Expedition**, a vertical slice (GDD §23.1–23.2). The loop is:

1. Leave Station Primus.
2. Use sonar to find a deposit.
3. Phase-Lock mine it while Koch Krill close in.
4. Get home with the cargo.
5. Choose between the Lattice Drill Mk II and the Pilotfish drone.
6. The Tide turns, and the player flies the route again.

The gate is the set of playtest questions in §23.2.

Build thin, whole-loop slices before deep systems. Don't widen a system, such as more minerals, loot affixes or new hulls, until the slice passes its playtest. Out-of-scope work belongs in the GDD roadmap, not the code.

## Running

```bash
GODOT=~/Documents/Godot_v4.7.2-stable_linux.x86_64   # adjust to your install
$GODOT --path .                                       # play (main scene: scenes/main.tscn)
$GODOT --headless --path . --quit-after 120           # smoke test: parse + run 120 frames
```

The scene is assembled in code (`scripts/main.gd`), so `main.tscn` looks empty in the editor. That is expected.

**Controls:**
- **Movement and aim:** WASD/left stick to move; mouse/right stick to aim; Shift/LB to boost.
- **Actions:** LMB/RT to fire; Space/RMB/RB for sonar; F/X to Phase-Lock or dock.
- **Dock screen:** 1 and 2 buy an upgrade; Enter undocks.
- **Debug:** H damages the hull, R repairs it.

## Testing

There is no unit-test framework. Verify with headless `SceneTree` scripts and rendered frames.

- **Logic tests:** write a script that `extends SceneTree`, run it with `$GODOT --headless --path . -s path/to/test.gd`, and `print` the results.
  - Autoloads are **not ready in `_init`**. Instantiate `res://scenes/main.tscn` on the first `_process` frame, and reach autoloads with `root.get_node("Game")` / `root.get_node("Depth")`.
  - In a `SceneTree` script, `_process` must be declared `-> bool`.
- **Visual checks:** `$GODOT --path . -s test.gd --write-movie out/frame_.png --fixed-fps 30 --quit-after N` writes PNG frames. Movie Maker is slow, so it is not a measure of real frame rate.
- Put throwaway test scripts and frames outside the repo.
- After changing reef, collision, or shader math, compare a rendered frame against the CPU collision map (`Depth.density_at` vs. the drawn pixels). Away from reef edges they should agree on about 100% of samples. CRT curvature causes small mismatches right at edges.

## Architecture

**Render stack, bottom to top:**
1. **Pixel abyss:** a SubViewport at 1/4 resolution, nearest filtering, Bayer-dithered to the palette. Shader: `shaders/abyss.gdshader`.
2. **Vector layer:** creatures, ribbons, deposits, station and krill, drawn with `_draw` and usually additive blending.
3. **ASCII layer:** the sub (glyph grid on a filled vector backing), bubbles and sonar.
4. **UI CanvasLayer:** HUD, radar, Phase-Lock panel and dock screen.
5. **CRT post pass:** `shaders/crt.gdshader`.

**Autoloads:**
- `InputSetup`: builds the input map in code. Add new actions there, not in `project.godot`.
- `Palette`: the colour constants and the monospace font. Use only these colours.
- `Game` (`scripts/autoload/game_state.gd`): world seed, Tide, Qbits, cargo, the upgrade, expedition stats, route memory and JSON logs (`user://expeditions/`).
- `Depth`: zoom/depth state, per-band visual variety, and the field queries `density_at`, `flow_at`, `view_rect` and `bloom`.

**Wiring:** nodes are wired by `main.gd` through `set("sub", …)`. Gameplay nodes report stats with `Game.note(key)` and `Game.note_damage(amount, source)`.

**World space:**
- Pixels, with the origin at the map centre ("the Eye"). `AbyssField.PX_PER_M = 18`.
- Field space: 1 unit = 540 px = 30 m.
- The map is the **Abyss Disc**: radius 1500 m, rim glued to its antipode (a real projective plane). Crossing the rim mirrors the tangential velocity and flips `chirality`.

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
6. **Reef interiors render in the violet ramp and open water in navy.** Never let a reef interior dither down to navy.
7. **Coves** (`Game.coves` → `clear_pts` uniforms, plus `Game.cove_clearing` on the CPU) must be applied identically on both sides.
8. **The zoom is log-periodic octave sliding,** indexed by the absolute octave `n = z_floor + i`. Keep it seamless: anything per-octave must be a function of `n` and `k`, not of screen position.

## Conventions

- **GDScript:** static typing where it can be inferred, tabs for indentation, `##` doc comments on non-obvious functions. `wrap` is a GDScript built-in, so don't shadow it (hence `wrap_disc`).
- **Art direction (GDD §2):**
  - Palette only: navy, violet, teal, amber, foam.
  - Player and NPC subs are ASCII glyph grids on a vector backing.
  - Creatures are thin vector lines with amber fractal cores.
  - Zone entries get an ASCII-art all-caps title card (`data/zone_titles.gd`).
- **Design changes:** when gameplay changes, update the matching `GDD.md` section and keep section numbering consistent (the `###` numbers follow their `##` parent).
- **Commits:** don't commit unless asked. Commit `.uid` files; never commit `.godot/`.
