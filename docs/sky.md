# The sky at a place

Built 2026-12-26 (user: the skybox in battle and in the flagship view reflects the actual location).
Code: `SolarMap.sky_at` (what is where), `scripts/ui/location_sky.gd` (`LocationSky`, draws it),
`shaders/sky_world.gdshader` (worlds), `shaders/sky_bits.gdshader` (debris, mirrors, rocks), `shaders/lump_map.gdshader`.

## What it shows
The same worlds as the map's close-ups, at the run's date, in true size and phase and turned as they are then:
- **The world the place circles**, with its ground, clouds, air, city lights and Saturn's rings. From low orbit it is
  about 90 degrees wide. Moons and planets further off are there too when they are large enough to see.
- **Sol** where it is and as large as it looks from there. At Sol it is a world of its own with its corona.
- **What drifts there:** Mercury's debris, Sol's mirrors, rocks in the asteroid belt.
- **Light:** the ships are lit from Sol's side. Its strength follows the distance, squeezed (`LIGHT_FOLLOWS`) so that ships
  stay readable at Neptune; at Sol it is warmer. A weak light without shadows comes from the nearest world's lit part.

## What is not exact
- **Never in the dark:** a place behind a world or over its night side is moved on along its orbit until Sol is
  up and the ground below lit, at most about a quarter of the way round (`SUN_HIGH`); at a moon in its planet's shadow the time moves
  on instead. Over a steep orbit (Uranus, Psyche) Sol can stay at the horizon.
- **Which way the whole sky is turned** is free, as nothing says which way the ships face: the nearest world's edge
  starts just under the opponent (battle) or under the flagship, with Sol as near its usual side as the place allows.
- Saturn's rings are seen from a little above their plane, or they would be a line (`RING_LIFT`).
- The sky stands still during a battle.

## Where it comes from
- **Flagship screen:** `RunState.sky()`, made anew when the flagship or the clock has moved. Sol no longer follows the
  camera, so the ship has a night side; a weak light beside the camera (`FILL`) keeps it visible.
- **Battle:** the config's `"sky"` (plain data, so replays have it), set by `RunState.begin_fight`. In the skirmish setup it comes from the
  LOCATION picker (`skirmish.md`), on a random date each launch. Without it the battle is in empty space. Visual only: nothing in the simulation reads it.
- **Tests:** `--sky=REGION[.MOON]`, `--sky-hours=H` (`debugging.md`). Runs have no duels for now
  (`SolarMap.with_places`).

## How it is drawn
Each world is a patch of the sky ball round the camera, infinitely far; every pixel works out where its line of sight meets
the ground, so it stays sharp through the 6.5 degree lens. The surface code is shared with the map
(`shaders/map_world.gdshaderinc`). Lumpy worlds read their heights from a picture drawn once.
Cost with a world filling 2560x1440 (RTX 3070): Earth 10 ms, Vesta and Psyche 7-8, Mercury 6, the others 1-3.
