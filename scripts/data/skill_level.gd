class_name SkillLevel
extends Resource
## How competent an AI pilot is (2026-12-17, user; docs/ai.md "Skill and personality"): reaction
## time, aim, dodging, which tactics it knows and how well it reads the fight. The other half is its
## Personality (fighting style and the kit it assembles); Personality.make_pilot combines the two
## into the PilotProfile the AI flies. One .tres per level in res://data/skills/.

@export var id: String = ""
@export var display_name: String = ""
## One line on it (not shown in the skirmish picker since 2026-12-17, user).
@export_multiline var description: String = ""
## Order in the picker, 0 = weakest.
@export var rank := 0

## Seconds between threat checks and decisions (lower = sharper).
@export var reaction_time := 0.35
## Aim error at 10 km (metres): its aim point wanders this far over the target hull.
@export var aim_error := 8.0
## Chance to answer a railgun charge or a missile at all (dodges, Kicks, flares).
@export_range(0.0, 1.0) var dodge_chance := 0.5
## Advanced tactics: railgun dodges timed to the shot and flown on the main drive, cranking between
## shots, flares timed to the wave, the swarm fired into spent flares (PilotProfile.tactics).
@export var tactics := false
## Reads the fight: fights at the range the two loadouts favour and changes range when losing
## the trade (PilotProfile.adaptive_range).
@export var adaptive_range := false
## Chance a railgun charge is a feint (PilotProfile.feint_chance).
@export_range(0.0, 1.0) var feint_chance := 0.0
## Kit quality (2026-12-18, user): the personality's rolled kit always has a railgun dodge (Kick or
## Thruster Overburn) in the booster slot and at least one Interceptors rack (Personality.roll_kit).
## It doesn't counter-pick the player's loadout.
@export var safe_kit := false
