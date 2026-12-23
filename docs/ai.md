# AI (duel pilot)

`scripts/battle/ai_controller.gd` (`AIController`), rebuilt 2026-12-06 for one-on-one duels
(`duels.md`). Behaviour comes from a **pilot profile** (`scripts/data/pilot_profile.gd`), which an opponent
gets from its **skill level** and **personality** (below, since 2026-12-17; before, an `EnemyDef`
was hull + loadout + a pilot from `data/pilots/`). The AI writes exactly the same inputs as the player controller (main drive,
RCS thrust, desired orientation, aim point); it has no extra powers.

## Skill and personality (2026-12-17, user)
Opponents are built from two halves, picked separately (skirmish: two pickers, each with Random):
- **Skill level** (`SkillLevel`, `scripts/data/skill_level.gd`, `data/skills/*.tres`): how
  competent it is. Reaction time, aim error, dodge chance, `tactics` (timed railgun dodges, cranks,
  flare timing, swarming into spent flares), `adaptive_range` (reads the trade and changes range
  when losing) and `feint_chance`. Never rolled.
- **Personality** (`Personality`, `scripts/data/personality.gd`, `data/personalities/*.tres`): the
  fighting style laid over the skill (Brawler, Bulwark, Dancer, Jouster, Marksman). Range band, `range_loyalty`, closing speed, burn threshold,
  aggression, caution, jinks, firing pickiness, variance (the style is re-rolled per battle as
  before, `PilotProfile.rolled`), and the **kit it assembles**: weights per module group and gear
  category, and a chance per turret of point defense mode. Cores (2026-12-20, `modules.md`
  "Core"; set replaced 2026-12-22): Brawler Riposte 3 / Standard 1, Marksman Standard 2 / Glass 1 / Riposte 1,
  Dancer Surge 2 / Glass 2 / Standard 1, Bulwark Riposte 2 / Standard 1, Jouster Surge 3 / Glass 1 / Riposte 1 /
  Standard 1 (rolled last, so the other module rolls are unchanged). Charge racks (2026-12-23, on the
  charge pool, rolled after the core): Brawler Stockpile 2 / Standard 1, Jouster Cycle 2 / Stockpile 1 /
  Standard 1, the rest Standard 2 / Cycle 1 (Brawler and Dancer weighted Overdraft until it was
  removed the same day). Every hardpoint gets the hull's weapon
  (one weapon per hardpoint type today), so the kit varies in modules, gear and PD modes.

`Personality.make_pilot(skill)` combines the two into the `PilotProfile` the AI flies (so the AI
code reads the same fields as before); `Personality.roll_kit(rng)` rolls the kit from the
weights. `Battle._spawn_enemies` builds each opponent from `config["opponents"]`
(`[{"skill": id, "personality": id}]`, either may be `"random"`); the picks and the kit use an RNG
seeded from the battle seed, so a replay meets the same opponent. The kit prints at battle start
(`[Battle] VETERAN BRAWLER-1 kit: ...`), the rolled style after it (`[AI] ...`).

| Skill | Reaction | Aim error at 10 km | Dodge | Tactics | Adaptive range | Feint |
|---|---|---|---|---|---|---|
| Rookie | 0.7 s | 20 m | 30% | no | no | 0 |
| Regular | 0.45 s | 10 m | 55% | no | no | 0 |
| Veteran | 0.3 s | 5 m | 75% | yes | yes | 10% |
| Elite | 0.2 s | 2 m | 90% | yes | yes | 20% |
| Ace | 0.12 s | 0 m | 100% | yes | yes | 30% (the old Ace pilot) |

| Personality | Range | Style | Kit leans to (weights in the .tres) |
|---|---|---|---|
| Brawler | 2.5-6 km, loyal | aggression 0.9, caution 0.2, closes at 800 m/s, burns early | Pulse or Torch engine (Vector until 2026-12-22), Thick armour, Emergency Patch, Missile Swarm, Overburn; turrets mostly off PD |
| Marksman | 15-22 km (22-32 until 2026-12-17), loyal | aggression 0.4, caution 0.7, railgun at 90% odds like every personality since 2026-12-17 (was any odds above 3%) | Torch, Repair Drones, Interceptors, Kick; turrets on PD |
| Dancer | 6-14 km | jinks hard and often (strength 1.0 every 0.8-1.8 s) | Cold-gas (or Pulse; Vector until 2026-12-22), thin armour, (Shared rack until 2026-12-23, Large before), Kick |
| **Jouster** (2026-12-17, user: "like my play style") | passes, out to 25 km | **jousts** instead of holding a band (`PilotProfile.joust`, `AIController._joust`): burns at the target until closing at `joust_speed` (3.5 km/s), leaning `JOUST_LEAN` (0.15) to a fresh side each run in so it goes by (~3 km closest) instead of through, coasts nose-on through the pass with guns firing, keeps going out to `joust_out` (25 km), then burns back; aggression 0.85, caution 0.3 | Torch or Pulse, Repair Drones, Interceptors and Missile Swarm, Kick or Overburn; turrets mostly on PD |
| Bulwark | 8-15 km | aggression 0.5, caution 0.3 (breaks off late), steady | thick armour, Repair Drones, Interceptors; turrets on PD |

