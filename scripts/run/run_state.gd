class_name RunState
extends RefCounted
## A run (docs/run.md, 2026-12-23, user): the first playable loop around the duels, a stand-in for
## the map layer in docs/map.md. A chart of COLUMNS columns of nodes, fought left to right: each
## node is a duel (skill rising column by column, personality rolled) or a repair dock, the last
## column a single Ace. The ship starts plain and grows by one reward per win; Integrity carries
## over between fights as a share of the maximum. A lost (or aborted) fight ends the run.
## Everything is rolled from `seed` (this object's own RNG, never Battle.rng).

## Skill per column; the last column is the boss.
const SKILLS := ["rookie", "regular", "regular", "veteran", "elite", "ace"]
## The opponent's gear count per column (the player starts with START_GEAR and wins more).
const ENEMY_GEAR := [2, 2, 3, 3, 4, 4]
const COLUMNS := 6
const NODES_PER_COLUMN := 3
## Columns that get one repair dock in place of a duel.
const REPAIR_COLUMNS := [2, 4]
## Gear the ship starts with (of Hull.gear_slots); the rest are won.
const START_GEAR := ["interceptors", "flares"]
## Integrity a repair reward restores (share of the maximum); a dock restores all of it.
const REPAIR_REWARD := 0.5
const OFFERS := 3

var seed := 0
var rng := RandomNumberGenerator.new()
## The player's ship, in the battle config shape (hull, loadout, pd_modes, modules, abilities,
## armour_thickness).
var ship: Dictionary = {}
## Integrity as a share of the maximum (0-1), carried between fights.
var integrity := 1.0
## columns[c] = Array of nodes {"type": "fight" | "repair", "skill", "personality", "links": [i in c + 1]}
var columns: Array = []
## Where the ship is: column and node index (-1 = the start, before column 0).
var col := -1
var row := 0
var fights_won := 0
## Ended: "" running, "won" or "lost".
var outcome := ""
## The node being fought ([column, row]); set by begin_fight, cleared when it resolves.
var pending: Array = []
## Rewards on offer after a win ([] none): {"kind": "gear" | "module" | "repair", "id"}.
var offers: Array = []
## Nodes passed through, [column, row] each (the chart draws the route).
var path: Array = []


static func create(p_seed: int) -> RunState:
	var r := RunState.new()
	r.seed = p_seed
	r.rng.seed = hash([p_seed, "run"])
	var hull := GameDB.get_hull("harrow")
	r.ship = {"hull": "harrow", "loadout": hull.default_loadout.duplicate(),
		"pd_modes": SkirmishMenu.default_pd(hull, hull.default_loadout),
		"modules": ModuleDef.DEFAULTS.duplicate(true), "abilities": START_GEAR.duplicate(),
		"armour_thickness": 0}
	r._generate()
	return r


func _generate() -> void:
	var pers: Array = GameDB.personalities.keys()
	pers.sort()
	columns.clear()
	for c in COLUMNS:
		var n := 1 if c == COLUMNS - 1 else NODES_PER_COLUMN
		var nodes: Array = []
		var dock := rng.randi() % n if REPAIR_COLUMNS.has(c) else -1
		for i in n:
			var node := {"type": "repair" if i == dock else "fight", "skill": SKILLS[c],
				"personality": pers[rng.randi() % pers.size()], "links": []}
			nodes.append(node)
		columns.append(nodes)
	# Links: each node reaches the nodes beside it in the next column (or the single boss).
	for c in COLUMNS - 1:
		var next: int = (columns[c + 1] as Array).size()
		for i in (columns[c] as Array).size():
			var links: Array = []
			for j in next:
				if next == 1 or absi(j - i) <= 1:
					links.append(j)
			columns[c][i]["links"] = links


## Nodes the ship can go to next, as [column, row] pairs.
func reachable() -> Array:
	var out: Array = []
	if outcome != "" or col >= COLUMNS - 1:
		return out
	if col < 0:
		for i in (columns[0] as Array).size():
			out.append([0, i])
		return out
	for j: int in columns[col][row]["links"]:
		out.append([col + 1, j])
	return out


func node(c: int, i: int) -> Dictionary:
	return columns[c][i]


func is_boss(c: int) -> bool:
	return c == COLUMNS - 1


## Moves to a repair dock: Integrity back to full, no fight.
func visit_repair(c: int, i: int) -> void:
	col = c
	row = i
	path.append([c, i])
	integrity = 1.0


## The battle config for the duel at [c, i] (Main starts it; finish_fight resolves it).
func begin_fight(c: int, i: int) -> Dictionary:
	pending = [c, i]
	var n := node(c, i)
	var cfg := ship.duplicate(true)
	cfg["opponents"] = [{"skill": String(n["skill"]), "personality": String(n["personality"]), "gear": ENEMY_GEAR[c]}]
	cfg["seed"] = hash([seed, "fight", c, i]) & 0x7fffffff
	cfg["start_integrity"] = integrity
	cfg["run"] = true
	return cfg


## The duel at `pending` ended: `result` from Battle ("victory" / "defeat" / "aborted") and the
## Integrity share left. A win moves the ship there and rolls the reward offers.
func finish_fight(result: String, integrity_left: float) -> void:
	if pending.is_empty():
		return
	var c: int = pending[0]
	var i: int = pending[1]
	pending = []
	if result != "victory":
		outcome = "lost"
		return
	col = c
	row = i
	path.append([c, i])
	fights_won += 1
	integrity = clampf(integrity_left, 0.0, 1.0)
	if is_boss(c):
		outcome = "won"
		return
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
