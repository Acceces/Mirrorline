class_name SolarMap
extends RefCounted
## The map's world (docs/map.md "Built: first step"): the solar system as REGIONS (layer 1) and the
## places inside each one (layer 2), rolled from the run seed. Pure data and geometry: positions
## are functions of the run's clock (hours), so planets, moons and stations keep moving as time passes. Drawn by MapView. Units: hours, AU for real distances, "chart units" for drawn ones.

## Inner to outer. "au" and "days" are the real orbit; "ring" and "radius" are drawn sizes (orbits
## evenly spaced and planets enlarged, or the inner system would be a dot). "skills": what its
## opponents are rolled from; "gear": how much gear they carry. "look": the surface kind of
## map_region.gdshader. Moons: name, real period (hours), drawn radius.
const REGIONS := [
	# The Sun: the innermost, most contested mirror networks and their heat-damaged wrecks (docs/lore.md).
	{"id": "sun", "name": "Sun", "au": 0.0, "days": 25.0, "ring": 0.0, "radius": 1.3, "skills": ["veteran", "elite"], "gear": 4,
		"look": 6, "a": Color("#ffcf8a"), "b": Color("#e0661c"), "moons": []},
	{"id": "mercury", "name": "Mercury", "au": 0.39, "days": 88.0, "ring": 11.0, "radius": 0.65, "skills": ["veteran", "elite"], "gear": 4,
		"look": 0, "a": Color("#8a8178"), "b": Color("#4c4640"), "moons": []},
	{"id": "venus", "name": "Venus", "au": 0.72, "days": 224.7, "ring": 16.5, "radius": 1.05, "skills": ["regular", "veteran"], "gear": 3,
		"look": 2, "a": Color("#cbb98f"), "b": Color("#97825a"), "moons": []},
	{"id": "earth", "name": "Earth", "au": 1.0, "days": 365.2, "ring": 22.5, "radius": 1.1, "skills": ["rookie", "regular"], "gear": 2,
		"look": 1, "a": Color("#1d4258"), "b": Color("#75735a"), "moons": [["Moon", 655.7, 0.3]]},
	{"id": "mars", "name": "Mars", "au": 1.52, "days": 687.0, "ring": 29.0, "radius": 0.85, "skills": ["regular", "regular", "veteran"], "gear": 3,
		"look": 5, "a": Color("#a8714e"), "b": Color("#5e3b2c"), "moons": [["Phobos", 7.7, 0.12], ["Deimos", 30.3, 0.1]]},
	{"id": "belt", "name": "Asteroid belt", "au": 2.77, "days": 1682.0, "ring": 36.5, "radius": 0.42, "skills": ["regular", "veteran"], "gear": 3,
		"look": 0, "a": Color("#7d7a74"), "b": Color("#3f3d3a"), "moons": []},
	{"id": "jupiter", "name": "Jupiter", "au": 5.2, "days": 4331.0, "ring": 45.0, "radius": 2.3, "skills": ["veteran", "elite"], "gear": 4,
		"look": 3, "a": Color("#c0a888"), "b": Color("#7d5b42"), "moons": [["Io", 42.5, 0.2], ["Europa", 85.2, 0.18], ["Ganymede", 171.7, 0.28], ["Callisto", 400.5, 0.26]]},
	{"id": "saturn", "name": "Saturn", "au": 9.58, "days": 10747.0, "ring": 54.0, "radius": 1.95, "skills": ["elite"], "gear": 4,
		"look": 3, "a": Color("#cdbb92"), "b": Color("#9a835c"), "moons": [["Rhea", 108.4, 0.16], ["Titan", 382.7, 0.28]]},
	{"id": "uranus", "name": "Uranus", "au": 19.2, "days": 30589.0, "ring": 62.5, "radius": 1.5, "skills": ["elite", "ace"], "gear": 4,
		"look": 4, "a": Color("#8fb0b3"), "b": Color("#6b8f95"), "moons": [["Titania", 208.9, 0.17], ["Oberon", 323.1, 0.16]]},
	{"id": "neptune", "name": "Neptune", "au": 30.05, "days": 59800.0, "ring": 70.5, "radius": 1.45, "skills": ["ace"], "gear": 4,
		"look": 4, "a": Color("#48699a"), "b": Color("#2f4870"), "moons": [["Triton", 141.0, 0.22]]},
]
const START := "earth"
## Metres in an AU, and the 1g the sail transfers are flown at (docs/lore.md "Travel").
const AU := 1.495979e11
const TRANSFER_ACCEL := 9.81

const STATION_NAMES := ["Halden", "Corrigan", "Tessel", "Okonjo", "Varga", "Lindqvist", "Marrow", "Sable", "Ibarra", "Pell", "Anselm", "Quarry", "Dunmore", "Reyes", "Kestrel", "Bright"]
const STATION_KINDS := ["Station", "Dock", "Relay", "Yard"]
const NETWORK_NAMES := ["Helion", "Argent", "Morrow", "Sunward", "Calder", "Vantage", "Orrery", "Lumen", "Castellan", "Perihel"]

