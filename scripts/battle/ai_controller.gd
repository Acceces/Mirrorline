class_name AIController
extends RefCounted
## Duel pilot (rebuilt 2026-12-06 for one-on-one duels, docs/duels.md + docs/ai.md). Writes the
## same Ship inputs as the player: main drive, RCS thrust, desired orientation, aim point.
## Behaviour comes from a PilotProfile.
##
## Layers, every frame:
## 1. Sensing: range, relative velocity, own and target state, threats.
## 2. Intent (re-chosen every reaction_time, with hysteresis): HOLD (stay in the range band),
##    PRESS (close in while the target is weak: damaged or its railgun just fired), BREAK (open to
##    long range when badly damaged: fire from far away is easier to dodge).
## 3. Movement on RELATIVE velocity: the wanted relative velocity is a closing speed toward the
##    intent's range and zero sideways drift (so a duel stays local). Small errors, jinks and
##    dodges use RCS with the nose kept on the target; only big errors turn the ship and burn the
##    main drive (hysteresis + an attack window afterwards).
## 4. Weapons: per-pilot minimum hit odds (stricter for the railgun, relaxed while the target
##    burns in a straight line), and an aim point that wanders by the pilot's
##    aim error.

## How many missiles at once the AI trusts its point defense (the autocannons) to handle; above
## it, flares and interceptors (replaced APS charges in these decisions, 2026-12-09).
const PD_HANDLES := 1
## Burn the main drive when the nose is within this of the wanted direction (cosine).
const ALIGN_COS := 0.94
## After a main-drive manoeuvre, keep the nose on the target at least this long.
const ATTACK_MIN_TIME := 2.5
## Velocity errors (m/s) that start / end a main-drive manoeuvre: at least these, scaled up with
## RCS strength (what RCS can fix in a few seconds is left to RCS).
const MAIN_ON_MIN := 220.0
const MAIN_OFF_MIN := 60.0
## RCS proportional gain: full RCS thrust at this many seconds' worth of RCS acceleration.
const RCS_GAIN_TIME := 1.0
## Range control: closing speed per metre outside the wanted range.
const RANGE_GAIN := 0.1
## PilotProfile.range_loyalty at which a personality sticks to its band (Brawler, Marksman).
const LOYAL := 0.5
## Dodge: seconds of full RCS sideways, and the minimum gap between dodges.
const DODGE_TIME := 1.3
const DODGE_COOLDOWN := 2.0
## React to homing missiles inside this range.
const MISSILE_REACT_RANGE := 9000.0
## PRESS lasts this long (random) before it is re-evaluated.
const PRESS_TIME := Vector2(6.0, 10.0)
## BREAK opens to at least this range, for this long before re-evaluating.
const BREAK_RANGE_MIN := 18000.0
const BREAK_TIME := 15.0
## Range picking and the damage ledger (2026-12-17, user: "kited on the edge of my railgun range
## it didn't close the gap"; "if it's taking a lot of damage it just keeps doing what it's doing").
## Candidate fighting ranges (m) scored by _range_score.
const RANGE_STEPS := [2000.0, 3000.0, 4000.0, 6000.0, 8000.0, 10000.0, 13000.0, 16000.0, 20000.0, 24000.0, 28000.0, 32000.0, 36000.0]
## Share of a missile stream's damage assumed to get through point defense / interceptors.
const MISSILE_GET_THROUGH := 0.35
## Share of a telegraphed (charged) shot's hits left after the target's warned dodges.
const CHARGED_DODGED := 0.7
## Damage ledger window (s): Integrity lost and dealt within it.
const LEDGER_WINDOW := 10.0
## Losing the trade: taken at least this share of own max Integrity more than dealt in the window.
const LOSING_SHARE := 0.12
## CLOSE / OPEN (changing range because the trade is lost) last this long before re-evaluating.
const SHIFT_TIME := Vector2(8.0, 12.0)
## A range change this far from the goal is flown urgently: harder closing, earlier burns, Overburn.
const URGENT_GAP := 5000.0
## Weaving approach (CLOSE from beyond goal + WEAVE_MARGIN): burn this far off the line to the
## target (sin 0.53 = 32 deg), switching sides every WEAVE_FLIP s: the main drive keeps pushing it
## sideways, so a constant-velocity lead (a railgun's) misses.
const WEAVE_MARGIN := 3000.0
const WEAVE_SIDE := 0.53
const WEAVE_FLIP := Vector2(1.0, 2.2)
## ...and only beyond this range: closer in, it closes nose-on and shoots (its own odds are good).
const WEAVE_MIN_RANGE := 15000.0
## Kick breaks the lock of missiles within Ability.BOOST_LOCK_BREAK_RANGE: kicked when one is this
## many seconds out (the AI only sees it once per reaction_time, so a little early).
const KICK_MISSILE_TTI := 0.3
## Outmatched (2026-12-19, user: "if the ai sees that the player has a lot more integrity than them
## it would play more passively and try to use its maneuverability to wear the player down"): from
## the target's Integrity over its own (_outmatched, 0 at OUTMATCH_RATIO.x, 1 at .y; Veteran and
## up, adaptive_range) it fights where the target hurts it least (HOLD fear + OUTMATCH_FEAR), stops
## pressing on the target's reload and closing to trade when losing, keeps its odds gates when
## losing, jinks harder and more often, and a range-loyal personality may stand off up to
## OUTMATCH_LOYAL_STRETCH past the top of its band.
const OUTMATCH_RATIO := Vector2(1.3, 2.5)
const OUTMATCH_FEAR := 2.5
const OUTMATCH_JINK := 0.6
const OUTMATCH_LOYAL_STRETCH := 0.4

var battle: Battle
var ship: Ship
var pilot: PilotProfile
## Current intent: "HOLD", "PRESS", "BREAK", "CLOSE" or "OPEN" (shown in --log).
var intent := "HOLD"
## The range the current intent flies to (m; 0 = the pilot band, HOLD without adaptive_range).
var _goal_range := 0.0
## Damage ledger: [battle time, amount] of Integrity lost (taken) and dealt to the target, and the
## Integrity seen last step (only drops count; repairs don't).
var _taken: Array = []
var _dealt: Array = []
var _last_int := -1.0
var _last_target_int := -1.0
## Missiles already answered with a Kick (Projectile.uid).
var _kicked: Dictionary = {}
## Weaving approach: the current side (unit, across the line to the target) and time to the flip.
var _weave_side := Vector3.ZERO
var _weave_left := 0.0

var _intent_left := 0.0
var _think_timer := 0.0
var _manoeuvring := false
var _attack_left := 0.0
var _jink := Vector3.ZERO
var _jink_left := 0.0
var _jink_timer := 0.0
var _dodge_dir := Vector3.ZERO
var _dodge_left := 0.0
## Tactics: this dodge burns the main drive along the CURRENT nose (it already points well off
## the threat's line), no turn.
var _dodge_burn_nose := false
## This dodge swings the nose onto the dodge line and burns (Vector engine: fast turning).
var _dodge_turn := false
## Tactics: a railgun dodge armed to start at this battle time (the predicted shot), -1 = none.
var _rail_dodge_at := -1.0
var _rail_dodge_len := 0.0
## Railgun dodge without a Kick ready (2026-12-17): the nose direction it swings to while the
## shooter charges (~55 deg off the line of fire), so the main drive is mostly sideways when the
## dodge starts. ZERO = not pre-turning.
var _rail_preturn := Vector3.ZERO
var _rail_threat_dir := Vector3.ZERO
## The enemy railgun the armed dodge answers: a charge it lets go (a feint) disarms the dodge.
var _rail_threat_mount: WeaponMount = null
## Own railgun feints: the charge share to let go at (-1 = this charge not decided yet, 2 = real),
## and whether the last decided charge was a feint (the next one is then real).
var _feint_at := -1.0
var _feinted_last := false
## Tactics: the side the nose is cranked to between own railgun shots (ZERO = not cranking).
var _crank_side := Vector3.ZERO
## Jouster (2026-12-17): the side of the target this pass goes by (a direction across the line),
## re-picked at each turn-around.
var _joust_side := Vector3.ZERO
## Missiles that were inbound at the last flare deployment (by Projectile.uid).
var _flared: Dictionary = {}
## Seconds the spinal gun has held the target in its arc (settled aim before a charge).
var _arc_time := 0.0
const ARC_SETTLE := 0.3
## Sideways drift (m/s, relative to the shooter) above which a railgun dodge goes against it.
const DODGE_DRIFT_CANCEL := 300.0
var _dodge_cooldown := 0.0
var _dodged: Dictionary = {}
var _aim_timer := 0.0
var _target_burn_time := 0.0
## The railgun odds gate before the settled-aim hold (ARC_SETTLE), for _gun_window: the window has
## to see the real gate, or a nose off the target never comes back (2026-12-19, fight logs: the
## hold set the gate to 2.0, the window stayed shut and the AI flew two fights without a shot).
var _rail_gate := 2.0
## Each AI has its own RNG, seeded from the battle seed: its decisions are reproducible in a
## replay, and they don't share a sequence with the rest of the simulation (docs/replay.md).
var rng := RandomNumberGenerator.new()
## Missile Swarm timing (rolled per battle from the AI's own seeded rng).
var _swarm_not_before := 0.0
var _swarm_last_chance := 0.0
var _swarm_patience := 30.0


