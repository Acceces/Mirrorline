class_name WeaponMount
extends RefCounted
## One weapon installed on one hardpoint. Holds cooldown/charge state and runs the
## targeting computer for that weapon every frame. See docs/weapons.md and docs/targeting.md.

## Fire-at-will only shoots when the targeting computer rates the hit odds at least this.
const FAW_CONFIDENCE := 0.5
## AI ships hold every trigger but skip shots below these odds (no autocannon spray at 15 km).
const AI_MIN_CONFIDENCE := 0.1
## Sideways acceleration a target is assumed to dodge with: its RCS (no turn needed), or this
## share of its main drive if that is more (it has to turn first). Used by the hit odds.
const DODGE_ACCEL_FRACTION := 0.15
## Strike missiles rate their hit odds good inside this share of their max range.
const MISSILE_ODDS_RANGE := 0.7
## Auto-fire railgun (2026-12-07): starts a charge at these hit odds, and not while the target
## accelerates sideways faster than RAIL_AUTO_MAX_SIDE_ACCEL m/s² (the lead assumes a constant
## velocity; a jinking target would dodge the slug anyway).
const RAIL_AUTO_CONFIDENCE := 0.3
## Share of streamed launches that are a pair of missiles.
const STREAM_PAIR_CHANCE := 0.2
const RAIL_AUTO_MAX_SIDE_ACCEL := 12.0

var ship: Ship
var hp: Dictionary
var def: WeaponDef
## Hardpoint id.
var id := ""
## Point-defense mode: auto-engage incoming missiles first (autocannon / interceptors only).
var pd_mode := false

# --- set each frame by Ship._resolve_fire
## 0 = hold, 1 = fire at will (good odds only: auto-fire), 2 = trigger held (manual / AI).
var fire_level := 0

var cooldown := 0.0
## Point defense: the missile being tracked, and how long until the track is good enough to fire.
var _pd_track: Projectile
var _pd_settle := 0.0
## Seconds this mount has stayed on its current PD missile (autocannon walk-in, below).
var _pd_track_time := 0.0
## Battle time of the last round fired (sound: the autocannon stream loop; presentation only).
var last_fire := -1.0
## Length of the current step (stream fire: caps how far a late round's timing carries).
var _step_dt := 0.0
## Autocannon PD walk-in: the spread shrinks to this share once a missile has been tracked for
## PD_WALK_TIME s (sustained fire walked onto one missile: reliable one at a time).
const PD_WALK_MIN := 0.15
const PD_WALK_TIME := 0.4
var charge := 0.0
var charging := false

# --- targeting computer output (read by HUD / AI)
var engaged_target: Object = null  # Ship or Projectile
var has_solution := false
var in_arc := false
var in_range := false
var aim_dir := Vector3.FORWARD
## Where the barrel points, in the ship's frame (turret traverse, WeaponDef.slew_rate); ZERO until
## the first solution. Local, so it turns with the ship and needs no floating-origin shift.
var gun_local := Vector3.ZERO
## Barrel within this many degrees of the solution (or a fifth of the spread, if wider): on target,
## may fire. Was 1° (2026-12-15): at 8 km that let rounds go 140 m wide while the barrel caught up.
const SLEW_ON_DEG := 0.03
var lead_time := 0.0
## Targeting computer's hit-odds estimate for the current solution, 0..1.
var confidence := 0.0

## Railgun aim lag (2026-12-17, user: the aim correction was so good that a dodge before the shot
## didn't matter at all): a charged gun leads a ship on a LAGGED estimate of its velocity, which
## follows the real one with this time constant (s). A ship cruising steadily is led exactly; one
## that changed velocity shortly before the shot is led on part of its old velocity: a Kick 0.3 s
## before the shot leaves ~67 m/s of it out (~30 m off at 0.45 s of flight), one 0.6 s before ~15
## m/s. 0.4 until the same day (user: "cut the lag in half").
const RAIL_VEL_LAG := 0.2
## The lagged velocity of `_rail_track` (world-space velocity, not a position: no recentring).
var _rail_vel := Vector3.ZERO
var _rail_track: Ship = null
## Steady burns (2026-12-19, the user's fight logs: a player holding a sideways burn was never shot
## at, the lead assumed constant velocity and the AI held every charge): a charged gun also leads
## the target's acceleration once it has held steady (within RAIL_ACC_TOL of a lagged estimate,
## time constant RAIL_ACC_LAG) for RAIL_ACC_STEADY s. A dodge or jink is fresh and isn't led.
const RAIL_ACC_LAG := 0.3
const RAIL_ACC_STEADY := 1.0
const RAIL_ACC_TOL := 0.2
var _rail_acc := Vector3.ZERO
var _rail_acc_held := 0.0

