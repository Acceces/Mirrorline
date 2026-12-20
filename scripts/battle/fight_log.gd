class_name FightLog
extends RefCounted
## Fight log (2026-12-17, user; docs/fight_log.md): a record of each battle the player flies, for
## analysing how the AI loses and tuning it. Written to user://fight_logs/ when the battle ends:
##   <stamp>_<skill>_<personality>.json    header, events, a sample of both ships every 0.1 s
##   <stamp>_<skill>_<personality>.replay  the replay inputs (watch / re-run with --replay-file;
##                                          only valid while the simulation code is unchanged)
## Read-only observer: it never changes simulation state or draws from any RNG. Only live battles
## have one (never a replay); headless tests only with --fight-log.

const DIR := "user://fight_logs"
const SAMPLE_DT := 0.1

var battle: Battle
var base := ""
var header := {}
var samples: Array = []
var events: Array = []
var _next_sample := 0.0
var _saved_json := false


func _init(b: Battle) -> void:
	battle = b
	var dt := Time.get_datetime_dict_from_system()
	base = "%04d%02d%02d-%02d%02d%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"], dt["second"]]


## After the ships are spawned: who is fighting with what.
func start() -> void:
	var opps: Array = []
	for i in battle.ships.size():
		var s := battle.ships[i]
		if s.is_player:
			continue
		var o: Dictionary = battle.opponent_info.get(s.name, {}).duplicate(true)
		o["ship"] = i
		o["name"] = s.display_name
		for ai in battle.ai_controllers:
			if ai.ship == s:
				o["style"] = ai.pilot.style_line()
		opps.append(o)
	if not opps.is_empty():
		base += "_%s_%s" % [opps[0].get("skill", "x"), opps[0].get("personality", "x")]
	base += "_s%d" % battle.seed_value  # battles started in the same second get their own files
	var pl := battle.player
	header = {
		"version": 1,
		"date": Time.get_datetime_string_from_system(),
		"seed": battle.seed_value,
		"player_ship": battle.ships.find(pl),
		"player": {"config": battle.config, "modules": _module_ids(pl), "gear": _gear_ids(pl),
			"integrity": pl.hull.max_integrity},
		"opponents": opps,
		"ships": battle.ships.map(func(s: Ship) -> Dictionary: return {"name": s.display_name,
			"team": s.team, "max_integrity": s.hull.max_integrity, "radius": s.radius()}),
		"sample_dt": SAMPLE_DT,
		"columns": {
			"ship": "[x, y, z, vx, vy, vz, fx, fy, fz, integrity, alive, main_drive, rail_charge, extra]",
			"player_extra": "[thrust_x, thrust_y, thrust_z, lmb_held, tracking]",
			"ai_extra": "[intent, goal_range, dodging, rail_dodge_armed, outmatched]",
			"positions": "world metres including the floating-origin shift (continuous)",
		},
	}


## Every simulation step (after it): a sample every SAMPLE_DT s.
func step() -> void:
	if battle.elapsed + 1e-6 < _next_sample:
		return
	_next_sample += SAMPLE_DT
	var row: Array = [_r(battle.elapsed, 2)]
	for s in battle.ships:
		row.append(_ship_row(s))
	samples.append(row)


func _ship_row(s: Ship) -> Array:
	var p := s.global_position + battle.origin_shift
	var v := s.velocity
	var f := s.forward()
	var charge := -1.0
	for m in s.mounts:
		if m.def.charge_time > 0.0 and m.charging:
			charge = m.charge / m.def.charge_time
	var extra: Array = []
	if s.is_player:
		var t := s.thrust_input
		extra = [_r(t.x, 2), _r(t.y, 2), _r(t.z, 2), s.manual_fire, s.tracking]
	else:
		for ai in battle.ai_controllers:
			if ai.ship == s:
				extra = [ai.intent, roundi(ai._goal_range), ai._dodge_left > 0.0, ai._rail_dodge_at >= 0.0, snappedf(ai._outmatched(ai.ship.target), 0.01)]
	return [_r(p.x, 1), _r(p.y, 1), _r(p.z, 1), _r(v.x, 1), _r(v.y, 1), _r(v.z, 1),
		_r(f.x, 3), _r(f.y, 3), _r(f.z, 3), _r(s.integrity, 1), s.alive, s.main_drive, _r(charge, 2), extra]


