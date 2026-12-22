class_name Ability
extends RefCounted
## An in-battle ability fitted in one of the ship's ability slots (loadout menu, keys 1-4). Slots
## come in categories (2026-12-09, user): the hull says how many of each (HullDef.ability_slots),
## each ability belongs to one category (DEFS "category"), and the same ability may fill several
## slots of its category (two swarms, two interceptor racks).
## Activated by a controller writing Ship.ability_requests; Ship.tick runs it. See
## docs/abilities.md.

## Ability keys (ability_1 .. ability_4 in Controls): the most slots a ship can use for now
## (4 since Boosters, 2026-12-15).
const KEYS := 4
## Slot categories in key order: a ship's abilities are listed category by category.
const CATEGORIES := [
	{"id": "cells", "name": "Cells", "desc": "Missile gear for attack or defence."},
	{"id": "countermeasures", "name": "Countermeasures", "desc": "Gear against incoming weapons."},
	{"id": "boosters", "name": "Boosters", "desc": "Bursts of extra thrust."},
]

## id -> definition. `cooldown` starts at activation (it includes `duration`). Charge abilities
## also have `charges` (max) and `recharge` (seconds per charge); each use spends one and
## `cooldown` is only the gap between uses.
## Seconds between two charges of the same charge gear (interceptors, flares, Kick): short, so
## charges can go in quick succession (2026-12-17, user: "i cannot spam multiple charges of a gear
## in quick succession"; was 0.3 s for interceptors and 1 s for flares and Kick).
const CHARGE_GAP := 0.15
const DEFS := {
	"interceptors": {
		"category": "cells",
		"name": "Interceptors",
		"short": "INTERCEPT",
		"abbr": "INT",
		"duration": 0.0,
		"cooldown": CHARGE_GAP,
		"charges": 5,
		"recharge": 9.0,
		"desc": "Launches an interceptor at an incoming missile. Hold the key to keep launching.",
		"pros": ["Always kills the missile it reaches"],
		"cons": [],
	},
	"swarm": {
		"category": "cells",
		"name": "Missile Swarm",
		"short": "SWARM",
		"abbr": "SWM",
		"duration": 0.8,
		"cooldown": 35.0,
		"desc": "Launches a swarm of small missiles at the target.",
		"pros": ["Saturates interceptors and point defense"],
		"cons": ["Small warheads"],
	},
	"flares": {
		"category": "countermeasures",
		"name": "Flares",
		"short": "FLARES",
		"abbr": "FLR",
		"duration": 5.0,
		"cooldown": CHARGE_GAP,
		"charges": 3,
		"recharge": 20.0,
		"desc": "Fires a spread of decoy flares.",
		"pros": ["Most missiles homing on you chase a flare and miss"],
		"cons": [],
	},
	# Boosters (2026-12-15, user): instant pushes on the ship itself (no deployables: the fight is
	# too fast and wide for anything left behind). docs/abilities.md.
	"kick": {
		"category": "boosters",
		"name": "Kick",
		"short": "KICK",
		"abbr": "KCK",
		"event": "fired",
		"duration": 0.0,
		"cooldown": CHARGE_GAP,
		"charges": 2,
		"recharge": 20.0,
		"desc": "Instant 300 m/s push toward the held movement keys, forward with none held.",
		"pros": ["Effective against railgun shots", "Breaks the lock of missiles close in"],
		"cons": [],
	},
	# Renamed from "Overburn" 2026-12-17 (user); the id stays "overburn".
	"overburn": {
		"category": "boosters",
		"name": "Engine Overburn",
		"short": "ENG OVERBURN",
		"abbr": "EOB",
		"duration": 3.0,
		"cooldown": 20.0,
		"desc": "Main drive at 4x thrust for 3 s, then cold for 3 s.",
		"pros": [],
		"cons": ["No main drive for 3 s after"],
	},
	# Thruster Overburn (2026-12-17, user): the RCS thrusters at THRUSTER_OVERBURN_MULT x for
	# a moment, toward the held movement keys (the AI's dodge). A dodge started before a railgun
	# shot (its lead lags, WeaponMount.RAIL_VEL_LAG) rather than Kick's instant push after it.
	"thruster_overburn": {
		"category": "boosters",
		"name": "Thruster Overburn",
		"short": "THR OVERBURN",
		"abbr": "TOB",
		"duration": 1.5,
		"cooldown": 1.5,
		"charges": 4,
		"recharge": 8.0,
		"desc": "RCS thrusters at 6x thrust for 1.5 s, toward the held movement keys, with 2x turn rate meanwhile.",
		"pros": [],
		"cons": [],
	},
	# Reactive Plating (2026-12-17, user): armed for a few seconds, it takes REACTIVE_CUT off every
	# hit until it has absorbed REACTIVE_ABSORB damage, then it is spent. Since 2026-12-18 (user,
	# after the fight logs: a plating kit had no answer to a swarm; it used to answer only the next
	# hit of 30+ damage).
	"reactive_plating": {
		"category": "countermeasures",
		"name": "Reactive Plating",
		"short": "PLATING",
		"abbr": "RPL",
		"event": "armed",
		"duration": 3.0,
		"cooldown": CHARGE_GAP,  # 3 s until 2026-12-18: a spent plate can be followed at once
		"charges": 2,
		"recharge": 25.0,
		"desc": "Arms explosive plates that cut every hit to 0.3x damage for 3 s, up to 60 damage absorbed.",
		"pros": [],
		"cons": [],
	},
}
## Boosters: Kick's push (m/s; Retro, removed 2026-12-17, cancelled up to 400); Overburn's main-drive
## multiplier and the seconds the drive stays cold after it.
## Charge gear's "N charges" / "One charge back every X s" lines are written by the menu from the
## fitted charge rack (SkirmishMenu, 2026-12-20: they were fixed texts, wrong with Large or Quick).
const KICK_DV := 300.0
## Thruster Overburn: RCS thruster thrust multiplier while it runs.
## x6 and 4 charges at one per 8 s since 2026-12-17 (user; was x5, 2 per 20 s like Kick, which made
## it strictly worse): Kick is two perfect late dodges, this an answer to every shot if timed.
const THRUSTER_OVERBURN_MULT := 6.0
## ...and its turn rate and turn acceleration multiplier (2026-12-17, user).
const THRUSTER_OVERBURN_TURN := 2.0
## Reactive Plating: the share of each hit it takes away, and the most damage one arming absorbs.
## (Until 2026-12-18 it answered only the next hit of REACTIVE_MIN or more.)
const REACTIVE_CUT := 0.7
const REACTIVE_ABSORB := 60.0
## A missile this heavy is worth arming the plating for on its own (AIController).
const REACTIVE_MIN := 30.0
const OVERBURN_MULT := 4.0  # 2.0 until 2026-12-17 (user: quadruple)
const OVERBURN_COLD := 3.0
## Kick breaks the lock of every missile homing on the ship within this range: the
## sudden jump in velocity throws its seeker off and it misses (2026-12-17, user).
const BOOST_LOCK_BREAK_RANGE := 3000.0
## Missile Swarm: missiles per activation, launched SWARM_STEP s apart in pairs.
const SWARM_COUNT := 14
const SWARM_STEP := 0.1

