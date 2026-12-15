class_name ModuleDef
extends Resource
## A ship module (docs/modules.md): one item for a hull's fixed module slots (engine, later fire
## control, ...). One .tres per module in res://data/modules/, loaded by GameDB. Modules are
## sidegrades: each is better at something and worse at something else (no mass / power budget).
## Applied in Ship.setup: hull_overrides replace fields on the ship's own copy of its HullDef, so
## simulation code reads them like any hull value.

@export var id: String = ""
@export var display_name: String = ""
## Short name for the HUD (e.g. "TORCH").
@export var short_name: String = ""
## Slot group this module fits ("engine", "fire_control", "armour").
@export var group: String = "engine"
@export_multiline var description: String = ""
@export var pros: PackedStringArray = []
@export var cons: PackedStringArray = []
## HullDef field -> value (engine: main_accel, rcs_accel, max_turn_rate, turn_accel, drive_color,
## drive_haze_color, rcs_jet_length).
@export var hull_overrides: Dictionary = {}
## HullDef field -> multiplier, applied after every module's overrides (armour: Thin and Thick
## trade max_integrity against agility).
@export var hull_multipliers: Dictionary = {}

@export_group("Engine look and sound")
## Drive plume length / width multipliers (Ship._update_visuals).
@export var plume_length := 1.0
@export var plume_width := 1.0
## Pulse drive (Orion, 2026-12-09): > 0 = the main drive fires a pulse every this many seconds
## instead of burning, each a velocity kick of main_accel x pulse_interval (main_accel is the
## average). 0 = continuous burn.
@export var pulse_interval := 0.0
## Drive sound pitch (ignition, burn loop, cut-off) and RCS puff level offset (dB).
@export var drive_pitch := 1.0
@export var rcs_db := 0.0

@export_group("Fire control")
## Fire control (2026-12-15, user; docs/modules.md): how the weapons choose and spend shots.
## Auto-fire opens at these hit odds (WeaponMount.FAW_CONFIDENCE / RAIL_AUTO_CONFIDENCE).
@export var fc_fire_odds := 0.5
@export var fc_rail_odds := 0.3
## Strike missiles rate their odds good inside this share of max range (when they launch).
@export var fc_missile_range := 0.7
## AI ships scale their minimum odds by this (Predictive fires on worse odds too).
@export var fc_ai_odds_scale := 1.0
## Lead the target's current acceleration, not just its velocity; the railgun then also fires on
## a target accelerating sideways (Predictive).
@export var fc_lead_accel := false
## Gun spread multiplier (Conservative: a steadier solution).
@export var fc_spread := 1.0
## > 0: strike launchers hold their missiles and release this many together (Salvo); 0 = stream.
@export var fc_salvo := 0
## Point defence: acquisition time and walk-in time multipliers, and whether PD-mode guns never
## fall back to the enemy ship (PD priority).
@export var fc_pd_acquire := 1.0
@export var fc_pd_walk := 1.0
@export var fc_pd_only := false

@export_group("Armour")
## Armour (2026-12-15, user; docs/modules.md): damage multipliers by what hits.
## Autocannon rounds (kinetic, uncharged), railgun slugs (charged), missile warheads.
@export var ar_kinetic := 1.0
@export var ar_railgun := 1.0
@export var ar_missile := 1.0
## Ablative (> 0 = on): every hit is multiplied by a factor that rises from ar_ablate_start to
## ar_ablate_end as raw damage taken reaches ar_ablate_ramp x max Integrity (so later hits do
## more than normal).
@export var ar_ablate_start := 0.0
@export var ar_ablate_end := 1.0
@export var ar_ablate_ramp := 1.0

@export_group("AI")
## How an AI pilot dodges a railgun shot with this engine (AIController._start_rail_dodge):
## "nose_burn": crank the nose off the line between shots, burn along the nose (big main drive);
## "turn_burn": swing the nose onto the dodge line and burn (fast turning);
## "rcs": sideways on thrusters only (strong RCS, weak drive).
@export var ai_dodge := "nose_burn"
