class_name ShaderWarmth
extends Node
## Has the driver compile the large shaders of worlds in the background, from the main menu on. The first time one is
## drawn on a computer (and after every change to it) compiling takes seconds, and the game stood still for that long
## when the flagship's screen or the map opened (2026-12-26, user). Godot compiles the 3D shaders of meshes in the tree on
## threads of its own, hidden or not, so hidden ones are enough; canvas shaders only when drawn.

const SHADERS := ["res://shaders/sky_world.gdshader", "res://shaders/map_region.gdshader", "res://shaders/sky_sol.gdshader", "res://shaders/map_sol.gdshader", "res://shaders/sky_veil.gdshader"]


func _ready() -> void:
	# Tiny viewports of the two kinds they are drawn in (smoothed edges and not): Godot looks at new meshes only
	# when it draws a 3D scene, and compiles for the kinds of viewports there are.
	var ports: Array[SubViewport] = []
	for msaa: Viewport.MSAA in [Viewport.MSAA_4X, Viewport.MSAA_DISABLED]:
		var v := MapView.world_port()
		v.size = Vector2i(16, 16)
		v.msaa_3d = msaa
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(v)
		ports.append(v)
	for path: String in SHADERS:
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		var quad := MapView.screen_quad(mat)
		if path.contains("/sky_"):
			quad.mesh = LocationSky._patch(Vector3.FORWARD, 0.5)  # what a mesh is made of is part of what is compiled
		quad.visible = false
		ports[0].add_child(quad)
	# The flagship and a combat ship, for their lit materials, which take as long.
	FlagshipModel.ready_made = FlagshipModel.assemble()
	var craft := ShipModelBuilder.build(GameDB.get_hull("harrow"), 0)
	# And one of everything the map draws.
	var rng := RandomNumberGenerator.new()
	var things: Array[Node3D] = [FlagshipModel.ready_made, craft, MapModels.body(0, Color.WHITE, Color.WHITE, 1.0, 0.0), MapModels.sun(1.0),
		MapModels.flakes(2, 1.0, 2.0, 0.1, Vector2.ONE, Color.WHITE, rng), MapModels.debris_ring(2, 1.0, Vector2.ONE, "warm"), MapModels.rocks(40, 2.0, 1.0, rng),
		MapModels.haze(null, 1.0, 1.0, 1.0, Color.WHITE, Color.WHITE, 0.0, ""), MapModels.orbit(1.0, Color.WHITE), MapModels.glow(1.0, Color.WHITE), MapModels.rings(1.0)]
	for model in things:
		model.visible = false
		ports[0].add_child(model)
	# A light with shadows changes what every shader is compiled for, so it has to be there from the start.
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	ports[0].add_child(sun)
	await get_tree().create_timer(1.0).timeout
	for v in ports:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
