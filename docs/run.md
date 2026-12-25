# Run

What NEW GAME starts: the flagship on the solar map (`map.md` "Built: first step"), duels at
guarded places, a reward after each win. Built 2026-12-23 as a six-column chart of duels ending in
an Ace boss; the chart was **replaced by the map 2026-12-24** (user: it was "completely off" from the
region view they imagined). Not built: saving, economy, factions, events, the hunter fleet, the
Launch (so a run can be lost but not won yet).

Code: `scripts/run/run_state.gd` (`RunState`), `scripts/run/solar_map.gd` (`SolarMap`),
`scripts/ui/map_view.gd` (`MapView`), `scripts/ui/map_models.gd` (`MapModels`),
`scripts/ui/reward_view.gd` (`RewardView`), `scripts/ui/run_end_view.gd` (`RunEndView`), the flow in
`scripts/main.gd` ("run" section).

## Flow
**No fights since 2026-12-25** (user): stations and guarded places are off for now (`SolarMap.with_places`,
`map.md`), so a run is the map alone; duels, rewards and repairs below apply when they are on.

**The map has no buttons since 2026-12-25** (blank slate, `map.md`): travel, transfer, engage and repair only work
through `MapView.act()` (`--run-autoplay`) until new controls are designed.

Main menu **NEW GAME** -> map -> travel to a guarded place -> engage -> duel -> (win) reward -> map.
A lost duel, or one aborted from the pause menu ("Abort (ends the run)"), ends the run ("RUN
LOST"). Esc on the outer system asks before abandoning the run (it isn't saved). Watching a replay
after a duel works as usual: the fight is settled when the replay starts.

- Opponents are rolled per place from the region's `skills` and carry its `gear` count
  (`SolarMap.REGIONS`; the opponent's `"gear"` config key, `Battle._spawn_enemies`): Rookies and
  Regulars with 2 gear round Earth, harder outwards and at Mercury, Aces at Neptune.
- Everything is rolled from the run seed (`RunState.rng`, never `Battle.rng`); each duel gets its
  own seed from the run seed and the place.
- **Stations** restore Integrity to 100%, up to 48 h for all of it (`REPAIR_HOURS`); no cost yet.

## The ship
- Starts with the Harrow's default weapons and PD modes, the default module of every group
  (`ModuleDef.DEFAULTS`) and **2 of 4 gear** (`START_GEAR`: Interceptors, Flares).
- **Integrity carries over** between duels as a share of the maximum (`RunState.integrity`; the
  battle config's `start_integrity`, applied in `Battle._spawn_player` after armour thickness).
  Repair Drones still heal in a fight as usual.

## Rewards (`RewardView`)
After every won duel: **pick 1 of 3** (`OFFERS`) or **skip**.
- **Repair** (offered first whenever Integrity is under 95%): +50% Integrity (`REPAIR_REWARD`), up
  to 100%.
- **Gear** not fitted yet, while a gear slot is free (it goes into the free slot).
- **A module** not fitted, any group: it replaces that group's module (the tooltip says which).
- Cards: kind (Gear / the module group / Ship), name, the description; the full tooltip as in the
  loadout menu.

## Checks
- `--run --run-autoplay --autopilot` plays unattended through `MapView.act()` (next guarded
  place, first reward, on to the next region when one is cleared) until lost or `--run-fights=N`
  wins (6); `--kill-at=2` makes every fight a quick win. While the map has no places it transfers
  from region to region and quits at Neptune.
- `--run-view=system|<region id>[.<body>]|reward|end` opens a view for screenshots; `--run-act` does the
  view's action (a transfer to that region).
- The autopilot isn't a player and takes the first offer: not a balance signal.

## Open
Whether gear can be swapped once all slots are full; rarity; saving; the rest of the vision (`map.md`).
