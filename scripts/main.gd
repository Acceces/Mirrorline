extends Node
## Top-level flow: main menu -> skirmish setup <-> battle, and NEW GAME -> a run (docs/run.md):
## solar map (docs/map.md) -> duel -> reward -> map ... -> run end.
##
## Debug command-line flags (after `--`), see docs/debugging.md:
##   --autostart          launch the default skirmish immediately
##   --skirmish           open the skirmish setup instead of the main menu
##   --duel=SKILL:PERS    --autostart against one opponent (skill level and personality ids, or
##                        random; e.g. ace:brawler, veteran:random)
##   --replay-test        after the battle, replay it at full speed and report MATCH / MISMATCH
##   --joust              with --autopilot: the player flies high-speed passes (AI tuning test)
##   --swarm-every=SEC    with --autopilot: the player launches its swarm every SEC s (AI test)
##   --armour-thickness=N your armour thickness step, -2..2 (docs/modules.md)
##   --fight-log          write a fight log even with --autopilot (docs/fight_log.md)
##   --replay-speed=N     play a watched replay at a fixed speed N (performance tests)
##   --replay-file=PATH   watch a replay saved with a fight log (with --replay-test: check it at full speed)
##   --rewind-test        with --replay-test: then rewind to the middle snapshot and replay to
##                        the end again (both ends must MATCH; docs/replay.md "Rewind")
##   --autopilot          the player ship is flown by the AI (unattended tests)
##   --autopilot-pilot=ID with --autopilot: the pilot profile flying the player (default average;
##                        test_kiter holds 28-34 km, AI range tests)
##   --post=N             start with post-processing preset N (0 Baseline, 1 Jupiter; F2 cycles)
##   --gear=a,b,c,d       fit this gear in slot order (docs/abilities.md)
##   --engine=ID          fit this engine module (torch / vector / coldgas; docs/modules.md)
##   --modules=a,b        fit these modules (any group, e.g. vector,dc_patch; docs/modules.md)
##   --seed=N             fixed battle seed (with --fixed-fps: the same battle every run)
##   --flee               with --autopilot: the player burns away from its target (missile pursuit test)
##   --log                print a ship-state line every 2 s
##   --perf               print frame-time / draw-call stats every 2 s
##   --opponents=a:b,c:d  override the opponents for --autostart (skill:personality each)
##   --screenshot=PATH    save a PNG after --shot-delay seconds (default 5), then quit
##   --quit-after=SEC     quit after SEC seconds
##   --exit-on-end        quit when the battle ends
##   --show-help          open the controls drawer at battle start (UI checks)
##   --pause-at=SEC       pause the battle after SEC seconds (UI checks)
##   --cam-distance=M     start the battle camera this far out (zoom checks)
##   --sun-ahead          put the sun near the starting view direction (lens flare checks)
##   --loadout=hp:w,...   override hardpoint weapons for --autostart (e.g. dorsal:autocannon)
##   --pd=hp,...          switch point-defense mode on for these hardpoints (e.g. dorsal)
##   --sky=REGION[.MOON]  fight in low orbit there (docs/sky.md), e.g. saturn, earth.Moon; --sky-hours=H the run's clock
##   --run                start a run (docs/run.md) instead of the main menu; --seed sets its seed
##   --run-view=V         with --run: open system / a region id (jupiter) / reward / end (UI checks)
##   --run-act            with --run-view=REGION: press the panel's action (transfer there)
##   --run-autoplay       with --run --autopilot: play unattended through the map (next guarded place,
##                        first reward, leave each battle 1 s after it ends); quits when lost or after
##                        --run-fights=N wins (6)

var config: Dictionary = {}
var _current: Node
## The view actually in the tree (differs from _current while a transition is playing).
var _shown: Node
var _args: Dictionary = {}
var _shot_timer := -1.0
var _transition: ScreenTransition
## The run in progress (docs/run.md), or null.
var run: RunState


