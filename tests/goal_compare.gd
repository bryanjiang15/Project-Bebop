extends SceneTree

## Same seed, three profiles. Both rivals use the profile under test.
## Counts turns a goal is picked or held. Prints the counts and GOAL OK.
## Not a search. D6 bases are not retuned from this table.


const SEED := 16016
const TURNS := 40
const PROFILES: PackedStringArray = ["aggressive", "settler", "mage"]
const GOAL_TYPES: PackedStringArray = ["expand", "attack_city", "hunt_army", "defend", "explore"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var rows: Array[Dictionary] = []
	for profile in PROFILES:
		rows.append(_measure(profile))
	for row in rows:
		print("GOAL %s turns %d ending %s expand %d attack_city %d hunt_army %d defend %d explore %d military %d" % [
			row["profile"], int(row["turns"]), str(row["ending"]),
			int(row["expand"]), int(row["attack_city"]), int(row["hunt_army"]),
			int(row["defend"]), int(row["explore"]),
			int(row["attack_city"]) + int(row["hunt_army"]),
		])
	if _directions(rows):
		print("GOAL OK seed %d turns %d" % [SEED, TURNS])
		print("command: godot --headless --path . --script res://tests/goal_compare.gd")
		quit(0)
		return
	print("GOAL FAIL seed %d" % SEED)
	quit(1)


func _measure(profile: String) -> Dictionary:
	print("playing ", profile)
	var dir := "/tmp/bebop-goal-%s" % profile
	SceneDriver.remove_tree(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	GameLog.directory_override = dir
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = true
	cfg.log_directory = dir
	cfg.ai_rival_profiles = PackedStringArray([profile, profile])
	var out := {
		"profile": profile,
		"turns": 0,
		"ending": "no map",
		"expand": 0,
		"attack_city": 0,
		"hunt_army": 0,
		"defend": 0,
		"explore": 0,
	}
	var game := GameSetup.start_with_seed(cfg, SEED)
	if game == null:
		return out
	var turns := 0
	while turns < TURNS and game.result == null:
		for player in game.players:
			if player.human or player.eliminated or game.result != null:
				continue
			RivalAI.play(game, player.index)
		if game.result == null:
			game.end_turn()
		turns += 1
	out["turns"] = turns
	out["ending"] = "" if game.result == null else game.result.ending
	if game.log != null and game.log.active:
		_count_goals(game.log.absolute_path, out)
	elif game.log != null and not game.log.absolute_path.is_empty():
		_count_goals(game.log.absolute_path, out)
	return out


func _count_goals(path: String, out: Dictionary) -> void:
	for event in SceneDriver.log_events(path):
		if str(event.get("event", "")) != "goal":
			continue
		var reason := str(event.get("reason", ""))
		if reason != "picked" and reason != "held":
			continue
		var goal_type := str(event.get("goal", ""))
		if not GOAL_TYPES.has(goal_type):
			continue
		out[goal_type] = int(out[goal_type]) + 1


func _row(rows: Array[Dictionary], profile: String) -> Dictionary:
	for row in rows:
		if str(row["profile"]) == profile:
			return row
	return {}


func _gt(rows: Array[Dictionary], metric: String, higher: String, lower: String) -> bool:
	var a := int(_row(rows, higher).get(metric, 0))
	var b := int(_row(rows, lower).get(metric, 0))
	var ok := a > b
	print("  direction %s %s %d vs %s %d %s" % [metric, higher, a, lower, b, "OK" if ok else "MISS"])
	return ok


func _directions(rows: Array[Dictionary]) -> bool:
	var ok := true
	ok = _gt(rows, "expand", "settler", "aggressive") and ok
	var aggressive_military := int(_row(rows, "aggressive").get("attack_city", 0)) + int(_row(rows, "aggressive").get("hunt_army", 0))
	var settler_military := int(_row(rows, "settler").get("attack_city", 0)) + int(_row(rows, "settler").get("hunt_army", 0))
	var military_ok := aggressive_military > settler_military
	print("  direction attack_city+hunt_army aggressive %d vs settler %d %s" % [aggressive_military, settler_military, "OK" if military_ok else "MISS"])
	ok = military_ok and ok
	# Mage is reported above. It shares the base military and found multipliers, so it is not a required direction.
	return ok
