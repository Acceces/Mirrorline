class_name Ship
extends Node3D
## A combat spacecraft. Controllers (PlayerController / AIController) write the control
## inputs below every frame; Battle then calls tick(). See docs/ships.md and docs/glass_cannon.md.

signal destroyed(ship: Ship)

var battle: Battle
var hull: HullDef
var team := 0
var display_name := ""
var is_player := false

# --- simulation state
var velocity := Vector3.ZERO
var angular_velocity := Vector3.ZERO
## Fraction of main-drive thrust while `main_drive` is on (1 = full). Set by controllers for
## precise burns; reset to 1 every frame by whoever sets it.
var throttle_cap := 1.0
## Desired RCS translation in world space, length <= 1 (W/A/S/D/Q/E). AI ships leave it zero.
var thrust_input := Vector3.ZERO
var integrity := 0.0
var alive := true
## Battle time of destruction (-1 while alive). The camera lingers on a fresh wreck.
var death_time := -1.0
## Crippled (2026-12-08, user): a killed ship isn't blown apart at once. It hangs crippled
## (systems dead, tumbling, sparking) until the blast in the explosion sound (ship_explosion,
## docs/audio.md), then breaks apart in sync with it; smaller blasts follow the sound's later
## booms. Gameplay is unchanged: the ship is dead (alive = false) from the kill. Visual only
## (Fx.vrng, the model node), so replays are unaffected.
const CRIPPLE_TIME := 0.51
const AFTERSHOCKS := [1.43, 1.68, 2.20, 2.76]
## Chain reaction before the blast (2026-12-17, user): battle-seconds after the kill of the pops
## that run along the hull, from one end toward the other (presentation only).
const CHAIN_POPS := [0.10, 0.22, 0.32, 0.42]
## Wreck chunks' outward speed from the blast (m/s; small bits 1.5x).
const CHUNK_SPEED := Vector2(220.0, 480.0)
var _pop_i := 0
var _pop_from := 1.0
## The wreck tear, cut on a worker thread while crippled (WreckCutter.Job; presentation only).
var _tear: WreckCutter.Job
var _crippled := false
var _aftershock_i := 0
var _cripple_spin := Vector3.ZERO
var _spark_t := 0.0
var mounts: Array[WeaponMount] = []

# --- control inputs (written by the controller)
## Main drive firing: full main-drive thrust along the nose.
var main_drive := false
## The player's nose-tracking toggle is on (HUD only; the controller does the steering).
var tracking := false
## Auto-fire (the player, 2026-12-07): every mount fires at will on its own (the railgun too
## since 2026-12-07). docs/abilities.md.
var auto_fire := false
## AI ships simply hold every trigger...
var ai_fire_all := false
## ...but fire only above these hit odds (guns / missiles, and railgun charges), and not at all
var ai_min_odds := 0.1
var ai_railgun_min_odds := 0.1
## AI railgun feint (AIController._rail_feint): drop the charge this step.
var ai_cancel_charge := false
## Manual fire (the player's LMB held): charges the railgun. Recorded for replays.
var manual_fire := false
## Ability slots (docs/abilities.md) and this step's activation requests (slot indices), written by
## the controller and consumed in tick (recorded for replays).
var abilities: Array[Ability] = []
var ability_requests: Array[int] = []
## Flares spray in progress (seconds left, time to the next handful).
var _flare_spray_left := 0.0
## Missiles launched so far: the next leaves the next cell.
var _cell_n := 0
## Missile Swarm launch in progress: missiles left to launch, time to the next pair.
var _swarm_left := 0
var _swarm_t := 0.0
var _flare_spray_t := 0.0
## Boosters (docs/abilities.md): the direction a controller wants Kick to push (world space,
## zero = the RCS input, else forward; cleared every step), Overburn's seconds left and the
## seconds the main drive stays cold after it.
var boost_dir := Vector3.ZERO
var overburn_left := 0.0
## Thruster Overburn running (s left). (Reactive Plating's plating_left / plating_absorb_left went
## with it, 2026-12-23.)
var thruster_overburn_left := 0.0
## Armour thickness step -2..2 (ModuleDef.THICKNESS_*, 2026-12-18); set at setup.
var armour_step := 0
var drive_cold_left := 0.0
## Orientation the attitude controller steers toward.
var desired_basis := Basis.IDENTITY
var target: Ship
## Aim point on the current target, in the target's local space. The player always aims at the
## centre (the telescope and aim presets were removed 2026-12-07); the AI wanders it by its aim error.
var aim_local := Vector3.ZERO

# --- derived / visual
var drive_throttle := 0.0
## Pulse drive: seconds until the next pulse can fire (simulation state), and the flash of the
## last pulse (1 -> 0, drives the plume burst).
var _pulse_cd := 0.0
var pulse_glow := 0.0
var last_accel := Vector3.ZERO
var _model: Node3D
var _plumes: Array[Node3D] = []
var _drive_light: OmniLight3D
var _radiators: Array = []
## The glowing discs inside the engine bell (model parts tagged "drive_core"): dark while the
## drive is cold after Overburn (2026-12-17, user). Presentation only.
var _drive_cores: Array = []
## See-through silhouette of an enemy hidden behind something (ShipModelBuilder.add_xray,
## docs/visual_style.md); null on the player's ship. Presentation only.
var _xray: ShaderMaterial
var _xray_on := true
const XRAY_COLOR := Color(1.0, 0.42, 0.32)
const XRAY_STRENGTH := 0.55


## Modules fitted (docs/modules.md); `engine` is the engine module (drives look, sound and AI dodge).
## (Armour types and Ablative's `ablated` were removed 2026-12-19; armour is `armour_step` only.)
var engine: ModuleDef
## Damage control and charge rack modules (docs/modules.md; the rack redone on the charge pool
## 2026-12-23).
var damage_control: ModuleDef
var charge_rack: ModuleDef
## Cycle rack: seconds (at the pool's recharge rate) since the pool first dropped below full.
var rack_idle := 0.0
## Core (docs/modules.md "Core", 2026-12-20; set replaced 2026-12-22): the fitted core;
## `core_charge` is Surge's build-up (0..1); `core_counters` the enemy missiles defeated toward
## Riposte's next charge.
var core: ModuleDef
var core_charge := 0.0
var core_counters := 0
## Engine rules (docs/modules.md "Engines", 2026-12-22): Torch's spool (0..1).
var engine_spool := 0.0
## Charge pool (docs/abilities.md, 2026-12-23, user): one pool for all gear, Ability.POOL_MAX
## charges (Riposte refunds may take it past that), one back every Ability.POOL_RECHARGE s.
var charge_pool := 0.0
## Seconds since the last hit (repair drones wait for a quiet spell); battle time of the emergency
## patch (-1 = not used yet) and whether repairs are running now (HUD event lines).
var since_hit := 999.0
var patch_time := -1.0
var repairing := false