var _salvo_left := 0
var _salvo_timer := 0.0

## Seconds between missiles of one release.
const SALVO_GAP := 0.18


func _init(p_ship: Ship, p_hp: Dictionary, p_def: WeaponDef) -> void:
	ship = p_ship
	hp = p_hp
	def = p_def
	id = String(hp.get("id", ""))


## Range at which it starts firing at a ship on its own (spawn distance, Battle._engage_range):
## strike missiles where their hit odds turn good (70% of max range), guns their max range.
## Charged weapons (the railgun: fires on hit odds, not range) and PD launchers don't count.
func engage_range() -> float:
	if def.charge_time > 0.0:
		return 0.0
	if def.kind == WeaponDef.Kind.MISSILE:
		return def.max_range * MISSILE_ODDS_RANGE
	return def.max_range


## Strike missile launchers stream (2026-12-07): one missile at a time at their sustained rate
## (docs/abilities.md). No magazines or reloads since 2026-12-09 (user).
func is_stream() -> bool:
	return def.kind == WeaponDef.Kind.MISSILE


## Seconds between streamed missiles (WeaponDef.stream_interval).
func stream_interval() -> float:
	return def.stream_interval()


func mount_type() -> String:
	return String(hp.get("type", "turret"))


func muzzle() -> Vector3:
	return ship.global_transform * (hp.get("pos", Vector3.ZERO) as Vector3)


func axis() -> Vector3:
	return (ship.global_basis * (hp.get("axis", Vector3.FORWARD) as Vector3)).normalized()


func can_fire() -> bool:
	return ship.alive and cooldown <= 0.0 and has_solution


## Phase 1 (every frame, before Ship._resolve_fire): timers, target, solution, hit odds.
func update_solution(dt: float) -> void:
	# Reloads run at the ship's recharge rate (its core: Ship.recharge_mult, docs/modules.md).
	cooldown -= dt * ship.recharge_mult()
	_pick_target()
	_pd_settle -= dt
	if engaged_target is Projectile:
		(engaged_target as Projectile).mark_targeted()
	if engaged_target is Projectile and engaged_target != _pd_track:
		_pd_track = engaged_target
		_pd_track_time = 0.0
		_pd_settle = def.pd_acquire_time
	elif engaged_target is Projectile:
		_pd_track_time += dt
	_compute_solution(dt)
	_slew(dt)


## Turn the barrel toward the solution at the weapon's traverse rate (instant when it has none).
func _slew(dt: float) -> void:
	var want := ship.global_basis.inverse() * aim_dir
	if def.slew_rate <= 0.0 or gun_local == Vector3.ZERO:
		gun_local = want.normalized()
		return
	var ang := gun_local.angle_to(want)
	var step := deg_to_rad(def.slew_rate) * dt
	if ang <= step:
		gun_local = want.normalized()
	else:
		var ax := gun_local.cross(want)
		if ax.length_squared() < 1e-10:
			ax = gun_local.cross(Vector3.UP if absf(gun_local.y) < 0.9 else Vector3.RIGHT)
		gun_local = gun_local.rotated(ax.normalized(), step).normalized()


## World direction the barrel points.
func gun_dir() -> Vector3:
	return ship.global_basis * gun_local if gun_local != Vector3.ZERO else aim_dir


## Barrel on the solution (always, without traverse).
func on_target() -> bool:
	return def.slew_rate <= 0.0 or rad_to_deg(gun_dir().angle_to(aim_dir)) <= maxf(SLEW_ON_DEG, def.spread_deg * 0.2)