## Flares: an initial burst (the decoys missiles get pulled onto), then a spray of
## FLARE_SPRAY_COUNT more every FLARE_SPRAY_STEP s for FLARE_SPRAY_TIME s (~44 in all); chance a
## homing missile takes one.
const FLARE_COUNT := 8
const FLARE_SPRAY_TIME := 1.4
const FLARE_SPRAY_STEP := 0.12
const FLARE_SPRAY_COUNT := 3
const FLARE_DECOY_CHANCE := 0.7
## (Jammer, Coolant Ejection and Hardpoint Overclock were removed 2026-12-08, user, with heat.)

var id := ""
var active_left := 0.0
var cooldown_left := 0.0
## Charge abilities: charges left (fractional while refilling); -1 = not a charge ability.
var charges := -1.0
## Seconds an activation stays announced on the HUD (an enemy's event line and its blip, even for
## abilities with no duration, like interceptors; 2026-12-09, user).
var announce_left := 0.0
## Charge rack module (docs/modules.md): extra charges and recharge-time multiplier.
var charge_bonus := 0
var recharge_scale := 1.0
## Activations so far (the own-ability blip plays once per new one; BattleAudio).
var uses := 0
## Charges managed by the ship's charge rack (Shared pool / Cycle refill, 2026-12-22): no trickle
## recharge here. `refill_in`: s until a Cycle rack refills every charge (-1 = none; HUD).
var external := false
var refill_in := -1.0
const ANNOUNCE_TIME := 2.0