func _init(p_battle: Battle, p_ship: Ship, p_pilot: PilotProfile) -> void:
	battle = p_battle
	ship = p_ship
	pilot = p_pilot
	# Keyed by ship name, not by controller order: a replay has no AI for the player ship.
	rng.seed = hash([battle.seed_value, ship.display_name])
	# This battle's style (PilotProfile.variance): rolled first, from the seeded RNG.
	pilot = p_pilot.rolled(rng)
	if p_pilot.variance > 0:
		print("[AI] %s (%s, variance %d): %s" % [ship.display_name, p_pilot.display_name, p_pilot.variance, pilot.style_line()])
	_think_timer = rng.randf() * pilot.reaction_time
	_jink_timer = rng.randf_range(pilot.jink_interval.x, pilot.jink_interval.y)
	# Sooner since 2026-12-17 (fight logs: duels last 30-50 s and two Brawlers never launched
	# either of their two swarms; was 6-20 s, then 25-45 s of patience).
	# The debug autopilot (the player's ship) keeps the old timing, so AI tuning runs against it
	# compare like with like (it runs this same code).
	_swarm_not_before = rng.randf_range(6.0, 20.0) if ship.is_player else rng.randf_range(4.0, 10.0)
	_swarm_last_chance = _swarm_not_before
	_swarm_patience = rng.randf_range(_swarm_wait().x, _swarm_wait().y)


