extends SceneTree

## Real-renderer shots of the arcade UI kit at the 2560×1440 project window:
## title, unit selected (archer, Shoot aimed at a rival), city selected.
## Run under xvfb with the GL Compatibility renderer. Not part of CI; the
## PNGs go to /opt/cursor/artifacts and are not committed.

const _SceneDriver := preload("res://tests/scene_driver.gd")
const OUT := "/opt/cursor/artifacts/"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_size_window()
	for _frame in 3:
		await process_frame
	change_scene_to_file("res://scenes/main_menu.tscn")
	var menu := await _SceneDriver.wait_for(self, "res://scripts/view/main_menu.gd")
	if menu == null or not await _save("ticket45_title.png"):
		return
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	var game := await _SceneDriver.wait_for(self, "res://scripts/view/game_view.gd")
	if game == null:
		return
	var setup := game.get("setup") as GameSetup
	var settler := _unit(setup, "settler")
	_SceneDriver.click_cell(game, settler.cell)
	_SceneDriver.order_button(game, "found").pressed.emit()
	if setup.cities.is_empty():
		print("FAIL found")
		quit(1)
		return
	var city: MapCity = setup.cities[0]
	var archer_cell := _free_near(setup, city.cell, 1)
	var archer := setup.spawn_unit(setup.human_index, "archer", archer_cell)
	var target := _free_near(setup, archer_cell, 2)
	var rival := (setup.human_index + 1) % setup.players.size()
	setup.spawn_unit(rival, "warrior", target)
	game.call("_refresh_board")
	_SceneDriver.click_cell(game, archer.cell)
	_SceneDriver.ability_button(game, "shoot").pressed.emit()
	_SceneDriver.hover_cell(game, target)
	if not await _save("ticket45_unit_selected.png"):
		return
	print("UNIT ", (game.get_node("%SelectionTitle") as Label).text, " | ", (game.get_node("%Tooltip") as Label).text.replace("\n", " | "))
	_SceneDriver.press_action(game, "toggle_menu")
	_SceneDriver.click_cell(game, city.cell)
	(game.get_node("%BuildWarrior") as Button).pressed.emit()
	(game.get_node("%BuildScout") as Button).pressed.emit()
	game.get_node("%SpellButtons").get_node("Spell_grow_forest").pressed.emit()
	_SceneDriver.hover_cell(game, _free_near(setup, city.cell, 2))
	if not await _save("ticket45_city_selected.png"):
		return
	print("CITY ", (game.get_node("%CityName") as Label).text, " pop ", (game.get_node("%CityPopulation") as Label).text)
	var state := setup.players[rival]
	state.met = true
	state.attitude_set = true
	state.attitude = -20
	state.attitude_modifiers = [{"id": GameSetup.ATTITUDE_TEMPERAMENT, "amount": -5}]
	game.call("_refresh_board")
	var score := game.get_node("%%Score%d" % rival) as Label
	var motion := InputEventMouseMotion.new()
	motion.position = score.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.warp_mouse(motion.position)
	Input.parse_input_event(motion)
	for _frame in 90:
		await process_frame
	if not await _save("ticket45_attitude_tooltip.png"):
		return
	print("SCORE ", score.text, " | ", score.tooltip_text.replace("\n", " | "))
	print("CAPTURE OK")
	quit(0)


func _unit(setup: GameSetup, type: String) -> PlayerState.UnitState:
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == type:
			return unit
	return null


func _free_near(setup: GameSetup, origin: Vector2i, distance: int) -> Vector2i:
	var center := Hex.offset_to_axial(origin)
	for axial in Hex.ring(center, distance):
		var cell := Hex.axial_to_offset(axial)
		if not setup.map.in_bounds(cell) or setup.map.land_at(cell) == "water":
			continue
		if _occupied(setup, cell) or setup.city_at_cell(cell) != null:
			continue
		return cell
	return origin


func _occupied(setup: GameSetup, cell: Vector2i) -> bool:
	for player in setup.players:
		for unit in player.units:
			if unit.cell == cell:
				return true
	return false


func _size_window() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(2560, 1440))
	DisplayServer.window_set_position(Vector2i(0, 0))


func _save(file: String) -> bool:
	_size_window()
	for _frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.get_width() != 2560:
		print("FAIL framebuffer for ", file)
		quit(1)
		return false
	image.save_png(OUT + file)
	print("WROTE ", OUT + file)
	return true
