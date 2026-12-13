class_name GameConfig
extends RefCounted

## Typed load of config/game_config.json. A missing key or a wrong type
## prints an error and quits. There are no silent defaults.

const PATH := "res://config/game_config.json"

const LAND_IDS: PackedStringArray = ["plains", "forest", "hills", "water", "volcanic"]
const LAND_FIELDS: PackedStringArray = ["food", "production", "move_cost", "defense", "passable", "hazard_damage"]
const SPELL_IDS: PackedStringArray = ["grow_forest", "raise_hills", "carve_river", "ignite", "restore_plains"]
const SPELL_FIELDS: PackedStringArray = ["name", "shape", "radius", "length", "mana", "range", "cooldown", "land"]
const UNIT_IDS: PackedStringArray = ["scout", "warrior", "archer", "settler"]
const UNIT_FIELDS: PackedStringArray = ["hp", "attack", "defense", "ap", "cost", "combatant", "population_cost", "min_city_size", "can_capture", "abilities"]
## Shipped abilities. The loader also accepts extra ids in a test config.
const ABILITY_IDS: PackedStringArray = ["strike", "shoot", "shield_bash", "volley", "sprint"]
## Fields every ability has. Damage and move abilities add their own keys.
const ABILITY_FIELDS: PackedStringArray = ["name", "target", "range", "area", "ap_cost", "cooldown", "effect"]
const ABILITY_DAMAGE_FIELDS: PackedStringArray = ["damage_multiplier", "melee", "deals_counter", "push_distance"]
const ABILITY_MOVE_FIELDS: PackedStringArray = ["ap_bonus", "movement_only"]
## target "enemy" is one enemy unit or city. target "tile" is an aimed cell.
## target "self" is the caster's own tile.
## area "single" is that tile. area "radius" also requires "radius".
## effect "move" requires ap_bonus and movement_only, and omits the damage fields.
## effect "status" and "terraform" parse and refuse until a later ticket.
const ABILITY_EFFECTS: PackedStringArray = ["damage", "status", "move", "terraform"]
const ABILITY_TARGETS: PackedStringArray = ["enemy", "tile", "self"]
const ABILITY_AREAS: PackedStringArray = ["single", "radius"]
const DAMAGE_ABILITY_IDS: PackedStringArray = ["strike", "shoot", "shield_bash", "volley"]
## Named multipliers on the shared ai table. Shipped names are the examples
## from the reference plus balanced, the 1.0 identity.
const AI_PROFILE_IDS: PackedStringArray = ["balanced", "aggressive", "settler", "mage"]
const AI_PROFILE_FIELDS: PackedStringArray = ["weight_found", "weight_capture", "weight_improve", "weight_worsen", "weight_explore", "military_target"]
## Not a multiplier. Every profile still requires it. The loader rejects a miss.
const AI_ATTITUDE_BASE := "attitude_base"
## Shipped difficulty ids. The menu uses difficulty.order, not Dictionary key order.
const DIFFICULTY_IDS: PackedStringArray = ["easy", "normal", "hard"]
const DIFFICULTY_FIELDS: PackedStringArray = ["label", "rival_extra_units", "human_extra_units"]

var turn_limit: int
var player_count: int
var human_count: int
var ai_count: int
var human_index: int
var starting_mana: int
var starting_units: PackedStringArray = PackedStringArray()
var player_colors: PackedStringArray = PackedStringArray()
var city_names: Array = []
var map_width: int
var map_height: int
var map_seed: int
var start_min_distance: int
var start_quality_radius: int
var start_quality_min: int
var start_attempts: int
var generation_attempts: int
var land_mix: Dictionary = {}
var lands: Dictionary = {}
var city_center_food: int
var city_center_production: int
var city_mana_base: int
var city_mana_per_population_divisor: int
var growth_base: int
var growth_per_population: int
var food_per_population: int
var border_start_radius: int
var border_turns_per_growth: int
var border_max_radius: int
var city_min_distance: int
var city_hp: int
var city_defense: int
var city_heal: int
var capture_population_loss: int
var capture_population_min: int
var capture_hp_fraction: float
var city_center_never_terraformed: bool
var city_heals_if_not_attacked: bool
var buildings_on_worked_tiles: bool
var one_building_per_tile: bool
var buildings_not_on_city_center: bool
var water_destroys_building: bool
var granary_food: int
var mana_well_mana: int
var lumber_mill_production_per_adjacent_forest: int
var granary_cost: int
var mana_well_cost: int
var lumber_mill_cost: int
var max_casts_base: int
var max_casts_cities_per_step: int
var max_casts_limit: int
var spell_range_from: String
var line_length: int
var only_target_must_be_in_range: bool
var drop_off_map: bool
var spells_require_revealed_target: bool
var spells_change_tile_ownership: bool
var skip_water_if_land_unit_present: bool
var cooldown_uses_caster_turns: bool
var spells: Dictionary = {}
var abilities: Dictionary = {}
var one_unit_per_tile: bool
var capture_lone_settler: bool
var spawn_on_city_center: bool
var spawn_nearest_free_if_blocked: bool
var unit_heal: int
var heal_only_if_idle: bool
var skip_enabled: bool
var fortify_enabled: bool
var fortify_defense_bonus: float
var end_turn_warns_if_unordered: bool
var units: Dictionary = {}
var combat_base_damage: int
var strength_exponent_base: float
var min_damage: int
var max_damage: int
var hp_reduces_strength: bool
var counter_uses_defender_strength: bool
var hills_defense_multiplier: float
var ranged_takes_no_counter: bool
var melee_captures_city: bool
var archers_can_zero_city_hp: bool
var unit_vision: int
var city_vision_beyond_border: int
var ai_obeys_fog: bool
var fog_hidden: Array[float] = []
var fog_dim: Array[float] = []
var allow_enter_over_budget_if_mp_left: bool
var shortfall_drains_bar: bool
var starve_population_loss: int
var starve_population_min: int
var settler_population_taken_when_finished: bool
var volcanic_damage: int
var volcanic_flat: bool
var volcanic_can_kill: bool
var volcanic_timing: String
var score_per_tile: int
var score_per_city: int
var score_per_population: int
var tie_order: PackedStringArray = PackedStringArray()
var borders_can_claim_water: bool
var can_claim_owned_tiles: bool
var camera_min_zoom: float
var camera_max_zoom: float
var camera_zoom_step: float
var camera_pan_margin: float
var camera_key_pan_speed: float
var camera_default_zoom: float
var camera_auto_advance_delay_sec: float
var camera_pan_sec: float
var camera_event_focus_linger_sec: float
var camera_event_focus_pan_sec: float
var log_enabled: bool
var log_directory: String = ""
var ai_enabled: bool
var ai_military_target: int
var ai_explore_radius: int
var ai_settle_threat: int
var ai_weight_damage: int
var ai_weight_kill: int
var ai_weight_city_damage: int
var ai_weight_counter: int
var ai_weight_open_push: int
var ai_weight_capture: int
var ai_weight_found: int
var ai_weight_closer: int
var ai_weight_explore: int
var ai_weight_sprint: int
var ai_weight_improve: int
var ai_weight_worsen: int
var ai_weight_volcanic: int
var ai_improve_lands: PackedStringArray = PackedStringArray()
var ai_worsen_lands: PackedStringArray = PackedStringArray()
var ai_min_spell_score: int
var ai_goal_min_turns: int
var ai_goal_step_bonus: int
var ai_goal_defend_threat_radius: int
var ai_goal_score_expand: int
var ai_goal_score_attack_city: int
var ai_goal_score_hunt_army: int
var ai_goal_score_defend: int
var ai_goal_score_explore: int
var ai_threat_enabled: bool
var ai_threat_danger_pct: int
var ai_threat_move_penalty: int
var ai_threat_target_hex_penalty: int
var ai_focus_wounded_weight: int
var ai_focus_tile_bonus: int
var ai_focus_tile_min_missing_pct: int
var ai_attitude_enabled: bool
var ai_attitude_clamp: int
var ai_attitude_hostile_max: int
var ai_attitude_wary_max: int
var ai_attitude_friendly_min: int
var ai_attitude_targeting_city: int
var ai_attitude_targeting_army: int
var ai_attitude_near_hexes: int
var ai_attitude_near_penalty: int
var ai_attitude_ahead_pct: int
var ai_attitude_ahead_penalty: int
var ai_attitude_grievance_hit: int
var ai_attitude_grievance_kill: int
var ai_attitude_grievance_city_hit: int
var ai_attitude_grievance_city_capture: int
var ai_attitude_grievance_cap: int
var ai_attitude_grievance_decay: int
var ai_found_radius: int
var ai_max_unit_steps: int
## profile name -> field -> multiplier. The human has no entry.
var ai_profiles: Dictionary = {}
## One name per non-human player, in player-index order.
var ai_rival_profiles: PackedStringArray = PackedStringArray()
## Level id used when the menu has not chosen one.
var difficulty_default: String = ""
## Level ids in the order the file lists them.
var difficulty_order: PackedStringArray = PackedStringArray()
## level id -> label, and the extra unit lists. Empty on Normal.
var difficulty_labels: Dictionary = {}
var difficulty_rival_units: Dictionary = {}
var difficulty_human_units: Dictionary = {}

