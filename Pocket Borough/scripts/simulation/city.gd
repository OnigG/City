extends RefCounted

const Network = preload("res://scripts/simulation/transport.gd")
const Development = preload("res://scripts/simulation/development.gd")
const SAMPLE := 4.0
const BOUNDS := Rect2i(0, 0, 24, 16)
const STEPS := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
const PRICE := {"road": 3, "bridge": 14, "home": 24, "shop": 36, "stop": 9, "airport": 48, "remove": 0, "zone_r":2, "zone_c":2, "zone_i":2, "power":26, "water":22, "park":12, "school":22, "clinic":24, "depot":22, "district1":0, "district2":0, "unpaint":0}
const LOT_SIZES := {"airport": Vector2i(3, 2)}
const RESIDENTS := 2
const DAY_LENGTH := 16.0
const MAP_NAMES := ["คุ้งน้ำ", "หุบเขา", "หมู่เกาะ"]

var development := Development.new()
var inlets := {Vector2i(2,8):5, Vector2i(21,8):5}
var educated := {}
var waste := {}
var sick := {}
var loan := 0
var ledger: Array = []
var milestone := 0
const TARGETS := [8,12,18]
const DISTRICT_BRUSH := {"district1":1,"district2":2,"unpaint":0}
const POLICIES := ["ปกติ","ชุมชนสีเขียว","ส่งเสริมการค้า"]
var districts := {}
var policies := {1:0,2:0}
var tax_rate := 10
var town_revision := 0
var region: int
var map_seed: int
var rows: Array
var structures: Dictionary = {}
var lot_rects: Dictionary = {}
var lot_owners: Dictionary = {}
var routes: Dictionary = {}
var modes := {}
var services: Array = []
var ridership := {}
var density := {}
var traffic_buffer := {}
var blocked := {}
var road_load := {}
var operating_cost := 0
var population := 0
var funds := 120
var day := 1
var elapsed := 0.0

func _init(map_id: int) -> void:
	region = map_id
	var maps: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/maps.json"))
	rows = maps[region]["rows"]
	map_seed = int(maps[region]["seed"])
	for x in range(2, 22):
		if x not in [11,12] and ground(Vector2i(x,8)) == ".":
			structures[Vector2i(x,8)] = "road"
	for x in [2,7]:
		structures[Vector2i(x,8)] = "stop"
	for cell in [Vector2i(2,7), Vector2i(8,7), Vector2i(14,7)]:
		structures[cell] = "home"
	for cell in [Vector2i(7,9), Vector2i(19,9), Vector2i(20,7)]:
		structures[cell] = "shop"
	for x in [9,17]:
		var entrance := Vector2i(x, 9)
		structures[entrance] = "airport"
		# The east terminal's gate is on its right so the nearby office lot stays free.
		lot_rects[entrance] = Rect2i(Vector2i(8 if x == 9 else 15, 9), LOT_SIZES.airport)
	reconnect()

func ground(cell: Vector2i) -> String:
	if not BOUNDS.has_point(cell):
		return ""
	return rows[cell.y][cell.x]

func is_route(cell: Vector2i) -> bool:
	return structures.get(cell, "") in ["road", "bridge", "stop"]

func lot_owner(cell: Vector2i) -> Vector2i:
	return lot_owners.get(cell, cell)

func lot_area(cell: Vector2i, tool: String) -> Rect2i:
	if tool == "remove":
		var owner := lot_owner(cell)
		return lot_rects.get(owner, Rect2i(owner, Vector2i.ONE))
	var size: Vector2i = LOT_SIZES.get(tool, Vector2i.ONE)
	return Rect2i(cell - Vector2i(floori(size.x / 2.0), 0), size)

