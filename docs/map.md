# Map layer

**Decision (2026-12-05): option 3, hybrid orbital chart, locked in for now.**

## Built: first step (2026-12-24)
Both layers, moving about and the clock, with **no economy** yet. Code: `SolarMap` (data and
positions), `MapView` (the view), `MapModels`, `shaders/planet.gdshader`.
- **No points of interest for now** (user, 2026-12-25): stations, derelicts and convoys are off
  (`SolarMap.with_places`; everything written about them below works again when it is on). Only the
  worlds are left. The flagship waits in low orbit round its region's world, outside the rings of
  Mercury and Saturn (`SolarMap.berth`), and can still go to moons and other regions. No fights, rewards or repairs in a run meanwhile.
- **Fixed pictures at three depths** (2026-12-24, user: size, orientation and position fixed, "make it
  impossible to move the map"; the system chart's two zoom views are the one exception). The **system** from above: twelve regions: **Sol**
  itself (2026-12-24, user) in its mirror swarm, then Mercury to Neptune, with three worlds of the asteroid belt: Vesta, Ceres (the belt's
  one region until 2026-12-25, user; its id is still `belt`) and Psyche (both added that day, user). Clicking a region zooms into
  its **region**, which opens on an **overview**: the planet and its moons with stations and guarded
  places far out. Clicking a body goes on into its **close-up** (user, 2026-12-24: at true scale "most
  of the screen is empty"), the planet or moon large in the middle with what circles it. Mercury,
  Venus, Vesta, Ceres, Psyche and Sol have one world and open straight on its close-up; so does Mars, with
  Phobos and Deimos circling in the same picture (`one_view`), each with a close-up of its own. In the
  overview, places in low orbit are ticks under their body's name; the region's list on the right (removed 2026-12-25)
  names everything, grouped by body, and picking from it goes to the right picture. A region has 1-2
  stations and 2-3 guarded places. Ships and stations are made like the mirror swarm (user, 2026-12-24;
  they were clear models, then bare specks): small clusters of glinting flakes round a point of
  light, a patchy ring for a station, a file of darts for a convoy, one long cold dart for the
  flagship, a dim ragged drift for a derelict (`MapModels`). Moons stay small bodies. Esc or right click goes back one
  picture. (For an hour the region was the planet's edge up
  close, filling the screen, with places at fixed spots; the user wanted the zoomed-out view.)
- **System chart: orbits to scale** (user, 2026-12-24; evenly spaced before): real distances
  (`SolarMap.AU_UNITS` per AU) and periods, planets enlarged (the outer ones only to points of light, `MapView.OUTER_MARK`). Everything inside Jupiter's orbit lies
  within a few dozen pixels of Sol there, so the chart has **two views** the mouse wheel zooms
  between (user, 2026-12-24; for an hour the inner system was a window in the corner): the **inner
  system** (Sol to the belt) and the **outer system** (Jupiter to Neptune, the inner one a single mark
  that zooms in when clicked). Only these two, nothing in between. The inner planets are hidden in the
  outer view, where they were dark specks against Sol's glow (user, 2026-12-25), and grow in with the zoom. It opens on the view of the region
  just left; a transfer is shown in the inner view when both ends are there, else in the outer.
  `MapView.INNER_VIEW` / `OUTER_VIEW`, one backdrop for each, faded over while the camera moves.
- **Earth after the strike** (user, 2026-12-24; `docs/lore.md` "The strike on Earth"): a line of black glass
  across North America from coast to coast, ash along it, brown dead land without clouds or city
  lights around, dust streaks, more ice, greyer air, and some of today's cities still lit on the
  otherwise black night side. **The ground is real** (user, same day: "make the planet terrain reflect real life"; it
  was made-up continents): coastlines, land colours, mountain slopes and city lights from public-domain maps
  in `assets/map/` (`CREDITS.md` there; built by `tools/planet_maps.py`). `shaders/map_earth.gdshaderinc` draws it and the
  burn for both the chart and the region picture; only the clouds and the smog change between runs. The burn gives off a **very
  faint ember-red glow** (user, same day; `burn_glow`), seen mostly at night: vents opened by the beam, still hot underneath (`docs/lore.md`). **Smog** (user, same day; first a
  blue-grey fog): brown haze smeared along the winds, thickest round the cities (their lights, blurred), thin over open sea,
  denser towards the edge, day side only (`smog`). **The
  Moon and Mars have their real ground too** (user, same day): colours and slopes from lunar and Mars
  orbiters' maps (`shaders/map_ground.gdshaderinc`, `MapModels.REAL_GROUND`), the Moon's near side always
  to Earth, Mars's air dusty instead of blue. Every other planet and moon is still procedural.
- **City lights on the settled worlds** (user, 2026-12-25): night sides of Mercury, the Moon, Mars, Vesta, Ceres,
  Psyche and the moons of Mars, Jupiter and Saturn, thinning with the distance from Sol: Mercury about as lit as
  Earth's busiest side, Saturn's moons a few points of light (`SolarMap.town_lights`, e^(-0.38 per AU)). By hand (`TOWNS_LIKE`, user, same day): Ganymede and
  Callisto are as sparse as Saturn's moons, Phobos and Deimos as lit as Io and Europa. Made-up
  cities, towns and lit lines between them, the same in every run (`shaders/map_towns.gdshaderinc`). Close-ups
  only, like Earth's; Venus, Uranus and Neptune have none.
- **Real shapes** (user, 2026-12-25: "a more irregular shape like real life"): Phobos and Deimos are lumpy stones in
  their real proportions, long end towards Mars, Phobos with its crater Stickney, Deimos with its southern
  hollow; Jupiter, Saturn, Uranus, Neptune and Ceres are flattened by their spin as much as the real ones; the
  belt's rocks are lumpy too. The other worlds really are round. Sizes in `MapModels.SHAPES`, drawn by
  `shaders/map_shape.gdshaderinc` in both the close-ups and the small balls.
- **Vesta and Psyche** (user, 2026-12-25), real sizes, distances, days and rough proportions, made-up ground:
  Vesta pale grey, its south pole (turned to the map) hollowed by the crater Rheasilvia with a mountain in the middle;
  Psyche brownish metal, with an open-pit mine in terraces whose lamps show at night (`SHAPES` "peak" and
  "steps"; the mine is invented, not in `lore.md` yet). On the chart the belt's three worlds have a faint glow behind them (`MapModels.glow`),
  else they were dark specks among the rocks. The solid that hides things behind a world now has that world's
  real shape (`map_cutout.gdshader`).
- **Worlds turn with the run's clock** (user, 2026-12-24; they always showed one face): real day lengths and
  directions (`SolarMap.TURN_HOURS`, `turned`), moons keeping one face to their planet. The clock only
  runs during travel, transfers and repairs, so they stand still otherwise. A move shows less than one
  turn, whole turns left out (`MapView._turned`; Jupiter would turn 14 times in a two-second
  transfer and flicker), and ends where the clock has it. The big picture is redrawn as it turns, at one
  sample a pixel (~2 ms at 2560x1440; 4 samples, ~6 ms, once at rest: `draft`). **Runs start with the burn scar in
  daylight:** Earth starts within 60 degrees of straight behind Sol (`START_ARC`), its scar to the camera.
- **The asteroid belt** on the chart is scattered like the Cascade's debris (user, 2026-12-24; it was an
  even ring): torn drifts and thin places from 1.75 to 4.5 AU, thickest at 2.75 (`MapModels.belt`, kept
  per run). The pieces are **rocks, not flakes** (user, 2026-12-25: "more like asteroids rather than junk like the
  mercury ring"; they were flat squares like the debris): solid lumpy stones with a few craters, many small
  ones for each large one, mostly dark brown and charcoal, some rust and tan
  (`ROCK_COLOURS`; user, same day: "more dark colors, more browns"; mostly grey for an hour), lit from Sol with dim (not black) night
  sides so none is a dark speck. The close-ups of Vesta, Ceres and Psyche have the same
  rocks, more and larger than before (`MapModels.rocks`, `map_rock.gdshader`).
- **One zoom between pictures** (user, 2026-12-24: "not just a black screen but a transition"; it faded
  through black): going in, the picture left grows round the planet or moon clicked while the new one
  dissolves in over it, the body the same size in both; going out runs backwards. **As smooth as
  possible** (user, same day; 1.1 s with a soft-edged patch opening round the planet felt sudden):
  0.6 s (1.9 s, then 1.2 s, were too slow for the user), eased to no speed and no acceleration at both ends (`_ease`), the body gliding to the middle at
  an even pace, the dissolve spread over the whole way, and the motion waiting until the new
  picture is ready (`_steady`). The ground maps stay loaded (`MapModels._ground_map`): reading
  the Moon's again held up every way back to Earth's overview by 0.2 s (user, 2026-12-25). The chart's inner / outer zoom eases the same way (0.45 s). A region's overview draws
  its planet no larger than the system chart does, so there the planet's own system unfolds from it
  instead. One close-up to another cross-fades. The picture left is frozen on its last frame, so only
  one is ever rendered (`MapView._views`, `_compose`; `shaders/map_lens.gdshader`). A new run shows the
  system for a moment, then flies to the flagship.
- **Tried and removed the same day** (user, 2026-12-24), from the ideas for a "more open/mysterious/expansive"
  map: unknown contacts with aging reports in other regions, unexplained lights to search for
  salvage, outposts past Neptune and the Launch's destination star. Kept: the next three.
- **Quiet screen** (user, same day): names, times and corner ticks show near the mouse and fade away
  from it (`MapView.FOCUS_NEAR` / `FOCUS_FAR`; ticks keep `REST`); the flagship's region is always
  named.
- **Beyond Neptune** (user, same day): the outer view reaches farther, and the debris and survey lines
  fade into the dark.
- **Blank slate** (user, 2026-12-25): nothing is fixed to the screen but a ribbon, the thin bar across the
  top that the first screens had (`MapView._draw_ribbon`). Removed: the ship panel, the region's list, the
  place's panel with its buttons, the clock and the key hints. **Back since** (user, same
  day): the picture's name with the day and hour under it, top centre below the ribbon, the time orange while the
  clock runs (`MapView._draw_clock`), and the ribbon got its contents: the button to the flagship's screen, credits and
  standing, the pursuit bar (`flagship.md`). Names, ticks and marks on the map itself
  stay, and so does the "Abandon run" question. **Until new controls exist a player can look round but not
  travel, transfer, engage or repair**; the actions wait in `MapView.action()` / `act()`, which
  `--run-autoplay` uses.
- **Long transfers** (user, same day): the flagship is a spark crossing the empty chart for 4 to 9
  seconds by the trip's length, names away; a click hurries it.
- **Corner ticks round everything clickable** (user, 2026-12-24), on the chart and in the regions: grey,
  orange under the mouse, and lighter orange for the selected place (`MapView.BRACKET`).
- **Labels only on a still picture** (user, 2026-12-24: they drifted while zooming): names, times,
  trails, marks and bearings are gone the moment the picture starts to move and fade in once it
  stands still (`MapView._labels`), zooming and going in or out of regions and bodies alike.
- **Region pictures: true to life** (user, 2026-12-24): one linear scale for distances and the
  planet (`SolarMap.picture_scale`; a softened, square-root scale was compared and turned down),
  periods from Kepler's third law, real axis tilts (Uranus's moons circle nearly upright, Triton
  runs backwards). Places circle the planet or a moon closely
  (`body`), or sit on a far synchronous orbit or at a moon's Lagrange point (overview only). Phobos
  and Deimos came back 2026-12-25 (user; left out the day before because they gave Mars an overview to
  click through): nothing orbits them, and Mars is drawn smaller to fit Deimos's orbit. In the overview moons, ships and stations are
  marks, larger than life. Real figures are in `SolarMap.REGIONS`.
