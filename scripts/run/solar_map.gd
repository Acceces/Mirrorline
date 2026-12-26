class_name SolarMap
extends RefCounted
## The map's world (docs/map.md "Built: first step"): the solar system as REGIONS (layer 1) and the
## places inside each one (layer 2), rolled from the run seed. Pure data and geometry: positions
## are functions of the run's clock (hours), so planets, moons and stations keep moving as time passes. Drawn by MapView. Units: hours, AU for real distances, "chart units" for drawn ones.

## Inner to outer. "au" and "days" are the real orbit; "radius" the planet's enlarged mark on the
## system chart. "skills": what its opponents are rolled from; "gear": how much gear they carry.
## "look": the surface kind of map_region.gdshader. Real figures for the region's pictures: "km" the
## body's radius, "skim" the hours of an orbit just above it (every other period follows from
## Kepler), "tilt" its orbits' lean from the planets' plane (degrees), and in the body's radii
## "sync" (its synchronous orbit, 0 none of use), "reach" (how far the overview goes) and moons as
## name, distance (negative: runs backwards), size, density (g/cm3), look, two colours, air.
const REGIONS := [
	# The Sun: the innermost, most contested mirror networks and their heat-damaged wrecks (docs/lore.md).
	{"id": "sun", "name": "Sol", "au": 0.0, "days": 25.0, "radius": 1.3, "skills": ["veteran", "elite"], "gear": 4,
		"look": 6, "a": Color("#ffcf8a"), "b": Color("#e0661c"), "km": 695700, "skim": 2.78, "tilt": 0.0, "sync": 0.0, "reach": 21.5, "moons": []},
	{"id": "mercury", "name": "Mercury", "au": 0.39, "days": 88.0, "radius": 0.65, "skills": ["veteran", "elite"], "gear": 4,
		"look": 0, "a": Color("#8a8178"), "b": Color("#4c4640"), "km": 2440, "skim": 1.41, "tilt": 0.0, "sync": 0.0, "reach": 14.0, "moons": []},
	{"id": "venus", "name": "Venus", "au": 0.72, "days": 224.7, "radius": 1.05, "skills": ["regular", "veteran"], "gear": 3,
		"look": 2, "a": Color("#cbb98f"), "b": Color("#97825a"), "km": 6052, "skim": 1.44, "tilt": 3.0, "sync": 0.0, "reach": 16.0, "moons": []},
	{"id": "earth", "name": "Earth", "au": 1.0, "days": 365.2, "radius": 1.1, "skills": ["rookie", "regular"], "gear": 2,
		"look": 1, "a": Color("#1d4258"), "b": Color("#75735a"), "km": 6378, "skim": 1.408, "tilt": 5.0, "sync": 6.61, "reach": 60.3, "moons": [["Moon", 60.3, 0.2727, 3.34, 0, "#a19d95", "#55524d", 0.03]]},
	# "one_view": its moons circle in the planet's own close-up instead of an overview to click through (2026-12-25, user).
	{"id": "mars", "name": "Mars", "au": 1.52, "days": 687.0, "radius": 0.85, "skills": ["regular", "regular", "veteran"], "gear": 3,
		"look": 5, "a": Color("#a8714e"), "b": Color("#5e3b2c"), "km": 3396, "skim": 1.67, "tilt": 25.0, "sync": 0.0, "reach": 7.3, "one_view": true, "moons": [["Phobos", 2.76, 0.00332, 1.88, 0, "#7d6f66", "#453c37", 0.0], ["Deimos", 6.91, 0.00183, 1.47, 0, "#8a7a6c", "#51463e", 0.0]]},
	# Vesta leans the way that turns its south pole, half taken by the crater Rheasilvia, to the map.
	{"id": "vesta", "name": "Vesta", "au": 2.36, "days": 1325.8, "radius": 0.34, "skills": ["regular", "veteran"], "gear": 3,
		"look": 0, "a": Color("#aaa297"), "b": Color("#5e574e"), "km": 263, "skim": 1.77, "tilt": -29.0, "sync": 2.09, "reach": 14.0, "moons": []},
	{"id": "belt", "name": "Ceres", "au": 2.77, "days": 1682.0, "radius": 0.42, "skills": ["regular", "veteran"], "gear": 3,
		"look": 0, "a": Color("#7d7a74"), "b": Color("#3f3d3a"), "km": 473, "skim": 2.25, "tilt": 4.0, "sync": 1.52, "reach": 14.0, "moons": []},
	{"id": "psyche", "name": "Psyche", "au": 2.92, "days": 1825.0, "radius": 0.28, "skills": ["veteran"], "gear": 3,
		"look": 0, "a": Color("#9b8770"), "b": Color("#4f3f33"), "km": 111, "skim": 1.65, "tilt": 82.0, "sync": 1.86, "reach": 14.0, "moons": []},
	{"id": "jupiter", "name": "Jupiter", "au": 5.2, "days": 4331.0, "radius": 2.3, "skills": ["veteran", "elite"], "gear": 4,
		"look": 3, "a": Color("#c0a888"), "b": Color("#7d5b42"), "km": 71492, "skim": 2.97, "tilt": 3.0, "sync": 2.24, "reach": 26.3, "moons": [["Io", 5.9, 0.0255, 3.53, 5, "#cdb562", "#7d5a2a", 0.05], ["Europa", 9.39, 0.0218, 3.01, 0, "#c9c2b2", "#8a6f58", 0.03], ["Ganymede", 14.97, 0.0368, 1.94, 0, "#9a9083", "#554c43", 0.03], ["Callisto", 26.34, 0.0337, 1.83, 0, "#77695a", "#3a322b", 0.03]]},
	{"id": "saturn", "name": "Saturn", "au": 9.58, "days": 10747.0, "radius": 1.95, "skills": ["elite"], "gear": 4,
		"look": 3, "a": Color("#cdbb92"), "b": Color("#9a835c"), "km": 60268, "skim": 4.2, "tilt": 27.0, "sync": 0.0, "reach": 20.3, "moons": [["Rhea", 8.75, 0.0127, 1.24, 0, "#b9b7b2", "#77746f", 0.03], ["Titan", 20.27, 0.0427, 1.88, 2, "#c98f3e", "#94602a", 1.1]]},
	{"id": "uranus", "name": "Uranus", "au": 19.2, "days": 30589.0, "radius": 1.5, "skills": ["elite", "ace"], "gear": 4,
		"look": 4, "a": Color("#8fb0b3"), "b": Color("#6b8f95"), "km": 25559, "skim": 2.97, "tilt": 98.0, "sync": 3.24, "reach": 22.8, "moons": [["Titania", 17.07, 0.0309, 1.71, 0, "#a89e96", "#625a55", 0.03], ["Oberon", 22.83, 0.0298, 1.63, 0, "#93877f", "#4f4641", 0.03]]},
	{"id": "neptune", "name": "Neptune", "au": 30.05, "days": 59800.0, "radius": 1.45, "skills": ["ace"], "gear": 4,
		"look": 4, "a": Color("#48699a"), "b": Color("#2f4870"), "km": 24764, "skim": 2.61, "tilt": 28.0, "sync": 3.37, "reach": 18.0, "moons": [["Triton", -14.33, 0.0547, 2.06, 0, "#c4b3aa", "#8b7a76", 0.08]]},
]
const START := "earth"
## The worlds of the asteroid belt.
const BELT := ["vesta", "belt", "psyche"]
## Whether the map has stations, derelicts and convoys: none for now (2026-12-25, user). Off, only the
## moons are left and the flagship waits in low orbit (`berth`); the rest still works when it is on.
static var with_places := false
## How low that orbit is, in radii: clear of the rings, and of Sol.
const BERTH := 1.4
const BERTHS := {"mercury": 1.2, "saturn": 2.5, "sun": 3.0}
## How far either side of straight behind Sol the starting planet can be, radians.
const START_ARC := 1.05
## How long each world takes to turn once, hours (sidereal; negative backwards). Moons keep one face
## to their planet, so they turn as they orbit.
const TURN_HOURS := {"sun": 609.1, "mercury": 1407.6, "venus": -5832.5, "earth": 23.934, "mars": 24.623,
	"vesta": 5.342, "belt": 9.074, "psyche": 4.196, "jupiter": 9.925, "saturn": 10.656, "uranus": -17.24, "neptune": 16.11}