func tick(dt: float) -> void:
	if not ship.alive:
		return
	ship.ai_fire_all = true
	var t := ship.target
	if t == null or not t.alive:
		t = battle.nearest_enemy(ship)
		ship.target = t
	if t == null:
		ship.main_drive = false
		ship.thrust_input = Vector3.ZERO
		return

	# --- 1. sensing
	var to := t.global_position - ship.global_position
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	var rv := ship.velocity - t.velocity          # my velocity relative to the target
	var passing := _passing(rv, dir, dist)
	_target_burn_time = _target_burn_time + dt if (t.main_drive and t.drive_throttle > 0.0) else 0.0
	_update_ledger(t)
	_kick_missiles()
	_kick_rail_slugs()
	_rail_feint()

	_think_timer -= dt
	if _think_timer <= 0.0:
		_think_timer = pilot.reaction_time
		_choose_intent(t)
		_evaluate_threats(dir)
		_use_abilities(t)

	# --- 2. wanted range for the intent
	var goal := dist
	match intent:
		"PRESS":
			goal = pilot.range_min * 0.7 if _goal_range <= 0.0 else _goal_range
		"BREAK":
			goal = maxf(pilot.range_max * 1.8, BREAK_RANGE_MIN) if _goal_range <= 0.0 else _goal_range
		"CLOSE", "OPEN":
			goal = _goal_range
		_:
			if _goal_range > 0.0:
				goal = clampf(dist, _goal_range * 0.8, _goal_range * 1.2)
			else:
				goal = clampf(dist, pilot.range_min, pilot.range_max)
	# Urgent: changing range because the trade is lost, or far off the goal (2026-12-17): close /
	# open faster and burn earlier (the band used to be met at max_closing and RCS speeds while a
	# kiter shot it to pieces).
	# A range-loyal personality outside its band gets back urgently too (2026-12-18, fight logs: a
	# Marksman spent half of two fights beyond 22 km, where its railgun never fires).
	var outside := pilot.range_loyalty >= LOYAL and (dist > pilot.range_max * (1.0 + OUTMATCH_LOYAL_STRETCH * _outmatched(t)) or dist < pilot.range_min * 0.8)
	var urgent := pilot.adaptive_range and (intent == "CLOSE" or intent == "OPEN" or absf(dist - goal) > URGENT_GAP or outside)
	var max_close := pilot.max_closing * (1.8 if urgent else 1.0)
	var desired_closing := clampf((dist - goal) * RANGE_GAIN, -max_close, max_close)

	# --- 3. movement on relative velocity: closing speed toward the goal, no sideways drift.
	var err := dir * desired_closing - rv
	var rcs := maxf(ship.hull.rcs_accel, 1.0)
	var main_on := maxf(maxf(MAIN_ON_MIN, pilot.burn_threshold), rcs * 5.0)
	if urgent:
		main_on = minf(main_on, MAIN_ON_MIN)
	var main_off := maxf(MAIN_OFF_MIN, rcs * 1.5)
	_attack_left -= dt
	if _manoeuvring and err.length() < main_off:
		_manoeuvring = false
		_attack_left = ATTACK_MIN_TIME
	elif not _manoeuvring and _dodge_left <= 0.0 and err.length() > main_on * (2.0 if _attack_left > 0.0 else 1.0):
		_manoeuvring = true

	var thrust := Vector3.ZERO
	var burn_dir := Vector3.ZERO
	_dodge_cooldown -= dt
	# A feint (2026-12-17): the charge was let go without a shot (no reload started), so the armed
	# dodge and the nose swing are dropped instead of being wasted on nothing.
	var tm := _rail_threat_mount
	if _rail_dodge_at >= 0.0 and tm != null and not tm.charging and tm.cooldown <= 0.0:
		_rail_dodge_at = -1.0
		_rail_preturn = Vector3.ZERO
	if _rail_dodge_at >= 0.0 and battle.elapsed >= _rail_dodge_at:
		_rail_dodge_at = -1.0
		_start_rail_dodge()
	if _dodge_left > 0.0:
		_dodge_left -= dt
		thrust = _dodge_dir
		if _dodge_burn_nose:
			burn_dir = ship.forward()
		# Already pointing roughly sideways? Add the main drive for a bigger sidestep.
		elif _dodge_turn or ship.forward().dot(_dodge_dir) > 0.75:
			burn_dir = _dodge_dir
	else:
		if (intent == "CLOSE" or (urgent and intent != "OPEN" and intent != "BREAK")) and dist > maxf(goal + WEAVE_MARGIN, WEAVE_MIN_RANGE):
			# Weaving approach (2026-12-17): burn ~32 deg off the line, flipping sides; if already
			# closing as fast as wanted, the burn goes across the line only.
			_weave_left -= dt
			if _weave_left <= 0.0 or _weave_side == Vector3.ZERO or absf(_weave_side.dot(dir)) > 0.3:
				_weave_left = rng.randf_range(WEAVE_FLIP.x, WEAVE_FLIP.y)
				var flip := -_weave_side if _weave_side != Vector3.ZERO else FireControl.perpendicular(dir).rotated(dir, rng.randf() * TAU)
				_weave_side = (flip - dir * flip.dot(dir)).normalized()
			# Toward the target only below the wanted closing speed; above it, back off along the line
			# (it was arriving at 1.8 km/s, twice the limit, straight into the target's guns).
			var closing_now := rv.dot(dir)
			var along := dir * sqrt(1.0 - WEAVE_SIDE * WEAVE_SIDE)
			if closing_now > max_close * 1.1:
				along = -along
			elif closing_now > max_close * 0.9:
				along = Vector3.ZERO
			burn_dir = (along + _weave_side * WEAVE_SIDE).normalized()
			_manoeuvring = true
		elif _manoeuvring:
			burn_dir = err.normalized()
		else:
			thrust = err / (rcs * RCS_GAIN_TIME)
		# RCS jinks: short random sideways pushes that make lead solutions miss. Also during burns
		# since 2026-12-17: a ship burning straight in was an easy railgun target.
		_jink_timer -= dt
		if _jink_timer <= 0.0:
			var omj := _outmatched(t)
			_jink_timer = rng.randf_range(pilot.jink_interval.x, pilot.jink_interval.y) * (1.0 - 0.4 * omj)
			var j := _rand_unit()
			_jink = (j - dir * j.dot(dir)).normalized() * minf(pilot.jink_strength * (1.0 + OUTMATCH_JINK * omj), 1.0)
			_jink_left = rng.randf_range(0.6, 1.2)
		if _jink_left > 0.0:
			_jink_left -= dt
			thrust += _jink
	# Gun window (2026-12-17): the spinal gun is ready (or charging) with acceptable odds: keep the
	# nose on the target until the shot is away, flying on thrusters, burning only if the burn points
	# at the target. Burns, weaves and cranks happen while it reloads. (The railgun was out of arc
	# ~70% of a fight: the AI kept turning away to burn while a player stays nose-on.)
	if _dodge_left <= 0.0 and _gun_window(t) and burn_dir != Vector3.ZERO and burn_dir.dot(dir) <= ALIGN_COS:
		burn_dir = Vector3.ZERO
		thrust = err / (rcs * RCS_GAIN_TIME) + (_jink if _jink_left > 0.0 else Vector3.ZERO)
	# Fast pass (2026-12-17, fight logs: the player crossed at 2-5 km/s and the AI spent the pass
	# turned away, burning to fix its closing speed): no burns, nose on the target, guns firing
	# through it; only jinks on the thrusters. It turns around once the pass is over.
	if passing and _dodge_left <= 0.0:
		burn_dir = Vector3.ZERO
		_manoeuvring = false
		thrust = _jink if _jink_left > 0.0 else Vector3.ZERO
	if pilot.joust and _dodge_left <= 0.0:
		var jb := _joust(dir, rv, dist)
		burn_dir = jb
		_manoeuvring = jb != Vector3.ZERO
		thrust = _jink if _jink_left > 0.0 else Vector3.ZERO
	ship.thrust_input = thrust.limit_length(1.0)

	var face := dir
	# A burn roughly at the target (closing in) keeps the nose on the gun's lead and burns along it
	# (2026-12-17: it used to fly nose-first along the exact burn line, its spinal gun out of arc
	# for the whole approach).
	var burn_at_target := burn_dir != Vector3.ZERO and _dodge_left <= 0.0 and burn_dir.dot(dir) > ALIGN_COS
	if burn_dir != Vector3.ZERO and (_dodge_left <= 0.0 or _dodge_turn) and not burn_at_target:
		face = burn_dir
	elif pilot.face_target:
		for m in ship.mounts:
			if m.mount_type() == "spinal" and m.engaged_target == t:
				face = m.aim_dir
				# Tactics: crank between own railgun shots (and there's time to swing back):
				# nose ~55 deg off the line of fire, so a main-drive dodge is ready when the
				# target's railgun fires.
				# (Only with a big-drive engine: the others dodge by turning or on thrusters.)
				# Only while the target's railgun can fire before this ship's own next shot
				# (2026-12-17, fight logs: it cranked through every reload and rarely faced the
				# target), and not through a fast pass.
				if pilot.tactics and _engine_dodge() == "nose_burn" and m.cooldown > 1.8 and _target_rail_eta(t) < m.cooldown - 0.5 and not passing:
					if _crank_side == Vector3.ZERO or absf(_crank_side.dot(dir)) > 0.3:
						_crank_side = FireControl.perpendicular(dir).rotated(dir, rng.randf() * TAU)
					face = (dir * 0.57 + (_crank_side - dir * _crank_side.dot(dir)).normalized() * 0.82).normalized()
				else:
					_crank_side = Vector3.ZERO
				break
	if _rail_preturn != Vector3.ZERO and _rail_dodge_at >= 0.0:
		face = _rail_preturn
	ship.desired_basis = FireControl.look_basis(face, ship.global_basis.y)
	ship.main_drive = burn_dir != Vector3.ZERO and ship.forward().dot(burn_dir) > ALIGN_COS
	if _dodge_left > 0.0 and _dodge_burn_nose and not _own_charging():
		face = ship.forward()
		ship.desired_basis = ship.global_basis
		ship.main_drive = true
	# Pulse drive (Orion dash, 800 m/s every 1 s): keep the charge for dodges and big moves. A
	# manoeuvre only dashes when it wants at least half a dash, sized to that speed change; small
	# corrections stay on the thrusters. Dodges take full dashes.
	if ship.pulsed():
		ship.throttle_cap = 1.0
		if ship.main_drive and _dodge_left <= 0.0:
			var want := err.dot(ship.forward())
			var full := ship.hull.main_accel * ship.engine.pulse_interval
			if want < full * 0.5:
				ship.main_drive = false
			else:
				ship.throttle_cap = clampf(want / full, 0.5, 1.0)

	# --- 4. weapon discipline
	ship.ai_min_odds = pilot.min_odds
	# A target burning in a straight line is predictable: take railgun shots more readily. One
	# accelerating sideways (jink / dodge) is not: the lead assumes constant velocity and a slug
	# takes ~1 s, so don't start a charge then.
	var side_accel := t.last_accel - dir * t.last_accel.dot(dir)
	if pilot.railgun_min_odds <= 0.0:
		ship.ai_railgun_min_odds = 0.0  # fires at any odds, like a player holding LMB (test kiter)
	elif _side_drift(t, side_accel.length(), dist) > t.radius() * 0.6 and not _spinal_leads_accel(t):
		# Hold a charge only if the target's sideways acceleration would carry it off the aim point
		# during the slug's flight (2026-12-17; was any sideways acceleration over 12 m/s², from when
		# a slug took ~1 s: at 45 km/s it takes 0.3-0.7 s and a jink barely moves the target).
		ship.ai_railgun_min_odds = 2.0
	else:
		# Good odds only (2026-12-17, the user's fight logs: no railgun shot under 60% odds hit in
		# 12 fights, both sides; every one cost a reload and warned the target). Personalities set
		# 0.9 (was 0.03-0.14); a target burning straight is a little easier (x0.9, was x0.6), and
		# while the target's Kick is empty the shot can't be kicked away (x0.85, _target_kick).
		var k := _target_kick(t)
		ship.ai_railgun_min_odds = pilot.railgun_min_odds * (0.9 if _target_burn_time > 1.5 else 1.0) * (0.85 if k == 0 else 1.0)
	# Losing the trade: take worse shots rather than none (2026-12-17; a kiter at the edge of its
	# range used to be left unanswered while the railgun waited for good odds).
	# Not when outmatched: it can't win a trade of poor shots; it waits for good ones.
	if _losing() and pilot.railgun_min_odds > 0.0 and _outmatched(t) <= 0.0:
		ship.ai_railgun_min_odds = minf(ship.ai_railgun_min_odds, pilot.railgun_min_odds * 0.75)
		ship.ai_min_odds = pilot.min_odds * 0.5
	# Settled aim (2026-12-18, fight logs: charges started the instant the nose swept across the
	# target and died a frame later, out of arc): no new charge until the spinal gun has held the
	# target in its arc for ARC_SETTLE s.
	var on_arc := false
	for m in ship.mounts:
		if m.mount_type() == "spinal" and m.engaged_target == t and m.in_arc:
			on_arc = true
	_arc_time = _arc_time + dt if on_arc else 0.0
	_rail_gate = ship.ai_railgun_min_odds
	if _arc_time < ARC_SETTLE:
		ship.ai_railgun_min_odds = 2.0
	_aim_timer -= dt
	if _aim_timer <= 0.0:
		_aim_timer = rng.randf_range(0.8, 1.6)
		var e := pilot.aim_error * dist / 10000.0
		ship.aim_local = _rand_unit() * e * rng.randf()