## A weapon fired: railgun shots and missiles (the autocannon's ~29 rounds/s are left out; its
## hits are logged, its round count is in the stats).
func fire(mount: WeaponMount, p: Projectile) -> void:
	if mount.def.kind == WeaponDef.Kind.KINETIC and mount.def.charge_time <= 0.0:
		return
	var t: Variant = mount.engaged_target
	var rng_m := -1.0
	if t is Ship and is_instance_valid(t):
		rng_m = (t as Ship).global_position.distance_to(mount.ship.global_position)
	events.append({"t": _r(battle.elapsed, 2), "e": "fire", "by": battle.ships.find(mount.ship),
		"w": mount.def.id, "uid": p.uid if p else -1, "range": roundi(rng_m), "odds": _r(mount.confidence, 2)})


## A hit on a ship.
func hit(p: Projectile, target: Ship, dealt: float) -> void:
	var by := battle.ships.find(p.source) if is_instance_valid(p.source) else -1
	var rng_m := -1.0
	if is_instance_valid(p.source):
		rng_m = p.source.global_position.distance_to(target.global_position)
	events.append({"t": _r(battle.elapsed, 2), "e": "hit", "by": by, "on": battle.ships.find(target),
		"w": p.def.id, "uid": p.uid, "dmg": _r(dealt, 1), "range": roundi(rng_m)})


func gear(s: Ship, id: String) -> void:
	events.append({"t": _r(battle.elapsed, 2), "e": "gear", "by": battle.ships.find(s), "id": id})


func pd_kill(team: int, by: String) -> void:
	events.append({"t": _r(battle.elapsed, 2), "e": "pd_kill", "team": team, "w": by})


## The JSON log (at the battle's end, or when it is left early).
func save(result: String) -> void:
	if _saved_json:
		return
	_saved_json = true
	DirAccess.make_dir_recursive_absolute(DIR)
	var stats := {}
	for team: int in battle.stats:
		stats[str(team)] = battle.stats[team]
	var doc := {"header": header, "result": result, "duration": _r(battle.elapsed, 2),
		"stats": stats, "events": events, "samples": samples}
	var path := DIR.path_join(base + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[FightLog] cannot write %s" % path)
		return
	f.store_string(JSON.stringify(doc))
	print("[FightLog] saved ", ProjectSettings.globalize_path(path))


## The replay inputs next to the log (once the recording is complete).
func save_replay(r: ReplayData) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR.path_join(base + ".replay")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_var({"config": r.config, "seed": r.seed_value, "dts": r.dts, "frames": r.frames,
		"result": r.result, "end_snapshot": r.end_snapshot})


## A replay saved by save_replay (--replay-file).
static func load_replay(path: String) -> ReplayData:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d: Variant = f.get_var()
	if not d is Dictionary:
		return null
	var r := ReplayData.new()
	r.config = d["config"]
	r.seed_value = int(d["seed"])
	r.dts = d["dts"]
	r.frames = d["frames"]
	r.result = String(d["result"])
	r.end_snapshot = String(d["end_snapshot"])
	return r


func _module_ids(s: Ship) -> Array:
	var out: Array = []
	for m: Variant in [s.engine, s.core, s.damage_control, s.charge_rack]:
		if m != null:
			out.append((m as ModuleDef).id)
	return out


func _gear_ids(s: Ship) -> Array:
	return s.abilities.map(func(a: Ability) -> String: return a.id)


static func _r(v: float, digits: int) -> float:
	var k := pow(10.0, digits)
	return roundf(v * k) / k