**Range loyalty** (`PilotProfile.range_loyalty`, score lost per km from the band's middle in
`_best_range`; 0.15 before): at `LOYAL` (0.5) or more (Brawler, Marksman 0.8) the personality
keeps to its band. Every goal but a break-off is clamped into the band, a lost trade only brings
it back when it is outside the band (it used to close in: a Marksman was dragged from 29 km to
9 km), and the gun window gives way when it is far outside (beyond 1.5x the band's top or below
0.8x its bottom), so it flies there instead of holding the nose on the target (a Brawler crept in
from 33 km at ~450 m/s). The Jouster ignores the band (it jousts; first runs, Ace, 4 seeds each: it
lost 3 of 4 to the normal autopilot and won 4 of 4 against the jousting one, `--joust`). First runs (veteran, one seed each vs the autopilot): the Brawler closes
at ~750 m/s, the Marksman pulls away and holds ~11 km against a pilot chasing it to 4-9 km. Not
balanced yet.

Replaced: the Rival and the Wildcard (`EnemyDef`, `data/enemies/`, removed) and the Ace and
Versatile pilots (now the Ace skill level and the personalities). `data/pilots/` keeps the pilots
the debug autopilot flies (`average`, `test_kiter`).

## Tuned from the user's fight logs (2026-12-17, `fight_log.md`)
The user's first four logged fights (Ace Brawler, Bulwark, Dancer, Marksman; all won by the user)
showed one pattern: **the AI hardly shot back**. Its nose was on the player 6-33% of the time and
it fired 3.7 railgun shots a minute (one every ~16 s; it can fire every 5 s), the player 33 shots
to its 14. The player flew **high-speed passes** (relative speed median 1.5-2.2 km/s, peaks 4-5
km/s, main drive on ~65% of the time, nose on the AI and LMB held about half the fight). Causes,
all the AI's own defences, and fixes (user: "do fixes 1-4"):
1. **Nose swing against every charge** (`_rail_preturn`): the player charges half the fight, so
   an AI without a Kick spent it turned away. Now only when a hit is dangerous (Integrity at or
   below `PRETURN_BELOW`, 60%) and its own spinal shot is not ready within the charge + 1 s
   (`_own_shot_within`).
2. **Cranking through every reload**: now only while the target's railgun can fire before its own
   next shot (`_target_rail_eta` < its cooldown - 0.5 s), and never in a fast pass.
3. **Marksman flying away nose-off** when inside its band: the gun window no longer gives way
   below the band (only beyond 1.5x its top); a loyal personality too close and closing fires
   a **backward Kick** instead (with both charges in; Retro until it was removed 2026-12-17).
4. **Fast passes** (`_passing`: closing above `PASS_CLOSING` 1200 m/s and meeting within
   `PASS_TIME` 12 s): no burns, nose on the target, guns firing through the pass, only jinks;
   it turns around after.

Tested against `--autopilot --joust` (the player flying the user's passes; 12 fights, Ace x 4
personalities x 3 seeds), before -> after: AI nose on target **18% -> 46%**, railgun shots
**3.3 -> 8.0 a minute**, its railgun hits 17/34 -> 31/72, AI wins **5/12 -> 11/12**; the jouster's
railgun hits rose 3 -> 12 (fewer defensive swings). The jouster reproduced the user's numbers before
(nose 18% vs 16%, 3.3 vs 3.7 shots a minute).