## Region id -> Array of places: {"id", "type" (station / moon / derelict / fleet), "name", "orbit"
## (chart units), "angle", "period" (hours), "radius" (drawn), and for guarded places "skill", "personality", "gear", "cleared"}.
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
		var list: Array = []
		for moon: Array in r["moons"]:
			list.append({"type": "moon", "name": moon[0], "period": moon[1], "radius": moon[2]})
		# One or two stations; the first is where an arriving flagship docks.
		for i in 1 + rng.randi() % 2:
			list.append({"type": "station", "name": "%s %s" % [st.pop_back() if not st.is_empty() else r["name"], STATION_KINDS[rng.randi() % STATION_KINDS.size()]], "radius": 0.42})
		# Every fight has a reason (docs/map.md): a guarded wreck, or a convoy's cargo.
		for i in 2 + rng.randi() % 2:
			var derelict := i == 0 or rng.randf() < 0.4
			var skills: Array = r["skills"]
			var name := "%s derelict" % nw[rng.randi() % nw.size()] if derelict else "Convoy %d" % (100 + rng.randi() % 900)
			list.append({"type": "derelict" if derelict else "fleet", "name": name, "radius": 0.3 if derelict else 0.38,
				"skill": skills[rng.randi() % skills.size()], "personality": pers[rng.randi() % pers.size()], "gear": r["gear"], "cleared": false})
		_place(list, r, rng)
		m.places[r["id"]] = list
	return m


## Orbits for a region's places: moons in their real order, the rest shuffled in between, evenly
## spaced from just outside the planet (or its rings) to OUTER, and spread round it by the golden
## angle so they start well apart.
const OUTER := 4.7


static func _place(list: Array, r: Dictionary, rng: RandomNumberGenerator) -> void:
	var moons := list.filter(func(p: Dictionary) -> bool: return p["type"] == "moon")
	var rest := _shuffled(list.filter(func(p: Dictionary) -> bool: return p["type"] != "moon"), rng)
	var inner := near_radius(r) * (2.3 if r["id"] == "saturn" else 1.0) + (0.4 if r["id"] == "saturn" else 0.75)
	var a0 := rng.randf() * TAU
	var n := list.size()
	list.clear()
	for i in n:
		var p: Dictionary
		if rest.is_empty() or (not moons.is_empty() and rng.randf() < float(moons.size()) / float(moons.size() + rest.size())):
			p = moons.pop_front()
		else:
			p = rest.pop_back()
		p["orbit"] = lerpf(inner, OUTER, float(i) / float(maxi(n - 1, 1)))
		p["angle"] = a0 + i * 2.39996 + rng.randf_range(-0.2, 0.2)
		if not p.has("period"):
			p["period"] = 70.0 * pow(float(p["orbit"]) / inner, 1.5)
		p["id"] = "p%d" % i
		list.append(p)


## The planet's radius in its region's picture (chart units, like the places' orbits).
static func near_radius(r: Dictionary) -> float:
	if r["id"] == "saturn":
		return 1.0
	return 0.75 if r["id"] == "belt" else 0.95 + 0.27 * float(r["radius"])


## A place in its region's orbital plane, the planet at the origin.
static func place_pos(p: Dictionary, hours: float) -> Vector3:
	return on_orbit(p, hours, 0.0)


## The point of a place's orbit `back` chart units behind it.
static func on_orbit(p: Dictionary, hours: float, back: float) -> Vector3:
	var a := float(p["angle"]) + TAU * hours / float(p["period"]) - back / float(p["orbit"])
	return Vector3(cos(a), 0, -sin(a)) * float(p["orbit"])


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


## Where an arriving flagship docks: the region's first station.
func arrival(region_id: String) -> String:
	for p: Dictionary in places[region_id]:
		if p["type"] == "station":
			return p["id"]
	return places[region_id][0]["id"]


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


## A region's centre on the system chart (chart units, the Sun at the origin).
func region_pos(id: String, hours: float) -> Vector3:
	var a := region_angle(id, hours)
	return Vector3(cos(a), 0, -sin(a)) * float(region(id)["ring"])


## Hours for a beamed transfer: the real distance at `hours`, accelerating halfway at 1g and
## braking the rest (docs/lore.md "Travel": Earth - Mars 2-4 days, Earth - Neptune 15).
func transfer_hours(from: String, to: String, hours: float) -> float:
	var a := Vector2.from_angle(region_angle(from, hours)) * float(region(from)["au"])
	var b := Vector2.from_angle(region_angle(to, hours)) * float(region(to)["au"])
	return ceilf(2.0 * sqrt(a.distance_to(b) * AU / TRANSFER_ACCEL) / 3600.0)


## Hours for the flagship to move between two places of a region.
func travel_hours(region_id: String, from: String, to: String, hours: float) -> float:
	var d := place_pos(place(region_id, from), hours).distance_to(place_pos(place(region_id, to), hours))
	return ceilf(2.0 + 1.1 * d)


static func fmt_hours(h: float) -> String:
	if h >= 48.0:
		return "%.1f days" % (h / 24.0)
	return "%d h" % ceili(h)