## The module ids a ship fits: per module slot group (the same on every ship, ModuleDef.SLOTS),
## the configured ids (config / enemy kit: group -> [ids]) or the defaults, up to the slot count.
static func module_list(configured: Dictionary) -> Array:
	var out: Array = []
	for group: String in ModuleDef.SLOTS:
		var ids: Array = configured.get(group, ModuleDef.DEFAULTS.get(group, []))
		var defaults: Array = ModuleDef.DEFAULTS.get(group, [])
		for i in mini(ids.size(), int(ModuleDef.SLOTS[group])):
			var mid := String(ids[i])
			# An id that no longer exists (a removed module in saved settings) falls back to the default.
			if GameDB.get_module(mid) == null and i < defaults.size():
				mid = String(defaults[i])
			if GameDB.get_module(mid) != null:
				out.append(mid)
	return out


func setup(p_battle: Battle, p_hull: HullDef, loadout: Dictionary, pd_modes: Dictionary, p_team: int, p_name: String, module_ids: Array = [], p_armour_step := 0) -> void:
	battle = p_battle
	armour_step = clampi(p_armour_step, -2, 2)
	# Modules augment this ship's own copy of the hull baseline (docs/modules.md).
	hull = p_hull.duplicate() if not module_ids.is_empty() or armour_step != 0 else p_hull
	var mods: Array[ModuleDef] = []
	for mid: Variant in module_ids:
		var md := GameDB.get_module(String(mid))
		if md == null:
			continue
		mods.append(md)
		for k: Variant in md.hull_overrides:
			hull.set(String(k), md.hull_overrides[k])
		match md.group:
			"engine":
				engine = md
			"damage_control":
				damage_control = md
			"core":
				core = md
			"charge_rack":
				charge_rack = md
	# Multipliers after every override; they stack (engine x damage control).
	for md in mods:
		for k: Variant in md.hull_multipliers:
			hull.set(String(k), float(hull.get(String(k))) * float(md.hull_multipliers[k]))
	# Armour thickness (2026-12-18): Integrity and agility, like a module's multipliers.
	var tm := ModuleDef.thickness_multipliers(armour_step)
	for k: Variant in tm:
		hull.set(String(k), float(hull.get(String(k))) * float(tm[k]))
	team = p_team
	display_name = p_name
	integrity = hull.max_integrity
	# Stockpile rack: a bigger pool to start with (rk_start), never refilled past pool_cap().
	charge_pool = float(charge_rack.rk_start) if rack_mode() == "stockpile" else float(Ability.POOL_MAX)
	core_charge = 0.0  # Surge starts empty (docs/modules.md "Core")
	for hp: Dictionary in hull.hardpoints:
		var wid: String = String(loadout.get(hp["id"], ""))
		if wid.is_empty():
			continue
		var w := GameDB.get_weapon(wid)
		if w == null:
			push_warning("Unknown weapon '%s' on %s" % [wid, hull.id])
			continue
		if not w.fits(hp):
			push_warning("Weapon '%s' (%s mount) does not fit hardpoint '%s' (%s)" % [wid, w.mount_type(), hp["id"], String(hp.get("type", "turret"))])
			continue
		var pd := w.pd_capable and bool(pd_modes.get(hp["id"], w.pd_default))
		var m := WeaponMount.new(self, hp, w.for_hardpoint(WeaponDef.hp_size(hp)))
		m.pd_mode = pd
		mounts.append(m)
	_model = ShipModelBuilder.build(hull, team)
	add_child(_model)
	_radiators = _model.get_meta("radiators", [])
	_drive_cores = _model.get_meta("drive_cores", [])
	if team != Battle.PLAYER_TEAM:
		_xray = ShipModelBuilder.add_xray(_model, XRAY_COLOR)
		_xray_on = true
	_build_drive()
	_build_rcs()


func radius() -> float:
	return hull.half_extents.length()


func forward() -> Vector3:
	return -global_basis.z


# ------------------------------------------------------------------ tick

func tick(dt: float) -> void:
	if not alive:
		# The dead ship keeps coasting so camera/HUD holds follow the wreck (crippled, then
		# invisible once it has broken apart).
		global_position += velocity * dt
		_tick_crippled(dt)
		return
	_update_core(dt)
	_update_engine(dt)
	_update_abilities(dt)
	_update_damage_control(dt)
	_update_rotation(dt)
	_update_translation(dt)


## Second phase of a step, after EVERY ship has moved (Battle._sim_step; 2026-12-17): aim and fire.
## It used to run inside tick, so a ship ticked before its target aimed at where the target was a
## step earlier: the player's shots trailed the enemy by its sideways speed x one step (20-35 m,
## enough to miss a 10 m wide hull), the enemy's didn't.
func tick_weapons(dt: float) -> void:
	if not alive:
		return
	for m in mounts:
		m.update_solution(dt)
	_resolve_fire()
	for m in mounts:
		m.update_fire(dt)
	_update_visuals(dt)


## Repair drones (damage control; Repair Crews until 2026-12-20): after a quiet spell, Integrity climbs back up to the cap.
func _update_damage_control(dt: float) -> void:
	since_hit += dt
	repairing = false
	if damage_control == null or damage_control.dc_repair_rate <= 0.0 or not alive:
		return
	var cap := hull.max_integrity * damage_control.dc_repair_cap
	if since_hit >= damage_control.dc_repair_delay and integrity < cap:
		integrity = minf(integrity + damage_control.dc_repair_rate * dt, cap)
		repairing = true


