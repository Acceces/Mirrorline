# Ship modules (2026-12-09; framework + Engine group built)

User direction: overhaul ship customisation with **module groups** (engine, armour, damage
control, charge rack (redone on the charge pool 2026-12-23); fire control built and removed 2026-12-15, sensors rejected)
alongside the weapon hardpoints and ability slots. Decisions (user, 2026-12-09):
1. **Fixed slots**: a set number of slots per group; a slot takes any module of its group.
   **Since 2026-12-15 (user) every ship has the same module slots** (`ModuleDef.SLOTS` /
   `DEFAULTS`: one each of core, engine, armour, damage control, charge rack); only hardpoints, cells
   and countermeasures differ per hull.
2. **Feeds the future campaign**: modules are items found, bought or unlocked between battles
   (`map.md`); the skirmish loadout offers all of them.
3. **No mass or power systems**: modules are not balanced by a shared budget.

## Rules for a module (the anti-fluff bar)
The project is cutting features that aren't unique or don't give entertaining gameplay, and adds
content back one **complete** feature at a time (mechanics + VFX + sound + HUD + AI + docs). A
module group or a module only goes in if:
- **The player can see or feel it working in a fight, within seconds** (2026-12-15, user). If
  judging a module means comparing hit rates or timings across battles, it fails: the player
  can't tell whether their pick is helping. Engines (how the ship flies) and armour (the damage
  each hit takes off, the Integrity number) pass. Fire control (shot odds, lead models) and
  sensors (warning timings) failed and were removed / never built.
- **It changes a rule, not just a number** (equipment philosophy, 2026-12-22, user: every option
  "as different from each other as the pulse drive is"; `vision.md` pillar 5). An option changes
  *how* the ship plays: how it moves (Torch spools up, Pulse dashes; Cold-gas went back to a weak drive and strong RCS;
  Vector's gimbal was removed for overlapping Cold-gas), when it recharges (Capacitor drains, Split ties recharge to burning, Shared pools
  charges, Cycle refills at once), what it can do (Surge stores a burn, Volatile scrams, Repair
  Drones regenerate, Emergency Patch heals once). Stat multipliers are only the cost or bonus that
  comes with a rule, never the whole option; an option that would be "1.2x this, 0.8x that" alone
  fails the bar. The one deliberate exception is armour thickness, a trade-off slider. A different
  engine must still change how you dodge.
- **Not tied to one weapon** (2026-12-15, user): no module that only matters for the railgun,
  missiles or autocannon.
- **No Frame group** (hull size / shape; user, 2026-12-15: never suggest it again).
- **Nothing modifies turret traverse** (2026-12-15, user): `WeaponDef.slew_rate` is a fixed
  property of the weapon, never changed by a module, ability or upgrade.
- **It is a sidegrade.** With no mass or power budget, the cost lives inside the module: every
  option is better at something and worse at something else. No strictly-better upgrades
  (campaign progression can come from *more options*, not bigger numbers).
- **It is readable from the other side.** The enemy's modules show on its ship (plume, turret
  behaviour, sound) or in its HUD half, so they can be played around.
- **It ships complete**, including how the AI uses it and what the AI does against it.

## Built (2026-12-09)
- **Framework:** `ModuleDef` (`scripts/data/module_def.gd`), `data/modules/*.tres` loaded by
  `GameDB` (`get_module`, `modules_in_group`); slots `ModuleDef.SLOTS` / `DEFAULTS` (the same
  on every ship since 2026-12-15; were `HullDef.module_slots` / `default_modules`); `Ship.setup(..., module_ids)` duplicates the hull
  and applies each module's `hull_overrides` (looks only), then every module's
  `hull_multipliers` on the hull's **baseline** stats, storing the engine in `Ship.engine`;
  `Ship.module_list(config["modules"])`; opponents roll theirs from their personality's `module_weights` (2026-12-17, `ai.md`; before,
  `EnemyDef.modules`, and the Wildcard rolled one per slot); loadout menu **Modules** section (a green card per slot, 2026-12-15 user, with a picker and the module's tooltip; the
  Profile values follow the choice, and each value's tooltip lists what every fitted module
  changes against the hull baseline, e.g. "-48 Integrity from Thin", gains green / losses red, a
  grey "Unmodified" note when no module touches it,
  2026-12-15 user); `config["modules"]`; debug `--engine=ID`. Modules live in
  the duplicated hull and `Ship.engine`, so rewind snapshots keep them.
