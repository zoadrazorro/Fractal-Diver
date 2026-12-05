# Step Log — Audio Wave 2 (Batch A)

- **Role:** arsenal-engineer
- **Section:** GDD §23 M7
- **Timestamp:** 2026-12-04 18:57:00

## Actions (1–5)
1. Read `scripts/autoload/audio.gd` (read-only) to verify `play_sfx(id, pitch_jitter, vol_db)` signature, SFX IDs, and existing signal hooks.
2. Read `scripts/player/sonar.gd` to locate sonar ping trigger.
3. Read `scripts/player/weapons.gd` to locate dart launch and dart hit/timeout logic.
4. Read `scripts/player/pilotfish.gd` to locate Pilotfish drone firing logic.
5. Read `scripts/player/phase_lock.gd` to locate Primeite resonance band step logic (`_step_t <= 0.0`).
