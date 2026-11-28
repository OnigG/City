extends SceneTree
## godot --headless --path "Pocket Borough" --script ../tests/playtest.gd -- --playtest
const Main = preload("res://main.tscn")
var failures := 0

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--playtest" not in OS.get_cmdline_user_args():
		push_error("Run with -- --playtest")
		quit(1)
		return
	var path := OS.get_temp_dir().path_join("dawn-round-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	var saved := ConfigFile.new()
	saved.set_value("view", "map", 1)
	saved.set_value("map1", "funds", 411)
	check(saved.save(path) == OK, "prepare existing save")
	var digest := FileAccess.get_sha256(path)
	for with_bridge in [false, true]:
		var game = Main.instantiate()
		game.save_file = path
		root.add_child(game)
		game.sound_enabled = false
		game.set_process(false)
		check(game.paused and game.city.map_seed == 107 and game.city.funds == 120 and game.city.workers() == 6, "fresh paused city")
		game._process(1.0)
		check(game.city.day == 1 and game.city.elapsed == 0.0, "clock held at start")
		var actions := []
		if with_bridge:
			actions.append(["bridge", Vector2i(11, 8)])
			actions.append(["bridge", Vector2i(12, 8)])
		actions.append(["home", Vector2i(3, 7)])
		actions.append(["shop", Vector2i(18, 9)])
		game.tab_buttons[0].pressed.emit()
		for action in actions:
			game.tool_buttons[action[0]].pressed.emit()
			var cell: Vector2i = action[1]
			var world := Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)
			var screen: Vector2 = game.board.camera.unproject_position(world) * game.board.size / Vector2(game.board.scene.size)
			for down in [true, false]:
				var click := InputEventMouseButton.new()
				click.position = screen + game.ORIGIN
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = down
				game.get_viewport().push_input(click, true)
		check(game.city.workers() == 8 and game.city.funds == (32 if with_bridge else 60), "goal after player input")
		game.pause_button.pressed.emit()
		game._process(16.0)
		check(game.city.day == 2 and game.city.funds == (79 if with_bridge else 104), "balance after milestone grant")
		game.select_region(2)
		game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		game.free()
		check(FileAccess.get_sha256(path) == digest, "existing save survived trial")
	DirAccess.remove_absolute(path)
	print("Playtest rounds: 2, failures: %d" % failures)
	quit(1 if failures else 0)