## Phase 2 (after Ship._resolve_fire): decide and fire.
func update_fire(dt: float) -> void:
	var pd_engaging := engaged_target is Projectile and _pd_settle <= 0.0
	var wants := pd_engaging
	if not wants and fire_level > 0:
		wants = fire_level >= 2 or confidence >= FAW_CONFIDENCE or (charging and def.charge_time > 0.0)
		if fire_level == 1 and def.charge_time > 0.0 and not charging:
			wants = confidence >= RAIL_AUTO_CONFIDENCE and (_target_side_accel() <= RAIL_AUTO_MAX_SIDE_ACCEL or leads_accel())
		if ship.ai_fire_all and not charging:
			# Spinal guns wait for railgun odds.
			var spinal := def.charge_time > 0.0 or mount_type() == "spinal"
			var min_odds := ship.ai_railgun_min_odds if spinal else ship.ai_min_odds
			# The 10% floor keeps guns from spraying; a spinal gun takes the pilot's own odds (a
			# pilot may fire it at any odds, like a player on LMB: the test kiter).
			if confidence < (min_odds if spinal else maxf(min_odds, AI_MIN_CONFIDENCE)):
				wants = false
	if ship.ai_cancel_charge and def.charge_time > 0.0:
		wants = false  # an AI feint: the charge is let go (AIController._rail_feint)
	if engaged_target is Projectile and _pd_settle > 0.0:
		wants = false  # still acquiring the missile
	if not on_target():
		wants = false  # turret still traversing
	if def.charge_time > 0.0:
		_tick_charge(dt, wants)
	elif wants and can_fire():
		_step_dt = dt
		_fire(dt)
		# Stream fire (2026-12-08): a gun whose interval is shorter than the step fires every
		# round that came due during it (the autocannon at ~29/s), not one per step.
		var extra := 0
		while def.kind == WeaponDef.Kind.KINETIC and extra < 8 and can_fire():
			_fire(dt)
			extra += 1
	_tick_salvo(dt)


## Sideways (across the line of fire) acceleration of the engaged ship, m/s².
func _target_side_accel() -> float:
	if not (engaged_target is Ship):
		return 0.0
	var t := engaged_target as Ship
	var los := (t.global_position - ship.global_position).normalized()
	var acc := t.last_accel
	return (acc - los * acc.dot(los)).length()


func shutdown() -> void:
	charging = false


func status_text() -> String:
	if charging:
		return "CHARGING"  # progress shown as pips by the HUD (2026-12-15)
	if engaged_target == null:
		return "NO TARGET"
	if engaged_target is Projectile:
		return "PD ENGAGING" if _pd_settle <= 0.0 else "PD TRACKING"
	if not in_range:
		return "OUT OF RANGE"
	if not in_arc:
		return "NO ARC"
	if is_stream() and cooldown > 0.0:
		return "NEXT %.1fs" % cooldown
	if cooldown > 0.0:
		return "CYCLING"
	if fire_level == 1 and confidence < FAW_CONFIDENCE:
		return "LOW ODDS"
	return "READY"


# ------------------------------------------------------------------ targeting

func _pick_target() -> void:
	var prev: Object = engaged_target
	engaged_target = null
	# PD mode off (2026-12-17, user): a gun that can shoot missiles keeps to the ship target while
	# it would fire on it, and takes missiles when it can't (out of range or arc, odds too low).
	if not pd_mode and def.pd_capable and def.kind != WeaponDef.Kind.MISSILE:
		var t := ship.target
		if t and t.alive and _would_fire_on(t, prev == t):
			engaged_target = t
			return
	if pd_mode or (def.pd_capable and def.kind != WeaponDef.Kind.MISSILE):
		# Guns stay on the tracked missile while it is still a threat in range (launchers don't:
		# each interceptor claims its own missile, see Battle.find_pd_target).
		if def.kind != WeaponDef.Kind.MISSILE and is_instance_valid(_pd_track) and _pd_track.alive \
				and ship.battle.pd_candidates(ship, self, false).any(func(c: Array) -> bool: return c[0] == _pd_track):
			engaged_target = _pd_track
			return
		var m := ship.battle.find_pd_target(ship, self)
		if m:
			engaged_target = m
			return
	if ship.target and ship.target.alive:
		engaged_target = ship.target


