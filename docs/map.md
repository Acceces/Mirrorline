# Map layer — direction (not built)

**Decision (2026-12-05): option 3, hybrid orbital chart, locked in for now.**

## Concept
Each sector is a 2D chart of a real system (for example the asteroid belt → Jovian moons →
Saturn system). Locations sit on it: stations, derelicts, anomalies, enemy patrols, quest
givers, the sector boss. The player can fly to **any** location, but every transfer costs
**time** and **propellant/delta-v** based on the orbital distance, and a **clock** advances:
a pursuing fleet, an advancing war front, or a deadline. That gives sandbox freedom
(routes, detours, quests spanning several locations) while the clock keeps runs short and
makes every refit or resupply detour a real cost.

## Run structure: a sandbox inside each run (decision, user 2026-12-13)
A middle path between a roguelike and a Starsector-style sandbox:
- **Each run is a small, open, systemic world**: no fixed path, generated factions with their own
  ledgers (`lore.md`: per-faction beam credits and standing), contracts, duels, raids, heists,
  barter. The player goes where they like.
- **Long runs**: several hours each, not short sprints.
- ~~**Permadeath stays**: a run ends when the ship is lost~~ (no reloading still holds, decision
  29). **Open since 2026-12-17** (flagship, below): what ends a run (the flagship destroyed; running
  out of ships and pilots too?). Meta progression carries over between runs (decisions 31/32).
- ~~**One ship**: no fleet, no wingmen (decision 22)~~ **Superseded 2026-12-17**: a flagship and
  its sortie ships (below). Combat stays one-on-one duels, fought one after another.
- A run can have a big goal (intro and ending still to be chosen; candidates were "Stranded",
  "The Champion" and "The Launch"), and may continue after it for players who want to keep going.
- Open: the **clock** was meant to keep runs short; with long sandbox runs it should become
  softer, escalating pressure (e.g. hunters closing in, a war front moving) rather than a hard
  deadline.

## Flagship and sorties (decision, user 2026-12-17)
The player commands a **flagship** on the map. At points of interest it sends **sortie ships**
(Harrow-type craft, each with one named pilot) to investigate, fight and salvage. Long-term
progression within a run comes from flagship upgrades; losing a fight costs a ship and its pilot,
not the run.

**Map movement (option 1 of 3, user).** The flagship moves between **regions** (a moon system,
a belt cluster, a station hub) by beamed transfer (`lore.md`), which costs time and credits.
Inside a region the points of interest are within sortie range. Each **sortie takes time** on
the clock; several can be out at once, up to the hangar size and the pilots available, and each
resolves on its own (a fight or an event). While ships are out, the flagship is less defended.
(Rejected: continuous drift on the orbital chart, harder to read and balance; a plain node graph,
too little sandbox.)

**Fights.** Still **one-on-one duels, fought one after another**: when the player's ship is lost,
the next one launches (extra lives), so combat balance and the duel AI stay valid. **Enemies bring
reserves too**, more by location and difficulty, and the player **can see the enemy reserves**
before deciding to engage or avoid a fight.

**Losses.** A lost ship is gone with its **hull, modules, gear and pilot**. Wrecks are not
recovered after a won fight (may change for balance). Only pilots are simulated, one per ship;
no crews.

**Pilots (user agreed 2026-12-17).** Named people who can die. The player flies the ship, so a
pilot never improves aim or dodging (that would replace the player's skill); pilots affect what
the player doesn't control:
- **Perks on ship systems:** turret gunnery (point defense and autocannon hit odds), a faster
  railgun charge, an extra gear charge, quicker damage control, a shorter gap between gear uses.
  Small numbers: a fresh rookie stays viable in the player's hands.
- **Growth through survival:** experience per fight survived, a new perk per rank, so a veteran
  is a real loss and the player chooses who flies the risky sorties.
- **Traits** (later): small quirks with a trade-off.
- **Recruited** at stations and through events, each with a name and a line of background.

**The flagship can be attacked (recommendation adopted, user):**
- **Everyday pressure on the map:** ambushes in beam corridors, raids and pirates are a choice
  between intercepting with sortie ships (duels) and taking the hit: flagship Integrity or a
  damaged upgrade (hangar, fabricator), kept until repaired at a station.
- **The chase as the clock:** a hunter fleet follows the flagship's trail; the longer it lingers,
  the closer the hunters get. When they catch it, a **defence battle**.
- **Defence battles** (when caught, and at some locations): the flagship is in the fight as a big,
  slow, AI-flown hull (its own Integrity, point defense, perhaps a spinal gun) a few kilometres
  behind the frontline; the player still fights duels one after another, enemy duellists and
  missiles go for the flagship, and once the player's ships are gone it is exposed.
- **Sector boss:** flagship against flagship. The big ships trade long-range fire (abstracted or
  in the background) while duels decide it: each duel won knocks out one of the enemy flagship's
  systems (point defense, drive, main gun), each one lost costs one of the player's.

**Progression.** Flagship **upgrades are unique to each run** (hangar size, repair bay,
fabrication, sensors, beam rig, ...). Meta progression **unlocks different starting flagships**
with different kinds and amounts of upgrades.

**Open:** what ends a run (decision 29); upgrade list and costs; how long sorties, refits and
repairs take; the hunter fleet's speed; how reserves scale with location and difficulty.

## Already decided pieces that live here
- ~~Refits only at stations (decision 16)~~ **Since 2026-12-17**: sortie ships are refitted and
  repaired **on the flagship**, which takes time; the **flagship** is repaired and resupplied at
  stations and through events (below).
- Integrity is repaired at stations/events (decision 10; APS and its reserve were removed 2026-12-06);
  for sortie ships on the flagship since 2026-12-17.
- Battles: mix of squads, rival duels, capital-ship bosses (decision 19).
- Location types to start with: combat, elite/rival, event, station (shop + repair),
  derelict (salvage), anomaly, boss (decision 25).
- Text events with choices, some gated by equipment (decision 27).
- Autosave at locations; no reloading after death (decision 29).
- No run-level fuel resource for now (decision 14) — note this conflicts slightly with
  "transfers cost propellant"; resolve when designing the map (open question in `roadmap.md`).

## Open questions
- Exactly what the clock is, and what happens when it runs out.
- Whether transfer cost uses real orbital mechanics (Hohmann-ish windows) or a simplified distance cost.
- ~~Run length target~~: long, several hours (2026-12-13).

## Battle environments (idea, user 2026-12-09)
Locations will put fights in different surroundings: close to the Sun, around Jupiter, around
Earth, empty space, and so on. Each environment brings its own **post-processing grade**, so the
place reads at a glance: Jupiter orange, Earth blue, near the Sun hot and bleached; empty space
keeps the Baseline grade (`visual_style.md`, "Post-processing presets").

Setting for the map (`lore.md`): travel runs on beamed transfers from the Swarm's networks (a
service, paid per transfer; 1g, the system days apart; the flagship carries the sail, its sortie
ships have none and travel with it, 2026-12-20, user), with beam corridors, network hubs,
derelict networks and mirror manufacturers as candidate locations and factions.

Economy (`lore.md`, 2026-12-13): **beam credits per faction, non-transferable** (earned by jobs
for that faction, spent with it; separate lifetime **standing** unlocks tiers), stealing by raids,
beam theft or duels, and **barter** (salvage, materials, modules) as the one universal fallback.

## Enemy difficulty (user, 2026-12-18)
The duel AI's play is settled (`ai.md`). Harder encounters in a run come from giving the opponent
a **bigger budget** to build its ship with, on top of its skill level and personality.