## Metres in an AU, and the 0.5 g the flagship travels at (docs/lore.md "Travel").
const AU := 1.495979e11
const TRANSFER_ACCEL := 9.81 * 0.5

const STATION_NAMES := ["Halden", "Corrigan", "Tessel", "Okonjo", "Varga", "Lindqvist", "Marrow", "Sable", "Ibarra", "Pell", "Anselm", "Quarry", "Dunmore", "Reyes", "Kestrel", "Bright"]
const STATION_KINDS := ["Station", "Dock", "Relay", "Yard"]
const NETWORK_NAMES := ["Helion", "Argent", "Morrow", "Sunward", "Calder", "Vantage", "Orrery", "Lumen", "Castellan", "Perihel"]

## Region id -> Array of places: {"id" (a moon's is its name), "type" (station / moon / derelict /
## fleet), "name", "where" (words), "body" (what it circles closely: the region's id or a moon's; ""
## for moons and places far out, which belong to the overview), "dist" (its orbit in the radii of the
## body it circles), "orbit" (the same, km), "angle", "period" (hours, negative backwards), "lean",
## and for guarded places "skill", "personality", "gear", "cleared"}.
var places: Dictionary = {}
## Region id -> its planet's angle at hour 0.
var _phase: Dictionary = {}


static func create(rng: RandomNumberGenerator) -> SolarMap:
	var m := SolarMap.new()
	var pers: Array = GameDB.personalities.keys()
	pers.sort()
	var st: Array = _shuffled(STATION_NAMES, rng)
	var nw: Array = _shuffled(NETWORK_NAMES, rng)
	for k in REGIONS.size():
		var r: Dictionary = REGIONS[k]
		m._phase[r["id"]] = rng.randf() * TAU
		if r["id"] == START:
			# A run starts on the far side of Sol, where the lit face is the one the map looks at.
			m._phase[START] = PI * 0.5 + (float(m._phase[START]) / TAU - 0.5) * 2.0 * START_ARC
		var list: Array = []
		for moon: Array in r["moons"]:
			list.append({"type": "moon", "name": moon[0], "dist": moon[1]})
		# One or two stations; the first is where an arriving flagship docks.
		for i in 1 + rng.randi() % 2:
			list.append({"type": "station", "name": "%s %s" % [st.pop_back() if not st.is_empty() else r["name"], STATION_KINDS[rng.randi() % STATION_KINDS.size()]]})
		# Every fight has a reason (docs/map.md): a guarded wreck, or a convoy's cargo.
		for i in 2 + rng.randi() % 2:
			var derelict := i == 0 or rng.randf() < 0.4
			var skills: Array = r["skills"]
			var name := "%s derelict" % nw[rng.randi() % nw.size()] if derelict else "Convoy %d" % (100 + rng.randi() % 900)
			list.append({"type": "derelict" if derelict else "fleet", "name": name,
				"skill": skills[rng.randi() % skills.size()], "personality": pers[rng.randi() % pers.size()], "gear": r["gear"], "cleared": false})
		_place(list, r, rng)
		if not with_places:
			list = list.filter(func(p: Dictionary) -> bool: return p["type"] == "moon")
		m.places[r["id"]] = list
	return m


