extends SceneTree

## Headless focus-fire check. Same seed, threat on then off.
## Counts turns where one AI player has two units hit the same enemy, and units removed.
## Prints the counts. It does not fail when the on-count is lower.


const SEED := 16016
const TURNS := 40


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var on := _play(true)
	var off := _play(false)
	if on.is_empty() or off.is_empty():
		quit(1)
		return
	print("FOCUS seed %d turns %d" % [SEED, TURNS])
	print("command: godot --headless --path . --script res://tests/focus_fire.gd")
	print("threat on: focus %d attacks %d units_lost %d played %d result %s" % [on["focus"], on["attacks"], on["lost"], on["played"], on["ending"]])
	print("threat off: focus %d attacks %d units_lost %d played %d result %s" % [off["focus"], off["attacks"], off["lost"], off["played"], off["ending"]])
	print("note: the human index does not build a map; only rivals do")
	quit(0)


func _play(enabled: bool) -> Dictionary:
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	cfg.ai_threat_enabled = enabled
	RivalAI.trace = true
	RivalAI.traced = []
	var game := GameSetup.start_with_seed(cfg, SEED)
	if game == null:
		print("FAIL focus fire could not build seed ", SEED)
		RivalAI.trace = false
		return {}
	var played := 0
	var lost := 0
	var living := _living(game)
	while played < TURNS and game.result == null:
		for player in game.players:
			if game.result != null:
				break
			if player.eliminated:
				continue
			RivalAI.play(game, player.index)
		if game.result == null:
			game.end_turn()
		var broken := SoakInvariants.check(game)
		if not broken.is_empty():
			print("FAIL focus fire threat ", enabled, " turn ", game.turn, " ", broken)
			RivalAI.trace = false
			return {}
		var now := _living(game)
		for id in living.keys():
			if not now.has(id):
				lost += 1
		living = now
		played += 1
	var focus := _focus_count(RivalAI.traced)
	var attacks := RivalAI.traced.size()
	RivalAI.trace = false
	RivalAI.traced = []
	var ending := "none" if game.result == null else game.result.ending
	return {"focus": focus, "attacks": attacks, "lost": lost, "played": played, "ending": ending}


func _living(game: GameSetup) -> Dictionary:
	var ids := {}
	for player in game.players:
		for unit in player.units:
			ids[unit.id] = true
	return ids


func _focus_count(rows: Array) -> int:
	var groups := {}
	for row in rows:
		for target in row["targets"]:
			var key := "%d:%d:%d" % [int(row["turn"]), int(row["player"]), int(target)]
			if not groups.has(key):
				groups[key] = {}
			groups[key][int(row["attacker"])] = true
	var count := 0
	for key in groups.keys():
		if (groups[key] as Dictionary).size() >= 2:
			count += 1
	return count