## The spinal gun is about to fire or charging: ready within 0.3 s, in range, and its odds pass
## this pilot's gate.
func _gun_window(t: Ship) -> bool:
	# A charge under way always keeps the nose on (2026-12-17, the user's fight log: a Brawler
	# started 9 charges and fired 2; every other one was lost when it turned away mid-charge).
	for m in ship.mounts:
		if m.mount_type() == "spinal" and m.engaged_target == t and m.charging:
			return true
	# A range-loyal personality far outside its band flies there first (2026-12-17: a Brawler
	# crept in from 33 km at ~450 m/s because the window kept blocking its burns).
	var d := t.global_position.distance_to(ship.global_position)
	# (Too close used to count too; a Marksman inside its band then flew away nose-off the whole
	# fight. It now keeps shooting and opens range with a backward Kick and between shots.)
	if pilot.range_loyalty >= LOYAL and d > pilot.range_max * 1.5:
		return false
	for m in ship.mounts:
		if m.mount_type() != "spinal" or m.engaged_target != t:
			continue
		if m.charging:
			return true
		var gate := _rail_gate if m.def.charge_time > 0.0 else pilot.railgun_min_odds
		if m.cooldown <= 0.3 and m.in_range and m.confidence >= gate:
			return true
	return false


## Its spinal gun leads the target's steady burn (WeaponMount.leads_accel): a held sideways burn
## is no reason to hold the charge (2026-12-19).
func _spinal_leads_accel(t: Ship) -> bool:
	for m in ship.mounts:
		if m.mount_type() == "spinal" and m.engaged_target == t and m.leads_accel():
			return true
	return false


## How far (m) a target accelerating sideways at `side_accel` drifts off a constant-velocity lead
## during this ship's spinal slug's flight to range `dist`.
func _side_drift(t: Ship, side_accel: float, dist: float) -> float:
	var speed := 0.0
	for m in ship.mounts:
		if m.mount_type() == "spinal":
			speed = maxf(speed, m.def.muzzle_speed)
	if speed <= 0.0:
		return 0.0
	var tof := dist / speed
	return 0.5 * side_accel * tof * tof


## HOLD / PRESS / BREAK / CLOSE / OPEN with hysteresis, re-evaluated every reaction_time. Glass-cannon rules
## (no APS since 2026-12-06): a damaged ship breaks off to where the target hurts it least, and
## comes back in when its target turns vulnerable. Since 2026-12-17 (adaptive_range): HOLD fights
## at the range the two loadouts favour (_best_range), and a lost trade (damage ledger) changes
## range: CLOSE toward its own best killing range, or OPEN if the target is the stronger one close
## in (user: a kiter at the edge of the railgun's range was never chased).
func _choose_intent(t: Ship) -> void:
	var int_r := ship.integrity / maxf(ship.hull.max_integrity, 1.0)
	var break_at := 0.25 + pilot.caution * 0.3
	var dist := t.global_position.distance_to(ship.global_position)
	_intent_left -= pilot.reaction_time
	var adaptive := pilot.adaptive_range
	var om := _outmatched(t)
	# Outmatched: pressure only once the target is really hurt (below this ship's own Integrity),
	# not on its reload.
	var weak := _target_weak(t) and (om <= 0.0 or t.integrity < ship.integrity)
	match intent:
		"BREAK":
			if _intent_left <= 0.0 or _target_weak(t):
				intent = "HOLD"
		"PRESS":
			if _intent_left <= 0.0 or not weak:
				intent = "HOLD"
		"CLOSE", "OPEN":
			if _intent_left <= 0.0 or absf(dist - _goal_range) < 1500.0:
				intent = "HOLD"
		_:
			if weak and rng.randf() < pilot.aggression:
				intent = "PRESS"
				_intent_left = rng.randf_range(PRESS_TIME.x, PRESS_TIME.y)
			elif int_r < break_at and rng.randf() < pilot.caution:
				intent = "BREAK"
				_intent_left = BREAK_TIME
			elif adaptive and _losing():
				# Lost trade: go where this ship does better. If the scores can't tell (a mirror
				# match), close in: nearer means better odds for every gun it has, and a kiter must
				# then turn away from its shot to keep range.
				# A range-loyal personality (Brawler, Marksman; 2026-12-17) answers by getting back
				# into its own band, and stays put inside it (a Marksman was dragged from 29 km to 9 km).
				var best := _best_range(t, 1.0)
				var mid := (pilot.range_min + pilot.range_max) * 0.5
				if pilot.range_loyalty >= LOYAL:
					# Outmatched: the stretched band top counts (it stands off instead of closing in).
					if dist > pilot.range_max * (1.0 + OUTMATCH_LOYAL_STRETCH * om):
						intent = "CLOSE"
						_goal_range = mid
					elif dist < pilot.range_min:
						intent = "OPEN"
						_goal_range = mid
				elif om > 0.0:
					# Outmatched: not closing in to trade; to where the target hurts it least.
					best = _best_range(t, 1.0 + OUTMATCH_FEAR * om)
					intent = "OPEN" if best > dist else "CLOSE"
					_goal_range = best
				elif best > dist + 3000.0:
					intent = "OPEN"
					_goal_range = best
				else:
					intent = "CLOSE"
					_goal_range = minf(best, maxf(dist * 0.5, pilot.range_min * 0.7)) if best < dist - 3000.0 else maxf(dist * 0.5, pilot.range_min * 0.7)
				if intent == "OPEN" or intent == "CLOSE":
					_intent_left = rng.randf_range(SHIFT_TIME.x, SHIFT_TIME.y)
	if not adaptive:
		_goal_range = 0.0
		return
	match intent:
		"HOLD":
			_goal_range = _best_range(t, 0.5 + pilot.caution + OUTMATCH_FEAR * om)
		"PRESS":
			_goal_range = minf(pilot.range_min * 0.7, _best_range(t, 0.2))
		"BREAK":
			# Where the target hurts it least (ties: farther), not simply far: against a long-range
			# gun, far is where it gets shot.
			_goal_range = _best_range(t, 3.0)
	# A range-loyal personality keeps every goal but a break-off inside its band (2026-12-17).
	if pilot.range_loyalty >= LOYAL and _goal_range > 0.0:
		# A break-off only to the top of the band (2026-12-18, fight logs: a hurt Marksman broke off
		# to 36 km, beyond its own railgun, and spent 16 s there).
		var top := pilot.range_max * maxf(1.15 if intent == "BREAK" else 1.0, 1.0 + OUTMATCH_LOYAL_STRETCH * om)
		_goal_range = clampf(_goal_range, pilot.range_min * 0.8, top)


## Damage ledger (2026-12-17): Integrity drops of this ship and its target, kept for LEDGER_WINDOW s.
func _update_ledger(t: Ship) -> void:
	var now := battle.elapsed
	if _last_int >= 0.0 and ship.integrity < _last_int:
		_taken.append([now, _last_int - ship.integrity])
	if _last_target_int >= 0.0 and t.integrity < _last_target_int:
		_dealt.append([now, _last_target_int - t.integrity])
	_last_int = ship.integrity
	_last_target_int = t.integrity
	while not _taken.is_empty() and now - float(_taken[0][0]) > LEDGER_WINDOW:
		_taken.pop_front()
	while not _dealt.is_empty() and now - float(_dealt[0][0]) > LEDGER_WINDOW:
		_dealt.pop_front()


