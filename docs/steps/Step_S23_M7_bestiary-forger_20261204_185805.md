# Step S23.M7 — Bestiary Forger Checkpoint

- **Agent:** `bestiary-forger` (`gemini-4-hydrogen-medium`)
- **Active GDD Section:** §23 M7 (Audio Wave 2, Batch B — Koch Krill SFX wiring)
- **Owned File:** `scripts/creatures/krill_swarm.gd`

## Actions Taken
1. Read `scripts/creatures/krill_swarm.gd` (lines 1–161) to inspect current krill death and bite-windup execution paths.
2. Read `scripts/autoload/audio.gd` (lines 1–220) to verify `Audio.play_sfx(id: String, pitch_jitter := 0.05, vol_db := 0.0)` and confirm `"krill_pop"` / `"krill_bite"` entries in `SFX_FILES`.
3. Edited `scripts/creatures/krill_swarm.gd` to call `Audio.play_sfx("krill_pop", 0.08, -3.0)` when `k.hp <= 0.0` before `krill.remove_at(i)`.
4. Edited `scripts/creatures/krill_swarm.gd` to call `Audio.play_sfx("krill_bite", 0.06, -1.0)` when `sub.call("take_damage", BITE, "koch_krill")` executes after bite windup.
5. Ran headless verification `~/Documents/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --quit-after 120`.

## Invariants Verified
- Strict `Palette` (`FOAM`, `TEAL`, `AMBER`), additive `CanvasItemMaterial`, fixed `11.0` px Koch scale, and `Game.note("krill_killed")` / `take_damage(..., "koch_krill")` contracts preserved unchanged.
- `Audio.play_sfx` called only with valid SFX keys (`"krill_pop"`, `"krill_bite"`) and exact requested parameters (`(0.08, -3.0)` and `(0.06, -1.0)`).

## Verification Output
- `~/Documents/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --quit-after 120` -> exited with code `0` (`[Game] TI Mid (sunlit_lattice) disc: 108 nodes, 771 segs, 2 trenches, 6 basins, baked in 67 ms`).