## Whether this gun would fire on ship `t` now: in range, in its arc, and hit odds above what it
## fires at (the player's auto-fire threshold, the AI's minimum odds; 0.8x that while already on
## it, so it doesn't flip between the ship and missiles). For PD-mode-off guns (_pick_target).
func _would_fire_on(t: Ship, already: bool) -> bool:
	var gate := FAW_CONFIDENCE
	if ship.ai_fire_all:
		gate = maxf(ship.ai_min_odds, AI_MIN_CONFIDENCE)
	elif fire_level >= 2:
		gate = 0.0
	elif fire_level <= 0:
		return false
	if already:
		gate *= 0.8
	var m := muzzle()
	var to := t.global_position - m
	var dist := to.length()
	if dist > def.max_range:
		return false
	var ref := ship.forward() if mount_type() == "spinal" else axis()
	if rad_to_deg(ref.angle_to(to / maxf(dist, 1.0))) > float(hp.get("arc", 180.0)):
		return false
	# Hit odds as _estimate_confidence, with the flight time from the muzzle speed.
	var tof := dist / maxf(def.muzzle_speed, 1.0)
	var spread_miss := dist * tan(deg_to_rad(def.spread_deg))
	var dodge := 0.5 * maxf(t.hull.rcs_accel, t.hull.main_accel * DODGE_ACCEL_FRACTION) * tof * tof
	return clampf(t.radius() * 0.6 / maxf(spread_miss + dodge, 0.01), 0.0, 1.0) >= gate


func _compute_solution(dt: float) -> void:
	has_solution = false
	in_arc = false
	in_range = false
	if engaged_target == null:
		return
	var tpos: Vector3
	var tvel: Vector3
	var tacc := Vector3.ZERO
	if engaged_target is Ship:
		var t := engaged_target as Ship
		tpos = t.global_transform * (ship.aim_local if t == ship.target else Vector3.ZERO)
		tvel = t.velocity
		if def.charge_time > 0.0:
			if t != _rail_track:
				_rail_track = t
				_rail_vel = t.velocity
				_rail_acc = t.last_accel
				_rail_acc_held = 0.0
			else:
				_rail_vel = _rail_vel.lerp(t.velocity, 1.0 - exp(-dt / RAIL_VEL_LAG))
				_rail_acc = _rail_acc.lerp(t.last_accel, 1.0 - exp(-dt / RAIL_ACC_LAG))
				var steady := (t.last_accel - _rail_acc).length() <= maxf(5.0, t.last_accel.length() * RAIL_ACC_TOL)
				_rail_acc_held = _rail_acc_held + dt if steady and t.last_accel.length() > 1.0 else 0.0
			tvel = _rail_vel
			if leads_accel():
				tacc = _rail_acc
	else:
		var p := engaged_target as Projectile
		tpos = p.global_position
		tvel = p.velocity
		tacc = p.accel
	var m := muzzle()
	# Point defense reaches as far as pd_range, ships max_range.
	var reach := maxf(def.max_range, def.pd_range) if engaged_target is Projectile else def.max_range
	in_range = m.distance_to(tpos) <= reach
	if engaged_target is Projectile:
		in_range = true  # PD guns fire at any range (2026-12-08, user)
	match def.kind:
		WeaponDef.Kind.MISSILE:
			aim_dir = (tpos - m).normalized()
			lead_time = 0.0
		_:
			# Missiles always burn: point defense leads their acceleration too (2026-12-07).
			var sol := FireControl.lead_accel(m, ship.velocity, tpos, tvel, tacc, def.muzzle_speed) if tacc != Vector3.ZERO else FireControl.lead(m, ship.velocity, tpos, tvel, def.muzzle_speed)
			if sol.is_empty():
				return
			aim_dir = sol["dir"]
			lead_time = sol["time"]
	if def.kind == WeaponDef.Kind.MISSILE:
		in_arc = true
	else:
		var ref := ship.forward() if mount_type() == "spinal" else axis()
		in_arc = rad_to_deg(ref.angle_to(aim_dir)) <= float(hp.get("arc", 180.0))
	has_solution = in_arc and in_range
	confidence = _estimate_confidence(m.distance_to(tpos))


## A charged gun leading its target's steady burn (RAIL_ACC_STEADY).
func leads_accel() -> bool:
	return def.charge_time > 0.0 and _rail_track != null and _rail_acc_held >= RAIL_ACC_STEADY


## Hit odds: target size against the miss expected from dispersion at this range plus how
## far the target could dodge (turn and burn) during the round's flight time. Missiles use a
## range band instead. Point-defense targets always count as good odds.
func _estimate_confidence(dist: float) -> float:
	if not (engaged_target is Ship):
		return 1.0
	match def.kind:
		WeaponDef.Kind.MISSILE:
			return 1.0 if dist <= def.max_range * MISSILE_ODDS_RANGE else 0.0
	var t := engaged_target as Ship
	var size := t.radius() * 0.6
	var spread_miss := dist * tan(deg_to_rad(def.spread_deg))
	# Without RCS a target dodges by turning and burning: allow a fraction of its main drive.
	var dodge := 0.5 * maxf(t.hull.rcs_accel, t.hull.main_accel * DODGE_ACCEL_FRACTION) * lead_time * lead_time
	return clampf(size / maxf(spread_miss + dodge, 0.01), 0.0, 1.0)


