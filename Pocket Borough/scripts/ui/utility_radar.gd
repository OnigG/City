extends RefCounted

const City = preload("res://scripts/simulation/city.gd")
const NONE := Vector2i(-1, -1)
const NAMES := ["ไฟฟ้า", "น้ำประปา"]
const PROVIDERS := ["power", "water"]
const AVAILABLE := [Color("#a4d66a"), Color("#72d3f2")]
const SOURCE := Color("#fff4c6")
const FULL := Color("#efb15e")
const MISSING := Color("#eb777e")
const DISCONNECTED := Color("#a2aab9")

static func network(city: City, cell: Vector2i) -> Vector2i:
	return city.development.grids.get(cell, city.development.district.get(cell, NONE))

static func has_cell(city: City, cell: Vector2i, service: int) -> bool:
	var kind: String = city.structures.get(cell, "")
	return city.is_route(cell) or city.inlets.has(cell) or kind == PROVIDERS[service] \
		or City.Development.GROW.has(kind) or kind in City.Development.CONSUMERS

static func missing(city: City, cell: Vector2i) -> Vector2i:
	if City.Development.GROW.has(city.structures.get(cell)) and city.development.district.has(cell):
		return city.development.exhausted_supply(cell)
	return city.development.unmet_utilities.get(cell, Vector2i.ZERO)

static func source_capacity(city: City, cell: Vector2i, service: int) -> int:
	if city.is_route(cell):
		return int(city.inlets.get(cell, 0))
	return City.Development.FACILITY_CAPACITY if city.structures.get(cell) == PROVIDERS[service] else 0

static func color(city: City, cell: Vector2i, service: int) -> Color:
	if not has_cell(city, cell, service):
		return Color.TRANSPARENT
	var root := network(city, cell)
	if root == NONE:
		return DISCONNECTED
	if source_capacity(city, cell, service) > 0:
		return SOURCE
	if city.is_route(cell):
		var capacity: Vector2i = city.development.capacity[root]
		var remaining: Vector2i = city.development.spare[root]
		if capacity[service] == 0:
			return DISCONNECTED
		return AVAILABLE[service] if remaining[service] > 0 else FULL
	return MISSING if missing(city, cell)[service] else Color.TRANSPARENT

static func cell_status(city: City, cell: Vector2i, service: int) -> String:
	var root := network(city, cell)
	var kind: String = city.structures.get(cell, "")
	if root == NONE:
		if kind == PROVIDERS[service] or (kind.is_empty() and city.inlets.has(cell)):
			return "แหล่งจ่ายยังไม่ได้ต่อถนน"
		return "แปลงนี้ยังไม่มีถนนเชื่อม"
	var supply := source_capacity(city, cell, service)
	if supply > 0:
		return "จุดรับจากภายนอก · จ่าย %d หน่วย" % supply if city.is_route(cell) else "แหล่งจ่าย · จ่าย %d หน่วย" % supply
	if city.is_route(cell):
		var capacity: Vector2i = city.development.capacity[root]
		var remaining: Vector2i = city.development.spare[root]
		if capacity[service] == 0:
			return "โครงข่ายนี้ยังไม่มีแหล่งจ่าย"
		return "โครงข่ายมีกำลังสำรอง" if remaining[service] > 0 else "โครงข่ายใช้กำลังเต็ม"
	var exhausted := missing(city, cell)
	var pending := City.Development.GROW.has(kind)
	if exhausted[service]:
		return ("แปลงรอ%s" if pending else "อาคารขาด%s") % NAMES[service]
	var other := 1 - service
	if exhausted[other]:
		return "%sพอ · รอ%s" % [NAMES[service], NAMES[other]]
	return "มีกำลังพอสำหรับแปลงนี้" if pending else "อาคารได้รับบริการ"
