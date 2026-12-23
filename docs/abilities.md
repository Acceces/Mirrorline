# Player agency: auto-fire, abilities, enemy status (2026-12-07)

**Shown to the player as "gear" since 2026-12-15 (user):** every in-game text says gear (key
labels "Gear 1-3", the controls drawer, slot tooltips, charge rack texts). Code, config keys
(`abilities`, `ability_1..3`, `Ability`) and these docs keep the word ability.

Problem (user): the player had little agency and skill expression. The decisive things (weapons
firing on hit odds, point defense, interceptors, never-missing missiles) happened without them.
Answer: the ship handles routine fire; the player handles **timing and resources**.

**Equipment philosophy** (2026-12-22, user; `vision.md` pillar 5, `modules.md` "Rules for a
module"): every piece of gear, like every module, changes what the ship can do, never only a number;
new gear must pass the same bar (and reward timing: no low-skill crutches).

## Decisions (user, 2026-12-07)
| Topic | Decision |
|---|---|
| Hardpoints | **Fire automatically by default**; the railgun stayed manual at first, then auto-fired too (user, same day) |
| Abilities | A new **Abilities** section in the loadout (3 slots, keys 1-3): flares, coolant ejection, hardpoint overclock now; jamming and a missile swarm module next (both built 2026-12-07) |
| Flares | The **soft** version: missiles in flight may chase a flare (the 5 s launch block was removed 2026-12-07) |
| Telescope | **Removed** with the aim point and its presets: at this speed nobody aims at a part of a hull, and ships die long before system damage could matter. No subsystem damage planned |
| Also built | Suggestions 2 and 3 from the discussion: **readable windows** (enemy status) and hold-and-release salvos (removed the same day) |

## Auto-fire (`Ship.auto_fire`, `Ship._resolve_fire`)
The player ship has `auto_fire`: every mount fires at will on its own (level 1: only on good hit
odds, `weapon_groups.md`). **The railgun is manual again** (user, later 2026-12-07): it charges only while LMB is held
(`Ship.manual_fire`, recorded in replays), on any solution; LMB also faces the target, so the
spinal gun is on the lead while it charges. (For a while it auto-fired at hit odds 0.3.) LMB now holds / locks nose tracking
(was middle mouse; `controls.md`). Fire groups and manual fire were removed the same day.
AI ships are unchanged (`ai_fire_all`).

## Charge pool (2026-12-23, user)
**All gear draws from one pool of charges per ship**, and each gear costs a number of charges per
use. It replaced each charge gear's own charges and recharge and the cooldowns of Missile Swarm and
Engine Overburn (user: "a shared pool of charges that can be spent on any gear, different gear has
different charge cost"; it came out of making all gear charge-based, the same day). Every use is
now a trade: a Swarm can leave too little for the flares against the counter-swarm.
- **Pool:** `Ability.POOL_MAX` 10 charges, full at the start, one back every `Ability.POOL_RECHARGE`
  4 s (`Ship.charge_pool`, `Ship.pool_rate`: x the core's recharge, Glass untouched x1.5, Riposte
  x0.5). Riposte's refunds may take it past 10, up to 20 (`core_overcharge`); recharge never does.
  Each `Ability.pool` mirrors it (`Ship.mirror_pool`) so `ready()` and the HUD read it.
- **Costs** (`cost` in `Ability.DEFS`): Thruster Overburn 1, Interceptors 1 (1, then 2 with 3-interceptor salvos, then back to 1 with one interceptor, user), Kick 2,
  Engine Overburn 3, Flares 4 (1, then 3), (Reactive Plating 2 and the Pulse Laser 4 until they were removed), Missile Swarm 4 (changes by the
  user the same day). A use
  needs the whole cost (`affordable()`).
- **Interceptors launch one per use at cost 1** (`Ability.INTERCEPTOR_SALVO` 1, user, 2026-12-23):
  at the nearest missile no interceptor claims yet. Earlier the same day they launched a salvo of 3
  at cost 2 (with fewer inbound the rest doubled up on the first). With Riposte (a charge back per
  3 missiles defeated) three interceptor kills cost 3 and pay back 1.
- **Cooldowns** stay only as the gap between uses (`CHARGE_GAP` 0.15 s; Swarm 1 s, its 0.8 s launch;
  Thruster Overburn 1.5 s, its burn); Engine Overburn still can't go while it runs or the drive is cold.
- **Repeats:** a second copy of a gear in another slot adds nothing but a key; the AI's kit no longer
  repeats gear while another option is left (`Personality.roll_kit`). The player's slots still allow it.
- **Charge rack modules** were removed with it (Standard, Shared, Cycle; user: "we'll re implement
  charge racks later") and **redone the same day as pool rules** (`modules.md` "Charge rack"):
  Standard, Cycle (no trickle, the whole pool back 10 s after the first charge is spent); Stockpile (starts with 18,
  recharges only to 6; `Ship.pool_cap`). Overdraft (down to -4, no gear and x0.5 recharge below 0)
  was removed the same day (user) for Stockpile.
- **Loadout tooltips:** each gear notes "Costs N charges"; the GEAR heading's tooltip gives the pool
  ("10 charges, one back every 4 s"). The rack-written "N charges" / "One charge back every X s"
  lines below went with the racks.
- **HUD** (`hud.md`): a pool row above each gear column; each gear row shows RDY / ON / seconds until
  the pool can pay for it, and its cost as pips. **Sound:** the charge tick plays per pool charge back,
  the ready sound at most once a frame.
- **AI** (`ai.md`): the same decisions, read from the pool; Swarm and Engine Overburn keep
  `AIController.POOL_RESERVE` (4, following Flares' cost; 2 at first) back for a Flares or a Kick unless hurt.
- **Replays:** `Ship.charge_pool` is a ship variable (rewind snapshots). Checked: replay and rewind
  MATCH on three seeds.
Costs and the pool size are first numbers, not tuned. The per-gear charge numbers in the tables
below are history.

## Reactive Plating and the Pulse Laser removed (2026-12-23, user)
**Reactive Plating was removed** (user: it didn't feel like it belonged): it was the one gear that
took the hit instead of avoiding or stopping it (tanking in a game of countering), overlapped the
armour thickness setting, asked only for "press it soon", gave the opponent nothing to read, and
explosive plates do little against slugs at km/s. Its code (`Ship.plating_left`,
`plating_absorb_left`, the cut in `take_damage`, `Battle.on_plating`, `Ability.REACTIVE_*`, the AI's
plating rules and `_plating_spare`) went with it.

**The Pulse Laser replaced it and was removed the same day** (user: "essentially the same as Kick
but more costly"). Cost 4, armed for 0.5 s, it locked the first enemy railgun slug headed at the
ship and acted on it ~1.2-2 km out, 2 charges back. It went through: pushing the slug aside (60 m
past the hull); destroying it (a missile-kill blast, a fragment cone sparking on the hull, a camera
kick and exposure flash, a "Slug destroyed" HUD line with the refunded pips flashing, a muffled
boom from Freesound, the laser itself silent); countering missiles too (reverted); and finally
sending the slug back at the shooter (lead with acceleration, railgun spread; in 9 Ace duels 6
went back and none hit, the shooters were maneuvering). It answered the same threat as Kick at the
same moment for the same net cost. Ideas not tried: a counter-shot reward (instant railgun charge
after a parry), blinding the shooter's next charge, a shorter all-or-nothing window. The railgun
keeps "Can't be shot down"; the Countermeasure gear is Flares alone.

## Abilities (`scripts/battle/ability.gd`, `Ship.abilities`, `Ship.ability_requests`)
**Removed 2026-12-08 (user): Jammer, Coolant Ejection and Hardpoint Overclock**, together with
all heat mechanics (`ships.md`). Three abilities remain (Interceptors, Flares, Missile Swarm),
exactly one per slot, so the Wildcard's ability roll always gives all three. Their sounds
(jammer hum, overclock whine, coolant vent, overheat alarm) went too. The rows and the Jammer
section below are kept as history.

**Gear tooltips** (consistency pass, 2026-12-20, user; replaced by "Costs N charges" with the charge pool, 2026-12-23): a charge gear's "N charges" and "One charge
back every X s" lines are written by the skirmish menu from the fitted charge rack (Shared: "Uses the
rack's 8 shared charges"; Cycle: "All back 10 s after the last use", 2026-12-22) (the same sums as
`Ability.max_charges` / `recharge_time`); they were fixed texts in `Ability.DEFS`, wrong whenever a
Large or Quick rack was fitted. Missile Swarm's tooltip gains "14 missiles, damage 12 each" (from
`SWARM_COUNT` and the swarm missile's damage). Engine and Thruster Overburn describe their boosts as
multipliers ("4x thrust", "6x thrust", "2x turn rate"); gear with a real cooldown already lists it.

## Open gear slots (2026-12-23, user)
**The categories no longer limit slots:** a hull has `HullDef.gear_slots` (Harrow 4) open slots,
any gear in any slot, and **each gear fits only once** (user: "merging all the gear sub categories
into just gear, and making it impossible to equip duplicate gear"; with the charge pool a second copy
only added a key). Defaults `HullDef.default_gear`: Interceptors, Missile Swarm, Flares, Kick (keys
1-4). `config["abilities"]` and an AI kit's gear are an Array of ids in slot order;
`Ability.gear_ids` reads it (an old category Dictionary too), drops unknown ids and repeats, caps at
the slots, and falls back to the defaults; `Ability.list_for` builds from it. Categories stay as
labels (`Ability.CATEGORIES`, `category_label`: a note in each gear's tooltip). Builds that weren't
possible before: no missiles at all, two countermeasures, three boosters. Debug flag `--gear=a,b,c,d`
(replaced `--cells` / `--boosters`). The AI side: `ai.md` "Kit". The section below is history.

## Slot categories (2026-12-09, user; replaced by open slots 2026-12-23)
Ability slots come in **categories**, like module groups (`modules.md`). The hull says how many
slots of each it has (`HullDef.ability_slots`, defaults in `HullDef.default_abilities`); each
ability belongs to one category (`Ability.DEFS[id]["category"]`, list in `Ability.CATEGORIES`):
| Category | Harrow slots | Keys | Abilities | Default |
|---|---|---|---|---|
| **Cells** | 2 | 1, 2 | Interceptors, Missile Swarm (Torpedo 2026-12-17, removed the same day) | Interceptors, Missile Swarm |
| **Countermeasures** | 1 | 3 | Flares (Reactive Plating 2026-12-17 to 2026-12-23, then the Pulse Laser for a day; both removed) | Flares |
| **Boosters** (2026-12-15, user) | 1 | 4 | Kick, Engine Overburn ("Overburn" until 2026-12-17), Thruster Overburn (2026-12-17) (Retro removed 2026-12-17, user) | Kick |
- **The same ability may fill several slots of its category** (the "no ability twice" rule of
  2026-12-07 is gone): two cell slots means all swarm (two swarms, each with its own cooldown; a
  second one fired mid-ripple adds its 14 missiles), all interceptors (two racks, 5 charges each)
  or one of each. Cells are the offence-vs-defence choice.
- Keys run across the categories in `Ability.CATEGORIES` order (cells first). **Key order changed:**
  1 / 2 / 3 were interceptors / flares / swarm, now interceptors / swarm / flares. `Ability.KEYS`
  (4 since Boosters, 2026-12-15; was 3) caps the slots a ship can use until more ability keys exist.
- `config["abilities"]` is category -> [ids] (like `config["modules"]`; a category left out uses
  the hull's defaults); `Ability.list_for(hull, config)` builds the ship's list in key order.
  There is no empty slot any more.
- Loadout menu: one section per category (`CELLS  FILLED 2 / 2`, `COUNTERMEASURES  FILLED 1 / 1`, like the hardpoints header), each slot
  a picker of that category's abilities.
- **AI:** since 2026-12-17 an opponent's gear is rolled from its personality's `gear_weights`
  per slot (`ai.md`, "Skill and personality"). Before that: its cells followed its pilot (`Ability.cells_for_pilot`): `PilotProfile.cells`
  if set, else by temperament: aggression - caution >= 0.25 takes all swarms, <= -0.25 all
  interceptors, otherwise one of each (every current pilot: one of each, so the Rival is
  unchanged). `EnemyDef.abilities` (category -> ids) overrides it. The Wildcard rolls each slot
  at random (repeats allowed). The AI's swarm-opening check sums the target's interceptor
  charges over all its racks.
- **Charge rack module** (`modules.md`, 2026-12-15): changes every charge ability's charge count (+1 / -1) and recharge time (x1.4 / x0.6) via `Ability.charge_bonus` / `recharge_scale`.
- Debug: `--gear=...` fits the player's gear (`--cells=swarm,swarm` until 2026-12-23; two swarms can no longer be fitted).
- The ability keys are rebindable in the loadout menu (`controls.md`, 2026-12-09).
- Future (user, 2026-12-09): more hull types with different slot counts, and slots bought in the
  campaign. Undecided: whether charges and cooldowns stay per ability or become a shared cell
  magazine per slot (kept per ability for now).

History: three slots (`Ability.SLOTS`) until 2026-12-09, no ability twice since 2026-12-07,
default **interceptors / flares / swarm**, activated with **1 / 2 / 3**. Charge abilities (`charges`, `recharge` in `Ability.DEFS`) spend one
charge per use and refill one at a time; the HUD card shows `n / 5  +Ns`. A controller appends the slot index
to `ability_requests`; `Ship._update_abilities` starts it if it's off cooldown (cooldown runs from
activation and includes the duration). Requests are part of the replay frame.

**Holding a key (2026-12-07):** while 1 / 2 / 3 is held, `PlayerController.tick` requests the
slot every tick, so the ability fires the moment it's ready: holding a cooldown ability uses it
as its cooldown ends, holding Interceptors spends a charge every 0.15 s while missiles are
inbound. A request that can't start (cooldown, no charge, no inbound missile, no live target for
the swarm) spends nothing.

**Charges in quick succession** (2026-12-17, user: "i cannot spam multiple charges of a gear in quick succession"): the gap between two charges of interceptors, flares and Kick is `Ability.CHARGE_GAP` (0.15 s; was 0.3 s / 1 s / 1 s), and a press made during that gap is remembered for `PlayerController.PRESS_BUFFER` (0.4 s) and fires as soon as the gap ends, so a quick double tap uses two charges. Recharge times are unchanged. (A first attempt the same day halved every recharge and cooldown instead; reverted, not what was meant.)

| Ability | Duration | Cooldown | Effect |
|---|---|---|---|
| **Interceptors** (2026-12-07; **1 per use, cost 1 from the charge pool since 2026-12-23** (3 per use at cost 2 earlier that day)) | — | 5 charges, one back every 9 s, **0.15 s between uses** (`Ability.CHARGE_GAP`, 2026-12-17; 0.3 s from 2026-12-09, none 2026-12-08) | **One per press** (2026-12-09, user): a press launches one interceptor at the nearest incoming missile no interceptor has claimed yet; **holding** the key launches another every 0.15 s (the gap) while missiles are inbound and charges last (`Ship._update_abilities`). The AI launches one per decision (every reaction time) while its interceptor condition holds. (2026-12-08 to 12-09 it was a **salvo**: one press launched at every unclaimed incoming missile at once.) A missile the guns are already shooting at still gets one (only an interceptor's claim blocks another, `Battle.interceptor_target`). An interceptor that reaches its missile (60 m proximity warhead) **always kills it** (2026-12-08; was 65%). It re-targets if its missile is destroyed first |
| **Jammer** (2026-12-07) | 20 s | 50 s | Missiles homing on the ship turn at 15% of their normal rate (see below): a sideways main-drive burn dodges them; holding course or RCS jinks don't |
| **Missile Swarm** (2026-12-07) | 0.8 s | 35 s | Ripples out **14 small, fast missiles** (12 damage each, `data/weapons/swarm_missile.tres`, hidden) at the target in pairs 0.1 s apart: a burst that saturates APS, interceptors and flak |
| **Flares** (**cost 4 from the charge pool since 2026-12-23**) | 5 s | 3 charges, one back every 20 s (0.15 s between uses since 2026-12-17, was 1 s; 2026-12-07, was a 20 s cooldown) | Sprays ~44 decoys (`Decoy`): a burst of 8 on activation (the ones missiles get pulled onto), then 3 every 0.12 s for 1.4 s, fanned mostly backward and sideways at 120-300 m/s with a slight curl. Look (2026-12-07, like real flares): a hot point ~2 px across at any range (no bloom ball; they were far too bright in replays) with a thin fading trail drawn in the launching ship's frame, so the fan of arcs reads. Since 2026-12-08 (user) they burn **orange** (`Decoy.COLOR`) with bloom (glow energy 7, ~3 px point) and a small flickering **lens flare** each (`LensFlares`, strength 0.28, fading with the pellet); the deploy flash is orange too. **Distance fade** (2026-12-08, user: "very distracting when viewed from longer distances": ~44 blooming pellets merged into one glowing cloud far away): by metres per pixel at the pellet (`Decoy.NEAR_PX` 0.2 -> `FAR_PX` 1.0), the glow drops from energy 7 to 3.5 (over the 1.2 bloom threshold: a modest halo; 2 was too faint to tell from projectiles), the point shrinks from ~3 px to ~2 px, the trail dims to 50% and the lens flare drops to 30% (`Decoy.near_k`, `flare_k()`; user: keep "just a little bit of bloom and lens flare" far away). Each missile homing on the ship has a 70% chance to re-target a decoy; it passes it and misses (greys out, self-destructs). Flares no longer block launches at the ship (removed 2026-12-07, user; for a while they stopped every missile launcher and the swarm for 5 s). Interceptors and guns ignore decoyed missiles |
| ~~**Reactive Plating**~~ (2026-12-17, user; id `reactive_plating`, Countermeasures; **removed 2026-12-23**, replaced by the Pulse Laser) | 2 charges, one back every 25 s; armed 3 s; 0.15 s between charges (3 s until 2026-12-18) | Arms explosive plates: for 3 s every hit loses `Ability.REACTIVE_CUT` (70%) after armour until the plates have absorbed `REACTIVE_ABSORB` (60) damage, then they are spent (`Ship.plating_left`, `plating_absorb_left`, `Ship.take_damage`): about two railgun slugs, or most of a swarm wave's first hits; a spent plate can be followed by the second charge at once. **Until 2026-12-18** it answered only the next hit of 30+ damage and was spent by it (user, after the fight logs: a plating kit had no answer to a swarm; four of the user's swarms did 144-185 damage each against one). A white blast and plate fragments at each hit it cuts, scaled by the damage taken off (`Battle.on_plating`). HUD event word "armed". AI: armed with a railgun dodge when no Kick is ready, against a heavy missile under 1.2 s out when no Kick is ready, and against a wave of `PLATING_WAVE` (3) missiles arriving within 1.2 s |
| **Coolant Ejection** | 1.5 s | 25 s | Removes 70% of heat capacity over 1.5 s (white coolant spray); brings an overheated ship back fast |
| **Hardpoint Overclock** | 8 s | 30 s | Fire rate and railgun charge speed x1.6 (lasers: damage x1.6); heat per shot x1.5 plus 6% of heat capacity per second |

AI (`AIController._use_abilities`, every reaction time): flares when 2+ missiles home on it
inside 6 km (1 when below half Integrity), with `dodge_chance`; coolant at 75% heat or
overheated; overclock while pressing a weak target with heat below 35%, with `aggression`.
Opponents list their abilities in `EnemyDef.abilities` (default all three).

## Torpedo (2026-12-17, user; removed the same day, user)
Removed with the coilgun and cannon (user: "remove the 3 new weapons"); what follows is history.
A cells gear since the same day it was added as a cell weapon (user: "convert torpedo into
gear"): one armoured heavy missile at the target (`Battle.launch_torpedo`, the hidden weapon
`data/weapons/torpedo.tres`: 90 damage, 1800 m/s², 15 point-defense gun hits to kill, no evasion;
interceptors kill it outright, Kick breaks its lock; **flares don't decoy it** since the same day, user: `WeaponDef.missile_ignores_flares`). 25 s cooldown, needs
a live target. AI (`AIController._use_abilities`): inside 35 km on the swarm's openings
(interceptors nearly out, or flares spent) or a 6% chance per think; the Wildcard can roll it,
the Rival's pilot cells (`Ability.cells_for_pilot`) don't include it. Sound `torpedo_launch`.

## Boosters (2026-12-15, user)
Strap-on rockets for one hard push, all acting on the ship itself: **no deployables** (user: mines,
floating plates and other things left in space are useless at this scale and speed). Kick and Thruster Overburn cost 2 / 1 charges and Engine Overburn 3 from the charge pool (2026-12-23, above). Numbers in `Ability` (`KICK_DV`,
`OVERBURN_MULT`, `OVERBURN_COLD`); state on `Ship` (`boost_dir`, `overburn_left`,
`drive_cold_left`, saved in rewind snapshots as ship variables).
| Gear | Uses | Effect |
|---|---|---|
| **Kick** (default) | 2 charges, one back every 20 s, 0.15 s apart (1 s until 2026-12-17) | Instant 300 m/s velocity change toward the held movement keys (`thrust_input`), forward with none held; the AI sets `Ship.boost_dir` |
| **Engine Overburn** ("Overburn" until 2026-12-17, user; id `overburn`) | 20 s cooldown | Main drive **x4** for 3 s (x2 until 2026-12-17, user: quadruple) (`Ship.drive_mult`, also pulses and `burn_dv`), then the drive is **cold** for 3 s (no main drive); plume 1.6x longer, 1.3x wider while it runs; **look and sound** (2026-12-17, user): a large lens flare at the engine while it runs, seen from any side (`LensFlares.OVERBURN_FLARE` / `_MIN` / `_MAX`: brighter, thicker spikes plus the streak and ghosts), the drive loop `BattleAudio.OVERBURN_DB` (6 dB) louder, and the glowing engine core (hull parts tagged `drive_core`) dark while the drive is cold |
| **Thruster Overburn** (2026-12-17, user: an alternative to Kick; id `thruster_overburn`) | **4 charges, one back every 8 s** (2 per 20 s at first), 1.5 s each | The RCS thrusters at **x6** (`Ability.THRUSTER_OVERBURN_MULT`; x5 at first) for 1.5 s, toward the held movement keys (`thrust_input`; nothing happens with none held): ~300 m/s² sideways, and the ship **turns twice as fast** meanwhile (turn rate and turn acceleration x2, `THRUSTER_OVERBURN_TURN`, `Ship.turn_mult`; same day, user). **Role against Kick** (same day, user): Kick is two perfect dodges after the shot and then nothing for 20 s each; this is a dodge for every shot of a steady railgun duel, if each is started before the shot. Against a railgun it works **before** the shot (the shooter leads on a lagged velocity, `weapons.md`), where Kick works after it; it doesn't break missile locks. **Feedback** (same day, user): RCS puffs 2.2x longer and burning hot (the jet shader's `hot`: a white core near the nozzle that blooms) with a small lens flare on each firing nozzle (`LensFlares.THRUSTER_OB_FLARE`); a cold-gas blast on activation (`thruster_burst`), the RCS hiss 9 dB louder and a little lower while it runs, a cut-off hiss when it ends (`thruster_cutoff`, `audio.md`); for the viewed ship a camera shove opposite the push (`BattleCamera.jolt`: a velocity kick to the camera's tracked velocity worth ~3% of the camera distance, so the ship lurches sideways in frame over a few frames; 2026-12-18 it set the offset directly and the camera jumped) and a short shake (`Battle.on_thruster_overburn`). AI: fired with every railgun dodge (`_start_rail_dodge`, and the simpler pilots' dodge), and a ready one replaces the nose swing that a Kick-less ship would otherwise make |
- **Missile locks (2026-12-17, user):** Kick breaks the lock of every missile homing on
  the ship within 3 km (`Ability.BOOST_LOCK_BREAK_RANGE`, `Battle.break_missile_locks`,
  `Projectile.lose_lock`): the jump in velocity throws the seeker off and it misses like any miss
  (greys out, self-destructs 3 s later). At 7-10 km/s closing that is the last ~0.3-0.4 s, so it
  takes timing. The AI doesn't use it yet (its Kick goes with railgun dodges only).
- **Look and sound:** Kick sets off the **retired APS blast** (2026-12-16, user; the APS
  hard kill's effect from `git show 4d7d4be^:scripts/battle/battle.gd`, `spawn_aps_kill`) on the
  side opposite the push: a launcher flash and spark spray on the hull, a white-hot core, a ragged
  fireball of six offset puffs, three dim embers, sparks and glints thrown away from the push, and a
  lens flare, scaled by the push size. It keeps the ship's pre-push velocity, so the ship leaps away
  from it. Sound: the pulse thump at lower level (the APS zap sound is gone) (`Battle.on_boost`).
- **HUD:** a `Drive cold` line with pips on both halves while the drive is cold (amber on yours,
  green on the target's: an opening); the target's Kick reads `fired` (`Ability.event_word`,
  def `"event"`), Overburn `active`.
- **AI** (`AIController`): Kick against every railgun slug on course to pass within 150 m, the
  moment it leaves the shooter's barrel (`_kick_rail_slugs`, along the dodge direction, tactical
  and not; 2026-12-17, user: "the ai doesnt dodge railgun shots in time" — it used to kick a hair
  before the charge completed, so the shooter's lead took the new velocity in and the slug hit); a **backward Kick** (away from the target) when closing 200 m/s faster than its pilot's `max_closing`, only with both charges in so one stays for railgun dodges (Retro did this until 2026-12-17); Overburn
  while burning from beyond 20 km or dodging along the nose (chance 0.3 + aggression x 0.5).
- **Retro** (1 charge, cancelled up to 400 m/s of velocity relative to the target) was **removed 2026-12-17** (user): a Kick held away from the target does the same job, and braking with the main drive is free.
- Debug: `--gear=interceptors,swarm,flares,overburn` fits one (`--boosters=overburn` until 2026-12-23) (`debugging.md`).
- Checked: replay + rewind MATCH with each booster (seeds 3, 7, 11) and the Wildcard (seed 5).
  Balance not measured.

## Jammer (2026-12-07, removed 2026-12-08; user: "a missile counter that lets you dodge with good evasive manoeuvres")
Flares break a missile's lock by chance; the Jammer instead makes the **pilot's flying** decide
the outcome. While it is on, every missile whose target is the ship (`Projectile.jammed`) steers
with only **15% of its sideways acceleration** (`Ability.JAM_LATERAL_MULT`): a guided missile
3000 -> 450 m/s^2, a swarm missile 3600 -> 540. It still burns full thrust down the line of
sight and keeps its 25 m proximity fuse.

That is plenty to follow a ship holding course or jinking on RCS (54 m/s^2), but not a
**sideways main-drive burn** (540 m/s^2): swing the nose across the incoming missile's line and
burn in the last second or two, and it can't turn in time; it passes, greys out and
self-destructs as usual. Burning straight toward or away from it does nothing. The HUD warning
reads `Missiles inbound | n  JAMMED: burn sideways` while it is on.

(The first version, the same day, fed jammed missiles a late, noisy position fix every
0.8-1.6 s and had them dead-reckon in between; replaced by the simpler turn-rate cut at the
user's suggestion.)

The AI uses it when a wave is close (like flares), and while jammed every missile dodge becomes
a main-drive burn sideways (`AIController._dodge_burn`, 2.8 s).

## Missile stream and hold-and-release (`WeaponMount.is_stream`, `Ship.missile_hold`)
**Stream by default (2026-12-07, user):** strike missile launchers no longer dump the magazine,
reload, dump again. They launch **one missile at a time** at their sustained rate
(`WeaponDef.stream_interval`: the old magazine cycle spread over its missiles, so the throughput
is unchanged; Guided Missiles (M): (8 s + 20 s) / 8 = **one every 3.5 s**). Magazine and reload
now only set that rate; PD (interceptor) launchers keep magazine and reload.
Mount status `NEXT n s`; the HUD shows the interval where the magazine was.

**Irregular stream (2026-12-07, user: encounters felt robotic):** the gap to the next launch
varies 45-155% of the interval and 1 in 5 launches is a pair (the gap after it doubles), so the
average rate is the same. Per missile, thrust varies ±20% and the defender's interceptor
reaction varies (0.3-1.5 s after launch, `Projectile.pd_react`); an interceptor that reaches its
missile kills it 80% of the time (`INTERCEPT_KILL_CHANCE`), otherwise it's a dud and the missile
can be claimed again. Measured: duels 42-87 s, replays MATCH.

**Hold-and-release stacking (RMB) was removed later the same day (user);** RMB is now match
velocity. The AI no longer banks missiles either.

Measured (5 Rival duels, with the spawn change below): duels **47–56 s** (were 14–36 s), 3–4
missile hits per side, kills mostly in the middle of the gap; replays MATCH.

## Readable windows: enemy status (`BattleHUD._draw_enemy_block`)
In the overlay above the ring (was a bottom-right panel until it was folded into the overlay the
same day, `hud.md`): the locked enemy's Integrity and heat, every mount's live
status and magazine, and its abilities. **Openings are green** (reloading, empty, overheated,
abilities on cooldown), **threats red** (railgun charging, PD engaging,
abilities active), ready abilities amber. Example use: close in or overclock while its
interceptors reload or its flares are on cooldown.

## HUD
- **Ability cards** (in the overlay under the ring, `_draw_abilities`): one card per slot: key, name, READY /
  ACTIVE with a draining bar / cooldown seconds with a filling bar; plus the MISSILE STACK card.
- Both are hidden in the replay spectator view.

## Measured (Rival duels vs the average-pilot autopilot, 2026-12-07)
Durations 14-36 s; flares used ~1 per side per duel and decoy 1-3 guided missiles each time;
overclock used by the Rival in most duels; coolant rarely (heat seldom gets high); Replays MATCH (ability requests are
recorded).

## Next (step 2)
Jamming (30 s: enemy missiles turn slower and lag, so hard manoeuvres make them overshoot) and a
missile swarm module (many small missiles: deliberate saturation).