## The widest orbit of a region picture (chart units): this wide, and no taller on the screen than TALL.
const OUTER := 4.7
const TALL := 3.6
## The map cameras' angle above the planets' plane (MapView).
const VIEW_PITCH := deg_to_rad(50.0)
## How far a body's close-up reaches, in its radii (Saturn's rings, the Sun's swarm and Mars's moons need more).
const CLOSE_REACH := 3.0
const CLOSE_REACHES := {"saturn": 3.4, "sun": 4.5, "mars": 7.3}


## How large a region's outermost orbit is drawn: a leaning one can stand taller than a flat one.
static func outer(r: Dictionary) -> float:
	var up := (lean(r) * Vector3.UP).dot(Vector3(0, cos(VIEW_PITCH), -sin(VIEW_PITCH)))
	return minf(OUTER, TALL / sqrt(maxf(1.0 - up * up, 0.01)))


## The lean of a region's orbits: its axis, always towards the same side (axes keep their
## direction in space), turned so that the orbits are never seen edge on.
static func lean(r: Dictionary) -> Basis:
	return Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, deg_to_rad(float(r["tilt"])))


## The worlds of a region that have a close-up: its planet first (its id is the region's), then the
## moons: {"id", "name", "km" (radius), "skim", "look", "a", "b", "air", "reach" (radii)}.
static func bodies(region_id: String) -> Array:
	var r := region(region_id)
	var look := int(r["look"])
	var out: Array = [{"id": region_id, "name": r["name"], "km": float(r["km"]), "skim": float(r["skim"]), "look": look, "a": r["a"], "b": r["b"],
		"air": 0.12 if look == 0 else (0.45 if look == 5 else 1.0), "reach": float(CLOSE_REACHES.get(region_id, CLOSE_REACH))}]
	for m: Array in r["moons"]:
		# An orbit just above the ground takes 3.3 hours over the square root of the density.
		out.append({"id": m[0], "name": m[0], "km": float(m[2]) * float(r["km"]), "skim": 3.3 / sqrt(float(m[3])), "look": m[4], "a": Color(m[5]), "b": Color(m[6]),
			"air": m[7], "reach": CLOSE_REACH})
	return out


static func body(region_id: String, body_id: String) -> Dictionary:
	for b: Dictionary in bodies(region_id):
		if b["id"] == body_id:
			return b
	return {}


## The regions whose worlds show city lights at night (Earth has a map of its own).
const SETTLED := ["mercury", "earth", "mars", "vesta", "belt", "psyche", "jupiter", "saturn"]


## Worlds as settled as another region's moons (2026-12-25, user).
const TOWNS_LIKE := {"Ganymede": "saturn", "Callisto": "saturn", "Phobos": "jupiter", "Deimos": "jupiter"}


