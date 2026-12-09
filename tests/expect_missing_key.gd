extends SceneTree

## Expect a non-zero exit. The loader must name the missing key and quit.


func _init() -> void:
	var required := GameConfig.required_paths()
	for path in [
		"ai.goal_min_turns",
		"ai.goal_step_bonus",
		"ai.goal_defend_threat_radius",
		"ai.goal_score_expand",
		"ai.goal_score_attack_city",
		"ai.goal_score_hunt_army",
		"ai.goal_score_defend",
		"ai.goal_score_explore",
		"ai.threat_enabled",
		"ai.threat_danger_pct",
		"ai.threat_move_penalty",
		"ai.threat_target_hex_penalty",
		"ai.focus_wounded_weight",
		"ai.focus_tile_bonus",
		"ai.focus_tile_min_missing_pct",
	]:
		if not required.has(path):
			printerr("FAIL: required_paths missing %s" % path)
			quit(2)
			return
	var data := GameConfig.read_json(GameConfig.PATH)
	var players: Dictionary = (data["players"] as Dictionary).duplicate()
	players.erase("count")
	data["players"] = players
	var cfg: GameConfig = GameConfig.from_dict(data)
	if cfg != null:
		printerr("FAIL: loader returned a config with a missing key")
		quit(2)
		return
	print("loader rejected the missing key")
	quit(1)
