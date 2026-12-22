# Vision

A roguelike about hard sci-fi ship combat in our own solar system, near future.
References for tone and physics: The Expanse, SAD: Frontier, Children of a Dead Earth,
Lunar War, Savages, Nebulous: Fleet Command. Reference for **pace and feel**: Armored Core.

## Pillars
1. **Preparation wins fights.** The player outfits the ship before battle; in battle they use
   what they brought. Refits happen at stations, not mid-fight.
2. **You fly, the computer shoots.** The player does not aim weapons. They control the ship's
   position, orientation, *when* each weapon group fires, abilities, and *where on the target*
   the targeting computer aims. The job is to build the perfect firing situation.
3. **Real physics, compressed scale.** Inertia, a nose-only main drive (unlimited propellant in battle since 2026-12-07),
   heat, projectile travel time and missile fuel are all real. Distances and engagement
   times are compressed so fights stay fast.
4. **Glass cannon** (2026-12-06, replaced "two health layers"). Ships are fragile and weapons
   powerful; defense is not being there, not being detected or locked, and not being hit
   (evasion, point defense). APS was removed (`glass_cannon.md`).
5. **Every option changes a rule** (2026-12-22, user: equipment "as different from each other as
   the pulse drive is"). A loadout pick changes *how* the ship plays (how it moves, when it
   recharges, what it can do), not just how much: the Pulse drive is the benchmark. Plain stat
   changes ride along as the cost or bonus of a rule, never as the whole option. The one exception
   is armour thickness, a deliberate trade-off slider. Details: `modules.md` "Rules for a module".

## Game layers
1. **Battles** — 3D, real-time. *Built (vertical slice).*
2. **Map** — 2D hybrid orbital chart between battles. *Direction locked, not built* (`map.md`).
3. **Meta progression** — unlock ships, weapons, modifiers, ascension-style difficulty tiers.
   *Not designed in detail yet.*

## Decisions log
Answers from the design discussion of 2026-12-05. Add new rows when decisions are made.

