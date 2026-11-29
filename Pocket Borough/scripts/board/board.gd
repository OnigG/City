extends TextureRect

signal camera_changed

const City = preload("res://scripts/simulation/city.gd")
const Art = preload("res://assets/models/diorama_art.gd")
const StreetFurniture = preload("res://assets/models/street_furniture.gd")
const Activity = preload("res://scripts/board/activity.gd")
const Radar = preload("res://scripts/ui/traffic_radar.gd")
const Utility = preload("res://scripts/ui/utility_radar.gd")
const MAPS = [preload("res://assets/maps/terrain/terrain_0.png"), preload("res://assets/maps/terrain/terrain_1.png"), preload("res://assets/maps/terrain/terrain_2.png")]
const CENTER := Vector3(12, 0, 8)
const INITIAL_ANGLE := PI / 7.0
const FIT := 19.7
const INVALID := Vector2i(-1,-1)

var city: City
var scene := SubViewport.new()
var world := Node3D.new()
var camera := Camera3D.new()
var landscape := MeshInstance3D.new()
var terrain := MeshInstance3D.new()
var town := MeshInstance3D.new()
var greenery := MeshInstance3D.new()
var cover_material := ShaderMaterial.new()
var ground_details: Dictionary = {}
var ridge_faces: Dictionary = {}
var ridge_heights: Dictionary = {}
var preview := MeshInstance3D.new()
var activity := Activity.new()
var angle := INITIAL_ANGLE
var span := FIT
var focus := CENTER
var hovered := INVALID
var tool := "bridge"
var trees: Dictionary = {}
var planning_view := 1
var show_radar := false
var radar_layer := Radar.Layer.TRAFFIC
var traffic_overlay := MeshInstance3D.new()
var traffic_trace := MeshInstance3D.new()
var clock := 0.0

func _ready() -> void:
	size = Vector2(768,512)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.size = Vector2i(768,512)
	scene.own_world_3d = true
	scene.transparent_bg = true
	scene.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(scene)
	scene.add_child(world)
	for node in [camera, terrain, landscape, greenery, town, traffic_overlay, traffic_trace, activity, preview]:
		world.add_child(node)
	cover_material.shader = preload("res://assets/shaders/lot_cover.gdshader")
	greenery.material_override = cover_material
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	texture = scene.get_texture()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24,16)
	terrain.mesh = plane
	terrain.position = CENTER
	update_camera()

func update_camera() -> void:
	camera.size = span
	camera.position = focus + Vector3(sin(angle), 0.82, cos(angle)).normalized() * 45.0
	camera.look_at(focus)
	camera_changed.emit()

func focus_on(cell: Vector2i) -> void:
	focus.x = cell.x + 0.5
	focus.z = cell.y + 0.5
	update_camera()

func view_corners() -> PackedVector2Array:
	var corners := PackedVector2Array()
	for pixel in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		var point := ground_point(pixel)
		corners.append(Vector2(point.x, point.z))
	return corners

func orbit(radians: float) -> void:
	angle = fposmod(angle + radians, TAU)
	update_camera()

func reset_camera() -> void:
	angle = INITIAL_ANGLE
	span = 22.2 if city and city.region == 1 else FIT
	focus = CENTER + Vector3.UP * 0.85 if city and city.region == 1 else CENTER
	update_camera()

func ground_point(screen: Vector2) -> Vector3:
	var pixel := screen * Vector2(scene.size) / size
	var ray := camera.project_ray_normal(pixel)
	var eye := camera.project_ray_origin(pixel)
	return eye - ray * eye.y / ray.y

func pan(motion: Vector2) -> void:
	focus += ground_point(Vector2.ZERO) - ground_point(motion)
	constrain_focus()
	update_camera()

func constrain_focus() -> void:
	focus.x = clampf(focus.x,0.0,24.0)
	focus.z = clampf(focus.z,0.0,16.0)

