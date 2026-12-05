# Fractal Diver — 8-Agent Swarm Orchestration

## Specialist Roster (`model: gemini-4-hydrogen-medium`)

| Agent | Definition | Primary GDD Sections | Owned Files / Subsystems |
|---|---|---|---|
| `abyss-architect` | [.agents/agents/abyss-architect.md](../../.agents/agents/abyss-architect.md) | §2 (Fractal), §4, §20, §22 | `shaders/*`, `abyss_field.gd`, `world_laws.gd`, `biome_def.gd`, `disc_layout.gd`, `channel_net.gd`, `current_ribbons.gd`, `depth.gd` |
| `hull-smith` | [.agents/agents/hull-smith.md](../../.agents/agents/hull-smith.md) | §4.3, §10, §11, §13 | `ascii_sub.gd`, `ascii_bubbles.gd`, `input_setup.gd`, future `scripts/fitting/*`, `data/hulls/*`, `data/modules/*` |
| `arsenal-engineer` | [.agents/agents/arsenal-engineer.md](../../.agents/agents/arsenal-engineer.md) | §8.1, §9, §12 | `weapons.gd`, `pilotfish.gd`, `phase_lock.gd`, `sonar.gd`, `deposits.gd`, future `scripts/weapons/*` |
| `bestiary-forger` | [.agents/agents/bestiary-forger.md](../../.agents/agents/bestiary-forger.md) | §2 (Vector Life), §7.3, §16, §18 | `krill_swarm.gd`, `nautilus.gd`, `julia_core.gdshader`, future `scripts/creatures/*`, `data/enemies/*` |
| `expedition-quartermaster` | [.agents/agents/expedition-quartermaster.md](../../.agents/agents/expedition-quartermaster.md) | §6, §7, §8, §14, §15, §17 | `game_state.gd`, `station.gd`, future `scripts/economy/*`, `scripts/loot/*`, `scripts/npc/*` |
| `terminal-ui` | [.agents/agents/terminal-ui.md](../../.agents/agents/terminal-ui.md) | §2 (ASCII UI), §19, §21, §23.2 | `palette.gd`, `depth_meter.gd`, `minimap.gd`, `dock_screen.gd`, `title_card.gd`, `ascii_font.gd`, `zone_titles.gd` |
| `descent-director` | [.agents/agents/descent-director.md](../../.agents/agents/descent-director.md) | §3, §4.6, §5, §19, §23 | `main.gd`, `tests/*`, future `scripts/descent/*`, `scripts/artifacts/*`, `scripts/secrets/*` |
| `chiptune-composer` | [.agents/agents/chiptune-composer.md](../../.agents/agents/chiptune-composer.md) | §2 (Sonar audio), §4.7, §5.5, §14.2, §23 (M7) | `tools/audio/*`, `audio/*`, `scripts/autoload/audio.gd`, future `data/audio/*` |

## Non-Overlap & Topic Sprint Protocol
1. **Concurrency limit:** Drive **at most 3 agents at a time** to conserve usage.
2. **Baseline gate:** `tests/test_world_laws.gd` and `--headless --path . --quit-after 120` must pass before and after each topic sprint.
2. **Parallel non-overlapping delegation:**
   - **Cross-system sprints:** each agent modifies only its owned files.
   - **Single-topic sprints (e.g., Bestiary / Enemies, Weapons, Modules):** the orchestrator defines the shared interface first (or assigns `bestiary-forger` / `arsenal-engineer` to freeze the contract), then delegates one distinct file per agent (e.g., 7 distinct enemy scripts in `scripts/creatures/`), with `descent-director` wiring and running headless verification.
3. **5-Action Checkpoint Rule:** Every 5 actions (tool calls), each active agent writes `docs/steps/Step_<gdd_section>_<agent>_<YYYYMMDD_HHMMSS>.md`.
4. **Build thin slices first:** Start from the M2 prototype and expand sequentially along `GDD.md` §23 (`M2 gate tuning -> M3 -> M4 -> M5 -> M6 -> M7`).
