class_name ModuleDef
extends Resource
## A ship module (docs/modules.md): one item for a hull's fixed module slots (engine, later fire
## control, ...). One .tres per module in res://data/modules/, loaded by GameDB. Modules are
## sidegrades: each is better at something and worse at something else (no mass / power budget).
## Applied in Ship.setup: hull_overrides replace fields on the ship's own copy of its HullDef, so
## simulation code reads them like any hull value.

## Module slots, the same on every ship (2026-12-15, user: only hardpoints, cells and
## countermeasures differ per hull): group -> slot count, in menu order, and the defaults fitted.
const SLOTS := {"engine": 1, "armour": 1, "damage_control": 1, "charge_rack": 1}
const DEFAULTS := {"engine": ["torch"], "armour": ["ar_standard"], "damage_control": ["dc_repair"], "charge_rack": ["rk_standard"]}

@export var id: String = ""
@export var display_name: String = ""
## Short name for the HUD (e.g. "TORCH").
@export var short_name: String = ""
## Slot group this module fits (a key of SLOTS; "fire_control" removed 2026-12-15).
@export var group: String = "engine"
@export_multiline var description: String = ""
@export var pros: PackedStringArray = []
@export var cons: PackedStringArray = []
## HullDef field -> value (engine: drive_color, drive_haze_color, rcs_jet_length). Stats are
## never overridden: they augment the hull's baseline through hull_multipliers (2026-12-15, user).
@export var hull_overrides: Dictionary = {}
## HullDef field -> multiplier on the hull's baseline, applied after every module's overrides
## (engine: main_accel, rcs_accel, max_turn_rate, turn_accel; armour and damage control:
## max_integrity and agility). Each hull's baseline is its own (2026-12-15, user).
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

@export_group("Damage control")
## Damage control (2026-12-15, user; docs/modules.md). Repair: after `dc_repair_delay` s without a
## hit, Integrity climbs `dc_repair_rate` per second up to `dc_repair_cap` x max (0 rate = none).
@export var dc_repair_rate := 0.0
@export var dc_repair_delay := 6.0
@export var dc_repair_cap := 0.7
## Emergency patch: the first time Integrity falls below `dc_patch_below` x max (and the ship
## lives), it gets `dc_patch_amount` back at once. 0 = none.
@export var dc_patch_amount := 0.0
@export var dc_patch_below := 0.3

@export_group("Charge rack")
## Charge rack (2026-12-15, user): every charge ability (interceptors, flares) gets this many extra
## charges (negative = fewer, never below 1) and its recharge time x `rk_recharge`.
@export var rk_charges := 0
@export var rk_recharge := 1.0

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

## Armour thickness (2026-12-18, user; docs/modules.md): a 5-step setting beside the armour type,
## step -2..2 (index = step + 2). It scales Integrity (x THICKNESS_INTEGRITY; a damage multiplier
## until the same day, user: "just scale the amount of integrity instead"), how strongly the armour
## type works (its multipliers' distance from 1 x THICKNESS_EFFECT, both its strength and its
## weakness; an ablative layer also lasts that much longer) and costs agility (main / RCS / turn
## acceleration x THICKNESS_ACCEL, top turn rate x THICKNESS_TURN). Replaced Thin and Thick.
const THICKNESS_NAMES := ["Very thin", "Thin", "Normal", "Thick", "Very thick"]
const THICKNESS_INTEGRITY := [0.6, 0.8, 1.0, 1.25, 1.6]
const THICKNESS_EFFECT := [0.25, 0.6, 1.0, 1.4, 1.8]
const THICKNESS_ACCEL := [1.4, 1.2, 1.0, 0.85, 0.7]
const THICKNESS_TURN := [1.2, 1.1, 1.0, 0.92, 0.84]


static func thickness_index(step: int) -> int:
	return clampi(step, -2, 2) + 2


## Hull stat multipliers for an armour thickness step (applied like a module's hull_multipliers):
## Integrity and agility.
static func thickness_multipliers(step: int) -> Dictionary:
	var i := thickness_index(step)
	var a: float = THICKNESS_ACCEL[i]
	return {"max_integrity": float(THICKNESS_INTEGRITY[i]), "main_accel": a, "rcs_accel": a, "turn_accel": a, "max_turn_rate": float(THICKNESS_TURN[i])}


## An armour type multiplier `k` at thickness `step`: its distance from 1 scaled (never below 0.05).
static func scaled_armour(k: float, step: int) -> float:
	return maxf(1.0 + (k - 1.0) * float(THICKNESS_EFFECT[thickness_index(step)]), 0.05)


@export_group("AI")
## How an AI pilot dodges a railgun shot with this engine (AIController._start_rail_dodge):
## "nose_burn": crank the nose off the line between shots, burn along the nose (big main drive);
## "turn_burn": swing the nose onto the dodge line and burn (fast turning);
## "rcs": sideways on thrusters only (strong RCS, weak drive).
@export var ai_dodge := "nose_burn"
