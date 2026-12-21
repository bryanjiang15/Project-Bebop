class_name GameSetup
extends RefCounted

## One new game: map, players, starting units, and the opening fog.
## map.seed 0 rolls a non-zero seed. The seed that built the map is printed
## as "map seed: N". Writing N back into map.seed replays that map and those starts.
## A failed placement retries with a derived seed, up to generation_attempts.

const REASON_SETTLER := "Select a settler"
const REASON_WATER := "Cannot found on water"
const REASON_OWNED := "Cannot found on another player's tile"
const REASON_DISTANCE := "Too close to another city"
const REASON_OFF_MAP := "Cannot found off the map"
const REASON_CITY := "Select a city"
const REASON_UNKNOWN := "Unknown item"
const REASON_CENTER := "Cannot build on the city center"
const REASON_BORDERS := "Not in city borders"
const REASON_OCCUPIED := "Tile already has a building"
const REASON_WATER_BUILD := "Cannot build on water"
const REASON_BUILD_OFF_MAP := "Cannot build off the map"
const REASON_SELECT_COMBAT := "Select a combat unit"
const REASON_AP := "Needs at least 1 AP"
const REASON_COOLDOWN := "On cooldown"
const REASON_NOT_YET := "Not available yet"
const REASON_UNKNOWN_ABILITY := "Unknown ability"
const REASON_OWN_UNIT := "Cannot attack your own unit"
const REASON_ATTACK_SETTLER := "Cannot attack a settler"
const REASON_RANGE := "Out of range"
const REASON_UNSEEN := "Cannot see that unit"
const REASON_OWN_CITY := "Cannot attack your own city"
const REASON_UNSEEN_CITY := "Cannot see that city"
const REASON_CITY_HELD := "A unit defends that city"
const REASON_OFF_TARGET := "Cannot target off the map"
const REASON_UNSEEN_TILE := "Cannot see that tile"
const REASON_NO_ENEMY := "No enemy in that area"
const REASON_MOVE_ONLY := "Can only move"
const ORDER_SKIP := "skip"
const ORDER_FORTIFY := "fortify"
const REASON_OVER := "The game is over"
const NO_CELL := Vector2i(-999999, -999999)
const FOCUS_ATTACK := "attack"
const FOCUS_SPELL := "spell"
const FOCUS_TERRAIN := "terrain"
## Kinds for `items_needing_orders` / `next_item_needing_orders`. Unit ids and
## city ids are separate counters; the kind keeps them apart.
const ORDERS_UNIT := "unit"
const ORDERS_CITY := "city"
const ATTITUDE_HOSTILE := "Hostile"
const ATTITUDE_WARY := "Wary"
const ATTITUDE_NEUTRAL := "Neutral"
const ATTITUDE_FRIENDLY := "Friendly"
const ATTITUDE_TEMPERAMENT := "temperament"
const ATTITUDE_TARGETING := "targeting"
const ATTITUDE_CLOSE := "close"
const ATTITUDE_GRIEVANCE := "grievance"
const ATTITUDE_AHEAD := "ahead"
const ATTITUDE_FOOTER := "Display only. It does not create peace."

var config: GameConfig
var seed_used: int
var turn: int = 1
var map: MapState
var players: Array[PlayerState] = []
var cities: Array[MapCity] = []
var fog: FogState
var human_index: int
var _owners: Dictionary = {}
var _city_tiles: Dictionary = {}
var _next_unit_id: int = 1
var _next_city_id: int = 1
var _moving: PlayerState.UnitState
## True only while pathfinding a move. Spawn still rejects a stacked tile.
var _entering_for_move: bool = false
## Set when conquest, elimination, or the turn limit ends the match.
var result: MatchResult
## JSONL writer for this game. Null until open_log. Inactive when logging is off.
var log: GameLog.Writer
## Shown on the spell bar until this player's turn ends, or until the cap changes again.
## Empty when the human's cap has not moved.
var spell_cap_notice: String = ""
## Turn number the notice belongs to. A change during rival resolution belongs to the next turn.
var _spell_notice_turn: int = -1
## True while play_rivals or end_turn is applying the turn, so a cap change is seen next turn.
var _resolving_turn: bool = false
## True after a player was just marked eliminated, until the outcome is judged.
var _eliminated_now: bool = false
## Damage the view may pan to. Combat does not read this. Drained by take_focus_notices.
var _focus_notices: Array[Dictionary] = []
## Terrain, town, and building cues for the arcade popups. Drained by take_art_events.
var _art_events: Array[Dictionary] = []
## Village sprite becomes the town sprite at this population. Not a config key.
const TOWN_POPULATION := 4
var _focus_batch: int = 0
var _focus_seq: int = 0
## Menu choice. Empty until the main menu sets it. Not written to disk.
## A new process starts empty, so the game opens on difficulty.default.
static var chosen_difficulty: String = ""
## Level this match started with. Changing the static does not rewrite it.
var difficulty_id: String = ""
## Extra unit types actually placed, one list per player index. Empty on Normal.
var extra_units: Array = []


static func start(cfg: GameConfig, difficulty_id: String = "") -> GameSetup:
	return start_with_seed(cfg, cfg.map_seed, difficulty_id)


static func start_with_seed(cfg: GameConfig, seed_value: int, difficulty_id: String = "") -> GameSetup:
	MatchResult.latest = null
	var level := _resolve_difficulty(cfg, difficulty_id)
	if level.is_empty():
		return null
	var base := seed_value
	if base == 0:
		base = _random_seed()
	var setup: GameSetup = null
	for attempt in cfg.generation_attempts:
		var candidate := _derived_seed(base, attempt)
		var map := MapGenerator.generate(cfg, candidate)
		var starts := _place_starts(cfg, map, candidate)
		if starts.size() != cfg.player_count:
			continue
		setup = _assemble(cfg, map, starts, candidate, level)
		break
	if setup == null:
		push_error("no fair starts after %d maps from seed %d" % [cfg.generation_attempts, base])
		return null
	print("map seed: %d" % setup.seed_used)
	setup.open_log()
	return setup


## Opens this game's log and writes the start line. A second call is ignored.
## Logging off, or a directory that cannot be created, leaves play running.
func open_log() -> void:
	if log != null:
		return
	log = GameLog.Writer.open(config, seed_used)
	if log == null or not log.active:
		return
	var roster: Array = []
	for player in players:
		roster.append({
			"index": player.index,
			"name": MatchResult.player_name(player.index, human_index),
			"color": player.color,
			"human": player.human,
			"profile": config.ai_profile_name(player.index),
			"extra_units": _placed_extra(player.index),
		})
	var width := 0
	var height := 0
	if map != null:
		width = map.width
		height = map.height
	log.append(GameLog.start_event(seed_used, width, height, config.turn_limit, roster, config.score_per_tile, config.score_per_city, config.score_per_population, difficulty_id, GameLog.timestamp()))


## An omitted id uses the menu static, then difficulty.default.
## An unknown id does not start a game.
static func _resolve_difficulty(cfg: GameConfig, difficulty_id: String) -> String:
	var level := difficulty_id
	if level.is_empty():
		level = chosen_difficulty
	if level.is_empty() and cfg != null:
		level = cfg.difficulty_default
	if cfg == null or not cfg.has_difficulty(level):
		push_error("unknown difficulty: %s" % level)
		return ""
	return level


func _placed_extra(player_index: int) -> Array:
	var listed: Array = []
	if player_index < 0 or player_index >= extra_units.size():
		return listed
	for unit_type in extra_units[player_index]:
		listed.append(str(unit_type))
	return listed


static func _assemble(cfg: GameConfig, map: MapState, starts: Array[Vector2i], seed_value: int, level: String) -> GameSetup:
	var setup := GameSetup.new()
	setup.config = cfg
	setup.seed_used = seed_value
	setup.turn = 1
	setup.map = map
	setup.human_index = cfg.human_index
	for index in cfg.player_count:
		var player := PlayerState.new()
		player.index = index
		player.human = index == cfg.human_index
		player.color = cfg.player_colors[index]
		player.mana = cfg.starting_mana
		setup.players.append(player)
	setup.fog = FogState.new()
	setup.fog.resize(map.width, map.height, cfg.player_count)
	setup.difficulty_id = level
	for index in cfg.player_count:
		setup.extra_units.append(PackedStringArray())
		var anchor := starts[index]
		for unit_type in cfg.starting_units:
			var cell := setup._open_start_cell(index, unit_type, anchor)
			if cell == NO_CELL or setup.spawn_unit(index, unit_type, cell) == null:
				push_error("starting %s could not be placed for player %d" % [unit_type, index])
				return null
	# Base units are already placed, so their ids and cells do not depend on the level.
	for index in cfg.player_count:
		var anchor := starts[index]
		var placed := PackedStringArray()
		for unit_type in cfg.extra_units_for(level, index == cfg.human_index):
			var cell := setup._open_start_cell(index, unit_type, anchor)
			if cell == NO_CELL or setup.spawn_unit(index, unit_type, cell) == null:
				push_warning("extra %s could not be placed for player %d" % [unit_type, index])
				continue
			placed.append(unit_type)
		setup.extra_units[index] = placed
	return setup


## Starting settlers and warriors are not placed on volcanic ground.
## A volcanic neighbor can still count toward start quality. Units trained
## later go through _can_spawn_at and may stand on a volcanic city center.
static func _start_land_ok(map: MapState, cell: Vector2i) -> bool:
	return map.land_at(cell) != "volcanic"


