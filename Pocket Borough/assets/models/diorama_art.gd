extends RefCounted
## Flat palette geometry shared by the city and its placement preview.
## Coordinates use one world unit per lot, with +Z pointing down the map.

var surface := SurfaceTool.new()
var origin := Vector3.ZERO
var heading := 0.0
var has_faces := false
var daylight := Vector3(-0.55, 0.92, -0.28).normalized()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func at(point: Vector3, turn := 0.0) -> void:
	origin = point
	heading = turn

func vertex(point: Vector3, tint: Color) -> void:
	surface.set_color(tint)
	surface.add_vertex(origin + point.rotated(Vector3.UP, heading))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized().rotated(Vector3.UP, heading)
	var light := 0.81 + 0.23 * normal.dot(daylight)
	var tint := Color(color.r * light, color.g * light, color.b * light, 1)
	for p: Vector3 in [a,b,c,a,c,d]:
		vertex(p, tint)
	has_faces = true

func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	var light := 0.76 + 0.30 * normal.dot(daylight)
	var tint := Color(color.r*light,color.g*light,color.b*light,1)
	for p: Vector3 in [a,b,c]:
		vertex(p,tint)
	has_faces = true

func box(x: float, y: float, z: float, w: float, h: float, d: float, color: Color) -> void:
	var a := Vector3(x,y,z)
	var b := a + Vector3(w,0,0)
	var c := b + Vector3(0,0,d)
	var e := a + Vector3(0,0,d)
	var up := Vector3.UP * h
	quad(a+up,e+up,c+up,b+up,color)
	quad(a,a+up,b+up,b,color)
	quad(b,b+up,c+up,c,color)
	quad(c,c+up,e+up,e,color)
	quad(e,e+up,a+up,a,color)

func bake() -> ArrayMesh:
	if not has_faces:
		return null
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	return surface.commit()

func apartment(variant: int) -> void:
	var facade := Color("#e8dbca") if variant == 0 else Color("#c5d7da")
	box(-0.44,0.02,-0.40,0.88,0.09,0.82,Color("#aab7ba"))
	box(-0.33,0.11,-0.30,0.66,0.96,0.60,facade)
	for floor_id in 3:
		var y := 0.24+floor_id*0.28
		box(-0.28,y,0.30,0.55,0.15,0.018,Color("#3c667b"))
		box(-0.34,y-0.04,0.27,0.68,0.045,0.13,Color("#f6efe0"))
		box(-0.336,y,-0.22,0.012,0.15,0.42,Color("#578495"))
	box(-0.35,1.07,-0.32,0.70,0.06,0.64,Color("#596b74"))
	box(0.02,1.13,-0.22,0.22,0.10,0.21,Color("#a8b9bd"))

func office() -> void:
	box(-0.44,0.02,-0.42,0.88,0.09,0.84,Color("#9aa9b0"))
	box(-0.37,0.11,-0.34,0.74,0.69,0.66,Color("#317c92"))
	for y in [0.30,0.55,0.80]:
		box(-0.39,y,-0.36,0.78,0.055,0.70,Color("#cbdadd"))
	for x in [-0.22,0.04,0.26]:
		box(x,0.12,0.318,0.028,0.68,0.015,Color("#adc8cb"))
	box(-0.42,0.31,0.32,0.84,0.08,0.14,Color("#ff9b40"))
	box(-0.18,0.855,-0.2,0.32,0.10,0.24,Color("#768b96"))

func bus_stop() -> void:
	for x in [-0.27,0.27]:
		box(x,0.10,-0.42,0.035,0.39,0.035,Color("#243f56"))
	box(-0.32,0.48,-0.48,0.66,0.05,0.27,Color("#ffc14f"))
	box(-0.22,0.21,-0.42,0.48,0.06,0.13,Color("#537e89"))

func terminal() -> void:
	box(-0.49,0.02,-0.46,0.98,0.06,0.92,Color("#445566"))
	for x in [-0.36,-0.10,0.16,0.36]:
		box(x,0.081,0.22,0.10,0.012,0.023,Color.WHITE)
	box(-0.43,0.08,-0.38,0.55,0.30,0.45,Color("#438fa6"))
	box(-0.47,0.38,-0.41,0.64,0.06,0.52,Color("#e6eff3"))
	box(0.23,0.08,-0.34,0.13,0.53,0.13,Color("#d7ded8"))
	box(0.15,0.61,-0.42,0.29,0.16,0.29,Color("#2b607c"))
	box(0.13,0.77,-0.44,0.33,0.04,0.33,Color("#fa8456"))