func _ready() -> void:
	_parse_args()
	var theme := UiStyle.theme()
	get_tree().root.theme = theme
	var tooltips := TooltipView.new()
	tooltips.setup(theme)
	add_child(tooltips)
	_transition = ScreenTransition.new()
	add_child(_transition)
	# The menu starts blank; --autostart uses a filled test configuration.
	config = SkirmishMenu.test_config() if (_args.has("autostart") or _args.has("duel")) else SkirmishMenu.default_config()
	if _args.has("seed"):
		config["seed"] = int(_args["seed"])
	if _args.has("post"):
		PostFx.index = clampi(int(_args["post"]), 0, PostFx.PRESETS.size() - 1)
	if _args.has("gear"):
		# --gear=a,b,c,d: the gear in slot order (open gear slots since 2026-12-23; --cells and
		# --boosters went with the categories).
		config["abilities"] = Array(String(_args["gear"]).split(","))
	if _args.has("engine"):
		config["modules"] = {"engine": [String(_args["engine"])]}
	if _args.has("modules"):
		var mods: Dictionary = config.get("modules", {})
		for mid: String in String(_args["modules"]).split(","):
			var md := GameDB.get_module(mid)
			if md:
				mods[md.group] = [mid]
			else:
				push_warning("Unknown module '%s'" % mid)
		config["modules"] = mods
	if _args.has("duel"):
		config["opponents"] = [_opponent_arg(String(_args["duel"]))]
		_args["autostart"] = ""
	if _args.has("opponents"):
		var list: Array = []
		for pair: String in String(_args["opponents"]).split(","):
			list.append(_opponent_arg(pair))
		config["opponents"] = list
	if _args.has("armour-thickness"):
		config["armour_thickness"] = clampi(int(_args["armour-thickness"]), -2, 2)
	if _args.has("loadout"):
		var lo: Dictionary = (config.get("loadout", {}) as Dictionary).duplicate()
		for pair: String in String(_args["loadout"]).split(","):
			var kv := pair.split(":")
			if kv.size() == 2:
				lo[kv[0]] = kv[1]
		config["loadout"] = lo
		config["pd_modes"] = SkirmishMenu.default_pd(GameDB.get_hull(String(config.get("hull", "harrow"))), lo)
	if _args.has("pd"):
		var pd: Dictionary = (config.get("pd_modes", {}) as Dictionary).duplicate()
		for hp: String in String(_args["pd"]).split(","):
			pd[hp] = true
		config["pd_modes"] = pd
	if _args.has("sky"):
		config["sky"] = SolarMap.location_sky(String(_args["sky"]), int(_args.get("seed", "7")), float(_args.get("sky-hours", "0")))
	if _args.has("screenshot"):
		_shot_timer = float(_args.get("shot-delay", "5"))
	if _args.has("quit-after"):
		get_tree().create_timer(float(_args["quit-after"])).timeout.connect(get_tree().quit)
	if _args.has("replay-file"):
		# A saved fight log replay (docs/fight_log.md); --replay-test checks it still matches.
		var data := FightLog.load_replay(String(_args["replay-file"]))
		if data == null:
			push_error("[Main] cannot read replay %s" % _args["replay-file"])
			get_tree().quit(1)
			return
		start_replay(data, _args.has("replay-test"))
	elif _args.has("run"):
		start_run()
	elif _args.has("autostart"):
		start_battle(config)
	elif _args.has("skirmish") or _args.has("loadout"):
		show_skirmish()
	else:
		show_main_menu()
	_transition.reveal()


func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			var img := get_viewport().get_texture().get_image()
			var path := String(_args["screenshot"])
			img.save_png(path)
			print("[Main] screenshot saved to ", path)
			get_tree().quit()


func show_main_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := MainMenu.new()
	m.skirmish_requested.connect(show_skirmish)
	m.new_game_requested.connect(start_run)
	_swap(m)


func show_skirmish() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := SkirmishMenu.new()
	m.config = config.duplicate(true)
	m.launch_requested.connect(start_battle)
	m.back_requested.connect(func(cfg: Dictionary) -> void:
		config = cfg
		show_main_menu())
	_swap(m)


func start_battle(cfg: Dictionary) -> void:
	if not cfg.get("run", false):
		config = cfg  # the skirmish setup keeps its own config; a run's fights don't touch it
	var b := Battle.new()
	b.name = "Battle"
	b.config = cfg
	b.debug_autopilot = _args.has("autopilot")
	b.debug_autopilot_pilot = String(_args.get("autopilot-pilot", "average"))
	b.debug_flee = _args.has("flee")
	b.debug_joust = _args.has("joust")
	b.debug_swarm_every = float(_args.get("swarm-every", "0"))
	b.debug_log = _args.has("log")
	b.debug_perf = _args.has("perf")
	b.debug_show_help = _args.has("show-help")
	b.debug_sun_ahead = _args.has("sun-ahead")
	b.debug_record_checks = _args.has("replay-test")
	b.debug_fight_log = _args.has("fight-log")
	b.finished.connect(_on_battle_finished)
	b.replay_requested.connect(func(d: ReplayData) -> void: start_replay(d))
	_swap(b)
	if _args.has("kill-at"):
		# Debug: destroy the player's target at T seconds (wreck / break-apart checks).
		get_tree().create_timer(float(_args["kill-at"])).timeout.connect(func() -> void:
			if is_instance_valid(b) and b.player.target and b.player.target.alive:
				b.player.target.take_damage(1e9, b.player.target.global_position))
	if _args.has("cam-distance"):
		b.camera.distance = clampf(float(_args["cam-distance"]), b.camera.min_distance, b.camera.max_distance)
	if _args.has("pause-at"):
		get_tree().create_timer(float(_args["pause-at"])).timeout.connect(func() -> void:
			if is_instance_valid(b):
				b.paused = true)


