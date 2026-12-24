class_name RunState
extends RefCounted
## A run (docs/run.md): the flagship on the solar map (SolarMap, docs/map.md), the clock, the ship
## that flies the duels and what it has won. The flagship travels between places inside a region
## and transfers between regions; a guarded place is a duel, whose win gives a pick of rewards;
## stations repair. Integrity carries over between duels as a share of the maximum. A lost (or
## aborted) duel ends the run. Everything is rolled from `seed` (this object's own RNG, never
## Battle.rng). (Until 2026-12-24 the run was a six-column chart of duels ending in a boss.)

## Hours a station needs to restore the whole of Integrity (less for less).
const REPAIR_HOURS := 48.0
## Gear the ship starts with (of Hull.gear_slots); the rest are won.
const START_GEAR := ["interceptors", "flares"]
## Integrity a repair reward restores (share of the maximum); a station restores all of it.
const REPAIR_REWARD := 0.5
const OFFERS := 3

var seed := 0
var rng := RandomNumberGenerator.new()
## The player's ship, in the battle config shape (hull, loadout, pd_modes, modules, abilities,
## armour_thickness).
var ship: Dictionary = {}
## Integrity as a share of the maximum (0-1), carried between fights.
var integrity := 1.0
var map: SolarMap
## Hours since the run started.
var hours := 0.0
## Where the flagship is: region and place ids.
var region := SolarMap.START
var place := ""
var fights_won := 0
## Ended: "" running, "won" or "lost".
var outcome := ""
## The place being fought over (its id in `region`); set by begin_fight, cleared when it resolves.
var pending := ""
## Rewards on offer after a win ([] none): {"kind": "gear" | "module" | "repair", "id"}.
var offers: Array = []


static func create(p_seed: int) -> RunState:
	var r := RunState.new()
	r.seed = p_seed
	r.rng.seed = hash([p_seed, "run"])
	var hull := GameDB.get_hull("harrow")
	r.ship = {"hull": "harrow", "loadout": hull.default_loadout.duplicate(),
		"pd_modes": SkirmishMenu.default_pd(hull, hull.default_loadout),
		"modules": ModuleDef.DEFAULTS.duplicate(true), "abilities": START_GEAR.duplicate(),
		"armour_thickness": 0}
	r.map = SolarMap.create(r.rng)
	r.place = r.map.arrival(r.region)
	# Its own generator, so the map's other rolls don't depend on it.
	var lights := RandomNumberGenerator.new()
	lights.seed = hash([p_seed, "lights"])
	r.map.add_sights(lights)
	return r


## Goes through an unexplained light: true if there was something to salvage (then `offers` has it).
## Either way the light is out afterwards.
func search() -> bool:
	var p := here()
	if p.get("type", "") != "sight" or bool(p["searched"]):
		return false
	p["searched"] = true
	if bool(p["salvage"]):
		_roll_offers()
	return bool(p["salvage"])


func here() -> Dictionary:
	return map.place(region, place)


## Hours to a place in the current region, and to another region.
func hours_to_place(id: String) -> float:
	return map.travel_hours(region, place, id, hours)


func hours_to_region(id: String) -> float:
	return map.transfer_hours(region, id, hours)


func repair_hours() -> float:
	return ceilf((1.0 - integrity) * REPAIR_HOURS)


func can_repair() -> bool:
	return here().get("type", "") == "station" and integrity < 0.995


## The moves themselves. The view animates the clock from before to after, then calls these.
func arrive_place(id: String, at_hours: float) -> void:
	hours = at_hours
	place = id


func arrive_region(id: String, at_hours: float) -> void:
	hours = at_hours
	region = id
	place = map.arrival(id)


func finish_repair(at_hours: float) -> void:
	hours = at_hours
	integrity = 1.0


## The battle config for the duel at the flagship's place (Main starts it; finish_fight resolves it).
func begin_fight() -> Dictionary:
	pending = place
	var p := here()
	var cfg := ship.duplicate(true)
	cfg["opponents"] = [{"skill": String(p["skill"]), "personality": String(p["personality"]), "gear": int(p["gear"])}]
	cfg["seed"] = hash([seed, "fight", region, place]) & 0x7fffffff
	cfg["start_integrity"] = integrity
	cfg["run"] = true
	return cfg


## The duel at `pending` ended: `result` from Battle ("victory" / "defeat" / "aborted") and the
## Integrity share left. A win clears the place and rolls the reward offers.
func finish_fight(result: String, integrity_left: float) -> void:
	if pending == "":
		return
	var p := map.place(region, pending)
	pending = ""
	if result != "victory":
		outcome = "lost"
		return
	p["cleared"] = true
	fights_won += 1
	integrity = clampf(integrity_left, 0.0, 1.0)
	_roll_offers()


func _roll_offers() -> void:
	var pool: Array = []
	var hull := GameDB.get_hull(String(ship["hull"]))
	var gear: Array = ship["abilities"]
	if gear.size() < hull.gear_slots:
		for id: String in Ability.all_ids():
			if not gear.has(id):
				pool.append({"kind": "gear", "id": id})
	var mods: Dictionary = ship["modules"]
	for group: String in ModuleDef.SLOTS:
		for m: ModuleDef in GameDB.modules_in_group(group):
			if not (mods.get(group, []) as Array).has(m.id):
				pool.append({"kind": "module", "id": m.id})
	offers = []
	if integrity < 0.95:
		offers.append({"kind": "repair", "id": "repair"})
	while offers.size() < OFFERS and not pool.is_empty():
		offers.append(pool.pop_at(rng.randi() % pool.size()))


## Takes offer `i` (or none with -1): gear into a free slot, a module in place of its group's,
## or repair.
func take_offer(i: int) -> void:
	if i >= 0 and i < offers.size():
		var o: Dictionary = offers[i]
		match String(o["kind"]):
			"gear":
				(ship["abilities"] as Array).append(String(o["id"]))
			"module":
				var m := GameDB.get_module(String(o["id"]))
				if m:
					(ship["modules"] as Dictionary)[m.group] = [m.id]
			"repair":
				integrity = minf(integrity + REPAIR_REWARD, 1.0)
	offers = []