func _update_abilities(dt: float) -> void:
	var rate := recharge_mult()
	for a in abilities:
		a.tick(dt, rate)
	var mode := rack_mode()
	if mode == "cycle":
		# No trickle; the whole pool back rk_cycle_time s after the first charge is spent from a
		# full pool (2026-12-23, user; it counted from the last use before), later uses don't
		# restart it.
		if charge_pool < pool_cap():
			rack_idle += dt * pool_rate() * Ability.POOL_RECHARGE
			if rack_idle >= charge_rack.rk_cycle_time:
				charge_pool = pool_cap()
				rack_idle = 0.0
		else:
			rack_idle = 0.0
	elif charge_pool < pool_cap():
		charge_pool = minf(charge_pool + dt * pool_rate(), pool_cap())
	mirror_pool()
	if _flare_spray_left > 0.0:
		_flare_spray_left -= dt
		_flare_spray_t -= dt
		if _flare_spray_t <= 0.0:
			_flare_spray_t += Ability.FLARE_SPRAY_STEP
			battle.eject_flares(self, Ability.FLARE_SPRAY_COUNT)
	if _swarm_left > 0:
		_swarm_t -= dt
		if _swarm_t <= 0.0:
			_swarm_t += Ability.SWARM_STEP
			var n := mini(2, _swarm_left)
			_swarm_left -= n
			battle.launch_swarm(self, n)
	thruster_overburn_left = maxf(thruster_overburn_left - dt, 0.0)
	if overburn_left > 0.0:
		overburn_left -= dt
		if overburn_left <= 0.0:
			overburn_left = 0.0
			drive_cold_left = Ability.OVERBURN_COLD
	elif drive_cold_left > 0.0:
		drive_cold_left = maxf(drive_cold_left - dt, 0.0)
	for i in ability_requests:
		if i >= 0 and i < abilities.size() and abilities[i].ready():
			var a := abilities[i]
			# Interceptors: only when a missile is inbound (the charge isn't spent otherwise).
			var threat: Projectile = null
			if a.id == "interceptors":
				threat = battle.interceptor_target(self)
				if threat == null:
					continue
			# Swarm: needs a live target (the cooldown isn't spent otherwise).
			if a.id == "swarm" and (target == null or not target.alive):
				continue
			# Overburn: not while it runs or the drive is cold.
			if a.id == "overburn" and (overburn_left > 0.0 or drive_cold_left > 0.0):
				continue
			a.start()
			charge_pool -= float(a.cost())
			mirror_pool()
			var used: Dictionary = battle._team_stats(team)["abilities"]
			used[a.id] = int(used.get(a.id, 0)) + 1
			if battle.fight_log:
				battle.fight_log.gear(self, a.id)
			match a.id:
				"flares":
					battle.deploy_flares(self)
					_flare_spray_left = Ability.FLARE_SPRAY_TIME
					_flare_spray_t = Ability.FLARE_SPRAY_STEP
				"interceptors":
					# Ability.INTERCEPTOR_SALVO per use (1 at cost 1; 3 at cost 2 for part of
					# 2026-12-23, user), each at the nearest unclaimed missile; with fewer missiles
					# inbound the rest double up on the first. (A salvo at every unclaimed missile
					# before 2026-12-09.) Holding the key keeps launching while missiles are inbound.
					for k in Ability.INTERCEPTOR_SALVO:
						var tk := battle.interceptor_target(self) if k > 0 else threat
						battle.launch_interceptor(self, tk if tk != null else threat, k == 0)
				"swarm":
					# A second swarm slot fired mid-ripple adds to it (2026-12-09: two cell slots).
					if _swarm_left <= 0:
						_swarm_t = 0.0
					_swarm_left += Ability.SWARM_COUNT
				"kick":
					var d := boost_dir if boost_dir.length_squared() > 0.01 else thrust_input
					if d.length_squared() < 0.01:
						d = forward()
					d = d.normalized()
					velocity += d * Ability.KICK_DV
					battle.break_missile_locks(self, Ability.BOOST_LOCK_BREAK_RANGE)
					battle.on_boost(self, d, 1.0, d * Ability.KICK_DV)
				"overburn":
					overburn_left = float(a.def().get("duration", 3.0))
				"thruster_overburn":
					thruster_overburn_left = float(a.def().get("duration", 1.5))
					battle.on_thruster_overburn(self)
	ability_requests.clear()
	boost_dir = Vector3.ZERO


func ability(ability_id: String) -> Ability:
	for a in abilities:
		if a.id == ability_id:
			return a
	return null


func ability_active(ability_id: String) -> bool:
	var a := ability(ability_id)
	return a != null and a.active()




func mount_by_id(mount_id: String) -> WeaponMount:
	for m in mounts:
		if m.id == mount_id:
			return m
	return null


## Each mount's fire_level for this step: AI ships hold every trigger (2, odds gates in
## WeaponMount); the player's weapons all fire at will (1) on auto-fire.
func _resolve_fire() -> void:
	for m in mounts:
		if ai_fire_all:
			m.fire_level = 2
		elif m.def.charge_time > 0.0 or m.mount_type() == "spinal":
			# The railgun is the player's manual shot again (2026-12-07): it charges only while
			# LMB is held (manual_fire), on any solution. Every spinal gun fires on LMB.
			m.fire_level = 2 if manual_fire else 0
		else:
			m.fire_level = 1 if auto_fire else 0


func _update_rotation(dt: float) -> void:
	var current := global_basis.orthonormalized()
	var q_cur := current.get_rotation_quaternion()
	var q_des := desired_basis.orthonormalized().get_rotation_quaternion()
	var q_err := q_des * q_cur.inverse()
	if q_err.w < 0.0:
		q_err = -q_err
	var angle := q_err.get_angle()
	var max_rate := deg_to_rad(hull.max_turn_rate) * turn_mult()
	var acc := deg_to_rad(hull.turn_accel) * turn_mult()
	var desired_w := Vector3.ZERO
	if angle > 0.0005:
		# Bang-bang attitude control: fastest turn that can still stop on the target.
		desired_w = q_err.get_axis().normalized() * minf(max_rate, sqrt(2.0 * acc * angle))
	var w_before := angular_velocity
	angular_velocity = angular_velocity.move_toward(desired_w, acc * dt)
	# Angular acceleration in ship space: what the RCS thrusters are doing (their visuals).
	if dt > 0.0:
		_ang_accel_local = current.inverse() * ((angular_velocity - w_before) / dt)
	var w_len := angular_velocity.length()
	if w_len > 0.00001:
		global_basis = (Basis(angular_velocity / w_len, w_len * dt) * current).orthonormalized()