## Losing the trade: lost LOSING_SHARE of max Integrity more than it dealt in the window.
func _losing() -> bool:
	var taken := 0.0
	for h: Array in _taken:
		taken += float(h[1])
	var dealt := 0.0
	for h: Array in _dealt:
		dealt += float(h[1])
	return taken - dealt >= ship.hull.max_integrity * LOSING_SHARE


## Expected damage per second `shooter` puts on `target` at range `d` (a rough model of the hit
## odds WeaponMount uses: dispersion plus how far the target can dodge in the flight time).
## `gated`: skip what the shooter's own odds gates wouldn't fire (this AI's view of itself); the
## other side is assumed to fire at any odds, like a player.
func _dps_at(shooter: Ship, target: Ship, d: float, gated: bool) -> float:
	var total := 0.0
	for m in shooter.mounts:
		var w := m.def
		if d > w.max_range:
			continue
		if w.is_missile():
			if m.is_stream() and d <= w.max_range * WeaponMount.MISSILE_ODDS_RANGE:
				total += w.damage / maxf(w.stream_interval(), 0.1) * MISSILE_GET_THROUGH
			continue
		var t := d / maxf(w.muzzle_speed, 1.0)
		var size := target.radius() * 0.6
		var spread_miss := d * tan(deg_to_rad(w.spread_deg))
		var dodge := 0.5 * maxf(target.hull.rcs_accel, target.hull.main_accel * WeaponMount.DODGE_ACCEL_FRACTION) * t * t
		var hit := clampf(size / maxf(spread_miss + dodge, 0.01), 0.0, 1.0)
		if gated:
			var floor := pilot.railgun_min_odds if (w.charge_time > 0.0 or m.mount_type() == "spinal") else maxf(pilot.min_odds, WeaponMount.AI_MIN_CONFIDENCE)
			if hit < floor:
				continue
		if w.charge_time > 0.0:
			hit *= CHARGED_DODGED
		var dps := w.damage / maxf(w.fire_interval + w.charge_time, 0.05) * hit
		if m.pd_mode:
			dps *= 0.5  # busy shooting missiles part of the time
		total += dps
	return total


## The fighting range (m) that best trades damage: own expected dps minus the target's, weighted
## by `fear`, plus a small pull toward the pilot's band so a mirror match still has a style.
func _best_range(t: Ship, fear: float) -> float:
	var best := RANGE_STEPS[0]
	var best_score := -INF
	var band := (pilot.range_min + pilot.range_max) * 0.5
	for d: float in RANGE_STEPS:
		var score := _dps_at(ship, t, d, true) - fear * _dps_at(t, ship, d, false)
		score -= pilot.range_loyalty * absf(d - band) / 1000.0
		if score > best_score + 0.001:
			best_score = score
			best = d
	return best


## How outmatched this ship is on Integrity (0..1): the target's Integrity over its own, mapped
## from OUTMATCH_RATIO. 0 for pilots that don't read the fight (no adaptive_range).
func _outmatched(t: Ship) -> float:
	if not pilot.adaptive_range or t == null or not is_instance_valid(t):
		return 0.0
	var r := t.integrity / maxf(ship.integrity, 1.0)
	return clampf((r - OUTMATCH_RATIO.x) / (OUTMATCH_RATIO.y - OUTMATCH_RATIO.x), 0.0, 1.0)


## The target is open to pressure: badly damaged or its main gun just fired (until 2026-12-09:
## reloading; magazines were removed).
func _target_weak(t: Ship) -> bool:
	if t.integrity / maxf(t.hull.max_integrity, 1.0) < 0.35:
		return true
	for m in t.mounts:
		if m.mount_type() == "spinal" and m.cooldown > 1.5:
			return true
	return false


func _evaluate_threats(dir_to_target: Vector3) -> void:
	if pilot.tactics:
		_evaluate_threats_tactical(dir_to_target)
		return
	if _dodge_cooldown > 0.0:
		return
	for s in battle.enemies_of(ship):
		for m in s.mounts:
			if m.charging and m.engaged_target == ship and m.charge > m.def.charge_time * 0.4:
				if rng.randf() < pilot.dodge_chance:
					_dodge(dir_to_target)
					_request("thruster_overburn")
				_dodge_cooldown = DODGE_COOLDOWN
				return
	for p in battle.missiles:
		if not p.alive or not p.is_missile or p.missed or p.target != ship:
			continue
		var id := p.uid
		if _dodged.has(id):
			continue
		var to_p := p.global_position - ship.global_position
		if to_p.length() < MISSILE_REACT_RANGE:
			_dodged[id] = true
			if rng.randf() < pilot.dodge_chance:
				_dodge(to_p.normalized())
				return



## Tactics (pilot.tactics): dodges that can actually work.
## - Railgun: a slug's lead assumes the ship keeps its velocity, so only acceleration AFTER the
##   shot leaves the barrel moves the ship off the aim point. The dodge is armed to start just
##   before the shooter's charge completes and lasts the slug's flight time. When the nose
##   points well off the line of fire, it burns the main drive along the nose (540 m/s^2, tens
##   of metres in a slug's flight); otherwise full RCS across the line.
## - Missiles: they never miss, so it doesn't waste moves on them. (With its own Jammer on it
##   used to burn sideways across a missile's line; the Jammer was removed 2026-12-08.)
func _evaluate_threats_tactical(dir_to_target: Vector3) -> void:
	if _dodge_left > 0.0 or _rail_dodge_at >= 0.0:
		return
	for s in battle.enemies_of(ship):
		for m in s.mounts:
			if not (m.charging and m.engaged_target == ship and m.def.charge_time > 0.0):
				continue
			if rng.randf() >= pilot.dodge_chance:
				continue
			var to_fire := m.def.charge_time - m.charge
			var dist := s.global_position.distance_to(ship.global_position)
			_rail_threat_dir = (s.global_position - ship.global_position).normalized()
			_rail_threat_mount = m
			# Start RAIL_DODGE_EARLY s before the shot (2026-12-17; was 0.08 s, a hair before):
			# the shooter leads on a lagged velocity (WeaponMount.RAIL_VEL_LAG), so acceleration in
			# the last fraction of a second before the shot counts too.
			var early := minf(RAIL_DODGE_EARLY, to_fire)
			_rail_dodge_at = battle.elapsed + to_fire - early
			_rail_dodge_len = early + dist / maxf(m.def.muzzle_speed, 1.0) + 0.27
			# No Kick for this shot (2026-12-17, user: "the ai doesnt dodge railgun shots in time"):
			# with the nose on the target (its own gun window) the dodge was thrusters only, ~5 m
			# in a slug's flight. Swing the nose ~55 deg off the line now, during the charge (a
			# swing takes ~1 s), so the main drive dodges when the shot comes; its own shot waits.
			# Only when a hit is dangerous and its own shot isn't close (fight logs, 2026-12-17: the
			# player charges about half the fight, so the AI spent it turned away and barely fired).
			var k := ship.ability("kick")
			var los := -_rail_threat_dir
			var nose_perp := ship.forward() - los * ship.forward().dot(los)
			var dangerous := ship.integrity <= ship.hull.max_integrity * PRETURN_BELOW
			var tob := ship.ability("thruster_overburn")
			var tob_ready := tob != null and tob.affordable()
			if (k == null or not k.affordable()) and not tob_ready and _engine_dodge() != "rcs" and nose_perp.length() < 0.5 \
					and dangerous and not _own_shot_within(s, to_fire + 1.0):
				var side := FireControl.perpendicular(los).rotated(los, rng.randf() * TAU)
				_rail_preturn = (los * 0.57 + side * 0.82).normalized()
			return


## Seconds until the first missile homing on this ship arrives (INF when none is closing).
func _first_tti() -> float:
	var best := INF
	for p in battle.missiles:
		if p.alive and p.is_missile and not p.missed and p.target == ship:
			best = minf(best, _tti(p))
	return best


