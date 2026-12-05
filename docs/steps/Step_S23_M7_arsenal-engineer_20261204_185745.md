# Step Log — Audio Wave 2 (Batch A)

- **Role:** arsenal-engineer
- **Section:** GDD §23 M7
- **Timestamp:** 2026-12-04 18:57:45

## Actions (6–10)
6. Edited `scripts/player/sonar.gd` to trigger `play_sfx("sonar_ping", 0.03, 0.0)` via guarded `/root/Audio` lookup when a sonar ping fires.
7. Edited `scripts/player/weapons.gd` to add `_play_sfx` helper and trigger `play_sfx("dart_fire", 0.06, -2.0)` on dart launch and `play_sfx("dart_hit", 0.08, -2.0)` when `hit` is true (krill or reef impact, skipped on passive timeout).
8. Edited `scripts/player/pilotfish.gd` to trigger `play_sfx("pilotfish_zap", 0.07, -3.0)` via guarded `/root/Audio` lookup when Pilotfish fires at a target.
9. Edited `scripts/player/phase_lock.gd` to trigger `play_sfx("lock_tick", 0.04, -5.0)` via guarded `/root/Audio` lookup when `_step_t <= 0.0` while `active` and `in_range`.
10. Ran `~/Documents/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --quit-after 120` (exited with code 0) and verified `git diff -- scripts/player/`.
