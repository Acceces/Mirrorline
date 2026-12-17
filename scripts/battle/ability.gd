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
	{"id": "countermeasures", "name": "Countermeasures", "desc": "Spoof or confuse incoming weapons."},
	{"id": "boosters", "name": "Boosters", "desc": "Strap-on rockets for one hard push."},
]

## id -> definition. `cooldown` starts at activation (it includes `duration`). Charge abilities
## also have `charges` (max) and `recharge` (seconds per charge); each use spends one and
## `cooldown` is only the gap between uses.
const DEFS := {
	"interceptors": {
		"category": "cells",
		"name": "Interceptors",
		"short": "INTERCEPT",
		"abbr": "INT",
		"duration": 0.0,
		"cooldown": 0.3,
		"charges": 5,
		"recharge": 9.0,
		"desc": "Launches an interceptor at an incoming missile. Hold the key to keep launching.",
		"pros": ["5 charges", "Always kills the missile it reaches"],
		"cons": ["One charge back every 9 s"],
	},
	"swarm": {
		"category": "cells",
		"name": "Missile Swarm",
		"short": "SWARM",
		"abbr": "SWM",
		"duration": 0.8,
		"cooldown": 35.0,
		"desc": "Ripples out a swarm of small missiles at the target.",
		"pros": ["Saturates interceptors and point defense"],
		"cons": ["Small warheads"],
	},
	# Torpedo (2026-12-17, user: was a cell weapon the same day): one armoured heavy missile at the
	# target (data/weapons/torpedo.tres, hidden). docs/abilities.md.
	"torpedo": {
		"category": "cells",
		"name": "Torpedo",
		"short": "TORPEDO",
		"abbr": "TRP",
		"duration": 0.0,
		"cooldown": 25.0,
		"desc": "Launches one heavy, armoured missile at the target.",
		"pros": ["Heavy warhead", "Takes several point defense hits", "Ignores flares"],
		"cons": ["Stopped by interceptors"],
	},
	"flares": {
		"category": "countermeasures",
		"name": "Flares",
		"short": "FLARES",
		"abbr": "FLR",
		"duration": 5.0,
		"cooldown": 1.0,
		"charges": 3,
		"recharge": 20.0,
		"desc": "Fires a spread of decoy flares.",
		"pros": ["3 charges", "Most missiles homing on you chase a flare and miss"],
		"cons": ["One charge back every 20 s"],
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
		"cooldown": 1.0,
		"charges": 2,
		"recharge": 20.0,
		"desc": "Instant 300 m/s push toward the held movement keys, forward with none held.",
		"pros": ["2 charges", "Effective against railgun shots", "Breaks the lock of missiles close in"],
		"cons": ["One charge back every 20 s"],
	},
	"retro": {
		"category": "boosters",
		"name": "Retro",
		"short": "RETRO",
		"abbr": "RET",
		"event": "fired",
		"duration": 0.0,
		"cooldown": 1.0,
		"charges": 1,
		"recharge": 25.0,
		"desc": "Instantly cancels up to 400 m/s of velocity relative to the target.",
		"pros": ["Effective against ships closing fast", "Breaks the lock of missiles close in"],
		"cons": ["One charge back every 25 s"],
	},
	"overburn": {
		"category": "boosters",
		"name": "Overburn",
		"short": "OVERBURN",
		"abbr": "OVB",
		"duration": 3.0,
		"cooldown": 20.0,
		"desc": "Main drive at four times thrust for 3 s, then cold for 3 s.",
		"pros": [],
		"cons": ["No main drive for 3 s after"],
	},
}
## Boosters: Kick's push and Retro's largest velocity change (m/s); Overburn's main-drive
## multiplier and the seconds the drive stays cold after it.
const KICK_DV := 300.0
const RETRO_DV := 400.0
const OVERBURN_MULT := 4.0  # 2.0 until 2026-12-17 (user: quadruple)
const OVERBURN_COLD := 3.0
## Kick and Retro break the lock of every missile homing on the ship within this range: the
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


func tick(dt: float) -> void:
	active_left = maxf(active_left - dt, 0.0)
	announce_left = maxf(announce_left - dt, 0.0)
	cooldown_left = maxf(cooldown_left - dt, 0.0)
	if charges >= 0.0 and charges < float(max_charges()):
		charges = minf(charges + dt / recharge_time(), float(max_charges()))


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
					a.charges = float(a.max_charges())
				out.append(a)
	return out


## The cells an AI pilot takes (docs/ai.md): its own PilotProfile.cells if set, else by
## temperament: aggression well above caution fills every cell slot with swarms, caution well
## above aggression with interceptors, anything between mixes them (interceptors first).
static func cells_for_pilot(pilot: PilotProfile, slots: int) -> Array:
	if pilot != null and not pilot.cells.is_empty():
		return Array(pilot.cells)
	var lean := (pilot.aggression - pilot.caution) if pilot != null else 0.0
	var out: Array = []
	for i in slots:
		if lean >= 0.25:
			out.append("swarm")
		elif lean <= -0.25:
			out.append("interceptors")
		else:
			out.append("interceptors" if i % 2 == 0 else "swarm")
	return out