func _init(p_id: String) -> void:
	id = p_id
	if def().has("charges"):
		charges = float(def()["charges"])


func def() -> Dictionary:
	return DEFS.get(id, {})


func display_name() -> String:
	return String(def().get("name", id))


## Three-letter code for compact HUD chips.
func abbr() -> String:
	return String(def().get("abbr", short_name().left(3)))


## Word on the target's event line when it uses this ("launched" unless the def says otherwise).
func event_word() -> String:
	return "active" if active() else String(def().get("event", "launched"))


func short_name() -> String:
	return String(def().get("short", id.to_upper()))


func ready() -> bool:
	return cooldown_left <= 0.0 and (charges < 0.0 or charges >= 1.0)


func max_charges() -> int:
	return maxi(int(def().get("charges", 0)) + charge_bonus, 1)


## Seconds per charge (charge rack scaled).
func recharge_time() -> float:
	return float(def().get("recharge", 10.0)) * recharge_scale


func active() -> bool:
	return active_left > 0.0


func start() -> void:
	active_left = float(def().get("duration", 0.0))
	announce_left = ANNOUNCE_TIME
	uses += 1
	cooldown_left = float(def().get("cooldown", 0.0))
	if charges >= 0.0:
		charges -= 1.0


## `rate`: the ship's recharge rate (its core, Ship.recharge_mult): cooldowns and charges only.
func tick(dt: float, rate := 1.0) -> void:
	active_left = maxf(active_left - dt, 0.0)
	announce_left = maxf(announce_left - dt, 0.0)
	cooldown_left = maxf(cooldown_left - dt * rate, 0.0)
	if charges >= 0.0 and not external and charges < float(max_charges()):
		charges = minf(charges + dt * rate / recharge_time(), float(max_charges()))


## Ability ids of one category, in DEFS order.
static func ids_in(category: String) -> Array[String]:
	var out: Array[String] = []
	for aid: String in DEFS:
		if String(DEFS[aid]["category"]) == category:
			out.append(aid)
	return out


## A ship's abilities from its hull's slots and a configuration (category -> [ids], like
## config["modules"]), category by category in CATEGORIES order (= key order). A category left out
## of `config` uses the hull's defaults; ids of the wrong category and "" (empty slot) are skipped.
static func list_for(hull: HullDef, config: Dictionary, rack: ModuleDef = null) -> Array[Ability]:
	var out: Array[Ability] = []
	for cat: Dictionary in CATEGORIES:
		var cid: String = cat["id"]
		var n := int(hull.ability_slots.get(cid, 0))
		var ids: Array = config.get(cid, hull.default_abilities.get(cid, []))
		for i in mini(n, ids.size()):
			var aid := String(ids[i])
			if DEFS.has(aid) and String(DEFS[aid]["category"]) == cid and out.size() < KEYS:
				var a := Ability.new(aid)
				if rack and a.charges >= 0.0:
					a.charge_bonus = rack.rk_charges
					a.recharge_scale = rack.rk_recharge
					match rack.rk_mode:
						"shared":
							# One pool for all charge gear (the ship keeps it, Ship._update_rack):
							# every gear shows the pool's size and its recharge.
							a.external = true
							a.charge_bonus = rack.rk_pool - int(a.def()["charges"])
							a.recharge_scale = rack.rk_pool_recharge / maxf(float(a.def().get("recharge", 10.0)), 0.01)
						"cycle":
							a.external = true
					a.charges = float(a.max_charges())
				out.append(a)
	return out
