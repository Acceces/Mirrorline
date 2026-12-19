# Fight log (2026-12-17, user)

Every battle the player flies is recorded, so the AI can be tuned against the strategies it
loses to: read the logs, find the pattern, change the AI, test it against an autopilot copy of the
strategy (`--autopilot-pilot`, like `test_kiter`).

## Files
Written to the game's user folder, `user://fight_logs/`
(`~/.local/share/godot/app_userdata/Mirrorline/fight_logs/` on Linux; `TestHardScifi` before the rename, 2026-12-18), one pair per battle,
named `<date-time>_<skill>_<personality>_s<seed>` (the seed since the same day: parallel test
runs started in one second overwrote each other):
- **`.json`**: the log (below). Saved when the battle ends, or when it is left early
  (result `aborted`).
- **`.replay`**: the replay inputs (`ReplayData`: config, seed, step times, the player's controls
  per step), saved once the recording completes. Watch it with
  `godot --path . -- --replay-file=PATH` (add `--exit-on-end --replay-test` for a headless
  MATCH / MISMATCH check). Only valid while the simulation code is unchanged; the JSON log is
  self-contained and stays readable after code changes.

Only live battles are logged, never a replay; headless tests (`--autopilot`) only with
`--fight-log`. `FightLog` (`scripts/battle/fight_log.gd`) is a read-only observer: it never
changes simulation state or draws random numbers (replay and rewind tests MATCH with it on).

## JSON log
- `header`: date, seed, the player's config, modules and gear; each opponent's skill,
  personality, rolled kit and rolled style (`style`); every ship's name, team, max Integrity and
  radius; a `columns` legend.
- `samples`: every 0.1 s of battle time, `[t, ship0, ship1, ...]`, each ship
  `[x, y, z, vx, vy, vz, fx, fy, fz, integrity, alive, main_drive, rail_charge, extra]`
  (positions include the floating-origin shift, so paths are continuous; `fx..fz` = nose
  direction; `rail_charge` 0-1 while charging, else -1). `extra` for the player:
  `[thrust_x, thrust_y, thrust_z, lmb_held, tracking]`; for an AI:
  `[intent, goal_range, dodging, rail_dodge_armed, outmatched]` (`outmatched` 0..1 since 2026-12-19, `ai.md`).
- `events`: `fire` (railgun shots and missiles: shooter, weapon, projectile `uid`, range, hit
  odds; autocannon rounds are left out), `hit` (shooter, ship hit, weapon, `uid`, damage, range;
  autocannon hits included), `gear` (ship, gear id), `pd_kill` (team, weapon).
- `stats`: the battle's per-team shot / hit / damage counts (as in `[Summary]`).
- `result`, `duration`.

About 100 KB per minute of fight.

## Report tool
`python3 tools/fight_report.py` (needs Pillow): every log, or `--last N`, or given files
(`--no-png` for text only). Per fight: opponent and kit, end Integrity, range (median, time per
band), mean closing speed, the AI's time per intent, damage by weapon per side, railgun hits per
side with mean range, the player's railgun shots split by whether the AI was dodging, gear used.
Over several fights: wins / losses, both sides' railgun hit rates, time per range band, results
per opponent. Each fight also gets a picture (`<log>.png`): both ships' paths in the plane of the
fight (5 s dots, railgun shots, hits), and over time range with the AI's intent band, Integrity,
closing speed and an event strip (railgun shots, missiles, gear).
