extends SceneTree

var _passed := 0
var _failed := 0
## The HitFx refresh check needs one idle frame so game.tscn can _ready.
var _deferred_left := 0

const LAND_MIX_TOLERANCE := 0.02


func _init() -> void:
	print("\n=== Project Bebop unit tests ===\n")
	_test_config()
	_test_config_inventory()
	_test_hex_neighbors()
	_test_hex_distance()
	_test_hex_disk_and_ring()
	_test_hex_line()
	_test_axial_offset()
	_test_pixels()
	_test_joined_tiles()
	_test_map_and_fog()
	_test_starts_avoid_volcanic()
	_test_pathfinding()
	_test_movement_and_fog()
	_test_found_city()
	_test_city_economy()
	_test_mana_pool()
	_test_combat()
	_test_ap_and_abilities()
	_test_ability_targets()
	_test_shield_bash()
	_test_volley()
	_test_sprint()
	_test_turn_done()
	_test_orders_queue()
	_test_city_capture()
	_test_spells()
	_test_spell_cap()
	_test_pace_site()
	_test_rival_land_updates()
	_test_land_effects()
	_test_end_turn_key()
	_test_win_loss()
	_test_game_log()
	_test_soak_invariants()
	_test_rival_ai()
	_test_attitude()
	_test_difficulty()
	_test_art_cues()
	_test_event_camera()
	_test_ui_kit()
	_test_empire_yields()
	_test_minimap()
	_deferred_left += 1
	call_deferred("_joined_refresh_after_terrain")
	if _deferred_left == 0:
		_finish_tests()


func _finish_tests() -> void:
	print("\nPassed: %d  Failed: %d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _ok(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  PASS ", message)
	else:
		_failed += 1
		print("  FAIL ", message)


func _test_config() -> void:
	print("[config]")
	var raw: Dictionary = GameConfig.read_json(GameConfig.PATH)
	var cfg: GameConfig = GameConfig.load_file()
	_ok(cfg != null, "config loads")
	if cfg == null:
		return
	var expected := _leaf_list(raw)
	var required := GameConfig.required_paths()
	_ok(_same_set(expected, required), "every config key is required by the loader (%d keys)" % expected.size())
	_ok(_values_match(cfg.to_dict(), raw), "every key round-trips through typed fields")
	_ok(cfg.turn_limit == 50, "turn limit 50")
	_ok(cfg.player_count == 3 and cfg.human_count == 1 and cfg.ai_count == 2, "3 players, 1 human, 2 AI")
	_ok(cfg.map_width == 28 and cfg.map_height == 18, "map 28x18")
	_ok(cfg.start_min_distance == 8, "starts at least 8 apart")
	_ok(is_equal_approx(float(cfg.land_mix["plains"]), 0.35), "plains mix 0.35")
	_ok(is_equal_approx(float(cfg.land_mix["water"]), 0.25), "water mix 0.25")
	_ok(is_equal_approx(float(cfg.land_mix["forest"]), 0.20), "forest mix 0.20")
	_ok(is_equal_approx(float(cfg.land_mix["hills"]), 0.15), "hills mix 0.15")
	_ok(is_equal_approx(float(cfg.land_mix["volcanic"]), 0.05), "volcanic mix 0.05")
	_ok(cfg.land("plains").food == 2 and cfg.land("plains").production == 0 and cfg.land("plains").move_cost == 1, "plains yields")
	_ok(cfg.land("forest").food == 1 and cfg.land("forest").production == 2 and cfg.land("forest").move_cost == 2, "forest yields")
	_ok(cfg.land("hills").move_cost == 2 and is_equal_approx(cfg.land("hills").defense, 0.25), "hills move and defense")
	_ok(not cfg.land("water").passable and cfg.land("water").move_cost == -1, "water impassable")
	_ok(cfg.land("volcanic").production == 3 and cfg.land("volcanic").hazard_damage == 10, "volcanic yield and hazard")
	_ok(cfg.city_center_food == 2 and cfg.city_center_production == 2, "city center yield")
	_ok(cfg.city_mana_base == 2 and cfg.city_mana_per_population_divisor == 2, "mana 2 + floor(pop/2)")
	_ok(cfg.starting_mana == 10, "starting mana 10")
	_ok(cfg.growth_base == 8 and cfg.growth_per_population == 4 and cfg.food_per_population == 2, "growth")
	_ok(cfg.border_start_radius == 1 and cfg.border_turns_per_growth == 4 and cfg.border_max_radius == 3, "borders")
	_ok(cfg.city_min_distance == 3, "city distance 3")
	_ok(cfg.unit("settler").cost == 27 and cfg.unit("scout").cost == 13 and cfg.unit("warrior").cost == 20 and cfg.unit("archer").cost == 30, "unit costs")
	_ok(cfg.granary_cost == 33 and cfg.mana_well_cost == 40 and cfg.lumber_mill_cost == 33, "building costs")
	_ok(cfg.granary_food == 2 and cfg.mana_well_mana == 2 and cfg.lumber_mill_production_per_adjacent_forest == 1, "building effects")
	_ok(cfg.spell("grow_forest").spell_name == "Grow Forest" and cfg.spell("grow_forest").radius == 1 and cfg.spell("grow_forest").mana == 10 and cfg.spell("grow_forest").range == 3 and cfg.spell("grow_forest").cooldown == 2, "grow forest")
	_ok(cfg.spell("raise_hills").mana == 13 and cfg.spell("raise_hills").cooldown == 3, "raise hills")
	_ok(cfg.spell("carve_river").length == 4 and cfg.spell("carve_river").mana == 17 and cfg.line_length == 4, "carve river line of 4")
	_ok(cfg.spell("ignite").mana == 23 and cfg.spell("ignite").range == 2 and cfg.spell("ignite").cooldown == 5, "ignite")
	_ok(cfg.spell("restore_plains").mana == 7 and cfg.spell("restore_plains").land == "plains", "restore plains")
	_ok(cfg.max_casts_base == 1 and cfg.max_casts_cities_per_step == 3 and cfg.max_casts_limit == 2 and cfg.spell_range_from == "owned_tile", "spell cap from owned tiles")
	_ok(cfg.unit("scout").hp == 50 and cfg.unit("scout").attack == 5 and cfg.unit("scout").ap == 3, "scout")
	_ok(cfg.unit("warrior").hp == 100 and cfg.unit("warrior").attack == 20 and cfg.unit("warrior").defense == 20, "warrior")
	_ok(cfg.unit("archer").attack == 25 and cfg.unit("archer").defense == 12 and cfg.unit("archer").ap == 2, "archer")
	_ok(cfg.unit("warrior").ap == 2 and cfg.unit("settler").ap == 2 and cfg.unit("scout").ap == 3, "AP is scout 3 and 2 for every other unit")
	_ok(cfg.unit("settler").abilities.is_empty(), "the settler has no abilities")
	_ok(cfg.unit("warrior").abilities.size() == 2 and cfg.unit("warrior").abilities[0] == "strike" and cfg.unit("warrior").abilities[1] == "shield_bash" and cfg.unit("scout").abilities.size() == 2 and cfg.unit("scout").abilities[0] == "strike" and cfg.unit("scout").abilities[1] == "sprint", "warrior opens with Strike then Shield Bash, and the scout opens with Strike then Sprint")
	_ok(cfg.unit("archer").abilities.size() == 2 and cfg.unit("archer").abilities[0] == "shoot" and cfg.unit("archer").abilities[1] == "volley", "archer opens with Shoot then Volley")
	_ok(cfg.ability("strike").ability_name == "Strike" and cfg.ability("strike").target == "enemy" and cfg.ability("strike").area == "single" and cfg.ability("strike").melee and cfg.ability("strike").range == 1 and cfg.ability("strike").ap_cost == 1 and cfg.ability("strike").cooldown == 0 and cfg.ability("strike").effect == "damage" and is_equal_approx(cfg.ability("strike").damage_multiplier, 1.0) and cfg.ability("strike").deals_counter and cfg.ability("strike").push_distance == 0, "strike")
	_ok(not cfg.ability("shoot").melee and cfg.ability("shoot").range == 2 and cfg.ability("shoot").ability_name == "Shoot" and cfg.ability("shoot").ap_cost == 1 and not cfg.ability("shoot").deals_counter and cfg.ability("shoot").push_distance == 0, "shoot")
	var bash := cfg.ability("shield_bash")
	_ok(bash.ability_name == "Shield Bash" and bash.target == "enemy" and bash.area == "single" and bash.melee and bash.range == 1 and bash.ap_cost == 1 and bash.cooldown == 2 and bash.effect == "damage" and is_equal_approx(bash.damage_multiplier, 0.5) and not bash.deals_counter and bash.push_distance == 1, "shield bash")
	var volley := cfg.ability("volley")
	_ok(volley.ability_name == "Volley" and volley.target == "tile" and volley.area == "radius" and volley.radius == 1 and not volley.melee and volley.range == 2 and volley.ap_cost == 1 and volley.cooldown == 3 and volley.effect == "damage" and is_equal_approx(volley.damage_multiplier, 0.5) and not volley.deals_counter and volley.push_distance == 0, "volley")
	var sprint := cfg.ability("sprint")
	_ok(sprint.ability_name == "Sprint" and sprint.target == "self" and sprint.range == 0 and sprint.area == "single" and sprint.ap_cost == 1 and sprint.cooldown == 3 and sprint.effect == "move" and sprint.ap_bonus == 2 and sprint.movement_only, "sprint")
	_ok(cfg.ability("strike").ap_bonus == 0 and not cfg.ability("strike").movement_only and volley.ap_bonus == 0 and not volley.movement_only, "damage abilities omit the move fields")
	_ok(cfg.ability("strike").radius == 0 and cfg.ability("shoot").radius == 0 and bash.radius == 0, "single abilities omit radius")
	_ok(GameConfig.ability_errors(raw).is_empty(), "the shipped ability table validates")
	_ok(not cfg.unit("settler").combatant and cfg.unit("settler").population_cost == 1 and cfg.unit("settler").min_city_size == 2, "settler")
	_ok(cfg.combat_base_damage == 30 and is_equal_approx(cfg.strength_exponent_base, 1.04), "damage formula")
	_ok(cfg.min_damage == 5 and cfg.max_damage == 60, "damage clamp")
	_ok(not cfg.hp_reduces_strength and cfg.counter_uses_defender_strength, "strength rules")
	_ok(is_equal_approx(cfg.hills_defense_multiplier, 1.25), "hills multiply defense by 1.25")
	_ok(cfg.unit_heal == 10 and cfg.city_hp == 100 and cfg.city_defense == 15 and cfg.city_heal == 10, "healing and city combat")
	_ok(cfg.score_per_tile == 1 and cfg.score_per_city == 10 and cfg.score_per_population == 3, "score weights")
	_ok(cfg.buildings_on_worked_tiles and cfg.one_building_per_tile and cfg.buildings_not_on_city_center and cfg.water_destroys_building, "building flags")
	_ok(cfg.spells_require_revealed_target and not cfg.spells_change_tile_ownership, "spell flags")
	_ok(cfg.ai_obeys_fog and cfg.unit_vision == 2 and cfg.city_vision_beyond_border == 2, "fog")
	_ok(cfg.map_seed == 0, "seed 0 rolls a seed at new game")
	_ok(cfg.human_index == 0, "human index 0")
	_ok(cfg.starting_units.size() == 2 and cfg.starting_units[0] == "settler" and cfg.starting_units[1] == "warrior", "starting units are settler then warrior")
	_ok(cfg.player_colors.size() == cfg.player_count, "one color per player")
	_ok(cfg.city_names.size() == cfg.player_count and not (cfg.city_names[0] as PackedStringArray).is_empty(), "one city-name list per player")
	_ok(cfg.start_quality_radius == 2 and cfg.start_quality_min == 10, "start land quality")
	_ok(cfg.fog_hidden.size() == 4 and cfg.fog_dim.size() == 4, "fog colors")
	_ok(cfg.allow_enter_over_budget_if_mp_left, "over-budget move")
	_ok(cfg.shortfall_drains_bar and cfg.starve_population_min == 1, "starvation")
	_ok(cfg.volcanic_flat and cfg.volcanic_damage == 10 and cfg.volcanic_can_kill and cfg.volcanic_timing == "end_of_owner_turn", "flat volcanic damage")
	_ok(cfg.borders_can_claim_water and not cfg.can_claim_owned_tiles, "border claim flags")
	_ok(cfg.skip_enabled and cfg.fortify_enabled and is_equal_approx(cfg.fortify_defense_bonus, 0.25), "skip and fortify")
	_ok(cfg.end_turn_warns_if_unordered, "end turn warning flag")
	_ok(cfg.tie_order.size() == 3 and cfg.tie_order[0] == "tiles" and cfg.tie_order[1] == "cities" and cfg.tie_order[2] == "human_loses", "tie break")
	_ok(is_equal_approx(cfg.capture_hp_fraction, 0.5) and cfg.capture_population_loss == 1 and cfg.capture_population_min == 1, "capture resets")
	_ok(cfg.city_heals_if_not_attacked, "a city heals only when it was not attacked")
	_ok(cfg.unit("warrior").can_capture and not cfg.unit("scout").can_capture and not cfg.unit("archer").can_capture and not cfg.unit("settler").can_capture, "only a warrior can capture a city")
	_ok(cfg.only_target_must_be_in_range and cfg.drop_off_map and cfg.city_center_never_terraformed, "line and terraforming limits")
	_ok(cfg.one_unit_per_tile and cfg.capture_lone_settler, "one unit per tile")
	_ok(cfg.spawn_on_city_center and cfg.spawn_nearest_free_if_blocked and cfg.heal_only_if_idle, "spawn and heal")
	_ok(cfg.settler_population_taken_when_finished, "settler pop cost timing")
	_ok(cfg.skip_water_if_land_unit_present and cfg.cooldown_uses_caster_turns, "water skip and cooldown")
	_ok(cfg.ranged_takes_no_counter and cfg.melee_captures_city and cfg.archers_can_zero_city_hp, "combat capture flags")
	_ok(is_equal_approx(cfg.camera_default_zoom, 0.72), "camera default zoom")
	_ok(is_equal_approx(cfg.camera_auto_advance_delay_sec, 0.4) and is_equal_approx(cfg.camera_pan_sec, 0.25), "auto-advance pause and pan")
	_ok(is_equal_approx(cfg.camera_event_focus_linger_sec, 1.5) and is_equal_approx(cfg.camera_event_focus_pan_sec, 0.3), "event focus linger and pan")
	_ok(cfg.log_enabled, "logging is on")
	_ok(cfg.log_directory == "user://logs", "log directory is user://logs")
	var again: GameConfig = GameConfig.load_file()
	_ok(again != cfg and again.turn_limit == cfg.turn_limit and is_equal_approx(again.camera_default_zoom, cfg.camera_default_zoom), "load reads the file again")
	var broken: Dictionary = raw.duplicate(true)
	var spells: Dictionary = broken["spells"]
	spells.erase("max_casts_base")
	broken["spells"] = spells
	var missing := GameConfig.missing_paths(broken)
	_ok(missing.has("spells.max_casts_base"), "missing max_casts_base is reported")
	var step_broken: Dictionary = raw.duplicate(true)
	(step_broken["spells"] as Dictionary).erase("max_casts_cities_per_step")
	_ok(GameConfig.missing_paths(step_broken).has("spells.max_casts_cities_per_step"), "missing max_casts_cities_per_step is reported")
	var limit_broken: Dictionary = raw.duplicate(true)
	(limit_broken["spells"] as Dictionary).erase("max_casts_limit")
	_ok(GameConfig.missing_paths(limit_broken).has("spells.max_casts_limit"), "missing max_casts_limit is reported")
	_ok(not GameConfig.required_paths().has("spells.casts_per_turn"), "casts_per_turn is not a required path")
	var spell_broken: Dictionary = raw.duplicate(true)
	var grow: Dictionary = (spell_broken["spells"] as Dictionary)["grow_forest"]
	grow.erase("mana")
	_ok(GameConfig.missing_paths(spell_broken).has("spells.grow_forest.mana"), "missing spell cost is reported")
	var capture_broken: Dictionary = raw.duplicate(true)
	var warrior_stats: Dictionary = (capture_broken["units"] as Dictionary)["warrior"]
	warrior_stats.erase("can_capture")
	_ok(GameConfig.missing_paths(capture_broken).has("units.warrior.can_capture"), "missing can_capture is reported")
	var missing_log: Dictionary = raw.duplicate(true)
	(missing_log["log"] as Dictionary).erase("enabled")
	_ok(GameConfig.missing_paths(missing_log).has("log.enabled"), "missing log.enabled is reported")
	var missing_dir: Dictionary = raw.duplicate(true)
	(missing_dir["log"] as Dictionary).erase("directory")
	_ok(GameConfig.missing_paths(missing_dir).has("log.directory"), "missing log.directory is reported")
	var ai_keys: PackedStringArray = [
		"ai.enabled",
		"ai.military_target",
		"ai.explore_radius",
		"ai.found_radius",
		"ai.max_unit_steps",
		"ai.settle_threat",
		"ai.weight_damage",
		"ai.weight_kill",
		"ai.weight_city_damage",
		"ai.weight_counter",
		"ai.weight_open_push",
		"ai.weight_capture",
		"ai.weight_found",
		"ai.weight_closer",
		"ai.weight_explore",
		"ai.weight_sprint",
		"ai.weight_improve",
		"ai.weight_worsen",
		"ai.weight_volcanic",
		"ai.improve_lands",
		"ai.worsen_lands",
		"ai.min_spell_score",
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
		"ai.attitude_enabled",
		"ai.attitude_clamp",
		"ai.attitude_hostile_max",
		"ai.attitude_wary_max",
		"ai.attitude_friendly_min",
		"ai.attitude_targeting_city",
		"ai.attitude_targeting_army",
		"ai.attitude_near_hexes",
		"ai.attitude_near_penalty",
		"ai.attitude_ahead_pct",
		"ai.attitude_ahead_penalty",
		"ai.attitude_grievance_hit",
		"ai.attitude_grievance_kill",
		"ai.attitude_grievance_city_hit",
		"ai.attitude_grievance_city_capture",
		"ai.attitude_grievance_cap",
		"ai.attitude_grievance_decay",
	]
	for path in ai_keys:
		_ok(GameConfig.missing_paths(_without_key(raw, path)).has(path), "missing %s is reported" % path)
	var profile_paths: PackedStringArray = ["ai.rival_profiles"]
	for profile_name in GameConfig.AI_PROFILE_IDS:
		for field in GameConfig.AI_PROFILE_FIELDS:
			profile_paths.append("ai.profiles.%s.%s" % [profile_name, field])
		profile_paths.append("ai.profiles.%s.attitude_base" % profile_name)
	for path in profile_paths:
		_ok(GameConfig.missing_paths(_without_key(raw, path)).has(path), "missing %s is reported" % path)
	var no_profiles: Dictionary = raw.duplicate(true)
	(no_profiles["ai"] as Dictionary).erase("profiles")
	_ok(GameConfig.missing_paths(no_profiles).has("ai.profiles.balanced.weight_found"), "missing ai.profiles is reported")
	var dropped_field: Dictionary = raw.duplicate(true)
	(((dropped_field["ai"] as Dictionary)["profiles"] as Dictionary)["mage"] as Dictionary).erase("weight_worsen")
	_ok(GameConfig.missing_paths(dropped_field).has("ai.profiles.mage.weight_worsen"), "a missing profile field is reported")
	var short_list: Dictionary = raw.duplicate(true)
	(short_list["ai"] as Dictionary)["rival_profiles"] = ["aggressive"]
	_ok(_error_has(GameConfig.profile_errors(short_list), "one profile per non-human"), "a short rival_profiles list fails")
	var unknown_profile: Dictionary = raw.duplicate(true)
	(unknown_profile["ai"] as Dictionary)["rival_profiles"] = ["aggressive", "nope"]
	_ok(_error_has(GameConfig.profile_errors(unknown_profile), "unknown profile"), "an unknown profile name fails")
	_ok(cfg.difficulty_default == "normal", "difficulty defaults to normal")
	_ok(_string_list(cfg.difficulty_order) == "easy,normal,hard", "difficulty order is easy, normal, hard")
	_ok(cfg.difficulty_label(cfg.difficulty_order[0]) == "Easy" and cfg.difficulty_label(cfg.difficulty_order[1]) == "Normal" and cfg.difficulty_label(cfg.difficulty_order[2]) == "Hard", "the menu lists Easy, Normal, Hard in that order")
	_ok(_string_list(cfg.extra_units_for("easy", false)).is_empty() and _string_list(cfg.extra_units_for("easy", true)) == "settler,warrior", "easy gives the human the head start")
	_ok(_string_list(cfg.extra_units_for("normal", false)).is_empty() and _string_list(cfg.extra_units_for("normal", true)).is_empty(), "normal adds no units")
	_ok(_string_list(cfg.extra_units_for("hard", false)) == "settler,warrior" and _string_list(cfg.extra_units_for("hard", true)).is_empty(), "hard gives each rival the head start")
	_ok(cfg.difficulty_select_line("hard") == "Hard: each rival starts with 1 extra settler and 1 extra warrior.", "the hard line is built from the lists")
	_ok(cfg.difficulty_status_line("easy") == "Difficulty: Easy. You start with 1 extra settler and 1 extra warrior.", "the easy line names the human grant")
	_ok(cfg.difficulty_status_line("normal") == "Difficulty: Normal. No extra starting units.", "normal spells out an empty grant")
	var difficulty_paths: PackedStringArray = ["difficulty.default", "difficulty.order"]
	for level_id in GameConfig.DIFFICULTY_IDS:
		for field in GameConfig.DIFFICULTY_FIELDS:
			difficulty_paths.append("difficulty.levels.%s.%s" % [level_id, field])
	for path in difficulty_paths:
		_ok(GameConfig.missing_paths(_without_key(raw, path)).has(path), "missing %s is reported" % path)
	var bad_default: Dictionary = raw.duplicate(true)
	(bad_default["difficulty"] as Dictionary)["default"] = "nope"
	_ok(_error_has(GameConfig.difficulty_errors(bad_default), "not a level"), "an unknown difficulty default fails")
	var bad_unit: Dictionary = raw.duplicate(true)
	(((bad_unit["difficulty"] as Dictionary)["levels"] as Dictionary)["hard"] as Dictionary)["rival_extra_units"] = ["dragon"]
	_ok(_error_has(GameConfig.difficulty_errors(bad_unit), "unknown unit"), "an unknown extra unit id fails")
	var bad_order: Dictionary = raw.duplicate(true)
	(bad_order["difficulty"] as Dictionary)["order"] = ["easy", "hard"]
	_ok(_error_has(GameConfig.difficulty_errors(bad_order), "exactly the defined levels"), "a short difficulty.order fails")
	var unknown_order: Dictionary = raw.duplicate(true)
	(unknown_order["difficulty"] as Dictionary)["order"] = ["easy", "normal", "nope"]
	_ok(_error_has(GameConfig.difficulty_errors(unknown_order), "unknown level"), "an unknown difficulty.order id fails")
	_ok(GameConfig.difficulty_errors(raw).is_empty(), "the shipped difficulty table validates")
	_ok(cfg.ai_enabled and cfg.ai_military_target == 3 and cfg.ai_explore_radius == 4, "ai defaults")
	_ok(cfg.ai_profile_name(0).is_empty() and cfg.ai_profile_name(1) == "aggressive" and cfg.ai_profile_name(2) == "settler", "shipped rivals are aggressive then settler")
	var ability_keys: PackedStringArray = [
		"abilities.strike.name",
		"abilities.strike.target",
		"abilities.strike.range",
		"abilities.strike.area",
		"abilities.strike.ap_cost",
		"abilities.strike.cooldown",
		"abilities.strike.effect",
		"abilities.strike.damage_multiplier",
		"abilities.strike.melee",
		"abilities.strike.deals_counter",
		"abilities.strike.push_distance",
		"abilities.shoot.name",
		"abilities.shoot.target",
		"abilities.shoot.range",
		"abilities.shoot.area",
		"abilities.shoot.ap_cost",
		"abilities.shoot.cooldown",
		"abilities.shoot.effect",
		"abilities.shoot.damage_multiplier",
		"abilities.shoot.melee",
		"abilities.shoot.deals_counter",
		"abilities.shoot.push_distance",
		"abilities.shield_bash.name",
		"abilities.shield_bash.target",
		"abilities.shield_bash.range",
		"abilities.shield_bash.area",
		"abilities.shield_bash.ap_cost",
		"abilities.shield_bash.cooldown",
		"abilities.shield_bash.effect",
		"abilities.shield_bash.damage_multiplier",
		"abilities.shield_bash.melee",
		"abilities.shield_bash.deals_counter",
		"abilities.shield_bash.push_distance",
		"abilities.volley.name",
		"abilities.volley.target",
		"abilities.volley.range",
		"abilities.volley.area",
		"abilities.volley.radius",
		"abilities.volley.ap_cost",
		"abilities.volley.cooldown",
		"abilities.volley.effect",
		"abilities.volley.damage_multiplier",
		"abilities.volley.melee",
		"abilities.volley.deals_counter",
		"abilities.volley.push_distance",
		"abilities.sprint.name",
		"abilities.sprint.target",
		"abilities.sprint.range",
		"abilities.sprint.area",
		"abilities.sprint.ap_cost",
		"abilities.sprint.cooldown",
		"abilities.sprint.effect",
		"abilities.sprint.ap_bonus",
		"abilities.sprint.movement_only",
		"units.scout.ap",
		"units.scout.abilities",
		"units.warrior.ap",
		"units.warrior.abilities",
		"units.archer.ap",
		"units.archer.abilities",
		"units.settler.ap",
		"units.settler.abilities",
	]
	for path in ability_keys:
		_ok(GameConfig.missing_paths(_without_key(raw, path)).has(path), "missing %s is reported" % path)
	var unknown_effect := _without_key(raw, "abilities.strike.effect")
	(unknown_effect["abilities"]["strike"] as Dictionary)["effect"] = "explode"
	_ok(_error_has(GameConfig.ability_errors(unknown_effect), "effect"), "an unknown effect fails loudly")
	var unknown_target: Dictionary = raw.duplicate(true)
	(unknown_target["abilities"]["strike"] as Dictionary)["target"] = "ally"
	_ok(_error_has(GameConfig.ability_errors(unknown_target), "target"), "an unknown target fails loudly")
	var unknown_area: Dictionary = raw.duplicate(true)
	(unknown_area["abilities"]["strike"] as Dictionary)["area"] = "cone"
	_ok(_error_has(GameConfig.ability_errors(unknown_area), "area"), "an unknown area fails loudly")
	var radius_without: Dictionary = raw.duplicate(true)
	(radius_without["abilities"]["strike"] as Dictionary)["area"] = "radius"
	_ok(_error_has(GameConfig.ability_errors(radius_without), "radius"), "a radius area requires radius")
	var unknown_id: Dictionary = raw.duplicate(true)
	(unknown_id["units"]["warrior"] as Dictionary)["abilities"] = ["nope"]
	_ok(_error_has(GameConfig.ability_errors(unknown_id), "unknown id"), "an ability id that does not exist fails loudly")
	var unknown_archer: Dictionary = raw.duplicate(true)
	(unknown_archer["units"]["archer"] as Dictionary)["abilities"] = ["nope"]
	_ok(_error_has(GameConfig.ability_errors(unknown_archer), "unknown id"), "an archer ability id that does not exist fails loudly")
	var unknown_scout: Dictionary = raw.duplicate(true)
	(unknown_scout["units"]["scout"] as Dictionary)["abilities"] = ["nope"]
	_ok(_error_has(GameConfig.ability_errors(unknown_scout), "unknown id"), "a scout ability id that does not exist fails loudly")
	_ok(_error_has(GameConfig.ability_errors(_without_key(raw, "abilities.shield_bash.deals_counter")), "deals_counter"), "missing deals_counter fails loudly")
	_ok(_error_has(GameConfig.ability_errors(_without_key(raw, "abilities.shield_bash.push_distance")), "push_distance"), "missing push_distance fails loudly")
	var bad_counter: Dictionary = raw.duplicate(true)
	(bad_counter["abilities"]["strike"] as Dictionary)["deals_counter"] = "yes"
	_ok(_error_has(GameConfig.ability_errors(bad_counter), "deals_counter"), "deals_counter must be a bool")
	var bad_push: Dictionary = raw.duplicate(true)
	(bad_push["abilities"]["shield_bash"] as Dictionary)["push_distance"] = "one"
	_ok(_error_has(GameConfig.ability_errors(bad_push), "push_distance"), "push_distance must be an int")
	_ok(_error_has(GameConfig.ability_errors(_without_key(raw, "abilities.volley.radius")), "radius"), "missing volley radius fails loudly")
	var bad_radius: Dictionary = raw.duplicate(true)
	(bad_radius["abilities"]["volley"] as Dictionary)["radius"] = "wide"
	_ok(_error_has(GameConfig.ability_errors(bad_radius), "radius"), "radius must be an int")
	var negative_radius: Dictionary = raw.duplicate(true)
	(negative_radius["abilities"]["volley"] as Dictionary)["radius"] = -1
	_ok(_error_has(GameConfig.ability_errors(negative_radius), "radius"), "radius cannot be negative")
	var move_missing: Dictionary = raw.duplicate(true)
	move_missing["abilities"]["dash"] = {
		"name": "Dash",
		"target": "self",
		"range": 0,
		"area": "single",
		"ap_cost": 1,
		"cooldown": 0,
		"effect": "move",
	}
	_ok(_error_has(GameConfig.ability_errors(move_missing), "ap_bonus"), "a move ability requires ap_bonus")
	(move_missing["abilities"]["dash"] as Dictionary)["ap_bonus"] = 2
	_ok(_error_has(GameConfig.ability_errors(move_missing), "movement_only"), "a move ability requires movement_only")
	var bad_bonus: Dictionary = raw.duplicate(true)
	(bad_bonus["abilities"]["sprint"] as Dictionary)["ap_bonus"] = "two"
	_ok(_error_has(GameConfig.ability_errors(bad_bonus), "ap_bonus"), "ap_bonus must be an int")
	var bad_only: Dictionary = raw.duplicate(true)
	(bad_only["abilities"]["sprint"] as Dictionary)["movement_only"] = "yes"
	_ok(_error_has(GameConfig.ability_errors(bad_only), "movement_only"), "movement_only must be a bool")
	_ok(_error_has(GameConfig.ability_errors(_without_key(raw, "abilities.sprint.ap_bonus")), "ap_bonus"), "missing sprint ap_bonus fails loudly")
	_ok(_error_has(GameConfig.ability_errors(_without_key(raw, "abilities.sprint.movement_only")), "movement_only"), "missing sprint movement_only fails loudly")


func _test_config_inventory() -> void:
	print("[config inventory]")
	var raw: Dictionary = GameConfig.read_json(GameConfig.PATH)
	var cfg: GameConfig = GameConfig.load_file()
	_ok(cfg != null, "shipped config loads for the inventory")
	if cfg == null:
		return
	var required := GameConfig.required_paths()
	var present := _leaf_list(raw)
	_ok(_same_set(present, required), "every required path is in the shipped file and every shipped path is required")
	var rows := _config_checklist()
	for label in rows.keys():
		var paths: Array = rows[label]
		for path in paths:
			var key := str(path)
			_ok(required.has(key) and present.has(key), "%s -> %s" % [label, key])
	_ok(cfg.ai_max_unit_steps == 8 and cfg.ai_found_radius == 5 and cfg.ai_explore_radius == 4, "step cap, found radius, and explore radius stay distinct")
	_ok(cfg.ai_goal_min_turns == 3 and cfg.ai_goal_step_bonus == 12 and cfg.ai_goal_defend_threat_radius == 3, "goal duration, step bonus, and defend radius")
	_ok(cfg.ai_threat_enabled and cfg.ai_threat_danger_pct == 100 and cfg.ai_threat_move_penalty == 60 and cfg.ai_threat_target_hex_penalty == 2, "threat map defaults")
	_ok(cfg.ai_focus_wounded_weight == 40 and cfg.ai_focus_tile_bonus == 24 and cfg.ai_focus_tile_min_missing_pct == 30, "focus fire defaults")
	_ok(cfg.ai_attitude_enabled and cfg.ai_attitude_clamp == 100 and cfg.ai_attitude_hostile_max == -40 and cfg.ai_attitude_wary_max == -10 and cfg.ai_attitude_friendly_min == 10, "attitude clamp and level cutoffs")
	_ok(cfg.ai_attitude_targeting_city == -30 and cfg.ai_attitude_targeting_army == -20 and cfg.ai_attitude_near_hexes == 6 and cfg.ai_attitude_near_penalty == -10, "attitude targeting and neighbor")
	_ok(cfg.ai_attitude_ahead_pct == 25 and cfg.ai_attitude_ahead_penalty == -10 and cfg.ai_attitude_grievance_hit == 4 and cfg.ai_attitude_grievance_kill == 15, "attitude ahead and grievance hits")
	_ok(cfg.ai_attitude_grievance_city_hit == 6 and cfg.ai_attitude_grievance_city_capture == 40 and cfg.ai_attitude_grievance_cap == 60 and cfg.ai_attitude_grievance_decay == 3, "attitude city grievance and decay")
	_ok(cfg.ai_attitude_base(1) == -25 and cfg.ai_attitude_base(2) == 15 and cfg.ai_attitude_base(0) == 0, "aggressive and settler bases, human has none")
	_ok(int(cfg.ai_profiles["balanced"]["attitude_base"]) == 0 and int(cfg.ai_profiles["mage"]["attitude_base"]) == 0, "balanced and mage bases are 0")
	_ok(GameConfig.attitude_errors(raw).is_empty(), "shipped attitude thresholds are in order")
	var swapped: Dictionary = raw.duplicate(true)
	(swapped["ai"] as Dictionary)["attitude_hostile_max"] = 10
	(swapped["ai"] as Dictionary)["attitude_friendly_min"] = -40
	_ok(_error_has(GameConfig.attitude_errors(swapped), "thresholds"), "attitude thresholds out of order fail the load")
	_ok(cfg.ai_goal_score_expand == 45 and cfg.ai_goal_score_attack_city == 40 and cfg.ai_goal_score_hunt_army == 35 and cfg.ai_goal_score_defend == 80 and cfg.ai_goal_score_explore == 15, "goal base scores")
	_ok(_string_list(cfg.ai_improve_lands) == "forest,hills,plains", "improve lands are forest, hills, plains")
	_ok(_string_list(cfg.ai_worsen_lands) == "water,volcanic", "worsen lands are water and volcanic")
	_ok(cfg.land("volcanic").hazard_damage == 10 and cfg.volcanic_damage == 10, "both volcanic damage fields stay, at the shipped 10")
	var source := FileAccess.get_file_as_string("res://scripts/core/rival_ai.gd")
	_ok(not source.contains("const _STEPS") and not source.contains("const _FOUND_RADIUS") and not source.contains("const _IMPROVE") and not source.contains("const _WORSEN"), "the old AI step, found, and land-list constants are gone")
	_spot_check_config_reads(cfg)
	_ai_limits_come_from_config()


func _config_checklist() -> Dictionary:
	return {
		"Turn limit": ["turn_limit"],
		"Players": ["players.count", "players.human", "players.ai"],
		"Map size": ["map.width", "map.height", "map.start_min_distance"],
		"Map land mix": ["map.land_mix.plains", "map.land_mix.water", "map.land_mix.forest", "map.land_mix.hills", "map.land_mix.volcanic"],
		"Plains": ["land.plains.food", "land.plains.production", "land.plains.move_cost", "land.plains.defense"],
		"Forest": ["land.forest.food", "land.forest.production", "land.forest.move_cost", "land.forest.defense"],
		"Hills": ["land.hills.food", "land.hills.production", "land.hills.move_cost", "land.hills.defense"],
		"Water": ["land.water.food", "land.water.production", "land.water.move_cost", "land.water.passable"],
		"Volcanic ground": ["land.volcanic.food", "land.volcanic.production", "land.volcanic.move_cost", "land.volcanic.hazard_damage", "volcanic.damage"],
		"City center yield": ["city.center_food", "city.center_production"],
		"City mana": ["city.mana_base", "city.mana_per_population_divisor", "buildings.mana_well_mana"],
		"Starting mana": ["players.starting_mana"],
		"Growth threshold": ["city.growth_base", "city.growth_per_population", "city.food_per_population"],
		"Borders": ["city.border_start_radius", "city.border_turns_per_growth", "city.border_max_radius"],
		"Minimum city distance": ["city.min_distance"],
		"Production costs": ["units.settler.cost", "units.scout.cost", "units.warrior.cost", "units.archer.cost", "buildings.costs.granary", "buildings.costs.mana_well", "buildings.costs.lumber_mill"],
		"Building effects": ["buildings.granary_food", "buildings.mana_well_mana", "buildings.lumber_mill_production_per_adjacent_forest"],
		"Spell: Grow Forest": ["spells.grow_forest.radius", "spells.grow_forest.mana", "spells.grow_forest.range", "spells.grow_forest.cooldown", "spells.grow_forest.land"],
		"Spell: Raise Hills": ["spells.raise_hills.radius", "spells.raise_hills.mana", "spells.raise_hills.range", "spells.raise_hills.cooldown", "spells.raise_hills.land"],
		"Spell: Carve River": ["spells.carve_river.length", "spells.carve_river.mana", "spells.carve_river.range", "spells.carve_river.cooldown", "spells.carve_river.land"],
		"Spell: Ignite": ["spells.ignite.radius", "spells.ignite.mana", "spells.ignite.range", "spells.ignite.cooldown", "spells.ignite.land"],
		"Spell: Restore Plains": ["spells.restore_plains.radius", "spells.restore_plains.mana", "spells.restore_plains.range", "spells.restore_plains.cooldown", "spells.restore_plains.land"],
		"Spell cap": ["spells.max_casts_base", "spells.max_casts_cities_per_step", "spells.max_casts_limit"],
		"Range measured from": ["spells.range_from"],
		"Scout": ["units.scout.hp", "units.scout.attack", "units.scout.ap", "units.scout.cost"],
		"Warrior": ["units.warrior.hp", "units.warrior.attack", "units.warrior.ap", "units.warrior.cost"],
		"Archer": ["units.archer.hp", "units.archer.attack", "units.archer.defense", "units.archer.ap", "units.archer.cost"],
		"Settler": ["units.settler.hp", "units.settler.ap", "units.settler.cost"],
		"Combat damage": ["combat.base_damage", "combat.strength_exponent_base", "combat.min_damage", "combat.max_damage"],
		"Terrain combat modifiers": ["combat.hills_defense_multiplier", "land.hills.defense"],
		"Unit healing": ["units.heal"],
		"City combat": ["city.hp", "city.defense", "city.heal"],
		"Score weights": ["score.per_tile", "score.per_city", "score.per_population"],
		"Strike": ["abilities.strike.range", "abilities.strike.ap_cost", "abilities.strike.cooldown", "abilities.strike.damage_multiplier", "abilities.strike.melee", "abilities.strike.deals_counter", "abilities.strike.push_distance", "units.warrior.abilities", "units.scout.abilities"],
		"Shoot": ["abilities.shoot.range", "abilities.shoot.ap_cost", "abilities.shoot.cooldown", "abilities.shoot.damage_multiplier", "abilities.shoot.melee", "abilities.shoot.deals_counter", "abilities.shoot.push_distance", "units.archer.abilities"],
		"Shield Bash": ["abilities.shield_bash.range", "abilities.shield_bash.ap_cost", "abilities.shield_bash.cooldown", "abilities.shield_bash.damage_multiplier", "abilities.shield_bash.deals_counter", "abilities.shield_bash.push_distance"],
		"Volley": ["abilities.volley.range", "abilities.volley.radius", "abilities.volley.ap_cost", "abilities.volley.cooldown", "abilities.volley.damage_multiplier", "abilities.volley.deals_counter", "abilities.volley.push_distance"],
		"Sprint": ["abilities.sprint.range", "abilities.sprint.ap_cost", "abilities.sprint.cooldown", "abilities.sprint.ap_bonus", "abilities.sprint.movement_only"],
		"Agreed: building placement": ["buildings.buildings_on_worked_tiles", "buildings.one_per_tile", "buildings.not_on_city_center", "buildings.water_destroys_building"],
		"Agreed: one unit per tile": ["units.one_unit_per_tile", "units.capture_lone_settler", "units.warrior.can_capture", "units.scout.can_capture", "units.archer.can_capture", "units.settler.can_capture"],
		"Agreed: city capture": ["combat.archers_can_zero_city_hp", "combat.melee_captures_city", "city.capture_population_loss", "city.capture_population_min", "city.capture_hp_fraction"],
		"Agreed: line spells": ["spells.line_length", "spells.only_target_must_be_in_range", "spells.drop_off_map", "city.center_never_terraformed", "spells.skip_water_if_land_unit_present"],
		"Agreed: fog": ["fog.unit_vision", "fog.city_vision_beyond_border", "spells.spells_require_revealed_target", "fog.ai_obeys_fog"],
		"Agreed: movement": ["movement.allow_enter_over_budget_if_mp_left"],
		"Agreed: growth": ["growth.shortfall_drains_bar", "growth.starve_population_loss", "growth.starve_population_min", "growth.settler_population_taken_when_finished", "units.settler.population_cost", "units.settler.min_city_size", "units.spawn_on_city_center", "units.spawn_nearest_free_if_blocked"],
		"Agreed: volcanic and healing": ["volcanic.flat", "volcanic.can_kill", "volcanic.timing", "units.heal_only_if_idle", "city.heals_if_not_attacked"],
		"Agreed: mana clock": ["spells.cooldown_uses_caster_turns", "spells.spells_change_tile_ownership"],
		"Agreed: ties and borders": ["ties.order", "borders.can_claim_water", "borders.can_claim_owned_tiles"],
		"Agreed: orders": ["units.skip_enabled", "units.fortify_enabled", "units.fortify_defense_bonus", "units.end_turn_warns_if_unordered"],
		"Agreed: combat flags": ["combat.hp_reduces_strength", "combat.counter_uses_defender_strength", "combat.ranged_takes_no_counter"],
		"Agreed: rival AI": ["ai.enabled", "ai.military_target", "ai.explore_radius", "ai.found_radius", "ai.max_unit_steps", "ai.settle_threat", "ai.weight_damage", "ai.weight_kill", "ai.weight_city_damage", "ai.weight_counter", "ai.weight_open_push", "ai.weight_capture", "ai.weight_found", "ai.weight_closer", "ai.weight_explore", "ai.weight_sprint", "ai.weight_improve", "ai.weight_worsen", "ai.weight_volcanic", "ai.improve_lands", "ai.worsen_lands", "ai.min_spell_score", "ai.goal_min_turns", "ai.goal_step_bonus", "ai.goal_defend_threat_radius", "ai.goal_score_expand", "ai.goal_score_attack_city", "ai.goal_score_hunt_army", "ai.goal_score_defend", "ai.goal_score_explore", "ai.threat_enabled", "ai.threat_danger_pct", "ai.threat_move_penalty", "ai.threat_target_hex_penalty", "ai.focus_wounded_weight", "ai.focus_tile_bonus", "ai.focus_tile_min_missing_pct"],
		"Attitude": ["ai.attitude_enabled", "ai.attitude_clamp", "ai.attitude_hostile_max", "ai.attitude_wary_max", "ai.attitude_friendly_min", "ai.attitude_targeting_city", "ai.attitude_targeting_army", "ai.attitude_near_hexes", "ai.attitude_near_penalty", "ai.attitude_ahead_pct", "ai.attitude_ahead_penalty", "ai.attitude_grievance_hit", "ai.attitude_grievance_kill", "ai.attitude_grievance_city_hit", "ai.attitude_grievance_city_capture", "ai.attitude_grievance_cap", "ai.attitude_grievance_decay"],
		"AI personalities": _personality_paths(),
		"Difficulty": ["difficulty.default", "difficulty.order", "difficulty.levels.easy.label", "difficulty.levels.easy.rival_extra_units", "difficulty.levels.easy.human_extra_units", "difficulty.levels.normal.label", "difficulty.levels.normal.rival_extra_units", "difficulty.levels.normal.human_extra_units", "difficulty.levels.hard.label", "difficulty.levels.hard.rival_extra_units", "difficulty.levels.hard.human_extra_units"],
		"Event camera": ["camera.event_focus_linger_sec", "camera.event_focus_pan_sec"],
	}


func _string_list(values: PackedStringArray) -> String:
	return ",".join(values)


func _spot_check_config_reads(cfg: GameConfig) -> void:
	var combat: GameConfig = GameConfig.load_file()
	var even := Combat.damage(combat, 20.0, 20.0)
	combat.combat_base_damage = 15
	_ok(even == 30 and Combat.damage(combat, 20.0, 20.0) == 15, "combat base damage is read from the config")
	_ok(is_equal_approx(Combat.defender_strength(cfg, 20.0, true, false), 20.0 * cfg.hills_defense_multiplier), "hills defense is read from the config")
	_ok(is_equal_approx(Combat.defender_strength(cfg, 20.0, false, true), 20.0 * (1.0 + cfg.fortify_defense_bonus)), "fortify defense is read from the config")
	_ok(cfg.spell("ignite").mana == 23 and cfg.unit("warrior").ap == 2 and cfg.unit_vision == 2, "spell cost, AP pool, and vision are the config values")
	_ok(ScoreRules.total(cfg, 2, 1, 1) == 2 * cfg.score_per_tile + cfg.score_per_city + cfg.score_per_population, "score weights are read from the config")
	var distance: GameConfig = GameConfig.load_file()
	distance.city_min_distance = 4
	var spaced := _blank_setup("plains", distance)
	var origin := Vector2i(10, 10)
	var home := spaced.found_city(spaced.spawn_unit(0, "settler", origin))
	var near := spaced.spawn_unit(1, "settler", _step(origin, Hex.EAST, 3))
	_ok(home != null and near != null and spaced.can_found(near) == GameSetup.REASON_DISTANCE, "city distance is read from city.min_distance")


func _ai_limits_come_from_config() -> void:
	var tight := _blank_setup("plains")
	tight.config.ai_obeys_fog = false
	tight.config.ai_found_radius = 0
	var origin := Vector2i(10, 10)
	var blocked := tight.found_city(tight.spawn_unit(0, "settler", origin))
	var settler := tight.spawn_unit(1, "settler", _step(origin, Hex.EAST, 2))
	RivalAI.play(tight, 1)
	_ok(blocked != null and settler != null and tight.city_count(1) == 0, "ai.found_radius 0 does not search past the settler's own tile")
	var paced := _blank_setup("plains")
	paced.config.ai_obeys_fog = false
	paced.config.ai_max_unit_steps = 1
	# The step bonus pays every hex a move gains, so a full walk can outscore Sprint.
	# This fixture keeps the bonus off and still proves the one-action cap.
	paced.config.ai_goal_step_bonus = 0
	var runner := paced.spawn_unit(1, "scout", Vector2i(4, 8))
	var quarry := paced.spawn_unit(0, "warrior", _step(Vector2i(4, 8), Hex.EAST, 6))
	var start := runner.cell
	RivalAI.play(paced, 1)
	_ok(quarry != null and runner.cell == start and runner.movement_only, "ai.max_unit_steps 1 sprints and does not also walk")
	var quiet := _blank_setup("plains")
	quiet.config.ai_improve_lands = PackedStringArray()
	var camp := quiet.found_city(quiet.spawn_unit(1, "settler", Vector2i(10, 10)))
	quiet.players[1].mana = 80
	RivalAI.play(quiet, 1)
	_ok(camp != null and quiet.players[1].casts_this_turn == 0 and quiet.players[1].mana == 80, "an empty ai.improve_lands does not cast the improving spell")


func _test_hex_neighbors() -> void:
	print("[neighbors]")
	_ok(Hex.DIRECTIONS.size() == 6, "six directions")
	var origin := Vector2i.ZERO
	var around := Hex.neighbors(origin)
	_ok(around.size() == 6, "six neighbors")
	var seen := {}
	for n in around:
		seen[n] = true
		_ok(Hex.distance(origin, n) == 1, "neighbor %s is distance 1" % n)
	_ok(seen.size() == 6, "neighbors are unique")
	_ok(Hex.neighbor(origin, Hex.EAST) == Vector2i(1, 0), "east")
	_ok(Hex.neighbor(origin, Hex.NORTHEAST) == Vector2i(1, -1), "northeast")
	_ok(Hex.neighbor(origin, Hex.NORTHWEST) == Vector2i(0, -1), "northwest")
	_ok(Hex.neighbor(origin, Hex.WEST) == Vector2i(-1, 0), "west")
	_ok(Hex.neighbor(origin, Hex.SOUTHWEST) == Vector2i(-1, 1), "southwest")
	_ok(Hex.neighbor(origin, Hex.SOUTHEAST) == Vector2i(0, 1), "southeast")
	_ok(Hex.neighbor(Hex.neighbor(origin, Hex.EAST), Hex.WEST) == origin, "east then west")


func _test_hex_distance() -> void:
	print("[distance]")
	_ok(Hex.distance(Vector2i.ZERO, Vector2i.ZERO) == 0, "distance to self")
	_ok(Hex.distance(Vector2i.ZERO, Vector2i(3, -1)) == 3, "distance 3")
	_ok(Hex.distance(Vector2i(2, 2), Vector2i(-1, 4)) == Hex.distance(Vector2i(-1, 4), Vector2i(2, 2)), "symmetric")
	_ok(Hex.distance(Vector2i(1, -2), Vector2i(1, -2)) == 0, "same hex")


func _test_hex_disk_and_ring() -> void:
	print("[disk and ring]")
	var center := Vector2i(4, -2)
	_ok(Hex.disk(center, 0).size() == 1, "radius 0 is the center")
	var one := Hex.disk(center, 1)
	_ok(one.size() == 7, "radius 1 is 7 tiles")
	_ok(one.has(center), "disk contains center")
	for n in Hex.neighbors(center):
		_ok(one.has(n), "disk contains neighbor %s" % n)
	_ok(Hex.disk(center, 2).size() == 19, "radius 2 is 19")
	_ok(Hex.ring(center, 0).size() == 1 and Hex.ring(center, 0)[0] == center, "ring 0")
	var ring1 := Hex.ring(center, 1)
	_ok(ring1.size() == 6, "ring 1 has 6")
	for hex in ring1:
		_ok(Hex.distance(center, hex) == 1, "ring 1 tile at distance 1")
	var ring2 := Hex.ring(center, 2)
	_ok(ring2.size() == 12, "ring 2 has 12")
	for hex in ring2:
		_ok(Hex.distance(center, hex) == 2, "ring 2 tile at distance 2")
	for radius in [0, 1, 2, 3]:
		for hex in Hex.disk(center, radius):
			if Hex.distance(center, hex) > radius:
				_ok(false, "disk leaked %s" % hex)
				return
	_ok(true, "disk radii stay inside the radius")


func _test_hex_line() -> void:
	print("[line]")
	var columns := 28
	var rows := 18
	var east := Hex.line(Vector2i.ZERO, Hex.EAST, 4, columns, rows)
	_ok(east.size() == 4, "line of 4 on the map")
	_ok(east[0] == Vector2i.ZERO and east[3] == Vector2i(3, 0), "line walks east from the target")
	_ok(Hex.line(Vector2i.ZERO, Hex.EAST, 1, columns, rows).size() == 1, "length 1 is the target")
	_ok(Hex.line(Vector2i.ZERO, Hex.EAST, 0, columns, rows).is_empty(), "length 0 is empty")
	var edge := Hex.offset_to_axial(Vector2i(26, 0))
	var clipped := Hex.line(edge, Hex.EAST, 4, columns, rows)
	_ok(clipped.size() == 2, "off-map tiles are dropped")
	_ok(clipped[0] == edge, "clipped line still starts at the target")
	var west_edge := Hex.line(Hex.offset_to_axial(Vector2i(0, 0)), Hex.WEST, 4, columns, rows)
	_ok(west_edge.size() == 1, "west off the map drops the rest")


func _test_axial_offset() -> void:
	print("[axial offset]")
	for row in range(-3, 21):
		for col in range(-3, 31):
			var cell := Vector2i(col, row)
			if Hex.axial_to_offset(Hex.offset_to_axial(cell)) != cell:
				_ok(false, "offset round trip %s" % cell)
				return
	_ok(true, "offset round trip across the map and a margin")
	_ok(Hex.in_map(Hex.offset_to_axial(Vector2i(0, 0)), 28, 18), "origin in map")
	_ok(Hex.in_map(Hex.offset_to_axial(Vector2i(27, 17)), 28, 18), "far corner in map")
	_ok(not Hex.in_map(Hex.offset_to_axial(Vector2i(-1, 0)), 28, 18), "outside column")
	_ok(not Hex.in_map(Hex.offset_to_axial(Vector2i(0, 18)), 28, 18), "outside row")


func _test_pixels() -> void:
	print("[pixels]")
	var tileset: TileSet = load("res://assets/art/bebop_tileset.tres")
	_ok(tileset != null, "art tileset loads")
	if tileset == null:
		return
	_ok(tileset.tile_shape == TileSet.TILE_SHAPE_HEXAGON, "hexagon shape")
	_ok(tileset.tile_layout == TileSet.TILE_LAYOUT_STACKED, "stacked layout")
	_ok(tileset.tile_offset_axis == TileSet.TILE_OFFSET_AXIS_HORIZONTAL, "pointy-top axis")
	_ok(tileset.tile_size == Vector2i(128, 108), "face size is 128x108")
	var terrain := tileset.get_source(0) as TileSetAtlasSource
	var highlight := tileset.get_source(JoinedAutotile.HIGHLIGHT_SOURCE) as TileSetAtlasSource
	_ok(terrain != null and highlight != null, "terrain and highlight sources")
	if terrain == null or highlight == null:
		return
	_ok(terrain.texture.resource_path == "res://assets/art/arcade/joined_plains.png", "terrain atlas is joined_plains.png")
	_ok(terrain.texture.get_size() == Vector2(1024, 928), "joined sheet is 1024x928")
	_ok(terrain.texture_region_size == Vector2i(128, 116), "region is 128x116")
	_ok(terrain.margins == Vector2i.ZERO and terrain.separation == Vector2i.ZERO, "no margin or separation")
	var origin := Vector2i(0, -4)
	for n in 64:
		var data := terrain.get_tile_data(JoinedAutotile.atlas_coords(n), 0)
		if data == null or data.texture_origin != origin:
			_ok(false, "terrain tile %d origin" % n)
			return
	_ok(true, "terrain texture_origin is (0, -4)")
	_ok(highlight.texture.resource_path == "res://assets/art/tile_highlight.png", "highlight is tile_highlight.png")
	_ok(highlight.texture_region_size == Vector2i(128, 116), "highlight region is 128x116")
	var highlight_data := highlight.get_tile_data(Vector2i.ZERO, 0)
	_ok(highlight_data != null and highlight_data.texture_origin == origin, "highlight texture_origin is (0, -4)")
	var size := Vector2(tileset.tile_size)
	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	var centers_ok := true
	for row in 18:
		for col in 28:
			var cell := Vector2i(col, row)
			var center: Vector2 = layer.map_to_local(cell)
			if layer.local_to_map(center) != cell or Hex.pixel_to_offset(center, size) != cell:
				print("    center mismatch ", cell, " local_to_map ", layer.local_to_map(center), " hex ", Hex.pixel_to_offset(center, size))
				centers_ok = false
				break
			if Hex.offset_to_pixel(cell, size).distance_to(center) > 0.01:
				print("    hex_to_pixel mismatch ", cell)
				centers_ok = false
				break
			var axial := Hex.offset_to_axial(cell)
			if Hex.pixel_to_hex(Hex.hex_to_pixel(axial, size), size) != axial:
				print("    axial pixel round trip ", axial)
				centers_ok = false
				break
		if not centers_ok:
			break
	_ok(centers_ok, "every map center matches local_to_map")
	var grid_ok := true
	var max_x := tileset.tile_size.x * 30
	var max_y := int(float(tileset.tile_size.y) * 0.75 * 20.0) + tileset.tile_size.y
	for y in range(-16, max_y, 7):
		for x in range(-16, max_x, 7):
			var pixel := Vector2(float(x) + 0.5, float(y) + 0.5)
			var expected: Vector2i = layer.local_to_map(pixel)
			var got := Hex.pixel_to_offset(pixel, size)
			if got != expected:
				print("    grid mismatch ", pixel, " local_to_map ", expected, " hex ", got)
				grid_ok = false
				break
		if not grid_ok:
			break
	layer.free()
	_ok(grid_ok, "pixel_to_hex matches local_to_map on the art TileSet")


func _test_joined_tiles() -> void:
	print("[joined tiles]")
	var tileset: TileSet = load("res://assets/art/bebop_tileset.tres")
	_ok(tileset != null, "joined tileset loads")
	if tileset == null:
		return
	var sheets: PackedStringArray = []
	for land in JoinedAutotile.LANDS:
		sheets.append("joined_%s.png" % land)
		sheets.append("joined_%s_alt1.png" % land)
		sheets.append("joined_%s_alt2.png" % land)
	_ok(tileset.get_source_count() == 16, "fifteen joined sources plus highlight")
	var sheets_ok := true
	for i in 15:
		var source := tileset.get_source(i) as TileSetAtlasSource
		var path := "res://assets/art/arcade/%s" % sheets[i]
		if source == null or source.texture == null or source.texture.resource_path != path:
			print("    source ", i, " path ", path)
			sheets_ok = false
			break
		if source.texture.get_size() != Vector2(1024, 928) or source.texture_region_size != Vector2i(128, 116):
			sheets_ok = false
			break
		if source.margins != Vector2i.ZERO or source.separation != Vector2i.ZERO:
			sheets_ok = false
			break
		if source.get_tile_data(Vector2i(7, 7), 0) == null:
			sheets_ok = false
			break
	_ok(sheets_ok, "each joined sheet is an 8x8 source of 128x116")
	_ok(JoinedAutotile.alternate(Vector2i(0, 0)) == 0, "hash alternate at (0, 0) is 0")
	_ok(JoinedAutotile.alternate(Vector2i(1, 0)) == 1, "hash alternate at (1, 0) is 1")
	_ok(JoinedAutotile.alternate(Vector2i(0, 1)) == 1, "hash alternate at (0, 1) is 1")
	_ok(JoinedAutotile.alternate(Vector2i(2, 3)) == 0, "hash alternate at (2, 3) is 0")
	_ok(JoinedAutotile.alternate(Vector2i(4, 5)) == JoinedAutotile.alternate(Vector2i(4, 5)), "hash alternate is deterministic")
	_ok(JoinedAutotile.atlas_coords(0) == Vector2i(0, 0) and JoinedAutotile.atlas_coords(63) == Vector2i(7, 7), "variant index maps to atlas coords")

	var layer := TileMapLayer.new()
	layer.tile_set = tileset
	root.add_child(layer)
	var lands := {}
	var terrain_of := func(cell: Vector2i) -> String:
		return str(lands.get(cell, ""))

	var isolated := Vector2i(5, 4)
	lands[isolated] = "plains"
	_ok(JoinedAutotile.joined_index(layer, isolated, terrain_of) == 0, "isolated cell is variant 0")

	lands.clear()
	var surrounded := Vector2i(6, 5)
	lands[surrounded] = "forest"
	for side in JoinedAutotile.SIDES:
		lands[layer.get_neighbor_cell(surrounded, side)] = "forest"
	_ok(JoinedAutotile.joined_index(layer, surrounded, terrain_of) == 63, "surrounded cell is variant 63")

	lands.clear()
	var corner := Vector2i(0, 0)
	lands[corner] = "water"
	lands[layer.get_neighbor_cell(corner, TileSet.CELL_NEIGHBOR_RIGHT_SIDE)] = "water"
	lands[layer.get_neighbor_cell(corner, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE)] = "water"
	_ok(JoinedAutotile.joined_index(layer, corner, terrain_of) == 3, "off-map neighbors count as different")

	var bits_ok := true
	for bit in 6:
		lands.clear()
		var cell := Vector2i(8, 6)
		lands[cell] = "hills"
		lands[layer.get_neighbor_cell(cell, JoinedAutotile.SIDES[bit])] = "hills"
		var got := JoinedAutotile.joined_index(layer, cell, terrain_of)
		if got != (1 << bit):
			print("    bit ", bit, " got ", got)
			bits_ok = false
			break
	_ok(bits_ok, "bit order is clockwise from E")
	layer.queue_free()

	# Fifteen atlas sources draw out of row order unless Map Y-sorts, so the
	# 8 px bottom side wall would paint on top of the row below.
	var packed := load("res://scenes/game.tscn") as PackedScene
	var view := packed.instantiate() as Node
	var map := view.get_node_or_null("%Map") as TileMapLayer
	_ok(map != null and map.y_sort_enabled, "Map TileMapLayer y_sort_enabled covers the 8 px side wall")
	_ok(map != null and map.y_sort_origin == 0, "Map y_sort_origin stays 0 so row r+1 sorts below row r")
	view.free()


func _test_map_and_fog() -> void:
	print("[map and fog]")
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var first := GameSetup.start_with_seed(cfg, 12345)
	var again := GameSetup.start_with_seed(cfg, 12345)
	var other := GameSetup.start_with_seed(cfg, 99991)
	_ok(first != null and again != null and other != null, "seeds build a game")
	if first == null or again == null or other == null:
		return
	_ok(_same_setup(first, again), "same seed -> identical map and starts")
	_ok(first.map.lands != other.map.lands, "different seed -> different map")
	_ok(first.seed_used == 12345, "seed 12345 places starts on the first map (%d)" % first.seed_used)
	var counts := {"plains": 0, "forest": 0, "hills": 0, "water": 0, "volcanic": 0}
	for land_id in first.map.lands:
		counts[land_id] = int(counts[land_id]) + 1
	var total := float(cfg.map_width * cfg.map_height)
	for land_id in GameConfig.LAND_IDS:
		_ok(int(counts[land_id]) > 0, "default config contains %s" % land_id)
		var share := float(counts[land_id]) / total
		var target := float(cfg.land_mix[land_id])
		_ok(absf(share - target) <= LAND_MIX_TOLERANCE, "%s mix %.3f within %.2f of %.2f" % [land_id, share, LAND_MIX_TOLERANCE, target])
	_ok(first.players.size() == 3 and first.unit_total() == cfg.player_count * cfg.starting_units.size(), "3 players each spawn the starting roster")
	_ok(first.players[0].units[0].ap == cfg.unit(first.players[0].units[0].unit_type).ap, "starting units begin with full movement")
	for player in first.players:
		_ok(player.units.size() == cfg.starting_units.size(), "player %d spawned the starting unit list" % player.index)
		var occupied := {}
		for i in player.units.size():
			var unit := player.units[i]
			_ok(unit.unit_type == cfg.starting_units[i], "player %d unit %d is %s" % [player.index, i, cfg.starting_units[i]])
			_ok(first.map.is_passable(unit.cell, cfg), "start %s is passable land" % unit.cell)
			_ok(not occupied.has(unit.cell), "player %d keeps one unit on %s" % [player.index, unit.cell])
			occupied[unit.cell] = true
		var anchor := player.units[0].cell
		var quality := first.map.passable_count(anchor, cfg.start_quality_radius, cfg)
		_ok(quality >= cfg.start_quality_min, "start %s quality %d" % [anchor, quality])
		_ok(player.units.size() >= 2 and player.units[0].cell != player.units[1].cell, "player %d warrior stands on its own tile" % player.index)
		_ok(_is_nearest_open(first, player.units[0].cell, player.units[1].cell), "player %d warrior takes the nearest free non-volcanic tile" % player.index)
		_ok(player.units[1].hp == cfg.unit("warrior").hp and player.units[1].max_hp == cfg.unit("warrior").hp, "player %d warrior starts at full HP" % player.index)
		if player.index == cfg.human_index:
			_ok(player.human, "human index is the human")
		else:
			_ok(not player.human, "player %d is a rival" % player.index)
	for a in first.players.size():
		for b in range(a + 1, first.players.size()):
			var dist := Hex.distance(Hex.offset_to_axial(first.players[a].units[0].cell), Hex.offset_to_axial(first.players[b].units[0].cell))
			_ok(dist >= cfg.start_min_distance, "starts %d and %d are %d apart" % [a, b, dist])
	for player in first.players:
		var origins: Array[Vector2i] = []
		for unit in player.units:
			origins.append(Hex.offset_to_axial(unit.cell))
		for row in first.map.height:
			for col in first.map.width:
				var cell := Vector2i(col, row)
				var dist := 999999
				var axial := Hex.offset_to_axial(cell)
				for origin in origins:
					dist = mini(dist, Hex.distance(origin, axial))
				var state := first.fog.sight(player.index, cell)
				if dist <= cfg.unit_vision:
					if state != FogState.Sight.VISIBLE:
						_ok(false, "player %d should see %s" % [player.index, cell])
						return
				elif state != FogState.Sight.UNREVEALED:
					_ok(false, "player %d should not have seen %s" % [player.index, cell])
					return
	_ok(true, "opening vision matches each starting unit")
	for player in first.players:
		if player.index == first.human_index:
			continue
		var rival_cell := player.units[0].cell
		var dist := Hex.distance(Hex.offset_to_axial(first.human_settler_cell()), Hex.offset_to_axial(rival_cell))
		var visible := first.fog.unit_visible(first.human_index, rival_cell)
		_ok(visible == (dist <= cfg.unit_vision), "rival settler visibility follows vision (dist %d)" % dist)
	_test_fog_memory()
	var all_seeds := true
	for seed_value in range(1, 31):
		var game := GameSetup.start_with_seed(cfg, seed_value)
		if game == null or game.players.size() != cfg.player_count or game.unit_total() != cfg.player_count * cfg.starting_units.size():
			print("    seed failed ", seed_value)
			all_seeds = false
			break
	_ok(all_seeds, "seeds 1..30 all find fair starts")


func _test_fog_memory() -> void:
	var fog := FogState.new()
	fog.resize(10, 8, 2)
	var origin := Vector2i(4, 4)
	var near := Vector2i(5, 4)
	var far := Vector2i(9, 4)
	fog.compute_initial([{"player": 0, "cell": origin, "radius": 2}])
	_ok(fog.sight(0, near) == FogState.Sight.VISIBLE, "tile in radius is visible")
	_ok(fog.sight(0, far) == FogState.Sight.UNREVEALED, "tile outside radius is unrevealed")
	_ok(fog.unit_visible(0, near) and not fog.unit_visible(0, far), "a unit is hidden unless its tile is visible")
	_ok(fog.sight(1, origin) == FogState.Sight.UNREVEALED, "the other player's fog stays unrevealed")
	fog.recompute([{"player": 0, "cell": far, "radius": 2}])
	_ok(fog.sight(0, origin) == FogState.Sight.REVEALED, "leaving a tile keeps it revealed")
	_ok(fog.sight(0, far) == FogState.Sight.VISIBLE, "the new tile is visible")
	_ok(fog.unit_visible(0, far) and not fog.unit_visible(0, origin), "a rival is visible only while in vision")


func _without_key(data: Dictionary, path: String) -> Dictionary:
	var copy: Dictionary = data.duplicate(true)
	var parts := path.split(".")
	var current: Variant = copy
	for index in parts.size() - 1:
		current = (current as Dictionary)[parts[index]]
	(current as Dictionary).erase(parts[parts.size() - 1])
	return copy


func _error_has(errors: PackedStringArray, needle: String) -> bool:
	for line in errors:
		if line.contains(needle):
			return true
	return false


func _blank_setup(fill: String = "plains", cfg: GameConfig = null) -> GameSetup:
	if cfg == null:
		cfg = GameConfig.load_file()
	var map := MapState.create(cfg.map_width, cfg.map_height)
	for row in map.height:
		for col in map.width:
			map.set_land(Vector2i(col, row), fill)
	var game := GameSetup.new()
	game.config = cfg
	game.map = map
	game.turn = 1
	game.human_index = cfg.human_index
	game.fog = FogState.new()
	game.fog.resize(map.width, map.height, cfg.player_count)
	for index in cfg.player_count:
		var player := PlayerState.new()
		player.index = index
		player.human = index == cfg.human_index
		player.color = cfg.player_colors[index]
		player.mana = cfg.starting_mana
		game.players.append(player)
	return game


func _step(cell: Vector2i, direction: int, steps: int) -> Vector2i:
	var axial := Hex.offset_to_axial(cell)
	for _i in steps:
		axial = Hex.neighbor(axial, direction)
	return Hex.axial_to_offset(axial)


func _is_nearest_open(game: GameSetup, anchor: Vector2i, chosen: Vector2i) -> bool:
	if chosen == anchor or not game.map.is_passable(chosen, game.config):
		return false
	if game.map.land_at(chosen) == "volcanic":
		return false
	var taken := {}
	for player in game.players:
		for unit in player.units:
			if unit.cell != chosen:
				taken[unit.cell] = true
	for row in game.map.height:
		for col in game.map.width:
			var cell := Vector2i(col, row)
			if cell == chosen or taken.has(cell) or not game.map.is_passable(cell, game.config):
				continue
			if game.map.land_at(cell) == "volcanic":
				continue
			if CityRules.prefer_near(cell, chosen, anchor):
				return false
	return true


## Ticket 30. Seeds 1327562250 and 71165890 put a starting settler on volcanic
## ground before this check. The sweep must keep every starting unit off that
## land, on the first map, without relaxing distance or quality.
func _test_starts_avoid_volcanic() -> void:
	print("[starting units avoid volcanic]")
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var seeds: Array[int] = [1327562250, 71165890]
	for seed_value in range(1, 201):
		seeds.append(seed_value)
	for seed_value in seeds:
		var game := GameSetup.start_with_seed(cfg, seed_value)
		if not _starting_units_safe(game, cfg, seed_value):
			return
	_ok(true, "repro seeds and 1..200 keep every starting unit off volcanic ground")


func _starting_units_safe(game: GameSetup, cfg: GameConfig, seed_value: int) -> bool:
	if game == null:
		_ok(false, "seed %d places a game" % seed_value)
		return false
	if game.seed_used != seed_value:
		_ok(false, "seed %d retried as %d" % [seed_value, game.seed_used])
		return false
	if game.players.size() != cfg.player_count or game.unit_total() != cfg.player_count * cfg.starting_units.size():
		_ok(false, "seed %d roster %d" % [seed_value, game.unit_total()])
		return false
	for player in game.players:
		if player.units.size() != cfg.starting_units.size():
			_ok(false, "seed %d player %d unit count" % [seed_value, player.index])
			return false
		for i in player.units.size():
			var unit := player.units[i]
			if unit.unit_type != cfg.starting_units[i]:
				_ok(false, "seed %d player %d unit %d is %s" % [seed_value, player.index, i, unit.unit_type])
				return false
			var land := game.map.land_at(unit.cell)
			if land == "volcanic" or land == "water" or not game.map.is_passable(unit.cell, cfg):
				_ok(false, "seed %d player %d %s stands on %s" % [seed_value, player.index, unit.unit_type, land])
				return false
		var quality := game.map.passable_count(player.units[0].cell, cfg.start_quality_radius, cfg)
		if quality < cfg.start_quality_min:
			_ok(false, "seed %d player %d start quality %d" % [seed_value, player.index, quality])
			return false
		if player.units[0].cell == player.units[1].cell or not _is_nearest_open(game, player.units[0].cell, player.units[1].cell):
			_ok(false, "seed %d player %d warrior is not on the nearest free non-volcanic tile" % [seed_value, player.index])
			return false
	for a in game.players.size():
		for b in range(a + 1, game.players.size()):
			var dist := Hex.distance(Hex.offset_to_axial(game.players[a].units[0].cell), Hex.offset_to_axial(game.players[b].units[0].cell))
			if dist < cfg.start_min_distance:
				_ok(false, "seed %d starts %d and %d are %d apart" % [seed_value, a, b, dist])
				return false
	return true


func _test_pathfinding() -> void:
	print("[pathfinding]")
	var origin := Vector2i(8, 8)
	var neighbor := _step(origin, Hex.EAST, 1)
	var two := _step(origin, Hex.EAST, 2)
	var three := _step(origin, Hex.EAST, 3)
	var game := _blank_setup("forest")
	var settler := game.spawn_unit(0, "settler", origin)
	var reach := game.reachable_tiles(settler)
	_ok(game.config.land("forest").move_cost * 2 > settler.ap, "two forests exceed settler movement")
	_ok(reach.has(neighbor) and int(reach[neighbor]) == settler.ap - game.config.land("forest").move_cost, "forest spends its move cost")
	_ok(not reach.has(two), "cannot walk two forests when no points remain")
	game = _blank_setup("plains")
	settler = game.spawn_unit(0, "settler", origin)
	reach = game.reachable_tiles(settler)
	_ok(reach.has(two) and int(reach[two]) == settler.ap - game.config.land("plains").move_cost * 2, "two plains fit in settler movement")
	_ok(not reach.has(three), "three plains do not fit in settler movement")
	game.map.set_land(neighbor, "water")
	reach = game.reachable_tiles(settler)
	_ok(not reach.has(neighbor), "water is impassable")
	_ok(not game.move_unit(settler, neighbor), "move rejects water")
	game = _blank_setup("forest")
	game.map.set_land(origin, "plains")
	settler = game.spawn_unit(0, "settler", origin)
	_ok(game.config.land("forest").move_cost > 1, "forest costs more than one point")
	settler.ap = 1
	reach = game.reachable_tiles(settler)
	_ok(reach.has(neighbor) and int(reach[neighbor]) == 0, "over-budget forest entry ends the move")
	_ok(not reach.has(two), "no step after an over-budget entry")
	game.config.allow_enter_over_budget_if_mp_left = false
	reach = game.reachable_tiles(settler)
	_ok(not reach.has(neighbor), "over-budget entry follows the config flag")
	game = _blank_setup()
	var scout := game.spawn_unit(0, "scout", origin)
	var far := _step(origin, Hex.EAST, game.config.unit("scout").ap)
	var too_far := _step(origin, Hex.EAST, game.config.unit("scout").ap + 1)
	reach = game.reachable_tiles(scout)
	_ok(reach.has(far) and not reach.has(too_far), "scout walks its own movement points")
	var civilian := game.spawn_unit(0, "settler", _step(origin, Hex.NORTHEAST, 1))
	var other := game.spawn_unit(0, "settler", neighbor)
	_ok(civilian != null and other != null, "two settlers on different tiles")
	_ok(not game.reachable_tiles(civilian).has(other.cell), "one unit per tile")
	_ok(game.spawn_unit(0, "settler", other.cell) == null, "spawn rejects a second unit")
	_ok(game.spawn_unit(0, "warrior", other.cell) == null, "a combatant cannot share a tile")
	_ok(game.spawn_unit(0, "scout", other.cell) == null, "a second combatant is rejected")
	var enemy := game.spawn_unit(1, "warrior", _step(origin, Hex.WEST, 1))
	_ok(enemy != null and not game.reachable_tiles(civilian).has(enemy.cell), "cannot enter another player's unit")
	game.config.one_unit_per_tile = false
	_ok(game.spawn_unit(0, "warrior", other.cell) != null, "friendly stacking follows the config flag")
	_ok(game.spawn_unit(0, "boat", origin) == null, "unknown unit type is rejected")


func _test_movement_and_fog() -> void:
	print("[movement and fog]")
	var game := _blank_setup()
	var origin := Vector2i(6, 6)
	var unit := game.spawn_unit(0, "settler", origin)
	var seen := _step(origin, Hex.WEST, game.config.unit_vision)
	_ok(game.fog.sight(0, seen) == FogState.Sight.VISIBLE, "unit vision reaches its radius")
	_ok(game.fog.sight(0, _step(origin, Hex.WEST, game.config.unit_vision + 1)) == FogState.Sight.UNREVEALED, "unit vision stops at its radius")
	var dest := _step(origin, Hex.EAST, 1)
	_ok(game.move_unit(unit, dest), "moves east")
	_ok(unit.cell == dest, "unit arrives")
	_ok(unit.ap == game.config.unit("settler").ap - game.config.land("plains").move_cost, "plains cost is spent")
	_ok(game.fog.sight(0, seen) == FogState.Sight.REVEALED, "left-behind tiles stay revealed and leave vision")
	var ahead := _step(dest, Hex.EAST, game.config.unit_vision)
	_ok(game.fog.sight(0, ahead) == FogState.Sight.VISIBLE, "the move reveals new tiles")
	game.end_turn()
	_ok(game.turn == 2, "end turn advances the turn")
	_ok(unit.ap == game.config.unit("settler").ap, "end turn resets movement")


func _test_found_city() -> void:
	print("[found city]")
	var game := _blank_setup()
	var origin := Vector2i(10, 8)
	var unit := game.spawn_unit(0, "settler", origin)
	var edge_distance := game.config.border_start_radius + game.config.city_vision_beyond_border
	var edge := _step(origin, Hex.EAST, edge_distance)
	var beyond := _step(origin, Hex.EAST, edge_distance + 1)
	_ok(game.fog.sight(0, edge) == FogState.Sight.UNREVEALED, "the settler does not see the future city ring")
	var city := game.found_city(unit)
	_ok(city != null and game.players[0].units.is_empty(), "founding consumes the settler")
	_ok(city.player == 0 and city.population == 1 and city.cell == origin, "city owner, population, and tile")
	_ok(city.radius == game.config.border_start_radius, "territory radius is the founding radius")
	_ok(city.city_name == str((game.config.city_names[0] as PackedStringArray)[0]), "name comes from the player's list")
	_ok(game.territory_cells(city).size() == Hex.disk(Hex.offset_to_axial(origin), city.radius).size(), "claims the whole founding disk")
	_ok(game.owner_at(_step(origin, Hex.EAST, city.radius + 1)) == -1, "territory stops at the founding radius")
	_ok(game.fog.sight(0, edge) == FogState.Sight.VISIBLE, "city vision reveals territory plus the extra radius")
	_ok(game.fog.sight(0, beyond) == FogState.Sight.UNREVEALED, "city vision stops at territory plus radius")
	game = _blank_setup()
	game.config.unit_vision = 1
	origin = Vector2i(8, 8)
	var rival := game.spawn_unit(1, "settler", origin)
	var rival_city := game.found_city(rival)
	var hidden := _step(origin, Hex.EAST, 2)
	_ok(rival_city != null and Hex.distance(Hex.offset_to_axial(origin), Hex.offset_to_axial(hidden)) == 2, "rival city sits two tiles away")
	var human := game.spawn_unit(0, "settler", hidden)
	_ok(game.fog.sight(0, origin) == FogState.Sight.UNREVEALED, "rival city is under fog")
	_ok(game.can_found(human) == GameSetup.REASON_DISTANCE, "distance rejects a fogged city inside 3")
	_ok(game.found_city(human) == null and game.players[0].units.size() == 1, "rejected founding keeps the settler")
	game = _blank_setup()
	origin = Vector2i(8, 8)
	game.found_city(game.spawn_unit(1, "settler", origin))
	var spot := _step(origin, Hex.EAST, game.config.city_min_distance)
	_ok(Hex.distance(Hex.offset_to_axial(origin), Hex.offset_to_axial(spot)) == 3, "spot is exactly the minimum distance")
	human = game.spawn_unit(0, "settler", spot)
	_ok(game.can_found(human).is_empty(), "distance 3 is allowed")
	var second := game.found_city(human)
	_ok(second != null and second.city_name == str((game.config.city_names[0] as PackedStringArray)[0]), "a first city uses the player's first name")
	game = _blank_setup()
	var water_at := Vector2i(4, 4)
	game.map.set_land(water_at, "water")
	human = game.spawn_unit(0, "settler", Vector2i(5, 4))
	human.cell = water_at
	_ok(game.can_found(human) == GameSetup.REASON_WATER, "cannot found on water")
	_ok(game.spawn_unit(0, "settler", water_at) == null, "cannot spawn a settler on water")
	game = _blank_setup()
	game.config.city_min_distance = 1
	origin = Vector2i(8, 8)
	game.found_city(game.spawn_unit(1, "settler", origin))
	var owned := _step(origin, Hex.EAST, 1)
	_ok(game.owner_at(owned) == 1, "rival founding claims the neighbor")
	human = game.spawn_unit(0, "settler", owned)
	_ok(game.can_found(human) == GameSetup.REASON_OWNED, "cannot found on a rival-owned tile")
	game = _blank_setup()
	game.config.borders_can_claim_water = false
	origin = Vector2i(8, 8)
	var shore := _step(origin, Hex.EAST, 1)
	game.map.set_land(shore, "water")
	city = game.found_city(game.spawn_unit(0, "settler", origin))
	_ok(city != null and game.owner_at(shore) == -1 and game.owner_at(origin) == 0, "water claim follows the config flag")
	game = _blank_setup()
	game.config.city_names[0] = PackedStringArray(["Only"])
	var first := game.found_city(game.spawn_unit(0, "settler", Vector2i(2, 2)))
	var later := game.found_city(game.spawn_unit(0, "settler", _step(Vector2i(2, 2), Hex.EAST, game.config.city_min_distance)))
	_ok(first.city_name == "Only" and later.city_name == "Only 2", "names past the list stay unique")


func _test_city_economy() -> void:
	print("[city economy]")
	var cfg: GameConfig = GameConfig.load_file()
	for land_id in GameConfig.LAND_IDS:
		if land_id == "water":
			continue
		var game := _blank_setup(land_id)
		var city := game.found_city(game.spawn_unit(0, "settler", Vector2i(8, 8)))
		var land: GameConfig.LandStats = cfg.land(land_id)
		var y: Dictionary = game.city_yields(city)
		var worked: Array = y["worked"]
		_ok(worked.size() == 1 and not worked.has(city.cell), "%s works one tile besides the center" % land_id)
		_ok(int(y["food"]) == land.food * 2 + cfg.city_center_food, "%s food includes the center and one tile" % land_id)
		_ok(int(y["production"]) == land.production * 2 + cfg.city_center_production, "%s production includes the center and one tile" % land_id)
		city.population = 0
		y = game.city_yields(city)
		_ok((y["worked"] as Array).is_empty(), "%s center is not a worked citizen tile" % land_id)
		_ok(int(y["food"]) == land.food + cfg.city_center_food, "%s center food" % land_id)
		_ok(int(y["production"]) == land.production + cfg.city_center_production, "%s center production" % land_id)
	var water_game := _blank_setup("plains")
	var water_city := water_game.found_city(water_game.spawn_unit(0, "settler", Vector2i(8, 8)))
	for axial in Hex.neighbors(Hex.offset_to_axial(water_city.cell)):
		water_game.map.set_land(Hex.axial_to_offset(axial), "water")
	var water_yield: Dictionary = water_game.city_yields(water_city)
	_ok((water_yield["worked"] as Array)[0] == Vector2i(7, 8), "tied tiles break toward smaller q, then smaller r")
	_ok(int(water_yield["food"]) == cfg.land("plains").food + cfg.city_center_food + cfg.land("water").food, "water yield is worked")
	_ok(int(water_yield["production"]) == cfg.city_center_production, "water adds no production")
	var tie := _blank_setup("hills")
	var tie_city := tie.found_city(tie.spawn_unit(0, "settler", Vector2i(8, 8)))
	tie.map.set_land(Vector2i(9, 8), "volcanic")
	tie.map.set_land(Vector2i(7, 8), "forest")
	var tie_yield: Dictionary = tie.city_yields(tie_city)
	_ok((tie_yield["worked"] as Array)[0] == Vector2i(7, 8), "equal food+production prefers the higher food")
	tie_city.population = 2
	tie_yield = tie.city_yields(tie_city)
	var both: Array = tie_yield["worked"]
	_ok(both.size() == 2 and both[0] == Vector2i(7, 8) and both.has(Vector2i(9, 8)), "the next citizen takes the next tile")
	tie_city.population = 9
	_ok((tie.city_yields(tie_city)["worked"] as Array).size() == 6, "worked tiles stop at the owned ring")
	tie_city.population = 1
	_ok(int(tie.city_yields(tie_city)["mana"]) == cfg.city_mana_base, "mana at population 1")
	tie_city.population = 2
	_ok(int(tie.city_yields(tie_city)["mana"]) == cfg.city_mana_base + 1, "mana gains floor(pop/2)")
	tie_city.population = 5
	_ok(int(tie.city_yields(tie_city)["mana"]) == cfg.city_mana_base + 2, "mana at population 5")
	var growth := _blank_setup("plains")
	var growing := growth.found_city(growth.spawn_unit(0, "settler", Vector2i(8, 8)))
	var surplus := int(growth.city_yields(growing)["surplus"])
	var threshold := int(growth.city_yields(growing)["threshold"])
	var turns_to_grow := int(ceil(float(threshold) / float(surplus)))
	for _i in turns_to_grow - 1:
		growth.end_turn()
	_ok(growing.population == 1 and growing.food_stored == surplus * (turns_to_grow - 1), "surplus fills the growth bar")
	growth.end_turn()
	var remainder := surplus * turns_to_grow - threshold
	_ok(growing.population == 2 and growing.food_stored == remainder, "a full bar grows and keeps the remainder")
	var chain := _blank_setup("plains")
	var chained := chain.found_city(chain.spawn_unit(0, "settler", Vector2i(8, 8)))
	chain.config.growth_base = 2
	chain.config.growth_per_population = 0
	chain.end_turn()
	_ok(chained.population == 3 and chained.food_stored == 0, "leftover food fills the next threshold")
	var starve := _blank_setup("volcanic")
	var hungry := starve.found_city(starve.spawn_unit(0, "settler", Vector2i(8, 8)))
	hungry.population = 3
	hungry.food_stored = 5
	starve.end_turn()
	_ok(hungry.population == 3 and hungry.food_stored == 1, "a shortfall that stays non-negative keeps the population")
	hungry.food_stored = 0
	starve.end_turn()
	_ok(hungry.population == 2 and hungry.food_stored == 0, "an empty bar loses one population")
	hungry.population = 1
	hungry.food_stored = 0
	starve.config.food_per_population = 10
	starve.end_turn()
	_ok(hungry.population == 1 and hungry.food_stored == 0, "starvation stops at the minimum")
	starve.config.shortfall_drains_bar = false
	hungry.population = 3
	hungry.food_stored = 4
	starve.end_turn()
	_ok(hungry.population == 3 and hungry.food_stored == 4, "the shortfall flag can leave the bar alone")
	var borders := _blank_setup("plains")
	var origin := Vector2i(10, 8)
	var home := borders.found_city(borders.spawn_unit(0, "settler", origin))
	var best := _step(origin, Hex.EAST, 2)
	borders.map.set_land(best, "volcanic")
	var owned_before := borders.territory_cells(home).size()
	for _i in 3:
		borders.end_turn()
	_ok(borders.owner_at(best) == -1 and borders.turns_until_border(home) == 1, "the border clock waits out the interval")
	borders.end_turn()
	_ok(borders.territory_cells(home).has(best) and home.radius == 2, "the best yield is claimed and the radius grows")
	_ok(borders.territory_cells(home).size() == owned_before + 1, "one tile is claimed")
	_ok(borders.owner_at(_step(origin, Hex.WEST, 2)) == -1, "a weaker tile waits")
	var seen := _step(origin, Hex.EAST, home.radius + borders.config.city_vision_beyond_border)
	_ok(borders.fog.sight(0, seen) == FogState.Sight.VISIBLE, "city vision follows the new radius")
	var capped := _blank_setup("plains")
	capped.config.border_max_radius = 1
	var capped_city := capped.found_city(capped.spawn_unit(0, "settler", origin))
	var capped_size := capped.territory_cells(capped_city).size()
	for _i in 8:
		capped.end_turn()
	_ok(capped.territory_cells(capped_city).size() == capped_size and capped.turns_until_border(capped_city) == -1, "max radius claims nothing further")
	var crowded := _blank_setup("plains")
	var human_city := crowded.found_city(crowded.spawn_unit(0, "settler", origin))
	var wanted := _step(origin, Hex.EAST, 2)
	crowded.map.set_land(wanted, "volcanic")
	var rival_city := crowded.found_city(crowded.spawn_unit(1, "settler", _step(origin, Hex.EAST, 3)))
	_ok(rival_city != null and crowded.owner_at(wanted) == 1, "a rival already owns the best tile")
	var human_before := crowded.territory_cells(human_city).size()
	for _i in 4:
		crowded.end_turn()
	_ok(crowded.owner_at(wanted) == 1, "borders do not take an owned tile")
	_ok(crowded.territory_cells(human_city).size() == human_before + 1, "the next best free tile is claimed")
	var shore_game := _blank_setup("plains")
	shore_game.config.borders_can_claim_water = false
	shore_game.config.border_max_radius = 1
	shore_game.config.border_turns_per_growth = 1
	var shore_origin := Vector2i(8, 8)
	var shore := _step(shore_origin, Hex.EAST, 1)
	shore_game.map.set_land(shore, "water")
	var shore_city := shore_game.found_city(shore_game.spawn_unit(0, "settler", shore_origin))
	_ok(shore_game.owner_at(shore) == -1, "founding left the water unclaimed")
	shore_game.end_turn()
	_ok(shore_game.owner_at(shore) == -1, "water is skipped while claiming it is off")
	shore_game.config.borders_can_claim_water = true
	shore_game.end_turn()
	_ok(shore_game.territory_cells(shore_city).has(shore), "water is claimed when the flag allows it")
	var queue := _blank_setup("plains")
	var producer := queue.found_city(queue.spawn_unit(0, "settler", Vector2i(8, 8)))
	queue.config.unit("scout").cost = 4
	queue.config.unit("warrior").cost = 30
	_ok(queue.enqueue(producer, "nope") == GameSetup.REASON_UNKNOWN, "unknown items are rejected")
	_ok(queue.enqueue(producer, "scout").is_empty() and queue.enqueue(producer, "warrior").is_empty(), "units enqueue")
	queue.end_turn()
	_ok(producer.queue.size() == 2 and producer.queue[0].item_id == "scout" and producer.production_stored == 2, "production stays on the first item")
	queue.move_queue(producer, 1, -1)
	_ok(producer.queue[0].item_id == "warrior" and producer.production_stored == 2, "reorder keeps stored production on the new head")
	queue.move_queue(producer, 0, 1)
	_ok(producer.queue[0].item_id == "scout", "reorder puts the scout back at the head")
	queue.end_turn()
	_ok(producer.queue.size() == 1 and producer.queue[0].item_id == "warrior" and producer.production_stored == 0, "a finished item advances the queue")
	_ok(_count_units(queue, 0, "scout") == 1 and queue.players[0].units[0].cell == producer.cell, "the scout spawns on the city center")
	queue.end_turn()
	_ok(producer.production_stored == 2, "the next item receives the next turn's production")
	queue.cancel_queue(producer, 0)
	_ok(producer.queue.is_empty() and producer.production_stored == 0, "cancelling the head drops its progress")
	queue.end_turn()
	_ok(producer.production_stored == 0, "an empty queue banks nothing")
	var burst := _blank_setup("volcanic")
	var factory := burst.found_city(burst.spawn_unit(0, "settler", Vector2i(8, 8)))
	burst.config.unit("scout").cost = 4
	burst.config.unit("warrior").cost = 4
	burst.enqueue(factory, "scout")
	burst.enqueue(factory, "warrior")
	burst.end_turn()
	_ok(factory.queue.is_empty() and factory.production_stored == 0, "overflow finishes the next item in the same turn")
	_ok(_count_units(burst, 0, "scout") == 1 and _count_units(burst, 0, "warrior") == 1, "both units spawn")
	var settler_game := _blank_setup("plains")
	var nursery := settler_game.found_city(settler_game.spawn_unit(0, "settler", Vector2i(8, 8)))
	var too_small := settler_game.enqueue(nursery, "settler")
	_ok(too_small == "City must be size %d+" % settler_game.config.unit("settler").min_city_size and nursery.queue.is_empty(), "a size 1 city cannot train a settler")
	nursery.population = 2
	settler_game.config.unit("settler").cost = 2
	_ok(settler_game.enqueue(nursery, "settler").is_empty(), "size 2 can train a settler")
	settler_game.end_turn()
	_ok(nursery.population == 1 and _count_units(settler_game, 0, "settler") == 1, "finishing a settler spends one population and spawns")
	_ok(settler_game.players[0].units[0].cell == nursery.cell, "the new settler uses the open center")
	var blocked := _blank_setup("plains")
	var camp := blocked.found_city(blocked.spawn_unit(0, "settler", Vector2i(8, 8)))
	camp.population = 2
	blocked.spawn_unit(0, "settler", camp.cell)
	blocked.config.unit("settler").cost = 2
	blocked.enqueue(camp, "settler")
	blocked.end_turn()
	_ok(camp.population == 1 and _count_units(blocked, 0, "settler") == 2, "a blocked center still trains the settler")
	var arrived := Vector2i.ZERO
	for unit in blocked.players[0].units:
		if unit.cell != camp.cell:
			arrived = unit.cell
	_ok(arrived == Vector2i(7, 8), "the settler takes the nearest free border tile")
	blocked.config.spawn_nearest_free_if_blocked = false
	camp.population = 2
	blocked.config.unit("settler").cost = 2
	blocked.enqueue(camp, "settler")
	blocked.end_turn()
	_ok(camp.queue.size() == 1 and camp.population == 2 and _count_units(blocked, 0, "settler") == 2, "with no free-tile fallback the settler waits")
	var built := _blank_setup("plains")
	var site := Vector2i(8, 8)
	var town := built.found_city(built.spawn_unit(0, "settler", site))
	var plot := _step(site, Hex.EAST, 1)
	var far := _step(site, Hex.EAST, 3)
	_ok(built.placement_reason(town, "granary", town.cell) == GameSetup.REASON_CENTER, "cannot build on the city center")
	_ok(built.placement_reason(town, "granary", far) == GameSetup.REASON_BORDERS, "cannot build outside the borders")
	_ok(built.placement_reason(town, "granary", Vector2i(-1, -1)) == GameSetup.REASON_BUILD_OFF_MAP, "cannot build off the map")
	_ok(built.enqueue(town, "granary", plot).is_empty(), "granary enqueues on a border tile")
	_ok(built.enqueue(town, "mana_well", plot) == GameSetup.REASON_OCCUPIED, "a queued building reserves its tile")
	built.config.granary_cost = 2
	var food_before := int(built.city_yields(town)["food"])
	built.end_turn()
	_ok(town.buildings.size() == 1 and town.buildings[0].kind == "granary" and town.buildings[0].cell == plot, "granary finishes on that tile")
	_ok(int(built.city_yields(town)["food"]) == food_before + built.config.granary_food, "granary adds its food to the city")
	_ok(built.placement_reason(town, "granary", plot) == GameSetup.REASON_OCCUPIED, "a finished building keeps the tile")
	var second := _step(site, Hex.WEST, 1)
	built.enqueue(town, "granary", second)
	built.end_turn()
	_ok(town.buildings.size() == 2 and int(built.city_yields(town)["food"]) == food_before + built.config.granary_food * 2, "a second granary stacks")
	var wells := _blank_setup("plains")
	var well_city := wells.found_city(wells.spawn_unit(0, "settler", site))
	var mana_before := int(wells.city_yields(well_city)["mana"])
	wells.config.mana_well_cost = 2
	wells.enqueue(well_city, "mana_well", _step(site, Hex.EAST, 1))
	wells.end_turn()
	_ok(int(wells.city_yields(well_city)["mana"]) == mana_before + wells.config.mana_well_mana, "mana well adds city mana")
	var mills := _blank_setup("plains")
	var mill_city := mills.found_city(mills.spawn_unit(0, "settler", site))
	var mill_at := _step(site, Hex.EAST, 1)
	mills.map.set_land(mill_at, "forest")
	var quiet := int(mills.city_yields(mill_city)["production"])
	mills.config.lumber_mill_cost = 2
	mills.enqueue(mill_city, "lumber_mill", mill_at)
	mills.end_turn()
	_ok(int(mills.city_yields(mill_city)["production"]) == quiet, "a mill ignores forest on its own tile")
	var bare := _blank_setup("plains")
	var bare_city := bare.found_city(bare.spawn_unit(0, "settler", site))
	var bare_mill := _step(site, Hex.EAST, 1)
	for direction in [Hex.EAST, Hex.NORTHEAST, Hex.SOUTHEAST]:
		bare.map.set_land(_step(bare_mill, direction, 1), "forest")
	var bare_prod := int(bare.city_yields(bare_city)["production"])
	bare.config.lumber_mill_cost = 2
	bare.enqueue(bare_city, "lumber_mill", bare_mill)
	bare.end_turn()
	var bonus := bare.config.lumber_mill_production_per_adjacent_forest * 3
	_ok(int(bare.city_yields(bare_city)["production"]) == bare_prod + bonus, "lumber mill adds one production per adjacent forest")


func _test_mana_pool() -> void:
	print("[mana pool]")
	var fresh := _blank_setup()
	_ok(fresh.config.starting_mana == 10, "config starting mana is 10")
	for player in fresh.players:
		_ok(player.mana == 10, "player %d starts at 10 mana" % player.index)
		_ok(fresh.mana_per_turn(player.index) == 0, "player %d gains 0 with no cities" % player.index)
	for _i in 3:
		fresh.end_turn()
	for player in fresh.players:
		_ok(player.mana == 10, "player %d stays at 10 with no cities" % player.index)
	var tuned_start: GameConfig = GameConfig.load_file()
	tuned_start.log_enabled = false
	tuned_start.starting_mana = 21
	var started := GameSetup.start_with_seed(tuned_start, 12345)
	_ok(started != null, "tuned starting mana still builds a game")
	if started != null:
		for player in started.players:
			_ok(player.mana == 21, "player %d uses the tuned starting mana" % player.index)
	var rates: Array[int] = [2, 3, 3, 4]
	var rated := _blank_setup()
	var rated_city := rated.found_city(rated.spawn_unit(0, "settler", Vector2i(8, 8)))
	for pop in [1, 2, 3, 4]:
		rated_city.population = pop
		var got := CityRules.city_mana(rated.config, rated_city)
		_ok(got == rates[pop - 1], "mana at population %d is %d" % [pop, rates[pop - 1]])
		_ok(int(rated.city_yields(rated_city)["mana"]) == got, "yields mana matches city_mana at pop %d" % pop)
		_ok(rated.mana_per_turn(0) == got, "one city is the whole per-turn gain at pop %d" % pop)
	var site := Vector2i(8, 8)
	var east := _step(site, Hex.EAST, 1)
	var west := _step(site, Hex.WEST, 1)
	_place_building(rated_city, "mana_well", east)
	_ok(CityRules.city_mana(rated.config, rated_city) == 6, "one mana well adds +2 at population 4")
	_place_building(rated_city, "mana_well", west)
	_ok(CityRules.city_mana(rated.config, rated_city) == 8, "two mana wells add +4")
	rated_city.buildings.pop_back()
	_ok(CityRules.city_mana(rated.config, rated_city) == 6, "removing a well drops the live rate")
	rated_city.buildings.clear()
	rated_city.population = 1
	var second := rated.found_city(rated.spawn_unit(0, "settler", _step(site, Hex.EAST, rated.config.city_min_distance)))
	_ok(second != null, "a second city founds for the sum")
	if second != null:
		second.population = 3
		_ok(rated.mana_per_turn(0) == 2 + 3, "two cities sum their mana")
		rated.config.growth_base = 1000
		var pooled := rated.players[0].mana
		rated.end_turn()
		_ok(rated.players[0].mana == pooled + 5, "one end turn adds the summed snapshot")
		_ok(rated.players[1].mana == 10 and rated.players[2].mana == 10, "rivals with no cities stay at 10")
	var banked := _blank_setup()
	banked.config.growth_base = 1000
	var home := banked.found_city(banked.spawn_unit(0, "settler", site))
	var away := banked.found_city(banked.spawn_unit(1, "settler", _step(site, Hex.EAST, banked.config.city_min_distance)))
	_ok(home != null and away != null, "human and rival cities founded")
	if home == null or away == null:
		return
	home.population = 4
	away.population = 2
	banked.end_turn()
	_ok(banked.players[0].mana == 10 + 4, "the human pool gains its own cities")
	_ok(banked.players[1].mana == 10 + 3, "a rival pool gains its own cities")
	_ok(banked.players[2].mana == 10, "a player with no city gains 0")
	_ok(banked.mana_per_turn(0) == 4 and banked.mana_per_turn(1) == 3, "live rates stay with the current population")
	for _i in 3:
		banked.end_turn()
	_ok(banked.players[0].mana == 10 + 4 * 4, "the pool accumulates over several end turns")
	_ok(banked.players[1].mana == 10 + 3 * 4, "the rival pool accumulates on the same clock")
	var wells := _blank_setup()
	wells.config.growth_base = 1000
	wells.config.mana_well_cost = 2
	var well_city := wells.found_city(wells.spawn_unit(0, "settler", site))
	var plot := _step(site, Hex.EAST, 1)
	_ok(wells.enqueue(well_city, "mana_well", plot).is_empty(), "mana well queues for the timing test")
	var paid := CityRules.city_mana(wells.config, well_city)
	wells.end_turn()
	_ok(well_city.buildings.size() == 1 and well_city.buildings[0].kind == "mana_well", "the well finishes this turn")
	_ok(wells.players[0].mana == 10 + paid, "a well finished this turn is not paid until the next end turn")
	_ok(wells.mana_per_turn(0) == paid + wells.config.mana_well_mana, "the live rate includes the new well immediately")
	wells.end_turn()
	_ok(wells.players[0].mana == 10 + paid + paid + wells.config.mana_well_mana, "the next end turn pays the well")
	var other := _step(site, Hex.WEST, 1)
	wells.enqueue(well_city, "mana_well", other)
	wells.end_turn()
	_ok(well_city.buildings.size() == 2, "a second well finishes")
	_ok(wells.mana_per_turn(0) == paid + wells.config.mana_well_mana * 2, "two finished wells add +4")
	var grown := _blank_setup()
	grown.config.growth_base = 1
	grown.config.growth_per_population = 0
	var growing := grown.found_city(grown.spawn_unit(0, "settler", site))
	var before_growth := CityRules.city_mana(grown.config, growing)
	grown.end_turn()
	_ok(growing.population > 1, "the city grows during the turn")
	_ok(grown.players[0].mana == 10 + before_growth, "mana paid this turn uses the pre-growth population")
	_ok(grown.mana_per_turn(0) == CityRules.city_mana(grown.config, growing), "the rate after the turn uses the new population")
	var custom := _blank_setup()
	custom.config.growth_base = 1000
	custom.config.city_mana_base = 9
	custom.config.city_mana_per_population_divisor = 3
	custom.config.mana_well_mana = 5
	var custom_city := custom.found_city(custom.spawn_unit(0, "settler", site))
	custom_city.population = 4
	_ok(CityRules.city_mana(custom.config, custom_city) == 10, "tuned base and divisor change the rate")
	_place_building(custom_city, "mana_well", _step(site, Hex.EAST, 1))
	_ok(custom.mana_per_turn(0) == 15, "tuned well bonus changes the rate")
	var saved := custom.players[0].mana
	custom.end_turn()
	_ok(custom.players[0].mana == saved + 15, "end turn pays the tuned rate")
	var raw: Dictionary = GameConfig.read_json(GameConfig.PATH)
	var missing_base: Dictionary = raw.duplicate(true)
	var city_block: Dictionary = missing_base["city"]
	city_block.erase("mana_base")
	_ok(GameConfig.missing_paths(missing_base).has("city.mana_base"), "missing city.mana_base is reported")
	var missing_div: Dictionary = raw.duplicate(true)
	(missing_div["city"] as Dictionary).erase("mana_per_population_divisor")
	_ok(GameConfig.missing_paths(missing_div).has("city.mana_per_population_divisor"), "missing mana divisor is reported")
	var missing_well: Dictionary = raw.duplicate(true)
	(missing_well["buildings"] as Dictionary).erase("mana_well_mana")
	_ok(GameConfig.missing_paths(missing_well).has("buildings.mana_well_mana"), "missing mana well bonus is reported")
	var missing_start: Dictionary = raw.duplicate(true)
	(missing_start["players"] as Dictionary).erase("starting_mana")
	_ok(GameConfig.missing_paths(missing_start).has("players.starting_mana"), "missing starting mana is reported")


func _place_building(city: MapCity, kind: String, cell: Vector2i) -> void:
	var building := MapCity.Building.new()
	building.kind = kind
	building.cell = cell
	city.buildings.append(building)


func _count_units(game: GameSetup, player: int, type: String) -> int:
	var count := 0
	for unit in game.players[player].units:
		if unit.unit_type == type:
			count += 1
	return count


func _test_combat() -> void:
	print("[combat]")
	var cfg: GameConfig = GameConfig.load_file()
	_ok(Combat.damage(cfg, 20.0, 20.0) == 30, "equal strength deals 30")
	_ok(Combat.damage(cfg, 0.0, 100.0) == 5, "damage clamps to 5")
	_ok(Combat.damage(cfg, 100.0, 0.0) == 60, "damage clamps to 60")
	_ok(Combat.damage(cfg, 5.0, 20.0) == 17, "scout strength into a warrior is 17")
	_ok(Combat.damage(cfg, 20.0, 5.0) == 54, "warrior strength into a scout is 54")
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	var neighbor := _step(origin, Hex.EAST, 1)
	var attacker := game.spawn_unit(0, "warrior", origin)
	var defender := game.spawn_unit(1, "warrior", neighbor)
	var even := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(bool(even["ok"]) and int(even["damage"]) == 30 and int(even["counter"]) == 30, "melee mirror is 30 and 30")
	attacker.hp = 10
	var wounded := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(wounded["damage"]) == 30 and int(wounded["counter"]) == 30, "HP does not change strength")
	attacker.hp = 100
	game.map.set_land(neighbor, "hills")
	var hills := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(hills["damage"]) == 25 and int(hills["counter"]) == 36, "hills multiply defender strength by 1.25")
	game.config.hills_defense_multiplier = 1.0
	var flat_hills := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(flat_hills["damage"]) == 30 and int(flat_hills["counter"]) == 30, "hills bonus follows the config multiplier")
	game.config.hills_defense_multiplier = 1.25
	game.map.set_land(neighbor, "plains")
	defender.fortified = true
	var fort := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(fort["damage"]) == 25 and int(fort["counter"]) == 36, "fortify adds 25 percent defense")
	game.map.set_land(neighbor, "hills")
	var both := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(both["damage"]) == 19 and int(both["counter"]) == 47, "hills and fortify stack")
	game.config.fortify_defense_bonus = 0.0
	var no_fort := game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(no_fort["damage"]) == 25 and int(no_fort["counter"]) == 36, "fortify bonus follows the config")
	game.config.fortify_defense_bonus = 0.25
	defender.fortified = false
	game.map.set_land(neighbor, "plains")
	var archer := game.spawn_unit(0, "archer", _step(origin, Hex.WEST, 2))
	var shot := game.ability_preview(archer, game.unit_abilities(archer)[0], defender.cell)
	_ok(not bool(shot["ok"]) and str(shot["reason"]) == GameSetup.REASON_RANGE, "archer at distance 3 is out of range")
	var range_tile := _step(neighbor, Hex.EAST, 2)
	archer.cell = range_tile
	game._refresh_fog()
	shot = game.ability_preview(archer, game.unit_abilities(archer)[0], defender.cell)
	_ok(Hex.distance(Hex.offset_to_axial(archer.cell), Hex.offset_to_axial(defender.cell)) == 2, "archer stands at distance 2")
	_ok(bool(shot["ok"]) and int(shot["damage"]) == 36 and int(shot["counter"]) == 0, "archer at range 2 deals 36 and takes no counter")
	var beside := _step(neighbor, Hex.NORTHEAST, 1)
	archer.cell = beside
	game._refresh_fog()
	var adjacent_shot := game.ability_preview(archer, game.unit_abilities(archer)[0], defender.cell)
	_ok(Hex.distance(Hex.offset_to_axial(archer.cell), Hex.offset_to_axial(defender.cell)) == 1, "archer stands next to the defender")
	_ok(bool(adjacent_shot["ok"]) and int(adjacent_shot["counter"]) == 0, "an adjacent archer shot is still ranged")
	var before_archer := archer.hp
	_ok(game.use_ability(archer, game.unit_abilities(archer)[0], defender.cell).is_empty(), "ranged attack resolves")
	_ok(archer.hp == before_archer and defender.hp == 100 - 36 and archer.ap == 0, "ranged attack spends movement and skips counter")
	_ok(archer.cell == beside, "a ranged attacker stays on its tile")
	_ok(game.use_ability(archer, game.unit_abilities(archer)[0], defender.cell) == GameSetup.REASON_AP, "a unit with no moves cannot attack")
	defender.hp = 100
	var foe := game.spawn_unit(1, "archer", _step(origin, Hex.NORTHWEST, 1))
	var melee_archer := game.ability_preview(attacker, game.unit_abilities(attacker)[0], foe.cell)
	_ok(int(melee_archer["damage"]) == 41 and int(melee_archer["counter"]) == 22, "a melee hit uses the archer's defense of 12")
	var scout := game.spawn_unit(1, "scout", _step(origin, Hex.WEST, 2))
	var two := game.ability_preview(attacker, game.unit_abilities(attacker)[0], scout.cell)
	_ok(not bool(two["ok"]), "a warrior cannot melee at distance 2")
	var own := game.spawn_unit(0, "scout", _step(origin, Hex.SOUTHEAST, 1))
	_ok(game.can_use_ability(attacker, game.unit_abilities(attacker)[0], own.cell) == GameSetup.REASON_OWN_UNIT, "cannot attack your own unit")
	var hidden := game.spawn_unit(1, "warrior", _step(origin, Hex.SOUTHEAST, 8))
	_ok(game.can_use_ability(attacker, game.unit_abilities(attacker)[0], hidden.cell) == GameSetup.REASON_UNSEEN, "cannot attack a unit outside vision")
	var settler := game.spawn_unit(1, "settler", _step(origin, Hex.NORTHEAST, 1))
	var settler_mp := attacker.ap
	_ok(game.can_use_ability(attacker, game.unit_abilities(attacker)[0], settler.cell) == GameSetup.REASON_ATTACK_SETTLER, "cannot attack a settler")
	_ok(game.use_ability(attacker, game.unit_abilities(attacker)[0], settler.cell) == GameSetup.REASON_ATTACK_SETTLER and attacker.ap == settler_mp, "a rejected settler attack spends nothing")
	_ok(game.players[1].units.has(settler), "the settler stays on the map")
	defender.hp = 5
	var defender_cell := defender.cell
	var attacker_cell := attacker.cell
	_ok(game.use_ability(attacker, game.unit_abilities(attacker)[0], defender.cell).is_empty(), "a killing melee attack resolves")
	_ok(not game.players[1].units.has(defender), "a unit at 0 HP is removed")
	_ok(attacker.cell == attacker_cell and attacker.cell != defender_cell, "a melee attacker does not advance")
	_ok(attacker.hp == 70 and attacker.ap == 0 and attacker.acted, "counter damage lands and the attack spends the turn")
	attacker.hp = 5
	attacker.ap = 2
	var rival := game.spawn_unit(1, "warrior", defender_cell)
	rival.hp = 5
	_ok(game.use_ability(attacker, game.unit_abilities(attacker)[0], rival.cell).is_empty(), "mutual kill resolves")
	_ok(not game.players[0].units.has(attacker) and not game.players[1].units.has(rival), "both units at 0 HP are removed")
	game.config.ranged_takes_no_counter = false
	var shooter := game.spawn_unit(0, "archer", origin)
	var target := game.spawn_unit(1, "warrior", neighbor)
	var answered := game.ability_preview(shooter, game.unit_abilities(shooter)[0], target.cell)
	_ok(int(answered["counter"]) == 25, "ranged counter follows the config flag")
	print("[orders and healing]")
	game = _blank_setup("plains")
	var idle := game.spawn_unit(0, "warrior", Vector2i(4, 4))
	idle.hp = 50
	game.end_turn()
	_ok(idle.hp == 60, "an idle unit heals 10")
	idle.hp = 95
	game.end_turn()
	_ok(idle.hp == 100, "healing stops at max HP")
	idle.hp = 40
	idle.acted = true
	game.end_turn()
	_ok(idle.hp == 40 and not idle.acted and idle.ap == cfg.unit("warrior").ap, "a unit that acted does not heal, and movement refills")
	idle.hp = 40
	_ok(game.skip_unit(idle) and idle.order == GameSetup.ORDER_SKIP and not idle.acted, "skip is an order and does not count as acting")
	_ok(not game.has_unordered_moves(0), "skip satisfies the end-turn warning")
	game.end_turn()
	_ok(idle.hp == 50 and idle.order.is_empty(), "skip heals, then clears on the next turn")
	_ok(game.has_unordered_moves(0), "a cleared skip warns again while moves remain")
	idle.hp = 40
	_ok(game.fortify_unit(idle) and idle.fortified and idle.order == GameSetup.ORDER_FORTIFY, "fortify sets the defense order")
	_ok(not game.has_unordered_moves(0), "fortify satisfies the end-turn warning")
	game.end_turn()
	_ok(idle.hp == 50 and idle.fortified and idle.order == GameSetup.ORDER_FORTIFY, "fortify heals and persists")
	var stepped := _step(idle.cell, Hex.EAST, 1)
	_ok(game.move_unit(idle, stepped), "a fortified unit can still move")
	_ok(not idle.fortified and idle.order.is_empty() and idle.acted, "moving clears fortify")
	var hp_after_move := idle.hp
	game.end_turn()
	_ok(idle.hp == hp_after_move, "a unit that moved does not heal")
	idle.hp = 40
	idle.acted = true
	game.config.heal_only_if_idle = false
	game.end_turn()
	_ok(idle.hp == 50, "healing ignores the idle rule when the flag is off")
	game.config.heal_only_if_idle = true
	game.config.unit_heal = 3
	idle.hp = 40
	idle.acted = false
	game.end_turn()
	_ok(idle.hp == 43, "heal amount follows the config")
	game.config.end_turn_warns_if_unordered = false
	idle.order = ""
	_ok(not game.has_unordered_moves(0), "the warning flag can turn the check off")
	game.config.end_turn_warns_if_unordered = true
	var partial := game.spawn_unit(0, "settler", Vector2i(8, 8))
	idle.order = GameSetup.ORDER_FORTIFY
	idle.fortified = true
	_ok(game.move_unit(partial, _step(partial.cell, Hex.EAST, 1)), "settler steps once")
	_ok(partial.ap > 0 and game.has_unordered_moves(0), "moves left after a step still need an order")
	partial.ap = 0
	_ok(not game.has_unordered_moves(0), "a unit with no moves left does not warn")


func _test_ap_and_abilities() -> void:
	print("[ap and abilities]")
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	var step := _step(origin, Hex.EAST, 1)
	var foe_cell := _step(step, Hex.EAST, 1)
	var warrior := game.spawn_unit(0, "warrior", origin)
	var enemy := game.spawn_unit(1, "warrior", foe_cell)
	_ok(warrior.ap == 2 and game.move_unit(warrior, step) and warrior.ap == 1, "a plains step spends 1 AP")
	var strike := game.ability_preview(warrior, "strike", foe_cell)
	_ok(bool(strike["ok"]) and int(strike["damage"]) == 30 and int(strike["counter"]) == 30, "Strike after a step still deals 30 and 30")
	_ok(game.use_ability(warrior, "strike", foe_cell).is_empty(), "Strike resolves")
	_ok(warrior.ap == 0 and warrior.acted and warrior.used_ability and warrior.hp == 70 and enemy.hp == 70, "Strike sets AP to 0 and both sides take 30")
	var held_hp := enemy.hp
	_ok(game.use_ability(warrior, "strike", foe_cell) == GameSetup.REASON_AP and enemy.hp == held_hp and warrior.ap == 0, "a unit at 0 AP is refused with the AP reason")
	var scout := game.spawn_unit(0, "scout", _step(foe_cell, Hex.NORTHEAST, 1))
	var scout_hit := game.ability_preview(scout, "strike", enemy.cell)
	_ok(bool(scout_hit["ok"]) and int(scout_hit["damage"]) == 17 and int(scout_hit["counter"]) == 54, "scout Strike into a warrior is 17 and 54")
	var archer := game.spawn_unit(0, "archer", _step(enemy.cell, Hex.EAST, 2))
	game._refresh_fog()
	var shot := game.ability_preview(archer, "shoot", enemy.cell)
	_ok(bool(shot["ok"]) and int(shot["damage"]) == 36 and int(shot["counter"]) == 0, "Shoot at range 2 is 36 and no counter")
	var city := game.found_city(game.spawn_unit(1, "settler", _step(origin, Hex.SOUTHEAST, 4)))
	var city_side := _step(city.cell, Hex.EAST, 1)
	var sieger := game.spawn_unit(0, "warrior", city_side)
	var city_hit := game.ability_preview(sieger, "strike", city.cell)
	var defense := Combat.defender_strength(game.config, float(game.config.city_defense), false, false)
	_ok(bool(city_hit["ok"]) and int(city_hit["damage"]) == Combat.damage(game.config, 20.0, defense) and int(city_hit["counter"]) > 0, "melee Strike on a city keeps counter-damage")
	var city_archer := game.spawn_unit(0, "archer", _step(city.cell, Hex.WEST, 2))
	game._refresh_fog()
	var city_shot := game.ability_preview(city_archer, "shoot", city.cell)
	_ok(bool(city_shot["ok"]) and int(city_shot["counter"]) == 0, "Shoot on a city takes no counter")
	game.config.archers_can_zero_city_hp = false
	city.hp = 10
	_ok(game.use_ability(city_archer, "shoot", city.cell).is_empty() and city.hp == 1, "Shoot cannot zero a city when the flag is off")
	var tired := game.spawn_unit(0, "warrior", Vector2i(2, 2))
	tired.ap = 0
	tired.hp = 40
	var tired_step := _step(tired.cell, Hex.EAST, 1)
	_ok(game.skip_unit(tired) and tired.order == GameSetup.ORDER_SKIP and tired.ap == 0 and not tired.acted, "Skip at 0 AP works and does not count as acting")
	_ok(not game.move_unit(tired, tired_step), "Skip ends the turn, so the unit cannot move")
	game.end_turn()
	_ok(tired.hp == 50, "a unit that skipped still heals")
	var guard := game.spawn_unit(0, "warrior", Vector2i(4, 12))
	guard.ap = 0
	_ok(not game.fortify_unit(guard) and game.fortify_reason(guard) == GameSetup.REASON_AP and not guard.fortified, "Fortify at 0 AP is refused")
	guard.ap = 1
	guard.hp = 40
	_ok(game.fortify_unit(guard) and guard.fortified and guard.ap == 0 and not guard.acted, "Fortify at 1 AP ends the turn")
	_ok(not game.move_unit(guard, _step(guard.cell, Hex.EAST, 1)), "Fortify ends the turn, so the unit cannot move")
	game.end_turn()
	_ok(guard.hp == 50 and guard.fortified, "a unit that fortified still heals and stays fortified")
	var founder := game.spawn_unit(0, "settler", Vector2i(14, 12))
	founder.ap = 0
	_ok(game.can_found(founder) == GameSetup.REASON_AP and game.found_city(founder) == null and game.players[0].units.has(founder), "Found at 0 AP is refused")
	var held := game.found_city(game.spawn_unit(1, "settler", Vector2i(20, 4)))
	var blocked := game.spawn_unit(0, "warrior", _step(held.cell, Hex.EAST, 1))
	var friend := game.spawn_unit(0, "scout", _step(held.cell, Hex.WEST, 2))
	friend.cell = held.cell
	game._refresh_fog()
	_ok(game.can_use_ability(blocked, "strike", held.cell) == GameSetup.REASON_CITY_HELD, "a friendly military unit on a city blocks the city strike")
	var slow_data := GameConfig.read_json(GameConfig.PATH).duplicate(true)
	var slow: Dictionary = (slow_data["abilities"]["strike"] as Dictionary).duplicate(true)
	slow["name"] = "Slow Strike"
	slow["cooldown"] = 2
	slow_data["abilities"]["slow_strike"] = slow
	var listed: Array = (slow_data["units"]["warrior"] as Dictionary)["abilities"]
	listed.append("slow_strike")
	var slow_cfg: GameConfig = GameConfig.from_dict(slow_data)
	var cooled := _blank_setup("plains", slow_cfg)
	var caster := cooled.spawn_unit(0, "warrior", Vector2i(6, 6))
	var dummy := cooled.spawn_unit(1, "warrior", _step(Vector2i(6, 6), Hex.EAST, 1))
	_ok(cooled.use_ability(caster, "slow_strike", dummy.cell).is_empty() and cooled.ability_cooldown_left(caster, "slow_strike") == 2, "a cooldown is stored on the unit")
	caster.ap = 2
	_ok(cooled.can_use_ability(caster, "slow_strike", dummy.cell) == GameSetup.REASON_COOLDOWN, "a cooling ability is refused")
	cooled.end_turn()
	_ok(cooled.ability_cooldown_left(caster, "slow_strike") == 1, "End Turn ticks the ability cooldown once")
	cooled.end_turn()
	_ok(cooled.ability_cooldown_left(caster, "slow_strike") == 0 and cooled.can_use_ability(caster, "slow_strike", dummy.cell).is_empty(), "cooldown 2 is ready after two ticks")
	for effect in ["status", "terraform"]:
		var hook_data := GameConfig.read_json(GameConfig.PATH).duplicate(true)
		hook_data["abilities"]["hook"] = {
			"name": "Hook",
			"target": "enemy",
			"range": 1,
			"area": "single",
			"ap_cost": 1,
			"cooldown": 0,
			"effect": effect,
		}
		var hooks: Array = (hook_data["units"]["warrior"] as Dictionary)["abilities"]
		hooks.append("hook")
		var hook_cfg: GameConfig = GameConfig.from_dict(hook_data)
		var hooked := _blank_setup("plains", hook_cfg)
		var user := hooked.spawn_unit(0, "warrior", Vector2i(8, 2))
		var other := hooked.spawn_unit(1, "warrior", _step(Vector2i(8, 2), Hex.EAST, 1))
		var before_ap := user.ap
		var before_hp := other.hp
		_ok(hooked.use_ability(user, "hook", other.cell) == GameSetup.REASON_NOT_YET and user.ap == before_ap and not user.acted and other.hp == before_hp, "%s is refused and changes nothing" % effect)


func _bash_pair(dir: int = Hex.EAST) -> Array:
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	var foe_cell := _step(origin, dir, 1)
	var dest := _step(origin, dir, 2)
	var warrior := game.spawn_unit(0, "warrior", origin)
	var foe := game.spawn_unit(1, "warrior", foe_cell)
	return [game, warrior, foe, dest, origin]


func _test_shield_bash() -> void:
	print("[shield bash]")
	var cfg: GameConfig = GameConfig.load_file()
	var sample: Array = _bash_pair()
	var sample_game: GameSetup = sample[0]
	var sample_warrior: PlayerState.UnitState = sample[1]
	var sample_foe: PlayerState.UnitState = sample[2]
	if sample_warrior == null or sample_foe == null:
		_ok(false, "bash pair spawned")
		return
	var listed := sample_game.unit_abilities(sample_warrior)
	_ok(listed.size() == 2 and listed[0] == "strike" and listed[1] == "shield_bash", "the warrior lists Strike then Shield Bash")
	var scout := sample_game.spawn_unit(0, "scout", Vector2i(4, 4))
	var scout_ids := sample_game.unit_abilities(scout)
	_ok(scout != null and scout_ids.size() == 2 and scout_ids[0] == "strike" and scout_ids[1] == "sprint", "the scout lists Strike then Sprint")
	var strike := sample_game.ability_preview(sample_warrior, "strike", sample_foe.cell)
	_ok(bool(strike["ok"]) and int(strike["damage"]) == 30 and int(strike["counter"]) == 30 and not bool(strike["push"]), "strike on open ground is still 30 and 30 and does not push")
	sample_game.map.set_land(sample_foe.cell, "hills")
	sample_foe.fortified = true
	var stacked := sample_game.ability_preview(sample_warrior, "strike", sample_foe.cell)
	var stacked_defense := Combat.defender_strength(cfg, 20.0, true, true)
	_ok(int(stacked["damage"]) == Combat.damage(cfg, 20.0, stacked_defense) and int(stacked["counter"]) == Combat.damage(cfg, stacked_defense, 20.0), "strike on hills against a fortified defender is unchanged")
	sample_foe.fortified = false
	sample_game.map.set_land(sample_foe.cell, "plains")
	var bash_hills_land := sample_game.map.land_at(sample_foe.cell)
	sample_game.map.set_land(sample_foe.cell, "hills")
	var bash_hills := sample_game.ability_preview(sample_warrior, "shield_bash", sample_foe.cell)
	var hill_defense := Combat.defender_strength(cfg, 20.0, true, false)
	_ok(bool(bash_hills["ok"]) and int(bash_hills["damage"]) == Combat.damage(cfg, 10.0, hill_defense) and int(bash_hills["counter"]) == 0, "shield bash on hills is strength 10 and no counter")
	sample_game.map.set_land(sample_foe.cell, bash_hills_land)
	for dir in 6:
		var packed: Array = _bash_pair(dir)
		var game: GameSetup = packed[0]
		var warrior: PlayerState.UnitState = packed[1]
		var foe: PlayerState.UnitState = packed[2]
		var dest: Vector2i = packed[3]
		var origin: Vector2i = packed[4]
		if warrior == null or foe == null or not game.map.in_bounds(dest):
			_ok(false, "push direction %d stays on the map" % dir)
			return
		var defense := 20.0
		if dir == Hex.EAST:
			foe.ap = 1
			foe.fortified = true
			foe.order = GameSetup.ORDER_FORTIFY
			defense = Combat.defender_strength(cfg, 20.0, false, true)
		var foe_hp := foe.hp
		var warrior_hp := warrior.hp
		var preview := game.ability_preview(warrior, "shield_bash", foe.cell)
		var expected := Combat.damage(cfg, 10.0, defense)
		_ok(bool(preview["ok"]) and int(preview["damage"]) == expected and int(preview["counter"]) == 0, "shield bash damage is strength 10, direction %d" % dir)
		_ok(bool(preview["push"]) and bool(preview["push_open"]) and preview["push_cell"] == dest and game.push_destination(warrior, foe.cell) == dest, "push destination is directly away, direction %d" % dir)
		_ok(game.use_ability(warrior, "shield_bash", foe.cell).is_empty(), "open bash resolves, direction %d" % dir)
		_ok(foe.cell == dest and warrior.cell == origin, "the target is pushed and the warrior stays, direction %d" % dir)
		_ok(foe.hp == foe_hp - expected and warrior.hp == warrior_hp, "HP matches the preview and there is no counter, direction %d" % dir)
		if dir == Hex.EAST:
			_ok(foe.ap == 1 and foe.fortified and foe.order == GameSetup.ORDER_FORTIFY, "a push does not spend AP or clear Fortify")
	var blocked_water: Array = _bash_pair()
	var water_game: GameSetup = blocked_water[0]
	var water_warrior: PlayerState.UnitState = blocked_water[1]
	var water_foe: PlayerState.UnitState = blocked_water[2]
	var water_dest: Vector2i = blocked_water[3]
	water_game.map.set_land(water_dest, "water")
	var water_preview := water_game.ability_preview(water_warrior, "shield_bash", water_foe.cell)
	var water_cell := water_foe.cell
	var water_hp := water_foe.hp
	_ok(water_game.push_blocked(water_dest) and bool(water_preview["push"]) and not bool(water_preview["push_open"]), "water blocks the push")
	_ok(water_game.use_ability(water_warrior, "shield_bash", water_foe.cell).is_empty() and water_foe.cell == water_cell and water_foe.hp == water_hp - int(water_preview["damage"]) and water_warrior.cell == blocked_water[4], "a water push deals damage and does not move")
	var occupied: Array = _bash_pair()
	var occ_game: GameSetup = occupied[0]
	var occ_warrior: PlayerState.UnitState = occupied[1]
	var occ_foe: PlayerState.UnitState = occupied[2]
	var occ_dest: Vector2i = occupied[3]
	var blocker := occ_game.spawn_unit(0, "scout", occ_dest)
	var occ_preview := occ_game.ability_preview(occ_warrior, "shield_bash", occ_foe.cell)
	var occ_cell := occ_foe.cell
	var occ_hp := occ_foe.hp
	_ok(blocker != null and not bool(occ_preview["push_open"]), "an occupied hex blocks the push")
	_ok(occ_game.use_ability(occ_warrior, "shield_bash", occ_foe.cell).is_empty() and occ_foe.cell == occ_cell and blocker.cell == occ_dest and occ_foe.hp == occ_hp - int(occ_preview["damage"]), "an occupied push deals damage and captures nothing")
	var edge := Vector2i(0, 8)
	var off_game := _blank_setup("plains")
	var off_found := false
	for dir in 6:
		var inward := _step(edge, dir, 1)
		if not off_game.map.in_bounds(inward):
			continue
		var away := (dir + 3) % 6
		var off_dest := _step(edge, away, 1)
		if off_game.map.in_bounds(off_dest):
			continue
		var off_warrior := off_game.spawn_unit(0, "warrior", inward)
		var off_foe := off_game.spawn_unit(1, "warrior", edge)
		var off_preview := off_game.ability_preview(off_warrior, "shield_bash", off_foe.cell)
		var off_cell := off_foe.cell
		var off_hp := off_foe.hp
		_ok(off_game.push_blocked(off_dest) and not bool(off_preview["push_open"]), "an off-map hex blocks the push")
		_ok(off_game.use_ability(off_warrior, "shield_bash", off_foe.cell).is_empty() and off_foe.cell == off_cell and off_foe.hp == off_hp - int(off_preview["damage"]) and off_warrior.cell == inward, "an off-map push deals damage and does not move")
		off_found = true
		break
	_ok(off_found, "the map edge has an off-map push")
	var city_block: Array = _bash_pair()
	var city_game: GameSetup = city_block[0]
	var city_warrior: PlayerState.UnitState = city_block[1]
	var city_foe: PlayerState.UnitState = city_block[2]
	var city_dest: Vector2i = city_block[3]
	var founded := city_game.found_city(city_game.spawn_unit(1, "settler", city_dest))
	founded.hp = 0
	var city_owner := founded.player
	var city_preview := city_game.ability_preview(city_warrior, "shield_bash", city_foe.cell)
	var city_foe_cell := city_foe.cell
	var city_foe_hp := city_foe.hp
	_ok(founded != null and city_game.push_blocked(city_dest) and not bool(city_preview["push_open"]), "a 0 HP city blocks the push")
	_ok(city_game.use_ability(city_warrior, "shield_bash", city_foe.cell).is_empty() and city_foe.cell == city_foe_cell and city_foe.hp == city_foe_hp - int(city_preview["damage"]), "a city behind the target does not move the target")
	_ok(founded.player == city_owner and founded.hp == 0 and founded.cell == city_dest and city_warrior.cell == city_block[4], "a blocked push does not capture the city")
	var settler_block: Array = _bash_pair()
	var set_game: GameSetup = settler_block[0]
	var set_warrior: PlayerState.UnitState = settler_block[1]
	var set_foe: PlayerState.UnitState = settler_block[2]
	var set_dest: Vector2i = settler_block[3]
	var parked := set_game.spawn_unit(1, "settler", set_dest)
	var set_preview := set_game.ability_preview(set_warrior, "shield_bash", set_foe.cell)
	var set_cell := set_foe.cell
	_ok(parked != null and not bool(set_preview["push_open"]), "a settler blocks the push")
	_ok(set_game.use_ability(set_warrior, "shield_bash", set_foe.cell).is_empty() and set_foe.cell == set_cell and parked.cell == set_dest and parked.owner == 1, "a push onto a settler does not capture")
	var built: Array = _bash_pair()
	var built_game: GameSetup = built[0]
	var built_warrior: PlayerState.UnitState = built[1]
	var built_foe: PlayerState.UnitState = built[2]
	var built_dest: Vector2i = built[3]
	var mill_city := built_game.found_city(built_game.spawn_unit(0, "settler", Vector2i(2, 2)))
	_place_building(mill_city, "lumber_mill", built_dest)
	built_game.map.set_land(built_dest, "forest")
	var built_preview := built_game.ability_preview(built_warrior, "shield_bash", built_foe.cell)
	_ok(not built_game.push_blocked(built_dest) and bool(built_preview["push_open"]), "a building on passable land does not block")
	_ok(built_game.use_ability(built_warrior, "shield_bash", built_foe.cell).is_empty() and built_foe.cell == built_dest and mill_city.buildings.size() == 1, "the push lands on the building")
	for land_id in ["forest", "hills", "volcanic"]:
		var land_pair: Array = _bash_pair()
		var land_game: GameSetup = land_pair[0]
		var land_dest: Vector2i = land_pair[3]
		land_game.map.set_land(land_dest, land_id)
		_ok(not land_game.push_blocked(land_dest), "%s does not block a push" % land_id)
		var land_warrior: PlayerState.UnitState = land_pair[1]
		var land_foe: PlayerState.UnitState = land_pair[2]
		_ok(land_game.use_ability(land_warrior, "shield_bash", land_foe.cell).is_empty() and land_foe.cell == land_dest, "the push lands on %s" % land_id)
	var fog_game := _blank_setup("plains")
	fog_game.config.unit_vision = 1
	var fog_origin := Vector2i(8, 8)
	var fog_warrior := fog_game.spawn_unit(0, "warrior", fog_origin)
	var fog_dest := _step(fog_origin, Hex.EAST, 2)
	var fog_foe := fog_game.spawn_unit(1, "warrior", _step(fog_origin, Hex.EAST, 1))
	_ok(fog_warrior != null and fog_foe != null and fog_game.fog.sight(0, fog_dest) == FogState.Sight.UNREVEALED and fog_game.fog.unit_visible(0, fog_foe.cell), "the destination is unrevealed and the target is visible")
	_ok(bool(fog_game.ability_preview(fog_warrior, "shield_bash", fog_foe.cell)["push_open"]), "fog does not block the push")
	_ok(fog_game.use_ability(fog_warrior, "shield_bash", fog_foe.cell).is_empty() and fog_foe.cell == fog_dest, "the push enters unrevealed land")
	var lethal: Array = _bash_pair(Hex.SOUTHEAST)
	var lethal_game: GameSetup = lethal[0]
	var lethal_warrior: PlayerState.UnitState = lethal[1]
	var lethal_foe: PlayerState.UnitState = lethal[2]
	var lethal_dest: Vector2i = lethal[3]
	var lethal_preview := lethal_game.ability_preview(lethal_warrior, "shield_bash", lethal_foe.cell)
	lethal_foe.hp = int(lethal_preview["damage"])
	var lethal_home: Vector2i = lethal_warrior.cell
	_ok(lethal_game.use_ability(lethal_warrior, "shield_bash", lethal_foe.cell).is_empty(), "a lethal bash resolves")
	_ok(not lethal_game.players[1].units.has(lethal_foe) and lethal_game._unit_at(lethal_dest) == null and lethal_warrior.cell == lethal_home, "a lethal bash removes the target and does not place it on the dest")
	var siege := _blank_setup("plains")
	var siege_city := siege.found_city(siege.spawn_unit(1, "settler", Vector2i(12, 6)))
	var siege_side := _step(siege_city.cell, Hex.WEST, 1)
	var sieger := siege.spawn_unit(0, "warrior", siege_side)
	var city_defense := Combat.defender_strength(cfg, float(cfg.city_defense), false, false)
	var city_strike := siege.ability_preview(sieger, "strike", siege_city.cell)
	_ok(bool(city_strike["ok"]) and int(city_strike["damage"]) == Combat.damage(cfg, 20.0, city_defense) and int(city_strike["counter"]) > 0 and not bool(city_strike["push"]), "strike against a city still counters and does not push")
	var city_bash := siege.ability_preview(sieger, "shield_bash", siege_city.cell)
	var siege_hp := siege_city.hp
	var sieger_hp := sieger.hp
	_ok(bool(city_bash["ok"]) and int(city_bash["damage"]) == Combat.damage(cfg, 10.0, city_defense) and int(city_bash["counter"]) == 0 and bool(city_bash["push"]) and not bool(city_bash["push_open"]), "a bash on a city has no counter and no push")
	_ok(siege.use_ability(sieger, "shield_bash", siege_city.cell).is_empty() and siege_city.cell == Vector2i(12, 6) and siege_city.hp == siege_hp - int(city_bash["damage"]) and sieger.hp == sieger_hp and sieger.cell == siege_side, "the city takes the damage and stays put")
	var reject := _blank_setup("plains")
	var reject_warrior := reject.spawn_unit(0, "warrior", Vector2i(8, 8))
	var lone := reject.spawn_unit(1, "settler", _step(Vector2i(8, 8), Hex.EAST, 1))
	var reject_ap := reject_warrior.ap
	_ok(reject.can_use_ability(reject_warrior, "shield_bash", lone.cell) == GameSetup.REASON_ATTACK_SETTLER, "shield bash still rejects a settler")
	_ok(reject.use_ability(reject_warrior, "shield_bash", lone.cell) == GameSetup.REASON_ATTACK_SETTLER and reject_warrior.ap == reject_ap and reject.players[1].units.has(lone), "a rejected settler bash spends nothing")
	var cooled: Array = _bash_pair(Hex.WEST)
	var cool_game: GameSetup = cooled[0]
	var cool_warrior: PlayerState.UnitState = cooled[1]
	var cool_foe: PlayerState.UnitState = cooled[2]
	_ok(cool_game.use_ability(cool_warrior, "shield_bash", cool_foe.cell).is_empty() and cool_warrior.ap == 0 and cool_game.ability_cooldown_left(cool_warrior, "shield_bash") == 2, "bash sets AP to 0 and cooldown 2")
	cool_warrior.ap = 2
	_ok(cool_game.ability_block_reason(cool_warrior, "shield_bash") == GameSetup.REASON_COOLDOWN, "the button reason is On cooldown")
	var other := cool_game.spawn_unit(0, "warrior", Vector2i(14, 8))
	var dummy := cool_game.spawn_unit(1, "warrior", _step(Vector2i(14, 8), Hex.EAST, 1))
	_ok(other != null and dummy != null and cool_game.use_ability(other, "strike", dummy.cell).is_empty() and other.hp == 70 and dummy.hp == 70, "another warrior can Strike for 30 and 30 while Shield Bash is cooling")
	_ok(cool_game.ability_cooldown_left(cool_warrior, "shield_bash") == 2, "the other Strike does not clear this cooldown")
	cool_game.end_turn()
	_ok(cool_game.ability_cooldown_left(cool_warrior, "shield_bash") == 1, "one End Turn leaves cooldown 1")
	cool_game.end_turn()
	_ok(cool_game.ability_cooldown_left(cool_warrior, "shield_bash") == 0 and cool_game.ability_block_reason(cool_warrior, "shield_bash").is_empty(), "cooldown 2 is ready after two End Turns")


func _preview_hit(preview: Dictionary, cell: Vector2i) -> Dictionary:
	for item in preview["hits"]:
		var hit := item as Dictionary
		if hit["cell"] == cell:
			return hit
	return {}


func _test_volley() -> void:
	print("[volley]")
	var cfg: GameConfig = GameConfig.load_file()
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	var archer := game.spawn_unit(0, "archer", origin)
	var listed := game.unit_abilities(archer)
	_ok(archer != null and listed.size() == 2 and listed[0] == "shoot" and listed[1] == "volley", "the archer lists Shoot then Volley")
	var foe := game.spawn_unit(1, "warrior", _step(origin, Hex.EAST, 2))
	game._refresh_fog()
	var shot := game.ability_preview(archer, "shoot", foe.cell)
	_ok(bool(shot["ok"]) and int(shot["damage"]) == 36 and int(shot["counter"]) == 0 and not bool(shot["push"]), "Shoot at range 2 is still 36 and no counter")
	var shot_hp := foe.hp
	var archer_hp := archer.hp
	_ok(game.use_ability(archer, "shoot", foe.cell).is_empty() and foe.hp == shot_hp - 36 and archer.hp == archer_hp and archer.cell == origin and archer.ap == 0, "Shoot still spends the turn and stays put")
	archer.ap = cfg.unit("archer").ap
	archer.acted = false
	archer.used_ability = false
	var center := _step(origin, Hex.EAST, 1)
	var east := _step(center, Hex.EAST, 1)
	var north := _step(center, Hex.NORTHEAST, 1)
	var friendly_cell := _step(center, Hex.SOUTHEAST, 1)
	_ok(east == foe.cell, "the first enemy stands in the disk")
	var second := game.spawn_unit(1, "warrior", north)
	var friend := game.spawn_unit(0, "scout", friendly_cell)
	game.map.set_land(north, "hills")
	game._refresh_fog()
	_ok(second != null and friend != null, "volley targets spawned")
	var area := game.ability_area(archer, "volley", center)
	_ok(area.size() == 7 and area.has(center) and area.has(east) and area.has(north) and area.has(friendly_cell) and area.has(origin), "radius 1 is the in-bounds disk, including empty tiles and the archer")
	var preview := game.ability_preview(archer, "volley", center)
	var east_hit := _preview_hit(preview, east)
	var north_hit := _preview_hit(preview, north)
	var hill_defense := Combat.defender_strength(cfg, 20.0, true, false)
	var east_damage := Combat.damage(cfg, 12.5, 20.0)
	var north_damage := Combat.damage(cfg, 12.5, hill_defense)
	_ok(bool(preview["ok"]) and int(preview["counter"]) == 0 and not bool(preview["push"]), "volley has no counter and no push")
	_ok(not east_hit.is_empty() and int(east_hit["damage"]) == east_damage and int(east_hit["counter"]) == 0, "volley on open ground is strength 12.5")
	_ok(not north_hit.is_empty() and int(north_hit["damage"]) == north_damage and int(north_hit["counter"]) == 0, "volley on hills uses the same formula")
	_ok((preview["hits"] as Array).size() == 2, "volley plans the two enemies and nobody else")
	_ok(str(preview["skipped"][friendly_cell]) == "friendly" and str(preview["skipped"][origin]) == "friendly", "the friendly and the archer are skipped")
	var friend_hp := friend.hp
	var before_east := foe.hp
	var before_north := second.hp
	_ok(game.use_ability(archer, "volley", center).is_empty(), "volley resolves")
	_ok(foe.hp == before_east - east_damage and second.hp == before_north - north_damage, "each enemy loses the pre-hit damage")
	_ok(friend.hp == friend_hp and friend.cell == friendly_cell and archer.hp == archer_hp and archer.cell == origin and archer.ap == 0, "the friendly and the archer are untouched and AP is 0")
	_ok(game.ability_cooldown_left(archer, "volley") == 3 and game.ability_block_reason(archer, "volley") == GameSetup.REASON_COOLDOWN, "volley stores cooldown 3 and the button reads On cooldown")
	_ok(game.ability_block_reason(archer, "shoot") == GameSetup.REASON_AP, "Shoot on this archer is blocked by AP, not by Volley's clock")
	var fresh := game.spawn_unit(0, "archer", Vector2i(20, 8))
	var fresh_foe := game.spawn_unit(1, "warrior", _step(Vector2i(20, 8), Hex.EAST, 1))
	game._refresh_fog()
	var fresh_shot := game.ability_preview(fresh, "shoot", fresh_foe.cell)
	var fresh_hp := fresh.hp
	_ok(fresh != null and fresh_foe != null and bool(fresh_shot["ok"]) and int(fresh_shot["damage"]) == 36 and int(fresh_shot["counter"]) == 0, "a fresh archer can still preview Shoot for 36 and 0")
	_ok(game.use_ability(fresh, "shoot", fresh_foe.cell).is_empty() and fresh.hp == fresh_hp and fresh_foe.hp == 100 - 36 and game.ability_cooldown_left(archer, "volley") == 3, "Shoot resolves with no counter while the other Volley is cooling")
	game.end_turn()
	_ok(game.ability_cooldown_left(archer, "volley") == 2 and game.ability_block_reason(archer, "volley") == GameSetup.REASON_COOLDOWN, "one End Turn leaves cooldown 2")
	_ok(game.ability_block_reason(archer, "shoot").is_empty() and game.use_ability(archer, "shoot", foe.cell).is_empty(), "Shoot works on the cooling archer")
	_ok(game.ability_cooldown_left(archer, "volley") == 2, "Shoot does not clear Volley's cooldown")
	archer.ap = cfg.unit("archer").ap
	game.end_turn()
	_ok(game.ability_cooldown_left(archer, "volley") == 1, "the second End Turn leaves cooldown 1")
	game.end_turn()
	_ok(game.ability_cooldown_left(archer, "volley") == 0 and game.ability_block_reason(archer, "volley").is_empty(), "cooldown 3 is ready after three End Turns")
	var strike_game := _blank_setup("plains")
	var striker := strike_game.spawn_unit(0, "warrior", Vector2i(8, 8))
	var strike_foe := strike_game.spawn_unit(1, "warrior", _step(Vector2i(8, 8), Hex.EAST, 1))
	var strike := strike_game.ability_preview(striker, "strike", strike_foe.cell)
	var bash := strike_game.ability_preview(striker, "shield_bash", strike_foe.cell)
	_ok(int(strike["damage"]) == 30 and int(strike["counter"]) == 30 and not bool(strike["push"]), "Strike is still 30 and 30")
	_ok(int(bash["damage"]) == Combat.damage(cfg, 10.0, 20.0) and int(bash["counter"]) == 0 and bool(bash["push"]) and bool(bash["push_open"]), "Shield Bash is still strength 10, no counter, and a push")
	var city_game := _blank_setup("plains")
	var city_archer := city_game.spawn_unit(0, "archer", Vector2i(8, 8))
	var city_center := _step(Vector2i(8, 8), Hex.EAST, 1)
	var city_enemy := city_game.spawn_unit(1, "warrior", _step(city_center, Hex.EAST, 1))
	var friendly_city := city_game.found_city(city_game.spawn_unit(0, "settler", _step(city_center, Hex.NORTHWEST, 1)))
	var enemy_site := _step(Vector2i(8, 8), Hex.EAST, 6)
	var enemy_city := city_game.found_city(city_game.spawn_unit(1, "settler", enemy_site))
	var enemy_aim := _step(enemy_site, Hex.WEST, 1)
	var enemy_unit := city_game.spawn_unit(1, "scout", _step(enemy_aim, Hex.WEST, 1))
	city_game._refresh_fog()
	_ok(friendly_city != null and enemy_city != null and city_enemy != null and enemy_unit != null, "city fixtures spawned")
	var friendly_preview := city_game.ability_preview(city_archer, "volley", city_center)
	var friendly_hp := friendly_city.hp
	var enemy_unit_hp := city_enemy.hp
	_ok(bool(friendly_preview["ok"]) and str(friendly_preview["skipped"][friendly_city.cell]) == "city", "a friendly city in the disk is skipped")
	_ok(city_game.use_ability(city_archer, "volley", city_center).is_empty() and friendly_city.hp == friendly_hp and not friendly_city.attacked and city_enemy.hp == enemy_unit_hp - int(_preview_hit(friendly_preview, city_enemy.cell)["damage"]), "volley damages the enemy unit and not the friendly city")
	var siege := city_game.spawn_unit(0, "archer", _step(enemy_aim, Hex.NORTHEAST, 1))
	city_game._refresh_fog()
	var enemy_preview := city_game.ability_preview(siege, "volley", enemy_aim)
	var enemy_city_hp := enemy_city.hp
	var enemy_city_cell := enemy_city.cell
	var scout_hp := enemy_unit.hp
	var city_defense := Combat.defender_strength(cfg, float(cfg.city_defense), false, false)
	var city_damage := Combat.damage(cfg, 12.5, city_defense)
	var city_hit := _preview_hit(enemy_preview, enemy_city.cell)
	_ok(siege != null and bool(enemy_preview["ok"]) and not city_hit.is_empty() and int(city_hit["damage"]) == city_damage and int(city_hit["counter"]) == 0 and not enemy_preview["skipped"].has(enemy_city.cell), "an enemy city in the disk is a hit at half of Shoot")
	_ok(city_game.use_ability(siege, "volley", enemy_aim).is_empty() and enemy_city.hp == enemy_city_hp - city_damage and enemy_city.cell == enemy_city_cell and enemy_city.attacked and enemy_unit.hp == scout_hp - int(_preview_hit(enemy_preview, enemy_unit.cell)["damage"]), "volley damages the enemy city and the enemy unit, and the city stays put")
	var shooter := city_game.spawn_unit(0, "archer", _step(enemy_city.cell, Hex.EAST, 2))
	city_game._refresh_fog()
	var city_shot := city_game.ability_preview(shooter, "shoot", enemy_city.cell)
	var shot_before := enemy_city.hp
	_ok(bool(city_shot["ok"]) and int(city_shot["counter"]) == 0 and city_game.use_ability(shooter, "shoot", enemy_city.cell).is_empty() and enemy_city.hp == shot_before - int(city_shot["damage"]) and shooter.hp == cfg.unit("archer").hp, "Shoot still damages a city and takes no counter")
	city_game.config.archers_can_zero_city_hp = false
	enemy_city.hp = 8
	shooter.ap = cfg.unit("archer").ap
	shooter.acted = false
	shooter.used_ability = false
	_ok(city_game.use_ability(shooter, "shoot", enemy_city.cell).is_empty() and enemy_city.hp == 1, "Shoot still leaves 1 HP when archers cannot zero a city")
	var alone := _blank_setup("plains")
	var alone_archer := alone.spawn_unit(0, "archer", Vector2i(10, 10))
	var alone_site := _step(Vector2i(10, 10), Hex.EAST, 2)
	var alone_city := alone.found_city(alone.spawn_unit(1, "settler", alone_site))
	alone._refresh_fog()
	var alone_preview := alone.ability_preview(alone_archer, "volley", alone_site)
	var alone_hit := _preview_hit(alone_preview, alone_site)
	var alone_hp := alone_city.hp if alone_city != null else 0
	_ok(alone_city != null and bool(alone_preview["ok"]) and (alone_preview["hits"] as Array).size() == 1 and int(alone_hit["damage"]) == city_damage and int(alone_preview["counter"]) == 0, "an enemy city alone is a legal volley")
	_ok(alone.use_ability(alone_archer, "volley", alone_site).is_empty() and alone_city.hp == alone_hp - city_damage and alone_city.cell == alone_site and alone_city.attacked, "volley on a city alone deals the preview damage and does not move it")
	alone.config.archers_can_zero_city_hp = false
	alone_city.hp = 8
	var finisher := alone.spawn_unit(0, "archer", _step(alone_site, Hex.WEST, 1))
	alone._refresh_fog()
	_ok(finisher != null and alone.use_ability(finisher, "volley", alone_site).is_empty() and alone_city.hp == 1 and alone_city.cell == alone_site, "volley leaves 1 HP when archers cannot zero a city")
	var held := _blank_setup("plains")
	var held_archer := held.spawn_unit(0, "archer", Vector2i(12, 12))
	var held_site := _step(Vector2i(12, 12), Hex.EAST, 2)
	var held_city := held.found_city(held.spawn_unit(1, "settler", held_site))
	var guard := held.spawn_unit(1, "warrior", held_site)
	held._refresh_fog()
	var held_preview := held.ability_preview(held_archer, "volley", held_site)
	var held_hp := held_city.hp if held_city != null else 0
	_ok(guard != null and bool(held_preview["ok"]) and _preview_hit(held_preview, held_site).is_empty() == false and held_preview["hits"].size() == 1 and int(_preview_hit(held_preview, held_site)["damage"]) == Combat.damage(cfg, 12.5, 20.0), "a unit on the city is the hit")
	_ok(held.use_ability(held_archer, "volley", held_site).is_empty() and held_city.hp == held_hp and not held_city.attacked and held_city.cell == held_site and guard.hp == 100 - Combat.damage(cfg, 12.5, 20.0), "volley does not also damage the city under that unit")
	var fog_city := _blank_setup("plains")
	var watcher := fog_city.spawn_unit(0, "archer", Vector2i(6, 8))
	var far_site := _step(Vector2i(6, 8), Hex.EAST, 3)
	var far_town := fog_city.found_city(fog_city.spawn_unit(1, "settler", far_site))
	var near_guard := fog_city.spawn_unit(1, "warrior", _step(Vector2i(6, 8), Hex.EAST, 1))
	var mid := _step(Vector2i(6, 8), Hex.EAST, 2)
	fog_city._refresh_fog()
	var far_hp := far_town.hp if far_town != null else 0
	var fog_preview := fog_city.ability_preview(watcher, "volley", mid)
	_ok(far_town != null and near_guard != null and not fog_city.fog.unit_visible(0, far_site) and bool(fog_preview["ok"]) and _preview_hit(fog_preview, far_site).is_empty() and str(fog_preview["skipped"][far_site]) == "unseen", "an unseen enemy city is skipped")
	_ok(fog_city.use_ability(watcher, "volley", mid).is_empty() and far_town.hp == far_hp and not far_town.attacked and near_guard.hp < 100, "volley does not damage an unseen enemy city")
	var hidden_game := _blank_setup("plains")
	var hider := hidden_game.spawn_unit(0, "archer", Vector2i(6, 6))
	var hidden_center := _step(Vector2i(6, 6), Hex.EAST, 2)
	var hidden_enemy := hidden_game.spawn_unit(1, "warrior", _step(hidden_center, Hex.EAST, 1))
	var seen_enemy := hidden_game.spawn_unit(1, "warrior", _step(hidden_center, Hex.WEST, 1))
	hidden_game._refresh_fog()
	_ok(hider != null and hidden_enemy != null and seen_enemy != null, "unseen fixture spawned")
	_ok(Hex.distance(Hex.offset_to_axial(hider.cell), Hex.offset_to_axial(hidden_enemy.cell)) == 3 and not hidden_game.fog.unit_visible(0, hidden_enemy.cell), "the far enemy is outside vision")
	_ok(hidden_game.fog.unit_visible(0, seen_enemy.cell) and hidden_game.fog.unit_visible(0, hidden_center), "the center and the near enemy are visible")
	var hidden_area := hidden_game.ability_area(hider, "volley", hidden_center)
	_ok(hidden_area.has(hidden_enemy.cell) and hidden_area.has(seen_enemy.cell), "both enemies are in the disk")
	var hidden_preview := hidden_game.ability_preview(hider, "volley", hidden_center)
	var hidden_hp := hidden_enemy.hp
	var seen_hp := seen_enemy.hp
	_ok(bool(hidden_preview["ok"]) and _preview_hit(hidden_preview, hidden_enemy.cell).is_empty() and str(hidden_preview["skipped"][hidden_enemy.cell]) == "unseen", "an unseen enemy is skipped")
	_ok(hidden_game.use_ability(hider, "volley", hidden_center).is_empty() and hidden_enemy.hp == hidden_hp and seen_enemy.hp == seen_hp - int(_preview_hit(hidden_preview, seen_enemy.cell)["damage"]), "the unseen enemy is not damaged")
	hidden_game.config.unit_vision = 1
	hidden_game._refresh_fog()
	var spare := hidden_game.spawn_unit(0, "archer", Vector2i(14, 6))
	var far_center := _step(spare.cell, Hex.EAST, 2)
	hidden_game.spawn_unit(1, "warrior", far_center)
	hidden_game._refresh_fog()
	_ok(not hidden_game.fog.unit_visible(0, far_center) and hidden_game.can_use_ability(spare, "volley", far_center) == GameSetup.REASON_UNSEEN_TILE, "a center outside vision is refused")
	var settler_game := _blank_setup("plains")
	var hunter := settler_game.spawn_unit(0, "archer", Vector2i(8, 10))
	var settler_center := _step(hunter.cell, Hex.EAST, 1)
	var lone := settler_game.spawn_unit(1, "settler", _step(settler_center, Hex.EAST, 1))
	var spare_settler := settler_game.spawn_unit(1, "settler", Vector2i(2, 2))
	settler_game._refresh_fog()
	_ok(lone != null and spare_settler != null and settler_game.use_ability(hunter, "volley", settler_center).is_empty() and not settler_game.players[1].units.has(lone) and settler_game.players[1].units.has(spare_settler) and hunter.cell == Vector2i(8, 10), "a lone settler in the disk is removed and the archer stays put")
	var edge := _blank_setup("plains")
	var edge_archer := edge.spawn_unit(0, "archer", Vector2i(4, 4))
	var corner := Vector2i(0, 0)
	var corner_area := edge.ability_area(edge_archer, "volley", corner)
	var corner_count := 0
	for hex in Hex.disk(Hex.offset_to_axial(corner), 1):
		if edge.map.in_bounds(Hex.axial_to_offset(hex)):
			corner_count += 1
	_ok(corner_area.size() == corner_count and corner_count < 7 and corner_count > 0, "off-map disk tiles are dropped")
	for hex in Hex.disk(Hex.offset_to_axial(corner), 1):
		var cell := Hex.axial_to_offset(hex)
		if edge.map.in_bounds(cell):
			_ok(corner_area.has(cell), "the corner disk keeps %s" % cell)
	_ok(edge.can_use_ability(edge_archer, "volley", edge_archer.cell) == GameSetup.REASON_RANGE, "the archer's own tile is not a legal center")
	_ok(edge.can_use_ability(edge_archer, "volley", _step(edge_archer.cell, Hex.EAST, 3)) == GameSetup.REASON_RANGE, "a center past range 2 is out of range")
	_ok(edge.can_use_ability(edge_archer, "volley", _step(edge_archer.cell, Hex.WEST, 1)) == GameSetup.REASON_NO_ENEMY, "a center with no hittable enemy is refused")
	_ok(edge.can_use_ability(edge_archer, "volley", Vector2i(-1, -1)) == GameSetup.REASON_OFF_TARGET, "an off-map center is refused")
	var aim := _step(edge_archer.cell, Hex.EAST, 1)
	var aimed_enemy := edge.spawn_unit(1, "warrior", _step(aim, Hex.EAST, 1))
	edge._refresh_fog()
	var aims := edge.ability_targets(edge_archer, "volley")
	_ok(aimed_enemy != null and aims.has(aim) and not aims.has(edge_archer.cell) and not aims.has(_step(edge_archer.cell, Hex.WEST, 1)), "volley targets the legal center and not an empty tile")
	_ok(edge.ability_area(edge_archer, "volley", Vector2i(-1, -1)).is_empty(), "area drops an off-map center")


func _test_ability_targets() -> void:
	print("[ability targets]")
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	var warrior := game.spawn_unit(0, "warrior", origin)
	var adjacent := game.spawn_unit(1, "warrior", _step(origin, Hex.EAST, 1))
	var ranged_out := game.spawn_unit(1, "scout", _step(origin, Hex.EAST, 2))
	var own := game.spawn_unit(0, "scout", _step(origin, Hex.WEST, 1))
	var settler := game.spawn_unit(1, "settler", _step(origin, Hex.NORTHWEST, 1))
	var hidden := game.spawn_unit(1, "warrior", Vector2i(0, 0))
	_ok(warrior != null and adjacent != null and ranged_out != null and own != null and settler != null and hidden != null, "strike fixture spawned")
	game._refresh_fog()
	var strike := game.ability_targets(warrior, "strike")
	_ok(strike.has(adjacent.cell), "strike targets an adjacent enemy")
	_ok(not strike.has(ranged_out.cell), "strike skips an enemy outside range 1")
	_ok(not strike.has(own.cell), "strike skips an own unit")
	_ok(not strike.has(settler.cell), "strike skips a lone settler")
	_ok(not strike.has(hidden.cell), "strike skips an unseen unit")
	_ok(game.can_use_ability(warrior, "strike", ranged_out.cell) == GameSetup.REASON_RANGE, "a visible enemy past strike range is out of range")
	_ok(game.can_use_ability(warrior, "strike", hidden.cell) == GameSetup.REASON_UNSEEN, "an unseen enemy is unseen")
	_ok(game.can_use_ability(warrior, "strike", own.cell) == GameSetup.REASON_OWN_UNIT, "an own unit is not a strike target")
	_ok(game.can_use_ability(warrior, "strike", settler.cell) == GameSetup.REASON_ATTACK_SETTLER, "strike rejects a lone settler")
	var strike_area := game.ability_area(warrior, "strike", adjacent.cell)
	_ok(strike_area.size() == 1 and strike_area[0] == adjacent.cell, "strike area is that one tile")
	var outside := game.ability_area(warrior, "strike", ranged_out.cell)
	_ok(outside.size() == 1 and outside[0] == ranged_out.cell, "area is the tile even when it is not a legal target")
	_ok(game.ability_area(warrior, "strike", Vector2i(-1, -1)).is_empty(), "area drops an off-map tile")
	var city_cell := Vector2i(20, 8)
	var city := game.found_city(game.spawn_unit(1, "settler", city_cell))
	var sieger := game.spawn_unit(0, "warrior", _step(city_cell, Hex.EAST, 1))
	var city_archer := game.spawn_unit(0, "archer", _step(city_cell, Hex.WEST, 2))
	_ok(city != null and sieger != null and city_archer != null, "city fixture spawned")
	game._refresh_fog()
	_ok(game.ability_targets(sieger, "strike").has(city.cell), "strike targets a visible enemy city")
	_ok(not game.ability_targets(warrior, "strike").has(city.cell), "strike skips a city outside range")
	_ok(game.ability_targets(city_archer, "shoot").has(city.cell), "shoot targets a city in range")
	var city_area := game.ability_area(city_archer, "shoot", city.cell)
	_ok(city_area.size() == 1 and city_area[0] == city.cell, "shoot area is that one tile")
	var bow := Vector2i(8, 14)
	var archer := game.spawn_unit(0, "archer", bow)
	var shot := game.spawn_unit(1, "warrior", _step(bow, Hex.WEST, 1))
	var spotter := game.spawn_unit(0, "scout", _step(bow, Hex.EAST, 1))
	var far_shot := game.spawn_unit(1, "warrior", _step(bow, Hex.EAST, 3))
	var lone := game.spawn_unit(1, "settler", _step(bow, Hex.NORTHWEST, 1))
	var striker := game.spawn_unit(0, "warrior", _step(lone.cell, Hex.WEST, 1))
	_ok(archer != null and shot != null and spotter != null and far_shot != null and lone != null and striker != null, "shoot fixture spawned")
	game._refresh_fog()
	var shoot := game.ability_targets(archer, "shoot")
	_ok(shoot.has(shot.cell), "shoot targets an enemy in range")
	_ok(not shoot.has(far_shot.cell), "shoot skips an enemy outside range 2")
	_ok(game.can_use_ability(archer, "shoot", far_shot.cell) == GameSetup.REASON_RANGE, "a visible enemy past shoot range is out of range")
	_ok(not shoot.has(spotter.cell), "shoot skips an own unit")
	_ok(not shoot.has(hidden.cell), "shoot skips an unseen unit")
	_ok(shoot.has(lone.cell), "shoot targets a lone settler")
	_ok(not game.ability_targets(striker, "strike").has(lone.cell), "strike on that same settler is not a target")
	var lone_area := game.ability_area(archer, "shoot", lone.cell)
	_ok(lone_area.size() == 1 and lone_area[0] == lone.cell, "shoot area on a settler is that tile")
	warrior.ap = 0
	_ok(game.ability_block_reason(warrior, "strike") == GameSetup.REASON_AP, "0 AP blocks the ability")
	_ok(game.ability_targets(warrior, "strike").is_empty(), "0 AP lists no targets")
	warrior.ap = game.config.unit("warrior").ap
	_ok(game.ability_block_reason(warrior, "strike").is_empty(), "full AP does not block Strike")
	var slow_data := GameConfig.read_json(GameConfig.PATH).duplicate(true)
	var slow: Dictionary = (slow_data["abilities"]["strike"] as Dictionary).duplicate(true)
	slow["name"] = "Slow Strike"
	slow["cooldown"] = 2
	slow_data["abilities"]["slow_strike"] = slow
	var listed: Array = (slow_data["units"]["warrior"] as Dictionary)["abilities"]
	listed.append("slow_strike")
	var cooled := _blank_setup("plains", GameConfig.from_dict(slow_data))
	var caster := cooled.spawn_unit(0, "warrior", Vector2i(6, 6))
	var dummy := cooled.spawn_unit(1, "warrior", _step(Vector2i(6, 6), Hex.EAST, 1))
	_ok(cooled.use_ability(caster, "slow_strike", dummy.cell).is_empty(), "cooldown fixture resolves")
	caster.ap = cooled.config.unit("warrior").ap
	_ok(cooled.ability_block_reason(caster, "slow_strike") == GameSetup.REASON_COOLDOWN, "a cooldown blocks the ability")
	_ok(cooled.ability_targets(caster, "slow_strike").is_empty(), "a cooling ability lists no targets")
	_ok(game.skip_reason(warrior).is_empty(), "Skip needs no AP")
	warrior.ap = 0
	_ok(game.skip_reason(warrior).is_empty() and game.fortify_reason(warrior) == GameSetup.REASON_AP, "Skip stays legal at 0 AP and Fortify does not")
	var founder := game.spawn_unit(0, "settler", Vector2i(4, 4))
	founder.ap = 0
	_ok(founder != null and game.can_found(founder) == GameSetup.REASON_AP, "Found at 0 AP is unchanged")
	founder.ap = game.config.unit("settler").ap
	_ok(game.can_found(founder).is_empty(), "Found with AP is legal on open plains")


func _test_sprint() -> void:
	print("[sprint]")
	var cfg: GameConfig = GameConfig.load_file()
	var game := _blank_setup("plains")
	var origin := Vector2i(8, 8)
	# The counter kills the scout. A spare settler keeps that from ending the match.
	var spare := game.spawn_unit(0, "settler", Vector2i(2, 2))
	var striker := game.spawn_unit(0, "scout", origin)
	var foe := game.spawn_unit(1, "warrior", _step(origin, Hex.EAST, 1))
	var hit := game.ability_preview(striker, "strike", foe.cell)
	_ok(spare != null and bool(hit["ok"]) and int(hit["damage"]) == 17 and int(hit["counter"]) == 54, "scout Strike into a warrior is still 17 and 54")
	var foe_hp := foe.hp
	_ok(game.use_ability(striker, "strike", foe.cell).is_empty(), "scout Strike resolves")
	_ok(striker.ap == 0 and striker.acted and striker.used_ability and not striker.movement_only and foe.hp == foe_hp - 17 and striker.hp == 0 and not game.players[0].units.has(striker), "scout Strike still zeroes AP and applies both sides")
	_ok(game.can_found(striker) == GameSetup.REASON_SETTLER, "a scout has no Found")
	var runner := game.spawn_unit(0, "scout", Vector2i(4, 4))
	var before_reach := game.reachable_tiles(runner)
	var preview := game.move_reach_preview(runner, "sprint")
	var far := _step(runner.cell, Hex.EAST, 4)
	_ok(runner.ap == 3 and not before_reach.has(far) and preview.has(far) and runner.ap == 3, "the sprint preview reaches farther and does not grant AP yet")
	_ok(bool(game.ability_preview(runner, "sprint", runner.cell)["ok"]), "sprint on the scout's tile is legal")
	_ok(game.use_ability(runner, "sprint", far) == GameSetup.REASON_RANGE and runner.ap == 3 and not runner.movement_only and runner.cell == Vector2i(4, 4), "another tile does not sprint and does not move")
	_ok(game.use_ability(runner, "sprint", runner.cell).is_empty(), "sprint confirms on the scout")
	_ok(runner.ap == 5 and runner.movement_only and runner.acted and runner.used_ability and game.ability_cooldown_left(runner, "sprint") == 3, "sprint at 3 AP leaves AP 5, cooldown 3, and movement-only")
	_ok(game.ability_block_reason(runner, "strike") == GameSetup.REASON_MOVE_ONLY and game.can_use_ability(runner, "strike", foe.cell) == GameSetup.REASON_MOVE_ONLY, "Strike is refused with the movement-only reason")
	_ok(game.ability_block_reason(runner, "sprint") == GameSetup.REASON_MOVE_ONLY and game.use_ability(runner, "sprint", runner.cell) == GameSetup.REASON_MOVE_ONLY and runner.ap == 5, "a second Sprint is refused with the same reason")
	_ok(game.skip_reason(runner) == GameSetup.REASON_MOVE_ONLY and not game.skip_unit(runner) and runner.ap == 5, "Skip is refused with the same reason")
	_ok(game.fortify_reason(runner) == GameSetup.REASON_MOVE_ONLY and not game.fortify_unit(runner) and not runner.fortified, "Fortify is refused with the same reason")
	_ok(game.can_found(runner) == GameSetup.REASON_MOVE_ONLY and game.found_city(runner) == null and game.players[0].units.has(runner), "Found asked of a scout after Sprint uses the same reason")
	var step := _step(runner.cell, Hex.EAST, 1)
	_ok(game.move_unit(runner, step) and runner.cell == step and runner.ap == 4 and runner.movement_only, "a post-sprint move spends bonus AP")
	var walks := 0
	while runner.ap > 0 and walks < 8:
		var dest := _step(runner.cell, Hex.EAST, 1)
		if not game.move_unit(runner, dest):
			break
		walks += 1
	_ok(runner.ap == 0 and runner.movement_only and walks == 4, "the flag stays when AP reaches 0")
	_ok(game.reachable_tiles(runner).is_empty() and not game.move_unit(runner, _step(runner.cell, Hex.EAST, 1)), "the scout cannot move further")
	_ok(game.ability_block_reason(runner, "strike") == GameSetup.REASON_MOVE_ONLY and game.skip_reason(runner) == GameSetup.REASON_MOVE_ONLY and game.fortify_reason(runner) == GameSetup.REASON_MOVE_ONLY and game.can_found(runner) == GameSetup.REASON_MOVE_ONLY, "abilities and orders stay refused at 0 AP")
	runner.hp = 30
	game.end_turn()
	_ok(not runner.movement_only and not runner.acted and not runner.used_ability and runner.ap == 3 and runner.hp == 30, "End Turn clears the flag, refills to 3, and does not heal a scout that sprinted")
	_ok(game.ability_cooldown_left(runner, "sprint") == 2, "one End Turn leaves cooldown 2")
	game.end_turn()
	_ok(game.ability_cooldown_left(runner, "sprint") == 1, "the second End Turn leaves cooldown 1")
	game.end_turn()
	_ok(game.ability_cooldown_left(runner, "sprint") == 0 and game.ability_block_reason(runner, "sprint").is_empty(), "cooldown 3 is ready after the third tick")
	var partial := game.spawn_unit(0, "scout", Vector2i(8, 12))
	_ok(game.move_unit(partial, _step(partial.cell, Hex.EAST, 1)) and game.move_unit(partial, _step(partial.cell, Hex.EAST, 1)) and partial.ap == 1, "two plains steps leave 1 AP")
	_ok(game.use_ability(partial, "sprint", partial.cell).is_empty() and partial.ap == 3 and partial.movement_only, "a scout that spends 2 AP then Sprints ends at AP 3")
	var hunter := game.spawn_unit(0, "scout", Vector2i(14, 4))
	# Keep the rival in the match after the settler is captured.
	var rival_spare := game.spawn_unit(1, "settler", Vector2i(24, 16))
	var captive := game.spawn_unit(1, "settler", _step(hunter.cell, Hex.EAST, 1))
	_ok(rival_spare != null, "the rival keeps a settler off the capture")
	_ok(game.use_ability(hunter, "sprint", hunter.cell).is_empty(), "sprint before a capture")
	_ok(game.can_use_ability(hunter, "strike", captive.cell) == GameSetup.REASON_MOVE_ONLY, "attacking after Sprint is refused")
	_ok(game.move_unit(hunter, captive.cell) and captive.owner == 0 and hunter.cell == captive.cell, "a capture move onto a lone settler still works")
	var fallen := game.found_city(game.spawn_unit(1, "settler", Vector2i(20, 10)))
	fallen.hp = 0
	var looker := game.spawn_unit(0, "scout", _step(fallen.cell, Hex.WEST, 1))
	_ok(game.use_ability(looker, "sprint", looker.cell).is_empty() and not game.reachable_tiles(looker).has(fallen.cell) and not game.move_unit(looker, fallen.cell) and fallen.player == 1, "a scout still cannot capture a 0 HP city")
	var only := game.spawn_unit(0, "scout", Vector2i(10, 14))
	only.hp = 20
	_ok(game.use_ability(only, "sprint", only.cell).is_empty() and only.acted and only.ap == 5, "a scout that only Sprints has acted")
	game.end_turn()
	_ok(only.hp == 20 and only.ap == 3 and not only.movement_only, "a scout that only Sprints does not idle-heal")
	var founder := game.spawn_unit(0, "settler", Vector2i(2, 14))
	_ok(game.unit_abilities(founder).is_empty() and game.can_found(founder).is_empty(), "a settler has no Sprint and can still found")
	founder.ap = 0
	_ok(game.can_found(founder) == GameSetup.REASON_AP and game.found_city(founder) == null, "Found still needs 1 AP")
	founder.ap = 2
	# Distance 2 is inside the rule and outside the new city's starting border.
	var near := game.found_city(game.spawn_unit(1, "settler", _step(founder.cell, Hex.EAST, 2)))
	_ok(near != null and game.can_found(founder) == GameSetup.REASON_DISTANCE, "Found still enforces city distance")
	var far_settler := game.spawn_unit(0, "settler", _step(near.cell, Hex.EAST, cfg.city_min_distance))
	_ok(far_settler != null and game.can_found(far_settler).is_empty() and game.found_city(far_settler) != null and not game.players[0].units.has(far_settler), "Found at the minimum distance still ends the settler's turn")
	founder.movement_only = true
	_ok(game.can_found(founder) == GameSetup.REASON_MOVE_ONLY and game.skip_reason(founder) == GameSetup.REASON_MOVE_ONLY and game.fortify_reason(founder) == GameSetup.REASON_MOVE_ONLY, "orders on a movement-only settler use the same reason")
	var tired := game.spawn_unit(0, "scout", Vector2i(6, 2))
	tired.ap = 0
	_ok(game.use_ability(tired, "sprint", tired.cell) == GameSetup.REASON_AP and tired.ap == 0 and not tired.movement_only, "sprint needs at least 1 AP")
	var dash_data := GameConfig.read_json(GameConfig.PATH).duplicate(true)
	dash_data["abilities"]["dash"] = {
		"name": "Dash",
		"target": "self",
		"range": 0,
		"area": "single",
		"ap_cost": 1,
		"cooldown": 0,
		"effect": "move",
		"ap_bonus": 4,
		"movement_only": false,
	}
	var dash_list: Array = (dash_data["units"]["scout"] as Dictionary)["abilities"]
	dash_list.append("dash")
	var dash_cfg: GameConfig = GameConfig.from_dict(dash_data)
	var dashed := _blank_setup("plains", dash_cfg)
	var dasher := dashed.spawn_unit(0, "scout", Vector2i(8, 2))
	_ok(dashed.use_ability(dasher, "dash", dasher.cell).is_empty() and dasher.ap == 7 and not dasher.movement_only and dashed.ability_block_reason(dasher, "strike").is_empty(), "ap_bonus and movement_only come from the ability fields")


func _test_turn_done() -> void:
	print("[turn done]")
	var cfg: GameConfig = GameConfig.load_file()
	var game := _blank_setup("plains")
	_ok(not game.unit_turn_done(null), "a missing unit is not done")
	var origin := Vector2i(4, 4)
	var walker := game.spawn_unit(0, "warrior", origin)
	var first := _step(origin, Hex.EAST, 1)
	var second := _step(first, Hex.EAST, 1)
	_ok(walker != null and not game.unit_turn_done(walker) and game.move_unit(walker, first) and walker.ap == 1 and walker.acted and not game.unit_turn_done(walker), "a move that leaves AP is not done")
	var acted_after_step := walker.acted
	_ok(game.move_unit(walker, second) and walker.ap == 0 and walker.acted and acted_after_step and game.unit_turn_done(walker), "a move that leaves 0 AP is done and stays acted")
	_ok(not game.has_unordered_moves(0), "a unit with no AP left does not warn")
	var waiting := game.spawn_unit(0, "warrior", Vector2i(8, 8))
	_ok(waiting != null and waiting.ap > 0 and waiting.order.is_empty() and game.has_unordered_moves(0), "a unit with AP left and no order still warns")
	var short := game.spawn_unit(0, "warrior", Vector2i(4, 8))
	short.ap = 1
	var forest := _step(short.cell, Hex.EAST, 1)
	game.map.set_land(forest, "forest")
	var forest_reach: Dictionary = game.reachable_tiles(short)
	_ok(forest_reach.has(forest) and int(forest_reach[forest]) == 0 and game.move_unit(short, forest) and short.ap == 0 and short.acted and game.unit_turn_done(short), "an over-budget step that arrives at 0 AP is done")
	var captor := game.spawn_unit(0, "warrior", Vector2i(12, 4))
	var captive := game.spawn_unit(1, "settler", _step(Vector2i(12, 4), Hex.EAST, 1))
	_ok(captive != null and game.move_unit(captor, captive.cell) and captor.ap == 0 and captor.acted and game.unit_turn_done(captor), "a capture that sets AP to 0 is done")
	var strikers := _blank_setup("plains")
	var strike_at := Vector2i(4, 12)
	var striker := strikers.spawn_unit(0, "warrior", strike_at)
	var strike_foe := strikers.spawn_unit(1, "warrior", _step(strike_at, Hex.EAST, 1))
	var strike_acted := striker.acted
	_ok(strikers.use_ability(striker, "strike", strike_foe.cell).is_empty() and striker.ap == 0 and striker.acted and strike_acted == false and strikers.unit_turn_done(striker), "Strike leaves the attacker done and acted")
	var shooter := strikers.spawn_unit(0, "archer", Vector2i(8, 12))
	var shot_foe := strikers.spawn_unit(1, "warrior", _step(Vector2i(8, 12), Hex.EAST, 2))
	strikers._refresh_fog()
	var shot_acted := shooter.acted
	_ok(strikers.use_ability(shooter, "shoot", shot_foe.cell).is_empty() and shooter.ap == 0 and shooter.acted and not shot_acted and strikers.unit_turn_done(shooter) and shooter.hp == cfg.unit("archer").hp, "Shoot leaves the attacker done and acted")
	var basher := strikers.spawn_unit(0, "warrior", Vector2i(14, 12))
	var bash_foe := strikers.spawn_unit(1, "warrior", _step(Vector2i(14, 12), Hex.EAST, 1))
	var bash_acted := basher.acted
	_ok(strikers.use_ability(basher, "shield_bash", bash_foe.cell).is_empty() and basher.ap == 0 and basher.acted and not bash_acted and strikers.unit_turn_done(basher) and basher.hp == cfg.unit("warrior").hp, "Shield Bash leaves the attacker done and acted")
	var vollier := strikers.spawn_unit(0, "archer", Vector2i(18, 12))
	var volley_at := _step(Vector2i(18, 12), Hex.EAST, 2)
	var volley_foe := strikers.spawn_unit(1, "warrior", volley_at)
	strikers._refresh_fog()
	var volley_acted := vollier.acted
	_ok(strikers.use_ability(vollier, "volley", volley_at).is_empty() and vollier.ap == 0 and vollier.acted and not volley_acted and strikers.unit_turn_done(vollier), "Volley leaves the attacker done and acted")
	var runner := game.spawn_unit(0, "scout", Vector2i(4, 16))
	_ok(runner != null and not game.unit_turn_done(runner) and game.use_ability(runner, "sprint", runner.cell).is_empty() and runner.ap == 5 and runner.movement_only and runner.acted and not game.unit_turn_done(runner), "Sprint with AP left is not done")
	var cursor := runner.cell
	var steps_ok := true
	for _i in 4:
		cursor = _step(cursor, Hex.EAST, 1)
		if not game.move_unit(runner, cursor) or runner.ap <= 0 or not runner.movement_only or game.unit_turn_done(runner):
			steps_ok = false
			break
	_ok(steps_ok and runner.ap == 1, "Sprint steps keep the scout active while AP remains")
	var last := _step(cursor, Hex.EAST, 1)
	game.map.set_land(last, "forest")
	var last_reach: Dictionary = game.reachable_tiles(runner)
	_ok(runner.ap == 1 and last_reach.has(last) and int(last_reach[last]) == 0 and game.move_unit(runner, last) and runner.ap == 0 and runner.movement_only and runner.acted and game.unit_turn_done(runner), "spending Sprint's last AP, including an over-budget step, finishes the turn")
	var rival := game.spawn_unit(1, "warrior", Vector2i(24, 4))
	_ok(not game.unit_turn_done(rival), "a rival with AP left is not done")
	var rival_step := _step(rival.cell, Hex.EAST, 1)
	_ok(game.move_unit(rival, rival_step) and rival.ap == 1 and not game.unit_turn_done(rival), "a rival's partial move is not done")
	_ok(game.move_unit(rival, _step(rival_step, Hex.EAST, 1)) and rival.ap == 0 and game.unit_turn_done(rival), "a rival at 0 AP is done")
	var skipped := game.spawn_unit(0, "warrior", Vector2i(20, 4))
	skipped.hp = 40
	var skipped_acted := skipped.acted
	_ok(game.skip_unit(skipped) and skipped.ap == 0 and skipped.order == GameSetup.ORDER_SKIP and not skipped.acted and skipped_acted == false and game.unit_turn_done(skipped), "Skip sets AP to 0, leaves acted false, and is done")
	game.end_turn()
	_ok(skipped.hp == 50 and skipped.ap == cfg.unit("warrior").ap and skipped.order.is_empty() and not game.unit_turn_done(skipped), "Skip still heals, and the refill clears done")
	_ok(not runner.movement_only and runner.ap == cfg.unit("scout").ap and not game.unit_turn_done(runner), "End Turn refills the spent scout and clears movement-only")
	var guard := game.spawn_unit(0, "warrior", Vector2i(22, 8))
	guard.hp = 40
	_ok(game.fortify_unit(guard) and guard.ap == 0 and guard.order == GameSetup.ORDER_FORTIFY and guard.fortified and not guard.acted and game.unit_turn_done(guard), "Fortify sets AP to 0, leaves acted false, and is done this turn")
	game.end_turn()
	_ok(guard.hp == 50 and guard.fortified and guard.order == GameSetup.ORDER_FORTIFY and guard.ap == cfg.unit("warrior").ap and not game.unit_turn_done(guard), "a fortified unit with AP refilled is not done")
	_ok(game.has_unordered_moves(0), "refilled units with no order warn again")


func _test_orders_queue() -> void:
	print("[orders queue]")
	var cfg: GameConfig = GameConfig.load_file()
	var game := _blank_setup("plains")
	var origin := Vector2i(6, 6)
	var alpha := game.spawn_unit(0, "warrior", origin)
	var settler := game.spawn_unit(0, "settler", Vector2i(10, 6))
	var beta := game.spawn_unit(0, "warrior", Vector2i(14, 6))
	_ok(alpha != null and settler != null and beta != null, "three human units spawn in list order")
	_ok(game.unit_needs_orders(alpha) and game.unit_needs_orders(settler) and game.unit_needs_orders(beta), "AP left and no order needs orders")
	var queued := game.units_needing_orders(0)
	_ok(queued.size() == 3 and queued[0] == alpha and queued[1] == settler and queued[2] == beta, "the list is array order")
	_ok(game.units_needing_orders(1).is_empty(), "rivals are not in the human list")
	_ok(game.has_unordered_moves(0), "the warning matches a non-empty orders list")
	_ok(game.next_unit_needing_orders(0, alpha.id) == beta or game.next_unit_needing_orders(0, alpha.id) == settler, "next after the first is later in the list")
	_ok(game.next_unit_needing_orders(0, alpha.id) == settler, "next after A is B")
	_ok(game.next_unit_needing_orders(0, settler.id) == beta, "next after B is C")
	_ok(game.next_unit_needing_orders(0, beta.id) == alpha, "next after C wraps to A")
	_ok(game.next_unit_needing_orders(0, -1) == alpha, "nothing selected picks the first")
	alpha.ap = 0
	_ok(not game.unit_needs_orders(alpha) and game.unit_turn_done(alpha), "a unit at 0 AP does not need orders and is done")
	_ok(game.next_unit_needing_orders(0, beta.id) == settler, "a done unit is skipped when the list wraps")
	alpha.ap = cfg.unit("warrior").ap
	_ok(game.skip_unit(alpha) and not game.unit_needs_orders(alpha) and not alpha.acted and alpha.order == GameSetup.ORDER_SKIP, "Skip drops the unit out and leaves acted false")
	_ok(not game.next_unit_needing_orders(0, beta.id) == alpha, "a skipped unit is not next")
	var skipped_hp := alpha.hp
	alpha.hp = 40
	game.end_turn()
	_ok(alpha.hp == 50 and alpha.order.is_empty() and alpha.ap == cfg.unit("warrior").ap and game.unit_needs_orders(alpha), "after End Turn a Skip is back in the list and still healed")
	_ok(not game.unit_turn_done(alpha), "the refill clears done")
	_ok(skipped_hp == cfg.unit("warrior").hp, "the heal check started from a full bar")
	_ok(game.fortify_unit(beta) and not beta.acted and not game.unit_needs_orders(beta) and game.unit_turn_done(beta), "Fortify drops the unit out, leaves acted false, and is done this turn")
	var guarded_hp := beta.hp
	beta.hp = 40
	game.end_turn()
	_ok(beta.hp == 50 and beta.fortified and beta.order == GameSetup.ORDER_FORTIFY and beta.ap == cfg.unit("warrior").ap, "Fortify still heals and persists with AP refilled")
	_ok(not game.unit_needs_orders(beta) and not game.unit_turn_done(beta), "a fortified unit next turn is out of the queue and is not done")
	_ok(game.next_unit_needing_orders(0, alpha.id) != beta, "next skips the fortified unit")
	_ok(game.unit_needs_orders(alpha) and game.has_unordered_moves(0), "has_unordered_moves stays true while another unit needs orders")
	game.config.end_turn_warns_if_unordered = false
	_ok(not game.has_unordered_moves(0) and game.unit_needs_orders(alpha), "the warning flag can turn the check off without emptying the queue")
	game.config.end_turn_warns_if_unordered = true
	var only := game.spawn_unit(0, "scout", Vector2i(18, 6))
	only.ap = 0
	only.order = ""
	_ok(not game.unit_needs_orders(only), "the fresh zero-AP scout does not need orders")
	var runner := game.spawn_unit(0, "scout", Vector2i(4, 10))
	_ok(game.use_ability(runner, "sprint", runner.cell).is_empty() and runner.ap == 5 and game.unit_needs_orders(runner) and not game.unit_turn_done(runner), "Sprint with leftover AP stays in the queue and is not done")
	var cursor := runner.cell
	var spent := true
	for _i in 4:
		cursor = _step(cursor, Hex.EAST, 1)
		if not game.move_unit(runner, cursor) or not game.unit_needs_orders(runner):
			spent = false
			break
	_ok(spent and runner.ap == 1, "the scout stays in the queue while bonus AP remains")
	var last := _step(cursor, Hex.EAST, 1)
	game.map.set_land(last, "forest")
	_ok(game.move_unit(runner, last) and runner.ap == 0 and not game.unit_needs_orders(runner) and game.unit_turn_done(runner), "spending the last Sprint AP drops the scout out")
	var before_found := game.units_needing_orders(0).size()
	var following := game.next_unit_needing_orders(0, settler.id)
	_ok(following != null and following != settler and game.found_city(settler) != null and not game.players[0].units.has(settler), "Found removes the settler")
	var after_found := game.next_unit_needing_orders(0, settler.id)
	_ok(after_found == following and game.units_needing_orders(0).size() == before_found - 1, "after Found, next is the following living unit that needs orders")
	var rival := game.spawn_unit(1, "warrior", Vector2i(22, 12))
	_ok(rival != null and game.unit_needs_orders(rival) and not game.units_needing_orders(0).has(rival), "a rival that needs orders is only in that rival's list")
	# Ticket 33: idle human cities join the same orders list.
	var founded := game.cities[game.cities.size() - 1]
	_ok(game.city_needs_orders(founded) and founded.queue.is_empty(), "an empty-queue human city needs orders")
	_ok(game.enqueue(founded, "warrior").is_empty() and not game.city_needs_orders(founded), "a successful enqueue removes the city")
	_ok(not game.enqueue(founded, "nope").is_empty() and not game.city_needs_orders(founded), "a rejected enqueue leaves a non-empty queue alone")
	game.cancel_queue(founded, 0)
	_ok(founded.queue.is_empty() and game.city_needs_orders(founded), "cancel_queue of the last item joins immediately")
	var stuck := game.enqueue(founded, "settler")
	_ok(not stuck.is_empty() and founded.queue.is_empty(), "a size-1 city cannot queue a settler")
	founded.population = 2
	_ok(game.enqueue(founded, "settler").is_empty() and not game.city_needs_orders(founded), "a non-empty (stuck-capable) queue excludes the city")
	# Leave the settler queued so the city stays out while we check rivals and order.
	var rival_town := game.found_city(game.spawn_unit(1, "settler", Vector2i(24, 14)))
	_ok(rival_town != null and rival_town.queue.is_empty() and not game.city_needs_orders(rival_town), "rival cities never need orders")
	_ok(game.cities_needing_orders(1).is_empty() and game.cities_needing_orders(0).is_empty(), "no idle human city while the settler stays queued")
	game.cancel_queue(founded, 0)
	var idle_a := founded
	var idle_b := game.found_city(game.spawn_unit(0, "settler", Vector2i(4, 14)))
	_ok(idle_b != null and game.city_needs_orders(idle_a) and game.city_needs_orders(idle_b), "two idle human cities need orders")
	for unit in game.players[0].units:
		unit.ap = 0
		unit.order = ""
	var items := game.items_needing_orders(0)
	_ok(items.size() == 2 and str(items[0]["kind"]) == GameSetup.ORDERS_CITY and int(items[0]["id"]) == idle_a.id, "with no units left, cities fill the list in founding order")
	_ok(str(items[1]["kind"]) == GameSetup.ORDERS_CITY and int(items[1]["id"]) == idle_b.id, "the second idle city follows")
	_ok(game.has_unordered_moves(0), "has_unordered_moves is true when only a city is idle")
	var warrior_back := game.spawn_unit(0, "warrior", Vector2i(16, 14))
	items = game.items_needing_orders(0)
	_ok(items.size() == 3 and str(items[0]["kind"]) == GameSetup.ORDERS_UNIT and int(items[0]["id"]) == warrior_back.id, "combined order is units first")
	_ok(str(items[1]["kind"]) == GameSetup.ORDERS_CITY and int(items[1]["id"]) == idle_a.id and str(items[2]["kind"]) == GameSetup.ORDERS_CITY, "then idle cities in founding order")
	var after_warrior := game.next_item_needing_orders(0, GameSetup.ORDERS_UNIT, warrior_back.id)
	_ok(str(after_warrior.get("kind", "")) == GameSetup.ORDERS_CITY and int(after_warrior.get("id", -1)) == idle_a.id, "next after the unit is the first idle city")
	var after_last := game.next_item_needing_orders(0, GameSetup.ORDERS_CITY, idle_b.id)
	_ok(str(after_last.get("kind", "")) == GameSetup.ORDERS_UNIT and int(after_last.get("id", -1)) == warrior_back.id, "next wraps from the last idle city to the first unit")
	_ok(str(game.next_item_needing_orders(0, "", -1).get("kind", "")) == GameSetup.ORDERS_UNIT, "nothing selected picks the first item")
	warrior_back.ap = 0
	_ok(game.has_unordered_moves(0) and game.units_needing_orders(0).is_empty(), "only cities idle still warn")
	_ok(game.enqueue(idle_a, "warrior").is_empty() and game.enqueue(idle_b, "warrior").is_empty(), "queueing clears both cities")
	_ok(not game.has_unordered_moves(0) and game.items_needing_orders(0).is_empty(), "no warn when every city has a queue item and no unit needs orders")
	game.config.end_turn_warns_if_unordered = false
	game.cancel_queue(idle_a, 0)
	_ok(game.city_needs_orders(idle_a) and not game.has_unordered_moves(0), "the warning flag can turn city idle off")
	game.config.end_turn_warns_if_unordered = true
	# Capture that leaves the human an empty-queue city joins mid-turn.
	var prize_cell := Vector2i(20, 16)
	var prize := game.found_city(game.spawn_unit(1, "settler", prize_cell))
	_ok(prize != null and game.enqueue(prize, "warrior").is_empty() and not prize.queue.is_empty(), "rival city starts with a queue item")
	prize.hp = 0
	var taker := game.spawn_unit(0, "warrior", _step(prize_cell, Hex.WEST, 1))
	_ok(taker != null and game.move_unit(taker, prize_cell), "warrior walks onto the 0 HP city")
	_ok(prize.player == 0 and prize.queue.is_empty() and game.city_needs_orders(prize), "a capture that leaves an empty queue joins immediately")
	var saw_prize := false
	for item in game.items_needing_orders(0):
		if str(item.get("kind", "")) == GameSetup.ORDERS_CITY and int(item.get("id", -1)) == prize.id:
			saw_prize = true
			break
	_ok(saw_prize, "the captured city is in the combined list")


func _test_city_capture() -> void:
	print("[city attack and capture]")
	var cfg: GameConfig = GameConfig.load_file()
	var game := _blank_setup("plains")
	var origin := Vector2i(10, 8)
	var beside := _step(origin, Hex.EAST, 1)
	var city := game.found_city(game.spawn_unit(1, "settler", origin))
	var warrior := game.spawn_unit(0, "warrior", beside)
	_ok(city != null and city.hp == cfg.city_hp and city.max_hp == cfg.city_hp and not city.attacked, "a new city starts at full HP")
	var defense := Combat.defender_strength(cfg, float(cfg.city_defense), false, false)
	var dealt := Combat.damage(cfg, float(cfg.unit("warrior").attack), defense)
	var counter := Combat.damage(cfg, defense, float(cfg.unit("warrior").attack))
	var preview := game.ability_preview(warrior, game.unit_abilities(warrior)[0], city.cell)
	_ok(bool(preview["ok"]) and int(preview["damage"]) == dealt and int(preview["counter"]) == counter, "warrior preview uses city defense")
	_ok(dealt > 0 and counter > 0, "melee takes counter-damage from a city")
	game.map.set_land(origin, "hills")
	var hill_defense := Combat.defender_strength(cfg, float(cfg.city_defense), true, false)
	var hill_hit := game.ability_preview(warrior, game.unit_abilities(warrior)[0], city.cell)
	_ok(int(hill_hit["damage"]) == Combat.damage(cfg, float(cfg.unit("warrior").attack), hill_defense), "hills modify the city like any defender")
	game.map.set_land(origin, "plains")
	var before_hp := warrior.hp
	_ok(game.use_ability(warrior, game.unit_abilities(warrior)[0], city.cell).is_empty(), "warrior attack on a city resolves")
	_ok(city.hp == cfg.city_hp - dealt and city.attacked and warrior.hp == before_hp - counter, "city and warrior both lose HP")
	_ok(warrior.cell == beside and warrior.ap == 0, "a city attack does not advance the attacker")
	var archer := game.spawn_unit(0, "archer", _step(origin, Hex.EAST, 2))
	var shot := game.ability_preview(archer, game.unit_abilities(archer)[0], city.cell)
	_ok(bool(shot["ok"]) and int(shot["counter"]) == 0, "an archer takes no counter from a city")
	var archer_hp := archer.hp
	var city_before := city.hp
	_ok(game.use_ability(archer, game.unit_abilities(archer)[0], city.cell).is_empty(), "archer attack on a city resolves")
	_ok(archer.hp == archer_hp and archer.cell == _step(origin, Hex.EAST, 2) and city.hp == city_before - int(shot["damage"]), "archer damage lands and the archer stays put")
	var scout := game.spawn_unit(0, "scout", _step(origin, Hex.NORTHEAST, 1))
	var scout_preview := game.ability_preview(scout, game.unit_abilities(scout)[0], city.cell)
	_ok(bool(scout_preview["ok"]) and int(scout_preview["damage"]) > 0 and int(scout_preview["counter"]) > 0, "a scout attacks a city with the same formula")
	_ok(game.use_ability(scout, game.unit_abilities(scout)[0], city.cell).is_empty() and scout.hp < cfg.unit("scout").hp, "a scout takes the city's counter")
	warrior.ap = cfg.unit("warrior").ap
	var guard := 0
	while city.hp > 0 and guard < 8:
		guard += 1
		warrior.ap = cfg.unit("warrior").ap
		_ok(game.use_ability(warrior, game.unit_abilities(warrior)[0], city.cell).is_empty(), "follow-up city attack resolves")
	_ok(city.hp == 0 and game.cities.has(city), "city HP floors at 0 and the city stays")
	warrior.ap = cfg.unit("warrior").ap
	_ok(game.use_ability(warrior, game.unit_abilities(warrior)[0], city.cell).is_empty() and city.hp == 0, "another hit does not destroy the city")
	game.config.archers_can_zero_city_hp = false
	city.hp = 10
	archer.ap = cfg.unit("archer").ap
	_ok(game.use_ability(archer, game.unit_abilities(archer)[0], city.cell).is_empty() and city.hp == 1, "a ranged hit cannot zero a city when the flag is off")
	game.config.archers_can_zero_city_hp = true
	city.hp = 40
	city.attacked = false
	game.end_turn()
	_ok(city.hp == 50, "a city that was not attacked heals 10")
	city.hp = 95
	city.attacked = false
	game.end_turn()
	_ok(city.hp == 100, "city healing stops at max HP")
	city.hp = 40
	city.attacked = true
	game.end_turn()
	_ok(city.hp == 40 and not city.attacked, "an attacked city does not heal, and the flag clears")
	game.end_turn()
	_ok(city.hp == 50, "the next turn heals a city that was not attacked again")
	game.config.city_heal = 4
	city.hp = 40
	city.attacked = false
	game.end_turn()
	_ok(city.hp == 44, "city heal amount follows the config")
	game.config.city_heals_if_not_attacked = false
	city.hp = 40
	city.attacked = true
	game.end_turn()
	_ok(city.hp == 44, "cities heal after an attack when the flag is off")

	print("[capture]")
	game = _blank_setup("plains")
	origin = Vector2i(10, 8)
	beside = _step(origin, Hex.EAST, 1)
	city = game.found_city(game.spawn_unit(1, "settler", origin))
	warrior = game.spawn_unit(0, "warrior", beside)
	var rival_warrior := game.spawn_unit(1, "warrior", _step(origin, Hex.WEST, 6))
	var border := game.territory_cells(city).duplicate()
	var radius := city.radius
	var building := MapCity.Building.new()
	building.kind = "mana_well"
	building.cell = _step(origin, Hex.NORTHEAST, 1)
	city.buildings.append(building)
	_ok(game.enqueue(city, "warrior").is_empty(), "the city can queue a warrior")
	city.production_stored = 12
	city.population = 1
	var rate := CityRules.city_mana(game.config, city)
	_ok(game.mana_per_turn(1) == rate and game.mana_per_turn(0) == 0, "mana rate starts with the owner")
	_ok(not game.reachable_tiles(warrior).has(origin), "a healthy city blocks movement")
	city.hp = 0
	var scout_block := game.spawn_unit(0, "scout", _step(origin, Hex.SOUTHEAST, 1))
	var archer_block := game.spawn_unit(0, "archer", _step(origin, Hex.NORTHWEST, 1))
	_ok(not game.reachable_tiles(scout_block).has(origin) and not game.move_unit(scout_block, origin), "a scout cannot capture a city")
	_ok(not game.reachable_tiles(archer_block).has(origin) and not game.move_unit(archer_block, origin), "an archer cannot capture a city")
	game.config.melee_captures_city = false
	_ok(not game.capture_destination(warrior, origin) and not game.move_unit(warrior, origin), "the melee capture flag can turn capture off")
	game.config.melee_captures_city = true
	game.config.unit("warrior").can_capture = false
	_ok(not game.move_unit(warrior, origin), "can_capture false rejects the warrior")
	game.config.unit("warrior").can_capture = true
	var garrison := game.spawn_unit(1, "scout", _step(origin, Hex.WEST, 4))
	garrison.cell = origin
	_ok(game.enemy_at(warrior, city.cell) == garrison and game.can_use_ability(warrior, game.unit_abilities(warrior)[0], city.cell).is_empty(), "a military unit on the tile is the target")
	_ok(not game.move_unit(warrior, origin), "capture is blocked while a military unit stands on the city")
	garrison.hp = 5
	_ok(game.use_ability(warrior, game.unit_abilities(warrior)[0], garrison.cell).is_empty() and not game.players[1].units.has(garrison), "the garrison dies and the attacker does not step in")
	_ok(warrior.cell == beside and city.player == 1, "the city is still the rival's after the garrison dies")
	warrior.ap = game.config.unit("warrior").ap
	var far := _step(origin, Hex.WEST, city.radius + game.config.city_vision_beyond_border)
	_ok(game.fog.sight(1, far) == FogState.Sight.VISIBLE, "the owner sees the city vision ring")
	_ok(game.fog.sight(0, far) != FogState.Sight.VISIBLE, "the attacker does not see that ring yet")
	var pop_before := city.population
	_ok(game.move_unit(warrior, origin), "the warrior moves in and captures")
	_ok(city.player == 0 and warrior.cell == origin and warrior.ap == 0, "the capturer owns the city and ends with no movement")
	_ok(city.population == maxi(game.config.capture_population_min, pop_before - game.config.capture_population_loss), "population drops by the config, not below the minimum")
	_ok(city.hp == roundi(float(city.max_hp) * game.config.capture_hp_fraction), "HP resets to the config fraction")
	_ok(city.queue.is_empty() and city.production_stored == 0 and city.buildings.size() == 1 and city.buildings[0].kind == "mana_well", "the queue clears and the buildings stay")
	_ok(city.radius == radius, "the border radius stays")
	var borders_ok := true
	for cell in border:
		if game.owner_at(cell) != 0:
			borders_ok = false
	_ok(borders_ok and game.owner_at(building.cell) == 0, "border tiles change owner with the city")
	_ok(game.mana_per_turn(0) == CityRules.city_mana(game.config, city) and game.mana_per_turn(1) == 0, "mana per turn moves to the new owner")
	_ok(game.fog.sight(0, far) == FogState.Sight.VISIBLE, "the capturer gains the city's vision")
	_ok(game.fog.sight(1, far) == FogState.Sight.REVEALED, "the previous owner keeps the tile as revealed")
	_ok(game.players[1].eliminated and not game.players[1].units.has(rival_warrior) and game.cities.has(city), "capturing the last city with no settler eliminates that player and removes their units")
	game.end_turn()
	_ok(game.players[1].eliminated and not game.players[1].units.has(rival_warrior) and game.result == null, "the next turn leaves that player eliminated")

	game.config.city_hp = 80
	game.config.capture_hp_fraction = 0.25
	game.config.capture_population_loss = 3
	var tuned_at := Vector2i(2, 2)
	var tuned := game.found_city(game.spawn_unit(1, "settler", tuned_at))
	_ok(tuned != null and tuned.hp == 80 and tuned.max_hp == 80, "founding reads the tuned city HP")
	tuned.population = 2
	tuned.hp = 0
	var taker := game.spawn_unit(0, "warrior", _step(tuned_at, Hex.EAST, 1))
	_ok(game.move_unit(taker, tuned_at), "tuned capture resolves")
	_ok(tuned.population == 1 and tuned.hp == 20, "pop loss and HP percent follow the config")
	game.config.unit("scout").can_capture = true
	var scout_city := game.found_city(game.spawn_unit(1, "settler", Vector2i(2, 8)))
	scout_city.hp = 0
	var capturing_scout := game.spawn_unit(0, "scout", _step(Vector2i(2, 8), Hex.EAST, 1))
	_ok(game.move_unit(capturing_scout, scout_city.cell) and scout_city.player == 0, "a scout captures when can_capture is turned on")

	print("[settler capture]")
	game = _blank_setup("plains")
	origin = Vector2i(8, 8)
	var captor := game.spawn_unit(0, "warrior", origin)
	var settler := game.spawn_unit(1, "settler", _step(origin, Hex.EAST, 1))
	var past := _step(origin, Hex.EAST, 2)
	captor.ap = 1
	var reach := game.reachable_tiles(captor)
	_ok(reach.has(settler.cell) and int(reach[settler.cell]) == 0 and not reach.has(past), "a capture tile ends the move")
	captor.ap = 2
	_ok(game.move_unit(captor, settler.cell), "a warrior moves onto a lone settler")
	_ok(settler.owner == 0 and settler.cell == captor.cell and captor.ap == 0, "the settler changes owner and the mover stops")
	_ok(game.players[0].units.has(settler) and not game.players[1].units.has(settler), "the settler joins the captor's roster")
	var scout_taker := game.spawn_unit(0, "scout", _step(origin, Hex.WEST, 2))
	var second := game.spawn_unit(1, "settler", _step(scout_taker.cell, Hex.WEST, 1))
	_ok(game.move_unit(scout_taker, second.cell) and second.owner == 0, "a scout captures a settler without can_capture")
	var shooter := game.spawn_unit(0, "archer", Vector2i(14, 8))
	var victim := game.spawn_unit(1, "settler", _step(shooter.cell, Hex.EAST, 2))
	shooter.ap = 1
	_ok(not game.reachable_tiles(shooter).has(victim.cell), "the archer cannot walk onto the settler")
	_ok(game.use_ability(shooter, game.unit_abilities(shooter)[0], victim.cell).is_empty() and not game.players[1].units.has(victim), "a ranged attack destroys a lone settler")
	_ok(shooter.cell == Vector2i(14, 8), "the ranged attacker does not step onto the settler")
	var shield := game.spawn_unit(1, "warrior", Vector2i(18, 8))
	var hidden_settler := game.spawn_unit(1, "settler", _step(shield.cell, Hex.EAST, 1))
	hidden_settler.cell = shield.cell
	var hunter := game.spawn_unit(0, "warrior", _step(shield.cell, Hex.WEST, 1))
	_ok(game.enemy_at(hunter, hidden_settler.cell) == shield and game.can_use_ability(hunter, game.unit_abilities(hunter)[0], hidden_settler.cell).is_empty(), "a settler stacked with a military unit is not the target")
	_ok(not game.reachable_tiles(hunter).has(shield.cell), "the stacked tile cannot be entered")
	shield.hp = 5
	_ok(game.use_ability(hunter, game.unit_abilities(hunter)[0], shield.cell).is_empty() and game.players[1].units.has(hidden_settler), "killing the guard leaves the settler")
	hunter.ap = game.config.unit("warrior").ap
	_ok(game.move_unit(hunter, hidden_settler.cell) and hidden_settler.owner == 0, "the settler can be captured once the guard is dead")
	game.config.capture_lone_settler = false
	var walker := game.spawn_unit(0, "warrior", Vector2i(4, 4))
	var refused := game.spawn_unit(1, "settler", _step(walker.cell, Hex.EAST, 1))
	_ok(refused != null and not game.move_unit(walker, refused.cell), "the lone-settler flag can turn capture off")


func _test_spells() -> void:
	print("[spells]")
	var cfg: GameConfig = GameConfig.load_file()
	var columns := cfg.map_width
	var rows := cfg.map_height
	var open := Vector2i(10, 8)
	var radius := SpellRules.affected_tiles(cfg, columns, rows, "grow_forest", open, Hex.EAST)
	_ok(radius.size() == 7, "radius 1 is 7 tiles in the open")
	_ok(radius.has(open), "radius includes the target")
	for neighbor in Hex.neighbors(Hex.offset_to_axial(open)):
		_ok(radius.has(Hex.axial_to_offset(neighbor)), "radius includes %s" % neighbor)
	var corner := SpellRules.affected_tiles(cfg, columns, rows, "grow_forest", Vector2i.ZERO, Hex.EAST)
	_ok(corner.size() == 3 and corner.has(Vector2i.ZERO), "radius drops off-map tiles at the corner")
	for dir in 6:
		var line := SpellRules.affected_tiles(cfg, columns, rows, "carve_river", open, dir)
		_ok(line.size() == 4 and line[0] == open and line[3] == _step(open, dir, 3), "line of 4 %s" % Hex.DIRECTION_NAMES[dir])
	var clipped := SpellRules.affected_tiles(cfg, columns, rows, "carve_river", Vector2i.ZERO, Hex.WEST)
	_ok(clipped.size() == 1 and clipped[0] == Vector2i.ZERO, "a line drops tiles off the map")
	var axes: Array[Vector2] = []
	var face := Vector2((load("res://assets/art/bebop_tileset.tres") as TileSet).tile_size)
	var origin_px := Hex.offset_to_pixel(open, face)
	for dir in 6:
		axes.append(Hex.offset_to_pixel(_step(open, dir, 1), face) - origin_px)
	for dir in 6:
		_ok(SpellRules.sector(axes[dir], axes) == dir, "cursor toward %s picks that direction" % Hex.DIRECTION_NAMES[dir])
	_ok(SpellRules.sector(Vector2.ZERO, axes) == Hex.EAST, "the tile center casts east")
	_ok(SpellRules.sector(axes[Hex.EAST].rotated(0.25), axes) == Hex.EAST, "the east sector has width")
	var game := _blank_setup("plains")
	var origin := Vector2i(10, 8)
	_ok(game.players[0].mana == cfg.starting_mana, "a new player starts with the config mana")
	var city := game.found_city(game.spawn_unit(0, "settler", origin))
	var income := int(game.city_yields(city)["mana"])
	game.end_turn()
	_ok(game.players[0].mana == cfg.starting_mana + income, "end turn pools each city's mana yield")
	game.players[0].mana = 100
	var owned := _owned_of(game, 0)
	var inside := _step(origin, Hex.EAST, 4)
	var outside := _step(origin, Hex.EAST, 5)
	_ok(SpellRules.nearest_owned_distance(inside, owned) == 3, "range is measured from the nearest owned tile")
	_ok(SpellRules.nearest_owned_distance(outside, owned) == 4, "one step past the ring is distance 4")
	game.config.spells_require_revealed_target = false
	_ok(game.cast_reason(0, "grow_forest", inside, Hex.EAST).is_empty(), "distance 3 is inside range 3")
	_ok(game.cast_reason(0, "grow_forest", outside, Hex.EAST) == SpellRules.REASON_RANGE, "distance 4 is outside range 3")
	_ok(game.cast_reason(0, "ignite", _step(origin, Hex.EAST, 3), Hex.EAST).is_empty(), "ignite range 2 reaches distance 2 from the ring")
	_ok(game.cast_reason(0, "ignite", inside, Hex.EAST) == SpellRules.REASON_RANGE, "ignite range 2 rejects distance 3")
	var bare := _blank_setup("plains")
	bare.players[0].mana = 100
	bare.config.spells_require_revealed_target = false
	_ok(bare.cast_reason(0, "restore_plains", Vector2i(4, 4), Hex.EAST) == SpellRules.REASON_RANGE, "no owned tile means out of range")
	game.config.spells_require_revealed_target = true
	_ok(game.fog.sight(0, inside) == FogState.Sight.UNREVEALED, "the in-range edge is still unrevealed")
	_ok(game.cast_reason(0, "grow_forest", inside, Hex.EAST) == SpellRules.REASON_HIDDEN, "an unrevealed target is rejected")
	game.config.spells_require_revealed_target = false
	_ok(game.cast_reason(0, "grow_forest", inside, Hex.EAST).is_empty(), "the revealed flag can be turned off")
	game.config.spells_require_revealed_target = true
	var worked: Vector2i = (game.city_yields(city)["worked"] as Array)[0]
	var before: Dictionary = game.city_yields(city)
	var preview: Dictionary = game.spell_preview(0, "grow_forest", worked, Hex.EAST)
	_ok((preview["tiles"] as Array).size() == 7, "preview lists the whole radius")
	_ok((preview["skipped"] as Array).has(city.cell), "the city center is marked skipped")
	_ok(not (preview["changed"] as Array).has(city.cell), "the city center is not counted as changed")
	game.map.set_land(worked, "forest")
	preview = game.spell_preview(0, "grow_forest", worked, Hex.EAST)
	_ok(not (preview["changed"] as Array).has(worked), "a tile already of the spell's land is not a change")
	game.map.set_land(worked, "plains")
	var spent := game.players[0].mana
	_ok(game.cast_spell(0, "grow_forest", worked, Hex.EAST).is_empty(), "grow forest casts")
	_ok(game.map.land_at(worked) == "forest", "the worked tile becomes forest")
	_ok(game.map.land_at(city.cell) == "plains", "the city center stays plains")
	_ok(game.owner_at(worked) == 0 and game.owner_at(city.cell) == 0, "a cast does not change ownership")
	_ok(game.players[0].mana == spent - cfg.spell("grow_forest").mana, "mana is spent")
	_ok(game.cooldown_left(0, "grow_forest") == 2 and game.players[0].casts_this_turn == 1, "cooldown 2 starts on the cast turn")
	var after: Dictionary = game.city_yields(city)
	_ok(int(after["production"]) == int(before["production"]) + cfg.land("forest").production, "production updates from the live land")
	_ok(int(after["food"]) == int(before["food"]) - 1, "food updates from the live land")
	var walker := game.spawn_unit(0, "settler", city.cell)
	walker.ap = 1
	_ok(int(game.reachable_tiles(walker)[worked]) == 0, "the new forest move cost applies immediately")
	_ok(game.cast_spell(0, "grow_forest", worked, Hex.EAST) == SpellRules.REASON_COOLDOWN, "cooldown blocks the next cast")
	var turn_cast: int = game.turn
	game.end_turn()
	_ok(game.turn == turn_cast + 1 and game.cooldown_left(0, "grow_forest") == 1, "one owner turn leaves cooldown 1")
	_ok(game.players[0].casts_this_turn == 0, "the one-cast limit resets next turn")
	_ok(game.cast_reason(0, "grow_forest", worked, Hex.EAST) == SpellRules.REASON_COOLDOWN, "cooldown 2 is not ready on turn N+1")
	game.end_turn()
	_ok(game.turn == turn_cast + 2 and game.cooldown_left(0, "grow_forest") == 0, "cooldown 2 is ready on turn N+2")
	_ok(game.cast_reason(0, "restore_plains", worked, Hex.EAST).is_empty(), "another spell is castable once the turn resets")
	var limited := _spell_game()
	limited.config.spell("restore_plains").cooldown = 0
	limited.players[0].mana = 30
	var spot: Vector2i = (limited.city_yields(limited.cities[0])["worked"] as Array)[0]
	_ok(limited.cast_spell(0, "restore_plains", spot, Hex.EAST).is_empty(), "a zero cooldown spell casts")
	_ok(limited.cast_spell(0, "grow_forest", spot, Hex.EAST) == SpellRules.REASON_TURN, "one cast per turn")
	limited.end_turn()
	_ok(limited.cast_reason(0, "grow_forest", spot, Hex.EAST).is_empty(), "the next turn allows another cast")
	var priced := _spell_game()
	priced.players[0].mana = 10
	priced.config.spell("restore_plains").mana = 100
	var priced_tile: Vector2i = priced.cities[0].cell
	_ok(priced.cast_spell(0, "restore_plains", priced_tile, Hex.EAST) == SpellRules.REASON_MANA, "a raised cost rejects the cast")
	_ok(priced.players[0].mana == 10 and priced.map.land_at(priced_tile) == "plains", "a rejected cast spends nothing and changes nothing")
	priced.config.spell("restore_plains").mana = 4
	_ok(priced.cast_spell(0, "restore_plains", _step(priced_tile, Hex.EAST, 1), Hex.EAST).is_empty(), "a lowered cost casts")
	_ok(priced.players[0].mana == 6, "the tuned cost is what gets spent")
	var river := _spell_game()
	var mouth: Vector2i = _step(river.cities[0].cell, Hex.EAST, 1)
	var soaked := _step(mouth, Hex.EAST, 1)
	var standing := river.spawn_unit(0, "warrior", soaked)
	river.players[0].mana = 100
	_ok(standing != null and river.cast_spell(0, "carve_river", mouth, Hex.EAST).is_empty(), "carve river casts through a unit")
	_ok(river.map.land_at(mouth) == "water", "the empty tile becomes water")
	_ok(river.map.land_at(soaked) == "plains", "a unit skips a water result")
	_ok(river.map.land_at(_step(mouth, Hex.EAST, 2)) == "water", "the rest of the line still changes")
	river.players[0].casts_this_turn = 0
	river.players[0].spell_cooldowns.clear()
	river.config.skip_water_if_land_unit_present = false
	_ok(river.cast_spell(0, "carve_river", soaked, Hex.EAST).is_empty(), "the water skip follows the flag")
	_ok(river.map.land_at(soaked) == "water", "with the flag off the unit's tile becomes water")
	var keep := _spell_game()
	keep.config.city_center_never_terraformed = false
	keep.players[0].mana = 50
	_ok(keep.cast_spell(0, "grow_forest", keep.cities[0].cell, Hex.EAST).is_empty(), "the center flag can allow a cast")
	_ok(keep.map.land_at(keep.cities[0].cell) == "forest", "the center changes when the flag is off")
	var wide := _spell_game()
	wide.config.spells_require_revealed_target = false
	wide.players[0].mana = 80
	var far := _step(wide.cities[0].cell, Hex.EAST, 4)
	_ok(wide.cast_reason(0, "carve_river", far, Hex.EAST).is_empty(), "only the target has to be in range")
	wide.config.only_target_must_be_in_range = false
	_ok(wide.cast_reason(0, "carve_river", far, Hex.EAST) == SpellRules.REASON_RANGE, "the whole line is checked when the flag is off")
	wide.config.spell("carve_river").length = 2
	wide.config.only_target_must_be_in_range = true
	_ok(SpellRules.affected_tiles(wide.config, columns, rows, "carve_river", far, Hex.EAST).size() == 2, "line length follows the spell entry")
	var rival_game := _spell_game()
	var rival_at := _step(rival_game.cities[0].cell, Hex.EAST, 3)
	var rival_city := rival_game.found_city(rival_game.spawn_unit(1, "settler", rival_at))
	var rival_tile := _step(rival_at, Hex.WEST, 1)
	_ok(rival_city != null and rival_game.owner_at(rival_tile) == 1, "the neighbor belongs to the rival")
	rival_game.players[0].mana = 40
	_ok(rival_game.cast_spell(0, "grow_forest", rival_tile, Hex.EAST).is_empty(), "a spell can target rival land")
	_ok(rival_game.map.land_at(rival_tile) == "forest", "rival land changes")
	_ok(rival_game.owner_at(rival_tile) == 1 and rival_game.map.land_at(rival_city.cell) == "plains", "ownership stays and the rival center is skipped")
	var explored := _spell_game()
	var home := explored.cities[0].cell
	var watcher := explored.spawn_unit(0, "warrior", _step(home, Hex.EAST, 2))
	var seen := _step(home, Hex.EAST, 4)
	_ok(explored.fog.sight(0, seen) == FogState.Sight.VISIBLE, "a unit reveals the in-range edge")
	_ok(explored.move_unit(watcher, home), "the watcher steps back to the city")
	_ok(explored.fog.sight(0, seen) == FogState.Sight.REVEALED, "leaving the tile keeps it explored")
	_ok(explored.cast_reason(0, "restore_plains", seen, Hex.EAST).is_empty(), "an explored tile is a legal target")
	var mill_game := _spell_game()
	var mill_tile := _step(mill_game.cities[0].cell, Hex.EAST, 1)
	var mill := MapCity.Building.new()
	mill.kind = "lumber_mill"
	mill.cell = mill_tile
	mill_game.cities[0].buildings.append(mill)
	var forests_before := CityRules.adjacent_forests(mill_game.map, mill_tile)
	mill_game.players[0].mana = 40
	var beside := _step(mill_tile, Hex.EAST, 1)
	_ok(mill_game.cast_spell(0, "grow_forest", beside, Hex.EAST).is_empty(), "forest grows beside the mill")
	_ok(CityRules.adjacent_forests(mill_game.map, mill_tile) > forests_before, "the mill counts the new forest immediately")
	_ok(mill_game.cities[0].buildings.size() == 1 and mill_game.cities[0].buildings[0].cell == mill_tile, "the cast does not remove the building")
	var hills := _spell_game()
	var defender_cell := _step(hills.cities[0].cell, Hex.EAST, 1)
	var attacker := hills.spawn_unit(0, "warrior", hills.cities[0].cell)
	var defender := hills.spawn_unit(1, "warrior", defender_cell)
	var plain_damage := int(hills.ability_preview(attacker, hills.unit_abilities(attacker)[0], defender.cell)["damage"])
	hills.players[0].mana = 40
	_ok(hills.cast_spell(0, "raise_hills", defender_cell, Hex.EAST).is_empty(), "raise hills casts under the defender")
	_ok(hills.map.land_at(defender_cell) == "hills", "the defender stands on hills")
	_ok(int(hills.ability_preview(attacker, hills.unit_abilities(attacker)[0], defender.cell)["damage"]) < plain_damage, "hills defense uses the live land")


func _cap_ready(count: int) -> GameSetup:
	var game := _blank_setup("plains")
	game.config.spells_require_revealed_target = false
	for spell_id in GameConfig.SPELL_IDS:
		game.config.spell(spell_id).cooldown = 0
	var origin := Vector2i(2, 8)
	for i in count:
		var city := game.found_city(game.spawn_unit(0, "settler", _step(origin, Hex.EAST, i * 4)))
		if city == null:
			return game
	game.players[0].mana = 200
	return game


func _cast_restore(game: GameSetup) -> String:
	return game.cast_spell(0, "restore_plains", game.cities[0].cell, Hex.EAST)


func _test_spell_cap() -> void:
	print("[spell cap]")
	var empty := _blank_setup("plains")
	_ok(empty.max_casts(0) == 1, "no cities leaves the base cap")
	var one := _cap_ready(1)
	_ok(one.city_count(0) == 1 and one.max_casts(0) == 1, "one city caps at 1")
	_ok(_cast_restore(one).is_empty() and one.players[0].casts_this_turn == 1, "the first cast at one city succeeds")
	_ok(_cast_restore(one) == SpellRules.REASON_TURN, "a second cast is blocked at one city")
	var two := _cap_ready(2)
	_ok(two.city_count(0) == 2 and two.max_casts(0) == 1, "two cities still cap at 1")
	_ok(_cast_restore(two).is_empty(), "the first cast at two cities succeeds")
	_ok(_cast_restore(two) == SpellRules.REASON_TURN, "a second cast is blocked at two cities")

	var rising := _cap_ready(2)
	_ok(_cast_restore(rising).is_empty(), "a two-city player spends their one cast")
	_ok(_cast_restore(rising) == SpellRules.REASON_TURN, "the second cast is blocked before the third city")
	var third := rising.found_city(rising.spawn_unit(0, "settler", _step(Vector2i(2, 8), Hex.EAST, 8)))
	_ok(third != null and rising.city_count(0) == 3 and rising.max_casts(0) == 2, "founding the third city raises the cap at once")
	_ok(rising.spell_cap_notice == "Spell limit is now 2 per turn", "the bar notice names the new cap")
	_ok(_cast_restore(rising).is_empty() and rising.players[0].casts_this_turn == 2, "the raised cap allows the second cast")
	_ok(_cast_restore(rising) == SpellRules.REASON_TURN, "a third cast is blocked at three cities")
	var spent := rising.players[0].mana
	var casts_before_reset := rising.players[0].casts_this_turn
	rising.end_turn()
	_ok(rising.players[0].casts_this_turn == 0 and casts_before_reset == 2, "the counter resets on the next turn and the casts already made stood")
	_ok(rising.spell_cap_notice.is_empty(), "the notice clears when that turn ends")
	_ok(rising.max_casts(0) == 2 and _cast_restore(rising).is_empty(), "the higher cap is still there next turn")

	var logged := _blank_setup("plains")
	logged.seed_used = 24024
	logged.config.log_enabled = true
	logged.config.log_directory = _fresh_log_dir("spell-cap")
	logged.config.spells_require_revealed_target = false
	logged.open_log()
	for i in 3:
		logged.found_city(logged.spawn_unit(0, "settler", _step(Vector2i(2, 6), Hex.EAST, i * 4)))
	var cap_events: Array = []
	for event in _log_events(logged.log.absolute_path):
		if str(event.get("event", "")) == "spell_cap":
			cap_events.append(event)
	_ok(cap_events.size() == 1, "founding the third city logs one spell_cap")
	if cap_events.size() == 1:
		var row: Dictionary = cap_events[0]
		_ok(int(row["player"]) == 0 and int(row["old_cap"]) == 1 and int(row["new_cap"]) == 2 and str(row["cause"]) == "founded", "the founded event records player, old cap, new cap, and cause")

	var falling := _cap_ready(3)
	_ok(_cast_restore(falling).is_empty() and _cast_restore(falling).is_empty() and falling.players[0].casts_this_turn == 2, "three cities spend two casts")
	var mana_after_casts := falling.players[0].mana
	for i in 2:
		var rival_city := falling.found_city(falling.spawn_unit(1, "settler", _step(Vector2i(2, 14), Hex.EAST, i * 4)))
		_ok(rival_city != null, "rival city %d founded" % i)
	_ok(falling.max_casts(1) == 1, "two rival cities cap at 1")
	var victim := falling.cities[2]
	victim.hp = 0
	var taker := falling.spawn_unit(1, "warrior", _step(victim.cell, Hex.WEST, 1))
	_ok(taker != null and falling.move_unit(taker, victim.cell) and victim.player == 1, "capturing a city moves it")
	_ok(falling.city_count(0) == 2 and falling.max_casts(0) == 1, "dropping below three cities lowers the cap at once")
	_ok(falling.city_count(1) == 3 and falling.max_casts(1) == 2, "the capturer's third city raises their cap")
	_ok(falling.players[0].casts_this_turn == 2 and falling.players[0].mana == mana_after_casts, "casts already made stand when the cap falls")
	_ok(_cast_restore(falling) == SpellRules.REASON_TURN, "the fallen cap blocks another cast")
	_ok(falling.spell_cap_notice == "Spell limit is now 1 per turn", "the notice follows the human's new cap")
	falling.end_turn()
	_ok(falling.players[0].casts_this_turn == 0 and falling.max_casts(0) == 1, "the reset uses the lower cap")
	_ok(_cast_restore(falling).is_empty() and _cast_restore(falling) == SpellRules.REASON_TURN, "one cast is legal again, and the second is not")

	var capped := _cap_ready(6)
	_ok(capped.city_count(0) == 6 and capped.max_casts(0) == 2, "six cities stay at the limit of 2")
	capped.config.max_casts_cities_per_step = 0
	capped.config.max_casts_base = 4
	_ok(capped.max_casts(0) == 4, "a zero step leaves a flat base and ignores the limit")

	var ai := _blank_setup("plains")
	ai.config.spells_require_revealed_target = false
	for i in 3:
		ai.found_city(ai.spawn_unit(1, "settler", _step(Vector2i(4, 8), Hex.EAST, i * 4)))
	ai.players[1].mana = 200
	RivalAI.play(ai, 1)
	_ok(ai.max_casts(1) == 2 and ai.players[1].casts_this_turn == 2 and ai.players[1].mana < 200, "the AI casts up to the cap")


## Typical-site hard targets from ticket 24. The full seed table lives in
## tests/pace_report.gd and is not part of this suite.
func _test_pace_site() -> void:
	print("[pace site]")
	var PaceSite = load("res://tests/pace_site.gd")
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var expand: Dictionary = PaceSite.play_site(cfg, "expand")
	_ok(int(expand["first_forest"]) == 1, "expand Grow Forest is turn 1")
	_ok(int(expand["casts_t15"]) >= 4 and int(expand["casts_t15"]) <= 7, "expand casts by T15 are 4–7")
	_ok(int(expand["casts_t25"]) >= 10 and int(expand["casts_t25"]) <= 15, "expand casts by T25 are 10–15")
	_ok(int(expand["casts_26_35"]) >= 12, "expand casts in T26–35 are at least 12")
	_ok(int(expand["casts_t50"]) >= 50, "expand casts by T50 are at least 50")
	var bank_expand := int((expand.get("t50", {}) as Dictionary).get("bank", 999))
	_ok(bank_expand < 100, "expand banked mana at T50 is under 100")
	var granary: Dictionary = PaceSite.play_site(cfg, "granary")
	_ok(int(granary["first_forest"]) == 1, "granary Grow Forest is turn 1")
	_ok(int(granary["first_building"]) >= 6 and int(granary["first_building"]) <= 9, "granary-first finishes in T6–T9")
	_ok(int(granary["casts_t15"]) >= 4 and int(granary["casts_t15"]) <= 7, "granary casts by T15 are 4–7")
	_ok(int(granary["casts_t25"]) >= 10 and int(granary["casts_t25"]) <= 15, "granary casts by T25 are 10–15")
	_ok(int(granary["casts_26_35"]) >= 12, "granary casts in T26–35 are at least 12")
	_ok(int(granary["casts_t50"]) >= 50, "granary casts by T50 are at least 50")
	var bank_granary := int((granary.get("t50", {}) as Dictionary).get("bank", 999))
	_ok(bank_granary < 100, "granary banked mana at T50 is under 100")
	var rebuild: Dictionary = PaceSite.rebuild(cfg)
	_ok(bool(rebuild["within_7"]), "a lost city is replaceable within about 7 turns")


func _test_rival_land_updates() -> void:
	print("[rival land]")
	var cfg: GameConfig = GameConfig.load_file()
	_ok(not cfg.spells_change_tile_ownership, "spells do not change ownership")
	_ok(cfg.land("plains").move_cost == 1 and cfg.land("forest").move_cost == 2 and cfg.land("hills").move_cost == 2, "plains 1, forest and hills 2")
	var game := _spell_game()
	# These cases are about the land write, not fog. The smoke covers a revealed target.
	game.config.spells_require_revealed_target = false
	var home: MapCity = game.cities[0]
	var rival_at := _step(home.cell, Hex.EAST, 3)
	var rival := game.found_city(game.spawn_unit(1, "settler", rival_at))
	_ok(rival != null and Hex.distance(Hex.offset_to_axial(home.cell), Hex.offset_to_axial(rival.cell)) == 3, "rival city is three tiles out")
	var owners_before := _owner_snapshot(game)
	var worked: Vector2i = (game.city_yields(rival)["worked"] as Array)[0]
	_ok(game.owner_at(worked) == 1 and game.map.land_at(worked) == "plains", "the rival works an owned plains tile")
	var before: Dictionary = game.city_yields(rival)
	var turn_before := game.turn
	var rate_before := game.mana_per_turn(1)
	var human_rate := game.mana_per_turn(0)
	game.players[0].mana = 100
	game.config.spell("grow_forest").radius = 0
	_ok(game.cast_spell(0, "grow_forest", worked, Hex.EAST).is_empty(), "grow forest on the rival worked tile")
	_ok(game.turn == turn_before, "the yield change does not wait for End Turn")
	_ok(game.map.land_at(worked) == "forest" and game.owner_at(worked) == 1, "rival land changes and the owner stays")
	_ok(_owners_match(game, owners_before), "no tile changes owner")
	var forested: Dictionary = game.city_yields(rival)
	var forest_gain := cfg.land("forest").production - cfg.land("plains").production
	var forest_food := cfg.land("forest").food - cfg.land("plains").food
	_ok(int(forested["production"]) == int(before["production"]) + forest_gain, "plains to forest raises rival production immediately")
	_ok(int(forested["food"]) == int(before["food"]) + forest_food, "plains to forest lowers rival food immediately")
	_ok((forested["worked"] as Array).has(worked), "the better forest stays worked")
	_ok(int(forested["mana"]) == int(before["mana"]) and game.mana_per_turn(1) == rate_before and game.mana_per_turn(0) == human_rate, "land does not change mana per turn")
	_allow_another_cast(game, 0)
	game.config.spell("restore_plains").radius = 0
	_ok(game.cast_spell(0, "restore_plains", worked, Hex.EAST).is_empty(), "restore plains on the same tile")
	_ok(game.turn == turn_before and game.map.land_at(worked) == "plains" and game.owner_at(worked) == 1, "forest to plains keeps the owner")
	var restored: Dictionary = game.city_yields(rival)
	_ok(int(restored["production"]) == int(before["production"]) and int(restored["food"]) == int(before["food"]), "forest to plains lowers production again")
	var other := _other_owned(game, rival, worked)
	_ok(other.x >= 0 and not (game.city_yields(rival)["worked"] as Array).has(other), "a second owned tile is not worked yet")
	_allow_another_cast(game, 0)
	_ok(game.cast_spell(0, "grow_forest", other, Hex.EAST).is_empty(), "forest grows on the tile the city was not working")
	var switched: Dictionary = game.city_yields(rival)
	_ok((switched["worked"] as Array).has(other) and not (switched["worked"] as Array).has(worked), "the rival city reworks the new forest immediately")
	_ok(game.turn == turn_before, "reassignment does not wait for End Turn")
	var mill_tile := _step(home.cell, Hex.EAST, 1)
	var outer := _step(mill_tile, Hex.NORTHEAST, 1)
	_ok(game.owner_at(outer) == -1 and game.map.land_at(outer) == "plains", "the mill's outer neighbor is unowned plains")
	var mill := MapCity.Building.new()
	mill.kind = "lumber_mill"
	mill.cell = mill_tile
	home.buildings.append(mill)
	var mill_before := int(game.city_yields(home)["production"])
	var forests_before := CityRules.adjacent_forests(game.map, mill_tile)
	var worked_home: Array = game.city_yields(home)["worked"]
	_allow_another_cast(game, 0)
	_ok(game.cast_spell(0, "grow_forest", outer, Hex.EAST).is_empty(), "forest grows beside the mill")
	_ok(CityRules.adjacent_forests(game.map, mill_tile) == forests_before + 1, "the mill sees the new forest")
	_ok(int(game.city_yields(home)["production"]) == mill_before + cfg.lumber_mill_production_per_adjacent_forest, "mill production rises immediately")
	_ok(_same_cells(game.city_yields(home)["worked"], worked_home), "an unowned forest does not change which tiles are worked")
	_allow_another_cast(game, 0)
	_ok(game.cast_spell(0, "restore_plains", outer, Hex.EAST).is_empty(), "restore plains removes the mill's forest")
	_ok(CityRules.adjacent_forests(game.map, mill_tile) == forests_before, "the mill loses that forest")
	_ok(int(game.city_yields(home)["production"]) == mill_before, "mill production falls immediately")
	var well := MapCity.Building.new()
	well.kind = "mana_well"
	well.cell = _step(rival.cell, Hex.WEST, 1)
	rival.buildings.append(well)
	var with_well := rate_before + cfg.mana_well_mana
	_ok(game.mana_per_turn(1) == with_well, "a mana well changes the rate")
	_allow_another_cast(game, 0)
	_ok(game.cast_spell(0, "grow_forest", worked, Hex.EAST).is_empty(), "another land change beside the well")
	_ok(game.mana_per_turn(1) == with_well and int(game.city_yields(rival)["mana"]) == with_well, "land still does not change the mana rate")
	var mover := _blank_setup("plains")
	var mover_city := mover.found_city(mover.spawn_unit(0, "settler", Vector2i(10, 8)))
	var walker := mover.spawn_unit(0, "warrior", mover_city.cell)
	var step_tile := _step(walker.cell, Hex.EAST, 1)
	var past := _step(walker.cell, Hex.EAST, 2)
	mover.players[0].mana = 50
	mover.config.spell("raise_hills").radius = 0
	var reach_before: Dictionary = mover.reachable_tiles(walker)
	_ok(reach_before.has(step_tile) and reach_before.has(past), "both plains steps are reachable")
	_ok(mover.cast_spell(0, "raise_hills", step_tile, Hex.EAST).is_empty(), "raise hills on the first step")
	_ok(mover.map.land_at(step_tile) == "hills" and mover.turn == 1, "the step is hills before End Turn")
	var reach_after: Dictionary = mover.reachable_tiles(walker)
	_ok(reach_after.has(step_tile) and int(reach_after[step_tile]) == 0, "the hill still costs the warrior's two moves")
	_ok(not reach_after.has(past), "the tile beyond the hill drops out of the reachable set")
	game.players[0].mana = 100
	var attacker := game.spawn_unit(0, "warrior", home.cell)
	var defender := game.spawn_unit(1, "warrior", _step(home.cell, Hex.WEST, 1))
	_ok(attacker != null and defender != null, "combatants stand on plains")
	var plain_hit: Dictionary = game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(bool(plain_hit["ok"]) and game.map.land_at(defender.cell) == "plains", "the preview is legal on plains")
	_allow_another_cast(game, 0)
	game.config.spell("raise_hills").radius = 0
	var defender_owner := game.owner_at(defender.cell)
	_ok(game.cast_spell(0, "raise_hills", defender.cell, Hex.EAST).is_empty(), "raise hills under the defender")
	_ok(game.map.land_at(defender.cell) == "hills" and game.owner_at(defender.cell) == defender_owner and game.turn == turn_before, "hills land is live and ownership stays")
	var hill_hit: Dictionary = game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(int(hill_hit["damage"]) < int(plain_hit["damage"]), "hills defense lowers damage immediately")
	_ok(int(hill_hit["counter"]) > int(plain_hit["counter"]), "hills defense raises the counter immediately")
	_allow_another_cast(game, 0)
	_ok(game.cast_spell(0, "restore_plains", defender.cell, Hex.EAST).is_empty(), "restore plains under the defender")
	var back: Dictionary = game.ability_preview(attacker, game.unit_abilities(attacker)[0], defender.cell)
	_ok(game.map.land_at(defender.cell) == "plains", "the hill is gone")
	_ok(int(back["damage"]) == int(plain_hit["damage"]) and int(back["counter"]) == int(plain_hit["counter"]), "removing the hill restores both damage numbers")


func _allow_another_cast(game: GameSetup, player: int) -> void:
	# The one-cast limit is not an End Turn. Clearing it keeps growth, healing, and mana unpaid.
	game.players[player].casts_this_turn = 0
	game.players[player].spell_cooldowns.clear()


func _other_owned(game: GameSetup, city: MapCity, skip: Vector2i) -> Vector2i:
	for cell in game.territory_cells(city):
		if cell != city.cell and cell != skip and game.map.land_at(cell) == "plains":
			return cell
	return Vector2i(-1, -1)


func _owner_snapshot(game: GameSetup) -> Dictionary:
	var owners := {}
	for row in game.map.height:
		for col in game.map.width:
			var cell := Vector2i(col, row)
			owners[cell] = game.owner_at(cell)
	return owners


func _owners_match(game: GameSetup, owners: Dictionary) -> bool:
	for cell in owners.keys():
		if game.owner_at(cell) != int(owners[cell]):
			return false
	return true


func _same_cells(left: Variant, right: Variant) -> bool:
	var a: Array = left
	var b: Array = right
	if a.size() != b.size():
		return false
	for cell in a:
		if not b.has(cell):
			return false
	return true


func _spell_game() -> GameSetup:
	var game := _blank_setup("plains")
	game.found_city(game.spawn_unit(0, "settler", Vector2i(10, 8)))
	game.players[0].mana = 100
	return game


func _owned_of(game: GameSetup, player: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in game.owned_cells():
		if game.owner_at(cell) == player:
			out.append(cell)
	return out


func _test_end_turn_key() -> void:
	print("[end turn key]")
	_ok(InputMap.has_action("end_turn"), "end_turn action exists")
	var bound := false
	for event in InputMap.action_get_events("end_turn"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ENTER:
			bound = true
	_ok(bound, "Enter is bound to end_turn")
	_ok(_key_bound("skip_unit", KEY_S), "S is bound to skip_unit")
	_ok(_key_bound("fortify_unit", KEY_F), "F is bound to fortify_unit")


func _key_bound(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _same_setup(a: GameSetup, b: GameSetup) -> bool:
	if a.seed_used != b.seed_used or a.map.lands != b.map.lands or a.players.size() != b.players.size():
		return false
	for i in a.players.size():
		var left: Array = a.players[i].units
		var right: Array = b.players[i].units
		if left.size() != right.size():
			return false
		for j in left.size():
			if left[j].cell != right[j].cell or left[j].unit_type != right[j].unit_type:
				return false
		for row in a.map.height:
			for col in a.map.width:
				var cell := Vector2i(col, row)
				if a.fog.sight(i, cell) != b.fog.sight(i, cell):
					return false
	return true


func _leaf_list(data: Dictionary, prefix: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for key in data.keys():
		var path := str(key) if prefix.is_empty() else "%s.%s" % [prefix, str(key)]
		var value: Variant = data[key]
		if value is Dictionary:
			out.append_array(_leaf_list(value, path))
		else:
			out.append(path)
	return out


func _same_set(a: PackedStringArray, b: PackedStringArray) -> bool:
	if a.size() != b.size():
		print("    path count ", a.size(), " vs ", b.size())
		return false
	var have := {}
	for path in a:
		have[path] = true
	for path in b:
		if not have.has(path):
			print("    missing from json or extra required: ", path)
			return false
	return true


func _values_match(actual: Variant, expected: Variant) -> bool:
	if actual is Dictionary and expected is Dictionary:
		if actual.size() != expected.size():
			print("    dict size ", actual.keys(), " vs ", expected.keys())
			return false
		for key in expected.keys():
			if not actual.has(key) or not _values_match(actual[key], expected[key]):
				print("    mismatch at ", key)
				return false
		return true
	if actual is Array and expected is Array:
		if actual.size() != expected.size():
			return false
		for i in actual.size():
			if not _values_match(actual[i], expected[i]):
				return false
		return true
	if (actual is int or actual is float) and (expected is int or expected is float):
		return is_equal_approx(float(actual), float(expected))
	return actual == expected


func _test_land_effects() -> void:
	print("[land effects]")
	var types: Array[String] = ["settler", "scout", "warrior", "archer"]
	for type in types:
		var blocked := _blank_setup("plains")
		var origin := Vector2i(8, 8)
		var unit := blocked.spawn_unit(0, type, origin)
		var water := _step(origin, Hex.EAST, 1)
		blocked.map.set_land(water, "water")
		var reach := blocked.reachable_tiles(unit)
		_ok(unit != null and not reach.has(water), "%s reachable set excludes water" % type)
		_ok(not blocked.move_unit(unit, water) and unit.cell == origin, "%s cannot enter water" % type)
		for dir in 6:
			blocked.map.set_land(_step(origin, dir, 1), "water")
		blocked.map.set_land(_step(origin, Hex.EAST, 2), "plains")
		_ok(blocked.reachable_tiles(unit).is_empty(), "%s cannot path through a ring of water" % type)
		_ok(blocked.spawn_unit(1, type, water) == null, "%s cannot spawn on water" % type)
	var kept := _spell_game()
	kept.config.spells_require_revealed_target = false
	var home := kept.cities[0].cell
	var stood := _step(home, Hex.EAST, 2)
	var walker := kept.spawn_unit(0, "warrior", stood)
	_ok(kept.cast_spell(0, "carve_river", stood, Hex.EAST).is_empty(), "carve river still casts when a unit stands in the line")
	_ok(walker.cell == stood and kept.map.land_at(stood) == "plains", "water does not replace the tile under a unit")
	var spells: Array[String] = ["grow_forest", "raise_hills", "ignite", "restore_plains"]
	for spell_id in spells:
		var shifted := _spell_game()
		shifted.config.spells_require_revealed_target = false
		var tile := _step(shifted.cities[0].cell, Hex.EAST, 2)
		if spell_id == "restore_plains":
			shifted.map.set_land(tile, "forest")
		var standing := shifted.spawn_unit(0, "scout", tile)
		_ok(shifted.cast_spell(0, spell_id, tile, Hex.EAST).is_empty(), "%s casts under a unit" % spell_id)
		_ok(standing.cell == tile and shifted.map.land_at(tile) == shifted.config.spell(spell_id).land, "%s changes the tile and leaves the unit" % spell_id)
	_test_building_destruction()
	_test_volcanic_damage()


func _test_building_destruction() -> void:
	var data := GameConfig.read_json(GameConfig.PATH)
	var volcanic: Dictionary = (data["volcanic"] as Dictionary).duplicate()
	volcanic.erase("damage")
	data["volcanic"] = volcanic
	_ok(GameConfig.missing_paths(data).has("volcanic.damage"), "missing volcanic.damage is reported")
	var kinds: Array[String] = ["granary", "mana_well", "lumber_mill"]
	for kind in kinds:
		var game := _spell_game()
		game.config.spells_require_revealed_target = false
		game.config.spell("carve_river").length = 1
		var city: MapCity = game.cities[0]
		var plot := _step(city.cell, Hex.EAST, 1)
		var beside := _step(city.cell, Hex.WEST, 1)
		if kind == "lumber_mill":
			for direction in [Hex.EAST, Hex.NORTHEAST, Hex.SOUTHEAST]:
				game.map.set_land(_step(plot, direction, 1), "forest")
		var building := MapCity.Building.new()
		building.kind = kind
		building.cell = plot
		city.buildings.append(building)
		var neighbor := MapCity.Building.new()
		neighbor.kind = "granary"
		neighbor.cell = beside
		city.buildings.append(neighbor)
		var before: Dictionary = game.city_yields(city)
		var rate := game.mana_per_turn(0)
		var preview: Dictionary = game.spell_preview(0, "carve_river", plot, Hex.EAST)
		_ok((preview["destroyed"] as Array).size() == 1 and (preview["destroyed"] as Array).has(plot), "%s preview names the drowned tile" % kind)
		_ok(not (preview["destroyed"] as Array).has(beside), "%s preview leaves the neighbor" % kind)
		_ok(game.cast_spell(0, "carve_river", plot, Hex.EAST).is_empty(), "%s tile becomes water" % kind)
		_ok(game.map.land_at(plot) == "water" and game.map.land_at(beside) == "plains", "%s water stops at that tile" % kind)
		_ok(city.buildings.size() == 1 and city.buildings[0].cell == beside, "%s is removed and the neighbor stays" % kind)
		_ok(game.owner_at(plot) == 0, "%s water keeps its owner" % kind)
		var after: Dictionary = game.city_yields(city)
		if kind == "granary":
			_ok(int(after["food"]) == int(before["food"]) - game.config.granary_food, "granary food is gone immediately")
			_ok(int(after["surplus"]) == int(before["surplus"]) - game.config.granary_food, "growth surplus drops with the granary")
		elif kind == "mana_well":
			_ok(int(after["mana"]) == int(before["mana"]) - game.config.mana_well_mana, "mana well city mana drops immediately")
			_ok(game.mana_per_turn(0) == rate - game.config.mana_well_mana, "destroying a mana well lowers mana per turn by 2")
		else:
			var bonus := game.config.lumber_mill_production_per_adjacent_forest * 3
			_ok(int(after["production"]) == int(before["production"]) - bonus, "lumber mill production is gone immediately")
		_ok(game.placement_reason(city, kind, plot) == GameSetup.REASON_WATER_BUILD, "%s tile is free and cannot be built on" % kind)
		_ok(not game.placement_tiles(city, kind).has(plot), "%s water is not a placement tile" % kind)
	var queued := _spell_game()
	queued.config.spells_require_revealed_target = false
	queued.config.spell("carve_river").length = 1
	var town: MapCity = queued.cities[0]
	var reserved := _step(town.cell, Hex.EAST, 1)
	_ok(queued.enqueue(town, "scout").is_empty() and queued.enqueue(town, "granary", reserved).is_empty(), "a building queues behind a unit")
	town.production_stored = 7
	_ok(queued.cast_spell(0, "carve_river", reserved, Hex.EAST).is_empty(), "water covers a queued building tile")
	_ok(town.queue.size() == 1 and town.queue[0].item_id == "scout" and town.production_stored == 7, "a later queued building is dropped and the head keeps its progress")
	var head := _spell_game()
	head.config.spells_require_revealed_target = false
	head.config.spell("carve_river").length = 1
	var camp: MapCity = head.cities[0]
	var chosen := _step(camp.cell, Hex.EAST, 1)
	_ok(head.enqueue(camp, "granary", chosen).is_empty() and head.enqueue(camp, "warrior").is_empty(), "a building can lead the queue")
	camp.production_stored = 12
	_ok(head.cast_spell(0, "carve_river", chosen, Hex.EAST).is_empty(), "water covers the head building")
	_ok(camp.queue.size() == 1 and camp.queue[0].item_id == "warrior" and camp.production_stored == 0, "a drowned head item is dropped and nothing is refunded")
	var shore := _step(camp.cell, Hex.NORTHEAST, 1)
	head.map.set_land(shore, "water")
	_ok(head.placement_reason(camp, "granary", shore) == GameSetup.REASON_WATER_BUILD, "an empty water tile rejects a building")
	var spared := _spell_game()
	spared.config.spells_require_revealed_target = false
	spared.config.water_destroys_building = false
	spared.config.spell("carve_river").length = 1
	var kept_city: MapCity = spared.cities[0]
	var kept_plot := _step(kept_city.cell, Hex.EAST, 1)
	var kept_building := MapCity.Building.new()
	kept_building.kind = "granary"
	kept_building.cell = kept_plot
	kept_city.buildings.append(kept_building)
	_ok((spared.spell_preview(0, "carve_river", kept_plot, Hex.EAST)["destroyed"] as Array).is_empty(), "the destroy flag gates the preview")
	_ok(spared.cast_spell(0, "carve_river", kept_plot, Hex.EAST).is_empty(), "water still changes when the flag is off")
	_ok(kept_city.buildings.size() == 1 and spared.map.land_at(kept_plot) == "water", "the flag off leaves the building")
	_ok(spared.placement_reason(kept_city, "granary", kept_plot) == GameSetup.REASON_OCCUPIED, "a building left on water still occupies the tile")
	var stuck := _spell_game()
	stuck.config.spells_require_revealed_target = false
	stuck.config.water_destroys_building = false
	stuck.config.spell("carve_river").length = 1
	var stuck_city: MapCity = stuck.cities[0]
	var stuck_plot := _step(stuck_city.cell, Hex.EAST, 1)
	_ok(stuck.enqueue(stuck_city, "granary", stuck_plot).is_empty() and stuck.enqueue(stuck_city, "warrior").is_empty(), "a granary can lead the queue with the destroy flag off")
	stuck_city.production_stored = 40
	_ok(stuck.cast_spell(0, "carve_river", stuck_plot, Hex.EAST).is_empty(), "water covers a queued tile while the flag is off")
	_ok(stuck_city.queue.size() == 1 and stuck_city.queue[0].item_id == "warrior" and stuck_city.production_stored == 0, "the queued building is dropped and the head's production is discarded")
	var before_units := stuck.players[0].units.size()
	stuck_city.production_stored = stuck.config.unit("warrior").cost
	stuck.end_turn()
	_ok(stuck_city.queue.is_empty(), "End Turn finishes the unit behind the drowned building")
	_ok(stuck.players[0].units.size() == before_units + 1, "that unit completes instead of leaving the granary stuck")
	var drowned := _spell_game()
	drowned.config.spells_require_revealed_target = false
	drowned.config.spell("carve_river").length = 1
	var wet: MapCity = drowned.cities[0]
	var wet_plot := _step(wet.cell, Hex.EAST, 1)
	var occupied := drowned.spawn_unit(0, "warrior", wet_plot)
	var wet_building := MapCity.Building.new()
	wet_building.kind = "mana_well"
	wet_building.cell = wet_plot
	wet.buildings.append(wet_building)
	var wet_rate := drowned.mana_per_turn(0)
	_ok(drowned.cast_spell(0, "carve_river", wet_plot, Hex.EAST).is_empty(), "a unit shields its tile from water")
	_ok(occupied.cell == wet_plot and drowned.map.land_at(wet_plot) == "plains" and wet.buildings.size() == 1, "the shielded building stays")
	_ok(drowned.mana_per_turn(0) == wet_rate, "a skipped tile does not change mana per turn")
	var rival_game := _spell_game()
	rival_game.config.spells_require_revealed_target = false
	rival_game.config.spell("carve_river").length = 1
	var rival_at := _step(rival_game.cities[0].cell, Hex.EAST, 3)
	var rival := rival_game.found_city(rival_game.spawn_unit(1, "settler", rival_at))
	var rival_plot := _step(rival_at, Hex.WEST, 1)
	var rival_well := MapCity.Building.new()
	rival_well.kind = "mana_well"
	rival_well.cell = rival_plot
	rival.buildings.append(rival_well)
	var rival_rate := rival_game.mana_per_turn(1)
	_ok(rival_game.cast_spell(0, "carve_river", rival_plot, Hex.EAST).is_empty(), "a spell can drown a rival building")
	_ok(rival.buildings.is_empty() and rival_game.owner_at(rival_plot) == 1, "the rival building is gone and the owner stays")
	_ok(rival_game.mana_per_turn(1) == rival_rate - rival_game.config.mana_well_mana, "the rival mana rate drops immediately")


func _test_volcanic_damage() -> void:
	var game := _blank_setup("plains")
	var origin := Vector2i(6, 6)
	var warrior := game.spawn_unit(0, "warrior", origin)
	var keeper := game.spawn_unit(0, "settler", Vector2i(2, 2))
	_ok(keeper != null, "a settler elsewhere keeps the human in the game when the warrior dies")
	game.map.set_land(origin, "volcanic")
	game.end_turn()
	_ok(warrior.hp == warrior.max_hp - game.config.volcanic_damage, "idle full HP on volcanic ground loses the hazard after the capped heal")
	warrior.hp = 40
	game.end_turn()
	_ok(warrior.hp == 40 and game.players[0].units.has(warrior), "a wounded idle unit nets 0")
	warrior.hp = 5
	game.end_turn()
	_ok(warrior.hp == 5 and game.players[0].units.has(warrior), "healing runs before volcanic damage")
	warrior.hp = 40
	warrior.acted = true
	game.end_turn()
	_ok(warrior.hp == 30, "a unit that acted skips healing and takes the hazard")
	warrior.hp = 10
	warrior.acted = true
	game.end_turn()
	_ok(not game.players[0].units.has(warrior), "10 HP with no heal removes the unit")
	var mover := game.spawn_unit(0, "scout", origin)
	var plains := _step(origin, Hex.EAST, 1)
	var mover_hp := mover.hp
	_ok(game.move_unit(mover, plains), "the scout steps off volcanic ground")
	game.end_turn()
	_ok(mover.hp == mover_hp and mover.cell == plains, "a unit that leaves before End Turn takes no volcanic damage")
	var safe := game.spawn_unit(0, "archer", _step(plains, Hex.EAST, 1))
	var safe_hp := safe.hp
	game.end_turn()
	_ok(safe.hp == safe_hp, "a unit on plains takes no volcanic damage")
	var roster: Array[String] = ["scout", "warrior", "archer"]
	for type in roster:
		var typed := _blank_setup("volcanic")
		var unit := typed.spawn_unit(0, type, Vector2i(4, 4))
		unit.acted = true
		var before := unit.hp
		typed.end_turn()
		_ok(unit.hp == before - typed.config.volcanic_damage, "%s takes volcanic damage" % type)
	var settlers := _blank_setup("volcanic")
	var settler := settlers.spawn_unit(0, "settler", Vector2i(4, 4))
	settlers.end_turn()
	_ok(settler != null and not settlers.players[0].units.has(settler), "a settler on volcanic ground is removed")
	var rivals := _blank_setup("plains")
	var rival := rivals.spawn_unit(1, "warrior", Vector2i(5, 5))
	rivals.map.set_land(rival.cell, "volcanic")
	rival.acted = true
	var rival_hp := rival.hp
	rivals.end_turn()
	_ok(rival.hp == rival_hp - rivals.config.volcanic_damage, "a rival on volcanic ground takes the damage")
	var city_game := _blank_setup("plains")
	var city := city_game.found_city(city_game.spawn_unit(0, "settler", Vector2i(8, 8)))
	city_game.map.set_land(city.cell, "volcanic")
	var guard := city_game.spawn_unit(0, "warrior", city.cell)
	guard.acted = true
	var guard_hp := guard.hp
	city_game.end_turn()
	_ok(guard.hp == guard_hp - city_game.config.volcanic_damage and city_game.cities.has(city), "a unit on a volcanic city tile takes damage and the city stays")
	var born := _blank_setup("plains")
	var born_city := born.found_city(born.spawn_unit(0, "settler", Vector2i(8, 8)))
	born.map.set_land(born_city.cell, "volcanic")
	born_city.population = born.config.unit("settler").min_city_size
	_ok(born.enqueue(born_city, "settler").is_empty(), "a settler can be queued onto a volcanic city center")
	born_city.production_stored = born.config.unit("settler").cost
	var born_before := born.players[0].units.size()
	born.end_turn()
	_ok(born_city.queue.is_empty() and born.cities.has(born_city), "cities finish the settler before volcanic damage")
	var born_settlers := 0
	for unit in born.players[0].units:
		if unit.unit_type == "settler":
			born_settlers += 1
	_ok(born.players[0].units.size() == born_before and born_settlers == 0, "the settler completed onto the volcanic center dies in that same End Turn")
	var founder_game := _blank_setup("volcanic")
	var founder := founder_game.spawn_unit(0, "settler", Vector2i(8, 8))
	_ok(founder_game.can_found(founder).is_empty(), "founding is allowed on volcanic ground")
	var tuned := _blank_setup("volcanic")
	tuned.config.volcanic_damage = 3
	var tuned_unit := tuned.spawn_unit(0, "warrior", Vector2i(3, 3))
	tuned_unit.acted = true
	var tuned_hp := tuned_unit.hp
	tuned.end_turn()
	_ok(tuned_unit.hp == tuned_hp - 3, "volcanic damage follows volcanic.damage")
	var spared := _blank_setup("volcanic")
	spared.config.volcanic_can_kill = false
	var low := spared.spawn_unit(0, "scout", Vector2i(3, 3))
	low.hp = 4
	low.acted = true
	spared.end_turn()
	_ok(low.hp == 1 and spared.players[0].units.has(low), "volcanic.can_kill false leaves the unit at 1 HP")
	var civilian := spared.spawn_unit(0, "settler", Vector2i(5, 5))
	spared.end_turn()
	_ok(spared.players[0].units.has(civilian), "a settler stays when volcanic kills are off")
	var quiet := _blank_setup("volcanic")
	quiet.config.volcanic_flat = false
	var quiet_unit := quiet.spawn_unit(0, "warrior", Vector2i(3, 3))
	quiet_unit.acted = true
	var quiet_hp := quiet_unit.hp
	quiet.end_turn()
	_ok(quiet_unit.hp == quiet_hp, "volcanic.flat false deals no damage")
	var later := _blank_setup("volcanic")
	later.config.volcanic_timing = "never"
	var later_unit := later.spawn_unit(0, "warrior", Vector2i(3, 3))
	later_unit.acted = true
	var later_hp := later_unit.hp
	later.end_turn()
	_ok(later_unit.hp == later_hp, "only end_of_owner_turn volcanic damage is applied")
	var ignited := _spell_game()
	ignited.config.spells_require_revealed_target = false
	var spot := _step(ignited.cities[0].cell, Hex.EAST, 2)
	var ignited_unit := ignited.spawn_unit(0, "warrior", spot)
	ignited_unit.acted = true
	var ignited_hp := ignited_unit.hp
	_ok(ignited.cast_spell(0, "ignite", spot, Hex.EAST).is_empty(), "ignite casts under a unit")
	_ok(ignited.map.land_at(spot) == "volcanic" and ignited_unit.cell == spot and ignited_unit.hp == ignited_hp, "ignite leaves the unit unhurt until End Turn")
	ignited.end_turn()
	_ok(ignited_unit.hp == ignited_hp - ignited.config.volcanic_damage, "the next End Turn damages the unit on the new volcanic tile")


func _test_win_loss() -> void:
	print("[win/loss]")
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var started := GameSetup.start_with_seed(cfg, 12345)
	_ok(started != null and started.result == null and MatchResult.latest == null, "a new game has no ending")
	_ok(started.turn == 1, "a new game starts on turn 1")
	for player in started.players:
		_ok(not player.eliminated and started.settler_count(player.index) >= 1, "player %d starts with a settler and is not eliminated" % player.index)
		_ok(started.score(player.index) == 0, "player %d starts at score 0" % player.index)

	var game := _blank_setup("plains")
	var origin := Vector2i(10, 8)
	var water := _step(origin, Hex.EAST, 1)
	game.map.set_land(water, "water")
	var city := game.found_city(game.spawn_unit(0, "settler", origin))
	_ok(city != null and not game.players[0].eliminated and game.result == null, "founding is not an elimination")
	_ok(game.owner_at(origin) == 0, "the city center counts as a controlled tile")
	_ok(game.owner_at(water) == 0, "claimed water counts as a controlled tile")
	_ok(game.tile_count(0) == 7 and game.territory_cells(city).size() == 7, "radius 1 is 7 tiles, water and center included")
	_ok(game.city_count(0) == 1 and game.population_total(0) == 1, "one city and its population")
	_ok(game.score(0) == 7 * game.config.score_per_tile + game.config.score_per_city + game.config.score_per_population, "default score weights")
	_ok(game.score(0) == 20, "default score is 20")
	game.config.score_per_tile = 4
	game.config.score_per_city = 5
	game.config.score_per_population = 6
	_ok(game.score(0) == 7 * 4 + 5 + 6, "tuned score weights")
	_ok(game.score_line(0) == "You %d" % game.score(0), "the top-bar line uses the live score")
	_ok(game.score_line(1) == "Rival 2 (aggressive) %d" % game.score(1), "a rival score line names its profile")
	_ok(game.score_line(2) == "Rival 3 (settler) %d" % game.score(2), "the second rival names its own profile")
	game.config.score_per_tile = 1
	game.config.score_per_city = 10
	game.config.score_per_population = 3
	var before_spell := game.score(0)
	game.players[0].mana = 100
	game.config.spells_require_revealed_target = false
	_ok(game.cast_spell(0, "grow_forest", origin, Hex.EAST).is_empty(), "a spell resolves")
	_ok(game.score(0) == before_spell and game.owner_at(origin) == 0, "a spell that keeps ownership leaves the score unchanged")

	var kept := _blank_setup("plains")
	var kept_city := kept.found_city(kept.spawn_unit(1, "settler", origin))
	var spare := kept.spawn_unit(1, "settler", Vector2i(2, 2))
	var guard := kept.spawn_unit(1, "warrior", Vector2i(16, 8))
	kept_city.hp = 0
	var taker := kept.spawn_unit(0, "warrior", _step(origin, Hex.EAST, 1))
	kept.spawn_unit(0, "settler", Vector2i(2, 6))
	_ok(kept.move_unit(taker, origin), "the city is captured while a settler remains")
	_ok(not kept.players[1].eliminated and kept.players[1].units.has(spare) and kept.players[1].units.has(guard), "a settler keeps the player and their units in the game")
	_ok(kept.result == null, "one rival with a settler does not end the game")

	var captured := _blank_setup("plains")
	var lone := captured.spawn_unit(1, "settler", Vector2i(8, 8))
	var leftover := captured.spawn_unit(1, "warrior", Vector2i(12, 8))
	var captor := captured.spawn_unit(0, "warrior", _step(lone.cell, Hex.WEST, 1))
	captured.spawn_unit(0, "settler", Vector2i(2, 2))
	captured.spawn_unit(2, "settler", Vector2i(2, 8))
	_ok(captured.move_unit(captor, lone.cell), "the warrior captures the settler")
	_ok(lone.owner == 0 and captured.players[1].eliminated and not captured.players[1].units.has(leftover), "settler capture eliminates a player with no city and removes their units")
	_ok(captured.result == null and captured.turn == 1, "another rival still in the game keeps it going")

	var volcano := _blank_setup("plains")
	var doomed := volcano.spawn_unit(1, "settler", Vector2i(6, 6))
	volcano.map.set_land(doomed.cell, "volcanic")
	var parked := volcano.spawn_unit(1, "warrior", Vector2i(10, 6))
	volcano.spawn_unit(0, "settler", Vector2i(2, 2))
	volcano.spawn_unit(2, "settler", Vector2i(2, 8))
	volcano.end_turn()
	_ok(volcano.players[1].eliminated and not volcano.players[1].units.has(doomed) and not volcano.players[1].units.has(parked), "volcanic death of the last settler eliminates that player at End Turn")
	_ok(volcano.result == null and volcano.turn == 2, "eliminating one rival does not end the turn-limit clock")

	var conquest := _blank_setup("plains")
	conquest.turn = 10
	conquest.spawn_unit(0, "settler", Vector2i(2, 2))
	var first := conquest.spawn_unit(1, "settler", Vector2i(8, 8))
	var second := conquest.spawn_unit(2, "settler", Vector2i(14, 8))
	var army := conquest.spawn_unit(2, "warrior", Vector2i(16, 8))
	var hunter := conquest.spawn_unit(0, "warrior", _step(first.cell, Hex.WEST, 1))
	_ok(conquest.move_unit(hunter, first.cell) and conquest.players[1].eliminated and conquest.result == null, "the first rival's elimination is not yet conquest")
	var beside := _step(hunter.cell, Hex.EAST, 1)
	second.cell = beside
	conquest._refresh_fog()
	hunter.ap = conquest.config.unit("warrior").ap
	_ok(conquest.move_unit(hunter, beside), "the warrior captures the last rival settler")
	_ok(conquest.players[2].eliminated and not conquest.players[2].units.has(army), "the last rival's military is removed")
	_ok(conquest.result != null and conquest.result.human_won and conquest.result.ending == MatchResult.REASON_CONQUEST, "conquest wins immediately, before turn 50")
	_ok(conquest.turn == 10, "conquest does not advance the turn")
	var mana_before := conquest.players[0].mana
	conquest.end_turn()
	_ok(conquest.turn == 10 and conquest.players[0].mana == mana_before, "End Turn does nothing after the game is over")
	_ok(conquest.move_unit(hunter, _step(beside, Hex.EAST, 1)) == false, "a move is rejected after the game is over")
	_ok(conquest.cast_spell(0, "grow_forest", Vector2i(4, 4), Hex.EAST) == GameSetup.REASON_OVER, "a spell is rejected after the game is over")
	_ok(conquest.result.rows.size() == 3, "the result lists every player")
	var saw_conquest := false
	var saw_eliminated := 0
	for row in conquest.result.rows:
		_ok(row.score == row.tiles * 1 + row.cities * 10 + row.population * 3, "row score matches the formula")
		if row.reason == MatchResult.REASON_CONQUEST and row.human:
			saw_conquest = true
		if row.reason == MatchResult.REASON_ELIMINATED:
			saw_eliminated += 1
	_ok(saw_conquest and saw_eliminated == 2, "conquest names the winner and the eliminated rivals")

	var loss := _blank_setup("plains")
	var human_settler := loss.spawn_unit(0, "settler", Vector2i(8, 8))
	var human_warrior := loss.spawn_unit(0, "warrior", Vector2i(12, 8))
	var rival_warrior := loss.spawn_unit(1, "warrior", _step(human_settler.cell, Hex.EAST, 1))
	loss.spawn_unit(1, "settler", Vector2i(2, 2))
	loss.spawn_unit(2, "settler", Vector2i(2, 8))
	_ok(loss.move_unit(rival_warrior, human_settler.cell), "a rival captures the human settler")
	_ok(loss.players[0].eliminated and not loss.players[0].units.has(human_warrior), "the human's leftover units are removed")
	_ok(loss.result != null and not loss.result.human_won and loss.result.ending == MatchResult.REASON_ELIMINATED, "eliminating the human is Defeat")
	_ok(loss.turn == 1, "defeat does not advance the turn")
	var human_row: MatchResult.Row = loss.result.rows[0]
	_ok(human_row.reason == MatchResult.REASON_ELIMINATED, "the human's row says Eliminated")

	var limit := _blank_setup("plains")
	limit.spawn_unit(0, "settler", Vector2i(4, 4))
	limit.spawn_unit(1, "settler", Vector2i(8, 4))
	limit.spawn_unit(2, "settler", Vector2i(12, 4))
	limit.turn = 50
	limit.end_turn()
	_ok(limit.result != null and limit.result.ending == MatchResult.REASON_SCORE and not limit.result.human_won, "turn 50 with a tie is Defeat")
	_ok(limit.turn == 50, "the turn counter never reaches 51")
	limit.end_turn()
	_ok(limit.turn == 50, "another End Turn stays on 50")

	var early := _blank_setup("plains")
	early.config.turn_limit = 3
	early.spawn_unit(0, "settler", Vector2i(4, 4))
	early.spawn_unit(1, "settler", Vector2i(8, 4))
	early.spawn_unit(2, "settler", Vector2i(12, 4))
	early.end_turn()
	_ok(early.turn == 2 and early.result == null, "turn 1 of a 3-turn game advances")
	early.end_turn()
	_ok(early.turn == 3 and early.result == null, "the limit turn is still playable")
	early.end_turn()
	_ok(early.result != null and early.result.ending == MatchResult.REASON_SCORE and early.turn == 3, "tuned turn_limit 3 ends on turn 3")

	var scored := _blank_setup("plains")
	var human_city := scored.found_city(scored.spawn_unit(0, "settler", Vector2i(4, 4)))
	var rival_city := scored.found_city(scored.spawn_unit(1, "settler", Vector2i(10, 4)))
	scored.spawn_unit(2, "settler", Vector2i(4, 12))
	_ok(human_city != null and rival_city != null, "two cities can tie")
	_ok(scored.score(0) == scored.score(1) and scored.tile_count(0) == scored.tile_count(1) and scored.city_count(0) == scored.city_count(1), "the cities tie on score, tiles, and city count")
	scored.turn = scored.config.turn_limit
	scored.end_turn()
	_ok(scored.result != null and not scored.result.human_won and scored.result.ending == MatchResult.REASON_SCORE, "an even score at the limit eliminates the human on the last tie-break")
	_ok(scored.turn == scored.config.turn_limit, "a score ending leaves the turn on the limit")

	var ahead := _blank_setup("plains")
	ahead.found_city(ahead.spawn_unit(0, "settler", Vector2i(4, 4)))
	ahead.spawn_unit(1, "settler", Vector2i(10, 4))
	ahead.spawn_unit(2, "settler", Vector2i(4, 12))
	ahead.turn = ahead.config.turn_limit
	ahead.end_turn()
	_ok(ahead.result != null and ahead.result.human_won and ahead.result.ending == MatchResult.REASON_SCORE, "a strictly higher score wins at the turn limit")

	var human_lead := {"player": 0, "score": 20, "tiles": 7, "cities": 1}
	var rival_low := {"player": 1, "score": 10, "tiles": 20, "cities": 3}
	var rival_tiles := {"player": 1, "score": 20, "tiles": 8, "cities": 0}
	var rival_cities := {"player": 1, "score": 20, "tiles": 7, "cities": 2}
	var rival_even := {"player": 1, "score": 20, "tiles": 7, "cities": 1}
	var order: PackedStringArray = PackedStringArray(["tiles", "cities", "human_loses"])
	_ok(ScoreRules.ranks_above(human_lead, rival_low, order, 0), "a higher score ranks first")
	_ok(ScoreRules.ranks_above(rival_tiles, human_lead, order, 0) and not ScoreRules.ranks_above(human_lead, rival_tiles, order, 0), "equal score, more tiles wins")
	_ok(ScoreRules.ranks_above(rival_cities, human_lead, order, 0) and not ScoreRules.ranks_above(human_lead, rival_cities, order, 0), "equal score and tiles, more cities wins")
	_ok(not ScoreRules.ranks_above(human_lead, rival_even, order, 0) and ScoreRules.ranks_above(rival_even, human_lead, order, 0), "a full tie makes the human lose")
	_ok(ScoreRules.human_is_first([human_lead, rival_low, {"player": 2, "score": 0, "tiles": 0, "cities": 0}], order, 0), "the human is first only when they beat every rival")
	_ok(not ScoreRules.human_is_first([human_lead, rival_even], order, 0), "one tied rival is enough for the human to lose")

	var tiled := _blank_setup("plains")
	tiled.config.score_per_tile = 0
	tiled.config.score_per_city = 0
	tiled.config.score_per_population = 0
	var wide := tiled.found_city(tiled.spawn_unit(0, "settler", Vector2i(4, 4)))
	var narrow := tiled.found_city(tiled.spawn_unit(1, "settler", Vector2i(10, 4)))
	tiled.spawn_unit(2, "settler", Vector2i(4, 12))
	var extra := _step(wide.cell, Hex.EAST, 2)
	tiled._claim_cell(wide, extra)
	_ok(tiled.owner_at(extra) == 0, "an extra tile can be claimed for the tie-break")
	_ok(tiled.tile_count(0) > tiled.tile_count(1) and tiled.score(0) == tiled.score(1), "scores tie while the human holds more tiles")
	tiled.turn = tiled.config.turn_limit
	tiled.end_turn()
	_ok(tiled.result != null and tiled.result.human_won, "more tiles wins a score tie on the turn limit")

	var civic := _blank_setup("plains")
	civic.config.score_per_tile = 0
	civic.config.score_per_city = 0
	civic.config.score_per_population = 0
	civic.config.tie_order = PackedStringArray(["cities", "tiles", "human_loses"])
	civic.found_city(civic.spawn_unit(0, "settler", Vector2i(4, 4)))
	civic.found_city(civic.spawn_unit(1, "settler", Vector2i(10, 4)))
	civic.found_city(civic.spawn_unit(1, "settler", Vector2i(16, 4)))
	civic.spawn_unit(2, "settler", Vector2i(4, 12))
	_ok(civic.city_count(1) > civic.city_count(0) and civic.score(0) == civic.score(1), "scores tie while the rival has more cities")
	civic.turn = civic.config.turn_limit
	civic.end_turn()
	_ok(civic.result != null and not civic.result.human_won and civic.result.ending == MatchResult.REASON_SCORE, "more cities wins when that tie-break comes first")

	var same_turn := _blank_setup("plains")
	same_turn.turn = same_turn.config.turn_limit
	same_turn.spawn_unit(0, "settler", Vector2i(2, 2))
	var gone := same_turn.spawn_unit(2, "settler", Vector2i(8, 4))
	var closer := same_turn.spawn_unit(0, "warrior", _step(gone.cell, Hex.EAST, 1))
	_ok(same_turn.move_unit(closer, gone.cell) and same_turn.result == null, "one rival remains on the limit turn")
	var last := same_turn.spawn_unit(1, "settler", Vector2i(6, 8))
	same_turn.map.set_land(last.cell, "volcanic")
	same_turn.end_turn()
	_ok(same_turn.result != null and same_turn.result.human_won and same_turn.result.ending == MatchResult.REASON_CONQUEST, "conquest on the limit turn beats the score ending")
	_ok(same_turn.turn == same_turn.config.turn_limit, "that conquest still does not reach the next turn")

	var raw: Dictionary = GameConfig.read_json(GameConfig.PATH)
	var missing_score: Dictionary = raw.duplicate(true)
	(missing_score["score"] as Dictionary).erase("per_tile")
	_ok(GameConfig.missing_paths(missing_score).has("score.per_tile"), "missing score.per_tile is reported")
	var missing_ties: Dictionary = raw.duplicate(true)
	(missing_ties["ties"] as Dictionary).erase("order")
	_ok(GameConfig.missing_paths(missing_ties).has("ties.order"), "missing ties.order is reported")


func _test_game_log() -> void:
	print("[game log]")
	var cfg: GameConfig = GameConfig.load_file()
	var off_dir := _fresh_log_dir("off")
	cfg.log_enabled = false
	cfg.log_directory = off_dir
	var quiet := GameSetup.start_with_seed(cfg, 12345)
	_ok(quiet != null and quiet.log != null and not quiet.log.active, "logging off still starts a game")
	_ok(_jsonl_files(off_dir).is_empty(), "log.enabled false writes no file")

	var start_dir := _fresh_log_dir("start")
	var started_cfg: GameConfig = GameConfig.load_file()
	started_cfg.log_enabled = true
	started_cfg.log_directory = start_dir
	var started := GameSetup.start_with_seed(started_cfg, 12345)
	_ok(started != null and started.log.active, "a new game opens a log")
	if started == null or not started.log.active:
		return
	_ok(started.log.absolute_path.begins_with(start_dir), "the log is in the configured directory")
	_ok(started.log.absolute_path.ends_with("_12345.jsonl") or started.log.absolute_path.contains("_12345_"), "the file name carries the seed")
	var started_events := _log_events(started.log.absolute_path)
	_ok(started_events.size() == 1 and started_events[0] is Dictionary, "the start line parses as JSON")
	if started_events.is_empty() or not (started_events[0] is Dictionary):
		return
	var start_event: Dictionary = started_events[0]
	_ok(str(start_event["event"]) == "start", "the first line is a start event")
	_ok(int(start_event["seed"]) == 12345, "the start event records the seed")
	_ok(int(start_event["turn_limit"]) == started_cfg.turn_limit, "the start event records turn_limit")
	var start_map: Dictionary = start_event["map"]
	_ok(int(start_map["width"]) == started_cfg.map_width and int(start_map["height"]) == started_cfg.map_height, "the start event records the map size")
	var start_score: Dictionary = start_event["score"]
	_ok(int(start_score["per_tile"]) == started_cfg.score_per_tile and int(start_score["per_city"]) == started_cfg.score_per_city and int(start_score["per_population"]) == started_cfg.score_per_population, "the start event records the score weights")
	_ok(str(start_event["timestamp"]).contains("T"), "the start event has a wall-clock timestamp")
	var start_players: Array = start_event["players"]
	_ok(start_players.size() == started.players.size(), "the start event lists every player")
	var players_ok := start_players.size() == started.players.size()
	for i in start_players.size():
		var logged: Dictionary = start_players[i]
		var player := started.players[i]
		var expected_name := MatchResult.player_name(player.index, started.human_index)
		var expected_profile := started.config.ai_profile_name(player.index)
		if int(logged["index"]) != player.index or str(logged["name"]) != expected_name or str(logged["color"]) != player.color or bool(logged["human"]) != player.human or str(logged["profile"]) != expected_profile:
			players_ok = false
	_ok(players_ok, "player index, name, color, human flag, and profile match the game")
	_ok(str(start_event.get("difficulty", "")) == "normal", "a start with no choice logs normal")
	var extras_ok := true
	for i in start_players.size():
		var extra_logged: Dictionary = start_players[i]
		var listed: Variant = extra_logged.get("extra_units", null)
		if not (listed is Array) or (listed as Array).size() != 0:
			extras_ok = false
	_ok(extras_ok, "normal logs no extra units")
	var again := GameSetup.start_with_seed(started_cfg, 12345)
	_ok(again != null and again.log.absolute_path != started.log.absolute_path, "a second New Game opens a new file")
	_ok(_jsonl_files(start_dir).size() == 2, "both games have a file")
	var abandoned := _log_events(started.log.absolute_path)
	_ok(_count_kind(abandoned, "end") == 0 and _count_kind(abandoned, "start") == 1, "a game left without finishing has no end line")

	var blocker := "/tmp/bebop-ticket19-not-a-directory"
	var blocked_file := FileAccess.open(blocker, FileAccess.WRITE)
	if blocked_file != null:
		blocked_file.store_string("x")
		blocked_file.close()
	var bad_cfg: GameConfig = GameConfig.load_file()
	bad_cfg.log_enabled = true
	bad_cfg.log_directory = blocker + "/logs"
	var bad := GameSetup.start_with_seed(bad_cfg, 42)
	_ok(bad != null and bad.players.size() == bad_cfg.player_count and not bad.log.active, "an unwritable directory does not stop the game")
	if bad != null:
		bad.end_turn()
		_ok(bad.turn == 2 and bad.result == null, "play continues after the log warning")

	var radius := _logged_game("radius")
	var radius_city := radius.found_city(radius.spawn_unit(0, "settler", Vector2i(10, 8)))
	radius.players[0].mana = 100
	var east := _step(radius_city.cell, Hex.EAST, 1)
	radius.map.set_land(east, "forest")
	var radius_preview: Dictionary = radius.spell_preview(0, "grow_forest", radius_city.cell, Hex.EAST)
	var radius_expected := _tile_oracle(radius, radius_preview)
	_ok(radius.cast_spell(0, "grow_forest", radius_city.cell, Hex.EAST).is_empty(), "grow forest casts for the log")
	var radius_events := _log_events(radius.log.absolute_path)
	_ok(_count_kind(radius_events, "cast") == 1 and radius_events.size() == 2, "a radius cast logs exactly one cast event")
	var radius_cast: Dictionary = radius_events[1]
	_ok(str(radius_cast["event"]) == "cast" and str(radius_cast["spell"]) == "grow_forest" and str(radius_cast["spell_name"]) == "Grow Forest", "the radius event names the spell")
	_ok(str(radius_cast["shape"]) == "radius" and radius_cast["direction"] == null, "a radius cast has no direction")
	_ok(int(radius_cast["turn"]) == 1 and int(radius_cast["player"]) == 0 and str(radius_cast["player_name"]) == "You", "the radius cast records the human on turn 1")
	_ok(int(radius_cast["mana"]) == radius.config.spell("grow_forest").mana, "the radius cast records the mana cost")
	var radius_target: Dictionary = radius_cast["target"]
	_ok(int(radius_target["col"]) == radius_city.cell.x and int(radius_target["row"]) == radius_city.cell.y, "the radius target is the city cell")
	_ok(_tiles_equal(radius_cast["tiles"], radius_expected), "radius tiles match the preview: from, to, skip, owner")
	var saw_center := false
	var saw_same := false
	var saw_change := false
	for tile in radius_cast["tiles"]:
		var row: Dictionary = tile
		if int(row["col"]) == radius_city.cell.x and int(row["row"]) == radius_city.cell.y:
			saw_center = str(row["skip"]) == SpellRules.SKIP_CENTER and str(row["from"]) == str(row["to"]) and int(row["owner"]) == 0
		elif int(row["col"]) == east.x and int(row["row"]) == east.y:
			saw_same = str(row["from"]) == "forest" and str(row["to"]) == "forest" and str(row["skip"]).is_empty() and int(row["owner"]) == 0
		elif str(row["from"]) == "plains" and str(row["to"]) == "forest" and str(row["skip"]).is_empty():
			saw_change = true
	_ok(saw_center and saw_same and saw_change, "center is skipped, forest stays, plains become forest")
	var before_blocked := radius_events.size()
	_ok(radius.cast_spell(0, "grow_forest", radius_city.cell, Hex.EAST) == SpellRules.REASON_COOLDOWN, "cooldown blocks a second radius cast")
	radius.players[0].mana = 0
	_ok(radius.cast_spell(0, "raise_hills", east, Hex.EAST) == SpellRules.REASON_MANA, "mana blocks a cast")
	radius.players[0].mana = 100
	_ok(radius.cast_spell(0, "restore_plains", east, Hex.EAST) == SpellRules.REASON_TURN, "the cap blocks a second cast")
	radius.config.max_casts_cities_per_step = 0
	radius.config.max_casts_base = 5
	var far := Vector2i(0, 0)
	_ok(radius.cast_spell(0, "restore_plains", far, Hex.EAST) == SpellRules.REASON_RANGE, "range blocks a cast")
	_ok(_log_events(radius.log.absolute_path).size() == before_blocked, "blocked casts log nothing")

	var line := _logged_game("line")
	var line_city := line.found_city(line.spawn_unit(0, "settler", Vector2i(10, 8)))
	line.players[0].mana = 100
	var mouth := _step(line_city.cell, Hex.EAST, 1)
	var shielded := _step(mouth, Hex.EAST, 1)
	var beyond := _step(shielded, Hex.EAST, 1)
	var granary := MapCity.Building.new()
	granary.kind = "granary"
	granary.cell = mouth
	line_city.buildings.append(granary)
	_ok(line.enqueue(line_city, "lumber_mill", _step(line_city.cell, Hex.WEST, 1)).is_empty(), "a queued building sits off the river")
	line.spawn_unit(0, "warrior", shielded)
	var line_preview: Dictionary = line.spell_preview(0, "carve_river", mouth, Hex.EAST)
	var line_expected := _tile_oracle(line, line_preview)
	_ok((line_preview["destroyed"] as Array).has(mouth), "the preview names the drowned granary")
	_ok(line.cast_spell(0, "carve_river", mouth, Hex.EAST).is_empty(), "carve river casts for the log")
	var line_events := _log_events(line.log.absolute_path)
	_ok(_count_kind(line_events, "cast") == 1, "a line cast logs exactly one cast event")
	var line_cast: Dictionary = line_events[1]
	_ok(str(line_cast["spell"]) == "carve_river" and str(line_cast["shape"]) == "line" and str(line_cast["direction"]) == "east", "the line event records the direction")
	_ok(int(line_cast["mana"]) == line.config.spell("carve_river").mana, "the line cast records the mana cost")
	_ok(_tiles_equal(line_cast["tiles"], line_expected), "line tiles match the preview")
	var saw_building := false
	var saw_skip := false
	var saw_unowned := false
	for tile in line_cast["tiles"]:
		var row: Dictionary = tile
		if int(row["col"]) == mouth.x and int(row["row"]) == mouth.y:
			saw_building = str(row["from"]) == "plains" and str(row["to"]) == "water" and str(row["building"]) == "granary" and int(row["owner"]) == 0 and str(row["skip"]).is_empty()
		elif int(row["col"]) == shielded.x and int(row["row"]) == shielded.y:
			saw_skip = str(row["skip"]) == SpellRules.SKIP_UNIT and str(row["from"]) == str(row["to"]) and str(row["building"]).is_empty()
		elif int(row["col"]) == beyond.x and int(row["row"]) == beyond.y:
			saw_unowned = int(row["owner"]) == -1 and str(row["to"]) == "water"
	_ok(saw_building and saw_skip and saw_unowned, "water destroys the granary, skips the unit, and records an unowned tile")

	var queued := _logged_game("queue")
	var queued_city := queued.found_city(queued.spawn_unit(0, "settler", Vector2i(10, 8)))
	queued.players[0].mana = 100
	queued.config.spell("carve_river").length = 1
	var reserved := _step(queued_city.cell, Hex.EAST, 1)
	_ok(queued.enqueue(queued_city, "granary", reserved).is_empty(), "a granary is queued on the river tile")
	var queued_preview: Dictionary = queued.spell_preview(0, "carve_river", reserved, Hex.EAST)
	var queued_expected := _tile_oracle(queued, queued_preview)
	_ok(queued.cast_spell(0, "carve_river", reserved, Hex.EAST).is_empty(), "water covers the queued tile")
	var queued_cast: Dictionary = _log_events(queued.log.absolute_path)[1]
	_ok(_tiles_equal(queued_cast["tiles"], queued_expected), "a dropped queue item is part of the preview record")
	var saw_queue := false
	for tile in queued_cast["tiles"]:
		var row: Dictionary = tile
		if int(row["col"]) == reserved.x and int(row["row"]) == reserved.y:
			saw_queue = str(row["queue_dropped"]) == "granary" and str(row["building"]).is_empty() and str(row["to"]) == "water"
	_ok(saw_queue, "the queued granary is recorded as dropped")

	var rival := _logged_game("rival")
	rival.found_city(rival.spawn_unit(0, "settler", Vector2i(10, 8)))
	var rival_at := _step(Vector2i(10, 8), Hex.SOUTHEAST, 4)
	var rival_city := rival.found_city(rival.spawn_unit(1, "settler", rival_at))
	rival.players[1].mana = 100
	_ok(rival_city != null and rival.cast_spell(1, "grow_forest", rival_at, Hex.EAST).is_empty(), "a rival casts")
	var rival_cast: Dictionary = _log_events(rival.log.absolute_path)[1]
	_ok(int(rival_cast["player"]) == 1 and str(rival_cast["player_name"]) == "Rival 2", "a non-human cast is logged with that player")
	var rival_owned := false
	for tile in rival_cast["tiles"]:
		var row: Dictionary = tile
		if int(row["col"]) == rival_at.x and int(row["row"]) == rival_at.y and int(row["owner"]) == 1:
			rival_owned = true
	_ok(rival_owned, "the rival cast records the owner at cast time")

	_assert_end_log("conquest", MatchResult.REASON_CONQUEST, true)
	_assert_end_log("eliminated", MatchResult.REASON_ELIMINATED, false)
	_assert_end_log("score", MatchResult.REASON_SCORE, false)


func _assert_end_log(name: String, ending: String, human_won: bool) -> void:
	var game := _logged_game(name)
	if ending == MatchResult.REASON_CONQUEST:
		game.turn = 10
		game.spawn_unit(0, "settler", Vector2i(2, 2))
		var first := game.spawn_unit(1, "settler", Vector2i(8, 8))
		var second := game.spawn_unit(2, "settler", Vector2i(14, 8))
		game.spawn_unit(2, "warrior", Vector2i(16, 8))
		var hunter := game.spawn_unit(0, "warrior", _step(first.cell, Hex.WEST, 1))
		_ok(game.move_unit(hunter, first.cell) and game.result == null, "the first elimination is not the ending")
		var beside := _step(hunter.cell, Hex.EAST, 1)
		second.cell = beside
		game._refresh_fog()
		hunter.ap = game.config.unit("warrior").ap
		_ok(game.move_unit(hunter, beside), "conquest removes the last rival")
	elif ending == MatchResult.REASON_ELIMINATED:
		var human_settler := game.spawn_unit(0, "settler", Vector2i(8, 8))
		game.spawn_unit(0, "warrior", Vector2i(12, 8))
		var rival_warrior := game.spawn_unit(1, "warrior", _step(human_settler.cell, Hex.EAST, 1))
		game.spawn_unit(1, "settler", Vector2i(2, 2))
		game.spawn_unit(2, "settler", Vector2i(2, 8))
		_ok(game.move_unit(rival_warrior, human_settler.cell), "the rival captures the human settler")
	else:
		game.spawn_unit(0, "settler", Vector2i(4, 4))
		game.spawn_unit(1, "settler", Vector2i(8, 4))
		game.spawn_unit(2, "settler", Vector2i(12, 4))
		game.turn = game.config.turn_limit
		game.end_turn()
	_ok(game.result != null and game.result.ending == ending and game.result.human_won == human_won, "%s ending is logged from MatchResult" % ending)
	if game.result == null:
		return
	var events := _log_events(game.log.absolute_path)
	_ok(_count_kind(events, "end") == 1 and str(events[events.size() - 1]["event"]) == "end", "%s writes one end event" % ending)
	var end_event: Dictionary = events[events.size() - 1]
	_ok(str(end_event["ending"]) == ending and bool(end_event["human_won"]) == human_won and int(end_event["turn"]) == game.result.turn, "%s end fields match the result" % ending)
	_ok(_rows_equal(end_event["rows"], game.result), "%s rows equal MatchResult.rows" % ending)
	var lines_before := events.size()
	game.cast_spell(0, "grow_forest", Vector2i(4, 4), Hex.EAST)
	game.end_turn()
	var after := _log_events(game.log.absolute_path)
	_ok(after.size() == lines_before and _count_kind(after, "end") == 1, "no events are written after %s" % ending)
	for event in after:
		_ok(event is Dictionary, "each %s line parses as JSON" % ending)


func _logged_game(name: String) -> GameSetup:
	var game := _blank_setup("plains")
	game.seed_used = 19019
	game.config.log_enabled = true
	game.config.log_directory = _fresh_log_dir(name)
	game.config.spells_require_revealed_target = false
	game.open_log()
	return game


func _fresh_log_dir(name: String) -> String:
	var path := "/tmp/bebop-ticket19/%s" % name
	_remove_tree(path)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _remove_tree(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
		return
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var child := path.path_join(entry)
			if dir.current_is_dir():
				_remove_tree(child)
			else:
				dir.remove(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _jsonl_files(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(path):
		return out
	for file_name in DirAccess.get_files_at(path):
		if file_name.ends_with(".jsonl"):
			out.append(path.path_join(file_name))
	return out


func _log_events(path: String) -> Array:
	var events: Array = []
	if path.is_empty() or not FileAccess.file_exists(path):
		return events
	var text := FileAccess.get_file_as_string(path)
	for line in text.split("\n", false):
		if line.strip_edges().is_empty():
			continue
		events.append(JSON.parse_string(line))
	return events


func _count_kind(events: Array, kind: String) -> int:
	var count := 0
	for event in events:
		if event is Dictionary and str((event as Dictionary).get("event", "")) == kind:
			count += 1
	return count


func _tile_oracle(game: GameSetup, preview: Dictionary) -> Array:
	var land_id := str(preview["land"])
	var changed := {}
	for cell in preview["changed"]:
		changed[cell] = true
	var destroyed := {}
	for cell in preview["destroyed"]:
		destroyed[cell] = true
	var out: Array = []
	for cell in preview["tiles"]:
		var here := cell as Vector2i
		var from_land := game.map.land_at(here)
		var skip := game.spell_skip(land_id, here)
		var to_land := from_land
		if skip.is_empty() and changed.has(here):
			to_land = land_id
		var building := ""
		if destroyed.has(here):
			for city in game.cities:
				for placed in city.buildings:
					if placed.cell == here:
						building = placed.kind
		var dropped := ""
		if to_land == "water" and from_land != "water":
			for city in game.cities:
				for item in city.queue:
					if item.is_building and item.cell == here:
						dropped = item.item_id
						break
		out.append({
			"col": here.x,
			"row": here.y,
			"from": from_land,
			"to": to_land,
			"owner": game.owner_at(here),
			"skip": skip,
			"building": building,
			"queue_dropped": dropped,
		})
	return out


func _tiles_equal(got: Array, expected: Array) -> bool:
	if got.size() != expected.size():
		return false
	for i in got.size():
		if not (got[i] is Dictionary):
			return false
		var row: Dictionary = got[i]
		var want: Dictionary = expected[i]
		if int(row["col"]) != int(want["col"]) or int(row["row"]) != int(want["row"]):
			return false
		if str(row["from"]) != str(want["from"]) or str(row["to"]) != str(want["to"]):
			return false
		if int(row["owner"]) != int(want["owner"]) or str(row["skip"]) != str(want["skip"]):
			return false
		if str(row["building"]) != str(want["building"]) or str(row["queue_dropped"]) != str(want["queue_dropped"]):
			return false
	return true


func _rows_equal(got: Array, result: MatchResult) -> bool:
	if got.size() != result.rows.size():
		return false
	for i in result.rows.size():
		if not (got[i] is Dictionary):
			return false
		var row: Dictionary = got[i]
		var want := result.rows[i]
		if int(row["player"]) != want.player or str(row["name"]) != want.player_name:
			return false
		if str(row["color"]) != want.color or bool(row["human"]) != want.human:
			return false
		if int(row["score"]) != want.score or int(row["tiles"]) != want.tiles:
			return false
		if int(row["cities"]) != want.cities or int(row["population"]) != want.population:
			return false
		if bool(row["eliminated"]) != want.eliminated or str(row["reason"]) != want.reason:
			return false
	return true


func _test_soak_invariants() -> void:
	print("[soak invariants]")
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var game := GameSetup.start_with_seed(cfg, 12345)
	_ok(game != null and SoakInvariants.check(game).is_empty(), "a fresh game passes the soak invariants")
	var unit := game.players[0].units[0]
	var land := game.map.land_at(unit.cell)
	game.map.set_land(unit.cell, "water")
	var water := SoakInvariants.check(game)
	_ok(water.contains("water"), "a land unit on water fails the soak invariants")
	game.map.set_land(unit.cell, land)
	game.players[0].mana = -1
	var mana := SoakInvariants.check(game)
	_ok(mana.contains("mana"), "negative mana fails the soak invariants")
	game.players[0].mana = 0
	unit.ap = -1
	_ok(SoakInvariants.check(game).contains("ap"), "negative AP fails the soak invariants")
	unit.ap = 1
	unit.used_ability = true
	_ok(SoakInvariants.check(game).contains("ability"), "an ability with AP left fails the soak invariants")
	unit.movement_only = true
	unit.ap = cfg.unit(unit.unit_type).ap + 2
	_ok(SoakInvariants.check(game).is_empty(), "movement-only may keep bonus AP after an ability")
	unit.ap = -1
	_ok(SoakInvariants.check(game).contains("ap"), "negative AP still fails while movement-only")
	unit.movement_only = false
	unit.used_ability = false
	unit.ap = cfg.unit(unit.unit_type).ap + 1
	_ok(SoakInvariants.check(game).contains("above"), "AP above the pool fails when the unit is not movement-only")
	unit.ap = cfg.unit(unit.unit_type).ap
	_ok(SoakInvariants.check(game).is_empty(), "restoring the tile and the pool clears the invariants")


func _personality_paths() -> Array:
	var paths: Array = ["ai.rival_profiles"]
	for profile_name in GameConfig.AI_PROFILE_IDS:
		for field in GameConfig.AI_PROFILE_FIELDS:
			paths.append("ai.profiles.%s.%s" % [profile_name, field])
		paths.append("ai.profiles.%s.attitude_base" % profile_name)
	return paths


func _test_rival_ai() -> void:
	print("[rival ai]")
	_ai_personalities()
	_ai_determinism()
	_ai_opening_and_orders()
	_ai_combat()
	_ai_spells_and_fog()
	_ai_hazards_and_finish()
	_ai_goals()
	_ai_threat()


func _ai_cfg() -> GameConfig:
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	return cfg


func _with_profile(profile_name: String) -> GameConfig:
	var cfg := _ai_cfg()
	cfg.ai_rival_profiles = PackedStringArray([profile_name, profile_name])
	return cfg


func _ai_personalities() -> void:
	var balanced := _with_profile("balanced")
	var aggressive := _with_profile("aggressive")
	var settler := _with_profile("settler")
	var mage := _with_profile("mage")
	for key in GameConfig.AI_PROFILE_FIELDS:
		_ok(balanced.ai_effective(1, key) == balanced._ai_base(key), "balanced %s matches the base table" % key)
	_ok(aggressive.ai_effective(1, "weight_capture") > settler.ai_effective(1, "weight_capture"), "aggressive capture weight is higher than settler")
	_ok(aggressive.ai_effective(1, "military_target") > settler.ai_effective(1, "military_target"), "aggressive military target is higher than settler")
	_ok(settler.ai_effective(1, "weight_found") > aggressive.ai_effective(1, "weight_found"), "settler found weight is higher than aggressive")
	_ok(settler.ai_effective(1, "weight_explore") > aggressive.ai_effective(1, "weight_explore"), "settler explore weight is higher than aggressive")
	_ok(mage.ai_effective(1, "weight_improve") > balanced.ai_effective(1, "weight_improve"), "mage improve weight is higher than the base")
	_ok(mage.ai_effective(1, "weight_worsen") > settler.ai_effective(1, "weight_worsen"), "mage worsen weight is higher than settler")
	_ok(aggressive.ai_effective(0, "weight_capture") == aggressive.ai_weight_capture, "the human keeps the base capture weight")
	_ok(aggressive.ai_weight_capture == 220 and aggressive.ai_effective(1, "weight_capture") == 440, "the base capture weight stays 220 and aggressive reads 440")
	_ok(settler.ai_effective(1, "military_target") == 2 and aggressive.ai_effective(1, "military_target") == 6, "military targets round to 2 and 6")
	var mage_a := _profile_fingerprint(12345, "mage")
	var mage_b := _profile_fingerprint(12345, "mage")
	_ok(mage_a == mage_b and not mage_a.is_empty(), "the same seed and mage profile play the same rounds")


func _profile_fingerprint(seed_value: int, profile_name: String) -> String:
	var game := GameSetup.start_with_seed(_with_profile(profile_name), seed_value)
	if game == null:
		return ""
	_ai_rounds(game, 3)
	return _ai_fingerprint(game)


func _ai_fingerprint(game: GameSetup) -> String:
	var parts: PackedStringArray = []
	for player in game.players:
		var goal := player.goal
		var goal_type := "" if goal == null else goal.goal_type
		var goal_target := RivalAI.NO_CELL if goal == null else goal.target
		var goal_held := 0 if goal == null else goal.turns_held
		parts.append("p %d score %d cities %d mana %d goal %s %s held %d" % [player.index, game.score(player.index), game.city_count(player.index), player.mana, goal_type, goal_target, goal_held])
		var units: Array[PlayerState.UnitState] = player.units.duplicate()
		units.sort_custom(func(a: PlayerState.UnitState, b: PlayerState.UnitState) -> bool: return a.id < b.id)
		for unit in units:
			parts.append("u %d %s %s hp %d" % [unit.id, unit.unit_type, unit.cell, unit.hp])
	for city in game.cities:
		var queued := ""
		for item in city.queue:
			queued += "%s%s," % [item.item_id, item.cell]
		parts.append("c %d owner %d %s pop %d [%s]" % [city.id, city.player, city.cell, city.population, queued])
	return "\n".join(parts)


func _ai_rounds(game: GameSetup, rounds: int) -> void:
	for _round in rounds:
		if game.result != null:
			return
		for player in game.players:
			if game.result != null:
				return
			RivalAI.play(game, player.index)
		if game.result == null:
			game.end_turn()


func _ai_determinism() -> void:
	var cfg := _ai_cfg()
	var first := GameSetup.start_with_seed(cfg, 12345)
	var second := GameSetup.start_with_seed(cfg, 12345)
	_ok(first != null and second != null, "two games share the seed")
	if first == null or second == null:
		return
	_ai_rounds(first, 4)
	_ai_rounds(second, 4)
	_ok(_ai_fingerprint(first) == _ai_fingerprint(second), "the same seed and profiles play the same four rounds")
	_ok(SoakInvariants.check(first).is_empty(), "the auto-played game still matches the soak invariants")


func _ai_opening_and_orders() -> void:
	var cfg := _ai_cfg()
	var opened := GameSetup.start_with_seed(cfg, 12345)
	_ok(opened != null, "opening game built")
	if opened == null:
		return
	opened.play_rivals()
	var founded := 0
	for player in opened.players:
		if not player.human:
			founded += opened.city_count(player.index)
	_ok(founded >= 1, "a starting settler founds in a normal opening")
	var legal := _blank_setup("plains")
	var settler := legal.spawn_unit(1, "settler", Vector2i(10, 10))
	_ok(settler != null and legal.can_found(settler).is_empty(), "the fixture settler may found")
	RivalAI.play(legal, 1)
	_ok(legal.city_count(1) == 1 and legal.players[1].units.is_empty(), "a settler on a legal tile founds")
	var volcanic := _blank_setup("plains")
	var hot := Vector2i(10, 10)
	volcanic.map.set_land(hot, "volcanic")
	var walker := volcanic.spawn_unit(1, "settler", hot)
	RivalAI.play(volcanic, 1)
	var off_lava := volcanic.city_count(1) == 1 and volcanic.map.land_at(volcanic.cities[0].cell) != "volcanic"
	if volcanic.city_count(1) == 0 and walker != null:
		off_lava = walker.cell != hot and volcanic.map.land_at(walker.cell) != "volcanic"
	_ok(off_lava, "a settler walks off volcanic ground instead of founding there")
	var crowded := _blank_setup("plains")
	var origin := Vector2i(10, 10)
	var home := crowded.found_city(crowded.spawn_unit(0, "settler", origin))
	# Distance 1 is already inside the new border, so the reason would be ownership.
	# Distance 2 is unowned and still inside city.min_distance.
	var too_close := crowded.spawn_unit(1, "settler", _step(origin, Hex.EAST, 2))
	too_close.ap = 1
	_ok(home != null and too_close != null and crowded.can_found(too_close) == GameSetup.REASON_DISTANCE, "can_found still rejects a close tile")
	RivalAI.play(crowded, 1)
	_ok(crowded.city_count(1) == 0, "too-close land is not founded")
	crowded.end_turn()
	RivalAI.play(crowded, 1)
	var legal_city := true
	for city in crowded.cities:
		if city.player != 1:
			continue
		legal_city = Hex.distance(Hex.offset_to_axial(origin), Hex.offset_to_axial(city.cell)) >= crowded.config.city_min_distance
	_ok(crowded.city_count(1) == 1 and legal_city, "the settler founds on the next turn once it has walked clear")
	var produced := _blank_setup("plains")
	var camp := produced.found_city(produced.spawn_unit(1, "settler", Vector2i(8, 8)))
	RivalAI.play(produced, 1)
	_ok(camp != null and camp.queue.size() == 1 and camp.queue[0].item_id == "warrior", "an empty city queues a warrior")
	var growing := _blank_setup("plains")
	# Pins the shared military target of 3. The shipped aggressive profile would still be training.
	growing.config.ai_rival_profiles = PackedStringArray(["balanced", "balanced"])
	var town := growing.found_city(growing.spawn_unit(1, "settler", Vector2i(8, 8)))
	town.population = 2
	for index in 3:
		var parked := growing.spawn_unit(1, "warrior", Vector2i(3 + index, 3))
		parked.ap = 0
	RivalAI.play(growing, 1)
	RivalAI.play(growing, 1)
	var settler_items := 0
	for item in town.queue:
		if item.item_id == "settler":
			settler_items += 1
	_ok(settler_items == 1, "a second call does not queue another settler")
	var staged := _blank_setup("plains")
	staged.spawn_unit(0, "settler", Vector2i(20, 14))
	staged.spawn_unit(1, "settler", Vector2i(6, 6))
	var fighter := staged.spawn_unit(1, "warrior", Vector2i(12, 12))
	var victim := staged.spawn_unit(0, "scout", _step(Vector2i(12, 12), Hex.EAST, 1))
	var victim_hp := victim.hp
	RivalAI.play(staged, 1)
	var queued := false
	for city in staged.cities:
		if city.player == 1 and not city.queue.is_empty():
			queued = true
	var fought := victim == null or not staged.players[0].units.has(victim) or victim.hp < victim_hp
	_ok(staged.city_count(1) == 1 and queued and fought and fighter.used_ability, "one turn founds, enqueues, and uses a damage ability")


func _ai_combat() -> void:
	var melee := _blank_setup("plains")
	var warrior := melee.spawn_unit(1, "warrior", Vector2i(10, 10))
	var scout := melee.spawn_unit(0, "scout", _step(Vector2i(10, 10), Hex.EAST, 1))
	var before := scout.hp
	RivalAI.play(melee, 1)
	_ok((not melee.players[0].units.has(scout) or scout.hp < before) and warrior.used_ability, "a visible weak enemy is hit by an ability")
	var cooled := _blank_setup("plains")
	var waiting := cooled.spawn_unit(1, "warrior", Vector2i(10, 10))
	var held := cooled.spawn_unit(0, "scout", _step(Vector2i(10, 10), Hex.EAST, 1))
	waiting.ability_cooldowns["strike"] = 2
	waiting.ability_cooldowns["shield_bash"] = 2
	var held_hp := held.hp
	RivalAI.play(cooled, 1)
	_ok(held.hp == held_hp and not waiting.used_ability, "cooldown and a missing ability are respected")
	var ranged := _blank_setup("plains")
	var closer := ranged.spawn_unit(1, "warrior", Vector2i(8, 8))
	closer.ap = 1
	var far := ranged.spawn_unit(0, "warrior", _step(Vector2i(8, 8), Hex.EAST, 2))
	var far_hp := far.hp
	var far_dist := Hex.distance(Hex.offset_to_axial(closer.cell), Hex.offset_to_axial(far.cell))
	RivalAI.play(ranged, 1)
	var after_dist := Hex.distance(Hex.offset_to_axial(closer.cell), Hex.offset_to_axial(far.cell))
	_ok(far.hp == far_hp and after_dist < far_dist, "out of range closes in instead of striking")
	var bash := _blank_setup("plains")
	var stand := Vector2i(10, 10)
	var foe_cell := _step(stand, Hex.EAST, 1)
	bash.map.set_land(_step(foe_cell, Hex.EAST, 1), "water")
	var basher := bash.spawn_unit(1, "warrior", stand)
	var blocker := bash.spawn_unit(0, "warrior", foe_cell)
	var blocked_hp := blocker.hp
	RivalAI.play(bash, 1)
	_ok(basher.used_ability and blocker.hp < blocked_hp and blocker.cell == foe_cell, "shield bash still damages when the push is blocked")
	var volley := _blank_setup("plains")
	var archer := volley.spawn_unit(1, "archer", Vector2i(8, 8))
	archer.ability_cooldowns["shoot"] = 3
	var site := _step(Vector2i(8, 8), Hex.EAST, 2)
	var town := volley.found_city(volley.spawn_unit(0, "settler", site))
	var town_hp := town.hp
	RivalAI.play(volley, 1)
	_ok(town.hp < town_hp and archer.used_ability, "volley may hit an enemy city")
	var sprint := _blank_setup("plains")
	sprint.config.ai_obeys_fog = false
	# Threat off: this pins Sprint, and the quarry's reach would otherwise reject the closing steps.
	sprint.config.ai_threat_enabled = false
	# Same as the step cap: bonus off so Sprint still beats a full walk toward the quarry.
	sprint.config.ai_goal_step_bonus = 0
	var runner := sprint.spawn_unit(1, "scout", Vector2i(4, 8))
	var quarry := sprint.spawn_unit(0, "warrior", _step(Vector2i(4, 8), Hex.EAST, 6))
	var start_dist := Hex.distance(Hex.offset_to_axial(runner.cell), Hex.offset_to_axial(quarry.cell))
	RivalAI.play(sprint, 1)
	var end_dist := Hex.distance(Hex.offset_to_axial(runner.cell), Hex.offset_to_axial(quarry.cell))
	_ok(runner.movement_only and runner.used_ability and end_dist < start_dist - 3, "sprint is used to reach past the current AP, then the leftover AP moves")


func _ai_spells_and_fog() -> void:
	var caster := _blank_setup("plains")
	var home := caster.found_city(caster.spawn_unit(1, "settler", Vector2i(10, 10)))
	caster.players[1].mana = 80
	RivalAI.play(caster, 1)
	var improved := false
	for row in caster.map.height:
		for col in caster.map.width:
			if caster.map.land_at(Vector2i(col, row)) == "forest":
				improved = true
	_ok(caster.players[1].casts_this_turn == 1 and caster.players[1].mana == 80 - caster.config.spell("grow_forest").mana and improved, "the AI casts once and improves land it can reach")
	var spent := caster.players[1].mana
	RivalAI.play(caster, 1)
	_ok(caster.players[1].mana == spent and caster.players[1].casts_this_turn == 1, "one city keeps the cap at 1")
	var logged := _blank_setup("plains")
	logged.seed_used = 16016
	logged.config.log_enabled = true
	var log_dir := _fresh_log_dir("ai-cast")
	logged.config.log_directory = log_dir
	GameLog.directory_override = log_dir
	logged.found_city(logged.spawn_unit(1, "settler", Vector2i(10, 10)))
	logged.players[1].mana = 80
	logged.open_log()
	RivalAI.play(logged, 1)
	var events := SceneDriver.log_events(logged.log.absolute_path)
	var saw := false
	for event in events:
		if str(event.get("event", "")) == "cast" and int(event.get("player", -1)) == 1:
			saw = true
	GameLog.directory_override = ""
	_ok(saw, "a rival cast is a cast line in the game log")
	var suicide := _blank_setup("plains")
	suicide.config.ai_weight_improve = 0
	suicide.config.ai_weight_worsen = 30
	suicide.config.ai_min_spell_score = 1
	var ours := suicide.found_city(suicide.spawn_unit(1, "settler", Vector2i(8, 8)))
	var rival_home := _step(Vector2i(8, 8), Hex.EAST, 3)
	var rival_city := suicide.found_city(suicide.spawn_unit(0, "settler", rival_home))
	_ok(ours != null and rival_city != null, "suicide fixture has two cities")
	for hex in Hex.neighbors(Hex.offset_to_axial(rival_home)):
		var cell := Hex.axial_to_offset(hex)
		var guard := suicide.spawn_unit(1, "warrior", cell)
		if guard == null:
			continue
		guard.ap = 0
		guard.acted = true
		guard.hp = 1
	suicide.players[1].mana = 100
	RivalAI.play(suicide, 1)
	var safe := suicide.players[1].mana == 100
	for unit in suicide.players[1].units:
		if unit.unit_type != "warrior":
			continue
		if unit.hp <= 0 or suicide.map.land_at(unit.cell) == "water" or suicide.map.land_at(unit.cell) == "volcanic":
			safe = false
	_ok(safe, "a suicidal carve river or ignite is refused")
	var hidden := _blank_setup("plains")
	var seeker := hidden.spawn_unit(1, "warrior", Vector2i(4, 6))
	var unseen := hidden.spawn_unit(0, "warrior", _step(Vector2i(4, 6), Hex.EAST, 5))
	hidden._refresh_fog()
	var unseen_hp := unseen.hp
	_ok(not hidden.fog.unit_visible(1, unseen.cell), "the enemy starts outside vision")
	RivalAI.play(hidden, 1)
	_ok(unseen.hp == unseen_hp, "fog hides an unrevealed enemy from attacks")
	var known := _blank_setup("plains")
	known.config.ai_obeys_fog = false
	var hunter := known.spawn_unit(1, "warrior", Vector2i(4, 6))
	var marked := known.spawn_unit(0, "warrior", _step(Vector2i(4, 6), Hex.EAST, 5))
	var marked_dist := Hex.distance(Hex.offset_to_axial(hunter.cell), Hex.offset_to_axial(marked.cell))
	RivalAI.play(known, 1)
	var closed := Hex.distance(Hex.offset_to_axial(hunter.cell), Hex.offset_to_axial(marked.cell))
	_ok(marked.hp == marked.max_hp and closed < marked_dist, "with fog off the warrior walks toward an unseen enemy and still cannot strike out of range")


func _ai_hazards_and_finish() -> void:
	var water := _blank_setup("plains")
	var shore := Vector2i(6, 6)
	var swimmer := water.spawn_unit(1, "settler", shore)
	water.map.set_land(shore, "water")
	for dir in 6:
		water.map.set_land(_step(shore, dir, 1), "water")
	_ok(water.can_found(swimmer) == GameSetup.REASON_WATER, "can_found still rejects water")
	RivalAI.play(water, 1)
	_ok(water.city_count(1) == 0, "the AI does not found on water")
	var dry := _blank_setup("plains")
	var pad := Vector2i(6, 8)
	dry.map.set_land(_step(pad, Hex.EAST, 1), "water")
	var walker := dry.spawn_unit(1, "warrior", pad)
	dry.config.ai_obeys_fog = false
	RivalAI.play(dry, 1)
	_ok(dry.map.land_at(walker.cell) != "water", "the AI does not walk onto water")
	var lava := _blank_setup("plains")
	var camp := Vector2i(8, 8)
	var only := _step(camp, Hex.EAST, 1)
	lava.map.set_land(only, "volcanic")
	for dir in 6:
		var neighbor := _step(camp, dir, 1)
		if neighbor != only:
			lava.map.set_land(neighbor, "water")
	var wounded := lava.spawn_unit(1, "warrior", camp)
	wounded.hp = 8
	lava.config.ai_obeys_fog = false
	RivalAI.play(lava, 1)
	_ok(wounded.cell == camp and wounded.ap == 0, "a lethal volcanic step is refused and the turn still finishes")
	var idle := _blank_setup("plains")
	idle.config.ai_obeys_fog = false
	var loner := idle.spawn_unit(1, "warrior", Vector2i(9, 9))
	RivalAI.play(idle, 1)
	_ok(loner.ap == 0 and loner.order == GameSetup.ORDER_FORTIFY, "no fight still fortifies instead of stalling")
	idle.end_turn()
	_ok(loner.ap > 0 and loner.order == GameSetup.ORDER_FORTIFY, "the refill keeps the fortify order")
	var prey := idle.spawn_unit(0, "warrior", _step(loner.cell, Hex.EAST, 1))
	idle._refresh_fog()
	var prey_hp := prey.hp
	var loner_cell := loner.cell
	RivalAI.play(idle, 1)
	_ok(loner.cell != loner_cell or prey.hp < prey_hp, "a fortified rival still acts on the next turn")
	var west := _blank_setup("plains")
	var west_founder := west.spawn_unit(1, "settler", Vector2i(4, 9))
	_ok(west.found_city(west_founder) != null, "west explore city founds")
	var west_fighter := west.spawn_unit(1, "warrior", Vector2i(5, 9))
	var west_q := Hex.offset_to_axial(west_fighter.cell).x
	RivalAI.play(west, 1)
	_ok(Hex.offset_to_axial(west_fighter.cell).x > west_q, "a warrior on the west side explores toward the middle")
	var east := _blank_setup("plains")
	var east_founder := east.spawn_unit(1, "settler", Vector2i(23, 9))
	_ok(east.found_city(east_founder) != null, "east explore city founds")
	var east_fighter := east.spawn_unit(1, "warrior", Vector2i(22, 9))
	var east_q := Hex.offset_to_axial(east_fighter.cell).x
	RivalAI.play(east, 1)
	_ok(Hex.offset_to_axial(east_fighter.cell).x < east_q, "a warrior on the east side explores toward the middle")
	var ended := _blank_setup("plains")
	ended.spawn_unit(0, "settler", Vector2i(8, 8))
	var killer := ended.spawn_unit(1, "warrior", _step(Vector2i(8, 8), Hex.EAST, 1))
	var later := ended.spawn_unit(2, "settler", Vector2i(16, 12))
	var later_cell := later.cell
	ended.play_rivals()
	_ok(ended.result != null and ended.players[0].eliminated and ended.city_count(2) == 0 and later.cell == later_cell, "eliminating the human stops the later rival")
	var frozen := _blank_setup("plains")
	frozen.config.ai_enabled = false
	var parked := frozen.spawn_unit(1, "settler", Vector2i(7, 7))
	var parked_cell := parked.cell
	frozen.play_rivals()
	_ok(parked.cell == parked_cell and frozen.city_count(1) == 0 and frozen.result == null, "ai.enabled false leaves rivals idle")


func _ai_goals() -> void:
	print("[ai goals]")
	var aggressive := _blank_setup("plains", _with_profile("aggressive"))
	_ok(RivalAI._goal_points(aggressive, 1, RivalAI.GOAL_EXPAND) == 23, "aggressive Expand goal score rounds 45 * 0.5 to 23")
	_ok(RivalAI._goal_points(aggressive, 1, RivalAI.GOAL_ATTACK_CITY) == 80, "aggressive Attack City goal score is 80")
	_ok(RivalAI._goal_points(aggressive, 1, RivalAI.GOAL_HUNT_ARMY) == 70, "aggressive Hunt Army goal score is 70")
	_ok(RivalAI._goal_points(aggressive, 1, RivalAI.GOAL_DEFEND) == 80, "Defend goal score stays 80")
	_ok(RivalAI._goal_points(aggressive, 1, RivalAI.GOAL_EXPLORE) == 8, "aggressive Explore goal score rounds 15 * 0.5 to 8")
	var settler_cfg := _blank_setup("plains", _with_profile("settler"))
	_ok(RivalAI._goal_points(settler_cfg, 1, RivalAI.GOAL_EXPAND) == 90, "settler Expand goal score is 90")
	_ok(RivalAI._goal_points(settler_cfg, 1, RivalAI.GOAL_ATTACK_CITY) == 20, "settler Attack City goal score is 20")
	_ok(RivalAI._goal_points(settler_cfg, 1, RivalAI.GOAL_HUNT_ARMY) == 18, "settler Hunt Army goal score rounds 35 * 0.5 to 18")
	_ok(RivalAI._goal_points(settler_cfg, 0, RivalAI.GOAL_EXPAND) == 45, "a soaked human multiplies goal scores by 1")
	_ok(aggressive.config.ai_settle_threat == 2 and aggressive.config.ai_goal_defend_threat_radius == 3, "defend radius does not reuse settle threat")
	_goal_personality_choice()
	_goal_tie_picks_defend()
	_goal_fog()
	_goal_duration_and_log()
	_goal_follow_bonus()
	_goal_same_state()


func _goal_choice_board(profile_name: String) -> GameSetup:
	var game := _blank_setup("plains", _with_profile(profile_name))
	var settler := game.spawn_unit(1, "settler", Vector2i(4, 4))
	settler.ap = 0
	var enemy_at := Vector2i(20, 12)
	var town := game.found_city(game.spawn_unit(0, "settler", enemy_at))
	var watcher := game.spawn_unit(1, "warrior", _step(enemy_at, Hex.WEST, 1))
	watcher.ap = 0
	_ok(town != null and game.fog.sight(1, enemy_at) != FogState.Sight.UNREVEALED, "%s fixture can see the enemy city" % profile_name)
	return game


func _goal_personality_choice() -> void:
	var aggressive := _goal_choice_board("aggressive")
	RivalAI.play(aggressive, 1)
	_ok(aggressive.players[1].goal.goal_type == RivalAI.GOAL_ATTACK_CITY, "aggressive picks Attack City over Expand")
	var settled := _goal_choice_board("settler")
	RivalAI.play(settled, 1)
	_ok(settled.players[1].goal.goal_type == RivalAI.GOAL_EXPAND, "settler picks Expand over Attack City")
	var mage := _goal_choice_board("mage")
	RivalAI.play(mage, 1)
	_ok(mage.players[1].goal.goal_type == RivalAI.GOAL_EXPAND, "mage base scores pick Expand over Attack City")


func _goal_tie_picks_defend() -> void:
	var game := _blank_setup("plains", _with_profile("aggressive"))
	var home := game.found_city(game.spawn_unit(1, "settler", Vector2i(8, 8)))
	var foe := game.spawn_unit(0, "warrior", _step(home.cell, Hex.EAST, 1))
	foe.ap = 0
	var enemy_at := Vector2i(18, 8)
	var enemy := game.found_city(game.spawn_unit(0, "settler", enemy_at))
	var watcher := game.spawn_unit(1, "warrior", _step(enemy_at, Hex.WEST, 1))
	watcher.ap = 0
	_ok(home != null and enemy != null and RivalAI._defend_target(game, 1) == home.cell, "the threatened city is a Defend candidate")
	_ok(RivalAI._attack_city_target(game, 1) == enemy_at, "the known enemy city is an Attack City candidate")
	RivalAI.play(game, 1)
	_ok(game.players[1].goal.goal_type == RivalAI.GOAL_DEFEND and game.players[1].goal.turns_held == 0, "a score tie with no current goal picks Defend")


func _goal_fog() -> void:
	var hidden := _blank_setup("plains")
	var settler := hidden.spawn_unit(1, "settler", Vector2i(4, 4))
	settler.ap = 0
	var far := Vector2i(20, 12)
	var secret := hidden.found_city(hidden.spawn_unit(0, "settler", far))
	_ok(secret != null and hidden.fog.sight(1, far) == FogState.Sight.UNREVEALED, "the enemy city starts unrevealed")
	_ok(RivalAI._attack_city_target(hidden, 1) == RivalAI.NO_CELL, "an unrevealed city is not an Attack City target")
	RivalAI.play(hidden, 1)
	_ok(hidden.players[1].goal.goal_type != RivalAI.GOAL_ATTACK_CITY, "the rival does not pick Attack City on an unseen city")
	var foggy := _blank_setup("plains")
	foggy.config.city_vision_beyond_border = 0
	var home := foggy.found_city(foggy.spawn_unit(1, "settler", Vector2i(10, 10)))
	var lurker_at := _step(home.cell, Hex.EAST, 2)
	var lurker := foggy.spawn_unit(0, "warrior", lurker_at)
	_ok(home != null and lurker != null and not foggy.fog.unit_visible(1, lurker.cell), "a warrior two tiles out is outside city vision")
	_ok(Hex.distance(Hex.offset_to_axial(home.cell), Hex.offset_to_axial(lurker.cell)) <= foggy.config.ai_goal_defend_threat_radius, "that warrior is inside the defend radius")
	_ok(RivalAI._hunt_target(foggy, 1).is_empty(), "a unit in fog is not a Hunt Army target")
	_ok(RivalAI._defend_target(foggy, 1) == RivalAI.NO_CELL, "a unit in fog does not threaten a city")
	RivalAI.play(foggy, 1)
	_ok(foggy.players[1].goal.goal_type != RivalAI.GOAL_HUNT_ARMY and foggy.players[1].goal.goal_type != RivalAI.GOAL_DEFEND, "fog keeps Hunt Army and Defend out of the pick")


func _goal_duration_and_log() -> void:
	var game := _blank_setup("plains", _with_profile("aggressive"))
	var log_dir := _fresh_log_dir("goals")
	game.seed_used = 35
	game.config.log_enabled = true
	game.config.log_directory = log_dir
	GameLog.directory_override = log_dir
	game.open_log()
	var settler := game.spawn_unit(1, "settler", Vector2i(8, 8))
	settler.ap = 0
	RivalAI.play(game, 1)
	_ok(game.players[1].goal.goal_type == RivalAI.GOAL_EXPAND and game.players[1].goal.turns_held == 0, "the first Expand pick starts at 0 turns held")
	game.config.ai_goal_score_explore = 1000
	RivalAI.play(game, 1)
	_ok(game.players[1].goal.goal_type == RivalAI.GOAL_EXPAND and game.players[1].goal.turns_held == 1, "a higher score does not replace the goal on the next play")
	RivalAI.play(game, 1)
	_ok(game.players[1].goal.goal_type == RivalAI.GOAL_EXPAND and game.players[1].goal.turns_held == 2, "the goal is still held before the minimum")
	RivalAI.play(game, 1)
	_ok(game.players[1].goal.goal_type == RivalAI.GOAL_EXPLORE and game.players[1].goal.turns_held == 0, "after three plays the higher score replaces the goal")
	var early := _blank_setup("plains", _with_profile("aggressive"))
	early.seed_used = 36
	early.config.log_enabled = true
	early.config.log_directory = log_dir
	early.open_log()
	var walker := early.spawn_unit(1, "settler", Vector2i(6, 6))
	walker.ap = 0
	RivalAI.play(early, 1)
	_ok(early.players[1].goal.goal_type == RivalAI.GOAL_EXPAND, "the early-switch fixture starts on Expand")
	var home := early.found_city(early.spawn_unit(1, "settler", Vector2i(16, 6)))
	var threat := early.spawn_unit(0, "warrior", _step(home.cell, Hex.EAST, 1))
	threat.ap = 0
	RivalAI.play(early, 1)
	_ok(home != null and early.players[1].goal.goal_type == RivalAI.GOAL_DEFEND and early.players[1].goal.target == home.cell and early.players[1].goal.turns_held == 0, "a threatened city switches to Defend before the minimum")
	var other := early.found_city(early.spawn_unit(1, "settler", Vector2i(16, 12)))
	early.players[0].units.erase(threat)
	var shifted := early.spawn_unit(0, "warrior", _step(other.cell, Hex.WEST, 1))
	shifted.ap = 0
	var held := early.players[1].goal.turns_held
	RivalAI.play(early, 1)
	_ok(other != null and early.players[1].goal.goal_type == RivalAI.GOAL_DEFEND and early.players[1].goal.target == other.cell and early.players[1].goal.turns_held == held + 1, "Defend retargets a newly threatened city and keeps its count")
	var quiet := early.players[1].goal.turns_held
	early.players[0].units.erase(shifted)
	early._refresh_fog()
	RivalAI.play(early, 1)
	_ok(early.players[1].goal.goal_type != RivalAI.GOAL_DEFEND, "Defend ends when no own city is threatened")
	_ok(quiet >= 0, "the defend count was recorded before the drop")
	var stranded := _blank_setup("plains", _with_profile("balanced"))
	stranded.seed_used = 37
	stranded.config.log_enabled = true
	stranded.config.log_directory = log_dir
	stranded.open_log()
	var parked := stranded.spawn_unit(1, "settler", Vector2i(9, 9))
	parked.ap = 0
	RivalAI.play(stranded, 1)
	_ok(stranded.players[1].goal.goal_type == RivalAI.GOAL_EXPAND, "balanced also opens on Expand when a site is known")
	stranded.players[1].units.erase(parked)
	RivalAI.play(stranded, 1)
	var reasons: PackedStringArray = []
	for event in _log_events(stranded.log.absolute_path):
		if str(event.get("event", "")) != "goal" or int(event.get("player", -1)) != 1:
			continue
		reasons.append(str(event.get("reason", "")))
	_ok(reasons.has(RivalAI.GOAL_DROPPED_UNREACHABLE) and reasons[reasons.size() - 1] == RivalAI.GOAL_PICKED, "an Expand site with no settler is dropped as unreachable, then replaced")
	var events := _log_events(early.log.absolute_path)
	var saw_switch := false
	var saw_picked := false
	var previous := ""
	for event in events:
		if str(event.get("event", "")) != "goal":
			continue
		var reason := str(event.get("reason", ""))
		if reason == RivalAI.GOAL_EARLY_SWITCH:
			saw_switch = true
			_ok(str(event.get("goal", "")) == RivalAI.GOAL_EXPAND and str(event.get("profile", "")) == "aggressive", "the early-switch line names the old goal and the profile")
			_ok(event.has("scores") and event.has("target") and event.has("turns_held"), "a goal line carries scores, target, and turns held")
		if saw_switch and previous == RivalAI.GOAL_EARLY_SWITCH and reason == RivalAI.GOAL_PICKED:
			saw_picked = str(event.get("goal", "")) == RivalAI.GOAL_DEFEND and int(event.get("turns_held", -1)) == 0
		previous = reason
	GameLog.directory_override = ""
	_ok(saw_switch and saw_picked, "an early switch logs the old goal, then a picked Defend")


func _goal_follow_bonus() -> void:
	var game := _blank_setup("plains")
	game.config.ai_obeys_fog = false
	var warrior := game.spawn_unit(1, "warrior", Vector2i(10, 10))
	var enemy := game.spawn_unit(0, "warrior", _step(Vector2i(10, 10), Hex.EAST, 4))
	var origin := Hex.offset_to_axial(warrior.cell)
	var enemy_axial := Hex.offset_to_axial(enemy.cell)
	game.players[1].goal.goal_type = RivalAI.GOAL_EXPAND
	game.players[1].goal.target = _step(warrior.cell, Hex.WEST, 5)
	var plain: Dictionary = RivalAI._best_action(game, warrior)
	var plain_gain := Hex.distance(origin, enemy_axial) - Hex.distance(Hex.offset_to_axial(plain["cell"]), enemy_axial)
	_ok(int(plain["score"]) == game.config.ai_weight_closer * plain_gain and plain_gain > 0, "a warrior during Expand keeps the one-ply closer score")
	for goal_type in [RivalAI.GOAL_ATTACK_CITY, RivalAI.GOAL_HUNT_ARMY, RivalAI.GOAL_DEFEND, RivalAI.GOAL_EXPLORE]:
		game.players[1].goal.goal_type = goal_type
		game.players[1].goal.target = enemy.cell
		var followed: Dictionary = RivalAI._best_action(game, warrior)
		var gain := Hex.distance(origin, enemy_axial) - Hex.distance(Hex.offset_to_axial(followed["cell"]), enemy_axial)
		var expected := game.config.ai_weight_closer * gain + game.config.ai_goal_step_bonus * gain
		_ok(followed["cell"] == plain["cell"] and int(followed["score"]) == expected, "a combat unit adds the step bonus on %s" % goal_type)
	var settler_game := _blank_setup("plains")
	settler_game.config.ai_obeys_fog = false
	settler_game.config.city_min_distance = 99
	var anchor := settler_game.found_city(settler_game.spawn_unit(0, "settler", Vector2i(2, 2)))
	var settler := settler_game.spawn_unit(1, "settler", Vector2i(10, 10))
	var far := _step(settler.cell, Hex.EAST, 4)
	settler_game.players[1].goal.goal_type = RivalAI.GOAL_ATTACK_CITY
	settler_game.players[1].goal.target = far
	var ignored: Dictionary = RivalAI._best_action(settler_game, settler)
	_ok(anchor != null and int(ignored["score"]) == 0, "a settler during Attack City gets no step bonus")
	for goal_type in [RivalAI.GOAL_EXPAND, RivalAI.GOAL_EXPLORE]:
		settler_game.players[1].goal.goal_type = goal_type
		settler_game.players[1].goal.target = far
		var followed_settler: Dictionary = RivalAI._best_action(settler_game, settler)
		var settler_origin := Hex.offset_to_axial(settler.cell)
		var gain := Hex.distance(settler_origin, Hex.offset_to_axial(far)) - Hex.distance(Hex.offset_to_axial(followed_settler["cell"]), Hex.offset_to_axial(far))
		_ok(int(followed_settler["score"]) == settler_game.config.ai_goal_step_bonus * gain and gain > 0, "a settler adds the step bonus on %s" % goal_type)
	var lethal := _blank_setup("plains")
	lethal.config.ai_obeys_fog = false
	lethal.config.ai_goal_step_bonus = 100
	var camp := Vector2i(8, 8)
	var only := _step(camp, Hex.EAST, 1)
	lethal.map.set_land(only, "volcanic")
	for dir in 6:
		var neighbor := _step(camp, dir, 1)
		if neighbor != only:
			lethal.map.set_land(neighbor, "water")
	var wounded := lethal.spawn_unit(1, "warrior", camp)
	wounded.hp = 40
	wounded.ap = 1
	var quarry := lethal.spawn_unit(0, "warrior", _step(camp, Hex.EAST, 2))
	RivalAI.play(lethal, 1)
	_ok(quarry != null and wounded.cell == camp and wounded.order == GameSetup.ORDER_FORTIFY, "a negative one-ply step stays rejected when the goal bonus is large")


func _goal_same_state() -> void:
	var first := _goal_choice_board("settler")
	var second := _goal_choice_board("settler")
	RivalAI.play(first, 1)
	RivalAI.play(second, 1)
	_ok(first.players[1].goal.goal_type == second.players[1].goal.goal_type and first.players[1].goal.target == second.players[1].goal.target, "the same state picks the same goal and target")
	var left: Dictionary = RivalAI._best_action(first, first.players[1].units[0])
	var right: Dictionary = RivalAI._best_action(second, second.players[1].units[0])
	_ok(left["kind"] == right["kind"] and left["cell"] == right["cell"] and int(left["score"]) == int(right["score"]), "the same state picks the same action")


func _ai_threat() -> void:
	print("[ai threat]")
	_threat_damage_numbers()
	_threat_hidden_and_city()
	_threat_lethal_and_capture()
	_threat_focus()
	_threat_goals()
	_threat_log_and_determinism()
	RivalAI._close_threat()


func _threat_damage_numbers() -> void:
	var game := _blank_setup("plains")
	var tile := Vector2i(10, 8)
	var warrior := game.spawn_unit(1, "warrior", tile)
	var foe := game.spawn_unit(0, "warrior", _step(tile, Hex.EAST, 1))
	var archer := game.spawn_unit(0, "archer", _step(tile, Hex.WEST, 2))
	RivalAI._open_threat(game, 1)
	_ok(foe != null and archer != null and RivalAI._tile_threat(game, warrior, tile, false) == 66, "plains threat is archer 36 plus warrior 30")
	game.map.set_land(tile, "hills")
	_ok(RivalAI._tile_threat(game, warrior, tile, false) == 55, "hills threat is archer 30 plus warrior 25")
	game.map.set_land(tile, "plains")
	warrior.fortified = true
	_ok(RivalAI._tile_threat(game, warrior, tile, true) == 55, "fortify counts while the unit stands still")
	_ok(RivalAI._tile_threat(game, warrior, tile, false) == 66, "a step off the tile does not keep fortify")
	RivalAI._close_threat()
	var reach := _blank_setup("plains")
	var scout_at := Vector2i(8, 8)
	var scout := reach.spawn_unit(0, "scout", scout_at)
	var eyes := reach.spawn_unit(1, "warrior", _step(scout_at, Hex.WEST, 2))
	RivalAI._open_threat(reach, 1)
	var near := _step(scout_at, Hex.EAST, 3)
	var far := _step(scout_at, Hex.EAST, 4)
	_ok(scout != null and eyes != null and reach.fog.unit_visible(1, scout.cell), "the scout is visible")
	_ok(RivalAI._tile_threat(reach, eyes, near, false) > 0, "a scout threatens three hexes with a strike")
	_ok(RivalAI._tile_threat(reach, eyes, far, false) == 0, "sprint is not added to enemy reach")
	var max_reach := 0
	for source in RivalAI._sources:
		if int(source["unit_id"]) != scout.id:
			continue
		for cell in source["reach"]:
			max_reach = maxi(max_reach, Hex.distance(Hex.offset_to_axial(scout.cell), Hex.offset_to_axial(cell)))
	_ok(max_reach == 2, "scout reach keeps one AP for the strike")
	RivalAI._close_threat()


func _threat_hidden_and_city() -> void:
	var origin := Vector2i(10, 8)
	var step := _step(origin, Hex.EAST, 1)
	var bait := _step(origin, Hex.EAST, 2)
	var seat := _threat_seat(origin, step, bait, 3, 2)
	_ok(seat.x >= 0, "an archer seat covers the step and not the warrior")
	var hidden := _blank_setup("plains")
	hidden.config.ai_goal_step_bonus = 0
	var walker := hidden.spawn_unit(1, "warrior", origin)
	walker.hp = 30
	walker.ap = 1
	hidden.spawn_unit(0, "settler", bait)
	var lurker := hidden.spawn_unit(0, "archer", seat)
	_wall(hidden, seat)
	_ok(lurker != null and not hidden.fog.unit_visible(1, seat) and hidden.fog.unit_visible(1, bait), "the archer is hidden and the settler is seen")
	RivalAI.play(hidden, 1)
	_ok(walker.cell == step, "a hidden enemy adds no threat")
	var shown := _blank_setup("plains")
	shown.config.ai_obeys_fog = false
	shown.config.ai_goal_step_bonus = 0
	var cautious := shown.spawn_unit(1, "warrior", origin)
	cautious.hp = 30
	cautious.ap = 1
	shown.spawn_unit(0, "settler", bait)
	shown.spawn_unit(0, "archer", seat)
	_wall(shown, seat)
	RivalAI.play(shown, 1)
	_ok(cautious.cell == origin and cautious.order == GameSetup.ORDER_FORTIFY, "a visible archer rejects the lethal step")
	var city_only := _blank_setup("plains")
	var camp := Vector2i(8, 8)
	var town := city_only.found_city(city_only.spawn_unit(0, "settler", camp))
	var near := city_only.spawn_unit(1, "warrior", _step(camp, Hex.WEST, 2))
	near.hp = 20
	RivalAI._open_threat(city_only, 1)
	_ok(town != null and RivalAI._sources.is_empty() and RivalAI._tile_threat(city_only, near, near.cell, true) == 0, "cities add no threat")
	RivalAI._close_threat()


func _threat_lethal_and_capture() -> void:
	var origin := Vector2i(10, 8)
	var step := _step(origin, Hex.EAST, 1)
	var seat := _threat_seat(origin, step, step, 2, 2)
	_ok(seat.x >= 0, "an archer seat covers the warrior and the next tile")
	var equal := _blank_setup("plains")
	equal.config.ai_weight_closer = 0
	var mover := equal.spawn_unit(1, "warrior", origin)
	mover.hp = 30
	mover.ap = 1
	equal.spawn_unit(0, "archer", seat)
	_wall(equal, seat)
	equal.players[1].goal.goal_type = RivalAI.GOAL_EXPLORE
	equal.players[1].goal.target = _step(origin, Hex.EAST, 4)
	RivalAI._open_threat(equal, 1)
	var here := RivalAI._tile_threat(equal, mover, origin, true)
	var there := RivalAI._tile_threat(equal, mover, step, false)
	var taken: Dictionary = RivalAI._best_action(equal, mover)
	_ok(here > 0 and here == there and taken["cell"] == step, "equal threat does not freeze a step")
	RivalAI._close_threat()
	var capture := _blank_setup("plains")
	capture.config.ai_obeys_fog = false
	capture.config.ai_threat_move_penalty = 1000
	capture.config.ai_goal_step_bonus = 0
	var hunter := capture.spawn_unit(1, "warrior", origin)
	hunter.hp = 30
	var settler := capture.spawn_unit(0, "settler", step)
	var cover := _threat_seat(origin, step, step, 3, 2)
	capture.spawn_unit(0, "archer", cover)
	_wall(capture, cover)
	RivalAI.play(capture, 1)
	_ok(settler != null and cover.x >= 0 and hunter.cell == step, "a capture step is exempt from the lethal penalty")
	var defend := _blank_setup("plains")
	defend.config.ai_weight_closer = 0
	defend.config.ai_threat_move_penalty = 1000
	var guard := defend.spawn_unit(1, "warrior", origin)
	guard.hp = 30
	guard.ap = 1
	var home := defend.found_city(defend.spawn_unit(1, "settler", step))
	var watch := _threat_seat(origin, step, step, 3, 2)
	defend.spawn_unit(0, "archer", watch)
	_wall(defend, watch)
	defend.players[1].goal.goal_type = RivalAI.GOAL_DEFEND
	defend.players[1].goal.target = home.cell
	RivalAI._open_threat(defend, 1)
	var held: Dictionary = RivalAI._best_action(defend, guard)
	_ok(home != null and watch.x >= 0 and RivalAI._in_danger(defend, guard, step, false) and held["cell"] == home.cell, "a defend step onto its city ignores the lethal penalty")
	RivalAI._close_threat()


func _threat_focus() -> void:
	var game := _blank_setup("plains")
	var origin := Vector2i(10, 8)
	var archer := game.spawn_unit(1, "archer", origin)
	var left := _step(origin, Hex.WEST, 2)
	var right := _step(origin, Hex.EAST, 2)
	var earlier := left if RivalAI._cell_before(left, right) else right
	var later := right if earlier == left else left
	var healthy := game.spawn_unit(0, "warrior", earlier)
	var wounded := game.spawn_unit(0, "warrior", later)
	wounded.hp = 30
	RivalAI._open_threat(game, 1)
	var shot: Dictionary = RivalAI._best_action(game, archer)
	var damage := Combat.damage(game.config, 25.0, 20.0)
	var missing := int((wounded.max_hp - wounded.hp) * 100 / wounded.max_hp)
	var want := damage * game.config.ai_weight_damage + game.config.ai_weight_kill + int(game.config.ai_focus_wounded_weight * missing / 100)
	_ok(damage == 36 and missing == 70 and want == 262, "the worked wounded kill score is 262")
	_ok(shot["ability"] == "shoot" and shot["cell"] == wounded.cell and int(shot["score"]) == want, "a wounded target is preferred")
	RivalAI._close_threat()
	game.config.ai_threat_enabled = false
	# 36 damage kills 30 HP, so the kill bonus would still prefer the wounded unit with the map closed.
	wounded.hp = 80
	var plain: Dictionary = RivalAI._best_action(game, archer)
	_ok(plain["cell"] == healthy.cell and int(plain["score"]) == damage * game.config.ai_weight_damage, "threat off keeps the earlier equal target")
	var approach := _blank_setup("plains")
	approach.config.ai_weight_closer = 0
	var warrior := approach.spawn_unit(1, "warrior", origin)
	var quarry := approach.spawn_unit(0, "warrior", _step(origin, Hex.EAST, 2))
	quarry.hp = 40
	RivalAI._open_threat(approach, 1)
	var closed: Dictionary = RivalAI._best_action(approach, warrior)
	_ok(closed["kind"] == "move" and closed["cell"] == _step(origin, Hex.EAST, 1) and int(closed["score"]) == approach.config.ai_focus_tile_bonus, "a tile that strikes a wounded enemy gets the flat bonus")
	quarry.hp = 100
	var full: Dictionary = RivalAI._best_action(approach, warrior)
	_ok(int(full["score"]) == 0, "a healthy enemy does not pull the step")
	quarry.hp = 70
	var edge: Dictionary = RivalAI._best_action(approach, warrior)
	_ok(edge["cell"] == _step(origin, Hex.EAST, 1), "30 percent missing is enough")
	quarry.hp = 71
	var under: Dictionary = RivalAI._best_action(approach, warrior)
	_ok(int(under["score"]) == 0, "29 percent missing is not enough")
	var danger := _blank_setup("plains")
	danger.config.ai_weight_closer = 0
	danger.config.ai_obeys_fog = false
	var shy := danger.spawn_unit(1, "warrior", origin)
	shy.hp = 20
	var hurt := danger.spawn_unit(0, "warrior", _step(origin, Hex.EAST, 2))
	hurt.hp = 40
	var seat := _threat_seat(origin, _step(origin, Hex.EAST, 1), hurt.cell, 3, 2)
	danger.spawn_unit(0, "archer", seat)
	_wall(danger, seat)
	RivalAI._open_threat(danger, 1)
	var refused: Dictionary = RivalAI._best_action(danger, shy)
	_ok(seat.x >= 0 and int(refused["score"]) == 0, "the strike bonus is not added on a lethal tile")
	RivalAI._close_threat()


func _threat_goals() -> void:
	var ranked := _blank_setup("plains")
	var home_a := ranked.found_city(ranked.spawn_unit(1, "settler", Vector2i(6, 6)))
	var home_b := ranked.found_city(ranked.spawn_unit(1, "settler", Vector2i(18, 6)))
	var scout := ranked.spawn_unit(0, "scout", _step(home_a.cell, Hex.EAST, 1))
	var archer := ranked.spawn_unit(0, "archer", _step(home_b.cell, Hex.EAST, 3))
	_ok(home_a != null and home_b != null and ranked.fog.unit_visible(1, scout.cell) and ranked.fog.unit_visible(1, archer.cell), "both threats are visible")
	_ok(Hex.distance(Hex.offset_to_axial(home_b.cell), Hex.offset_to_axial(archer.cell)) == 3, "the far threat is on the defend radius")
	RivalAI._open_threat(ranked, 1)
	_ok(RivalAI._city_pressure(ranked, home_b) > RivalAI._city_pressure(ranked, home_a), "the archer puts more pressure on its city")
	_ok(RivalAI._defend_target(ranked, 1) == home_b.cell, "the map ranks the city under more pressure")
	RivalAI._close_threat()
	ranked.config.ai_threat_enabled = false
	RivalAI._open_threat(ranked, 1)
	_ok(RivalAI._defend_target(ranked, 1) == home_a.cell, "threat off keeps the nearer threat")
	var radius := _blank_setup("plains")
	var home := radius.found_city(radius.spawn_unit(1, "settler", Vector2i(8, 8)))
	var outsider := radius.spawn_unit(0, "warrior", _step(home.cell, Hex.EAST, 4))
	var spotter := radius.spawn_unit(1, "warrior", _step(outsider.cell, Hex.WEST, 1))
	RivalAI._open_threat(radius, 1)
	_ok(home != null and spotter != null and radius.fog.unit_visible(1, outsider.cell), "the far warrior is visible")
	_ok(Hex.distance(Hex.offset_to_axial(home.cell), Hex.offset_to_axial(outsider.cell)) == 4 and RivalAI._defend_target(radius, 1) == RivalAI.NO_CELL, "defend still requires radius 3")
	RivalAI._close_threat()
	var hunt := _blank_setup("plains")
	hunt.config.ai_obeys_fog = false
	var nest := Vector2i(14, 9)
	hunt.spawn_unit(1, "warrior", nest)
	var guarded := hunt.spawn_unit(0, "warrior", _step(nest, Hex.NORTHEAST, 3))
	guarded.hp = 40
	hunt.spawn_unit(0, "warrior", _step(guarded.cell, Hex.NORTHEAST, 1))
	var alone := hunt.spawn_unit(0, "warrior", _step(nest, Hex.SOUTHWEST, 3))
	RivalAI._open_threat(hunt, 1)
	_ok(RivalAI._hunt_target(hunt, 1)["cell"] == alone.cell, "hunt prefers the unguarded army")
	RivalAI._close_threat()
	hunt.config.ai_threat_enabled = false
	_ok(RivalAI._hunt_target(hunt, 1)["cell"] == guarded.cell, "threat off keeps the nearer lower-HP army")
	var siege := _blank_setup("plains")
	siege.config.ai_obeys_fog = false
	var base := Vector2i(14, 8)
	siege.found_city(siege.spawn_unit(1, "settler", base))
	var held_city := siege.found_city(siege.spawn_unit(0, "settler", _step(base, Hex.EAST, 6)))
	var open_city := siege.found_city(siege.spawn_unit(0, "settler", _step(base, Hex.WEST, 6)))
	held_city.hp = 40
	open_city.hp = 90
	siege.spawn_unit(0, "warrior", _step(held_city.cell, Hex.NORTHEAST, 1))
	RivalAI._open_threat(siege, 1)
	_ok(RivalAI._attack_city_target(siege, 1) == open_city.cell, "attack city prefers the unguarded city")
	RivalAI._close_threat()
	siege.config.ai_threat_enabled = false
	_ok(RivalAI._attack_city_target(siege, 1) == held_city.cell, "threat off keeps the lower-HP city")


func _threat_log_and_determinism() -> void:
	var log_dir := _fresh_log_dir("threat")
	var game := _blank_setup("plains")
	game.seed_used = 36
	game.config.log_enabled = true
	game.config.log_directory = log_dir
	GameLog.directory_override = log_dir
	game.open_log()
	var quiet := game.spawn_unit(1, "settler", Vector2i(4, 4))
	quiet.ap = 0
	RivalAI.play(game, 1)
	var events := _log_events(game.log.absolute_path)
	var empty: Dictionary = {}
	for event in events:
		if str(event.get("event", "")) == "threat":
			empty = event
	_ok(not empty.is_empty() and (empty["sources"] as Array).is_empty() and (empty["cities"] as Array).is_empty() and (empty["units_at_risk"] as Array).is_empty(), "no visible enemy writes an empty threat line")
	var origin := Vector2i(10, 8)
	var warrior := game.spawn_unit(1, "warrior", origin)
	warrior.hp = 30
	var seat := _threat_seat(origin, origin, origin, 2, 2)
	var archer := game.spawn_unit(0, "archer", seat)
	_wall(game, seat)
	var home := game.found_city(game.spawn_unit(1, "settler", Vector2i(16, 12)))
	RivalAI.play(game, 1)
	events = _log_events(game.log.absolute_path)
	var threat: Dictionary = {}
	var goal_before := false
	var earlier := ""
	var previous := ""
	for event in events:
		var kind := str(event.get("event", ""))
		if kind == "threat" and int(event.get("player", -1)) == 1 and not (event["sources"] as Array).is_empty():
			threat = event
			goal_before = earlier == "goal" and previous == "attitude"
			break
		earlier = previous
		previous = kind
	var source_ids: Array = []
	if not threat.is_empty():
		for source in threat["sources"]:
			source_ids.append(int(source["unit_id"]))
	var risk_ids: Array = []
	if not threat.is_empty():
		for risk in threat["units_at_risk"]:
			risk_ids.append(int(risk["unit_id"]))
	var logged_city := -1
	if not threat.is_empty() and (threat["cities"] as Array).size() == 1:
		logged_city = int((threat["cities"] as Array)[0]["city_id"])
	_ok(goal_before and source_ids.has(archer.id) and risk_ids.has(warrior.id), "the threat line follows the attitude line and lists the visible archer and the unit at risk")
	_ok(str(threat.get("profile", "")) == "aggressive" and logged_city == home.id, "the line names the profile and the own city")
	RivalAI.play(game, 0)
	var human_threat := false
	for event in _log_events(game.log.absolute_path):
		if str(event.get("event", "")) == "threat" and int(event.get("player", -1)) == 0:
			human_threat = true
	_ok(not human_threat, "the human gets no threat line")
	var off := _blank_setup("plains")
	off.seed_used = 37
	off.config.ai_threat_enabled = false
	off.config.log_enabled = true
	off.config.log_directory = log_dir
	off.open_log()
	off.spawn_unit(1, "warrior", origin)
	off.spawn_unit(0, "archer", _step(origin, Hex.EAST, 2))
	RivalAI.play(off, 1)
	_ok(_count_kind(_log_events(off.log.absolute_path), "threat") == 0, "threat off writes no threat line")
	GameLog.directory_override = ""
	var left := _threat_mirror()
	var right := _threat_mirror()
	RivalAI.play(left, 1)
	RivalAI.play(right, 1)
	_ok(_threat_fingerprint(left) == _threat_fingerprint(right), "the same state picks the same threat actions")


func _threat_mirror() -> GameSetup:
	var game := _blank_setup("plains")
	game.config.ai_obeys_fog = false
	var warrior := game.spawn_unit(1, "warrior", Vector2i(10, 8))
	warrior.hp = 40
	game.spawn_unit(0, "warrior", _step(Vector2i(10, 8), Hex.EAST, 2))
	game.spawn_unit(0, "archer", _step(Vector2i(10, 8), Hex.WEST, 2))
	return game


func _threat_fingerprint(game: GameSetup) -> String:
	var parts: PackedStringArray = []
	parts.append(game.players[1].goal.goal_type)
	parts.append(str(game.players[1].goal.target))
	for player in game.players:
		for unit in player.units:
			parts.append("%d:%s:%s" % [unit.id, str(unit.cell), str(unit.hp)])
	return "|".join(parts)


func _threat_seat(origin: Vector2i, step: Vector2i, avoid: Vector2i, origin_dist: int, step_dist: int) -> Vector2i:
	var origin_axial := Hex.offset_to_axial(origin)
	var step_axial := Hex.offset_to_axial(step)
	for q in range(-5, 6):
		for r in range(-5, 6):
			var axial := origin_axial + Vector2i(q, r)
			if not Hex.in_map(axial, 28, 18):
				continue
			if Hex.distance(origin_axial, axial) != origin_dist:
				continue
			if Hex.distance(step_axial, axial) != step_dist:
				continue
			var cell := Hex.axial_to_offset(axial)
			if Hex.distance(Hex.offset_to_axial(avoid), axial) <= 1:
				continue
			var floods := false
			for dir in 6:
				var neighbor := _step(cell, dir, 1)
				if neighbor == origin or neighbor == step or neighbor == avoid:
					floods = true
			if floods:
				continue
			return cell
	return Vector2i(-1, -1)


func _wall(game: GameSetup, cell: Vector2i) -> void:
	for dir in 6:
		var neighbor := _step(cell, dir, 1)
		if game.map.in_bounds(neighbor):
			game.map.set_land(neighbor, "water")


func _attitude_amount(game: GameSetup, player: int, id: String) -> int:
	for item in game.players[player].attitude_modifiers:
		var row := item as Dictionary
		if str(row.get("id", "")) == id:
			return int(row["amount"])
	return 999999


func _test_attitude() -> void:
	print("[attitude]")
	var levels := _blank_setup()
	_ok(levels.attitude_level_name(-41) == "Hostile" and levels.attitude_level_name(-40) == "Hostile", "hostile starts at -40")
	_ok(levels.attitude_level_name(-10) == "Wary" and levels.attitude_level_name(-39) == "Wary", "wary runs through -10")
	_ok(levels.attitude_level_name(-9) == "Neutral" and levels.attitude_level_name(9) == "Neutral" and levels.attitude_level_name(0) == "Neutral", "neutral is -9 through 9")
	_ok(levels.attitude_level_name(10) == "Friendly" and levels.attitude_level_name(15) == "Friendly", "friendly starts at 10")

	var opening := _blank_setup()
	opening.record_attitude(0)
	opening.record_attitude(1)
	opening.record_attitude(2)
	_ok(not opening.players[0].attitude_set and opening.score_line(0) == "You %d" % opening.score(0), "the human has no attitude")
	_ok(opening.players[1].attitude == -25 and opening.attitude_level_name(opening.players[1].attitude) == "Wary", "aggressive opens at -25 Wary")
	_ok(opening.players[2].attitude == 15 and opening.attitude_level_name(opening.players[2].attitude) == "Friendly", "settler opens at +15 Friendly")
	_ok(_attitude_amount(opening, 1, "temperament") == -25 and _attitude_amount(opening, 1, "targeting") == 0, "opening stores temperament and no targeting")
	_ok(not opening.players[1].met and opening.attitude_tooltip(1).is_empty(), "unmet attitude is hidden")
	_ok(opening.score_line(1) == "Rival 2 (aggressive) %d" % opening.score(1), "the score line has no level before first contact")
	var origin := Vector2i(8, 8)
	var watcher := opening.spawn_unit(0, "warrior", origin)
	var hidden := opening.spawn_unit(1, "warrior", _step(origin, Hex.EAST, 8))
	_ok(watcher != null and hidden != null and not opening.players[1].met, "a rival eight hexes away is not yet met")
	var unseen := opening.use_ability(watcher, "strike", hidden.cell)
	_ok(not unseen.is_empty() and opening.players[1].grievance == 0, "a hit on an unseen rival cannot land, so grievance does not leak")
	var scout := opening.spawn_unit(0, "scout", _step(hidden.cell, Hex.WEST, 1))
	_ok(scout != null and opening.players[1].met, "seeing a rival unit sets met and keeps it")
	_ok(opening.score_line(1) == "Rival 2 (aggressive) %d · Wary" % opening.score(1), "the level appears on the score line after contact")
	_ok(opening.attitude_tooltip(1).begins_with("Rival 2 (aggressive): Wary (-25)"), "the tooltip names the level and the number")
	_ok(opening.attitude_tooltip(1).contains("Temperament (aggressive) -25"), "temperament is listed with its sign")
	_ok(opening.attitude_tooltip(1).ends_with("Display only. It does not create peace."), "the tooltip says attitude is display only")
	opening.players[1].eliminated = true
	_ok(not opening.score_line(1).contains("Wary") and opening.attitude_tooltip(1).is_empty(), "an eliminated rival shows no attitude")

	var zero := _blank_setup()
	zero.config.ai_rival_profiles = PackedStringArray(["balanced", "settler"])
	zero.record_attitude(1)
	zero.players[1].met = true
	var zero_tip := zero.attitude_tooltip(1)
	_ok(zero_tip == "Rival 2 (balanced): Neutral (+0)\nTemperament (balanced) +0\nDisplay only. It does not create peace.", "a zero temperament is shown as +0 and other zeros are omitted")

	var aimed := _blank_setup()
	var home := aimed.found_city(aimed.spawn_unit(0, "settler", Vector2i(8, 8)))
	var mine := aimed.spawn_unit(0, "warrior", Vector2i(14, 8))
	var theirs := aimed.spawn_unit(2, "warrior", Vector2i(20, 8))
	var goal := aimed.players[1].goal
	goal.goal_type = "attack_city"
	goal.target = home.cell
	goal.target_id = home.id
	aimed.record_attitude(1)
	_ok(home != null and mine != null and theirs != null and _attitude_amount(aimed, 1, "targeting") == -30, "attack city on the human is -30")
	aimed.players[1].met = true
	_ok(aimed.attitude_tooltip(1).contains("Targeting your city -30"), "the tooltip says targeting your city")
	goal.goal_type = "hunt_army"
	goal.target = theirs.cell
	goal.target_id = theirs.id
	aimed.record_attitude(1)
	_ok(_attitude_amount(aimed, 1, "targeting") == 0, "a goal aimed at the other rival adds nothing")
	goal.target = mine.cell
	goal.target_id = mine.id
	aimed.record_attitude(1)
	_ok(_attitude_amount(aimed, 1, "targeting") == -20, "hunt army on the human is -20")
	_ok(_attitude_amount(aimed, 1, "ahead") == -10, "a human city against a city-less rival is ahead")
	var worked := "Rival 2 (aggressive): Hostile (-55)\nTemperament (aggressive) -25\nHunting your army -20\nYou are ahead on score -10\nDisplay only. It does not create peace."
	_ok(aimed.players[1].attitude == -55 and aimed.attitude_tooltip(1) == worked, "the worked example tooltip lists each signed reason")

	var neighbor := _blank_setup()
	neighbor.config.ai_obeys_fog = false
	var human_city := neighbor.found_city(neighbor.spawn_unit(0, "settler", Vector2i(6, 8)))
	var near_cell := _step(Vector2i(6, 8), Hex.EAST, 6)
	var rival_city := neighbor.found_city(neighbor.spawn_unit(1, "settler", near_cell))
	_ok(human_city != null and rival_city != null and Hex.distance(Hex.offset_to_axial(human_city.cell), Hex.offset_to_axial(rival_city.cell)) == 6, "the neighbor fixture is 6 hexes apart")
	neighbor.record_attitude(1)
	_ok(_attitude_amount(neighbor, 1, "close") == -10, "a seen human city within 6 hexes is -10")
	var farther := _blank_setup()
	farther.config.ai_obeys_fog = false
	farther.found_city(farther.spawn_unit(0, "settler", Vector2i(4, 8)))
	var far_cell := _step(Vector2i(4, 8), Hex.EAST, 7)
	farther.found_city(farther.spawn_unit(1, "settler", far_cell))
	farther.record_attitude(1)
	_ok(Hex.distance(Hex.offset_to_axial(Vector2i(4, 8)), Hex.offset_to_axial(far_cell)) == 7 and _attitude_amount(farther, 1, "close") == 0, "7 hexes is not a close neighbor")
	var fogged := _blank_setup()
	var fog_home := fogged.found_city(fogged.spawn_unit(0, "settler", Vector2i(6, 8)))
	var fog_rival := fogged.found_city(fogged.spawn_unit(1, "settler", _step(Vector2i(6, 8), Hex.EAST, 6)))
	fogged.record_attitude(1)
	_ok(fog_home != null and fog_rival != null and _attitude_amount(fogged, 1, "close") == 0, "an unseen human city is not a close neighbor")
	var spotter := fogged.spawn_unit(1, "warrior", _step(fog_home.cell, Hex.WEST, 1))
	fogged.record_attitude(1)
	_ok(spotter != null and _attitude_amount(fogged, 1, "close") == -10, "close neighbor counts once the rival has seen the city")

	var gap := _blank_setup()
	gap.config.score_per_tile = 0
	gap.config.score_per_city = 0
	gap.config.score_per_population = 1
	gap.config.ai_attitude_near_hexes = 0
	for index in 5:
		var planted := gap.found_city(gap.spawn_unit(0, "settler", Vector2i(2 + index * 4, 2)))
		_ok(planted != null, "human city %d founded for the ahead gap" % index)
	for index in 4:
		var planted_rival := gap.found_city(gap.spawn_unit(1, "settler", Vector2i(2 + index * 4, 12)))
		_ok(planted_rival != null, "rival city %d founded for the ahead gap" % index)
	gap.record_attitude(1)
	_ok(gap.score(0) == 5 and gap.score(1) == 4 and _attitude_amount(gap, 1, "ahead") == -10, "exactly 25 percent ahead applies the penalty")
	var shy := _blank_setup()
	shy.config.score_per_tile = 0
	shy.config.score_per_city = 0
	shy.config.score_per_population = 1
	shy.config.ai_attitude_near_hexes = 0
	for index in 6:
		shy.found_city(shy.spawn_unit(0, "settler", Vector2i(2 + index * 4, 2)))
	for index in 5:
		shy.found_city(shy.spawn_unit(1, "settler", Vector2i(2 + index * 4, 12)))
	shy.record_attitude(1)
	_ok(shy.score(0) == 6 and shy.score(1) == 5 and _attitude_amount(shy, 1, "ahead") == 0, "20 percent ahead does not apply")
	var tied := _blank_setup()
	tied.record_attitude(1)
	_ok(tied.score(0) == 0 and tied.score(1) == 0 and _attitude_amount(tied, 1, "ahead") == 0, "a 0-0 score is not ahead")

	var fight := _blank_setup()
	var attacker := fight.spawn_unit(0, "warrior", Vector2i(10, 10))
	var victim := fight.spawn_unit(1, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	var bystander_hit := fight.spawn_unit(2, "warrior", Vector2i(4, 4))
	var bystander := fight.spawn_unit(1, "warrior", _step(Vector2i(4, 4), Hex.EAST, 1))
	_ok(fight.use_ability(bystander_hit, "strike", bystander.cell).is_empty() and fight.players[1].grievance == 0, "a rival hit on the other rival adds no grievance")
	_ok(attacker != null and victim != null and fight.use_ability(attacker, "strike", victim.cell).is_empty() and fight.players[1].grievance == 4, "a human hit adds 4")
	fight.players[1].grievance = 10
	fight.record_attitude(1)
	_ok(_attitude_amount(fight, 1, "grievance") == -10 and fight.players[1].grievance == 7, "the snapshot uses the grievance, then it decays by 3")
	fight.record_attitude(1)
	_ok(_attitude_amount(fight, 1, "grievance") == -7 and fight.players[1].grievance == 4, "the next rival turn decays again")
	fight.players[1].grievance = 2
	fight.record_attitude(1)
	_ok(_attitude_amount(fight, 1, "grievance") == -2 and fight.players[1].grievance == 0, "decay stops at 0")
	var capped := _blank_setup()
	var hitter := capped.spawn_unit(0, "warrior", Vector2i(10, 10))
	var bruised := capped.spawn_unit(1, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	capped.players[1].grievance = 58
	_ok(hitter != null and bruised != null and capped.use_ability(hitter, "strike", bruised.cell).is_empty() and capped.players[1].grievance == 60, "grievance stops at the cap")
	hitter.ap = capped.config.unit("warrior").ap
	hitter.ability_cooldowns.clear()
	_ok(capped.use_ability(hitter, "strike", bruised.cell).is_empty() and capped.players[1].grievance == 60, "a further hit stays at the cap")
	var slain := _blank_setup()
	var slayer := slain.spawn_unit(0, "warrior", Vector2i(10, 10))
	var doomed := slain.spawn_unit(1, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	if doomed != null:
		doomed.hp = 1
	_ok(slayer != null and slain.use_ability(slayer, "strike", doomed.cell).is_empty() and slain.players[1].grievance == 19 and slain.players[1].units.is_empty(), "a killing hit adds the hit and the kill")
	var grabbed := _blank_setup()
	var settler := grabbed.spawn_unit(1, "settler", Vector2i(10, 10))
	var taker := grabbed.spawn_unit(0, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	_ok(settler != null and taker != null and grabbed.move_unit(taker, settler.cell) and settler.owner == 0 and grabbed.players[1].grievance == 15, "a settler capture adds the kill amount only")
	var shelled := _blank_setup()
	var camp := shelled.found_city(shelled.spawn_unit(1, "settler", Vector2i(10, 10)))
	var ram := shelled.spawn_unit(0, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	_ok(camp != null and ram != null and shelled.use_ability(ram, "strike", camp.cell).is_empty() and shelled.players[1].grievance == 6, "a city hit adds 6")
	var seized := _blank_setup()
	var prize := seized.found_city(seized.spawn_unit(1, "settler", Vector2i(10, 10)))
	var captor := seized.spawn_unit(0, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	if prize != null:
		prize.hp = 0
	_ok(captor != null and seized.move_unit(captor, prize.cell) and prize.player == 0 and seized.players[1].grievance == 40, "a city capture adds 40")
	var reply := _blank_setup()
	var defender := reply.spawn_unit(0, "warrior", Vector2i(10, 10))
	var punisher := reply.spawn_unit(1, "warrior", _step(Vector2i(10, 10), Hex.EAST, 1))
	_ok(defender != null and punisher != null and reply.use_ability(punisher, "strike", defender.cell).is_empty() and reply.players[1].grievance == 4, "counter-damage the human deals counts as a hit")
	var quiet := _blank_setup()
	quiet.players[1].grievance = 10
	quiet.config.ai_attitude_enabled = false
	quiet.record_attitude(1)
	_ok(not quiet.players[1].attitude_set and quiet.players[1].grievance == 10 and quiet.attitude_tooltip(1).is_empty(), "attitude off stores nothing and does not decay")

	var crushed := _blank_setup()
	crushed.config.ai_obeys_fog = false
	crushed.config.score_per_tile = 0
	crushed.config.score_per_population = 0
	crushed.config.score_per_city = 10
	var crush_rival := crushed.found_city(crushed.spawn_unit(1, "settler", Vector2i(8, 8)))
	var crush_near := crushed.found_city(crushed.spawn_unit(0, "settler", _step(Vector2i(8, 8), Hex.EAST, 4)))
	crushed.found_city(crushed.spawn_unit(0, "settler", Vector2i(8, 16)))
	var crush_goal := crushed.players[1].goal
	crush_goal.goal_type = "attack_city"
	if crush_near != null:
		crush_goal.target = crush_near.cell
		crush_goal.target_id = crush_near.id
	crushed.players[1].grievance = 60
	crushed.record_attitude(1)
	_ok(crush_rival != null and crushed.players[1].attitude == -100 and _attitude_amount(crushed, 1, "grievance") == -60, "the sum clamps to -100 and the grievance line stays raw")

	var log_dir := _fresh_log_dir("attitude")
	GameLog.directory_override = log_dir
	var logged_cfg := _ai_cfg()
	logged_cfg.log_enabled = true
	var logged := GameSetup.start_with_seed(logged_cfg, 12345)
	_ok(logged != null, "attitude log game built")
	if logged != null:
		RivalAI.play(logged, 0)
		_ok(_count_kind(_log_events(logged.log.absolute_path), "attitude") == 0, "the human play writes no attitude line")
		RivalAI.play(logged, 1)
		RivalAI.play(logged, 2)
		var events := _log_events(logged.log.absolute_path)
		_ok(_count_kind(events, "attitude") == 2, "one attitude line per rival play")
		var seq: PackedStringArray = []
		var attitude_row: Dictionary = {}
		for event in events:
			if not (event is Dictionary):
				continue
			var row: Dictionary = event
			if int(row.get("player", -1)) != 1:
				continue
			seq.append(str(row.get("event", "")))
			if str(row.get("event", "")) == "attitude":
				attitude_row = row
		var attitude_at := seq.find("attitude")
		_ok(attitude_at > 0 and attitude_at + 1 < seq.size() and seq[attitude_at - 1] == "goal" and seq[attitude_at + 1] == "threat", "attitude sits after the goal lines and before threat")
		var ids_ok := false
		if not attitude_row.is_empty():
			var mods: Array = attitude_row["modifiers"]
			var ids: PackedStringArray = ["temperament", "targeting", "close", "grievance", "ahead"]
			ids_ok = mods.size() == 5
			if ids_ok:
				for index in ids.size():
					if str((mods[index] as Dictionary).get("id", "")) != ids[index]:
						ids_ok = false
			_ok(str(attitude_row.get("player_name", "")) == "Rival 2" and str(attitude_row.get("profile", "")) == "aggressive", "the attitude line names the rival and the profile")
			_ok(int(attitude_row.get("value", 999)) == logged.players[1].attitude and str(attitude_row.get("level", "")) == logged.attitude_level_name(logged.players[1].attitude), "the log value and level match the stored attitude")
			_ok(bool(attitude_row.get("met", true)) == logged.players[1].met, "the log records met")
		_ok(ids_ok, "the log lists all five modifiers in order")
	GameLog.directory_override = ""

	var on_cfg := _ai_cfg()
	var off_cfg := _ai_cfg()
	off_cfg.ai_attitude_enabled = false
	var on_game := GameSetup.start_with_seed(on_cfg, 12345)
	var off_game := GameSetup.start_with_seed(off_cfg, 12345)
	_ok(on_game != null and off_game != null, "attitude on and off share the seed")
	if on_game != null and off_game != null:
		_ai_rounds(on_game, 4)
		_ai_rounds(off_game, 4)
		_ok(_ai_fingerprint(on_game) == _ai_fingerprint(off_game), "the same seed plays the same actions with attitude on and off")
		_ok(on_game.players[1].attitude_set and on_game.players[2].attitude_set and not on_game.players[0].attitude_set, "only rivals store an attitude")
		_ok(not off_game.players[1].attitude_set and not off_game.players[2].attitude_set, "attitude off leaves the value unset")


func _test_difficulty() -> void:
	print("[difficulty]")
	GameSetup.chosen_difficulty = ""
	var cfg: GameConfig = GameConfig.load_file()
	cfg.log_enabled = false
	var normal := GameSetup.start_with_seed(cfg, 12345)
	var repeated := GameSetup.start_with_seed(cfg, 12345)
	var explicit_normal := GameSetup.start_with_seed(cfg, 12345, "normal")
	var easy := GameSetup.start_with_seed(cfg, 12345, "easy")
	var hard := GameSetup.start_with_seed(cfg, 12345, "hard")
	_ok(normal != null and repeated != null and explicit_normal != null and easy != null and hard != null, "all three levels start")
	if normal == null or repeated == null or explicit_normal == null or easy == null or hard == null:
		GameSetup.chosen_difficulty = ""
		return
	_ok(normal.difficulty_id == "normal" and explicit_normal.difficulty_id == "normal", "an omitted choice is normal")
	_ok(_same_setup(normal, repeated) and _same_setup(normal, explicit_normal), "normal repeats the seed and matches an explicit normal")
	_ok(_base_roster(normal), "normal is the base settler and warrior only")
	_ok(_base_signature(normal) == _base_signature(easy) and _base_signature(normal) == _base_signature(hard), "base unit ids and cells do not change with the level")
	_ok(normal.map.lands == easy.map.lands and normal.map.lands == hard.map.lands, "the map does not change with the level")
	_ok(_type_line(easy, 0) == "settler,warrior,settler,warrior" and _type_line(easy, 1) == "settler,warrior" and _type_line(easy, 2) == "settler,warrior", "easy adds one settler and one warrior to the human")
	_ok(_type_line(hard, 0) == "settler,warrior" and _type_line(hard, 1) == "settler,warrior,settler,warrior" and _type_line(hard, 2) == "settler,warrior,settler,warrior", "hard adds one settler and one warrior to each rival")
	var rule_hard := _rules_match(GameSetup.start_with_seed(cfg, 12345, "normal"), GameSetup.start_with_seed(cfg, 12345, "hard"))
	var rule_easy := _rules_match(GameSetup.start_with_seed(cfg, 12345, "normal"), GameSetup.start_with_seed(cfg, 12345, "easy"))
	_ok(rule_hard and rule_easy, "yields, reach, fog, AP, and volcanic damage do not change with the level")
	var military_same := normal.config.ai_military_target == hard.config.ai_military_target and normal.config.ai_effective(1, "military_target") == hard.config.ai_effective(1, "military_target")
	_ok(military_same, "difficulty does not change the military target")

	var log_dir := _fresh_log_dir("difficulty")
	GameLog.directory_override = log_dir
	var logged_cfg: GameConfig = GameConfig.load_file()
	logged_cfg.log_enabled = true
	logged_cfg.log_directory = log_dir
	var logged := GameSetup.start_with_seed(logged_cfg, 12345, "hard")
	_ok(logged != null and logged.log != null and logged.log.active, "hard opens a log")
	if logged == null or logged.log == null or not logged.log.active:
		GameLog.directory_override = ""
		GameSetup.chosen_difficulty = ""
		return
	var events := _log_events(logged.log.absolute_path)
	var start_event: Dictionary = events[0]
	var logged_players: Array = start_event["players"]
	var logged_line := _extra_line(logged_players[1]) == "settler,warrior" and _extra_line(logged_players[2]) == "settler,warrior" and _extra_line(logged_players[0]).is_empty()
	_ok(str(start_event.get("difficulty", "")) == "hard" and logged_line, "the start line records hard and the units that were placed")
	var extra := _nth_of(logged, 1, "settler", 1)
	logged.config.max_casts_cities_per_step = 1
	var cap_before := logged.max_casts(1)
	var reason := logged.can_found(extra)
	var city := logged.found_city(extra)
	var cap_after := logged.max_casts(1)
	_ok(reason.is_empty() and city != null, "the extra settler founds (%s)" % reason)
	_ok(city != null and city.population == 1 and city.radius == logged.config.border_start_radius and city.hp == logged.config.city_hp, "the extra city is an ordinary city")
	_ok(cap_before == 1 and cap_after == 2, "that city counts toward the spell cap")
	var scored := city != null and logged.score(1) == ScoreRules.total(logged.config, logged.tile_count(1), logged.city_count(1), logged.population_total(1)) and logged.city_count(1) == 1
	_ok(scored, "that city counts toward the score")
	GameLog.directory_override = ""

	GameSetup.chosen_difficulty = "hard"
	var held := GameSetup.start_with_seed(cfg, 12345)
	var restarted := GameSetup.start_with_seed(cfg, 12345)
	GameSetup.chosen_difficulty = "easy"
	var changed := GameSetup.start_with_seed(cfg, 12345)
	var locked := held != null and restarted != null and changed != null and held.difficulty_id == "hard" and restarted.difficulty_id == "hard" and changed.difficulty_id == "easy"
	_ok(locked, "restart keeps the level and a later choice does not rewrite a match already started")
	GameSetup.chosen_difficulty = ""


func _base_roster(game: GameSetup) -> bool:
	for player in game.players:
		if player.units.size() != game.config.starting_units.size():
			return false
		for i in player.units.size():
			if player.units[i].unit_type != game.config.starting_units[i]:
				return false
	return true


func _base_signature(game: GameSetup) -> String:
	var keep := game.config.starting_units.size()
	var parts: PackedStringArray = []
	for player in game.players:
		var count := 0
		for unit in player.units:
			if count >= keep:
				break
			parts.append("%d:%d:%s:%d,%d" % [player.index, unit.id, unit.unit_type, unit.cell.x, unit.cell.y])
			count += 1
	return "|".join(parts)


func _type_line(game: GameSetup, player: int) -> String:
	var parts: PackedStringArray = []
	for unit in game.players[player].units:
		parts.append(unit.unit_type)
	return ",".join(parts)


func _nth_of(game: GameSetup, player: int, unit_type: String, nth: int) -> PlayerState.UnitState:
	var seen := 0
	for unit in game.players[player].units:
		if unit.unit_type != unit_type:
			continue
		if seen == nth:
			return unit
		seen += 1
	return null


func _extra_line(row: Variant) -> String:
	if not (row is Dictionary):
		return "bad"
	var listed: Variant = (row as Dictionary).get("extra_units", null)
	if not (listed is Array):
		return "bad"
	var parts: PackedStringArray = []
	for item in listed:
		parts.append(str(item))
	return ",".join(parts)


## Same land, same human yields after founding the base settler, same human
## reach and fog, same AP and volcanic damage. The human roster matches on
## normal and hard, so those two are the rule check. Easy adds human units,
## so only the shared rules are compared.
func _rules_match(left: GameSetup, right: GameSetup) -> bool:
	if left.config.volcanic_damage != right.config.volcanic_damage:
		return false
	if left.config.unit("warrior").ap != right.config.unit("warrior").ap:
		return false
	if left.config.unit("warrior").attack != right.config.unit("warrior").attack:
		return false
	var left_warrior := _nth_of(left, left.human_index, "warrior", 0)
	var right_warrior := _nth_of(right, right.human_index, "warrior", 0)
	if left_warrior == null or right_warrior == null:
		return false
	if left_warrior.ap != right_warrior.ap or left_warrior.hp != right_warrior.hp:
		return false
	if left.difficulty_id != "easy" and right.difficulty_id != "easy":
		if not _reach_same(left, left_warrior, right, right_warrior):
			return false
		if not _fog_same(left, right, left.human_index):
			return false
	var left_settler := _nth_of(left, left.human_index, "settler", 0)
	var right_settler := _nth_of(right, right.human_index, "settler", 0)
	if left_settler == null or right_settler == null or left_settler.cell != right_settler.cell:
		return false
	var left_city := left.found_city(left_settler)
	var right_city := right.found_city(right_settler)
	if left_city == null or right_city == null:
		return false
	var left_yields := left.city_yields(left_city)
	var right_yields := right.city_yields(right_city)
	return int(left_yields["food"]) == int(right_yields["food"]) and int(left_yields["production"]) == int(right_yields["production"]) and int(left_yields["mana"]) == int(right_yields["mana"])


func _reach_same(left: GameSetup, left_unit: PlayerState.UnitState, right: GameSetup, right_unit: PlayerState.UnitState) -> bool:
	var a := left.reachable_tiles(left_unit)
	var b := right.reachable_tiles(right_unit)
	if a.size() != b.size():
		return false
	for key in a.keys():
		if not b.has(key) or int(a[key]) != int(b[key]):
			return false
	return true


func _fog_same(left: GameSetup, right: GameSetup, player: int) -> bool:
	for row in left.map.height:
		for col in left.map.width:
			var cell := Vector2i(col, row)
			if left.fog.sight(player, cell) != right.fog.sight(player, cell):
				return false
	return true


## Ticket 39. Notices come from the real damage paths. The camera advances on
## simulated time, so this does not wait on a timer.
func _test_event_camera() -> void:
	print("Event camera")
	_ok(not GameConfig.required_paths().has("camera.event_focus_enabled"), "there is no event-camera toggle")
	_event_attacks()
	_event_spells()
	_event_terrain()
	_event_timing()
	_event_hit_fx()


func _event_attacks() -> void:
	var game := _blank_setup()
	var human := _fighter(game, 0, "warrior", Vector2i(10, 8))
	var rival := _fighter(game, 1, "warrior", Vector2i(11, 8))
	var human_before := human.hp
	_ok(game.use_ability(human, "strike", rival.cell) == "", "the human's own strike resolves")
	_ok(human.hp < human_before and rival.hp < human_before, "counter damage still lands")
	_ok(game.take_focus_notices().is_empty(), "the human's own attack does not focus")

	game = _blank_setup()
	human = _fighter(game, 0, "warrior", Vector2i(10, 8))
	rival = _fighter(game, 1, "warrior", Vector2i(11, 8))
	var struck_before := human.hp
	_ok(game.fog.unit_visible(0, human.cell), "the human unit's tile starts visible")
	_ok(game.use_ability(rival, "strike", human.cell) == "", "a rival strike on a visible human unit resolves")
	var notices := game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_ATTACK, human.cell, "unit"), "a visible human unit queues an attack focus")
	_ok(not bool(notices[0]["killed"]), "a surviving hit is not marked killed")
	_ok(int(notices[0]["hp_lost"]) == struck_before - human.hp and int(notices[0]["hp_after"]) == human.hp, "the attack notice stores the hit's HP loss")

	game = _blank_setup()
	var witness := _fighter(game, 0, "warrior", Vector2i(10, 8))
	var left := _fighter(game, 1, "warrior", Vector2i(12, 8))
	var right := _fighter(game, 2, "warrior", Vector2i(13, 8))
	var left_before := left.hp
	_ok(game.fog.unit_visible(0, left.cell), "the human can see the AI fight")
	_ok(game.use_ability(right, "strike", left.cell) == "", "the rival strike resolves")
	_ok(left.hp < left_before, "the rival target lost HP")
	_ok(witness.hp == left_before, "the witness was not hit")
	_ok(game.take_focus_notices().is_empty(), "AI against AI does not focus")

	game = _blank_setup()
	human = _fighter(game, 0, "warrior", Vector2i(10, 8))
	rival = _fighter(game, 1, "warrior", Vector2i(11, 8))
	_hide_from_human(game, human.cell)
	var hidden_before := human.hp
	_ok(game.fog.sight(0, human.cell) == FogState.Sight.REVEALED, "the victim tile is revealed and not visible")
	_ok(game.use_ability(rival, "strike", human.cell) == "", "a rival can still strike a tile the human cannot see")
	_ok(human.hp < hidden_before, "the hidden unit lost HP")
	_ok(game.take_focus_notices().is_empty(), "a fogged tile does not focus")

	game = _blank_setup()
	human = _fighter(game, 0, "warrior", Vector2i(10, 8))
	human.hp = 5
	rival = _fighter(game, 1, "warrior", Vector2i(11, 8))
	var killed_cell := human.cell
	_ok(game.use_ability(rival, "strike", killed_cell) == "", "the killing strike resolves")
	_ok(not _unit_alive(game, 0, human.id), "the killed unit is removed")
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_ATTACK, killed_cell, "unit") and bool(notices[0]["killed"]), "a kill still queues the tile")
	var home := Vector2(0, 8)
	var cam := _focus_cam(0.3, 1.5)
	cam.enqueue(notices, home)
	_drain_focus(cam)
	_ok(cam.played.size() == 1 and cam.played[0] == killed_cell, "the camera visits the tile where the unit died")
	_ok(cam.position().is_equal_approx(home), "the camera returns after a kill")

	game = _blank_setup()
	var settler := game.spawn_unit(0, "settler", Vector2i(8, 8))
	var city := game.found_city(settler)
	_ok(city != null, "the city founds")
	city.hp = 1
	var archer := _fighter(game, 1, "archer", Vector2i(10, 8))
	_ok(game.use_ability(archer, "shoot", city.cell) == "", "the shot that empties the city resolves")
	_ok(city.hp == 0, "the city is at 0 HP")
	var capturer := _fighter(game, 1, "warrior", Vector2i(9, 8))
	_ok(game.move_unit(capturer, city.cell), "the warrior captures the city")
	_ok(city.player == 1, "the city changed owners")
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_ATTACK, city.cell, "city") and bool(notices[0]["killed"]), "capture keeps the focus on the city's tile")
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(0, 8))
	_drain_focus(cam)
	_ok(cam.played.size() == 1 and cam.played[0] == city.cell, "the camera still visits a captured city")

	game = _blank_setup()
	var struck: Array[Vector2i] = []
	for index in 6:
		var cell := Vector2i(4 + index * 2, 8)
		_fighter(game, 0, "warrior", cell)
		var attacker := _fighter(game, 1, "warrior", Vector2i(cell.x + 1, 8))
		_ok(game.use_ability(attacker, "strike", cell) == "", "strike %d resolves" % index)
		struck.append(cell)
	notices = game.take_focus_notices()
	_ok(notices.size() == 6, "six attacks all queue")
	_ok(int(notices[0]["batch"]) != int(notices[1]["batch"]), "separate attacks stay separate moments")
	home = Vector2(struck[5])
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue(notices, home)
	_drain_focus(cam)
	_ok(_played_is(cam, struck), "separate attacks keep their order when the camera is nearer the last one")
	_ok(cam.position().is_equal_approx(home), "the camera returns to the saved position")

	game = _blank_setup()
	var first := _fighter(game, 0, "warrior", Vector2i(10, 8))
	var second := _fighter(game, 0, "warrior", Vector2i(11, 8))
	archer = _fighter(game, 1, "archer", Vector2i(12, 8))
	var volley := game.use_ability(archer, "volley", first.cell)
	_ok(volley == "", "volley resolves: %s" % volley)
	_ok(first.hp < first.max_hp and second.hp < second.max_hp, "volley hits both human units")
	notices = game.take_focus_notices()
	_ok(notices.size() == 2 and int(notices[0]["batch"]) == int(notices[1]["batch"]), "one volley is one moment")
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(13, 8))
	_drain_focus(cam)
	_ok(_played_is(cam, [second.cell, first.cell]), "a volley plays the nearer unit first")


func _event_spells() -> void:
	var game := _blank_setup()
	var settler := game.spawn_unit(0, "settler", Vector2i(6, 8))
	_ok(game.found_city(settler) != null, "the caster's city founds")
	var near := _fighter(game, 0, "warrior", Vector2i(8, 8))
	var near_before := near.hp
	game.players[0].mana = 100
	_ok(game.cast_spell(0, "ignite", near.cell, 0) == "", "ignite resolves")
	_ok(near.hp == near_before and game.map.land_at(near.cell) == "volcanic", "a shipped ignite changes land and not HP")
	_ok(game.take_focus_notices().is_empty(), "a spell that deals no damage does not focus")
	game.end_turn()
	var notices := game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_TERRAIN, near.cell, "unit"), "the following volcanic tick focuses as terrain")
	_ok(near.hp == near_before - game.config.volcanic_damage, "the tick is the shipped volcanic damage")
	_ok(int(notices[0]["hp_lost"]) == game.config.volcanic_damage and int(notices[0]["hp_after"]) == near.hp, "the terrain notice stores the tick's HP loss")

	game = _blank_setup()
	settler = game.spawn_unit(0, "settler", Vector2i(6, 8))
	_ok(game.found_city(settler) != null, "the human city founds for the hurting cast")
	near = _fighter(game, 0, "warrior", Vector2i(8, 8))
	var far := _fighter(game, 0, "warrior", Vector2i(9, 8))
	game.players[0].mana = 100
	_arm_hurt(game, 8)
	var cast := game.cast_spell(0, "ignite", near.cell, 0)
	_ok(cast == "", "the human's hurting cast resolves: %s" % cast)
	_ok(near.hp == near.max_hp - 8 and far.hp == far.max_hp - 8, "both human units lose HP during the cast")
	notices = game.take_focus_notices()
	_ok(notices.size() == 2 and int(notices[0]["batch"]) == int(notices[1]["batch"]), "one cast is one moment")
	_ok(_notice_is(notices[0], GameSetup.FOCUS_SPELL, near.cell, "unit"), "the human's own spell queues a focus")
	var cam := _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(12, 8))
	_drain_focus(cam)
	_ok(_played_is(cam, [far.cell, near.cell]), "one cast plays the nearer victim first")
	_disarm_hurt(game)

	game = _blank_setup()
	settler = game.spawn_unit(1, "settler", Vector2i(16, 8))
	_ok(game.found_city(settler) != null, "the rival city founds")
	var victim := _fighter(game, 0, "warrior", Vector2i(18, 8))
	var bystander := _fighter(game, 1, "warrior", Vector2i(19, 8))
	game.players[1].mana = 100
	_arm_hurt(game, 8)
	cast = game.cast_spell(1, "ignite", victim.cell, 0)
	_ok(cast == "", "the rival's hurting cast resolves: %s" % cast)
	_ok(victim.hp < victim.max_hp and bystander.hp < bystander.max_hp, "the cast hurts the human and the rival")
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_SPELL, victim.cell, "unit"), "a rival spell focuses only the human victim")
	_disarm_hurt(game)

	game = _blank_setup()
	settler = game.spawn_unit(1, "settler", Vector2i(16, 8))
	_ok(game.found_city(settler) != null, "the rival city founds for the hidden cast")
	victim = _fighter(game, 0, "warrior", Vector2i(18, 8))
	_hide_from_human(game, victim.cell)
	var hidden_before := victim.hp
	game.players[1].mana = 100
	_arm_hurt(game, 8)
	cast = game.cast_spell(1, "ignite", victim.cell, 0)
	_ok(cast == "", "the cast on a hidden tile resolves: %s" % cast)
	_ok(victim.hp < hidden_before, "the hidden unit lost HP to the spell")
	_ok(game.fog.sight(0, victim.cell) == FogState.Sight.REVEALED, "the spell tile stays hidden from the human")
	_ok(game.take_focus_notices().is_empty(), "a spell on a fogged tile does not focus")
	_disarm_hurt(game)

	game = _blank_setup()
	settler = game.spawn_unit(0, "settler", Vector2i(10, 8))
	var center := game.found_city(settler)
	_ok(center != null, "the city to ignite founds")
	game.config.city_center_never_terraformed = false
	game.players[0].mana = 100
	var city_before := center.hp
	_arm_hurt(game, 8)
	cast = game.cast_spell(0, "ignite", center.cell, 0)
	_ok(cast == "", "ignite on the city resolves: %s" % cast)
	_ok(center.hp == city_before - 8, "the city lost HP during the cast")
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_SPELL, center.cell, "city"), "a spell that hurts a human city queues a focus")
	_disarm_hurt(game)

	game = _blank_setup()
	settler = game.spawn_unit(0, "settler", Vector2i(6, 8))
	_ok(game.found_city(settler) != null, "the city for the killing cast founds")
	victim = _fighter(game, 0, "warrior", Vector2i(8, 8))
	victim.hp = 4
	game.players[0].mana = 100
	_arm_hurt(game, 8)
	cast = game.cast_spell(0, "ignite", victim.cell, 0)
	_ok(cast == "", "the killing cast resolves: %s" % cast)
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and _notice_is(notices[0], GameSetup.FOCUS_SPELL, victim.cell, "unit") and bool(notices[0]["killed"]), "a killing spell still queues the tile")
	_disarm_hurt(game)


func _event_terrain() -> void:
	var game := _blank_setup()
	var cells: Array[Vector2i] = []
	for x in range(11, 3, -1):
		var cell := Vector2i(x, 8)
		_fighter(game, 0, "warrior", cell)
		game.map.set_land(cell, "volcanic")
		cells.append(cell)
	var hidden := _fighter(game, 0, "warrior", Vector2i(20, 8))
	game.map.set_land(hidden.cell, "volcanic")
	_hide_from_human(game, hidden.cell)
	var hidden_before := hidden.hp
	game.end_turn()
	_ok(hidden.hp == hidden_before - game.config.volcanic_damage, "the hidden unit still takes volcanic damage")
	var notices := game.take_focus_notices()
	_ok(notices.size() == 8, "every visible volcanic hit queues, with no cap")
	_ok(int(notices[0]["batch"]) == int(notices[7]["batch"]), "one volcanic tick is one moment")
	var cam := _focus_cam(0.3, 1.5)
	var home := Vector2(4, 8)
	cam.enqueue(notices, home)
	_drain_focus(cam)
	_ok(cam.played.size() == 8 and cam.played[0] == Vector2i(4, 8), "the tick plays the nearest unit first")
	_ok(not cam.played.has(hidden.cell), "the fogged volcanic unit is left out")
	for cell in cells:
		_ok(cam.played.has(cell), "volcanic unit %s is played" % cell)
	_ok(cam.position().is_equal_approx(home), "the camera returns after the tick")

	game = _blank_setup()
	var watcher := _fighter(game, 0, "warrior", Vector2i(14, 8))
	var rival := _fighter(game, 1, "warrior", Vector2i(12, 8))
	game.map.set_land(rival.cell, "volcanic")
	var rival_before := rival.hp
	_ok(game.fog.unit_visible(0, rival.cell), "the human can see the rival on volcanic ground")
	game.end_turn()
	_ok(rival.hp == rival_before - game.config.volcanic_damage, "the rival takes volcanic damage")
	_ok(watcher.hp == rival_before, "the watcher is not on volcanic ground")
	_ok(game.take_focus_notices().is_empty(), "volcanic damage to a rival does not focus")

	game = _blank_setup()
	var west := _fighter(game, 0, "warrior", Vector2i(5, 8))
	var east := _fighter(game, 0, "warrior", Vector2i(15, 8))
	var victim := _fighter(game, 0, "warrior", Vector2i(16, 8))
	rival = _fighter(game, 1, "warrior", Vector2i(17, 8))
	game.map.set_land(west.cell, "volcanic")
	game.map.set_land(east.cell, "volcanic")
	_ok(game.use_ability(rival, "strike", victim.cell) == "", "the attack before the tick resolves")
	game.end_turn()
	notices = game.take_focus_notices()
	_ok(notices.size() == 3, "the attack and both volcanic hits queue")
	cam = _focus_cam(0.3, 1.5)
	home = Vector2(4, 8)
	cam.enqueue(notices, home)
	_drain_focus(cam)
	_ok(_played_is(cam, [victim.cell, east.cell, west.cell]), "the volcanic pair sorts from the camera after the attack, not from the saved camera")
	_ok(cam.position().is_equal_approx(home), "the camera returns after the mixed sequence")


func _event_timing() -> void:
	var cfg: GameConfig = GameConfig.load_file()
	var cam := _focus_cam(cfg.camera_event_focus_pan_sec, cfg.camera_event_focus_linger_sec)
	_ok(is_equal_approx(cam.pan_sec, 0.3) and is_equal_approx(cam.linger_sec, 1.5), "linger and pan come from config")
	var home := Vector2(0, 0)
	cam.enqueue([{"cell": Vector2i(2, 0), "batch": 1, "seq": 1}], home)
	cam.advance(0.29)
	_ok(cam.phase() == "pan", "the shipped pan is still moving at 0.29s")
	cam.advance(0.01)
	_ok(cam.phase() == "linger" and cam.position().is_equal_approx(Vector2(2, 0)), "the shipped linger starts when the pan arrives")
	cam.advance(1.49)
	_ok(cam.phase() == "linger", "the shipped linger is still holding at 1.49s")
	cam.advance(0.01)
	_ok(cam.phase() == "return", "the pan back starts after the linger")
	cam.advance(0.3)
	_ok(not cam.playing() and cam.position().is_equal_approx(home), "the shipped pan back restores the saved position")

	cam = _focus_cam(0.4, 2.5)
	cam.enqueue([{"cell": Vector2i(4, 0), "batch": 1, "seq": 1}], home)
	cam.advance(0.39)
	_ok(cam.phase() == "pan" and not cam.position().is_equal_approx(Vector2(4, 0)), "a 0.4s pan has not arrived at 0.39s")
	cam.advance(0.01)
	_ok(cam.phase() == "linger" and cam.position().is_equal_approx(Vector2(4, 0)), "the linger starts at the goal")
	_ok(cam.blocks_input() and not cam.try_pan(Vector2(9, 0)), "a pan is ignored during the linger")
	_ok(cam.position().is_equal_approx(Vector2(4, 0)), "the ignored pan does not move the camera")
	cam.advance(2.49)
	_ok(cam.phase() == "linger", "a 2.5s linger is still holding at 2.49s")
	cam.advance(0.01)
	_ok(cam.phase() == "return" and cam.blocks_input(), "input stays ignored on the pan back")
	_ok(not cam.try_pan(Vector2(-3, 1)) and cam.position().is_equal_approx(Vector2(4, 0)), "a skip during the return does not move the camera")
	cam.advance(0.4)
	_ok(not cam.playing() and cam.position().is_equal_approx(home), "the camera is home after the altered pan back")
	_ok(cam.try_pan(Vector2(1, 0)) and cam.position().is_equal_approx(Vector2(1, 0)), "panning works again once the sequence ends")

	cam = _focus_cam(0.3, 1.5)
	home = Vector2(3, 3)
	cam.enqueue([{"cell": Vector2i(3, 3), "batch": 1, "seq": 1}], home)
	_ok(cam.phase() == "linger" and cam.position().is_equal_approx(home), "a pan that is already on the tile finishes immediately")
	cam.advance(1.49)
	_ok(cam.phase() == "linger", "the linger still runs for the full time")
	cam.advance(0.01)
	_ok(not cam.playing() and cam.position().is_equal_approx(home), "an instant return ends on the saved position")

	cam = _focus_cam(0.0, 0.0)
	home = Vector2(1, 1)
	cam.enqueue([{"cell": Vector2i(5, 1), "batch": 1, "seq": 1}], home)
	_ok(not cam.playing() and cam.position().is_equal_approx(home), "zero durations do not hold the camera")


func _event_hit_fx() -> void:
	var game := _blank_setup()
	var human := _fighter(game, 0, "warrior", Vector2i(10, 8))
	var rival := _fighter(game, 1, "warrior", Vector2i(11, 8))
	var before := human.hp
	_ok(game.use_ability(rival, "strike", human.cell) == "", "the focused attack for FX resolves")
	var lost := before - human.hp
	var after := human.hp
	var notices := game.take_focus_notices()
	_ok(notices.size() == 1 and int(notices[0]["hp_lost"]) == lost and int(notices[0]["hp_after"]) == after, "the attack notice carries the hit HP")
	var cam := _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(0, 8))
	cam.advance(0.3)
	_ok(cam.phase() == "linger", "the attack linger has started")
	_ok(_fx_pair(cam, human.cell, lost, after, GameSetup.FOCUS_ATTACK), "a focused attack spawns one flash and one damage number with the hit N")
	_drain_focus(cam)

	game = _blank_setup()
	human = _fighter(game, 0, "warrior", Vector2i(10, 8))
	game.map.set_land(human.cell, "volcanic")
	before = human.hp
	game.end_turn()
	# A full-HP idle warrior heals for 0, then takes volcanic damage, so live HP
	# matches hp_after. The floating number still reads the tick's hp_lost.
	notices = game.take_focus_notices()
	_ok(notices.size() == 1, "the volcanic tick queues one focus")
	_ok(int(notices[0]["hp_lost"]) == game.config.volcanic_damage and int(notices[0]["hp_after"]) == before - game.config.volcanic_damage, "the terrain notice stores the tick's HP loss")
	_ok(human.hp == int(notices[0]["hp_after"]), "the live unit HP matches hp_after when heal was a no-op")
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(0, 8))
	cam.advance(0.3)
	_ok(_fx_pair(cam, human.cell, game.config.volcanic_damage, int(notices[0]["hp_after"]), GameSetup.FOCUS_TERRAIN), "a focused terrain hit spawns one flash and one damage number with the tick N")
	_drain_focus(cam)

	# Heal-then-volcanic: the panel would show the healed-then-hit live HP; the
	# floating number must still show the tick's loss, not the net change.
	game = _blank_setup()
	human = _fighter(game, 0, "warrior", Vector2i(10, 8))
	human.hp = human.max_hp - game.config.unit_heal
	human.acted = false
	human.order = ""
	game.map.set_land(human.cell, "volcanic")
	var wounded_before := human.hp
	game.end_turn()
	notices = game.take_focus_notices()
	_ok(notices.size() == 1 and int(notices[0]["hp_lost"]) == game.config.volcanic_damage, "heal does not change the tick's hp_lost")
	_ok(human.hp == wounded_before, "heal then volcanic nets zero on a unit missing exactly the heal amount")
	_ok(int(notices[0]["hp_after"]) == human.hp, "hp_after is the HP right after the tick")
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue(notices, Vector2(0, 8))
	cam.advance(0.3)
	_ok(_fx_pair(cam, human.cell, game.config.volcanic_damage, human.hp, GameSetup.FOCUS_TERRAIN), "the floating N is the tick loss, not the net HP change")
	_drain_focus(cam)

	game = _blank_setup()
	var witness := _fighter(game, 0, "warrior", Vector2i(10, 8))
	var left := _fighter(game, 1, "warrior", Vector2i(12, 8))
	var right := _fighter(game, 2, "warrior", Vector2i(13, 8))
	_ok(game.use_ability(right, "strike", left.cell) == "", "the non-focused AI fight resolves")
	_ok(game.take_focus_notices().is_empty(), "AI against AI still queues no focus")
	cam = _focus_cam(0.3, 1.5)
	cam.enqueue([], Vector2(witness.cell))
	_ok(not cam.playing() and cam.fx.is_empty(), "non-focused events spawn no flash and no damage number")
	_deferred_left += 1
	call_deferred("_event_fx_survives_refresh")


## Hit flash and damage number parent under HitFx, so a board rebuild during
## the linger leaves the same nodes alive until their own timers free them.
func _event_fx_survives_refresh() -> void:
	GameLog.directory_override = "/tmp/bebop-event-fx-logs"
	DirAccess.make_dir_recursive_absolute("/tmp/bebop-event-fx-logs")
	var packed := load("res://scenes/game.tscn") as PackedScene
	var view := packed.instantiate() as Node
	root.add_child(view)
	# Instantiating during a deferred call still needs one frame for @onready.
	await process_frame
	view.set("honor_timing_in_headless", true)
	var layer := view.get_node_or_null("%HitFx") as Node2D
	var setup := view.get("setup") as GameSetup
	_ok(layer != null and setup != null and not setup.players[setup.human_index].units.is_empty(), "the game view exposes HitFx and a human unit")
	if layer == null or setup == null or setup.players[setup.human_index].units.is_empty():
		view.queue_free()
		GameLog.directory_override = ""
		_deferred_left -= 1
		if _deferred_left == 0:
			_finish_tests()
		return
	var unit := setup.players[setup.human_index].units[0] as PlayerState.UnitState
	var notice := {
		"cell": unit.cell,
		"kind": "unit",
		"cause": GameSetup.FOCUS_ATTACK,
		"hp_lost": 17,
		"hp_after": 83,
		"killed": false,
	}
	view.call("_play_focus_fx", notice)
	var flash := _live_fx(layer, false)
	var number := _live_fx(layer, true) as FrameStrip
	_ok(flash != null and number != null and _fx_counts(layer) == Vector2i(1, 1), "linger spawns one flash and one damage popup")
	_ok(number != null and number.cat == "damage" and number.hframes == 6, "damage popup is the 6-frame strip")
	_ok(number != null and number.label == "-17", "damage popup text is the hit's hp_lost")
	_ok(number != null and number.label_plate, "a two-digit hit is wider than the -3 plate")
	_ok(
		number != null and is_equal_approx(number.play_seconds(), 0.55),
		"damage popup life is 0.55s, not the full linger"
	)
	_ok(_hit_fx_labels(layer) == 0, "the red -N label is gone")
	view.call("_refresh_board")
	_ok(
		is_instance_valid(flash)
		and is_instance_valid(number)
		and not flash.is_queued_for_deletion()
		and not number.is_queued_for_deletion()
		and _fx_counts(layer) == Vector2i(1, 1),
		"refresh during linger leaves exactly one flash and one number"
	)
	if number != null:
		var start_y := number.position.y
		number.call("_process", 0.55 * FrameStrip.RISE_FRAC)
		_ok(
			number.position.y < start_y - 1.0 and number.modulate.a > 0.99,
			"damage popup rises early and stays opaque through the rise"
		)
		number.call("_process", 0.55 * FrameStrip.FRAME_END_FRAC - 0.55 * FrameStrip.RISE_FRAC)
		_ok(number.frame_index == FrameStrip.POPUP_FRAMES - 1, "strip frames finish by mid-life")
		number.call("_process", 0.55 * 0.85 - 0.55 * FrameStrip.FRAME_END_FRAC)
		_ok(number.modulate.a < 0.99 and number.modulate.a > 0.0, "damage popup fades in the last quarter")
		_ok(not number.is_queued_for_deletion(), "damage popup still lives before its 0.55s ends")
		number.call("_process", 1.0)
	else:
		flash.call("_process", 10.0)
	if flash != null and not flash.is_queued_for_deletion():
		flash.call("_process", 10.0)
	_ok(flash.is_queued_for_deletion() and number.is_queued_for_deletion(), "both finish and free normally")

	var dead_cell := unit.cell
	for player in setup.players:
		player.units.clear()
	view.call("_refresh_board")
	notice = {
		"cell": dead_cell,
		"kind": "unit",
		"cause": GameSetup.FOCUS_ATTACK,
		"hp_lost": 20,
		"hp_after": 0,
		"killed": true,
	}
	view.call("_play_focus_fx", notice)
	flash = _live_fx(layer, false)
	number = _live_fx(layer, true) as FrameStrip
	_ok(flash != null and number != null and _fx_counts(layer) == Vector2i(1, 1), "a killed unit still spawns one tile flash and one damage popup")
	view.call("_refresh_board")
	_ok(
		is_instance_valid(flash)
		and is_instance_valid(number)
		and not flash.is_queued_for_deletion()
		and not number.is_queued_for_deletion()
		and _fx_counts(layer) == Vector2i(1, 1),
		"a killed unit's flash and number survive refresh"
	)
	if number != null:
		var ground: Vector2 = (view.get_node("%Map") as TileMapLayer).map_to_local(dead_cell)
		var bottom := number.base_position().y + number.frame_size().y
		_ok(is_equal_approx(bottom, ground.y - FrameStrip.LANE_UNIT), "the damage popup sits one unit lane above the ground point")
	if flash != null:
		flash.call("_process", 10.0)
	if number != null:
		number.call("_process", 10.0)
	_ok(flash != null and number != null and flash.is_queued_for_deletion() and number.is_queued_for_deletion(), "the kill FX finish and free normally")
	_ok(number != null and number.label == "-20", "a killed unit's popup text is that hit's hp_lost")
	notice["hp_lost"] = 3
	view.call("_play_focus_fx", notice)
	number = _live_fx(layer, true) as FrameStrip
	_ok(
		number != null
		and number.label == "-3"
		and not number.label_plate
		and str(number.texture.resource_path).ends_with("popup_damage_blank.png"),
		"a one-digit hit uses the blank damage strip"
	)
	if number != null:
		number.call("_process", 10.0)
	_check_arcade_board(view, layer, setup)
	view.queue_free()
	GameLog.directory_override = ""
	_deferred_left -= 1
	if _deferred_left == 0:
		_finish_tests()


## Terrain change refreshes the painted cell and its six neighbors.
func _joined_refresh_after_terrain() -> void:
	GameLog.directory_override = "/tmp/bebop-joined-logs"
	DirAccess.make_dir_recursive_absolute("/tmp/bebop-joined-logs")
	var packed := load("res://scenes/game.tscn") as PackedScene
	var view := packed.instantiate() as Node
	root.add_child(view)
	await process_frame
	var setup := view.get("setup") as GameSetup
	var map := view.get_node_or_null("%Map") as TileMapLayer
	_ok(setup != null and map != null and not setup.players[setup.human_index].units.is_empty(), "joined refresh loads the game view")
	if setup == null or map == null or setup.players[setup.human_index].units.is_empty():
		view.queue_free()
		GameLog.directory_override = ""
		_deferred_left -= 1
		if _deferred_left == 0:
			_finish_tests()
		return
	var cell := Vector2i(-1, -1)
	for row in setup.map.height:
		for col in setup.map.width:
			var candidate := Vector2i(col, row)
			var open := true
			for side in JoinedAutotile.SIDES:
				if not setup.map.in_bounds(map.get_neighbor_cell(candidate, side)):
					open = false
					break
			if open:
				cell = candidate
				break
		if cell.x >= 0:
			break
	_ok(cell.x >= 0, "the map has an interior cell for the joined refresh")
	if cell.x < 0:
		view.queue_free()
		GameLog.directory_override = ""
		_deferred_left -= 1
		if _deferred_left == 0:
			_finish_tests()
		return
	setup.fog._sight[setup.fog._index(setup.human_index, cell)] = FogState.Sight.REVEALED
	setup.map.set_land(cell, "plains")
	for side in JoinedAutotile.SIDES:
		var neighbor: Vector2i = map.get_neighbor_cell(cell, side)
		setup.fog._sight[setup.fog._index(setup.human_index, neighbor)] = FogState.Sight.REVEALED
		setup.map.set_land(neighbor, "plains")
	view.call("_refresh_board")
	var terrain_of := func(here: Vector2i) -> String:
		if not setup.map.in_bounds(here):
			return ""
		if setup.fog.sight(setup.human_index, here) == FogState.Sight.UNREVEALED:
			return ""
		return setup.map.land_at(here)
	_ok(JoinedAutotile.joined_index(map, cell, terrain_of) == 63, "the painted disk starts surrounded by plains")
	setup.map.set_land(cell, "forest")
	view.call("_refresh_joined_around", cell)
	_ok(JoinedAutotile.joined_index(map, cell, terrain_of) == 0, "changing the center to forest isolates it")
	_ok(map.get_cell_source_id(cell) == JoinedAutotile.source_id("forest", JoinedAutotile.alternate(cell)), "the changed cell uses the forest sheet")
	_ok(map.get_cell_atlas_coords(cell) == JoinedAutotile.atlas_coords(0), "the changed cell paints variant 0")
	var neighbors_ok := true
	for side in JoinedAutotile.SIDES:
		var neighbor: Vector2i = map.get_neighbor_cell(cell, side)
		var idx := JoinedAutotile.joined_index(map, neighbor, terrain_of)
		var land := setup.map.land_at(neighbor)
		if map.get_cell_source_id(neighbor) != JoinedAutotile.source_id(land, JoinedAutotile.alternate(neighbor)) or map.get_cell_atlas_coords(neighbor) != JoinedAutotile.atlas_coords(idx):
			neighbors_ok = false
			break
		if idx == 63:
			neighbors_ok = false
			break
	_ok(neighbors_ok, "each neighbor refreshes off the old surrounded plains variant")
	_check_hud(view, setup)
	view.queue_free()
	GameLog.directory_override = ""
	_deferred_left -= 1
	if _deferred_left == 0:
		_finish_tests()


func _test_ui_kit() -> void:
	print("[ui kit]")
	var theme := UiKit.install()
	_ok(theme != null and theme.default_font == UiKit.font("body"), "install puts the body font on the shared theme")
	_ok(theme != null and theme.get_font("font", "Button") == UiKit.font("button"), "buttons use the 7x9 font")
	_ok(theme != null and theme.get_font_size("font_size", "HeaderLabel") == 20, "header labels use the font's native size")
	_ok(UiKit.install() == theme, "a second install reuses the same theme")
	for id in UiKit.FONTS.keys():
		var font := UiKit.font(str(id))
		var size := Vector2i(int(UiKit.FONTS[id][1]), 0)
		var loaded := font.get_texture_count(0, size) > 0 and font.get_texture_image(0, size, 0) != null
		_ok(loaded, "%s font has its atlas texture" % id)
		_ok(font.has_char(0x41) and font.has_char(0x61), "%s font has A and lowercase a" % id)
		_ok(font.fallbacks.size() > 0, "%s font falls back for missing glyphs" % id)
	var body := UiKit.font("body")
	var body_size := Vector2i(16, 0)
	_ok(body.get_glyph_uv_rect(0, body_size, 0x78) == body.get_glyph_uv_rect(0, body_size, 0x58), "body lowercase x draws the capital X")
	var icons_ok := true
	for spell_id in GameConfig.SPELL_IDS:
		var name := "spell_%s" % spell_id
		if UiKit.icon(name, 48) == null or UiKit.icon(name, 48, true) == null or UiKit.icon(name, 40) == null:
			icons_ok = false
	_ok(icons_ok, "every spell has 48 px, 48 px disabled, and 40 px icons")
	_ok(UiKit.icon("area_radius", 16) != null and UiKit.icon("area_line", 16) != null, "both area glyphs load")


func _test_empire_yields() -> void:
	print("[empire yields]")
	var game := _blank_setup()
	for player in game.players:
		_ok(game.food_per_turn(player.index) == 0 and game.production_per_turn(player.index) == 0, "player %d has no yield without cities" % player.index)
	var first := game.found_city(game.spawn_unit(0, "settler", Vector2i(4, 4)))
	var second := game.found_city(game.spawn_unit(0, "settler", Vector2i(20, 12)))
	var rival := game.found_city(game.spawn_unit(1, "settler", Vector2i(12, 14)))
	_ok(first != null and second != null and rival != null, "three cities founded for the yield totals")
	if first == null or second == null or rival == null:
		return
	second.population = 3
	for cell in game.territory_cells(first):
		if cell != first.cell:
			game.map.set_land(cell, "forest")
	var food := int(game.city_yields(first)["food"]) + int(game.city_yields(second)["food"])
	var production := int(game.city_yields(first)["production"]) + int(game.city_yields(second)["production"])
	_ok(game.food_per_turn(0) == food, "empire food is the sum of the two city food yields (%d)" % food)
	_ok(game.production_per_turn(0) == production, "empire production is the sum of the two city production yields (%d)" % production)
	_ok(game.food_per_turn(1) == int(game.city_yields(rival)["food"]), "a rival's food counts only its own city")
	_ok(game.food_per_turn(2) == 0 and game.production_per_turn(2) == 0, "a player without cities stays at 0")


func _test_minimap() -> void:
	print("[minimap]")
	var game := _blank_setup()
	var cfg := game.config
	var size := Minimap.image_size(game.map.width, game.map.height)
	var image := Minimap.render(game, cfg)
	_ok(image.get_size() == size and size == Vector2i(game.map.width * 2 + 1, game.map.height * 2), "the image is 2 px per cell plus the odd-row shift")
	var hidden := cfg.fog_hidden_color()
	hidden.a = 1.0
	_ok(_rgb8(image.get_pixel(0, 0), hidden), "an unrevealed cell is the fog hidden colour")
	var city := game.found_city(game.spawn_unit(cfg.human_index, "settler", Vector2i(9, 9)))
	_ok(city != null, "a human city for the minimap")
	if city == null:
		return
	var far := Vector2i(game.map.width - 1, game.map.height - 1)
	game.fog._sight[game.fog._index(cfg.human_index, far)] = FogState.Sight.REVEALED
	game.map.set_land(far, "water")
	image = Minimap.render(game, cfg)
	var tint := Color.html(game.players[cfg.human_index].color)
	var plains: Color = Minimap.LAND_COLORS["plains"]
	_ok(_rgb8(image.get_pixel(9 * 2 + 1, 9 * 2), plains.lerp(tint, Minimap.INSIDE_BLEND)), "an odd-row interior city tile blends the owner colour, shifted 1 px")
	var edge := Hex.axial_to_offset(Hex.offset_to_axial(city.cell) + Vector2i(game.config.border_start_radius, 0))
	_ok(_rgb8(image.get_pixel(edge.x * 2 + (edge.y & 1), edge.y * 2), tint), "a border tile is the owner colour")
	var water: Color = Minimap.LAND_COLORS["water"]
	_ok(_rgb8(image.get_pixel(far.x * 2 + (far.y & 1), far.y * 2), water.blend(cfg.fog_dim_color())), "an explored tile out of sight is dimmed")
	_ok(Minimap.cell_color(game, cfg, Vector2i(0, 0)).is_equal_approx(hidden), "unrevealed land never shows through")
	var view := Minimap.new()
	view.show_map(game, cfg, Vector2(64, 54), Vector2(128, 81))
	_ok(view.custom_minimum_size == Vector2(size * Minimap.PX), "the control is the image at PX per pixel")
	var point := Vector2(700, 400)
	_ok(view.screen_to_local(view.local_to_screen(point)).is_equal_approx(point), "minimap and map coordinates round-trip")
	_ok(view.local_to_screen(Vector2(64, 54)).is_equal_approx(Vector2.ONE * Minimap.PX), "cell (0, 0) centre is image pixel (1, 1)")
	var pans: Array[Vector2] = []
	view.pan_requested.connect(func(at: Vector2) -> void: pans.append(at))
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = view.local_to_screen(point)
	view._gui_input(press)
	_ok(pans.size() == 1 and pans[0].is_equal_approx(point), "a click asks the view to pan to that map point")
	view.free()


## Image pixels are 8 bits per channel.
func _rgb8(got: Color, want: Color) -> bool:
	var step := 1.5 / 255.0
	return absf(got.r - want.r) <= step and absf(got.g - want.g) <= step and absf(got.b - want.b) <= step and absf(got.a - want.a) <= step


func _check_hud(view: Node, setup: GameSetup) -> void:
	var settler: PlayerState.UnitState = null
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == "settler":
			settler = unit
	var city := setup.found_city(settler) if settler != null else null
	_ok(city != null, "the HUD check founds a human city")
	if city == null:
		return
	city.population = 3
	view.set("_selected_id", -1)
	view.set("_selected_city_id", city.id)
	view.set("_panel_city_id", city.id)
	view.call("_refresh_board")
	var human := setup.human_index
	_ok((view.get_node("%CityPopulation") as Label).text == "3", "the city panel badge shows the population")
	_ok((view.get_node("%FoodLabel") as Label).text == "+%d" % setup.food_per_turn(human), "the top bar shows empire food per turn")
	_ok((view.get_node("%ProductionLabel") as Label).text == "+%d" % setup.production_per_turn(human), "the top bar shows empire production per turn")
	_ok(setup.food_per_turn(human) > 0, "the founded city adds food to the total")
	var bar := view.get_node("%TurnBar") as ProgressBar
	_ok(is_equal_approx(bar.value, setup.turn) and is_equal_approx(bar.max_value, setup.config.turn_limit), "the turn bar is turn over turn_limit")
	var minimap := view.get_node("%Minimap") as Minimap
	_ok(minimap.custom_minimum_size == Vector2(Minimap.image_size(setup.map.width, setup.map.height) * Minimap.PX), "the HUD minimap is sized from the map")
	_ok(not (view.get_node("%SelectionPanel") as Control).visible, "the unit panel hides with no unit selected")


func _fx_counts(layer: Node) -> Vector2i:
	var flashes := 0
	var numbers := 0
	for child in layer.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is FrameStrip and str((child as FrameStrip).cat) == "damage":
			numbers += 1
		elif not (child is FrameStrip):
			flashes += 1
	return Vector2i(flashes, numbers)


func _hit_fx_labels(layer: Node) -> int:
	var labels := 0
	for child in layer.get_children():
		if child is Label:
			labels += 1
	return labels


func _live_fx(layer: Node, want_number: bool) -> Node:
	for child in layer.get_children():
		if child.is_queued_for_deletion():
			continue
		if want_number and child is FrameStrip and str((child as FrameStrip).cat) == "damage":
			return child
		if not want_number and not (child is FrameStrip):
			return child
	return null


func _test_art_cues() -> void:
	print("[art cues]")
	_test_popup_text()
	var size := Vector2(40, 30)
	var ground := Vector2(200, 300)
	var unit_pos := FrameStrip.place(size, ground, "unit", [], 0, 0.0)
	_ok(is_equal_approx(unit_pos.x, 180.0) and is_equal_approx(unit_pos.y, 210.0), "a unit popup starts 60px above the ground point")
	var city_pos := FrameStrip.place(size, ground, "city", [], 0, 0.0)
	_ok(is_equal_approx(city_pos.y, 300.0 - FrameStrip.LANE_CITY - size.y), "a city popup starts 78px above the ground point")
	var tile_size := Vector2(40, 20)
	var tile_pos := FrameStrip.place(tile_size, ground, "tile", [], 0, 0.0)
	_ok(is_equal_approx(tile_pos.y, 300.0 - FrameStrip.LANE_TILE - tile_size.y), "a tile popup starts 52px above the ground point")
	var blocked: Array[Rect2] = [Rect2(tile_pos, tile_size)]
	var nudged := FrameStrip.place(tile_size, ground, "tile", blocked, 1, 0.0)
	_ok(is_equal_approx(nudged.y, tile_pos.y) and not is_equal_approx(nudged.x, tile_pos.x), "an overlap nudges sideways before it rises")
	_ok(absf(nudged.x + tile_size.x * 0.5 - ground.x) <= FrameStrip.HEX_FACE, "the sideways nudge stays over the hex")

	var game := _blank_setup("plains")
	var site := Vector2i(8, 8)
	var city := game.found_city(game.spawn_unit(0, "settler", site))
	city.population = 3
	city.food_stored = 0
	game.config.growth_base = 1
	game.config.growth_per_population = 0
	game.config.food_per_population = 0
	game.call("_resolve_city", city)
	var events := game.take_art_events()
	_ok(city.population >= GameSetup.TOWN_POPULATION and events.size() == 1 and str(events[0]["cat"]) == "town" and events[0]["cell"] == site, "reaching population 4 queues one town popup")
	game.call("_resolve_city", city)
	_ok(game.take_art_events().is_empty(), "staying at town size does not queue another town popup")
	var plot := _step(site, Hex.EAST, 1)
	game.config.granary_cost = 1
	_ok(game.enqueue(city, "granary", plot).is_empty(), "granary queues for the building popup")
	game.call("_apply_production", city, 5)
	events = game.take_art_events()
	_ok(events.size() == 1 and str(events[0]["cat"]) == "building" and events[0]["cell"] == plot, "a finished building queues one popup on its tile")
	game.call("_apply_production", city, 5)
	_ok(game.take_art_events().is_empty(), "an empty queue does not queue another building popup")

	game.players[0].mana = 100
	var target := _step(site, Hex.EAST, 1)
	for hex in Hex.disk(Hex.offset_to_axial(target), 1):
		var cell := Hex.axial_to_offset(hex)
		if game.map.in_bounds(cell):
			game.map.set_land(cell, "plains")
	_ok(game.cast_spell(0, "grow_forest", target, Hex.EAST).is_empty(), "grow forest casts")
	events = game.take_art_events()
	_ok(events.size() == 1 and events[0]["cell"] == target and str(events[0]["spell"]) == "grow_forest" and str(events[0]["from"]) == "plains", "one terrain popup is queued at the target tile")
	var changed: Array = events[0]["changed"]
	_ok(changed.size() > 1 and not changed.has(city.cell), "the cast still changes the disk, and the city center stays skipped")
	for hex in Hex.disk(Hex.offset_to_axial(target), 1):
		var cell := Hex.axial_to_offset(hex)
		if game.map.in_bounds(cell):
			game.map.set_land(cell, "forest")
	game.players[0].casts_this_turn = 0
	game.players[0].spell_cooldowns.erase("grow_forest")
	_ok(game.cast_spell(0, "grow_forest", target, Hex.EAST).is_empty(), "grow forest casts again on forest")
	events = game.take_art_events()
	_ok(events.size() == 1 and (events[0]["changed"] as Array).is_empty(), "a cast that changes nothing still queues one popup")
	var hills := _step(site, Hex.WEST, 1)
	for hex in Hex.disk(Hex.offset_to_axial(hills), 1):
		var cell := Hex.axial_to_offset(hex)
		if game.map.in_bounds(cell) and cell != city.cell:
			game.map.set_land(cell, "plains")
	game.players[0].casts_this_turn = 0
	_ok(game.cast_spell(0, "raise_hills", hills, Hex.EAST).is_empty(), "raise hills casts")
	events = game.take_art_events()
	_ok(events.size() == 1 and events[0]["cell"] == hills and (events[0]["changed"] as Array).size() > 1, "raise hills queues one popup, not one per tile")
	game.players[0].mana = 0
	game.players[0].casts_this_turn = 0
	_ok(not game.cast_spell(0, "ignite", hills, Hex.EAST).is_empty() and game.take_art_events().is_empty(), "a rejected cast queues no popup")


func _spawn_art_settler(setup: GameSetup) -> PlayerState.UnitState:
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == "settler":
			unit.ap = maxi(unit.ap, 1)
			if setup.can_found(unit).is_empty():
				return unit
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			var land := setup.map.land_at(cell)
			if land == "water" or land == "volcanic":
				continue
			if setup.city_at_cell(cell) != null:
				continue
			var settler := setup.spawn_unit(setup.human_index, "settler", cell)
			if settler == null:
				continue
			settler.ap = maxi(settler.ap, 1)
			if setup.can_found(settler).is_empty():
				return settler
			setup.players[setup.human_index].units.erase(settler)
	return null


func _check_arcade_board(view: Node, layer: Node2D, setup: GameSetup) -> void:
	var settler := _spawn_art_settler(setup)
	var city := setup.found_city(settler) if settler != null else null
	_ok(city != null, "the board can found a city for the art check")
	if city == null:
		return
	city.population = 3
	view.call("_refresh_actors")
	var marker := (view.get_node("%Actors") as Node2D).get_node_or_null("City_%d" % city.id) as Node2D
	var sprite := marker.get_node("Sprite") as Sprite2D if marker != null else null
	_ok(sprite != null and str(sprite.texture.resource_path).ends_with("city_village.png"), "population 3 uses the village sprite")
	city.population = 4
	view.call("_refresh_actors")
	marker = (view.get_node("%Actors") as Node2D).get_node_or_null("City_%d" % city.id) as Node2D
	sprite = marker.get_node("Sprite") as Sprite2D if marker != null else null
	_ok(sprite != null and str(sprite.texture.resource_path).ends_with("city_town.png"), "population 4 uses the town sprite")
	if sprite != null:
		var mask: Texture2D = (sprite.material as ShaderMaterial).get_shader_parameter("team_mask")
		_ok(mask != null and str(mask.resource_path).ends_with("city_town_mask.png"), "the town sprite uses the town tint mask")

	city.population = 3
	city.food_stored = 0
	setup.config.growth_base = 1
	setup.config.growth_per_population = 0
	setup.config.food_per_population = 0
	setup.take_art_events()
	setup.call("_resolve_city", city)
	view.call("_refresh_board")
	_ok(city.population >= 4 and _strip_count(layer, "town") == 1, "the town threshold plays one TOWN! popup")
	var town := _first_strip(layer, "town")
	_ok(town != null and town.label == "TOWN!" and str(town.texture.resource_path).ends_with("popup_building_blank.png"), "the town popup reads TOWN! on the building strip")
	_ok(town != null and is_equal_approx(town.play_seconds(), 0.70), "TOWN! lasts 0.70s, punchier than a routine popup")
	if town != null:
		var town_y := town.position.y
		town.call("_process", 0.70 * FrameStrip.RISE_FRAC)
		_ok(town.position.y <= town_y - FrameStrip.TOWN_RISE_PX + 0.5, "TOWN! rises 14px")
	var plot := city.cell
	for cell in setup.territory_cells(city):
		if cell != city.cell:
			plot = cell
			break
	setup.map.set_land(plot, "plains")
	setup.config.granary_cost = 1
	_ok(setup.enqueue(city, "granary", plot).is_empty(), "the art check can queue a granary")
	setup.take_art_events()
	setup.call("_apply_production", city, 5)
	view.call("_refresh_board")
	_ok(_strip_count(layer, "building") == 1, "a finished building plays one building popup")
	var building_popup := _first_strip(layer, "building")
	_ok(building_popup != null and building_popup.label == "GRANARY", "the building popup reads the building's name")
	_ok(building_popup != null and is_equal_approx(building_popup.play_seconds(), 0.55), "a building popup lasts 0.55s")

	for child in layer.get_children():
		if child is FrameStrip:
			child.call("_process", 10.0)
	setup.players[setup.human_index].mana = 80
	setup.players[setup.human_index].casts_this_turn = 0
	var target := plot
	for hex in Hex.disk(Hex.offset_to_axial(target), 1):
		var cell := Hex.axial_to_offset(hex)
		if setup.map.in_bounds(cell):
			setup.map.set_land(cell, "plains")
	_ok(setup.cast_spell(setup.human_index, "grow_forest", target, Hex.EAST).is_empty(), "the board can cast grow forest")
	var queued: Array = setup._art_events
	_ok(queued.size() == 1, "the cast queued one terrain event")
	var changed_n := 0
	if queued.size() == 1:
		changed_n = (queued[0]["changed"] as Array).size()
	view.call("_refresh_board")
	_ok(_strip_count(layer, "terrain") == 1, "one terrain popup plays for the cast")
	_ok(_strip_count(layer, "vfx") == changed_n and changed_n > 1, "grow forest plays one burst per changed tile")
	var terrain := _first_strip(layer, "terrain")
	_ok(terrain != null and terrain.label == "FOREST" and str(terrain.texture.resource_path).ends_with("popup_terrain_blank.png"), "grow forest reads FOREST on the short strip")
	_ok(terrain != null and is_equal_approx(terrain.play_seconds(), 0.55), "a terrain popup lasts 0.55s")
	var vfx := _first_strip(layer, "vfx")
	_ok(vfx != null and vfx.hframes == 8 and str(vfx.texture.resource_path).ends_with("vfx_grow_forest.png"), "the burst is the 8-frame grow-forest sheet")
	_ok(vfx != null and is_equal_approx(vfx.play_seconds(), 0.55), "grow-forest VFX matches the terrain popup life")
	if vfx != null:
		var vfx_y := vfx.position.y
		vfx.call("_process", 0.55 * FrameStrip.RISE_FRAC)
		_ok(is_equal_approx(vfx.position.y, vfx_y), "VFX does not rise")
	for child in layer.get_children():
		if child is FrameStrip and not child.is_queued_for_deletion():
			child.call("_process", 10.0)
	_ok(_cast_named_land(setup, target, "raise_hills") == "", "the board can cast raise hills")
	view.call("_refresh_board")
	terrain = _first_strip(layer, "terrain")
	_ok(terrain != null and terrain.label == "HILLS" and str(terrain.texture.resource_path).ends_with("popup_terrain_blank.png"), "raise hills reads HILLS")
	for child in layer.get_children():
		if child is FrameStrip and not child.is_queued_for_deletion():
			child.call("_process", 10.0)
	_ok(_cast_named_land(setup, target, "ignite") == "", "the board can cast ignite")
	view.call("_refresh_board")
	terrain = _first_strip(layer, "terrain")
	_ok(terrain != null and terrain.label == "VOLCANIC" and str(terrain.texture.resource_path).ends_with("popup_terrain_long_blank.png"), "ignite reads VOLCANIC on the long strip")
	for child in layer.get_children():
		if child is FrameStrip and not child.is_queued_for_deletion():
			child.call("_process", 10.0)


func _test_popup_motion() -> void:
	var packed := load("res://scenes/view/info_popup.tscn") as PackedScene
	var strip := packed.instantiate() as FrameStrip
	root.add_child(strip)
	strip.cat = "damage"
	strip.position = Vector2(100, 200)
	strip.play_label("-3", "damage", 0.55)
	_ok(is_equal_approx(strip.play_seconds(), 0.55), "play_label stores the asked lifetime")
	var y0 := strip.position.y
	strip.call("_process", 0.55 * FrameStrip.RISE_FRAC)
	_ok(strip.position.y == y0 - FrameStrip.RISE_PX, "a routine popup rises 10px on integer pixels")
	strip.call("_process", 0.55)
	_ok(strip.is_queued_for_deletion(), "a popup frees when its life ends")
	strip.queue_free()


func _test_popup_text() -> void:
	_test_popup_motion()
	_ok(PopupText.measure("TOWN!", 2) == 98, "TOWN! is 98px at scale 2")
	_ok(PopupText.measure("-3", 2) == 38, "-3 is 38px at scale 2")
	_ok(PopupText.measure("FOREST", 2) == 118, "FOREST fills the short terrain box")
	_ok(PopupText.measure("PLAINS>FOREST", 1) == 129, "PLAINS>FOREST fills the long box")
	_ok(PopupText.measure("VOLCANIC", 1) == 79, "VOLCANIC is the scale-1 width")
	_ok(PopupText.measure("MANA WELL", 1) == 83, "a space uses the slim advance")
	var dash3: Dictionary = PopupText.layout("-3", "damage")
	_ok(not bool(dash3["plate"]) and int(dash3["scale"]) == 2 and dash3["size"] == Vector2(90, 46), "-3 stays on the damage blank")
	var dash10: Dictionary = PopupText.layout("-10", "damage")
	_ok(bool(dash10["plate"]) and int(dash10["scale"]) == 2 and int(dash10["plate_w"]) == 94 and dash10["size"] == Vector2(110, 46), "-10 widens the damage plate")
	_ok(PopupText.caret_pos(Vector2i(8, 0), 94, 32) == Vector2i(51, 31), "the caret sits on the center of the plate")
	var forest: Dictionary = PopupText.layout("FOREST", "terrain")
	_ok(not bool(forest["plate"]) and forest["size"] == Vector2(162, 46), "FOREST uses the short terrain strip")
	var hills: Dictionary = PopupText.layout("HILLS", "terrain")
	_ok(not bool(hills["plate"]) and int(hills["scale"]) == 2, "HILLS fits the short strip")
	var volcanic: Dictionary = PopupText.layout("VOLCANIC", "terrain")
	_ok(not bool(volcanic["plate"]) and int(volcanic["scale"]) == 1 and volcanic["size"] == Vector2(159, 34), "VOLCANIC uses the long terrain strip")
	var town: Dictionary = PopupText.layout("TOWN!", "building")
	_ok(not bool(town["plate"]) and town["size"] == Vector2(142, 46), "TOWN! stays on the building blank")
	var granary: Dictionary = PopupText.layout("GRANARY", "building")
	_ok(bool(granary["plate"]) and int(granary["scale"]) == 1 and granary["size"] == Vector2(99, 34), "GRANARY uses the scale-1 plate")
	_ok(PopupText.building_text("mana_well") == "MANA WELL" and PopupText.building_text("lumber_mill") == "LUMBER MILL", "building popups use the button names")
	_ok(PopupText.terrain_text("water") == "WATER" and PopupText.terrain_text("plains") == "PLAINS", "terrain popups use the land name")
	_ok(PopupText.plate_origin("damage", 2, 0) == Vector2i(8, 0), "damage frame 0 rests at the README plate")
	_ok(PopupText.text_baseline(Vector2i(8, 0), 2) == Vector2(40, 25), "damage frame 0 baseline is the README baseline")
	_ok(PopupText.plate_origin("damage", 2, 2) == Vector2i(4, 4), "damage frame 2 shakes left and hops")
	_ok(PopupText.text_baseline(Vector2i(4, 4), 2) == Vector2(36, 29), "the label follows that shake")
	_ok(PopupText.plate_origin("building", 2, 5) == Vector2i(4, 8), "a building frame hops to plate y 8")
	_ok(PopupText.text_baseline(Vector2i(4, 0), 1) == Vector2(22, 14), "scale 1 starts at the long-strip baseline")
	_ok(PopupText.text_baseline(Vector2i(4, 8), 1) == Vector2(22, 22), "scale 1 frame 5 baseline follows the hop")
	_ok(PopupText.font_for("damage", 0) == PopupText.FONT_WHITE, "damage frame 0 uses the white font")
	_ok(PopupText.font_for("damage", 1) == PopupText.FONT_DAMAGE, "later damage frames use the lava font")
	_ok(PopupText.font_for("building", 0) == PopupText.FONT_BUILDING and PopupText.font_for("terrain", 3) == PopupText.FONT_TERRAIN, "building and terrain keep their colour bands")


func _cast_named_land(setup: GameSetup, target: Vector2i, spell_id: String) -> String:
	var player := setup.players[setup.human_index]
	player.mana = 80
	player.casts_this_turn = 0
	player.spell_cooldowns.erase(spell_id)
	return setup.cast_spell(setup.human_index, spell_id, target, Hex.EAST)


func _first_strip(layer: Node, cat: String) -> FrameStrip:
	for child in layer.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is FrameStrip and str((child as FrameStrip).cat) == cat:
			return child
	return null


func _strip_count(layer: Node, cat: String) -> int:
	var count := 0
	for child in layer.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is FrameStrip and str((child as FrameStrip).cat) == cat:
			count += 1
	return count


func _fx_pair(cam: EventCamera, cell: Vector2i, lost: int, after: int, cause: String) -> bool:
	if cam.fx.size() != 2:
		return false
	var flash: Dictionary = cam.fx[0]
	var number: Dictionary = cam.fx[1]
	if str(flash["type"]) != "flash" or str(number["type"]) != "damage":
		return false
	if flash["cell"] != cell or number["cell"] != cell:
		return false
	if int(flash["hp_lost"]) != lost or int(number["hp_lost"]) != lost:
		return false
	if int(flash["hp_after"]) != after or int(number["hp_after"]) != after:
		return false
	return str(flash["cause"]) == cause and str(number["cause"]) == cause


func _fighter(game: GameSetup, player: int, type: String, cell: Vector2i) -> PlayerState.UnitState:
	var unit := game.spawn_unit(player, type, cell)
	unit.ap = 2
	unit.acted = false
	unit.ability_cooldowns = {}
	return unit


func _hide_from_human(game: GameSetup, cell: Vector2i) -> void:
	game.fog._sight[game.fog._index(game.human_index, cell)] = FogState.Sight.REVEALED


func _notice_is(notice: Dictionary, cause: String, cell: Vector2i, kind: String) -> bool:
	return str(notice["cause"]) == cause and notice["cell"] == cell and str(notice["kind"]) == kind


func _unit_alive(game: GameSetup, player: int, unit_id: int) -> bool:
	for unit in game.players[player].units:
		if unit.id == unit_id:
			return true
	return false


func _played_is(cam: EventCamera, cells: Array) -> bool:
	if cam.played.size() != cells.size():
		return false
	for index in cells.size():
		if cam.played[index] != cells[index]:
			return false
	return true


func _focus_cam(pan: float, linger: float) -> EventCamera:
	var cam := EventCamera.new()
	cam.pan_sec = pan
	cam.linger_sec = linger
	cam.pos_of = Callable(self, "_event_point")
	cam.cell_of = Callable(self, "_event_cell")
	return cam


func _event_point(cell: Vector2i) -> Vector2:
	return Vector2(cell)


func _event_cell(pos: Vector2) -> Vector2i:
	return Vector2i(roundi(pos.x), roundi(pos.y))


func _drain_focus(cam: EventCamera) -> void:
	var guard := 0
	while cam.playing() and guard < 8:
		guard += 1
		cam.advance(100.0)
	_ok(not cam.playing(), "the focus finishes")


func _disarm_hurt(game: GameSetup) -> void:
	var land := game.map as HurtingMap
	if land != null:
		land.host = null


func _arm_hurt(game: GameSetup, amount: int) -> void:
	var land := HurtingMap.new()
	land.width = game.map.width
	land.height = game.map.height
	land.lands = game.map.lands.duplicate()
	land.host = game
	land.amount = amount
	game.map = land


## Test double. set_land subtracts HP while host is set, so a cast can be the
## damage a shipped spell does not deal. Combat and the volcanic tick do not use it.
class HurtingMap extends MapState:
	var host: GameSetup
	var amount: int = 8

	func set_land(cell: Vector2i, land_id: String) -> void:
		super.set_land(cell, land_id)
		if host == null:
			return
		for player in host.players:
			for unit in player.units:
				if unit.cell == cell and unit.max_hp > 0:
					unit.hp = maxi(0, unit.hp - amount)
		for city in host.cities:
			if city.cell == cell and city.max_hp > 0:
				city.hp = maxi(0, city.hp - amount)

