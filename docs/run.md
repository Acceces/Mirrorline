# Run (first playable loop)

Built 2026-12-23 (user agreed: "build your suggested approach"). The smallest playable run around
the duels, so gear and modules are judged as **choices** ("would I pick this over that?") instead
of on the skirmish bench, where everything is always available. A stand-in for the map layer in
`map.md` (flagship, regions, sorties): it keeps the duels and grows from here. Not built: saving,
meta progression, economy, events, the flagship.

Code: `scripts/run/run_state.gd` (`RunState`), `scripts/ui/run_map.gd` (`RunMap`),
`scripts/ui/reward_view.gd` (`RewardView`), `scripts/ui/run_end_view.gd` (`RunEndView`), the flow
in `scripts/main.gd` ("run" section).

**Placeholder (user, 2026-12-23):** the column chart is "completely off" from the region view the
user imagines (a top-down system map with 3D planets, `map.md`); it will be rebuilt from scratch.
The duel flow, Integrity carry-over and the reward step are what carries over.

## Flow
Main menu **NEW GAME** → chart → pick a reachable node → duel → (win) reward → chart → ... → the
boss → run end → main menu. A lost duel, or one aborted from the pause menu ("Abort (ends the
run)"), ends the run ("RUN LOST"); beating the boss ends it won ("RUN COMPLETE"). Esc on the chart
abandons the run (back to the main menu; the run is not kept). Watching a replay after a duel
works as usual: the fight is settled when the replay starts, and leaving the replay goes on to
the reward.

## The chart (`RunState`, `RunMap`)
- `COLUMNS` 6, fought left to right, `NODES_PER_COLUMN` 3, the last column a single **boss**.
- Skill per column (`SKILLS`): Rookie, Regular, Regular, Veteran, Elite, Ace (boss). Each fight
  node rolls a personality (all five); the node shows it (title) and the skill (caption), its
  tooltip the personality's description (the skill's description line was removed, user).
- The opponent's gear count per column (`ENEMY_GEAR`): 2, 2, 3, 3, 4, 4 (the opponent's `"gear"`
  config key caps its rolled gear, `Battle._spawn_enemies`; modules stay the personality's). With
  full kits from the first fight the stand-in autopilot lost most first fights.
- **Repair docks**: one node of columns 2 and 4 (`REPAIR_COLUMNS`) is a dock instead of a duel:
  Integrity back to 100%, no fight.
- Links: each node reaches the nodes beside it in the next column (row ±1), every node of the
  second-last column reaches the boss. The route travelled is drawn in the good colour, the links
  out of the current node in the friendly colour; reachable nodes are the buttons.
- Left panel: the ship (Integrity bar and %, hardpoints, modules, gear with empty slots), every
  line with its tooltip.
- Everything is rolled from the run seed (`RunState.rng`, never `Battle.rng`); each duel gets its
  own seed from the run seed and the node.

## The ship
- Starts with the Harrow's default weapons and PD modes, the default module of every group
  (`ModuleDef.DEFAULTS`) and **2 of 4 gear** (`START_GEAR`: Interceptors, Flares).
- **Integrity carries over** between duels as a share of the maximum (`RunState.integrity`; the
  battle config's `start_integrity`, applied in `Battle._spawn_player` after armour thickness).
  Repair Drones still heal in a fight as usual.

## Rewards (`RewardView`)
After every won duel except the boss: **pick 1 of 3** (`OFFERS`) or **skip**.
- **Repair** (offered first whenever Integrity is under 95%): +50% Integrity (`REPAIR_REWARD`), up
  to 100%.
- **Gear** not fitted yet, while a gear slot is free (it goes into the free slot).
- **A module** not fitted, any group: it replaces that group's module (the tooltip says which).
- Cards: kind (Gear / the module group / Ship), name, the description; the full tooltip as in the
  loadout menu.

## Checks
- `--run --run-autoplay --autopilot` plays a whole run unattended (first reachable node, first
  reward, each battle left 1 s after it ends); with `--kill-at=3` every fight is a quick win,
  which exercises docks, rewards and the boss. First check (seed 7, `--kill-at=3`): 4 wins, 2
  docks, Swarm, Surge and Emergency Patch picked, run won.
- `--run-view=map|reward|end` opens a view for screenshots (reward and end fake a result).
- The autopilot (the "average" test pilot) isn't a player: it lost most runs in the first two
  fights and always takes the first offer, often Repair. Not a balance signal.

## Open
Run length and the skill ramp; whether gear can be swapped once all slots are full; module and
gear rarity; enemy kits by column beyond the gear count; saving a run; what the map layer keeps
from this (`map.md`).
