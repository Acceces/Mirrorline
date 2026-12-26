# The sky at a place

Built 2026-12-26 (user: the skybox in battle and in the flagship view reflects the actual location).
Code: `SolarMap.sky_at` (what is where), `scripts/ui/location_sky.gd` (`LocationSky`, draws it),
`shaders/sky_world.gdshader` (worlds), `shaders/sky_bits.gdshader` (debris, mirrors, rocks), `shaders/lump_map.gdshader`.

## What it shows
The same worlds as the map's close-ups, at the run's date, in true size and phase and turned as they are then:
- **The world the place circles**, with its ground, clouds, air, city lights and Saturn's rings. From low orbit it is
  about 90 degrees wide. Moons and planets further off are there too when they are large enough to see.
- **Sol** where it is and as large as it looks from there. At Sol it is a world of its own with its corona
  (`shaders/map_sun.gdshaderinc`, shared with the map; `map.md` "Look"). There its grain moves slowly (`BOILING`), and
  battle draws no lens flare for it, which used to sit in the middle of its face. Only things brighter than its face
  glow in battle there (`Battle.GLOW_FROM_AT_SOL`), or the glow would wash out its spots.
- **What drifts there** (denser and always in the picture since 2026-12-26, user): Mercury's debris, Sol's mirrors, rocks in the asteroid
  belt, each with fine dust among it (`shaders/sky_veil.gdshader`). Mirrors and debris catch Sol now and then. Round Mercury and
  the asteroids they are laid through the middle of the picture, a little aslant (`ASLANT`), not level as on the map. Sol's
  swarm keeps its plane, seen from a little above.
- **Saturn's rings:** the place on the orbit and the way to look are chosen so that they rise behind the planet's edge
  (`SolarMap._rings_ahead`).
- **Mood:** colour and contrast of the whole picture (`visual_style.md` "Moods").
- **Light:** the ships are lit from Sol's side. Its strength follows the distance, squeezed (`LIGHT_FOLLOWS`) so that ships
  stay readable at Neptune; at Sol it is warmer. A weak light without shadows comes from the nearest world's lit part.

## City lights and fine ground
2026-12-26 (user: city lights visible in battle and flagship view; textures looked low quality).
- **Dusk in the picture:** at a settled world (`SolarMap.settled`) the place is moved along its orbit to where the most
  cities lie in the dusk at the world's edge (`_dusk_edges`, `_city_lights`; a coarse map of each world's cities,
  `_city_map`, worked out once: Earth's from its lights picture, the others' with the shader's own noise). Sol then stands
  at the height given to `LocationSky.create` as `dusk`: just up in battle (`SKY_DUSK`), just down on the flagship screen (`DUSK`).
- **Earth** turns on, up to a day, when only sea and the dead land are in the dusk (`EARTH_LIGHTS`).
- Lights are brighter than the map's (`TOWN_BRIGHT`), start before Sol is down, and break up into small towns, streets
  and lamps (`single_lights`).
- **Fine detail:** `lit_ground` is told a pixel's size on the ground (`grain`) and adds what the map never shows, down to
  that size: rough ground and small craters with their shadows, ragged clouds on Earth, eddies within eddies on the cloud
  worlds, which also curl their bands (`fine_detail`, `fine_craters`, `eddies`). The map passes 1 and is unchanged.

## What is not exact
- **Never in the dark:** a place behind a world or over its night side is moved on along its orbit until Sol is
  up and the ground below lit (`SUN_HIGH`), over a settled world to the best dusk anywhere on its orbit; at a moon in its planet's shadow the time moves
  on instead. Over a steep orbit (Uranus, Psyche) Sol can stay at the horizon.
- **Which way the whole sky is turned** is free, as nothing says which way the ships face: the nearest world's edge
  starts just under the opponent (battle) or under the flagship, with Sol as near its usual side as the place allows.
- Saturn's rings are seen from a little above their plane, or they would be a line (`SolarMap.RINGS`).
- The worlds stand still during a battle.
- Mercury's debris and its dust are lit in the planet's shadow too, or they would end at the edge of the night.

## Where it comes from
- **Flagship screen:** `RunState.sky()`, made anew when the flagship or the clock has moved. Sol no longer follows the
  camera, so the ship has a night side; a weak light beside the camera (`FILL`) keeps it visible.
- **Battle:** the config's `"sky"` (plain data, so replays have it), set by `RunState.begin_fight`. In the skirmish setup it comes from the
  LOCATION picker (`skirmish.md`), on a random date each launch. Without it the battle is in empty space. Visual only: nothing in the simulation reads it.
- **Tests:** `--sky=REGION[.MOON]`, `--sky-hours=H` (`debugging.md`). Runs have no duels for now
  (`SolarMap.with_places`).

## Compiling
The driver takes seconds to compile the shaders of worlds the first time they are drawn on a computer, and the game stood still
for it (7 s when the FLAGSHIP button was pressed; 2026-12-26, user). `ShaderWarmth` (`scripts/ui/shader_warmth.gd`, added by
`main.gd`, not in headless runs) keeps one hidden mesh of each in the tree from the main menu on, which makes Godot compile them in
the background. What counts for it: 3D shaders only (so the map's region backdrop is a quad in a 3D viewport), a mesh of the same
make-up, viewports of the same kinds, a light with shadows. Sol has shaders of its own (`sky_sol`, `map_sol`) to keep each shorter.
A **new large shader or lit material belongs in it**. It takes about 7 s; opening the map before that, on the first
start only, still waits for the rest.

## Parallax in the replay's free camera
`LocationSky.set_viewpoint(moved)` shifts the worlds and what circles them against the stars: the nearest world, with its rings and
dust, and any other that looks large by at most 0.9 degrees (`SWAY_HORIZON`), small worlds by at most 1.7 (`SWAY_WORLD`), and
debris, mirrors and rocks further, the nearer the more (`SWAY`). Half of each limit is reached after 3 km (`SWAY_HALF`), and the
shift eases in and out over about half a second (`BattleCamera.PARALLAX_RATE`). Large worlds shift least because they are the
horizon: at up to 2.4 degrees (at Mercury) and without easing the view seemed to turn (2026-12-26, user: "disorienting"; then still, then back,
weaker). Only there: in play, and in the replay's ship cameras, the whole sky stands still.

## How it is drawn
Each world is a patch of the sky ball round the camera, infinitely far; every pixel works out where its line of sight meets
the ground, so it stays sharp through the 6.5 degree lens. The surface code is shared with the map
(`shaders/map_world.gdshaderinc`). Lumpy worlds read their heights from a picture drawn once,
in two 16-bit parts and rounded between its pixels; the meeting point is worked out to well below a pixel (`map_shape.gdshaderinc`; halving
alone left steps that cut Psyche's craters into slices, 2026-12-26, user).
Cost with a world filling 2560x1440 (RTX 3070): Mercury and Psyche 15 ms, Earth 12, Vesta 11,
Sol 5-9, the others 3-4 (2026-12-26, with the fine detail; before it 6-10 and 1-3). Usually a world fills only a strip of the picture.