- **Hull baseline (2026-12-15, user):** each hull has its own drive and turning baseline
  (Harrow: main drive 400 m/s², RCS 50, 100°/s, 200°/s²), and every module only multiplies it;
  no module sets a stat outright, so no engine is the "default" one and a future hull differs
  from the Harrow through its baseline. Engines were absolute overrides before (Torch equalled the
  Harrow's old values and showed "Unmodified"); the multipliers below reproduce the same numbers
  on the Harrow.
- **Engines** (names shown without "Drive" / "Cluster" since 2026-12-15, user; multipliers on
  the baseline, Harrow result in brackets):
| Engine | Main drive | RCS | Turn rate / accel | Look | Sound | AI dodge (`ai_dodge`) |
|---|---|---|---|---|---|---|
| Torch (picked by default) | x1.35 (540 m/s²; since 2026-12-22 x1.0 with a spool, below) | x1.08 (54) | x0.7, x0.7 (70°/s, 140°/s²) | long blue plume | pitch 1.0 | `nose_burn`: crank between shots, burn along the nose |
| ~~Vector~~ (**removed 2026-12-22**, user) | x0.8 (320) | x1.08 (54) | x1.5, x1.8 (150°/s, 360°/s²) | short wide violet plume (length 0.55, width 1.45) | pitch 1.3 | `turn_burn`: swing onto the dodge line and burn (no crank) |
| Cold-gas | x0.5 (200; x0.7 until 2026-12-22, none for part of that day, below) | x3.4 (170; x2.4 for part of 2026-12-22) | x0.8, x0.85 (80°/s, 170°/s²) | small orange plume (0.45 / 0.85), RCS jets twice as long | pitch 0.85, RCS puffs +5 dB | `rcs`: sideways on thrusters, nose stays on target (no crank) |
| **Pulse** (2026-12-09, user; named Orion Drive until 2026-12-15, user; id `orion`) | **dash**: an instant 800 m/s kick, then 1 s to load the next (user: "a really fast dash", then 1.5 s, then 1 s instead of 2 s; first version 350 m/s every 0.5 s); `main_accel` x2.0 (800) x `pulse_interval` 1 | x0.8 (40) | x0.6, x0.6 (60°/s, 120°/s²) | each pulse: a white-hot point and an amber haze aft, a lens flare, the short wide plume (0.4 / 1.8) flashing to full and dying in 0.25 s | `orion_pulse` boom per pulse (ours through the hull, theirs from outside); no drive loop | `nose_burn` (crank, then a full pulse) |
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

## Engines: a rule each (2026-12-22, user)
User: make the loadout's equipment "as different from each other as the pulse drive is". Each engine
now changes how the ship flies, not only how fast (`ModuleDef` "Engine rules" group; `Ship`
`_update_engine`, `engine_drive_mult` (in `drive_mult`, so exact burns stay right), `thrust_dir`,
`rcs_only`):

| Engine | Rule |
|---|---|
| Torch | **Spool-up:** main drive x0.5 when a burn starts, building to x1.5 over 5 s of continuous burning (2 s at first; 5 s, user, same day; `spool_*`; base x1.0, so 200-600 m/s², 20-61 G on the Harrow), back to x0.5 over 0.5 s once the burn stops (HUD: the `TORCH` module line, spool pips, 2026-12-23). RCS x1 (the x1.08 bonus removed the same day, user). The plume and burn sound follow the thrust (`drive_throttle` = thrust share of full spool, a third at the start; the burn loop's volume and pitch 0.85x -> 1.1x; same day, user), and the plume's length follows the thrust (x0.5 -> x1.5, width by its square root; same day, user) |
| ~~Vector~~ (**removed the same day**, user: its sideways burns overlapped Cold-gas's sideways RCS; the gimbal code went with it) | **Gimballed thrust:** the main drive aims up to 45° off the nose toward the held movement keys (`gimbal_deg`, `Ship.thrust_dir`; player's ship only, from the replay-recorded `thrust_input`; the AI doesn't use it yet, its jinks would bend its burns). The plumes swing with it, eased over ~0.15 s (`Ship.GIMBAL_SWING`; snapped at first, smoothed the same day, user). Stats as before |
| Cold-gas | (**back to a weak main drive the same day**, user: main drive x0.7, then x0.5 (200 m/s², 20 G; user, same day) with its plume, RCS x3.4 (170 m/s², 17 G), the stats it had before; `rcs_only` stays available but unused) Was **RCS only:** no main drive; the drive key pushes forward on the RCS thrusters, as strong as every other direction (RCS x2.4, 120 m/s² = 12 G; `main_accel` x0.3 to match, `rcs_only`). No plume or drive sound; the RCS jets and hiss show the forward push. Profile: `Main drive  RCS only` |
| Pulse | dashes (unchanged) |

Texts state the rules (Torch "Main drive builds from 0.5x to 1.5x over 2 s of burning", Vector "Main
drive aims up to 45° off the nose with the movement keys", Cold-gas "Same thrust in every direction",
"No main drive: forward thrust is RCS too"); the profile shows Torch's range (`20-61 G`).
Checked: replay + rewind tests MATCH with each engine; a debug print showed the spool and Cold-gas's
forward push running.

## Armour (2026-12-15, user)
**Armour types removed 2026-12-19** (user: "remove armor types for now", after asking whether to
keep them: with every ship carrying the same three weapons a type is a fixed trade, not a read of
the opponent; they may return when the campaign brings weapon variety). Armour is now the
**thickness setting only** (below): the menu's ARMOUR row under the engine, no armour slot
(`ModuleDef.SLOTS`), no `Ship.armour` / `armour_factor` / `ablated`, every hit at full damage.
Removed with them: the `ar_*` fields on `ModuleDef`, `THICKNESS_EFFECT`, `scaled_armour`,
`multipliers_at`, the personalities' armour weights. The history below is how they worked (commit
2b0dbf6 has Standard / Whipple Shield / Ablative in code; Reinforced was never committed).

User: "add armour ... for ablative make the later hits able to make the ship take more damage
than normal". The Harrow has one slot each of **engine** and **armour** (then per hull; now `ModuleDef.SLOTS`),
defaults Torch and Reinforced armour (Standard until 2026-12-19). Armour values are the "Armour"
export group on `ModuleDef`.

**Fire control was built the same day and removed the same day** (user: too abstract, the player
can't judge whether the pick helps; see the rule above). It had Standard, Aggressive (was
Predictive: fired at 0.25 odds and led the target's acceleration), Precise (was Conservative:
0.75 odds, spread x0.6), Salvo (missiles released four at once; dropped as a near copy of the
Missile Swarm ability) and PD Priority (removed first). Weapons fire by the fixed rules again
(`WeaponMount.FAW_CONFIDENCE` etc.); `FireControl.lead_accel` remains for point defence.
- **Armour** (`Ship.take_damage(amount, at, src)` x `Ship.armour_factor(src)`; it returns the
  damage dealt, which the stats record): what a hit does. Autocannon = uncharged kinetic,
  railgun = charged kinetic, missiles by warhead.
| Module (id) | Effect |
|---|---|
| ~~Reinforced~~ (`ar_reinforced`; was Standard `ar_standard` (Plating until 2026-12-15) with no effect of its own, reworked 2026-12-19, user: "increase integrity even more with even bigger drawbacks") | every hit x1; `hull_multipliers` Integrity x1.35, main drive / RCS / turn accel x0.8, top turn rate x0.88 (Harrow 160 -> 216 Integrity at Normal) |
| ~~Whipple Shield~~ (`ar_whipple`) | missiles x0.5, railgun x1.3, autocannon x1 (2026-12-19, user: spaced plates break up warheads; it was autocannon x0.4, railgun x1.35, mostly a trap since the railgun out-damages the autocannon) |
| ~~Ablative~~ (`ar_ablative`) | each hit x a factor rising from 0.3 to **1.6** as raw damage taken reaches max Integrity (`Ship.ablated`, saved in rewind snapshots as a ship variable): it shrugs off the opening and then breaks faster than Standard (total raw damage to kill ≈ the same) |
| ~~Thin~~ (`ar_thin`, Thin Hull until 2026-12-15; **removed 2026-12-18**, replaced by armour thickness below) | `ModuleDef.hull_multipliers` (applied after every module's overrides): Integrity x0.7, turn rate x1.25, turn accel x1.3, main drive and RCS x1.15 |
| ~~Thick~~ (`ar_thick`, 2026-12-15, user: the mirror of Thin; **removed 2026-12-18**) | Integrity x1.3, turn rate x0.75, turn accel x0.7, main drive and RCS x0.85 |
- **Armour thickness** (2026-12-18, user: replaces the Thin and Thick modules; "allow extreme builds",
  no mass system, no visible change): a 5-step setting beside the armour type (`config["armour_thickness"]`
  -2..2, `Ship.armour_step`, `ModuleDef.THICKNESS_*`). Each step:

  | Step | Integrity | Armour type's effect | Thrust, RCS, turn accel | Top turn rate |
  |---|---|---|---|---|
  | -2 Very thin | x0.6 | x0.25 | x1.4 | x1.2 |
  | -1 Thin | x0.8 | x0.6 | x1.2 | x1.1 |
  | 0 Normal | x1 | x1 | x1 | x1 |
  | +1 Thick | x1.25 | x1.4 | x0.85 | x0.92 |
  | +2 Very thick | x1.6 | x1.8 | x0.7 | x0.84 |

  Thickness scales **Integrity** (Harrow 96 / 128 / 160 / 200 / 256); the first version (same day)
  multiplied every hit's damage instead (x1.6 to x0.6), changed at the user's request ("avoid damage
  reduction percentages, just scale the amount of integrity instead").

  (Until types were removed, 2026-12-19:) the type's effect scaled each of its multipliers' distance from 1 (`ModuleDef.scaled_armour`,
  never below x0.05), strength and weakness alike (Whipple Shield Very thick: missiles x0.5 ->
  x0.1, railgun x1.3 -> x1.54); an ablative layer also lasts that much longer (its ramp x the
  effect); Reinforced's stat multipliers scale the same way (`ModuleDef.multipliers_at`; Very
  thick: Integrity x1.63 on top of the thickness's x1.6, thrust x0.64 on top of x0.7). Menu: an ARMOUR row
  under the engine (a THICKNESS row under the armour picker until 2026-12-19), a 5-step slider drawn in the console style (hairline, ticks, square
  marker; click or drag snaps), the step's name beside it; the profile panel follows it ("from
  Thick armour" in the stat tooltips) and its tooltip lists the step's Integrity and agility changes (and the
  chosen type's effective damage, until types were removed). AI: each personality has `armour_thickness_weights` (Bulwark leans thick,
  Dancer thin, the others around Normal); Elite and Ace (safe kits) never take -2 / +2. Debug:
  `--armour-thickness=N`.
- **Readable from the other side:** the opponent card lists a fixed opponent's modules
  ("Modules: ...").
- **AI:** picks a thickness by personality (above); it picked a type by `module_weights` until
  2026-12-19.
- Debug: `--modules=a,b` fits modules by id (any group).
- Checked: compiles; replay + rewind tests MATCH on seeds 3 and 7 with each armour (tested
  alongside the fire control modules, and again after their removal). Balance not measured.

**Engine tooltips state their multipliers** (2026-12-20, user: the only modules whose tooltips gave
no numbers): Torch "1.35x main drive", "1.08x RCS" / "0.7x turn rate and turn acceleration" (its old
"Weak sideways thrusters" was wrong: RCS is x1.08); Vector "1.5x turn rate, 1.8x turn acceleration",
"1.08x RCS" / "0.8x main drive"; Cold-gas "3.4x RCS" / "0.7x main drive", "0.8x turn rate, 0.85x
turn acceleration"; Pulse keeps "Instant 800 m/s dash forward" and adds "0.6x turn rate and turn
acceleration", "0.8x RCS".

## Core (2026-12-20, user)
User: a module that "significantly alters how a ship works", like Deep Rock Galactic's overclocks
(changing a weapon's function at the fundamental level); options get **generic names by behaviour**
and the power source stays **a mystery** in the lore (`lore.md` "Cores"). One slot (`ModuleDef.SLOTS`
"core", first in the menu since the same day, user), default Standard. Engine is how power becomes motion; Core is the power and
changes a rule of the whole ship (not one weapon: module rules). Fields: the "Core" export group on
`ModuleDef` (`core_kind` and its parameters); the rules run in `Ship._update_core`, applied through
`Ship.drive_mult` (main drive, so exact burns stay right), `core_rcs_mult` (RCS thrusters),
`recharge_mult` (weapon reloads and railgun charging in `WeaponMount`, gear cooldowns and charges
in `Ability.tick`); static stat changes are `hull_multipliers` (shown in the profile). State
(`core_charge`, `core_scram_left`) is ship script state, so replays and rewinds keep it.

**Core set replaced 2026-12-22** (user): Standard, **Feedback** (Riposte since 2026-12-23), **Glass**, **Surge** (Glass first had another rule); Capacitor (was
Reserve), Split and Volatile removed (their rules are in this doc's history below and in git).

| Core (id) | Rule |
|---|---|
| Standard (`core_standard`) | none |
| **Riposte** (`core_riposte`, 2026-12-23, user; replaced Feedback the same day) | **every 3 enemy missiles this ship defeats** (shot down by its point defense or an interceptor, `Projectile._check_hits`; pulled onto its flares, `Battle.deploy_flares`) gives 1 charge back (`core_refund_every` 3, `Ship.on_missile_defeated`, `Ship.core_counters`); since the charge pool (2026-12-23) the charge goes into the pool, which refunds may take past its 10 up to 20 (`core_overcharge`; recharge never adds past 10; the HUD's pool row shows the extra as accent-coloured pips). Before the pool it went to every charge gear, each up to 2x its maximum. **Cost:** the pool recharges x0.5 (`core_gear_recharge`, `Ship.pool_rate`; cooldowns aren't touched). **No interceptor loop** (user: ships could spam interceptors infinitely): a kill spends 1 charge and a refund needs 3 kills, so interceptors alone always lose charges; refunds only come as fast as the opponent launches missiles. Against an opponent without missiles it is only the cost |
| ~~Feedback~~ (`core_feedback`, 2026-12-22 to 2026-12-23) | every 20 damage dealt gave 1 charge back to all charge gear (it counted damage taken at first), building up to 2x capacity; a cost was added on 2026-12-23 (every 20 damage taken removed 1 charge; letting that go below 0 was started and reverted the same day). **Replaced by Riposte** (user): rules triggered by Integrity going up or down don't fit a game with a fast time to kill that is won by countering rather than tanking; few hits land, so the count barely plays out and mostly snowballs. Rejected costs: no trickle recharge, overcharge decay, slower hardpoint recharge |
| Glass (`core_glass`, 2026-12-22, user; first version removed the same day, back with a new rule) | **Untouched:** Integrity x0.5 (`hull_multipliers`; Harrow 80); while Integrity is full, main drive, RCS and recharge (hardpoints and gear; tooltip says so since the same day, user) x1.5 (`core_untouched`, `Ship.glass_intact`); any damage turns it off; it would come back at full Integrity, but no damage control reaches full (Repair Drones stop at 70%, Emergency Patch at +40), so in practice the first hit ends it for the fight. (Letting repairs reach full for Glass was started and cancelled the same day, user.) HUD: the `GLASS` module line on both halves. First version: Integrity x0.5, every 20 damage dealt gave 1 charge back (now Feedback's rule); "plain buffs" were considered and rejected (pillar 5) |
| Surge (`core_surge`) | main drive x0.7 (`hull_multipliers`); coasting builds a charge to 1 over 2 s (4 s until 2026-12-22, user), burning spends it over 1.5 s; main drive x(1 + 6.143 x charge) (up to x5 overall, user; was x1.857 for x2, x1.43 for x1.7). With Pulse: the first pulse spends the whole surge at once (up to a 5x dash), and holding the drive between pulses doesn't drain it |

A gear charge given back goes to every charge gear (capped at its maximum); with a Shared rack the
pool gets 1. Cooldown gear (Missile Swarm, Engine Overburn) gets nothing: it has no charges.
History of the first set (2026-12-20): Capacitor (`core_reserve`, then `core_capacitor`): 1.3x thrust,
RCS and recharge while charged, 0.7x once drained (0.006 / s idle, 0.04 / s at full burn); Split:
recharge 0.7x while burning, 1.3x coasting; Volatile: 1.25x thrust, RCS and turning, a hit under 50%
Integrity cut the drive and RCS for 0.8 s.

- **Visible in play** (`hud.md` "Module lines", 2026-12-23): a line under the Integrity number on both
  halves (`hud.md` "Module lines"): `SURGE` (pips), `RIPOSTE` (pips toward the next charge;
  flashes on a refund), `GLASS` (`INTACT` / `BROKEN`); Standard shows none. (Event lines until 2026-12-23.)
- **AI** (`ai.md`): each personality weights the cores (Brawler and Bulwark Riposte, Dancer Surge or Glass, Jouster Surge, Marksman mostly Standard); the AI doesn't yet play to its core
  (e.g. coasting to build a surge), it just flies with it.
- Not built: a bigger death blast for Volatile (proposed with it).
- Checked: compiles; replay + rewind tests MATCH on seed 3 with each core; a debug print showed each
  rule running (Reserve, now Capacitor, draining, Surge building and spending, Split switching, Volatile's boost).
  Balance not measured.

## Damage control and Charge rack (2026-12-15, user; rack redone on the charge pool 2026-12-23)
Both pass the visibility rule: the Integrity number climbs or jumps back; the charge pips show
how many charges there are and how fast they refill.
- **Damage control** (`Ship._update_damage_control`, `Ship.take_damage`; `ModuleDef` "Damage
  control" group):
| Module (id) | Effect |
|---|---|
| Repair Drones (`dc_repair`; Repair Crews until 2026-12-20, renamed because crews can't leave their seats in combat, see `lore.md` "Crew"; **default** since 2026-12-15, user; Standard `dc_standard` removed the same day) | after 6 s without a hit (`Ship.since_hit`), Integrity climbs 3 / s up to 70% of max (no Integrity cost since 2026-12-15, user; was x0.85) |
| Emergency Patch (`dc_patch`) | the first time a hit leaves the ship alive below 30% of max, +40 at once (`Ship.patch_time`, once per battle; no Integrity cost since 2026-12-15, user; was x0.9) |
  HUD: a module line on both halves (`hud.md` "Module lines", 2026-12-23; event lines before):
  `REPAIR` `ON` / seconds to start / `CAP`, `PATCH` `RDY` / `USED`; the Integrity number flashes as usual.
- **Charge rack — redone on the charge pool 2026-12-23** (user; `abilities.md` "Charge pool"): each
  option is a rule for the ship's one pool. Removed earlier the same day when the pool came in
  (Shared had become the base rule), then rebuilt from these suggestions (user picked Cycle and
  Overdraft; Sequencer (a cheaper use right after a different gear), Dynamo (recharge only while the
  main drive burns) and Split (separate Cells and defence pools) were not picked).
| Module (id) | Rule |
|---|---|
| Standard (`rk_standard`, default) | the pool as is: 10, one back every 4 s |
| Cycle (`rk_cycle`) | **no trickle recharge**; the whole pool comes back 10 s after the **first charge is spent** from a full pool, later uses don't restart the wait (user, same day; it counted from the last use at first) (`rk_cycle_time`, `Ship.rack_idle`, counted at the pool's recharge rate so cores apply; Riposte's extra is kept). HUD: the pool count shows the seconds to the refill |
| ~~Overdraft~~ (`rk_overdraft`, removed the same day, user) | gear could take the pool down to -4; no gear while below 0, recharge x0.5 meanwhile |
| Stockpile (`rk_stockpile`, same day, user; replaced Overdraft, picked from Momentum / Stockpile / Low Tide / Dynamo) | the fight **starts with 18 charges** (`rk_start`), but recharge (and a Cycle-style refill) **only brings the pool back to 6** (`rk_cap`, `Ship.pool_cap`): a big opening, a lean late fight. Riposte's refunds may still go above 6. HUD: the pool row's first 6 pips in the normal colour, the stockpile above them as accent pips further out |
  `Ship.seconds_to_afford` gives the gear rows their seconds under each rule. AI weights: Brawler Stockpile 2 / Standard 1, Jouster Cycle 2 / Stockpile 1 / Standard 1, the rest Standard 2 / Cycle 1 (Brawler Overdraft 2 and Dancer Overdraft 1 until it was removed); the AI doesn't plan around the rule (it spends into debt when
  `ready()` allows). Checked: replay and rewind MATCH with each; a debug print showed Cycle spending down to 0. Not tuned.
  The per-gear racks before the pool (history):
| Module (id) | Effect |
|---|---|
| Standard (`rk_standard`) | nothing |
| ~~Large~~ (`rk_deep`; named Deep until 2026-12-15, user; **replaced by Shared 2026-12-22**) | +1 charge on each charge ability, recharge time x1.4 |
| ~~Quick~~ (`rk_quick`; **replaced by Cycle 2026-12-22**) | -1 charge (never below 1), recharge time x0.6 |
| Shared (`rk_shared`, 2026-12-22, user: a rule per option) | all charge gear draws from **one pool** of 8 charges (`rk_pool`), one back every 6 s (`rk_pool_recharge`; at the ship's recharge rate, so cores apply); every charge gear shows the pool (`Ship.rack_pool`, `Ability.external`) |
| Cycle (`rk_cycle`, same day) | **no trickle recharge**; every charge of every charge gear comes back at once 10 s after the last charge gear use (`rk_cycle_time`, `Ship.rack_idle`); the HUD chips count down to the refill (`Ability.refill_in`) |
  The HUD's charge pips and seconds follow it (`Ability.max_charges`, `recharge_time`).
- **AI:** fits them like any module (the Wildcard rolled both); its cautious pilots already break
  off when damaged, which is when repair drones work. Not built: the AI choosing to break off *in
  order to* repair.
- Checked: compiles; a patch and repairs seen in the Integrity log; replay + rewind MATCH on
  seeds 3 and 7 with Repair Crews (now Repair Drones) + Large and Emergency Patch + Quick, and with the Wildcard.
  Balance not measured.
- **Removed modules in saved settings:** an id that no longer exists falls back to its group's
  default (`Ship.module_list`, the menu picker), so an old `dc_standard` save gets Repair Drones.

## Data model (as designed)
- `ModuleDef` resource (`data/modules/*.tres`, picked up by `GameDB` like weapons): `id`,
  `display_name`, `group`, `description`, pros / cons, and the group's stat overrides.
- `ModuleDef.SLOTS`: group -> slot count, the same on every ship; `ModuleDef.DEFAULTS`: group ->
  module id(s). The loadout menu lists each group's default first (Standard core, Torch, Repair
  Drones, Standard rack), the rest by name (`GameDB.modules_in_group`; 2026-12-23, user).
- The hull keeps base values; a module **replaces or scales** the relevant ones when the ship is
  set up (`Ship.setup` applies them before anything reads them). Simulation code keeps reading
  the same fields, so modules need no special cases in the sim.
- Config / campaign save: `config["modules"]` = group -> [ids], like `abilities`.
- Loadout menu: a **Modules** section per group (dropdowns like the ability slots).
- `EnemyDef` gets `modules` (and the Wildcard rolled them).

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

### 2. ~~Fire control~~ (built and removed 2026-12-15, user: too abstract to judge in play)

### 3. Later, if they pass the bar
- **Armour** (built 2026-12-15, see above): Integrity vs. something in combat (e.g. heavy plating that slows turning). Must
  avoid being a plain +HP pick.
- ~~Magazine~~: dropped, magazines and ammo were removed from the game (2026-12-09).
- ~~Sensors~~: rejected 2026-12-15 (user) under the visibility rule: every option (Long Baseline,
  Tight Lock, Passive Suite, Burn Tracker, Missile Plot, Threat Board, Low-Signature Coating)
  shifts warning timings or odds the player can't judge in a fight.
- **Reactor**: left out while there is no power system (decision 3).

## Build order
1. The module framework (`ModuleDef`, slots on the hull, loadout section, config, enemy
   modules) together with the **Engine** group and its three engines, complete: stats,
   distinct plume / sound per engine, AI dodge choice per engine, HUD/readout of the enemy's
   engine, docs.
2. ~~Fire control~~ (built, then removed 2026-12-15). Armour built instead.
3. Re-evaluate before adding more groups.

## Open questions
- Does APS stay (it was proposed for removal 2026-12-08, undecided) and could it become a
  module group of its own (APS vs. none vs. a different last-ditch system)?
- Should the hardpoint weapons and abilities move into the same "module" framework in the UI,
  or stay separate sections? (2026-12-09: abilities now have slot categories of their own,
  Cells and Countermeasures, counted on the hull like module slots; `abilities.md`.)
- Campaign: are modules looted, bought, or unlocked per run (`map.md`)?