func zoom_at(factor: float, screen: Vector2) -> void:
	var before := ground_point(screen)
	span = clampf(span * factor, 6.0, 24.0)
	update_camera()
	focus += before - ground_point(screen)
	constrain_focus()
	update_camera()

func cell_at(screen: Vector2) -> Vector2i:
	if not Rect2(Vector2.ZERO,size).has_point(screen):
		return INVALID
	var point := ground_point(screen)
	var cell := Vector2i(floori(point.x),floori(point.z))
	var picking_roofs := tool == "remove" if not show_radar else radar_layer != Radar.Layer.TRAFFIC
	if ridge_faces.is_empty() and not picking_roofs:
		return cell if City.BOUNDS.has_point(cell) else INVALID
	# Roofs and cliff tops can project over the lot behind them.
	var pixel := screen * Vector2(scene.size) / size
	var eye := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var nearest := eye.distance_to(point)
	var picked := cell
	for z in range(cell.y-6,cell.y+7):
		for x in range(cell.x-6,cell.x+7):
			var candidate := Vector2i(x,z)
			if ridge_faces.has(candidate):
				var faces: PackedVector3Array = ridge_faces[candidate]
				for i in range(0,faces.size(),3):
					var hit = Geometry3D.ray_intersects_triangle(eye,ray,faces[i],faces[i+1],faces[i+2])
					if hit != null and eye.distance_to(hit) < nearest:
						nearest = eye.distance_to(hit)
						picked = candidate
			elif picking_roofs and city.structures.get(city.lot_owner(candidate),"") in ["home","shop","housing","retail","factory","airport","power","water","school","clinic","depot"]:
				var owner := city.lot_owner(candidate)
				var area := city.lot_area(owner, "remove")
				var height := 1.14 if city.structures[owner] == "home" else 0.82
				# The open runway stays selectable as ground, while the terminal roof catches the picker.
				var bounds := AABB(Vector3(x+0.1,0,z+0.12),Vector3(0.8,height,0.76))
				if area.size != Vector2i.ONE:
					if candidate != owner:
						continue
					bounds = AABB(Vector3(area.position.x+0.55,0,area.position.y+0.30),Vector3(2.1,0.48,0.80))
					var tower := AABB(Vector3(area.position.x+2.19,0,area.position.y+0.31),Vector3(0.51,0.89,0.51))
					var tower_hit = tower.intersects_ray(eye,ray)
					if tower_hit != null and eye.distance_to(tower_hit) < nearest:
						nearest = eye.distance_to(tower_hit)
						picked = owner
				var hit = bounds.intersects_ray(eye,ray)
				if hit != null and eye.distance_to(hit) < nearest:
					nearest = eye.distance_to(hit)
					picked = candidate
	return picked if City.BOUNDS.has_point(picked) else INVALID

func set_city(value: City) -> void:
	city = value
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.albedo_texture = MAPS[city.region]
	terrain.material_override = material
	trees.clear()
	ground_details.clear()
	ridge_faces.clear()
	ridge_heights.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = city.map_seed
	var base := Art.new()
	# Layers are visible from every shore of the tabletop.
	base.box(0,-0.73,0,24,0.53,16,Color("#987958"))
	base.box(0,-0.47,0,24,0.09,16,Color("#b39365"))
	base.box(0,-0.22,0,24,0.18,16,Color("#c4a677"))
	base.box(0,-0.06,0,24,0.055,16,Color("#a2b77a"))
	for z in City.BOUNDS.size.y:
		for x in City.BOUNDS.size.x:
			var cell := Vector2i(x,z)
			var ground := city.ground(cell)
			base.at(Vector3(x+0.5,0,z+0.5))
			if ground == "^":
				add_cliff(base,cell)
			elif ground == ".":
				var cluster := sin(x*0.55+z*0.4)+cos(z*0.81-x*0.25)
				if rng.randf() < 0.10+maxf(cluster,0)*0.19:
					trees[cell] = [city.region == 1 or rng.randf() < 0.24, rng.randf_range(0.72,1.38),rng.randi_range(0,2)]
				elif rng.randf() < 0.24:
					ground_details[cell] = rng.randi_range(0,7)
			elif ground == "~" and (x*7+z*5) % 31 == 2 and city.ground(cell+Vector2i.LEFT) == ".":
				ground_details[cell] = -1
	landscape.mesh = base.bake()
	activity.set_city(city)
	rebuild_town()

