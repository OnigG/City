extends Node3D

const City = preload("res://scripts/simulation/city.gd")
const SPEED := {"walk":0.75,"car":1.9,"bus":1.35,"air":2.8,"truck":1.15,"garbage":1.0}
const STOP_TIME := {"walk":0.0,"car":0.3,"bus":1.5,"air":2.0,"truck":1.8,"garbage":2.0}
const DISPLAY_SCALE := {"walk": Vector3.ONE * 0.57, "car": Vector3(1, 0.89, 1.15)}
const Art = preload("res://assets/models/diorama_art.gd")
var city: City
var travelers: Array[MeshInstance3D] = []
var trips: Array = []
const MESHES := {
	"walk":preload("res://assets/models/vehicles/walk.res"),
	"car":preload("res://assets/models/vehicles/car.res"),
	"bus":preload("res://assets/models/vehicles/bus.res"),
	"air":preload("res://assets/models/vehicles/air.res"),
	"truck":preload("res://assets/models/vehicles/truck.res"),
	"garbage":preload("res://assets/models/vehicles/garbage.res")
}
var signs: Array[Label3D] = []
var waves: Array[MeshInstance3D] = []

func set_city(value: City) -> void:
	city = value
	for wave in waves:
		wave.queue_free()
	waves.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = city.map_seed
	for group in 4:
		var ripples := Art.new()
		for z in City.BOUNDS.size.y:
			for x in City.BOUNDS.size.x:
				if city.ground(Vector2i(x,z)) == "~" and rng.randf() < 0.12:
					ripples.at(Vector3(x+0.5,0,z+0.5))
					ripples.box(-0.18,0.015,-0.02,0.32,0.008,0.045,Color("#a9dad0"))
					ripples.box(0.04,0.015,0.05,0.15,0.008,0.045,Color("#c1e4ce"))
		var wave := MeshInstance3D.new()
		wave.mesh = ripples.bake()
		waves.append(wave)
		add_child(wave)

func reconnect() -> void:
	for person in travelers:
		person.queue_free()
	for sign_node in signs:
		sign_node.queue_free()
	travelers.clear()
	trips.clear()
	signs.clear()
	for service: Dictionary in city.services:
		var lengths := PackedFloat32Array([0.0])
		for i in range(1,service.path.size()):
			var distance := Vector2(service.path[i-1]).distance_to(Vector2(service.path[i]))
			lengths.append(lengths[-1]+distance)
		var count := int(service.passengers) if service.mode == "walk" else int(service.vehicles)
		for vehicle_id in count:
			var actor := MeshInstance3D.new()
			actor.mesh = MESHES[service.mode]
			actor.scale = DISPLAY_SCALE.get(service.mode, Vector3.ONE)
			travelers.append(actor)
			trips.append({"service":service,"lengths":lengths,"phase":float(vehicle_id)/count + float(hash(service.path)%101)/101.0})
			add_child(actor)
	for home: Vector2i in city.structures:
		if city.development.problems.has(home) or (city.structures[home] in City.Development.HOMES and not city.routes.has(home)):
			var marker := Label3D.new()
			marker.text = "!"
			marker.font_size = 48
			marker.pixel_size = 0.009
			marker.outline_size = 12
			marker.modulate = Color("#ffda82")
			marker.outline_modulate = Color("#795041")
			marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			marker.position = Vector3(home.x+0.5,1.42,home.y+0.5)
			signs.append(marker)
			add_child(marker)

func animate(clock: float) -> void:
	for i in travelers.size():
		var trip: Dictionary = trips[i]
		var service: Dictionary = trip.service
		var path: Array = service.path
		var lengths: PackedFloat32Array = trip.lengths
		var speed: float = SPEED[service.mode]
		var total := float(lengths[-1])
		var half_cycle: float = total/speed + STOP_TIME[service.mode]
		var cycle := fposmod(clock + half_cycle*trip.phase,half_cycle*2.0)
		var outbound := cycle < half_cycle
		var distance := minf(total,fmod(cycle,half_cycle)*speed)
		if not outbound:
			distance = total-distance
		var segment := clampi(lengths.bsearch(distance)-1,0,path.size()-2)
		var u := (distance-lengths[segment])/(lengths[segment+1]-lengths[segment])
		var start: Vector2i = path[segment]
		var finish: Vector2i = path[segment+1]
		var a := Vector2(start)
		var b := Vector2(finish)
		if service.mode == "air":
			a = takeoff_point(start)
			b = takeoff_point(finish)
		var direction := a.direction_to(b) * (1.0 if outbound else -1.0)
		var offset := lerpf(lane_offset(start, service.mode),lane_offset(finish, service.mode),u)
		var pos := a.lerp(b,u) + direction.orthogonal()*offset
		var height := lerpf(deck_height(start, service.mode),deck_height(finish, service.mode),u)
		if service.mode == "air":
			height = lerpf(runway_height(start),runway_height(finish),u)
			height += sin(PI*distance/total)*minf(3.4,total*0.32)
		travelers[i].position = Vector3(pos.x+0.5,height,pos.y+0.5)
		travelers[i].rotation.y = atan2(direction.x,direction.y)
	for i in waves.size():
		var phase := clock*0.77+i*1.63
		waves[i].position.x = sin(phase)*0.16
		waves[i].visible = cos(phase) > -0.4

func lane_offset(cell: Vector2i, mode: String) -> float:
	if mode == "air" or not city.is_route(cell):
		return 0.0
	if mode == "walk":
		return 0.38 if city.structures[cell] == "bridge" else 0.405
	return 0.16

func deck_height(cell: Vector2i, mode: String) -> float:
	if city.structures.get(cell) == "bridge":
		return 0.10 if mode == "walk" else 0.112
	if city.is_route(cell):
		return 0.035 if mode == "walk" else 0.049
	return 0.09

func takeoff_point(cell: Vector2i) -> Vector2:
	var area := city.lot_area(cell, "remove")
	if area.size == Vector2i.ONE:
		return Vector2(cell)
	return Vector2(area.position) + Vector2(1, 0.965)

func runway_height(cell: Vector2i) -> float:
	return 0.09 if city.lot_rects.has(cell) else 0.25
