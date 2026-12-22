extends Node
## Loads every data resource at startup and serves them by id.
## Add a new weapon/hull/enemy by dropping a .tres into the matching data folder.

const WEAPON_DIR := "res://data/weapons"
const HULL_DIR := "res://data/hulls"
const SKILL_DIR := "res://data/skills"
const PERSONALITY_DIR := "res://data/personalities"
const MODULE_DIR := "res://data/modules"

var weapons: Dictionary = {}
var hulls: Dictionary = {}
## AI opponents (2026-12-17, docs/ai.md "Skill and personality"): skill levels and personalities.
var skills: Dictionary = {}
var personalities: Dictionary = {}
var modules: Dictionary = {}


func _ready() -> void:
	_load_dir(WEAPON_DIR, weapons)
	_load_dir(HULL_DIR, hulls)
	_load_dir(SKILL_DIR, skills)
	_load_dir(PERSONALITY_DIR, personalities)
	_load_dir(MODULE_DIR, modules)
	print("[GameDB] loaded %d weapons, %d hulls, %d skill levels, %d personalities, %d modules" % [weapons.size(), hulls.size(), skills.size(), personalities.size(), modules.size()])


func get_weapon(id: String) -> WeaponDef:
	return weapons.get(id) as WeaponDef


func get_hull(id: String) -> HullDef:
	return hulls.get(id) as HullDef


func get_skill(id: String) -> SkillLevel:
	return skills.get(id) as SkillLevel


func get_personality(id: String) -> Personality:
	return personalities.get(id) as Personality


## Skill levels, weakest first.
func skills_sorted() -> Array[SkillLevel]:
	var out: Array[SkillLevel] = []
	for s: SkillLevel in skills.values():
		out.append(s)
	out.sort_custom(func(a: SkillLevel, b: SkillLevel) -> bool: return a.rank < b.rank)
	return out


## Personalities by name.
func personalities_sorted() -> Array[Personality]:
	var out: Array[Personality] = []
	for p: Personality in personalities.values():
		out.append(p)
	out.sort_custom(func(a: Personality, b: Personality) -> bool: return a.display_name < b.display_name)
	return out


func get_module(id: String) -> ModuleDef:
	return modules.get(id) as ModuleDef


## Modules of one group (docs/modules.md): the group's default first (ModuleDef.DEFAULTS), then by
## display name (2026-12-23, user: the standard option always tops the list).
func modules_in_group(group: String) -> Array[ModuleDef]:
	var out: Array[ModuleDef] = []
	for m: ModuleDef in modules.values():
		if m.group == group:
			out.append(m)
	var defaults: Array = ModuleDef.DEFAULTS.get(group, [])
	out.sort_custom(func(a: ModuleDef, b: ModuleDef) -> bool:
		var da := defaults.has(a.id)
		if da != defaults.has(b.id):
			return da
		return a.display_name < b.display_name)
	return out


## Weapons that fit hardpoint `hp` (by size; missiles fit everywhere), by name.
func weapons_for_hardpoint(hp: Dictionary) -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	for w: WeaponDef in weapons.values():
		if w.fits(hp) and not w.hidden:
			out.append(w)
	out.sort_custom(func(a: WeaponDef, b: WeaponDef) -> bool: return a.display_name < b.display_name)
	return out


func _load_dir(path: String, into: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("[GameDB] cannot open %s" % path)
		return
	for f in dir.get_files():
		# Exported builds list "foo.tres.remap" instead of "foo.tres".
		var file := f.trim_suffix(".remap")
		if not file.ends_with(".tres"):
			continue
		var res: Resource = load(path.path_join(file))
		if res == null or not ("id" in res) or String(res.get("id")).is_empty():
			push_error("[GameDB] bad resource %s" % file)
			continue
		into[String(res.get("id"))] = res
