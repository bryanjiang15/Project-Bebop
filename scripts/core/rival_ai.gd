class_name RivalAI
extends RefCounted

## One player's turn. Calls GameSetup only. No search.
## Personality is GameConfig.ai_effective: six multipliers on the acting rival.
## A second layer picks one strategic goal per play. _goal() stays the per-unit
## tactical target. Followers add a step bonus on top of the one-ply move score.
## The same board, config, and profiles always pick the same actions. Scores are integers.
## A negative score is not taken. Ties keep the earlier candidate: ability order,
## then axial q, then axial r.

const NO_CELL := Vector2i(-999999, -999999)
const GOAL_EXPAND := "expand"
const GOAL_ATTACK_CITY := "attack_city"
const GOAL_HUNT_ARMY := "hunt_army"
const GOAL_DEFEND := "defend"
const GOAL_EXPLORE := "explore"
## Tie-break only. A higher score still wins.
const GOAL_TIE_ORDER: PackedStringArray = ["defend", "attack_city", "hunt_army", "expand", "explore"]
const GOAL_PICKED := "picked"
const GOAL_HELD := "held"
const GOAL_DROPPED_GONE := "dropped_gone"
const GOAL_DROPPED_UNREACHABLE := "dropped_unreachable"
const GOAL_DROPPED_DONE := "dropped_done"
const GOAL_EARLY_SWITCH := "early_switch_threat"
## Fill order for the army. Membership is units.<type>.combatant, so a type
## that is not a combatant drops out and a new combatant joins the end.
const _FILL_ORDER: PackedStringArray = ["warrior", "archer", "scout"]
## Placement order for an empty queue that is not training a unit. Membership
## is CityRules.BUILDING_IDS. A new building id joins the end.
const _BUILD_ORDER: PackedStringArray = ["granary", "lumber_mill", "mana_well"]


static func play(setup: GameSetup, player: int) -> void:
	if setup == null or setup.result != null or setup.config == null or not setup.config.ai_enabled:
		return
	if player < 0 or player >= setup.players.size():
		return
	if setup.players[player].eliminated:
		return
	_select_goal(setup, player)
	_act_units(setup, player)
	if setup.result != null:
		return
	_produce(setup, player)
	if setup.result != null:
		return
	_cast(setup, player)


static func _act_units(setup: GameSetup, player: int) -> void:
	var ids: Array[int] = []
	for unit in setup.players[player].units:
		ids.append(unit.id)
	ids.sort()
	for id in ids:
		if setup.result != null:
			return
		var unit := _unit_by_id(setup, player, id)
		if unit == null:
			continue
		_act_unit(setup, unit)


static func _act_unit(setup: GameSetup, unit: PlayerState.UnitState) -> void:
	var guard := 0
	while guard < setup.config.ai_max_unit_steps and setup.result == null and setup.players[unit.owner].units.has(unit):
		guard += 1
		# Fortify survives the refill on purpose: it is a stance, and the human
		# can still walk it off. AP is what ends the unit's turn. Leaving the
		# order in place made a rival fortify once and then never move again.
		if unit.ap <= 0:
			return
		var action := _best_action(setup, unit)
		if int(action["score"]) <= 0:
			if setup.fortify_unit(unit):
				return
			if setup.skip_unit(unit):
				return
			# A sprinted scout with nowhere to walk still ends the player turn.
			return
		if not _apply(setup, unit, action):
			return


static func _best_action(setup: GameSetup, unit: PlayerState.UnitState) -> Dictionary:
	var best := {"score": 0, "kind": "", "ability": "", "cell": unit.cell}
	if unit.movement_only:
		_consider_moves(setup, unit, best)
		return best
	for ability_id in setup.unit_abilities(unit):
		if not setup.ability_block_reason(unit, ability_id).is_empty():
			continue
		var ability := setup.config.ability(ability_id)
		if ability.effect == "move":
			_consider(best, _sprint_score(setup, unit, ability_id), "ability", ability_id, unit.cell)
			continue
		if ability.effect != "damage":
			continue
		var targets: Array[Vector2i] = setup.ability_targets(unit, ability_id)
		_sort_cells(targets)
		for cell in targets:
			var preview := setup.ability_preview(unit, ability_id, cell)
			if not bool(preview["ok"]):
				continue
			_consider(best, _attack_score(setup, preview), "ability", ability_id, cell)
	if unit.unit_type == "settler" and setup.can_found(unit).is_empty() and _good_found(setup, unit, unit.cell):
		_consider(best, setup.config.ai_effective(unit.owner, "weight_found"), "found", "", unit.cell)
	_consider_moves(setup, unit, best)
	return best


static func _consider(best: Dictionary, score: int, kind: String, ability_id: String, cell: Vector2i) -> void:
	if score <= int(best["score"]):
		return
	best["score"] = score
	best["kind"] = kind
	best["ability"] = ability_id
	best["cell"] = cell


static func _consider_moves(setup: GameSetup, unit: PlayerState.UnitState, best: Dictionary) -> void:
	var goal := _goal(setup, unit)
	var origin := Hex.offset_to_axial(unit.cell)
	var origin_dist := 999999
	if goal != NO_CELL:
		origin_dist = Hex.distance(origin, Hex.offset_to_axial(goal))
	var cells: Array[Vector2i] = []
	for key in setup.reachable_tiles(unit).keys():
		cells.append(key as Vector2i)
	_sort_cells(cells)
	for cell in cells:
		if _step_kills(setup, unit, cell):
			continue
		var score := 0
		if setup.capture_destination(unit, cell):
			score = setup.config.ai_effective(unit.owner, "weight_capture")
		elif goal != NO_CELL:
			var gain := origin_dist - Hex.distance(Hex.offset_to_axial(cell), Hex.offset_to_axial(goal))
			if gain > 0:
				score = setup.config.ai_weight_closer * gain
		if setup.map.land_at(cell) == "volcanic":
			score -= setup.config.ai_weight_volcanic
		# A negative one-ply score still rejects the step. The bonus cannot rescue it.
		if score >= 0:
			score += _step_bonus(setup, unit, unit.cell, cell)
		_consider(best, score, "move", "", cell)