**Second round** (the user's fifth fight, an Ace Brawler, still won by the user; goal, user: "make it
so that even i can't beat the ai"):
- The Brawler **started 9 railgun charges and fired 2**: a replay trace showed every other charge
  lost when the target left the 4 degree arc mid-charge, because the AI turned away (its "fly to
  your band" gun-window bypass, or a nose-burn dodge freezing the nose). Now a charge under way
  always holds the gun window, and a nose-burn dodge doesn't freeze the nose while charging
  (`_own_charging`).
- **Swarms were never launched** (two Brawlers with two each): first chance after 6-20 s, then an
  opening (the target's interceptors nearly out or flares recharging) or 25-45 s of patience, in
  duels of 30-50 s. Now 4-10 s, then `SWARM_PATIENCE` 10-20 s, and two more openings: a close
  pass (under 12 km and closing) and the target's railgun reloading (more than 3 s to its next
  shot). The debug autopilot keeps the old timing, so tests against it compare like with like.
- **Kick weighted up** in the Brawler (3, was 2), Marksman (3, was 2) and Bulwark (3, was 2) kits:
  the user hit the Kick-less Brawler with 5 of 6 railgun shots (its only other dodge, with the
  nose on the target, is the thrusters: ~34 m/s²).
- Joust batch (same 12 fights): Brawler nose on target 23% -> 39%, railgun 3.4 -> 7.1 shots a
  minute; all personalities 46% -> 49%, 8.0 -> 8.5 a minute; AI wins 11/12 -> 8/12, but the fights
  swing on the jouster's guided missiles (120-165 damage in several AI losses), so 12 fights can't
  separate the change from missile luck.

**Third round: missile swarms** (the user's sixth fight, an Ace Brawler; user: "the ai could not
counter my missile swarm"). The player's swarm went up at 13 s and 5 of its missiles killed the AI
at 17 s with no answer. Its Quick rack held 2 flare charges and it had spent both on single guided
missiles at 7 and 10 s: the flare rule assumed its turrets stop one missile alone (`PD_HANDLES`),
but both were off point defense; it had no interceptors and no Kick (Overburn).
- The point defense it counts is `PD_HANDLES` per turret actually in PD mode (`_pd_guns`): with
  none, interceptors and flares answer smaller threats.
- The **last flare charge is kept for a wave** of `FLARE_WAVE` (4) missiles, unless below half
  Integrity.
- **Kick against a wave**: `KICK_WAVE` (3) or more missiles inside the lock-break range
  spend the charge (it breaks every lock in range; single missiles still leave one Kick for
  railgun dodges).
- Brawler turrets: 50% chance each of PD mode (was 30%). (Since the same day a turret with PD mode
  off still engages missiles when it can't fire on the ship, `weapons.md`.)
- Test (`--autopilot --cells=swarm,swarm --swarm-every=18`, 16 fights, Ace x 4 personalities x 4
  seeds, old vs new): swarm missiles hitting the AI **2.4 -> 1.5 per swarm** (damage 783 -> 560),
  the test pilot's wins 11 -> 7 of 16. (The test pilot runs this code too, so its own flares and
  Kicks changed a little as well.)

**Fourth round** (the user's next 12 fights, all Ace: the AI won 8; analysed, user: "do all of that"):
- Railgun: no shot under 60% odds hit in those fights (0/16, both sides), and the AI fired a third
  of its shots under 95%. Personalities now set `railgun_min_odds` **0.9** (was 0.03-0.14; the
  rolled value is capped at 0.95, was 0.7); a target burning straight x0.9 (was x0.6); losing the
  trade x0.75 (was x0.5); the target's Kick empty x0.85.
- **Kick** after a shot made every railgun shot miss (0/24, both sides). The AI now feints twice
  as often while the target has a Kick charge, late (85-97% of the charge, where a Kick timed to
  the shot goes), and **never feints while the target's Kick is empty** (`_target_kick`): those
  charges are all real.
- Kits: Kick weighted up again (Brawler 6:3 over Overburn, Jouster 5:2; Dancer 4:1, Bulwark 3:1,
  Marksman Kick only). The AI won 5 of 6 of the user's fights with Kick, 3 of 6 without.
- **Marksman band 15-22 km** (was 22-32): beyond ~20 km its shots never reach 90% odds.
- Joust batch (20 fights, Ace x 5 personalities x 4 seeds; wins don't separate: the test pilot
  hits 11% of its shots, the user 46%), before -> after: AI railgun shots 94 -> 64 (7.8 -> 3.8 a
  minute), hits 41 -> 41 (**44% -> 64%**), shots under 60% odds 25 -> 2, shots kicked away
  32 -> 13; AI damage 4058 -> 4112; AI nose on target 46% -> 29% (fewer gun windows).

**New gear in kits** (2026-12-17): Thruster Overburn (Boosters) weighted Dancer 3 (with Kick 4, Engine
Overburn 1), Marksman 2 (Kick 3), Jouster 2, Brawler 1, Bulwark 1; Reactive Plating
(Countermeasures, against Flares) Bulwark 2:1, Brawler and Jouster 1:2; Dancer and Marksman keep
Flares. How the AI uses them: `abilities.md`.

**Fifth round** (2026-12-18, the user's 26 fights since the last round, all Ace: the AI won 13, but
the user won 7 of the last 8): the AI now out-damages the player with the railgun (1400 vs 1285)
and guided missiles (1080 vs 614), but the player's **Missile Swarm** became the top damage source
(1432, 4.7 hits a swarm). Every swarm that landed 12-13 hits was against a kit with Reactive Plating
in the Countermeasures slot instead of Flares (it then answered only hits of 30+ damage); kits with
Flares stopped most swarms. Fix (user picked this one; a proposal to let Ace / Elite counter-pick
the player's kit was declined): Reactive Plating takes 70% off every hit up to 60 absorbed, can be
re-armed at once, and the AI arms it against a wave of 3 missiles (`abilities.md`). Test (Ace
Bulwark with plating vs `--swarm-every=18`): one swarm did 113 damage, 153 before the re-arm fix.

**Sixth round** (2026-12-18, the user's next 4 fights vs the Ace Brawler: the AI won 1):
- **False railgun starts:** Vector-engine AIs fired 4 of 16 charges. A trace showed charges starting
  the instant the nose swept across the target and dying a frame later out of arc. Now no new charge
  until the spinal gun has held the target in its arc for `ARC_SETTLE` (0.3 s, `_arc_time`); and a
  Vector ship's dodge no longer swings onto the dodge line while its own charge runs (RCS thrusters
  instead). Six test fights: 9 of 11 charges fired (the rest can be feints), 7 hits.
- **Kick braking** (the backward Kick when closing far too fast, Retro's old job) only within 1.5x the
  top of its band: a Brawler charging in from 33 km spent both Kicks braking in the first 2.4 s.
- **Plating in reserve** (`_plating_spare`): a single railgun shot or heavy missile may take a Reactive
  Plating charge only if one stays for the wave, or the target's swarm is more than `SWARM_SOON`
  (6 s) from ready, or the AI is at 60% Integrity or below. An AI had spent all its plating early and
  met the player's swarm with none (13 hits, 156 damage, the kill).

**Seventh round** (2026-12-18, the user's next 5 fights, all Ace: the user won 4, all but the Jouster):
- **Flares one deployment per wave:** with 0.15 s between charges the AI fired 3-4 flares in the
  first second of every swarm and met the next swarm with none (10 hits, 120 damage). While its
  flares burn, only missiles that weren't inbound at the last deployment count (`_flared`, by
  uid); the simpler pilots don't flare at all while flares burn. Test: one flare per swarm.
- **Marksman out of range:** it spent half of two fights beyond 22 km (band 15-22), where its
  railgun never fires. A range-loyal personality outside its band now closes urgently (faster,
  earlier burns), and a break-off goes only to 1.15x the top of its band (a hurt Marksman broke
  off to 36 km, beyond its own railgun, for 16 s). Test: beyond 22 km only during the opening
  approach from 33 km (~13 s).

**Safe kits for Elite and Ace** (2026-12-18, user; after 7 fights the AI won 5 of, both losses kits
with a weak spot: a Bulwark with Engine Overburn took all 3 railgun shots, a Marksman with two swarms
and no interceptors took 3 guided missiles): `SkillLevel.safe_kit` makes `Personality.roll_kit`
re-pick the booster between Kick and Thruster Overburn (the personality's weights) when it rolled
anything else, and turn the last cell into Interceptors when no cell has them. Lower skills keep
fully random kits; it doesn't counter-pick the player's loadout (declined earlier).

**Eighth round** (2026-12-18, the user's next 6 fights, all Ace: the user won 5, four of them with
9-33% Integrity left; the AI hit 11 of 19 railgun shots and dodged 24 of the user's 34):
- **Flares wait for the whole swarm:** a Brawler flared 0.23 s into the player's swarm (14 missiles
  launch in pairs over ~0.7 s, and flares only decoy what is already in flight) and 8 hits landed.
  While the target is still launching a swarm (`Ship._swarm_left`), no flares unless the first
  missile arrives within 0.6 s (`_first_tti`).
- **Close-range personalities swarm in their band:** a range-loyal personality whose band ends inside
  `CLOSE_BAND_MAX` (8 km: the Brawler) counts being in its band as a swarm opening (it launched one
  swarm a fight).
- The Marksman lost both fights with Thin armour (112 Integrity): Thin / Thick were replaced by an
  armour thickness setting with per-personality leans (`modules.md`, "Armour thickness").

**Settled** (2026-12-18, user): the AI's battle competency is sufficient. Campaign difficulty
beyond the skill levels comes from a **bigger budget** for the AI to build its ships with (better
modules, gear and weapons as the campaign economy defines them), not from further play tuning.
The fight logs stay on for spotting regressions.

## Layers (every frame)
1. **Sensing:** range and direction to the target, relative velocity, own Integrity, the
   target's state (Integrity, main gun just fired, how long it has burned straight),
   threats (railgun charging at it, missiles homing on it).
2. **Intent**, re-chosen every `reaction_time` with hysteresis (`intent`, shown in `--log`):
   - **HOLD:** stay inside the pilot's range band `range_min`–`range_max`.
   - **PRESS:** the target is weak (Integrity < 35% or its spinal gun fired within the last ~2 s: cooldown > 1.5 s; was "reloading" until magazines went, 2026-12-09) and
     a roll against `aggression` succeeds: close to 70% of `range_min` for 6–10 s.
   - **BREAK:** own Integrity below `0.25 + 0.3·caution` and a roll against `caution`: open to
     `max(1.8·range_max, 18 km)` for 15 s, or until the target turns weak (glass cannon: fire
     from far away is easier to dodge; there is no APS to rebuild since 2026-12-06).
3. **Movement on relative velocity.** Wanted relative velocity = a closing speed toward the
   intent's range (`0.1/s` per metre outside it, capped at `max_closing`) and **zero sideways
   drift**, so a duel stays local instead of the pair drifting off together.
   - Errors below the burn threshold are flown with **RCS**, proportional (full RCS at 1 s worth
     of RCS acceleration), with the nose kept on the target.
   - Errors above `max(220, burn_threshold, 5 s of RCS)` m/s start a **turn-and-burn** with the
     main drive (burn within ~20° of the wanted direction), ending below `max(60, 1.5 s of RCS)`;
     afterwards an attack window of 2.5 s doubles the threshold. `burn_threshold` is per pilot:
     high for spinal snipers (550 m/s: the Mauler used to spend half the duel turned away
     burning, its railgun out of arc), low for brawlers (240).
   - **RCS jinks:** every `jink_interval` s, 0.6–1.2 s of sideways RCS at `jink_strength`.
   - **Dodges:** a railgun charging at it past 40%, or a homing missile inside 9 km, triggers
     (with `dodge_chance`) 1.3 s of full RCS sideways, on the side it already drifts; the main
     drive joins in if the nose already points roughly that way. 2 s cooldown.
   - Facing: the burn direction while manoeuvring, otherwise the target (the spinal weapon's lead
     for `face_target` pilots).
4. **Weapons** (`Ship.ai_fire_all` with per-pilot gates read by `WeaponMount.update_fire`):
   - fire only above `min_odds` (railgun: `railgun_min_odds`, ×0.6 while the target has burned
     in a straight line for 1.5 s, and **no new charge while the target accelerates sideways**
     faster than 12 m/s²: the lead assumes constant velocity and a slug takes ~1 s);
   - the aim point wanders over the target hull by `aim_error` metres per 10 km of range.

5. **Missiles and abilities** (2026-12-07, `abilities.md`): the missile launcher streams (salvo
   stacking was removed); `_use_abilities`: flares, coolant, overclock; **jammer** (if fitted) when a wave is close, and
   while it's on each missile dodge is a 2.8 s sideways main-drive burn (`_dodge_burn`); **interceptors** only when
   the unclaimed inbound wave inside 12 km is more than its APS can take (or when hurt, or a 15%
   gamble); **missile swarm** on an opening (the target's APS at 1 charge or less, interceptors
   nearly out, or flares on cooldown), never before a random first moment (6-20 s,
   rolled per battle) or into active flares, and after a random 25-45 s patience window anyway.
   (2026-12-07: it used to swarm within ~4 s of coming into range in nearly every battle; over
   six seeds the first swarm now came at 15-48 s and interceptors at 8-23 s.)

## Upgrade 2026-12-17 (user: "the AI lost almost every time against me"; "if it's receiving a lot of damage it just keeps doing what it's doing"; "I kited the AI on the edge of my railgun's range and it didn't try to close the gap")
- **Range from the loadouts** (`adaptive_range`, on for every pilot but the test kiter):
  `_dps_at(shooter, target, d)` estimates expected damage per second at range d from each
  weapon's damage, rate, spread, muzzle speed and the target's dodge (the hit-odds model of
  `WeaponMount`), missile streams at 35% getting through, charged shots x0.7 (warned dodges), PD
  guns x0.5. Its own guns count only where its odds gates would fire them; the target is assumed to
  fire at any odds, like a player. `_best_range(t, fear)` picks from 2-36 km the range maximising
  own dps - fear x target dps, with a small pull to the pilot band. **HOLD** flies to within 20%
  of it (fear 0.5 + caution), **PRESS** to the closer of 70% of `range_min` and its best attack
  range, **BREAK** to where the target hurts it least (fear 3; was simply ≥ 18 km, which against a
  long-range gun is where it gets shot).
- **Damage ledger** (`_update_ledger`, `_losing`): Integrity lost and dealt over the last 10 s; it
  is **losing the trade** when it has taken 12% of its max Integrity more than it dealt. Then, from
  HOLD: **OPEN** to its best range if that is farther (more than 3 km), otherwise **CLOSE** to half
  the distance (or its best range if closer): in a mirror match closer means better odds for every
  gun it has. CLOSE / OPEN last 8-12 s. While losing it also takes worse shots (rail and gun odds
  gates x0.5) instead of none.
- **Urgent moves**: CLOSE / OPEN, or more than 5 km off the goal: closing speed up to 1.8 x
  `max_closing`, main-drive burns from 220 m/s of error (not the pilot's threshold), Overburn.
- **Weaving approach** beyond 15 km (and 3 km past the goal): burns ~32° off the line to the
  target, switching sides every 1-2.2 s (`WEAVE_*`), so the main drive keeps it accelerating
  sideways and a constant-velocity lead misses; toward the target only below the wanted closing
  speed, away above 1.1x of it (it was arriving at 1.8 km/s). Inside 15 km it closes nose-on.
- **Gun window** (`_gun_window`): while its spinal gun is ready (within 0.3 s, in range, odds over
  the gate) or charging, it keeps the nose on the target, flying on thrusters, and only burns if the
  burn points at the target; burns, weaves and cranks happen while it reloads. Measured: the
  railgun was out of its 4° arc ~70% of a fight before, ~6-10% after. **This was the biggest win.**
  The window checks the odds gate as it stands *before* the settled-aim hold (`_rail_gate`;
  2026-12-19, the user's fight logs: the hold set the gate to 2.0 whenever the nose was off the
  target, so the window stayed shut, the nose never came back, and two fights went by without an
  AI railgun shot).
- Burns roughly at the target keep the nose on the gun's lead (`burn_at_target`), and RCS jinks
  continue during burns.
- **Railgun hold rule**: no new charge only while the target's sideways acceleration would carry it
  off the aim point during the slug's flight (`_side_drift` > 0.6 x its radius); was any sideways
  acceleration over 12 m/s², from when a slug took ~1 s (45 km/s now: 0.3-0.7 s). A burn the
  spinal gun already leads (steady for 1 s, `WeaponMount.leads_accel`, `weapons.md`) doesn't hold
  the charge (2026-12-19: a player holding a sideways burn was never shot at).
- **Dodges against the drift** (2026-12-19, fight logs: a Dancer's six railgun dodges all went the
  way it was already sliding, ~500 m/s each, built up 2.5-3 km/s sideways and carried it from 20 km
  out to 34 km): when its sideways velocity across the line of fire (relative to the shooter) is over
  `DODGE_DRIFT_CANCEL` (300 m/s), a railgun dodge goes against it (turn-burn, RCS and nose-burn
  styles; a nose burn that would add to it is replaced).
- **Kick against missiles** (`_kick_missiles`, every frame): Kick when a
  missile homing on it is 0.3 s out inside the 3 km lock-break range, once per missile with
  `dodge_chance`, keeping a Kick charge for railgun dodges unless the missile is heavy (40+ damage) or
  it is hurt.
- **Railgun dodges in time** (2026-12-17, user: "the ai doesnt dodge railgun shots in time"):
  - The Kick fired a hair *before* the shot, so the shooter's lead (constant velocity at the moment
    the slug leaves) took it in and the slug hit; it now kicks on seeing the slug
    (`_kick_rail_slugs`, every frame, once per slug on course within `RAIL_KICK_MISS` 150 m, with
    `dodge_chance`): 300 m/s, ~130 m off the aim point at 20 km.
  - Without a Kick charge the dodge was thrusters only (the gun window keeps the nose on the
    target): ~5 m in a slug's flight. Now, when the charge is seen and no Kick will be ready, it
    swings the nose ~55 deg off the line during the charge (`_rail_preturn`; a swing takes ~1 s,
    its own shot waits), so the dodge burns the main drive (Torch / Pulse / Vector; Cold-gas stays
    on thrusters).
  - Measured (Ace vs the autopilot's railgun, 4 seeds): 2 hits in 23 slugs, both inside 7 km where a
    slug arrives in ~0.15 s; before, about a quarter of the slugs hit.
  - **Earlier, and not fooled by feints** (same day, user, after the railgun's aim lag,
    `weapons.md`): the armed dodge starts `RAIL_DODGE_EARLY` 0.25 s before the shot (was 0.08 s),
    so the acceleration the lagged lead misses counts; and a charge let go without a shot (the
    shooter's mount stops charging with no reload started) drops the armed dodge and the nose swing.
- **Railgun feints** (`_rail_feint`, every frame; 2026-12-17, user): with the pilot's
  `feint_chance` (Ace 0.3, Versatile 0.15, others 0; skill, not rolled) a railgun charge is let go
  at 60-90% (`Ship.ai_cancel_charge` stops the mount's charge that step), baiting a dodge; the
  charge after a feint is always real. Decided once per charge, on the AI's own RNG.
- Spinal guns take the pilot's own odds gate without the 10% gun floor (`WeaponMount.AI_MIN_CONFIDENCE`,
  which stays for turrets against spraying), and `railgun_min_odds = 0` means fire at any odds, like
  a player on LMB (the test kiter).
- Measured, 12 seeds each, the Rival vs the autopilot: vs the **test kiter** (a nose-on railgun
  sniper firing at any odds, `--autopilot-pilot=test_kiter`, which reproduced the user's wins:
  5 of 6 against the old AI) the Rival won **2 / 12 before, 5 / 12 after**; vs the average pilot
  11 / 12 before, 11 / 12 after. The range picking, ledger and weaving alone did not move the
  12-seed numbers (2 / 12); the gun window did.

## Outmatched on Integrity (2026-12-19, user)
User: "if the ai sees that the player has a lot more integrity than them it would play more
passively and try to use its maneuverability to wear the player down over time instead of trying
to trade shots". Veteran and up (`adaptive_range`). `_outmatched(t)` is the target's current
Integrity over its own, mapped 0 at 1.3x to 1 at 2.5x (`OUTMATCH_RATIO`); it is recomputed all
the time, so the posture eases off as the gap closes. Scaled by it:
- **Range:** HOLD fights where the target hurts it least: the range score's fear rises by up to
  `OUTMATCH_FEAR` (2.5) on top of 0.5 + caution (`_best_range`). With its own odds gates on its
  side and the target's odds falling with range against a more agile ship, that is usually longer
  range against a slow, heavy target.
- **No trading:** no PRESS on the target's railgun reload, only once the target's Integrity is
  below its own; a lost trade moves it to that low-fear range instead of closing in; and it keeps
  its railgun odds gate (no x0.75 "take worse shots" when losing).
- **Range-loyal personalities** (Brawler, Marksman) may stand off up to 40% past the top of their
  band (`OUTMATCH_LOYAL_STRETCH`), without the urgent return or the losing-trade close-in.
- **Harder to hit:** jinks up to 60% stronger (capped at full) and 40% more often
  (`OUTMATCH_JINK`).
- Logged as the fight log's fifth AI column. Checked: compiles, replay and rewind tests match; an
  Ace Brawler against a Very thick Reinforced autopilot (417 Integrity; armour types removed since) held at 7-8 km (band
  2.4-5.8 km) instead of closing; an Ace Marksman won a 2-minute fight against it.

## Tactics (`PilotProfile.tactics`, 2026-12-07)
(2026-12-09: the railgun dodge and cranking now depend on the ship's **engine module**
(`ModuleDef.ai_dodge`, `docs/modules.md`): Torch cranks and burns along the nose as below, Vector
swings onto the dodge line and burns, Cold-gas jinks sideways on its thrusters; only Torch
cranks. APS was removed, so flare / interceptor thresholds use `PD_HANDLES` = 1.)
(2026-12-08: heat, the Jammer, Coolant and Overclock were removed; the AI's heat ceiling,
jammed-missile burn dodges, Jammer-aware missile holding and coolant / overclock use went with
them. Mentions below are history.)
User: "make the AI opponents as intelligent as possible, then dumb them down if needed". The
Rival got the **Ace** profile (above) and a tactics layer that plays to the actual rules. Each
piece is a dial for dumbing down later: `tactics` off returns to the older pilot; `dodge_chance`,
`reaction_time` and `aim_error` scale the rest.
- **Railgun dodge timed to the shot** (`_evaluate_threats_tactical`, `_start_rail_dodge`). A
  slug's lead assumes constant velocity, so only acceleration after the shot leaves the barrel
  moves the ship off the aim point. When an enemy railgun charges at it, the dodge is armed for
  just before the charge completes and lasts the slug's flight time + 0.35 s. If the nose points
  well off the line of fire it burns the main drive along the nose (tens of metres in a slug's
  flight); otherwise full RCS on a random side of the line.
- **Cranking** between its own railgun shots (more than 1.8 s to the next; was "while it reloads" until 2026-12-09) and the target carries a
  railgun: the nose sits ~55 degrees off the line of fire, so the main-drive dodge is ready;
  it swings back in time to charge its own shot.
- **Missiles**: no wasted RCS dodges (an unjammed missile never misses). With its own Jammer on
  it swings the nose across the nearest missile's line and burns, timed by time to impact.
- **Flares** when the missiles arriving within 3 s are more than APS can stop (a swarm gets the
  whole spread; flares only decoy what is in flight).
- **Missile discipline**: holds the launcher (`Ship.ai_hold_missiles`) while the target's Jammer
  is on. **Swarm** straight into spent flares (they can't decoy new launches), not into an
  active Jammer; a Jammer on cooldown counts as an opening.

Measured (12 seeds vs the `--autopilot` average pilot, 150 s cap): the Versatile Rival won 7/12;
the Ace won 10/12, and the autopilot's railgun went from 10/62 hits to 0/63 (every charge dodged)
while the Ace's own railgun went from 10/73 to 18/72. With tactical flare timing and 3-charge
flares added it won 12/12 (ending at 11-160 Integrity).

### Measuring the AI
`tools/duel_batch.sh` runs autopilot duels on seeds 1..SEEDS, JOBS at a time (defaults 12 and
6: ~2 min instead of ~10 sequentially), and prints result, duration and both ships' Integrity
per seed plus the autopilot's win count. Extra arguments go to the game, e.g.
`SEEDS=20 tools/duel_batch.sh --max-time=120`. Don't edit scripts while it runs: each duel
loads the code when it starts.

## Per-battle style (`PilotProfile.variance`, 2026-12-07)
User idea: a value that randomly changes a pilot's behaviour each battle, so a player can't learn
one fixed opponent. `variance` (0-100) re-rolls the pilot's **style** around its profile when
the battle starts (`PilotProfile.rolled`, called in `AIController._init` from the AI's own
seeded RNG, so a replay rolls the same pilot). At 100: range band x0.5-2, closing speed and
burn threshold x0.6-1.6, aggression and caution +-0.45, jink strength x0.4-1.6 and interval
x0.6-1.6, minimum hit odds x0.5-2; the swing scales down linearly with the
value. **Skill is never rolled** (reaction time, aim error, dodge chance, tactics), so the
difficulty stays put while the way it fights changes. The rolled style prints at battle start
(`[AI] RIVAL-1 (Ace, variance 50): range 4.1-8.9 km, ...`).

Measured at variance 50 (12 seeds, `tools/duel_batch.sh`): the Ace won 10/12 (12/12 without it),
the fights ending at 33-160 Integrity.

## Pilot profiles (history: replaced by skill levels and personalities, 2026-12-17)
| Pilot | Range | Character | Used by |
|---|---|---|---|
| **Ace** (2026-12-07) | 5–11 km (rolled) | **tactics on**, **variance 50**, aggression 0.7, caution 0.5, dodge 1.0, reaction 0.12 s, aim error 0 m, burn threshold 380 | the Rival |
| Versatile | 5–11 km | aggression 0.65, caution 0.5, dodge 0.7, reaction 0.3 s, aim error 6 m, burn threshold 380 | the Rival until 2026-12-07 (kept as a weaker option) |
| Average pilot | 4–9 km | middling everything: stands in for a player in tests | `--autopilot` |

(Brawler, sniper and missile-boat pilots were removed with the Kite / Mauler / Harrier on
2026-12-07.)

## Opponents (history: the Rival and Wildcard were removed 2026-12-17)
| Opponent | Hull | Loadout | Pilot |
|---|---|---|---|
| Rival | Harrow (160 Integrity, the player's model) | railgun, two autocannons (PD; ventral was flak until 2026-12-08), Missiles; cells by pilot (one interceptor rack + one swarm for its versatile pilot) + flares | Ace |
| **Wildcard** (2026-12-07) | Harrow | **random every battle**: a weapon for each hardpoint from whatever fits it (railgun only on the spinal), PD modes as those weapons default, a random ability per slot, repeats allowed (two swarms, two interceptor racks; `EnemyDef.randomized`, `roll_kit`) | Ace (style rolled too) |

The Wildcard's kit roll uses its own RNG seeded from the battle seed (`Battle._spawn_enemies`),
so a replay rolls the same kit; it prints at battle start (`[Battle] WILDCARD-1 kit: ...`).
User request: "keep the current preset enemy ship, but add a second option for a random enemy".
First batch (12 seeds vs the autopilot): won 10/12. Its two all-flak rolls won easily (117 and
149 Integrity left), more evidence that flak has no counterplay (see Tactics above).

One versatile opponent for now so combat can be balanced as a mirror match (2026-12-07). In 10
duels against the average-pilot autopilot: 5 wins, 5 losses, 13–68 s, decided by the railgun
(missiles rarely landed). Since missiles never miss and CIWS is the counter (2026-12-07): duels
13–24 s, about half the missiles get through, missiles decide fights. The missile dodge (above)
no longer saves a ship; it still breaks the railgun's lead.

## Debug autopilot
`--autopilot` flies the player's Harrow with the **average pilot** profile. Balance numbers in
`duels.md` come from duels against it (`--duel=<id> --autopilot`).

## Charge pool budget (2026-12-23, user; `abilities.md` "Charge pool")
All gear draws from one pool per ship. The AI's gear decisions read it: "a Kick left" is the pool
holding a Kick's cost, "two Kicks" twice it (spare backward Kicks, Kicks against single missiles),
"the last flare" one flare's cost, the plating's "spare charge" twice its cost, a target's
interceptors "nearly out" under two launches' cost (a swarm opening), and a target's Swarm "ready
soon" its pool plus `SWARM_SOON` s of recharge covering the Swarm's cost (`_target_kick` counts
whole Kicks in the target's pool). Swarm and Engine Overburn only go if they leave
`POOL_RESERVE` (4, following Flares' cost; 2, then 3, earlier the same day) for a Flares or a Kick, unless hurt (Overburn) (`_can_spend`). Kits don't
repeat a gear while another option is left (`Personality.roll_kit`): a second copy adds nothing
with one pool. Not tuned or measured.

## Gear kit with open slots (2026-12-23, user; `abilities.md` "Open gear slots")
`Personality.gear_weights` is now gear id -> weight (`flat_gear_weights` also reads the old category
form), rolled once per gear slot without repeats (`Personality.roll_kit`). The weights were converted
so each old category keeps its old share of the 4 slots (Cells 2, Countermeasures 1, Boosters 1; a
plain sum made kits booster-heavy: a Brawler rolled Overburn, Thruster Overburn and Kick and no
Swarm). Safe kits (Elite, Ace) still get a railgun dodge (Kick or Thruster Overburn by the
personality's weights) and Interceptors, each replacing a rolled gear from the end of the list. Not
tuned.

## Reactive Plating and the Pulse Laser removed (2026-12-23, user; `abilities.md`)
Reactive Plating and its AI rules (arming against heavy missiles or waves, `_plating_spare`,
`PLATING_WAVE`, `SWARM_SOON`) were removed with it. For a day the armed railgun dodge armed the
Pulse Laser instead of Thruster Overburn when fitted; the laser was removed too, so the dodge
requests Thruster Overburn as before. The personalities' plating (then laser) weights were dropped.
The plating notes above are history.

## Run opponents (2026-12-23, `run.md`)
An opponent entry may carry `"gear": N`: its rolled gear is cut to the first N
(`Battle._spawn_enemies`). Runs use 2-4 by region (`SolarMap.REGIONS`; by chart column until 2026-12-24); the kit roll itself is unchanged.
