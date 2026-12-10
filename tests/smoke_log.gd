extends SceneTree

## Headless smoke for the game log. Not a unit test.
## New Game loads a temp config, casts two spells through the spell bar,
## ends on the score screen, then Restart opens a second file.


const LOG_DIR := "/tmp/bebop-ticket19-smoke"
const CONFIG_PATH := "/tmp/bebop-ticket19-smoke-config.json"
const _SceneDriver = preload("res://tests/scene_driver.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _write_config():
		return
	_SceneDriver.remove_tree(LOG_DIR)
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	GameConfig.path_override = CONFIG_PATH
	change_scene_to_file("res://scenes/main_menu.tscn")
	var menu := await _wait_for("res://scripts/view/main_menu.gd")
	if menu == null:
		return
	var menu_line := (menu.get_node("%DifficultyDescription") as Label).text
	if menu_line != "Normal: no extra starting units.":
		print("FAIL menu difficulty '", menu_line, "'")
		quit(1)
		return
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	var game := await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return
	var setup := game.get("setup") as GameSetup
	if setup == null or setup.log == null or not setup.log.active:
		print("FAIL log did not open")
		quit(1)
		return
	var menu_difficulty := (game.get_node("%DifficultyLabel") as Label).text
	if menu_difficulty != setup.config.difficulty_status_line(setup.difficulty_id) or setup.difficulty_id != "normal":
		print("FAIL menu label '", menu_difficulty, "'")
		quit(1)
		return
	var log_path := setup.log.absolute_path
	if not log_path.begins_with(LOG_DIR) or not FileAccess.file_exists(log_path):
		print("FAIL log path ", log_path)
		quit(1)
		return
	var settler := setup.human_settler_cell()
	_SceneDriver.click_cell(game, settler)
	var found := _SceneDriver.order_button(game, "found")
	if found.disabled:
		print("FAIL found city ", found.tooltip_text)
		quit(1)
		return
	found.pressed.emit()
	if setup.city_count(setup.human_index) != 1:
		print("FAIL no city")
		quit(1)
		return
	var city: MapCity = setup.cities[0]
	if not _cast_through_bar(game, "grow_forest", city.cell):
		return
	# Prefer east, but any on-map neighbor works. An east-edge start used to
	# aim carve_river off the map and flake this smoke.
	var mouth := _on_map_neighbor(setup, city.cell)
	if mouth.x < 0:
		print("FAIL no on-map neighbor for carve_river at ", city.cell)
		quit(1)
		return
	if not _cast_through_bar(game, "carve_river", mouth):
		return
	if _SceneDriver.count_kind(_SceneDriver.log_events(log_path), "cast") != 2:
		print("FAIL cast count")
		quit(1)
		return
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	if is_instance_valid(game):
		var still := game.get("setup") as GameSetup
		if still != null and still.result == null and end.text == "End anyway (Enter)":
			end.pressed.emit()
	var screen := await _wait_for("res://scripts/view/end_screen.gd")
	if screen == null:
		return
	var result := MatchResult.latest
	if result == null or result.rows.is_empty():
		print("FAIL no match result")
		quit(1)
		return
	var shown := (screen.get_node("%LogPath") as Label).text
	var shown_difficulty := (screen.get_node("%DifficultyLabel") as Label).text
	if shown_difficulty != result.difficulty_line or result.difficulty_id != "normal":
		print("FAIL end difficulty '", shown_difficulty, "'")
		quit(1)
		return
	if shown != log_path or shown != result.log_path:
		print("FAIL log label '", shown, "' expected ", log_path)
		quit(1)
		return
	var events := _SceneDriver.log_events(log_path)
	var human_casts := 0
	for event in events:
		if str(event.get("event", "")) == "cast" and int(event.get("player", -1)) == 0:
			human_casts += 1
	var start_event := {}
	for event in events:
		if str(event.get("event", "")) == "start":
			start_event = event
			break
	var logged_players: Array = start_event.get("players", [])
	var expected_profiles: PackedStringArray = ["", "aggressive", "settler"]
	var profiles_ok := logged_players.size() == expected_profiles.size()
	if profiles_ok:
		for i in expected_profiles.size():
			if str((logged_players[i] as Dictionary).get("profile", "missing")) != expected_profiles[i]:
				profiles_ok = false
	if not profiles_ok:
		print("FAIL start profiles ", logged_players)
		quit(1)
		return
	if str(start_event.get("difficulty", "")) != "normal":
		print("FAIL start difficulty ", start_event.get("difficulty", ""))
		quit(1)
		return
	var extras_ok := logged_players.size() == expected_profiles.size()
	if extras_ok:
		for i in logged_players.size():
			var listed: Variant = (logged_players[i] as Dictionary).get("extra_units", null)
			if not (listed is Array) or (listed as Array).size() != 0:
				extras_ok = false
	if not extras_ok:
		print("FAIL start extra units ", logged_players)
		quit(1)
		return
	var goal_events := _SceneDriver.count_kind(events, "goal")
	if goal_events < 1:
		print("FAIL no goal events")
		quit(1)
		return
	print("PASS goal events ", goal_events)
	var threat_events := _SceneDriver.count_kind(events, "threat")
	if threat_events < 1:
		print("FAIL no threat events")
		quit(1)
		return
	var threat_ok := false
	for event in events:
		if str(event.get("event", "")) != "threat":
			continue
		threat_ok = event.has("sources") and event.has("cities") and event.has("units_at_risk") and event.has("player") and event.has("profile")
		if threat_ok:
			break
	if not threat_ok:
		print("FAIL threat event is missing its fields")
		quit(1)
		return
	print("PASS threat events ", threat_events)
	if _SceneDriver.count_kind(events, "start") != 1 or human_casts != 2 or _SceneDriver.count_kind(events, "cast") < 2 or _SceneDriver.count_kind(events, "end") != 1:
		print("FAIL events ", events.size(), " human casts ", human_casts)
		quit(1)
		return
	var end_event: Dictionary = events[events.size() - 1]
	if str(end_event["ending"]) != result.ending or bool(end_event["human_won"]) != result.human_won:
		print("FAIL end event ", end_event.get("ending"), " ", result.ending)
		quit(1)
		return
	var logged_rows: Array = end_event["rows"]
	if logged_rows.size() != result.rows.size():
		print("FAIL row count")
		quit(1)
		return
	for i in result.rows.size():
		var row: Dictionary = logged_rows[i]
		var want := result.rows[i]
		var line := screen.get_node("%ScoreTable").get_node("ScoreLine%d" % want.player) as HBoxContainer
		var text := "" if line == null else (line.get_node("Text") as Label).text
		if text != want.line() or int(row["score"]) != want.score or int(row["tiles"]) != want.tiles or int(row["cities"]) != want.cities or int(row["population"]) != want.population or bool(row["eliminated"]) != want.eliminated or str(row["reason"]) != want.reason:
			print("FAIL row ", i, " '", text, "'")
			quit(1)
			return
	print("PASS log ", log_path, " ", result.ending)
	(screen.get_node("%RestartButton") as Button).pressed.emit()
	var restarted := await _wait_for("res://scripts/view/game_view.gd")
	if restarted == null:
		return
	var second := restarted.get("setup") as GameSetup
	if second == null or second.log == null or not second.log.active:
		print("FAIL restart did not open a log")
		quit(1)
		return
	if second.log.absolute_path == log_path or not FileAccess.file_exists(second.log.absolute_path):
		print("FAIL second log ", second.log.absolute_path)
		quit(1)
		return
	var second_events := _SceneDriver.log_events(second.log.absolute_path)
	var first_events := _SceneDriver.log_events(log_path)
	var second_start := {}
	for event in second_events:
		if str(event.get("event", "")) == "start":
			second_start = event
			break
	if str(second_start.get("difficulty", "")) != "normal":
		print("FAIL restart difficulty ", second_start.get("difficulty", ""))
		quit(1)
		return
	if _SceneDriver.count_kind(second_events, "start") != 1 or _SceneDriver.count_kind(second_events, "end") != 0:
		print("FAIL second file is not a fresh start")
		quit(1)
		return
	if _SceneDriver.count_kind(first_events, "end") != 1:
		print("FAIL the finished game lost its end line")
		quit(1)
		return
	if _jsonl_files(LOG_DIR).size() != 2:
		print("FAIL file count ", _jsonl_files(LOG_DIR).size())
		quit(1)
		return
	print("PASS restart ", second.log.absolute_path)
	print("SMOKE LOG OK")
	quit(0)


func _write_config() -> bool:
	var data := GameConfig.read_json(GameConfig.PATH)
	data["turn_limit"] = 1
	(data["players"] as Dictionary)["starting_mana"] = 200
	(data["spells"] as Dictionary)["max_casts_base"] = 2
	var log: Dictionary = data["log"]
	log["enabled"] = true
	log["directory"] = LOG_DIR
	data["log"] = log
	var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file == null:
		print("FAIL cannot write ", CONFIG_PATH)
		quit(1)
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	GameConfig.path_override = CONFIG_PATH
	if GameConfig.load_file() == null:
		print("FAIL temp config did not load")
		quit(1)
		return false
	GameConfig.path_override = ""
	return true


func _on_map_neighbor(setup: GameSetup, cell: Vector2i) -> Vector2i:
	var origin := Hex.offset_to_axial(cell)
	for direction in [
		Hex.EAST, Hex.WEST, Hex.NORTHEAST, Hex.NORTHWEST, Hex.SOUTHEAST, Hex.SOUTHWEST,
	]:
		var next := Hex.axial_to_offset(Hex.neighbor(origin, direction))
		if Hex.in_map(Hex.offset_to_axial(next), setup.config.map_width, setup.config.map_height):
			return next
	return Vector2i(-1, -1)


func _cast_through_bar(game: Node, spell_id: String, cell: Vector2i) -> bool:
	var setup := game.get("setup") as GameSetup
	var before := setup.players[setup.human_index].casts_this_turn
	var button := game.get_node("%SpellButtons").get_node("Spell_%s" % spell_id) as Button
	if button.disabled:
		print("FAIL ", spell_id, " greyed: ", button.tooltip_text)
		quit(1)
		return false
	button.pressed.emit()
	_SceneDriver.click_cell(game, cell)
	if setup.players[setup.human_index].casts_this_turn != before + 1:
		print("FAIL ", spell_id, " did not cast")
		quit(1)
		return false
	print("PASS cast ", spell_id, " at ", cell)
	return true


func _jsonl_files(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file_name in DirAccess.get_files_at(path):
		if file_name.ends_with(".jsonl"):
			out.append(file_name)
	return out


func _wait_for(script_path: String) -> Node:
	return await _SceneDriver.wait_for(self, script_path, 80)