## Seconds until missile `p` reaches this ship (INF when it isn't closing).
func _tti(p: Projectile) -> float:
	var to_p := p.global_position - ship.global_position
	var closing := (p.velocity - ship.velocity).dot(-to_p.normalized())
	return to_p.length() / closing if closing > 1.0 else INF


## Live missiles homing on this ship that will arrive within `tti` seconds.
func _imminent_missiles(tti: float) -> int:
	var n := 0
	for p in battle.missiles:
		if not p.alive or not p.is_missile or p.missed or p.target != ship:
			continue
		var to_p := p.global_position - ship.global_position
		var closing := (p.velocity - ship.velocity).dot(-to_p.normalized())
		if closing > 1.0 and to_p.length() / closing < tti:
			n += 1
	return n


func _target_has_railgun(t: Ship) -> bool:
	for m in t.mounts:
		if m.def.charge_time > 0.0:
			return true
	return false


## How this ship's engine dodges (ModuleDef.ai_dodge, docs/modules.md).
func _engine_dodge() -> String:
	return ship.engine.ai_dodge if ship.engine else "nose_burn"


## The railgun dodge, by engine (docs/modules.md): Torch burns along a cranked nose, Vector swings
## onto the dodge line and burns, Cold-gas slides sideways on its strong thrusters.
func _start_rail_dodge() -> void:
	_rail_preturn = Vector3.ZERO
	var los := _rail_threat_dir
	var nose_perp := ship.forward() - los * ship.forward().dot(los)
	_dodge(los)
	_dodge_left = _rail_dodge_len
	# Thruster Overburn (2026-12-17): five times the thrusters through the dodge, which starts just
	# before the shot. Reactive Plating when no Kick will take the shot away after it leaves.
	_request("thruster_overburn")
	var kk := ship.ability("kick")
	if (kk == null or not kk.affordable()) and _plating_spare():
		_request("reactive_plating")
	var style := _engine_dodge()
	# Sideways drift across the line of fire (relative to the shooter, 2026-12-19, fight logs: a
	# Dancer's dodges all went the way it was already sliding, built up 2.5-3 km/s sideways and
	# carried it from 20 km out to 34 km): above DODGE_DRIFT_CANCEL the dodge goes against it.
	var side := Vector3.ZERO
	if ship.target != null and is_instance_valid(ship.target) and ship.target.alive:
		var rv := ship.velocity - ship.target.velocity
		side = rv - los * rv.dot(los)
	var cancel := -side.normalized() if side.length() > DODGE_DRIFT_CANCEL else Vector3.ZERO
	# Its own charge under way: no swing onto the dodge line, which takes the target out of the
	# gun's arc and loses the charge (2026-12-18, fight logs: Vector ships fired 4 of 16 charges).
	# It dodges on the RCS thrusters instead (with Thruster Overburn / Kick).
	if style == "turn_burn" and _own_charging():
		style = "rcs"
	if style == "turn_burn":
		_dodge_turn = true
		_dodge_dir = nose_perp.normalized() if nose_perp.length() > 0.2 else FireControl.perpendicular(los).rotated(los, rng.randf() * TAU)
		if cancel != Vector3.ZERO:
			_dodge_dir = cancel
		# Time to swing onto the line too.
		_dodge_left += 0.4
		return
	if style == "rcs":
		_dodge_dir = cancel if cancel != Vector3.ZERO else FireControl.perpendicular(los).rotated(los, rng.randf() * TAU)
		return
	if cancel != Vector3.ZERO and nose_perp.normalized().dot(cancel) < 0.3:
		# Burning along the nose would add to the drift: the random-side dodge against it instead.
		_dodge_dir = cancel
		return
	# Nose well off the line of fire: the main drive along the nose is mostly sideways.
	if nose_perp.length() > 0.5:
		_dodge_burn_nose = true
		_dodge_dir = nose_perp.normalized()
	else:
		# Random side across the line: the shooter can't pre-lean the lead.
		_dodge_dir = FireControl.perpendicular(los).rotated(los, rng.randf() * TAU)


## Abilities (docs/abilities.md), checked every reaction_time:
## - Flares when a wave is close: more missiles homing on it inside 6 km than its point defense
##   handles alone (PD_HANDLES; any when below half Integrity), with dodge_chance;
## - Interceptors only when the inbound wave inside 12 km is more than point defense handles (or
##   a 15% gamble otherwise), so it doesn't burn all five on the first missiles (2026-12-07).
##   (These thresholds counted APS charges until APS was removed, 2026-12-09.)
## - Missile Swarm on an opening (_swarm_opening), never before a random first moment
##   (_swarm_not_before, 6-20 s) and not into active flares (they'd decoy most of it); after a random patience window
##   (25-45 s since the last chance) it goes anyway. Before 2026-12-07 it swarmed within seconds
##   of coming into range in almost every battle.
func _use_abilities(t: Ship) -> void:
	var close := 0
	var near_unclaimed := 0
	for p in battle.missiles:
		if not p.alive or not p.is_missile or p.missed or p.target != ship:
			continue
		var d := p.global_position.distance_to(ship.global_position)
		if d < 6000.0:
			close += 1
		if d < 12000.0 and p.pd_claims < 1:
			near_unclaimed += 1
	# What its point defense stops alone: PD_HANDLES per turret actually in PD mode (2026-12-17,
	# the user's fight log: a Brawler with both turrets on offense counted one, spent both its flares
	# on single guided missiles and had nothing left for the player's swarm).
	var pd := PD_HANDLES * _pd_guns()
	var hurt := ship.integrity < ship.hull.max_integrity * 0.5
	if pilot.tactics:
		# Flares decoy only what is in flight when they go up: wait until the wave is about to
		# arrive (time to impact under 3 s) and is more than point defense can stop, so a swarm gets the
		# whole spread. The last charge is kept for a real wave (FLARE_WAVE missiles) unless hurt.
		var wave := _imminent_missiles(3.0)
		var fl := ship.ability("flares")
		var last := fl != null and fl.pool < float(fl.cost()) * 2.0  # one flare left in the pool
		# One deployment per wave (2026-12-18, fight logs: with 0.15 s between charges the AI fired
		# 3-4 flares in the first second of a swarm and met the next swarm with none): while its
		# flares burn, only missiles that weren't inbound at the last deployment count.
		if fl != null and fl.active():
			wave = 0
			for p in battle.missiles:
				if p.alive and p.is_missile and not p.missed and p.target == ship and not _flared.has(p.uid) and _tti(p) < 3.0:
					wave += 1
		# Not while the target is still launching a swarm (2026-12-18, fight logs: a Brawler flared
		# 0.23 s into the player's swarm, flares only decoy what is already in flight, and 8 of the
		# missiles launched after them hit), unless the first missile is about to arrive.
		var still_launching := t.alive and t._swarm_left > 0 and _first_tti() > 0.6
		if wave > (0 if hurt else pd) and (not last or wave >= FLARE_WAVE or hurt) and not still_launching and rng.randf() < pilot.dodge_chance:
			_request("flares")
			for p in battle.missiles:
				if p.alive and p.is_missile and p.target == ship:
					_flared[p.uid] = true
	elif close >= (1 if hurt else pd + 1) and not ship.ability_active("flares") and rng.randf() < pilot.dodge_chance:
		_request("flares")
	# Reactive Plating against missiles about to hit (2026-12-17): a heavy one when no Kick is ready
	# to break its lock, or a wave of PLATING_WAVE (since 2026-12-18 the plating takes 70% off
	# every hit up to 60 damage, so it answers a swarm too).
	var kick_ready := ship.ability("kick") != null and ship.ability("kick").ready()
	if ship.plating_left <= 0.0:
		var arriving := 0
		var heavy_in := false
		for p in battle.missiles:
			if p.alive and p.is_missile and not p.missed and p.target == ship:
				var to_p := p.global_position - ship.global_position
				var closing := (p.velocity - ship.velocity).dot(-to_p.normalized())
				if closing > 1.0 and to_p.length() / closing < 1.2:
					arriving += 1
					heavy_in = heavy_in or p.def.damage >= Ability.REACTIVE_MIN
		if arriving >= PLATING_WAVE or (heavy_in and not kick_ready and _plating_spare()):
			_request("reactive_plating")
	if near_unclaimed > 0 and (near_unclaimed > pd or hurt or rng.randf() < 0.15):
		_request("interceptors")
	# Boosters: a backward Kick (away from the target) when closing 200 m/s faster than it ever
	# wants to (after a kick or a long burn), only with both charges in (one stays for railgun
	# dodges; Retro did this until it was removed 2026-12-17, user); Overburn on a long
	# burn from range or a dodge along the nose (Kick goes with the railgun dodges, _kick).
	if t.alive:
		var to_t := t.global_position - ship.global_position
		var closing := (ship.velocity - t.velocity).dot(to_t.normalized())
		var kk := ship.ability("kick")
		var spare_kick := kk != null and kk.ready() and kk.pool >= float(kk.cost()) * 2.0  # a second Kick left
		# Only near its range (2026-12-18, fight logs: a Brawler charging in from 33 km spent both
		# Kick charges braking in the first 2.4 s, before the first railgun shot).
		if spare_kick and closing > pilot.max_closing + 200.0 and to_t.length() < pilot.range_max * 1.5:
			_kick(-to_t.normalized())
		elif spare_kick and pilot.range_loyalty >= LOYAL and to_t.length() < pilot.range_min * 0.8 and closing > 50.0:
			# Too close for a loyal long-range personality (2026-12-17, fight logs): stop closing
			# without turning the nose (and the gun) away.
			_kick(-to_t.normalized())
		var shifting := intent == "CLOSE" or intent == "OPEN"
		if ship.main_drive and (_dodge_burn_nose or to_t.length() > 20000.0 or shifting) and rng.randf() < 0.3 + pilot.aggression * 0.5 \
				and _can_spend("overburn", hurt):
			_request("overburn")
	# Flares only decoy missiles already in flight when they go up: older pilots wait them out,
	# tactical ones swarm straight into spent flares.
	var swarm_ok := pilot.tactics or not t.ability_active("flares")
	if t.alive and battle.elapsed >= _swarm_not_before and swarm_ok \
			and t.global_position.distance_to(ship.global_position) < 30000.0:
		# Openings since 2026-12-17 also: a close pass (under 12 km and closing: little time for
		# point defense) and the target's railgun reloading.
		var d_t := t.global_position.distance_to(ship.global_position)
		var closing_t := (ship.velocity - t.velocity).dot((t.global_position - ship.global_position).normalized())
		# A close-range personality (the Brawler) also swarms once it is in its band (2026-12-18,
		# fight logs: it reached 2-6 km and launched one swarm a fight).
		var close_band := pilot.range_loyalty >= LOYAL and pilot.range_max <= CLOSE_BAND_MAX and d_t <= pilot.range_max
		var opening := _swarm_opening(t) or (not ship.is_player and ((d_t < 12000.0 and closing_t > 300.0) or _target_rail_eta(t) > 3.0 or close_band))
		var bored := battle.elapsed - _swarm_last_chance > _swarm_patience
		if ((opening and rng.randf() < pilot.aggression * 0.5) or bored) and _can_spend("swarm", false):
			_request("swarm")
			_swarm_last_chance = battle.elapsed
			_swarm_patience = rng.randf_range(_swarm_wait().x, _swarm_wait().y)


