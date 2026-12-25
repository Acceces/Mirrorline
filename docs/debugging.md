# Debugging and testing

## Command-line flags
Pass after `--` (parsed in `scripts/main.gd`):

| Flag | Effect |
|---|---|
| `--autostart` | Skip the menu and launch the test config (default loadout and abilities in a duel against an Ace of random personality) |
| `--modules=a,b` | Fit these modules by id, any group (e.g. `vector,dc_patch`; `docs/modules.md`). `--engine=ID` still fits an engine |
| `--autopilot` | The player ship is flown by the AI (no input needed) |
| `--seed=N` | Fixed battle seed; with `--fixed-fps 30` a windowed run plays exactly the same battle as a headless one (screenshot a moment found headless) |
| `--flee` | With `--autopilot`: the player ship burns straight away from its target at full thrust (missile pursuit test; pair with `--pd=cells` and no PD weapons) |
| `--log` | Print one line of every ship's state every 2 s (I=integrity, H=heat, d=distance to player, then the AI intent and relative speed) |
| `--run` | Start a run (`run.md`) instead of the main menu; `--seed=N` sets the run seed |
| `--run-view=V` | With `--run`: open `system` (or its `inner` / `outer` view), a region id (`jupiter`), a body in it (`jupiter.Io`), `flagship` (its screen), `reward` or `end` (screenshots; reward and end fake a result) |
| `--run-act` | With `--run-view=REGION`: do the view's action (a transfer there) |
| `--run-autoplay` | With `--run --autopilot`: play unattended through the map (next guarded place, first reward, leave each battle 1 s after it ends) until lost or `--run-fights=N` wins (6); `--kill-at=3` makes every fight a quick win; `--max-time` caps each fight. While the map has no places (`map.md`): transfers from Earth to Neptune, then quits |
| `--post=N` | Start with post-processing grade N (0 Baseline, 1 Jupiter; F2 cycles in battle, `visual_style.md`) |
| `--gear=interceptors,swarm,flares,kick` | Fit this gear in the player's gear slots, in key order (`docs/abilities.md`; repeats and unknown ids dropped). Replaced `--cells` and `--boosters` 2026-12-23 with the open gear slots |
| `--autopilot-pilot=ID` | With `--autopilot`: the pilot profile flying the player (`data/pilots/ID.tres`, default `average`); `test_kiter` is a nose-on railgun sniper that fires at any odds and keeps 28-34 km on thrusters (AI range tests, `ai.md`) |
| `--perf` | Print frame stats every 2 s: fps, frame avg / max, simulation time per frame (avg / max), draw calls, objects, nodes, projectiles and flares (with peaks), and render CPU / GPU time. Use a real window and `--disable-vsync` |
| `--opponents=ace:brawler,rookie:random` | Override the opponents for `--autostart`, `skill:personality` each, either may be `random` (more than one only for testing) |
| `--screenshot=PATH` | Save a PNG of the window after `--shot-delay` seconds (default 5), then quit. Needs a real window, not `--headless` |
| `--shot-delay=SEC` | See above |
| `--quit-after=SEC` | Quit after SEC seconds |
| `--duel=SKILL:PERSONALITY` | Start a duel against that opponent right away (e.g. `ace:brawler`, `veteran:random`; default loadout); prints `[Summary]` lines at the end |
| `--joust` | With `--autopilot`: the player flies high-speed passes (burns at the target to 3.5 km/s closing, coasts nose-on through, turns back from 25 km), like the user's logged fights (`ai.md`) |
| `--swarm-every=SEC` | With `--autopilot`: the player launches its Missile Swarm (if fitted and ready) every SEC s from 6 s, to test the AI's missile defence (`ai.md`) |
| `--armour-thickness=N` | Your armour thickness step, -2..2 (`modules.md`), for the battle and the skirmish setup |
| `--fight-log` | Write a fight log even with `--autopilot` (`fight_log.md`) |
| `--replay-speed=N` | Play a watched replay at a fixed speed N (with `--replay-file`; performance tests, e.g. with `--perf`) |
| `--replay-file=PATH` | Watch a replay saved with a fight log; with `--exit-on-end --replay-test`, check it at full speed (`fight_log.md`) |
| `--replay-test` | With `--exit-on-end`: after the battle, replay it at full speed and report `MATCH` / `MISMATCH` (`replay.md`) |
- `--rewind-test` (with `--replay-test`): after the replay ends, restore the middle rewind snapshot and replay to the end again; both ends must MATCH (`docs/replay.md`, Rewind).
| `--skirmish` | Open the skirmish setup instead of the main menu (`--loadout` implies it) |
| `--exit-on-end` | Quit as soon as the battle has a result |
| `--max-time=SEC` | With `--exit-on-end`: quit after SEC battle seconds even without a result (stalled soaks) |
| `--kill-at=SEC` | Destroy the player's target after SEC seconds (wreck / break-apart screenshots) |
| `--show-help` | Open the F1 controls drawer at battle start (UI screenshots) |
| `--pause-at=SEC` | Pause the battle after SEC seconds (UI screenshots of the pause panel) |
| `--cam-distance=M` | Start the battle camera M metres out (250-2500; zoom checks, e.g. the dust at max zoom out) |
| `--loadout=dorsal:autocannon,cells:guided_missile` | Override hardpoint weapons for `--autostart` |
| `--pd=dorsal,ventral` | Switch PD mode on for these hardpoints (with `--autostart`) |
| `--sun-ahead` | Aim the sun just up-right of the starting camera view (lens flare checks) |
| `--sky=saturn`, `--sky=earth.Moon` | Fight in low orbit there (`sky.md`; with `--autostart`); `--sky-hours=H` sets the date |

