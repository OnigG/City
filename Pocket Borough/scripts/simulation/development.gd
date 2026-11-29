extends RefCounted
## Road components carry the local power grid and water mains.
const GROW := {"zone_r":"housing","zone_c":"retail","zone_i":"factory"}
const EMPLOYERS := ["shop","retail","factory"]
const HOMES := ["home","housing"]
const CONSUMERS := ["home","shop","airport","housing","retail","factory","park","school","clinic","depot"]
const UPKEEP := {"power":2,"water":2,"park":1,"school":2,"clinic":2,"depot":2}
const FACILITY_CAPACITY := 8
var grids := {}
var capacity := {}
var spare := {}
var district := {}
var problems := {}
var unmet_utilities := {}
var demand := {}
var amenities := {}
var educated_workers := 0
var upkeep := 0
var pickups := {}
var deliveries := 0

func map_roads(city) -> void:
	grids.clear()
	spare.clear()
	for start: Vector2i in city.structures:
		if not city.is_route(start) or grids.has(start):
			continue
		var queue: Array[Vector2i] = [start]
		grids[start] = start
		var index := 0
		while index < queue.size():
			var here := queue[index]
			index += 1
			for near: Vector2i in city.entrances(here):
				if not grids.has(near):
					grids[near] = start
					queue.append(near)
		spare[start] = Vector2i.ZERO

func migrate_inlets(city) -> void:
	map_roads(city)
	city.inlets.clear()
	for component: Vector2i in spare:
		city.inlets[component] = 5
	# Give established consumers the municipal supply they had before networks were saved.
	for cell: Vector2i in city.structures:
		var access: Array = city.entrances(cell)
		if city.structures[cell] in CONSUMERS and not access.is_empty():
			var root: Vector2i = grids[access[0]]
			city.inlets[root] += 1

func survey(city) -> void:
	map_roads(city)
	problems.clear()
	unmet_utilities.clear()
	district.clear()
	amenities.clear()
	upkeep = 0
	for area: int in city.policies:
		if area in city.districts.values():
			upkeep += int(city.policies[area])
	for cell: Vector2i in city.inlets:
		if grids.has(cell):
			spare[grids[cell]] += Vector2i.ONE * int(city.inlets[cell])
	for cell: Vector2i in city.structures:
		var kind: String = city.structures[cell]
		if city.is_route(cell):
			continue
		upkeep += int(UPKEEP.get(kind,0))
		var access: Array = city.entrances(cell)
		if access.is_empty():
			problems[cell] = "ต้องมีถนนติดแปลง"
			continue
		district[cell] = grids[access[0]]
		if kind == "power":
			spare[district[cell]] += Vector2i(FACILITY_CAPACITY,0)
		elif kind == "water":
			spare[district[cell]] += Vector2i(0,FACILITY_CAPACITY)
	capacity = spare.duplicate()
	# Serve occupied lots before reserving space for tomorrow's development.
	for cell: Vector2i in city.structures:
		var kind: String = city.structures[cell]
		if kind not in CONSUMERS or not district.has(cell):
			continue
		var reason := shortage(cell)
		if reason.is_empty():
			spare[district[cell]] -= Vector2i.ONE
			if kind in ["park","school","clinic"]:
				amenities[cell] = kind
		else:
			problems[cell] = reason
			unmet_utilities[cell] = exhausted_supply(cell)

	for cell: Vector2i in city.waste:
		if int(city.waste[cell]) >= 3 and not problems.has(cell):
			problems[cell] = "ขยะสะสม · ต่อถนนไปยังศูนย์เก็บขยะ"

func shortage(cell: Vector2i) -> String:
	if not district.has(cell):
		return "ต้องมีถนนติดแปลง"
	var exhausted := exhausted_supply(cell)
	if exhausted == Vector2i.ONE:
		return "ขาดทั้งไฟฟ้าและน้ำประปา"
	if exhausted.x:
		return "กำลังไฟฟ้าไม่พอ"
	if exhausted.y:
		return "กำลังประปาไม่พอ"
	return ""

func exhausted_supply(cell: Vector2i) -> Vector2i:
	var available: Vector2i = spare[district[cell]]
	return Vector2i(int(available.x == 0), int(available.y == 0))

func demand_update(city) -> void:
	var households: float = city.population / 2.0
	var counts: Array = city.structures.values()
	var vacant_jobs := 0
	for cell: Vector2i in city.structures:
		if city.structures[cell] in EMPLOYERS and not problems.has(cell):
			vacant_jobs += 1
	vacant_jobs -= int(city.workers()/2.0)
	var retail := counts.count("retail")
	var factories := counts.count("factory")
	var tax_drag: int = (city.tax_rate-10)*7
	demand = {
		"zone_r": clampi(45 + 12*vacant_jobs - 15*(city.population-city.workers()) - tax_drag,0,100),
		"zone_c": clampi(roundi(15 + households*14 - retail*28) - tax_drag,0,100),
		"zone_i": clampi(45 + retail*18 - factories*28 - tax_drag,0,100)
	}

