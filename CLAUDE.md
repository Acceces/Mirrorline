# CLAUDE.md — Mirrorline

Read this first, then the relevant file in `docs/`. **Keep docs current:** any change to
code, data, controls or design decisions must update the matching doc in the same change
(and the Decisions log in `docs/vision.md` when a design call is made).

## What this is
**Mirrorline** (renamed from TestHardScifi 2026-12-18, user; the name comes from the lore: a
network's beam onto a ship's sail, `docs/lore.md`). The GitHub repository is `Acceces/Mirrorline`;
the project folder is `~/Mirrorline` (was `~/UntitledMafiosoGame/TestHardScifi` until 2026-12-18).
A Godot 4.7 roguelike with hard sci-fi space combat (The Expanse, Children of a Dead Earth,
Nebulous: Fleet Command as references) played at Armored Core pace.
Three layers are planned: **3D battles**, a **2D map** between battles (hybrid orbital chart,
see `docs/map.md`) and **meta progression**. The combat layer exists, driven by a skirmish test
bench, and since 2026-12-24 the map's first step: NEW GAME starts a **run** (`docs/run.md`) on a 3D
solar map (`docs/map.md` "Built: first step"), without economy, factions or saving yet.

## Run it
```bash
godot --path .                      # main menu -> skirmish setup -> battle
godot --path . -- --autostart       # straight into the default battle
godot --path . -- --skirmish        # skip the main menu, open the skirmish setup
godot --headless --fixed-fps 30 --disable-vsync --path . -- --autostart --autopilot --log --exit-on-end --max-time=240   # fast unattended soak (~30 s)
```
More flags and the screenshot workflow: `docs/debugging.md`.
After adding/renaming a `class_name` script, run `godot --headless --path . --import` once
so the global class cache is rebuilt (otherwise headless runs fail to resolve classes).

## Layout
| Path | Contents |
|---|---|
| `scenes/main.tscn` | Only scene. Everything else is built in code. |
| `scripts/main.gd` | Top-level flow (skirmish <-> battle, run: map -> battle -> reward), debug CLI flags |
| `scripts/run/` | `RunState` (the run: ship, clock, rewards; `docs/run.md`), `SolarMap` (regions, places, travel times; `docs/map.md`) |
| `scripts/autoload/` | `GameDB` (loads data by id), `Controls` (all input bindings) |
| `scripts/data/` | Resource classes: `WeaponDef`, `HullDef`, `ModuleDef`, `SkillLevel`, `Personality`, `PilotProfile` |
| `scripts/battle/` | `Battle` (manager), `Ship`, `Ability`, `Decoy`, `TechView` (replay technical mode), `FightLog` (per-battle log, `docs/fight_log.md`), `WeaponMount`, `Projectile`, `FireControl`, `PlayerController`, `AIController`, `BattleCamera`, `DustField`, `LensFlares`, `PostFx` (the mood of each place), `ShipModelBuilder`, `HullShapes` (angular armour shapes, also the flagship's), `WreckCutter` (jagged wreck tears), `Fx` |
| `scripts/ui/` | `UiStyle` (tokens, theme, draw helpers), `Tooltips` + `TooltipView`, `ConsolePanel`/`ConsoleCard`/`ConsoleSection`, `HudPanel`, `ScreenTransition`, `InfoText`, `BattleHUD`, `TargetingWindow`, `SkirmishMenu`, `MapView` + `MapModels` (the solar map), `FlagshipView` + `FlagshipModel` (the flagship's screen, `docs/flagship.md`), `RewardView`, `RunEndView`, `ShaderWarmth` (compiles the large shaders in the background from the start, `docs/sky.md` "Compiling") |
| `assets/fonts/` | Quantico (SIL OFL), the project font |
| `assets/map/` | Real ground of Earth, the Moon and Mars for the map, built by `tools/planet_maps.py` (`CREDITS.md` there) |
| `shaders/starfield.gdshader` | Procedural sky |
| `shaders/sky_*.gdshader` | The sky at a place on the map, with `scripts/ui/location_sky.gd` (`LocationSky`), in battle and on the flagship screen (`docs/sky.md`) |
| `shaders/planet.gdshader`, `map_*.gdshader` | The map: small planets and moons, and its backdrops (`docs/map.md` "Look") |
| `data/weapons|hulls|modules|skills|personalities|pilots/*.tres` | All tunable content |
| `docs/` | Feature documentation (index: `docs/README.md`) |

## Git (user rules)
- **No Claude attribution, ever:** no `Co-Authored-By: Claude ...` trailer and no
  "Generated with Claude Code" line in commit messages or PR descriptions. Commits are the
  user's (`Acceces`). Also enforced by `.claude/settings.json` (`attribution` empty, no session
  link). The history has none (checked 2026-12-09).
- Commit or push only when the user asks ("commit and push").

## Conventions
- Units: metres, seconds, m/s. Ship forward is **-Z**, up **+Y**.
- Content ids are plain `String`s (not StringName) everywhere; dictionaries keyed by String.
- New content = new `.tres` in `data/…`; `GameDB` picks it up automatically. See `docs/data.md`.
- Simulation runs in `Battle._process` with a fixed order (`docs/combat.md`); no Godot
  physics bodies are used — hit tests are custom swept segment-vs-box.
- Input actions are registered in `scripts/autoload/controls.gd`, mirrored in `docs/controls.md`.
- Sound is presentation only (`Sfx` autoload, `BattleAudio`): never touch gameplay state or the gameplay RNG from it (`docs/audio.md`).
- Firing: mounts never read keys. `Ship._resolve_fire` sets each mount's fire level (auto-fire,
  `manual_fire` (LMB) for the railgun, `ai_fire_all`); fire groups were removed 2026-12-07.