## Recipes
```bash
# Unattended soak test, fast-forwarded: --fixed-fps 30 --disable-vsync runs the simulation as
# fast as the CPU allows (~240 battle-seconds in ~30 s). Prints the result line.
godot --headless --fixed-fps 30 --disable-vsync --path . -- --autostart --autopilot --log --exit-on-end --max-time=240

# Duel balance: one opponent vs the average-pilot autopilot, ends with [Summary] lines
godot --headless --fixed-fps 30 --disable-vsync --path . -- --duel=ace:random --autopilot --exit-on-end --max-time=240

# Wreck check: kill the target at 6 s, screenshot 0.5 s later
godot --path . -- --autostart --kill-at=6 --screenshot=/tmp/wreck.png --shot-delay=6.5

# Visual check: opens a window for ~8 s and writes a screenshot
godot --path . -- --autostart --autopilot --screenshot=/tmp/shot.png --shot-delay=8

# Rebuild the class cache after adding class_name scripts
godot --headless --path . --import
```

UI check: `godot --path . -- --autostart --autopilot --show-help --pause-at=5 --screenshot=/tmp/hud.png --shot-delay=7`

## Performance (2026-12-09)
User report: FPS drops when many missiles, flares and rounds fly at once. Measured with
`godot --disable-vsync --path . -- --autostart --autopilot --seed=3 --perf --quit-after=60`:
- **Before:** at 400-550 projectiles the simulation alone took 40-60 ms a frame (14-25 fps),
  almost all of it in `Projectile.collide`: every PD gun round scanned **every** projectile
  (hundreds of other rounds) for missiles each step, so the cost grew with the square of the count.
  Rendering was ~3 ms.
- **Fix:** `Battle.missiles` holds just the missiles of `projectiles` (same order; appended in
  `spawn_projectile`, pruned with `projectiles`, rebuilt by `SimSnapshot.restore`). PD rounds,
  `pd_candidates`, `missiles_targeting`, `interceptor_target`, `deploy_flares`, the AI's missile
  scans and the HUD's missile markers loop over it. Projectile meshes are shared per size
  (`Projectile._shared_box`, one `QuadMesh`) instead of built per round.
- **After:** the same fight peaks at ~530 projectiles with the simulation at ~6 ms and
  80-85 fps at the worst point (was 14). Replay + rewind tests MATCH.
- Remaining costs if it drops again: ~2.5 ms in `Projectile.move` (mostly `orient_now`, visual),
  ~1000-1400 draw calls (one MeshInstance per tracer / dot / missile body; a MultiMesh per weapon
  would cut that).

## Known quirks
- `--screenshot` captures the main viewport, including the HUD.
- In `--headless` mode nothing renders, but the full simulation (AI, weapons, point defense, damage) runs.
