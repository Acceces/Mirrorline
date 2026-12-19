# Visual style reference — "The Lunar War" teaser

Adopted 2026-12-05 by user request: match the look of *The Lunar War – Setting Teaser*
(YouTube `LEpm1_j1dYM`), especially the weapon effects at 1:02–1:25. Frames were captured and
studied at 1:02, 1:04–1:25 in 1–2 s steps, plus 0:12, 0:30, 0:45, 0:56.

## What the reference looks like

**Grade and light**
- Near-monochrome: white/light-grey hulls, grey lunar surface, black space. Colour appears only
  as small accents (red radiators and lasers, warm orange gunfire, a green beacon).
- One hard key light (the sun), almost no fill: shadow sides go fully black.
- High contrast, slightly soft/filmic highlights (the reference also has grain and darkened frame edges; the game dropped those 2026-12-09, user).
- Stars are sparse and dim; at range, ships read as small bright specks.

**Weapons (1:02–1:25)**
- **Lasers:** very thin, *dim* dark-red lines — not glowing beams. As the emitter sweeps they
  leave faint red arcs that fade within a fraction of a second.
- **Point-defense / autocannon fire:** long, hair-thin pale (white to salmon) tracer lines; at
  high rates of fire they read as dashed lines crossing the frame. No glow halos.
- **Muzzle fire:** tiny warm orange-yellow flashes and a few short orange spark streaks thrown
  out at the gun, gone almost immediately.
- **Hits / intercepts:** no fireballs. A brief pinpoint flash, then a **cloud of tiny white glints
  streaming forward along the incoming round's direction** (a cone of fragments), twinkling as
  they tumble, slowly dispersing.
- **Railgun-class shots:** a single bright, thin white line.

**Ships**
- Engines: no long exhaust plume in the teaser. **Overridden 2026-12-06 by user request** (see
  "Drive plumes" below).
- Radiator panels glow a constant deep red.
- Bright point lights get a soft bloom and short four-point diffraction spikes — not anamorphic
  streaks.

