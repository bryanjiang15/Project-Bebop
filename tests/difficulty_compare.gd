extends SceneTree

## One seed, three difficulty levels, 40 turns.
## The human founds every settler that can found at the start, then does not act.
## Rivals play. Prints city counts, the turn of each rival's second city,
## and units lost. Start rosters are required. The 40-turn counts are not.
## Not a search and not a retune.


const SEED := 16016
const TURNS := 40
const LEVELS: PackedStringArray = ["easy", "normal", "hard"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("command: godot --headless --path . --script res://tests/difficulty_compare.gd")
	print("seed %d turns %d" % [SEED, TURNS])
	var ok := true
	for level in LEVELS:
		if not _measure(level):
			ok = false
	if ok:
		print("DIFFICULTY OK seed %d turns %d" % [SEED, TURNS])
		quit(0)
		return
	print("DIFFICULTY FAIL seed %d" % SEED)
	quit(1)


func _measure(level: String) -> bool:
	print("playing ", level)
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	GameSetup.chosen_difficulty = ""
	var game := GameSetup.start_with_seed(cfg, SEED, level)
	if game == null:
		print("DIFFICULTY %s no map" % level)
		return false
	var start_ok := _start_ok(game, level)
	var spawned := _start_units(game)
	var losses: Array[int] = []
	losses.resize(game.players.size())
	losses.fill(0)
	var second: Array[int] = []
	second.resize(game.players.size())
	second.fill(-1)
	var human_founded := _found_humans(game)
	_note_second(game, second, game.turn)
	var turns := 0
	var ending := ""
	while turns < TURNS and game.result == null:
		for player in game.players:
			if player.human or player.eliminated or game.result != null:
				continue
			var before_units := _unit_snapshot(game)
			var before_cities := _city_ids(game)
			RivalAI.play(game, player.index)
			_note_losses(game, before_units, before_cities, losses)
			_note_second(game, second, game.turn)
		if game.result == null:
			var turn_now := game.turn
			var end_units := _unit_snapshot(game)
			var end_cities := _city_ids(game)
			game.end_turn()
			_note_losses(game, end_units, end_cities, losses)
			_note_second(game, second, turn_now)
		turns += 1
	if game.result != null:
		ending = game.result.ending
	var human_lost := losses[game.human_index]
	var rival_lost := 0
	for player in game.players:
		if player.human:
			continue
		rival_lost += losses[player.index]
	var parts: PackedStringArray = []
	for player in game.players:
		var second_turn := second[player.index]
		var second_text := "none" if second_turn < 0 else str(second_turn)
		parts.append("p%d cities %d second_city %s units_lost %d" % [player.index, game.city_count(player.index), second_text, losses[player.index]])
	print("DIFFICULTY %s turns %d ending %s human_founded %d spawn_units %s human_units_lost %d rival_units_lost %d %s" % [
		level, turns, ending, human_founded, spawned, human_lost, rival_lost, " ".join(parts),
	])
	return start_ok


func _start_ok(game: GameSetup, level: String) -> bool:
	var human := _type_line(game, game.human_index)
	var rivals_ok := true
	for player in game.players:
		if player.human:
			continue
		var line := _type_line(game, player.index)
		if level == "hard":
			rivals_ok = rivals_ok and line == "settler,warrior,settler,warrior"
		else:
			rivals_ok = rivals_ok and line == "settler,warrior"
	var human_ok := human == "settler,warrior"
	if level == "easy":
		human_ok = human == "settler,warrior,settler,warrior"
	if human_ok and rivals_ok:
		return true
	print("DIFFICULTY %s bad start human %s" % [level, human])
	return false


func _start_units(game: GameSetup) -> String:
	var parts: PackedStringArray = []
	for player in game.players:
		parts.append(str(player.units.size()))
	return ",".join(parts)


func _found_humans(game: GameSetup) -> int:
	var settlers: Array[PlayerState.UnitState] = []
	for unit in game.players[game.human_index].units:
		if unit.unit_type == "settler":
			settlers.append(unit)
	var founded := 0
	for unit in settlers:
		if game.can_found(unit).is_empty() and game.found_city(unit) != null:
			founded += 1
	return founded


func _type_line(game: GameSetup, player: int) -> String:
	var parts: PackedStringArray = []
	for unit in game.players[player].units:
		parts.append(unit.unit_type)
	return ",".join(parts)


func _unit_snapshot(game: GameSetup) -> Dictionary:
	var snap := {}
	for player in game.players:
		for unit in player.units:
			snap[unit.id] = {"owner": unit.owner, "type": unit.unit_type, "cell": unit.cell}
	return snap


func _city_ids(game: GameSetup) -> Dictionary:
	var snap := {}
	for city in game.cities:
		snap[city.id] = true
	return snap


func _note_losses(game: GameSetup, before_units: Dictionary, before_cities: Dictionary, losses: Array[int]) -> void:
	var after := _unit_snapshot(game)
	for id in before_units.keys():
		if after.has(id):
			continue
		var info: Dictionary = before_units[id]
		var founded := false
		if str(info["type"]) == "settler":
			for city in game.cities:
				if before_cities.has(city.id):
					continue
				if city.player == int(info["owner"]) and city.cell == info["cell"]:
					founded = true
					break
		if founded:
			continue
		var owner := int(info["owner"])
		losses[owner] = losses[owner] + 1
	for id in before_units.keys():
		if not after.has(id):
			continue
		var info: Dictionary = before_units[id]
		var now: Dictionary = after[id]
		if int(now["owner"]) == int(info["owner"]):
			continue
		losses[int(info["owner"])] = losses[int(info["owner"])] + 1


func _note_second(game: GameSetup, second: Array[int], turn_number: int) -> void:
	for player in game.players:
		if second[player.index] >= 0:
			continue
		if game.city_count(player.index) >= 2:
			second[player.index] = turn_number
