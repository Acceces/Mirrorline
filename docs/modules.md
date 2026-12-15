# Ship modules (2026-12-09; framework + Engine group built)

User direction: overhaul ship customisation with **module groups** (engine, fire control, ...)
alongside the weapon hardpoints and ability slots. Decisions (user, 2026-12-09):
1. **Fixed slots**: each hull has a set number of slots per group (e.g. one engine, one fire
   control); a slot takes any module of its group.
2. **Feeds the future campaign**: modules are items found, bought or unlocked between battles
   (`map.md`); the skirmish loadout offers all of them.
3. **No mass or power systems**: modules are not balanced by a shared budget.

## Rules for a module (the anti-fluff bar)
The project is cutting features that aren't unique or don't give entertaining gameplay, and adds
content back one **complete** feature at a time (mechanics + VFX + sound + HUD + AI + docs). A
module group or a module only goes in if:
- **It changes a decision in combat**, not just a number. A different engine must change how
  you dodge; a different fire control must change how missiles get through.
- **It is a sidegrade.** With no mass or power budget, the cost lives inside the module: every
  option is better at something and worse at something else. No strictly-better upgrades
  (campaign progression can come from *more options*, not bigger numbers).
- **It is readable from the other side.** The enemy's modules show on its ship (plume, turret
  behaviour, sound) or in its HUD half, so they can be played around.
- **It ships complete**, including how the AI uses it and what the AI does against it.

## Built (2026-12-09)
- **Framework:** `ModuleDef` (`scripts/data/module_def.gd`), `data/modules/*.tres` loaded by
  `GameDB` (`get_module`, `modules_in_group`); `HullDef.module_slots` / `default_modules`
  (the Harrow: one engine, Torch by default); `Ship.setup(..., module_ids)` duplicates the hull
  and applies each module's `hull_overrides`, storing the engine in `Ship.engine`;
  `Ship.module_list(hull, config["modules"])`; `EnemyDef.modules` (the Wildcard rolls one per
  slot); loadout menu **Modules** section (a picker per slot with the module's tooltip; the
  Profile values follow the choice, and each value's tooltip lists what every fitted module
  changes against the bare hull, e.g. "-48 Integrity from Thin", gains green / losses red, a
  grey "Unmodified" note when no module touches it,
  2026-12-15 user); `config["modules"]`; debug `--engine=ID`. Modules live in
  the duplicated hull and `Ship.engine`, so rewind snapshots keep them.
- **Engines** (names shown without "Drive" / "Cluster" since 2026-12-15, user):
| Engine | Main drive | RCS | Turn rate / accel | Look | Sound | AI dodge (`ai_dodge`) |
|---|---|---|---|---|---|---|
| Torch (default) | 540 m/s² | 54 | 70°/s, 140°/s² | long blue plume | pitch 1.0 | `nose_burn`: crank between shots, burn along the nose |
| Vector | 320 | 54 | 150°/s, 360°/s² | short wide violet plume (length 0.55, width 1.45) | pitch 1.3 | `turn_burn`: swing onto the dodge line and burn (no crank) |
| Cold-gas | 280 | 170 | 80°/s, 170°/s² | small orange plume (0.45 / 0.85), RCS jets twice as long | pitch 0.85, RCS puffs +5 dB | `rcs`: sideways on thrusters, nose stays on target (no crank) |
| **Pulse** (2026-12-09, user; named Orion Drive until 2026-12-15, user; id `orion`) | **dash**: an instant 800 m/s kick, then 1 s to load the next (user: "a really fast dash", then 1.5 s, then 1 s instead of 2 s; first version 350 m/s every 0.5 s); `main_accel` 800 x `pulse_interval` 1 | 40 | 60°/s, 120°/s² | each pulse: a white-hot point and an amber haze aft, a lens flare, the short wide plume (0.4 / 1.8) flashing to full and dying in 0.25 s | `orion_pulse` boom per pulse (ours through the hull, theirs from outside); no drive loop | `nose_burn` (crank, then a full pulse) |
  Readout: the engine's short name on each HUD half (`hud.md`).
