# HUD

`scripts/ui/battle_hud.gd` (`BattleHUD`, a CanvasLayer) in the Field Console style
(`ui_style.md`). Everything is immediate-mode drawn each frame. Panels are anchored to the
screen edges with 8 px gaps. (The telescope panel was removed 2026-12-07.) **Since 2026-12-07 every
in-battle readout lives in the overlay around the locked target** (user request): the ribbon,
warning cards, ability bar and enemy status panel were folded into it.

## Layout
| Element | Where | Contents |
|---|---|---|
| **Ship overlay ring** | around the locked target (so nothing needs a glance away from it) | Everything in battle; see below |
| ~~Ribbon~~ | — | Removed 2026-12-08 (user); it was the replay spectator view's top bar (sides, range, closing, time). The help panel now starts at the top edge (spectator side cards removed too) |
| **Controls drawer** | top-left | F1. Key captions + actions |
| **Pause / result panel** | centre | Title (Paused / Targets destroyed / Ship lost / Aborted), readouts TIME, INTEGRITY, HOSTILES DOWN, key prompts as equal-width buttons |

## Ship overlay ring
**Minimal mirrored halves** (2026-12-07; the full mirrored version came first, from the HUD
Workbench artifact, then the user asked for a minimalist take): your ship on the left of the
ring, the target on the right, each half the mirror of the other (`_draw_half(ship, side)`),
text only for what needs a decision.
- **Ring arcs** carry the constant values: per side, Integrity (left = you, right = the target).
  The inner heat arc was removed with heat, 2026-12-08.
- **Module lines** (2026-12-23, user): lasting module state as plain text lines under each half's
  Integrity number, by the ring, top to bottom core, engine, damage control (`_module_rows` /
  `_module_line`). The value sits next to the ring, the full name outside it (8 px caps), mirrored
  on the target's half; only modules whose state changes in a fight get a line, so a plain
  loadout shows none. One readout per line: `SURGE`, `RIPOSTE` (enemy missiles defeated toward the next
  gear charge; 3 pips, one per missile, user 2026-12-23) and `TORCH` (spool) are 5 solid pips; `GLASS` `INTACT` / `BROKEN`; `REPAIR` `ON`,
  seconds until repairs start, or `CAP` at the 70% cap; `PATCH` `RDY` / `USED`. Active lines in
  the good colour (green on yours, amber on the target's), idle ones dim rather than vanish (no
  jumping lines). Lines flash only on events you'd act on (`_mod_event`): a Riposte refund (good
  colour; Feedback's refund or drain until it was replaced the same day), Glass breaking, the patch firing,
  repairs starting; Torch never flashes. The gear column moved out to make room (`CHIP_GAP` 96 ->
  114). First version, the same day: chip-sized boxes with three-letter codes (`FBK`, `TRC`)
  stacked above the gear column; they read as more gear, the codes were unfamiliar, each row
  had a number and pips competing, and Torch flashed on every burn (user: hard to read mid-battle).