## The target can't stop a swarm well right now: interceptors nearly out, or flares on cooldown.
func _swarm_opening(t: Ship) -> bool:
	# Fewer than two interceptor launches left in its charge pool (it may carry none).
	var it := t.ability("interceptors")
	if it != null and it.pool < float(it.cost()) * 2.0:
		return true
	for a: Ability in t.abilities:
		if a.id == "flares" and not a.ready() and (pilot.tactics or not a.active()):
			return true
	return false


## Kick against missiles (2026-12-17): a Kick breaks the lock of missiles inside
## Ability.BOOST_LOCK_BREAK_RANGE. Kicked when the nearest unanswered one is KICK_MISSILE_TTI s out
## (once per missile, with dodge_chance), keeping a charge for railgun dodges unless the missile is
## heavy (40+ damage) or the ship is hurt. Checked every frame: the window is a few frames wide.
func _kick_missiles() -> void:
	var k := ship.ability("kick")
	if k == null or not k.ready():
		return
	for p in battle.missiles:
		if not p.alive or not p.is_missile or p.missed or p.target != ship or _kicked.has(p.uid):
			continue
		var to_p := p.global_position - ship.global_position
		var dist := to_p.length()
		if dist > Ability.BOOST_LOCK_BREAK_RANGE:
			continue
		var closing := (p.velocity - ship.velocity).dot(-to_p / maxf(dist, 1.0))
		if closing <= 1.0 or dist / closing > KICK_MISSILE_TTI:
			continue
		_kicked[p.uid] = true
		if rng.randf() >= pilot.dodge_chance:
			continue
		# A wave (2026-12-17, the user's swarm killed a Brawler that never answered it): a Kick
		# breaks the lock of every missile inside the range at once, so it's worth the charge.
		var wave := 0
		for q in battle.missiles:
			if q.alive and q.is_missile and not q.missed and q.target == ship \
					and q.global_position.distance_to(ship.global_position) <= Ability.BOOST_LOCK_BREAK_RANGE:
				wave += 1
		var heavy := p.def.damage >= 40.0 or ship.integrity < ship.hull.max_integrity * 0.5 or wave >= KICK_WAVE
		if k.pool >= float(k.cost()) * 2.0 or heavy:
			_kick(FireControl.perpendicular(to_p.normalized()).rotated(to_p.normalized(), rng.randf() * TAU))
			return


## Missiles in a wave worth the last flare charge, and inside the lock-break range worth a Kick
## (2026-12-17).
const FLARE_WAVE := 4
## Missiles arriving within 1.2 s worth arming the Reactive Plating for (2026-12-18).
const PLATING_WAVE := 3
const KICK_WAVE := 3


## Turrets in point-defense mode with a gun that can shoot missiles down.
func _pd_guns() -> int:
	var n := 0
	for m in ship.mounts:
		if m.pd_mode and m.def.pd_capable:
			n += 1
	return n


## The Kicks the target's charge pool holds: -1 when it has no Kick, else whole Kicks (0 = none).
func _target_kick(t: Ship) -> int:
	if t == null:
		return -1
	var k := t.ability("kick")
	if k == null:
		return -1
	return int(k.pool / float(k.cost()))


## Seconds before an enemy railgun shot the armed dodge starts (see _evaluate_threats_tactical).
const RAIL_DODGE_EARLY := 0.25
## Seconds without a swarm before one goes anyway (was 25-45 s until 2026-12-17).
const SWARM_PATIENCE := Vector2(10.0, 20.0)


func _swarm_wait() -> Vector2:
	return Vector2(25.0, 45.0) if ship.is_player else SWARM_PATIENCE
## The no-Kick nose swing against a railgun charge only below this share of max Integrity.
const PRETURN_BELOW := 0.6


## Its own spinal gun is charging at `t`, or ready to (in range, odds above its gate) within
## `within` seconds.
func _own_shot_within(t: Ship, within: float) -> bool:
	for m in ship.mounts:
		if m.mount_type() != "spinal" or m.engaged_target != t:
			continue
		if m.charging:
			return true
		var gate := ship.ai_railgun_min_odds if m.def.charge_time > 0.0 else pilot.railgun_min_odds
		if m.cooldown <= within and m.in_range and m.confidence >= gate:
			return true
	return false


