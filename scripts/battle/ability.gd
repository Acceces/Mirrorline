class_name Ability
extends RefCounted
## An in-battle ability ("gear") fitted in one of the ship's gear slots (loadout menu, keys 1-4).
## Since 2026-12-23 (user) the slots are open: any gear in any slot (HullDef.gear_slots), and a gear
## fits only once. Categories (DEFS "category") are only labels now; until then the hull had slots
## per category (2 Cells, 1 Countermeasure, 1 Booster) and a gear could fill several.
## Activated by a controller writing Ship.ability_requests; Ship.tick runs it. See
## docs/abilities.md.

## Ability keys (ability_1 .. ability_4 in Controls): the most slots a ship can use for now
## (4 since Boosters, 2026-12-15).
const KEYS := 4
## Gear categories: labels only since 2026-12-23 (tooltips, docs); `label` is the singular.
const CATEGORIES := [
	{"id": "cells", "name": "Cells", "label": "Cells", "desc": "Missile gear for attack or defence."},
	{"id": "countermeasures", "name": "Countermeasures", "label": "Countermeasure", "desc": "Gear against incoming weapons."},
	{"id": "boosters", "name": "Boosters", "label": "Booster", "desc": "Bursts of extra thrust."},
]

## Charge pool (2026-12-23, user): every gear draws from one pool of charges per ship (Ship.charge_pool),
## POOL_MAX charges, one back every POOL_RECHARGE s; each gear's `cost` is what a use takes.
## (Until then each charge gear had its own `charges` and `recharge`, and Swarm and Engine
## Overburn ran on cooldowns; charge rack modules were removed with it, to be redone.)
const POOL_MAX := 10
const POOL_RECHARGE := 4.0
## id -> definition. `cost`: charges per use; `cooldown` starts at activation, the gap between uses.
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
		"cost": 2,  # 1 until 2026-12-23 (user, same day)
		"desc": "Launches 3 interceptors at incoming missiles. Hold the key to keep launching.",
		"pros": ["Always kills the missile it reaches"],
		"cons": [],
	},
	"swarm": {
		"category": "cells",
		"name": "Missile Swarm",
		"short": "SWARM",
		"abbr": "SWM",
		"duration": 0.8,
		"cooldown": 1.0,  # 35 s until the charge pool (2026-12-23)
		"cost": 4,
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
		"cost": 4,  # 1, then 3, until 2026-12-23 (user, same day)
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
		"cost": 2,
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
		"cooldown": CHARGE_GAP,  # 20 s until the charge pool (2026-12-23); can't fire while running or cold
		"cost": 3,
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
		"cost": 1,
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
		"cost": 2,
		"desc": "Arms explosive plates that cut every hit to 0.3x damage for 3 s, up to 60 damage absorbed.",
		"pros": [],
		"cons": [],
	},
}
## Boosters: Kick's push (m/s; Retro, removed 2026-12-17, cancelled up to 400); Overburn's main-drive
## multiplier and the seconds the drive stays cold after it.
const KICK_DV := 300.0
## Thruster Overburn: RCS thruster thrust multiplier while it runs.
## x6 since 2026-12-17 (user; was x5); costs 1 charge to Kick's 2 (it had 4 charges at one per 8 s
## to Kick's 2 per 20 s before the charge pool): Kick is a perfect late dodge, this an answer to
## every shot if timed.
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
## Interceptors launched per use (2026-12-23, user; 1 before).
const INTERCEPTOR_SALVO := 3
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
## The ship's charge pool as of its last update (Ship mirrors Ship.charge_pool here every step and
## on every spend), so ready() and the HUD read it without a ship reference.
var pool := 0.0
## Seconds an activation stays announced on the HUD (an enemy's event line and its blip, even for
## abilities with no duration, like interceptors; 2026-12-09, user).
var announce_left := 0.0
## Activations so far (the own-ability blip plays once per new one; BattleAudio).
var uses := 0
const ANNOUNCE_TIME := 2.0


func _init(p_id: String) -> void:
	id = p_id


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
	return cooldown_left <= 0.0 and affordable()


## Charges one use takes from the pool.
func cost() -> int:
	return int(def().get("cost", 1))


## The pool holds enough for one use (the gap between uses aside).
func affordable() -> bool:
	return pool >= float(cost())


func active() -> bool:
	return active_left > 0.0


func start() -> void:
	active_left = float(def().get("duration", 0.0))
	announce_left = ANNOUNCE_TIME
	uses += 1
	cooldown_left = float(def().get("cooldown", 0.0))


## `rate`: the ship's recharge rate (its core, Ship.recharge_mult): cooldowns only (the pool
## recharges on the ship).
func tick(dt: float, rate := 1.0) -> void:
	active_left = maxf(active_left - dt, 0.0)
	announce_left = maxf(announce_left - dt, 0.0)
	cooldown_left = maxf(cooldown_left - dt * rate, 0.0)


## Every gear id, in DEFS order (the loadout pickers).
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for aid: String in DEFS:
		out.append(aid)
	return out


## A category's singular label ("Booster"), for tooltips.
static func category_label(aid: String) -> String:
	var cid := String(DEFS.get(aid, {}).get("category", ""))
	for cat: Dictionary in CATEGORIES:
		if String(cat["id"]) == cid:
			return String(cat["label"])
	return ""


## The gear ids a configuration fits (config["abilities"]): an Array of ids in slot order since
## 2026-12-23; an older Dictionary (category -> ids) is read in its old key order. Unknown ids and
## repeats are dropped, at most the hull's gear_slots (and KEYS); nothing configured = the hull's
## default gear.
static func gear_ids(hull: HullDef, configured: Variant) -> Array[String]:
	var raw: Array = []
	if configured is Array:
		raw = configured
	elif configured is Dictionary and not (configured as Dictionary).is_empty():
		for cid: String in ["cells", "countermeasures", "boosters"]:
			raw.append_array((configured as Dictionary).get(cid, []))
	if raw.is_empty():
		raw = hull.default_gear
	var out: Array[String] = []
	for v: Variant in raw:
		var aid := String(v)
		if DEFS.has(aid) and not out.has(aid) and out.size() < mini(hull.gear_slots, KEYS):
			out.append(aid)
	return out


## A ship's abilities from its hull and a configuration (see gear_ids), in slot (= key) order.
static func list_for(hull: HullDef, config: Variant) -> Array[Ability]:
	var out: Array[Ability] = []
	for aid in gear_ids(hull, config):
		out.append(Ability.new(aid))
	return out
