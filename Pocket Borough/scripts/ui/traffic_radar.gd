extends Control

signal cell_selected(cell: Vector2i)

const City = preload("res://scripts/simulation/city.gd")
const Utility = preload("res://scripts/ui/utility_radar.gd")
enum Layer { TRAFFIC = -1, POWER = 0, WATER = 1 }
const TERRAIN := {".": Color("#52695d"), "~": Color("#254b62"), "^": Color("#7d7774")}
const TRACE_COLOR := Color("#e4f8ff")
const SELECTION_COLOR := Color("#ffdc8b")
const BLOCKED_COLOR := Color("#c595ef")

var city: City
var layer := Layer.TRAFFIC
var selected := Vector2i(-1, -1)
var paths: Array[Dictionary] = []
var view_corners := PackedVector2Array()

static func traffic_color(level: int, blocked: bool) -> Color:
	if blocked:
		return BLOCKED_COLOR
	var tint := Color("#64dac0").lerp(Color("#ffa531"), minf(1.0, level / 40.0))
	return tint.lerp(Color("#dc493f"), clampf((level - 40) / 50.0, 0.0, 1.0))

func map_size() -> Vector2:
	var bounds := Vector2(City.BOUNDS.size)
	return Vector2(size.x, size.x * bounds.y / bounds.x)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var extent := map_size()
		if Rect2(Vector2.ZERO, extent).has_point(event.position):
			var point: Vector2 = event.position * Vector2(City.BOUNDS.size) / extent
			cell_selected.emit(Vector2i(point.floor()))
			accept_event()

func _draw() -> void:
	if not city:
		return
	var extent := map_size()
	var tile := extent / Vector2(City.BOUNDS.size)
	var network := Utility.network(city, selected) if layer != Layer.TRAFFIC else Utility.NONE
	for y in City.BOUNDS.size.y:
		for x in City.BOUNDS.size.x:
			var cell := Vector2i(x, y)
			var base := Rect2(Vector2(cell) * tile, tile)
			draw_rect(base, TERRAIN[city.ground(cell)])
			var owner := city.lot_owner(cell)
			var tint := Color.TRANSPARENT
			if layer == Layer.TRAFFIC:
				if city.is_route(cell):
					tint = traffic_color(city.density.get(cell, 0), city.blocked.has(cell))
			else:
				tint = Utility.color(city, owner, layer)
			if tint != Color.TRANSPARENT:
				draw_rect(base.grow(-1.0), tint)
				if city.is_route(cell) and network != Utility.NONE and Utility.network(city, cell) == network:
					draw_rect(base.grow(-1.0), Color("#e4f8ffd0"), false)
			elif city.structures.has(owner):
				draw_rect(base.grow(-2.5), Color("#c1cabb"))
	if view_corners.size() == 4:
		var view := PackedVector2Array()
		for corner in view_corners:
			view.append(corner * tile)
		var boundary := PackedVector2Array([Vector2.ZERO, Vector2(extent.x, 0), extent, Vector2(0, extent.y)])
		for polygon in Geometry2D.intersect_polygons(view, boundary):
			polygon.append(polygon[0])
			draw_polyline(polygon, Color("#c5e2ea99"), 1.0, true)
	for service in paths:
		var line := PackedVector2Array()
		for cell: Vector2i in service.path:
			line.append((Vector2(cell) + Vector2(0.5, 0.5)) * tile)
		draw_polyline(line, Color("#213a4b"), 4.0, true)
		draw_polyline(line, TRACE_COLOR, 1.8, true)
		draw_circle(line[0], 2.4, TRACE_COLOR)
		draw_circle(line[-1], 2.4, TRACE_COLOR)
	if City.BOUNDS.has_point(selected):
		var area := city.lot_area(selected, "remove")
		var selection := Rect2(Vector2(area.position) * tile, Vector2(area.size) * tile).grow(-0.5)
		draw_rect(selection, Color("#213a4b"), false, 4.0)
		draw_rect(selection, SELECTION_COLOR, false, 2.0)
	draw_rect(Rect2(Vector2.ZERO, extent).grow(-0.5), Color("#36505b"), false)
	if layer == Layer.TRAFFIC:
		var width := extent.x / 100.0
		for i in 100:
			draw_rect(Rect2(i * width, extent.y + 10, width + 0.25, 5), traffic_color(i, false))