## How settled a world is, for its city lights: 1 on Mercury, as many as Earth has, thinning with
## the distance from Sol to barely any on Saturn's moons (2026-12-25, user).
static func town_lights(region_id: String, body_id: String) -> float:
	if not region_id in SETTLED or body_id in ["earth", "jupiter", "saturn"]:
		return 0.0
	return exp(-0.38 * (float(region(TOWNS_LIKE.get(body_id, region_id))["au"]) - 0.39))


## Whether a world has city lights at all, Earth included.
static func settled(region_id: String, body_id: String) -> bool:
	return body_id == "earth" or town_lights(region_id, body_id) > 0.0


## Whether a region opens on an overview of several worlds; one with a single world has only its close-up.
static func has_overview(region_id: String) -> bool:
	var r := region(region_id)
	return not (r["moons"] as Array).is_empty() and not r.get("one_view", false)


## Chart units per km in a region's picture: the overview (`body_id` "") or a body's close-up. One
## true scale for distances and the planet alike (2026-12-24, user).
static func picture_scale(region_id: String, body_id: String) -> float:
	var r := region(region_id)
	if body_id == "":
		return outer(r) / (float(r["reach"]) * float(r["km"]))
	var b := body(region_id, body_id)
	return outer(r) / (float(b["reach"]) * float(b["km"]))


## Whose close-up a place is seen in: a moon's own, or the body it circles; "" the overview only.
static func home(p: Dictionary) -> String:
	return p["id"] if p["type"] == "moon" else p["body"]


## Puts a region's places on orbits that make sense there: round its planet and larger moons, on
## the synchronous orbit, or at a moon's Lagrange points (60 degrees ahead of it, L4, or behind, L5).
static func _place(list: Array, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var worlds := bodies(r["id"])
	var spots: Array = []
	var wide := has_overview(r["id"])
	for m: Dictionary in list:
		if m["type"] == "moon":
			m["id"] = m["name"]
			m["body"] = "" if wide else String(r["id"])
			m["where"] = "Moon of %s" % r["name"]
			m["angle"] = _free_angle(list, m["body"], float(m["dist"]), rng)
	var rest := list.filter(func(p: Dictionary) -> bool: return p["type"] != "moon")
	var sync := float(r["sync"])
	for b: Dictionary in worlds:
		var main: bool = b["id"] == r["id"]
		if not main and float(b["km"]) < 100.0:
			continue  # too light to hold anything in orbit
		# Clear of the ground, and of Saturn's rings and Mercury's debris (MapModels.RING_OUT).
		var lo: float = {"saturn": 2.55, "mercury": 2.15}.get(b["id"], 1.55)
		var n := rest.size() if not wide else (3 if main else 2)
		var near: Array = []
		for i in n:
			near.append({"body": b["id"], "dist": lerpf(lo, float(b["reach"]) * 0.96, (float(i) + rng.randf_range(0.15, 0.85)) / n),
				"where": "Inner swarm" if r["id"] == "sun" else "%s orbit" % b["name"]})
		if main and sync > 0.0:
			var at := {"body": "" if sync > float(b["reach"]) else String(b["id"]), "dist": sync, "where": "Synchronous orbit"}
			if at["body"] == "":
				spots.append(at)
			else:
				near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return absf(float(x["dist"]) - sync) < absf(float(y["dist"]) - sync))
				near[0] = at
		spots.append_array(near)
	for m: Dictionary in list:
		if wide and m["type"] == "moon" and absf(float(m["dist"])) > 4.0:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			spots.append({"body": "", "dist": m["dist"], "angle": float(m["angle"]) + side * signf(float(m["dist"])) * PI / 3.0,
				"where": "%s L%d" % [m["name"], 4 if side > 0.0 else 5]})
	spots = _shuffled(spots, rng)
	for p: Dictionary in rest:
		p.merge(spots.pop_back(), true)
		if not p.has("angle"):
			p["angle"] = _free_angle(list, p["body"], float(p["dist"]), rng)
	var at_lean := lean(r)
	for p: Dictionary in list:
		var d := float(p["dist"])
		var b: Dictionary = worlds[0] if p["body"] == "" else body(r["id"], p["body"])
		p["dist"] = absf(d)
		p["orbit"] = absf(d) * float(b["km"])
		p["period"] = signf(d) * float(b["skim"]) * pow(absf(d), 1.5)  # Kepler's third law
		p["lean"] = at_lean
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["orbit"] < y["orbit"])
	for i in list.size():
		if list[i]["type"] != "moon":
			list[i]["id"] = "p%d" % i


## An angle for an orbit `dist` radii out round `body_id` that keeps well away from what is already
## in the same picture.
static func _free_angle(list: Array, body_id: String, dist: float, rng: RandomNumberGenerator) -> float:
	var best := 0.0
	var best_d := -1.0
	for i in 24:
		var a := rng.randf() * TAU
		var at := Vector2.from_angle(a) * absf(dist)
		var d := INF
		for o: Dictionary in list:
			if o.has("angle") and o["body"] == body_id:
				d = minf(d, at.distance_to(Vector2.from_angle(float(o["angle"])) * absf(float(o["dist"]))))
		if d > best_d:
			best_d = d
			best = a
	return best


