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
## Gear category -> {gear id: weight}, rolled once per slot (repeats allowed); a category left out
## keeps the hull's default gear.
@export var gear_weights: Dictionary = {}
## Hardpoint id -> chance its point-defense-capable gun starts in PD mode.
@export var pd_chance: Dictionary = {}
## Armour thickness step ("-2".."2") -> weight (ModuleDef.THICKNESS_*, 2026-12-18); empty = Normal.
@export var armour_thickness_weights: Dictionary = {}


## Boosters that dodge a railgun shot (safe kits).
const DODGE_BOOSTERS := ["kick", "thruster_overburn"]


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
	var gear := {}
	for cat: String in gear_weights:
		var got: Array = []
		# No repeats while another option is left (2026-12-23: all gear draws from one charge
		# pool, so a second copy of a gear adds nothing).
		var left: Dictionary = (gear_weights[cat] as Dictionary).duplicate()
		for i in int(h.ability_slots.get(cat, 0)):
			var gid := pick(left, rng)
			if gid != "":
				got.append(gid)
				if left.size() > 1:
					left.erase(gid)
		gear[cat] = got
	# Safe kit (SkillLevel.safe_kit, Elite and Ace): a railgun dodge in the booster slot (re-picked
	# between Kick and Thruster Overburn by this personality's weights) and an Interceptors rack.
	if skill and skill.safe_kit:
		var b: Array = gear.get("boosters", [])
		if not b.is_empty() and not (String(b[0]) in DODGE_BOOSTERS):
			var w := {}
			var bw: Dictionary = gear_weights.get("boosters", {})
			for id: String in DODGE_BOOSTERS:
				if bw.has(id):
					w[id] = bw[id]
			b[0] = pick(w, rng) if not w.is_empty() else "kick"
		var c: Array = gear.get("cells", [])
		if not c.is_empty() and not c.has("interceptors"):
			c[c.size() - 1] = "interceptors"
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