| # | Topic | Decision |
|---|---|---|
| 1 | Project | Godot 4.7, GDScript, repo `Acceces/Mirrorline` (`Acceces/TestHardScifi` until 2026-12-18); the game is **Mirrorline** since 2026-12-18 (`lore.md`) |
| 3 | Dimension | 3D battles, 2D map |
| 4 | Controls | Camera always locked on the target. Final 2026-12-05: Shift = main drive along the nose, Space = next target (moved to T on 2026-12-06; Space = match velocity), middle mouse = nose-tracking toggle. Removed: quick boost, flight assist, roll, Tab Update 2026-12-06: RCS removed, then re-enabled the same day on W/A/S/D/E/Q (E up, Q down) at ~10% of the main drive. |
| A | 3D movement | Full 3D movement, directions relative to the line to the target |
| B | Orientation | Mouse steers the nose freely; middle mouse toggles nose tracking (railgun lead). Facing matters for spinal arcs and turret arcs |
| C | Multi-target | T cycles the single locked target (Space until 2026-12-06); all weapons engage it |
| D | Camera | Expanse-style: distant telephoto camera, stars + dust give speed cues |
| E/F | Targeting window | Telescope PiP of the target. Hold **Alt**: mouse movement moves the aim marker *as if it were the mouse*. Keys 1-5 = aim presets |
| G | Hit locations | For now aim point only changes where shots go; no armour zones or subsystems yet |
| H | Firing | Hold group key to fire; per-group fire-at-will toggle; dispersion grows with range; enemies jink |
| 5 | Physics | Full inertia. No flight assist (removed 2026-12-05) |
| 6 | Scale | Compressed distances, real behaviours |
| 7 | APS meaning | Active Protection System — hard-kill interceptors like modern tanks **Superseded 2026-12-06: APS removed (glass cannon, `glass_cannon.md`).** |
| 8 | APS regen | Regenerates mid-battle by draining **APS Reserve**; when Reserve is empty, no more regen **Superseded 2026-12-06: APS removed (glass cannon, `glass_cannon.md`).** |
| 10 | Persistence | APS refills between battles; **APS Reserve does not** (refill at stations/events, large storage); Integrity persists, repaired at stations/events |
| I | APS model | Hybrid: APS really engages each incoming round with a per-type intercept chance; each attempt costs APS; leaks hit Integrity **Superseded 2026-12-06: APS removed (glass cannon, `glass_cannon.md`).** |
| J | Lasers | Cannot be intercepted; low DPS, falloff, heat |
| L | Enemies | Use the same APS rules **Superseded 2026-12-06: APS removed (glass cannon, `glass_cannon.md`).** |
| 9 | Penetration | Expressed through intercept chance per round type (railgun ~5%) |
| 11 | System damage | Planned, not in the first build |
| 12 | Retreat | ~~Burning out of the fight retreats~~ Removed 2026-12-06 (user request): there is no disengage; a battle ends in victory, defeat or abort |
| 13 | Resources | Heat (propellant unlimited in battle since 2026-12-07), magazines with reload, finite missiles per battle |
| 14 | Map fuel | No run-level propellant for now |
| 15 | Slots | Hardpoints by size S / M / L / XL (2026-12-06): weapons fit their size or larger, missiles fit any and scale with it. Mount type (spinal / turret / launcher) is geometry only. Modules + one utility slot not built |
| 16 | Refit | Only at stations **Superseded 2026-12-17 (FS): sortie ships are refitted and repaired on the flagship (takes time); the flagship is repaired and resupplied at stations and events.** |
| 17 | Roster | Railgun, guided missiles, laser, flak, autocannon (+ interceptor missiles for PD) |
| M | PD | Flak, interceptor missiles and (since 2026-12-06) the autocannon have a PD mode that targets incoming missiles |
| 18 | Aiming | Targeting computer guides weapons; player picks the aim point in the telescope window |
| 19 | Battles | Mix of squads, rival duels, capital bosses |
| 20 | Objectives | Destroy-all first |
| 21 | Arena | Empty, no boundary yet |
| 22/23 | Allies/pause | No wingmen, no tactical pause **22 superseded 2026-12-17 (FS): a flagship with sortie ships; fights stay one-on-one duels, fought one after another.** No tactical pause stands. |
| 24 | Map style | **Option 3 locked**: hybrid orbital chart (`map.md`) |
| 29 | Saves | Autosave at map nodes, no save-scumming (what ends a run is **open** since 2026-12-17, FS) |
| 31/32 | Meta | Mostly breadth unlocks; ascension-style difficulty tiers: yes |
| 33-35 | Presentation | Basic primitive models, silent, keyboard + mouse |
| 36 | Data | Godot Resources (`.tres`) |
| 37/O | First milestone | Combat layer only: 1 player hull, 3 enemy types |
| WG | Weapon groups | Customizable groups, mounts in several groups, hold/toggle, fire at will (hit odds), salvo/ripple, names; edited in loadout and pause; utilities will join groups later. Revised: start with ONE group, add up to 6; keys belong to groups and are unbound by default (`weapon_groups.md`) |
| SK | Skirmish menu | Starts as a blank slate: no weapons, one empty unbound group, no enemies. A newly fitted weapon in no group joins the first group |
| AT | Armour thickness | 2026-12-18 (user): Thin and Thick armour replaced by a 5-step thickness setting for any armour type: thicker armour scales Integrity (x0.6 to x1.6; a damage multiplier at first, the same day), scales how strongly the type works (strength and weakness) and costs thrust and turning; extreme builds allowed, no mass system, no visible change; AI leans by personality, Elite / Ace avoid the extremes (`modules.md`) |
| AIL | AI competency settled | 2026-12-18 (user): the AI's battle competency is sufficient after the fight-log tuning rounds; further difficulty in the campaign comes from giving the AI a bigger budget to build its ships with, not from smarter play (`ai.md`, `map.md`) |
| AR | Armour types kept, reworked | 2026-12-19 (user): types stay (they matter once the campaign brings weapon variety); Whipple Shield now counters missiles (x0.5, railgun x1.3; was autocannon x0.4, railgun x1.35, a trap when railgun damage dominates); Standard (no effect of its own) became **Reinforced**: Integrity x1.35 for thrust and turn acceleration x0.8 and turn rate x0.88, all scaled by thickness like any type; Ablative unchanged (`modules.md`) |
| RB | Railgun leads steady burns | 2026-12-19 (user: "Fix both", after fight logs where the AI never fired its railgun): a charged gun leads the target's acceleration once a burn has held steady for 1 s, for both sides, so holding a sideways burn no longer protects a ship from the railgun; dodges and jinks are fresh and still beat the lead (`weapons.md`, `ai.md`) |
| OM | AI plays passive when outmatched | 2026-12-19 (user): Veteran and up read Integrity: the more the target has over its own (1.3x to 2.5x), the more it fights at the range where the target hurts it least, stops trading shots (no pressing on reloads, no closing in when losing, no worse railgun shots), jinks harder, and lets range-loyal personalities stand off past their band (`ai.md`) |
| AX | Armour types removed | 2026-12-19 (user: "remove armor types for now"; supersedes AR the same day): Reinforced, Whipple Shield and Ablative gone with the armour slot; armour is the 5-step thickness setting only (Integrity against agility); types may come back with weapon variety in the campaign (`modules.md`) |
| CT | Card corner ticks | 2026-12-19 (user, picked from six mock-ups): UI cards show their type colour as L-bracket ticks on the two left corners instead of a 3 px stripe down the left edge; then (same day, user) the gap between the ticks filled, making a 2 px "[" bracket (`ui_style.md`) |
| SL | Sails on flagships | 2026-12-20 (user): mostly only flagships carry mirror sails; combat ships (sortie craft like the Harrow) have none, travel between regions with their flagship and fight on their own drives (`lore.md`, `map.md`) |
| PL | Pilots at high g | 2026-12-20 (user): pilots are aboard and at risk in combat; they survive 40-80 g with tempered bodies (rebuilt for g, damage accumulates) flown in tanks (liquid breathing), the two combined (first written as alternatives, same day); why combat is high-g is still open (`lore.md`). **Revised 2026-12-21 (user): the means differ from faction to faction**; tempered bodies in tanks is one faction's method among several |
| CR | Small seated crews | 2026-12-20 (user): combat ships have 1-20 crew depending on type, all in their seats through a fight; no mechanic may imply crew moving about mid-combat, so Repair Crews became **Repair Drones** (same mechanic, drones built into the hull) and Emergency Patch is automatic (`lore.md`, `modules.md`) |
| FB | Fly-by sounds | 2026-12-20 (user): close passes and near misses get sounds, framed as sensor feedback (no air in space): a low drone pitched by closing speed with a whump at closest approach, (`audio.md`); near-miss sounds for slugs and missiles were tried the same day and removed (user: fly-bys only) |
| LC | Lore core and notes | 2026-12-20 (user, worried about lore edge cases): `lore.md` restructured into a one-page Core of five Canon pillars plus Notes tagged Canon / Tentative / Open; rules of thumb: settle only what the game shows, only Core contradictions matter, the setting carries ambiguity, numbers stay out of public text (`lore.md`) |
| SF | Small fights, duels as one encounter | 2026-12-20 (user: the duel custom was falling apart with reinforcements and pirates): fights are small because combat pilots and hulls are scarce (one or two ships at a time, reinforcements one after another); champion duels are one encounter type with rules (terms, witnesses, no reinforcements; breaking them costs standing), while raids, pirates and ambushes have no rules. Replaces "the duel custom is why every fight is a duel" (DC) (`lore.md`) |
| CO | Core module | 2026-12-20 (user): a Core slot whose options change a rule of the whole ship (like Deep Rock Galactic overclocks), named by behaviour: Standard, Capacitor (Reserve at first; starts charged, drains), Split (recharge slow while burning, fast while coasting), Surge (coasting builds a stronger next burn), Volatile (more power, scrams when hit at low Integrity); the power source stays a mystery in the lore (sealed cores) (`modules.md`, `lore.md`) |
| CW | Combat mode wears the ship | 2026-12-20 (user): the stresses of combat (core, engine, g forces, impacts) wear the ship and crew down heavily, so combat ships don't fly combat burns to travel: they would arrive at the fight already worn; answers the open question "why combat drives aren't used for travel" (`lore.md`) |
| MX | Multipliers in UI text | 2026-12-20 (user: easier to read): tooltips and UI text state changes as multipliers (1.3x, 0.7x, 2x) instead of percentages; shares such as Integrity thresholds keep percentages (`ui_style.md`) |
| GU | Accelerations in g | 2026-12-20 (user, chose g over m/s²): player-facing accelerations show in g (Harrow main drive 55 g, RCS 5.5 g); the lore now explains crews surviving high g, so the number is part of the setting rather than hidden; speeds stay in m/s (`ui_style.md`) |
| ER | A rule per engine and rack | 2026-12-22 (user: "as different from each other as the pulse drive is"; made the standing equipment philosophy, pillar 5, the same day): Torch spools up (0.5x -> 1.5x over 2 s of burning), Vector gimbals its main drive up to 45° with the movement keys (removed the same day, VX), Cold-gas has no main drive (RCS in every direction, 12 G; reverted the same day, CG); charge racks Shared (one pool of 8 for all charge gear) and Cycle (no trickle, all back 10 s after the last use) replace Large and Quick (`modules.md`) |
| VX | Vector removed | 2026-12-22 (user): the Vector engine is removed; its gimballed sideways burns overlapped Cold-gas's sideways RCS (two flavours of one idea, against pillar 5). Engines are Torch, Cold-gas and Pulse (`modules.md`) |
| CG | Cold-gas main drive back | 2026-12-22 (user): Cold-gas gets its weak main drive back (x0.7, then x0.5 the same day; RCS x3.4, as before the RCS-only rule) (`modules.md`) |
| CS | Core set replaced | 2026-12-22 (user): cores are Standard, Feedback and Surge; Feedback gives gear charges for damage dealt (it took Glass's rule the same day, without Glass's 0.5x Integrity; Glass removed "for now"; at first it counted damage taken); Capacitor, Split and Volatile removed. Torch: spool-up over 5 s, no RCS bonus, its sound follows its thrust (`modules.md`) |
| GL | Glass: untouched | 2026-12-22 (user): Glass returns with a rule instead of plain buffs: Integrity x0.5, and thrust, RCS and recharge x1.5 while Integrity is full; the first damage turns the bonus off until Integrity is full again (`modules.md`) |
| PR | Propellant, ammo & thrust | propellant unlimited in battle permanently (2026-12-07; the budget and switch were removed); ammo reserves unlimited for now (`WeaponMount.UNLIMITED_AMMO`, magazines still reload); main drives 9x the original (Harrow 540 m/s²) |
| SP | Projectile speed | 2026-12-06: guns 3x muzzle speed, missiles 9x acceleration (shorter burns), AI speeds 3x, APS envelopes 3x, to match the 9x drives |
| LOG | Fight logs | 2026-12-17 (user: analyse the games played to tune the AI against the strategies it loses to): every battle the player flies writes a log (0.1 s samples of both ships, shots, hits, gear, the AI's intent) and its replay to the user folder; `tools/fight_report.py` summarises them and draws each fight (`fight_log.md`); first use the same day: the AI barely shot back against high-speed passes, so its defensive nose swings were cut back and it shoots through passes (`ai.md`) |
| XR | Hidden enemy silhouette | 2026-12-17 (user): an enemy ship hidden behind an object (such as the player's ship) shows its silhouette through it, in red (`visual_style.md`) |
| EX | Explosion look | 2026-12-17 (user): ship deaths get a chain reaction of pops before the blast, a sharper blast (small short flashes, strong flare, a ring of glints), wreck chunks glowing only at their torn ends, and venting jets; then chunks torn along jagged surfaces instead of split between whole parts (`ships.md`, `visual_style.md`) |
| SD | Ship destroyed moment | 2026-12-17 (user picked options 1 and 2): a kill pulls the camera back to frame the wreck; the player's death cuts to black (static, "SIGNAL LOST", muffled sound); the end panel waits until the moment has played (`hud.md`, `camera.md`) |
| GQ | Gear charges in quick succession | 2026-12-17 (user): 0.15 s between charges of interceptors, flares and Kick (was 0.3 / 1 / 1 s), presses during the gap buffered for 0.4 s; recharges unchanged (`abilities.md`) |
| GB | Kick alternatives | 2026-12-17 (user): Thruster Overburn (RCS thrusters x6 for 1.5 s, 4 charges at one per 8 s: a dodge before every shot, where Kick is two perfect dodges after it; x5 with 2 per 20 s at first, which made it strictly worse than Kick) and Reactive Plating (takes 70% off every hit for 3 s, up to 60 damage absorbed, since 2026-12-18; at first only the next heavy hit, which left plating kits defenceless against swarms); Overburn renamed Engine Overburn; a Spoofer (EW against the firing solution) rejected as a low-skill option a competent player would rarely use (`abilities.md`) |
| ML | Mirrorline | 2026-12-18 (user): "mirrorline" is the in-world word for a network's beam onto a ship's sail, and **Mirrorline** is the game's working title (`lore.md`) |
| SK | Safe kits for top skills | 2026-12-18 (user): Elite and Ace always fit a railgun dodge (Kick or Thruster Overburn) and an Interceptors rack; personality still shapes the rest, lower skills stay random (`ai.md`) |
| RG | Combat range | Stretched 5x (2026-12-06): fights at ~3–20 km, spawn 25–32 km, railgun 35 km, missiles 45 km; muzzle speeds unchanged so long shots take seconds; AI skips hopeless shots |
| VS | 3D look | Match *The Lunar War* teaser (YouTube LEpm1_j1dYM, weapon effects 1:02–1:25): near-monochrome hard-lit grade, hair-thin tracers, dim red lasers, fragment glint clouds, short engine glows (`visual_style.md`) |
| DU | Encounter format | 2026-12-06: **one-on-one duels** — a gauntlet of duels with occasional exceptions (drones, escort, missile platform); opponents are peer hulls + pilot profiles; duel AI gets RCS dodging, range control, weapon discipline and reads the player; duels last 60–120 s. Plan: `duels.md` |
| GC | Defense model | 2026-12-06: **glass cannon** — fragile hulls (Harrow 160), powerful weapons, APS removed; defense = avoidance, speed, point defense (survivability onion: don't be there / detected / acquired / hit). Next: signature + lock. `glass_cannon.md` |
| UI | Interface style | "Field Console" style from Riven Meridian, Quantico font (`ui_style.md`), adopted 2026-12-05 |
| AC | Ability categories | 2026-12-09 (user): ability slots by category, counted per hull (Harrow: 2 **Cells**: interceptors / swarm, repeats allowed; 1 **Countermeasures**: flares only for now, more planned); future hulls differ and the campaign sells slots; AI cell mix by pilot (`abilities.md`) |
| HT | Hardpoint types | 2026-12-09 (user): the hardpoint type decides what fits (spinal: spinal weapons, turret: turret weapons, cells: missiles), replacing the size rule; labels show the type (`weapons.md`) |
| MG | Magazines and ammo | 2026-12-09 (user): **removed**; weapons are limited only by their fire interval (`weapons.md`). Tooltips trimmed to the decision-relevant gist (no mechanism tails, duplicated numbers or trivia) |
| PP | Post-processing | 2026-12-09 (user): skirmish in empty space uses the **Baseline** preset; later each battle environment (near the Sun, Jupiter, Earth...) gets its own location-dependent grade (Jupiter orange, Earth blue; `visual_style.md`, `map.md`) |
| LO | Lore | 2026-12-09 (user): the Swarm, a Dyson swarm of hundreds of independent beaming networks (thousands until 2026-12-20, user) (no shared standards, slot disputes, patchwork Sun, derelict networks with salvagers); started by private corporations, then governments, which kick-started colonisation; beaming is always a service; ships carry mirror sails and transfer at 1g (`lore.md`) |
| AI | AI in the setting | 2026-12-09 (user): an AI breakthrough around 2040-42 (**the Cascade** since 2026-12-20, user; was "AGI", abstracted, then briefly "the Leap"; named for the overproduction and debris it set off around the factories and in the swarm's orbits) made autonomous self-expanding factories and network coordination possible; bounded by light delay (each network has its own local mind), ownership and cost (`lore.md`) |
| RM | Rogue minds | 2026-12-09 (user): a scattered faction of feral derelict-network intelligences (independent, morally grey, uncrewed high-g ships and drones); ships fly with narrow AI and human crews; the world is decentralised, no treaties (`lore.md`) |
| DC | Decentralisation | 2026-12-13 (user): disputes settled by formal champion duels (the in-world reason fights are duels; **superseded 2026-12-20 (SF)**: scarcity keeps fights small, duels are one encounter type); law ends at the hull, blacklists per network; information slow and local; protection private (escorts, mercenaries, insurers and their hunters); many small factions generated per run (`lore.md`) |
| BC | Beam credits | 2026-12-13 (user): one currency per faction, non-transferable (a quota on the ship's beacon registration); credits spent, standing (lifetime earned) unlocks tiers; stealing by raids, beam theft or duels; barter as the universal fallback (`lore.md`, `map.md`) |
| SB | Run structure | 2026-12-13 (user): the middle path, a **sandbox inside each run** (open, systemic, generated factions, contracts, duels, raids); **long runs** (several hours); **permadeath** and **one ship** kept; meta progression between runs (`map.md`) |
| FS | Flagship campaign | 2026-12-17 (user): the player commands a flagship on the map that sends sortie ships (one named pilot each) to points of interest; the flagship moves between regions by beamed transfer, sorties take time and several can go out at once; fights are duels one after another (spare ships as extra lives), enemies bring visible reserves by location and difficulty; a lost ship loses its hull, modules, gear and pilot (no wreck recovery); pilots are named, can die, grow through perks on ship systems (never aim or dodging); the flagship can be attacked (raids, a hunter fleet as the clock, defence battles, flagship-vs-flagship bosses); upgrades are per run, meta progression unlocks starting flagships; what ends a run is open (`map.md`) |
| MG | Module groups | 2026-12-15 (user): Harrow gets one **fire control** slot (removed the same day, see MV) (Standard, Aggressive (was Predictive), Precise (was Conservative), Salvo; PD Priority removed the same day) and one **armour** slot (Standard (was Plating; Reinforced since 2026-12-19, see AR), Whipple Shield, Ablative with later hits above normal, Thin, Thick (mirror of Thin) added the same day); sensors put off (`modules.md`) |
| MV | Modules must be visible in play | 2026-12-15 (user): a module group only goes in if the player can see or feel it working in a fight within seconds. Fire control removed (too abstract; its Salvo duplicated Missile Swarm), sensors rejected; engines and armour stay (`modules.md`) |
| MS | Same modules on every ship | 2026-12-15 (user): every ship has the same module groups and slot counts (`ModuleDef.SLOTS`); only hardpoints, cells and countermeasures differ per hull. Damage control and charge rack added; no Frame group, no weapon-tied modules (`modules.md`) |
| HB | Hull baseline | 2026-12-15 (user): each hull has its own baseline stats and modules only multiply them (engines were absolute overrides, so Torch read as the default). Harrow baseline 400 / 50 m/s², 100°/s, 200°/s²; the engine multipliers keep the Harrow's numbers (`modules.md`) |
| GR | Abilities called gear | 2026-12-15 (user): the player-facing word for abilities is **gear** ("Gear 1-3", "charge gear"); code and docs keep "ability" (`abilities.md`) |
| BO | Boosters gear | 2026-12-15 (user): a third gear category, one slot on key 4 (Kick, Retro, Overburn; Kick default). No deployables (mines, floating plates): the fight is too fast and wide. 2026-12-17 (user): Kick and Retro also break the lock of missiles homing on the ship within 3 km (`abilities.md`). Same day (user): **Retro removed**; a Kick away from the target covers it, and the AI's braking uses a backward Kick |
| DC | Repair Crews by default | 2026-12-15 (user): damage control has no Standard option; Repair Crews is the default, so every ship fits a real damage control module. Neither damage control module costs Integrity any more (no None option: a cost only made sense next to Standard); they differ only in what they do (`modules.md`) |
| W2 | Second weapon per hardpoint type | 2026-12-17 (user): coilgun (spinal, unannounced 3-round bursts on LMB), cannon (turret, heavy shells, no PD), torpedo (cells, one armoured heavy missile); campaign work after this. Same day (user): the torpedo became cells gear, the coilgun a close-range spread gun, then accurate out to 15 km (25 km/s, 0.05°), the cannon a pressure gun that fires at railgun range whatever the odds (`weapons.md`, `abilities.md`); **all three removed the same day** (user: "remove the 3 new weapons") |
| AI2 | AI upgrade | 2026-12-17 (user: it lost almost every time; it ignored heavy damage and never chased a kiter): range picked from both loadouts, a damage ledger that changes range when losing, weaving long approaches, a gun window that keeps the nose on while the spinal gun is ready, Kick against missiles; same day (user: it didn't dodge railgun shots in time): Kick on the slug leaving the barrel, not before it, and the nose swung off the line during the charge when no Kick is ready (`ai.md`) |
| RL | Railgun aim lag | 2026-12-17 (user: the aim correction was so good a dodge before the shot did nothing): the railgun leads on a lagged estimate of the target's velocity (0.4 s, halved to 0.2 s the same day, user), so dodges before the shot matter (`weapons.md`); the AI then got railgun feints and dodges that start 0.25 s before the shot and ignore a let-go charge (`ai.md`) |
| SP | AI skill and personality | 2026-12-17 (user): opponents are a skill level (competence: reactions, aim, dodging, tactics, reading the fight, feints; 5 levels) plus a personality (fighting style: Brawler, Marksman, Dancer, Bulwark) that assembles a matching kit with some randomness each battle; the skirmish picks both (each with Random); replaced the Rival and Wildcard; a fifth personality, the Jouster (the user's own style: high-speed passes), the same day (`ai.md`) |
| FL | Soft flashes | 2026-12-15 (user: explosions looked like big orange spheres): every flash is a soft camera-facing glow with a small hot core instead of a glowing sphere; explosion fireballs shorter (`visual_style.md`) |
| DF | Defaults first | 2026-12-23 (user): every loadout list in the menu starts with the standard or default option (`ModuleDef.DEFAULTS`), the rest by name (`modules.md`, `skirmish.md`) |