## A place from the middle of the body it circles, km; `back` km behind it on its orbit.
static func on_orbit(p: Dictionary, hours: float, back := 0.0) -> Vector3:
	var way := signf(float(p["period"]))
	var a := float(p["angle"]) + TAU * hours / float(p["period"]) - way * back / float(p["orbit"])
	return (p["lean"] as Basis) * Vector3(cos(a), 0, -sin(a)) * float(p["orbit"])


## A body from its region's planet, km.
func body_pos(region_id: String, body_id: String, hours: float) -> Vector3:
	return Vector3.ZERO if body_id == "" or body_id == region_id else on_orbit(place(region_id, body_id), hours)


## A place from its region's planet, km.
func place_pos(region_id: String, p: Dictionary, hours: float) -> Vector3:
	return body_pos(region_id, p["body"], hours) + on_orbit(p, hours)


static func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


static func region(id: String) -> Dictionary:
	for r: Dictionary in REGIONS:
		if r["id"] == id:
			return r
	return {}


func place(region_id: String, place_id: String) -> Dictionary:
	for p: Dictionary in places.get(region_id, []):
		if p["id"] == place_id:
			return p
	return {}


## Where the flagship is: a place, or ("") in low orbit round the region's own world.
func berth(region_id: String, place_id: String) -> Dictionary:
	if place_id != "":
		return place(region_id, place_id)
	var r := region(region_id)
	var d := float(BERTHS.get(region_id, BERTH))
	return {"id": "", "type": "orbit", "name": "Low orbit", "where": "Low orbit", "body": region_id, "dist": d, "orbit": d * float(r["km"]),
		"angle": 0.6, "period": float(r["skim"]) * pow(d, 1.5), "lean": lean(r)}


## Where an arriving flagship docks: the region's first station, "" low orbit.
func arrival(region_id: String) -> String:
	for p: Dictionary in places[region_id]:
		if p["type"] == "station":
			return p["id"]
	return ""


## A place still held by an opponent.
static func guarded(p: Dictionary) -> bool:
	return p.has("skill") and not bool(p.get("cleared", false))


func region_angle(id: String, hours: float) -> float:
	return float(_phase[id]) + TAU * hours / (float(region(id)["days"]) * 24.0)


## How brightly the Sun lights a region, Earth = 1. Real sunlight falls with the square of the
## distance (Neptune gets 1/900 of Earth's), which would leave the outer regions black: the falloff
## keeps its order but is squeezed to what a screen can show (Mercury 1.5, Jupiter 0.5, Neptune 0.2).
const LIGHT_FALLOFF := 0.45


static func sunlight(id: String) -> float:
	return pow(maxf(float(region(id)["au"]), 0.1), -LIGHT_FALLOFF)


## Which way the Sun is from a region (unit vector in the orbits' plane); zero at the Sun itself.
func sunward(id: String, hours: float) -> Vector3:
	return -region_pos(id, hours).normalized()


## The system chart's scale: chart units per AU, one for every orbit (2026-12-24, user; the orbits were
## evenly spaced before). The planets on it stay enlarged.
const AU_UNITS := 2.35


static func ring(id: String) -> float:
	return float(region(id)["au"]) * AU_UNITS


## The inner system, crowded round the Sun at that scale: MapView has a view of its own for it.
static func is_inner(id: String) -> bool:
	return float(region(id)["au"]) < 4.0


## A region's centre on the system chart (chart units, the Sun at the origin).
## How far a world has turned about its axis at `hours`, radians: 0 has its prime face to the
## camera, growing eastwards.
func turned(region_id: String, body_id: String, hours: float) -> float:
	if body_id != region_id:
		var p := place(region_id, body_id)
		return fposmod(float(p["angle"]) + TAU * hours / float(p["period"]), TAU)
	return _first_turn(region_id) + TAU * fposmod(hours / float(TURN_HOURS[region_id]), 1.0)


## Radians a world turns in `hours`, whole turns left out.
static func turn_in(region_id: String, period: float, hours: float) -> float:
	return fmod(TAU * hours / (period if period != 0.0 else float(TURN_HOURS[region_id])), TAU)


func _first_turn(id: String) -> float:
	var a := float(_phase[id])
	# The starting planet shows its burn scar, turned part of the way towards the light.
	return (a - PI * 0.5) * 0.4 if id == START else fposmod(a * 7.3, TAU)


func region_pos(id: String, hours: float) -> Vector3:
	var a := region_angle(id, hours)
	return Vector3(cos(a), 0, -sin(a)) * ring(id)