func _update_translation(dt: float) -> void:
	# Main drive along the nose (Shift / AI) plus RCS translation in any direction
	# (thrust_input, re-enabled 2026-12-06); their accelerations add.
	var accel := Vector3.ZERO
	var kick := Vector3.ZERO
	drive_throttle = 0.0
	# Propellant is unlimited in battle (permanent since 2026-12-07, docs/ships.md).
	accel = thrust_input.limit_length(1.0) * hull.rcs_accel * (Ability.THRUSTER_OVERBURN_MULT if thruster_overburn_left > 0.0 else 1.0) * core_rcs_mult()
	var mult := drive_mult()
	if main_drive and mult <= 0.0:
		pass  # Overburn's cold drive: no thrust.
	elif main_drive and rcs_only():
		# Cold-gas (2026-12-22): forward on the RCS thrusters (main_accel matches rcs_accel); no
		# plume, so drive_throttle stays 0 (the RCS jets and hiss show it, _update_rcs).
		accel += forward() * hull.main_accel * mult * throttle_cap
	elif main_drive and pulsed():
		# Pulse drive (Orion): a kick of main_accel x pulse_interval when the next charge is
		# ready, scaled by throttle_cap (fine burns use a smaller charge). No steady burn.
		if _pulse_cd <= 0.0:
			kick = forward() * hull.main_accel * mult * engine.pulse_interval * throttle_cap
			_pulse_cd = engine.pulse_interval
			# Surge core: the whole surge goes into this pulse (2026-12-20, user).
			if core != null and core.core_kind == "surge":
				core_charge = 0.0
			pulse_glow = 1.0
			battle.on_drive_pulse(self, throttle_cap)
	elif main_drive:
		# throttle_cap < 1 only for fine burns (velocity matching's last frames).
		accel += forward() * hull.main_accel * mult * throttle_cap
		# Torch's spool shows in the plume and the burn sound: drive_throttle follows the thrust share
		# of full spool (a third at the start of a burn; 2026-12-22, user: sound scales with thrust).
		drive_throttle = throttle_cap * (engine_drive_mult() / maxf(engine.spool_max, 0.01) if engine != null and engine.spool_time > 0.0 else 1.0)
	_pulse_cd = maxf(_pulse_cd - dt, 0.0)
	# last_accel leaves the pulse out: it is an instant kick, not an acceleration to extrapolate.
	last_accel = accel
	velocity += accel * dt + kick
	global_position += velocity * dt


# ------------------------------------------------------------------ engine rules

## Engine rules (docs/modules.md "Engines", 2026-12-22): Torch's spool builds while the main drive
## burns (not Pulse) and falls back off it.
func _update_engine(dt: float) -> void:
	if engine == null or engine.spool_time <= 0.0:
		engine_spool = 0.0
		return
	if main_drive and alive and not pulsed():
		engine_spool = minf(engine_spool + dt / engine.spool_time, 1.0)
	else:
		engine_spool = maxf(engine_spool - dt / maxf(engine.spool_decay, 0.01), 0.0)


## The engine's own main-drive multiplier: Torch's spool (spool_min at the start of a burn, up to
## spool_max), else 1.
func engine_drive_mult() -> float:
	if engine == null or engine.spool_time <= 0.0:
		return 1.0
	return lerpf(engine.spool_min, engine.spool_max, engine_spool)


## Cold-gas: no main drive; the drive key pushes forward on the RCS thrusters.
func rcs_only() -> bool:
	return engine != null and engine.rcs_only


## Charges per second the pool gains: one per Ability.POOL_RECHARGE s, x the core's recharge
## (Glass untouched) and Riposte's slower charge recharge (core_gear_recharge; cooldowns keep
## recharge_mult only).
func pool_rate() -> float:
	return recharge_mult() * (core.core_gear_recharge if core != null else 1.0) / Ability.POOL_RECHARGE


## The most charges recharge (and a Cycle refill) bring the pool to: Ability.POOL_MAX, or a
## Stockpile rack's rk_cap. A starting stockpile and Riposte's refunds may sit above it.
func pool_cap() -> float:
	return float(charge_rack.rk_cap) if rack_mode() == "stockpile" else float(Ability.POOL_MAX)


func rack_mode() -> String:
	return charge_rack.rk_mode if charge_rack != null else ""


## Seconds until the pool can pay `cost` (0 = now); Cycle waits for its refill (HUD).
func seconds_to_afford(cost: int) -> float:
	if charge_pool >= float(cost):
		return 0.0
	var base := recharge_mult() * (core.core_gear_recharge if core != null else 1.0)
	if rack_mode() == "cycle":
		return maxf(charge_rack.rk_cycle_time - rack_idle, 0.0) / maxf(base, 0.001)
	return (float(cost) - charge_pool) / maxf(base / Ability.POOL_RECHARGE, 0.001)


## Every gear reads the pool through Ability.pool (ready(), the HUD).
func mirror_pool() -> void:
	for a in abilities:
		a.pool = charge_pool


# ------------------------------------------------------------------ core

## Core rules (docs/modules.md "Core"): Surge builds while coasting and burns off while burning
## (a Pulse drive's next pulse spends it all, _update_translation). Riposte runs from the missile
## hooks (on_missile_defeated).
func _update_core(dt: float) -> void:
	if core == null or core.core_kind != "surge":
		return
	var burning := main_drive and alive
	# With a Pulse engine the next pulse spends the whole surge at once (2026-12-20, user;
	# _update_translation), so holding the drive between pulses doesn't drain it.
	if burning and pulsed():
		pass
	elif burning:
		core_charge = maxf(core_charge - dt / maxf(core.core_spend_time, 0.05), 0.0)
	else:
		core_charge = minf(core_charge + dt / maxf(core.core_build_time, 0.05), 1.0)


## Main-drive thrust multiplier from the core: Surge's built-up charge, Glass while untouched.
func core_drive_mult() -> float:
	if core != null and core.core_kind == "surge":
		return 1.0 + core.core_surge_max * core_charge
	return _glass_mult()


## RCS thruster multiplier from the core: Glass while untouched.
func core_rcs_mult() -> float:
	return _glass_mult()


## Recharge rate of weapons (reloads, railgun charging) and gear (cooldowns, charges) from the core:
## Glass while untouched (WeaponMount and Ability.tick read it).
func recharge_mult() -> float:
	return _glass_mult()


## Glass ("untouched", 2026-12-22, user): core_untouched while Integrity is full, else 1.
func glass_intact() -> bool:
	return core != null and core.core_kind == "glass" and alive and integrity >= hull.max_integrity - 0.01


func _glass_mult() -> float:
	return core.core_untouched if glass_intact() else 1.0


## An enemy missile this ship defeated: shot down by its point defense or an interceptor
## (Projectile._check_hits), or pulled onto its flares (Battle.deploy_flares). Riposte counts it
## (2026-12-23, user; replaced Feedback's damage count). Interceptors can't feed themselves: a
## kill spends a charge and a refund needs core_refund_every kills.
func on_missile_defeated() -> void:
	if core == null or core.core_kind != "riposte" or not alive:
		return
	core_counters += 1
	if core_counters >= int(maxf(core.core_refund_every, 1.0)):
		core_counters = 0
		_refund_charge()