func airfield(gate_x: float) -> void:
	var apron := Color("#aab8bc")
	var cream := Color("#fff0d6")
	var coral := Color("#ed9e8c")
	var glass := Color("#589397")
	var navy := Color("#526274")
	box(-1.48,0.012,-0.48,2.96,0.036,1.96,Color("#9cbb82"))
	box(-1.37,0.048,-0.40,2.74,0.035,0.91,apron)
	box(-1.38,0.048,0.66,2.76,0.042,0.61,navy)
	box(0.30,0.05,0.42,0.26,0.039,0.50,navy)
	for x in [-0.87,-0.45,-0.03,0.39,0.81]:
		box(x,0.091,0.951,0.20,0.008,0.027,cream)
	for x in [-1.25,1.04]:
		for mark in 4:
			box(x,0.091,0.744+mark*0.11,0.20,0.008,0.039,cream)
	for x in [-1.29,-0.84,-0.39,0.06,0.51,0.96,1.31]:
		for z in [0.61,1.30]:
			box(x,0.076,z,0.038,0.050,0.038,Color("#69dcd1"))
	# The terminal faces the street and its path meets the actual entrance tile.
	box(gate_x-0.13,0.084,-0.49,0.26,0.020,0.33,cream)
	box(-0.81,0.082,-0.25,1.60,0.029,0.14,cream)
	box(-0.84,0.083,-0.15,1.40,0.31,0.60,cream)
	box(-0.80,0.18,-0.162,1.32,0.16,0.026,glass)
	for x in [-0.69,-0.40,-0.11,0.18,0.47]:
		box(x,0.15,-0.177,0.035,0.20,0.045,cream)
	box(-0.90,0.376,-0.21,1.52,0.070,0.73,coral)
	box(-0.83,0.446,-0.14,1.38,0.045,0.59,coral.lightened(0.18))
	box(0.82,0.081,-0.06,0.25,0.51,0.25,cream)
	box(0.74,0.56,-0.14,0.41,0.18,0.41,glass)
	box(0.69,0.72,-0.19,0.51,0.048,0.51,coral)
	box(0.75,0.768,-0.13,0.39,0.045,0.39,coral.lightened(0.18))
	box(0.92,0.81,0.02,0.052,0.075,0.052,cream)
	box(-1.24,0.086,-0.18,0.26,0.09,0.26,Color("#72a772"))
	box(-1.18,0.176,-0.12,0.12,0.055,0.12,Color("#f4cda0"))

func vehicle(mode: String) -> void:
	if mode == "air":
		box(-0.075,0,-0.39,0.15,0.15,0.78,Color("#faf9ed"))
		for sign_x in [-1,1]:
			triangle(Vector3(0,0.08,0.23),Vector3(sign_x*0.55,0.08,-0.13),Vector3(0,0.08,-0.12),Color("#d2e9f2"))
			triangle(Vector3(0,0.08,-0.19),Vector3(sign_x*0.24,0.08,-0.37),Vector3(0,0.08,-0.36),Color("#ef774c"))
		triangle(Vector3(0,0.11,-0.18),Vector3(0,0.35,-0.37),Vector3(0,0.10,-0.39),Color("#f07848"))
		box(-0.055,0.15,0.18,0.11,0.025,0.10,Color("#2b526e"))
	elif mode == "walk":
		box(-0.045,0,-0.04,0.09,0.12,0.08,Color("#344456"))
		box(-0.075,0.12,-0.05,0.15,0.13,0.10,Color("#ec9066"))
		box(-0.05,0.25,-0.045,0.1,0.10,0.09,Color("#eac39d"))
	else:
		var bus := mode == "bus"
		var length := 0.69 if bus or mode in ["truck","garbage"] else 0.44
		var paint := Color("#ffad35") if bus else Color("#ed6654")
		if mode in ["truck","garbage"]:
			paint = Color("#f3e8ce")
			box(-0.14,0.17,-0.36,0.28,0.23,0.46,Color("#517f8e") if mode == "truck" else Color("#658948"))
		box(-0.125,0.038,-length/2,0.25,0.13,length,paint)
		box(-0.112,0.168,-length*0.39,0.224,0.12,length*0.77,Color("#244859"))
		box(-0.115,0.288,-length*0.38,0.23,0.028,length*0.75,paint if bus else Color("#e7edef"))
		for x in [-0.133,0.10]:
			for z in [-length*0.34,length*0.22]:
				box(x,0,z,0.033,0.088,0.088,Color("#24303d"))
		for x in [-0.105,0.065]:
			box(x,0.10,length/2,0.04,0.04,0.01,Color("#fcf4ca"))

