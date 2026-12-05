# Step S23 M7 — descent-director (2026-12-04 18:57)

- Read `project.godot`, `scripts/main.gd`, and `scripts/autoload/audio.gd` to confirm autoload ordering and `Audio.bind_world(world)` API.
- Verified `main.gd` exposes `sub`, `station`, `phase_lock`, and `deposits` properties after `_build_world()` and `_build_ui()`.
- Next: register `Audio` autoload in `project.godot`, call `Audio.bind_world(self)` in `scripts/main.gd`, and verify with Godot headless smoke test and world laws test.
