extends AStar2D
## Each street has separate pedestrian, private-car and bus vertices.
## Terminal vertices join the air network only through a street entrance.
const WALK := 0
const CAR := 1
const BUS := 2
const AIR := 3
const ARRIVAL := 4
const BUILDING := 5
const AREA := 384
const WIDTH := 24
const MODE := ["walk", "car", "bus", "air"]
var costs := {}

static func vertex(cell: Vector2i, layer: int) -> int:
	return layer * AREA + cell.y * WIDTH + cell.x

static func cell_of(id: int) -> Vector2i:
	var index := id % AREA
	return Vector2i(index % WIDTH, floori(float(index) / WIDTH))

func point(cell: Vector2i, layer: int) -> int:
	var id := vertex(cell, layer)
	add_point(id, Vector2(cell))
	return id

func edge(a: int, b: int, cost: float, both := false) -> void:
	connect_points(a, b, both)
	costs[Vector2i(a,b)] = cost
	if both:
		costs[Vector2i(b,a)] = cost

func _compute_cost(a: int, b: int) -> float:
	return costs[Vector2i(a,b)]

func _estimate_cost(_a: int, _b: int) -> float:
	# Transfers have fixed costs and flights skip cells. Zero is admissible for every mode.
	return 0.0

func build(city) -> void:
	var airports: Array[Vector2i] = []
	for cell: Vector2i in city.structures:
		var kind: String = city.structures[cell]
		if city.is_route(cell):
			for layer in [WALK, CAR, BUS]:
				point(cell, layer)
		elif kind == "airport":
			if not city.development.problems.has(cell):
				airports.append(cell)
				point(cell, AIR)
				point(cell, ARRIVAL)
		else:
			point(cell, BUILDING)
	for cell: Vector2i in city.structures:
		var kind: String = city.structures[cell]
		var street := vertex(cell, WALK)
		var building := vertex(cell, BUILDING)
		for near: Vector2i in city.entrances(cell):
			if city.is_route(cell):
				edge(street, vertex(near,WALK), 2.2)
				if not city.blocked.has(near) and not city.blocked.has(cell):
					edge(vertex(cell,CAR), vertex(near,CAR), city.car_cost(near))
					edge(vertex(cell,BUS), vertex(near,BUS), 0.62)
			elif kind in city.Development.HOMES:
				edge(building, vertex(near,WALK), 1.0)
				if not city.blocked.has(near):
					edge(building, vertex(near,CAR), 3.0)
			elif kind in city.Development.EMPLOYERS:
				edge(vertex(near,WALK), building, 1.0)
				if not city.blocked.has(near):
					edge(vertex(near,CAR), building, 1.0)
			elif kind == "airport" and not city.development.problems.has(cell):
				edge(vertex(near,WALK), vertex(cell,AIR), 3.0)
				edge(vertex(cell,ARRIVAL), vertex(near,WALK), 3.0)
		if kind == "stop":
			edge(street, vertex(cell,BUS), 1.25)
			edge(vertex(cell,BUS), street, 0.25)
	for i in airports.size():
		for j in range(i+1, airports.size()):
			var distance := Vector2(airports[i]).distance_to(Vector2(airports[j]))
			var cost := 2.0 + distance * 0.28
			edge(vertex(airports[i],AIR), vertex(airports[j],ARRIVAL), cost)
			edge(vertex(airports[j],AIR), vertex(airports[i],ARRIVAL), cost)

func itinerary(home: Vector2i, job: Vector2i) -> Dictionary:
	var ids := get_id_path(vertex(home,BUILDING), vertex(job,BUILDING))
	if ids.is_empty():
		return {}
	var cells: Array[Vector2i] = [home]
	var modes: Array[String] = []
	for i in range(1, ids.size()):
		var cell := cell_of(ids[i])
		if cell == cells.back():
			continue
		var layer := floori(float(ids[i]) / AREA)
		var previous := floori(float(ids[i-1]) / AREA)
		var mode := "walk"
		if previous == AIR and layer == ARRIVAL:
			mode = "air"
		elif layer == previous or (layer == BUILDING and previous == CAR):
			mode = MODE[previous]
		elif previous == BUILDING and layer == CAR:
			mode = "car"
		cells.append(cell)
		modes.append(mode)
	return {"cells":cells, "modes":modes}


func truck_route(city, source: Vector2i, target: Vector2i) -> Array:
	var best: Array = []
	for entry: Vector2i in city.entrances(source):
		for exit_cell: Vector2i in city.entrances(target):
			if city.blocked.has(entry) or city.blocked.has(exit_cell):
				continue
			var ids := get_id_path(vertex(entry,CAR),vertex(exit_cell,CAR))
			if ids.is_empty() or (not best.is_empty() and ids.size()+2 >= best.size()):
				continue
			best = [source]
			for id in ids:
				best.append(cell_of(id))
			best.append(target)
	return best
