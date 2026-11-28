extends SceneTree
## From the repository root: godot --path "Pocket Borough" --script ../tools/bake_assets.gd
const Art = preload("res://assets/models/diorama_art.gd")
const Props = preload("res://assets/models/street_furniture.gd")
const City = preload("res://scripts/simulation/city.gd")

func _initialize() -> void:
	bake.call_deferred()

func tool_model(kind: String) -> ArrayMesh:
	var art := Art.new()
	match kind:
		"road","bridge","stop":
			var directions: Array[Vector2i] = [Vector2i.LEFT,Vector2i.RIGHT]
			art.route(directions,kind == "bridge")
			if kind == "bridge":
				for x in [-0.35,0.25]:
					art.box(x,-0.20,-0.25,0.10,0.29,0.50,Color("#8196a1"))
			elif kind == "stop":
				art.bus_stop()
				Props.bus_sign(art)
		"home": art.apartment(0)
		"shop": art.office()
		"airport": art.terminal()
		"zone_r","zone_c","zone_i":
			art.zoning(kind)
			art.at(Vector3.UP*0.09)
			match kind:
				"zone_r": art.apartment(1)
				"zone_c": art.storefront()
				"zone_i": art.civic("factory")
		"remove":
			art.box(-0.42,0.01,-0.27,0.73,0.16,0.54,Color("#465461"))
			art.box(-0.36,0.17,-0.24,0.63,0.18,0.48,Color("#f6b842"))
			art.box(-0.23,0.35,-0.19,0.29,0.23,0.38,Color("#3c6073"))
			art.box(-0.27,0.58,-0.23,0.37,0.055,0.46,Color("#e5a52e"))
			art.box(0.27,0.12,-0.05,0.19,0.09,0.10,Color("#ebaf38"))
			art.box(0.43,0.02,-0.34,0.07,0.30,0.68,Color("#b98a3d"))
		"district1","district2","unpaint":
			var color: Color = {"district1":Color("#a47cc6"),"district2":Color("#e39068"),"unpaint":Color("#95a8ad")}[kind]
			art.box(-0.48,0,-0.48,0.96,0.08,0.96,color)
			if kind == "unpaint":
				art.heading = PI/4
				art.box(-0.40,0.085,-0.05,0.80,0.027,0.10,Color.WHITE)
			else:
				art.box(-0.24,0.08,-0.14,0.05,0.72,0.05,Color("#2f4858"))
				art.box(-0.19,0.52,-0.14,0.44,0.25,0.05,color)
		_: art.civic(kind)
	return art.bake()

func bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The icon camera needs a graphics display.")
		quit(1)
		return
	for mode in ["walk","car","bus","air","truck","garbage"]:
		var model := Art.new()
		model.vehicle(mode)
		if ResourceSaver.save(model.bake(),"res://assets/models/vehicles/%s.res" % mode) != OK:
			quit(1)
			return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(96,96)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var actor := MeshInstance3D.new()
	var camera := Camera3D.new()
	viewport.add_child(actor)
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	for kind: String in City.PRICE:
		actor.mesh = tool_model(kind)
		var bounds := actor.mesh.get_aabb()
		var center := bounds.get_center()
		camera.position = center + Vector3(2.2,2.3,3.3)
		camera.look_at(center)
		var extent := Vector2.ZERO
		for i in 8:
			var corner: Vector3 = camera.basis.inverse()*(bounds.get_endpoint(i)-center)
			extent = extent.max(Vector2(corner.x,corner.y).abs())
		camera.size = extent[extent.max_axis_index()]*2.12
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image.get_used_rect().size.x < 12 or image.save_png("res://assets/ui/tools/%s.png" % kind) != OK:
			push_error("Failed to render %s" % kind)
			quit(1)
			return
	print("Baked %d tool icons and 6 transport meshes" % City.PRICE.size())
	quit()
