class_name ModuleDef
extends Resource
## A ship module (docs/modules.md): one item for a hull's fixed module slots (engine, later fire
## control, ...). One .tres per module in res://data/modules/, loaded by GameDB. Modules are
## sidegrades: each is better at something and worse at something else (no mass / power budget).
## Applied in Ship.setup: hull_overrides replace fields on the ship's own copy of its HullDef, so
## simulation code reads them like any hull value.

## Module slots, the same on every ship (2026-12-15, user: only hardpoints, cells and
## countermeasures differ per hull): group -> slot count, in menu order, and the defaults fitted.
## Armour types (Standard / Reinforced, Whipple Shield, Ablative) were removed 2026-12-19 (user: "remove
## armor types for now"); armour is the thickness setting only (THICKNESS_*).
## Core (2026-12-20, user): the ship's power source, a mystery in the lore (sealed cores), named by
## behaviour; each changes a rule of the whole ship (docs/modules.md "Core"). First in the menu
## (user, same day).
const SLOTS := {"core": 1, "engine": 1, "damage_control": 1, "charge_rack": 1}
const DEFAULTS := {"engine": ["torch"], "core": ["core_standard"], "damage_control": ["dc_repair"], "charge_rack": ["rk_standard"]}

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
## (engine: main_accel, rcs_accel, max_turn_rate, turn_accel; damage control: max_integrity and
## agility). Each hull's baseline is its own (2026-12-15, user).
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

@export_group("Engine rules")
## Engine rules (2026-12-22, user: every engine as different as Pulse; docs/modules.md "Engines").
## Spool-up (Torch): main-drive thrust x lerp(spool_min, spool_max, spool), where spool builds
## 0 -> 1 over spool_time s of continuous burning and falls back over spool_decay s off it. 0 = none.
@export var spool_time := 0.0
@export var spool_min := 1.0
@export var spool_max := 1.0
@export var spool_decay := 0.5
## RCS only (Cold-gas): no main drive; the drive key pushes forward on the RCS thrusters, as strong
## as every other direction (main_accel is set to match rcs_accel). No plume.
@export var rcs_only := false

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

@export_group("Core")
## Core behaviour (docs/modules.md "Core"): "" = Standard (no rule change), "capacitor" (was "reserve"), "split",
## "surge", "volatile". Ship._update_core runs it; static stat changes are hull_multipliers.
@export var core_kind := ""
## Capacitor (Reserve until 2026-12-20): thrust, RCS and recharge x core_boost while charge
## lasts, x core_low once drained;
## charge (1 at the start) drains core_drain_burn per second of full main-drive burn plus
## core_drain_idle per second always. Volatile: a hit leaving Integrity under core_scram_below x
## max cuts the drive and RCS thrusters for core_scram_time s.
@export var core_boost := 1.0
@export var core_low := 1.0
@export var core_drain_burn := 0.0
@export var core_drain_idle := 0.0
## Split: weapon reloads / charging and gear recharge x core_burn_rate while the main drive burns,
## x core_coast_rate while it doesn't.
@export var core_burn_rate := 1.0
@export var core_coast_rate := 1.0
## Surge: charge builds to 1 over core_build_time s of coasting and is spent over core_spend_time s
## of burning; main-drive thrust x (1 + core_surge_max x charge).
@export var core_build_time := 4.0
@export var core_spend_time := 1.5
@export var core_surge_max := 0.0
@export var core_scram_below := 0.0
@export var core_scram_time := 0.0

@export_group("Charge rack rules")
## Charge rack rules (2026-12-22, user; docs/modules.md "Charge rack"): "" = per-gear charges (Standard);
## "shared": all charge gear draws from one pool of rk_pool charges, one back every rk_pool_recharge
## s; "cycle": no trickle recharge, every charge back at once rk_cycle_time s after the last use.
@export var rk_mode := ""
@export var rk_pool := 8
@export var rk_pool_recharge := 6.0
@export var rk_cycle_time := 10.0

@export_group("Charge rack")
## Charge rack (2026-12-15, user): every charge ability (interceptors, flares) gets this many extra
## charges (negative = fewer, never below 1) and its recharge time x `rk_recharge`.
@export var rk_charges := 0
@export var rk_recharge := 1.0

## Armour thickness (2026-12-18, user; docs/modules.md): a 5-step setting, step -2..2 (index =
## step + 2). It scales Integrity (x THICKNESS_INTEGRITY; a damage multiplier until the same day,
## user: "just scale the amount of integrity instead") and costs agility (main / RCS / turn
## acceleration x THICKNESS_ACCEL, top turn rate x THICKNESS_TURN). Replaced Thin and Thick. (It
## also scaled the armour type's effect until types were removed, 2026-12-19.)
const THICKNESS_NAMES := ["Very thin", "Thin", "Normal", "Thick", "Very thick"]
const THICKNESS_INTEGRITY := [0.6, 0.8, 1.0, 1.25, 1.6]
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


@export_group("AI")
## How an AI pilot dodges a railgun shot with this engine (AIController._start_rail_dodge):
## "nose_burn": crank the nose off the line between shots, burn along the nose (big main drive);
## "turn_burn": swing the nose onto the dodge line and burn (fast turning);
## "rcs": sideways on thrusters only (strong RCS, weak drive).
@export var ai_dodge := "nose_burn"
