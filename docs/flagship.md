# Flagship screen

Built 2026-12-25 (user: a FLAGSHIP button on the map's ribbon opens "a screen wide menu that shows the flagship's
3d model front and center, with menus at the sides", after Elite Dangerous's fleet carrier screen).
Code: `scripts/ui/flagship_view.gd` (`FlagshipView`), `scripts/ui/flagship_model.gd` (`FlagshipModel`), opened by
`MapView.open_flagship`. What the flagship is in the game: `map.md` "Flagship and sorties"; its sail: `lore.md`.

## Screen
Covers everything under the ribbon, which stays usable. Not available during a transfer. The map stands still and
isn't drawn while it is open. Closed by the FLAGSHIP button, Esc, right click or the button at the lower left.
- **The ship** in the middle under the real sky of its location, lit from where Sol is (`sky.md`). Drag turns the ship, which follows the mouse both ways (2026-12-26, user), the wheel zooms. Small squares mark
  its six parts; clicking one, or its row in the Ship tab, moves the camera there and shows what it is.
- **Tabs** (left column, line icons) with their panel:
  - **Ship:** the parts, and the text of the chosen one.
  - **Hangar:** the combat ship: Integrity, hardpoints, modules and gear, details in tooltips. Shown only, nothing can
    be refitted yet.
  - **Factions:** beam credits and standing with each; "No faction met" while there are none.
- **Status** (top right): location, date, ships in the hangar, the flagship's Integrity.
- Not here because not built: upgrades, fabrication, pilots, more ships. They get tabs when they exist.

## Model
About 420 m, nose at -Z, primitives merged into one mesh per material when the screen is first opened (about 0.1 s), then
kept. Front to back: the **sail** folded round its mast (combat ships have none; it is folded outside a transfer), the
**command** section with the bridge, the **habitat** ring (a node of its own, turns), the **hangar** block round the
spine, open at the sides, with the run's real combat ship model in the starboard cradle, propellant tanks, four
**radiators** in a cross, the shadow shield and the **drive**'s three bells. Point defence turrets and thruster blocks are
only shapes. `FlagshipModel.PARTS` holds what the screen points at. On the map the flagship stays a dart of flakes.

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
