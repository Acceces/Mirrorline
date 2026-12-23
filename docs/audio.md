# Audio (2026-12-08)

User request: sound effects from freesound.org (recommended creators qubodup and morganpurkis
first), synthesised where nothing good was found, matching the game's realistic feel.

## Approach: heard through the hull
No sound travels through vacuum, so the listener is the **ship** (`Battle.view()`: the player
live, the followed ship in a replay):
- **Ship bus**: the listening ship's own guns, drive, thrusters, hits and abilities, as you would
  hear them through the structure. Recordings are low-passed (~6 kHz) so nothing sounds like
  open air.
- **External bus**: everything else (the other ship's guns, missile kills, distant explosions),
  low-passed to 1.4 kHz and quieter with distance (about -10 dB at 10 km, -15 dB at 30 km,
  `BattleAudio.emit_at`): vibration and sensor feedback, not a soundtrack of space.
- **Ui bus**: warnings and HUD tones (cockpit systems), menu clicks.
- **Ambience bus**: unused for now (a reactor hum ran under everything until removed 2026-12-08, user).
Sound is presentation only: it reads the simulation and never touches gameplay state or the
gameplay RNG (`Sfx` has its own RNG for pitch variation), so replays stay deterministic.

## Bus treatment: muffled, reverberant, bass-heavy (2026-12-08, user)
The Ship and External buses each run EQ6 -> low-pass -> reverb -> hard limiter (`Sfx._treat_bus`,
constants at the top of `sfx.gd`):
| | EQ 32 / 100 / 320 / 1k / 3.2k / 10k Hz (dB) | Low-pass | Reverb room / damping / wet |
|---|---|---|---|
| Ship (through our hull) | +3 / +6 / +2 / 0 / -4 / -10 | 2.8 kHz | 0.45 / 0.6 / 0.22 (a short metallic hull ring) |
| External (outside) | +3 / +5 / +1 / -2 / -8 / -18 | 1.2 kHz | 0.75 / 0.5 / 0.38 (more distant), bus -4 dB |
(A "hull ring", a short feedback delay giving every own-ship sound a metallic body, ran on the
Ship bus on 2026-12-17 and was removed the same day, user: it made the RCS and drive sound noisy.)
The limiter (ceiling -1 dB) keeps the bass boost from clipping. The Master bus sits at -5 dB
(`Sfx.MASTER_DB`, user 2026-12-08: "a bit quieter"). Ui (warnings, clicks) stays dry
and clear so alerts read.

**Crackle fixes** (2026-12-08, user: "the audio is crackling slightly"; not verified by ear):
- WAVs import **uncompressed** (`compress/mode=0` in every `.import`; was QOA, lossy, which can
  add grit to dense transients like the autocannon stream). New sounds: set it too.
- Headroom: each treated bus starts with -4 dB (`Sfx.PRE_GAIN`), and the 32 Hz boost went
  +7 -> +3 dB (sub energy you can't hear was driving the hard limiter, which crackles).
- A safety hard limiter on Master (ceiling -0.5 dB) for many sounds at once.
- `audio/driver/output_latency` 15 -> 30 ms (project.godot) against buffer underruns.

**Voices** (2026-12-08): one-shots use a pool of 24 that takes an idle voice first and otherwise
the one that started earliest (was plain round-robin). The ship explosion plays on a
**dedicated** player (`Sfx.play(..., dedicated = true)`): in the pool, a fight's hits, pops and
launches took its voice over within a second, so it was never heard (user: "unable to hear it at
all").

## Looping
Loop sounds loop via their `.import` settings (`edit/loop_mode=2`, forward). Setting the loop at
runtime did nothing on Godot's QOA-compressed WAV import, so every loop played once and stopped
(the autocannon "plays for a second, then cuts out", fixed 2026-12-08). **A new loop sound needs
`edit/loop_mode=2` in its .import** (then reimport). A loop that is fading out (e.g. the autocannon
between targets, gaps up to 0.25 s count as continuous) resumes instead of restarting.

## Scene changes fade out (2026-12-09, user)
Leaving a battle (to the loadout, a replay or back) used to let its sounds run on into the
transition and stop abruptly when the battle closed. The scene buses (Ship, External, Explosion,
Ambience) now route through a **Game** bus (Ui goes straight to Master: menu clicks stay
audible). When `main.gd` starts a view switch (`_swap`), `Sfx.fade_scene()` fades Game out over
`Sfx.SCENE_FADE` (0.4 s, longer than the 0.15 s visual switch-off so it is heard as a fade), stops
the players that were sounding when it began (loops included; `stop_loops` leaves those to the
fade), waits 0.15 s for reverb tails, and ramps Game back up over 0.2 s. `Sfx.leaving` (start to
midpoint) keeps the old `BattleAudio` quiet. Sounds the new scene starts during the fade are
only quieter for a moment, not stopped.

**Spill fix** (2026-12-23, user: battle sounds sometimes ran on into the loadout screen): the
old battle still runs one last frame after the midpoint clears `Sfx.leaving`, and one-shots it
started then (an `autocannon_tail`, measured still playing at full volume 1 s into the loadout)
weren't in the fade's snapshot. Now `BattleAudio.muted()` is also true once its battle is queued
for deletion, and `main.gd` calls `Sfx.claim_old_scene()` at the midpoint, just before the new
scene goes in: everything then playing on the game buses joins the fade's stop list (stopped at
once if no fade is running). Checked: two battle exits, nothing playing 0.5 s after the switch.

`Sfx` plays nothing in headless runs (tests): the dummy audio driver never mixes, so stopped
playbacks were never released and showed up as leaked streams at exit.

## Code
- `scripts/autoload/sfx.gd` (`Sfx` autoload): creates the buses (External gets a low-pass),
  loads `res://assets/sfx/<name>.wav` on demand (loop points set for the `*_loop` names and
  `railgun_charge`), a pool of 24 one-shot voices (`Sfx.play`), keyed loops that fade out when
  switched off (`Sfx.loop`), and a click on every button / dropdown in the game.
- `scripts/battle/battle_audio.gd` (`BattleAudio`, one per battle): polls state each frame for
  loops and edge-triggered warnings, and receives one-off events from the simulation
  (`Battle.on_weapon_fired`, `on_ship_hit`, `launch_interceptor`, `launch_swarm`,
  `deploy_flares`, `spawn_coolant`, `spawn_aps_kill`, `_end`, `Ship._die`,
  `Projectile.destroy_by_pd`). Muted in the headless replay check, while paused, and in replays
  above 3x speed.
- `tools/sfx_build.py`: builds every sound (cuts, filters, crossfaded loops, normalisation,
  synthesis) from `assets/sfx/source/` with ffmpeg; no Python packages. Re-run after changing a
  recipe. `assets/sfx/source/` has a `.gdignore` (sources aren't imported or exported).
- Credits: `assets/sfx/CREDITS.md` (all freesound sources CC0; the drive is the user's own file).

## Main drive (2026-12-16, user's own file; every engine except Pulse)
One recording, supplied by the user: "Rocket engine. Steady rumble. Flame Crackle"
(`assets/sfx/source/engine_rocket.ogg`, converted from their `engine.wav`, 35 s: a ~1.3 s swell,
then a steady roar with flame crackle to the end, no shut-down), cut three ways by
`tools/sfx_build.py`, all low-passed to 3 kHz (heard through the hull), with the low end
boosted +9 dB around 90 Hz for more rumble (user, 2026-12-16; the cut-off's rumble layer too). Pulse has no drive loop (`orion_pulse` per pulse). History:
Sanderboah's "Rocket launch" (freesound 803852) 2026-12-08 to 2026-12-16, given +9 dB at 90 Hz
the same day before it was replaced.
- `drive_ignite`: 0.25-1.9 s, the swell up to full roar, fading out as the loop takes over.
- `drive_loop`: 2-34 s of steady roar, crossfaded over 1 s into a seamless 31 s loop. It fades **Overburn** (2026-12-17, user): the loop plays `BattleAudio.OVERBURN_DB` (6 dB) louder while it runs.
  in over 0.9 s when the drive lights (`Sfx.loop` fade_in).
- `drive_shutdown`: the recording doesn't shut down, so the cut-off is built from 1.6 s of burn
  (20 s on): full roar for 0.1 s, then an
  exponential decay (0.32 s) while the full band crossfades to the low rumble (< 450 Hz) over
  0.25 s: the treble goes first, like a real cut-off felt through the structure.

Victory / defeat stings were removed 2026-12-08 (user). In the **replay free camera** every Ui
sensor sound is off (missile warning, railgun warning, overheat alarm, ability ready / charge
ticks, HUD blips; `BattleAudio.sensors()`, user 2026-12-08): there is no cockpit there. Ship and
external sounds still play, heard from the followed ship.

## Ship explosion (2026-12-08, user's file)
`assets/sfx/source/user_ship_explosion.wav` (supplied by the user; 12.7 s, 22.05 kHz mono), used
uncut as `ship_explosion` so its timing holds. Measured (10 ms windows): a lead-in rumble from
0.10 s, **the blast at 0.51 s** (sharpest rise; loudest sample at 0.53 s), secondary booms at
1.43, 1.68, 2.20 and 2.76 s, then a rolling tail to ~11 s. The ship breaks apart at the blast and
throws smaller explosions at the booms (`Ship.CRIPPLE_TIME`, `Ship.AFTERSHOCKS`). Replaces the
earlier `explosion_own` / `explosion_far`.

Removed with their features: `aps_zap` (2026-12-09), `flak_shot`, `jammer_loop`, `overclock_loop`, `coolant_vent`,
`overheat_alarm`.

## What makes a sound
| Event | Sound | Bus |
|---|---|---|
| (Per-weapon fire sounds since 2026-12-17: `WeaponDef.fire_sound`, "stream" = the autocannon stream loop and tail, "" = the kind's default; named one-shots went with the coilgun, cannon and torpedo, 2026-12-17) | | |
| ~~Coilgun round~~ (2026-12-17; removed with the coilgun the same day) | `coilgun_shot` per round of a burst: a high-voltage bang (415960) pitched up 1.3x, gated to ~40 ms, a 180 -> 80 Hz knock, saturated | Ship / External |
| ~~Cannon shell~~ (2026-12-17; removed with the cannon the same day) | `cannon_shot`: the cannon recording (162260) pitched up 1.35x, gated to ~0.15 s, a 95 -> 45 Hz thump, saturated | Ship / External |
| ~~Torpedo launch~~ (2026-12-17; removed with the torpedo the same day) | `torpedo_launch`: the missile launch (398213) slowed to 0.72x | Ship / External |
| Thruster Overburn (2026-12-17, user) | `thruster_burst` on activation (RCS puff recording 131302 at 0.8x, a noise burst and a 120 -> 60 Hz knock, saturated); the RCS hiss 9 dB louder at 0.85x pitch while it runs (`BattleAudio.THRUSTER_OB_DB`); `thruster_cutoff` (a falling hiss) when it ends | Ship (ours) / External (theirs, blast only) |
| Railgun charging (pitch rises with the charge) | `railgun_charge` loop; at 80% charge the **top-off** chirp `railgun_topoff` (a click and two rising chirps; it fires by itself at 100%, so no "ready" sound at full; 2026-12-17, user) | Ship / Ui |
| Railgun charge cancelled (2026-12-17, user) | `railgun_powerdown`: the charge whine spinning down (0.6 s of the charge loop slid 1.0x -> 0.3x) and a short fizzle (jensfelger's 160 kV sliding discharge, freesound 367458), at the charge's last pitch; when a charge ends without a shot (`BattleAudio._rail_fired_at`) | Ship |
| Thruster Overburn (2026-12-17, user) | `thruster_burst` on activation (the RCS puff recording, freesound 131302, at 0.8x with a noise burst and a 120 -> 60 Hz knock, saturated; -2 dB); the RCS hiss loop `BattleAudio.THRUSTER_OB_DB` (9 dB) louder at 0.85x pitch while it runs; `thruster_cutoff` (a falling high hiss, 0.35 s) when it ends | Ship (ours) / External (theirs, blast only) |
| Railgun shot | `railgun_shot` since 2026-12-17 (user: like the Lorentz plasma cannon firing in LightningOnDemand's video, a Marx capacitor bank discharge; then "more punchy, more like a gunpowder weapon" the same day): the old cannon recording (qubodup, freesound 162260, the shot before) gated to a 0.6 s boom for the gunpowder body, two real high-voltage spark bangs 4 ms apart on top for the crack (follytowers' "high-voltage-discharge" 2 and 1, freesound 415962 / 415960, gated away from the steady hiss the recordings carry), a heavy recoil (55 -> 38 Hz sub, 140 -> 55 Hz knock), the rails ringing quietly (the "ding": five inharmonic partials 410-5480 Hz sagging 3%, -19 dB; removed and put back the same day, user), hard saturation (2.4) compressing it into one punch; ~0.15 s near full level, then a 0.5 s fall. **Heavier and echoier** (same day, user): the cannon boom pitched down to 0.88x and gated longer (0.7 s), the sub dropped to 48 -> 30 Hz ringing 0.3 s, and four echoes 0.12 / 0.27 / 0.45 / 0.66 s later at -7 / -11 / -15 / -20 dB, each low-passed harder (2.6 kHz down to 700 Hz) so the tail darkens as it rolls off; 2.1 s in all. **Heard from outside the hull** (same day, user): the gun is outside the ship, so the shot reaches us through the plating: low-passed twice at 1.3 kHz (the crack comes through as a dull slam, a trace of it kept at -20 dB), plus the plating ringing (five inharmonic panel modes 68-340 Hz, decaying 0.6-0.18 s, sagging 4%), and the echoes darker to match (1.4 kHz down to 500 Hz); 2.3 s, and played 3 dB louder (0 dB) since muffling cost ~4 dB of loudness. A punch-through sound for railgun hits on our hull (`rail_punch`: a bang and escaping air) and enemy charge ticks after `rail_warning` (faster as their charge filled) were removed the same day (user). **Ours plays on the Explosion bus** (7 kHz, not the Ship bus's 2.8 kHz; the muffling is in the recipe instead) at 0 dB; pitch varies +-5% per shot | Explosion (ours) / External (theirs) |
| Autocannon firing (the ~29/s stream) | **Settles** 7 dB lower after 1.5 s of firing at the same missile(s), back up at once on a new target, full level when firing at a ship (2026-12-09, user: PD played at full level almost constantly; `BattleAudio._pd_settle_db`). `autocannon_loop` (**since 2026-12-17 Seidhepriest's "M61A2 Minigun"**, freesound 611449, CC0, 4.6 s: spin-up to 0.8 s, a steady stream 0.85-3.0 s, then the stop and spin-down; the loop is its steady 0.9-3.0 s stitched into 3 s by `stitch_loop`, the tail its stop and spin-down from 2.95 s, both low-passed to 5 kHz. Played at -9 dB (`AUTOCANNON_DB`; the user's own burst recording, used 2026-12-16, needed -5 to be heard, the Phalanx one sat at -14). Before: Phalanx CIWS recording, its steady 0.25-1.30 s, measured per band: the gun winds down from 1.35 s, so the earlier 0.2-1.75 s loop seemed to restart the burst every 1.5 s) while firing. Since 2026-12-08 that 1 s is **stitched** into a 2.85 s loop from random 0.22-0.4 s slices, each spliced where the waveform matches best (normalised correlation) with a 6 ms crossfade, the end spliced into the start the same way (`stitch_loop` in the build script): the 0.93 s loop's 0.12 s crossfade phased and its short cycle was audible as "a wave sound pattern", gaps up to 0.35 s counting as continuous; `autocannon_tail` (the burst's end and echo) when it stops. The loop was 1.0-3.2 s until 2026-12-08: half of it was echo, so the gun seemed to cut out every 2 s | Ship |
| Missile launch | `missile_launch` | Ship / External |
| Main drive | pitched by the engine module (`ModuleDef.drive_pitch`: Torch 1.0, Vector 1.3 (removed 2026-12-22), Cold-gas 0.85; 2026-12-09); `drive_ignite` when it lights, `drive_loop` fading in under it (louder with the throttle), `drive_shutdown` when it stops; the ignition is cut short if the burn ends first, so taps don't stack | Ship |
| Orion drive pulse (2026-12-09) | `orion_pulse`: the 120 mm mortar shot (freesound 854478, once the APS sound) at 0.75x pitch, a deep 48 -> 24 Hz thump, soft saturation, 1.2 s; quieter for smaller charges | Ship (ours) / External (theirs) |
| RCS | `rcs_puff` when a translation burn starts, and `rcs_loop` (a cold-gas hiss: the recording's steady 0.42-0.70 s stitched into 2 s over filtered noise) for as long as any thruster fires, translation or rotation, at a level following `Ship.rcs_level`; both +5 dB with the Cold-gas engine (`ModuleDef.rcs_db`). The hiss was added 2026-12-09 (user: the RCS sound didn't play continuously) | Ship |
| Interceptor / swarm launch (per pair) | `interceptor_launch` / `swarm_launch` | Ship / External |
| Flares | `flares_launch` | Ship / External |
| **Hit on our own hull** (2026-12-09, user's pick) | `hit_metal` (Johnnyfarmer's "Metal Boom", freesound 209772: its hit and 1.3 s of ring), louder and lower the bigger the hit (-3 -> +5 dB, raised 5 dB 2026-12-09 user "louder"; pitch 1.1 -> 0.85 up to 40 damage); autocannon-sized hits (<= 3) the 0.35 s cut `hit_metal_short` at -5 dB | Ship |
| **Heavy damage at once** (2026-12-09, user's pick) | `hull_stress` / `hull_stress_2` (felix.blume's mast struck, contact microphone, freesound 155576: its first strike (0.2 s) or second strike (25 s) and 6.3 s of ring, fading; **varied** since 2026-12-17, user: one of the two at random, pitch 0.85-1.1x, level +-2 dB, `Sfx.pick` / `Sfx.vary_db` on Sfx's own RNG), when the listening ship loses 25% of its max Integrity within 2 s (a railgun hit does it), **on top of itself** since 2026-12-17 (user: several missile hits in a row should each trigger it; the damage that triggered it is used up, so each groan needs its own 25%, and only hits in the same 0.15 s count as one; was at most once per 6 s) (`BattleAudio.STRESS_*`); on the **Explosion** bus with Ship / External ducked under it, low-passed only at 8 kHz in the recipe (clearer, 2026-12-09 user; was the Ship bus at +3 dB); 0-2 times per duel in three test duels | Explosion (dedicated player) |
| Hit on the other ship, by damage: <=3, <15, <35, more (our own hull used these until 2026-12-09) | `hit_light` / `hit_medium` / `hit_heavy` / `hit_railgun`: since 2026-12-08 (user: "more beefy and less like soft chimes") each is a pitch-dropping low thump + a noise crunch (+ recorded impacts for the bigger ones), soft-saturated; the light hit was a ringing struck-plate ping | Ship (us) / External (them) |
| Missile shot down by PD | `pd_pop` | External |
| Ship destroyed | `ship_explosion` (user's recording, 2026-12-08; the ship stays crippled until its blast at 0.51 s, `docs/ships.md`). Since the same day on its own **Explosion** bus (light: EQ +2/+3/+1/0/0/-3, low-pass 7 kHz, reverb 0.6/0.5/0.25, +3 dB; no distance fade, the enemy's -3 dB) while Ship and External **duck** 8 dB for 2.5 s and recover over 1 s (`Sfx.duck`): it was muffled and fading under the gunfire (user: "cannot hear the ship explosion clearly") | Explosion |
| **Close pass** (2026-12-20, user: "should we add a fly-by sound"; a whoosh would break "heard through the hull", so it is **sensor feedback**) | `flyby_loop` (synthesised: detuned 48 / 72 / 97 / 145 Hz sines with a slow beat over a rumble of low-passed noise, soft-saturated, a 3 s seamless loop) while the nearest enemy is within 10 km (6 km at first) at over 700 m/s relative (`BattleAudio._flyby`, `FLYBY_*`): louder as it nears (30% at the edge to full at 0 m, up to +3 dB with speed; squared proximity from -22 dB at first), pitched up while closing and down after (x0.55-1.5, from the closing speed's share of the relative speed), fading in over 0.4 s and out over 0.8 s. At closest approach (closing turns to opening) inside 6 km (`FLYBY_PASS_RANGE`; 2.5 km, then 4 km the same day: the Jouster's ~3 km passes missed it): `flyby_pass`, a 0.25 s swell of low noise into a deep falling whump (78 -> 34 Hz), louder the closer. **Made audible** the same day (user: "cannot hear them ingame"): both had almost all their energy under 300 Hz, which small speakers and headphones barely play, and sat on the External bus (1.2 kHz, -4 dB) at -4 dB: the recipes gained a mid body (the drone a beating 190-390 Hz layer and 300-1200 Hz noise, harder saturation; the whump a 300-1500 Hz rush and a falling 420 -> 150 Hz tone; about +6 dB above 300 Hz), and both moved to the **Explosion** bus (7 kHz, light treatment) at `FLYBY_DB` 0. **Then softer** (same day, user: "make them sound more soft"): light saturation (1.15 / 1.1, were 2.2 / 2.0), the noise bands quieter and darker (drone 300-800 Hz at -14 dB, the whump's rush to 900 Hz at -9 dB), rounded attacks on the whump and its falling tone (50-60 ms, was a 1 ms click), everything low-passed at 1.8 / 1.6 kHz (almost nothing left above 2 kHz, -42 dB), `FLYBY_DB` -2, the pass whump 2 dB lower, the drone fading in over 0.8 s and out over 1 s, near misses 2 dB lower with a gentler pitch fall (1.3 / 1.2 -> 0.7x) and a 0.2 s fade-in. **Each fly-by differs** (same day, user): when the drone starts it rolls, on Sfx's own RNG, a pitch x0.85-1.15 (`FLYBY_VARY_PITCH`), a level +-2 dB (`FLYBY_VARY_DB`) and how far the pitch bends between closing and opening (0.18-0.45 of the closing share, was a fixed 0.3; `FLYBY_BEND`); the whump takes the same pitch and level, plus its own +-10% (`FLYBY_VARY_PASS`). Not in the replay free camera (sensors) | Explosion |
| ~~Near miss~~ (2026-12-20, user; **removed the same day**, user: "make it only for ship fly-bys") | An enemy railgun slug or a missile homing on us passing close without hitting played a crack and zip (`near_miss_rail` / `near_miss`), then the fly-by whump and a falling burst of the drone; detection tested the closest approach on the segment between frames | (none) |
| Every missile launched at us | `missile_beep` (the old warning recording's first beep) at 1.4x pitch, -16 dB, its own player: **one chirp per missile**, swarms included, queued 0.05 s apart so a pair launched together is two chirps (2026-12-09, user; first version: at most one per 0.5 s). The `missile_warning_loop` it replaced played almost constantly | Ui |
| A **leaker** about to hit: a missile homing on us with under 2 s to impact (closing speed + motor) that no interceptor and no PD gun of ours is on | `missile_beep` at -10 dB, pulsing from every 0.5 s to every 0.12 s as it closes (`BattleAudio._missile_alerts`). Measured: beeping 9-18 s of 72-82 s duels (every missile under 4 s: ~60 s) | Ui |
| An enemy railgun starts charging at us | `rail_warning`: two heavy buzzes, the factory warning buzzer (freesound 832414) at 0.72x pitch, bass +8 dB, saturated, 1.5 s (2026-12-09, user: hard to tell from the missile beeps, which come from the same recording it used; before that the missile warning made heavier, and synthesised rising pulses) | Ui |
| Ability ready again / a charge back | `ability_ready` / `charge_tick` | Ui |
| Ability key pressed while not ready | `denied` | Ui |
| New HUD event line or warning | `blip` | Ui |
| An enemy ability used (its `<ability> active / launched` line appears, `hud.md`), except its interceptor launches (silent, user 2026-12-09) | `blip_heavy`: the blip at 0.7x pitch, bass +9 dB, a soft low thump, light saturation (2026-12-09, user: "heavier") | Ui |
| One of our abilities used (every activation, `Ability.uses`: spammed flares blip each time, held interceptors once per launch; until 2026-12-09 once per 2 s per slot, so spammed flares blipped once) | `blip` at -7 dB on its own player, several in a row spaced 0.12 s apart so each is heard (`BattleAudio._ability_blip`; user 2026-12-09: pings were lost when using abilities quickly) | Ui |
| Any button or dropdown, and custom clickable controls (pointing-hand cursor, e.g. opponent cards) | `ui_click` on click (-6 dB), the same click quieter on hover (-13 dB, user 2026-12-08; not on disabled buttons) | Ui |

Not done yet: music, distinct sounds for the enemy's abilities beyond the launch sounds, volume
settings in a menu. The picks were made from measurements (length, loudness, low/high balance)
without listening: audition them and swap via `tools/sfx_build.py` (alternates already
downloaded are listed in CREDITS.md).

## Signal lost (2026-12-17, user)
When the player's ship blows up in a live battle the view cuts to black (`hud.md`) and
`Sfx.muffle(true)` enables a 260 Hz low-pass on the Game bus (`MUFFLE_HZ`), so the explosion and
everything after it is a low, muffled rumble; `scene_changed()` turns it off.
