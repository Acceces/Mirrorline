# Flagship screen

Built 2026-12-25 (user: a FLAGSHIP button on the map's ribbon opens "a screen wide menu that shows the flagship's
3d model front and center, with menus at the sides", after Elite Dangerous's fleet carrier screen).
Code: `scripts/ui/flagship_view.gd` (`FlagshipView`), `scripts/ui/flagship_model.gd` (`FlagshipModel`), opened by
`MapView.open_flagship`. What the flagship is in the game: `map.md` "Flagship and sorties"; its sail: `lore.md`.

## Screen
Covers everything under the ribbon, which stays usable. Not available during a transfer. The map stands still and
isn't drawn while it is open. Closed by the FLAGSHIP button, the button at the lower left, or Esc / right click from the whole ship.
- **The ship** in the middle under the real sky of its location, lit from where Sol is (`sky.md`). The player doesn't move the
  camera (2026-12-26, user; drag and wheel are gone). Small squares mark its six modules, which can be clicked.
- **Modules** (list on the left, always shown): the whole ship, then each module. Choosing one takes the camera in 0.9 s
  (`SHOT_TIME`) to a shot of its own through a **long lens**, 3.5 to 7 degrees from kilometres away
  (`FlagshipModel.PARTS`: `look`, `reach`, `yaw`, `pitch`, `fov`; the whole ship's is `FlagshipView.WHOLE`, 26 degrees).
  Right click or Esc goes back to the whole ship, then to the map.
- **The module's menu** (right, under the status): what it is, and what belongs to it. The tabs it replaces are gone.
  - **Hangar:** the combat ship: Integrity, hardpoints, modules and gear, details in tooltips. Shown only, nothing can
    be refitted yet.
  - **Command:** beam credits and standing with each faction; "No faction met" while there are none.
- **Status** (top right): location, date, ships in the hangar, the flagship's Integrity.
- Not here because not built: upgrades, fabrication, pilots, more ships. They get a place in their module's menu when they exist.

## Model
Re-modelled 2026-12-26 (user: a blockier style after reference pictures of angular, plated warships, and the size: about 23 times the
length of the Harrow). 1400 m, nose at -Z; the Harrow is 61 m. Angular blocks with cut edges, layered plates that stand off the hull,
dark gaps between the sections, dull orange bands as the only paint. Front to back:
- **Prow** with the **sail**: the mirrors folded into a stack of sheets between four armoured jaws, their edges showing in
  the gaps (combat ships have none; it is folded outside a transfer).
- **Command** block, broader than the prow, the bridge stepped up on top.
- **Habitat** drum: a belt of sixteen cabins (a node of its own, turns).
- **Main hull** with the **hangar**: five bays a side, two of them open; the run's real combat ship model sits in
  the third on the starboard side. A keel pod underneath.
- Four cased propellant tanks in a narrower waist, with four **radiators** in a flat X.
- **Drive** block with four engines in armoured shrouds.

`FlagshipModel`: `_block` (a block with cut edges through several cross-sections), `_slab` (a plate from an outline), merged into one
mesh per material; windows, vents and clutter (`_bit`, `_windows`, `_scatter`, `_clutter`) as one MultiMesh per material. Built
at the start by `ShaderWarmth` (about 0.2 s, 57 000 triangles) and copied; the screen itself is built with the map, so the button only shows it (`sky.md` "Compiling"). Point defence turrets and thruster
blocks are only shapes. `PARTS` holds what the screen points at. The view's shadow slices follow the camera to cover just the ship
(`FlagshipView._process`). On the map the flagship stays a dart of flakes.

## Data (`RunState`)
- `flagship_integrity`: its own Integrity, a share; nothing damages it yet.
- `credits`, `standing`: by faction name, both empty until there are factions.
- `entered`, `PURSUIT_HOURS` (240 h, a first guess), `pursuit_left()`: the pursuing fleet, below.

## The ribbon (user's layout, 2026-12-25; `MapView._draw_ribbon`)
Left to right: the **FLAGSHIP** button; **beam credits** and **standing** (totals over all factions; how to show them per
faction is open); in the middle the **pursuit bar**, red filling it from the left as the pursuing fleet nears, with the
days and hours left on it. It starts over on arrival in another region (`map.md` "The hunter fleet") and empties during the
transfer. **Nothing happens yet when it is full** ("Arrived"). The clock runs only during moves, so for now it hardly moves.

## Checks
`--run --run-view=flagship` opens it for screenshots.