func problem(cell: Vector2i, tool: String) -> String:
	if not BOUNDS.has_point(cell):
		return "นอกพื้นที่เมือง"
	if DISTRICT_BRUSH.has(tool):
		if ground(cell) != ".":
			return "กำหนดเขตบนพื้นดิน"
		return "ช่องนี้อยู่ในเขตที่เลือกแล้ว" if districts.get(cell,0) == DISTRICT_BRUSH[tool] else ""
	if tool == "remove":
		return "" if structures.has(lot_owner(cell)) else "ช่องนี้ยังว่างอยู่"
	if tool == "stop":
		if structures.get(cell, "") != "road":
			return "ติดตั้งป้ายบนถนนเดิม"
		return "" if funds >= PRICE.stop else "งบไม่พอติดตั้งป้าย"
	var area := lot_area(cell, tool)
	if not BOUNDS.encloses(area):
		return "พื้นที่ก่อสร้างล้ำขอบเมือง"
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var tile := Vector2i(x, y)
			if structures.has(lot_owner(tile)):
				return "ช่องนี้มีสิ่งปลูกสร้างแล้ว" if area.size == Vector2i.ONE else "พื้นที่ก่อสร้างทับสิ่งปลูกสร้างเดิม"
			var terrain := ground(tile)
			if tool == "bridge" and terrain != "~":
				return "วางสะพานบนช่องน้ำ"
			if tool != "bridge" and terrain != ".":
				if area.size != Vector2i.ONE:
					return "ต้องมีพื้นดินว่างครบ %d × %d ช่อง" % [area.size.x, area.size.y]
				return "ข้ามน้ำด้วยสะพาน" if terrain == "~" else "หน้าผาสูงเกินกว่าจะสร้างได้"
	if funds < int(PRICE[tool]):
		return "งบไม่พอ รอรายรับในวันถัดไป"
	return ""

func policy_at(cell: Vector2i) -> int:
	return policies.get(districts.get(cell,0),0)

func refund(cell: Vector2i) -> int:
	var kind: String = structures[lot_owner(cell)]
	var paid := 2 if kind in Development.GROW.values() else int(PRICE[kind])
	return floori(paid/2.0)

func build(cell: Vector2i, tool: String) -> bool:
	if not problem(cell, tool).is_empty():
		return false
	if DISTRICT_BRUSH.has(tool):
		if tool == "unpaint":
			districts.erase(cell)
		else:
			districts[cell] = DISTRICT_BRUSH[tool]
	elif tool == "remove":
		funds += refund(cell)
		cell = lot_owner(cell)
		if structures[cell] == "stop":
			structures[cell] = "road"
		else:
			structures.erase(cell)
			lot_rects.erase(cell)
			educated.erase(cell)
			sick.erase(cell)
			waste.erase(cell)
			density.erase(cell)
			traffic_buffer.erase(cell)
			blocked.erase(cell)
	else:
		funds -= int(PRICE[tool])
		structures[cell] = tool
		if LOT_SIZES.has(tool):
			lot_rects[cell] = lot_area(cell, tool)
	reconnect()
	return true

func entrances(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var approaches := [Vector2i.UP] if lot_rects.has(cell) and LOT_SIZES.has(structures.get(cell)) else STEPS
	for step: Vector2i in approaches:
		if is_route(cell + step):
			result.append(cell + step)
	return result

func car_cost(cell: Vector2i) -> float:
	var tick := (day-1)*4 + floori(elapsed/SAMPLE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map_seed, tick, cell])
	var level := int(density.get(cell,0))
	return (rng.randi_range(900,1000+10*level) + rng.randi_range(0,19)) / 1000.0

func reconnect() -> void:
	lot_owners.clear()
	for owner: Vector2i in lot_rects:
		if not LOT_SIZES.has(structures.get(owner)):
			continue
		var area: Rect2i = lot_rects[owner]
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				lot_owners[Vector2i(x, y)] = owner
	development.survey(self)
	routes.clear()
	modes.clear()
	var network := Network.new()
	network.build(self)
	var homes := structures.keys().filter(func(c): return structures[c] in Development.HOMES)
	var jobs := structures.keys().filter(func(c): return structures[c] in Development.EMPLOYERS and not development.problems.has(c))
	# Homes with fewer street entrances receive first choice. Coordinates break ties on reload.
	homes.sort_custom(func(a,b):
		var first := entrances(a).size()
		var second := entrances(b).size()
		return a < b if first == second else first < second)
	population = homes.size() * RESIDENTS
	for home: Vector2i in homes:
		if development.problems.has(home) or sick.has(home):
			continue
		jobs.sort_custom(func(a,b):
			var da := home.distance_squared_to(a)
			var db := home.distance_squared_to(b)
			return a < b if da == db else da < db)
		for j in jobs.size():
			var trip := network.itinerary(home, jobs[j])
			if trip.is_empty():
				continue
			routes[home] = trip.cells
			modes[home] = trip.modes
			jobs.remove_at(j)
			break
	dispatch()
	development.educated_workers = 0
	for home: Vector2i in routes:
		if educated.has(home):
			development.educated_workers += RESIDENTS
	development.freight(self,network)
	development.collect_waste(self,network)
	development.demand_update(self)

