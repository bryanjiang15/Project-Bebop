extends SceneTree

## Real-renderer shots for per-rival personalities. Not part of CI.
## Writes ticket34_new_game.png, ticket34_aggressive.png, and
## ticket34_settler.png at 2560×1440.
## The seed is pinned. End Turn is the button, including End anyway when the
## human still has orders. Later shots lift the human's fog and zoom the
## camera so each rival's units and cities are in frame. Scores and labels
## stay the live ones.


const SEED := 16016
const TURNS := 20
const LOG_DIR := "/tmp/bebop-ticket34-logs"
const CONFIG_PATH := "/tmp/bebop-ticket34-config.json"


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
		print("FAIL capture seed")
		quit(1)
		return
	if not _labels(game, "Rival 2 (aggressive)", "Rival 3 (settler)"):
		return
	for _frame in 2:
		await process_frame
	if not await _save("/opt/cursor/artifacts/ticket34_new_game.png"):
		return
	if not await _end_turns(game, TURNS):
		return
	setup = game.get("setup") as GameSetup
	if setup == null:
		print("FAIL setup left")
		quit(1)
		return
	if not _labels(game, "(aggressive)", "(settler)"):
		return
	_park_human(setup)
	_reveal_human(setup)
	_clear_view(game)
	game._refresh_board()
	_focus(game, 1)
	for _frame in 4:
		await process_frame
	if not await _save("/opt/cursor/artifacts/ticket34_aggressive.png"):
		return
	_focus(game, 2)
	for _frame in 4:
		await process_frame
	if not await _save("/opt/cursor/artifacts/ticket34_settler.png"):
		return
	print("CAPTURE OK")
	quit(0)


func _labels(game: Node, first: String, second: String) -> bool:
	var score_1 := (game.get_node("%Score1") as Label).text
	var score_2 := (game.get_node("%Score2") as Label).text
	if not score_1.contains(first) or not score_2.contains(second):
		print("FAIL labels '", score_1, "' / '", score_2, "'")
		quit(1)
		return false
	print("PASS labels ", score_1, " / ", score_2)
	return true


func _end_turns(game: Node, count: int) -> bool:
	for _i in count:
		var setup := game.get("setup") as GameSetup
		if setup == null:
			print("FAIL setup missing")
			quit(1)
			return false
		if setup.result != null:
			print("PASS ended early ", setup.result.ending)
			return true
		var before := setup.turn
		var button := game.get_node("%EndTurnButton") as Button
		button.pressed.emit()
		await process_frame
		setup = game.get("setup") as GameSetup
		if setup == null:
			print("FAIL setup missing after End Turn")
			quit(1)
			return false
		if setup.result == null and setup.turn == before:
			button = game.get_node("%EndTurnButton") as Button
			button.pressed.emit()
			await process_frame
			setup = game.get("setup") as GameSetup
		if setup == null or (setup.result == null and setup.turn == before):
			print("FAIL turn did not advance from ", before)
			quit(1)
			return false
		for _frame in 2:
			await process_frame
	return true


func _park_human(setup: GameSetup) -> void:
	for unit in setup.players[setup.human_index].units:
		unit.ap = 0
		unit.order = "skip"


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


func _focus(game: Node, player: int) -> void:
	var setup := game.get("setup") as GameSetup
	if game.has_method("_cancel_advance"):
		game._cancel_advance()
	var cell := Vector2i.ZERO
	var cities := 0
	var military := 0
	for city in setup.cities:
		if city.player == player:
			if cities == 0:
				cell = city.cell
			cities += 1
	for unit in setup.players[player].units:
		if setup.config.unit(unit.unit_type).combatant:
			military += 1
		if cities == 0 and cell == Vector2i.ZERO:
			cell = unit.cell
	print("FOCUS player ", player, " cell ", cell, " cities ", cities, " military ", military)
	var map := game.get_node("%Map") as TileMapLayer
	var camera := game.get_node("%Camera") as Camera2D
	var local: Vector2 = map.map_to_local(cell)
	# Pull the city a little above center so the top bar does not cover it.
	var zoom := 0.95
	camera.zoom = Vector2(zoom, zoom)
	camera.position = local - (Vector2(1280, 620) - Vector2(1280, 720)) / zoom
	game._clamp_camera()
	print("CAMERA ", camera.position, " zoom ", camera.zoom)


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