## Re-simulate a recorded battle (docs/replay.md). `check` = run it at full speed and quit with a
## MATCH / MISMATCH report (--replay-test).
func start_replay(data: ReplayData, check := false) -> void:
	var b := Battle.new()
	b.name = "Replay"
	b.replay = data
	b.replay_check = check
	b.debug_rewind_test = _args.has("rewind-test")
	b.debug_replay_speed = float(_args.get("replay-speed", "0"))
	b.debug_log = _args.has("log")
	b.debug_perf = _args.has("perf")
	b.finished.connect(_on_battle_finished)
	b.replay_requested.connect(func(d: ReplayData) -> void: start_replay(d))
	_swap(b)


func _on_battle_finished(result: String) -> void:
	print("[Main] battle finished: ", result)
	if run != null:
		_run_fight_over(_current as Battle)
		return
	show_skirmish()


# ------------------------------------------------------------------ run (docs/run.md)

func start_run() -> void:
	run = RunState.create(int(_args.get("seed", randi() % 1000000)))
	print("[Run] started, seed %d" % run.seed)
	var v := String(_args.get("run-view", ""))
	if v == "reward":
		run.integrity = 0.6
		run._roll_offers()
		show_run_reward()
	elif v == "end":
		run.outcome = "lost"
		show_run_end()
	else:
		show_map(true)
		if v != "" and v != "map":
			# system, a region id or region.body: open the map there (screenshots).
			(_current as MapView).open_at(v)
			if _args.has("run-act"):
				(_current as MapView).act()


## The solar map (docs/map.md). `intro`: open on the whole system and fly down to the flagship's region.
func show_map(intro := false) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := MapView.new()
	m.run = run
	m.intro = intro
	m.fight_requested.connect(_on_run_fight)
	m.leave_requested.connect(func() -> void:
		run = null
		show_main_menu())
	_swap(m)
	if _args.has("run-autoplay"):
		var t := Timer.new()
		t.wait_time = 0.25
		t.autostart = true
		t.timeout.connect(_autoplay_map.bind(m))
		m.add_child(t)


## --run-autoplay: goes for the next guarded place through MapView.act, repairing at the
## region's station when badly damaged and moving on to the next region once this one is cleared.
func _autoplay_map(m: MapView) -> void:
	if run == null or m != _current or m.busy():
		return
	if run.fights_won >= int(_args.get("run-fights", "6")):
		print("[Run] autoplay done: day %.1f, region %s, fights won %d" % [run.hours / 24.0, run.region, run.fights_won])
		get_tree().quit()
		return
	if not SolarMap.with_places and run.region == SolarMap.REGIONS[SolarMap.REGIONS.size() - 1]["id"]:
		# Nothing to fight over (docs/map.md): a tour from Earth to the last region instead.
		print("[Run] autoplay done: day %.1f, region %s, no places on the map" % [run.hours / 24.0, run.region])
		get_tree().quit()
		return
	var goal := ""
	for p: Dictionary in run.map.places[run.region]:
		if goal == "" and SolarMap.guarded(p):
			goal = p["id"]
	if run.integrity < 0.5:
		goal = run.map.arrival(run.region)
	if goal == "":
		var ids: Array = SolarMap.REGIONS.map(func(r: Dictionary) -> String: return r["id"])
		m.show_region(ids[(ids.find(run.region) + 1) % ids.size()])
		print("[Run] hour %d: transfer to %s, %s" % [run.hours, m._view, SolarMap.fmt_hours(run.hours_to_region(m._view))])
		m._layer = 1.0
	else:
		m.select(goal)
		print("[Run] hour %d: %s / %s, integrity %d%%" % [run.hours, run.region, run.map.place(run.region, goal)["name"], roundi(run.integrity * 100.0)])
	m.act()