func suitability(city, cell: Vector2i, zone: String) -> int:
	var score: int = demand[zone]
	match city.policy_at(cell):
		1:
			score += 15 if zone == "zone_r" else 0
		2:
			score += 15 if zone != "zone_r" else 0
	for amenity: Vector2i in amenities:
		if amenities[amenity] != "park" and zone != "zone_r":
			continue
		if district.get(amenity) == district.get(cell) and cell.distance_squared_to(amenity) <= 16:
			score += 15
	for near: Vector2i in city.structures:
		if zone == "zone_r" and city.structures[near] == "factory" and cell.distance_squared_to(near) <= 4:
			score -= 35
	return clampi(score,0,100)

func daily_services(city) -> void:
	for cell: Vector2i in city.structures:
		if city.structures[cell] in ["retail","factory"]:
			if pickups.has(cell):
				city.waste.erase(cell)
			elif city.policy_at(cell) != 1 or city.day % 2 == 1:
				city.waste[cell] = mini(3,int(city.waste.get(cell,0))+1)
	var seats := {}
	for provider: Vector2i in amenities:
		seats[provider] = 4
	var lots: Array = city.structures.keys()
	lots.sort()
	for home: Vector2i in lots:
		if city.structures[home] not in HOMES or problems.has(home):
			continue
		var exposure := false
		for cell: Vector2i in city.structures:
			if city.structures[cell] == "factory" and not problems.has(cell) and home.distance_squared_to(cell) <= 4:
				exposure = true
				break
		if exposure:
			city.sick[home] = true
		else:
			city.sick.erase(home)
		for provider: Vector2i in amenities:
			if district[provider] != district[home] or home.distance_squared_to(provider) > 16 or seats[provider] == 0:
				continue
			match amenities[provider]:
				"school":
					if not city.educated.has(home):
						city.educated[home] = true
						seats[provider] -= 2
				"clinic":
					if city.sick.erase(home):
						seats[provider] -= 2

func grow(city) -> bool:
	var changed := false
	for zone: String in GROW:
		var candidates: Array = city.structures.keys().filter(func(c): return city.structures[c] == zone)
		candidates.sort()
		var best_score := 24
		var chosen := Vector2i(-1,-1)
		for cell: Vector2i in candidates:
			if not shortage(cell).is_empty():
				continue
			var score := suitability(city,cell,zone)
			if score > best_score:
				best_score = score
				chosen = cell
		if chosen.x >= 0:
			city.structures[chosen] = GROW[zone]
			spare[district[chosen]] -= Vector2i.ONE
			changed = true
	return changed

func lot_status(city, cell: Vector2i) -> String:
	var kind: String = city.structures.get(cell,"")
	if GROW.has(kind):
		var reason := shortage(cell)
		if not reason.is_empty():
			return reason
		var score := suitability(city,cell,kind)
		return "รอสร้างเมื่อขึ้นวันใหม่ · คะแนน %d/100" % score if score >= 25 else "รอความต้องการ · คะแนน %d/25" % score
	if problems.has(cell):
		return problems[cell]
	if city.sick.has(cell):
		return "ป่วยจากโรงงานใกล้บ้าน · ต้องการคลินิกในระยะ 4 ช่อง"
	if district.has(cell) or grids.has(cell):
		var root: Vector2i = district.get(cell,grids.get(cell,Vector2i.ZERO))
		var available: Vector2i = spare[root]
		var source := "จุดรับจากภายนอก · " if city.inlets.has(cell) else ""
		return source + "กำลังสำรอง · ไฟ %d  น้ำ %d" % [available.x,available.y]
	return ""

func add_truck(city, mode: String, path: Array) -> void:
	city.services.append({"mode":mode,"path":path,"vehicles":1,"passengers":0})
	for cell: Vector2i in path:
		if city.is_route(cell):
			city.road_load[cell] = city.road_load.get(cell,0)+8

func collect_waste(city, network) -> void:
	pickups.clear()
	for depot: Vector2i in city.structures:
		if city.structures[depot] != "depot" or problems.has(depot):
			continue
		var requests: Array = city.waste.keys()
		requests.sort_custom(func(a,b):
			if city.waste[a] == city.waste[b]:
				return depot.distance_squared_to(a) < depot.distance_squared_to(b)
			return city.waste[a] > city.waste[b])
		var assigned := 0
		for target: Vector2i in requests:
			if pickups.has(target):
				continue
			var path: Array = network.truck_route(city,depot,target)
			if not path.is_empty():
				pickups[target] = depot
				add_truck(city,"garbage",path)
				assigned += 1
				if assigned == 2:
					break

func freight(city, network) -> void:
	deliveries = 0
	var staffed := {}
	for path: Array in city.routes.values():
		staffed[path.back()] = true
	var shops: Array = staffed.keys().filter(func(c): return city.structures[c] == "retail")
	for factory: Vector2i in staffed:
		if city.structures[factory] != "factory":
			continue
		var shortest: Array = []
		for store: Vector2i in shops:
			var path: Array = network.truck_route(city,factory,store)
			if not path.is_empty() and (shortest.is_empty() or path.size() < shortest.size()):
				shortest = path
		if shortest.is_empty():
			continue
		shops.erase(shortest.back())
		deliveries += 1
		add_truck(city,"truck",shortest)