## One charge back into the pool. It may go past Ability.POOL_MAX, up to core_overcharge x it
## (2026-12-22, user: Feedback's, now Riposte's, charges build up); recharge never adds past it.
func _refund_charge() -> void:
	var over := maxf(core.core_overcharge, 1.0) if core != null else 1.0
	charge_pool = minf(charge_pool + 1.0, maxf(float(Ability.POOL_MAX) * over, charge_pool))
	mirror_pool()


## Turn rate and turn acceleration multiplier: Thruster Overburn drives the turn harder too
## (2026-12-17, user).
func turn_mult() -> float:
	return Ability.THRUSTER_OVERBURN_TURN if thruster_overburn_left > 0.0 else 1.0


## Main-drive thrust multiplier from Boosters: 0 while the drive is cold, Overburn's while it runs.
func drive_mult() -> float:
	if drive_cold_left > 0.0:
		return 0.0
	return (Ability.OVERBURN_MULT if overburn_left > 0.0 else 1.0) * core_drive_mult() * engine_drive_mult()


## The engine fires pulses (Orion) instead of burning.
func pulsed() -> bool:
	return engine != null and engine.pulse_interval > 0.0


## Speed change a full-throttle main-drive step would give right now: main_accel x dt for a
## burning drive, a whole pulse when one is ready, 0 while the next charge is loading.
## Controllers scale throttle_cap by it for exact burns (velocity matching, retro).
func burn_dv(dt: float) -> float:
	if pulsed():
		return hull.main_accel * drive_mult() * engine.pulse_interval if _pulse_cd <= 0.0 else 0.0
	return hull.main_accel * drive_mult() * dt


# ------------------------------------------------------------------ damage
# (No APS since 2026-12-09: missile defence is the PD autocannons plus interceptors and flares.)

## Applies a hit and returns the damage actually dealt. `_src` = the weapon that hit (it set the
## armour type's multiplier until types were removed, 2026-12-19).
func take_damage(amount: float, at: Vector3, _src: WeaponDef = null) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	integrity -= amount
	since_hit = 0.0
	repairing = false
	# Emergency patch (damage control): the first drop below the threshold, if the ship survives it.
	if damage_control and damage_control.dc_patch_amount > 0.0 and patch_time < 0.0 and integrity > 0.0 \
			and integrity < hull.max_integrity * damage_control.dc_patch_below:
		integrity = minf(integrity + damage_control.dc_patch_amount, hull.max_integrity)
		patch_time = battle.elapsed
	# Once a side has won, nobody else dies (2026-12-09, user): hits still land and show, but
	# Integrity stops at 1 (missiles and slugs still in flight used to kill the winner too).
	if battle.result != "":
		integrity = maxf(integrity, 1.0)
	battle.on_ship_hit(self, amount, at)
	if integrity <= 0.0:
		integrity = 0.0
		_die()
	return amount


func _die() -> void:
	alive = false
	death_time = battle.elapsed
	if battle.audio:
		battle.audio.ship_destroyed(self)
	for m in mounts:
		m.shutdown()
	# Crippled until the sound's blast (_tick_crippled): drive and thrusters die, it tumbles.
	_crippled = true
	_aftershock_i = 0
	_pop_i = 0
	_pop_from = 1.0 if Fx.vrandf() < 0.5 else -1.0
	_tear = _start_tear()
	for p in _plumes:
		p.visible = false
	if _drive_light:
		_drive_light.visible = false
	for j: Array in _rcs_jets:
		(j[0] as MeshInstance3D).visible = false
	_cripple_spin = Vector3(Fx.vrand_range(-1, 1), Fx.vrand_range(-1, 1), Fx.vrand_range(-1, 1)).normalized() * deg_to_rad(Fx.vrand_range(25.0, 60.0))
	_spark(3)
	destroyed.emit(self)


## Crippled phase, then the blast in sync with the explosion sound, then its aftershocks.
func _tick_crippled(dt: float) -> void:
	var t := battle.elapsed - death_time
	if _crippled:
		_model.rotate(_cripple_spin.normalized(), _cripple_spin.length() * dt)
		_spark_t -= dt
		if _spark_t <= 0.0:
			_spark_t = Fx.vrand_range(0.05, 0.12)
			_spark(1)
		while _pop_i < CHAIN_POPS.size() and t >= float(CHAIN_POPS[_pop_i]):
			_chain_pop(_pop_i)
			_pop_i += 1
		if t >= CRIPPLE_TIME:
			_crippled = false
			battle.spawn_explosion(global_position, radius() * 1.6, velocity, true)
			_break_apart()
			visible = false
	while _aftershock_i < AFTERSHOCKS.size() and t >= float(AFTERSHOCKS[_aftershock_i]):
		_aftershock_i += 1
		var off := Vector3(Fx.vrand_range(-1, 1), Fx.vrand_range(-1, 1), Fx.vrand_range(-1, 1)) * radius() * 0.8
		battle.spawn_explosion(global_position + off, radius() * Fx.vrand_range(0.35, 0.6), velocity)


## One pop of the chain reaction: a bright flash, a small lens flare and a spray of sparks out of
## the hull, the i-th of CHAIN_POPS along its length (each a bit bigger than the last).
func _chain_pop(i: int) -> void:
	var he := hull.half_extents
	var f := float(i + 1) / float(CHAIN_POPS.size() + 1)
	var local := Vector3(Fx.vrand_range(-0.6, 0.6) * he.x, Fx.vrand_range(-0.6, 0.6) * he.y, _pop_from * lerpf(he.z, -he.z, f))
	var p := _model.global_transform * local
	var out := (p - global_position)
	out = out.normalized() if out.length_squared() > 1.0 else Fx.vrand_unit()
	var k := 0.6 + 0.4 * f
	battle.add_flare(p, Color(1.0, 0.85, 0.7), 0.6 * k, 0.3, velocity)
	battle.spawn_flash(p, Color(1.0, 0.95, 0.85), radius() * 0.18 * k, 0.08, 14.0, velocity)
	battle.spawn_flash(p, Color(1.0, 0.5, 0.2), radius() * 0.14 * k, 0.2, 5.0, velocity)
	battle.spawn_debris(p, velocity, out, int(30 * k), Vector2(60, 220), 60.0, Vector2(0.3, 0.8), Color(1.0, 0.75, 0.45), 6.0, 0.25, false)


## A burst of sparks and a small fire flash at `n` random points on the hull.
func _spark(n: int) -> void:
	var he := hull.half_extents
	for i in n:
		var local := Vector3(Fx.vrand_range(-1, 1) * he.x, Fx.vrand_range(-1, 1) * he.y, Fx.vrand_range(-1, 1) * he.z)
		var p := _model.global_transform * local
		var out := (p - global_position).normalized()
		battle.spawn_flash(p, Color(1.0, 0.6, 0.25), radius() * Fx.vrand_range(0.08, 0.18), 0.15, 8.0, velocity)
		battle.spawn_debris(p, velocity, out, 10, Vector2(20, 120), 50.0, Vector2(0.3, 0.9), Color(1.0, 0.75, 0.4), 4.0, 0.25, false)


