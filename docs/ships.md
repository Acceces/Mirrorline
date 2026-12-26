# Ships

`scripts/battle/ship.gd` (`Ship`), data in `data/hulls/*.tres` (`HullDef`).

Every ship — player or AI — is the same class. A controller writes these inputs each frame:
`main_drive`, `desired_basis`, `target`,
`aim_local`, the fire triggers (`manual_fire` + `auto_fire` for the player, `ai_fire_all` for AI),
ability requests and the missile hold.

## Translation: main drive and RCS (revised 2026-12-06)
- **Main drive** — **Shift**. Lights the drive at `main_accel` (Harrow baseline 400 m/s², 540 with Torch, ≈55 g; 9x the
  original after two tripling passes on 2026-12-06) and pushes the ship **wherever the nose
  points**. Adds `drive_heat_per_second` while it burns.
- **RCS** — **W/A/S/D/E/Q**: translation thrusters in any direction at `rcs_accel`, relative to the
  camera (forward/back, left/right, E up / Q down). Removed earlier on 2026-12-06, re-enabled the
  same day at about **10% of the main drive** (Harrow 54 m/s²):
  enough to sidestep and fine-tune, far too weak to replace turning and burning. Combined
  directions are capped at full strength. The two accelerations add. The thruster blocks puff
  gas in the thrust direction (`visual_style.md`). **AI ships don't use RCS** (yet).

So **where you point the ship decides where acceleration goes**: to change velocity you must
swing the nose (and the drive) that way, which takes the spinal railgun off target. Dodging a
railgun charge means turning sideways and burning. This is the core movement/facing trade-off.

`Ship.throttle_cap` (0–1, default 1) scales the drive while it burns; only the velocity-matching
autopilot uses it, for exact final burns (`controls.md`).

There is no flight assist and no quick boost (both removed 2026-12-05): velocity persists
until you cancel it yourself by turning and burning the drive.

## Rotation
The attitude controller steers toward `desired_basis` with a bang-bang profile limited by
`max_turn_rate` (deg/s) and `turn_accel` (deg/s²), so heavy ships swing slowly and overshoot
is avoided. The player's mouse moves `desired_basis` (shown as a small cross on the HUD), up
to 80° ahead of the actual nose. There are no roll controls.

**Nose tracking (middle mouse, toggle):** while on, the attitude computer keeps the nose on the
target — on the railgun's lead if a spinal weapon is engaged — and mouse steering is ignored
until it is toggled off. HUD tag `TRACK`.

## Propellant
**Unlimited in battle, permanently** (2026-12-07, user decision; it had been switched off
temporarily since 2026-12-06). There is no delta-v budget: the main drive and RCS can always
fire, and heat (`drive_heat_per_second`) is the only cost of burning. The old budget
(`HullDef.propellant_dv`, Harrow 4000 m/s, subtracted per m/s of acceleration), the
`UNLIMITED_PROPELLANT` switch, the "Propellant low" warning and the loadout's Propellant row
were removed.

## Heat (removed 2026-12-08, user)
There is no heat any more: no `heat_capacity` / `heat_dissipation` / `drive_heat_per_second`
(HullDef), no `heat_per_shot` / `heat_per_second` (WeaponDef), no overheating (weapons never go
offline), no AI heat ceiling (`PilotProfile.heat_ceiling`), no HUD heat arc or overheat
warnings, no Radiators / Heat sink rows in the loadout. (It was: weapons and the main drive added
heat, radiators shed it, at 100% weapons went offline until 40%.) The radiator panels stay on the
model as decoration with a fixed faint glow; wrecks still glow hot and cool (`Wreck`, visual).

## Hull fields (HullDef)
See the comments in `scripts/data/hull_def.gd`. Layout fields:
- `half_extents` — the oriented hit box.
- `hardpoints` — `{id, size, type, pos, axis, arc, group}`; a `launcher` also has `cells` (across, along) and `pitch` (metres between
  them), with `pos` in their middle: missiles leave from the cells drawn on the model. `size` is `S` / `M` / `L` / `XL`
  and decides what fits (`weapons.md` "Module sizes"). `type` (geometry only) is `spinal` / `turret` /
  `launcher`. Spinal arcs are measured from the nose, turret arcs from `axis`. `group` is unused
  since fire groups were removed (2026-12-07).