func meadow(variant: int) -> void:
	if variant % 4 == 0:
		box(-0.21,0.008,0.03,0.24,0.09,0.15,Color("#93a18a"))
		box(-0.17,0.09,0.04,0.17,0.04,0.10,Color("#bec6a8"))
		box(0.07,0.008,-0.09,0.12,0.07,0.1,Color("#a8b19c"))
	else:
		for i in 5:
			var x := sin(i*3.7+variant)*0.23
			var z := cos(i*8.1+variant)*0.26
			var h := 0.10 + 0.06 * (i % 3)
			box(x,0,z,0.055,h,0.045,Color("#87a366"))
			if i % 2 == 0:
				box(x-0.012,h,z-0.01,0.08,0.045,0.065,Color("#ffe29c") if variant%2 else Color("#eeb696"))

func skiff() -> void:
	var hull := Color("#946849")
	box(-0.12,0.02,-0.35,0.24,0.095,0.66,hull)
	for side in [-0.13,0.09]:
		box(side,0.10,-0.29,0.04,0.085,0.54,Color("#f0bd7e"))
	for z in [-0.39,0.30]:
		box(-0.085,0.064,z,0.17,0.085,0.09,hull)
	for z in [-0.16,0.13]:
		box(-0.11,0.14,z,0.22,0.035,0.08,Color("#deb684"))

func tree(pine: bool, s: float, variant: int) -> void:
	var bark := Color("#896a51")
	box(-0.085*s,0,-0.085*s,0.17*s,0.54*s,0.17*s,bark)
	var leaves := Color("#41796c") if pine else [Color("#69a36e"),Color("#78a068"),Color("#91ab66")][variant % 3] as Color
	for layer in 3:
		var width := ([0.65,0.48,0.27] if pine else [0.48,0.74,0.49])[layer] as float
		var y := 0.36 + layer * (0.28 if pine else 0.19)
		box(-width*s/2,y*s,-width*s/2,width*s,0.34*s,width*s,leaves.lightened(layer*0.075))
	if not pine:
		box(-0.38*s,0.67*s,-0.18*s,0.19*s,0.18*s,0.27*s,leaves.lightened(0.11))

func route(steps: Array[Vector2i], bridge: bool) -> void:
	var rim := Color("#879ba9") if bridge else Color("#b8bfc0")
	var deck := Color("#515e69")
	var level := 0.085 if bridge else 0.022
	for layer in 2:
		var width := (0.80 if bridge else 0.92) if layer == 0 else 0.70
		var color := rim if layer == 0 else deck
		var h := level + layer*0.014
		box(-width/2,h,-width/2,width,0.012,width,color)
		for step in steps:
			var sx := minf(0,step.x*0.5)
			var sz := minf(0,step.y*0.5)
			if step.x != 0:
				box(sx,h,-width/2,0.5,0.012,width,color)
			else:
				box(-width/2,h,sz,width,0.012,0.5,color)
	for step in steps:
		box(step.x*0.32-0.022,level+0.031,step.y*0.32-0.022,0.12 if step.x else 0.035,0.008,0.12 if step.y else 0.035,Color("#f6db99"))
	if bridge:
		# Only close unused edges. Junctions stay open in every connected direction.
		for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if side in steps:
				continue
			var along_x: bool = side.y != 0
			var x: float = side.x * 0.4
			var z: float = side.y * 0.4
			var length := 1.0 if steps.size() <= 2 else 0.56
			var w := length if along_x else 0.045
			var d := 0.045 if along_x else length
			box(x-w/2,0.24,z-d/2,w,0.045,d,Color("#c6dbe0"))
			for offset in [-0.22,0.22]:
				box(x-0.03+(offset if along_x else 0.0),0.036,z-0.03+(0.0 if along_x else offset),0.06,0.24,0.06,rim)