- **Pulse** (id `orion`): `ModuleDef.pulse_interval` > 0 makes the main drive fire a
  pulse whenever it is on and the next charge is ready (`Ship._pulse_cd`, simulation state):
  an instant velocity kick of `main_accel x pulse_interval x throttle_cap`, no steady burn
  (`drive_throttle` stays 0, so no burn loop). `Ship.burn_dv(dt)` is the speed change a full step
  would give now (a whole pulse when ready, 0 while loading, `main_accel x dt` for burning
  drives): velocity matching and the retro hold size `throttle_cap` with it, so a pulse is only as
  big as the speed left to cancel. The AI keeps the dash for dodges and big moves: a manoeuvre
  dashes only when it wants at least half a dash (sized to it, 50-100%); smaller corrections stay
  on the thrusters; dodges use full dashes. The loadout's Profile shows `800 m/s dash / 1 s`. `last_accel` leaves the kick out (rewind extrapolation).
  `Battle.on_drive_pulse` draws the flash (sized in screen pixels: the chase camera sits right
  behind) and plays `orion_pulse`. Sidegrade: the most thrust and the hardest instant dodge, but
  no fine control, slowest turning, weakest thrusters, and very readable.
  Checked: compiles; replay + rewind MATCH (seeds 3, 7, dash version too); a pulse screenshot. Balance not measured;
  the autopilot rarely uses the main drive (one pulse in 40 s on seed 3).
- Checked: compiles; replay + rewind tests MATCH with each engine; screenshots show the three
  plume colours and the cold-gas jets. Balance not measured.

## Fire control and Armour (2026-12-15, user)
User: "add fire control ... give the harrow 1 fire control slot", "add armour ... for ablative make
the later hits able to make the ship take more damage than normal". The Harrow now has one slot
each of **engine**, **fire control** and **armour** (`HullDef.module_slots`), defaults Torch,
Standard fire control and Standard armour. Both groups are values on `ModuleDef` (export groups "Fire control" and
"Armour"); the two Standard modules are the behaviour from before.

- **Fire control** (`WeaponMount` copies `Ship.fire_control` at setup): how the weapons choose
  and spend shots.
| Module (id) | What changes | Strong | Weak |
|---|---|---|---|
| Standard (`fc_standard`) | auto-fire at 0.5 hit odds, railgun auto-charge at 0.3, missiles inside 70% of range, missile stream | - | - |
| Predictive (`fc_predictive`) | odds 0.25 / railgun 0.15 / missiles inside 90%; AI minimum odds x0.5; **leads the target's current acceleration** (`FireControl.lead_accel`), so the railgun also fires on a sideways-accelerating target (player auto-fire and the AI's jink gate) | hits ships that keep burning, more pressure | a target that changes its burn makes it miss; many more misses |
| Conservative (`fc_conservative`) | odds 0.75 / railgun 0.5 / missiles inside 50%; AI minimum odds x1.6; gun spread x0.6 | tighter, steadier fire | fires much less often, missiles only up close |
| Salvo (`fc_salvo`) | strike launchers hold the stream and release **4 at once** (0.1 s apart, then 4 stream intervals x0.85-1.15 to the next) | salvos saturate interceptors and PD | long gaps with no missile pressure |
| PD Priority (`fc_pd_priority`) | PD acquisition x0.5, autocannon walk-in x0.5; **PD-mode guns never fall back to the ship** | missiles die sooner | no autocannon fire at the ship while in PD mode |
- **Armour** (`Ship.take_damage(amount, at, src)` x `Ship.armour_factor(src)`; it returns the
  damage dealt, which the stats record): what a hit does. Autocannon = uncharged kinetic,
  railgun = charged kinetic, missiles by warhead.