# ------------------------------------------------------------------ firing

func _tick_charge(dt: float, wants: bool) -> void:
	if wants and can_fire():
		charging = true
		charge += dt * ship.recharge_mult()
		if charge >= def.charge_time:
			charge = 0.0
			charging = false
			_shoot_projectile()
	else:
		# A cancelled charge resets (2026-12-15, user; it used to bleed off at 2x).
		charging = false
		charge = 0.0


func _fire(dt: float) -> void:
	match def.kind:
		WeaponDef.Kind.MISSILE:
			_salvo_timer = 0.0
			if is_stream():
				# Irregular stream (2026-12-07): the gap to the next launch varies 45-155% of the
				# interval, and 1 in 5 launches is a pair (the gap after it doubles), so the
				# average rate is unchanged. Gameplay RNG: deterministic in replays.
				var pair := Battle.rng.randf() < STREAM_PAIR_CHANCE
				_salvo_left = 2 if pair else 1
				cooldown = stream_interval() * Battle.rng.randf_range(0.45, 1.55) * (2.0 if pair else 1.0)
			else:
				_salvo_left = def.salvo
				cooldown = def.fire_interval
		_:
			_shoot_projectile()


func _tick_salvo(dt: float) -> void:
	if _salvo_left <= 0:
		return
	_salvo_timer -= dt
	if _salvo_timer > 0.0:
		return
	if not ship.alive:
		_salvo_left = 0
		return
	_salvo_timer = SALVO_GAP
	_salvo_left -= 1
	var tgt: Object = engaged_target
	if tgt == null:
		tgt = ship.target
	var dir := (axis() + FireControl.random_unit() * 0.25).normalized()
	var mp := ship.battle.spawn_projectile(def, ship, muzzle(), ship.velocity + dir * def.missile_launch_speed, tgt)
	if tgt is Projectile:
		(tgt as Projectile).pd_claims += 1
	if not is_stream():
		ship.battle.on_weapon_fired(self, mp)
	elif ship.battle.fight_log:
		ship.battle.fight_log.fire(self, mp)


func _shoot_projectile() -> void:
	var spread := def.spread_deg
	var walk := 0.0
	# Autocannon PD walk-in: sustained fire on one missile tightens the group and covers its weave.
	if def.kind == WeaponDef.Kind.KINETIC and engaged_target is Projectile:
		walk = clampf(_pd_track_time / PD_WALK_TIME, 0.0, 1.0)
		spread *= lerpf(1.0, PD_WALK_MIN, walk)
	var dir := FireControl.spread(gun_dir(), spread)
	var p := ship.battle.spawn_projectile(def, ship, muzzle(), ship.velocity + dir * def.muzzle_speed, engaged_target)
	# Stream fire: rapid kinetic guns only (not the charged railgun, which always fires from the
	# muzzle at the moment its charge completes).
	var stream := def.kind == WeaponDef.Kind.KINETIC and def.charge_time <= 0.0
	if stream:
		# A round that came due earlier in this step starts where it would be by now, so rounds
		# fired in the same step string out along the line of fire instead of clumping. Only its
		# motion RELATIVE to the ship: the muzzle has already moved with the ship. (Using the
		# full velocity put rounds up to a step of ship travel, ~100 m, ahead of the gun, so
		# streams seemed to come from beside the ship; fixed 2026-12-08.)
		var late := clampf(-cooldown, 0.0, _step_dt)
		p.global_position += (p.velocity - ship.velocity) * late
	p.pd_shot = engaged_target is Projectile
	last_fire = ship.battle.elapsed
	p.pd_radius = Projectile.PD_HIT_RADIUS + Projectile.PD_WALK_RADIUS * walk
	if stream:
		# Keep the leftover time (capped at one step after an idle spell) so the rate is exact.
		cooldown = maxf(cooldown, -_step_dt) + def.fire_interval
	else:
		cooldown = def.fire_interval
	ship.battle.on_weapon_fired(self, p)


