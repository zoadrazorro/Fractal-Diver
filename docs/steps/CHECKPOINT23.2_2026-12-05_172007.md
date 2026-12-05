# CHECKPOINT 23.2 — M2 Playtest Gate Bot Tuning
Timestamp: 2026-12-05 17:20:07 EST
GDD Section: §23.2 (M2 Gate), §9 (Phase-Lock), §12/§23.1 (Pilotfish Drone)

## Structural Decisions & Changes
1. **Phase-Lock Base Accessibility (`scripts/player/phase_lock.gd`):**
   - Tuned `FILL` from `0.13` to `0.145` and `DRAIN` from `0.07` to `0.055`.
   - Bot results (`tools/playtest/lock_bot.gd`):
     - `base` at 0.50s reaction improved from 67% / 10.1s -> **93% / 9.3s**; 0.15s reaction = **100% / 7.4s** (swarm `4.0`).
     - `drill2` at 0.15s reaction = **100% / 4.8s** (swarm `3.0`). Base locks still exceed the 3.0s Barracuda noise threshold while Drill Mk II yields a >35% speedup.
2. **Pilotfish Cargo Escort Role (`scripts/player/pilotfish.gd`):**
   - Expanded orbit intercept range (`500 -> 540` px), boosted damage (`8.0 -> 9.0`), and accelerated fire cadence when hauling ore (`ESCORT_FIRE_EVERY = 0.50` vs `FIRE_EVERY = 0.65`) to reinforce hauling safety against swarms & Barracuda.
3. **Dock Upgrade Choice Visibility (`scripts/ui/dock_screen.gd`):**
   - Highlighted Quick Utility Bay in `Palette.AMBER` with an explicit `UPGRADE AFFORDABLE — PRESS [1] OR [2] TO INSTALL` callout once `qbits >= UPGRADE_COST`.

## Gate Test Outputs
- `tools/playtest/tide_probe.gd`: `same_as_tide0 = [1.0, 0.9, 0.905, 0.908, 0.902, 0.906, 0.907, 0.906]` across 8 Tides.
- `tests/test_m2_gate_bot.gd`: `DONE fails=0` (`24/25` base bot completion, `25/25` drill2, Pilotfish escort cadence `0.50 < 0.65`).
- `tests/test_krill_noise.gd`: `DONE fails=0`.