| Module (id) | Effect |
|---|---|
| Standard (`ar_standard`, Plating until 2026-12-15) | every hit x1 |
| Whipple Shield (`ar_whipple`) | autocannon x0.4, railgun x1.35, missiles x1 |
| Ablative (`ar_ablative`) | each hit x a factor rising from 0.3 to **1.6** as raw damage taken reaches max Integrity (`Ship.ablated`, saved in rewind snapshots as a ship variable): it shrugs off the opening and then breaks faster than Standard (total raw damage to kill ≈ the same) |
| Thin (`ar_thin`, Thin Hull until 2026-12-15) | `ModuleDef.hull_multipliers` (applied after every module's overrides): Integrity x0.7, turn rate x1.25, turn accel x1.3, main drive and RCS x1.15 |
| Thick (`ar_thick`, 2026-12-15, user: the mirror of Thin) | Integrity x1.3, turn rate x0.75, turn accel x0.7, main drive and RCS x0.85 |
- **Readable from the other side:** the opponent card lists a fixed opponent's modules
  ("Modules: ..."); the fire pattern shows on the field (bursts of four, early or late PD,
  constant fire vs. rare shots). Armour shows only through damage so far.
- **AI:** fire control works for AI ships unchanged (same mount code; Predictive also lifts the
  AI's "don't charge on a jinking target" gate). The Wildcard rolls both groups. Not built yet:
  the AI reacting to the player's modules (saving interceptors against Salvo, preferring guns or
  railgun against Whipple / Ablative).
- Debug: `--modules=a,b` fits modules by id (any group).
- Checked: compiles; replay + rewind tests MATCH on seeds 3 and 7 for Predictive + Whipple,
  Conservative + Ablative, Salvo + Thin, PD Priority. Balance not measured.

## Data model (as designed)
- `ModuleDef` resource (`data/modules/*.tres`, picked up by `GameDB` like weapons): `id`,
  `display_name`, `group`, `description`, pros / cons, and the group's stat overrides.
- `HullDef.module_slots`: group -> slot count (the Harrow: `{"engine": 1, "fire_control": 1, "armour": 1}`),
  `HullDef.default_modules`: group -> module id(s).
- The hull keeps base values; a module **replaces or scales** the relevant ones when the ship is
  set up (`Ship.setup` applies them before anything reads them). Simulation code keeps reading
  the same fields, so modules need no special cases in the sim.
- Config / campaign save: `config["modules"]` = group -> [ids], like `abilities`.
- Loadout menu: a **Modules** section per group (dropdowns like the ability slots).
- `EnemyDef` gets `modules` (and the Wildcard rolls them).

## Candidate groups
### 1. Engine (first)
Dodging is the core skill and the engine changes it most visibly. Each engine replaces the
hull's main-drive thrust, turn rate / turn acceleration, RCS strength and drive look.
| Engine | Strong | Weak | Look / sound |
|---|---|---|---|
| Torch drive (current Harrow) | big main-drive bursts: dodges railgun slugs by burning | slow nose swings | long blue plume, roar |
| Vector drive | fast turn rate and turn accel: nose swings onto a dodge line instantly | ~60% main thrust | short wide plume, higher whine |
| Cold-gas RCS cluster | strong RCS (sideways jinks without turning) | weak main drive | small plume; loud RCS puffs |
Changes the AI's dodge choice (burn vs. RCS) and the player's.

### 2. Fire control (second; built 2026-12-15 with different modules, see above)
Pairs with the point-defence counterplay ideas: turret slew rate, spin-up, track capacity.
| Fire control | Strong | Weak |
|---|---|---|
| Fast tracker | quick slew, short acquire | tracks 1 missile per gun |
| Wide tracker | tracks several missiles at once (`TRACKS 3/3` on the HUD) | slow slew: wide-angle swarms leak |
| Gunnery suite | better railgun lead (accounts for target acceleration) | slower PD acquire |
Needs the PD mechanics it tunes (slew rate etc.) built first, as their own complete feature.

### 3. Later, if they pass the bar
- **Armour** (built 2026-12-15, see above): Integrity vs. something in combat (e.g. heavy plating that slows turning). Must
  avoid being a plain +HP pick.
- ~~Magazine~~: dropped, magazines and ammo were removed from the game (2026-12-09).
- **Sensors**: lock range / missile warning range vs. own signature (only if detection becomes a
  mechanic). 2026-12-15: options discussed (Long Baseline, Tight Lock, Passive Suite, Burn
  Tracker, Missile Plot, Threat Board, Low-Signature Coating); the user put sensors off.
- **Reactor**: left out while there is no power system (decision 3).

## Build order
1. The module framework (`ModuleDef`, slots on the hull, loadout section, config, enemy
   modules) together with the **Engine** group and its three engines, complete: stats,
   distinct plume / sound per engine, AI dodge choice per engine, HUD/readout of the enemy's
   engine, docs.
2. PD counterplay mechanics (slew rate, spin-up or track capacity), then the **Fire control**
   group on top of them.
3. Re-evaluate before adding more groups.

## Open questions
- Does APS stay (it was proposed for removal 2026-12-08, undecided) and could it become a
  module group of its own (APS vs. none vs. a different last-ditch system)?
- Should the hardpoint weapons and abilities move into the same "module" framework in the UI,
  or stay separate sections? (2026-12-09: abilities now have slot categories of their own,
  Cells and Countermeasures, counted on the hull like module slots; `abilities.md`.)
- Campaign: are modules looted, bought, or unlocked per run (`map.md`)?
