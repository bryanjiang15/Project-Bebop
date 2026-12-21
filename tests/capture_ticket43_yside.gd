extends SceneTree

## Real-renderer shots for the Map y_sort side-wall fix. Not part of CI.
## Writes fixed_overview.png, fixed_closeup.png, and fixed_after_terraform.png.


const SEED := 16016
const LOG_DIR := "/tmp/bebop-ticket43-yside-logs"
const CONFIG_PATH := "/tmp/bebop-ticket43-yside-config.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	_size_window()
	for _frame in 3:
		await process_frame
	if not _pin_config():
		return
	change_scene_to_file("res://scenes/main_menu.tscn")
	var menu := await SceneDriver.wait_for(self, "res://scripts/view/main_menu.gd", 120, "main menu")
	if menu == null:
		return
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	var game := await SceneDriver.wait_for(self, "res://scripts/view/game_view.gd", 120, "new game")
	if game == null:
		return
	var setup := game.get("setup") as GameSetup
	if setup == null or setup.seed_used != SEED:
		print("FAIL capture seed ", setup.seed_used if setup else -1)
		quit(1)
		return
	var map := game.get_node("%Map") as TileMapLayer
	if map == null or not map.y_sort_enabled:
		print("FAIL Map y_sort_enabled")
		quit(1)
		return
	_reveal_human(setup)
	_clear_view(game)
	game._refresh_board()
	_focus_overview(game)
	for _frame in 4:
		await process_frame
	if not await _save("/opt/cursor/artifacts/fixed_overview.png"):
		return
	_focus_closeup(game)
	for _frame in 4:
		await process_frame
	if not await _save("/opt/cursor/artifacts/fixed_closeup.png"):
		return
	if not _found_and_terraform(game, setup):
		return
	setup = game.get("setup") as GameSetup
	game._refresh_board()
	_focus_closeup(game)
	for _frame in 4:
		await process_frame
	if not await _save("/opt/cursor/artifacts/fixed_after_terraform.png"):
		return
	print("CAPTURE OK")
	quit(0)


func _found_and_terraform(game: Node, setup: GameSetup) -> bool:
	var settler: PlayerState.UnitState = null
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == "settler":
			settler = unit
			break
	if settler == null:
		print("FAIL no settler")
		quit(1)
		return false
	var block := setup.can_found(settler)
	if not block.is_empty():
		print("FAIL can_found ", block)
		quit(1)
		return false
	var city := setup.found_city(settler)
	if city == null:
		print("FAIL found city")
		quit(1)
		return false
	setup = game.get("setup") as GameSetup
	var map := game.get_node("%Map") as TileMapLayer
	var target := city.cell
	for side in [
		TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
		TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE,
		TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE,
		TileSet.CELL_NEIGHBOR_LEFT_SIDE,
		TileSet.CELL_NEIGHBOR_TOP_LEFT_SIDE,
		TileSet.CELL_NEIGHBOR_TOP_RIGHT_SIDE,
	]:
		var neighbor: Vector2i = map.get_neighbor_cell(city.cell, side)
		if setup.map.in_bounds(neighbor):
			target = neighbor
			break
	setup.players[setup.human_index].mana = 99
	var reason := setup.cast_spell(setup.human_index, "raise_hills", target, -1)
	if not reason.is_empty():
		reason = setup.cast_spell(setup.human_index, "grow_forest", target, -1)
	if not reason.is_empty():
		print("FAIL cast ", reason)
		quit(1)
		return false
	print("PASS terraform at ", target)
	return true


func _clear_view(game: Node) -> void:
	if game.has_method("_cancel_advance"):
		game._cancel_advance()
	game.set("_selected_id", -1)
	game.set("_selected_city_id", -1)
	game.set("_panel_city_id", -1)
	if game.has_method("_clear_hover"):
		game._clear_hover()


func _reveal_human(setup: GameSetup) -> void:
	var fog := setup.fog
	for row in fog.height:
		for col in fog.width:
			fog._sight[fog._index(setup.human_index, Vector2i(col, row))] = FogState.Sight.VISIBLE


func _focus_overview(game: Node) -> void:
	var setup := game.get("setup") as GameSetup
	var map := game.get_node("%Map") as TileMapLayer
	var camera := game.get_node("%Camera") as Camera2D
	var cell := setup.human_settler_cell()
	# Integer zoom avoids fractional-scale hairlines in the verification crop.
	camera.zoom = Vector2(1, 1)
	camera.position = map.map_to_local(cell) + Vector2(0, 40)
	game._clamp_camera()


func _focus_closeup(game: Node) -> void:
	var setup := game.get("setup") as GameSetup
	var map := game.get_node("%Map") as TileMapLayer
	var camera := game.get_node("%Camera") as Camera2D
	var cell := setup.human_settler_cell()
	camera.zoom = Vector2(2, 2)
	camera.position = map.map_to_local(cell) + Vector2(40, 60)
	game._clamp_camera()


func _pin_config() -> bool:
	var data := GameConfig.read_json(GameConfig.PATH)
	if data.is_empty():
		print("FAIL could not read config")
		quit(1)
		return false
	var map: Dictionary = data["map"]
	map["seed"] = SEED
	data["map"] = map
	var log: Dictionary = data["log"]
	log["enabled"] = true
	log["directory"] = LOG_DIR
	data["log"] = log
	var err := SceneDriver.write_json(CONFIG_PATH, data)
	if not err.is_empty():
		print("FAIL ", err)
		quit(1)
		return false
	GameConfig.path_override = CONFIG_PATH
	GameLog.directory_override = LOG_DIR
	return true


func _size_window() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(2560, 1440))
	DisplayServer.window_set_position(Vector2i(0, 0))


func _save(path: String) -> bool:
	_size_window()
	for _frame in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.get_width() != 2560 or image.get_height() != 1440:
		var size := "empty" if image == null else "%dx%d" % [image.get_width(), image.get_height()]
		print("FAIL framebuffer ", size, " for ", path)
		quit(1)
		return false
	var err := image.save_png(path)
	if err != OK:
		print("FAIL save ", path, " ", err)
		quit(1)
		return false
	print("WROTE ", path)
	return true
