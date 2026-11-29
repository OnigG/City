extends SceneTree
## Run with Godot --headless --path "Pocket Borough" --script ../tests/transport.gd
const City = preload("res://scripts/simulation/city.gd")
const Main = preload("res://main.tscn")
var checks := 0
var failures := 0

func verify(passed: bool, description: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(description)

func _initialize() -> void:
	run.call_deferred()

func click(game, tool: String, cell: Vector2i) -> void:
	game.tool_buttons[tool].pressed.emit()
	var world := Vector3(cell.x+0.5,0,cell.y+0.5)
	var screen: Vector2 = game.board.camera.unproject_position(world) * game.board.size / Vector2(game.board.scene.size)
	game.board.set_hover(cell,tool)
	verify(game.board.cell_at(screen) == cell, "projected cell %s" % cell)
	click_screen(game, screen + game.ORIGIN)

func click_screen(game, screen: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = screen
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		game.get_viewport().push_input(event,true)

func run() -> void:
	for map in 3:
		var model := City.new(map)
		verify(model.workers() == 6 and model.ridership.bus == 2 and model.ridership.air == 2 and model.ridership.car == 2, "starter transport on map %d" % map)
		verify(model.lot_owners.size() == 12 and model.lot_owner(Vector2i(15,10)) == Vector2i(17,9), "two six-tile airports on map %d" % map)
		for c: Vector2i in model.structures:
			verify(model.ground(c) == ".", "starter terrain %s" % c)
		model.advance(12)
		verify(model.density[Vector2i(2,8)] == 15 and model.density[Vector2i(14,8)] == 12, "three density samples")
		model.advance(4)
		verify(model.day == 2 and model.funds == 138 and model.density[Vector2i(2,8)] == 18, "daily net income")

	var model := City.new(0)
	model.structures.clear()
	for x in range(1,10):
		model.structures[Vector2i(x,8)] = "road"
		model.structures[Vector2i(x,9)] = "road"
	model.structures[Vector2i(1,7)] = "home"
	model.structures[Vector2i(9,7)] = "shop"
	model.reconnect()
	var home := Vector2i(1,7)
	verify(Vector2i(5,8) in model.routes[home], "direct commute")
	for x in range(2,9):
		model.density[Vector2i(x,8)] = 100
	model.reconnect()
	verify(Vector2i(5,9) in model.routes[home] and model.ridership.car == 2,"busy route switches to bypass")
	model.traffic_buffer[Vector2i(1,8)] = 65535
	model.sample_traffic()
	model.reconnect()
	verify(model.blocked.has(Vector2i(1,8)) and model.ridership.car == 0,"saturated access closes to vehicles")
	model.sample_traffic()
	verify(model.blocked.is_empty(), "closed street reopens")

	# Four household bookings in opposite directions on the same shuttle need two buses.
	model.routes.clear()
	model.modes.clear()
	for i in 4:
		var path := [Vector2i(3,8),Vector2i(4,8),Vector2i(5,8)]
		if i%2: path.reverse()
		model.routes[Vector2i(i,7)] = path
		model.modes[Vector2i(i,7)] = ["bus","bus"]
	model.dispatch()
	verify(model.services.size() == 1 and model.services[0].vehicles == 2 and model.road_load[Vector2i(4,8)] == 12,"shared seats and road load")

	var path := OS.get_temp_dir().path_join("pocket-transit-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()])
	var old := ConfigFile.new()
	old.set_value("map1","structures",{Vector2i(1,7):"home",Vector2i(1,8):"road",Vector2i(1,9):"shop",Vector2i(13,8):"airport",Vector2i(14,8):"road"})
	old.set_value("map1","funds",82)
	old.set_value("map1","day",5)
	old.set_value("map1","elapsed",7.25)
	verify(old.save(path) == OK,"create old save")
	var game = Main.instantiate()
	game.save_file = path
	root.add_child(game)
	game.toggle_pause()
	game.sound_enabled = false
	await process_frame
	verify(game.board.activity.travelers.size() > 3,"main scene has active vehicles")
	game.turn_camera(0.2)
	click(game,"road",Vector2i(11,8))
	verify(game.city.funds == 120,"reject water")
	click(game,"remove",Vector2i(7,8))
	verify(game.city.ridership.bus == 0 and game.city.ridership.car == 4 and game.city.funds == 124 and game.city.is_route(Vector2i(7,8)),"retire bus stop and restore road")
	click(game,"stop",Vector2i(7,8))
	verify(game.city.ridership.bus == 2 and game.city.funds == 115,"restart bus service")
	game.reset_view()
	var runway := Vector2i(8,10)
	var airport := Vector2i(9,9)
	var before_airport: int = game.city.funds
	click(game,"road",runway)
	verify(game.city.funds == before_airport and game.city.lot_owner(runway) == airport, "occupied runway rejects a road without charging")
	click(game,"remove",runway)
	verify(game.city.workers() == 4 and game.city.ridership.air == 0 and game.board.activity.signs.size() == 1,"closing airport breaks cross-river commute")
	verify(game.city.funds == before_airport + 24 and game.city.lot_owner(runway) == runway, "runway click frees entire lot with one refund")
	verify(not game.city.problem(Vector2i(0,10),"airport").is_empty() and not game.city.problem(Vector2i(12,9),"airport").is_empty(), "full footprint checks map limits and water")
	click(game,"airport",airport)
	verify(game.city.workers() == 6 and game.city.ridership.air == 2 and game.city.funds == before_airport - 24 and game.city.lot_owner(runway) == airport,"reopen the full airport for one fee")
	click(game,"bridge",Vector2i(11,8))
	click(game,"bridge",Vector2i(12,8))
	verify(game.city.workers() == 6 and game.city.ridership.air == 0,"road bridge competes with flight")
	game.traffic_button.pressed.emit()
	game.city.advance(5.5)
	game.board.update_transport()
	verify(game.board.traffic_overlay.visible and game.board.traffic_overlay.mesh != null,"traffic map rendered")
	var funds: int = game.city.funds
	var east := Vector2i(14,8)
	var radar_point: Vector2 = (Vector2(east)+Vector2(0.5,0.5))*game.radar.map_size()/Vector2(City.BOUNDS.size)
	click_screen(game,game.radar.position+radar_point)
	verify(game.radar.selected == east and game.board.focus == Vector3(14.5,0,8.5),"radar click centers the camera on the same road")
	verify(game.board.traffic_trace.mesh != null and game.radar.paths.size() == 2 and game.labels.radar_details.text.contains("รถยนต์ 2"),"both scheduled car paths appear at the east connector")
	var outline: PackedVector2Array = game.radar.view_corners
	game.turn_camera(0.2)
	verify(game.radar.view_corners != outline,"radar view outline follows camera rotation")
	var bridge := Vector3(11.5,0,8.5)
	var board_point: Vector2 = game.board.camera.unproject_position(bridge)*game.board.size/Vector2(game.board.scene.size)
	click_screen(game,game.ORIGIN+board_point)
	verify(game.radar.selected == Vector2i(11,8) and game.radar.paths.size() == 1 and game.city.funds == funds and not game.board.preview.visible,"board click after rotation inspects the bridge without building")
	var snapshot: Dictionary = game.city.traffic_buffer.duplicate()
	var levels: Dictionary = game.city.density.duplicate()
	game.select_region(1)
	verify(game.radar.city == game.city and game.radar.selected == game.Board.INVALID and not game.board.traffic_trace.visible,"switching maps clears the selected road and path trace")
	verify(game.city.workers() == 2 and game.city.funds == 82 and game.city.day == 5 and game.city.elapsed == 7.25 and game.city.density.is_empty(),"legacy save migration")
	verify(game.city.lot_area(Vector2i(13,8),"remove").size == Vector2i.ONE and game.city.is_route(Vector2i(14,8)), "legacy airport keeps its neighboring road")
	game.select_region(2)
	game.select_region(0)
	game.tab_buttons[0].pressed.emit()
	verify(not game.radar.visible and game.tool_buttons.road.visible,"construction tab returns to the building tools")
	game.save_game()
	game.free()
	var restored = Main.instantiate()
	restored.save_file = path
	root.add_child(restored)
	verify(restored.city.funds == funds and restored.city.elapsed == 5.5 and restored.city.traffic_buffer == snapshot and restored.city.density == levels,"reload preserves map and partial traffic sample")
	verify(restored.city.lot_owner(runway) == airport and restored.city.lot_area(airport,"remove").size == Vector2i(3,2),"reload preserves airport footprint")
	restored.select_region(1)
	verify(restored.city.day == 5 and restored.city.funds == 82 and restored.city.elapsed == 7.25,"reload preserves other city")
	restored.free()
	DirAccess.remove_absolute(path)
	print("Transport checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)