## Hours for a beamed transfer: the real distance at `hours`, accelerating halfway at 0.5 g and
## braking the rest (docs/lore.md "Travel": Earth - Mars 3-6 days, Earth - Neptune 22).
func transfer_hours(from: String, to: String, hours: float) -> float:
	var a := Vector2.from_angle(region_angle(from, hours)) * float(region(from)["au"])
	var b := Vector2.from_angle(region_angle(to, hours)) * float(region(to)["au"])
	return ceilf(2.0 * sqrt(a.distance_to(b) * AU / TRANSFER_ACCEL) / 3600.0)


## Hours for the flagship to move between two places of a region: the real distance at 0.5 g like the
## transfers, and an hour to get under way.
func travel_hours(region_id: String, from: String, to: String, hours: float) -> float:
	var a := place_pos(region_id, berth(region_id, from), hours)
	var b := place_pos(region_id, berth(region_id, to), hours)
	return ceilf(1.0 + 2.0 * sqrt(a.distance_to(b) * 1000.0 / TRANSFER_ACCEL) / 3600.0)


static func fmt_hours(h: float) -> String:
	if h >= 48.0:
		return "%.1f days" % (h / 24.0)
	return "%d h" % ceili(h)


## What the sky holds at a place (docs/sky.md), as plain data that a battle's config and replay can carry:
## "region", "sun" (the way to Sol), "au", "worlds", nearest looking first: {"id", "at" (km from the
## place), "km" (radius), "pole", "turn" (radians)}, and "cities": at a settled world the way up at the stretch of
## its edge with the most cities in the dusk, or zero. Everything in the map's frame. A place in a
## world's shadow, or low over its night side, is moved on along its orbit to where Sol is up and the ground
## below lit: at most about a quarter of the way round. For a moon in its planet's shadow the time moves on instead. Nothing is fought or shown before a black sky.
func sky_at(region_id: String, place_id: String, hours: float) -> Dictionary:
	var p := berth(region_id, place_id)
	var sun := sunward(region_id, hours)
	var here := Vector3.ZERO
	var worlds: Array = []
	var best := -INF
	var cities := Vector3.ZERO
	var most_lights := -1.0
	# A place at a moon can't leave the planet's shadow by itself: later, up to half the moon's round, it has.
	var moon := place(region_id, place_id if p["type"] == "moon" else String(p["body"]))
	# Over Earth later too, up to a day, when only sea and the dead land are in the dusk.
	var over_earth := region_id == "earth" and moon.is_empty()
	# At Saturn the way to look is chosen for its rings.
	var rings: Array = RINGS[region_id] if region_id == "saturn" and moon.is_empty() else []
	var most_rings := -1.0
	for step in 72 * (12 if over_earth else (1 if moon.is_empty() else 19)):
		if step > 0 and step % 72 == 0:
			hours += 2.0 if over_earth else absf(float(moon["period"])) / 36.0
		# Straight ahead first, then further and further on, up to once round.
		var ahead := float(p["orbit"]) * TAU * step / 72.0
		var at := body_pos(region_id, p["body"], hours) + on_orbit(p, hours, -ahead)
		if p["type"] == "moon":
			# Close by a moon rather than in its middle, on the side of its planet.
			var up := -at.normalized().rotated(Vector3.UP, TAU * step / 72.0)
			at = body_pos(region_id, place_id, hours) + up * float(body(region_id, place_id)["km"]) * BERTH
		elif region_id in RINGS and p["body"] == region_id:
			# A little out of the plane of the rings, which would be seen exactly edge on.
			at += (p["lean"] as Basis) * Vector3.UP * float(p["orbit"]) * float(RINGS[region_id][3])
		var seen := _worlds_from(region_id, at, hours)
		var day := _day(region_id, seen, sun)
		if day > best:
			best = day
			if cities == Vector3.ZERO:
				here = at
				worlds = seen
		if day >= 0.0 and settled(region_id, seen[0]["id"]):
			# Every stretch of the orbit with dusk in sight, for the one with the most cities there.
			for up: Vector3 in _dusk_edges(seen[0], sun):
				var lights := _city_lights(region_id, seen[0], up, sun)
				if lights > most_lights:
					most_lights = lights
					cities = up
					here = at
					worlds = seen
			if step % 72 == 71 and (not over_earth or most_lights > EARTH_LIGHTS):
				break
		elif day >= 0.0 and not rings.is_empty():
			# The whole orbit, for the edge with the most of the rings behind it over lit ground.
			var to_w := (seen[0]["at"] as Vector3).normalized()
			var side := to_w.cross(Vector3.UP if absf(to_w.y) < 0.9 else Vector3.RIGHT).normalized()
			var a := seen_radius(seen[0])
			for i in 24:
				var up := side.rotated(to_w, TAU * i / 24.0) * cos(a) - to_w * sin(a)
				if up.dot(sun) < 0.12:
					continue
				var much := _rings_ahead(rings, seen[0], up)
				if much > most_rings:
					most_rings = much
					cities = up
					here = at
					worlds = seen
		elif rings.is_empty() and best >= 0.0 and (cities == Vector3.ZERO or (step % 72 == 71 and (not over_earth or most_lights > EARTH_LIGHTS))):
			break
	if sun == Vector3.ZERO:
		sun = -here.normalized()
	return {"region": region_id, "sun": sun, "au": float(region(region_id)["au"]), "worlds": worlds, "edge": cities}