static func _apply(setup: GameSetup, unit: PlayerState.UnitState, action: Dictionary) -> bool:
	var kind := str(action["kind"])
	var cell: Vector2i = action["cell"]
	if kind == "found":
		var city := setup.found_city(unit)
		if city == null:
			return false
		var state := setup.players[unit.owner].goal
		if state != null and state.goal_type == GOAL_EXPAND:
			state.founded = true
		return true
	if kind == "move":
		return setup.move_unit(unit, cell)
	if kind == "ability":
		return setup.use_ability(unit, str(action["ability"]), cell).is_empty()
	return false


static func _attack_score(setup: GameSetup, preview: Dictionary) -> int:
	var score := 0
	var hits: Array = preview["hits"]
	for hit in hits:
		var cell: Vector2i = hit["cell"]
		var damage := int(hit["damage"])
		var counter := int(hit["counter"])
		var unit := setup._unit_at(cell)
		if unit != null:
			score += damage * setup.config.ai_weight_damage
			if unit.max_hp <= 0 or damage >= unit.hp:
				score += setup.config.ai_weight_kill
		else:
			var city := setup.city_at_cell(cell)
			if city != null:
				score += damage * setup.config.ai_weight_city_damage
				if damage >= city.hp:
					score += setup.config.ai_weight_kill
		score -= counter * setup.config.ai_weight_counter
	if bool(preview["push"]) and bool(preview["push_open"]):
		score += setup.config.ai_weight_open_push
	return score


static func _sprint_score(setup: GameSetup, unit: PlayerState.UnitState, ability_id: String) -> int:
	var tactical := _sprint_toward(setup, unit, ability_id, _goal(setup, unit))
	var bonus := 0
	var strategic := _followed_target(setup, unit)
	if strategic != NO_CELL and tactical >= 0:
		var gained := _sprint_gain(setup, unit, ability_id, strategic)
		if gained > 0:
			bonus = setup.config.ai_goal_step_bonus * gained
	if tactical < 0:
		return tactical
	return tactical + bonus


## One-ply Sprint value toward `goal`. 0 when Sprint does not open a strictly closer tile.
static func _sprint_toward(setup: GameSetup, unit: PlayerState.UnitState, ability_id: String, goal: Vector2i) -> int:
	var gained := _sprint_gain(setup, unit, ability_id, goal)
	if gained <= 0:
		return 0
	return setup.config.ai_weight_sprint + setup.config.ai_weight_closer * gained


## Hexes Sprint's new reach closes past the tiles already reachable. 0 when it does not help.
static func _sprint_gain(setup: GameSetup, unit: PlayerState.UnitState, ability_id: String, goal: Vector2i) -> int:
	if goal == NO_CELL:
		return 0
	var now := setup.reachable_tiles(unit)
	var later := setup.move_reach_preview(unit, ability_id)
	if later.is_empty():
		return 0
	var now_cell := _closest(now, goal, unit.cell)
	var later_cell := _closest(later, goal, unit.cell)
	var now_dist := Hex.distance(Hex.offset_to_axial(now_cell), Hex.offset_to_axial(goal))
	var later_dist := Hex.distance(Hex.offset_to_axial(later_cell), Hex.offset_to_axial(goal))
	if later_dist >= now_dist or now.has(later_cell):
		return 0
	return now_dist - later_dist


static func _closest(tiles: Dictionary, goal: Vector2i, fallback: Vector2i) -> Vector2i:
	var best := fallback
	var best_dist := Hex.distance(Hex.offset_to_axial(fallback), Hex.offset_to_axial(goal))
	var found := false
	for key in tiles.keys():
		var cell := key as Vector2i
		var dist := Hex.distance(Hex.offset_to_axial(cell), Hex.offset_to_axial(goal))
		if not found or dist < best_dist or (dist == best_dist and _cell_before(cell, best)):
			best = cell
			best_dist = dist
			found = true
	return best


static func _goal(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	if unit.unit_type == "settler":
		var spot := _found_goal(setup, unit)
		if spot != NO_CELL and spot != unit.cell:
			return spot
		if setup.config.ai_obeys_fog:
			return _explore_goal(setup, unit)
		return NO_CELL
	var victim := _enemy_goal(setup, unit)
	if victim != NO_CELL:
		return victim
	if setup.config.unit(unit.unit_type).can_capture:
		var city := _city_goal(setup, unit, true)
		if city != NO_CELL:
			return city
	var siege := _city_goal(setup, unit, false)
	if siege != NO_CELL:
		return siege
	if setup.config.ai_obeys_fog:
		return _explore_goal(setup, unit)
	return NO_CELL


static func _enemy_goal(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var best_hp := 999999
	for player in setup.players:
		if player.index == unit.owner or player.eliminated:
			continue
		for other in player.units:
			if not _sees_unit(setup, unit.owner, other):
				continue
			var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(other.cell))
			var hp := other.hp if other.max_hp > 0 else 0
			var better := dist < best_dist or (dist == best_dist and hp < best_hp) or (dist == best_dist and hp == best_hp and (best == NO_CELL or _cell_before(other.cell, best)))
			if better:
				best = other.cell
				best_dist = dist
				best_hp = hp
	return best


static func _city_goal(setup: GameSetup, unit: PlayerState.UnitState, zero_only: bool) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	for city in setup.cities:
		if city.player == unit.owner:
			continue
		if zero_only and city.hp > 0:
			continue
		if not _knows(setup, unit.owner, city.cell):
			continue
		var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(city.cell))
		if dist < best_dist or (dist == best_dist and (best == NO_CELL or _cell_before(city.cell, best))):
			best = city.cell
			best_dist = dist
	return best