## Rewind (SimSnapshot.restore): if the model broke apart into wrecks, build it again.
func rebuild_model_if_broken() -> void:
	for c in _model.get_children():
		if c is MeshInstance3D:
			return
	remove_child(_model)
	_model.queue_free()
	_model = ShipModelBuilder.build(hull, team)
	add_child(_model)
	_radiators = _model.get_meta("radiators", [])
	_drive_cores = _model.get_meta("drive_cores", [])
	if team != Battle.PLAYER_TEAM:
		_xray = ShipModelBuilder.add_xray(_model, XRAY_COLOR)
		_xray_on = true


## Splits the model into 4-6 chunks along the hull (plus the odd loose part) that tumble
## away as Wreck nodes. Cut points are random, so every kill breaks differently.
## Picks the break positions along the hull and starts tearing the model's parts on a thread
## (WreckCutter): it has the crippled phase to work, and _break_apart collects it.
func _start_tear() -> WreckCutter.Job:
	var parts: Array = []
	for c in _model.get_children():
		if c is MeshInstance3D:
			parts.append(c)
	if parts.is_empty():
		return null
	var zmin := INF
	var zmax := -INF
	for mi: MeshInstance3D in parts:
		zmin = minf(zmin, mi.position.z)
		zmax = maxf(zmax, mi.position.z)
	var n := Fx.vrng.randi_range(4, 6)
	var cuts: Array[float] = []
	for i in n - 1:
		cuts.append(lerpf(zmin, zmax, (float(i) + Fx.vrand_range(0.6, 1.4)) / float(n)))
	cuts.sort()
	return WreckCutter.start(parts, cuts, maxf(hull.half_extents.x, hull.half_extents.y))


func _break_apart() -> void:
	if _tear == null or not is_instance_valid(_model):
		_tear = _start_tear()
	if _tear == null:
		return
	_tear.finish()
	var parts: Array = _tear.parts
	var cuts := _tear.zcuts
	var tears: Array = _tear.cuts
	var n := cuts.size() + 1
	var chunks: Array = []
	var bounds: Array = []  # per chunk: [cut below, cut above] in model z (-INF / INF = hull end)
	for i in n:
		chunks.append([])
		bounds.append([cuts[i - 1] if i > 0 else -INF, cuts[i] if i < cuts.size() else INF])
	# Jagged, tilted break surfaces (2026-12-17, user: chunks looked like the ship taken apart part
	# by part): every part crossing one is torn along it (WreckCutter); the rest go whole to the
	# chunk on their side.
	for pi in parts.size():
		var mi: MeshInstance3D = parts[pi]
		if not is_instance_valid(mi) or mi.get_parent() != _model:
			continue
		var pieces: Array = _tear.results[pi] if _tear.results[pi] != null else []
		if not pieces.is_empty():
			for k in pieces.size():
				if pieces[k] == null:
					continue
				var piece := MeshInstance3D.new()
				piece.mesh = WreckCutter.to_mesh(pieces[k])
				piece.transform = mi.transform
				piece.material_override = mi.material_override
				piece.cast_shadow = mi.cast_shadow
				piece.set_meta("torn", true)
				_model.add_child(piece)
				chunks[k].append(piece)
			_model.remove_child(mi)
			mi.queue_free()
			continue
		var k := 0
		while k < tears.size() and (tears[k] as WreckCutter.Cut).f(mi.position) > 0.0:
			k += 1
		# Small bits sometimes tear loose on their own.
		if Fx.vrandf() < 0.3 and parts.size() > 4:
			chunks.append([mi])
			bounds.append([-INF, INF])
		else:
			chunks[k].append(mi)
	var centre := global_position
	for ci in chunks.size():
		var chunk: Array = chunks[ci]
		if chunk.is_empty():
			continue
		var local := Vector3.ZERO
		for mi: MeshInstance3D in chunk:
			local += mi.position
		local /= float(chunk.size())
		var w := Wreck.new()
		w.ship = self
		battle.add_wreck(w)
		# The model's frame (it tumbles while crippled), so chunk z runs along the hull.
		w.global_transform = Transform3D(_model.global_basis.orthonormalized(), _model.global_transform * local)
		var out := (w.global_position - centre)
		out = out.normalized() if out.length_squared() > 1.0 else Fx.vrand_unit()
		# Spread: chunks near the middle would otherwise barely move sideways.
		out = (out * 0.75 + Fx.vrand_unit() * 0.55).normalized()
		var small := chunk.size() <= 2
		# Blown outward (2026-12-17, user: "make the chunks explode outward instead of drifting
		# away"; 50-130 m/s since 2026-12-06): 220-480 m/s, small bits 1.5x, tumbling fast. No drag
		# in space, so they keep it and clear the scene within seconds.
		var kick := out * Fx.vrand_range(CHUNK_SPEED.x, CHUNK_SPEED.y) * (1.5 if small else 1.0) + Fx.vrand_unit() * 40.0
		var spin := Fx.vrand_unit() * Fx.vrand_range(1.5, 3.5) * (2.0 if small else 1.0)
		var lo: float = bounds[ci][0]
		var hi: float = bounds[ci][1]
		w.setup(battle, chunk, velocity + kick, spin, Fx.vrand_range(0.7, 1.0),
			lo - local.z if lo > -INF else -INF, hi - local.z if hi < INF else INF)
	_tear = null


# ------------------------------------------------------------------ geometry

## Swept hit test of segment a->b against this ship's oriented box.
## Returns the fraction along the segment of the first contact, or -1.
func segment_hit_t(a: Vector3, b: Vector3, margin := 0.0) -> float:
	var inv := global_transform.affine_inverse()
	var la := inv * a
	var lb := inv * b
	var e := hull.half_extents + Vector3.ONE * margin
	var d := lb - la
	var tmin := 0.0
	var tmax := 1.0
	for i in 3:
		if absf(d[i]) < 0.000001:
			if la[i] < -e[i] or la[i] > e[i]:
				return -1.0
		else:
			var t1 := (-e[i] - la[i]) / d[i]
			var t2 := (e[i] - la[i]) / d[i]
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	return tmin