## How the game matches it
| Reference trait | Implementation |
|---|---|
| Monochrome grade, hard light | `Battle._build_environment`: low neutral ambient, stronger sun, AgX tonemap, contrast/saturation adjustment; whiter default hull colour |
| Screen overlay | `scripts/battle/camera_grade.gd` (`CameraGrade`): optional colour fringing (PostFx preset). Grain and vignette **removed 2026-12-09** (user: "remove the on screen CRT effects"; the grain's hash also drew diagonal hatching across the whole screen) |
| Dim sparse stars | `shaders/starfield.gdshader` star brightness / density lowered, neutral galactic band |
| Rounds | `Projectile`: a soft glowing dot (`Fx.dot_material`) sized in screen pixels, plus a faint short tail capped in pixels. (The reference shows long thin tracer lines; the user prefers dots.) |
| Dim red lasers + sweep arcs | `WeaponMount._update_beam`: thin dark-red beam, plus faint fading copies (every other frame) that draw the sweep trail |
| Muzzle sparks | `Battle.on_weapon_fired` → `Fx.Debris` warm spark burst + tiny flash |
| Fragment glint clouds | `Fx.Debris` (MultiMesh of twinkling glints) for impacts, intercepts, flak bursts and ship deaths, streaming along the incoming round's velocity |
| Drive plumes (revised 2026-12-06, see below) | `Ship._build_drive` + `shaders/drive_plume.gdshader`: bright core at the nozzle and a long soft widening plume in each hull's drive colours |
| Red radiators | radiator emission is deep red, faintly lit at all times, brighter with heat |
| Diffraction spikes | `LensFlares` draws soft glow + four-point spikes (main + faint diagonals); anamorphic streaks and ghosts are off by default (`LensFlares.style`) |
| Dim dust | Dust motes are small soft dots at low alpha, so they never read as squares |

## Post-processing grades (2026-12-09, user)
F2 cycles (Shift+F2 back) while playing or watching a replay; the choice lasts the session;
`--post=N` starts with one. `scripts/battle/post_fx.gd` (`PostFx.PRESETS`) sets the battle
`Environment`: tonemapper, exposure, contrast, saturation, glow (intensity / bloom / threshold /
levels) and an optional colour grade, `adjustment_color_correction` built from per-channel curves
at 0 / mid / 1 (no extra screen pass). `CameraGrade` now only shows the preset name.
| # | Grade | Look |
|---|---|---|
| 0 | Baseline | empty space: AgX 1.1, contrast 1.12, saturation 0.85, glow 0.6 (threshold 1.2) |
| 1 | Jupiter | warm orange cast (curves mid 0.6 / 0.46 / 0.3, top 1.0 / 0.9 / 0.76), contrast 1.15, soft amber bloom (glow 0.8, bloom 0.04, threshold 1.05) |
The experimental presets (Clean, Film, Long lens, Mono, Hot glow) and the colour-fringing pass were
removed the same day (user).

**Decision (user, 2026-12-09):** skirmish battles in empty space use **Baseline** (preset 0, the
default). Planned: **location-dependent post-processing** once there are more places to fight
(`map.md`): each environment gets its own grade, e.g. near the Sun (hot, bright, bleached), around
Jupiter (orange), around Earth (blue). Likely shape: an environment definition that carries its
preset (tonemap, exposure, contrast, saturation, colour tint, glow) along with its sky and sun, applied
by `PostFx.apply` at battle start; the F2 presets are the starting point for those grades. (Switching presets in the technical replay's schematic mode turns glow back on.)

## Shadows: sharper, still softened (2026-12-09, user: "make shadows as sharp as possible")
The sun's shadows were soft and washed out: one 4096 shadow map stretched over 4 km, softened by
PCF filtering. **Softening kept** (user, 2026-12-09): fully hard filtering and then "very low"
both left shimmering shadow acne on faces the sun skims, which no shadow bias cured, so the
default soft filter (quality 2) and blur are back. Sharper edges now come from detail instead: an 8192 directional shadow map, a point-like sun
(`light_angular_distance` 0), and 4 splits **fitted around the watched ship every frame**
(`Battle._fit_shadow_splits`: the lock camera looks through a 6.5° lens from 250-2,500 m, so splits
starting at the camera left the ship in a coarse band, texels ~0.2-0.4 m, and the acne still
shimmered, user 2026-12-09. Split 1 runs to 150 m before the ship, split 2 is a 300 m slab around
it, 3 and 4 a little beyond; the distance is rounded to 25 m so they don't move every frame. Ships
beyond the last split cast no shadows. First version: fixed 5% / 20% / 50% of 4 km), and shadow bias 0.3 / normal bias
2.0 (the defaults 0.1 / 1.0 showed shadow acne: fine shimmering dot bands across the hull once
filtering was off; compared at 0.1/1.0, 0.3/2.0, 0.6/3.0). Edges are crisp, with visible
texel stair-steps up close. Cost: ~107-116 fps at the busiest moment of the seed-3 duel
(`--perf`).

## Sparks: one look for small bright particles (2026-12-13, user: "most particles / PD projectiles
look like dots")
`shaders/spark.gdshader` (`Fx.spark_material`, `Fx.spark_quad`) draws round heads, missile
motors, impact and explosion fragments, flares and shed sparks. Each is a screen-facing quad:
- **Sized in pixels** (a core of ~2 px x its size factor, never wider than 4 px), so nothing
  balloons near the camera (explosion fragments used to grow into big blobs up close).
  **Narrower far away** (same day, user: far tracers looked like blobs): full width up to 3 km
  from the camera, then shrinking with distance to 40% (`far_full`, `far_min`).
- **Rounds are one spark** (same day, user: "each tracer has a small white dot in them"): the bright
  head spark sat on a separate faint tail and clipped to white. Now the round *is* its tracer: one
  spark in the round's colour at moderate brightness (`tracer_glow` x 0.5, 1.3-3.0), with a longer
  stretch for gun rounds (0.03 s of motion, up to 70 px) that keeps at least 35% brightness however
  long it is (`Fx.spark_material(..., tracer = true)`). `tracer_length`, `tracer_width` and
  `tracer_max_px` were removed from `WeaponDef`. A round **fades out** over the last 0.4 s of its life
  (`Projectile.TRACER_FADE`) instead of vanishing at full brightness, and its spark gets a 60 m
  cull margin so a dash isn't dropped while part of it is still on screen (user: tracers visibly
  disappeared).
- **No NaN ghosts** (same day, user: random bright purple / green / yellow tracer "ghosts"): a
  zero-size spark that wasn't moving computed its brightness as 0 / 0 = NaN, which the glow smeared
  into false-colour blobs. The division is guarded, dead (zero-size) sparks are dropped before
  rasterising, and the output is clamped to finite, non-negative values. That was not the whole cause (the
  user still saw them): a new fragment batch could be drawn before its first update, and its
  unset per-instance GPU data held garbage, i.e. random positions, velocities and colours (no
  weapon uses purple or green). `Debris.setup` now fills every instance at creation and
  `SparkPool.clear` resets colour and custom data too.
- **Stretched along its motion relative to the observer** over a short "shutter" (0.012 s, up to
  90 px), and dimmed by the same factor so its total light stays the same: PD rounds read as a
  stream of short dashes, fast fragments as streaks, slow things stay points.
- **Shards** (glint fragments, `Debris.twinkle`): a sliver at a random angle that tumbles and
  flashes when it turns edge-on; motion takes over when it is fast. **Hot sparks** (non-glint
  debris) cool over their life: white-hot, orange, dull red, dark.
- **Flares** (`Decoy`): a sputtering spark, no motion stretch (it has its own trail and a streak
  spread its light too thin), with a rare bright flash showing a **cross glint**, and small sparks
  shed into the shared `Battle.spark_pool` (`Fx.SparkPool`, 512, cools orange to dull red). **Flashier**
  (same day, user): sputters 2x brighter with flashes 2.8x (cross glint on 15% of frames, was 6%,
  lines brighter), larger spark, 16 shed sparks/s (was 6) at 9x energy, lens flare 0.42 (was
  0.28); the distance fade still calms them far away. The sputter only changes while time moves (played or
  rewound): a paused replay holds it still (2026-12-13, user: flares flickered while paused).
- Batched particles (Debris, SparkPool) pass velocity + seed in MultiMesh custom data and colour in
  instance colours; single ones (round heads, motors, flares) use instance uniforms.
**Missile shoot-downs** (same day, user: more intense, like the ship explosion;
`Battle.spawn_missile_kill`, from `Projectile.destroy_by_pd`): a small version of the ship
explosion: white-hot core and orange fireball flashes, a strong lens flare, a fast shell of hot
sparks that cool (white, orange, dull red) and a slower cloud of tumbling glint shards that
flicker as they spin; scaled 0.5-1 by warhead (swarm missiles and interceptors pop smaller). Was a
small flash, a weak flare and 14 glints.
Flashes (`spawn_flash`) were glowing spheres until 2026-12-15 (see Flashes below). Cost: ~117-200 fps at the busiest moment of the
seed-3 duel (`--perf`).

## Outline / rim light experiments (2026-12-13, user): ended
A screen-space black outline around models, then a faint fresnel rim light on the hull, were tried
and both removed at the user's call. (The outline read as illustrated rather than photographic and
did nothing against black space; the rim light traced backlit ships' silhouettes.)

## Hidden enemy silhouette (2026-12-17, user)
When something hides an enemy ship (the player's own hull, which the chase camera often puts in
front of it, or a wreck), the hidden part of the enemy shows as a flat red silhouette laid over
whatever is in front, stronger at its rim (`shaders/xray_silhouette.gdshader`,
`ShipModelBuilder.add_xray`, `Ship.XRAY_COLOR` / `XRAY_STRENGTH` 0.55).
- **How:** stencil. Each opaque hull part of an enemy gets its own copy of its material that
  writes 2 into the stencil where the hull is visible (the panel shader gets a variant with a
  `stencil_mode write` line; the cached materials are shared with the player's ship, which must
  not write it), with the silhouette as next pass: no depth test, drawn only where the stencil
  isn't 2, and writing 2 itself, so the ship's own parts never show through each other and
  overlapping parts tint once. Glowing (additive) parts are left out.
- Mixed (alpha), not added: added red on the near-white sunlit hull read as pale pink.
- Goes out when the ship dies (its wreck chunks keep the materials; `Ship._update_visuals`).
  Enemies only. Presentation only (no simulation state).

## Rules for new effects
- **Rounds are dots, not lines** (user feedback 2026-12-06, twice). Each gun round is a soft
  glowing dot (`WeaponDef.tracer_dot_px`: autocannon 3.5, flak 4.5, railgun 6 px at 1080p) with
  only a faint short tail showing direction (`tracer_max_px`: autocannon 6, flak 4, railgun
  14 px). (The APS intercept dash went with APS, 2026-12-06.)
- **Effects ride with their source.** Muzzle flashes, impact flashes and transient flares carry
  the velocity of the ship that made them (`FxFade.velocity`, flare `vel`); at km/s a static
  flash was left behind and looked like a second, stale projectile (user report 2026-12-06).
  Tracer tails point along motion relative to the player (`Fx.observer_velocity`), i.e. how
  rounds actually move on screen.
- **Railgun slugs glow blue** (user request 2026-12-06): `tracer_color` (0.3, 0.6, 1.0) with
  `tracer_glow` 6 (blooms; other rounds use 2.5). Its muzzle flash and lens flare use the same blue,
  and every slug carries its own blue lens flare in flight (`WeaponDef.tracer_flare` 0.6, drawn by
  `LensFlares`; any weapon can set it).
- Prefer **thin lines and tiny points** over glowing volumes. Size them with `Fx.screen_width` /
  `Fx.pixel_world` so they stay ~1–3 px on screen at any distance.
- Hits make **fragments, not fireballs**: a 0.05–0.1 s pinpoint flash plus `Battle.spawn_debris`.
- **Flashes are soft glows, not spheres** (2026-12-15, user: "all explosions look like big orange
  spheres"). `Battle.spawn_flash` draws a camera-facing quad (`Fx.flash_quad`, reaching
  `FLASH_SPREAD` 2.4 x the radius) with `Fx.flash_texture`: a float (HDR) radial glare profile
  `1 / (1 + (r / 0.1)^2)^2`, windowed to 0 at the edge. Flashes run at 3-16x over white and AgX shows
  dim tails, so flatter profiles (and 8-bit alpha, which banded into rings) still read as discs; now
  only a small core is hot. The death blast's orange and deep-orange flashes last 0.6 / 0.9 s
  (were 1.1 / 1.8 s, slightly larger), the shoot-down's orange flash 0.25 s (was 0.35 s).
- Keep glow energies low (tracers 1.6, lasers 1.3); only drives, the sun and flashes should bloom.
- Colour only for accents: red (heat, lasers, hostile), warm orange (gunfire, sparks).
- Effects that lie along the player→target line (beams, the player's own tracers) go on
  `Fx.LAYER_NO_TELESCOPE`, because the telescope camera sits on that line.

## Tuning numbers
| Effect | Where | Key values |
|---|---|---|
| Grade | `Battle._build_environment` | ambient 0.3, sun 3.2, AgX exposure 1.1, contrast 1.12, saturation 0.85, glow threshold 1.2 |
| ~~Grain / vignette~~ | removed 2026-12-09 | |
| Impact glints | `Battle.spawn_impact` | damage x 0.5 glints (6–40), 15–60 m/s, 35° cone along the round, 1–2.5 s |
| Railgun shot, our own | `Battle.on_weapon_fired` | a flash in the slug colour, 14 hot fragments off the rails, a 0.9 lens flare and a **camera shake of 0.55** (0.35 until 2026-12-17, user: "a bit of screenshake"; the shake scales with its square and fades at 1.5 / s) |
| Railgun hit marker (2026-12-15, user) | `Battle.spawn_impact` | railgun hits only: white flash (4 px, 0.1 s) inside a flash in the slug colour (9 px, 0.25 s), plus a 1.2 lens flare; sized in screen pixels so it reads at any range |
| Autocannon / missile hit markers (2026-12-15, user) | `Battle.spawn_impact` | autocannon: a 2.5 px pinpoint per round in the tracer colour (0.05 s); missiles: the shoot-down blast (`spawn_missile_kill`, k = damage / 40, 0.5–1) plus an orange 8 px x k flash (0.2 s) |
| Ship death | `Battle.spawn_explosion` | **sharpened 2026-12-17** (user: the blast was a flat white disc over a third of the screen): flare (strength radius/10, 1.5–3.5) + three small, short flashes (white 0.35x radius for 0.1 s, orange 0.3x for 0.25 s, deep orange 0.22x for 0.5 s; were 1.1x / 0.6x / 0.4x for up to 0.9 s), on the main blast a flat **ring of glints** (160 at 560–620 m/s in a random plane, 0.5–0.75 s; `Fx.Debris.ring_normal`), 120 fragments 150–450 m/s, 80 sparks, 220 glints 10–110 m/s for 3–7 s, 24-energy light fading in 1 s; camera shake 0.15–0.7 by distance. All move with the dying ship. Before it, a **chain reaction** of four pops along the hull, and after it wreck chunks with **hot torn ends** and **venting** (`ships.md`, Destruction) |
| Wreck chunks | `Wreck` (`ships.md` Destruction) | 4–6 tumbling hull chunks, hot glow + spark trails, 0–2 secondary blasts (`Battle.spawn_secondary`) |
| Drive plume | `Ship`, `drive_plume.gdshader` | 85 m x drive scale long (70 until 2026-12-18; 35% at idle-off fade), radius 2 -> 6 m x drive scale (7.5 until 2026-12-18), lights in 0.12 s, dies in 0.45 s |
| Radiators | `Ship._update_visuals` | emission 0.25 + 3 x heat^2, deep red |


## Drive plumes (2026-12-06)
By user request the drives no longer follow the teaser's "no plume" look. They follow a second
reference image: a row of engines firing downward, each with a **small, intense, saturated core
at the nozzle** (cyan, blue or orange) that turns into a **long, soft, widening plume** of
lavender-blue glow fading out with distance. There are no hard edges: the plume reads as
glowing gas.

Implementation: `shaders/drive_plume.gdshader` on an open cone (`CylinderMesh` without caps).
- **Edge softness:** brightness falls off with view angle (`|N·V|^2`).
- **Core:** a hot term near the nozzle (`exp(-9·along)`).
- **Haze:** fades down the length (`(1-along)^1.6`).
- **Colour:** blends from the core colour to the haze colour over the first third.
- **Throat:** a bright sphere in the core colour covers the end-on view, when you look straight
  down your own burning drive.
- **Front view** (added 2026-12-06): seen from in front of the ship, the plume points away from
  the camera and the whole cone is edge-on, so the edge softness made it vanish (user report:
  reverse burns in FREE mode were barely visible). A front-view term keeps the gas glowing there:
  softness becomes `max(|N·V|^2, 0.75 · smoothstep(0.35, 0.95, front))`, where `front` is how
  directly the plume axis points away from the camera. It is not applied from behind, so the
  usual chase view (looking along the plume toward the ship) is unchanged and the haze can't wash
  over the hull.

Colours are per hull (`HullDef.drive_color`, `drive_haze_color`):

| Hull | Core | Haze |
|---|---|---|
| Harrow | cyan-blue | lavender |

The drive light and lens flares use the core colour.

**Overburn** (2026-12-17, user): besides the 1.6x longer, 1.3x wider plume, the drive gets a large lens flare (`LensFlares`: strength x3, at least 2.2 by apparent size from any side, capped at 4; thicker, brighter spikes plus the anamorphic streak and ghosts, which a drive otherwise doesn't get). While the drive is **cold** after it, the glowing discs inside the engine bell (hull parts tagged `drive_core`, `Ship._drive_cores`) go dark.


**End-on views and depth** (2026-12-18, user: "flat when looked at from the front of the ship, and
invisible when looked at from the back"): along the axis the cone is all edge-on.
- **From the front** (plume pointing away), the end-on glow falls off from the nozzle
  (`pow(1 - along, 1.4)`; it was a constant 0.75 over the whole cone, a flat disc).
- **From behind** (plume pointing at the camera; it had no end-on term), a glowing disc near the
  nozzle (`exp(-along * 4)`) that fades before the cone's wide end reaches the chase camera, plus
  the hot core.
- **Turbulent filaments**: two value-noise layers around the circumference drift down the plume
  (brightness x0.55-1.35), so the gas has structure from every side.
- **Fluid, more aggressive** (same day, user: "a bit blocky, not fluid", "more aggressive"): the
  filaments are three octaves of noise stretched along the length, rushing down the plume (14-37 /s,
  was 7-13) with a slight sideways swirl and a fast flicker; the noise hash no longer uses `sin()`
  (its large scrolling inputs lost GPU precision and the streaks turned into blocky steps) and
  `TIME` is wrapped at 500 s (since 2026-12-19 the effects clock `fx_time`, a global shader
  uniform summing `Fx.frame_dt` (`Fx.advance_time`), so plumes and tumbling shards freeze while the
  battle is paused; user: plumes kept moving in the pause). Energy 4.5 (was 3), the haze cone 2 -> 6 m (was 7.5, tighter),
  `Ship.PLUME_LENGTH` 85 m (was 70), the mesh 48 x 24 (was 24 x 8), the core layer whiter (55% to
  white) and denser (x1.8).
- **Inner hot core**: a second cone per nozzle (radius 1.1 -> 3.2 m x drive scale, 45% of the plume's
  length, `Ship.CORE_LENGTH`) with the same shader (`core_layer` 1: whiter, denser), so the plume has
  depth.
## RCS thruster puffs (2026-12-06)
Ships have no translation RCS, but their RCS thrusters are shown. `Ship._update_rcs` takes the
ship's **angular acceleration** from the attitude controller (`_update_rotation`) and fires every
nozzle whose torque helps it: each thruster block (`HullDef.rcs_ports`; empty = eight default
blocks at the hull corners) has nozzles up, down, outward, forward and aft, and a nozzle fires
when `torque · angular_accel > 0.35` (torque = `port × −exhaust`). Strength scales with
angular acceleration / `turn_accel`, so puffs appear as turns **start and stop** and vanish while
the ship coasts at its max turn rate, like the real thing. Jets snap on fast and fade over ~0.12 s.

Translation thrust (W/A/S/D/E/Q) fires them too: every nozzle whose exhaust points against the
commanded thrust (`-exhaust · thrust > 0.6`) puffs, at the input's strength.

Look: a cone (`rcs_jet_length`, Harrow 6.5 m) with `shaders/rcs_jet.gdshader`: an
**alpha-blended** white wisp, densest at the nozzle, fading along the jet and toward its edges,
and dimmed when seen end-on, plus a short denser core. Additive jets were tried first and bloomed
into white blobs over the sunlit hull (bloom starts at 1.2). The Harrow's ports are its eight
modelled thruster quads (`tools/harrow_model.py`; keep the two in sync).

**Thruster Overburn** (2026-12-17, user): the RCS puffs burn hot while it runs (`rcs_jet.gdshader` `hot`, `Ship._rcs_mat_hot`): a white core near the nozzle that blooms, 2.2x longer, and a small lens flare on each firing nozzle (`LensFlares.THRUSTER_OB_FLARE`).

**Drive lens flares** (2026-12-18, user): the watched ship's drive flare is `LensFlares.OWN_DRIVE_FLARE` (1.8x) stronger; every other ship's burning drive flares at least `ENEMY_DRIVE_FLARE` (1.0) x throttle x (0.5-1 by how much the plume faces the camera) at any range (it was ~0.2 far away with the plume pointing away, invisible). Thruster Overburn's nozzle flares only on the watched ship (an enemy's few-pixel hull disappeared under them).