static func _found_goal(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var origin := Hex.offset_to_axial(unit.cell)
	for hex in Hex.disk(origin, setup.config.ai_found_radius):
		var cell := Hex.axial_to_offset(hex)
		if not _good_found(setup, unit, cell):
			continue
		var dist := Hex.distance(origin, hex)
		if dist < best_dist or (dist == best_dist and (best == NO_CELL or _cell_before(cell, best))):
			best = cell
			best_dist = dist
	return best


static func _explore_goal(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var best_ahead := 999999
	var origin := Hex.offset_to_axial(unit.cell)
	# Equal-distance unseen tiles used to keep the westernmost axial cell, so
	# every warrior walked to the west edge and sat there. The heading is a
	# compass direction from the nearest city, so it does not flip after the
	# unit passes the middle of the map.
	var ahead := origin
	var heading := _explore_heading(setup, unit)
	var radius: int = setup.config.ai_explore_radius
	for _step in radius:
		ahead = Hex.neighbor(ahead, heading)
	for hex in Hex.disk(origin, radius):
		var cell := Hex.axial_to_offset(hex)
		if not setup.map.in_bounds(cell):
			continue
		if setup.fog.sight(unit.owner, cell) != FogState.Sight.UNREVEALED:
			continue
		var dist := Hex.distance(origin, hex)
		var ahead_dist := Hex.distance(hex, ahead)
		var closer := dist < best_dist
		var ahead_tie := dist == best_dist and ahead_dist < best_ahead
		var axial_tie := dist == best_dist and ahead_dist == best_ahead and (best == NO_CELL or _cell_before(cell, best))
		if closer or ahead_tie or axial_tie:
			best = cell
			best_dist = dist
			best_ahead = ahead_dist
	return best


static func _explore_heading(setup: GameSetup, unit: PlayerState.UnitState) -> int:
	var origin := _nearest_city_axial(setup, unit)
	if origin == NO_CELL:
		return posmod(unit.id, 6)
	var middle := Hex.offset_to_axial(Vector2i(setup.map.width / 2, setup.map.height / 2))
	var best := 0
	var best_dist := 999999
	for dir in 6:
		var dist := Hex.distance(Hex.neighbor(origin, dir), middle)
		if dist < best_dist:
			best = dir
			best_dist = dist
	return best


static func _nearest_city_axial(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var origin := Hex.offset_to_axial(unit.cell)
	for city in setup.cities:
		if city.player != unit.owner:
			continue
		var dist := Hex.distance(origin, Hex.offset_to_axial(city.cell))
		if dist < best_dist or (dist == best_dist and (best == NO_CELL or _cell_before(city.cell, best))):
			best = city.cell
			best_dist = dist
	if best == NO_CELL:
		return NO_CELL
	return Hex.offset_to_axial(best)


static func _good_found(setup: GameSetup, unit: PlayerState.UnitState, cell: Vector2i) -> bool:
	return _found_site_ok(setup, unit.owner, cell, unit)


## Found rules from ticket 16. `self_unit` is ignored when it already stands on `cell`.
static func _found_site_ok(setup: GameSetup, player: int, cell: Vector2i, self_unit: PlayerState.UnitState) -> bool:
	if not setup.map.in_bounds(cell) or not setup.map.is_passable(cell, setup.config):
		return false
	var land := setup.map.land_at(cell)
	if land == "water" or land == "volcanic":
		return false
	var owner := setup.owner_at(cell)
	if owner != -1 and owner != player:
		return false
	var other := setup._unit_at(cell)
	if other != null and other != self_unit:
		return false
	var axial := Hex.offset_to_axial(cell)
	for city in setup.cities:
		if Hex.distance(axial, Hex.offset_to_axial(city.cell)) < setup.config.city_min_distance:
			return false
	return not _threatened(setup, player, cell)


static func _threatened(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	var radius: int = setup.config.ai_settle_threat
	if radius < 0:
		return false
	var axial := Hex.offset_to_axial(cell)
	for other in setup.players:
		if other.index == player or other.eliminated:
			continue
		for unit in other.units:
			if not setup.config.unit(unit.unit_type).combatant:
				continue
			if not _sees_unit(setup, player, unit):
				continue
			if Hex.distance(axial, Hex.offset_to_axial(unit.cell)) <= radius:
				return true
	return false


static func _produce(setup: GameSetup, player: int) -> void:
	var military := _military_count(setup, player)
	var settler_busy := _settler_pending(setup, player)
	var cities := 0
	for city in setup.cities:
		if city.player == player:
			cities += 1
	for city in setup.cities:
		if city.player != player or not city.queue.is_empty():
			continue
		var item := ""
		if military < setup.config.ai_effective(player, "military_target"):
			item = _next_military(setup, player)
			military += 1
		elif cities == 1 and not settler_busy and city.population >= setup.config.unit("settler").min_city_size:
			item = "settler"
			settler_busy = true
		else:
			item = _building_choice(setup, city)
			if item.is_empty():
				item = _next_military(setup, player)
				military += 1
		if item.is_empty():
			continue
		if CityRules.is_building(item):
			var plot := _building_plot(setup, city, item)
			if plot == NO_CELL:
				continue
			setup.enqueue(city, item, plot)
		else:
			setup.enqueue(city, item)


static func _military_count(setup: GameSetup, player: int) -> int:
	var count := 0
	for unit in setup.players[player].units:
		if setup.config.unit(unit.unit_type).combatant:
			count += 1
	for city in setup.cities:
		if city.player != player:
			continue
		for item in city.queue:
			if not item.is_building and setup.config.units.has(item.item_id) and setup.config.unit(item.item_id).combatant:
				count += 1
	return count


static func _settler_pending(setup: GameSetup, player: int) -> bool:
	for unit in setup.players[player].units:
		if unit.unit_type == "settler":
			return true
	for city in setup.cities:
		if city.player != player:
			continue
		for item in city.queue:
			if item.item_id == "settler":
				return true
	return false


static func _military_types(setup: GameSetup) -> PackedStringArray:
	var out := PackedStringArray()
	for type in _FILL_ORDER:
		if _is_combatant(setup, type):
			out.append(type)
	for type in GameConfig.UNIT_IDS:
		if out.has(type):
			continue
		if _is_combatant(setup, type):
			out.append(type)
	return out


static func _is_combatant(setup: GameSetup, type: String) -> bool:
	return setup.config.units.has(type) and setup.config.unit(type).combatant


static func _next_military(setup: GameSetup, player: int) -> String:
	var types := _military_types(setup)
	if types.is_empty():
		return ""
	var have := {}
	for type in types:
		have[type] = 0
	for unit in setup.players[player].units:
		if have.has(unit.unit_type):
			have[unit.unit_type] = int(have[unit.unit_type]) + 1
	for city in setup.cities:
		if city.player != player:
			continue
		for item in city.queue:
			if have.has(item.item_id):
				have[item.item_id] = int(have[item.item_id]) + 1
	for type in types:
		if int(have.get(type, 0)) == 0:
			return type
	return types[0]


static func _building_types() -> PackedStringArray:
	var out := PackedStringArray()
	for type in _BUILD_ORDER:
		if CityRules.BUILDING_IDS.has(type):
			out.append(type)
	for type in CityRules.BUILDING_IDS:
		if not out.has(type):
			out.append(type)
	return out


static func _building_choice(setup: GameSetup, city: MapCity) -> String:
	for item_id in _building_types():
		if item_id == "lumber_mill":
			if _mill_plot(setup, city) == NO_CELL:
				continue
		elif setup.placement_tiles(city, item_id).is_empty():
			continue
		return item_id
	return ""


static func _building_plot(setup: GameSetup, city: MapCity, item_id: String) -> Vector2i:
	if item_id == "lumber_mill":
		var forested := _mill_plot(setup, city)
		if forested != NO_CELL:
			return forested
	var tiles: Array[Vector2i] = setup.placement_tiles(city, item_id)
	if tiles.is_empty():
		return NO_CELL
	_sort_cells(tiles)
	return tiles[0]


static func _mill_plot(setup: GameSetup, city: MapCity) -> Vector2i:
	var tiles: Array[Vector2i] = setup.placement_tiles(city, "lumber_mill")
	_sort_cells(tiles)
	var best := NO_CELL
	var best_forests := 0
	for cell in tiles:
		var forests := _forest_neighbors(setup, cell)
		if forests > best_forests:
			best = cell
			best_forests = forests
	return best


static func _forest_neighbors(setup: GameSetup, cell: Vector2i) -> int:
	var count := 0
	for hex in Hex.neighbors(Hex.offset_to_axial(cell)):
		var other := Hex.axial_to_offset(hex)
		if setup.map.in_bounds(other) and setup.map.land_at(other) == "forest":
			count += 1
	return count


static func _cast(setup: GameSetup, player: int) -> void:
	var guard := 0
	var cap := setup.max_casts(player)
	while guard < cap:
		guard += 1
		var used := setup.players[player].casts_this_turn
		if used >= setup.max_casts(player):
			return
		var best_score := 0
		var best_spell := ""
		var best_cell := NO_CELL
		var best_dir := 0
		for spell_id in GameConfig.SPELL_IDS:
			if not setup.spell_block_reason(player, spell_id).is_empty():
				continue
			var stats := setup.config.spell(spell_id)
			var dirs := 1
			if stats.shape == "line":
				dirs = 6
			for cell in _spell_cells(setup, player, stats.range):
				for dir in dirs:
					var preview := setup.spell_preview(player, spell_id, cell, dir)
					if not str(preview["reason"]).is_empty():
						continue
					var score := _spell_score(setup, player, stats.land, preview)
					if score > best_score:
						best_score = score
						best_spell = spell_id
						best_cell = cell
						best_dir = dir
		if best_spell.is_empty() or best_score < setup.config.ai_min_spell_score:
			return
		setup.cast_spell(player, best_spell, best_cell, best_dir)
		if setup.players[player].casts_this_turn == used:
			return


static func _spell_cells(setup: GameSetup, player: int, spell_range: int) -> Array[Vector2i]:
	var seen := {}
	var cells: Array[Vector2i] = []
	for owned in setup.owned_cells():
		if setup.owner_at(owned) != player:
			continue
		for hex in Hex.disk(Hex.offset_to_axial(owned), spell_range):
			var cell := Hex.axial_to_offset(hex)
			if not setup.map.in_bounds(cell) or seen.has(cell):
				continue
			if setup.config.ai_obeys_fog and setup.fog.sight(player, cell) == FogState.Sight.UNREVEALED:
				continue
			seen[cell] = true
			cells.append(cell)
	_sort_cells(cells)
	return cells


static func _spell_score(setup: GameSetup, player: int, land_id: String, preview: Dictionary) -> int:
	var tiles: Array = preview["tiles"]
	var changed: Array = preview["changed"]
	if changed.is_empty() or _suicidal(setup, player, land_id, tiles, changed):
		return 0
	var improve := setup.config.ai_improve_lands.has(land_id)
	var worsen := setup.config.ai_worsen_lands.has(land_id)
	var score := 0
	for cell in changed:
		var here: Vector2i = cell
		var owner := setup.owner_at(here)
		if improve and (owner == player or (owner == -1 and _near_own_city(setup, player, here))):
			score += setup.config.ai_effective(player, "weight_improve")
		elif improve and owner != player and owner != -1:
			score -= setup.config.ai_effective(player, "weight_improve")
		elif worsen and owner != player and owner != -1:
			score += setup.config.ai_effective(player, "weight_worsen")
		elif worsen and owner == player:
			score -= setup.config.ai_effective(player, "weight_worsen")
	return score


static func _suicidal(setup: GameSetup, player: int, land_id: String, tiles: Array, changed: Array) -> bool:
	if land_id == "water":
		for cell in tiles:
			var here: Vector2i = cell
			var unit := setup._unit_at(here)
			if unit != null and unit.owner == player:
				return true
			var city := setup.city_at_cell(here)
			if city != null and city.player == player:
				return true
	if land_id == "volcanic":
		for cell in changed:
			var here: Vector2i = cell
			var unit := setup._unit_at(here)
			if unit != null and unit.owner == player and _volcanic_kills(setup, unit):
				return true
	return false


static func _near_own_city(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	var axial := Hex.offset_to_axial(cell)
	for city in setup.cities:
		if city.player != player:
			continue
		if Hex.distance(axial, Hex.offset_to_axial(city.cell)) <= setup.config.border_max_radius + 1:
			return true
	return false


static func _step_kills(setup: GameSetup, unit: PlayerState.UnitState, cell: Vector2i) -> bool:
	if setup.map.land_at(cell) != "volcanic":
		return false
	if not setup.config.volcanic_can_kill or setup.config.volcanic_damage <= 0:
		return false
	if unit.max_hp <= 0:
		return true
	# The step sets acted, so End Turn does not heal before the hit.
	return unit.hp - setup.config.volcanic_damage <= 0


static func _volcanic_kills(setup: GameSetup, unit: PlayerState.UnitState) -> bool:
	if not setup.config.volcanic_can_kill or setup.config.volcanic_damage <= 0:
		return false
	if unit.max_hp <= 0:
		return true
	var hp := unit.hp
	if not unit.acted and setup.config.heal_only_if_idle:
		hp = mini(unit.max_hp, hp + setup.config.unit_heal)
	return hp - setup.config.volcanic_damage <= 0


static func _sees_unit(setup: GameSetup, player: int, unit: PlayerState.UnitState) -> bool:
	if not setup.config.ai_obeys_fog:
		return true
	return setup.fog.unit_visible(player, unit.cell)


static func _knows(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	if not setup.config.ai_obeys_fog:
		return true
	return setup.fog.sight(player, cell) != FogState.Sight.UNREVEALED


static func _unit_by_id(setup: GameSetup, player: int, id: int) -> PlayerState.UnitState:
	for unit in setup.players[player].units:
		if unit.id == id:
			return unit
	return null


static func _sort_cells(cells: Array[Vector2i]) -> void:
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _cell_before(a, b))


static func _cell_before(a: Vector2i, b: Vector2i) -> bool:
	var aa := Hex.offset_to_axial(a)
	var bb := Hex.offset_to_axial(b)
	if aa.x != bb.x:
		return aa.x < bb.x
	return aa.y < bb.y


## One strategic goal for this play. Units still choose with the one-ply scorer.
static func _select_goal(setup: GameSetup, player: int) -> void:
	var state := setup.players[player].goal
	if state == null:
		state = PlayerState.GoalState.new()
		setup.players[player].goal = state
	var continuing := not state.goal_type.is_empty()
	if continuing:
		state.turns_held += 1
	var scored := _score_goals(setup, player)
	if not continuing:
		_pick_goal(setup, player, state, scored)
		return
	var drop := _goal_drop_reason(setup, player, state)
	if not drop.is_empty():
		_emit_goal(setup, player, state, drop, scored)
		_clear_goal(state)
		_pick_goal(setup, player, state, scored)
		return
	if state.goal_type != GOAL_DEFEND and scored.has(GOAL_DEFEND):
		_emit_goal(setup, player, state, GOAL_EARLY_SWITCH, scored)
		_assign_goal(state, GOAL_DEFEND, scored[GOAL_DEFEND])
		_emit_goal(setup, player, state, GOAL_PICKED, scored)
		return
	var winner := _winning_goal(scored, state.goal_type)
	var keep := state.turns_held < setup.config.ai_goal_min_turns or winner == state.goal_type
	if keep:
		if not scored.has(state.goal_type):
			_emit_goal(setup, player, state, GOAL_DROPPED_GONE, scored)
			_clear_goal(state)
			_pick_goal(setup, player, state, scored)
			return
		_refresh_goal(state, scored[state.goal_type])
		_emit_goal(setup, player, state, GOAL_HELD, scored)
		return
	if winner.is_empty():
		_emit_goal(setup, player, state, GOAL_DROPPED_GONE, scored)
		_clear_goal(state)
		return
	_assign_goal(state, winner, scored[winner])
	_emit_goal(setup, player, state, GOAL_PICKED, scored)


static func _pick_goal(setup: GameSetup, player: int, state: PlayerState.GoalState, scored: Dictionary) -> void:
	var chosen := _winning_goal(scored, "")
	if chosen.is_empty():
		return
	_assign_goal(state, chosen, scored[chosen])
	_emit_goal(setup, player, state, GOAL_PICKED, scored)


static func _assign_goal(state: PlayerState.GoalState, goal_type: String, entry: Dictionary) -> void:
	state.goal_type = goal_type
	state.target = entry["target"]
	state.target_id = int(entry["target_id"])
	state.turns_held = 0
	state.founded = false


static func _refresh_goal(state: PlayerState.GoalState, entry: Dictionary) -> void:
	state.target = entry["target"]
	state.target_id = int(entry["target_id"])


static func _clear_goal(state: PlayerState.GoalState) -> void:
	state.goal_type = ""
	state.target = NO_CELL
	state.target_id = -1
	state.turns_held = 0
	state.founded = false


## Highest personality-multiplied score. On a tie, keep `current` when it is one of the ties.
## Otherwise the fixed order in GOAL_TIE_ORDER. Invalid goals are absent from `scored`.
static func _winning_goal(scored: Dictionary, current: String) -> String:
	var best := -1
	var winners: Array[String] = []
	for goal_type in GOAL_TIE_ORDER:
		if not scored.has(goal_type):
			continue
		var score := int(scored[goal_type]["score"])
		if winners.is_empty() or score > best:
			best = score
			winners.clear()
			winners.append(goal_type)
		elif score == best:
			winners.append(goal_type)
	if winners.is_empty():
		return ""
	if not current.is_empty() and winners.has(current):
		return current
	return winners[0]


static func _score_goals(setup: GameSetup, player: int) -> Dictionary:
	var scored := {}
	_offer_goal(setup, player, scored, GOAL_EXPAND, _expand_target(setup, player), -1)
	var attack := _attack_city_target(setup, player)
	_offer_goal(setup, player, scored, GOAL_ATTACK_CITY, attack, _city_id_at(setup, attack))
	var hunt := _hunt_target(setup, player)
	if not hunt.is_empty():
		_offer_goal(setup, player, scored, GOAL_HUNT_ARMY, hunt["cell"], int(hunt["id"]))
	var defend := _defend_target(setup, player)
	_offer_goal(setup, player, scored, GOAL_DEFEND, defend, _city_id_at(setup, defend))
	_offer_goal(setup, player, scored, GOAL_EXPLORE, _explore_target(setup, player), -1)
	return scored


static func _offer_goal(setup: GameSetup, player: int, scored: Dictionary, goal_type: String, target: Vector2i, target_id: int) -> void:
	if target == NO_CELL:
		return
	scored[goal_type] = {
		"score": _goal_points(setup, player, goal_type),
		"target": target,
		"target_id": target_id,
	}


static func _goal_points(setup: GameSetup, player: int, goal_type: String) -> int:
	var base := 0
	var multiplier := 1.0
	match goal_type:
		GOAL_EXPAND:
			base = setup.config.ai_goal_score_expand
			multiplier = _profile_multiplier(setup, player, "weight_found")
		GOAL_ATTACK_CITY:
			base = setup.config.ai_goal_score_attack_city
			multiplier = _profile_multiplier(setup, player, "weight_capture")
		GOAL_HUNT_ARMY:
			base = setup.config.ai_goal_score_hunt_army
			multiplier = _profile_multiplier(setup, player, "military_target")
		GOAL_DEFEND:
			base = setup.config.ai_goal_score_defend
		GOAL_EXPLORE:
			base = setup.config.ai_goal_score_explore
			multiplier = _profile_multiplier(setup, player, "weight_explore")
	return roundi(float(base) * multiplier)


static func _profile_multiplier(setup: GameSetup, player: int, key: String) -> float:
	var profile_name := setup.config.ai_profile_name(player)
	if profile_name.is_empty() or not setup.config.ai_profiles.has(profile_name):
		return 1.0
	var weights: Dictionary = setup.config.ai_profiles[profile_name]
	if not weights.has(key):
		return 1.0
	return float(weights[key])


static func _goal_drop_reason(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	match state.goal_type:
		GOAL_EXPAND:
			return _expand_drop(setup, player, state)
		GOAL_ATTACK_CITY:
			return _attack_drop(setup, player, state)
		GOAL_HUNT_ARMY:
			return _hunt_drop(setup, player, state)
		GOAL_DEFEND:
			return _defend_drop(setup, player, state)
		GOAL_EXPLORE:
			return _explore_drop(setup, player, state)
	return GOAL_DROPPED_GONE


static func _expand_drop(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	if state.founded:
		return GOAL_DROPPED_DONE
	if not _expand_site_live(setup, player, state.target):
		return GOAL_DROPPED_GONE
	if not _goal_reachable(setup, player, GOAL_EXPAND, state.target):
		return GOAL_DROPPED_UNREACHABLE
	return ""


static func _attack_drop(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	var city := setup.city_at_cell(state.target)
	if city == null:
		return GOAL_DROPPED_GONE
	if city.player == player or setup.players[city.player].eliminated:
		return GOAL_DROPPED_DONE
	if not _knows(setup, player, city.cell):
		return GOAL_DROPPED_GONE
	if not _goal_reachable(setup, player, GOAL_ATTACK_CITY, city.cell):
		return GOAL_DROPPED_UNREACHABLE
	return ""


static func _hunt_drop(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	var unit := _unit_by_global_id(setup, state.target_id)
	if unit == null or unit.owner == player or not setup.config.unit(unit.unit_type).combatant:
		return GOAL_DROPPED_DONE
	if not _sees_unit(setup, player, unit):
		return GOAL_DROPPED_DONE
	if not _goal_reachable(setup, player, GOAL_HUNT_ARMY, unit.cell):
		return GOAL_DROPPED_UNREACHABLE
	return ""


static func _defend_drop(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	var fresh := _defend_target(setup, player)
	var city := setup.city_at_cell(state.target)
	var stored_live := city != null and city.player == player and _city_threatened(setup, player, city.cell)
	if fresh == NO_CELL:
		if city == null or city.player != player:
			return GOAL_DROPPED_GONE
		return GOAL_DROPPED_DONE
	# The stored city is gone or calm, and another own city is still threatened.
	# That stays Defend and retargets. It is not an early switch and not a drop.
	if not stored_live:
		return ""
	if not _goal_reachable(setup, player, GOAL_DEFEND, city.cell):
		return GOAL_DROPPED_UNREACHABLE
	return ""


static func _explore_drop(setup: GameSetup, player: int, state: PlayerState.GoalState) -> String:
	if not setup.config.ai_obeys_fog or not setup.map.in_bounds(state.target):
		return GOAL_DROPPED_GONE
	if setup.fog.sight(player, state.target) != FogState.Sight.UNREVEALED:
		return GOAL_DROPPED_DONE
	if _explore_target(setup, player) == NO_CELL:
		return GOAL_DROPPED_DONE
	if not _goal_reachable(setup, player, GOAL_EXPLORE, state.target):
		return GOAL_DROPPED_UNREACHABLE
	return ""


static func _expand_target(setup: GameSetup, player: int) -> Vector2i:
	var settler := _earliest_settler(setup, player)
	if settler != null:
		return _known_found_goal(setup, settler)
	return _known_found_without_settler(setup, player)


static func _known_found_goal(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var origin := Hex.offset_to_axial(unit.cell)
	for hex in Hex.disk(origin, setup.config.ai_found_radius):
		var cell := Hex.axial_to_offset(hex)
		if not _knows(setup, unit.owner, cell) or not _good_found(setup, unit, cell):
			continue
		var dist := Hex.distance(origin, hex)
		if dist < best_dist or (dist == best_dist and (best == NO_CELL or _cell_before(cell, best))):
			best = cell
			best_dist = dist
	return best


static func _known_found_without_settler(setup: GameSetup, player: int) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var has_city := false
	for city in setup.cities:
		if city.player == player:
			has_city = true
			break
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			if not _expand_site_live(setup, player, cell):
				continue
			if not has_city:
				if best == NO_CELL or _cell_before(cell, best):
					best = cell
				continue
			var dist := _nearest_own_city_distance(setup, player, cell)
			if best == NO_CELL or dist < best_dist or (dist == best_dist and _cell_before(cell, best)):
				best = cell
				best_dist = dist
	return best


static func _expand_site_live(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	if not _knows(setup, player, cell):
		return false
	var settler := _earliest_settler(setup, player)
	if settler != null:
		return _good_found(setup, settler, cell)
	return _found_site_ok(setup, player, cell, null)


static func _attack_city_target(setup: GameSetup, player: int) -> Vector2i:
	var best := NO_CELL
	var best_dist := 999999
	var best_hp := 999999
	var found := false
	for city in setup.cities:
		if city.player == player or setup.players[city.player].eliminated:
			continue
		if not _knows(setup, player, city.cell):
			continue
		var dist := _measure_distance(setup, player, city.cell, false)
		var better := not found or dist < best_dist or (dist == best_dist and city.hp < best_hp) or (dist == best_dist and city.hp == best_hp and _cell_before(city.cell, best))
		if better:
			best = city.cell
			best_dist = dist
			best_hp = city.hp
			found = true
	return best


static func _hunt_target(setup: GameSetup, player: int) -> Dictionary:
	var best_cell := NO_CELL
	var best_id := -1
	var best_dist := 999999
	var best_hp := 999999
	var found := false
	for other in setup.players:
		if other.index == player or other.eliminated:
			continue
		for unit in other.units:
			if not setup.config.unit(unit.unit_type).combatant:
				continue
			if not _sees_unit(setup, player, unit):
				continue
			var dist := _measure_distance(setup, player, unit.cell, true)
			var hp := unit.hp if unit.max_hp > 0 else 0
			var better := not found or dist < best_dist or (dist == best_dist and hp < best_hp) or (dist == best_dist and hp == best_hp and _cell_before(unit.cell, best_cell))
			if better:
				best_cell = unit.cell
				best_id = unit.id
				best_dist = dist
				best_hp = hp
				found = true
	if not found:
		return {}
	return {"cell": best_cell, "id": best_id}


static func _defend_target(setup: GameSetup, player: int) -> Vector2i:
	var best := NO_CELL
	var best_threat := 999999
	var radius: int = setup.config.ai_goal_defend_threat_radius
	for city in setup.cities:
		if city.player != player:
			continue
		var threat := _nearest_threat_distance(setup, player, city.cell)
		if threat > radius:
			continue
		if best == NO_CELL or threat < best_threat or (threat == best_threat and _cell_before(city.cell, best)):
			best = city.cell
			best_threat = threat
	return best


static func _city_threatened(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	return _nearest_threat_distance(setup, player, cell) <= setup.config.ai_goal_defend_threat_radius


## Distance from the nearest visible enemy combatant. A unit in fog is not a threat.
static func _nearest_threat_distance(setup: GameSetup, player: int, cell: Vector2i) -> int:
	var best := 999999
	var axial := Hex.offset_to_axial(cell)
	for other in setup.players:
		if other.index == player or other.eliminated:
			continue
		for unit in other.units:
			if not setup.config.unit(unit.unit_type).combatant:
				continue
			if not _sees_unit(setup, player, unit):
				continue
			var dist := Hex.distance(axial, Hex.offset_to_axial(unit.cell))
			if dist < best:
				best = dist
	return best


## Hex distance from the nearest own city, or from the nearest living unit when the rival has no city.
## Hunt prefers a combat unit as the measuring point, then any living unit.
## Two own cities at the same distance share that distance, so the earlier axial city does not change it.
static func _measure_distance(setup: GameSetup, player: int, cell: Vector2i, combat_first: bool) -> int:
	var best := 999999
	var any := false
	if not combat_first:
		for city in setup.cities:
			if city.player != player:
				continue
			any = true
			best = mini(best, Hex.distance(Hex.offset_to_axial(city.cell), Hex.offset_to_axial(cell)))
		if any:
			return best
	for unit in setup.players[player].units:
		if combat_first and not setup.config.unit(unit.unit_type).combatant:
			continue
		any = true
		best = mini(best, Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(cell)))
	if any:
		return best
	if combat_first:
		return _measure_distance(setup, player, cell, false)
	return 999999


static func _nearest_own_city_distance(setup: GameSetup, player: int, cell: Vector2i) -> int:
	var best := 999999
	for city in setup.cities:
		if city.player != player:
			continue
		best = mini(best, Hex.distance(Hex.offset_to_axial(city.cell), Hex.offset_to_axial(cell)))
	return best


static func _explore_target(setup: GameSetup, player: int) -> Vector2i:
	if not setup.config.ai_obeys_fog:
		return NO_CELL
	var best := NO_CELL
	var best_dist := 999999
	var best_id := 999999
	for unit in setup.players[player].units:
		if not _follows_explore(setup, unit):
			continue
		var spot := _explore_goal(setup, unit)
		if spot == NO_CELL:
			continue
		var dist := Hex.distance(Hex.offset_to_axial(unit.cell), Hex.offset_to_axial(spot))
		var take := best == NO_CELL or dist < best_dist
		if not take and dist == best_dist and (_cell_before(spot, best) or (spot == best and unit.id < best_id)):
			take = true
		if take:
			best = spot
			best_dist = dist
			best_id = unit.id
	return best


static func _earliest_settler(setup: GameSetup, player: int) -> PlayerState.UnitState:
	var best: PlayerState.UnitState = null
	for unit in setup.players[player].units:
		if unit.unit_type != "settler":
			continue
		if best == null or unit.id < best.id:
			best = unit
	return best


static func _city_id_at(setup: GameSetup, cell: Vector2i) -> int:
	if cell == NO_CELL:
		return -1
	var city := setup.city_at_cell(cell)
	if city == null:
		return -1
	return city.id


static func _unit_by_global_id(setup: GameSetup, id: int) -> PlayerState.UnitState:
	if id < 0:
		return null
	for player in setup.players:
		for unit in player.units:
			if unit.id == id:
				return unit
	return null


## True when some relevant unit can reach a tile that completes the goal, on known passable land.
static func _goal_reachable(setup: GameSetup, player: int, goal_type: String, target: Vector2i) -> bool:
	if target == NO_CELL:
		return false
	for unit in setup.players[player].units:
		if not _relevant_unit(setup, unit, goal_type):
			continue
		var goals := _completion_cells(setup, unit, goal_type, target)
		if _reaches(setup, player, unit, goals, goal_type == GOAL_EXPLORE):
			return true
	return false


static func _relevant_unit(setup: GameSetup, unit: PlayerState.UnitState, goal_type: String) -> bool:
	if goal_type == GOAL_EXPAND:
		return unit.unit_type == "settler"
	if goal_type == GOAL_EXPLORE:
		return _follows_explore(setup, unit)
	return setup.config.unit(unit.unit_type).combatant


static func _follows_explore(setup: GameSetup, unit: PlayerState.UnitState) -> bool:
	return unit.unit_type == "settler" or setup.config.unit(unit.unit_type).combatant


static func _completion_cells(setup: GameSetup, unit: PlayerState.UnitState, goal_type: String, target: Vector2i) -> Dictionary:
	var cells := {}
	if goal_type == GOAL_EXPAND or goal_type == GOAL_EXPLORE:
		cells[target] = true
		return cells
	var reach := _attack_range(setup, unit)
	var axial := Hex.offset_to_axial(target)
	if goal_type == GOAL_HUNT_ARMY:
		if reach <= 0:
			return cells
		for hex in Hex.disk(axial, reach):
			var cell := Hex.axial_to_offset(hex)
			if cell == target or not setup.map.in_bounds(cell):
				continue
			cells[cell] = true
		return cells
	if setup.map.in_bounds(target):
		cells[target] = true
	if reach > 0:
		for hex in Hex.disk(axial, reach):
			var cell := Hex.axial_to_offset(hex)
			if setup.map.in_bounds(cell):
				cells[cell] = true
	return cells


static func _attack_range(setup: GameSetup, unit: PlayerState.UnitState) -> int:
	var best := 0
	for ability_id in setup.unit_abilities(unit):
		var ability := setup.config.ability(ability_id)
		if ability.effect != "damage":
			continue
		if ability.range > best:
			best = ability.range
	return best


## Breadth-first search over known passable tiles. The explore tile may be the one unrevealed step.
static func _reaches(setup: GameSetup, player: int, unit: PlayerState.UnitState, goals: Dictionary, allow_unrevealed_goal: bool) -> bool:
	if goals.is_empty():
		return false
	if goals.has(unit.cell):
		return true
	var queue: Array[Vector2i] = [unit.cell]
	var seen := {unit.cell: true}
	var head := 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for hex in Hex.neighbors(Hex.offset_to_axial(current)):
			var next := Hex.axial_to_offset(hex)
			if seen.has(next) or not setup.map.in_bounds(next):
				continue
			var is_goal: bool = goals.has(next)
			if is_goal:
				if not setup.map.is_passable(next, setup.config):
					continue
				if not allow_unrevealed_goal and not _knows(setup, player, next):
					continue
				return true
			if not _walkable_known(setup, player, next):
				continue
			seen[next] = true
			queue.append(next)
	return false


static func _walkable_known(setup: GameSetup, player: int, cell: Vector2i) -> bool:
	if not _knows(setup, player, cell):
		return false
	if not setup.map.is_passable(cell, setup.config):
		return false
	var city := setup.city_at_cell(cell)
	if city != null and city.player != player:
		return false
	return true


static func _followed_target(setup: GameSetup, unit: PlayerState.UnitState) -> Vector2i:
	var state := setup.players[unit.owner].goal
	if state == null or state.goal_type.is_empty() or state.target == NO_CELL:
		return NO_CELL
	if not _unit_follows(setup, unit, state.goal_type):
		return NO_CELL
	return state.target


static func _unit_follows(setup: GameSetup, unit: PlayerState.UnitState, goal_type: String) -> bool:
	var settler := unit.unit_type == "settler"
	var combatant := setup.config.unit(unit.unit_type).combatant
	match goal_type:
		GOAL_EXPAND:
			return settler
		GOAL_ATTACK_CITY, GOAL_HUNT_ARMY, GOAL_DEFEND:
			return combatant
		GOAL_EXPLORE:
			return settler or combatant
	return false


static func _step_bonus(setup: GameSetup, unit: PlayerState.UnitState, from_cell: Vector2i, to_cell: Vector2i) -> int:
	var goal := _followed_target(setup, unit)
	if goal == NO_CELL:
		return 0
	var gain := Hex.distance(Hex.offset_to_axial(from_cell), Hex.offset_to_axial(goal)) - Hex.distance(Hex.offset_to_axial(to_cell), Hex.offset_to_axial(goal))
	if gain <= 0:
		return 0
	return setup.config.ai_goal_step_bonus * gain


static func _score_map(scored: Dictionary) -> Dictionary:
	var out := {}
	for goal_type in GOAL_TIE_ORDER:
		if scored.has(goal_type):
			out[goal_type] = int(scored[goal_type]["score"])
	return out


static func _emit_goal(setup: GameSetup, player: int, state: PlayerState.GoalState, reason: String, scored: Dictionary) -> void:
	if setup.log == null or state.goal_type.is_empty():
		return
	setup.log.append(GameLog.goal_event(
		setup.turn,
		player,
		MatchResult.player_name(player, setup.human_index),
		setup.config.ai_profile_name(player),
		state.goal_type,
		state.target,
		state.target_id,
		state.turns_held,
		reason,
		_score_map(scored),
	))