## Every location a battle without a run can be set at: region ids, each with its moons after it as region.Moon.
static func locations() -> Array:
	var out: Array = []
	for r: Dictionary in REGIONS:
		out.append(r["id"])
		for m: Array in r["moons"]:
			out.append("%s.%s" % [r["id"], m[0]])
	return out


## The sky at one of them, on a map of its own rolled from `map_seed`.
static func location_sky(at: String, map_seed: int, hours: float) -> Dictionary:
	return RunState.create(map_seed).map.sky_at(at.get_slice(".", 0), at.get_slice(".", 1) if at.contains(".") else "", hours)


## How high Sol stands (sine) at the stretch of a world's edge looked at for cities; the picture then turns it a little
## (LocationSky.create).
const DUSK := -0.05


## City light (_city_lights) that makes a view of Earth worth keeping.
const EARTH_LIGHTS := 0.25


## The two spots on a world's edge where Sol is that low, as the way up there.
static func _dusk_edges(w: Dictionary, sun: Vector3) -> Array:
	var to_w := (w["at"] as Vector3).normalized()
	var across := (sun - to_w * sun.dot(to_w)).normalized()
	var side := to_w.cross(across)
	# up = -to_w * a + across * b + side * c, of length 1, with up.sun = DUSK.
	var a := sin(seen_radius(w))
	var b := (DUSK + a * to_w.dot(sun)) / maxf(across.dot(sun), 0.001)
	var c := 1.0 - a * a - b * b
	if c < 0.0:
		return []
	return [across * b - to_w * a + side * sqrt(c), across * b - to_w * a - side * sqrt(c)]


## How many cities a world has, coarsely, by its id: CITY_MAP cells of longitude and latitude in its own frame.
static var _city_maps := {}
const CITY_MAP := Vector2i(64, 32)


## How much city light the picture has round the edge at `up`: the ground before it, and only what lies in the dark.
static func _city_lights(region_id: String, w: Dictionary, up: Vector3, sun: Vector3) -> float:
	var id: String = w["id"]
	if not _city_maps.has(id):
		_city_maps[id] = _city_map(region_id, id)
	var cells: PackedFloat32Array = _city_maps[id]
	var own := lean(region(region_id)) * Basis(Vector3.UP, float(w["turn"]))
	var to_w := (w["at"] as Vector3).normalized()
	var side := to_w.cross(up)
	var sum := 0.0
	for nearer: float in [0.05, 0.14, 0.28]:
		for along: float in [-0.35, -0.12, 0.12, 0.35]:
			var n := (up - to_w * nearer + side * along).normalized()
			var p := n * own
			var x := int(fposmod(atan2(p.x, p.z) / TAU, 1.0) * CITY_MAP.x) % CITY_MAP.x
			var y := mini(int((0.5 - asin(clampf(p.y, -1.0, 1.0)) / PI) * CITY_MAP.y), CITY_MAP.y - 1)
			sum += cells[y * CITY_MAP.x + x] * smoothstep(0.12, -0.04, n.dot(sun))
	return sum


static func _city_map(region_id: String, id: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var real: Image = null
	if id == "earth":
		real = (load("res://assets/map/earth_lights.webp") as Texture2D).get_image()
		if real.is_compressed():
			real.decompress()
		real.clear_mipmaps()
		# Halved step by step, so that every city still counts.
		while real.get_width() > CITY_MAP.x:
			real.shrink_x2()
	var share := town_lights(region_id, id)
	var town_seed := float(id.hash() % 500)
	for y in CITY_MAP.y:
		var lat := (0.5 - (y + 0.5) / CITY_MAP.y) * PI
		for x in CITY_MAP.x:
			var lon := wrapf((x + 0.5) / CITY_MAP.x * TAU, -PI, PI)
			if real != null:
				# As map_ground's ground_uv; none in the dead land.
				var dead := absf(lon) < 0.66 and absf(lat - 0.665) < 0.3
				var u := fposmod((lon + deg_to_rad(float(MapModels.REAL_GROUND["earth"]))) / TAU + 0.5, 1.0)
				out.append(0.0 if dead else real.get_pixel(int(u * real.get_width()) % real.get_width(), y * real.get_height() / CITY_MAP.y).r)
			else:
				# map_towns' settled stretches.
				var p := Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat))
				out.append(smoothstep(0.57 - 0.07 * share, 0.70 - 0.07 * share, _ground_fbm(p * 2.1 + Vector3.ONE * town_seed)))
	return out