- **Travel inside a region** takes the real distance at 0.5 g plus an hour (Earth to the Moon ~6 h; 1g until 2026-12-24, user). It is
  watched in the close-up when both ends circle the same body, else in the overview, and ends in the
  close-up of where the flagship arrives.
- **Movement** (2026-12-26, user: "add more movement to the map"): while the clock stands still, only things without a place in
  the game move. The swarm, the belt's rocks and Mercury's debris go round (`map_orbit.gdshaderinc`, paces in `MapView`:
  `CHART_*_PACE`, `SWARM_PACE`, `RING_PACE`, `ROCKS_PACE`), the inner ones ahead of the outer; how far ahead swings to and fro, or the
  clumps would wind into even rings. Rocks tumble, mirrors and debris glint now and then, the haze goes along, the fog past
  Neptune churns, the bands of light turn. Clouds go round and change (`WEATHER`; gas giants band by band). On Sol the grain boils,
  loops rise, stream and break away, regions flare, streamers sway. Clouds and Sol are part of the region's backdrop, so
  that is drawn again 12 or 20 times a second (`MapView._stir`; 4 and 8 ms each at 2560x1440, RTX 3070). Planets, moons and the
  date still only move with the clock.
- **Look** (user's reference pictures, 2026-12-24): a small hard Sol in warm dust, fine rings of points; detailed planets with
  glowing air, **lit from where Sol really is** on the system chart (user; it was always the top
  right), drawn again as the planet moves round it (`MapView._aim_sun`). Its strength falls with the region's
  distance (user; `SolarMap.sunlight`, distance^-0.45: Mercury 1.5, Earth 1, Jupiter 0.5, Neptune
  0.2; real inverse-square light would leave the outer regions black). Night sides
  and shadows are pitch black, no fill light (user). Each picture's backdrop is **rendered** (once, but for moving clouds and Sol, see "Movement") into a
  texture (again on a window resize), affordable because the view never moves:
  `shaders/map_system.gdshader` (space, Sol's glow, stars), `shaders/map_fog.gdshader` and `shaders/map_region.gdshader` (craters,
  terrain and clouds, bands, Saturn's rings, air; its surface code in `map_world.gdshaderinc`, shared with `sky.md`), noise in `map_noise.gdshaderinc`, shown by
  `map_backdrop.gdshader`; `map_cutout.gdshader` puts the region's planet on a real sphere, so
  orbits, moons and ships pass behind it.
- **Sol's face** (2026-12-26, user: the old one "looks weird", like a dry planet) follows solar telescope pictures in orange light, in
  `shaders/map_sun.gdshaderinc`, shared with `sky.md`: boiling cells in a brighter network with no large patches; active regions in two
  belts, each with sunspots at two poles and bright threads along the field lines between them; a few long dark filaments; a
  darker, redder edge with a fringe of flames and loops; a corona of a few broad streamers. On the map it is tinted to match the sky's orange.
- **The system chart's surroundings** (user, 2026-12-24: five ideas, "combine all 5", in place of
  lit dust clouds, which looked like any space game), all from the lore, in this order of weight:
  1. **Cascade debris** past Neptune: ~30,000 glinting flakes and some broken panels in torn arcs,
     warm near Sol, cold farther out (`MapModels.debris`, kept per run).
  2. **Swarm shadows:** the mirrors cut the sunlight into turning bands (`map_plane.gdshader`),
     at under half their first brightness (user, 2026-12-24: "less bright").
  3. ~~Mirrorlines~~ (beams from the swarm to every world, straight, then loose wavering strands;
     removed the same day, user, the one drawn during a transfer too).
  4. ~~Comets~~ (removed the same day, user).
  5. **Survey chart:** grid, 40 and 60 AU rings with ticks, bearings, barely visible, only past
     Neptune (`map_plane.gdshader`, `MapView._draw_survey`).
  6. **Fog** past Neptune (user, 2026-12-24: the dust clouds back, "but make it look more like fog"):
     wide, soft banks lying low in the orbits' plane, grey-blue, faintly warm towards Sol, without
     the clouds' lit rims or hard edges; different each run, uneven so they don't form a ring, and
     clear of the planets (`map_fog.gdshader`, ray-marched once into its own texture;
     `map_backdrop.gdshader` lays that on the orbits' plane, so the fog moves with the map on a zoom
     instead of sticking to the screen). It covers the debris (user, same day: dim flakes stood out as
     dark spots): flakes only add light, less the thicker the fog is there (`map_debris.gdshader`).
     No stars show through or past it (user, 2026-12-25): they fade out beyond Neptune's orbit
     (`map_system.gdshader`).
  7. **Faint fog in the belt and the swarm** (user, 2026-12-25), like the banks past Neptune: grey-blue among the
     asteroids, warm nearer Sol and among the mirrors, on the chart and in the close-ups of Sol, Vesta, Ceres and Psyche. It
     clings to where the rocks and mirrors lie (`MapModels.haze`, a blurred count of them) and only adds light
     (`map_haze.gdshader`, under 0.5 ms at 2560x1440).
  8. **Mercury's ring** (user, 2026-12-25: "a ring of debris around mercury"): scrap and broken mirrors its factories
     left in orbit (`lore.md` "Overproduction and debris"), ragged strands with a gap from 1.32 to 2.05 radii
     (`MapModels.debris_ring`), slowly turning, almost dark in the planet's shadow (`map_ring.gdshader`); small
     on the system chart too. **Out of level** (user, same day: "more disorderly across the Y axis"; both it and the swarm
     were flat): its strands lean and wander up and down, thick in places, with strays crossing steeply; each patch
     of Sol's swarm circles on its own tilted plane, on the chart and in the close-up (`MapModels.flakes`, `_tipped`). Mercury's places orbit outside it (2.15 radii and up).
- **Travel:** the flagship moves between places of its region (hours) and transfers between
  regions (days: 0.5 g over the real distance at that moment, the figures in `lore.md`), so the same
  transfer gets longer or shorter as the planets move. It arrives at the region's first station.
- **Places:** stations (repair), moons (nothing there yet), and two reasons to fight: a **derelict
  network** guarded by a ship, and a **convoy** with an escort. Examining one shows the ship and
  who flies it (style and skill, standing in for the faction), never its gear.
- Assumed, to confirm: the flagship itself goes to a place (the 2026-12-17 plan sent sortie ships
  from a waiting flagship); a run starts at Earth; danger grows away from Earth (Sol's
  crowded inner networks: Veterans and Elites).
- Not built: transfer costs, the hunter timer, factions, events, stores, fabrication, pilots,
  several ships, saving, the Launch.

## The full vision (user, 2026-12-23)
Iterated with the user before building the map layer; this section wins where older parts below
disagree (they are kept as history and marked).

**Run.** Several hours, in the spirit of Phantom Brigade but somewhat shorter. A good ending is
reaching the run's goal (to be decided); a bad ending is the **flagship destroyed**.

**The player is the flagship's commander** and stays aboard for the whole run. In the lore the
chosen pilot flies each sortie; the player flies it because fighting is the main gameplay.

**Losing is graded, not all or nothing.**
- A **pilot** lost should sting.
- A **ship** lost stings by its kind: a small, cheap hull barely; a large, advanced hull with
  room for many modules, gear and hardpoints a lot. (So there will be **several hull classes**.)
- A **lost defence battle** does not end the run: the flagship takes **heavy damage**, which can
  take out or damage stored ships, pilots, ship components, flagship upgrades and so on.

**The hunter fleet** is the clock, with ways to push it back: e.g. taking out a device to delay
it, or bribing it. When it catches up it doesn't end the run at once: it starts **attacks on the
flagship in rapidly increasing numbers**, so the player can hold it off for a while.

**Fights are a means to an end.** A fight itself gives little: a few spare resources and, rarely,
a piece of equipment. Most gear is **earned through events, bought at stations or fabricated on
the flagship**.

**Between two duels** the player manages resources, fabricates gear, upgrades the flagship,
combat ships and pilots, and looks over short- and long-term goals and how to reach them.

**What the player chases:** a new, shiny thing seen in use by an enemy or on display in a store
(short term); flagship upgrades; the resources to fabricate a new piece of gear.

**Factions matter a lot:** each has its own preferred fighting style, the equipment it sells, how
hard it is to ally with and how hard it is to fight. Per-faction credits, standing and barter stay
(below); readable through good UI design (user: "with some good ui design it can be read well").

**Two map layers.**
1. **System overview**: the whole system as regions: Mercury, Venus, Earth, Mars, the asteroid
   belt and other large regions like that.
2. **Region view**: clicking a region zooms the camera into it, showing its points of interest:
   stations, fleets, moons, and so on. **Look (user, 2026-12-23):** a top-down system map with 3D
   elements such as planets. The run's column chart (`run.md`) is nothing like it and will be
   rebuilt from scratch, not restyled.

### Second round (user, 2026-12-23)
- **What destroys the flagship** (the recommendation, adopted): the flagship has its own
  Integrity, worn down only by lost defence battles and the hunter fleet's attacks; repairing it
  is expensive. At 0 the flagship is destroyed and the run ends badly.
- **Blueprints:** gear (and other equipment) can be learned as blueprints and then fabricated on
  the flagship. Blueprints can be **bought** too. (How else one is gained, e.g. from an enemy ship
  seen or salvaged, is open.)
- **Every fight has a reason:** a guarded loot stash, a mission objective, and so on. Fights are
  set up by goals, not offered for their own sake.
- **No ship classes:** different ships of varying sizes and stats instead. The player **can face
  odds they cannot beat**, but can **examine the enemy ships before deciding to engage**. Duels
  stay one-on-one, with reinforcements (the next ship) when available.
- **Time:** fabricating, travel within a region, ship repair, pilot recovery and other things all
  take time. The **timer resets when the flagship enters another region**.
- **Saving within a region** is possible (replaces "autosave at locations", decision 29).

### Third round (user, 2026-12-23)
- **Jumping between regions costs a significant amount of resources** (so resetting the timer by
  hopping regions isn't free). Lore reasons for the per-region timer: proposed, not chosen yet
  (below, "Per-region timer: lore options").
- **Saving anywhere outside a battle.** A future **ironman mode** saves only on exit.
- **Blueprints come from** buying, **scanning an enemy ship the player fought**, **salvaging
  wrecks**, **events** and **faction standing**.
- **Examining an enemy** shows its **ship type and faction**, not the exact gear it carries.
- **The run goal: The Launch** (user, 2026-12-23; chosen from five suggestions, below).
- **Why the timer resets per region: left open** (user); the lore options below stay proposals.
- **Why the player is hunted:** left unspecified for now (user, 2026-12-23).

### Run goal: The Launch (user, 2026-12-23)
An **interstellar launch** is being assembled, and it needs **several large networks to agree to
beam together** (`lore.md`: one network handles an interplanetary transfer, interstellar launches
need several). The player earns the flagship a place on it, by **standing with several factions**
and gathering what the launch needs; the good ending is the launch, with the flagship aboard.
**How it works (user, 2026-12-24):**
- **A place is earned by being allied with a certain number of factions** (how many: open).
- With the prerequisites gathered, the launch **begins when the flagship enters the launch's
  gathering spot** (a location on the map).
- **The game ends after the launch.** The new system the flagship arrives at is a possible future
  update or DLC.
- **The gathering spot is revealed once the player is eligible** (user, 2026-12-24).
Open: the number of allied factions, any other prerequisites, where the gathering spot is,
whether the hunters can reach it, how a run starts.
(The other suggestions: Clear your name (the insurer's hunters as the hunter fleet), Revive a dead
mirrorline, The Champion, Crack a core. "Clear your name" could still be how a run starts.)

### Per-region timer: lore options (proposed 2026-12-23, left open by the user)
1. **Bounties are filed per network.** The hunters are hired locally (insurers, a network's own
   enforcers; "Law ends at the hull", blacklists are per network). A transfer to another region
   puts you outside their contract; a new region's hunters only start once your arrival is
   reported there.
2. **The trail is your beacon.** Hunters track the flagship through its sail beacon's
   registration with the region's networks. Leaving means registering with new networks, and
   information is slow and local, so the trail goes cold until it is picked up again.
3. **Hunters can't follow the beam.** Mostly only flagships carry sails; a hunter group would
   have to buy its own transfer (no money, no beam) or burn on combat drives (which wears ships
   down), so it falls days behind and starts over.
4. Combined: (1) for who hunts you, (2) for how they find you, (3) for why they can't simply follow.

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
  29). **Answered 2026-12-23** (vision above): the run ends badly when the flagship is destroyed; a
  lost defence battle only damages it. (Open 2026-12-17 to 2026-12-23: the flagship destroyed; running
  out of ships and pilots too?). Meta progression carries over between runs (decisions 31/32).
- ~~**One ship**: no fleet, no wingmen (decision 22)~~ **Superseded 2026-12-17**: a flagship and
  its sortie ships (below). Combat stays one-on-one duels, fought one after another.
- A run can have a big goal (**The Launch**, chosen 2026-12-23, "Run goal" above; the intro is still
  to be chosen; candidates were "Stranded", "The Champion" and "The Launch"). ~~May continue after
  it~~ (2026-12-24, user: the game ends after the launch).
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

**Open:** what ends a run (answered 2026-12-23, vision above: the flagship destroyed); upgrade list and costs; how long sorties, refits and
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
- ~~Autosave at locations~~ (2026-12-23, user: saving within a region); no reloading after death (decision 29).
- No run-level fuel resource for now (decision 14) — note this conflicts slightly with
  "transfers cost propellant"; resolve when designing the map (open question in `roadmap.md`).

## Open questions
- Exactly what the clock is, and what happens when it runs out.
- Whether transfer cost uses real orbital mechanics (Hohmann-ish windows) or a simplified distance cost.
- ~~Run length target~~: long, several hours (2026-12-13).

## Battle environments (user 2026-12-09, built 2026-12-26)
Locations will put fights in different surroundings: close to Sol, around Jupiter, around
Earth, empty space, and so on. Each environment brings its own **post-processing grade**, so the
place reads at a glance: Jupiter orange, Earth blue, near Sol hot and bleached; empty space
keeps the Baseline grade (`visual_style.md` "Moods").

Setting for the map (`lore.md`): travel runs on beamed transfers from the Swarm's networks (a
service, paid per transfer; 0.5 g, the system days to three weeks apart; the flagship carries the sail, its sortie
ships have none and travel with it, 2026-12-20, user), with beam corridors, network hubs,
derelict networks and mirror manufacturers as candidate locations and factions.

Economy (`lore.md`, 2026-12-13): **beam credits per faction, non-transferable** (earned by jobs
for that faction, spent with it; separate lifetime **standing** unlocks tiers), stealing by raids,
beam theft or duels, and **barter** (salvage, materials, modules) as the one universal fallback.

## Enemy difficulty (user, 2026-12-18)
The duel AI's play is settled (`ai.md`). Harder encounters in a run come from giving the opponent
a **bigger budget** to build its ship with, on top of its skill level and personality.