static func _place_starts(cfg: GameConfig, map: MapState, seed_value: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for row in map.height:
		for col in map.width:
			var cell := Vector2i(col, row)
			if map.passable_count(cell, cfg.start_quality_radius, cfg) >= cfg.start_quality_min:
				candidates.append(cell)
	if candidates.size() < cfg.player_count:
		return []
	for attempt in cfg.start_attempts:
		var order: Array[Vector2i] = candidates.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = _derived_seed(seed_value, attempt)
		_shuffle(order, rng)
		var picked: Array[Vector2i] = []
		for cell in order:
			# Volcanic stays in the shuffled list so a safe pick is unchanged.
			# A volcanic anchor is skipped for the next tile that is far enough.
			if not _start_land_ok(map, cell):
				continue
			var far_enough := true
			var axial := Hex.offset_to_axial(cell)
			for previous in picked:
				if Hex.distance(axial, Hex.offset_to_axial(previous)) < cfg.start_min_distance:
					far_enough = false
					break
			if not far_enough:
				continue
			picked.append(cell)
			if picked.size() == cfg.player_count:
				return picked
	return []


static func _shuffle(items: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := items[i]
		items[i] = items[j]
		items[j] = swap


## attempt 0 keeps the seed, so the printed seed replays without a second derivation.
static func _derived_seed(seed_value: int, attempt: int) -> int:
	if attempt == 0:
		return seed_value
	var mixed := (seed_value + attempt * 2654435761) & 0x7fffffff
	if mixed == 0:
		mixed = attempt
	return mixed


static func _random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var picked := rng.randi() & 0x7fffffff
	if picked == 0:
		picked = 1
	return picked


func human_settler_cell() -> Vector2i:
	for unit in players[human_index].units:
		if unit.unit_type == "settler":
			return unit.cell
	return players[human_index].units[0].cell


func unit_total() -> int:
	var count := 0
	for player in players:
		count += player.units.size()
	return count


## The only way to create a unit. `pos` is an odd-r offset cell, same as UnitState.cell.
func spawn_unit(player: int, type: String, pos: Vector2i) -> PlayerState.UnitState:
	if config == null or not config.units.has(type):
		return null
	if player < 0 or player >= players.size():
		return null
	if map == null or not map.is_passable(pos, config):
		return null
	var stats := config.unit(type)
	var unit := PlayerState.UnitState.new()
	unit.unit_type = type
	unit.cell = pos
	unit.owner = player
	unit.hp = stats.hp
	unit.max_hp = stats.hp
	unit.ap = stats.ap
	if not _can_enter(unit, pos):
		return null
	unit.id = _next_unit_id
	_next_unit_id += 1
	players[player].units.append(unit)
	_refresh_fog()
	return unit


func reachable_tiles(unit: PlayerState.UnitState) -> Dictionary:
	if unit == null:
		return {}
	return reachable_at(unit, unit.ap)


## Reachable offset cells if `unit` had `ap` action points. Does not change the unit.
func reachable_at(unit: PlayerState.UnitState, ap: int) -> Dictionary:
	if unit == null or ap <= 0 or config == null:
		return {}
	_moving = unit
	_entering_for_move = true
	var axial_tiles := Pathfinder.reachable(
		Hex.offset_to_axial(unit.cell),
		ap,
		map.width,
		map.height,
		Callable(self, "_enter_cost_axial"),
		Callable(self, "_blocked_axial"),
		config.allow_enter_over_budget_if_mp_left,
		Callable(self, "_ends_move_axial"),
	)
	_entering_for_move = false
	_moving = null
	var cells := {}
	for key in axial_tiles.keys():
		cells[Hex.axial_to_offset(key as Vector2i)] = axial_tiles[key]
	return cells


## Tiles a move ability would open after its ap_bonus. AP is unchanged.
## Empty when the ability is not a move effect or cannot be aimed.
func move_reach_preview(unit: PlayerState.UnitState, ability_id: String) -> Dictionary:
	if unit == null or config == null or not config.abilities.has(ability_id):
		return {}
	if not ability_block_reason(unit, ability_id).is_empty():
		return {}
	var ability := config.ability(ability_id)
	if ability.effect != "move":
		return {}
	return reachable_at(unit, unit.ap + ability.ap_bonus)


func move_unit(unit: PlayerState.UnitState, dest: Vector2i) -> bool:
	if result != null:
		return false
	var tiles := reachable_tiles(unit)
	if not tiles.has(dest):
		return false
	var settler := _capturable_settler(unit, dest)
	var city: MapCity = null
	if _would_capture_city(unit, dest):
		city = city_at_cell(dest)
	var settler_owner := -1
	if settler != null:
		settler_owner = settler.owner
	var city_owner := -1
	if city != null:
		city_owner = city.player
	unit.cell = dest
	if settler != null or city != null:
		unit.ap = 0
	else:
		unit.ap = int(tiles[dest])
	unit.acted = true
	unit.fortified = false
	unit.order = ""
	if settler != null:
		_capture_settler(unit, settler)
	if city != null:
		_apply_city_capture(unit, city)
	_refresh_fog()
	if settler_owner >= 0:
		_eliminate_if_out(settler_owner)
	if city_owner >= 0:
		_eliminate_if_out(city_owner)
	_finish_elimination_check()
	return true


## Ability ids on this unit, in bar order. Empty for a settler: Found is an order.
func unit_abilities(unit: PlayerState.UnitState) -> Array[String]:
	var out: Array[String] = []
	if unit == null or config == null or not config.units.has(unit.unit_type):
		return out
	for ability_id in config.unit(unit.unit_type).abilities:
		out.append(ability_id)
	return out


func ability_cooldown_left(unit: PlayerState.UnitState, ability_id: String) -> int:
	if unit == null:
		return 0
	return int(unit.ability_cooldowns.get(ability_id, 0))


## Empty string means the ability can be used on `cell`.
## A melee damage ability still rejects a settler. A ranged one destroys a lone settler.
## A move ability confirms on its target tile and does not change AP until use_ability.
## Status and terraform are hooks: they return REASON_NOT_YET and change nothing.
func can_use_ability(unit: PlayerState.UnitState, ability_id: String, cell: Vector2i) -> String:
	return str(_ability_plan(unit, ability_id, cell)["reason"])


## ok, reason, damage, counter, plus push, push_open, and push_cell.
## hits is one entry per unit the shot would damage, in disk order for a radius.
## skipped maps a tile to why it was left out: friendly, city, or unseen.
## push is true when the ability's push_distance is greater than 0.
## push_open is true when the target is a unit and that hex is free.
## A city and a blocked hex keep push set and push_open false.
## damage and counter are the single hit, or the first hit of a radius.
func ability_preview(unit: PlayerState.UnitState, ability_id: String, cell: Vector2i) -> Dictionary:
	var plan := _ability_plan(unit, ability_id, cell)
	var reason := str(plan["reason"])
	var hits: Array = plan["hits"]
	var skipped: Dictionary = plan["skipped"]
	if not reason.is_empty():
		return {
			"ok": false,
			"reason": reason,
			"damage": 0,
			"counter": 0,
			"push": false,
			"push_open": false,
			"push_cell": NO_CELL,
			"hits": hits,
			"skipped": skipped,
		}
	return {
		"ok": true,
		"reason": "",
		"damage": int(plan["damage"]),
		"counter": int(plan["counter"]),
		"push": bool(plan["push"]),
		"push_open": bool(plan["push_open"]),
		"push_cell": plan["push_cell"],
		"hits": hits,
		"skipped": skipped,
	}


## Resolves the ability. A damage ability then sets AP to 0.
## A move ability adds ap_bonus instead. ap_cost is only the gate and is not deducted.
## The attacker does not step onto a tile a damage ability emptied. Returns the reject reason.
func use_ability(unit: PlayerState.UnitState, ability_id: String, cell: Vector2i) -> String:
	if result != null:
		return REASON_OVER
	var plan := _ability_plan(unit, ability_id, cell)
	var reason := str(plan["reason"])
	if not reason.is_empty():
		return reason
	var ability := config.ability(ability_id)
	if ability.effect == "damage":
		if ability.area == "radius":
			_apply_radius_hits(unit, ability, plan["hits"])
		else:
			var preview := {
				"damage": int(plan["damage"]),
				"counter": int(plan["counter"]),
				"push_open": bool(plan["push_open"]),
				"push_cell": plan["push_cell"],
			}
			if str(plan["kind"]) == "unit":
				_apply_unit_hit(unit, plan["unit"] as PlayerState.UnitState, preview)
			else:
				_apply_city_hit(unit, ability, plan["city"] as MapCity, preview)
	_finish_ability(unit, ability)
	return ""


func _empty_ability_plan() -> Dictionary:
	return {
		"reason": "",
		"kind": "",
		"unit": null,
		"city": null,
		"damage": 0,
		"counter": 0,
		"push": false,
		"push_open": false,
		"push_cell": NO_CELL,
		"hits": [],
		"skipped": {},
	}


func _ability_plan(unit: PlayerState.UnitState, ability_id: String, cell: Vector2i) -> Dictionary:
	var empty := _empty_ability_plan()
	var gate := _ability_gate(unit, ability_id)
	if not gate.is_empty():
		empty["reason"] = gate
		return empty
	var ability := config.ability(ability_id)
	if ability.effect == "move":
		return _move_plan(unit, ability, cell)
	if ability.area == "radius":
		return _radius_plan(unit, ability, cell)
	var picked := _pick_hostile(unit, ability, cell)
	var picked_reason := str(picked["reason"])
	if not picked_reason.is_empty():
		empty["reason"] = picked_reason
		return empty
	if ability_cooldown_left(unit, ability_id) > 0:
		empty["reason"] = REASON_COOLDOWN
		return empty
	if unit.ap < ability.ap_cost:
		empty["reason"] = REASON_AP
		return empty
	var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(cell))
	if dist < 1 or dist > ability.range:
		empty["reason"] = REASON_RANGE
		return empty
	var damage := 0
	var counter := 0
	var counters := _ability_counters(ability)
	if str(picked["kind"]) == "unit":
		var defender := picked["unit"] as PlayerState.UnitState
		damage = _blow(unit, ability, defender)
		if counters:
			counter = _counter(defender, unit, ability)
	else:
		var city := picked["city"] as MapCity
		damage = _city_blow(unit, ability, city)
		if counters:
			counter = _city_counter(city, unit, ability)
	var pushing := ability.push_distance > 0
	var push_cell := NO_CELL
	var push_open := false
	if pushing:
		push_cell = _away_cell(unit, cell, ability.push_distance)
		if str(picked["kind"]) == "unit":
			push_open = not push_blocked(push_cell)
	var hits: Array = []
	hits.append({"cell": cell, "damage": damage, "counter": counter})
	return {
		"reason": "",
		"kind": picked["kind"],
		"unit": picked["unit"],
		"city": picked["city"],
		"damage": damage,
		"counter": counter,
		"push": pushing,
		"push_open": push_open,
		"push_cell": push_cell,
		"hits": hits,
		"skipped": {},
	}


func _ability_gate(unit: PlayerState.UnitState, ability_id: String) -> String:
	if unit == null or config == null or not config.units.has(unit.unit_type):
		return REASON_SELECT_COMBAT
	if not config.abilities.has(ability_id):
		return REASON_UNKNOWN_ABILITY
	var listed := false
	for id in unit_abilities(unit):
		if id == ability_id:
			listed = true
			break
	if not listed:
		return REASON_UNKNOWN_ABILITY
	if unit.movement_only:
		return REASON_MOVE_ONLY
	var ability := config.ability(ability_id)
	if ability.effect == "status" or ability.effect == "terraform":
		return REASON_NOT_YET
	if ability.effect == "move":
		return ""
	if not config.unit(unit.unit_type).combatant:
		return REASON_SELECT_COMBAT
	if ability.effect != "damage":
		return REASON_NOT_YET
	return ""


## Why the ability button is grey before a tile is chosen. Empty means it can be aimed.
## Cooldown and AP sit here so the bar reads one reason. Target checks stay on the cell.
func ability_block_reason(unit: PlayerState.UnitState, ability_id: String) -> String:
	var gate := _ability_gate(unit, ability_id)
	if not gate.is_empty():
		return gate
	if ability_cooldown_left(unit, ability_id) > 0:
		return REASON_COOLDOWN
	if unit.ap < config.ability(ability_id).ap_cost:
		return REASON_AP
	return ""


## Cells where this ability can be used. Capture tiles are included when the ability
## itself is legal there; the move highlight is a separate path.
## A radius ability lists legal aimed cells, not only the enemies inside the disk.
func ability_targets(unit: PlayerState.UnitState, ability_id: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if unit == null or not ability_block_reason(unit, ability_id).is_empty():
		return cells
	var ability := config.ability(ability_id)
	if ability.target == "self":
		if can_use_ability(unit, ability_id, unit.cell).is_empty():
			cells.append(unit.cell)
		return cells
	if ability.area == "radius":
		return _radius_aim_cells(unit, ability)
	for player in players:
		if player.index == unit.owner:
			continue
		for other in player.units:
			if can_use_ability(unit, ability_id, other.cell).is_empty() and not cells.has(other.cell):
				cells.append(other.cell)
	for city in cities:
		if cells.has(city.cell):
			continue
		if can_use_ability(unit, ability_id, city.cell).is_empty():
			cells.append(city.cell)
	return cells


## Tiles the ability would affect on `cell`. `single` is that one tile.
## A push hex is not part of the area. The view reads it from ability_preview.
## `radius` is the axial disk from config, including empty tiles. Off-map cells are dropped.
func ability_area(unit: PlayerState.UnitState, ability_id: String, cell: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if unit == null or config == null or not config.abilities.has(ability_id):
		return tiles
	if map == null or not map.in_bounds(cell):
		return tiles
	var ability := config.ability(ability_id)
	if ability.area == "single":
		tiles.append(cell)
	elif ability.area == "radius":
		var axial := Hex.offset_to_axial(cell)
		for hex in Hex.disk(axial, ability.radius):
			var offset := Hex.axial_to_offset(hex)
			if map.in_bounds(offset):
				tiles.append(offset)
	return tiles


## A move ability. ap_cost is the gate. The bonus is applied later, in _finish_ability.
## target "self" accepts only the unit's own tile. range 0 is that tile.
func _move_plan(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, cell: Vector2i) -> Dictionary:
	var plan := _empty_ability_plan()
	if ability_cooldown_left(unit, ability.id) > 0:
		plan["reason"] = REASON_COOLDOWN
		return plan
	if unit.ap < ability.ap_cost:
		plan["reason"] = REASON_AP
		return plan
	if map == null or not map.in_bounds(cell):
		plan["reason"] = REASON_OFF_TARGET
		return plan
	if ability.target == "self":
		if cell != unit.cell:
			plan["reason"] = REASON_RANGE
			return plan
	else:
		var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(cell))
		if dist < 1 or dist > ability.range:
			plan["reason"] = REASON_RANGE
			return plan
	plan["kind"] = "move"
	return plan


## Aimed cells at distance 1 through range whose disk has a hittable enemy unit.
func _radius_aim_cells(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if map == null:
		return cells
	var origin := Hex.offset_to_axial(unit.cell)
	for hex in Hex.disk(origin, ability.range):
		if hex == origin:
			continue
		var cell := Hex.axial_to_offset(hex)
		if not map.in_bounds(cell):
			continue
		if can_use_ability(unit, ability.id, cell).is_empty():
			cells.append(cell)
	return cells


## A radius shot. Only the aimed cell must be in range and currently visible.
## The disk may extend past that range. An empty disk is refused.
func _radius_plan(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, cell: Vector2i) -> Dictionary:
	var plan := _empty_ability_plan()
	if map == null or not map.in_bounds(cell):
		plan["reason"] = REASON_OFF_TARGET
		return plan
	var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(cell))
	if dist < 1 or dist > ability.range:
		plan["reason"] = REASON_RANGE
		return plan
	if fog == null or not fog.unit_visible(unit.owner, cell):
		plan["reason"] = REASON_UNSEEN_TILE
		return plan
	var hits := _radius_hits(unit, ability, cell)
	plan["hits"] = hits
	plan["skipped"] = _radius_skipped(unit, ability, cell, hits)
	if hits.is_empty():
		plan["reason"] = REASON_NO_ENEMY
		return plan
	if ability_cooldown_left(unit, ability.id) > 0:
		plan["reason"] = REASON_COOLDOWN
		return plan
	if unit.ap < ability.ap_cost:
		plan["reason"] = REASON_AP
		return plan
	plan["kind"] = "area"
	plan["damage"] = int(hits[0]["damage"])
	plan["counter"] = int(hits[0]["counter"])
	return plan


## Enemy units and enemy cities in the disk. Damage is read from the board as it is now.
## A military unit on a city tile is the hit, and that city is not also hit.
## A friendly city is not hit. An unseen enemy city is not hit.
func _radius_hits(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, center: Vector2i) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for cell in ability_area(unit, ability.id, center):
		var enemy := enemy_at(unit, cell)
		var city := city_at_cell(cell)
		var hostile_city := city != null and city.player != unit.owner
		if enemy != null and config.unit(enemy.unit_type).combatant:
			if _unit_target_reason(unit, ability, enemy).is_empty():
				hits.append(_radius_unit_hit(unit, ability, enemy, cell))
			continue
		if hostile_city and _city_target_reason(unit, city).is_empty():
			var damage := _city_blow(unit, ability, city)
			var counter := 0
			if _ability_counters(ability):
				counter = _city_counter(city, unit, ability)
			hits.append({
				"cell": cell,
				"unit": null,
				"city": city,
				"damage": damage,
				"counter": counter,
			})
			continue
		if enemy != null and _unit_target_reason(unit, ability, enemy).is_empty():
			hits.append(_radius_unit_hit(unit, ability, enemy, cell))
	return hits


func _radius_unit_hit(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, enemy: PlayerState.UnitState, cell: Vector2i) -> Dictionary:
	var damage := _blow(unit, ability, enemy)
	var counter := 0
	if _ability_counters(ability):
		counter = _counter(enemy, unit, ability)
	return {
		"cell": cell,
		"unit": enemy,
		"city": null,
		"damage": damage,
		"counter": counter,
	}


func _radius_skipped(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, center: Vector2i, hits: Array[Dictionary]) -> Dictionary:
	var hitting := {}
	for hit in hits:
		hitting[hit["cell"]] = true
	var skipped := {}
	for cell in ability_area(unit, ability.id, center):
		if hitting.has(cell):
			continue
		var why := _radius_skip_reason(unit, cell)
		if not why.is_empty():
			skipped[cell] = why
	return skipped


## friendly, unseen, or a friendly city. An empty tile is not skipped.
## A visible enemy city is a hit, so it is not listed here.
func _radius_skip_reason(unit: PlayerState.UnitState, cell: Vector2i) -> String:
	if _friendly_at(unit, cell) != null:
		return "friendly"
	var enemy := enemy_at(unit, cell)
	if enemy != null and (fog == null or not fog.unit_visible(unit.owner, enemy.cell)):
		return "unseen"
	var city := city_at_cell(cell)
	if city == null:
		return ""
	if city.player == unit.owner:
		return "city"
	if fog == null or not fog.unit_visible(unit.owner, city.cell):
		return "unseen"
	return ""


## Hostile combatant, else an enemy city, else a lone settler.
## A friendly unit on an enemy city makes the city the target and then CITY_HELD.
func _pick_hostile(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats, cell: Vector2i) -> Dictionary:
	var none := {"reason": "", "kind": "", "unit": null, "city": null}
	var enemy := enemy_at(unit, cell)
	var city := city_at_cell(cell)
	var hostile_city := city != null and city.player != unit.owner
	if enemy != null and config.unit(enemy.unit_type).combatant:
		none["reason"] = _unit_target_reason(unit, ability, enemy)
		none["kind"] = "unit"
		none["unit"] = enemy
		return none
	if hostile_city:
		none["reason"] = _city_target_reason(unit, city)
		none["kind"] = "city"
		none["city"] = city
		return none
	if enemy != null:
		none["reason"] = _unit_target_reason(unit, ability, enemy)
		none["kind"] = "unit"
		none["unit"] = enemy
		return none
	if _friendly_at(unit, cell) != null:
		none["reason"] = REASON_OWN_UNIT
		return none
	if city != null and city.player == unit.owner:
		none["reason"] = REASON_OWN_CITY
		return none
	none["reason"] = REASON_RANGE
	return none


func _unit_target_reason(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, defender: PlayerState.UnitState) -> String:
	if fog == null or not fog.unit_visible(attacker.owner, defender.cell):
		return REASON_UNSEEN
	if not config.unit(defender.unit_type).combatant:
		if ability.melee or _military_on(defender.cell) != null:
			return REASON_ATTACK_SETTLER
	return ""


func _city_target_reason(attacker: PlayerState.UnitState, city: MapCity) -> String:
	if fog == null or not fog.unit_visible(attacker.owner, city.cell):
		return REASON_UNSEEN_CITY
	if _military_on(city.cell) != null:
		return REASON_CITY_HELD
	return ""


func _apply_unit_hit(attacker: PlayerState.UnitState, defender: PlayerState.UnitState, preview: Dictionary) -> void:
	_open_focus_batch()
	var defender_owner := defender.owner
	var attacker_owner := attacker.owner
	var defender_removed := _spend_unit_hit(attacker, defender, int(preview["damage"]), int(preview["counter"]))
	var attacker_removed := attacker.hp <= 0
	_remove_if_dead(attacker)
	if not defender_removed and bool(preview.get("push_open", false)):
		var dest: Vector2i = preview["push_cell"]
		if not push_blocked(dest):
			defender.cell = dest
	_refresh_fog()
	if defender_removed:
		_eliminate_if_out(defender_owner)
	if attacker_removed:
		_eliminate_if_out(attacker_owner)
	_finish_elimination_check()


## HP and removal only. The caller refreshes fog and checks elimination.
## A civilian is removed without an HP pool. Returns true when the defender is gone.
func _spend_unit_hit(attacker: PlayerState.UnitState, defender: PlayerState.UnitState, damage: int, counter: int) -> bool:
	var cell := defender.cell
	var owner := defender.owner
	var before := defender.hp
	var civilian := not config.unit(defender.unit_type).combatant
	if not civilian:
		defender.hp = maxi(0, defender.hp - damage)
	attacker.hp = maxi(0, attacker.hp - counter)
	var removed := civilian or defender.hp <= 0
	_note_hurt(attacker.owner, defender.owner, damage, removed)
	if counter > 0:
		_note_hurt(defender.owner, attacker.owner, counter, attacker.hp <= 0)
	var after := 0 if removed else defender.hp
	var lost := damage if civilian else before - after
	if civilian:
		_remove_unit(defender)
	else:
		_remove_if_dead(defender)
	# The defender's tile, before a later push. A rival's attack on the human.
	# The attacker's counter is not a separate focus.
	if removed or (not civilian and damage > 0):
		_note_focus(FOCUS_ATTACK, cell, owner, "unit", removed, lost, after)
	return removed


## Every hit uses the damage stored on the plan, which was read before any HP changed.
## An enemy city takes that damage and stays on its tile. The attacker does not step onto an emptied tile.
func _apply_radius_hits(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, hits: Array) -> void:
	_open_focus_batch()
	var removed: Array[int] = []
	for item in hits:
		var hit := item as Dictionary
		var city := hit.get("city") as MapCity
		if city != null:
			_spend_city_hit(attacker, ability, city, int(hit["damage"]), int(hit["counter"]))
			continue
		var defender := hit.get("unit") as PlayerState.UnitState
		if defender == null:
			continue
		var owner := defender.owner
		if _spend_unit_hit(attacker, defender, int(hit["damage"]), int(hit["counter"])):
			removed.append(owner)
	var attacker_owner := attacker.owner
	var attacker_removed := attacker.hp <= 0
	_remove_if_dead(attacker)
	_refresh_fog()
	for owner in removed:
		_eliminate_if_out(owner)
	if attacker_removed:
		_eliminate_if_out(attacker_owner)
	_finish_elimination_check()


func _apply_city_hit(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, city: MapCity, preview: Dictionary) -> void:
	_open_focus_batch()
	_spend_city_hit(attacker, ability, city, int(preview["damage"]), int(preview["counter"]))
	var attacker_owner := attacker.owner
	var attacker_removed := attacker.hp <= 0
	_remove_if_dead(attacker)
	_refresh_fog()
	if attacker_removed:
		_eliminate_if_out(attacker_owner)
		_finish_elimination_check()


## HP only. The city stays on its tile. The caller refreshes fog.
func _spend_city_hit(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, city: MapCity, damage: int, counter: int) -> void:
	var before := city.hp
	var next := maxi(0, city.hp - damage)
	if not ability.melee and not config.archers_can_zero_city_hp and city.hp > 0:
		next = maxi(1, next)
	city.hp = next
	city.attacked = true
	attacker.hp = maxi(0, attacker.hp - counter)
	_note_city_hurt(attacker.owner, city.player, damage)
	if city.hp < before:
		_note_focus(FOCUS_ATTACK, city.cell, city.player, "city", city.hp <= 0, before - city.hp, city.hp)


## ap_cost was already checked. A damage ability spends the rest of the turn.
## A move ability adds ap_bonus and copies movement_only. It does not zero AP.
func _finish_ability(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats) -> void:
	unit.acted = true
	unit.used_ability = true
	unit.order = ORDER_FORTIFY if unit.fortified else ""
	if ability.effect == "move":
		unit.ap += ability.ap_bonus
		unit.movement_only = ability.movement_only
	else:
		unit.ap = 0
	if ability.cooldown > 0:
		unit.ability_cooldowns[ability.id] = ability.cooldown


## True when moving onto `cell` would capture a city, a lone settler, or both.
func capture_destination(unit: PlayerState.UnitState, cell: Vector2i) -> bool:
	return _would_capture_city(unit, cell) or _capturable_settler(unit, cell) != null


## Combatant on the tile, or the civilian when that is all the enemy has there.
func enemy_at(attacker: PlayerState.UnitState, cell: Vector2i) -> PlayerState.UnitState:
	if attacker == null:
		return null
	var civilian: PlayerState.UnitState = null
	for player in players:
		if player.index == attacker.owner:
			continue
		for other in player.units:
			if other.cell != cell:
				continue
			if config.unit(other.unit_type).combatant:
				return other
			civilian = other
	return civilian


## Empty when Skip is legal. Skip needs no AP.
## A movement-only unit is refused with the same reason as its abilities.
func skip_reason(unit: PlayerState.UnitState) -> String:
	if result != null:
		return REASON_OVER
	if unit != null and unit.movement_only:
		return REASON_MOVE_ONLY
	if unit == null or config == null or not config.skip_enabled:
		return REASON_SELECT_COMBAT
	return ""


func skip_unit(unit: PlayerState.UnitState) -> bool:
	if not skip_reason(unit).is_empty():
		return false
	unit.order = ORDER_SKIP
	unit.ap = 0
	return true


## Empty when Fortify is legal. Fortify needs at least 1 AP, then ends the turn.
## A movement-only unit is refused with the same reason as its abilities.
func fortify_reason(unit: PlayerState.UnitState) -> String:
	if result != null:
		return REASON_OVER
	if unit != null and unit.movement_only:
		return REASON_MOVE_ONLY
	if unit == null or config == null or not config.fortify_enabled:
		return REASON_SELECT_COMBAT
	if unit.ap < 1:
		return REASON_AP
	return ""


func fortify_unit(unit: PlayerState.UnitState) -> bool:
	if not fortify_reason(unit).is_empty():
		return false
	unit.fortified = true
	unit.order = ORDER_FORTIFY
	unit.ap = 0
	return true


## Done for the turn exactly when no AP remains. Skip and Fortify reach that
## by setting AP to 0. A Fortify order does not keep the unit done once End
## Turn refills AP. Calling this does not change acted or order.
func unit_turn_done(unit: PlayerState.UnitState) -> bool:
	return unit != null and unit.ap == 0


## True when this unit still has AP and no order. Skip and Fortify set AP to 0,
## so they leave the orders list. A Fortify order that End Turn refills stays
## out until a move clears it. Skip does not persist, so that unit is back
## next turn. This does not change the unit.
func unit_needs_orders(unit: PlayerState.UnitState) -> bool:
	return unit != null and unit.ap > 0 and unit.order.is_empty()


## True when this is a living human city with an empty production queue. A city
## with any queued item, including a stuck one, does not. Rival cities never do.
## Membership is live from `city.queue` on each call.
func city_needs_orders(city: MapCity) -> bool:
	return city != null and city.player == human_index and city.queue.is_empty()


## That player's units, in array order, that still need orders. Derived from
## `ap` and `order` on each call. Rivals are a different player index.
func units_needing_orders(player: int) -> Array[PlayerState.UnitState]:
	var out: Array[PlayerState.UnitState] = []
	if player < 0 or player >= players.size():
		return out
	for unit in players[player].units:
		if unit_needs_orders(unit):
			out.append(unit)
	return out


## Idle human cities in `cities` array order (founding order). Empty for a
## rival player index. Derived from `city.queue` on each call.
func cities_needing_orders(player: int) -> Array[MapCity]:
	var out: Array[MapCity] = []
	if player != human_index:
		return out
	for city in cities:
		if city_needs_orders(city):
			out.append(city)
	return out


## Units that need orders first (array order), then idle human cities
## (founding order). Each entry is `{kind, id, unit?|city?}`.
func items_needing_orders(player: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for unit in units_needing_orders(player):
		out.append({"kind": ORDERS_UNIT, "id": unit.id, "unit": unit})
	for city in cities_needing_orders(player):
		out.append({"kind": ORDERS_CITY, "id": city.id, "city": city})
	return out


## The next unit after `after_id` that needs orders, wrapping the unit list.
## Cities are not in this walk; use `next_item_needing_orders` for the combined
## queue. `-1` and any other missing id start at the first unit. A removed id
## starts at the first later id still in the list, then wraps.
func next_unit_needing_orders(player: int, after_id: int) -> PlayerState.UnitState:
	if player < 0 or player >= players.size():
		return null
	var units: Array[PlayerState.UnitState] = players[player].units
	if units.is_empty():
		return null
	var start := 0
	if after_id >= 0:
		var found := false
		for i in units.size():
			if units[i].id == after_id:
				start = i + 1
				found = true
				break
		if not found:
			for i in units.size():
				if units[i].id > after_id:
					start = i
					break
	for offset in units.size():
		var unit := units[(start + offset) % units.size()]
		if unit_needs_orders(unit):
			return unit
	return null


## The next item after `(after_kind, after_id)` that needs orders, wrapping the
## combined list (units then cities). An empty kind or a negative id starts at
## the first item. A removed id starts at the first later entry of that kind,
## then continues through the rest of the combined order, then wraps.
func next_item_needing_orders(player: int, after_kind: String, after_id: int) -> Dictionary:
	var entries := _orders_entries(player)
	if entries.is_empty():
		return {}
	var start := 0
	if after_id >= 0 and not after_kind.is_empty():
		var found := false
		for i in entries.size():
			if str(entries[i]["kind"]) == after_kind and int(entries[i]["id"]) == after_id:
				start = i + 1
				found = true
				break
		if not found:
			for i in entries.size():
				if str(entries[i]["kind"]) != after_kind:
					if after_kind == ORDERS_UNIT and str(entries[i]["kind"]) == ORDERS_CITY:
						start = i
						break
					continue
				if int(entries[i]["id"]) > after_id:
					start = i
					break
	for offset in entries.size():
		var entry: Dictionary = entries[(start + offset) % entries.size()]
		if _orders_entry_needs(entry):
			return _orders_item_from_entry(entry)
	return {}


## Every unit then every city for this player, in list order. Used to walk past
## a removed id the same way `next_unit_needing_orders` did for units alone.
func _orders_entries(player: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if player < 0 or player >= players.size():
		return out
	for unit in players[player].units:
		out.append({"kind": ORDERS_UNIT, "id": unit.id, "unit": unit})
	if player == human_index:
		for city in cities:
			if city.player == human_index:
				out.append({"kind": ORDERS_CITY, "id": city.id, "city": city})
	return out


func _orders_entry_needs(entry: Dictionary) -> bool:
	if str(entry.get("kind", "")) == ORDERS_UNIT:
		return unit_needs_orders(entry.get("unit") as PlayerState.UnitState)
	if str(entry.get("kind", "")) == ORDERS_CITY:
		return city_needs_orders(entry.get("city") as MapCity)
	return false


func _orders_item_from_entry(entry: Dictionary) -> Dictionary:
	if str(entry.get("kind", "")) == ORDERS_UNIT:
		var unit := entry.get("unit") as PlayerState.UnitState
		return {"kind": ORDERS_UNIT, "id": unit.id, "unit": unit}
	var city := entry.get("city") as MapCity
	return {"kind": ORDERS_CITY, "id": city.id, "city": city}


## True when a unit still has AP and no order, or a human city has an empty
## production queue, and the warning key is on. Skip and Fortify set AP to 0,
## so they clear a unit without counting as acted. This stays in step with
## `items_needing_orders`.
func has_unordered_moves(player: int) -> bool:
	if config == null or not config.end_turn_warns_if_unordered:
		return false
	return not items_needing_orders(player).is_empty()


## Each living rival plays, in index order, on the AP they already have.
## Eliminated players are skipped. A result mid-turn stops the rest.
## The human is not played here. `ai.enabled` false leaves every rival idle.
func play_rivals() -> void:
	if result != null or config == null or not config.ai_enabled:
		return
	_resolving_turn = true
	for player in players:
		if player.human or player.eliminated:
			continue
		RivalAI.play(self, player.index)
		if result != null:
			break
	_resolving_turn = false


func end_turn() -> void:
	if result != null:
		return
	_resolving_turn = true
	# One global clock: every city resolves here. Rival turns, when enabled,
	# already ran in play_rivals. Heal, mana, volcanic damage, and cooldowns
	# stay on this shared tick. A cooldown of C cast on turn N is ready on N+C.
	# Growth uses this turn's yields, then production (a settler sees the post-growth pop),
	# then the border clock. Mana paid is that same snapshot, summed per player after
	# every city has resolved, so a building finished this turn is paid next End Turn.
	# Idle units then heal. A city heals in that same gap when it was not attacked
	# since its owner's last turn, then the attacked flag clears. Volcanic damage
	# is next, so an idle unit on volcanic ground is healed before the flat hit
	# (a wounded unit is not removed by damage it would have healed through).
	# The city itself is not damaged by that hit. A volcanic death can eliminate
	# its owner; conquest is judged there, before the turn-limit ranking.
	# Spell cooldowns then tick once for every player. The tick is still global:
	# it is not yet one clock per player. When this turn is `turn_limit`,
	# the match ends after that resolution and the counter does not advance.
	# Otherwise the turn counter advances and AP refills to the pool.
	# A move ability's leftover bonus is discarded there, and movement_only clears.
	# A spell with cooldown C cast on turn N is castable again on turn N+C.
	var income: Array[int] = []
	income.resize(players.size())
	income.fill(0)
	for city in cities.duplicate():
		var gained := _resolve_city(city)
		if city.player >= 0 and city.player < income.size():
			income[city.player] += gained
	for index in players.size():
		players[index].mana += income[index]
	_heal_cities()
	_heal_idle_units()
	_apply_volcanic_damage()
	_tick_spells()
	_tick_ability_cooldowns()
	if result != null:
		_resolving_turn = false
		return
	if turn >= config.turn_limit:
		_finish(_human_leads_on_score(), MatchResult.REASON_SCORE)
		_resolving_turn = false
		return
	turn += 1
	_retire_spell_notice()
	_resolving_turn = false
	for player in players:
		for unit in player.units:
			if unit.order == ORDER_SKIP:
				unit.order = ORDER_FORTIFY if unit.fortified else ""
			unit.acted = false
			unit.used_ability = false
			unit.movement_only = false
			unit.ap = config.unit(unit.unit_type).ap
	_refresh_fog()


func can_found(unit: PlayerState.UnitState) -> String:
	if unit != null and unit.movement_only:
		return REASON_MOVE_ONLY
	if unit == null or unit.unit_type != "settler":
		return REASON_SETTLER
	if map == null or not map.in_bounds(unit.cell):
		return REASON_OFF_MAP
	if map.land_at(unit.cell) == "water":
		return REASON_WATER
	var owner := owner_at(unit.cell)
	if owner != -1 and owner != unit.owner:
		return REASON_OWNED
	if unit.ap < 1:
		return REASON_AP
	var axial := Hex.offset_to_axial(unit.cell)
	for city in cities:
		if Hex.distance(axial, Hex.offset_to_axial(city.cell)) < config.city_min_distance:
			return REASON_DISTANCE
	return ""


func found_city(unit: PlayerState.UnitState) -> MapCity:
	# Founding spends a settler and adds a city. It is never an elimination.
	if result != null or not can_found(unit).is_empty():
		return null
	var cap_before := max_casts(unit.owner)
	var city := MapCity.new()
	city.id = _next_city_id
	_next_city_id += 1
	city.player = unit.owner
	city.cell = unit.cell
	city.population = 1
	city.radius = config.border_start_radius
	city.hp = config.city_hp
	city.max_hp = config.city_hp
	city.attacked = false
	city.city_name = _next_city_name(unit.owner)
	cities.append(city)
	_claim(city)
	players[unit.owner].units.erase(unit)
	_refresh_fog()
	_note_spell_cap(unit.owner, cap_before, "founded")
	return city


func owner_at(cell: Vector2i) -> int:
	if not _owners.has(cell):
		return -1
	return int(_owners[cell])


func owned_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for key in _owners.keys():
		out.append(key as Vector2i)
	return out


func tile_count(player: int) -> int:
	var count := 0
	for cell in owned_cells():
		if owner_at(cell) == player:
			count += 1
	return count


func city_count(player: int) -> int:
	var count := 0
	for city in cities:
		if city.player == player:
			count += 1
	return count


func population_total(player: int) -> int:
	var total := 0
	for city in cities:
		if city.player == player:
			total += city.population
	return total


func settler_count(player: int) -> int:
	if player < 0 or player >= players.size():
		return 0
	var count := 0
	for unit in players[player].units:
		if unit.unit_type == "settler":
			count += 1
	return count


## Tiles in borders, including the city center and claimed water, plus cities and population.
func score(player: int) -> int:
	return ScoreRules.total(config, tile_count(player), city_count(player), population_total(player))


func score_line(player: int) -> String:
	var name := MatchResult.player_name(player, human_index)
	var profile := ""
	if config != null:
		profile = config.ai_profile_name(player)
	var line := "%s %d" % [name, score(player)]
	if not profile.is_empty():
		line = "%s (%s) %d" % [name, profile, score(player)]
	if not attitude_visible(player):
		return line
	return "%s · %s" % [line, attitude_level_name(players[player].attitude)]


## True when the top bar should show this rival's level. Display only.
func attitude_visible(player: int) -> bool:
	if config == null or not config.ai_attitude_enabled:
		return false
	if player < 0 or player >= players.size():
		return false
	var state := players[player]
	if state.human or state.eliminated or not state.met or not state.attitude_set:
		return false
	return true


## Hover text for the score label. Empty when the level is hidden.
func attitude_tooltip(player: int) -> String:
	if not attitude_visible(player):
		return ""
	var state := players[player]
	var profile := config.ai_profile_name(player)
	var lines: PackedStringArray = []
	lines.append("%s (%s): %s (%s)" % [
		MatchResult.player_name(player, human_index),
		profile,
		attitude_level_name(state.attitude),
		_signed(state.attitude),
	])
	for item in state.attitude_modifiers:
		var row := item as Dictionary
		var amount := int(row.get("amount", 0))
		var id := str(row.get("id", ""))
		if amount == 0 and id != ATTITUDE_TEMPERAMENT:
			continue
		lines.append("%s %s" % [_modifier_label(player, id, profile), _signed(amount)])
	lines.append(ATTITUDE_FOOTER)
	return "\n".join(lines)


## Hostile at or below hostile_max, Wary at or below wary_max, Friendly at or above friendly_min.
func attitude_level_name(value: int) -> String:
	if config == null:
		return ATTITUDE_NEUTRAL
	if value <= config.ai_attitude_hostile_max:
		return ATTITUDE_HOSTILE
	if value <= config.ai_attitude_wary_max:
		return ATTITUDE_WARY
	if value >= config.ai_attitude_friendly_min:
		return ATTITUDE_FRIENDLY
	return ATTITUDE_NEUTRAL


## Stores this rival's attitude toward the human and writes the log line.
## Called from RivalAI.play after the goal is picked. The scorer does not read it.
## The snapshot uses the grievance as it stands, then the counter falls toward 0.
func record_attitude(player: int) -> void:
	if config == null or not config.ai_attitude_enabled:
		return
	if player < 0 or player >= players.size():
		return
	var state := players[player]
	if state.human or player == human_index or state.eliminated:
		return
	var modifiers := _attitude_modifiers(player)
	var total := 0
	for item in modifiers:
		total += int((item as Dictionary)["amount"])
	var span := maxi(0, config.ai_attitude_clamp)
	state.attitude = clampi(total, -span, span)
	state.attitude_modifiers = modifiers
	state.attitude_set = true
	state.grievance = maxi(0, state.grievance - config.ai_attitude_grievance_decay)
	if log != null:
		log.append(GameLog.attitude_event(
			turn,
			player,
			MatchResult.player_name(player, human_index),
			config.ai_profile_name(player),
			state.attitude,
			attitude_level_name(state.attitude),
			state.met,
			modifiers,
		))


func _attitude_modifiers(player: int) -> Array:
	var state := players[player]
	var targeting := _attitude_targeting(player)
	var close := _attitude_close(player)
	var hurt := 0
	if state.grievance > 0:
		hurt = -state.grievance
	var ahead := _attitude_ahead(player)
	return [
		{"id": ATTITUDE_TEMPERAMENT, "amount": config.ai_attitude_base(player)},
		{"id": ATTITUDE_TARGETING, "amount": targeting},
		{"id": ATTITUDE_CLOSE, "amount": close},
		{"id": ATTITUDE_GRIEVANCE, "amount": hurt},
		{"id": ATTITUDE_AHEAD, "amount": ahead},
	]


func _attitude_targeting(player: int) -> int:
	var goal := players[player].goal
	if goal == null or goal.goal_type.is_empty():
		return 0
	if goal.goal_type == RivalAI.GOAL_ATTACK_CITY:
		var city := city_by_id(goal.target_id)
		if city != null and city.player == human_index:
			return config.ai_attitude_targeting_city
		return 0
	if goal.goal_type == RivalAI.GOAL_HUNT_ARMY:
		if _unit_owner(goal.target_id) == human_index:
			return config.ai_attitude_targeting_army
	return 0


## One penalty when a human city this rival has seen is within near_hexes of its nearest city.
func _attitude_close(player: int) -> int:
	var own: Array[MapCity] = []
	for city in cities:
		if city.player == player:
			own.append(city)
	if own.is_empty():
		return 0
	var limit := config.ai_attitude_near_hexes
	for city in cities:
		if city.player != human_index:
			continue
		if not _player_knows(player, city.cell):
			continue
		var nearest := 999999
		for home in own:
			var dist := Hex.distance(Hex.offset_to_axial(home.cell), Hex.offset_to_axial(city.cell))
			if dist < nearest:
				nearest = dist
		if nearest <= limit:
			return config.ai_attitude_near_penalty
	return 0


## Human score strictly greater, and at least ahead_pct percent above this rival.
## A tied 0 is not ahead. A rival at 0 with the human above 0 is ahead.
func _attitude_ahead(player: int) -> int:
	var human_score := score(human_index)
	var rival_score := score(player)
	if human_score <= rival_score:
		return 0
	if human_score * 100 < rival_score * (100 + config.ai_attitude_ahead_pct):
		return 0
	return config.ai_attitude_ahead_penalty


func _player_knows(player: int, cell: Vector2i) -> bool:
	if config == null or not config.ai_obeys_fog:
		return true
	if fog == null:
		return false
	return fog.sight(player, cell) != FogState.Sight.UNREVEALED


func _unit_owner(unit_id: int) -> int:
	for player in players:
		for unit in player.units:
			if unit.id == unit_id:
				return unit.owner
	return -1


func _modifier_label(player: int, id: String, profile: String) -> String:
	match id:
		ATTITUDE_TEMPERAMENT:
			return "Temperament (%s)" % profile
		ATTITUDE_TARGETING:
			return _targeting_label(player)
		ATTITUDE_CLOSE:
			return "Close neighbor"
		ATTITUDE_GRIEVANCE:
			return "You hurt it"
		ATTITUDE_AHEAD:
			return "You are ahead on score"
	return id


func _targeting_label(player: int) -> String:
	var goal := players[player].goal
	if goal != null and goal.goal_type == RivalAI.GOAL_HUNT_ARMY:
		return "Hunting your army"
	return "Targeting your city"


func _signed(value: int) -> String:
	if value > 0:
		return "+%d" % value
	if value < 0:
		return "%d" % value
	return "+0"


## Human damage on a rival unit. A killing blow adds the hit and the kill.
## Counter-damage uses the same rule, with the defender as the dealer.
func _note_hurt(dealer: int, victim: int, amount: int, killed: bool) -> void:
	if config == null or dealer != human_index:
		return
	var points := 0
	if amount > 0:
		points += config.ai_attitude_grievance_hit
	if killed:
		points += config.ai_attitude_grievance_kill
	_add_grievance(dealer, victim, points)


func _note_city_hurt(dealer: int, victim: int, damage: int) -> void:
	if config == null or dealer != human_index or damage <= 0:
		return
	_add_grievance(dealer, victim, config.ai_attitude_grievance_city_hit)


func _add_grievance(dealer: int, victim: int, points: int) -> void:
	if config == null or dealer != human_index or points == 0:
		return
	if victim < 0 or victim >= players.size() or victim == human_index:
		return
	var state := players[victim]
	if state.human:
		return
	state.grievance = clampi(state.grievance + points, 0, config.ai_attitude_grievance_cap)


func _note_contact() -> void:
	for player in players:
		if player.human or player.met or player.eliminated:
			continue
		if _human_has_seen(player.index):
			player.met = true


func _human_has_seen(rival: int) -> bool:
	if fog == null or rival < 0 or rival >= players.size():
		return false
	for unit in players[rival].units:
		if fog.unit_visible(human_index, unit.cell):
			return true
	for city in cities:
		if city.player != rival:
			continue
		if fog.sight(human_index, city.cell) != FogState.Sight.UNREVEALED:
			return true
	return false


func _standings() -> Array:
	var rows: Array = []
	for player in players:
		rows.append({
			"player": player.index,
			"score": score(player.index),
			"tiles": tile_count(player.index),
			"cities": city_count(player.index),
		})
	return rows


func _human_leads_on_score() -> bool:
	return ScoreRules.human_is_first(_standings(), config.tie_order, human_index)


func _all_rivals_eliminated(index: int) -> bool:
	if index < 0 or index >= players.size() or players[index].eliminated:
		return false
	if players.size() < 2:
		return false
	for other in players:
		if other.index == index:
			continue
		if not other.eliminated:
			return false
	return true


## A player with no cities and no settlers is out. Leftover military units are removed.
## Call `_finish_elimination_check` after the state change that may have caused it.
## Founding does not call this.
func _eliminate_if_out(index: int) -> void:
	if result != null or index < 0 or index >= players.size():
		return
	var player := players[index]
	if player.eliminated:
		return
	if city_count(index) > 0 or settler_count(index) > 0:
		return
	player.eliminated = true
	_eliminated_now = true
	var leftovers: Array[PlayerState.UnitState] = []
	for unit in player.units:
		leftovers.append(unit)
	for unit in leftovers:
		_remove_unit(unit)


func _finish_elimination_check() -> void:
	if not _eliminated_now or result != null:
		_eliminated_now = false
		return
	_eliminated_now = false
	_refresh_fog()
	if players[human_index].eliminated:
		_finish(false, MatchResult.REASON_ELIMINATED)
		return
	for player in players:
		if _all_rivals_eliminated(player.index):
			_finish(player.human, MatchResult.REASON_CONQUEST)
			return


func _row_reason(index: int, ending: String) -> String:
	if players[index].eliminated:
		return MatchResult.REASON_ELIMINATED
	if ending == MatchResult.REASON_CONQUEST and _all_rivals_eliminated(index):
		return MatchResult.REASON_CONQUEST
	if ending == MatchResult.REASON_ELIMINATED and _all_rivals_eliminated(index):
		return MatchResult.REASON_CONQUEST
	if ending == MatchResult.REASON_SCORE:
		return MatchResult.REASON_SCORE
	return ""


func _finish(human_won: bool, ending: String) -> void:
	if result != null:
		return
	var outcome := MatchResult.new()
	outcome.human_won = human_won
	outcome.ending = ending
	outcome.turn = turn
	for player in players:
		var row := MatchResult.Row.new()
		row.player = player.index
		row.human = player.human
		row.color = player.color
		row.player_name = MatchResult.player_name(player.index, human_index)
		row.tiles = tile_count(player.index)
		row.cities = city_count(player.index)
		row.population = population_total(player.index)
		row.score = ScoreRules.total(config, row.tiles, row.cities, row.population)
		row.eliminated = player.eliminated
		row.reason = _row_reason(player.index, ending)
		outcome.rows.append(row)
	if log != null:
		outcome.log_path = log.absolute_path
	outcome.difficulty_id = difficulty_id
	if config != null and config.has_difficulty(difficulty_id):
		outcome.difficulty_line = config.difficulty_status_line(difficulty_id)
	result = outcome
	MatchResult.latest = outcome
	if log != null and log.active:
		log.append(GameLog.end_event(outcome))


func territory_cells(city: MapCity) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if city == null:
		return out
	for key in _city_tiles.keys():
		if int(_city_tiles[key]) == city.id:
			out.append(key as Vector2i)
	return out


func city_at_cell(cell: Vector2i) -> MapCity:
	for city in cities:
		if city.cell == cell:
			return city
	return null


func city_by_id(city_id: int) -> MapCity:
	for city in cities:
		if city.id == city_id:
			return city
	return null


func city_yields(city: MapCity) -> Dictionary:
	return CityRules.yields(config, map, city, territory_cells(city))


func cooldown_left(player_index: int, spell_id: String) -> int:
	if player_index < 0 or player_index >= players.size():
		return 0
	return int(players[player_index].spell_cooldowns.get(spell_id, 0))


## Why the spell button is grey, before a target is chosen.
func spell_block_reason(player_index: int, spell_id: String) -> String:
	if config == null or not config.spells.has(spell_id):
		return SpellRules.REASON_UNKNOWN
	if player_index < 0 or player_index >= players.size():
		return SpellRules.REASON_UNKNOWN
	var player := players[player_index]
	return SpellRules.block_reason(player.mana, player.casts_this_turn, max_casts(player_index), cooldown_left(player_index, spell_id), config.spell(spell_id))


## Casts allowed this turn. Cities owned right now. A step of 0 leaves max_casts_base.
## Otherwise N = min(limit, base + floor(cities / step)).
func max_casts(player_index: int) -> int:
	if config == null:
		return 0
	if config.max_casts_cities_per_step == 0:
		return config.max_casts_base
	var cities := city_count(player_index)
	var steps := int(float(cities) / float(config.max_casts_cities_per_step))
	return mini(config.max_casts_limit, config.max_casts_base + steps)


func _note_spell_cap(player_index: int, before: int, cause: String) -> void:
	var now := max_casts(player_index)
	if now == before:
		return
	if log != null and log.active:
		var name := MatchResult.player_name(player_index, human_index)
		log.append(GameLog.spell_cap_event(turn, player_index, name, before, now, cause))
	if player_index != human_index:
		return
	spell_cap_notice = "Spell limit is now %d per turn" % now
	_spell_notice_turn = turn + 1 if _resolving_turn else turn


func _retire_spell_notice() -> void:
	if spell_cap_notice.is_empty():
		return
	if _spell_notice_turn < turn:
		spell_cap_notice = ""


## Empty when a click on `target` would cast. `direction` is a Hex direction.
func cast_reason(player_index: int, spell_id: String, target: Vector2i, direction: int) -> String:
	var blocked := spell_block_reason(player_index, spell_id)
	if not blocked.is_empty():
		return blocked
	var on_map := map != null and map.in_bounds(target)
	var owned := _owned_by(player_index)
	var in_range := on_map and _tiles_in_range(spell_id, target, direction, owned)
	var revealed := on_map and _spell_revealed(player_index, target)
	return SpellRules.target_reason(config, on_map, in_range, revealed)


func affected_tiles(spell_id: String, target: Vector2i, direction: int) -> Array[Vector2i]:
	if config == null or map == null:
		return []
	return SpellRules.affected_tiles(config, map.width, map.height, spell_id, target, direction)


## `reason` empty means the click casts. `changed` counts tiles whose land would differ.
## City centers and units that would be drowned are listed in `skipped` either way.
## `destroyed` lists changed tiles where a finished building would be removed.
func spell_preview(player_index: int, spell_id: String, target: Vector2i, direction: int) -> Dictionary:
	var tiles: Array[Vector2i] = []
	var changed: Array[Vector2i] = []
	var skipped: Array[Vector2i] = []
	var destroyed: Array[Vector2i] = []
	var cost := 0
	var land_id := ""
	var spell_name := ""
	var shape := ""
	if config != null and config.spells.has(spell_id):
		var stats := config.spell(spell_id)
		cost = stats.mana
		land_id = stats.land
		spell_name = stats.spell_name
		shape = stats.shape
		tiles = affected_tiles(spell_id, target, direction)
		for cell in tiles:
			var skip := spell_skip(land_id, cell)
			if not skip.is_empty():
				skipped.append(cell)
			elif map.land_at(cell) != land_id:
				changed.append(cell)
				if _water_destroys_building(land_id, cell):
					destroyed.append(cell)
	return {
		"reason": cast_reason(player_index, spell_id, target, direction),
		"tiles": tiles,
		"changed": changed,
		"skipped": skipped,
		"destroyed": destroyed,
		"cost": cost,
		"land": land_id,
		"name": spell_name,
		"shape": shape,
	}


## Empty string on success. Ownership is left alone. A tile that becomes water
## drops a queued building aimed at it. The finished building is removed when
## water_destroys_building is true.
func cast_spell(player_index: int, spell_id: String, target: Vector2i, direction: int) -> String:
	if result != null:
		return REASON_OVER
	var reason := cast_reason(player_index, spell_id, target, direction)
	if not reason.is_empty():
		return reason
	var stats := config.spell(spell_id)
	var preview := spell_preview(player_index, spell_id, target, direction)
	var from_land := map.land_at(target)
	var logging := log != null and log.active
	var event := {}
	if logging:
		event = _cast_log_event(player_index, spell_id, target, direction, preview)
	var tiles := affected_tiles(spell_id, target, direction)
	var watched := _spell_watch(tiles)
	for cell in tiles:
		if not spell_skip(stats.land, cell).is_empty():
			continue
		if map.land_at(cell) == stats.land:
			continue
		map.set_land(cell, stats.land)
		if stats.land == "water":
			_sink_tile(cell)
	_note_spell_watch(watched)
	var player := players[player_index]
	player.mana -= stats.mana
	player.casts_this_turn += 1
	if stats.cooldown > 0:
		player.spell_cooldowns[spell_id] = stats.cooldown
	if logging:
		log.append(event)
	var changed: Array[Vector2i] = []
	for cell in preview["changed"]:
		changed.append(cell)
	_art_events.append({
		"cat": "terrain",
		"cell": target,
		"spell": spell_id,
		"from": from_land,
		"land": stats.land,
		"changed": changed,
	})
	return ""


## Snapshot of a cast that is about to succeed. Tiles come from spell_preview.
func _cast_log_event(player_index: int, spell_id: String, target: Vector2i, direction: int, preview: Dictionary) -> Dictionary:
	var stats := config.spell(spell_id)
	var changed := {}
	for cell in preview["changed"]:
		changed[cell] = true
	var destroyed := {}
	for cell in preview["destroyed"]:
		destroyed[cell] = true
	var tiles: Array = []
	for cell in preview["tiles"]:
		var here := cell as Vector2i
		var from_land := map.land_at(here)
		var skip := spell_skip(stats.land, here)
		var to_land := from_land
		if skip.is_empty() and changed.has(here):
			to_land = stats.land
		var building := ""
		if destroyed.has(here):
			var placed := _building_at(here)
			if placed != null:
				building = placed.kind
		var dropped := ""
		if to_land == "water" and from_land != "water":
			dropped = _queued_building_id(here)
		tiles.append(GameLog.tile_record(here, from_land, to_land, owner_at(here), skip, building, dropped))
	return GameLog.cast_event(turn, player_index, MatchResult.player_name(player_index, human_index), spell_id, stats.spell_name, stats.shape, target, direction, stats.mana, tiles)


func _queued_building_id(cell: Vector2i) -> String:
	for city in cities:
		for item in city.queue:
			if item.is_building and item.cell == cell:
				return item.item_id
	return ""


func spell_skip(land_id: String, cell: Vector2i) -> String:
	if config != null and config.city_center_never_terraformed and city_at_cell(cell) != null:
		return SpellRules.SKIP_CENTER
	if land_id == "water" and config != null and config.skip_water_if_land_unit_present and _unit_at(cell) != null:
		return SpellRules.SKIP_UNIT
	return ""


## Live mana per turn for one player: the sum of CityRules.city_mana.
## A player with no cities gains 0. This is the rate the top bar shows.
func mana_per_turn(player: int) -> int:
	var total := 0
	for city in cities:
		if city.player == player:
			total += CityRules.city_mana(config, city)
	return total


## Sum of each owned city's food yield, the number its city panel shows. Food
## is not pooled; this is the top bar's empire total.
func food_per_turn(player: int) -> int:
	return _yield_total(player, "food")


## Sum of each owned city's production yield. Production is not pooled.
func production_per_turn(player: int) -> int:
	return _yield_total(player, "production")


func _yield_total(player: int, key: String) -> int:
	var total := 0
	for city in cities:
		if city.player == player:
			total += int(city_yields(city)[key])
	return total


func turns_until_border(city: MapCity) -> int:
	if city == null or _border_choices(city).is_empty():
		return -1
	return config.border_turns_per_growth - city.border_turns


func placement_tiles(city: MapCity, item_id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if city == null:
		return out
	for cell in territory_cells(city):
		if placement_reason(city, item_id, cell).is_empty():
			out.append(cell)
	return out


func placement_reason(city: MapCity, item_id: String, cell: Vector2i, ignore: MapCity.Item = null) -> String:
	if city == null:
		return REASON_CITY
	if not CityRules.is_building(item_id):
		return REASON_UNKNOWN
	if map == null or not map.in_bounds(cell):
		return REASON_BUILD_OFF_MAP
	if config.buildings_not_on_city_center and cell == city.cell:
		return REASON_CENTER
	if int(_city_tiles.get(cell, -1)) != city.id:
		return REASON_BORDERS
	if config.one_building_per_tile and _tile_reserved(cell, ignore):
		return REASON_OCCUPIED
	if map.land_at(cell) == "water":
		return REASON_WATER_BUILD
	return ""


func enqueue(city: MapCity, item_id: String, cell: Vector2i = NO_CELL) -> String:
	if city == null:
		return REASON_CITY
	var reason := _enqueue_reason(city, item_id, cell)
	if not reason.is_empty():
		return reason
	var item := MapCity.Item.new()
	item.item_id = item_id
	item.is_building = CityRules.is_building(item_id)
	if item.is_building:
		item.cell = cell
	city.queue.append(item)
	return ""


func cancel_queue(city: MapCity, index: int) -> void:
	if city == null or index < 0 or index >= city.queue.size():
		return
	if index == 0:
		city.production_stored = 0
	city.queue.remove_at(index)


func move_queue(city: MapCity, index: int, delta: int) -> void:
	if city == null:
		return
	var next := index + delta
	if index < 0 or next < 0 or index >= city.queue.size() or next >= city.queue.size():
		return
	var item: MapCity.Item = city.queue[index]
	city.queue.remove_at(index)
	city.queue.insert(next, item)


## Melee counter follows deals_counter, so Shield Bash can be melee and still
## deal none. A ranged ability counters when deals_counter is true, or when
## ranged_takes_no_counter is false. Shoot ships with deals_counter false, so
## the global flag still decides it.
func _ability_counters(ability: GameConfig.AbilityStats) -> bool:
	if ability.melee:
		return ability.deals_counter
	return ability.deals_counter or not config.ranged_takes_no_counter


## One step past `cell`, continuing the step from the unit through that cell.
## push_distance walks that same direction. Off the six axes, this is NO_CELL.
func push_destination(unit: PlayerState.UnitState, cell: Vector2i) -> Vector2i:
	return _away_cell(unit, cell, 1)


func _away_cell(unit: PlayerState.UnitState, cell: Vector2i, distance: int) -> Vector2i:
	if unit == null or distance < 1:
		return NO_CELL
	var step := Hex.offset_to_axial(cell) - Hex.offset_to_axial(unit.cell)
	var direction := -1
	for index in Hex.DIRECTIONS.size():
		if Hex.DIRECTIONS[index] == step:
			direction = index
			break
	if direction < 0:
		return NO_CELL
	var axial := Hex.offset_to_axial(cell)
	for _step_index in distance:
		axial = Hex.neighbor(axial, direction)
	return Hex.axial_to_offset(axial)


## Off the map, impassable land, any unit, or a city center. A building does
## not block, and fog does not block. A push is not a walk, so this checks
## water itself. It never captures.
func push_blocked(cell: Vector2i) -> bool:
	if map == null or config == null or not map.in_bounds(cell):
		return true
	var stats := config.land(map.land_at(cell))
	if not stats.passable or stats.move_cost < 0:
		return true
	if city_at_cell(cell) != null:
		return true
	return _unit_at(cell) != null


func _strike_strength(unit: PlayerState.UnitState, ability: GameConfig.AbilityStats) -> float:
	return float(config.unit(unit.unit_type).attack) * ability.damage_multiplier


func _blow(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, defender: PlayerState.UnitState) -> int:
	return Combat.damage(config, _strike_strength(attacker, ability), _defense_strength(defender))


## Counter uses the defender's modified strength against the strike's attack strength.
## The attacker's tile and Fortify do not change that number.
func _counter(defender: PlayerState.UnitState, attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats) -> int:
	return Combat.damage(config, _defense_strength(defender), _strike_strength(attacker, ability))


func _defense_strength(unit: PlayerState.UnitState) -> float:
	var defense := float(config.unit(unit.unit_type).defense)
	var on_hills := map != null and map.land_at(unit.cell) == "hills"
	return Combat.defender_strength(config, defense, on_hills, unit.fortified)


func _remove_if_dead(unit: PlayerState.UnitState) -> void:
	if unit == null or unit.max_hp <= 0 or unit.hp > 0:
		return
	_remove_unit(unit)


func _remove_unit(unit: PlayerState.UnitState) -> void:
	if unit == null or unit.owner < 0 or unit.owner >= players.size():
		return
	players[unit.owner].units.erase(unit)


func _tick_spells() -> void:
	for player in players:
		player.casts_this_turn = 0
		var next := {}
		for key in player.spell_cooldowns.keys():
			var left := int(player.spell_cooldowns[key]) - 1
			if left > 0:
				next[key] = left
		player.spell_cooldowns = next


func _tick_ability_cooldowns() -> void:
	for player in players:
		for unit in player.units:
			var next := {}
			for key in unit.ability_cooldowns.keys():
				var left := int(unit.ability_cooldowns[key]) - 1
				if left > 0:
					next[key] = left
			unit.ability_cooldowns = next


func _owned_by(player_index: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in owned_cells():
		if owner_at(cell) == player_index:
			out.append(cell)
	return out


func _tiles_in_range(spell_id: String, target: Vector2i, direction: int, owned: Array[Vector2i]) -> bool:
	var stats := config.spell(spell_id)
	var dist := SpellRules.nearest_owned_distance(target, owned)
	if dist < 0 or dist > stats.range:
		return false
	if config.only_target_must_be_in_range:
		return true
	for cell in affected_tiles(spell_id, target, direction):
		var cell_dist := SpellRules.nearest_owned_distance(cell, owned)
		if cell_dist < 0 or cell_dist > stats.range:
			return false
	return true


func _spell_revealed(player_index: int, cell: Vector2i) -> bool:
	if fog == null:
		return false
	return fog.sight(player_index, cell) != FogState.Sight.UNREVEALED


func _unit_at(cell: Vector2i) -> PlayerState.UnitState:
	for player in players:
		for unit in player.units:
			if unit.cell == cell:
				return unit
	return null


func _heal_idle_units() -> void:
	if config == null:
		return
	for player in players:
		for unit in player.units:
			if unit.max_hp <= 0:
				continue
			if config.heal_only_if_idle and unit.acted:
				continue
			unit.hp = mini(unit.max_hp, unit.hp + config.unit_heal)


## Flat damage for every unit standing on volcanic ground, after idle healing.
## A settler has no HP pool, so the hit removes them when kills are allowed.
## A city on the same tile does not change this. The city's own HP is not touched.
func _apply_volcanic_damage() -> void:
	if config == null or map == null or not config.volcanic_flat:
		return
	if config.volcanic_timing != "end_of_owner_turn" or config.volcanic_damage <= 0:
		return
	_open_focus_batch()
	var doomed: Array[PlayerState.UnitState] = []
	for player in players:
		for unit in player.units:
			if map.land_at(unit.cell) != "volcanic":
				continue
			var cell := unit.cell
			var owner := unit.owner
			if unit.max_hp <= 0:
				if config.volcanic_can_kill:
					doomed.append(unit)
					_note_focus(FOCUS_TERRAIN, cell, owner, "unit", true, config.volcanic_damage, 0)
				continue
			var before := unit.hp
			var next := maxi(0, unit.hp - config.volcanic_damage)
			if next <= 0 and not config.volcanic_can_kill:
				unit.hp = 1
			else:
				unit.hp = next
				if unit.hp <= 0:
					doomed.append(unit)
			if unit.hp < before:
				_note_focus(FOCUS_TERRAIN, cell, owner, "unit", unit.hp <= 0, before - unit.hp, unit.hp)
	var owners: Array[int] = []
	for unit in doomed:
		if not owners.has(unit.owner):
			owners.append(unit.owner)
		_remove_unit(unit)
	for index in owners:
		_eliminate_if_out(index)
	_finish_elimination_check()


## Hits the view may focus. Empty after a drain. Order is the order they happened.
func take_focus_notices() -> Array:
	var out: Array = _focus_notices.duplicate()
	_focus_notices.clear()
	return out


## One entry per successful cast, town threshold, or finished building.
## Empty after a drain. A rejected cast writes nothing.
func take_art_events() -> Array:
	var out: Array = _art_events.duplicate()
	_art_events.clear()
	return out


func _open_focus_batch() -> void:
	_focus_batch += 1


## Human victim on a tile the human can see right now. Anyone else's hit is dropped.
## hp_lost / hp_after are the values at the hit, so the view's flash and number
## do not read end-of-turn heal that runs after the notice is recorded.
func _note_focus(
	cause: String,
	cell: Vector2i,
	owner: int,
	kind: String,
	killed: bool,
	hp_lost: int,
	hp_after: int
) -> void:
	if owner != human_index or not _human_sees(cell):
		return
	_focus_seq += 1
	_focus_notices.append({
		"cause": cause,
		"cell": cell,
		"owner": owner,
		"kind": kind,
		"killed": killed,
		"hp_lost": hp_lost,
		"hp_after": hp_after,
		"batch": _focus_batch,
		"seq": _focus_seq,
	})


func _human_sees(cell: Vector2i) -> bool:
	if fog == null:
		return false
	return fog.unit_visible(human_index, cell)


## HP of every unit and city on the cast's tiles, before the land changes.
func _spell_watch(cells: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var seen_units := {}
	var seen_cities := {}
	for cell in cells:
		var here: Vector2i = cell
		for player in players:
			for unit in player.units:
				if unit.cell != here or seen_units.has(unit.id):
					continue
				seen_units[unit.id] = true
				rows.append({
					"id": unit.id,
					"hp": unit.hp,
					"cell": unit.cell,
					"owner": unit.owner,
					"kind": "unit",
				})
		var city := city_at_cell(here)
		if city != null and not seen_cities.has(city.id):
			seen_cities[city.id] = true
			rows.append({
				"id": city.id,
				"hp": city.hp,
				"cell": city.cell,
				"owner": city.player,
				"kind": "city",
			})
	return rows


func _note_spell_watch(rows: Array[Dictionary]) -> void:
	_open_focus_batch()
	for row in rows:
		var before := int(row["hp"])
		var now := _watched_hp(row)
		if now < before:
			var after := 0 if now < 0 else now
			_note_focus(FOCUS_SPELL, row["cell"], int(row["owner"]), str(row["kind"]), now <= 0, before - after, after)


func _watched_hp(row: Dictionary) -> int:
	if str(row["kind"]) == "city":
		var city := city_by_id(int(row["id"]))
		return city.hp if city != null else -1
	for player in players:
		for unit in player.units:
			if unit.id == int(row["id"]):
				return unit.hp
	return -1


func _water_destroys_building(land_id: String, cell: Vector2i) -> bool:
	return land_id == "water" and config != null and config.water_destroys_building and _building_at(cell) != null


func _building_at(cell: Vector2i) -> MapCity.Building:
	for city in cities:
		for building in city.buildings:
			if building.cell == cell:
				return building
	return null


## The tile just became water. A queued building aimed at it is always dropped,
## and stored production on a drowned head item is discarded. The finished
## building is removed only when water_destroys_building is true.
func _sink_tile(cell: Vector2i) -> void:
	if config == null:
		return
	for city in cities:
		if config.water_destroys_building:
			var kept: Array[MapCity.Building] = []
			for building in city.buildings:
				if building.cell != cell:
					kept.append(building)
			city.buildings = kept
		var index := 0
		while index < city.queue.size():
			var item: MapCity.Item = city.queue[index]
			if item.is_building and item.cell == cell:
				if index == 0:
					city.production_stored = 0
				city.queue.remove_at(index)
			else:
				index += 1


func _refresh_fog() -> void:
	if fog == null or config == null:
		return
	fog.recompute(_vision_sources())
	_note_contact()


func _vision_sources() -> Array:
	var sources: Array = []
	for player in players:
		for unit in player.units:
			sources.append({
				"player": player.index,
				"cell": unit.cell,
				"radius": config.unit_vision,
			})
	for city in cities:
		sources.append({
			"player": city.player,
			"cell": city.cell,
			"radius": city.radius + config.city_vision_beyond_border,
		})
	return sources


func _enter_cost_axial(axial: Vector2i) -> int:
	var cell := Hex.axial_to_offset(axial)
	if not map.in_bounds(cell):
		return -1
	var stats := config.land(map.land_at(cell))
	if not stats.passable or stats.move_cost < 0:
		return -1
	return stats.move_cost


func _blocked_axial(axial: Vector2i) -> bool:
	return not _can_enter(_moving, Hex.axial_to_offset(axial))


func _can_enter(unit: PlayerState.UnitState, cell: Vector2i) -> bool:
	if unit == null or config == null:
		return false
	# Capture is a move onto the tile. Spawn and friendly stacking stay one unit
	# per tile, so this exception is only live while pathfinding that move.
	if _entering_for_move and _military_on(cell) == null and (_would_capture_city(unit, cell) or _capturable_settler(unit, cell) != null):
		return true
	var city := city_at_cell(cell)
	if city != null and city.player != unit.owner:
		return false
	for player in players:
		for other in player.units:
			if other == unit or other.cell != cell:
				continue
			if other.owner != unit.owner or config.one_unit_per_tile:
				return false
	return true


func _ends_move_axial(axial: Vector2i) -> bool:
	if _moving == null:
		return false
	return capture_destination(_moving, Hex.axial_to_offset(axial))


func _can_capture_cities(unit: PlayerState.UnitState) -> bool:
	if unit == null or config == null or not config.melee_captures_city:
		return false
	return config.unit(unit.unit_type).can_capture


func _would_capture_city(unit: PlayerState.UnitState, cell: Vector2i) -> bool:
	if not _can_capture_cities(unit):
		return false
	var city := city_at_cell(cell)
	if city == null or city.player == unit.owner or city.hp > 0:
		return false
	return _military_on(cell) == null


func _capturable_settler(unit: PlayerState.UnitState, cell: Vector2i) -> PlayerState.UnitState:
	if unit == null or config == null or not config.capture_lone_settler:
		return null
	if not config.unit(unit.unit_type).combatant:
		return null
	var city := city_at_cell(cell)
	if city != null and city.player != unit.owner and not _would_capture_city(unit, cell):
		return null
	return _lone_enemy_settler(unit, cell)


func _lone_enemy_settler(unit: PlayerState.UnitState, cell: Vector2i) -> PlayerState.UnitState:
	var found: PlayerState.UnitState = null
	for player in players:
		for other in player.units:
			if other == unit or other.cell != cell:
				continue
			if other.owner == unit.owner or config.unit(other.unit_type).combatant:
				return null
			if found != null:
				return null
			found = other
	return found


func _friendly_at(unit: PlayerState.UnitState, cell: Vector2i) -> PlayerState.UnitState:
	if unit == null or unit.owner < 0 or unit.owner >= players.size():
		return null
	for other in players[unit.owner].units:
		if other.cell == cell:
			return other
	return null


func _military_on(cell: Vector2i) -> PlayerState.UnitState:
	if config == null:
		return null
	for player in players:
		for other in player.units:
			if other.cell == cell and config.unit(other.unit_type).combatant:
				return other
	return null


func _capture_settler(taker: PlayerState.UnitState, settler: PlayerState.UnitState) -> void:
	var previous := settler.owner
	if previous >= 0 and previous < players.size():
		players[previous].units.erase(settler)
	settler.owner = taker.owner
	players[taker.owner].units.append(settler)
	if config != null:
		_add_grievance(taker.owner, previous, config.ai_attitude_grievance_kill)


func _apply_city_capture(taker: PlayerState.UnitState, city: MapCity) -> void:
	var loser := city.player
	var winner := taker.owner
	if config != null:
		_add_grievance(winner, loser, config.ai_attitude_grievance_city_capture)
	var before_loser := max_casts(loser)
	var before_winner := max_casts(winner)
	city.player = taker.owner
	city.population = maxi(config.capture_population_min, city.population - config.capture_population_loss)
	city.hp = clampi(roundi(float(city.max_hp) * config.capture_hp_fraction), 0, city.max_hp)
	city.queue.clear()
	city.production_stored = 0
	city.attacked = false
	for cell in territory_cells(city):
		_owners[cell] = taker.owner
	_note_spell_cap(loser, before_loser, "lost")
	_note_spell_cap(winner, before_winner, "captured")


func _heal_cities() -> void:
	if config == null:
		return
	for city in cities:
		var skip := config.city_heals_if_not_attacked and city.attacked
		if not skip:
			city.hp = mini(city.max_hp, city.hp + config.city_heal)
		city.attacked = false


func _city_blow(attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats, city: MapCity) -> int:
	return Combat.damage(config, _strike_strength(attacker, ability), _city_defense_strength(city))


func _city_counter(city: MapCity, attacker: PlayerState.UnitState, ability: GameConfig.AbilityStats) -> int:
	return Combat.damage(config, _city_defense_strength(city), _strike_strength(attacker, ability))


func _city_defense_strength(city: MapCity) -> float:
	var on_hills := map != null and map.land_at(city.cell) == "hills"
	return Combat.defender_strength(config, float(config.city_defense), on_hills, false)


## First free passable non-volcanic tile, preferring the anchor, then nearer tiles, then smaller q, then smaller r.
func _open_start_cell(player: int, type: String, anchor: Vector2i) -> Vector2i:
	if _start_land_ok(map, anchor) and _can_spawn_at(player, type, anchor):
		return anchor
	var tiles: Array[Vector2i] = []
	for row in map.height:
		for col in map.width:
			var cell := Vector2i(col, row)
			if cell != anchor:
				tiles.append(cell)
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return CityRules.prefer_near(a, b, anchor)
	)
	for cell in tiles:
		if _start_land_ok(map, cell) and _can_spawn_at(player, type, cell):
			return cell
	return NO_CELL


func _claim(city: MapCity) -> void:
	for hex in Hex.disk(Hex.offset_to_axial(city.cell), city.radius):
		_claim_cell(city, Hex.axial_to_offset(hex))


func _claim_cell(city: MapCity, cell: Vector2i) -> void:
	if map == null or not map.in_bounds(cell):
		return
	if _owners.has(cell) and not config.can_claim_owned_tiles:
		return
	if map.land_at(cell) == "water" and not config.borders_can_claim_water:
		return
	_owners[cell] = city.player
	_city_tiles[cell] = city.id


func _resolve_city(city: MapCity) -> int:
	var snapshot: Dictionary = city_yields(city)
	var before_pop := city.population
	CityRules.apply_growth(config, city, int(snapshot["food"]))
	if before_pop < TOWN_POPULATION and city.population >= TOWN_POPULATION:
		_art_events.append({"cat": "town", "cell": city.cell})
	_apply_production(city, int(snapshot["production"]))
	_expand_borders(city)
	return int(snapshot["mana"])


func _apply_production(city: MapCity, production: int) -> void:
	if city.queue.is_empty():
		city.production_stored = 0
		return
	city.production_stored += production
	var guard := 0
	while not city.queue.is_empty() and guard < 32:
		guard += 1
		var item: MapCity.Item = city.queue[0]
		var cost := CityRules.item_cost(config, item.item_id)
		if cost < 0:
			city.queue.pop_front()
			continue
		if not _can_finish(city, item):
			if cost > 0:
				city.production_stored = mini(city.production_stored, cost)
			return
		if cost > 0 and city.production_stored < cost:
			return
		if cost > 0:
			city.production_stored -= cost
		if not _finish_item(city, item):
			city.production_stored += cost
			if cost > 0:
				city.production_stored = mini(city.production_stored, cost)
			return
		city.queue.pop_front()


func _can_finish(city: MapCity, item: MapCity.Item) -> bool:
	if item.is_building:
		return placement_reason(city, item.item_id, item.cell, item).is_empty()
	if not config.units.has(item.item_id):
		return false
	var stats := config.unit(item.item_id)
	if stats.min_city_size > 0 and city.population < stats.min_city_size:
		return false
	if config.settler_population_taken_when_finished and stats.population_cost > 0:
		if city.population - stats.population_cost < config.starve_population_min:
			return false
	return _spawn_cell(city, item.item_id) != NO_CELL


func _finish_item(city: MapCity, item: MapCity.Item) -> bool:
	if item.is_building:
		if not placement_reason(city, item.item_id, item.cell, item).is_empty():
			return false
		var building := MapCity.Building.new()
		building.kind = item.item_id
		building.cell = item.cell
		city.buildings.append(building)
		_art_events.append({"cat": "building", "cell": item.cell, "building": item.item_id})
		return true
	var dest := _spawn_cell(city, item.item_id)
	if dest == NO_CELL:
		return false
	var stats := config.unit(item.item_id)
	var spent := 0
	if config.settler_population_taken_when_finished and stats.population_cost > 0:
		spent = stats.population_cost
		city.population -= spent
	var unit := spawn_unit(city.player, item.item_id, dest)
	if unit == null:
		city.population += spent
		return false
	return true


func _spawn_cell(city: MapCity, type: String) -> Vector2i:
	if config.spawn_on_city_center and _can_spawn_at(city.player, type, city.cell):
		return city.cell
	if not config.spawn_nearest_free_if_blocked:
		return NO_CELL
	var tiles := territory_cells(city)
	var center := city.cell
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return CityRules.prefer_near(a, b, center)
	)
	for cell in tiles:
		if cell == center:
			continue
		if _can_spawn_at(city.player, type, cell):
			return cell
	return NO_CELL


func _can_spawn_at(player: int, type: String, cell: Vector2i) -> bool:
	if config == null or map == null or not config.units.has(type):
		return false
	if not map.is_passable(cell, config):
		return false
	var ghost := PlayerState.UnitState.new()
	ghost.unit_type = type
	ghost.owner = player
	ghost.cell = cell
	return _can_enter(ghost, cell)


func _expand_borders(city: MapCity) -> void:
	city.border_turns += 1
	if city.border_turns < config.border_turns_per_growth:
		return
	city.border_turns = 0
	var picks := _border_choices(city)
	if picks.is_empty():
		return
	var cell := picks[0]
	_claim_cell(city, cell)
	var dist := Hex.distance(Hex.offset_to_axial(city.cell), Hex.offset_to_axial(cell))
	if dist > city.radius:
		city.radius = mini(dist, config.border_max_radius)


func _border_choices(city: MapCity) -> Array[Vector2i]:
	return CityRules.border_candidates(config, map, city, territory_cells(city), Callable(self, "owner_at"))


func _enqueue_reason(city: MapCity, item_id: String, cell: Vector2i) -> String:
	if CityRules.is_building(item_id):
		return placement_reason(city, item_id, cell)
	if not config.units.has(item_id):
		return REASON_UNKNOWN
	var stats := config.unit(item_id)
	if stats.min_city_size > 0 and city.population < stats.min_city_size:
		return "City must be size %d+" % stats.min_city_size
	return ""


func _tile_reserved(cell: Vector2i, ignore: MapCity.Item = null) -> bool:
	for city in cities:
		for building in city.buildings:
			if building.cell == cell:
				return true
		for item in city.queue:
			if item == ignore:
				continue
			if item.is_building and item.cell == cell:
				return true
	return false


func _next_city_name(player: int) -> String:
	var index := 0
	for city in cities:
		if city.player == player:
			index += 1
	if player < 0 or player >= config.city_names.size():
		return "City %d" % [index + 1]
	var names := config.city_names[player] as PackedStringArray
	if names.is_empty():
		return "City %d" % [index + 1]
	if index < names.size():
		return names[index]
	return "%s %d" % [names[names.size() - 1], index + 1]