## map_noise's fbm of 5 octaves, number for number.
static func _ground_fbm(p: Vector3) -> float:
	var v := 0.0
	var a := 0.5
	for i in 5:
		var c := p.floor()
		var f := p - c
		f = f * f * f * (f * (f * 6.0 - Vector3.ONE * 15.0) + Vector3.ONE * 10.0)
		var at := [0.0, 0.0]
		for z in 2:
			at[z] = lerpf(lerpf(_ground_hash(c + Vector3(0, 0, z)), _ground_hash(c + Vector3(1, 0, z)), f.x),
				lerpf(_ground_hash(c + Vector3(0, 1, z)), _ground_hash(c + Vector3(1, 1, z)), f.x), f.y)
		v += a * lerpf(at[0], at[1], f.z)
		p = Vector3(0.8 * p.y + 0.6 * p.z, -0.8 * p.x + 0.36 * p.y - 0.48 * p.z, -0.6 * p.x - 0.48 * p.y + 0.64 * p.z) * 2.03 + Vector3.ONE * 7.1
		a *= 0.5
	return v


## map_noise's hash: 32-bit whole numbers that wrap round.
static func _ground_hash(c: Vector3) -> float:
	const ALL := 0xffffffff
	var x := ((int(c.x) + 100000) * 1664525 + 1013904223) & ALL
	var y := ((int(c.y) + 100000) * 1664525 + 1013904223) & ALL
	var z := ((int(c.z) + 100000) * 1664525 + 1013904223) & ALL
	x = (x + y * z) & ALL
	y = (y + z * x) & ALL
	z = (z + x * y) & ALL
	x ^= x >> 16
	y ^= y >> 16
	z ^= z >> 16
	x = (x + y * z) & ALL
	return float(x >> 8) / 16777216.0


## What circles a world in a flat ring: from and to (its radii), how thick, and how far above its plane a place there
## is, in shares of its orbit: in it, it would be seen edge on. LocationSky lays the others its own way.
const RINGS := {"mercury": [1.32, 2.05, 0.09, 0.0], "saturn": [1.24, 2.27, 0.02, 0.10], "sun": [1.6, 7.0, 0.25, 0.03]}


## How much of a ring lies behind the edge of a world at `up`, just over it.
static func _rings_ahead(ring: Array, w: Dictionary, up: Vector3) -> float:
	var pole: Vector3 = w["pole"]
	var at := (w["at"] as Vector3) / float(w["km"])
	var d0 := (at + up).normalized()
	var over := (up - d0 * up.dot(d0)).normalized()
	var sum := 0.0
	for high: float in [-0.02, 0.02, 0.06, 0.12]:
		var d := (d0 + over * high).normalized()
		for i in 12:
			var p := d * (0.15 + 0.3 * i) - at
			var h := p.dot(pole)
			var r := (p - pole * h).length()
			if r > float(ring[0]) and r < float(ring[1]):
				sum += exp(-pow(h / (float(ring[2]) + 0.05), 2.0))
	return sum
## How far clear of a world's edge Sol has to be, radians.
const SUN_CLEAR := 0.10
## How far from a near world's middle Sol has to be, radians: 90 degrees is right over the edge of its day.
const SUN_HIGH := 2.15


func _worlds_from(region_id: String, here: Vector3, hours: float) -> Array:
	var out: Array = []
	for b: Dictionary in bodies(region_id):
		out.append({"id": b["id"], "at": body_pos(region_id, b["id"], hours) - here, "km": b["km"],
			"pole": lean(region(region_id)) * Vector3.UP, "turn": turned(region_id, b["id"], hours)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return seen_radius(x) > seen_radius(y))
	return out


## Half the angle a world of `sky_at` takes up in the sky, radians.
static func seen_radius(w: Dictionary) -> float:
	return asin(clampf(float(w["km"]) / maxf((w["at"] as Vector3).length(), 0.001), 0.0, 1.0))


## How far Sol is past where it has to be, radians: clear of every world, and high enough over the nearest to light
## the ground below; over a settled one also low enough that its night side with the city lights is in sight
## (LocationSky._dusk). Under 0 it is not.
static func _day(region_id: String, worlds: Array, sun: Vector3) -> float:
	if sun == Vector3.ZERO:
		return 0.0
	var out := INF
	for i in worlds.size():
		var w: Dictionary = worlds[i]
		var wide := seen_radius(w)
		var need := maxf(wide + SUN_CLEAR, SUN_HIGH) if i == 0 and wide > 0.25 else wide + SUN_CLEAR
		var apart := (w["at"] as Vector3).angle_to(sun)
		if i == 0 and wide > 0.25 and settled(region_id, w["id"]):
			var most := PI - wide - 0.22
			out = minf(out, most - apart)
			need = maxf(wide + SUN_CLEAR, most - 0.30)
		out = minf(out, apart - need)
	return out