## Distance from a world point to the surface of this ship's box (0 if inside).
func distance_to_hull(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	return (l.abs() - hull.half_extents).max(Vector3.ZERO).length()


# ------------------------------------------------------------------ visuals

## Drive look (docs/visual_style.md, "Drive plumes"): a bright core glow in the nozzle and a
## long, soft, widening plume (shaders/drive_plume.gdshader) in the hull's drive colours.
## Each pivot's +Y points out the back.
# ------------------------------------------------------------------ RCS visuals

## One nozzle: [MeshInstance3D jet, local position, exhaust direction, torque direction].
var _rcs_jets: Array = []
## How hard the RCS is firing right now, 0..1 (strongest jet; BattleAudio's hiss loop follows it).
var rcs_level := 0.0
var _ang_accel_local := Vector3.ZERO
static var _rcs_mesh: CylinderMesh
static var _rcs_mat: ShaderMaterial
## The same jets burning hot (Thruster Overburn, 2026-12-17): swapped in while it runs.
static var _rcs_mat_hot: ShaderMaterial
var _rcs_hot := false
static var _rcs_core_mat: ShaderMaterial


func _build_rcs() -> void:
	if _rcs_mesh == null:
		# A short cone that widens away from the nozzle (cold-gas puff).
		_rcs_mesh = CylinderMesh.new()
		_rcs_mesh.bottom_radius = 0.08
		_rcs_mesh.top_radius = 0.55
		_rcs_mesh.height = 1.0
		_rcs_mesh.radial_segments = 8
		_rcs_mesh.rings = 1
		# Soft outer plume + a short brighter core: cold gas, not flame.
		var sh := preload("res://shaders/rcs_jet.gdshader")
		_rcs_mat = ShaderMaterial.new()
		_rcs_mat.shader = sh
		_rcs_mat.set_shader_parameter("energy", 0.85)
		_rcs_mat.set_shader_parameter("opacity", 0.65)
		_rcs_mat_hot = _rcs_mat.duplicate() as ShaderMaterial
		_rcs_mat_hot.set_shader_parameter("hot", 1.0)
		_rcs_core_mat = ShaderMaterial.new()
		_rcs_core_mat.shader = sh
		_rcs_core_mat.set_shader_parameter("energy", 1.0)
		_rcs_core_mat.set_shader_parameter("opacity", 0.95)
	var ports: Array[Vector3] = hull.rcs_ports.duplicate()
	if ports.is_empty():
		var e := hull.half_extents
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-0.75, 0.75]:
					ports.append(Vector3(sx * e.x * 0.8, sy * e.y * 0.7, sz * e.z))
	for p: Vector3 in ports:
		var outward := Vector3(signf(p.x) if absf(p.x) > 0.01 else 1.0, 0, 0)
		# Fore / aft nozzles are canted out (and up or down with their side), like real RCS
		# quads: straight along the keel they were seen end-on from the chase camera and never
		# showed when translating forward or back (user, 2026-12-09). Still mostly fore / aft.
		var cant := outward * 0.6 + Vector3(0, signf(p.y) * 0.35, 0)
		for d: Vector3 in [Vector3.UP, Vector3.DOWN, outward, (Vector3.FORWARD + cant).normalized(), (Vector3.BACK + cant).normalized()]:
			# Exhaust leaves along d, so the ship is pushed along -d: torque = r x (-d).
			var torque := p.cross(-d)
			if torque.length_squared() < 0.01:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = _rcs_mesh
			mi.material_override = _rcs_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			add_child(mi)
			var core := MeshInstance3D.new()
			core.mesh = _rcs_mesh
			core.material_override = _rcs_core_mat
			core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			core.transform = Transform3D(Basis.from_scale(Vector3(0.45, 0.4, 0.45)), Vector3(0, -0.3, 0))
			mi.add_child(core)
			_rcs_jets.append([mi, p + d * 0.45, d, torque.normalized(), 0.0])


## Nozzles whose torque helps the current angular acceleration puff, harder the harder the
## ship is turning. Constant-rate turns need no thrust, so jets fire as turns start and stop.
func _update_rcs(dt: float) -> void:
	var a := _ang_accel_local.length()
	var acc_max := deg_to_rad(hull.turn_accel) * turn_mult()
	var strength := clampf(a / maxf(acc_max, 0.001), 0.0, 1.0)
	var adir := _ang_accel_local / a if a > 0.0001 else Vector3.ZERO
	# Translation (RCS keys): nozzles whose exhaust points away from the thrust fire too.
	var tin := thrust_input
	if rcs_only() and main_drive:
		tin = (tin + forward() * throttle_cap).limit_length(1.0)  # Cold-gas's forward push
	var tl := global_basis.inverse() * tin if alive else Vector3.ZERO
	var tstr := clampf(tl.length(), 0.0, 1.0)
	var tdir := tl / tl.length() if tl.length() > 0.001 else Vector3.ZERO
	var level := 0.0
	var hot := thruster_overburn_left > 0.0 and alive
	if hot != _rcs_hot:
		_rcs_hot = hot
		for j: Array in _rcs_jets:
			(j[0] as MeshInstance3D).material_override = _rcs_mat_hot if hot else _rcs_mat
	for j: Array in _rcs_jets:
		var mi: MeshInstance3D = j[0]
		var want := 0.0
		if strength > 0.05:
			var align: float = (j[3] as Vector3).dot(adir)
			if align > 0.35:
				want = strength * align
		if tstr > 0.05:
			var push: float = -(j[2] as Vector3).dot(tdir)
			if push > 0.6:
				want = maxf(want, tstr * push)
		# Fast attack, quick fade: puffs rather than steady flames.
		var k: float = move_toward(float(j[4]), want, dt * (25.0 if want > float(j[4]) else 8.0))
		j[4] = k
		level = maxf(level, k)
		mi.visible = k > 0.03
		if mi.visible:
			var d: Vector3 = j[2]
			var length := hull.rcs_jet_length * k * Fx.vrand_range(0.85, 1.15) * (2.2 if thruster_overburn_left > 0.0 else 1.0)
			var w := 0.6 + 0.6 * k
			mi.transform = Transform3D(FireControl.look_basis(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(w, length, w)), (j[1] as Vector3) + d * length * 0.5)
	rcs_level = level


const PLUME_LENGTH := 85.0  # 70 until 2026-12-18 (user: more aggressive)
var _plume_mat: ShaderMaterial
## The inner hot core layer of the plumes (2026-12-18) and its length as a share of the plume.
var _plume_core_mat: ShaderMaterial
const CORE_LENGTH := 0.45
## Smoothed plume strength: the drive lights fast and dies away more slowly.
var _plume_k := 0.0


