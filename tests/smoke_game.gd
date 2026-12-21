extends SceneTree

## Drives the real button signals and the game scene's input handler.

var _pool_before_well := -1
var _income_before_well := -1

const _RivalFixture = preload("res://tests/rival_fixture.gd")
const _SceneDriver = preload("res://tests/scene_driver.gd")

const _Joined = preload("res://scripts/view/joined_autotile.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# The suite must not write into the real user://logs folder.
	# Seed stays fixed so a rival founding or a conquest on a random map
	# cannot abort the scripted sequence. Rivals still play.
	GameLog.directory_override = "/tmp/bebop-smoke-logs"
	if not _pin_smoke_seed():
		return
	change_scene_to_file("res://scenes/main_menu.tscn")
	var menu := await _wait_for("res://scripts/view/main_menu.gd")
	if menu == null:
		return
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	var game := await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return
	if not _assert_new_game(game):
		return
	if not _ability_bar(game):
		return
	if not _volley(game):
		return
	if not _move_settler(game):
		return
	if not _warrior_orders(game):
		return
	if not _scripted_combat(game):
		return
	if not _found_city(game):
		return
	if not _assert_mana_before_turns(game):
		return
	if not _cast_spell(game):
		return
	if not _end_turn_with_enter(game):
		return
	if not _assert_mana_paid(game):
		return
	if not _train_scout(game):
		return
	if not _finish_mana_well(game):
		return
	if not await _construction_markers(game):
		return
	if not _sprint(game):
		return
	if not _auto_finish(game):
		return
	if not await _orders_queue(game):
		return
	(game.get_node("%MenuButton") as Button).pressed.emit()
	(game.get_node("%RestartButton") as Button).pressed.emit()
	game = await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return
	var turn := (game.get_node("%TurnLabel") as Label).text
	if turn != "1 / 50":
		print("FAIL restart turn: '", turn, "'")
		quit(1)
		return
	if not _assert_new_game(game):
		return
	if not _capture_city_and_settler(game):
		return
	print("PASS restart ", turn)
	(game.get_node("%MenuButton") as Button).pressed.emit()
	(game.get_node("%RestartButton") as Button).pressed.emit()
	game = await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return
	turn = (game.get_node("%TurnLabel") as Label).text
	if turn != "1 / 50":
		print("FAIL fresh game before rival land: '", turn, "'")
		quit(1)
		return
	if not _rival_land_cast(game):
		return
	if not _land_effects(game):
		return
	if not await _win_loss(game):
		return
	print("SMOKE OK")
	quit(0)


func _assert_new_game(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if setup == null or setup.map == null or setup.fog == null:
		print("FAIL game has no generated setup")
		quit(1)
		return false
	if setup.map.width != 28 or setup.map.height != 18:
		print("FAIL map size")
		quit(1)
		return false
	var roster := setup.players.size() * setup.config.starting_units.size()
	if setup.players.size() != 3 or setup.unit_total() != roster:
		print("FAIL players ", setup.players.size(), " units ", setup.unit_total())
		quit(1)
		return false
	var lands := {}
	for land_id in setup.map.lands:
		lands[land_id] = true
	if lands.size() != 5:
		print("FAIL land types ", lands.keys())
		quit(1)
		return false
	var human_cell := setup.human_settler_cell()
	if setup.fog.sight(setup.human_index, human_cell) != FogState.Sight.VISIBLE:
		print("FAIL human settler tile is not visible")
		quit(1)
		return false
	var hidden := Vector2i(-1, -1)
	var shown := 0
	for player in setup.players:
		if player.units.size() != setup.config.starting_units.size():
			print("FAIL roster size ", player.units.size())
			quit(1)
			return false
		var occupied := {}
		for i in player.units.size():
			var unit := player.units[i]
			if unit.unit_type != setup.config.starting_units[i] or occupied.has(unit.cell):
				print("FAIL start unit ", unit.unit_type, " ", unit.cell)
				quit(1)
				return false
			occupied[unit.cell] = true
			if setup.fog.unit_visible(setup.human_index, unit.cell):
				shown += 1
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			if setup.fog.sight(setup.human_index, cell) == FogState.Sight.UNREVEALED:
				hidden = cell
				break
		if hidden.x >= 0:
			break
	if hidden.x < 0:
		print("FAIL no unrevealed tile")
		quit(1)
		return false
	if not _assert_unrevealed_atlas(game, setup):
		return false
	var actors := game.get_node("%Actors")
	if actors.get_child_count() != shown:
		print("FAIL visible sprites ", actors.get_child_count(), " expected ", shown)
		quit(1)
		return false
	for child in actors.get_children():
		if str(child.name).begins_with("Construction_"):
			print("FAIL fresh board has ", child.name)
			quit(1)
			return false
	if not _hover(game, hidden, false):
		return false
	if not _hover(game, human_cell, true):
		return false
	if not _mana_matches(game):
		return false
	for player in setup.players:
		if player.mana != setup.config.starting_mana or setup.mana_per_turn(player.index) != 0:
			print("FAIL start mana player ", player.index, " pool ", player.mana, " gain ", setup.mana_per_turn(player.index))
			quit(1)
			return false
	print("PASS new game seed ", setup.seed_used, " sprites ", shown, " ", (game.get_node("%ManaLabel") as Label).text)
	return true


func _ability_bar(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var warrior := _human_unit(setup, "warrior")
	var settler := _human_unit(setup, "settler")
	if warrior == null or settler == null:
		print("FAIL ability bar roster")
		quit(1)
		return false
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	if not (game.get_node("%AbilityBar") as CanvasItem).visible:
		print("FAIL ability bar hidden for the warrior")
		quit(1)
		return false
	var ap := (game.get_node("%AbilityApLabel") as Label).text
	if ap != "AP %d / %d" % [warrior.ap, setup.config.unit("warrior").ap]:
		print("FAIL ability AP '", ap, "'")
		quit(1)
		return false
	var strike := _SceneDriver.ability_button(game, "strike")
	if strike == null or (strike.get_node("Column/NameLabel") as Label).text != "Strike" or (strike.get_node("Column/CostLabel") as Label).text != "1 AP":
		print("FAIL strike button")
		quit(1)
		return false
	if strike.disabled or (strike.get_node("Column/StateLabel") as Label).text != "Ready":
		print("FAIL strike should be ready")
		quit(1)
		return false
	var bash := _SceneDriver.ability_button(game, "shield_bash")
	if bash == null or (bash.get_node("Column/NameLabel") as Label).text != "Shield Bash" or (bash.get_node("Column/CostLabel") as Label).text != "1 AP" or (bash.get_node("Column/CooldownLabel") as Label).text != "2":
		print("FAIL shield bash button")
		quit(1)
		return false
	if bash.disabled or (bash.get_node("Column/StateLabel") as Label).text != "Ready":
		print("FAIL shield bash should be ready")
		quit(1)
		return false
	var bar_order: PackedStringArray = []
	for child in game.get_node("%AbilityButtons").get_children():
		bar_order.append(str(child.name))
	var expected_order := PackedStringArray(["Ability_strike", "Ability_shield_bash", "OrderGap", "Order_skip", "Order_fortify"])
	if bar_order != expected_order:
		print("FAIL bar order ", bar_order)
		quit(1)
		return false
	if _SceneDriver.order_button(game, "skip") == null or _SceneDriver.order_button(game, "fortify") == null:
		print("FAIL warrior orders missing")
		quit(1)
		return false
	if game.get_node("%AbilityButtons").get_node_or_null("Order_found") != null or game.get_node("%AbilityButtons").get_node_or_null("Ability_shoot") != null:
		print("FAIL warrior bar shows Found or Shoot")
		quit(1)
		return false
	print("PASS warrior bar ", ap)
	_click_cell(game, settler.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Settler":
		print("FAIL settler was not selected")
		quit(1)
		return false
	if game.get_node("%AbilityButtons").get_node_or_null("Ability_strike") != null:
		print("FAIL settler bar shows Strike")
		quit(1)
		return false
	var found := _SceneDriver.order_button(game, "found")
	if found.disabled or found.tooltip_text != "" or (found.get_node("Column/CostLabel") as Label).text != "1 AP":
		print("FAIL Found on the settler bar")
		quit(1)
		return false
	if (found.get_node("Column/NameLabel") as Label).text != "Found":
		print("FAIL Found name")
		quit(1)
		return false
	print("PASS settler bar shows Found")
	_click_cell(game, warrior.cell)
	var saved_ap := warrior.ap
	warrior.ap = 0
	game._refresh_board()
	strike = _SceneDriver.ability_button(game, "strike")
	var fortify := _SceneDriver.order_button(game, "fortify")
	var skip := _SceneDriver.order_button(game, "skip")
	if not strike.disabled or strike.tooltip_text != GameSetup.REASON_AP or not fortify.disabled or fortify.tooltip_text != GameSetup.REASON_AP or skip.disabled:
		print("FAIL 0 AP strike='", strike.tooltip_text, "' fortify='", fortify.tooltip_text, "' skip ", skip.disabled)
		quit(1)
		return false
	print("PASS 0 AP greys Strike and Fortify")
	warrior.ap = saved_ap
	warrior.acted = false
	game._refresh_board()
	var foe := _open_neighbor(setup, warrior.cell)
	if foe.x < 0:
		print("FAIL no tile for the ability target")
		quit(1)
		return false
	var home := warrior.cell
	var home_land := setup.map.land_at(home)
	var foe_land := setup.map.land_at(foe)
	setup.map.set_land(home, "plains")
	setup.map.set_land(foe, "plains")
	var rival := setup.spawn_unit(1, "warrior", foe)
	if rival == null:
		print("FAIL ability rival did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, home)
	var hp := warrior.hp
	var rival_hp := rival.hp
	var ap_now := warrior.ap
	_click_cell(game, foe, MOUSE_BUTTON_RIGHT)
	if warrior.cell != home or warrior.ap != ap_now or warrior.hp != hp or rival.hp != rival_hp:
		print("FAIL right click attacked or moved")
		quit(1)
		return false
	print("PASS right click on an enemy does nothing")
	var step := _plain_step(setup, home, foe)
	if step.x < 0:
		print("FAIL no empty step")
		quit(1)
		return false
	var step_land := setup.map.land_at(step)
	setup.map.set_land(step, "plains")
	game._refresh_board()
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if warrior.cell != step:
		print("FAIL right click did not move to ", step, " still ", warrior.cell)
		quit(1)
		return false
	_click_cell(game, home, MOUSE_BUTTON_RIGHT)
	if warrior.cell != home:
		print("FAIL warrior did not step back")
		quit(1)
		return false
	warrior.ap = setup.config.unit("warrior").ap
	warrior.acted = false
	warrior.order = ""
	warrior.fortified = false
	game._refresh_board()
	if not _select_unit_title(game, home, "Warrior"):
		return false
	print("PASS right click moves")
	strike = _SceneDriver.ability_button(game, "strike")
	strike.pressed.emit()
	strike = _SceneDriver.ability_button(game, "strike")
	if str(game.get("_ability_id")) != "strike" or (strike.get_node("Column/StateLabel") as Label).text != "Targeting":
		print("FAIL strike did not arm")
		quit(1)
		return false
	_hover_cell(game, foe)
	var preview: Dictionary = setup.ability_preview(warrior, "strike", foe)
	var line := "Damage %d   Counter %d" % [int(preview["damage"]), int(preview["counter"])]
	var shown := (game.get_node("%CombatPreview") as Label).text
	if not bool(preview["ok"]) or shown != line or not _highlight_at(game, foe):
		print("FAIL valid preview '", shown, "' expected ", line)
		quit(1)
		return false
	print("PASS targeting preview ", shown)
	var far := _ranged_out(setup, home)
	if far.x < 0:
		print("FAIL no out-of-range tile")
		quit(1)
		return false
	_hover_cell(game, far)
	shown = (game.get_node("%CombatPreview") as Label).text
	var tint := _highlight_tint(game, far)
	var invalid := Color(0.95, 0.28, 0.24, 0.95)
	if shown != GameSetup.REASON_RANGE or not tint.is_equal_approx(invalid):
		print("FAIL invalid preview '", shown, "' tint ", tint)
		quit(1)
		return false
	print("PASS invalid target ", shown)
	_press_action(game, "toggle_menu")
	if str(game.get("_ability_id")) != "" or (game.get_node("%InGameMenu") as CanvasItem).visible:
		print("FAIL esc did not cancel targeting")
		quit(1)
		return false
	strike = _SceneDriver.ability_button(game, "strike")
	strike.pressed.emit()
	_click_cell(game, foe, MOUSE_BUTTON_RIGHT)
	if str(game.get("_ability_id")) != "" or warrior.cell != home or rival.hp != rival_hp:
		print("FAIL right click did not cancel targeting")
		quit(1)
		return false
	print("PASS esc and right click cancel targeting")
	strike = _SceneDriver.ability_button(game, "strike")
	strike.pressed.emit()
	var spell := game.get_node("%SpellButtons").get_node("Spell_restore_plains") as Button
	if spell.disabled:
		print("FAIL restore plains greyed: ", spell.tooltip_text)
		quit(1)
		return false
	spell.pressed.emit()
	if str(game.get("_spell_id")) != "restore_plains" or str(game.get("_ability_id")) != "":
		print("FAIL spell did not cancel the ability")
		quit(1)
		return false
	strike = _SceneDriver.ability_button(game, "strike")
	strike.pressed.emit()
	if str(game.get("_ability_id")) != "strike" or str(game.get("_spell_id")) != "":
		print("FAIL ability did not cancel the spell")
		quit(1)
		return false
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if str(game.get("_ability_id")) != "":
		print("FAIL End Turn left targeting armed")
		quit(1)
		return false
	if (game.get_node("%EndTurnButton") as Button).text != "End anyway (Enter)":
		print("FAIL End Turn advanced while cancelling targeting")
		quit(1)
		return false
	_click_cell(game, home)
	var cleared := (game.get_node("%EndTurnButton") as Button).text
	if cleared == "End anyway (Enter)" or not cleared.contains("orders (Enter)"):
		print("FAIL end confirm stayed '", cleared, "'")
		quit(1)
		return false
	print("PASS spell and ability targeting are exclusive")
	strike = _SceneDriver.ability_button(game, "strike")
	strike.pressed.emit()
	_click_cell(game, foe)
	if rival.hp >= rival_hp or warrior.ap != 0 or warrior.cell != home:
		print("FAIL strike hp ", warrior.hp, " ", rival.hp, " ap ", warrior.ap)
		quit(1)
		return false
	if not _select_unit_title(game, home, "Warrior"):
		return false
	strike = _SceneDriver.ability_button(game, "strike")
	fortify = _SceneDriver.order_button(game, "fortify")
	skip = _SceneDriver.order_button(game, "skip")
	if not strike.disabled or strike.tooltip_text != GameSetup.REASON_AP or not fortify.disabled or skip.disabled or str(game.get("_ability_id")) != "":
		print("FAIL bar after strike")
		quit(1)
		return false
	print("PASS strike from the bar")
	warrior.hp = hp
	warrior.ap = setup.config.unit("warrior").ap
	warrior.acted = false
	warrior.used_ability = false
	warrior.order = ""
	warrior.fortified = false
	setup.players[rival.owner].units.erase(rival)
	setup.map.set_land(home, home_land)
	setup.map.set_land(foe, foe_land)
	setup.map.set_land(step, step_land)
	setup._refresh_fog()
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, home)
	if not _shield_bash(game, warrior):
		return false
	skip = _SceneDriver.order_button(game, "skip")
	skip.pressed.emit()
	if warrior.order != GameSetup.ORDER_SKIP or warrior.ap != 0:
		print("FAIL bar skip order ", warrior.order, " ap ", warrior.ap)
		quit(1)
		return false
	warrior.order = ""
	warrior.ap = setup.config.unit("warrior").ap
	game._refresh_board()
	if not _select_unit_title(game, home, "Warrior"):
		return false
	fortify = _SceneDriver.order_button(game, "fortify")
	fortify.pressed.emit()
	if not warrior.fortified or warrior.order != GameSetup.ORDER_FORTIFY or warrior.ap != 0:
		print("FAIL bar fortify")
		quit(1)
		return false
	warrior.fortified = false
	warrior.order = ""
	warrior.acted = false
	warrior.ap = setup.config.unit("warrior").ap
	game._refresh_board()
	_click_cell(game, settler.cell)
	found = _SceneDriver.order_button(game, "found")
	settler.ap = 0
	game._refresh_board()
	found = _SceneDriver.order_button(game, "found")
	if not found.disabled or found.tooltip_text != GameSetup.REASON_AP:
		print("FAIL bar found at 0 AP '", found.tooltip_text, "'")
		quit(1)
		return false
	settler.ap = setup.config.unit("settler").ap
	settler.order = ""
	game._refresh_board()
	print("PASS bar orders match Skip, Fortify, and Found")
	return true


func _shield_bash(game: Node, warrior: PlayerState.UnitState) -> bool:
	var setup := game.get("setup") as GameSetup
	var home := warrior.cell
	var lane := _bash_lane(setup, home)
	if lane.is_empty():
		lane = _find_bash_lane(setup, warrior)
	if lane.is_empty():
		print("FAIL no shield bash lane")
		quit(1)
		return false
	var foe_cell: Vector2i = lane[0]
	var dest: Vector2i = lane[1]
	var stand := warrior.cell
	var stand_land := setup.map.land_at(stand)
	var foe_land := setup.map.land_at(foe_cell)
	var dest_land := setup.map.land_at(dest)
	setup.map.set_land(stand, "plains")
	setup.map.set_land(foe_cell, "plains")
	setup.map.set_land(dest, "plains")
	var rival := setup.spawn_unit(1, "warrior", foe_cell)
	if rival == null:
		print("FAIL bash rival did not spawn")
		quit(1)
		return false
	setup._refresh_fog()
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, stand)
	var hp := warrior.hp
	var rival_hp := rival.hp
	var bash := _SceneDriver.ability_button(game, "shield_bash")
	bash.pressed.emit()
	_hover_cell(game, foe_cell)
	var preview: Dictionary = setup.ability_preview(warrior, "shield_bash", foe_cell)
	var line := "Damage %d   Counter 0   Push" % int(preview["damage"])
	var shown := (game.get_node("%CombatPreview") as Label).text
	var place := Color(0.4, 0.85, 0.95, 0.95)
	if not bool(preview["ok"]) or not bool(preview["push_open"]) or shown != line or not _highlight_tint(game, dest).is_equal_approx(place):
		print("FAIL push preview '", shown, "' expected ", line, " tint ", _highlight_tint(game, dest))
		quit(1)
		return false
	print("PASS shield bash preview ", shown)
	setup.map.set_land(dest, "water")
	game._refresh_board()
	_hover_cell(game, foe_cell)
	preview = setup.ability_preview(warrior, "shield_bash", foe_cell)
	line = "Damage %d   Counter 0   No push" % int(preview["damage"])
	shown = (game.get_node("%CombatPreview") as Label).text
	var invalid := Color(0.95, 0.28, 0.24, 0.95)
	if shown != line or not _highlight_tint(game, dest).is_equal_approx(invalid):
		print("FAIL blocked preview '", shown, "' expected ", line, " tint ", _highlight_tint(game, dest))
		quit(1)
		return false
	print("PASS shield bash blocked preview ", shown)
	setup.map.set_land(dest, "plains")
	game._refresh_board()
	_hover_cell(game, foe_cell)
	_click_cell(game, foe_cell)
	if rival.cell != dest or warrior.cell != stand or warrior.hp != hp or rival.hp >= rival_hp:
		print("FAIL open bash cell ", rival.cell, " expected ", dest, " warrior ", warrior.cell, " hp ", warrior.hp, " ", rival.hp)
		quit(1)
		return false
	if not _select_unit_title(game, stand, "Warrior"):
		return false
	bash = _SceneDriver.ability_button(game, "shield_bash")
	if warrior.ap != 0 or not bash.disabled or bash.tooltip_text != GameSetup.REASON_COOLDOWN or (bash.get_node("Column/CooldownLabel") as Label).text != "Cooldown 2":
		print("FAIL bash cooldown '", (bash.get_node("Column/CooldownLabel") as Label).text, "' tip ", bash.tooltip_text, " ap ", warrior.ap)
		quit(1)
		return false
	print("PASS shield bash push")
	warrior.ap = setup.config.unit("warrior").ap
	warrior.acted = false
	warrior.used_ability = false
	warrior.order = ""
	warrior.fortified = false
	warrior.hp = hp
	warrior.ability_cooldowns.clear()
	rival.cell = foe_cell
	rival.hp = rival_hp
	setup.map.set_land(dest, "water")
	setup._refresh_fog()
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, stand)
	bash = _SceneDriver.ability_button(game, "shield_bash")
	bash.pressed.emit()
	_click_cell(game, foe_cell)
	if rival.cell != foe_cell or warrior.cell != stand or rival.hp >= rival_hp or warrior.hp != hp or setup._unit_at(dest) != null:
		print("FAIL blocked bash cell ", rival.cell, " hp ", rival.hp, " warrior ", warrior.hp)
		quit(1)
		return false
	print("PASS shield bash blocked")
	setup.players[rival.owner].units.erase(rival)
	setup.map.set_land(stand, stand_land)
	setup.map.set_land(foe_cell, foe_land)
	setup.map.set_land(dest, dest_land)
	warrior.cell = home
	warrior.hp = hp
	warrior.ap = setup.config.unit("warrior").ap
	warrior.acted = false
	warrior.used_ability = false
	warrior.order = ""
	warrior.fortified = false
	warrior.ability_cooldowns.clear()
	setup._refresh_fog()
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, home)
	return true


func _bash_lane(setup: GameSetup, origin: Vector2i) -> Array:
	var axial := Hex.offset_to_axial(origin)
	for dir in 6:
		var foe := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		var dest := Hex.axial_to_offset(Hex.neighbor(Hex.neighbor(axial, dir), dir))
		if not setup.map.in_bounds(foe) or not setup.map.in_bounds(dest):
			continue
		if _cell_taken(setup, foe) or _cell_taken(setup, dest):
			continue
		return [foe, dest]
	return []


func _find_bash_lane(setup: GameSetup, warrior: PlayerState.UnitState) -> Array:
	for row in range(2, setup.map.height - 2):
		for col in range(2, setup.map.width - 2):
			var cell := Vector2i(col, row)
			if cell == warrior.cell or _cell_taken(setup, cell):
				continue
			var lane := _bash_lane(setup, cell)
			if lane.is_empty():
				continue
			warrior.cell = cell
			return lane
	return []


func _cell_taken(setup: GameSetup, cell: Vector2i) -> bool:
	if setup.city_at_cell(cell) != null:
		return true
	for player in setup.players:
		for unit in player.units:
			if unit.cell == cell:
				return true
	return false


func _plain_step(setup: GameSetup, origin: Vector2i, reserved: Vector2i) -> Vector2i:
	var axial := Hex.offset_to_axial(origin)
	for dir in 6:
		var cell := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		if cell == reserved or not setup.map.in_bounds(cell):
			continue
		var occupied := false
		for player in setup.players:
			for unit in player.units:
				if unit.cell == cell:
					occupied = true
		if not occupied:
			return cell
	return Vector2i(-1, -1)


func _ranged_out(setup: GameSetup, origin: Vector2i) -> Vector2i:
	var axial := Hex.offset_to_axial(origin)
	for dir in 6:
		var cursor := axial
		for _step_i in 2:
			cursor = Hex.neighbor(cursor, dir)
		var cell := Hex.axial_to_offset(cursor)
		if setup.map.in_bounds(cell) and setup.fog.unit_visible(setup.human_index, cell):
			return cell
	return Vector2i(-1, -1)


func _highlight_at(game: Node, cell: Vector2i) -> bool:
	return _highlight_tint(game, cell).a > 0.0


func _highlight_tint(game: Node, cell: Vector2i) -> Color:
	var map := game.get_node("%Map") as TileMapLayer
	var want := map.map_to_local(cell)
	for child in game.get_node("%MoveHighlights").get_children():
		if (child as Node2D).position.is_equal_approx(want):
			return (child as CanvasItem).modulate
	return Color(0, 0, 0, 0)


func _volley(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var center := _free_disk(setup)
	if center.x < 0:
		print("FAIL no open disk for volley")
		quit(1)
		return false
	var axial := Hex.offset_to_axial(center)
	var stand := Hex.axial_to_offset(Hex.neighbor(axial, Hex.WEST))
	var east := Hex.axial_to_offset(Hex.neighbor(axial, Hex.EAST))
	var north := Hex.axial_to_offset(Hex.neighbor(axial, Hex.NORTHEAST))
	var friendly_cell := Hex.axial_to_offset(Hex.neighbor(axial, Hex.SOUTHEAST))
	var step := Hex.axial_to_offset(Hex.neighbor(axial, Hex.SOUTHWEST))
	var saved := {}
	var disk: Array[Vector2i] = []
	for hex in Hex.disk(axial, 1):
		var cell := Hex.axial_to_offset(hex)
		saved[cell] = setup.map.land_at(cell)
		setup.map.set_land(cell, "plains")
		disk.append(cell)
	var archer := setup.spawn_unit(0, "archer", stand)
	if archer == null or disk.size() != 7:
		print("FAIL volley disk ", disk.size())
		quit(1)
		return false
	setup._refresh_fog()
	game._refresh_board()
	if not _select_unit_title(game, archer.cell, "Archer"):
		return false
	var names: PackedStringArray = []
	for child in game.get_node("%AbilityButtons").get_children():
		names.append(str(child.name))
	var expected := PackedStringArray(["Ability_shoot", "Ability_volley", "OrderGap", "Order_skip", "Order_fortify"])
	if names != expected:
		print("FAIL archer bar ", names)
		quit(1)
		return false
	var volley := _SceneDriver.ability_button(game, "volley")
	var shoot := _SceneDriver.ability_button(game, "shoot")
	if volley == null or shoot == null or volley.disabled or (volley.get_node("Column/NameLabel") as Label).text != "Volley" or (volley.get_node("Column/CooldownLabel") as Label).text != "3":
		print("FAIL volley button")
		quit(1)
		return false
	print("PASS archer bar Shoot then Volley")
	var home := archer.cell
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if archer.cell != step:
		print("FAIL right click did not move the archer to ", step, " still ", archer.cell)
		quit(1)
		return false
	_click_cell(game, home, MOUSE_BUTTON_RIGHT)
	if archer.cell != home:
		print("FAIL archer did not step back")
		quit(1)
		return false
	archer.ap = setup.config.unit("archer").ap
	archer.acted = false
	archer.order = ""
	game._refresh_board()
	print("PASS right click moves the archer")
	var east_unit := setup.spawn_unit(1, "warrior", east)
	var north_unit := setup.spawn_unit(1, "warrior", north)
	var friend := setup.spawn_unit(0, "scout", friendly_cell)
	var city_cell := Hex.axial_to_offset(Hex.neighbor(axial, Hex.NORTHWEST))
	var town := setup.found_city(setup.spawn_unit(1, "settler", city_cell))
	if east_unit == null or north_unit == null or friend == null or town == null:
		print("FAIL volley units did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, home, "Archer"):
		return false
	volley = _SceneDriver.ability_button(game, "volley")
	volley.pressed.emit()
	_hover_cell(game, center)
	var preview: Dictionary = setup.ability_preview(archer, "volley", center)
	var parts := PackedStringArray()
	for hit in preview["hits"]:
		parts.append(str(int((hit as Dictionary)["damage"])))
	var line := "Damage %s   Counter 0" % ", ".join(parts)
	var shown := (game.get_node("%CombatPreview") as Label).text
	var attack := Color(0.95, 0.32, 0.28, 0.95)
	var skipped := Color(0.78, 0.78, 0.82, 0.75)
	var city_hit := _preview_hit_smoke(preview, city_cell)
	if not bool(preview["ok"]) or (preview["hits"] as Array).size() != 3 or city_hit.is_empty() or int(city_hit["counter"]) != 0 or shown != line or shown != game._preview_line(preview) or not shown.contains(str(int(city_hit["damage"]))):
		print("FAIL volley preview '", shown, "' expected ", line)
		quit(1)
		return false
	if not _highlight_tint(game, center).is_equal_approx(attack) or not _highlight_tint(game, friendly_cell).is_equal_approx(skipped) or not _highlight_tint(game, city_cell).is_equal_approx(attack):
		print("FAIL volley tints center ", _highlight_tint(game, center), " friendly ", _highlight_tint(game, friendly_cell), " city ", _highlight_tint(game, city_cell))
		quit(1)
		return false
	var painted := 0
	for cell in disk:
		if _highlight_at(game, cell):
			painted += 1
	if painted != 7:
		print("FAIL volley area highlights ", painted)
		quit(1)
		return false
	print("PASS volley preview ", shown)
	var east_hp := east_unit.hp
	var north_hp := north_unit.hp
	var friend_hp := friend.hp
	var archer_hp := archer.hp
	var city_hp := town.hp
	var city_where := town.cell
	_click_cell(game, center, MOUSE_BUTTON_RIGHT)
	if str(game.get("_ability_id")) != "" or east_unit.hp != east_hp or archer.cell != home:
		print("FAIL right click while aiming should cancel")
		quit(1)
		return false
	volley = _SceneDriver.ability_button(game, "volley")
	volley.pressed.emit()
	_hover_cell(game, center)
	_click_cell(game, center)
	var east_damage := int(_preview_hit_smoke(preview, east)["damage"])
	var north_damage := int(_preview_hit_smoke(preview, north)["damage"])
	var city_damage := int(_preview_hit_smoke(preview, city_cell)["damage"])
	if east_unit.hp != east_hp - east_damage or north_unit.hp != north_hp - north_damage or town.hp != city_hp - city_damage or town.cell != city_where or friend.hp != friend_hp or archer.hp != archer_hp or archer.cell != home or archer.ap != 0:
		print("FAIL volley result east ", east_unit.hp, " north ", north_unit.hp, " city ", town.hp, " friend ", friend.hp, " archer ", archer.hp, " ap ", archer.ap)
		quit(1)
		return false
	if not _select_unit_title(game, home, "Archer"):
		return false
	volley = _SceneDriver.ability_button(game, "volley")
	var ap_text := (game.get_node("%AbilityApLabel") as Label).text
	if not volley.disabled or volley.tooltip_text != GameSetup.REASON_COOLDOWN or (volley.get_node("Column/CooldownLabel") as Label).text != "Cooldown 3" or ap_text != "AP 0 / 2":
		print("FAIL volley cooldown '", (volley.get_node("Column/CooldownLabel") as Label).text, "' tip ", volley.tooltip_text, " ", ap_text)
		quit(1)
		return false
	print("PASS volley from the bar")
	var bow := _shoot_pair(setup, disk)
	if bow.is_empty():
		print("FAIL no tile for the shoot check")
		quit(1)
		return false
	var bow_cell: Vector2i = bow[0]
	var foe_cell: Vector2i = bow[1]
	var bow_land := setup.map.land_at(bow_cell)
	var foe_land := setup.map.land_at(foe_cell)
	setup.map.set_land(bow_cell, "plains")
	setup.map.set_land(foe_cell, "plains")
	var shooter := setup.spawn_unit(0, "archer", bow_cell)
	var target := setup.spawn_unit(1, "warrior", foe_cell)
	if shooter == null or target == null:
		print("FAIL shoot pair did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, bow_cell, "Archer"):
		return false
	shoot = _SceneDriver.ability_button(game, "shoot")
	shoot.pressed.emit()
	_hover_cell(game, foe_cell)
	var shot: Dictionary = setup.ability_preview(shooter, "shoot", foe_cell)
	var shot_line := "Damage %d   Counter 0" % int(shot["damage"])
	shown = (game.get_node("%CombatPreview") as Label).text
	var target_hp := target.hp
	var shooter_hp := shooter.hp
	if not bool(shot["ok"]) or int(shot["counter"]) != 0 or shown != shot_line:
		print("FAIL shoot preview '", shown, "' expected ", shot_line)
		quit(1)
		return false
	_click_cell(game, foe_cell)
	if target.hp != target_hp - int(shot["damage"]) or shooter.hp != shooter_hp or shooter.cell != bow_cell:
		print("FAIL shoot result target ", target.hp, " shooter ", shooter.hp)
		quit(1)
		return false
	print("PASS shoot from the bar has no counter")
	for unit in [archer, east_unit, north_unit, friend, shooter, target]:
		if unit != null and unit.owner >= 0 and unit.owner < setup.players.size():
			setup.players[unit.owner].units.erase(unit)
	_drop_city(setup, town)
	for cell in saved.keys():
		setup.map.set_land(cell, saved[cell])
	setup.map.set_land(bow_cell, bow_land)
	setup.map.set_land(foe_cell, foe_land)
	setup._refresh_fog()
	game._refresh_board()
	return true


func _drop_city(setup: GameSetup, city: MapCity) -> void:
	if city == null:
		return
	setup.cities.erase(city)
	for hex in Hex.disk(Hex.offset_to_axial(city.cell), city.radius):
		var cell := Hex.axial_to_offset(hex)
		if int(setup._city_tiles.get(cell, -1)) != city.id:
			continue
		setup._owners.erase(cell)
		setup._city_tiles.erase(cell)


func _free_disk(setup: GameSetup) -> Vector2i:
	for row in range(3, setup.map.height - 3):
		for col in range(3, setup.map.width - 3):
			var center := Vector2i(col, row)
			var axial := Hex.offset_to_axial(center)
			var open := true
			for hex in Hex.disk(axial, 1):
				var cell := Hex.axial_to_offset(hex)
				if not setup.map.in_bounds(cell) or _cell_taken(setup, cell):
					open = false
					break
			if open:
				return center
	return Vector2i(-1, -1)


func _shoot_pair(setup: GameSetup, reserved: Array) -> Array:
	var blocked := {}
	for cell in reserved:
		blocked[cell] = true
	for row in range(2, setup.map.height - 2):
		for col in range(2, setup.map.width - 2):
			var origin := Vector2i(col, row)
			var foe := _step_smoke(origin, Hex.EAST, 1)
			if blocked.has(origin) or blocked.has(foe):
				continue
			if not setup.map.in_bounds(foe) or _cell_taken(setup, origin) or _cell_taken(setup, foe):
				continue
			return [origin, foe]
	return []


func _step_smoke(cell: Vector2i, direction: int, steps: int) -> Vector2i:
	var axial := Hex.offset_to_axial(cell)
	for _i in steps:
		axial = Hex.neighbor(axial, direction)
	return Hex.axial_to_offset(axial)


func _preview_hit_smoke(preview: Dictionary, cell: Vector2i) -> Dictionary:
	for item in preview["hits"]:
		var hit := item as Dictionary
		if hit["cell"] == cell:
			return hit
	return {}


func _select_unit_title(game: Node, cell: Vector2i, title: String) -> bool:
	_click_cell(game, cell)
	if (game.get_node("%SelectionTitle") as Label).text != title:
		_click_cell(game, cell)
	if (game.get_node("%SelectionTitle") as Label).text != title:
		print("FAIL selected ", (game.get_node("%SelectionTitle") as Label).text, " wanted ", title)
		quit(1)
		return false
	return true


func _move_settler(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var origin := setup.human_settler_cell()
	_click_cell(game, origin, MOUSE_BUTTON_LEFT)
	if game.get_node("%MoveHighlights").get_child_count() < 2:
		print("FAIL highlights ", game.get_node("%MoveHighlights").get_child_count())
		quit(1)
		return false
	var unit: PlayerState.UnitState = null
	for candidate in setup.players[setup.human_index].units:
		if candidate.unit_type == "settler":
			unit = candidate
			break
	var tiles: Dictionary = setup.reachable_tiles(unit)
	if tiles.is_empty():
		print("FAIL no reachable tile")
		quit(1)
		return false
	var dest: Vector2i = tiles.keys()[0]
	_click_cell(game, dest, MOUSE_BUTTON_LEFT)
	if setup.human_settler_cell() != origin:
		print("FAIL left click moved the settler to ", setup.human_settler_cell())
		quit(1)
		return false
	print("PASS left click does not move")
	_click_cell(game, origin, MOUSE_BUTTON_LEFT)
	_click_cell(game, dest, MOUSE_BUTTON_RIGHT)
	if setup.human_settler_cell() != dest:
		print("FAIL right click did not move, still ", setup.human_settler_cell())
		quit(1)
		return false
	print("PASS right click moved to ", dest)
	return true


func _end_turn_with_enter(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	game.set("_rivals_acting", true)
	var frozen := setup.turn
	var frozen_cell := setup.human_settler_cell()
	_press_action(game, "end_turn")
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if setup.turn != frozen or setup.human_settler_cell() != frozen_cell:
		print("FAIL input during rival turns changed the board")
		quit(1)
		return false
	game.set("_rivals_acting", false)
	print("PASS input ignored while rivals act")
	var during := "%d / 50" % setup.turn
	(game.get_node("%MenuButton") as Button).pressed.emit()
	_press_action(game, "end_turn")
	var turn := (game.get_node("%TurnLabel") as Label).text
	if turn != during:
		print("FAIL enter during menu: '", turn, "'")
		quit(1)
		return false
	print("PASS enter ignored while menu is open")
	var before := setup.turn
	(game.get_node("%MenuButton") as Button).pressed.emit()
	_press_action(game, "end_turn")
	# The warrior moved and struck, so End Turn refilled AP and the first press warns.
	if (game.get_node("%EndTurnButton") as Button).text == "End anyway (Enter)":
		_press_action(game, "end_turn")
	turn = (game.get_node("%TurnLabel") as Label).text
	if setup.turn != before + 1 or turn != "%d / 50" % setup.turn:
		print("FAIL enter turn: '", turn, "' core ", setup.turn, " before ", before)
		quit(1)
		return false
	print("PASS enter ends turn ", turn)
	return true


func _warrior_orders(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var warrior := _human_unit(setup, "warrior")
	if warrior == null:
		print("FAIL no warrior")
		quit(1)
		return false
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		print("FAIL selected ", (game.get_node("%SelectionTitle") as Label).text)
		quit(1)
		return false
	var detail := (game.get_node("%SelectionDetail") as Label).text
	if not detail.contains("AP %d / %d" % [warrior.ap, setup.config.unit("warrior").ap]):
		print("FAIL ap panel '", detail, "'")
		quit(1)
		return false
	if not _hover(game, warrior.cell, true):
		return false
	var tip := (game.get_node("%Tooltip") as Label).text
	if not tip.contains("AP %d / %d" % [warrior.ap, setup.config.unit("warrior").ap]):
		print("FAIL ap tooltip '", tip, "'")
		quit(1)
		return false
	var dest := _open_neighbor(setup, warrior.cell)
	if dest.x < 0:
		print("FAIL warrior has no move")
		quit(1)
		return false
	setup.map.set_land(warrior.cell, "plains")
	setup.map.set_land(dest, "plains")
	game._refresh_board()
	_click_cell(game, dest, MOUSE_BUTTON_RIGHT)
	if warrior.cell != dest or warrior.ap != 1:
		print("FAIL warrior move ap ", warrior.ap, " cell ", warrior.cell)
		quit(1)
		return false
	_press_action(game, "fortify_unit")
	if not _select_unit_title(game, dest, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if not detail.contains("Order Fortify") or not warrior.fortified or warrior.ap != 0:
		print("FAIL fortify panel '", detail, "' ap ", warrior.ap)
		quit(1)
		return false
	_press_action(game, "fortify_unit")
	var fortify := _SceneDriver.order_button(game, "fortify")
	if fortify.tooltip_text != GameSetup.REASON_AP or warrior.ap != 0 or not fortify.disabled:
		print("FAIL fortify at 0 AP '", fortify.tooltip_text, "'")
		quit(1)
		return false
	_SceneDriver.order_button(game, "skip").pressed.emit()
	detail = (game.get_node("%SelectionDetail") as Label).text
	# The step already set acted. Skip zeros AP and does not clear that flag.
	if not detail.contains("Skip") or not detail.contains("HP %d / %d" % [warrior.hp, warrior.max_hp]) or warrior.ap != 0 or not warrior.acted:
		print("FAIL skip at 0 AP '", detail, "'")
		quit(1)
		return false
	print("PASS skip and fortify")
	var settler := _human_unit(setup, "settler")
	if settler != null and settler.ap <= 0 and not setup.has_unordered_moves(setup.human_index):
		settler.ap = 1
		settler.order = ""
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	var turn := (game.get_node("%TurnLabel") as Label).text
	var warning := (game.get_node("%EndTurnWarning") as Label).text
	var button := (game.get_node("%EndTurnButton") as Button).text
	if turn != "1 / 50" or warning.is_empty() or button != "End anyway (Enter)":
		print("FAIL warning turn='", turn, "' warning='", warning, "' button='", button, "'")
		quit(1)
		return false
	print("PASS end turn warning")
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	turn = (game.get_node("%TurnLabel") as Label).text
	warning = (game.get_node("%EndTurnWarning") as Label).text
	button = (game.get_node("%EndTurnButton") as Button).text
	if turn != "2 / 50" or button == "End anyway (Enter)" or not button.contains("orders (Enter)"):
		print("FAIL confirm turn='", turn, "' warning='", warning, "' button='", button, "'")
		quit(1)
		return false
	if not warrior.fortified or warrior.ap != setup.config.unit("warrior").ap:
		print("FAIL fortify did not persist ap ", warrior.ap)
		quit(1)
		return false
	print("PASS end turn confirmed")
	return true


func _capture_city_and_settler(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var warrior := _human_unit(setup, "warrior")
	if warrior == null:
		print("FAIL capture has no warrior")
		quit(1)
		return false
	var city_cell := _open_neighbor(setup, warrior.cell)
	if city_cell.x < 0:
		print("FAIL no tile for the rival city")
		quit(1)
		return false
	setup.map.set_land(city_cell, "plains")
	setup.map.set_land(warrior.cell, "plains")
	var rival := 0 if setup.human_index != 0 else 1
	var founder: PlayerState.UnitState = null
	for unit in setup.players[rival].units:
		if unit.unit_type == "settler":
			founder = unit
			break
	if founder == null:
		print("FAIL no rival settler")
		quit(1)
		return false
	founder.cell = city_cell
	var city := setup.found_city(founder)
	if city == null:
		print("FAIL rival city did not found")
		quit(1)
		return false
	# The founder was this rival's only settler. A spare settler keeps them in the
	# game so the capture checks below are about capture, not elimination.
	var keeper := Vector2i(-1, -1)
	for corner in [Vector2i(0, 0), Vector2i(setup.map.width - 1, 0), Vector2i(0, setup.map.height - 1), Vector2i(setup.map.width - 1, setup.map.height - 1)]:
		if setup._unit_at(corner) != null or corner == city_cell or corner == warrior.cell:
			continue
		setup.map.set_land(corner, "plains")
		if setup.spawn_unit(rival, "settler", corner) != null:
			keeper = corner
			break
	if keeper.x < 0:
		print("FAIL keeper settler")
		quit(1)
		return false
	game._refresh_board()
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		print("FAIL capture selection")
		quit(1)
		return false
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	_hover_cell(game, city_cell)
	var preview := (game.get_node("%CombatPreview") as Label).text
	var tip := (game.get_node("%Tooltip") as Label).text
	if not preview.begins_with("Damage") or not preview.contains("Counter") or not tip.contains(preview):
		print("FAIL city preview '", preview, "' tip '", tip, "'")
		quit(1)
		return false
	var dealt := int(setup.ability_preview(warrior, setup.unit_abilities(warrior)[0], city.cell)["damage"])
	if dealt <= 0 or not preview.contains(str(dealt)):
		print("FAIL city damage ", dealt, " preview ", preview)
		quit(1)
		return false
	print("PASS city attack preview ", preview)
	city.hp = dealt
	game._refresh_board()
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	if str(game.get("_ability_id")) != "strike":
		_SceneDriver.ability_button(game, "strike").pressed.emit()
	var home := warrior.cell
	_click_cell(game, city_cell)
	if city.hp != 0 or city.player != rival or warrior.cell != home or warrior.ap != 0:
		print("FAIL city attack hp ", city.hp, " owner ", city.player, " cell ", warrior.cell)
		quit(1)
		return false
	var marker_hp := ""
	for child in game.get_node("%Actors").get_children():
		if str(child.name) == "City_%d" % city.id:
			marker_hp = (child.get_node("Hp") as Label).text
	if marker_hp != "0 / %d" % city.max_hp:
		print("FAIL zero HP marker '", marker_hp, "'")
		quit(1)
		return false
	print("PASS city at 0 HP")
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if not (game.get_node("%EndTurnWarning") as Label).text.is_empty():
		(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if city.hp != 0:
		print("FAIL attacked city healed to ", city.hp)
		quit(1)
		return false
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	var pop_before := city.population
	var income_before := setup.mana_per_turn(setup.human_index)
	_click_cell(game, city_cell, MOUSE_BUTTON_RIGHT)
	if city.player != setup.human_index or warrior.cell != city_cell or warrior.ap != 0:
		print("FAIL capture owner ", city.player, " cell ", warrior.cell, " mp ", warrior.ap)
		quit(1)
		return false
	if city.population != maxi(setup.config.capture_population_min, pop_before - setup.config.capture_population_loss):
		print("FAIL capture pop ", city.population)
		quit(1)
		return false
	if city.hp != roundi(float(city.max_hp) * setup.config.capture_hp_fraction):
		print("FAIL capture hp ", city.hp)
		quit(1)
		return false
	for cell in setup.territory_cells(city):
		if setup.owner_at(cell) != setup.human_index:
			print("FAIL border owner ", cell)
			quit(1)
			return false
	if not _mana_matches(game):
		return false
	if setup.mana_per_turn(setup.human_index) <= income_before:
		print("FAIL income did not move")
		quit(1)
		return false
	var human_color := Color.html(setup.players[setup.human_index].color)
	var tinted := false
	for child in game.get_node("%Actors").get_children():
		if str(child.name) != "City_%d" % city.id:
			continue
		var sprite := child.get_node("Sprite") as Sprite2D
		var mat := sprite.material as ShaderMaterial
		tinted = (mat.get_shader_parameter("team_color") as Color).is_equal_approx(human_color)
	if not tinted:
		print("FAIL captured city color")
		quit(1)
		return false
	if not _select_city(game, city):
		return false
	var hp_line := (game.get_node("%CityHp") as Label).text
	if hp_line != "HP %d / %d" % [city.hp, city.max_hp] or (game.get_node("%CityName") as Label).text != city.city_name:
		print("FAIL captured panel '", hp_line, "'")
		quit(1)
		return false
	print("PASS captured city ", city.city_name, " ", (game.get_node("%ManaLabel") as Label).text, " ", hp_line)
	(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if not (game.get_node("%EndTurnWarning") as Label).text.is_empty():
		(game.get_node("%EndTurnButton") as Button).pressed.emit()
	var settler_cell := _open_neighbor(setup, warrior.cell)
	if settler_cell.x < 0:
		print("FAIL no settler tile")
		quit(1)
		return false
	setup.map.set_land(settler_cell, "plains")
	var settler := setup.spawn_unit(rival, "settler", settler_cell)
	if settler == null:
		print("FAIL rival settler spawn")
		quit(1)
		return false
	game._refresh_board()
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	_click_cell(game, settler_cell, MOUSE_BUTTON_RIGHT)
	if settler.owner != setup.human_index or settler.cell != warrior.cell or warrior.ap != 0:
		print("FAIL settler capture owner ", settler.owner, " cell ", settler.cell, " mp ", warrior.ap)
		quit(1)
		return false
	if not setup.players[setup.human_index].units.has(settler):
		print("FAIL settler did not join the human")
		quit(1)
		return false
	print("PASS settler captured")
	if not _select_city(game, city):
		return false
	city.hp = 0
	var rival_warrior: PlayerState.UnitState = null
	for unit in setup.players[rival].units:
		if unit.unit_type == "warrior":
			rival_warrior = unit
			break
	if rival_warrior == null:
		print("FAIL no rival warrior")
		quit(1)
		return false
	var approach := _open_neighbor(setup, city.cell)
	if approach.x < 0:
		print("FAIL no approach")
		quit(1)
		return false
	setup.map.set_land(approach, "plains")
	setup.map.set_land(city.cell, "plains")
	rival_warrior.cell = approach
	rival_warrior.ap = setup.config.unit("warrior").ap
	if not setup.move_unit(rival_warrior, city.cell):
		print("FAIL rival could not take the city back")
		quit(1)
		return false
	game._refresh_board()
	if (game.get_node("%CityPanel") as CanvasItem).visible:
		print("FAIL panel stayed open after the city changed owner")
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	print("PASS city panel closed")
	return true


func _scripted_combat(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var warrior := _human_unit(setup, "warrior")
	if warrior == null or warrior.ap <= 0:
		print("FAIL warrior cannot attack")
		quit(1)
		return false
	var step := _open_neighbor(setup, warrior.cell)
	if step.x < 0:
		print("FAIL no adjacent tile")
		quit(1)
		return false
	setup.map.set_land(warrior.cell, "plains")
	setup.map.set_land(step, "plains")
	game._refresh_board()
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if warrior.cell != step or warrior.ap != setup.config.unit("warrior").ap - 1:
		print("FAIL combat step ap ", warrior.ap, " cell ", warrior.cell)
		quit(1)
		return false
	var dest := _open_neighbor(setup, warrior.cell)
	if dest.x < 0:
		print("FAIL no tile for the enemy")
		quit(1)
		return false
	setup.map.set_land(dest, "plains")
	var rival := setup.spawn_unit(1, "warrior", dest)
	if rival == null:
		print("FAIL rival did not spawn at ", dest)
		quit(1)
		return false
	game._refresh_board()
	_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, warrior.cell)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		print("FAIL combat selection ", (game.get_node("%SelectionTitle") as Label).text)
		quit(1)
		return false
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	if not _hover(game, dest, true):
		return false
	var preview := (game.get_node("%CombatPreview") as Label).text
	var tip := (game.get_node("%Tooltip") as Label).text
	if not preview.contains("Damage") or not preview.contains("Counter") or not tip.contains("Damage") or not tip.contains("Counter"):
		print("FAIL preview '", preview, "' tip '", tip, "'")
		quit(1)
		return false
	var attack_mark := false
	for child in game.get_node("%MoveHighlights").get_children():
		var tint := (child as CanvasItem).modulate
		if tint.r > tint.g and tint.r > tint.b:
			attack_mark = true
	if not attack_mark:
		print("FAIL no attack highlight")
		quit(1)
		return false
	print("PASS combat preview ", preview)
	var attacker_hp := warrior.hp
	var defender_hp := rival.hp
	var attacker_cell := warrior.cell
	_click_cell(game, dest)
	if warrior.cell != attacker_cell:
		print("FAIL attacker advanced to ", warrior.cell)
		quit(1)
		return false
	if warrior.hp >= attacker_hp or rival.hp >= defender_hp or warrior.ap != 0:
		print("FAIL hp ", warrior.hp, " ", rival.hp, " ap ", warrior.ap)
		quit(1)
		return false
	if not _select_unit_title(game, attacker_cell, "Warrior"):
		return false
	var after := (game.get_node("%SelectionDetail") as Label).text
	if not after.contains("AP 0 / %d" % setup.config.unit("warrior").ap):
		print("FAIL ap after strike '", after, "'")
		quit(1)
		return false
	if not setup.players[1].units.has(rival):
		print("FAIL rival was removed")
		quit(1)
		return false
	print("PASS attack ", attacker_hp, "->", warrior.hp, " ", defender_hp, "->", rival.hp)
	return true


func _human_unit(setup: GameSetup, unit_type: String) -> PlayerState.UnitState:
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == unit_type:
			return unit
	return null


func _other_reachable(setup: GameSetup, unit: PlayerState.UnitState, avoid: Vector2i) -> Vector2i:
	for key in setup.reachable_tiles(unit).keys():
		var cell := key as Vector2i
		if cell != avoid:
			return cell
	return Vector2i(-1, -1)


func _open_neighbor(setup: GameSetup, origin: Vector2i) -> Vector2i:
	var axial := Hex.offset_to_axial(origin)
	for dir in 6:
		var cell := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		if not setup.map.in_bounds(cell):
			continue
		var occupied := false
		for player in setup.players:
			for unit in player.units:
				if unit.cell == cell:
					occupied = true
		if not occupied:
			return cell
	return Vector2i(-1, -1)


func _sprint(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var line := _sprint_line(setup)
	if line.is_empty():
		print("FAIL no open line for sprint")
		quit(1)
		return false
	var saved := {}
	for cell in line:
		saved[cell] = setup.map.land_at(cell)
		setup.map.set_land(cell, "plains")
	var home: Vector2i = line[0]
	var step: Vector2i = line[1]
	var far: Vector2i = line[4]
	var scout := setup.spawn_unit(0, "scout", home)
	if scout == null:
		print("FAIL sprint scout did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, home, "Scout"):
		return false
	var names: PackedStringArray = []
	for child in game.get_node("%AbilityButtons").get_children():
		names.append(str(child.name))
	var expected := PackedStringArray(["Ability_strike", "Ability_sprint", "OrderGap", "Order_skip", "Order_fortify"])
	if names != expected:
		print("FAIL scout bar ", names)
		quit(1)
		return false
	var sprint := _SceneDriver.ability_button(game, "sprint")
	var strike := _SceneDriver.ability_button(game, "strike")
	if sprint == null or strike == null or sprint.disabled or (sprint.get_node("Column/NameLabel") as Label).text != "Sprint" or (sprint.get_node("Column/CooldownLabel") as Label).text != "3":
		print("FAIL sprint button")
		quit(1)
		return false
	if game.get_node("%AbilityButtons").get_node_or_null("Order_found") != null:
		print("FAIL scout bar shows Found")
		quit(1)
		return false
	print("PASS scout bar Strike then Sprint")
	var before := setup.reachable_tiles(scout)
	if before.has(far):
		print("FAIL far tile was already reachable")
		quit(1)
		return false
	sprint.pressed.emit()
	sprint = _SceneDriver.ability_button(game, "sprint")
	var ap_text := (game.get_node("%AbilityApLabel") as Label).text
	var preview := setup.move_reach_preview(scout, "sprint")
	var green := Color(0.45, 0.95, 0.55, 0.95)
	if ap_text != "AP 3 / 3" or scout.ap != 3 or not preview.has(far) or not _highlight_tint(game, far).is_equal_approx(green):
		print("FAIL sprint preview ", ap_text, " tint ", _highlight_tint(game, far), " ap ", scout.ap)
		quit(1)
		return false
	if sprint == null or (sprint.get_node("Column/StateLabel") as Label).text != "Targeting":
		print("FAIL sprint was not targeting")
		quit(1)
		return false
	print("PASS sprint preview ", ap_text)
	_click_cell(game, step)
	if str(game.get("_ability_id")) != "sprint" or scout.cell != home or scout.ap != 3:
		print("FAIL another tile moved or cancelled sprint")
		quit(1)
		return false
	_click_cell(game, home, MOUSE_BUTTON_RIGHT)
	if str(game.get("_ability_id")) != "" or scout.cell != home:
		print("FAIL right click did not cancel sprint")
		quit(1)
		return false
	sprint = _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	sprint = _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	if scout.ap != 5 or not scout.movement_only or str(game.get("_ability_id")) != "":
		print("FAIL button confirm ap ", scout.ap, " only ", scout.movement_only)
		quit(1)
		return false
	ap_text = (game.get_node("%AbilityApLabel") as Label).text
	strike = _SceneDriver.ability_button(game, "strike")
	sprint = _SceneDriver.ability_button(game, "sprint")
	var skip := _SceneDriver.order_button(game, "skip")
	var fortify := _SceneDriver.order_button(game, "fortify")
	if game.get_node("%AbilityButtons").get_node_or_null("Order_found") != null:
		print("FAIL Found appeared on the scout after Sprint")
		quit(1)
		return false
	if ap_text != "AP 5 / 3" or not strike.disabled or strike.tooltip_text != GameSetup.REASON_MOVE_ONLY or not skip.disabled or skip.tooltip_text != GameSetup.REASON_MOVE_ONLY or not fortify.disabled or fortify.tooltip_text != GameSetup.REASON_MOVE_ONLY or not sprint.disabled or sprint.tooltip_text != GameSetup.REASON_MOVE_ONLY:
		print("FAIL after sprint ", ap_text, " strike ", strike.tooltip_text, " skip ", skip.tooltip_text, " fortify ", fortify.tooltip_text)
		quit(1)
		return false
	if not setup.reachable_tiles(scout).has(far) or not _highlight_tint(game, far).is_equal_approx(green):
		print("FAIL reach did not expand after sprint")
		quit(1)
		return false
	print("PASS sprint granted ", ap_text)
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if scout.cell != step or scout.ap != 4 or not scout.movement_only:
		print("FAIL post-sprint move cell ", scout.cell, " ap ", scout.ap)
		quit(1)
		return false
	ap_text = (game.get_node("%AbilityApLabel") as Label).text
	if ap_text != "AP 4 / 3":
		print("FAIL AP after the step ", ap_text)
		quit(1)
		return false
	print("PASS post-sprint move ", ap_text)
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	if end.text == "End anyway (Enter)":
		end.pressed.emit()
	if setup.result != null:
		print("FAIL sprint end turn ended the match")
		quit(1)
		return false
	if not _select_unit_title(game, step, "Scout"):
		return false
	sprint = _SceneDriver.ability_button(game, "sprint")
	strike = _SceneDriver.ability_button(game, "strike")
	if scout.movement_only or scout.ap != 3 or (sprint.get_node("Column/CooldownLabel") as Label).text != "Cooldown 2" or not sprint.disabled or sprint.tooltip_text != GameSetup.REASON_COOLDOWN or strike.disabled:
		print("FAIL cooldown '", (sprint.get_node("Column/CooldownLabel") as Label).text, "' tip ", sprint.tooltip_text, " strike ", strike.disabled, " ap ", scout.ap)
		quit(1)
		return false
	print("PASS sprint cooldown 2")
	var avoid := {}
	for cell in line:
		avoid[cell] = true
	var pair := _open_pair(setup, avoid)
	if pair.is_empty():
		print("FAIL no tile for the fresh strike")
		quit(1)
		return false
	var bow: Vector2i = pair[0]
	var rival_cell: Vector2i = pair[1]
	saved[bow] = setup.map.land_at(bow)
	saved[rival_cell] = setup.map.land_at(rival_cell)
	setup.map.set_land(bow, "plains")
	setup.map.set_land(rival_cell, "plains")
	var fresh := setup.spawn_unit(0, "scout", bow)
	var rival := setup.spawn_unit(1, "warrior", rival_cell)
	if fresh == null or rival == null:
		print("FAIL fresh strike units did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, bow, "Scout"):
		return false
	var fresh_strike := _SceneDriver.ability_button(game, "strike")
	fresh_strike.pressed.emit()
	var shot: Dictionary = setup.ability_preview(fresh, "strike", rival.cell)
	_click_cell(game, rival.cell)
	if not bool(shot["ok"]) or int(shot["damage"]) != 17 or int(shot["counter"]) != 54 or fresh.ap != 0 or not fresh.used_ability or fresh.movement_only or rival.hp != 100 - 17 or fresh.hp != 0:
		print("FAIL fresh scout strike ap ", fresh.ap, " rival ", rival.hp, " scout ", fresh.hp)
		quit(1)
		return false
	print("PASS fresh scout Strike 17 54")
	for unit in [scout, fresh, rival]:
		if setup.players[unit.owner].units.has(unit):
			setup.players[unit.owner].units.erase(unit)
	for cell in saved.keys():
		setup.map.set_land(cell, saved[cell])
	setup._refresh_fog()
	game._refresh_board()
	return true


func _camera_on(game: Node, cell: Vector2i) -> bool:
	var camera := game.get_node("%Camera") as Camera2D
	var seen := camera.position
	game._center_on_cell(cell)
	var want := camera.position
	camera.position = seen
	return seen.is_equal_approx(want)


func _zoom_in(game: Node) -> void:
	var camera := game.get_node("%Camera") as Camera2D
	camera.zoom = Vector2(2, 2)
	game._clamp_camera()


## Finishing the selected unit waits out the config delay before the next
## selection. A click during that wait keeps the clicked unit.
func _advance_timing(game: Node, setup: GameSetup, first: PlayerState.UnitState, other: PlayerState.UnitState, settler: PlayerState.UnitState, home: Vector2i, east: Vector2i) -> bool:
	var delay_was := setup.config.camera_auto_advance_delay_sec
	var pan_was := setup.config.camera_pan_sec
	var other_home := other.cell
	game.honor_timing_in_headless = true
	setup.config.camera_auto_advance_delay_sec = 0.2
	setup.config.camera_pan_sec = 0.0
	var step2 := _offset_step(east, Hex.EAST, 1)
	setup.map.set_land(step2, "plains")
	if not _select_unit_title(game, home, "Warrior"):
		return false
	_click_cell(game, east, MOUSE_BUTTON_RIGHT)
	if first.ap != 1 or int(game.get("_selected_id")) != first.id:
		print("FAIL partial move advanced selected ", game.get("_selected_id"), " ap ", first.ap)
		quit(1)
		return false
	await create_timer(0.3).timeout
	if int(game.get("_selected_id")) != first.id:
		print("FAIL partial move advanced after the delay")
		quit(1)
		return false
	_click_cell(game, step2, MOUSE_BUTTON_RIGHT)
	if first.ap != 0 or int(game.get("_selected_id")) != first.id:
		print("FAIL finish advanced before the delay selected ", game.get("_selected_id"), " ap ", first.ap)
		quit(1)
		return false
	await create_timer(0.08).timeout
	if int(game.get("_selected_id")) != first.id:
		print("FAIL finish advanced during the delay selected ", game.get("_selected_id"))
		quit(1)
		return false
	await create_timer(0.25).timeout
	if int(game.get("_selected_id")) != other.id:
		print("FAIL finish did not advance after the delay selected ", game.get("_selected_id"))
		quit(1)
		return false
	print("PASS auto-advance waits for the delay")
	first.cell = home
	first.ap = 2
	first.order = ""
	first.acted = false
	setup.config.camera_auto_advance_delay_sec = 0.35
	var away := _offset_step(other_home, Hex.EAST, 1)
	var away2 := _offset_step(other_home, Hex.EAST, 2)
	setup.map.set_land(away, "plains")
	setup.map.set_land(away2, "plains")
	game._refresh_board()
	if not _select_unit_title(game, other.cell, "Warrior"):
		return false
	_click_cell(game, away, MOUSE_BUTTON_RIGHT)
	_click_cell(game, away2, MOUSE_BUTTON_RIGHT)
	if other.ap != 0 or int(game.get("_selected_id")) != other.id:
		print("FAIL cancel setup selected ", game.get("_selected_id"), " ap ", other.ap)
		quit(1)
		return false
	_click_cell(game, settler.cell)
	if int(game.get("_selected_id")) != settler.id:
		print("FAIL click during the delay selected ", game.get("_selected_id"))
		quit(1)
		return false
	await create_timer(0.5).timeout
	if int(game.get("_selected_id")) != settler.id:
		print("FAIL the delay still advanced after a click selected ", game.get("_selected_id"))
		quit(1)
		return false
	print("PASS a click during the delay cancels auto-advance")
	other.cell = other_home
	other.ap = 2
	other.order = ""
	other.acted = false
	first.cell = home
	first.ap = 2
	first.order = ""
	first.acted = false
	game._refresh_board()
	if not _select_unit_title(game, home, "Warrior"):
		return false
	_click_cell(game, east, MOUSE_BUTTON_RIGHT)
	_click_cell(game, step2, MOUSE_BUTTON_RIGHT)
	if first.ap != 0 or int(game.get("_selected_id")) != first.id:
		print("FAIL end-turn setup selected ", game.get("_selected_id"), " ap ", first.ap)
		quit(1)
		return false
	var turn := setup.turn
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	if setup.turn != turn or end.text != "End anyway (Enter)" or int(game.get("_selected_id")) != other.id:
		print("FAIL End Turn during the delay turn ", setup.turn, " '", end.text, "' selected ", game.get("_selected_id"))
		quit(1)
		return false
	await create_timer(0.5).timeout
	if setup.turn != turn or int(game.get("_selected_id")) != other.id:
		print("FAIL the cancelled advance changed the End Turn jump")
		quit(1)
		return false
	print("PASS End Turn during the delay still jumps")
	_click_cell(game, settler.cell)
	first.cell = home
	first.ap = 2
	first.order = ""
	first.acted = false
	setup.config.camera_auto_advance_delay_sec = delay_was
	setup.config.camera_pan_sec = pan_was
	game.honor_timing_in_headless = false
	game._refresh_board()
	return true


## The human orders queue through the real handlers. Other human units are
## parked at 0 AP so the list is exactly the units this check spawns. Idle
## cities from earlier smoke steps are filled first so they stay out of the
## unit-only walk, then a dedicated idle-city check runs at the end.
func _orders_queue(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var button := game.get_node("%NextUnitButton") as Button
	if button == null or button.text != "Next Unit (.)":
		print("FAIL Next Unit button")
		quit(1)
		return false
	for unit in setup.players[setup.human_index].units:
		unit.ap = 0
	if not _fill_idle_cities(setup):
		return false
	game._refresh_board()
	if not button.disabled:
		print("FAIL Next Unit stayed enabled with an empty queue")
		quit(1)
		return false
	var spot := _queue_spot(setup)
	if spot.is_empty():
		print("FAIL no open ground for the orders queue")
		quit(1)
		return false
	var home: Vector2i = spot["home"]
	var east: Vector2i = spot["east"]
	var foe_cell: Vector2i = spot["foe"]
	var second: Vector2i = spot["second"]
	var third: Vector2i = spot["third"]
	var far: Vector2i = spot["far"]
	for cell in [home, east, foe_cell, second, third, far]:
		setup.map.set_land(cell, "plains")
	var settler := setup.spawn_unit(0, "settler", far)
	var first := setup.spawn_unit(0, "warrior", home)
	var other := setup.spawn_unit(0, "warrior", second)
	var guard := setup.spawn_unit(0, "warrior", third)
	if settler == null or first == null or other == null or guard == null:
		print("FAIL orders queue units did not spawn")
		quit(1)
		return false
	if not setup.can_found(settler).is_empty():
		print("FAIL settler cannot found: ", setup.can_found(settler))
		quit(1)
		return false
	game._refresh_board()
	if button.disabled or (game.get_node("%EndTurnButton") as Button).text != "4 need orders (Enter)":
		print("FAIL queue start '", (game.get_node("%EndTurnButton") as Button).text, "' disabled ", button.disabled)
		quit(1)
		return false
	if not await _advance_timing(game, setup, first, other, settler, home, east):
		return false
	if not _select_unit_title(game, far, "Settler"):
		return false
	_zoom_in(game)
	var turn := setup.turn
	var zoom := (game.get_node("%Camera") as Camera2D).zoom
	_SceneDriver.order_button(game, "found").pressed.emit()
	if setup.players[setup.human_index].units.has(settler) or int(game.get("_selected_id")) != first.id or not _camera_on(game, home):
		print("FAIL found did not advance to the warrior selected ", game.get("_selected_id"))
		quit(1)
		return false
	if not (game.get_node("%Camera") as Camera2D).zoom.is_equal_approx(zoom):
		print("FAIL found changed the zoom")
		quit(1)
		return false
	print("PASS found jumps to the next unit")
	# The city founded above joins the list. Fill it so the unit walk stays clean.
	if not _fill_idle_cities(setup):
		return false
	game._refresh_board()
	button.pressed.emit()
	if int(game.get("_selected_id")) != other.id or setup.turn != turn:
		print("FAIL Next Unit selected ", game.get("_selected_id"))
		quit(1)
		return false
	_press_action(game, "next_unit")
	if int(game.get("_selected_id")) != guard.id or setup.turn != turn:
		print("FAIL Period selected ", game.get("_selected_id"))
		quit(1)
		return false
	_press_action(game, "next_unit")
	if int(game.get("_selected_id")) != first.id or setup.turn != turn:
		print("FAIL Period did not wrap to the first warrior")
		quit(1)
		return false
	print("PASS Next Unit and Period cycle without ending the turn")
	var end := game.get_node("%EndTurnButton") as Button
	_press_action(game, "end_turn")
	if setup.turn != turn or end.text != "End anyway (Enter)" or int(game.get("_selected_id")) != other.id:
		print("FAIL Enter did not jump turn ", setup.turn, " button '", end.text, "' selected ", game.get("_selected_id"))
		quit(1)
		return false
	if setup.units_needing_orders(setup.human_index).size() != 3:
		print("FAIL Enter consumed the queue ", setup.units_needing_orders(setup.human_index).size())
		quit(1)
		return false
	print("PASS Enter jumps while units need orders")
	_click_cell(game, other.cell)
	if end.text == "End anyway (Enter)" or not end.text.contains("orders (Enter)"):
		print("FAIL click did not clear End anyway '", end.text, "'")
		quit(1)
		return false
	if not _select_unit_title(game, third, "Warrior"):
		return false
	_SceneDriver.order_button(game, "fortify").pressed.emit()
	if not guard.fortified or setup.unit_needs_orders(guard) or int(game.get("_selected_id")) == guard.id:
		print("FAIL fortify stayed selected ", game.get("_selected_id"))
		quit(1)
		return false
	print("PASS fortify leaves the queue")
	if not _select_unit_title(game, second, "Warrior"):
		return false
	var step := _offset_step(second, Hex.EAST, 1)
	var past := _offset_step(step, Hex.EAST, 1)
	setup.map.set_land(step, "plains")
	setup.map.set_land(past, "plains")
	if _cell_taken(setup, step) or _cell_taken(setup, past):
		print("FAIL mover has no two-step lane")
		quit(1)
		return false
	var camera := game.get_node("%Camera") as Camera2D
	var cam := camera.position
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if other.cell != step or other.ap != 1 or int(game.get("_selected_id")) != other.id or not camera.position.is_equal_approx(cam):
		print("FAIL partial move advanced ap ", other.ap, " selected ", game.get("_selected_id"))
		quit(1)
		return false
	_click_cell(game, past, MOUSE_BUTTON_RIGHT)
	if other.ap != 0 or int(game.get("_selected_id")) != first.id or not _camera_on(game, home):
		print("FAIL last-AP move selected ", game.get("_selected_id"), " ap ", other.ap)
		quit(1)
		return false
	print("PASS a partial move stays and the finishing move jumps")
	var rival := setup.spawn_unit(1, "warrior", foe_cell)
	if rival == null:
		print("FAIL orders rival did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, home, "Warrior"):
		return false
	var stay := camera.position
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	_click_cell(game, foe_cell)
	if first.ap != 0 or int(game.get("_selected_id")) != first.id or not camera.position.is_equal_approx(stay) or not _mark_is(game, first, 0.55):
		print("FAIL last strike left the warrior selected ", game.get("_selected_id"), " ap ", first.ap)
		quit(1)
		return false
	print("PASS strike stays when no other unit needs orders")
	var sline := _sprint_line(setup)
	if sline.size() < 6:
		print("FAIL no sprint line for the queue")
		quit(1)
		return false
	for cell in sline:
		setup.map.set_land(cell, "plains")
	var scout := setup.spawn_unit(0, "scout", sline[0])
	if scout == null:
		print("FAIL queue scout did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, sline[0], "Scout"):
		return false
	var sprint := _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	sprint = _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	if scout.ap != 5 or not setup.unit_needs_orders(scout) or int(game.get("_selected_id")) != scout.id:
		print("FAIL sprint left the queue ap ", scout.ap, " selected ", game.get("_selected_id"))
		quit(1)
		return false
	for i in range(1, 6):
		_click_cell(game, sline[i], MOUSE_BUTTON_RIGHT)
	if scout.ap != 0 or setup.unit_needs_orders(scout):
		print("FAIL sprint AP remained ", scout.ap)
		quit(1)
		return false
	print("PASS a Sprinted scout stays in the queue until the last AP")
	if not _clear_orders_except(game, setup, -1):
		return false
	game._refresh_board()
	end = game.get_node("%EndTurnButton") as Button
	if end.text != "End Turn (Enter)" or not (game.get_node("%EndTurnWarning") as Label).text.is_empty() or not button.disabled:
		print("FAIL empty queue button '", end.text, "'")
		quit(1)
		return false
	var turn_before := setup.turn
	_press_action(game, "end_turn")
	if setup.turn != turn_before + 1 or end.text == "End anyway (Enter)":
		print("FAIL empty Enter did not end turn ", setup.turn, " '", end.text, "'")
		quit(1)
		return false
	var opening := setup.items_needing_orders(setup.human_index)
	if opening.is_empty():
		print("FAIL opening queue empty")
		quit(1)
		return false
	if str(opening[0].get("kind", "")) == GameSetup.ORDERS_UNIT:
		var opened := opening[0].get("unit") as PlayerState.UnitState
		if opened == null or int(game.get("_selected_id")) != opened.id or not _camera_on(game, opened.cell):
			print("FAIL opening selection ", game.get("_selected_id"))
			quit(1)
			return false
	if setup.unit_needs_orders(guard) or int(game.get("_selected_id")) == guard.id:
		print("FAIL fortified unit was selected next turn")
		quit(1)
		return false
	if _mark_is(game, first, 0.55):
		print("FAIL dimming stayed after End Turn")
		quit(1)
		return false
	print("PASS Enter ends only when the queue is empty")
	if not _stuck_sprint_escape(game):
		return false
	if not _idle_city_orders(game):
		return false
	print("PASS orders queue")
	return true


func _fill_idle_cities(setup: GameSetup) -> bool:
	for city in setup.cities_needing_orders(setup.human_index):
		var reason := setup.enqueue(city, "warrior")
		if not reason.is_empty():
			print("FAIL could not fill idle city ", city.id, " ", reason)
			quit(1)
			return false
	return true


func _idle_city_orders(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if not _clear_orders_except(game, setup, -1):
		return false
	var city: MapCity = null
	for candidate in setup.cities:
		if candidate.player == setup.human_index:
			city = candidate
			break
	if city == null:
		print("FAIL no human city for idle orders")
		quit(1)
		return false
	city.queue.clear()
	city.production_stored = 0
	for unit in setup.players[setup.human_index].units:
		unit.ap = 0
		unit.order = GameSetup.ORDER_SKIP
	game._refresh_board()
	var end := game.get_node("%EndTurnButton") as Button
	if end.text != "1 needs orders (Enter)" or not setup.city_needs_orders(city):
		print("FAIL idle city count '", end.text, "'")
		quit(1)
		return false
	(game.get_node("%NextUnitButton") as Button).pressed.emit()
	if int(game.get("_selected_city_id")) != city.id or int(game.get("_selected_id")) >= 0:
		print("FAIL Next Unit did not land on the idle city")
		quit(1)
		return false
	if not (game.get_node("%CityPanel") as PanelContainer).visible:
		print("FAIL CityPanel stayed closed on the idle city")
		quit(1)
		return false
	print("PASS Next Unit opens an idle city")
	var turn := setup.turn
	end.pressed.emit()
	if setup.turn != turn or end.text != "End anyway (Enter)":
		print("FAIL End Turn did not arm End anyway on the city '", end.text, "'")
		quit(1)
		return false
	if (game.get_node("%EndTurnWarning") as Label).text != "Cities still need production. End Turn again to continue.":
		print("FAIL city End anyway warning '", (game.get_node("%EndTurnWarning") as Label).text, "'")
		quit(1)
		return false
	_SceneDriver.spare_settlers(setup, false)
	game._refresh_board()
	end.pressed.emit()
	if setup.turn != turn + 1 or setup.result != null:
		print("FAIL End anyway from a city did not end the turn")
		quit(1)
		return false
	print("PASS End anyway ends from an idle city")
	city = null
	for candidate in setup.cities:
		if candidate.player == setup.human_index and setup.city_needs_orders(candidate):
			city = candidate
			break
	if city == null:
		print("FAIL no idle city after End Turn")
		quit(1)
		return false
	for unit in setup.players[setup.human_index].units:
		unit.ap = 0
		unit.order = GameSetup.ORDER_SKIP
	game._selected_id = -1
	game._selected_city_id = -1
	game._refresh_board()
	(game.get_node("%NextUnitButton") as Button).pressed.emit()
	if int(game.get("_selected_city_id")) != city.id:
		print("FAIL could not reselect idle city")
		quit(1)
		return false
	(game.get_node("%BuildWarrior") as Button).pressed.emit()
	if setup.city_needs_orders(city) or city.queue.is_empty():
		print("FAIL queueing did not remove the idle city")
		quit(1)
		return false
	print("PASS queueing removes the idle city")
	return true


func _clear_orders_except(game: Node, setup: GameSetup, keep_id: int) -> bool:
	var guard := 0
	while guard < 24:
		guard += 1
		var unit: PlayerState.UnitState = null
		for candidate in setup.units_needing_orders(setup.human_index):
			if candidate.id != keep_id:
				unit = candidate
				break
		if unit == null:
			return _fill_idle_cities(setup)
		if unit.movement_only:
			print("FAIL cannot skip a movement-only unit out of the queue")
			quit(1)
			return false
		if not _select_unit_title(game, unit.cell, unit.unit_type.capitalize()):
			return false
		var skip := _SceneDriver.order_button(game, "skip")
		if skip == null or skip.disabled:
			print("FAIL skip missing for ", unit.unit_type)
			quit(1)
			return false
		skip.pressed.emit()
		if setup.unit_needs_orders(unit):
			print("FAIL skip left ", unit.unit_type, " in the queue")
			quit(1)
			return false
	print("FAIL the queue did not empty")
	quit(1)
	return false


func _stuck_sprint_escape(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var line := _sprint_line(setup)
	if line.size() < 2:
		print("FAIL no tile for the stuck scout")
		quit(1)
		return false
	for cell in line:
		setup.map.set_land(cell, "plains")
	var scout := setup.spawn_unit(0, "scout", line[0])
	if scout == null:
		print("FAIL stuck scout did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, line[0], "Scout"):
		return false
	var sprint := _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	sprint = _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	if scout.ap <= setup.config.unit("scout").ap or not scout.movement_only:
		print("FAIL stuck scout did not sprint ap ", scout.ap)
		quit(1)
		return false
	var axial := Hex.offset_to_axial(scout.cell)
	for dir in 6:
		var neighbor := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		if setup.map.in_bounds(neighbor):
			setup.map.set_land(neighbor, "water")
	game._refresh_board()
	if not setup.reachable_tiles(scout).is_empty() or setup.skip_reason(scout) != GameSetup.REASON_MOVE_ONLY:
		print("FAIL stuck scout can still act")
		quit(1)
		return false
	if not _clear_orders_except(game, setup, scout.id):
		return false
	if setup.units_needing_orders(setup.human_index).size() != 1 or not setup.unit_needs_orders(scout):
		print("FAIL stuck scout is not the only unit in the queue")
		quit(1)
		return false
	if not _select_unit_title(game, scout.cell, "Scout"):
		return false
	var end := game.get_node("%EndTurnButton") as Button
	var turn_before := setup.turn
	end.pressed.emit()
	if setup.turn != turn_before or end.text != "End anyway (Enter)" or int(game.get("_selected_id")) != scout.id:
		print("FAIL first End Turn ended or left the scout turn ", setup.turn, " '", end.text, "'")
		quit(1)
		return false
	_click_cell(game, scout.cell)
	if setup.turn != turn_before or end.text == "End anyway (Enter)":
		print("FAIL click kept End anyway or ended the turn '", end.text, "'")
		quit(1)
		return false
	end.pressed.emit()
	if setup.turn != turn_before or end.text != "End anyway (Enter)":
		print("FAIL End Turn after a click ended the turn ", setup.turn, " '", end.text, "'")
		quit(1)
		return false
	end.pressed.emit()
	if setup.turn != turn_before + 1 or scout.movement_only or scout.ap != setup.config.unit("scout").ap:
		print("FAIL second press did not end the stuck turn ", setup.turn, " ap ", scout.ap, " only ", scout.movement_only)
		quit(1)
		return false
	print("PASS End anyway escapes a Sprinted scout that cannot spend its AP")
	return true


func _queue_spot(setup: GameSetup) -> Dictionary:
	var min_distance := setup.config.city_min_distance
	for row in range(3, setup.map.height - 4):
		for col in range(3, setup.map.width - 6):
			var home := Vector2i(col, row)
			var east := _offset_step(home, Hex.EAST, 1)
			var foe := _offset_step(home, Hex.NORTHEAST, 1)
			var second := _offset_step(home, Hex.EAST, 4)
			var third := _offset_step(home, Hex.WEST, 2)
			var far := _offset_step(home, Hex.SOUTHWEST, 3)
			var cells: Array[Vector2i] = [
				home, east, foe, second, third, far,
				_offset_step(second, Hex.EAST, 1), _offset_step(second, Hex.EAST, 2),
				_offset_step(third, Hex.EAST, 1), _offset_step(third, Hex.EAST, 2),
			]
			var open := true
			for cell in cells:
				if not setup.map.in_bounds(cell) or _cell_taken(setup, cell) or setup.owner_at(cell) != -1:
					open = false
					break
				for city in setup.cities:
					if Hex.distance(Hex.offset_to_axial(cell), Hex.offset_to_axial(city.cell)) < min_distance:
						open = false
						break
			if open:
				return {"home": home, "east": east, "foe": foe, "second": second, "third": third, "far": far}
	return {}


## Move, Sprint, and Skip through the real handlers. A unit at 0 AP dims.
## Finishing the selected unit jumps to the next one that needs orders.
## Sprint stays bright until the last AP is spent. Skip still heals.
func _auto_finish(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var line := _sprint_line(setup)
	if line.size() < 3:
		print("FAIL no line for the finishing move")
		quit(1)
		return false
	for cell in line:
		setup.map.set_land(cell, "plains")
	var home: Vector2i = line[0]
	var step: Vector2i = line[1]
	var last: Vector2i = line[2]
	var warrior := setup.spawn_unit(0, "warrior", home)
	if warrior == null:
		print("FAIL auto-finish warrior did not spawn")
		quit(1)
		return false
	var hp_before := warrior.hp
	game._refresh_board()
	if not _select_unit_title(game, home, "Warrior"):
		return false
	if int(game.get("_selected_id")) != warrior.id or setup.unit_turn_done(warrior):
		print("FAIL warrior selection ", game.get("_selected_id"))
		quit(1)
		return false
	var detail := (game.get_node("%SelectionDetail") as Label).text
	if detail.contains("Done") or not detail.contains("Order None") or not _mark_is(game, warrior, 1.0):
		print("FAIL fresh warrior '", detail, "' alpha ", _done_alpha(game, warrior))
		quit(1)
		return false
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	detail = (game.get_node("%SelectionDetail") as Label).text
	if warrior.cell != step or warrior.ap != 1 or setup.unit_turn_done(warrior) or int(game.get("_selected_id")) != warrior.id or detail.contains("Done") or not _mark_is(game, warrior, 1.0):
		print("FAIL partial move ap ", warrior.ap, " detail '", detail, "' alpha ", _done_alpha(game, warrior))
		quit(1)
		return false
	var camera := game.get_node("%Camera") as Camera2D
	_zoom_in(game)
	var cam := camera.position
	_click_cell(game, last, MOUSE_BUTTON_RIGHT)
	detail = (game.get_node("%SelectionDetail") as Label).text
	if warrior.cell != last or warrior.ap != 0 or not warrior.acted or not setup.unit_turn_done(warrior):
		print("FAIL finishing move ap ", warrior.ap, " cell ", warrior.cell)
		quit(1)
		return false
	var next := setup.next_unit_needing_orders(setup.human_index, warrior.id)
	if next == null or int(game.get("_selected_id")) != next.id or not _camera_on(game, next.cell):
		print("FAIL finish did not advance to ", -1 if next == null else next.id, " selected ", game.get("_selected_id"), " camera ", camera.position, " was ", cam)
		quit(1)
		return false
	if not _mark_is(game, warrior, 0.55) or not _hp_bar_opaque(game, warrior):
		print("FAIL done warrior alpha ", _done_alpha(game, warrior))
		quit(1)
		return false
	if not _select_unit_title(game, last, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if int(game.get("_selected_id")) != warrior.id or not detail.contains("Order Done") or not detail.contains("AP 0 /"):
		print("FAIL re-select of a done warrior '", detail, "'")
		quit(1)
		return false
	var strike := _SceneDriver.ability_button(game, "strike")
	if strike == null or not strike.disabled or strike.tooltip_text != GameSetup.REASON_AP:
		print("FAIL done bar ", strike.tooltip_text if strike != null else "missing")
		quit(1)
		return false
	_click_cell(game, step, MOUSE_BUTTON_RIGHT)
	if warrior.cell != last or warrior.ap != 0 or int(game.get("_selected_id")) != warrior.id:
		print("FAIL right click moved a done warrior")
		quit(1)
		return false
	print("PASS move to 0 AP dims, says Done, and jumps to the next unit")
	if not setup.has_unordered_moves(setup.human_index):
		print("FAIL expected another unit with AP")
		quit(1)
		return false
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	var warning := (game.get_node("%EndTurnWarning") as Label).text
	if end.text != "End anyway (Enter)" or warning.is_empty():
		print("FAIL warning missing while AP remains '", warning, "' ", end.text)
		quit(1)
		return false
	_click_cell(game, last)
	if end.text == "End anyway (Enter)" or not end.text.contains("orders (Enter)") or not (game.get_node("%EndTurnWarning") as Label).text.contains("orders (Enter)"):
		print("FAIL warning stuck after the click '", end.text, "'")
		quit(1)
		return false
	print("PASS end turn warning while some unit still has AP")
	var avoid := {}
	for cell in line:
		avoid[cell] = true
	var sline := _sprint_line(setup)
	if sline.size() < 6:
		print("FAIL no line for sprint auto-finish")
		quit(1)
		return false
	for cell in sline:
		setup.map.set_land(cell, "plains")
		avoid[cell] = true
	var scout := setup.spawn_unit(0, "scout", sline[0])
	if scout == null:
		print("FAIL auto-finish scout did not spawn")
		quit(1)
		return false
	game._refresh_board()
	if not _select_unit_title(game, sline[0], "Scout"):
		return false
	var sprint := _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	sprint = _SceneDriver.ability_button(game, "sprint")
	sprint.pressed.emit()
	detail = (game.get_node("%SelectionDetail") as Label).text
	if scout.ap != 5 or not scout.movement_only or setup.unit_turn_done(scout) or detail.contains("Done") or not _mark_is(game, scout, 1.0) or int(game.get("_selected_id")) != scout.id:
		print("FAIL sprint leftover ap ", scout.ap, " detail '", detail, "' alpha ", _done_alpha(game, scout))
		quit(1)
		return false
	print("PASS sprint leftover stays active")
	for i in range(1, 5):
		_click_cell(game, sline[i], MOUSE_BUTTON_RIGHT)
		if scout.cell != sline[i] or scout.ap != 5 - i or setup.unit_turn_done(scout) or not _mark_is(game, scout, 1.0):
			print("FAIL sprint step ", i, " ap ", scout.ap, " alpha ", _done_alpha(game, scout))
			quit(1)
			return false
	setup.map.set_land(sline[5], "forest")
	game._refresh_board()
	_zoom_in(game)
	cam = camera.position
	_click_cell(game, sline[5], MOUSE_BUTTON_RIGHT)
	detail = (game.get_node("%SelectionDetail") as Label).text
	strike = _SceneDriver.ability_button(game, "strike")
	if scout.cell != sline[5] or scout.ap != 0 or not scout.movement_only or not setup.unit_turn_done(scout):
		print("FAIL sprint spent ap ", scout.ap, " cell ", scout.cell)
		quit(1)
		return false
	var scout_next := setup.next_unit_needing_orders(setup.human_index, scout.id)
	if scout_next == null or int(game.get("_selected_id")) != scout_next.id or not _camera_on(game, scout_next.cell):
		print("FAIL sprint finish did not advance to ", -1 if scout_next == null else scout_next.id, " selected ", game.get("_selected_id"), " camera ", camera.position, " was ", cam)
		quit(1)
		return false
	if not _mark_is(game, scout, 0.55):
		print("FAIL sprint done alpha ", _done_alpha(game, scout))
		quit(1)
		return false
	if not _select_unit_title(game, sline[5], "Scout"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	strike = _SceneDriver.ability_button(game, "strike")
	if not detail.contains("Order Done") or strike == null or not strike.disabled or strike.tooltip_text != GameSetup.REASON_MOVE_ONLY:
		print("FAIL sprint done '", detail, "' tip ", strike.tooltip_text if strike != null else "missing")
		quit(1)
		return false
	_click_cell(game, sline[4], MOUSE_BUTTON_RIGHT)
	if scout.cell != sline[5]:
		print("FAIL right click moved a done scout")
		quit(1)
		return false
	print("PASS sprint dims only after the last AP")
	var healer_cell := _free_cell(setup, avoid)
	if healer_cell.x < 0:
		print("FAIL no tile for the skipped unit")
		quit(1)
		return false
	setup.map.set_land(healer_cell, "plains")
	avoid[healer_cell] = true
	var healer := setup.spawn_unit(0, "warrior", healer_cell)
	if healer == null:
		print("FAIL skipped warrior did not spawn")
		quit(1)
		return false
	healer.hp = 40
	game._refresh_board()
	if not _select_unit_title(game, healer_cell, "Warrior"):
		return false
	var skip := _SceneDriver.order_button(game, "skip")
	skip.pressed.emit()
	if healer.ap != 0 or healer.acted or healer.order != GameSetup.ORDER_SKIP or not setup.unit_turn_done(healer):
		print("FAIL skip ap ", healer.ap, " acted ", healer.acted)
		quit(1)
		return false
	if not _select_unit_title(game, healer_cell, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if not detail.contains("Skip") or detail.contains("Order Done") or not _mark_is(game, healer, 0.55):
		print("FAIL skip mark '", detail, "' alpha ", _done_alpha(game, healer))
		quit(1)
		return false
	print("PASS skip dims without counting as acted")
	var guard_cell := _free_cell(setup, avoid)
	if guard_cell.x < 0:
		print("FAIL no tile for fortify")
		quit(1)
		return false
	setup.map.set_land(guard_cell, "plains")
	avoid[guard_cell] = true
	var guard := setup.spawn_unit(0, "warrior", guard_cell)
	if guard == null:
		print("FAIL fortify warrior did not spawn")
		quit(1)
		return false
	guard.hp = 40
	game._refresh_board()
	if not _select_unit_title(game, guard_cell, "Warrior"):
		return false
	_SceneDriver.order_button(game, "fortify").pressed.emit()
	if guard.ap != 0 or guard.acted or not guard.fortified or not setup.unit_turn_done(guard):
		print("FAIL fortify ap ", guard.ap, " acted ", guard.acted)
		quit(1)
		return false
	if not _select_unit_title(game, guard_cell, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if not detail.contains("Order Fortify") or detail.contains("Done") or not _mark_is(game, guard, 0.55):
		print("FAIL fortify mark '", detail, "' ap ", guard.ap, " alpha ", _done_alpha(game, guard))
		quit(1)
		return false
	var pair := _rival_pair(setup, last, avoid)
	if pair.is_empty():
		print("FAIL no visible tiles for a rival")
		quit(1)
		return false
	var near: Vector2i = pair[0]
	var beside: Vector2i = pair[1]
	setup.map.set_land(near, "plains")
	setup.map.set_land(beside, "plains")
	var rival := setup.spawn_unit(1, "warrior", near)
	if rival == null:
		print("FAIL rival did not spawn")
		quit(1)
		return false
	if not setup.move_unit(rival, beside) or rival.ap != 1 or setup.unit_turn_done(rival):
		print("FAIL rival partial ap ", rival.ap)
		quit(1)
		return false
	if not setup.move_unit(rival, near) or rival.ap != 0 or not setup.unit_turn_done(rival):
		print("FAIL rival did not finish")
		quit(1)
		return false
	game._refresh_board()
	if not setup.fog.unit_visible(setup.human_index, rival.cell) or not _mark_is(game, rival, 0.55):
		print("FAIL rival dim visible ", setup.fog.unit_visible(setup.human_index, rival.cell), " alpha ", _done_alpha(game, rival))
		quit(1)
		return false
	print("PASS a visible rival at 0 AP is dimmed")
	if not _skip_unordered(game, setup):
		return false
	if setup.has_unordered_moves(setup.human_index):
		print("FAIL unordered moves remained")
		quit(1)
		return false
	# Rivals have had enough turns to walk into this scripted heal check.
	# Freeze them for the rest of this game so the HP numbers stay the human's.
	# A restart loads the file again and turns the AI back on.
	for player in setup.players:
		if player.human:
			continue
		for unit in player.units:
			unit.ap = 0
			unit.movement_only = false
	setup.config.ai_enabled = false
	var turn_before := setup.turn
	end.pressed.emit()
	if end.text == "End anyway (Enter)":
		print("FAIL warning stayed with no AP left")
		quit(1)
		return false
	if setup.result != null or setup.turn != turn_before + 1:
		print("FAIL end turn result ", setup.result, " turn ", setup.turn)
		quit(1)
		return false
	if healer.hp != 50 or warrior.hp != hp_before or warrior.ap != setup.config.unit("warrior").ap or setup.unit_turn_done(warrior):
		print("FAIL after turn healer ", healer.hp, " warrior hp ", warrior.hp, " ap ", warrior.ap)
		quit(1)
		return false
	if guard.hp != 50 or not guard.fortified or guard.ap != setup.config.unit("warrior").ap or setup.unit_turn_done(guard):
		print("FAIL fortify refill hp ", guard.hp, " ap ", guard.ap, " done ", setup.unit_turn_done(guard))
		quit(1)
		return false
	if scout.movement_only or scout.ap != setup.config.unit("scout").ap or setup.unit_turn_done(scout):
		print("FAIL scout refill ap ", scout.ap, " only ", scout.movement_only)
		quit(1)
		return false
	game._refresh_board()
	if not _mark_is(game, warrior, 1.0) or not _mark_is(game, scout, 1.0) or not _mark_is(game, healer, 1.0) or not _mark_is(game, guard, 1.0) or not _mark_is(game, rival, 1.0):
		print("FAIL dimming stayed warrior ", _done_alpha(game, warrior), " scout ", _done_alpha(game, scout), " guard ", _done_alpha(game, guard))
		quit(1)
		return false
	if not _select_unit_title(game, warrior.cell, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if detail.contains("Done") or not detail.contains("Order None") or not detail.contains("AP %d / %d" % [warrior.ap, setup.config.unit("warrior").ap]):
		print("FAIL refilled panel '", detail, "'")
		quit(1)
		return false
	if not _select_unit_title(game, guard.cell, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	if not detail.contains("Order Fortify") or detail.contains("Done") or not _mark_is(game, guard, 1.0):
		print("FAIL fortified refill '", detail, "' alpha ", _done_alpha(game, guard))
		quit(1)
		return false
	print("PASS end turn clears the dim and still heals Skip and Fortify")
	return true


func _skip_unordered(game: Node, setup: GameSetup) -> bool:
	var human := setup.human_index
	var pending: Array[PlayerState.UnitState] = []
	for unit in setup.players[human].units:
		if unit.ap > 0 and unit.order.is_empty():
			pending.append(unit)
	for unit in pending:
		if unit.movement_only:
			if not _spend_movement_only(game, setup, unit):
				return false
			continue
		var title := unit.unit_type.capitalize()
		if (game.get_node("%SelectionTitle") as Label).text != title or int(game.get("_selected_id")) != unit.id:
			if not _select_unit_title(game, unit.cell, title):
				return false
		var skip := _SceneDriver.order_button(game, "skip")
		if skip == null or skip.disabled:
			print("FAIL cannot skip ", unit.unit_type, " ", skip.tooltip_text if skip != null else "missing")
			quit(1)
			return false
		skip.pressed.emit()
		if unit.ap != 0 or unit.acted:
			print("FAIL skip left ", unit.unit_type, " ap ", unit.ap, " acted ", unit.acted)
			quit(1)
			return false
	return true


func _spend_movement_only(game: Node, setup: GameSetup, unit: PlayerState.UnitState) -> bool:
	var guard := 0
	while unit.ap > 0 and guard < 12:
		guard += 1
		var tiles: Dictionary = setup.reachable_tiles(unit)
		if tiles.is_empty():
			print("FAIL movement-only unit cannot spend ", unit.ap)
			quit(1)
			return false
		var dest: Vector2i = tiles.keys()[0]
		setup.map.set_land(dest, "plains")
		if not setup.move_unit(unit, dest):
			print("FAIL movement-only step failed")
			quit(1)
			return false
	game._refresh_board()
	if unit.ap != 0:
		print("FAIL movement-only AP remained ", unit.ap)
		quit(1)
		return false
	return true


func _free_cell(setup: GameSetup, avoid: Dictionary) -> Vector2i:
	for row in range(1, setup.map.height - 1):
		for col in range(1, setup.map.width - 1):
			var cell := Vector2i(col, row)
			if avoid.has(cell) or _cell_taken(setup, cell):
				continue
			return cell
	return Vector2i(-1, -1)


func _rival_pair(setup: GameSetup, anchor: Vector2i, avoid: Dictionary) -> Array:
	var axial := Hex.offset_to_axial(anchor)
	for dir in 6:
		var n1 := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		var n2_axial := Hex.neighbor(Hex.offset_to_axial(n1), (dir + 1) % 6)
		var n2 := Hex.axial_to_offset(n2_axial)
		if not setup.map.in_bounds(n1) or not setup.map.in_bounds(n2):
			continue
		if avoid.has(n1) or avoid.has(n2) or _cell_taken(setup, n1) or _cell_taken(setup, n2):
			continue
		if Hex.distance(axial, Hex.offset_to_axial(n1)) > 2 or Hex.distance(axial, n2_axial) > 2:
			continue
		return [n1, n2]
	return []


func _done_alpha(game: Node, unit: PlayerState.UnitState) -> float:
	var sprite := game.get_node("%Actors").get_node_or_null("Unit_%d" % unit.id) as CanvasItem
	if sprite == null:
		return -1.0
	return sprite.self_modulate.a


func _mark_is(game: Node, unit: PlayerState.UnitState, alpha: float) -> bool:
	return is_equal_approx(_done_alpha(game, unit), alpha)


func _hp_bar_opaque(game: Node, unit: PlayerState.UnitState) -> bool:
	var sprite := game.get_node("%Actors").get_node_or_null("Unit_%d" % unit.id) as Node
	if sprite == null:
		return false
	var bar := sprite.get_node_or_null("HpBar") as CanvasItem
	return bar != null and bar.visible and is_equal_approx(bar.modulate.a, 1.0) and is_equal_approx(bar.self_modulate.a, 1.0)


func _open_pair(setup: GameSetup, avoid: Dictionary) -> Array:
	for row in range(1, setup.map.height - 1):
		for col in range(1, setup.map.width - 2):
			var origin := Vector2i(col, row)
			var foe := _step_smoke(origin, Hex.EAST, 1)
			if avoid.has(origin) or avoid.has(foe):
				continue
			if not setup.map.in_bounds(foe) or _cell_taken(setup, origin) or _cell_taken(setup, foe):
				continue
			return [origin, foe]
	return []


func _sprint_line(setup: GameSetup) -> Array:
	for row in range(2, setup.map.height - 2):
		for col in range(2, setup.map.width - 8):
			var origin := Vector2i(col, row)
			var cells: Array[Vector2i] = [origin]
			var open := true
			var cursor := origin
			for _i in 6:
				cursor = _step_smoke(cursor, Hex.EAST, 1)
				if not setup.map.in_bounds(cursor) or _cell_taken(setup, cursor):
					open = false
					break
				cells.append(cursor)
			if open and not _cell_taken(setup, origin):
				return cells
	return []


func _train_scout(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if setup.cities.is_empty():
		print("FAIL no city to open")
		quit(1)
		return false
	var city := _human_city(setup)
	if city == null:
		print("FAIL no human city to open")
		quit(1)
		return false
	_click_cell(game, city.cell)
	var panel := game.get_node("%CityPanel") as PanelContainer
	if not panel.visible:
		print("FAIL city panel hidden")
		quit(1)
		return false
	var food := (game.get_node("%CityFood") as Label).text
	var prod := (game.get_node("%CityProduction") as Label).text
	var mana := (game.get_node("%CityMana") as Label).text
	var growth := (game.get_node("%GrowthLabel") as Label).text
	var border := (game.get_node("%BorderLabel") as Label).text
	var yields: Dictionary = setup.city_yields(city)
	if food != "Food %d" % int(yields["food"]) or prod != "Production %d" % int(yields["production"]) or mana != "Mana %d" % int(yields["mana"]):
		print("FAIL panel ", food, " ", prod, " ", mana, " core ", yields)
		quit(1)
		return false
	if not growth.contains("/") or not border.begins_with("Radius"):
		print("FAIL growth or border '", growth, "' '", border, "'")
		quit(1)
		return false
	print("PASS city panel ", food, " ", prod, " ", mana, " ", growth, " ", border)
	var tiles_before := setup.territory_cells(city).size()
	var pop_before := city.population
	var stored_before := city.food_stored
	(game.get_node("%BuildScout") as Button).pressed.emit()
	if city.queue.size() != 1 or city.queue[0].item_id != "scout":
		print("FAIL scout queue ", city.queue.size())
		quit(1)
		return false
	if game.get_node("%QueueList").get_child_count() != 1:
		print("FAIL queue row missing")
		quit(1)
		return false
	print("PASS enqueued scout")
	var trained := 0
	for _turn in 40:
		trained = 0
		for unit in setup.players[setup.human_index].units:
			if unit.unit_type == "scout":
				trained += 1
		if trained == 1:
			break
		(game.get_node("%EndTurnButton") as Button).pressed.emit()
	if trained != 1:
		print("FAIL scout was not trained by turn ", setup.turn)
		quit(1)
		return false
	var grew := city.population != pop_before or city.food_stored != stored_before
	var expanded := setup.territory_cells(city).size() > tiles_before
	if not grew and not expanded:
		print("FAIL no growth or border change seed ", setup.seed_used)
		quit(1)
		return false
	var scout_sprite := false
	for child in game.get_node("%Actors").get_children():
		if str(child.name).begins_with("Unit_"):
			scout_sprite = true
	if not scout_sprite:
		print("FAIL trained scout has no sprite")
		quit(1)
		return false
	print("PASS trained scout pop ", city.population, " food ", city.food_stored, " tiles ", setup.territory_cells(city).size())
	return true


func _cast_spell(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if setup.cities.is_empty():
		print("FAIL spell cast has no city")
		quit(1)
		return false
	var city := _human_city(setup)
	if city == null:
		print("FAIL spell cast has no human city")
		quit(1)
		return false
	if setup.players[setup.human_index].mana < setup.config.spell("restore_plains").mana:
		print("FAIL starting mana ", setup.players[setup.human_index].mana)
		quit(1)
		return false
	# Leave enough mana after the cast that cooldown, not the cost, greys the button.
	setup.players[setup.human_index].mana = setup.config.spell("restore_plains").mana * 2
	var mana_before := setup.players[setup.human_index].mana
	var target := _spell_target(setup, city.cell)
	if target.x < 0:
		print("FAIL no spell target")
		quit(1)
		return false
	var sample := Vector2i(-1, -1)
	for cell in setup.affected_tiles("restore_plains", target, Hex.EAST):
		if cell != city.cell:
			sample = cell
			break
	if sample.x < 0:
		print("FAIL spell area is empty")
		quit(1)
		return false
	setup.map.set_land(sample, "forest")
	game._refresh_board()
	var warrior := _human_unit(setup, "warrior")
	if warrior == null:
		print("FAIL spell cast has no warrior")
		quit(1)
		return false
	var warrior_cell := warrior.cell
	_click_cell(game, warrior.cell)
	var button := game.get_node("%SpellButtons").get_node("Spell_restore_plains") as Button
	if button.disabled:
		print("FAIL restore plains greyed before the cast: ", button.tooltip_text)
		quit(1)
		return false
	button.pressed.emit()
	_hover_cell(game, target)
	var expected := setup.affected_tiles("restore_plains", target, Hex.EAST).size()
	var marks := game.get_node("%MoveHighlights").get_child_count()
	if marks != expected:
		print("FAIL preview marks ", marks, " expected ", expected)
		quit(1)
		return false
	var tip := (game.get_node("%Tooltip") as Label).text
	var restore_cost := "%d mana" % setup.config.spell("restore_plains").mana
	if not tip.contains("Restore Plains") or not tip.contains(restore_cost) or not tip.contains("change"):
		print("FAIL spell tip '", tip, "'")
		quit(1)
		return false
	print("PASS spell preview ", marks, " ", tip.replace("\n", " | "))
	_click_cell(game, target, MOUSE_BUTTON_RIGHT)
	if warrior.cell != warrior_cell:
		print("FAIL right click moved the warrior during targeting")
		quit(1)
		return false
	_hover_cell(game, target)
	tip = (game.get_node("%Tooltip") as Label).text
	if tip.contains("Restore Plains"):
		print("FAIL right click left targeting '", tip, "'")
		quit(1)
		return false
	print("PASS right click cancels targeting")
	button.pressed.emit()
	_hover_cell(game, target)
	_press_action(game, "toggle_menu")
	if (game.get_node("%InGameMenu") as CanvasItem).visible:
		print("FAIL esc opened the menu during targeting")
		quit(1)
		return false
	_hover_cell(game, target)
	tip = (game.get_node("%Tooltip") as Label).text
	if tip.contains("Restore Plains"):
		print("FAIL esc left targeting '", tip, "'")
		quit(1)
		return false
	print("PASS esc cancels targeting")
	button.pressed.emit()
	_hover_cell(game, target)
	var preview: Dictionary = setup.spell_preview(setup.human_index, "restore_plains", target, Hex.EAST)
	if not (preview["changed"] as Array).has(sample):
		print("FAIL forest tile is not in the change set")
		quit(1)
		return false
	_click_cell(game, target)
	if setup.map.land_at(sample) != "plains":
		print("FAIL tile stayed ", setup.map.land_at(sample))
		quit(1)
		return false
	var mana_now := setup.players[setup.human_index].mana
	if mana_now != mana_before - setup.config.spell("restore_plains").mana:
		print("FAIL mana ", mana_now, " from ", mana_before)
		quit(1)
		return false
	var mana_label := (game.get_node("%ManaLabel") as Label).text
	if not mana_label.begins_with("Mana: %d" % mana_now):
		print("FAIL mana label '", mana_label, "'")
		quit(1)
		return false
	var state := (button.get_node("Column/StateLabel") as Label).text
	if not button.disabled or button.tooltip_text != SpellRules.REASON_COOLDOWN or not state.begins_with("Cooldown"):
		print("FAIL greyed disabled=", button.disabled, " tip='", button.tooltip_text, "' state='", state, "'")
		quit(1)
		return false
	print("PASS cast ", mana_label, " ", state)
	var turn_before := setup.turn
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	if end.text == "End anyway (Enter)":
		end.pressed.emit()
	if setup.turn != turn_before + 1 or setup.cooldown_left(setup.human_index, "restore_plains") != 1 or not button.disabled:
		print("FAIL after end turn ", setup.turn, " cooldown ", setup.cooldown_left(setup.human_index, "restore_plains"), " ", (button.get_node("Column/StateLabel") as Label).text)
		quit(1)
		return false
	print("PASS cooldown after end turn ", (button.get_node("Column/StateLabel") as Label).text)
	# This cast's End Turn already paid one city snapshot. The next check expects one more.
	_pool_before_well = setup.players[setup.human_index].mana
	_income_before_well = setup.mana_per_turn(setup.human_index)
	return true


func _rival_land_cast(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var placed: Dictionary = _RivalFixture.place(setup)
	if not bool(placed["ok"]):
		print("FAIL rival fixture ", placed["reason"])
		quit(1)
		return false
	game._refresh_board()
	var human_city := placed["human_city"] as MapCity
	var rival_city := placed["rival_city"] as MapCity
	var warrior := placed["warrior"] as PlayerState.UnitState
	var defender := placed["defender"] as PlayerState.UnitState
	var worked: Vector2i = placed["worked"]
	var target: Vector2i = placed["target"]
	var near: Vector2i = placed["near"]
	var far: Vector2i = placed["far"]
	var turn_before := setup.turn
	var owner_target := setup.owner_at(target)
	var owner_worked := setup.owner_at(worked)
	var human_before: Dictionary = setup.city_yields(human_city)
	var rival_before: Dictionary = setup.city_yields(rival_city)
	var rate_before := setup.mana_per_turn(setup.human_index)
	_click_cell(game, human_city.cell)
	var panel := game.get_node("%CityPanel") as CanvasItem
	if not panel.visible or not _panel_matches(game, human_city):
		print("FAIL city panel before the cast")
		quit(1)
		return false
	_click_cell(game, warrior.cell)
	if not panel.visible:
		print("FAIL city panel closed when the warrior was selected")
		quit(1)
		return false
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		print("FAIL warrior was not selected")
		quit(1)
		return false
	if not _highlight_has(game, far) or not _highlight_has(game, near):
		print("FAIL move highlights before the cast")
		quit(1)
		return false
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	_hover_cell(game, target)
	var plain_hit: Dictionary = setup.ability_preview(warrior, setup.unit_abilities(warrior)[0], defender.cell)
	var preview := game.get_node("%CombatPreview") as Label
	var plain_text := "Damage %d   Counter %d" % [int(plain_hit["damage"]), int(plain_hit["counter"])]
	if not bool(plain_hit["ok"]) or preview.text != plain_text:
		print("FAIL combat preview before '", preview.text, "' expected ", plain_text)
		quit(1)
		return false
	var food_before := (game.get_node("%CityFood") as Label).text
	var prod_before := (game.get_node("%CityProduction") as Label).text
	(game.get_node("%SpellButtons").get_node("Spell_raise_hills") as Button).pressed.emit()
	_click_cell(game, target)
	if setup.turn != turn_before:
		print("FAIL cast advanced the turn")
		quit(1)
		return false
	if setup.map.land_at(target) != "hills" or setup.map.land_at(worked) != "hills" or setup.map.land_at(near) != "hills" or setup.map.land_at(far) != "plains":
		print("FAIL lands target ", setup.map.land_at(target), " worked ", setup.map.land_at(worked), " near ", setup.map.land_at(near), " far ", setup.map.land_at(far))
		quit(1)
		return false
	if setup.owner_at(target) != owner_target or setup.owner_at(worked) != owner_worked:
		print("FAIL ownership changed")
		quit(1)
		return false
	var map := game.get_node("%Map") as TileMapLayer
	if not _joined_cell_matches(game, setup, target) or not _joined_cell_matches(game, setup, worked):
		print("FAIL atlas did not follow the land")
		quit(1)
		return false
	if not _joined_neighbors_match(game, setup, target):
		print("FAIL joined neighbors did not refresh after the cast")
		quit(1)
		return false
	var human_after: Dictionary = setup.city_yields(human_city)
	var rival_after: Dictionary = setup.city_yields(rival_city)
	if int(human_after["food"]) >= int(human_before["food"]) or int(human_after["production"]) <= int(human_before["production"]):
		print("FAIL human yields ", human_before, " -> ", human_after)
		quit(1)
		return false
	if int(rival_after["food"]) >= int(rival_before["food"]) or int(rival_after["production"]) <= int(rival_before["production"]):
		print("FAIL rival yields ", rival_before, " -> ", rival_after)
		quit(1)
		return false
	if int(human_after["mana"]) != int(human_before["mana"]) or setup.mana_per_turn(setup.human_index) != rate_before:
		print("FAIL mana rate changed ", setup.mana_per_turn(setup.human_index))
		quit(1)
		return false
	if not panel.visible or not _panel_matches(game, human_city):
		print("FAIL city panel after the cast food '", (game.get_node("%CityFood") as Label).text, "' prod '", (game.get_node("%CityProduction") as Label).text, "'")
		quit(1)
		return false
	if (game.get_node("%CityFood") as Label).text == food_before or (game.get_node("%CityProduction") as Label).text == prod_before:
		print("FAIL panel text did not change")
		quit(1)
		return false
	if _highlight_has(game, far) or not _highlight_has(game, near):
		print("FAIL move highlights after the cast")
		quit(1)
		return false
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	_hover_cell(game, defender.cell)
	var hill_hit: Dictionary = setup.ability_preview(warrior, setup.unit_abilities(warrior)[0], defender.cell)
	var hill_text := "Damage %d   Counter %d" % [int(hill_hit["damage"]), int(hill_hit["counter"])]
	if int(hill_hit["damage"]) >= int(plain_hit["damage"]) or preview.text != hill_text:
		print("FAIL combat preview after '", preview.text, "' expected ", hill_text)
		quit(1)
		return false
	_SceneDriver.ability_button(game, "strike").pressed.emit()
	if str(game.get("_ability_id")) != "":
		print("FAIL strike stayed armed")
		quit(1)
		return false
	_hover_cell(game, target)
	var tip := (game.get_node("%Tooltip") as Label).text
	if not tip.contains("hills"):
		print("FAIL tooltip '", tip, "'")
		quit(1)
		return false
	var mana := (game.get_node("%ManaLabel") as Label).text
	var expected_mana := "Mana: %d (+%d/turn)" % [setup.players[setup.human_index].mana, rate_before]
	if mana != expected_mana:
		print("FAIL mana label '", mana, "' expected ", expected_mana)
		quit(1)
		return false
	print("PASS rival land ", (game.get_node("%CityFood") as Label).text, " ", (game.get_node("%CityProduction") as Label).text, " ", preview.text, " ", mana)
	return true


func _land_effects(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var city: MapCity = null
	for item in setup.cities:
		if item.player == setup.human_index:
			city = item
			break
	if city == null:
		print("FAIL land effects has no human city")
		quit(1)
		return false
	var well_cell := _offset_step(city.cell, Hex.NORTHEAST, 1)
	var granary_cell := _offset_step(city.cell, Hex.NORTHWEST, 1)
	if setup.owner_at(well_cell) != setup.human_index or setup.owner_at(granary_cell) != setup.human_index:
		print("FAIL building tiles are not in the city")
		quit(1)
		return false
	var reserved := {well_cell: true, granary_cell: true, city.cell: true}
	for player in setup.players:
		for unit in player.units:
			if not reserved.has(unit.cell):
				continue
			var park := _open_plains(setup, reserved)
			if park.x < 0:
				print("FAIL no tile to park a unit")
				quit(1)
				return false
			unit.cell = park
			reserved[park] = true
	setup.map.set_land(well_cell, "forest")
	setup.map.set_land(granary_cell, "plains")
	var well := MapCity.Building.new()
	well.kind = "mana_well"
	well.cell = well_cell
	city.buildings.append(well)
	var granary := MapCity.Building.new()
	granary.kind = "granary"
	granary.cell = granary_cell
	city.buildings.append(granary)
	var human := setup.players[setup.human_index]
	human.mana = 80
	human.casts_this_turn = 0
	human.spell_cooldowns.clear()
	setup._refresh_fog()
	game._refresh_board()
	_click_cell(game, city.cell)
	if not (game.get_node("%CityPanel") as CanvasItem).visible or not _panel_matches(game, city):
		print("FAIL city panel before the river")
		quit(1)
		return false
	var rate_before := setup.mana_per_turn(setup.human_index)
	var mana_before := int(setup.city_yields(city)["mana"])
	var food_before := (game.get_node("%CityFood") as Label).text
	var growth_before := (game.get_node("%GrowthLabel") as Label).text
	var button := game.get_node("%SpellButtons").get_node("Spell_carve_river") as Button
	if button.disabled:
		print("FAIL carve river greyed: ", button.tooltip_text)
		quit(1)
		return false
	button.pressed.emit()
	_hover_cell(game, well_cell)
	var tip := (game.get_node("%Tooltip") as Label).text
	if not tip.contains("1 building destroyed"):
		print("FAIL preview tip '", tip, "'")
		quit(1)
		return false
	var preview: Dictionary = setup.spell_preview(setup.human_index, "carve_river", well_cell, Hex.EAST)
	var marks := game.get_node("%MoveHighlights").get_child_count()
	var expected_marks := (preview["tiles"] as Array).size() + (preview["destroyed"] as Array).size()
	if str(preview["reason"]) != "" or marks != expected_marks or not (preview["destroyed"] as Array).has(well_cell):
		print("FAIL preview marks ", marks, " expected ", expected_marks, " reason '", preview["reason"], "'")
		quit(1)
		return false
	print("PASS preview ", tip.replace("\n", " | "))
	_click_cell(game, well_cell)
	if setup.map.land_at(well_cell) != "water" or city.buildings.size() != 1 or city.buildings[0].cell != granary_cell:
		print("FAIL after water land ", setup.map.land_at(well_cell), " buildings ", city.buildings.size())
		quit(1)
		return false
	if setup.mana_per_turn(setup.human_index) != rate_before - setup.config.mana_well_mana:
		print("FAIL mana rate ", setup.mana_per_turn(setup.human_index), " from ", rate_before)
		quit(1)
		return false
	if int(setup.city_yields(city)["mana"]) != mana_before - setup.config.mana_well_mana:
		print("FAIL city mana ", setup.city_yields(city)["mana"])
		quit(1)
		return false
	if not (game.get_node("%CityPanel") as CanvasItem).visible or not _panel_matches(game, city):
		print("FAIL panel after water food '", (game.get_node("%CityFood") as Label).text, "' mana '", (game.get_node("%CityMana") as Label).text, "'")
		quit(1)
		return false
	if (game.get_node("%CityFood") as Label).text == food_before and (game.get_node("%GrowthLabel") as Label).text == growth_before:
		print("FAIL yields did not change food ", food_before, " growth ", growth_before)
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	var marker_name := "Building_%d_%d_%d" % [city.id, well_cell.x, well_cell.y]
	if game.get_node("%Actors").get_node_or_null(marker_name) != null:
		print("FAIL building marker stayed")
		quit(1)
		return false
	print("PASS water destroyed the well ", (game.get_node("%ManaLabel") as Label).text, " ", (game.get_node("%CityMana") as Label).text)
	var warrior := _human_unit(setup, "warrior")
	if warrior == null:
		print("FAIL volcanic smoke has no warrior")
		quit(1)
		return false
	setup.map.set_land(warrior.cell, "volcanic")
	warrior.hp = warrior.max_hp
	warrior.acted = false
	game._refresh_board()
	_click_cell(game, warrior.cell)
	var detail := (game.get_node("%SelectionDetail") as Label).text
	var warning := (game.get_node("%VolcanicWarning") as Label).text
	var expected_warning := "Volcanic: -%d HP at end of turn" % setup.config.volcanic_damage
	if warning != expected_warning or detail.contains("Volcanic"):
		print("FAIL volcanic warning '", warning, "' detail '", detail, "'")
		quit(1)
		return false
	print("PASS volcanic warning")
	_SceneDriver.order_button(game, "skip").pressed.emit()
	# This game's rivals have walked into range. The next numbers are the
	# volcanic formula, so they do not get another action on this game.
	for player in setup.players:
		if player.human:
			continue
		for unit in player.units:
			unit.ap = 0
			unit.movement_only = false
	setup.config.ai_enabled = false
	if not _press_end_turn(game):
		return false
	if warrior.hp != warrior.max_hp - setup.config.volcanic_damage:
		print("FAIL full HP idle volcanic ", warrior.hp, " max ", warrior.max_hp)
		quit(1)
		return false
	if not _select_unit_title(game, warrior.cell, "Warrior"):
		return false
	detail = (game.get_node("%SelectionDetail") as Label).text
	warning = (game.get_node("%VolcanicWarning") as Label).text
	if not detail.contains("HP %d / %d" % [warrior.hp, warrior.max_hp]) or warning != expected_warning or detail.contains("Volcanic"):
		print("FAIL hp line after volcanic '", detail, "' warning '", warning, "'")
		quit(1)
		return false
	print("PASS volcanic drop ", warrior.hp)
	warrior.hp = 40
	warrior.acted = false
	_SceneDriver.order_button(game, "skip").pressed.emit()
	if not _press_end_turn(game):
		return false
	if warrior.hp != 40 or not setup.players[setup.human_index].units.has(warrior):
		print("FAIL wounded idle net ", warrior.hp)
		quit(1)
		return false
	print("PASS volcanic net 0")
	var away := _offset_step(warrior.cell, Hex.EAST, 1)
	setup.map.set_land(away, "volcanic")
	for player in setup.players:
		for unit in player.units:
			if unit != warrior and unit.cell == away:
				unit.cell = _offset_step(away, Hex.WEST, 2)
	game._refresh_board()
	_click_cell(game, warrior.cell)
	_click_cell(game, away, MOUSE_BUTTON_RIGHT)
	if warrior.cell != away:
		print("FAIL warrior did not step onto volcanic ", warrior.cell, " -> ", away)
		quit(1)
		return false
	warrior.hp = 8
	if not _press_end_turn(game):
		return false
	if setup.players[setup.human_index].units.has(warrior):
		print("FAIL volcanic kill left the warrior at ", warrior.hp)
		quit(1)
		return false
	if int(game.get("_selected_id")) == warrior.id:
		print("FAIL selection stayed on the dead warrior")
		quit(1)
		return false
	if game.get_node("%Actors").get_node_or_null("Unit_%d" % warrior.id) != null:
		print("FAIL unit sprite stayed after the kill")
		quit(1)
		return false
	print("PASS volcanic kill")
	return true


func _press_end_turn(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var turn_before := setup.turn
	var end := game.get_node("%EndTurnButton") as Button
	end.pressed.emit()
	if end.text == "End anyway (Enter)":
		end.pressed.emit()
	if setup.turn != turn_before + 1:
		print("FAIL end turn stayed on ", setup.turn)
		quit(1)
		return false
	return true


func _open_plains(setup: GameSetup, reserved: Dictionary) -> Vector2i:
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			if reserved.has(cell):
				continue
			var taken := false
			for player in setup.players:
				for unit in player.units:
					if unit.cell == cell:
						taken = true
			if taken:
				continue
			setup.map.set_land(cell, "plains")
			return cell
	return Vector2i(-1, -1)


func _offset_step(cell: Vector2i, direction: int, steps: int) -> Vector2i:
	var axial := Hex.offset_to_axial(cell)
	for _i in steps:
		axial = Hex.neighbor(axial, direction)
	return Hex.axial_to_offset(axial)


func _panel_matches(game: Node, city: MapCity) -> bool:
	var setup := game.get("setup") as GameSetup
	var yields: Dictionary = setup.city_yields(city)
	var food := (game.get_node("%CityFood") as Label).text
	var prod := (game.get_node("%CityProduction") as Label).text
	var mana := (game.get_node("%CityMana") as Label).text
	var growth := (game.get_node("%GrowthLabel") as Label).text
	var surplus := int(yields["surplus"])
	var sign := "+" if surplus >= 0 else ""
	var expected_growth := "Growth %d / %d (%s%d)" % [city.food_stored, int(yields["threshold"]), sign, surplus]
	return food == "Food %d" % int(yields["food"]) and prod == "Production %d" % int(yields["production"]) and mana == "Mana %d" % int(yields["mana"]) and growth == expected_growth


func _highlight_has(game: Node, cell: Vector2i) -> bool:
	var map := game.get_node("%Map") as TileMapLayer
	var want := map.map_to_local(cell)
	for child in game.get_node("%MoveHighlights").get_children():
		if (child as Node2D).position.is_equal_approx(want):
			return true
	return false


func _spell_target(setup: GameSetup, origin: Vector2i) -> Vector2i:
	var axial := Hex.offset_to_axial(origin)
	var fallback := Vector2i(-1, -1)
	for dist in [2, 1, 3]:
		for dir in 6:
			var cursor := axial
			for _step_i in dist:
				cursor = Hex.neighbor(cursor, dir)
			var cell := Hex.axial_to_offset(cursor)
			if not setup.map.in_bounds(cell):
				continue
			if not setup.cast_reason(setup.human_index, "restore_plains", cell, Hex.EAST).is_empty():
				continue
			if setup.affected_tiles("restore_plains", cell, Hex.EAST).size() == 7:
				return cell
			if fallback.x < 0:
				fallback = cell
	return fallback


func _hover_cell(game: Node, cell: Vector2i) -> void:
	_SceneDriver.hover_cell(game, cell)


func _press_action(game: Node, action: String) -> void:
	_SceneDriver.press_action(game, action)


func _found_city(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var cell := setup.human_settler_cell()
	var settler := _human_unit(setup, "settler")
	if settler == null:
		print("FAIL no settler to found")
		quit(1)
		return false
	var saved_ap := settler.ap
	settler.ap = 0
	game._refresh_board()
	_click_cell(game, cell)
	_press_action(game, "found_city")
	var found := _SceneDriver.order_button(game, "found")
	if setup.city_count(setup.human_index) != 0 or found.tooltip_text != GameSetup.REASON_AP or not found.disabled:
		print("FAIL found at 0 AP '", found.tooltip_text, "' cities ", setup.city_count(setup.human_index))
		quit(1)
		return false
	print("PASS found refused without AP")
	settler.ap = saved_ap
	game._refresh_board()
	_click_cell(game, cell)
	found = _SceneDriver.order_button(game, "found")
	var reason := found.tooltip_text
	if found.disabled or reason != "":
		print("FAIL found city available: disabled=", found.disabled, " reason='", reason, "'")
		quit(1)
		return false
	print("PASS settler selected")
	found.pressed.emit()
	var human_settlers := 0
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == "settler":
			human_settlers += 1
	var human_warriors := 0
	for unit in setup.players[setup.human_index].units:
		if unit.unit_type == "warrior":
			human_warriors += 1
	if human_settlers != 0 or human_warriors != 1 or setup.city_count(setup.human_index) != 1:
		print("FAIL founded city settlers=", human_settlers, " warriors=", human_warriors, " cities=", setup.city_count(setup.human_index), " units=", setup.unit_total())
		quit(1)
		return false
	var founded := _human_city(setup)
	if founded == null or founded.population != 1:
		print("FAIL city population")
		quit(1)
		return false
	var city_nodes := 0
	var unit_nodes := 0
	var saw_human := false
	for child in game.get_node("%Actors").get_children():
		var node_name := str(child.name)
		if node_name.begins_with("City_"):
			city_nodes += 1
			if (child.get_node("Name") as Label).text == founded.city_name:
				saw_human = true
		elif node_name.begins_with("Unit_"):
			unit_nodes += 1
	if city_nodes < 1 or unit_nodes < 1 or not saw_human:
		print("FAIL city view cities=", city_nodes, " units=", unit_nodes, " human=", saw_human)
		quit(1)
		return false
	print("PASS founded ", founded.city_name)
	return true


func _pin_smoke_seed() -> bool:
	var data := GameConfig.read_json(GameConfig.PATH)
	if data.is_empty():
		print("FAIL could not read config")
		quit(1)
		return false
	var map: Dictionary = data["map"]
	map["seed"] = 727142661
	data["map"] = map
	var err := _SceneDriver.write_json("/tmp/bebop-smoke-config.json", data)
	if not err.is_empty():
		print("FAIL ", err)
		quit(1)
		return false
	GameConfig.path_override = "/tmp/bebop-smoke-config.json"
	return true


func _assert_mana_before_turns(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var city := _human_city(setup)
	if city == null or not _select_city(game, city):
		return false
	var city_mana := int(setup.city_yields(city)["mana"])
	if setup.mana_per_turn(setup.human_index) != city_mana:
		print("FAIL income ", setup.mana_per_turn(setup.human_index), " city ", city_mana)
		quit(1)
		return false
	if setup.players[setup.human_index].mana != setup.config.starting_mana:
		print("FAIL pool changed before a city end turn ", setup.players[setup.human_index].mana)
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	var panel_mana := (game.get_node("%CityMana") as Label).text
	if panel_mana != "Mana %d" % city_mana:
		print("FAIL panel mana '", panel_mana, "'")
		quit(1)
		return false
	_pool_before_well = setup.players[setup.human_index].mana
	_income_before_well = city_mana
	print("PASS mana before turns ", (game.get_node("%ManaLabel") as Label).text, " panel ", panel_mana)
	return true


func _assert_mana_paid(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var human := setup.players[setup.human_index]
	if human.mana != _pool_before_well + _income_before_well:
		print("FAIL pool ", human.mana, " expected ", _pool_before_well + _income_before_well)
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	for player in setup.players:
		if player.index == setup.human_index:
			continue
		if player.mana < 0:
			print("FAIL rival mana ", player.index, " ", player.mana)
			quit(1)
			return false
	print("PASS mana paid ", (game.get_node("%ManaLabel") as Label).text)
	return true


func _finish_mana_well(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if setup.cities.is_empty():
		print("FAIL no city for the mana well")
		quit(1)
		return false
	var city := _human_city(setup)
	if city == null:
		print("FAIL no human city for the mana well")
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	if not _select_city(game, city):
		return false
	var divisor := setup.config.city_mana_per_population_divisor
	var pop_before := city.population
	var rate_before := setup.mana_per_turn(setup.human_index)
	var pool_before := setup.players[setup.human_index].mana
	setup.config.mana_well_cost = 2
	var plots: Array[Vector2i] = setup.placement_tiles(city, "mana_well")
	if plots.is_empty():
		print("FAIL no mana well tile")
		quit(1)
		return false
	(game.get_node("%BuildManaWell") as Button).pressed.emit()
	_click_cell(game, plots[0])
	var queued := false
	for item in city.queue:
		if item.item_id == "mana_well" and item.cell == plots[0]:
			queued = true
	if not queued:
		print("FAIL mana well not queued ", (game.get_node("%CityReason") as Label).text)
		quit(1)
		return false
	var turn_before := setup.turn
	if not _confirm_end_turn(game):
		return false
	if setup.turn != turn_before + 1:
		print("FAIL well turn ", setup.turn, " before ", turn_before)
		quit(1)
		return false
	var built := false
	for building in city.buildings:
		if building.kind == "mana_well" and building.cell == plots[0]:
			built = true
	if not built:
		print("FAIL mana well did not finish")
		quit(1)
		return false
	var human := setup.players[setup.human_index]
	if human.mana != pool_before + rate_before:
		print("FAIL well turn paid ", human.mana, " expected ", pool_before + rate_before)
		quit(1)
		return false
	var pop_delta := 0
	if divisor > 0:
		pop_delta = int(city.population / divisor) - int(pop_before / divisor)
	var gain := setup.mana_per_turn(setup.human_index)
	var expected := rate_before + setup.config.mana_well_mana + pop_delta
	if gain != expected:
		print("FAIL gain ", gain, " expected ", expected, " pop ", pop_before, " -> ", city.population)
		quit(1)
		return false
	if not _mana_matches(game):
		return false
	var panel_mana := (game.get_node("%CityMana") as Label).text
	var city_mana := int(setup.city_yields(city)["mana"])
	if panel_mana != "Mana %d" % city_mana or city_mana != gain:
		print("FAIL panel '", panel_mana, "' city ", city_mana, " gain ", gain)
		quit(1)
		return false
	print("PASS mana well +", setup.config.mana_well_mana, " ", (game.get_node("%ManaLabel") as Label).text, " panel ", panel_mana)
	return true


## Queued buildings draw a placeholder marker in the same refresh as the queue change.
func _construction_markers(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var city := _human_city(setup)
	if city == null:
		print("FAIL construction has no human city")
		quit(1)
		return false
	if not _select_city(game, city):
		return false
	(game.get_node("%BuildScout") as Button).pressed.emit()
	if city.queue.is_empty() or city.queue[0].item_id != "scout":
		print("FAIL scout did not queue for the marker check")
		quit(1)
		return false
	if _construction_count(game) != 0:
		print("FAIL a queued unit drew a construction marker")
		quit(1)
		return false
	if not await _cancel_row(game, 0):
		return false
	if not city.queue.is_empty() or _construction_count(game) != 0:
		print("FAIL scout cancel left a queue or a marker")
		quit(1)
		return false
	var plot_a := _free_plot(setup, city, "granary", {})
	var plot_b := _free_plot(setup, city, "lumber_mill", {plot_a: true})
	if plot_a.x < 0 or plot_b.x < 0:
		print("FAIL no pair of build tiles")
		quit(1)
		return false
	if not _queue_building(game, city, "granary", plot_a):
		return false
	if not _queue_building(game, city, "lumber_mill", plot_b):
		return false
	if not _expect_construction(game, city.id, plot_a, "granary"):
		return false
	if not _expect_construction(game, city.id, plot_b, "lumber_mill"):
		return false
	if _construction_count(game) != 2:
		print("FAIL expected two construction markers, saw ", _construction_count(game))
		quit(1)
		return false
	print("PASS queued markers ", _marker_name("Construction", city.id, plot_a), " ", _marker_name("Construction", city.id, plot_b))
	if not await _cancel_row(game, 1):
		return false
	if not _expect_construction(game, city.id, plot_a, "granary"):
		return false
	if not _expect_no_construction(game, city.id, plot_b):
		return false
	if not await _cancel_row(game, 0):
		return false
	if not _expect_no_construction(game, city.id, plot_a) or _construction_count(game) != 0:
		print("FAIL cancel left a construction marker")
		quit(1)
		return false
	print("PASS cancelled markers")
	setup.config.granary_cost = 1
	if not _queue_building(game, city, "granary", plot_a):
		return false
	if not _expect_construction(game, city.id, plot_a, "granary"):
		return false
	var built := false
	for _turn in 4:
		if not _confirm_end_turn(game):
			return false
		if _has_building(city, "granary", plot_a):
			built = true
			break
	if not built:
		print("FAIL granary did not finish")
		quit(1)
		return false
	if not _expect_no_construction(game, city.id, plot_a):
		return false
	if not _actors_has(game, _marker_name("Building", city.id, plot_a)):
		print("FAIL finished granary has no building marker")
		quit(1)
		return false
	print("PASS finished marker ", _marker_name("Building", city.id, plot_a))
	plot_b = _free_plot(setup, city, "lumber_mill", {plot_a: true})
	if plot_b.x < 0:
		print("FAIL no tile to flood")
		quit(1)
		return false
	if not _queue_building(game, city, "lumber_mill", plot_b):
		return false
	if not _expect_construction(game, city.id, plot_b, "lumber_mill"):
		return false
	var human := setup.players[setup.human_index]
	human.mana = 80
	human.casts_this_turn = 0
	human.spell_cooldowns.clear()
	(game.get_node("%SpellButtons").get_node("Spell_carve_river") as Button).pressed.emit()
	_click_cell(game, plot_b)
	if setup.map.land_at(plot_b) != "water" or _queue_has(city, "lumber_mill", plot_b):
		print("FAIL flood land ", setup.map.land_at(plot_b), " queued ", _queue_has(city, "lumber_mill", plot_b))
		quit(1)
		return false
	if not _expect_no_construction(game, city.id, plot_b):
		return false
	print("PASS flooded marker")
	var plot_c := _free_plot(setup, city, "granary", {plot_a: true, plot_b: true})
	if plot_c.x < 0:
		print("FAIL no tile left to queue")
		quit(1)
		return false
	if not _queue_building(game, city, "granary", plot_c):
		return false
	if not _expect_construction(game, city.id, plot_c, "granary"):
		return false
	if not _rival_construction_hidden(game, setup, city, plot_c):
		return false
	if not _capture_clears_construction(game, setup, city, plot_c):
		return false
	print("PASS construction markers")
	return true


func _rival_construction_hidden(game: Node, setup: GameSetup, city: MapCity, human_plot: Vector2i) -> bool:
	var rival := _living_rival(setup)
	if rival < 0:
		print("FAIL no living rival for construction")
		quit(1)
		return false
	var founder := _player_unit(setup, rival, "settler")
	if founder == null:
		var born := _open_plains(setup, {})
		founder = setup.spawn_unit(rival, "settler", born)
	if founder == null:
		print("FAIL no rival settler for construction")
		quit(1)
		return false
	var site := _rival_site(setup, founder, city.cell)
	if site.x < 0:
		print("FAIL no rival city site")
		quit(1)
		return false
	var rival_city := setup.found_city(founder)
	if rival_city == null:
		print("FAIL rival city did not found")
		quit(1)
		return false
	var plot := Vector2i(-1, -1)
	for cell in setup.placement_tiles(rival_city, "granary"):
		if setup._unit_at(cell) != null:
			continue
		if setup.fog.sight(setup.human_index, cell) != FogState.Sight.UNREVEALED:
			plot = cell
			break
	if plot.x < 0:
		var tiles := setup.placement_tiles(rival_city, "granary")
		if tiles.is_empty():
			print("FAIL rival city has no build tile")
			quit(1)
			return false
		plot = tiles[0]
		_paint_plains(setup, plot)
		_vacate(setup, plot, {})
		var watcher := _human_unit(setup, "warrior")
		if watcher == null:
			watcher = _human_unit(setup, "scout")
		if watcher == null:
			print("FAIL no human unit to reveal the rival plot")
			quit(1)
			return false
		watcher.cell = plot
		setup._refresh_fog()
	if setup.fog.sight(setup.human_index, plot) == FogState.Sight.UNREVEALED:
		print("FAIL rival plot stayed unrevealed ", plot)
		quit(1)
		return false
	var why := setup.enqueue(rival_city, "granary", plot)
	if not why.is_empty():
		print("FAIL rival enqueue ", why)
		quit(1)
		return false
	game._refresh_board()
	if _actors_has(game, _marker_name("Construction", rival_city.id, plot)):
		print("FAIL rival construction marker on a revealed tile ", plot)
		quit(1)
		return false
	if not _expect_construction(game, city.id, human_plot, "granary"):
		return false
	print("PASS rival construction hidden ", plot)
	return true


func _capture_clears_construction(game: Node, setup: GameSetup, city: MapCity, plot: Vector2i) -> bool:
	var reserved := {city.cell: true, plot: true}
	for cell in setup.territory_cells(city):
		reserved[cell] = true
	if not _spare_human(setup, reserved):
		print("FAIL spare settler before capture")
		quit(1)
		return false
	var rival := _living_rival(setup)
	if rival < 0:
		print("FAIL no living rival to capture the city")
		quit(1)
		return false
	var taker := _player_unit(setup, rival, "warrior")
	if taker == null:
		var born := _open_plains(setup, reserved)
		taker = setup.spawn_unit(rival, "warrior", born)
	if taker == null:
		print("FAIL no warrior to capture the city")
		quit(1)
		return false
	var approach := _open_neighbor(setup, city.cell)
	if approach.x < 0:
		print("FAIL no approach for capture")
		quit(1)
		return false
	_paint_plains(setup, approach)
	_paint_plains(setup, city.cell)
	_vacate(setup, city.cell, {})
	_vacate(setup, approach, {city.cell: true})
	city.hp = 0
	taker.cell = approach
	taker.ap = setup.config.unit("warrior").ap
	if not setup.move_unit(taker, city.cell):
		print("FAIL capture move from ", approach, " onto ", city.cell)
		quit(1)
		return false
	game._refresh_board()
	if setup.result != null:
		print("FAIL capture ended the game ", setup.result.ending)
		quit(1)
		return false
	if not city.queue.is_empty() or _actors_has(game, _marker_name("Construction", city.id, plot)):
		print("FAIL capture left a queue or a marker")
		quit(1)
		return false
	print("PASS capture cleared markers")
	return true


func _queue_building(game: Node, city: MapCity, item_id: String, cell: Vector2i) -> bool:
	if not _select_city(game, city):
		return false
	var button := "%BuildGranary"
	if item_id == "lumber_mill":
		button = "%BuildLumberMill"
	elif item_id == "mana_well":
		button = "%BuildManaWell"
	(game.get_node(button) as Button).pressed.emit()
	_click_cell(game, cell)
	if not _queue_has(city, item_id, cell):
		print("FAIL ", item_id, " not queued '", (game.get_node("%CityReason") as Label).text, "'")
		quit(1)
		return false
	return true


func _cancel_row(game: Node, index: int) -> bool:
	var rows := game.get_node("%QueueList").get_children()
	if index < 0 or index >= rows.size():
		print("FAIL queue row ", index, " of ", rows.size())
		quit(1)
		return false
	(rows[index].get_node("CancelButton") as Button).pressed.emit()
	await process_frame
	return true


func _human_city(setup: GameSetup) -> MapCity:
	for city in setup.cities:
		if city.player == setup.human_index:
			return city
	return null


func _living_rival(setup: GameSetup) -> int:
	for player in setup.players:
		if player.index == setup.human_index or player.eliminated:
			continue
		return player.index
	return -1


func _rival_site(setup: GameSetup, founder: PlayerState.UnitState, origin: Vector2i) -> Vector2i:
	var axial := Hex.offset_to_axial(origin)
	for dist in range(setup.config.city_min_distance, 14):
		for hex in Hex.disk(axial, dist):
			var at := hex as Vector2i
			if Hex.distance(axial, at) != dist:
				continue
			var cell := Hex.axial_to_offset(at)
			if not setup.map.in_bounds(cell):
				continue
			_paint_plains(setup, cell)
			_vacate(setup, cell, {})
			founder.cell = cell
			if not setup.can_found(founder).is_empty():
				continue
			# Rivals may have claimed or flooded the ring. Paint one neighbor
			# so the new city owns a tile a granary can sit on.
			var plot := _claimable_neighbor(setup, cell)
			if plot.x < 0:
				continue
			_paint_plains(setup, plot)
			_vacate(setup, plot, {})
			return cell
	return Vector2i(-1, -1)


func _claimable_neighbor(setup: GameSetup, cell: Vector2i) -> Vector2i:
	for hex in Hex.neighbors(Hex.offset_to_axial(cell)):
		var at := Hex.axial_to_offset(hex)
		if not setup.map.in_bounds(at):
			continue
		if setup.city_at_cell(at) != null:
			continue
		if setup.owner_at(at) >= 0 and not setup.config.can_claim_owned_tiles:
			continue
		return at
	return Vector2i(-1, -1)


func _spare_human(setup: GameSetup, reserved: Dictionary) -> bool:
	var hold := reserved.duplicate()
	for _try in 8:
		var keep := _open_plains(setup, hold)
		if keep.x < 0:
			return false
		if setup.spawn_unit(setup.human_index, "settler", keep) != null:
			return true
		hold[keep] = true
	return false


func _vacate(setup: GameSetup, cell: Vector2i, reserved: Dictionary) -> void:
	var hold := reserved.duplicate()
	hold[cell] = true
	for player in setup.players:
		for unit in player.units:
			if unit.cell != cell:
				continue
			var park := _open_plains(setup, hold)
			if park.x < 0:
				return
			unit.cell = park
			hold[park] = true


func _free_plot(setup: GameSetup, city: MapCity, item_id: String, used: Dictionary) -> Vector2i:
	for cell in setup.placement_tiles(city, item_id):
		if used.has(cell) or setup._unit_at(cell) != null:
			continue
		return cell
	return Vector2i(-1, -1)


func _has_building(city: MapCity, kind: String, cell: Vector2i) -> bool:
	for building in city.buildings:
		if building.kind == kind and building.cell == cell:
			return true
	return false


func _queue_has(city: MapCity, item_id: String, cell: Vector2i) -> bool:
	for item in city.queue:
		if item.item_id == item_id and item.is_building and item.cell == cell:
			return true
	return false


func _expect_construction(game: Node, city_id: int, cell: Vector2i, item_id: String) -> bool:
	var node_name := _marker_name("Construction", city_id, cell)
	var node := game.get_node("%Actors").get_node_or_null(node_name)
	if node == null:
		print("FAIL missing ", node_name)
		quit(1)
		return false
	if _actors_has(game, _marker_name("Building", city_id, cell)):
		print("FAIL building marker shares ", cell)
		quit(1)
		return false
	var label := (node.get_node("Name") as Label).text
	var expected := "%s (building)" % item_id.capitalize()
	if label != expected:
		print("FAIL construction label '", label, "' expected ", expected)
		quit(1)
		return false
	return true


func _expect_no_construction(game: Node, city_id: int, cell: Vector2i) -> bool:
	if _actors_has(game, _marker_name("Construction", city_id, cell)):
		print("FAIL construction marker stayed on ", cell)
		quit(1)
		return false
	return true


func _construction_count(game: Node) -> int:
	var count := 0
	for child in game.get_node("%Actors").get_children():
		if str(child.name).begins_with("Construction_"):
			count += 1
	return count


func _actors_has(game: Node, node_name: String) -> bool:
	return game.get_node("%Actors").get_node_or_null(node_name) != null


func _marker_name(prefix: String, city_id: int, cell: Vector2i) -> String:
	return "%s_%d_%d_%d" % [prefix, city_id, cell.x, cell.y]


func _confirm_end_turn(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var before := setup.turn
	var button := game.get_node("%EndTurnButton") as Button
	button.pressed.emit()
	if setup.turn == before:
		button.pressed.emit()
	if setup.turn != before + 1:
		print("FAIL end turn stayed on ", setup.turn)
		quit(1)
		return false
	return true


func _select_city(game: Node, city: MapCity) -> bool:
	# The panel stays up while a unit is selected, so visibility is not enough.
	# A unit on the city tile takes the first click; the next click selects the city.
	var panel := game.get_node("%CityPanel") as CanvasItem
	var title := game.get_node("%SelectionTitle") as Label
	_click_cell(game, city.cell)
	if not panel.visible or title.text != "No unit selected":
		_click_cell(game, city.cell)
	if not panel.visible or title.text != "No unit selected":
		print("FAIL city panel hidden")
		quit(1)
		return false
	return true


func _mana_matches(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var human := setup.players[setup.human_index]
	var expected := "Mana: %d (+%d/turn)" % [human.mana, setup.mana_per_turn(human.index)]
	var label := (game.get_node("%ManaLabel") as Label).text
	var turn := (game.get_node("%TurnLabel") as Label).text
	if label != expected or turn != "%d / %d" % [setup.turn, setup.config.turn_limit]:
		print("FAIL top bar mana='", label, "' turn='", turn, "' expected ", expected, " turn ", setup.turn)
		quit(1)
		return false
	return _scores_match(game)


func _click_cell(game: Node, cell: Vector2i, button_index: int = MOUSE_BUTTON_LEFT) -> void:
	_SceneDriver.click_cell(game, cell, button_index)


func _assert_unrevealed_atlas(game: Node, setup: GameSetup) -> bool:
	var map := game.get_node("%Map") as TileMapLayer
	var lands := {}
	var shared_source := 0
	var shared_atlas := Vector2i.ZERO
	var have := false
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			if setup.fog.sight(setup.human_index, cell) != FogState.Sight.UNREVEALED:
				continue
			var land := setup.map.land_at(cell)
			lands[land] = true
			var source := map.get_cell_source_id(cell)
			var atlas := map.get_cell_atlas_coords(cell)
			if not have:
				shared_source = source
				shared_atlas = atlas
				have = true
			elif source != shared_source or atlas != shared_atlas:
				print("FAIL unrevealed atlas depends on land ", land, " cell ", cell, " source ", source, " atlas ", atlas)
				quit(1)
				return false
			if source >= 0:
				print("FAIL unrevealed ", land, " still uses a land atlas at ", cell, " source ", source, " atlas ", atlas)
				quit(1)
				return false
	if lands.size() < 2:
		print("FAIL unrevealed tiles did not include two land types")
		quit(1)
		return false
	var visible: Vector2i = setup.human_settler_cell()
	if not _joined_cell_matches(game, setup, visible):
		print("FAIL visible tile atlas ", map.get_cell_source_id(visible), " ", map.get_cell_atlas_coords(visible), " land ", setup.map.land_at(visible))
		quit(1)
		return false
	print("PASS unrevealed atlas ignores land type")
	return true


func _smoke_terrain(setup: GameSetup, cell: Vector2i) -> String:
	if not setup.map.in_bounds(cell):
		return ""
	if setup.fog.sight(setup.human_index, cell) == FogState.Sight.UNREVEALED:
		return ""
	return setup.map.land_at(cell)


func _joined_cell_matches(game: Node, setup: GameSetup, cell: Vector2i) -> bool:
	var map := game.get_node("%Map") as TileMapLayer
	var land := _smoke_terrain(setup, cell)
	if land.is_empty():
		return map.get_cell_source_id(cell) < 0
	var idx := _Joined.joined_index(map, cell, func(here: Vector2i) -> String: return _smoke_terrain(setup, here))
	var alt := _Joined.alternate(cell)
	return map.get_cell_source_id(cell) == _Joined.source_id(land, alt) and map.get_cell_atlas_coords(cell) == _Joined.atlas_coords(idx)


func _joined_neighbors_match(game: Node, setup: GameSetup, cell: Vector2i) -> bool:
	if not _joined_cell_matches(game, setup, cell):
		return false
	var map := game.get_node("%Map") as TileMapLayer
	for side in _Joined.SIDES:
		if not _joined_cell_matches(game, setup, map.get_neighbor_cell(cell, side)):
			return false
	return true


func _hover(game: Node, cell: Vector2i, expect_land: bool) -> bool:
	var map := game.get_node("%Map") as TileMapLayer
	var local: Vector2 = map.map_to_local(cell)
	var world: Vector2 = map.to_global(local)
	var screen: Vector2 = game.get_viewport().get_canvas_transform() * world
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	motion.global_position = screen
	game._unhandled_input(motion)
	var tip := (game.get_node("%Tooltip") as Label).text
	var land := str((game.get("setup") as GameSetup).map.land_at(cell))
	if expect_land:
		if not tip.contains(land) or tip.contains("Unexplored"):
			print("FAIL visible tooltip: '", tip, "' land ", land)
			quit(1)
			return false
	else:
		if tip.contains(land) or not tip.contains("Unexplored"):
			print("FAIL hidden tooltip: '", tip, "' land ", land)
			quit(1)
			return false
	print("PASS tooltip ", tip)
	return true


func _scores_match(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	for index in setup.players.size():
		var label := game.get_node("%%Score%d" % index) as Label
		var expected := setup.score_line(index)
		if label == null or not label.visible or label.text != expected:
			var shown := "" if label == null else label.text
			print("FAIL score ", index, " '", shown, "' expected ", expected)
			quit(1)
			return false
	return true


func _win_loss(game: Node) -> bool:
	(game.get_node("%MenuButton") as Button).pressed.emit()
	(game.get_node("%RestartButton") as Button).pressed.emit()
	game = await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return false
	if not _fresh_turn(game, "in-game menu restart"):
		return false
	if not await _score_ending(game):
		return false
	game = await _restart_from_end("score")
	if game == null:
		return false
	if not await _conquest_ending(game):
		return false
	game = await _restart_from_end("conquest")
	if game == null:
		return false
	if not await _human_defeat(game):
		return false
	return true


func _fresh_turn(game: Node, source: String) -> bool:
	var setup := game.get("setup") as GameSetup
	var turn := (game.get_node("%TurnLabel") as Label).text
	if turn != "1 / 50" or setup.turn != 1 or setup.result != null or MatchResult.latest != null:
		print("FAIL ", source, " turn '", turn, "' core ", setup.turn, " result ", setup.result, " latest ", MatchResult.latest)
		quit(1)
		return false
	if not _scores_match(game):
		return false
	for player in setup.players:
		if player.eliminated or setup.score(player.index) != 0:
			print("FAIL ", source, " leftover score")
			quit(1)
			return false
	print("PASS ", source, " ", turn)
	return true


func _score_ending(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	if not _scores_match(game):
		return false
	setup.config.turn_limit = 1
	game._refresh_board()
	var shown := (game.get_node("%TurnLabel") as Label).text
	if shown != "1 / 1":
		print("FAIL tuned turn label '", shown, "'")
		quit(1)
		return false
	_confirm_end(game)
	var screen := await _wait_for("res://scripts/view/end_screen.gd")
	if screen == null:
		return false
	var result := MatchResult.latest
	if result == null or result.ending != MatchResult.REASON_SCORE or result.human_won or result.turn != 1:
		print("FAIL score ending ", result)
		quit(1)
		return false
	if (screen.get_node("%Title") as Label).text != "Defeat":
		print("FAIL score title")
		quit(1)
		return false
	if not _rows_match(screen, result):
		return false
	print("PASS turn-limit defeat")
	return true


func _conquest_ending(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var human := setup.human_index
	var others: Array[int] = []
	for index in setup.players.size():
		if index != human:
			others.append(index)
	if others.size() < 2:
		print("FAIL conquest needs two rivals")
		quit(1)
		return false
	var rival_a := others[0]
	var rival_b := others[1]
	var park := Vector2i(20, 14)
	for player in setup.players:
		for unit in player.units:
			_paint_plains(setup, park)
			unit.cell = park
			park.x += 1
	var warrior := _player_unit(setup, human, "warrior")
	var human_settler := _player_unit(setup, human, "settler")
	var settler_b := _player_unit(setup, rival_b, "settler")
	var warrior_a := _player_unit(setup, rival_a, "warrior")
	if warrior == null or human_settler == null or settler_b == null or warrior_a == null:
		print("FAIL conquest roster")
		quit(1)
		return false
	_paint_plains(setup, Vector2i(0, 0))
	_paint_plains(setup, Vector2i(1, 1))
	human_settler.cell = Vector2i(1, 1)
	warrior_a.cell = Vector2i(0, 0)
	var spot := Vector2i(8, 8)
	var beside := Hex.axial_to_offset(Hex.neighbor(Hex.offset_to_axial(spot), Hex.WEST))
	_paint_plains(setup, spot)
	_paint_plains(setup, beside)
	settler_b.cell = spot
	warrior.cell = beside
	warrior.ap = setup.config.unit("warrior").ap
	setup._refresh_fog()
	if not setup.move_unit(warrior, spot) or not setup.players[rival_b].eliminated or setup.result != null:
		print("FAIL fixture did not remove the other rival")
		quit(1)
		return false
	var settler_a := _player_unit(setup, rival_a, "settler")
	if settler_a == null:
		print("FAIL no city founder")
		quit(1)
		return false
	var city_cell := Vector2i(12, 8)
	for hex in Hex.disk(Hex.offset_to_axial(city_cell), 1):
		_paint_plains(setup, Hex.axial_to_offset(hex))
	settler_a.cell = city_cell
	var city := setup.found_city(settler_a)
	if city == null:
		print("FAIL conquest city")
		quit(1)
		return false
	city.hp = 0
	var approach := Hex.axial_to_offset(Hex.neighbor(Hex.offset_to_axial(city_cell), Hex.EAST))
	_paint_plains(setup, approach)
	warrior.cell = approach
	warrior.ap = setup.config.unit("warrior").ap
	setup._refresh_fog()
	game._refresh_board()
	if setup.result != null:
		print("FAIL game ended before the capture click")
		quit(1)
		return false
	_click_cell(game, approach)
	if (game.get_node("%SelectionTitle") as Label).text != "Warrior":
		_click_cell(game, approach)
	_click_cell(game, city_cell, MOUSE_BUTTON_RIGHT)
	var screen := await _wait_for("res://scripts/view/end_screen.gd")
	if screen == null:
		return false
	var result := MatchResult.latest
	if result == null or not result.human_won or result.ending != MatchResult.REASON_CONQUEST:
		print("FAIL conquest result ", result)
		quit(1)
		return false
	if (screen.get_node("%Title") as Label).text != "Victory":
		print("FAIL conquest title")
		quit(1)
		return false
	if not _rows_match(screen, result):
		return false
	print("PASS conquest victory")
	return true


func _human_defeat(game: Node) -> bool:
	var setup := game.get("setup") as GameSetup
	var settler := _player_unit(setup, setup.human_index, "settler")
	if settler == null:
		print("FAIL no human settler")
		quit(1)
		return false
	setup.map.set_land(settler.cell, "volcanic")
	game._refresh_board()
	_confirm_end(game)
	var screen := await _wait_for("res://scripts/view/end_screen.gd")
	if screen == null:
		return false
	var result := MatchResult.latest
	if result == null or result.human_won or result.ending != MatchResult.REASON_ELIMINATED:
		print("FAIL elimination result ", result)
		quit(1)
		return false
	if (screen.get_node("%Title") as Label).text != "Defeat":
		print("FAIL elimination title")
		quit(1)
		return false
	if not _rows_match(screen, result):
		return false
	var human_reason := ""
	for row in result.rows:
		if row.human:
			human_reason = row.reason
	if human_reason != MatchResult.REASON_ELIMINATED:
		print("FAIL human reason ", human_reason)
		quit(1)
		return false
	print("PASS human elimination")
	(screen.get_node("%MainMenuButton") as Button).pressed.emit()
	var menu := await _wait_for("res://scripts/view/main_menu.gd")
	if menu == null:
		return false
	if menu.get_node_or_null("%NewGameButton") == null:
		print("FAIL main menu")
		quit(1)
		return false
	print("PASS main menu")
	return true


func _restart_from_end(source: String) -> Node:
	var screen := current_scene
	(screen.get_node("%RestartButton") as Button).pressed.emit()
	var game := await _wait_for("res://scripts/view/game_view.gd")
	if game == null:
		return null
	if not _fresh_turn(game, source + " restart"):
		return null
	return game


func _confirm_end(game: Node) -> void:
	var button := game.get_node("%EndTurnButton") as Button
	button.pressed.emit()
	if not is_instance_valid(game):
		return
	var setup := game.get("setup") as GameSetup
	if setup == null or setup.result != null:
		return
	if not (game.get_node("%EndTurnWarning") as Label).text.is_empty():
		button.pressed.emit()


func _rows_match(screen: Node, result: MatchResult) -> bool:
	var table := screen.get_node("%ScoreTable")
	for row in result.rows:
		var line := table.get_node_or_null("ScoreLine%d" % row.player) as HBoxContainer
		if line == null:
			print("FAIL missing score row ", row.player)
			quit(1)
			return false
		var text := (line.get_node("Text") as Label).text
		if text != row.line():
			print("FAIL score row '", text, "' expected '", row.line(), "'")
			quit(1)
			return false
		var swatch := line.get_node("Swatch") as ColorRect
		if not swatch.color.is_equal_approx(Color.html(row.color)):
			print("FAIL score color ", row.player)
			quit(1)
			return false
		var weight := row.tiles * 1 + row.cities * 10 + row.population * 3
		if row.score != weight:
			print("FAIL row formula ", row.score, " ", weight)
			quit(1)
			return false
	print("PASS score rows")
	return true


func _player_unit(setup: GameSetup, player: int, unit_type: String) -> PlayerState.UnitState:
	for unit in setup.players[player].units:
		if unit.unit_type == unit_type:
			return unit
	return null


func _paint_plains(setup: GameSetup, cell: Vector2i) -> void:
	if setup.map.in_bounds(cell):
		setup.map.set_land(cell, "plains")


func _wait_for(script_path: String) -> Node:
	return await _SceneDriver.wait_for(self, script_path, 30)