## Jousting (2026-12-17, user: a personality like the user's play style; PilotProfile.joust):
## burn at the target until closing at joust_speed, coast nose-on through the pass with guns
## firing, keep going out to joust_out, then burn back for the next pass. The burn leans
## JOUST_LEAN to one side so the pass goes by instead of through (fresh side each run in).
## Returns the burn direction (ZERO = coast).
func _joust(dir: Vector3, rv: Vector3, dist: float) -> Vector3:
	var closing := rv.dot(dir)
	var run_in := closing > 0.0 and closing < pilot.joust_speed
	var turn_back := closing <= 0.0 and dist > pilot.joust_out
	if not (run_in or turn_back):
		return Vector3.ZERO
	if turn_back or _joust_side == Vector3.ZERO or absf(_joust_side.dot(dir)) > 0.3:
		var s := FireControl.perpendicular(dir).rotated(dir, rng.randf() * TAU)
		_joust_side = (s - dir * s.dot(dir)).normalized()
	return (dir + _joust_side * JOUST_LEAN).normalized()
const JOUST_LEAN := 0.15


## Reactive Plating may go on a single shot or missile (2026-12-18, fight logs: an AI spent all its
## plating on early railgun shots and met the player's swarm with none): not while the target's
## Missile Swarm is ready within SWARM_SOON s unless it keeps a charge for the wave, or it is badly
## hurt (Integrity at or below PRETURN_BELOW).
func _plating_spare() -> bool:
	var pl := ship.ability("reactive_plating")
	if pl == null:
		return false
	if pl.pool >= float(pl.cost()) * 2.0 or ship.integrity <= ship.hull.max_integrity * PRETURN_BELOW:
		return true
	var t := ship.target
	if t == null or not t.alive:
		return true
	var sw := t.ability("swarm")
	if sw != null and t.charge_pool + SWARM_SOON * t.pool_rate() >= float(sw.cost()):
		return false
	return true
const SWARM_SOON := 6.0
## A range-loyal personality whose band ends inside this (m) fights close (swarms in its band).
const CLOSE_BAND_MAX := 8000.0


## Its own charged gun is charging (a dodge then keeps the nose on the target).
func _own_charging() -> bool:
	for m in ship.mounts:
		if m.def.charge_time > 0.0 and m.charging:
			return true
	return false


## Seconds until the target's railgun can fire at this ship (INF when it has none).
func _target_rail_eta(t: Ship) -> float:
	var eta := INF
	for m in t.mounts:
		if m.def.charge_time <= 0.0:
			continue
		if m.charging:
			eta = minf(eta, m.def.charge_time - m.charge)
		else:
			eta = minf(eta, maxf(m.cooldown, 0.0) + m.def.charge_time)
	return eta


## A fast pass (2026-12-17, fight logs: the player crosses at 2-5 km/s): closing faster than
## PASS_CLOSING and meeting within PASS_TIME s. The AI then shoots through it instead of turning
## away to fix its closing speed.
func _passing(rv: Vector3, dir: Vector3, dist: float) -> bool:
	var closing := rv.dot(dir)
	return closing > PASS_CLOSING and dist / closing < PASS_TIME
const PASS_CLOSING := 1200.0
const PASS_TIME := 12.0


## Railgun feints (2026-12-17, user): with pilot.feint_chance a charge is let go at 60-90% (the
## target sees the charge warning and may dodge into nothing), and the next charge is real.
## Decided once per charge, when it starts; checked every frame.
func _rail_feint() -> void:
	ship.ai_cancel_charge = false
	for m in ship.mounts:
		if m.def.charge_time <= 0.0:
			continue
		if not m.charging:
			_feint_at = -1.0
			continue
		if _feint_at < 0.0:
			# Around the target's Kick (2026-12-17, the user's fight logs: a Kick right after the shot
			# made every railgun shot miss, both sides): feint twice as often while it has a charge,
			# late (85-97%, where a Kick timed to the shot goes), and never while its Kick is empty:
			# then every charge is real.
			var tk := _target_kick(ship.target) if ship.target and ship.target.alive else -1
			var chance := pilot.feint_chance * (2.0 if tk > 0 else 1.0) if tk != 0 else 0.0
			if not _feinted_last and rng.randf() < minf(chance, 0.8):
				_feint_at = rng.randf_range(0.85, 0.97) if tk > 0 else rng.randf_range(0.6, 0.9)
				_feinted_last = true
			else:
				_feint_at = 2.0
				_feinted_last = false
		if m.charge >= m.def.charge_time * _feint_at:
			ship.ai_cancel_charge = true
		return


## Kick against railgun slugs (2026-12-17, user: "the ai doesnt dodge railgun shots in time"). The
## shooter's lead assumes the ship keeps the velocity it has when the slug leaves the barrel, so the
## Kick has to come after that moment: kicked earlier (it went with the dodge, a hair before the
## charge completed) the lead took the new velocity in and the slug hit anyway. Checked every frame
## for a fresh enemy slug (a charged weapon's) still on course to pass within RAIL_KICK_MISS m, once
## per slug, with dodge_chance; pushed away from the slug's line (along the dodge when it is flying
## one), 300 m/s: ~130 m off the aim point at 20 km.
const RAIL_KICK_MISS := 150.0
func _kick_rail_slugs() -> void:
	var k := ship.ability("kick")
	if k == null or not k.ready():
		return
	for p in battle.projectiles:
		if not p.alive or p.is_missile or p.team == ship.team or p.def.charge_time <= 0.0 or _kicked.has(p.uid):
			continue
		var r := ship.global_position - p.global_position
		var v := p.velocity - ship.velocity
		var t_close := r.dot(v) / maxf(v.length_squared(), 1.0)
		if t_close <= 0.03:
			continue
		var off := r - v * t_close  # this ship from the slug's closest point
		if off.length() > RAIL_KICK_MISS:
			continue
		_kicked[p.uid] = true
		if rng.randf() >= pilot.dodge_chance:
			continue
		var line := v.normalized()
		var side := _dodge_dir if _dodge_left > 0.0 else off
		side -= line * side.dot(line)
		if side.length() < 0.05:  # dead on, or dodging along the line: any side
			side = FireControl.perpendicular(line).rotated(line, rng.randf() * TAU)
		_kick(side.normalized())
		return


## Kick (Boosters) along `dir`, if fitted and ready: the railgun dodge's instant push.
func _kick(dir: Vector3) -> void:
	if ship.ability("kick") != null and ship.ability("kick").ready():
		ship.boost_dir = dir
		_request("kick")


## Charges kept back when spending on attack or movement gear (Swarm, Engine Overburn): enough
## for a Flares or a Kick (2026-12-23, with the shared charge pool; 2, then 3, as Flares went to 3
## and 4 the same day).
const POOL_RESERVE := 4.0


## `ability_id` is fitted, ready, and leaves POOL_RESERVE in the pool (none kept when `hurt`).
func _can_spend(ability_id: String, hurt: bool) -> bool:
	var a := ship.ability(ability_id)
	if a == null or not a.ready():
		return false
	return hurt or a.pool - float(a.cost()) >= POOL_RESERVE


func _request(ability_id: String) -> void:
	for i in ship.abilities.size():
		if ship.abilities[i].id == ability_id and ship.abilities[i].ready():
			ship.ability_requests.append(i)
			return


## Sidestep a threat with full RCS perpendicular to its line, on the side the ship is already
## drifting (so the dodge adds to its motion instead of fighting it).
func _dodge(threat_dir: Vector3) -> void:
	var side := ship.velocity - threat_dir * ship.velocity.dot(threat_dir)
	if side.length_squared() < 1.0:
		side = FireControl.perpendicular(threat_dir).rotated(threat_dir, rng.randf() * TAU)
	_dodge_dir = side.normalized()
	_dodge_left = DODGE_TIME
	_dodge_burn_nose = false
	_dodge_turn = false
	_dodge_cooldown = DODGE_COOLDOWN
	_manoeuvring = false


func _rand_unit() -> Vector3:
	var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	while v.length_squared() < 0.01 or v.length_squared() > 1.0:
		v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	return v.normalized()