func _build_drive() -> void:
	var sum := Vector3.ZERO
	_plume_mat = ShaderMaterial.new()
	_plume_mat.shader = load("res://shaders/drive_plume.gdshader")
	_plume_mat.set_shader_parameter("core_color", hull.drive_color)
	_plume_mat.set_shader_parameter("haze_color", hull.drive_haze_color)
	_plume_core_mat = _plume_mat.duplicate() as ShaderMaterial
	_plume_core_mat.set_shader_parameter("core_layer", 1.0)
	for n: Vector3 in hull.drive_nozzles:
		var pivot := Node3D.new()
		pivot.position = n
		pivot.rotation_degrees = Vector3(90, 0, 0)
		var throat := MeshInstance3D.new()
		throat.name = "Throat"
		throat.mesh = Fx.make_sphere_mesh()
		throat.material_override = Fx.glow_material(hull.drive_color.lerp(Color.WHITE, 0.35), 4.0)
		throat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(throat)
		var plume := MeshInstance3D.new()
		plume.name = "Plume"
		var cm := CylinderMesh.new()
		cm.bottom_radius = 2.0 * hull.drive_scale
		cm.top_radius = 6.0 * hull.drive_scale  # 7.5 until 2026-12-18 (user: more aggressive: tighter)
		cm.height = 1.0
		cm.radial_segments = 48  # 24 / 8 until 2026-12-18: smoother gradients and streaks
		cm.rings = 24
		cm.cap_top = false
		cm.cap_bottom = false
		plume.mesh = cm
		plume.material_override = _plume_mat
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(plume)
		# Inner hot core (2026-12-18, user: the plume looked flat): a narrower, shorter, brighter
		# cone inside the haze, so the plume has depth from every side.
		var core := MeshInstance3D.new()
		core.name = "Core"
		var ccm := CylinderMesh.new()
		ccm.bottom_radius = 1.1 * hull.drive_scale
		ccm.top_radius = 3.2 * hull.drive_scale
		ccm.height = 1.0
		ccm.radial_segments = 40
		ccm.rings = 16
		ccm.cap_top = false
		ccm.cap_bottom = false
		core.mesh = ccm
		core.material_override = _plume_core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(core)
		pivot.visible = false
		add_child(pivot)
		_plumes.append(pivot)
		sum += n
	if not hull.drive_nozzles.is_empty():
		_drive_light = OmniLight3D.new()
		_drive_light.light_color = hull.drive_color
		_drive_light.omni_range = 90.0 * hull.drive_scale
		_drive_light.position = sum / hull.drive_nozzles.size() + Vector3(0, 0, 8)
		_drive_light.light_energy = 0.0
		add_child(_drive_light)


func _update_visuals(dt: float) -> void:
	var target_k := clampf(maxf(drive_throttle, pulse_glow), 0.0, 1.0)
	if pulse_glow > 0.0:
		# A pulse: the plume flashes to full at once and dies in ~0.25 s.
		_plume_k = maxf(_plume_k, pulse_glow)
		pulse_glow = maxf(pulse_glow - dt / 0.25, 0.0)
	_plume_k = move_toward(_plume_k, target_k, dt / (0.12 if target_k > _plume_k else 0.45))
	var flicker := 1.0 + Fx.vrand_range(-0.05, 0.05)
	var pw := engine.plume_width if engine else 1.0
	var pl := engine.plume_length if engine else 1.0
	var tr := 1.9 * hull.drive_scale * pw * (0.6 + 0.4 * _plume_k) * flicker
	var plen := PLUME_LENGTH * hull.drive_scale * pl * (0.35 + 0.65 * _plume_k) * flicker
	if engine != null and engine.spool_time > 0.0:
		# Torch (2026-12-22, user): the plume grows and shrinks with the thrust its spool gives,
		# 0.5x long at the start of a burn to 1.5x at full spool (width with its square root).
		var f := engine_drive_mult()
		plen *= f
		tr *= sqrt(f)
	if overburn_left > 0.0:
		# Overburn: a longer, wider plume.
		plen *= 1.6
		tr *= 1.3
	# Cold drive after Overburn: the engine core goes dark until it can burn again.
	for c: MeshInstance3D in _drive_cores:
		c.visible = drive_cold_left <= 0.0
	if _plume_mat:
		_plume_mat.set_shader_parameter("intensity", _plume_k * flicker)
		_plume_core_mat.set_shader_parameter("intensity", _plume_k * flicker)
	for p in _plumes:
		p.visible = _plume_k > 0.01
		var throat := p.get_node("Throat") as MeshInstance3D
		throat.scale = Vector3(tr, tr * 0.35, tr)
		throat.position = Vector3(0, 0.3, 0)
		var plume := p.get_node("Plume") as MeshInstance3D
		plume.scale = Vector3(1, plen, 1)
		plume.position = Vector3(0, plen * 0.5, 0)
		var core := p.get_node("Core") as MeshInstance3D
		core.scale = Vector3(1, plen * CORE_LENGTH, 1)
		core.position = Vector3(0, plen * CORE_LENGTH * 0.5, 0)
	if _drive_light:
		_drive_light.light_energy = 6.0 * _plume_k * flicker
	_update_rcs(dt)
	# The see-through silhouette goes out with the ship (wreck chunks keep its parts' materials).
	if _xray and _xray_on != alive:
		_xray_on = alive
		_xray.set_shader_parameter("strength", XRAY_STRENGTH if alive else 0.0)
	# Radiators: a faint deep-red glow (purely visual; heat was removed 2026-12-08).
	var glow := 0.25
	for r: MeshInstance3D in _radiators:
		(r.material_override as StandardMaterial3D).emission_energy_multiplier = glow


# ------------------------------------------------------------------ missile cells

func _cells() -> Dictionary:
	for hp: Dictionary in hull.hardpoints:
		if hp.get("type", "") == "launcher":
			return hp
	return {"pos": Vector3(0, hull.half_extents.y, 0)}


## The way out of the cells, in the world.
func cells_axis() -> Vector3:
	return (global_basis * (_cells().get("axis", Vector3.UP) as Vector3)).normalized()


## Where the next missile leaves the ship, in the world: another cell each time, hopping about the block.
func next_cell() -> Vector3:
	var hp := _cells()
	var grid: Vector2i = hp.get("cells", Vector2i.ONE)
	var pitch: Vector2 = hp.get("pitch", Vector2.ZERO)
	var i := (_cell_n * 7 + _cell_n / 16 * 3) % (grid.x * grid.y)
	_cell_n += 1
	var off := Vector2(i % grid.x - (grid.x - 1) * 0.5, i / grid.x - (grid.y - 1) * 0.5) * pitch
	return global_transform * ((hp["pos"] as Vector3) + Vector3(off.x, 0, off.y))
