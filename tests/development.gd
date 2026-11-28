extends SceneTree
const City = preload("res://scripts/simulation/city.gd")
const Main = preload("res://main.tscn")
var checks := 0
var failures := 0

func verify(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _initialize() -> void:
	run.call_deferred()

func build_city(tax: int) -> City:
	var city := City.new(1)
	city.tax_rate = tax
	for entry in [[Vector2i(4,7),"zone_r"],[Vector2i(5,9),"zone_c"],[Vector2i(18,7),"zone_i"]]:
		verify(city.build(entry[0],entry[1]),"paint zone")
	return city

func pointer(game, cell: Vector2i, down: bool) -> void:
	var pos: Vector2 = game.board.camera.unproject_position(Vector3(cell.x+0.5,0,cell.y+0.5))
	var event := InputEventMouseButton.new()
	event.position = game.ORIGIN + pos * game.board.size / Vector2(game.board.scene.size)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	game.get_viewport().push_input(event,true)

func run() -> void:
	for tax in [10,16]:
		var city := build_city(tax)
		verify(city.funds == 114 and city.population == 6,"designation and construction are separate")
		city.advance(16)
		print("Valley 208, tax ",tax,": ",city.funds," / ",city.population," / ",city.workers()," lots ",[city.structures[Vector2i(4,7)],city.structures[Vector2i(5,9)],city.structures[Vector2i(18,7)]])
		if tax == 10:
			verify(city.population == 8 and city.structures[Vector2i(18,7)] == "factory","housing and industry develop")
			verify(city.structures[Vector2i(5,9)] == "zone_c","lot waits for utility capacity")
			verify(city.build(Vector2i(3,9),"power"),"commission power")
			city.advance(16)
			verify(city.structures[Vector2i(5,9)] == "zone_c" and city.development.shortage(Vector2i(5,9)).contains("ประปา"),"water constraint independent")
			verify(city.build(Vector2i(4,9),"water"),"commission water")
			city.advance(16)
			verify(city.structures[Vector2i(5,9)] == "retail" and city.refund(Vector2i(5,9)) == 1,"shop grows, bulldoze returns permit value")
		else:
			verify(city.population == 6 and city.structures[Vector2i(18,7)] == "zone_i","tax pressure suppresses growth")

	var freight := City.new(1)
	freight.structures.clear()
	for x in range(2,12):
		freight.structures[Vector2i(x,8)] = "road"
	freight.structures[Vector2i(3,7)] = "home"
	freight.structures[Vector2i(9,7)] = "home"
	freight.structures[Vector2i(4,9)] = "retail"
	freight.structures[Vector2i(10,9)] = "factory"
	freight.inlets = {Vector2i(2,8):20}
	freight.reconnect()
	verify(freight.development.deliveries == 1 and freight.road_load[Vector2i(6,8)] >= 8,"staffed industry delivers by road")
	freight.build(Vector2i(7,8),"remove")
	verify(freight.development.deliveries == 0,"road cut suspends deliveries")
	freight.build(Vector2i(7,8),"road")
	verify(freight.development.deliveries == 1,"deliveries resume")
	freight.structures[Vector2i(9,9)] = "housing"
	freight.build(Vector2i(7,7),"school")
	freight.advance(16)
	verify(freight.sick.has(Vector2i(9,9)) and freight.educated.has(Vector2i(3,7)),"industrial exposure and education")
	freight.build(Vector2i(8,9),"clinic")
	freight.advance(16)
	verify(not freight.sick.has(Vector2i(9,9)),"clinic treats exposed household")

	freight.advance(16)
	verify(freight.development.problems.has(Vector2i(4,9)) and freight.development.deliveries == 0,"uncollected refuse closes commercial lot")
	freight.build(Vector2i(6,9),"depot")
	verify(freight.development.pickups.size() == 2,"depot dispatches two road crews")
	freight.advance(16)
	verify(freight.waste.is_empty() and freight.development.deliveries == 1,"collection reopens sites at day boundary")

	var batch := build_city(10)
	var sliced := build_city(10)
	batch.advance(48.0)
	for i in 192:
		sliced.advance(0.25)
	verify(batch.structures == sliced.structures and batch.ledger == sliced.ledger and batch.density == sliced.density,"identical results for accelerated time")
	verify(batch.milestone == 1 and batch.ledger[1].grant == 20 and batch.ledger[2].grant == 0,"one-time milestone grant")
	var path := OS.get_temp_dir().path_join("district-growth-%d.cfg" % Time.get_ticks_usec())
	var game = Main.instantiate()
	game.save_file = path
	root.add_child(game)
	for key: String in game.tool_buttons:
		var icon: Texture2D = game.tool_buttons[key].icon
		verify(icon != null and icon.get_size() == Vector2(96,96),"palette icon " + key)
	for mesh: ArrayMesh in game.board.activity.MESHES.values():
		verify(mesh.get_surface_count() > 0,"transport mesh")
	for clip: AudioStream in game.audio.CLIPS.values():
		verify(clip.get_length() > 0,"feedback sound")
	game.paused = true
	game.sound_enabled = false
	await process_frame
	game.select_region(1)
	game.tab_buttons[1].pressed.emit()
	pointer(game,Vector2i(4,7),true)
	pointer(game,Vector2i(4,7),false)
	verify(game.city.structures.get(Vector2i(4,7)) == "zone_r","zone button and projected click")
	game.paused = false
	game._process(16.0)
	game.paused = true
	verify(game.city.structures[Vector2i(4,7)] == "housing" and game.city.ledger.size() == 1,"visible day transition grows lot")
	game.tab_buttons[2].pressed.emit()
	verify(game.board.planning_view == 2 and game.board.traffic_overlay.visible,"utility overlay")
	game.tab_buttons[3].pressed.emit()
	var origin := Vector2i(4,7)
	pointer(game,origin,true)
	var motion := InputEventMouseMotion.new()
	var to: Vector2 = game.board.camera.unproject_position(Vector3(6.5,0,7.5))
	motion.position = game.ORIGIN + to * game.board.size / Vector2(game.board.scene.size)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game.get_viewport().push_input(motion,true)
	pointer(game,Vector2i(6,7),false)
	verify(game.city.districts.size() == 3 and game.city.structures[origin] == "housing","paint district across occupied and empty land")
	game.policy_buttons[0].pressed.emit()
	verify(game.city.policy_at(origin) == 1 and game.city.development.upkeep == 1,"district policy operating cost")
	game.open_budget()
	game.loan_button.pressed.emit()
	verify(game.city.loan == 50,"borrow from budget dialog")
	game.budget.hide()
	game.adjust_tax(2)
	game.select_region(0)
	game.save_game()
	game.free()
	game = Main.instantiate()
	game.save_file = path
	root.add_child(game)
	game.select_region(1)
	verify(game.city.loan == 50 and game.city.tax_rate == 12 and game.city.ledger.size() == 1 and game.city.structures[Vector2i(4,7)] == "housing","save city policy and development per map")
	verify(game.city.districts.size() == 3 and game.city.policy_at(Vector2i(4,7)) == 1,"reload district and policy")
	var before: int = game.city.funds
	game.change_loan()
	verify(game.city.loan == 0 and game.city.funds == before-50,"repay principal")
	game.free()
	DirAccess.remove_absolute(path)
	print("Development checks: %d, failures: %d" % [checks,failures])
	quit(1 if failures else 0)