- `aim_points` — up to 5 `{name, pos}` presets for keys 1–5 when this hull is targeted.
- `model_parts`, `drive_nozzles`, `drive_scale` — placeholder visuals (`ShipModelBuilder`).

## Current hulls
Only the Harrow (2026-12-07): the Kite, Mauler and Harrier hulls were removed; the duel opponent
(the Rival) flies a Harrow too.
Glass cannon (2026-12-06, `glass_cannon.md`): fragile hulls, no APS.
| Hull | Role | Integrity | Main drive / RCS | Turn | Hardpoints |
|---|---|---|---|---|---|---|
| Harrow (player) | corvette | 160 | baseline 400 / 50 m/s² (engines multiply it) | baseline 100°/s | spinal L, dorsal turret M, ventral turret M, cells M |

## Harrow model (2026-12-26)
Re-modelled in the flagship's style (user; `flagship.md` "Model"): stepped armour blocks with cut edges, bevelled plates
standing off them, dark gaps between the sections, thin dull orange bands. No windows (removed 2026-12-26, user). 139 parts, about 6 100 triangles, generated by
`tools/harrow_model.py`. Front to back: a prow of two jaws and side plates round the railgun; the forward section with the
bridge stepped up on it; the broad main section with side slabs, plates on its cut edges and rails over the deck; the aft
section with sixteen cell lids; the drive block, its shroud's plates reaching over the bell. The radiators are swept back, four
glowing panels each in a heavy frame. RCS thruster quads at the corners, `HR-51` and `HARROW` on both sides. Hardpoints, hit box,
nozzle and `rcs_ports` are unchanged. The one before (2026-12-06) was made of octagonal tubes and boxes.