func dispatch() -> void:
	services.clear()
	ridership = {"walk":0, "car":0, "bus":0, "air":0}
	road_load.clear()
	operating_cost = 0
	var shared := {}
	for home: Vector2i in routes:
		var cells: Array = routes[home]
		var legs: Array = modes[home]
		var counted := {}
		var i := 0
		while i < legs.size():
			var mode: String = legs[i]
			var end := i+1
			while end < legs.size() and legs[end] == mode:
				end += 1
			var path := cells.slice(i,end+1)
			if not counted.has(mode):
				ridership[mode] += RESIDENTS
				counted[mode] = true
			var service := {"mode":mode, "path":path, "passengers":RESIDENTS, "vehicles":1}
			if mode in ["bus","air"]:
				# A shuttle serves the same stops in both directions.
				if path.front() > path.back():
					path.reverse()
				var key := [mode,path]
				if shared.has(key):
					shared[key].passengers += RESIDENTS
				else:
					shared[key] = service
					services.append(service)
			else:
				services.append(service)
			i = end
	for service: Dictionary in services:
		var mode: String = service.mode
		if mode == "bus" or mode == "air":
			var capacity := 6 if mode == "bus" else 12
			service.vehicles = ceili(float(service.passengers)/capacity)
			operating_cost += int(service.vehicles) * (1 if mode == "bus" else 3)
		if mode in ["car","bus"]:
			for cell: Vector2i in service.path:
				if is_route(cell):
					road_load[cell] = road_load.get(cell,0) + service.vehicles * (4 if mode == "car" else 6)

func workers() -> int:
	return RESIDENTS * routes.size()

func income() -> int:
	return 4 + floori((3.0*workers()+development.educated_workers)*tax_rate/10) + 4*development.deliveries - operating_cost - development.upkeep - (2 if loan else 0)

func finance_loan() -> bool:
	if loan == 0:
		loan = 50
		funds += loan
	elif funds >= loan:
		funds -= loan
		loan = 0
	else:
		return false
	return true

func settle_day() -> void:
	var net := income()
	var grant := 0
	if milestone < TARGETS.size() and workers() >= TARGETS[milestone]:
		grant = 20*(milestone+1)
		milestone += 1
	funds += net+grant
	ledger.append({"day":day,"net":net,"grant":grant,"funds":funds,"workers":workers()})
	if ledger.size() > 7:
		ledger.pop_front()
	development.daily_services(self)
	if development.grow(self):
		town_revision += 1

func sample_traffic() -> void:
	for cell: Vector2i in structures:
		if not is_route(cell):
			continue
		var volume := floori(traffic_buffer.get(cell,0.0) + 0.000001)
		var target := mini(100, floori(100.0*volume/32.0))
		if volume >= 65535:
			blocked[cell] = true
			target = 0
		else:
			blocked.erase(cell)
		var level := int(move_toward(density.get(cell,0),target,5))
		if level > 0:
			density[cell] = level
		else:
			density.erase(cell)
	traffic_buffer.clear()

func advance(delta: float) -> bool:
	var sampled := false
	while delta > 0.0:
		var boundary := (floori(elapsed/SAMPLE)+1)*SAMPLE
		var step := minf(delta,boundary-elapsed)
		for cell: Vector2i in road_load:
			traffic_buffer[cell] = minf(65535.0, traffic_buffer.get(cell,0.0)+road_load[cell]*step/SAMPLE)
		delta -= step
		elapsed += step
		if elapsed < boundary:
			break
		if elapsed >= DAY_LENGTH:
			settle_day()
			day += 1
			elapsed = 0.0
		sample_traffic()
		reconnect()
		sampled = true
	return sampled