func _on_run_fight() -> void:
	var cfg := run.begin_fight()
	start_battle(cfg)
	var b := _current as Battle
	# Watching the replay leaves the battle without `finished`: settle the fight first.
	b.replay_requested.connect(func(_d: ReplayData) -> void: _settle_run_fight(b), CONNECT_ONE_SHOT)
	if _args.has("run-autoplay"):
		var t := Timer.new()
		t.wait_time = 0.5
		t.autostart = true
		var cap := float(_args.get("max-time", "240"))
		t.timeout.connect(func() -> void:
			if b.result != "" and b.elapsed - b._end_time > 1.0 or b.elapsed > cap:
				t.stop()
				b.leave())
		b.add_child(t)


## Records the fight's result in the run (once).
func _settle_run_fight(b: Battle) -> void:
	if run == null or run.pending == "" or not is_instance_valid(b) or b.replay != null:
		return
	var left := b.player.integrity / b.player.hull.max_integrity if b.player.alive else 0.0
	run.finish_fight(b.result, left)
	print("[Run] fight %s, integrity %d%%, outcome '%s'" % [b.result, roundi(left * 100.0), run.outcome])


## A run's battle (or its replay) was left: settle it and go on.
func _run_fight_over(b: Battle) -> void:
	if b != null:
		_settle_run_fight(b)
	if run.outcome != "":
		show_run_end()
	elif not run.offers.is_empty():
		show_run_reward()
	else:
		show_map()


func show_run_reward() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := RewardView.new()
	v.run = run
	v.picked.connect(func(i: int) -> void:
		run.take_offer(i)
		show_map())
	_swap(v)
	if _args.has("run-autoplay"):
		print("[Run] offers: %s" % ", ".join(run.offers.map(func(o: Dictionary) -> String: return RewardView.offer_title(o))))
		get_tree().create_timer(0.5).timeout.connect(func() -> void: v.picked.emit(0))


func show_run_end() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := RunEndView.new()
	v.run = run
	v.done.connect(func() -> void:
		run = null
		show_main_menu())
	_swap(v)
	if _args.has("run-autoplay"):
		print("[Run] ended: %s, fights won %d, gear %s, modules %s" % [run.outcome, run.fights_won, str(run.ship["abilities"]), str(run.ship["modules"])])
		get_tree().create_timer(0.5).timeout.connect(get_tree().quit)


## Swaps the current view behind the full-screen tile transition. Robust to a new swap while
## one is still playing (a double click, Enter pressed twice): the transition keeps only the
## latest midpoint, so the midpoint removes whatever view is actually shown and adds the latest
## one; views superseded before they were shown are freed. (Before 2026-12-07 an overlapping
## swap left the main menu in the tree, drawn over the next battle.)
func _swap(n: Node) -> void:
	if _current != null and _current != _shown and not _current.is_inside_tree():
		_current.free()  # superseded before it was ever shown
	_current = n
	if _shown == null:
		add_child(n)
		_shown = n
		return
	Sfx.fade_scene()
	_transition.play(_apply_swap)


func _apply_swap() -> void:
	if _current == _shown or _current == null:
		return
	if is_instance_valid(_shown):
		_shown.queue_free()
	Sfx.claim_old_scene()
	add_child(_current)
	_shown = _current
	Sfx.scene_changed()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			continue
		var kv := a.substr(2).split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if _args.has("exit-on-end"):
		# Checked every frame by a tiny watcher so battles end the process in tests.
		var t := Timer.new()
		t.wait_time = 0.5
		t.autostart = true
		t.timeout.connect(func() -> void:
			if not _current is Battle:
				return
			var b := _current as Battle
			# --max-time=N (battle seconds) caps soak runs that stall into a standoff.
			if b.replay != null:
				return
			if _args.has("replay-test"):
				# Original battle done (or cut off): replay it and let the replay report.
				var cut := _args.has("max-time") and b.elapsed >= float(_args["max-time"])
				if (b.result != "" and b._recording_done) or cut:
					b._finish_recording()
					print("[Main] replay test: %d steps recorded, result %s" % [b.recording.dts.size(), b.recording.result])
					start_replay(b.recording, true)
				return
			if b.result == "" and _args.has("max-time") and b.elapsed >= float(_args["max-time"]):
				print("[Battle] stopped: max-time %ss reached" % _args["max-time"])
				b.print_summary()
				if b.fight_log:
					b.fight_log.save("none")
					b._finish_recording()
				get_tree().quit()
			elif b.result != "" and (b.fight_log == null or b._recording_done):
				get_tree().quit())
		add_child(t)


## "ace:brawler" -> {"skill": "ace", "personality": "brawler"} (a missing half is "random").
static func _opponent_arg(arg: String) -> Dictionary:
	var kv := arg.split(":")
	return {"skill": kv[0] if kv.size() > 0 and kv[0] != "" else "random",
		"personality": kv[1] if kv.size() > 1 and kv[1] != "" else "random"}