- **Equipment philosophy** (2026-12-22, user): every loadout option (module, gear) changes a rule of
  how the ship plays, like the Pulse drive, not just a stat; multipliers only come with a rule.
  Armour thickness is the one slider exception. See `docs/vision.md` pillar 5, `docs/modules.md`.
- Placeholder art is primitive meshes declared in `HullDef.model_parts`.
- **3D effects follow `docs/visual_style.md`** (thin lines, tiny points, fragments not
  fireballs, colour only as accents).
- **All UI follows the Field Console style in `docs/ui_style.md`** (tooltip and name texts: its "Writing style" rules) (ported from the user's
  Riven Meridian project). Use `UiStyle` tokens/helpers only, attach tooltips with
  `Tooltips.attach` / `Tooltips.compose`, animate every appearance (< 0.4 s, sharp edges), and
  set `theme = UiStyle.theme()` on each view's root Control.
- Git remote: `https://github.com/Acceces/Mirrorline.git` (renamed from `TestHardScifi` 2026-12-18; GitHub redirects the old URL) (branch `main`; SSH push fails host-key verification on this machine).

## Current state (2026-12-05)
Combat vertical slice: 1 hull (Harrow), duel opponents built from a skill level (Rookie / Regular / Veteran / Elite / Ace) and a personality (Brawler / Marksman / Dancer / Bulwark / Jouster) that assembles its kit (`docs/ai.md`, 2026-12-17; replaced the Rival and Wildcard),
3 weapons (spinal: railgun; turret: autocannon; cells: Missiles; a coilgun, cannon and torpedo were added and removed 2026-12-17; flak removed 2026-12-08), no APS (removed 2026-12-09); modules (`docs/modules.md`): engine (Torch spools up / Cold-gas weak drive and strong RCS / Pulse dashes, 2026-12-22; Vector removed the same day), core (Standard / Riposte / Glass / Surge, since 2026-12-20; set replaced 2026-12-22, Feedback became Riposte 2026-12-23), armour (a 5-step thickness setting since 2026-12-18; types (Reinforced / Whipple Shield / Ablative) removed 2026-12-19), damage control (Repair Drones (default; Repair Crews until 2026-12-20) / Emergency Patch) and charge rack (Standard / Cycle / Stockpile: rules for the charge pool, 2026-12-23; Overdraft removed the same day), one slot each, the same on every ship (fire control removed and sensors rejected 2026-12-15: modules must be visible in play); ability slots by category, all gear paying from one charge pool per ship (10, one back every 4 s; each gear a cost, 2026-12-23) (4 open gear slots since 2026-12-23, any gear in any slot, each gear once: Interceptors, Missile Swarm, Flares (Reactive Plating and its replacement the Pulse Laser removed 2026-12-23), Kick, Engine Overburn, Thruster Overburn; slots were per category (2 Cells, 1 Countermeasure, 1 Booster) before; `docs/abilities.md`); duels are a frontline battle in the gap between the ships (`docs/frontline.md`),
Integrity (fragile, glass cannon), point defense, no heat (removed 2026-12-08), unlimited propellant in battle, Shift main drive only (no RCS), break-apart wrecks, nose tracking, telescope
auto-fire (railgun included), all battle readouts in the overlay around the target (`docs/hud.md`; telescope removed), Expanse-style long-lens camera, AI, HUD.
UI restyled to the Field Console style with structured tooltips and transitions.
Weapons auto-fire by hit odds; spinal guns fire while LMB is held (the railgun charges; LMB also faces the target; double-click locks facing); RMB = match velocity (hold or double-click to lock) (fire groups removed 2026-12-07).
Sound effects since 2026-12-08 (`docs/audio.md`: Freesound CC0 + synthesised, built by `tools/sfx_build.py`). A run on the solar map (`docs/run.md`, `docs/map.md`, 2026-12-24): travel, clock, duels, rewards, repairs (since 2026-12-25 stations and guarded places are off, `SolarMap.with_places`, so runs have no duels for now). Not built yet: system damage, utility slot, map economy / factions / hunters, meta progression, saving, music. See `docs/roadmap.md`.

## Determinism (replays depend on it)
Battles are re-simulated for replays (`docs/replay.md`). Gameplay randomness must use
**`Battle.rng`** (seeded per battle; its state goes into rewind snapshots; since 2026-12-08, was
the global RNG) or an AI's own `rng`; never the global `randf()` / `randi()` in simulation code.
Anything purely visual must use `Fx.vrng` (`Fx.vrandf` / `vrand_range` / `vrand_unit` / `vspread`).
New simulation state must be a script variable on a simulation object (Ship, WeaponMount,
Ability, AIController, Projectile, Decoy) or saved explicitly in `SimSnapshot`, or replay rewind
will drift; key cross-step state by `Projectile.uid`, never by instance id. Run `--replay-test
--rewind-test` after touching simulation code.
Simulation code must test `.alive`, never just `is_instance_valid()`: removed projectiles are freed at
the end of the rendered frame, and a full-speed replay runs several steps per frame.
Presentation code (HUD, `BattleAudio`, effects) reading a simulation reference such as
`engaged_target` or `target` must check `is_instance_valid()` first: the replay tests mute audio,
so they don't catch a freed reference there (a watched replay crashed on one, 2026-12-09; from the
editor the debugger stops the game, which looks like a freeze).
Run `--replay-test` after touching simulation code (several runs: divergences can be intermittent).
**Floating origin:** `Battle._recenter_world` shifts the whole world back toward the origin at the
start of a simulation step once the fight drifts more than 8 km out (32-bit positions lose
precision far out). Any new state that stores a **world-space position** (not a direction or a
velocity) must be shifted there too (`docs/combat.md`).