# Neighboring cliff cells share corner heights, so the ridges form one continuous surface.
func ridge_corner(x: int, z: int) -> Vector3:
	var nearest := 4.0
	for dz in range(-3,3):
		for dx in range(-3,3):
			if city.ground(Vector2i(x+dx,z+dz)) == ".":
				nearest = minf(nearest,Vector2(dx+0.5,dz+0.5).length())
	var relief := 0.83 + 0.24*sin(x*0.71+z*0.39) + 0.15*cos(x*0.57-z*0.81)
	var h := maxf(0.015, (nearest-0.70)*relief)
	return Vector3(x,h,z)

func add_cliff(model: Art, cell: Vector2i) -> void:
	model.at(Vector3.ZERO)
	var corners := [ridge_corner(cell.x,cell.y),ridge_corner(cell.x,cell.y+1),
		ridge_corner(cell.x+1,cell.y+1),ridge_corner(cell.x+1,cell.y)]
	var middle := Vector3(cell.x+0.5,0,cell.y+0.5)
	for p: Vector3 in corners:
		middle.y += p.y * 0.25
	middle.y += 0.13 * absf(sin(cell.x*0.81 + cell.y))
	var faces := PackedVector3Array()
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i+1)%4]
		var normal := (b-a).cross(middle-a).normalized()
		var color := Color("#969d82") if normal.y > 0.85 else Color("#b4a28c")
		if middle.y > 2.4:
			color = Color("#d0c7aa") if normal.y > 0.77 else Color("#ac9c90")
		model.triangle(a,b,middle,color)
		faces.append_array(PackedVector3Array([a,b,middle]))
		if a.x == b.x and (a.x == 0 or a.x == 24) or a.z == b.z and (a.z == 0 or a.z == 16):
			model.quad(a,b,Vector3(b.x,0,b.z),Vector3(a.x,0,a.z),Color("#a38772"))
	ridge_faces[cell] = faces
	ridge_heights[cell] = middle.y

func draw_lot(art: Art, cell: Vector2i, kind: String, proposed := false) -> void:
	art.at(Vector3(cell.x+0.5,0,cell.y+0.5))
	match kind:
		"road","bridge","stop":
			var linked: Array[Vector2i] = []
			for step: Vector2i in City.STEPS:
				if city.structures.has(cell+step):
					linked.append(step)
			art.route(linked,kind == "bridge")
			var approaches := city.entrances(cell)
			if kind == "road" and approaches.size() >= 3:
				var directions: Array[Vector2i] = []
				for neighbor: Vector2i in approaches:
					directions.append(neighbor-cell)
				StreetFurniture.junction(art,directions)
			if kind == "stop":
				if Vector2i.UP in linked and Vector2i.LEFT not in linked:
					art.heading = PI/2
				art.bus_stop()
				StreetFurniture.bus_sign(art)
		"airport":
			var area := city.lot_area(cell, kind if proposed else "remove")
			if area.size == Vector2i.ONE:
				art.terminal()
			else:
				var center_x := area.position.x + area.size.x * 0.5
				art.at(Vector3(center_x,0,area.position.y+0.5))
				art.airfield(cell.x+0.5-center_x)
		"home","shop","housing","retail":
			# The front of each building faces its first connected street.
			var entrances := city.entrances(cell)
			if not entrances.is_empty():
				var door := entrances[0]-cell
				art.heading = atan2(door.x,door.y)
			if kind in City.Development.HOMES:
				art.apartment(cell.x % 2)
			elif kind == "retail":
				art.storefront()
			else:
				art.office()
		"zone_r","zone_c","zone_i":
			art.zoning(kind)
		"factory","power","water","park","school","clinic","depot":
			art.civic(kind)