## Tests point load_file() at a copy of the config. Empty uses PATH.
static var path_override: String = ""


class LandStats extends RefCounted:
	var food: int
	var production: int
	var move_cost: int
	var defense: float
	var passable: bool
	var hazard_damage: int

	func to_dict() -> Dictionary:
		return {
			"food": food,
			"production": production,
			"move_cost": move_cost,
			"defense": defense,
			"passable": passable,
			"hazard_damage": hazard_damage,
		}


class SpellStats extends RefCounted:
	var spell_name: String
	var shape: String
	var radius: int
	var length: int
	var mana: int
	var range: int
	var cooldown: int
	var land: String

	func to_dict() -> Dictionary:
		return {
			"name": spell_name,
			"shape": shape,
			"radius": radius,
			"length": length,
			"mana": mana,
			"range": range,
			"cooldown": cooldown,
			"land": land,
		}


class AbilityStats extends RefCounted:
	var id: String
	var ability_name: String
	var target: String
	var range: int
	var area: String
	var ap_cost: int
	var cooldown: int
	var effect: String
	var damage_multiplier: float
	var melee: bool
	var deals_counter: bool
	var push_distance: int
	var radius: int
	var ap_bonus: int
	var movement_only: bool

	func to_dict() -> Dictionary:
		var body := {
			"name": ability_name,
			"target": target,
			"range": range,
			"area": area,
			"ap_cost": ap_cost,
			"cooldown": cooldown,
			"effect": effect,
		}
		if area == "radius":
			body["radius"] = radius
		if effect == "damage":
			body["damage_multiplier"] = damage_multiplier
			body["melee"] = melee
			body["deals_counter"] = deals_counter
			body["push_distance"] = push_distance
		if effect == "move":
			body["ap_bonus"] = ap_bonus
			body["movement_only"] = movement_only
		return body


class UnitStats extends RefCounted:
	var hp: int
	var attack: int
	var defense: int
	var ap: int
	var cost: int
	var combatant: bool
	var population_cost: int
	var min_city_size: int
	var can_capture: bool
	var abilities: PackedStringArray = PackedStringArray()

	func to_dict() -> Dictionary:
		var listed: Array = []
		for ability_id in abilities:
			listed.append(ability_id)
		return {
			"hp": hp,
			"attack": attack,
			"defense": defense,
			"ap": ap,
			"cost": cost,
			"combatant": combatant,
			"population_cost": population_cost,
			"min_city_size": min_city_size,
			"can_capture": can_capture,
			"abilities": listed,
		}


