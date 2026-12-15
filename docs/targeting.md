# Targeting computer

The player never aims a weapon directly. They choose the **target** (T), the **ship
orientation** (which weapons bear) and **when** the manual railgun fires; every other weapon
fires on its own (auto-fire, `abilities.md`). The targeting computer does the ballistics.

## Lead solution (`FireControl.lead`)
For unguided rounds: solve `|rp + rv·t| = s·t` for the smallest positive `t`, where `rp` is the
target position relative to the muzzle, `rv` the target velocity relative to the **shooter**
(rounds inherit ship velocity) and `s` the muzzle speed. The aim direction is `rp + rv·t`.
Assumes the target keeps a constant velocity, so **jinking and dodges defeat it**: that is
the intended counterplay and the reason range matters.

**Turret traverse** (2026-12-15, user: autocannon aim visibly jumped between solutions when the
player pulsed the drive close in): a weapon with `WeaponDef.slew_rate` > 0 (autocannon 60°/s)
keeps a barrel direction `WeaponMount.gun_local` (ship frame, so it turns with the hull) that
turns toward `aim_dir` at that rate; rounds go along the barrel (`gun_dir()`), and it holds fire
until the barrel is within max(0.03°, a fifth of the spread) of the solution (was 1°, which let rounds go 140 m wide at 8 km) (`on_target()`). No module, ability or upgrade may change the traverse rate (user, 2026-12-15). Saved in rewind
snapshots like any mount variable. Slows point defense switching between missiles too.

Then `FireControl.spread` adds a random cone of `spread_deg` around the barrel direction. Lasers aim straight at the point
(light speed) with a small pointing jitter; missiles just launch and steer themselves.

Each `WeaponMount` publishes `engaged_target`, `aim_dir`, `lead_time`, `in_arc`, `in_range`,
`has_solution` every frame for the HUD and AI.

## Aim point (player: always the centre)
`Ship.aim_local` is a point in the **target's local space** that weapons aim at. The player's is
always the centre: the **telescope panel, its aim presets (1-5) and hull `aim_points` were removed
2026-12-07** (`abilities.md`): at this speed nobody aims at a part of a hull, and ships die long
before system damage could matter. AI ships wander it by their `aim_error`. When the target is
destroyed it stays locked for 0.5 s before the nearest enemy is picked automatically.