func rebuild_town() -> void:
	var model := Art.new()
	for cell: Vector2i in trees:
		if city.structures.has(city.lot_owner(cell)):
			continue
		var data: Array = trees[cell]
		model.at(Vector3(cell.x+0.5,0,cell.y+0.5))
		model.box(-0.28,0.006,-0.18,0.69,0.006,0.55,Color("#99af73"))
		var scale: float = data[1]
		for step: Vector2i in City.STEPS:
			var neighbor := city.lot_owner(cell + step)
			if city.lot_rects.has(neighbor) and city.structures.get(neighbor) == "airport":
				scale *= 0.35
				break
		model.tree(data[0],scale,data[2])
	for cell: Vector2i in ground_details:
		if city.structures.has(city.lot_owner(cell)):
			continue
		model.at(Vector3(cell.x+0.5,0,cell.y+0.5),sin(cell.y)*0.6)
		if ground_details[cell] == -1:
			model.skiff()
		else:
			model.meadow(ground_details[cell])
	greenery.mesh = model.bake()
	model = Art.new()
	for cell: Vector2i in city.structures:
		draw_lot(model,cell,city.structures[cell])
	town.mesh = model.bake()
	update_transport()
	update_preview()

func update_transport() -> void:
	activity.reconnect()
	update_overlay()

func update_overlay() -> void:
	traffic_overlay.visible = show_radar or planning_view != 0
	if not traffic_overlay.visible or not city:
		return
	if show_radar and radar_layer != Radar.Layer.TRAFFIC:
		return
	var model := Art.new()
	for cell: Vector2i in city.structures:
		model.at(Vector3(cell.x+0.5,0,cell.y+0.5))
		if show_radar and city.is_route(cell):
			var level := int(city.density.get(cell,0))
			model.box(-0.24,0.14,-0.24,0.48,0.012,0.48,Radar.traffic_color(level, city.blocked.has(cell)))
		elif not show_radar and planning_view == 2 and city.is_route(cell):
			var spare: Vector2i = city.development.spare[city.development.grids[cell]]
			var tint := Color("#e5a141") if mini(spare.x,spare.y) == 0 else Color("#58cfb5")
			model.box(-0.20,0.14,-0.20,0.40,0.015,0.40,tint)
			if city.inlets.has(cell):
				model.box(-0.07,0.16,-0.07,0.14,0.13,0.14,Color.WHITE)
		elif not show_radar and planning_view == 1:
			var kind: String = city.structures[cell]
			if kind in ["housing","retail","factory"]:
				var tint: Color = {"housing":Color("#62be83"),"retail":Color("#5aa8d0"),"factory":Color("#e9b74c")}[kind]
				model.box(-0.47,0.084,-0.47,0.94,0.015,0.94,tint)
	if not show_radar and planning_view == 3:
		for cell: Vector2i in city.districts:
			model.at(Vector3(cell.x+0.5,0,cell.y+0.5))
			var tint := Color("#b291d1") if city.districts[cell] == 1 else Color("#ed9d7d")
			model.box(-0.46,0.092,-0.46,0.92,0.014,0.06,tint)
			model.box(-0.46,0.092,-0.46,0.06,0.014,0.92,tint)
	traffic_overlay.mesh = model.bake()