## Weapon models
Weapons have **no individual models** (per-weapon modules were added and then removed on
2026-12-06 at the user's request); the hull model alone is drawn, and the loadout viewer's
callouts show what is fitted.

Hull models (`HullDef.model_parts`) also have **no built-in turret shapes** (removed 2026-12-06). Spinal muzzles and
the Harrow's missile-cell deck plate are still part of the hull models. No part is team-coloured
(removed 2026-12-06: the decorative bands on Harrow, Kite and Mauler were deleted; the Harrow's
cell deck and the Harrier's missile pods were repainted hull grey).

## Destruction (2026-12-06, made violent the same day)
**Crippled first** (2026-12-08, user: "make it enter a crippled state just so that it can explode
in sync with the attached sound's actual explosion point"): at the kill the ship is dead in
gameplay (`alive = false`, the result is decided, weapons shut down) but its model stays,
crippled: drive plume, drive light and RCS jets go out, it tumbles slowly (25-60 deg/s about a
random axis, the model node only) and sparks / small fire flashes pop from random hull points
every 0.05-0.12 s (`Ship._tick_crippled`, `_spark`). The explosion sound (`ship_explosion`,
`docs/audio.md`) starts at the kill; at **`Ship.CRIPPLE_TIME` = 0.51 s**, the blast in that
recording, the ship explodes and breaks apart as below. Smaller explosions follow at the
recording's later booms, 1.43 / 1.68 / 2.20 / 2.76 s after the kill (`Ship.AFTERSHOCKS`), around
the drifting wreck. All visual (Fx.vrng, model node): replays are unaffected. If the sound is
replaced, re-measure its blast and booms (loudest onset; see `tools/sfx_build.py`).

At 0 Integrity `Ship._die` shuts the mounts down, spawns the death blast
(`Battle.spawn_explosion`, moving with the ship's velocity) and calls `_break_apart`: the
model's parts are split into 4–6 chunks at random cut points along the hull (Z), and each part
has a 30% chance to tear loose on its own (hulls with more than 4 parts). Every chunk becomes a
`Wreck` node (`scripts/battle/wreck.gd`) under the battle's effects root with:
- the ship's velocity plus an outward kick of 50–130 m/s (2x for 1–2 part chunks) and ±25 m/s
  of random spread;
- a fast tumble, 0.8–2.2 rad/s (2.5x for small chunks);
- scorched, darkened materials (radiators go dark); about 40% of the parts
  glow orange-hot and cool over a few seconds (`Wreck.COOL_TIME` 3 s);
- a trail of orange sparks while hot;
- 0–2 **secondary blasts** (`Battle.spawn_secondary`, fuel/ammo cooking off) 0.25–2 s after
  the kill, each shoving the chunk 20–60 m/s, spinning it up and re-heating it.

Wrecks persist for the rest of the battle, stop while paused, and have no collision. The dead
`Ship` node stays hidden but keeps coasting with its last velocity, so the camera's 0.5 s kill
hold and the telescope (which keeps following the last viewed ship) stay centred on the wreck.

**Look, 2026-12-17** (user: "how can we improve the explosion effects", then "do 1-4"):
- **Chain reaction:** while crippled, four pops (`Ship.CHAIN_POPS` 0.10 / 0.22 / 0.32 / 0.42 s after
  the kill) run along the hull from one end toward the other, each a little bigger: a bright flash,
  a small lens flare and a spray of sparks (`Ship._chain_pop`), ending in the blast.
- **Sharper blast** (`Battle.spawn_explosion`, `visual_style.md`): small and short flashes, the lens
  flare carries the brightness, and a flat expanding ring of glints gives it shape and scale.
- **Blown outward** (same day, user: "make the chunks explode outward instead of drifting away"):
  chunks leave at `Ship.CHUNK_SPEED` 220-480 m/s (small bits 1.5x; was 50-130 m/s, small 2x), in a
  wider spread of directions, spinning 1.5-3.5 rad/s; no drag, so they clear the scene in seconds.
- **Torn, not taken apart** (same day, user: "it looks like somebody just disassembled the ship
  part by part"): the breaks are jagged, tilted surfaces (`WreckCutter.Cut`: a tilt of up to
  ~35 degrees, three ripples and a sawtooth), and every part crossing one is torn along it
  (`scripts/battle/wreck_cutter.gd`): its triangles within 4.5 m of a break are split down to 2 m,
  clipped along the surface, and rebuilt as one mesh per chunk with flat normals. Vertex colour red
  = nearness to the tear (1 m band), which the wreck shader glows (white-hot only right at the
  tear, orange behind it, `torn` = 1); open shells show a dark inside (`cull_disabled`, back faces
  15% bright). Parts no break touches go whole to the chunk on their side of the surface.
  **Threaded:** the cut takes ~0.3-0.5 s of GDScript, so it starts at the kill (`Ship._start_tear`,
  `WreckCutter.Job` on the `WorkerThreadPool`: break positions and the part triangles are taken on
  the main thread, ~12 ms) and is collected at the blast (`_break_apart`, ~7-21 ms building the
  meshes); the crippled phase (0.51 s) covers it.
- **Hot torn ends:** wreck parts use `shaders/wreck_part.gdshader`: scorched hull, lit, glowing only
  in a 2.5 m band along the chunk's cut planes (white-hot at the cut, orange behind, ragged), cooling
  with the chunk's heat (was: 40% of the parts glowing whole, which read as plain orange boxes). The
  cuts reach `Wreck.setup` in the chunk's own frame (the crippled model's, squared up); the ship's
  own bow and stern don't glow. Spark trails now come off a torn end.
- **Venting:** about half the larger chunks spray a thin jet of white glints (escaping air
  freezing) out of a torn end for 2–4 s (`Wreck.VENT_TIME`), thinning over the last second.

## RCS jets (2026-12-09)
Fore / aft RCS nozzles are canted out (60% sideways, 35% up / down with their side) so their
jets read from the chase camera when translating forward or back; straight along the keel they
were seen end-on and never showed (user). `Ship.rcs_level` (strongest jet, 0..1) drives the RCS
hiss loop (`audio.md`).