func zoning(kind: String) -> void:
	var color: Color = {"zone_r":Color("#62be83"),"zone_c":Color("#5aa8d0"),"zone_i":Color("#e9b74c")}[kind]
	box(-0.48,0.018,-0.48,0.96,0.025,0.96,color)
	for x in [-0.43,0.39]:
		box(x,0.05,-0.43,0.035,0.012,0.86,color.lightened(0.48))
	for z in [-0.43,0.39]:
		box(-0.43,0.05,z,0.86,0.012,0.035,color.lightened(0.48))

func storefront() -> void:
	box(-0.41,0.03,-0.31,0.82,0.47,0.68,Color("#5c8fa7"))
	box(-0.43,0.48,-0.36,0.86,0.08,0.76,Color("#e8eff2"))
	for i in 6:
		box(-0.42+i*0.14,0.33,0.32,0.14,0.075,0.15,Color("#e66c56") if i%2==0 else Color("#faf0cf"))

func civic(kind: String) -> void:
	box(-0.46,0.014,-0.44,0.92,0.052,0.88,Color("#afbbad") if kind == "park" else Color("#abb7ba"))
	match kind:
		"park":
			box(-0.39,0.073,-0.38,0.78,0.02,0.76,Color("#8bb965"))
			box(-0.42,0.099,0.11,0.84,0.015,0.14,Color("#e9ce9c"))
			box(-0.28,0.11,-0.23,0.08,0.35,0.08,Color("#806242"))
			box(-0.43,0.41,-0.37,0.39,0.30,0.36,Color("#4b996a"))
			box(0.12,0.19,-0.04,0.24,0.05,0.10,Color("#ad7845"))
		"water":
			for x in [-0.21,0.15]:
				for z in [-0.20,0.14]:
					box(x,0.07,z,0.06,0.52,0.06,Color("#708599"))
			box(-0.33,0.56,-0.30,0.66,0.35,0.60,Color("#619fbd"))
			box(-0.36,0.91,-0.33,0.72,0.05,0.66,Color("#d6eced"))
		"factory","power":
			box(-0.4,0.07,-0.35,0.79,0.37,0.69,Color("#ac8065"))
			box(-0.42,0.44,-0.37,0.83,0.07,0.73,Color("#e4d5ae"))
			for x in [-0.30,-0.03]:
				box(x,0.51,-0.26,0.13,0.42,0.13,Color("#986c56"))
				box(x,0.85,-0.26,0.13,0.05,0.13,Color("#f3ede1"))
			if kind == "power":
				for x in [-0.28,0.04]:
					box(x,0.52,0.04,0.25,0.09,0.27,Color("#395878"))
			else:
				box(0.1,0.10,0.32,0.22,0.2,0.04,Color("#536374"))
		"depot":
			box(-0.41,0.07,-0.34,0.82,0.34,0.66,Color("#698263"))
			box(-0.44,0.41,-0.37,0.88,0.055,0.72,Color("#cedeac"))
			for x in [-0.31,0.04]:
				box(x,0.08,0.323,0.26,0.24,0.025,Color("#3d514c"))
		"school","clinic":
			var tint := Color("#c28b57") if kind == "school" else Color("#e6e7df")
			box(-0.39,0.07,-0.32,0.78,0.56,0.64,tint)
			box(-0.41,0.63,-0.34,0.82,0.07,0.68,Color("#547f85"))
			for x in [-0.31,-0.12,0.10]:
				box(x,0.34,0.321,0.12,0.15,0.02,Color("#35637c"))
			if kind == "clinic":
				box(-0.055,0.71,-0.20,0.11,0.02,0.40,Color("#d96953"))
				box(-0.20,0.71,-0.055,0.40,0.02,0.11,Color("#d96953"))
			else:
				box(0.27,0.70,-0.1,0.025,0.34,0.025,Color("#526477"))
				box(0.28,0.93,-0.10,0.16,0.11,0.025,Color("#f2bb56"))
