class_name Personality
extends Resource
## An AI fighting style (2026-12-17, user; docs/ai.md "Skill and personality"): the range it
## prefers, how it flies and fights, and the kit it assembles for that, rolled with some randomness
## each battle so the same personality doesn't always bring the same loadout. Laid on top of a
## SkillLevel (make_pilot). One .tres per personality in res://data/personalities/.

@export var id: String = ""
@export var display_name: String = ""
## One line on it (not shown in the skirmish picker since 2026-12-17, user).
@export_multiline var description: String = ""
## Hull it flies (null = the Harrow).
@export var hull: HullDef

@export_group("Style")
## The band it wants to fight in (metres).
@export var range_min := 6000.0
@export var range_max := 12000.0
## How strongly it keeps to that band when choosing a range (PilotProfile.range_loyalty).
@export var range_loyalty := 0.3
## Jousting instead of a range band (PilotProfile.joust): run in to joust_speed closing, pass,
## turn back from joust_out.
@export var joust := false
@export var joust_speed := 3500.0
@export var joust_out := 25000.0
## Fastest closing / opening speed it uses (m/s).
@export var max_closing := 600.0
## Velocity error (m/s) worth a main-drive burn; smaller errors go to the thrusters.
@export var burn_threshold := 300.0
## 0..1: how hard it presses a weakened target, how eagerly it swarms and Overburns.
@export var aggression := 0.5
## 0..1: how early it breaks off when damaged, how far it keeps from the target's guns.
@export var caution := 0.5
## Random sideways thruster pushes: seconds between them, strength (0..1 of thruster thrust).
@export var jink_interval := Vector2(1.5, 3.0)
@export var jink_strength := 0.6
## Minimum hit odds before firing guns / missiles, and before a railgun charge.
@export var min_odds := 0.1
@export var railgun_min_odds := 0.14
## 0-100: how far the style above is re-rolled each battle (PilotProfile.rolled).
@export_range(0, 100) var variance := 30

@export_group("Kit")
## Module group -> {module id: weight}; a group left out keeps the hull's default.
@export var module_weights: Dictionary = {}
## Gear id -> weight, rolled once per gear slot without repeats (2026-12-23: open gear slots; was
## category -> {gear id: weight}, still read by flattening); empty keeps the hull's default gear.
@export var gear_weights: Dictionary = {}
## Hardpoint id -> chance its point-defense-capable gun starts in PD mode.
@export var pd_chance: Dictionary = {}
## Armour thickness step ("-2".."2") -> weight (ModuleDef.THICKNESS_*, 2026-12-18); empty = Normal.
@export var armour_thickness_weights: Dictionary = {}


## Boosters that dodge a railgun shot (safe kits).
const DODGE_BOOSTERS := ["kick", "thruster_overburn"]


## gear_weights as gear id -> weight (an old category -> {id: weight} form flattened).
func flat_gear_weights() -> Dictionary:
	var out := {}
	for k: Variant in gear_weights:
		var v: Variant = gear_weights[k]
		if v is Dictionary:
			for id: Variant in v:
				out[String(id)] = float(out.get(String(id), 0.0)) + float(v[id])
		else:
			out[String(k)] = float(v)
	return out


func get_hull() -> HullDef:
	return hull if hull else GameDB.get_hull("harrow")


## The pilot this personality flies at `skill`.
func make_pilot(skill: SkillLevel) -> PilotProfile:
	var p := PilotProfile.new()
	p.id = "%s_%s" % [skill.id, id]
	p.display_name = "%s %s" % [skill.display_name, display_name]
	p.description = description
	p.range_min = range_min
	p.range_max = range_max
	p.range_loyalty = range_loyalty
	p.joust = joust
	p.joust_speed = joust_speed
	p.joust_out = joust_out
	p.max_closing = max_closing
	p.burn_threshold = burn_threshold
	p.aggression = aggression
	p.caution = caution
	p.jink_interval = jink_interval
	p.jink_strength = jink_strength
	p.min_odds = min_odds
	p.railgun_min_odds = railgun_min_odds
	p.variance = variance
	p.face_target = true
	p.reaction_time = skill.reaction_time
	p.aim_error = skill.aim_error
	p.dodge_chance = skill.dodge_chance
	p.tactics = skill.tactics
	p.adaptive_range = skill.adaptive_range
	p.feint_chance = skill.feint_chance
	return p


## This battle's kit ({"loadout", "pd_modes", "abilities",
## "modules"}): every hardpoint gets the hull's default weapon, PD modes, gear and modules are
## rolled from the weights with `rng` (seeded from the battle seed: a replay rolls the same kit).
func roll_kit(rng: RandomNumberGenerator, skill: SkillLevel = null) -> Dictionary:
	var h := get_hull()
	var lo: Dictionary = h.default_loadout.duplicate()
	var pd := {}
	for hp: Dictionary in h.hardpoints:
		var w := GameDB.get_weapon(String(lo.get(hp["id"], "")))
		if w and w.pd_capable:
			var chance := float(pd_chance.get(hp["id"], 1.0 if bool(h.default_pd_modes.get(hp["id"], w.pd_default)) else 0.0))
			pd[hp["id"]] = rng.randf() < chance
	var gear: Array = []
	var left := flat_gear_weights()
	for i in h.gear_slots:
		var gid := pick(left, rng)
		if gid == "":
			break
		gear.append(gid)
		left.erase(gid)  # a gear fits only once (2026-12-23)
	if gear_weights.is_empty():
		gear = h.default_gear.duplicate()
	# Safe kit (SkillLevel.safe_kit, Elite and Ace): a railgun dodge (Kick or Thruster Overburn, by
	# this personality's weights) and Interceptors, each replacing a rolled gear from the end.
	if skill and skill.safe_kit and not gear.is_empty():
		var w := {}
		var fw := flat_gear_weights()
		for id: String in DODGE_BOOSTERS:
			if fw.has(id):
				w[id] = fw[id]
		var need: Array = []
		if not gear.any(func(g: Variant) -> bool: return String(g) in DODGE_BOOSTERS):
			need.append(pick(w, rng) if not w.is_empty() else "kick")
		if not gear.has("interceptors"):
			need.append("interceptors")
		var k := gear.size() - 1
		for g: String in need:
			while k >= 0 and (String(gear[k]) in DODGE_BOOSTERS or String(gear[k]) == "interceptors"):
				k -= 1
			if k < 0:
				break
			gear[k] = g
			k -= 1
	# Armour thickness (2026-12-18): by this personality's lean; safe kits never take the extremes.
	var thick := 0
	if not armour_thickness_weights.is_empty():
		thick = int(pick(armour_thickness_weights, rng))
	if skill and skill.safe_kit:
		thick = clampi(thick, -1, 1)
	var mods := {}
	for group: String in module_weights:
		var mid := pick(module_weights[group], rng)
		if mid != "" and GameDB.get_module(mid) != null:
			mods[group] = [mid]
	return {"loadout": lo, "pd_modes": pd, "abilities": gear, "modules": mods, "armour_thickness": thick}


## A weighted pick from {id: weight} (keys sorted, so the roll doesn't depend on dictionary order).
static func pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var total := 0.0
	for k: Variant in keys:
		total += maxf(float(weights[k]), 0.0)
	if total <= 0.0:
		return ""
	var r := rng.randf() * total
	for k: Variant in keys:
		r -= maxf(float(weights[k]), 0.0)
		if r <= 0.0:
			return String(k)
	return String(keys[-1])