static func load_file(path: String = PATH):
	var chosen := path
	if path == PATH and not path_override.is_empty():
		chosen = path_override
	return from_dict(read_json(chosen))


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_fail("game_config.json missing file: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null or not (parsed is Dictionary):
		_fail("game_config.json is not a JSON object: %s" % path)
		return {}
	return parsed


static func from_dict(data: Dictionary):
	var missing := missing_paths(data)
	if not missing.is_empty():
		for path in missing:
			_fail("game_config.json missing key: %s" % path)
		_abort()
		return null
	var problems := profile_errors(data)
	problems.append_array(difficulty_errors(data))
	problems.append_array(attitude_errors(data))
	for problem in problems:
		_fail(problem)
	if not problems.is_empty():
		_abort()
		return null
	var cfg = (load("res://scripts/core/game_config.gd") as GDScript).new()
	cfg._read(data)
	return cfg


static func missing_paths(data: Dictionary) -> PackedStringArray:
	var present := _leaf_paths(data)
	var missing := PackedStringArray()
	for path in required_paths():
		if not present.has(path):
			missing.append(path)
	return missing


static func required_paths() -> PackedStringArray:
	var paths := PackedStringArray([
		"turn_limit",
		"players.count",
		"players.human",
		"players.ai",
		"players.human_index",
		"players.starting_mana",
		"players.starting_units",
		"players.colors",
		"players.city_names",
		"map.width",
		"map.height",
		"map.seed",
		"map.start_min_distance",
		"map.start_quality_radius",
		"map.start_quality_min",
		"map.start_attempts",
		"map.generation_attempts",
	])
	for land_id in ["plains", "water", "forest", "hills", "volcanic"]:
		paths.append("map.land_mix." + land_id)
	for land_id in LAND_IDS:
		for field in LAND_FIELDS:
			paths.append("land.%s.%s" % [land_id, field])
	paths.append_array(PackedStringArray([
		"city.center_food",
		"city.center_production",
		"city.mana_base",
		"city.mana_per_population_divisor",
		"city.growth_base",
		"city.growth_per_population",
		"city.food_per_population",
		"city.border_start_radius",
		"city.border_turns_per_growth",
		"city.border_max_radius",
		"city.min_distance",
		"city.hp",
		"city.defense",
		"city.heal",
		"city.capture_population_loss",
		"city.capture_population_min",
		"city.capture_hp_fraction",
		"city.center_never_terraformed",
		"city.heals_if_not_attacked",
		"buildings.buildings_on_worked_tiles",
		"buildings.one_per_tile",
		"buildings.not_on_city_center",
		"buildings.water_destroys_building",
		"buildings.granary_food",
		"buildings.mana_well_mana",
		"buildings.lumber_mill_production_per_adjacent_forest",
		"buildings.costs.granary",
		"buildings.costs.mana_well",
		"buildings.costs.lumber_mill",
		"spells.max_casts_base",
		"spells.max_casts_cities_per_step",
		"spells.max_casts_limit",
		"spells.range_from",
		"spells.line_length",
		"spells.only_target_must_be_in_range",
		"spells.drop_off_map",
		"spells.spells_require_revealed_target",
		"spells.spells_change_tile_ownership",
		"spells.skip_water_if_land_unit_present",
		"spells.cooldown_uses_caster_turns",
	]))
	for spell_id in SPELL_IDS:
		for field in SPELL_FIELDS:
			paths.append("spells.%s.%s" % [spell_id, field])
	paths.append_array(PackedStringArray([
		"units.one_unit_per_tile",
		"units.capture_lone_settler",
		"units.spawn_on_city_center",
		"units.spawn_nearest_free_if_blocked",
		"units.heal",
		"units.heal_only_if_idle",
		"units.skip_enabled",
		"units.fortify_enabled",
		"units.fortify_defense_bonus",
		"units.end_turn_warns_if_unordered",
	]))
	for ability_id in ABILITY_IDS:
		for field in ABILITY_FIELDS:
			paths.append("abilities.%s.%s" % [ability_id, field])
	for ability_id in DAMAGE_ABILITY_IDS:
		for field in ABILITY_DAMAGE_FIELDS:
			paths.append("abilities.%s.%s" % [ability_id, field])
	## radius is required only on a radius area. Volley is the shipped one.
	paths.append("abilities.volley.radius")
	for field in ABILITY_MOVE_FIELDS:
		paths.append("abilities.sprint.%s" % field)
	for unit_id in UNIT_IDS:
		for field in UNIT_FIELDS:
			paths.append("units.%s.%s" % [unit_id, field])
	paths.append_array(PackedStringArray([
		"combat.base_damage",
		"combat.strength_exponent_base",
		"combat.min_damage",
		"combat.max_damage",
		"combat.hp_reduces_strength",
		"combat.counter_uses_defender_strength",
		"combat.hills_defense_multiplier",
		"combat.ranged_takes_no_counter",
		"combat.melee_captures_city",
		"combat.archers_can_zero_city_hp",
		"fog.unit_vision",
		"fog.city_vision_beyond_border",
		"fog.ai_obeys_fog",
		"fog.hidden_color",
		"fog.dim_color",
		"movement.allow_enter_over_budget_if_mp_left",
		"growth.shortfall_drains_bar",
		"growth.starve_population_loss",
		"growth.starve_population_min",
		"growth.settler_population_taken_when_finished",
		"volcanic.damage",
		"volcanic.flat",
		"volcanic.can_kill",
		"volcanic.timing",
		"score.per_tile",
		"score.per_city",
		"score.per_population",
		"ties.order",
		"borders.can_claim_water",
		"borders.can_claim_owned_tiles",
		"camera.min_zoom",
		"camera.max_zoom",
		"camera.zoom_step",
		"camera.pan_margin",
		"camera.key_pan_speed",
		"camera.default_zoom",
		"camera.auto_advance_delay_sec",
		"camera.pan_sec",
		"camera.event_focus_linger_sec",
		"camera.event_focus_pan_sec",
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
		"ai.rival_profiles",
		"log.enabled",
		"log.directory",
	]))
	for profile_id in AI_PROFILE_IDS:
		for field in AI_PROFILE_FIELDS:
			paths.append("ai.profiles.%s.%s" % [profile_id, field])
		paths.append("ai.profiles.%s.%s" % [profile_id, AI_ATTITUDE_BASE])
	paths.append("difficulty.default")
	paths.append("difficulty.order")
	for level_id in DIFFICULTY_IDS:
		for field in DIFFICULTY_FIELDS:
			paths.append("difficulty.levels.%s.%s" % [level_id, field])
	return paths


func land(id: String) -> LandStats:
	return lands[id]


func fog_hidden_color() -> Color:
	return Color(fog_hidden[0], fog_hidden[1], fog_hidden[2], fog_hidden[3])


func fog_dim_color() -> Color:
	return Color(fog_dim[0], fog_dim[1], fog_dim[2], fog_dim[3])


func _check_spells() -> void:
	for spell_id in SPELL_IDS:
		var stats := spells[spell_id] as SpellStats
		if stats.spell_name.is_empty():
			_fail("game_config.json spells.%s.name is empty" % spell_id)
			_abort()
			return
		if stats.shape != "radius" and stats.shape != "line":
			_fail("game_config.json spells.%s.shape must be radius or line" % spell_id)
			_abort()
			return
		if not lands.has(stats.land):
			_fail("game_config.json spells.%s.land is unknown" % spell_id)
			_abort()
			return


func _check_players() -> void:
	if human_index < 0 or human_index >= player_count:
		_fail("game_config.json players.human_index out of range")
		_abort()
		return
	if starting_units.is_empty():
		_fail("game_config.json players.starting_units is empty")
		_abort()
		return
	for unit_id in starting_units:
		if UNIT_IDS.find(unit_id) < 0:
			_fail("game_config.json unknown starting unit: %s" % unit_id)
			_abort()
			return
	if player_colors.size() != player_count:
		_fail("game_config.json players.colors must list one color per player")
		_abort()
		return
	for color in player_colors:
		if color.length() != 7 or not color.begins_with("#"):
			_fail("game_config.json players.colors entries are #RRGGBB")
			_abort()
			return
	if city_names.size() != player_count:
		_fail("game_config.json players.city_names must list one name list per player")
		_abort()
		return
	for row in city_names:
		if not (row is PackedStringArray) or (row as PackedStringArray).is_empty():
			_fail("game_config.json players.city_names entries are non-empty string lists")
			_abort()
			return
	if start_attempts < 1 or generation_attempts < 1:
		_fail("game_config.json map generation attempts must be at least 1")
		_abort()


func spell(id: String) -> SpellStats:
	return spells[id]


func ability(id: String) -> AbilityStats:
	return abilities[id]


func unit(id: String) -> UnitStats:
	return units[id]


func has_difficulty(level_id: String) -> bool:
	return difficulty_labels.has(level_id)


func difficulty_label(level_id: String) -> String:
	return str(difficulty_labels.get(level_id, ""))


## Extra unit ids for one side of a level. `human` selects the human list.
func extra_units_for(level_id: String, human: bool) -> PackedStringArray:
	var table: Dictionary = difficulty_human_units if human else difficulty_rival_units
	if not table.has(level_id):
		return PackedStringArray()
	return table[level_id]


## Grant sentence. The empty list and the human clause are D1 in docs/agreed_defaults.md.
## The rival clause matches the spec example: "Each rival starts with 1 extra settler and 1 extra warrior."
func difficulty_grant(level_id: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var rival := _extra_phrase(extra_units_for(level_id, false))
	var human := _extra_phrase(extra_units_for(level_id, true))
	if not rival.is_empty():
		parts.append("Each rival starts with %s." % rival)
	if not human.is_empty():
		parts.append("You start with %s." % human)
	if parts.is_empty():
		return "No extra starting units."
	return " ".join(parts)


## Main-menu line for the highlighted level. The first letter of the grant is lowercase.
func difficulty_select_line(level_id: String) -> String:
	var grant := difficulty_grant(level_id)
	if grant.is_empty():
		return difficulty_label(level_id)
	var body := grant.substr(0, 1).to_lower() + grant.substr(1)
	return "%s: %s" % [difficulty_label(level_id), body]


## Esc menu and the end screens.
func difficulty_status_line(level_id: String) -> String:
	return "Difficulty: %s. %s" % [difficulty_label(level_id), difficulty_grant(level_id)]


func _extra_phrase(units: PackedStringArray) -> String:
	var order := PackedStringArray()
	var counts := {}
	for unit_id in units:
		if not counts.has(unit_id):
			order.append(unit_id)
			counts[unit_id] = 0
		counts[unit_id] = int(counts[unit_id]) + 1
	if order.is_empty():
		return ""
	var parts := PackedStringArray()
	for unit_id in order:
		var count := int(counts[unit_id])
		var word := unit_id
		if count != 1:
			word += "s"
		parts.append("%d extra %s" % [count, word])
	if parts.size() == 1:
		return parts[0]
	if parts.size() == 2:
		return "%s and %s" % [parts[0], parts[1]]
	var head := parts[0]
	for index in range(1, parts.size() - 1):
		head += ", " + parts[index]
	return "%s, and %s" % [head, parts[parts.size() - 1]]


func _difficulty_dict() -> Dictionary:
	var levels := {}
	for level_id in difficulty_order:
		levels[level_id] = {
			"label": str(difficulty_labels[level_id]),
			"rival_extra_units": _plain_strings(difficulty_rival_units[level_id]),
			"human_extra_units": _plain_strings(difficulty_human_units[level_id]),
		}
	return {
		"default": difficulty_default,
		"order": _plain_strings(difficulty_order),
		"levels": levels,
	}


## The profile's attitude_base. The human, and an index with no profile, are 0.
func ai_attitude_base(player_index: int) -> int:
	var profile_name := ai_profile_name(player_index)
	if profile_name.is_empty() or not ai_profiles.has(profile_name):
		return 0
	var weights: Dictionary = ai_profiles[profile_name]
	return int(weights.get(AI_ATTITUDE_BASE, 0))


## Empty for the human and for an index that is not a rival slot.
func ai_profile_name(player_index: int) -> String:
	var slot := _rival_profile_slot(player_index)
	if slot < 0 or slot >= ai_rival_profiles.size():
		return ""
	return ai_rival_profiles[slot]


## Base ai weight times that rival's profile multiplier.
## Score weights use roundi. military_target stays at least 1.
## A key the profile does not list, and the human, keep the base value.
func ai_effective(player_index: int, key: String) -> int:
	var base := _ai_base(key)
	var multiplier := 1.0
	var profile_name := ai_profile_name(player_index)
	if not profile_name.is_empty() and ai_profiles.has(profile_name):
		var weights: Dictionary = ai_profiles[profile_name]
		if weights.has(key):
			multiplier = float(weights[key])
	var scaled := float(base) * multiplier
	if key == "military_target":
		return maxi(1, roundi(scaled))
	return roundi(scaled)


func _rival_profile_slot(player_index: int) -> int:
	if player_index < 0 or player_index >= player_count or player_index == human_index:
		return -1
	var slot := 0
	for index in player_index:
		if index != human_index:
			slot += 1
	return slot


func _ai_base(key: String) -> int:
	match key:
		"weight_found":
			return ai_weight_found
		"weight_capture":
			return ai_weight_capture
		"weight_improve":
			return ai_weight_improve
		"weight_worsen":
			return ai_weight_worsen
		"weight_explore":
			return ai_weight_explore
		"military_target":
			return ai_military_target
		_:
			return 0


func _profile_dict() -> Dictionary:
	var out := {}
	for profile_id in AI_PROFILE_IDS:
		if ai_profiles.has(profile_id):
			out[profile_id] = _one_profile(ai_profiles[profile_id])
	for key in ai_profiles.keys():
		var profile_id := str(key)
		if out.has(profile_id):
			continue
		out[profile_id] = _one_profile(ai_profiles[key])
	return out


func _one_profile(weights: Dictionary) -> Dictionary:
	var out := {}
	for field in AI_PROFILE_FIELDS:
		out[field] = weights[field]
	out[AI_ATTITUDE_BASE] = int(weights[AI_ATTITUDE_BASE])
	return out


## Length, unknown names, and a profile that omits a multiplier.
## Missing shipped keys are reported by missing_paths first.
static func profile_errors(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.has("ai") or not (data["ai"] is Dictionary):
		return errors
	var ai: Dictionary = data["ai"]
	if not ai.has("profiles") or not (ai["profiles"] is Dictionary):
		return errors
	if not ai.has("rival_profiles"):
		return errors
	var profiles: Dictionary = ai["profiles"]
	for profile_name in profiles.keys():
		var body: Variant = profiles[profile_name]
		if not (body is Dictionary):
			errors.append("game_config.json ai.profiles.%s is not an object" % str(profile_name))
			continue
		var row: Dictionary = body
		for field in AI_PROFILE_FIELDS:
			if not row.has(field):
				errors.append("game_config.json missing key: ai.profiles.%s.%s" % [str(profile_name), field])
		if not row.has(AI_ATTITUDE_BASE):
			errors.append("game_config.json missing key: ai.profiles.%s.%s" % [str(profile_name), AI_ATTITUDE_BASE])
	if not (ai["rival_profiles"] is Array):
		errors.append("game_config.json ai.rival_profiles must list one profile per non-human player")
		return errors
	var names: Array = ai["rival_profiles"]
	var expected := -1
	if data.has("players") and data["players"] is Dictionary:
		var players: Dictionary = data["players"]
		var count := _whole_number(players.get("count", null))
		var human := _whole_number(players.get("human", null))
		if count >= 0 and human >= 0:
			expected = count - human
	if expected >= 0 and names.size() != expected:
		errors.append("game_config.json ai.rival_profiles must list one profile per non-human player")
	for item in names:
		if not (item is String) or str(item).is_empty() or not profiles.has(item):
			errors.append("game_config.json ai.rival_profiles names an unknown profile: %s" % str(item))
	return errors


## Hostile, then wary, then friendly. Missing keys are reported by missing_paths.
## A non-number is left to the typed read, which already rejects it.
static func attitude_errors(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.has("ai") or not (data["ai"] is Dictionary):
		return errors
	var ai: Dictionary = data["ai"]
	var keys: PackedStringArray = ["attitude_hostile_max", "attitude_wary_max", "attitude_friendly_min"]
	var numbers: Array[int] = []
	for key in keys:
		if not ai.has(key):
			return errors
		var value: Variant = ai[key]
		if value is int:
			numbers.append(int(value))
		elif value is float and is_equal_approx(float(value), round(float(value))):
			numbers.append(int(round(float(value))))
		else:
			return errors
	if not (numbers[0] < numbers[1] and numbers[1] < numbers[2]):
		errors.append("game_config.json ai.attitude thresholds must increase: hostile, wary, friendly")
	return errors


## Unknown default, a bad order list, a level missing a field, an empty label,
## or a unit id that is not in the unit table. Missing shipped keys are reported
## by missing_paths first.
static func difficulty_errors(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.has("difficulty") or not (data["difficulty"] is Dictionary):
		return errors
	var block: Dictionary = data["difficulty"]
	if not block.has("levels") or not (block["levels"] is Dictionary):
		return errors
	var levels: Dictionary = block["levels"]
	var known := {}
	for unit_id in UNIT_IDS:
		known[unit_id] = true
	for key in levels.keys():
		var level_id := str(key)
		var body: Variant = levels[key]
		var prefix := "difficulty.levels.%s" % level_id
		if not (body is Dictionary):
			errors.append("game_config.json %s is not an object" % prefix)
			continue
		var row: Dictionary = body
		if not row.has("label"):
			errors.append("game_config.json missing key: %s.label" % prefix)
		elif not (row["label"] is String) or str(row["label"]).is_empty():
			errors.append("game_config.json %s.label is empty" % prefix)
		for field in ["rival_extra_units", "human_extra_units"]:
			if not row.has(field):
				errors.append("game_config.json missing key: %s.%s" % [prefix, field])
				continue
			var listed: Variant = row[field]
			if not (listed is Array):
				errors.append("game_config.json %s.%s expected string array" % [prefix, field])
				continue
			for item in listed:
				if not (item is String) or not known.has(str(item)):
					errors.append("game_config.json %s.%s names an unknown unit: %s" % [prefix, field, str(item)])
	if block.has("order"):
		if not (block["order"] is Array):
			errors.append("game_config.json difficulty.order must list exactly the defined levels")
		else:
			var order: Array = block["order"]
			var seen := {}
			if order.size() != levels.size():
				errors.append("game_config.json difficulty.order must list exactly the defined levels")
			for item in order:
				if not (item is String) or str(item).is_empty() or not levels.has(item):
					errors.append("game_config.json difficulty.order names an unknown level: %s" % str(item))
					continue
				var level_id := str(item)
				if seen.has(level_id):
					errors.append("game_config.json difficulty.order lists %s more than once" % level_id)
				seen[level_id] = true
			for key in levels.keys():
				if not seen.has(str(key)):
					errors.append("game_config.json difficulty.order is missing level: %s" % str(key))
	if block.has("default"):
		var named := str(block["default"])
		if not (block["default"] is String) or not levels.has(block["default"]):
			errors.append("game_config.json difficulty.default is not a level: %s" % named)
	return errors


static func _whole_number(value: Variant) -> int:
	if value is int:
		return value
	if value is float and is_equal_approx(float(value), round(float(value))):
		return int(round(float(value)))
	return -1


## Loud problems that are not a missing shipped key: unknown effect, target, or
## area, a damage ability missing its effect fields, a move ability missing
## ap_bonus or movement_only, or a unit ability id that is not in the table.
## Damage abilities require deals_counter and push_distance.
## from_dict push_errors and quits on a non-empty result.
static func ability_errors(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.has("abilities") or not (data["abilities"] is Dictionary):
		errors.append("game_config.json abilities is not an object")
		return errors
	var table: Dictionary = data["abilities"]
	for key in table.keys():
		var ability_id := str(key)
		var prefix := "abilities." + ability_id
		var entry: Variant = table[key]
		if not (entry is Dictionary):
			errors.append("game_config.json %s is not an object" % prefix)
			continue
		var body: Dictionary = entry
		for field in ["name", "target", "range", "area", "ap_cost", "cooldown", "effect"]:
			if not body.has(field):
				errors.append("game_config.json missing key: %s.%s" % [prefix, field])
		if body.has("name") and body["name"] is String and str(body["name"]).is_empty():
			errors.append("game_config.json %s.name is empty" % prefix)
		var effect := ""
		if body.has("effect"):
			if body["effect"] is String and ABILITY_EFFECTS.has(str(body["effect"])):
				effect = str(body["effect"])
			else:
				errors.append("game_config.json %s.effect is unknown" % prefix)
		if body.has("target") and not (body["target"] is String and ABILITY_TARGETS.has(str(body["target"]))):
			errors.append("game_config.json %s.target is unknown" % prefix)
		var area := ""
		if body.has("area"):
			if body["area"] is String and ABILITY_AREAS.has(str(body["area"])):
				area = str(body["area"])
			else:
				errors.append("game_config.json %s.area is unknown" % prefix)
		if area == "radius":
			if not body.has("radius"):
				errors.append("game_config.json missing key: %s.radius" % prefix)
			else:
				var radius_value: Variant = body["radius"]
				var radius_whole := radius_value is int or (radius_value is float and is_equal_approx(float(radius_value), round(float(radius_value))))
				if not radius_whole:
					errors.append("game_config.json %s.radius expected int" % prefix)
				elif int(round(float(radius_value))) < 0:
					errors.append("game_config.json %s.radius must be at least 0" % prefix)
		if effect == "damage":
			if not body.has("damage_multiplier"):
				errors.append("game_config.json missing key: %s.damage_multiplier" % prefix)
			elif not (body["damage_multiplier"] is float or body["damage_multiplier"] is int):
				errors.append("game_config.json %s.damage_multiplier expected float" % prefix)
			if not body.has("melee"):
				errors.append("game_config.json missing key: %s.melee" % prefix)
			elif not (body["melee"] is bool):
				errors.append("game_config.json %s.melee expected bool" % prefix)
			if not body.has("deals_counter"):
				errors.append("game_config.json missing key: %s.deals_counter" % prefix)
			elif not (body["deals_counter"] is bool):
				errors.append("game_config.json %s.deals_counter expected bool" % prefix)
			if not body.has("push_distance"):
				errors.append("game_config.json missing key: %s.push_distance" % prefix)
			else:
				var distance: Variant = body["push_distance"]
				var whole := distance is int or (distance is float and is_equal_approx(float(distance), round(float(distance))))
				if not whole:
					errors.append("game_config.json %s.push_distance expected int" % prefix)
		if effect == "move":
			if not body.has("ap_bonus"):
				errors.append("game_config.json missing key: %s.ap_bonus" % prefix)
			else:
				var bonus: Variant = body["ap_bonus"]
				var bonus_whole := bonus is int or (bonus is float and is_equal_approx(float(bonus), round(float(bonus))))
				if not bonus_whole:
					errors.append("game_config.json %s.ap_bonus expected int" % prefix)
			if not body.has("movement_only"):
				errors.append("game_config.json missing key: %s.movement_only" % prefix)
			elif not (body["movement_only"] is bool):
				errors.append("game_config.json %s.movement_only expected bool" % prefix)
		for field in ["range", "ap_cost", "cooldown"]:
			if not body.has(field):
				continue
			var number: Variant = body[field]
			var whole := number is int or (number is float and is_equal_approx(float(number), round(float(number))))
			if not whole:
				errors.append("game_config.json %s.%s expected int" % [prefix, field])
	if not data.has("units") or not (data["units"] is Dictionary):
		return errors
	var unit_table: Dictionary = data["units"]
	for unit_id in UNIT_IDS:
		if not unit_table.has(unit_id) or not (unit_table[unit_id] is Dictionary):
			continue
		var stats: Dictionary = unit_table[unit_id]
		if not stats.has("abilities"):
			continue
		var listed: Variant = stats["abilities"]
		if not (listed is Array):
			errors.append("game_config.json units.%s.abilities expected string array" % unit_id)
			continue
		for item in listed:
			if not (item is String):
				errors.append("game_config.json units.%s.abilities expected string array" % unit_id)
				break
			if not table.has(item):
				errors.append("game_config.json units.%s.abilities lists unknown id: %s" % [unit_id, str(item)])
	return errors


func to_dict() -> Dictionary:
	var mix := {}
	for land_id in ["plains", "water", "forest", "hills", "volcanic"]:
		mix[land_id] = land_mix[land_id]
	var land_out := {}
	for land_id in LAND_IDS:
		land_out[land_id] = (lands[land_id] as LandStats).to_dict()
	var spell_out := {
		"max_casts_base": max_casts_base,
		"max_casts_cities_per_step": max_casts_cities_per_step,
		"max_casts_limit": max_casts_limit,
		"range_from": spell_range_from,
		"line_length": line_length,
		"only_target_must_be_in_range": only_target_must_be_in_range,
		"drop_off_map": drop_off_map,
		"spells_require_revealed_target": spells_require_revealed_target,
		"spells_change_tile_ownership": spells_change_tile_ownership,
		"skip_water_if_land_unit_present": skip_water_if_land_unit_present,
		"cooldown_uses_caster_turns": cooldown_uses_caster_turns,
	}
	for spell_id in SPELL_IDS:
		spell_out[spell_id] = (spells[spell_id] as SpellStats).to_dict()
	var ability_out := {}
	for ability_id in abilities.keys():
		ability_out[ability_id] = (abilities[ability_id] as AbilityStats).to_dict()
	var unit_out := {
		"one_unit_per_tile": one_unit_per_tile,
		"capture_lone_settler": capture_lone_settler,
		"spawn_on_city_center": spawn_on_city_center,
		"spawn_nearest_free_if_blocked": spawn_nearest_free_if_blocked,
		"heal": unit_heal,
		"heal_only_if_idle": heal_only_if_idle,
		"skip_enabled": skip_enabled,
		"fortify_enabled": fortify_enabled,
		"fortify_defense_bonus": fortify_defense_bonus,
		"end_turn_warns_if_unordered": end_turn_warns_if_unordered,
	}
	for unit_id in UNIT_IDS:
		unit_out[unit_id] = (units[unit_id] as UnitStats).to_dict()
	var order: Array = []
	for item in tie_order:
		order.append(item)
	return {
		"turn_limit": turn_limit,
		"players": {
			"count": player_count,
			"human": human_count,
			"ai": ai_count,
			"human_index": human_index,
			"starting_mana": starting_mana,
			"starting_units": _plain_strings(starting_units),
			"colors": _plain_strings(player_colors),
			"city_names": _name_lists(city_names),
		},
		"map": {
			"width": map_width,
			"height": map_height,
			"seed": map_seed,
			"start_min_distance": start_min_distance,
			"start_quality_radius": start_quality_radius,
			"start_quality_min": start_quality_min,
			"start_attempts": start_attempts,
			"generation_attempts": generation_attempts,
			"land_mix": mix,
		},
		"land": land_out,
		"city": {
			"center_food": city_center_food,
			"center_production": city_center_production,
			"mana_base": city_mana_base,
			"mana_per_population_divisor": city_mana_per_population_divisor,
			"growth_base": growth_base,
			"growth_per_population": growth_per_population,
			"food_per_population": food_per_population,
			"border_start_radius": border_start_radius,
			"border_turns_per_growth": border_turns_per_growth,
			"border_max_radius": border_max_radius,
			"min_distance": city_min_distance,
			"hp": city_hp,
			"defense": city_defense,
			"heal": city_heal,
			"capture_population_loss": capture_population_loss,
			"capture_population_min": capture_population_min,
			"capture_hp_fraction": capture_hp_fraction,
			"center_never_terraformed": city_center_never_terraformed,
			"heals_if_not_attacked": city_heals_if_not_attacked,
		},
		"buildings": {
			"buildings_on_worked_tiles": buildings_on_worked_tiles,
			"one_per_tile": one_building_per_tile,
			"not_on_city_center": buildings_not_on_city_center,
			"water_destroys_building": water_destroys_building,
			"granary_food": granary_food,
			"mana_well_mana": mana_well_mana,
			"lumber_mill_production_per_adjacent_forest": lumber_mill_production_per_adjacent_forest,
			"costs": {
				"granary": granary_cost,
				"mana_well": mana_well_cost,
				"lumber_mill": lumber_mill_cost,
			},
		},
		"spells": spell_out,
		"abilities": ability_out,
		"units": unit_out,
		"combat": {
			"base_damage": combat_base_damage,
			"strength_exponent_base": strength_exponent_base,
			"min_damage": min_damage,
			"max_damage": max_damage,
			"hp_reduces_strength": hp_reduces_strength,
			"counter_uses_defender_strength": counter_uses_defender_strength,
			"hills_defense_multiplier": hills_defense_multiplier,
			"ranged_takes_no_counter": ranged_takes_no_counter,
			"melee_captures_city": melee_captures_city,
			"archers_can_zero_city_hp": archers_can_zero_city_hp,
		},
		"fog": {
			"unit_vision": unit_vision,
			"city_vision_beyond_border": city_vision_beyond_border,
			"ai_obeys_fog": ai_obeys_fog,
			"hidden_color": _plain_numbers(fog_hidden),
			"dim_color": _plain_numbers(fog_dim),
		},
		"movement": {
			"allow_enter_over_budget_if_mp_left": allow_enter_over_budget_if_mp_left,
		},
		"growth": {
			"shortfall_drains_bar": shortfall_drains_bar,
			"starve_population_loss": starve_population_loss,
			"starve_population_min": starve_population_min,
			"settler_population_taken_when_finished": settler_population_taken_when_finished,
		},
		"volcanic": {
			"damage": volcanic_damage,
			"flat": volcanic_flat,
			"can_kill": volcanic_can_kill,
			"timing": volcanic_timing,
		},
		"score": {
			"per_tile": score_per_tile,
			"per_city": score_per_city,
			"per_population": score_per_population,
		},
		"ties": {"order": order},
		"borders": {
			"can_claim_water": borders_can_claim_water,
			"can_claim_owned_tiles": can_claim_owned_tiles,
		},
		"camera": {
			"min_zoom": camera_min_zoom,
			"max_zoom": camera_max_zoom,
			"zoom_step": camera_zoom_step,
			"pan_margin": camera_pan_margin,
			"key_pan_speed": camera_key_pan_speed,
			"default_zoom": camera_default_zoom,
			"auto_advance_delay_sec": camera_auto_advance_delay_sec,
			"pan_sec": camera_pan_sec,
			"event_focus_linger_sec": camera_event_focus_linger_sec,
			"event_focus_pan_sec": camera_event_focus_pan_sec,
		},
		"ai": {
			"enabled": ai_enabled,
			"military_target": ai_military_target,
			"explore_radius": ai_explore_radius,
			"found_radius": ai_found_radius,
			"max_unit_steps": ai_max_unit_steps,
			"settle_threat": ai_settle_threat,
			"weight_damage": ai_weight_damage,
			"weight_kill": ai_weight_kill,
			"weight_city_damage": ai_weight_city_damage,
			"weight_counter": ai_weight_counter,
			"weight_open_push": ai_weight_open_push,
			"weight_capture": ai_weight_capture,
			"weight_found": ai_weight_found,
			"weight_closer": ai_weight_closer,
			"weight_explore": ai_weight_explore,
			"weight_sprint": ai_weight_sprint,
			"weight_improve": ai_weight_improve,
			"weight_worsen": ai_weight_worsen,
			"weight_volcanic": ai_weight_volcanic,
			"improve_lands": _plain_strings(ai_improve_lands),
			"worsen_lands": _plain_strings(ai_worsen_lands),
			"min_spell_score": ai_min_spell_score,
			"goal_min_turns": ai_goal_min_turns,
			"goal_step_bonus": ai_goal_step_bonus,
			"goal_defend_threat_radius": ai_goal_defend_threat_radius,
			"goal_score_expand": ai_goal_score_expand,
			"goal_score_attack_city": ai_goal_score_attack_city,
			"goal_score_hunt_army": ai_goal_score_hunt_army,
			"goal_score_defend": ai_goal_score_defend,
			"goal_score_explore": ai_goal_score_explore,
			"threat_enabled": ai_threat_enabled,
			"threat_danger_pct": ai_threat_danger_pct,
			"threat_move_penalty": ai_threat_move_penalty,
			"threat_target_hex_penalty": ai_threat_target_hex_penalty,
			"focus_wounded_weight": ai_focus_wounded_weight,
			"focus_tile_bonus": ai_focus_tile_bonus,
			"focus_tile_min_missing_pct": ai_focus_tile_min_missing_pct,
			"attitude_enabled": ai_attitude_enabled,
			"attitude_clamp": ai_attitude_clamp,
			"attitude_hostile_max": ai_attitude_hostile_max,
			"attitude_wary_max": ai_attitude_wary_max,
			"attitude_friendly_min": ai_attitude_friendly_min,
			"attitude_targeting_city": ai_attitude_targeting_city,
			"attitude_targeting_army": ai_attitude_targeting_army,
			"attitude_near_hexes": ai_attitude_near_hexes,
			"attitude_near_penalty": ai_attitude_near_penalty,
			"attitude_ahead_pct": ai_attitude_ahead_pct,
			"attitude_ahead_penalty": ai_attitude_ahead_penalty,
			"attitude_grievance_hit": ai_attitude_grievance_hit,
			"attitude_grievance_kill": ai_attitude_grievance_kill,
			"attitude_grievance_city_hit": ai_attitude_grievance_city_hit,
			"attitude_grievance_city_capture": ai_attitude_grievance_city_capture,
			"attitude_grievance_cap": ai_attitude_grievance_cap,
			"attitude_grievance_decay": ai_attitude_grievance_decay,
			"profiles": _profile_dict(),
			"rival_profiles": _plain_strings(ai_rival_profiles),
		},
		"difficulty": _difficulty_dict(),
		"log": {
			"enabled": log_enabled,
			"directory": log_directory,
		},
	}


func _read(data: Dictionary) -> void:
	turn_limit = _int(data, "turn_limit")
	player_count = _int(data, "players.count")
	human_count = _int(data, "players.human")
	ai_count = _int(data, "players.ai")
	human_index = _int(data, "players.human_index")
	starting_mana = _int(data, "players.starting_mana")
	starting_units = _strings(data, "players.starting_units")
	player_colors = _strings(data, "players.colors")
	city_names = _string_matrix(data, "players.city_names")
	map_width = _int(data, "map.width")
	map_height = _int(data, "map.height")
	map_seed = _int(data, "map.seed")
	start_min_distance = _int(data, "map.start_min_distance")
	start_quality_radius = _int(data, "map.start_quality_radius")
	start_quality_min = _int(data, "map.start_quality_min")
	start_attempts = _int(data, "map.start_attempts")
	generation_attempts = _int(data, "map.generation_attempts")
	land_mix = {}
	for land_id in ["plains", "water", "forest", "hills", "volcanic"]:
		land_mix[land_id] = _float(data, "map.land_mix." + land_id)
	lands = {}
	for land_id in LAND_IDS:
		var stats := LandStats.new()
		var prefix := "land." + land_id
		stats.food = _int(data, prefix + ".food")
		stats.production = _int(data, prefix + ".production")
		stats.move_cost = _int(data, prefix + ".move_cost")
		stats.defense = _float(data, prefix + ".defense")
		stats.passable = _bool(data, prefix + ".passable")
		stats.hazard_damage = _int(data, prefix + ".hazard_damage")
		lands[land_id] = stats
	city_center_food = _int(data, "city.center_food")
	city_center_production = _int(data, "city.center_production")
	city_mana_base = _int(data, "city.mana_base")
	city_mana_per_population_divisor = _int(data, "city.mana_per_population_divisor")
	growth_base = _int(data, "city.growth_base")
	growth_per_population = _int(data, "city.growth_per_population")
	food_per_population = _int(data, "city.food_per_population")
	border_start_radius = _int(data, "city.border_start_radius")
	border_turns_per_growth = _int(data, "city.border_turns_per_growth")
	border_max_radius = _int(data, "city.border_max_radius")
	city_min_distance = _int(data, "city.min_distance")
	city_hp = _int(data, "city.hp")
	city_defense = _int(data, "city.defense")
	city_heal = _int(data, "city.heal")
	capture_population_loss = _int(data, "city.capture_population_loss")
	capture_population_min = _int(data, "city.capture_population_min")
	capture_hp_fraction = _float(data, "city.capture_hp_fraction")
	city_center_never_terraformed = _bool(data, "city.center_never_terraformed")
	city_heals_if_not_attacked = _bool(data, "city.heals_if_not_attacked")
	buildings_on_worked_tiles = _bool(data, "buildings.buildings_on_worked_tiles")
	one_building_per_tile = _bool(data, "buildings.one_per_tile")
	buildings_not_on_city_center = _bool(data, "buildings.not_on_city_center")
	water_destroys_building = _bool(data, "buildings.water_destroys_building")
	granary_food = _int(data, "buildings.granary_food")
	mana_well_mana = _int(data, "buildings.mana_well_mana")
	lumber_mill_production_per_adjacent_forest = _int(data, "buildings.lumber_mill_production_per_adjacent_forest")
	granary_cost = _int(data, "buildings.costs.granary")
	mana_well_cost = _int(data, "buildings.costs.mana_well")
	lumber_mill_cost = _int(data, "buildings.costs.lumber_mill")
	max_casts_base = _int(data, "spells.max_casts_base")
	max_casts_cities_per_step = _int(data, "spells.max_casts_cities_per_step")
	max_casts_limit = _int(data, "spells.max_casts_limit")
	spell_range_from = _string(data, "spells.range_from")
	line_length = _int(data, "spells.line_length")
	only_target_must_be_in_range = _bool(data, "spells.only_target_must_be_in_range")
	drop_off_map = _bool(data, "spells.drop_off_map")
	spells_require_revealed_target = _bool(data, "spells.spells_require_revealed_target")
	spells_change_tile_ownership = _bool(data, "spells.spells_change_tile_ownership")
	skip_water_if_land_unit_present = _bool(data, "spells.skip_water_if_land_unit_present")
	cooldown_uses_caster_turns = _bool(data, "spells.cooldown_uses_caster_turns")
	spells = {}
	for spell_id in SPELL_IDS:
		var spell_stats := SpellStats.new()
		var prefix := "spells." + spell_id
		spell_stats.spell_name = _string(data, prefix + ".name")
		spell_stats.shape = _string(data, prefix + ".shape")
		spell_stats.radius = _int(data, prefix + ".radius")
		spell_stats.length = _int(data, prefix + ".length")
		spell_stats.mana = _int(data, prefix + ".mana")
		spell_stats.range = _int(data, prefix + ".range")
		spell_stats.cooldown = _int(data, prefix + ".cooldown")
		spell_stats.land = _string(data, prefix + ".land")
		spells[spell_id] = spell_stats
	_check_spells()
	var problems := ability_errors(data)
	for problem in problems:
		_fail(problem)
	if not problems.is_empty():
		_abort()
		return
	abilities = {}
	var ability_table: Dictionary = data["abilities"]
	for key in ability_table.keys():
		var ability_id := str(key)
		var ability_stats := AbilityStats.new()
		var ability_prefix := "abilities." + ability_id
		ability_stats.id = ability_id
		ability_stats.ability_name = _string(data, ability_prefix + ".name")
		ability_stats.target = _string(data, ability_prefix + ".target")
		ability_stats.range = _int(data, ability_prefix + ".range")
		ability_stats.area = _string(data, ability_prefix + ".area")
		ability_stats.radius = _int(data, ability_prefix + ".radius") if ability_stats.area == "radius" else 0
		ability_stats.ap_cost = _int(data, ability_prefix + ".ap_cost")
		ability_stats.cooldown = _int(data, ability_prefix + ".cooldown")
		ability_stats.effect = _string(data, ability_prefix + ".effect")
		if ability_stats.effect == "damage":
			ability_stats.damage_multiplier = _float(data, ability_prefix + ".damage_multiplier")
			ability_stats.melee = _bool(data, ability_prefix + ".melee")
			ability_stats.deals_counter = _bool(data, ability_prefix + ".deals_counter")
			ability_stats.push_distance = _int(data, ability_prefix + ".push_distance")
		else:
			ability_stats.damage_multiplier = 1.0
			ability_stats.melee = false
			ability_stats.deals_counter = false
			ability_stats.push_distance = 0
		if ability_stats.effect == "move":
			ability_stats.ap_bonus = _int(data, ability_prefix + ".ap_bonus")
			ability_stats.movement_only = _bool(data, ability_prefix + ".movement_only")
		else:
			ability_stats.ap_bonus = 0
			ability_stats.movement_only = false
		abilities[ability_id] = ability_stats
	one_unit_per_tile = _bool(data, "units.one_unit_per_tile")
	capture_lone_settler = _bool(data, "units.capture_lone_settler")
	spawn_on_city_center = _bool(data, "units.spawn_on_city_center")
	spawn_nearest_free_if_blocked = _bool(data, "units.spawn_nearest_free_if_blocked")
	unit_heal = _int(data, "units.heal")
	heal_only_if_idle = _bool(data, "units.heal_only_if_idle")
	skip_enabled = _bool(data, "units.skip_enabled")
	fortify_enabled = _bool(data, "units.fortify_enabled")
	fortify_defense_bonus = _float(data, "units.fortify_defense_bonus")
	end_turn_warns_if_unordered = _bool(data, "units.end_turn_warns_if_unordered")
	units = {}
	for unit_id in UNIT_IDS:
		var unit_stats := UnitStats.new()
		var prefix := "units." + unit_id
		unit_stats.hp = _int(data, prefix + ".hp")
		unit_stats.attack = _int(data, prefix + ".attack")
		unit_stats.defense = _int(data, prefix + ".defense")
		unit_stats.ap = _int(data, prefix + ".ap")
		unit_stats.cost = _int(data, prefix + ".cost")
		unit_stats.combatant = _bool(data, prefix + ".combatant")
		unit_stats.population_cost = _int(data, prefix + ".population_cost")
		unit_stats.min_city_size = _int(data, prefix + ".min_city_size")
		unit_stats.can_capture = _bool(data, prefix + ".can_capture")
		unit_stats.abilities = _strings(data, prefix + ".abilities")
		units[unit_id] = unit_stats
	combat_base_damage = _int(data, "combat.base_damage")
	strength_exponent_base = _float(data, "combat.strength_exponent_base")
	min_damage = _int(data, "combat.min_damage")
	max_damage = _int(data, "combat.max_damage")
	hp_reduces_strength = _bool(data, "combat.hp_reduces_strength")
	counter_uses_defender_strength = _bool(data, "combat.counter_uses_defender_strength")
	hills_defense_multiplier = _float(data, "combat.hills_defense_multiplier")
	ranged_takes_no_counter = _bool(data, "combat.ranged_takes_no_counter")
	melee_captures_city = _bool(data, "combat.melee_captures_city")
	archers_can_zero_city_hp = _bool(data, "combat.archers_can_zero_city_hp")
	unit_vision = _int(data, "fog.unit_vision")
	city_vision_beyond_border = _int(data, "fog.city_vision_beyond_border")
	ai_obeys_fog = _bool(data, "fog.ai_obeys_fog")
	fog_hidden = _floats(data, "fog.hidden_color", 4)
	fog_dim = _floats(data, "fog.dim_color", 4)
	_check_players()
	allow_enter_over_budget_if_mp_left = _bool(data, "movement.allow_enter_over_budget_if_mp_left")
	shortfall_drains_bar = _bool(data, "growth.shortfall_drains_bar")
	starve_population_loss = _int(data, "growth.starve_population_loss")
	starve_population_min = _int(data, "growth.starve_population_min")
	settler_population_taken_when_finished = _bool(data, "growth.settler_population_taken_when_finished")
	volcanic_damage = _int(data, "volcanic.damage")
	volcanic_flat = _bool(data, "volcanic.flat")
	volcanic_can_kill = _bool(data, "volcanic.can_kill")
	volcanic_timing = _string(data, "volcanic.timing")
	score_per_tile = _int(data, "score.per_tile")
	score_per_city = _int(data, "score.per_city")
	score_per_population = _int(data, "score.per_population")
	tie_order = _strings(data, "ties.order")
	borders_can_claim_water = _bool(data, "borders.can_claim_water")
	can_claim_owned_tiles = _bool(data, "borders.can_claim_owned_tiles")
	camera_min_zoom = _float(data, "camera.min_zoom")
	camera_max_zoom = _float(data, "camera.max_zoom")
	camera_zoom_step = _float(data, "camera.zoom_step")
	camera_pan_margin = _float(data, "camera.pan_margin")
	camera_key_pan_speed = _float(data, "camera.key_pan_speed")
	camera_default_zoom = _float(data, "camera.default_zoom")
	camera_auto_advance_delay_sec = _float(data, "camera.auto_advance_delay_sec")
	camera_pan_sec = _float(data, "camera.pan_sec")
	camera_event_focus_linger_sec = _float(data, "camera.event_focus_linger_sec")
	camera_event_focus_pan_sec = _float(data, "camera.event_focus_pan_sec")
	ai_enabled = _bool(data, "ai.enabled")
	ai_military_target = _int(data, "ai.military_target")
	ai_explore_radius = _int(data, "ai.explore_radius")
	ai_found_radius = _int(data, "ai.found_radius")
	ai_max_unit_steps = _int(data, "ai.max_unit_steps")
	ai_settle_threat = _int(data, "ai.settle_threat")
	ai_weight_damage = _int(data, "ai.weight_damage")
	ai_weight_kill = _int(data, "ai.weight_kill")
	ai_weight_city_damage = _int(data, "ai.weight_city_damage")
	ai_weight_counter = _int(data, "ai.weight_counter")
	ai_weight_open_push = _int(data, "ai.weight_open_push")
	ai_weight_capture = _int(data, "ai.weight_capture")
	ai_weight_found = _int(data, "ai.weight_found")
	ai_weight_closer = _int(data, "ai.weight_closer")
	ai_weight_explore = _int(data, "ai.weight_explore")
	ai_weight_sprint = _int(data, "ai.weight_sprint")
	ai_weight_improve = _int(data, "ai.weight_improve")
	ai_weight_worsen = _int(data, "ai.weight_worsen")
	ai_weight_volcanic = _int(data, "ai.weight_volcanic")
	ai_improve_lands = _strings(data, "ai.improve_lands")
	ai_worsen_lands = _strings(data, "ai.worsen_lands")
	ai_min_spell_score = _int(data, "ai.min_spell_score")
	ai_goal_min_turns = _int(data, "ai.goal_min_turns")
	ai_goal_step_bonus = _int(data, "ai.goal_step_bonus")
	ai_goal_defend_threat_radius = _int(data, "ai.goal_defend_threat_radius")
	ai_goal_score_expand = _int(data, "ai.goal_score_expand")
	ai_goal_score_attack_city = _int(data, "ai.goal_score_attack_city")
	ai_goal_score_hunt_army = _int(data, "ai.goal_score_hunt_army")
	ai_goal_score_defend = _int(data, "ai.goal_score_defend")
	ai_goal_score_explore = _int(data, "ai.goal_score_explore")
	ai_threat_enabled = _bool(data, "ai.threat_enabled")
	ai_threat_danger_pct = _int(data, "ai.threat_danger_pct")
	ai_threat_move_penalty = _int(data, "ai.threat_move_penalty")
	ai_threat_target_hex_penalty = _int(data, "ai.threat_target_hex_penalty")
	ai_focus_wounded_weight = _int(data, "ai.focus_wounded_weight")
	ai_focus_tile_bonus = _int(data, "ai.focus_tile_bonus")
	ai_focus_tile_min_missing_pct = _int(data, "ai.focus_tile_min_missing_pct")
	ai_attitude_enabled = _bool(data, "ai.attitude_enabled")
	ai_attitude_clamp = _int(data, "ai.attitude_clamp")
	ai_attitude_hostile_max = _int(data, "ai.attitude_hostile_max")
	ai_attitude_wary_max = _int(data, "ai.attitude_wary_max")
	ai_attitude_friendly_min = _int(data, "ai.attitude_friendly_min")
	ai_attitude_targeting_city = _int(data, "ai.attitude_targeting_city")
	ai_attitude_targeting_army = _int(data, "ai.attitude_targeting_army")
	ai_attitude_near_hexes = _int(data, "ai.attitude_near_hexes")
	ai_attitude_near_penalty = _int(data, "ai.attitude_near_penalty")
	ai_attitude_ahead_pct = _int(data, "ai.attitude_ahead_pct")
	ai_attitude_ahead_penalty = _int(data, "ai.attitude_ahead_penalty")
	ai_attitude_grievance_hit = _int(data, "ai.attitude_grievance_hit")
	ai_attitude_grievance_kill = _int(data, "ai.attitude_grievance_kill")
	ai_attitude_grievance_city_hit = _int(data, "ai.attitude_grievance_city_hit")
	ai_attitude_grievance_city_capture = _int(data, "ai.attitude_grievance_city_capture")
	ai_attitude_grievance_cap = _int(data, "ai.attitude_grievance_cap")
	ai_attitude_grievance_decay = _int(data, "ai.attitude_grievance_decay")
	ai_profiles = {}
	var profile_table: Dictionary = data["ai"]["profiles"]
	for key in profile_table.keys():
		var profile_name := str(key)
		var weights := {}
		for field in AI_PROFILE_FIELDS:
			weights[field] = _float(data, "ai.profiles.%s.%s" % [profile_name, field])
		weights[AI_ATTITUDE_BASE] = _int(data, "ai.profiles.%s.%s" % [profile_name, AI_ATTITUDE_BASE])
		ai_profiles[profile_name] = weights
	ai_rival_profiles = _strings(data, "ai.rival_profiles")
	difficulty_default = _string(data, "difficulty.default")
	difficulty_order = _strings(data, "difficulty.order")
	difficulty_labels = {}
	difficulty_rival_units = {}
	difficulty_human_units = {}
	for level_id in difficulty_order:
		var prefix := "difficulty.levels." + level_id
		difficulty_labels[level_id] = _string(data, prefix + ".label")
		difficulty_rival_units[level_id] = _strings(data, prefix + ".rival_extra_units")
		difficulty_human_units[level_id] = _strings(data, prefix + ".human_extra_units")
	log_enabled = _bool(data, "log.enabled")
	log_directory = _string(data, "log.directory")


static func _leaf_paths(data: Dictionary, prefix: String = "") -> Dictionary:
	var found := {}
	var keys: Array = data.keys()
	for key in keys:
		var path := str(key) if prefix.is_empty() else "%s.%s" % [prefix, str(key)]
		var value: Variant = data[key]
		if value is Dictionary:
			var nested := _leaf_paths(value, path)
			for nested_path in nested.keys():
				found[nested_path] = true
		else:
			found[path] = true
	return found


static func _at(data: Dictionary, path: String) -> Variant:
	var current: Variant = data
	for part in path.split("."):
		if not (current is Dictionary) or not (current as Dictionary).has(part):
			_fail("game_config.json missing key: %s" % path)
			_abort()
			return null
		current = (current as Dictionary)[part]
	return current


static func _int(data: Dictionary, path: String) -> int:
	var value: Variant = _at(data, path)
	if value is int:
		return value
	if value is float and is_equal_approx(float(value), round(float(value))):
		return int(round(float(value)))
	_bad_type(path, "int", value)
	return 0


static func _float(data: Dictionary, path: String) -> float:
	var value: Variant = _at(data, path)
	if value is float or value is int:
		return float(value)
	_bad_type(path, "float", value)
	return 0.0


static func _bool(data: Dictionary, path: String) -> bool:
	var value: Variant = _at(data, path)
	if value is bool:
		return value
	_bad_type(path, "bool", value)
	return false


static func _string(data: Dictionary, path: String) -> String:
	var value: Variant = _at(data, path)
	if value is String:
		return value
	_bad_type(path, "string", value)
	return ""


static func _floats(data: Dictionary, path: String, count: int) -> Array[float]:
	var value: Variant = _at(data, path)
	var out: Array[float] = []
	if not (value is Array) or (value as Array).size() != count:
		_bad_type(path, "array of %d numbers" % count, value)
		return out
	for item in value:
		if item is float or item is int:
			out.append(float(item))
		else:
			_bad_type(path, "array of %d numbers" % count, item)
			out.clear()
			return out
	return out


static func _name_lists(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		out.append(_plain_strings(row as PackedStringArray))
	return out


static func _string_matrix(data: Dictionary, path: String) -> Array:
	var value: Variant = _at(data, path)
	var out: Array = []
	if not (value is Array):
		_bad_type(path, "array of string arrays", value)
		return out
	for row in value:
		if not (row is Array):
			_bad_type(path, "array of string arrays", row)
			return []
		var names := PackedStringArray()
		for item in row:
			if not (item is String):
				_bad_type(path, "array of string arrays", item)
				return []
			names.append(item)
		out.append(names)
	return out


static func _plain_strings(values: PackedStringArray) -> Array:
	var out: Array = []
	for value in values:
		out.append(value)
	return out


static func _plain_numbers(values: Array[float]) -> Array:
	var out: Array = []
	for value in values:
		out.append(value)
	return out


static func _strings(data: Dictionary, path: String) -> PackedStringArray:
	var value: Variant = _at(data, path)
	var out := PackedStringArray()
	if not (value is Array):
		_bad_type(path, "string array", value)
		return out
	for item in value:
		if not (item is String):
			_bad_type(path, "string array", item)
			return PackedStringArray()
		out.append(item)
	return out


static func _bad_type(path: String, expected: String, value: Variant) -> void:
	_fail("game_config.json key %s expected %s, got %s" % [path, expected, type_string(typeof(value))])
	_abort()


static func _fail(message: String) -> void:
	push_error(message)


static func _abort() -> void:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		(loop as SceneTree).quit(1)
		return
	# --script SceneTree._init runs before the main loop is published, so quit
	# has to go through the process. A bad config must not keep running.
	OS.kill(OS.get_process_id())