func draw_utility_overlay(selected: Vector2i) -> void:
	var model := Art.new()
	var network := Utility.network(city, selected)
	var cells := city.structures.keys()
	for inlet: Vector2i in city.inlets:
		if not city.structures.has(inlet):
			cells.append(inlet)
	for cell: Vector2i in cells:
		var tint := Utility.color(city, cell, radar_layer)
		if tint == Color.TRANSPARENT:
			continue
		if city.is_route(cell):
			model.at(Vector3(cell.x+0.5, 0, cell.y+0.5))
			var side := 0.62 if network != Utility.NONE and Utility.network(city, cell) == network else 0.46
			model.box(-side/2, 0.146, -side/2, side, 0.015, side, tint)
			if tint == Utility.SOURCE:
				model.box(-0.11, 0.16, -0.11, 0.22, 0.11, 0.22, tint)
		else:
			outline_utility_lot(model, city.lot_area(cell, "remove"), 0.12, tint)
	if City.BOUNDS.has_point(selected):
		outline_utility_lot(model, city.lot_area(selected, "remove"), 0.18, Radar.SELECTION_COLOR)
	traffic_overlay.mesh = model.bake()

func outline_utility_lot(model: Art, area: Rect2i, height: float, tint: Color) -> void:
	model.at(Vector3(area.position.x, 0, area.position.y))
	for x in [0.009, area.size.x - 0.059]:
		model.box(x, height, 0.01, 0.05, 0.019, area.size.y - 0.02, tint)
	for y in [0.009, area.size.y - 0.059]:
		model.box(0.01, height, y, area.size.x - 0.02, 0.019, 0.05, tint)

func draw_traffic_trace(selected: Vector2i, paths: Array[Dictionary]) -> void:
	traffic_trace.visible = show_radar and radar_layer == Radar.Layer.TRAFFIC and city.is_route(selected)
	if not traffic_trace.visible:
		traffic_trace.mesh = null
		return
	var model := Art.new()
	for service in paths:
		var path: Array = service.path
		for i in range(1, path.size()):
			var a: Vector2i = path[i - 1]
			var b: Vector2i = path[i]
			var shift := Vector2(b - a)
			var length := shift.length()
			model.at(Vector3(a.x + 0.5, 0, a.y + 0.5), atan2(shift.x, shift.y))
			model.box(-0.079, 0.178, -0.049, 0.158, 0.013, length + 0.098, Color("#213a4b"))
			model.box(-0.045, 0.191, -0.045, 0.09, 0.008, length + 0.09, Radar.TRACE_COLOR)
	model.at(Vector3(selected.x + 0.5, 0, selected.y + 0.5))
	for side in [-0.43, 0.38]:
		model.box(side, 0.205, -0.43, 0.05, 0.012, 0.86, Radar.SELECTION_COLOR)
		model.box(-0.43, 0.205, side, 0.86, 0.012, 0.05, Radar.SELECTION_COLOR)
	traffic_trace.mesh = model.bake()

func set_hover(cell: Vector2i, selected: String) -> void:
	if cell == hovered and tool == selected:
		return
	hovered = cell
	tool = selected
	update_preview()

func update_preview() -> void:
	cover_material.set_shader_parameter("clear_lot",Vector4.ZERO)
	preview.visible = not show_radar and City.BOUNDS.has_point(hovered)
	if not preview.visible or not city:
		return
	var model := Art.new()
	var valid := city.problem(hovered,tool).is_empty()
	var area := city.lot_area(hovered, tool)
	if valid and tool != "remove" and not City.DISTRICT_BRUSH.has(tool):
		cover_material.set_shader_parameter("clear_lot",Vector4(area.position.x,area.position.y,area.end.x,area.end.y))
		draw_lot(model,hovered,tool,true)
	var tint := Color("#fff195") if valid else Color("#e9695b")
	for row in range(area.position.y, area.end.y):
		for column in range(area.position.x, area.end.x):
			model.at(Vector3(column,0,row))
			var y := float(ridge_heights.get(Vector2i(column,row),0.0))+0.16
			if column == area.position.x:
				model.box(0.012,y,0,0.046,0.025,1,tint)
			if column == area.end.x-1:
				model.box(0.944,y,0,0.046,0.025,1,tint)
			if row == area.position.y:
				model.box(0,y,0.012,1,0.025,0.046,tint)
			if row == area.end.y-1:
				model.box(0,y,0.944,1,0.025,0.046,tint)
	preview.mesh = model.bake()