- **Each half:** the ship's name (above the top of the ability chip column since 2026-12-17, user: long opponent names like VETERAN BRAWLER-1 ran into the chips); its Integrity as one large number (tinted by health); (the
  engine module readout under it, 2026-12-09, was removed 2026-12-15, user); (APS pips removed with APS, 2026-12-09); an **event list** that appears only when something happens (`_half_events`);
  a **vertical column** of compact **ability chips** just outside the name / Integrity block
  (key 1 on top; event lines start below the last chip, however many there are), 68 px each (key and a three-letter code from
  `Ability.abbr()`: INT, FLR, SWM, JAM, CLT, OVC; then RDY / seconds; a hairline bar; your
  chips carry the 1-3 keys). Narrowed from a 114 px row on user feedback, then stacked vertically.
  **Charge pool** (2026-12-23, user; `abilities.md` "Charge pool"): a **pool row** right above each
  gear column (`_pool_row`): 10 slim pips across the column's width, filling from the ring side
  outward (the one refilling from the bottom), charges past 10 (Riposte) as extra accent pips
  further out, and the whole count on the outer side; it flashes when it changes by a whole charge. With a Stockpile rack the
  pips past its recharge cap of 6 show in the accent colour (the starting stockpile). With a Cycle
  rack the count carries the seconds to the refill (`Ship.seconds_to_afford`, which also gives the
  gear rows their seconds).
  Each gear row reads `RDY`, `ON` while it runs, or the **seconds until the pool can pay for it**
  (muted on yours, green on the target's: an opening), its hairline bar the pool toward its cost,
  and its **cost as pips** on the outer side, filled as far as the pool covers it (`_cost_pips`).
  The per-gear charge pips below were replaced by it.
  **Charge pips** (2026-12-07, user mock-up; replaced the `n/5` text; replaced by the cost pips 2026-12-23): charge abilities
  (interceptors, flares) draw one slim bar per charge on the chip's outer side (left of yours,
  right of the target's), filled per charge held, the refilling one filled from the bottom,
  missing ones outlined; they drain from the outer end toward the chip (left to right on
  yours, mirrored on the target's) (`_charge_pips`). The chip then reads RDY when full, else seconds to
  the next charge, and its hairline bar shows that charge's progress.
- **Events, yours:** a weapon charging (accent). A charge shows as `RAILGUN  CHARGING` plus 5
  **progress pips** on the line's outer side (`_progress_pips`, same look as the charge pips;
  replaced the `CHARGING 66%` text 2026-12-15, user: no percentages in the battle HUD). (Reloading / empty lines went with magazines 2026-12-09, overheat lines with heat 2026-12-08.)
  **Both halves:** `Drive cold` with pips while Overburn's drive is cold (amber on yours, green
  on the target's; 2026-12-15, `abilities.md` Boosters). (Core and damage-control lines moved to
  the module rows, below, 2026-12-23.)
  **The target's:** threats in red (railgun charging; an ability active, or `<ability> launched` (`fired` for Kick)
  for 2 s after any activation, so instant ones like interceptors also get a line and its blip:
  every enemy ability use pings, 2026-12-09 user; `Ability.announce_left`), openings in green
  (none since magazines went, 2026-12-09). On the target's chips a
  ready ability is amber (threat) and a cooldown or empty charges green (opening).
  A new event line flashes the accent colour once, like a new warning (`_flash_for`, keyed by
  the event, not its countdown, so a ticking reload doesn't re-flash).
  On both halves, the Integrity number, the APS pips and each ability chip also flash the accent
  colour once when their value changes: a hit, a charge spent or back, an ability used, ready
  again or a charge spent / regained (`_flash_change`; the first sighting doesn't flash).
  Integrity going **up** (repair drones, emergency patch) flashes **green** instead (2026-12-16,
  user); while repairs run it flashes with each point regained.
- **Centre:** range and closing speed above the ring, warnings stacking over them (a new
  warning flashes the accent colour once: accent text on an accent band, fading to its own
  colour over 0.7 s, `WARN_FLASH_TIME`); below it only
  the tags that are on (TRACK / MATCH / HOLD, with LOCK); (the "F1 Controls  Esc Pause" key hint for the first 8 s was removed 2026-12-17, user: the pause menu has a **Controls** button (F1) between Resume and Abort battle instead).
- Dropped from the full version: PD, heat and propellant rows, weapon lines while nothing
  happens, idle tags, the permanent key hint.
- No target: only your half and `No target`.
The ring is clamped so this whole block stays on screen (`TOP_H`, `BOTTOM_H`).

Drawn without a panel, as shadowed text and arcs centred on the locked target's screen position
(screen centre without a target). The centre follows the target smoothly (so camera shake does
not make the text swim) and is clamped so both columns stay on screen.

| Part | Contents |
|---|---|
| **Arc gauges** (radius 118) | Left: Integrity (health colour; APS removed 2026-12-06). Right: Heat (outer, amber / red when overheated) and Propellant (inner, blue). All fill bottom to top; they sweep in when the target changes |
| **Above** | Target name (accent) and range |
| **Left column** | `PD` (point-defense mounts, and how many are engaging), `INTEGRITY`, `HEAT`, `PROPELLANT` (shows "Unlimited" for now) values, right-aligned against the ring, each with a colour tick matching its arc |
| **Weapon rows** (each half) | One line per weapon: `PD` tag for point-defense mounts, name (accent while firing/charging), ammo, status (+ `PD`), with a hairline progress bar for reload (amber) or railgun charge (accent). Then the groups: key, name, `AUTO`; accent while firing or latched |
| **Below** | `DRIVE` and `TRACK` tags |

Status colours: READY green; FIRING / PD ENGAGING / CHARGING accent; CYCLING / RELOAD amber;
NO ARC / OUT OF RANGE / NO TARGET / LOW ODDS faint; OVERHEAT / EMPTY red.

**Dark ground behind the readouts** (2026-12-26, user): when Sol's face or a world's lit side is behind the ring's halves or the
range row, a dark ground fades in there, as strong as the sky is bright (`BattleHUD._update_backing`, `LocationSky.brightness`), up
to 78 %. Before the dark sky there is none. The halves have straight edges, reach
past the ends of the arcs and fade out on the far side; the rows above the ring have a soft shadow without edges
(`shaders/hud_shade.gdshader`; the damage glitch leaves it out, as it replaces the shader of everything it touches).

## World markers
| Marker | Meaning |
|---|---|
| Accent corner-tick bracket | Locked target (name and range sit above the overlay ring). Sweeps in when the target changes |
| Small hostile diamond + name | Other enemies |
| Line chevron at the screen edge | Off-screen ship (labelled if it's the target) |
| Small triangles (friendly blue / hostile red) | Missiles. **Interceptors yellow** (`UiStyle.INTERCEPTOR`); **countered** missiles grey (an interceptor is assigned, or flares decoyed it; `TEXT_MUTED`); missed duds faint grey (2026-12-09, user; `BattleHUD._missile_color`) |
| Circle with dot (strong text colour) | Where the **nose** points (projected at target range) |
| Small cross (muted) | Where the mouse is **steering** the nose |
| Diamond (green in arc / amber not) + accent ring while charging | **Railgun lead pip**: put the nose circle on it |
| Circle with three ticks + m/s (muted) | Velocity **relative to the target** |

## Edge-arrow labels (2026-12-06)
Edge-arrow labels are kept inside the screen instead of clipping at the side edges.

## Ring when the target is off screen (2026-12-06)
When the locked target is off screen (FREE camera mode, fast flybys) the overlay ring no longer falls
back to the screen centre (where it covered your own ship): it rides the edge of its allowed
area in the target's direction, like an edge arrow. The ring's tag row reads TRACK, MATCH (velocity matching) and the attitude hold (DRIVE and FREE
were removed 2026-12-06 at the user's request; the plume and the camera already show them) (`HOLD`, `RETRO` while R is held).

## FREE camera mode flight aids (2026-12-06)
`BattleHUD._draw_flight_aids`, drawn only in FREE mode (LOCK mode's nose circle, steering cross and
relative-velocity marker are hidden then). All are projected 100 km out so they sit at infinity:
| Marker | Meaning |
|---|---|
| Circle with a centre dot (white) | aim: where mouse-aim is steering the ship |
| Cross with a centre dot (blue-grey) | nose: where the ship points now (catches up to the aim) |
| Circle with three ticks / circle with an X (green) | own velocity prograde / retrograde, with speed |
| Same pair in orange, `REL n m/s` | velocity relative to the locked target (burn on the X to match) |
Velocity markers hide below 1 m/s. Enemy brackets, edge arrows and the
target ring work as in LOCK mode. The railgun lead diamond shows in both modes.

## Replay bar (2026-12-06)
During a replay a bar at the bottom centre shows REPLAY, time / total, a progress line, a PAUSED
or TECHNICAL tag and the keys (`Space pause | Tab ship | C camera | F free cam | V mode | Bksp
restart | Esc exit`, with `← → skip 10 s` re-added after `Space pause` the same day; the speed and
followed-ship readouts were removed 2026-12-08, user); the end/pause panel is hidden (`replay.md`). The
end panel of a live battle has two prompts: R Watch replay, Enter Return to setup (pause: Esc
Resume, Enter Abort battle). In a run (`run.md`, 2026-12-23) they read Continue and "Abort (ends
the run)". **They are buttons** (2026-12-09, user): hover highlights them
(accent frame and text, pointing hand, hover click), a click does what the key does
(`Battle.watch_replay` / `toggle_pause` / `leave`). The key names come from `Controls`. The
replay bar widens to fit its controls hint (it ran past the right edge). With the free camera on,
the hint swaps Tab / C / F for `F exit free cam | Wheel speed | Alt + wheel zoom` (2026-12-09). In the replay's plain
mode (V to tech mode OFF, minimal overlays) the bar fades out over 0.25 s and a faint
`V  SHOW REPLAY CONTROLS` line sits at the bottom edge instead; V again (Technical) brings the
bar back (2026-12-09, user). The line fades out after 3 s and back in for 3 s on any key press or
mouse click (`BattleHUD.HINT_SHOW`).

## Point of view (2026-12-06)
Everything above is drawn for `Battle.view()`: the player in a live battle, the followed ship in a
replay (`replay.md`). Hostile / friendly colours are relative to that ship's team.

## Damage glitch (2026-12-09, user)
When the watched ship takes damage the **UI glitches**, scaling with the damage: strength rises by
`damage / 40` (a railgun hit full), at least to 0.18 on any hit so autocannon rounds glitch a
little (user; by damage alone 0.05, `GLITCH_MIN_HIT`), capped at 1, and fades out over
0.7 s (`BattleHUD.GLITCH_FULL`, `GLITCH_FADE`). A canvas shader on the HUD root (`GLITCH_SHADER`;
children draw with the parent material) so only the UI is affected, never the 3D view: bands of
UI jump sideways (tearing, in each item's own space), colours slip toward red or cyan, elements
flicker, and the HUD layer shakes a few pixels. The pattern re-rolls ~20 times a second. Not while
rewinding, fast-forwarding or paused. The fragment starts from `COLOR` (it already holds the
texture and the MSDF font coverage), so text stays crisp.

## Ship destroyed (2026-12-17, user)
- **Your death: signal lost.** At the blast (`Ship.CRIPPLE_TIME` after the kill) the view cuts to
  black: 0.3 s of static (grey bars, thinning out) with the HUD glitch, then black with "SIGNAL LOST"
  (hostile tint, 26 px at 1080p, flickering now and then); the battle sound drops to a low muffled
  rumble (`Sfx.muffle`: a 260 Hz low-pass on the Game bus, off again on the next scene). The overlay
  sits over the HUD and under the end panel (`BattleHUD._draw_signal_lost`). Live battles only: a
  replay shows the explosion.
  The black screen is left out of the HUD glitch material and drawn 64 px past every edge (2026-12-18, user: broken ship parts showed through: the glitch dims every element to 40% on some frames, tears bands sideways and shakes the layer up to 6 px).
- **Kill: the camera pulls back** (`camera.md`).
- **On the death screen** the end panel is part of it (same day, user; then "make that ui element
  look better"): no panel box, no second title, no readouts. Under "SIGNAL LOST" a 470 px hairline
  with end ticks, then two equal quiet buttons (watch replay, return to setup): frame and corner
  ticks only, muted text; hovered = accent frame and text over a faint accent tint
  (`BattleHUD._draw_lost_block`, `LOST_W` / `LOST_H`). It still opens with the panel wipe. The
  victory and pause panels keep their box and readouts.
- **The end panel waits** for the moment to play (`_end_panel_due`): "Targets destroyed" 2.8 s after
  the kill (`END_PANEL_KILL`), "Ship lost" 1.2 s after the cut to black (`END_PANEL_LOST`); pause
  and abort open it at once. (It opened at the kill until then.)
