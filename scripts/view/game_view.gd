extends Node2D

const _TERRAIN_SOURCE := 0
const _HIGHLIGHT_SOURCE := JoinedAutotile.HIGHLIGHT_SOURCE
const _CLICK_SLOP := 8.0
const _REACHABLE := Color(0.45, 0.95, 0.55, 0.95)
const _SELECTED := Color(1, 1, 1, 0.95)
const _WORKED := Color(0.95, 0.82, 0.35, 0.92)
const _PLACE := Color(0.4, 0.85, 0.95, 0.95)
const _ATTACK := Color(0.95, 0.32, 0.28, 0.95)
const _SKIPPED := Color(0.78, 0.78, 0.82, 0.75)
const _INVALID := Color(0.95, 0.28, 0.24, 0.95)
const _SINK := Color(1.0, 0.78, 0.16, 0.98)
const _LAND_TINT := {
	"plains": Color(0.93, 0.9, 0.55, 0.95),
	"forest": Color(0.28, 0.62, 0.32, 0.95),
	"hills": Color(0.78, 0.64, 0.4, 0.95),
	"water": Color(0.38, 0.62, 0.86, 0.95),
	"volcanic": Color(0.92, 0.42, 0.28, 0.95),
}
## A done unit dims only its own sprite. The HP bar is a child and stays opaque.
const _DONE_ALPHA := 0.55
const _HP_FULL := 48.0
const _HP_LEFT := -24.0
const _HP_TOP := -52.0
const _HP_BOTTOM := -44.0
## Pointy-top edges in Hex direction order. Corner 0 is the top vertex.
const _EDGE: Array = [
	[1, 2],
	[0, 1],
	[5, 0],
	[4, 5],
	[3, 4],
	[2, 3],
]

const _UNIT_SCENE: PackedScene = preload("res://scenes/actors/unit.tscn")
const _CITY_SCENE: PackedScene = preload("res://scenes/view/city_marker.tscn")
const _HIGHLIGHT_SCENE: PackedScene = preload("res://scenes/view/move_highlight.tscn")
const _BORDER_SCENE: PackedScene = preload("res://scenes/view/border_segment.tscn")
const _QUEUE_SCENE: PackedScene = preload("res://scenes/ui/queue_row.tscn")
const _SPELL_SCENE: PackedScene = preload("res://scenes/ui/spell_button.tscn")
const _ABILITY_SCENE: PackedScene = preload("res://scenes/ui/ability_button.tscn")
const _BUILDING_SCENE: PackedScene = preload("res://scenes/view/building_marker.tscn")
const _CONSTRUCTION_SCENE: PackedScene = preload("res://scenes/view/construction_marker.tscn")
const _HIT_FLASH_SCENE: PackedScene = preload("res://scenes/view/hit_flash.tscn")
const _POPUP_SCENE: PackedScene = preload("res://scenes/view/info_popup.tscn")
const _VFX_SCENE: PackedScene = preload("res://scenes/view/forest_vfx.tscn")
const _AP_PIP_SCENE: PackedScene = preload("res://scenes/ui/ap_pip.tscn")
const _AP_PIP_ON: Texture2D = preload("res://assets/art/arcade/ui/ap_pip_on.png")
const _AP_PIP_OFF: Texture2D = preload("res://assets/art/arcade/ui/ap_pip_off.png")
## Kit stat icon per ability or order. The kit has no ability icons of its own.
const _BAR_ICONS := {
	"strike": "strength",
	"shield_bash": "defense",
	"shoot": "ranged",
	"volley": "ranged",
	"sprint": "ap",
	"skip": "turn",
	"fortify": "defense",
	"found": "border",
}
const _LOW_HP := 0.3
const _VFX_FOREST: Texture2D = preload("res://assets/art/arcade/vfx_grow_forest.png")
const _CITY_VILLAGE: Texture2D = preload("res://assets/art/city_village.png")
const _CITY_VILLAGE_MASK: Texture2D = preload("res://assets/art/city_village_mask.png")
const _CITY_TOWN: Texture2D = preload("res://assets/art/city_town.png")
const _CITY_TOWN_MASK: Texture2D = preload("res://assets/art/city_town_mask.png")
## View-only lifetimes. Cap to the linger when that hold is shorter.
## Camera linger stays at camera.event_focus_linger_sec (1.5).
const _HIT_FLASH_SEC := 0.25
const _POPUP_SEC := 0.55
const _TERRAIN_POPUP_SEC := 1.0
const _TOWN_POPUP_SEC := 0.70
## Unit and city sprite rects, top-left relative to the ground point.
const _UNIT_SPRITE := Rect2(-32, -56, 64, 72)
const _CITY_SPRITE := Rect2(-64, -74, 128, 128)
const _UNIT_ART := {
	"settler": ["res://assets/art/unit_settler.png", "res://assets/art/unit_settler_mask.png"],
	"scout": ["res://assets/art/unit_scout.png", "res://assets/art/unit_scout_mask.png"],
	"warrior": ["res://assets/art/unit_warrior.png", "res://assets/art/unit_warrior_mask.png"],
	"archer": ["res://assets/art/unit_archer.png", "res://assets/art/unit_archer_mask.png"],
}

var _config: GameConfig
var setup: GameSetup
var _tile_size: Vector2i = Vector2i.ZERO
var _highlight_origin: Vector2 = Vector2.ZERO
var _hovered: Vector2i = Vector2i(-999999, -999999)
var _dragging: bool = false
var _left_down: bool = false
var _right_down: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _right_press: Vector2 = Vector2.ZERO
var _selected_id: int = -1
var _selected_city_id: int = -1
## The city panel stays on the last human city while a unit is selected, so a
## cast can refresh its yields in the same frame as the move highlights.
var _panel_city_id: int = -1
var _placing: String = ""
var _end_confirm: bool = false
## The unit or city End Turn landed on. A second press ends the turn only while
## the selection is still that item and nothing has cleared the confirm.
var _end_anchor_kind: String = ""
var _end_anchor_id: int = -1
## True while rival turns run. Input and buttons do nothing until they finish.
var _rivals_acting: bool = false
## Damage focuses. Headless time stays zero unless honor_timing_in_headless.
var _events := EventCamera.new()
## After the focus returns, select the unit or city that needs orders.
var _opening_after_focus: bool = false
## A finished match stays on the board until the focus returns.
var _holding_result: bool = false
## Bumped to drop a pause or pan that the player interrupted.
var _advance_serial: int = 0
var _pan_tween: Tween
## Live focus FX under HitFx. Cleared between events and after the focus ends.
## Board refresh rebuilds Actors only, so the linger flash and number stay.
var _focus_fx: Array[Node] = []
## Headless play stays instant so the suite does not wait. A test sets this to
## use camera.auto_advance_delay_sec and camera.pan_sec.
var honor_timing_in_headless: bool = false
var _spell_id: String = ""
var _ability_id: String = ""
var _spell_direction: int = Hex.EAST
var _hover_local: Vector2 = Vector2.ZERO
var _spell_buttons: Dictionary = {}
var _leaving: bool = false

@onready var _camera: Camera2D = %Camera
@onready var _map: TileMapLayer = %Map
@onready var _highlight: TileMapLayer = %Highlight
@onready var _fog: FogOverlay = %Fog
@onready var _moves: Node2D = %MoveHighlights
@onready var _borders: Node2D = %Borders
@onready var _actors: Node2D = %Actors
@onready var _hit_fx: Node2D = %HitFx
@onready var _turn_label: Label = %TurnLabel
@onready var _turn_bar: ProgressBar = %TurnBar
@onready var _mana_label: Label = %ManaLabel
@onready var _food_label: Label = %FoodLabel
@onready var _production_label: Label = %ProductionLabel
@onready var _minimap: Minimap = %Minimap
@onready var _score_0: Label = %Score0
@onready var _score_1: Label = %Score1
@onready var _score_2: Label = %Score2
@onready var _spell_row: HBoxContainer = %SpellButtons
@onready var _spell_count: Label = %SpellCount
@onready var _spell_notice: Label = %SpellNotice
@onready var _ability_bar: PanelContainer = %AbilityBar
@onready var _ability_ap: Label = %AbilityApLabel
@onready var _ap_pips: HBoxContainer = %ApPips
@onready var _ability_row: HBoxContainer = %AbilityButtons
@onready var _tooltip: Label = %Tooltip
@onready var _tooltip_icon: TextureRect = %TooltipIcon
@onready var _tooltip_panel: PanelContainer = %TooltipPanel
@onready var _menu: PanelContainer = %InGameMenu
@onready var _difficulty_label: Label = %DifficultyLabel
@onready var _selection_panel: PanelContainer = %SelectionPanel
@onready var _unit_hp_row: HBoxContainer = %HpRow
@onready var _unit_hp_bar: ProgressBar = %UnitHpBar
@onready var _selection_title: Label = %SelectionTitle
@onready var _selection_detail: Label = %SelectionDetail
@onready var _volcanic_label: Label = %VolcanicWarning
@onready var _combat_preview: Label = %CombatPreview
@onready var _end_button: Button = %EndTurnButton
@onready var _next_button: Button = %NextUnitButton
@onready var _end_warning: Label = %EndTurnWarning
@onready var _end_warning_panel: PanelContainer = %EndTurnWarningPanel
@onready var _city_panel: PanelContainer = %CityPanel
@onready var _city_name: Label = %CityName
@onready var _city_population: Label = %CityPopulation
@onready var _city_hp: Label = %CityHp
@onready var _city_hp_bar: ProgressBar = %CityHpBar
@onready var _city_food: Label = %CityFood
@onready var _city_production: Label = %CityProduction
@onready var _city_mana: Label = %CityMana
@onready var _growth_bar: ProgressBar = %GrowthBar
@onready var _growth_label: Label = %GrowthLabel
@onready var _border_label: Label = %BorderLabel
@onready var _queue_list: VBoxContainer = %QueueList
@onready var _city_reason: Label = %CityReason
@onready var _cancel_place: Button = %CancelPlaceButton
@onready var _build_settler: Button = %BuildSettler
@onready var _build_scout: Button = %BuildScout
@onready var _build_warrior: Button = %BuildWarrior
@onready var _build_archer: Button = %BuildArcher
@onready var _build_granary: Button = %BuildGranary
@onready var _build_mana_well: Button = %BuildManaWell
@onready var _build_lumber_mill: Button = %BuildLumberMill


func _enter_tree() -> void:
	UiKit.install()


func _ready() -> void:
	_config = GameConfig.load_file()
	if _config == null:
		return
	if _map.tile_set == null:
		push_error("Map is missing its TileSet")
		return
	_tile_size = _map.tile_set.tile_size
	_highlight_origin = _read_texture_origin()
	setup = GameSetup.start(_config)
	if setup == null:
		return
	_difficulty_label.text = _config.difficulty_status_line(setup.difficulty_id)
	_frame_on_human()
	_tooltip_panel.visible = false
	_menu.visible = false
	_minimap.pan_requested.connect(_on_minimap_pan)
	_build_spell_bar()
	_refresh_board()


func _unhandled_input(event: InputEvent) -> void:
	if _focus_playing():
		return
	if _config == null or setup == null or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	if event.is_action_pressed("toggle_menu"):
		if _armed():
			_cancel_targeting()
			return
		_menu.visible = not _menu.visible
		return
	if event.is_action_pressed("found_city"):
		_on_found_city_pressed()
		return
	if event.is_action_pressed("skip_unit") and not event.is_echo():
		_on_skip_pressed()
		return
	if event.is_action_pressed("fortify_unit") and not event.is_echo():
		_on_fortify_pressed()
		return
	if event.is_action_pressed("next_unit") and not event.is_echo():
		if not _menu.visible:
			_on_next_unit_pressed()
		return
	if event.is_action_pressed("end_turn"):
		if not event.is_echo() and not _menu.visible:
			_on_end_turn_pressed()
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_zoom(1)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_zoom(-1)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_left_down = true
				_press_pos = button.position
				_dragging = false
			else:
				var clicked := _left_down and not _dragging and _press_pos.distance_to(button.position) <= _CLICK_SLOP
				_left_down = false
				_dragging = false
				if clicked:
					if not _spell_id.is_empty():
						_cast_at_screen(button.position)
					elif not _ability_id.is_empty():
						_use_ability_at_screen(button.position)
					else:
						_select_at_screen(button.position)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			if button.pressed:
				_right_down = true
				_right_press = button.position
			else:
				var clicked := _right_down and _right_press.distance_to(button.position) <= _CLICK_SLOP
				_right_down = false
				if clicked:
					if _armed():
						_cancel_targeting()
					else:
						_move_at_screen(button.position)
		elif button.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = button.pressed
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _left_down and _press_pos.distance_to(motion.position) > _CLICK_SLOP:
			_dragging = true
		if _dragging:
			_camera.position -= motion.relative / _camera.zoom
			_clamp_camera()
		_hover_screen(motion.position)


func _process(delta: float) -> void:
	if _config == null or setup == null:
		return
	_minimap.show_view(_visible_map_rect())
	if _focus_playing():
		_events.advance(delta)
		_camera.position = _events.position()
		if not _focus_playing():
			_after_focus()
		return
	if _rivals_acting:
		return
	var dir := Vector2.ZERO
	if Input.is_action_pressed("pan_left"):
		dir.x -= 1.0
	if Input.is_action_pressed("pan_right"):
		dir.x += 1.0
	if Input.is_action_pressed("pan_up"):
		dir.y -= 1.0
	if Input.is_action_pressed("pan_down"):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		_camera.position += dir.normalized() * _config.camera_key_pan_speed * delta
		_clamp_camera()


func _on_end_turn_pressed() -> void:
	if setup == null or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	_cancel_advance()
	_spell_id = ""
	_ability_id = ""
	var count := setup.items_needing_orders(setup.human_index).size()
	if count == 0 or not _config.end_turn_warns_if_unordered:
		_finish_end_turn()
		return
	# Second press on the unit or city this button just landed on, with no
	# click, move, or order in between. That is the End anyway escape,
	# including a movement-only scout that cannot spend its leftover AP.
	if _end_confirm and _end_anchor_matches():
		_finish_end_turn()
		return
	var next := setup.next_item_needing_orders(
		setup.human_index, _orders_after_kind(), _orders_after_id()
	)
	if not next.is_empty():
		_land_on_orders_item(next)
		_end_anchor_kind = str(next["kind"])
		_end_anchor_id = int(next["id"])
	else:
		_end_anchor_kind = _orders_after_kind()
		_end_anchor_id = _orders_after_id()
	_end_confirm = true
	_refresh_board()


func _finish_end_turn() -> void:
	_end_confirm = false
	_end_anchor_kind = ""
	_end_anchor_id = -1
	# Rivals and the turn resolve immediately. The focus, if any, plays after.
	_rivals_acting = true
	setup.play_rivals()
	_rivals_acting = false
	if setup.result == null:
		setup.end_turn()
	if _start_focus(true):
		_refresh_board()
		return
	if setup.result == null:
		_select_opening_item()
	_refresh_board()


func _on_next_unit_pressed() -> void:
	if setup == null or _menu.visible or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	var next := setup.next_item_needing_orders(
		setup.human_index, _orders_after_kind(), _orders_after_id()
	)
	if next.is_empty():
		return
	_cancel_advance()
	_cancel_targeting()
	_cancel_end_confirm()
	_land_on_orders_item(next)
	_refresh_board()


func _on_skip_pressed() -> void:
	if setup == null or _menu.visible or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	var unit := _selected_unit()
	if unit == null:
		_refresh_selection()
		return
	# Skip at 0 AP does not newly finish the unit. Read this before the call.
	var needed := setup.unit_needs_orders(unit)
	if not setup.skip_unit(unit):
		_refresh_selection()
		return
	_spell_id = ""
	_ability_id = ""
	_cancel_end_confirm()
	_advance_after(unit, needed)
	_refresh_actors()
	_refresh_spells()
	_refresh_selection()


func _on_fortify_pressed() -> void:
	if setup == null or _menu.visible or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	var unit := _selected_unit()
	if unit == null:
		_refresh_selection()
		return
	var needed := setup.unit_needs_orders(unit)
	if not setup.fortify_unit(unit):
		_refresh_selection()
		return
	_spell_id = ""
	_ability_id = ""
	_cancel_end_confirm()
	_advance_after(unit, needed)
	_refresh_actors()
	_refresh_spells()
	_refresh_selection()


func _on_found_city_pressed() -> void:
	if setup == null or _menu.visible or _leaving or _rivals_acting or _focus_playing() or setup.result != null:
		return
	var unit := _selected_unit()
	if unit == null or not setup.can_found(unit).is_empty():
		_refresh_selection()
		return
	var needed := setup.unit_needs_orders(unit)
	setup.found_city(unit)
	_selected_id = -1
	_selected_city_id = -1
	_panel_city_id = -1
	_placing = ""
	_spell_id = ""
	_ability_id = ""
	_cancel_end_confirm()
	# Recompute after founding so the new idle city can join the list (D2/D3).
	_take_follow(unit, needed, {})
	_refresh_board()


func _on_menu_pressed() -> void:
	if _focus_playing():
		return
	_menu.visible = not _menu.visible
	if _menu.visible:
		_cancel_targeting()


func _on_restart_pressed() -> void:
	if _focus_playing():
		return
	if GameConfig.load_file() == null:
		return
	get_tree().reload_current_scene()


func _on_main_menu_pressed() -> void:
	if _focus_playing():
		return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _select_at_screen(screen: Vector2) -> void:
	if _menu.visible:
		return
	_cancel_advance()
	var cell := _cell_at_screen(screen)
	var axial := Hex.offset_to_axial(cell)
	if not Hex.in_map(axial, _config.map_width, _config.map_height):
		if not _placing.is_empty():
			_cancel_end_confirm()
			_refresh_city_panel(GameSetup.REASON_BUILD_OFF_MAP)
			return
		_selected_id = -1
		_selected_city_id = -1
		_panel_city_id = -1
		_placing = ""
		_ability_id = ""
		_cancel_end_confirm()
		_refresh_selection()
		_refresh_city_panel()
		return
	if not _placing.is_empty():
		_cancel_end_confirm()
		_try_place(cell)
		return
	var units := _own_units_at(cell)
	var city := setup.city_at_cell(cell)
	var own_city := city != null and city.player == setup.human_index
	var previous_id := _selected_id
	_choose_on_tile(units, city if own_city else null)
	if _selected_id != previous_id:
		_ability_id = ""
	if _selected_city() != null:
		_panel_city_id = _selected_city_id
	elif units.is_empty():
		_panel_city_id = -1
	_placing = ""
	_cancel_end_confirm()
	_refresh_selection()
	_refresh_city_panel()


func _move_at_screen(screen: Vector2) -> void:
	if _menu.visible:
		return
	var unit := _selected_unit()
	if unit == null:
		return
	var cell := _cell_at_screen(screen)
	if not Hex.in_map(Hex.offset_to_axial(cell), _config.map_width, _config.map_height):
		return
	if not setup.reachable_tiles(unit).has(cell):
		return
	var needed := setup.unit_needs_orders(unit)
	setup.move_unit(unit, cell)
	_spell_id = ""
	_ability_id = ""
	_cancel_end_confirm()
	_take_follow(unit, needed, {})
	_refresh_board()


func _refresh_board() -> void:
	if setup != null and setup.result != null and not _holding_result:
		_show_result()
		return
	_drop_lost_city_selection()
	_paint_map()
	_fog.show_fog(setup, _config, _map)
	_refresh_minimap()
	_refresh_actors()
	_refresh_borders()
	_refresh_turn()
	_refresh_selection()
	_refresh_city_panel()
	_play_art_events()


func _drop_lost_city_selection() -> void:
	if setup == null:
		return
	if _selected_city_id >= 0:
		var selected := setup.city_by_id(_selected_city_id)
		if selected == null or selected.player != setup.human_index:
			_selected_city_id = -1
	if _panel_city_id >= 0:
		var shown := setup.city_by_id(_panel_city_id)
		if shown == null or shown.player != setup.human_index:
			_panel_city_id = -1


func _refresh_turn() -> void:
	_turn_label.text = "%d / %d" % [setup.turn, _config.turn_limit]
	_turn_bar.max_value = _config.turn_limit
	_turn_bar.value = setup.turn
	var human := setup.players[setup.human_index]
	_mana_label.text = "Mana: %d (+%d/turn)" % [human.mana, setup.mana_per_turn(human.index)]
	_food_label.text = "+%d" % setup.food_per_turn(human.index)
	_production_label.text = "+%d" % setup.production_per_turn(human.index)
	_refresh_scores()
	_refresh_spells()


func _refresh_scores() -> void:
	var labels: Array[Label] = [_score_0, _score_1, _score_2]
	for index in labels.size():
		var label := labels[index]
		var shown := index < setup.players.size()
		label.visible = shown
		if not shown:
			continue
		label.text = setup.score_line(index)
		label.tooltip_text = setup.attitude_tooltip(index)
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.add_theme_color_override("font_color", Color.html(setup.players[index].color))


func _show_result() -> void:
	if _leaving or setup == null or setup.result == null:
		return
	_leaving = true
	var path := "res://scenes/victory.tscn" if setup.result.human_won else "res://scenes/defeat.tscn"
	get_tree().change_scene_to_file(path)


func _refresh_selection() -> void:
	var unit := _selected_unit()
	_selection_panel.visible = unit != null
	if unit == null:
		_selection_title.text = "No unit selected"
		_selection_detail.text = ""
		_set_volcanic_warning("")
	else:
		var stats := _config.unit(unit.unit_type)
		_selection_title.text = unit.unit_type.capitalize()
		_selection_detail.text = _unit_summary(unit, stats)
		_set_volcanic_warning(_volcanic_warning(unit))
		_unit_hp_row.visible = unit.max_hp > 0
		_paint_hp_bar(_unit_hp_bar, unit.hp, unit.max_hp)
	_refresh_abilities()
	_apply_combat_preview()
	_refresh_end_warning()
	_rebuild_move_highlights()
	if Hex.in_map(Hex.offset_to_axial(_hovered), _config.map_width, _config.map_height):
		var axial := Hex.offset_to_axial(_hovered)
		_show_tip(_tip_for(_hovered, axial))


func _selected_unit() -> PlayerState.UnitState:
	var human := setup.players[_config.human_index]
	for unit in human.units:
		if unit.id == _selected_id:
			return unit
	return null


func _own_units_at(cell: Vector2i) -> Array[PlayerState.UnitState]:
	var civilians: Array[PlayerState.UnitState] = []
	var fighters: Array[PlayerState.UnitState] = []
	for unit in setup.players[_config.human_index].units:
		if unit.cell != cell:
			continue
		if _config.unit(unit.unit_type).combatant:
			fighters.append(unit)
		else:
			civilians.append(unit)
	civilians.append_array(fighters)
	return civilians


## Civilian first, then other units on the tile, then the human city.
func _choose_on_tile(units: Array[PlayerState.UnitState], city: MapCity) -> void:
	var index := -1
	if _selected_city_id < 0:
		for i in units.size():
			if units[i].id == _selected_id:
				index = i
				break
	if index >= 0 and index + 1 < units.size():
		_selected_id = units[index + 1].id
		_selected_city_id = -1
		return
	if index >= 0 and city != null:
		_selected_id = -1
		_selected_city_id = city.id
		return
	if index >= 0:
		_selected_id = units[(index + 1) % units.size()].id
		_selected_city_id = -1
		return
	if not units.is_empty():
		_selected_id = units[0].id
		_selected_city_id = -1
		return
	_selected_id = -1
	_selected_city_id = city.id if city != null else -1


func _unit_summary(unit: PlayerState.UnitState, stats: GameConfig.UnitStats) -> String:
	var hp_line := "HP —"
	if unit.max_hp > 0:
		hp_line = "HP %d / %d" % [unit.hp, unit.max_hp]
	var strength := "Non-combat"
	if stats.combatant:
		if stats.attack == stats.defense:
			strength = "Strength %d" % stats.attack
		else:
			strength = "Ranged %d    Defense %d" % [stats.attack, stats.defense]
	return "%s\n%s\nAP %d / %d\nOrder %s" % [hp_line, strength, unit.ap, stats.ap, _order_label(unit)]


func _volcanic_warning(unit: PlayerState.UnitState) -> String:
	if setup == null or setup.map == null or setup.config == null:
		return ""
	if setup.map.land_at(unit.cell) != "volcanic":
		return ""
	if not setup.config.volcanic_flat or setup.config.volcanic_timing != "end_of_owner_turn":
		return ""
	if setup.config.volcanic_damage <= 0:
		return ""
	return "Volcanic: -%d HP at end of turn" % setup.config.volcanic_damage


func _set_volcanic_warning(text: String) -> void:
	_volcanic_label.text = text
	_volcanic_label.visible = not text.is_empty()


func _order_label(unit: PlayerState.UnitState) -> String:
	if unit.order == GameSetup.ORDER_SKIP and unit.fortified:
		return "Skip, fortified"
	if unit.order == GameSetup.ORDER_FORTIFY or unit.fortified:
		return "Fortify"
	if unit.order == GameSetup.ORDER_SKIP:
		return "Skip"
	if setup.unit_turn_done(unit):
		return "Done"
	return "None"


func _refresh_end_warning() -> void:
	var count := 0
	if setup != null:
		count = setup.items_needing_orders(setup.human_index).size()
	_next_button.disabled = count == 0
	if _end_confirm:
		_end_button.text = "End anyway (Enter)"
		if setup != null and not setup.units_needing_orders(setup.human_index).is_empty():
			_set_end_warning("Units still have AP. End Turn again to continue.")
		else:
			_set_end_warning("Cities still need production. End Turn again to continue.")
		return
	if count > 0 and _config.end_turn_warns_if_unordered:
		var phrase := _orders_phrase(count)
		_end_button.text = phrase
		_set_end_warning(phrase)
		return
	_end_button.text = "End Turn (Enter)"
	_set_end_warning("")


func _set_end_warning(text: String) -> void:
	_end_warning.text = text
	_end_warning_panel.visible = not text.is_empty()


func _orders_phrase(count: int) -> String:
	if count == 1:
		return "1 needs orders (Enter)"
	return "%d need orders (Enter)" % count


func _cancel_end_confirm() -> void:
	if not _end_confirm:
		return
	_end_confirm = false
	_end_anchor_kind = ""
	_end_anchor_id = -1
	_refresh_end_warning()


func _orders_after_kind() -> String:
	if _selected_city_id >= 0:
		return GameSetup.ORDERS_CITY
	if _selected_id >= 0:
		return GameSetup.ORDERS_UNIT
	return ""


func _orders_after_id() -> int:
	if _selected_city_id >= 0:
		return _selected_city_id
	return _selected_id


func _end_anchor_matches() -> bool:
	if _end_anchor_kind == GameSetup.ORDERS_CITY:
		return _selected_city_id == _end_anchor_id and _selected_id < 0
	if _end_anchor_kind == GameSetup.ORDERS_UNIT:
		return _selected_id == _end_anchor_id
	return false


## Select a unit or city from the orders list. A city opens the production
## panel. A unit clears the city selection. Camera motion is separate.
func _select_orders_item(item: Dictionary) -> void:
	if item.is_empty():
		return
	if str(item.get("kind", "")) == GameSetup.ORDERS_CITY:
		var city := item.get("city") as MapCity
		if city == null:
			return
		_selected_id = -1
		_selected_city_id = city.id
		_panel_city_id = city.id
		_placing = ""
		return
	var unit := item.get("unit") as PlayerState.UnitState
	if unit == null:
		return
	_selected_id = unit.id
	_selected_city_id = -1


## Select and pan (Next Unit, Enter jump, start-of-turn pick).
func _land_on_orders_item(item: Dictionary) -> void:
	_select_orders_item(item)
	if not item.is_empty():
		_focus_cell(_orders_item_cell(item))


func _orders_item_cell(item: Dictionary) -> Vector2i:
	if str(item.get("kind", "")) == GameSetup.ORDERS_CITY:
		var city := item.get("city") as MapCity
		return city.cell if city != null else Vector2i.ZERO
	var unit := item.get("unit") as PlayerState.UnitState
	return unit.cell if unit != null else Vector2i.ZERO


func _human_by_id(unit_id: int) -> PlayerState.UnitState:
	if unit_id < 0 or setup == null:
		return null
	for unit in setup.players[setup.human_index].units:
		if unit.id == unit_id:
			return unit
	return null


## After the selected unit finishes or is removed, select the next item that
## needs orders and center the camera. A unit that still needs orders stays put.
func _advance_after(unit: PlayerState.UnitState, needed_before: bool) -> void:
	# Skip and Fortify leave the unit in the list, so the follow item is recomputed.
	_take_follow(unit, needed_before, {})


func _take_follow(unit: PlayerState.UnitState, needed_before: bool, follow: Dictionary) -> void:
	if not needed_before or unit == null:
		return
	var still := setup.players[setup.human_index].units.has(unit)
	if still and setup.unit_needs_orders(unit):
		return
	var next: Dictionary = {}
	if still:
		next = setup.next_item_needing_orders(
			setup.human_index, GameSetup.ORDERS_UNIT, unit.id
		)
		if not next.is_empty() and str(next.get("kind", "")) == GameSetup.ORDERS_UNIT and int(next.get("id", -1)) == unit.id:
			next = {}
	elif not follow.is_empty():
		next = follow
	else:
		# Found and other removals: recompute so a city founded this turn can join.
		next = setup.next_item_needing_orders(
			setup.human_index, GameSetup.ORDERS_UNIT, unit.id
		)
		if not next.is_empty() and str(next.get("kind", "")) == GameSetup.ORDERS_UNIT and int(next.get("id", -1)) == unit.id:
			next = {}
	if not next.is_empty() and not _orders_item_still_needs(next):
		next = {}
	if not next.is_empty():
		if _delay_seconds() <= 0.0 and _pan_seconds() <= 0.0:
			_cancel_advance()
			_select_orders_item(next)
			_center_on_cell(_orders_item_cell(next))
			return
		# The finished unit stays selected through the pause. The pan selects.
		_advance_serial += 1
		_play_advance(_advance_serial, str(next["kind"]), int(next["id"]))
		return
	_cancel_advance()
	if not still:
		_selected_id = -1
		_selected_city_id = -1


func _orders_item_still_needs(item: Dictionary) -> bool:
	if str(item.get("kind", "")) == GameSetup.ORDERS_CITY:
		return setup.city_needs_orders(item.get("city") as MapCity)
	return setup.unit_needs_orders(item.get("unit") as PlayerState.UnitState)


## After a successful enqueue on an idle city, advance like finishing a unit.
func _advance_after_city(city: MapCity, needed_before: bool) -> void:
	if not needed_before or city == null or setup.city_needs_orders(city):
		return
	var next := setup.next_item_needing_orders(
		setup.human_index, GameSetup.ORDERS_CITY, city.id
	)
	if not next.is_empty() and str(next.get("kind", "")) == GameSetup.ORDERS_CITY and int(next.get("id", -1)) == city.id:
		next = {}
	if not next.is_empty() and not _orders_item_still_needs(next):
		next = {}
	if next.is_empty():
		_cancel_advance()
		return
	if _delay_seconds() <= 0.0 and _pan_seconds() <= 0.0:
		_cancel_advance()
		_select_orders_item(next)
		_center_on_cell(_orders_item_cell(next))
		return
	_advance_serial += 1
	_play_advance(_advance_serial, str(next["kind"]), int(next["id"]))


func _select_opening_item() -> void:
	if setup == null or setup.result != null:
		return
	var needing := setup.items_needing_orders(setup.human_index)
	if needing.is_empty():
		# A unit removed this turn leaves a stale id. Fortified units stay selected.
		if _selected_unit() == null and _selected_city() == null:
			_selected_id = -1
			_selected_city_id = -1
		return
	_land_on_orders_item(needing[0])


func _center_on_cell(cell: Vector2i) -> void:
	_camera.position = _map.map_to_local(cell)
	_clamp_camera()


## Where the camera rests after centering on a cell, without leaving it there.
func _camera_goal(cell: Vector2i) -> Vector2:
	var saved := _camera.position
	_center_on_cell(cell)
	var goal := _camera.position
	_camera.position = saved
	return goal


func _delay_seconds() -> float:
	return _timing_seconds(_config.camera_auto_advance_delay_sec if _config != null else 0.0)


func _pan_seconds() -> float:
	return _timing_seconds(_config.camera_pan_sec if _config != null else 0.0)


func _timing_seconds(configured: float) -> float:
	if DisplayServer.get_name() == "headless" and not honor_timing_in_headless:
		return 0.0
	return maxf(configured, 0.0)


func _kill_pan() -> void:
	if _pan_tween != null and is_instance_valid(_pan_tween):
		_pan_tween.kill()
	_pan_tween = null


func _cancel_advance() -> void:
	_advance_serial += 1
	_kill_pan()


## Manual Next Unit, the Enter jump, and the unit picked at the start of a turn.
## Selection is already set. The camera pans, or snaps when the duration is 0.
func _focus_cell(cell: Vector2i) -> void:
	var goal := _camera_goal(cell)
	var seconds := _pan_seconds()
	if seconds <= 0.0 or _camera.position.is_equal_approx(goal):
		_camera.position = goal
		return
	_kill_pan()
	_pan_tween = create_tween()
	_pan_tween.set_trans(Tween.TRANS_CUBIC)
	_pan_tween.set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_property(_camera, "position", goal, seconds)


## Units resolve in place. The only motion to wait for is a camera pan already
## running, so the pause starts after that pan instead of overlapping it.
func _wait_for_motion(serial: int) -> void:
	while serial == _advance_serial and _pan_tween != null and is_instance_valid(_pan_tween) and _pan_tween.is_running():
		await get_tree().process_frame


func _play_advance(serial: int, kind: String, item_id: int) -> void:
	await _wait_for_motion(serial)
	if serial != _advance_serial or setup == null or setup.result != null:
		return
	var delay := _delay_seconds()
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if serial != _advance_serial or setup == null or setup.result != null:
		return
	var next := _orders_item_by_ref(kind, item_id)
	if next.is_empty() or not _orders_item_still_needs(next):
		return
	var goal := _camera_goal(_orders_item_cell(next))
	var seconds := _pan_seconds()
	if seconds > 0.0 and not _camera.position.is_equal_approx(goal):
		_kill_pan()
		if serial != _advance_serial:
			return
		_pan_tween = create_tween()
		_pan_tween.set_trans(Tween.TRANS_CUBIC)
		_pan_tween.set_ease(Tween.EASE_IN_OUT)
		_pan_tween.tween_property(_camera, "position", goal, seconds)
		await _pan_tween.finished
	else:
		_camera.position = goal
	if serial != _advance_serial or setup == null or setup.result != null:
		return
	next = _orders_item_by_ref(kind, item_id)
	if next.is_empty() or not _orders_item_still_needs(next):
		return
	_select_orders_item(next)
	_refresh_board()


func _orders_item_by_ref(kind: String, item_id: int) -> Dictionary:
	if kind == GameSetup.ORDERS_CITY:
		var city := setup.city_by_id(item_id)
		if city == null or city.player != setup.human_index:
			return {}
		return {"kind": GameSetup.ORDERS_CITY, "id": city.id, "city": city}
	var unit := _human_by_id(item_id)
	if unit == null:
		return {}
	return {"kind": GameSetup.ORDERS_UNIT, "id": unit.id, "unit": unit}


func _paint_map() -> void:
	_map.clear()
	_highlight.clear()
	var viewer := _config.human_index
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			# Unrevealed cells are erased. A land atlas here would show through the
			# tile's side even under a dark overlay. Revealed cells keep their land.
			if setup.fog.sight(viewer, cell) == FogState.Sight.UNREVEALED:
				continue
			_paint_joined_cell(cell)


## Paint one revealed cell from its six neighbors, then the same for those
## neighbors. Unrevealed and off-map count as different terrain.
func _refresh_joined_around(cell: Vector2i) -> void:
	_paint_joined_cell(cell)
	for side in JoinedAutotile.SIDES:
		_paint_joined_cell(_map.get_neighbor_cell(cell, side))


func _paint_joined_cell(cell: Vector2i) -> void:
	var land_id := _joined_terrain(cell)
	if land_id.is_empty():
		_map.erase_cell(cell)
		return
	var idx := JoinedAutotile.joined_index(_map, cell, _joined_terrain)
	var alt := JoinedAutotile.alternate(cell)
	_map.set_cell(cell, JoinedAutotile.source_id(land_id, alt), JoinedAutotile.atlas_coords(idx))


func _joined_terrain(cell: Vector2i) -> String:
	if setup == null or _config == null or not setup.map.in_bounds(cell):
		return ""
	if setup.fog.sight(_config.human_index, cell) == FogState.Sight.UNREVEALED:
		return ""
	return setup.map.land_at(cell)


func _refresh_actors() -> void:
	_clear(_actors)
	var viewer := _config.human_index
	for city in setup.cities:
		if city.player != viewer and setup.fog.sight(viewer, city.cell) == FogState.Sight.UNREVEALED:
			continue
		var marker := _CITY_SCENE.instantiate() as Node2D
		marker.name = "City_%d" % city.id
		marker.position = _map.map_to_local(city.cell)
		var sprite := marker.get_node("Sprite") as Sprite2D
		var grown := city.population >= GameSetup.TOWN_POPULATION
		sprite.texture = _CITY_TOWN if grown else _CITY_VILLAGE
		var mat := (sprite.material as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("team_mask", _CITY_TOWN_MASK if grown else _CITY_VILLAGE_MASK)
		mat.set_shader_parameter("team_color", Color.html(setup.players[city.player].color))
		sprite.material = mat
		(marker.get_node("Name") as Label).text = city.city_name
		var hp_label := marker.get_node("Hp") as Label
		hp_label.text = "%d / %d" % [city.hp, city.max_hp]
		var hp_color := Color(0.96, 0.95, 0.9, 1)
		if city.hp <= 0:
			hp_color = Color(0.95, 0.35, 0.28, 1)
		hp_label.add_theme_color_override("font_color", hp_color)
		_actors.add_child(marker)
		for building in city.buildings:
			var placed := building as MapCity.Building
			if setup.fog.sight(viewer, placed.cell) == FogState.Sight.UNREVEALED:
				continue
			var mark := _BUILDING_SCENE.instantiate() as Node2D
			mark.name = "Building_%d_%d_%d" % [city.id, placed.cell.x, placed.cell.y]
			mark.position = _map.map_to_local(placed.cell)
			var poly := mark.get_node("Mark") as Polygon2D
			var tint := Color.html(setup.players[city.player].color)
			tint.a = 0.95
			poly.color = tint
			(mark.get_node("Name") as Label).text = placed.kind.capitalize()
			_actors.add_child(mark)
		# The human's own queued buildings only. Rivals stay unmarked, and an
		# unrevealed tile stays unmarked.
		if city.player != viewer:
			continue
		for item in city.queue:
			if not item.is_building:
				continue
			if setup.fog.sight(viewer, item.cell) == FogState.Sight.UNREVEALED:
				continue
			var stake := _CONSTRUCTION_SCENE.instantiate() as Node2D
			stake.name = "Construction_%d_%d_%d" % [city.id, item.cell.x, item.cell.y]
			stake.position = _map.map_to_local(item.cell)
			var outline := stake.get_node("Mark") as Line2D
			var stake_tint := Color.html(setup.players[city.player].color)
			stake_tint.a = 0.95
			outline.default_color = stake_tint
			(stake.get_node("Name") as Label).text = "%s (building)" % item.item_id.capitalize()
			_actors.add_child(stake)
	var stacked := {}
	for player in setup.players:
		for unit in player.units:
			if not setup.fog.unit_visible(viewer, unit.cell):
				continue
			if not stacked.has(unit.cell):
				stacked[unit.cell] = []
			(stacked[unit.cell] as Array).append({"player": player, "unit": unit})
	for cell in stacked.keys():
		var group: Array = stacked[cell]
		for i in group.size():
			var entry: Dictionary = group[i]
			var unit := entry["unit"] as PlayerState.UnitState
			var player := entry["player"] as PlayerState
			var art: Array = _UNIT_ART[unit.unit_type]
			var sprite := _UNIT_SCENE.instantiate() as Sprite2D
			sprite.name = "Unit_%d" % unit.id
			sprite.texture = load(str(art[0]))
			var mat := (sprite.material as ShaderMaterial).duplicate() as ShaderMaterial
			mat.set_shader_parameter("team_mask", load(str(art[1])))
			mat.set_shader_parameter("team_color", Color.html(player.color))
			sprite.material = mat
			var shift := Vector2.ZERO
			if group.size() > 1:
				var along := float(i) / float(group.size() - 1)
				shift = Vector2(lerpf(-36.0, 36.0, along), 0.0)
			sprite.position = _map.map_to_local(cell) + shift
			_paint_hp(sprite, unit)
			_paint_done(sprite, unit)
			_actors.add_child(sprite)


func _rebuild_move_highlights() -> void:
	_clear(_moves)
	if not _spell_id.is_empty():
		_rebuild_spell_highlights()
		return
	if not _ability_id.is_empty():
		_rebuild_ability_highlights()
		return
	var unit := _selected_unit()
	if unit != null:
		_add_highlight(unit.cell, _SELECTED)
		for cell in setup.reachable_tiles(unit).keys():
			_add_highlight(cell as Vector2i, _REACHABLE)
		return
	var city := _selected_city()
	if city == null:
		return
	if not _placing.is_empty():
		for cell in setup.placement_tiles(city, _placing):
			_add_highlight(cell, _PLACE)
		return
	_add_highlight(city.cell, _SELECTED)
	var yields: Dictionary = setup.city_yields(city)
	for cell in yields["worked"]:
		_add_highlight(cell as Vector2i, _WORKED)


func _add_highlight(cell: Vector2i, tint: Color, scale: float = 1.0) -> void:
	var marker := _HIGHLIGHT_SCENE.instantiate() as Sprite2D
	marker.position = _map.map_to_local(cell)
	marker.offset = _highlight_origin
	marker.modulate = tint
	marker.scale = Vector2(scale, scale)
	if scale < 1.0:
		marker.z_index = 1
	_moves.add_child(marker)


func _refresh_borders() -> void:
	_clear(_borders)
	var corners := _face_corners()
	var viewer := _config.human_index
	for cell in setup.owned_cells():
		if setup.fog.sight(viewer, cell) == FogState.Sight.UNREVEALED:
			continue
		var owner := setup.owner_at(cell)
		var color := Color.html(setup.players[owner].color)
		var center := _map.map_to_local(cell)
		var axial := Hex.offset_to_axial(cell)
		for dir in 6:
			var neighbor := Hex.axial_to_offset(Hex.neighbor(axial, dir))
			var neighbor_owner := -1
			if setup.map.in_bounds(neighbor):
				neighbor_owner = setup.owner_at(neighbor)
			if neighbor_owner == owner:
				continue
			var segment := _BORDER_SCENE.instantiate() as Line2D
			var pair: Array = _EDGE[dir]
			segment.points = PackedVector2Array([
				center + corners[int(pair[0])],
				center + corners[int(pair[1])],
			])
			segment.default_color = color
			_borders.add_child(segment)


func _face_corners() -> PackedVector2Array:
	var w := float(_tile_size.x) * 0.5
	var h := float(_tile_size.y) * 0.5
	return PackedVector2Array([
		Vector2(0, -h),
		Vector2(w, -h * 0.5),
		Vector2(w, h * 0.5),
		Vector2(0, h),
		Vector2(-w, h * 0.5),
		Vector2(-w, -h * 0.5),
	])


func _read_texture_origin() -> Vector2:
	var source := _map.tile_set.get_source(_TERRAIN_SOURCE) as TileSetAtlasSource
	var data := source.get_tile_data(Vector2i.ZERO, 0)
	return Vector2(data.texture_origin)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


func _frame_on_human() -> void:
	_camera.zoom = Vector2.ONE * _config.camera_default_zoom
	_camera.position = _map.map_to_local(setup.human_settler_cell())
	_clamp_camera()


func _map_rect() -> Rect2:
	var size := Vector2(_tile_size)
	var rect := Rect2(Hex.offset_to_pixel(Vector2i.ZERO, size), Vector2.ZERO)
	var corners: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(_config.map_width - 1, 0),
		Vector2i(0, _config.map_height - 1),
		Vector2i(_config.map_width - 1, _config.map_height - 1),
		Vector2i(_config.map_width - 1, 1),
	]
	for cell in corners:
		var center := Hex.offset_to_pixel(cell, size)
		rect = rect.expand(center - size * 0.5)
		rect = rect.expand(center + size * 0.5)
	return rect


func _visible_map_rect() -> Rect2:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return Rect2(_map.to_local(view.position), view.size)


func _refresh_minimap() -> void:
	var origin := _map.map_to_local(Vector2i.ZERO)
	var step := Vector2(
		_map.map_to_local(Vector2i(1, 0)).x - origin.x,
		(_map.map_to_local(Vector2i(0, 2)).y - origin.y) * 0.5)
	_minimap.show_map(setup, _config, origin, step)


## Same lock as the other camera input: no pan while rivals act, an event
## focus plays, or the menu is open. Like any click, it cancels a pending advance.
func _on_minimap_pan(map_local: Vector2) -> void:
	if setup == null or _leaving or _rivals_acting or _focus_playing() or _menu.visible:
		return
	_cancel_advance()
	_camera.position = _map.to_global(map_local)
	_clamp_camera()


func _clamp_camera() -> void:
	var rect := _map_rect().grow(_config.camera_pan_margin)
	var pos := _camera.position
	pos.x = clampf(pos.x, rect.position.x, rect.end.x)
	pos.y = clampf(pos.y, rect.position.y, rect.end.y)
	_camera.position = pos


func _focus_playing() -> bool:
	return _events != null and _events.playing()


## True while the camera is visiting damage. Zero headless time drains the
## notices and leaves the camera where it is.
func _start_focus(then_opening: bool) -> bool:
	if setup == null or _events == null or _config == null:
		return false
	var notices := setup.take_focus_notices()
	if notices.is_empty():
		return false
	var linger := _timing_seconds(_config.camera_event_focus_linger_sec)
	var pan := _timing_seconds(_config.camera_event_focus_pan_sec)
	if linger <= 0.0 and pan <= 0.0:
		return false
	_cancel_advance()
	_clear_focus_fx()
	_events.linger_sec = linger
	_events.pan_sec = pan
	_events.pos_of = Callable(self, "_focus_point")
	_events.cell_of = Callable(self, "_cell_under_camera")
	_events.on_linger = Callable(self, "_play_focus_fx")
	_holding_result = setup.result != null
	_opening_after_focus = then_opening and setup.result == null
	_events.enqueue(notices, _camera.position)
	_camera.position = _events.position()
	return _events.playing()


func _after_focus() -> void:
	_clear_focus_fx()
	_events.on_linger = Callable()
	var open := _opening_after_focus
	_opening_after_focus = false
	_holding_result = false
	if setup != null and setup.result != null:
		_refresh_board()
		return
	if open:
		_select_opening_item()
	_refresh_board()


## Flash and the arcade damage popup at linger start. The blank strip draws
## "-" plus this hit's hp_lost. Both parent under HitFx so a board refresh
## during the linger does not wipe them, including the tile flash when the
## unit was already removed.
func _play_focus_fx(notice: Dictionary) -> void:
	_clear_focus_fx()
	if _hit_fx == null or _map == null or _config == null:
		return
	var cell: Vector2i = notice["cell"]
	var lost := int(notice.get("hp_lost", 0))
	var linger := _timing_seconds(_config.camera_event_focus_linger_sec)
	var flash_sec := _fx_seconds(_HIT_FLASH_SEC, linger)
	var number_sec := _fx_seconds(_POPUP_SEC, linger)
	var flash := _HIT_FLASH_SCENE.instantiate() as Node2D
	flash.position = _map.map_to_local(cell)
	if _highlight_origin != Vector2.ZERO:
		flash.get_node("Tint").offset = _highlight_origin
	_hit_fx.add_child(flash)
	_focus_fx.append(flash)
	flash.play(flash_sec)
	if lost <= 0:
		return
	var kind := str(notice.get("kind", "unit"))
	if kind != "city":
		kind = "unit"
	var popup := _spawn_popup(cell, kind, "damage", PopupText.damage_text(lost), "damage", number_sec)
	if popup != null:
		_focus_fx.append(popup)


## Terrain, town, and building cues queued by core. One terrain popup per cast,
## at the target only. Grow Forest also plays one burst per tile that changed.
func _play_art_events() -> void:
	if setup == null or _hit_fx == null or _map == null:
		return
	var events := setup.take_art_events()
	if events.is_empty():
		return
	var space := _popup_space()
	var occupied: Array = space["rects"]
	var blockers := int(space["blockers"])
	for event in events:
		var row: Dictionary = event
		var cat := str(row.get("cat", ""))
		var cell: Vector2i = row["cell"]
		var seconds := _art_seconds(cat)
		if cat == "terrain":
			if _art_seen(cell):
				var land := PopupText.terrain_text(str(row.get("land", "")))
				_spawn_popup_in(cell, "tile", "terrain", land, "terrain", occupied, blockers, seconds)
			_play_forest_vfx(row, seconds)
		elif cat == "town" and _art_seen(cell):
			_spawn_popup_in(cell, "city", "town", "TOWN!", "building", occupied, blockers, seconds)
		elif cat == "building" and _art_seen(cell):
			var built := PopupText.building_text(str(row.get("building", "")))
			_spawn_popup_in(cell, "tile", "building", built, "building", occupied, blockers, seconds)


func _play_forest_vfx(event: Dictionary, seconds: float) -> void:
	if str(event.get("spell", "")) != "grow_forest":
		return
	var changed: Array = event.get("changed", [])
	for cell in changed:
		var here := cell as Vector2i
		if not _art_seen(here):
			continue
		var burst := _VFX_SCENE.instantiate() as FrameStrip
		burst.cat = "vfx"
		burst.position = _map.map_to_local(here)
		_hit_fx.add_child(burst)
		burst.play(_VFX_FOREST, FrameStrip.VFX_FRAMES, seconds)


func _spawn_popup(cell: Vector2i, kind: String, cat: String, text: String, label_kind: String, seconds: float) -> FrameStrip:
	var space := _popup_space()
	return _spawn_popup_in(cell, kind, cat, text, label_kind, space["rects"], int(space["blockers"]), seconds)


func _spawn_popup_in(cell: Vector2i, kind: String, cat: String, text: String, label_kind: String, occupied: Array, blockers: int, seconds: float) -> FrameStrip:
	var size := PopupText.frame_size(text, label_kind)
	var ground := _map.map_to_local(cell)
	var pos := FrameStrip.place(size, ground, kind, occupied, blockers, 0.0)
	occupied.append(Rect2(pos, size))
	var popup := _POPUP_SCENE.instantiate() as FrameStrip
	popup.cat = cat
	popup.position = pos
	_hit_fx.add_child(popup)
	popup.play_label(text, label_kind, seconds)
	return popup


## Wanted seconds, zeroed in headless unless honor_timing_in_headless.
## When `cap` is a live linger (> 0), the FX stay inside that hold.
func _fx_seconds(wanted: float, cap: float = -1.0) -> float:
	var sec := _timing_seconds(wanted)
	if cap > 0.0:
		sec = minf(sec, cap)
	return sec


func _art_seconds(cat: String = "") -> float:
	var wanted := _POPUP_SEC
	if cat == "town":
		wanted = _TOWN_POPUP_SEC
	elif cat == "terrain":
		wanted = _TERRAIN_POPUP_SEC
	return _fx_seconds(wanted)


func _art_seen(cell: Vector2i) -> bool:
	if setup == null or setup.fog == null or setup.map == null or not setup.map.in_bounds(cell):
		return false
	return setup.fog.sight(setup.human_index, cell) != FogState.Sight.UNREVEALED


## Unit and city sprites first, then popups already on HitFx. VFX is not a blocker.
func _popup_space() -> Dictionary:
	var rects: Array[Rect2] = []
	if _actors != null:
		for child in _actors.get_children():
			if child is Sprite2D and str(child.name).begins_with("Unit_"):
				rects.append(Rect2((child as Node2D).position + _UNIT_SPRITE.position, _UNIT_SPRITE.size))
			elif child is Node2D and str(child.name).begins_with("City_"):
				rects.append(Rect2((child as Node2D).position + _CITY_SPRITE.position, _CITY_SPRITE.size))
	var blockers := rects.size()
	if _hit_fx != null:
		for child in _hit_fx.get_children():
			if not (child is FrameStrip) or child.is_queued_for_deletion():
				continue
			var strip := child as FrameStrip
			if strip.centered or strip.cat == "vfx":
				continue
			rects.append(Rect2(strip.position, strip.frame_size()))
	return {"rects": rects, "blockers": blockers}


func _clear_focus_fx() -> void:
	for node in _focus_fx:
		if is_instance_valid(node):
			node.queue_free()
	_focus_fx.clear()


func _focus_point(cell: Vector2i) -> Vector2:
	var saved := _camera.position
	_camera.position = _map.map_to_local(cell)
	_clamp_camera()
	var goal := _camera.position
	_camera.position = saved
	return goal


func _cell_under_camera(pos: Vector2) -> Vector2i:
	return _map.local_to_map(pos)


func _zoom(direction: int) -> void:
	var z := _camera.zoom.x + _config.camera_zoom_step * float(direction)
	z = clampf(z, _config.camera_min_zoom, _config.camera_max_zoom)
	_camera.zoom = Vector2(z, z)
	_clamp_camera()


func _hover_screen(screen: Vector2) -> void:
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen
	hover_at_local(_map.to_local(world), screen)


func hover_at_local(local: Vector2, screen: Vector2 = Vector2.INF) -> void:
	var cell := _map.local_to_map(local)
	var axial := Hex.offset_to_axial(cell)
	if not Hex.in_map(axial, _config.map_width, _config.map_height):
		_clear_hover()
		return
	_hover_local = local
	var direction := _spell_direction
	if not _spell_id.is_empty():
		direction = _sector(cell, local)
	var moved := cell != _hovered or direction != _spell_direction
	_hovered = cell
	_spell_direction = direction
	if moved:
		_highlight.clear()
		if _spell_id.is_empty() and _ability_id.is_empty():
			_highlight.set_cell(cell, _HIGHLIGHT_SOURCE, Vector2i.ZERO)
		elif not _spell_id.is_empty():
			_rebuild_spell_highlights()
		else:
			_rebuild_ability_highlights()
	_show_tip(_tip_for(cell, axial))
	_tooltip_panel.visible = true
	_apply_combat_preview()
	if screen != Vector2.INF:
		_place_tooltip(screen)


func _tip_for(cell: Vector2i, axial: Vector2i) -> String:
	var base := "%d, %d Unexplored" % [axial.x, axial.y]
	if setup.fog.sight(_config.human_index, cell) != FogState.Sight.UNREVEALED:
		base = "%d, %d %s" % [axial.x, axial.y, setup.map.land_at(cell)]
		var ap_line := _ap_tip(cell)
		if not ap_line.is_empty():
			base = "%s\n%s" % [base, ap_line]
	var spell := _spell_tip()
	if not spell.is_empty():
		return "%s\n%s" % [base, spell]
	var extra := _combat_hover_text()
	if extra.is_empty():
		return base
	return "%s\n%s" % [base, extra]


func _ap_tip(cell: Vector2i) -> String:
	if setup == null or not setup.fog.unit_visible(setup.human_index, cell):
		return ""
	var lines: PackedStringArray = []
	for player in setup.players:
		for unit in player.units:
			if unit.cell != cell:
				continue
			var stats := _config.unit(unit.unit_type)
			lines.append("AP %d / %d" % [unit.ap, stats.ap])
	return "\n".join(lines)


func _combat_hover_text() -> String:
	var unit := _selected_unit()
	if unit == null or setup == null or setup.map == null or not setup.map.in_bounds(_hovered):
		return ""
	if not _ability_id.is_empty():
		if _config.ability(_ability_id).effect == "move":
			return ""
		return _preview_line(setup.ability_preview(unit, _ability_id, _hovered))
	if not setup.fog.unit_visible(unit.owner, _hovered):
		return ""
	if setup.capture_destination(unit, _hovered) and setup.reachable_tiles(unit).has(_hovered):
		return "Capture"
	return ""


func _preview_line(preview: Dictionary) -> String:
	if bool(preview["ok"]):
		var hits: Array = preview.get("hits", [])
		var line := "Damage %d   Counter %d" % [int(preview["damage"]), int(preview["counter"])]
		if hits.size() > 1:
			var parts := PackedStringArray()
			for hit in hits:
				parts.append(str(int((hit as Dictionary)["damage"])))
			line = "Damage %s   Counter %d" % [", ".join(parts), int(preview["counter"])]
		elif bool(preview.get("push", false)):
			line += "   Push" if bool(preview.get("push_open", false)) else "   No push"
		return line
	return str(preview["reason"])


func _apply_combat_preview() -> void:
	var text := _combat_hover_text()
	_combat_preview.text = text
	var color := UiKit.YELLOW
	if not text.is_empty() and not text.begins_with("Damage") and text != "Capture":
		color = UiKit.RED
	_combat_preview.add_theme_color_override("font_color", color)


func _paint_hp(sprite: Sprite2D, unit: PlayerState.UnitState) -> void:
	var bar := sprite.get_node("HpBar") as Node2D
	if unit.max_hp <= 0:
		bar.visible = false
		return
	bar.visible = true
	var ratio := clampf(float(unit.hp) / float(unit.max_hp), 0.0, 1.0)
	var fill := bar.get_node("Fill") as Polygon2D
	var right := _HP_LEFT + _HP_FULL * ratio
	fill.polygon = PackedVector2Array([
		Vector2(_HP_LEFT, _HP_TOP),
		Vector2(right, _HP_TOP),
		Vector2(right, _HP_BOTTOM),
		Vector2(_HP_LEFT, _HP_BOTTOM),
	])
	if ratio > 0.55:
		fill.color = Color(0.45, 0.82, 0.38, 1)
	elif ratio > 0.3:
		fill.color = Color(0.92, 0.76, 0.28, 1)
	else:
		fill.color = Color(0.9, 0.32, 0.28, 1)


func _paint_done(sprite: Sprite2D, unit: PlayerState.UnitState) -> void:
	var alpha := _DONE_ALPHA if setup.unit_turn_done(unit) else 1.0
	sprite.self_modulate = Color(1, 1, 1, alpha)


func _clear_hover() -> void:
	_hovered = Vector2i(-999999, -999999)
	_highlight.clear()
	_show_tip("")
	_tooltip_panel.visible = false
	if _combat_preview != null:
		_combat_preview.text = ""
	# A move ability's reach is not a hover preview. Leave it up when the cursor leaves the map.
	if _armed() and (_ability_id.is_empty() or _config.ability(_ability_id).effect != "move"):
		_clear(_moves)


func _cell_at_screen(screen: Vector2) -> Vector2i:
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen
	return _map.local_to_map(_map.to_local(world))


func _selected_city() -> MapCity:
	if setup == null or _selected_city_id < 0:
		return null
	var city := setup.city_by_id(_selected_city_id)
	if city == null or city.player != setup.human_index:
		return null
	return city


## Yields stay on screen after the player selects a unit. Build actions still
## follow `_selected_city`, because placement highlights yield to move highlights.
func _panel_city() -> MapCity:
	if setup == null or _panel_city_id < 0:
		return null
	var city := setup.city_by_id(_panel_city_id)
	if city == null or city.player != setup.human_index:
		return null
	return city


func _on_build_settler_pressed() -> void:
	_choose_build("settler")


func _on_build_scout_pressed() -> void:
	_choose_build("scout")


func _on_build_warrior_pressed() -> void:
	_choose_build("warrior")


func _on_build_archer_pressed() -> void:
	_choose_build("archer")


func _on_build_granary_pressed() -> void:
	_choose_build("granary")


func _on_build_mana_well_pressed() -> void:
	_choose_build("mana_well")


func _on_build_lumber_mill_pressed() -> void:
	_choose_build("lumber_mill")


func _on_cancel_place_pressed() -> void:
	if _menu.visible:
		return
	_placing = ""
	_refresh_city_panel()
	_rebuild_move_highlights()


func _choose_build(item_id: String) -> void:
	if setup == null or _menu.visible or _rivals_acting or _focus_playing():
		return
	_cancel_targeting()
	var city := _selected_city()
	if city == null:
		return
	if CityRules.is_building(item_id):
		_placing = item_id
		_refresh_city_panel("Click a tile for %s" % item_id.capitalize())
		_rebuild_move_highlights()
		return
	var needed := setup.city_needs_orders(city)
	var reason := setup.enqueue(city, item_id)
	_placing = ""
	_cancel_end_confirm()
	if reason.is_empty():
		_advance_after_city(city, needed)
	_refresh_selection()
	_refresh_city_panel(reason)
	_refresh_end_warning()


func _try_place(cell: Vector2i) -> void:
	var city := _selected_city()
	if city == null:
		_placing = ""
		_refresh_city_panel()
		_rebuild_move_highlights()
		return
	var needed := setup.city_needs_orders(city)
	var reason := setup.enqueue(city, _placing, cell)
	if reason.is_empty():
		_placing = ""
		_cancel_end_confirm()
		_advance_after_city(city, needed)
		_refresh_after_queue()
		return
	_refresh_city_panel(reason)


func _on_queue_move(index: int, delta: int) -> void:
	if setup == null or _menu.visible or _rivals_acting or _focus_playing():
		return
	setup.move_queue(_panel_city(), index, delta)
	call_deferred("_refresh_after_queue")


func _on_queue_cancel(index: int) -> void:
	if setup == null or _menu.visible or _rivals_acting or _focus_playing():
		return
	setup.cancel_queue(_panel_city(), index)
	call_deferred("_refresh_after_queue")


func _refresh_after_queue() -> void:
	_refresh_actors()
	_refresh_selection()
	_refresh_city_panel()


func _refresh_city_panel(notice: String = "") -> void:
	var city := _panel_city()
	if city == null:
		_city_panel.visible = false
		_cancel_place.visible = false
		_clear_queue_rows()
		return
	_city_panel.visible = true
	var city_selected := _selected_city() != null
	_cancel_place.visible = city_selected and not _placing.is_empty()
	var builds: Array[Button] = [
		_build_settler, _build_scout, _build_warrior, _build_archer,
		_build_granary, _build_mana_well, _build_lumber_mill,
	]
	for button in builds:
		button.disabled = not city_selected
	var snapshot: Dictionary = setup.city_yields(city)
	_city_name.text = city.city_name
	_city_population.text = str(city.population)
	_city_hp.text = "HP %d / %d" % [city.hp, city.max_hp]
	_paint_hp_bar(_city_hp_bar, city.hp, city.max_hp)
	_city_food.text = "Food %d" % int(snapshot["food"])
	_city_production.text = "Production %d" % int(snapshot["production"])
	_city_mana.text = "Mana %d" % int(snapshot["mana"])
	var threshold := int(snapshot["threshold"])
	var surplus := int(snapshot["surplus"])
	_growth_bar.max_value = maxi(threshold, 1)
	_growth_bar.value = city.food_stored
	var sign := "+" if surplus >= 0 else ""
	_growth_label.text = "Growth %d / %d (%s%d)" % [city.food_stored, threshold, sign, surplus]
	var turns := setup.turns_until_border(city)
	if turns < 0:
		_border_label.text = "Radius %d · borders full" % city.radius
	else:
		_border_label.text = "Radius %d · next tile in %d" % [city.radius, turns]
	_build_settler.text = "Settler %d" % _config.unit("settler").cost
	_build_scout.text = "Scout %d" % _config.unit("scout").cost
	_build_warrior.text = "Warrior %d" % _config.unit("warrior").cost
	_build_archer.text = "Archer %d" % _config.unit("archer").cost
	_build_granary.text = "Granary %d" % _config.granary_cost
	_build_mana_well.text = "Mana Well %d" % _config.mana_well_cost
	_build_lumber_mill.text = "Lumber Mill %d" % _config.lumber_mill_cost
	_rebuild_queue(city)
	if not notice.is_empty():
		_city_reason.text = notice
	elif not _placing.is_empty():
		_city_reason.text = "Click a tile for %s" % _placing.capitalize()
	else:
		_city_reason.text = ""


func _rebuild_queue(city: MapCity) -> void:
	_clear_queue_rows()
	for i in city.queue.size():
		var item: MapCity.Item = city.queue[i]
		var row := _QUEUE_SCENE.instantiate() as HBoxContainer
		var cost := CityRules.item_cost(_config, item.item_id)
		var label := row.get_node("ItemLabel") as Label
		if i == 0:
			label.text = "%s  %d / %d" % [item.item_id.capitalize(), city.production_stored, cost]
		else:
			label.text = "%s  %d" % [item.item_id.capitalize(), cost]
		var up := row.get_node("UpButton") as Button
		var down := row.get_node("DownButton") as Button
		up.disabled = i == 0
		down.disabled = i == city.queue.size() - 1
		up.pressed.connect(_on_queue_move.bind(i, -1))
		down.pressed.connect(_on_queue_move.bind(i, 1))
		(row.get_node("CancelButton") as Button).pressed.connect(_on_queue_cancel.bind(i))
		_queue_list.add_child(row)


func _clear_queue_rows() -> void:
	for child in _queue_list.get_children():
		_queue_list.remove_child(child)
		child.queue_free()


func _build_spell_bar() -> void:
	for spell_id in GameConfig.SPELL_IDS:
		var button := _SPELL_SCENE.instantiate() as Button
		button.name = "Spell_%s" % spell_id
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_spell_pressed.bind(spell_id))
		_spell_row.add_child(button)
		_spell_buttons[spell_id] = button


func _refresh_spells() -> void:
	if setup == null:
		return
	var player := setup.players[setup.human_index]
	_spell_count.text = "Spells %d/%d" % [player.casts_this_turn, setup.max_casts(setup.human_index)]
	_spell_notice.text = setup.spell_cap_notice
	for spell_id in _spell_buttons.keys():
		_paint_spell_button(_spell_buttons[spell_id] as Button, str(spell_id))


func _spell_limit_tooltip() -> String:
	var player := setup.players[setup.human_index]
	return "Spell limit reached (%d/%d this turn)" % [player.casts_this_turn, setup.max_casts(setup.human_index)]


func _paint_spell_button(button: Button, spell_id: String) -> void:
	var stats := _config.spell(spell_id)
	var reason := setup.spell_block_reason(setup.human_index, spell_id)
	var left := setup.cooldown_left(setup.human_index, spell_id)
	var name_label := button.get_node("Column/NameLabel") as Label
	name_label.text = stats.spell_name
	(button.get_node("Column/Footer/CostLabel") as Label).text = str(stats.mana)
	var area := "area_line" if stats.shape == "line" else "area_radius"
	(button.get_node("Column/Footer/AreaIcon") as TextureRect).texture = UiKit.icon(area, 16)
	(button.get_node("Column/Footer/CooldownIcon") as TextureRect).visible = left > 0
	var cooldown_label := button.get_node("Column/Footer/CooldownLabel") as Label
	cooldown_label.visible = left > 0
	cooldown_label.text = str(left)
	var shown := reason
	if reason == SpellRules.REASON_TURN:
		shown = _spell_limit_tooltip()
	var state := "Ready"
	if _spell_id == spell_id and reason.is_empty():
		state = "Targeting"
	elif reason == SpellRules.REASON_COOLDOWN:
		state = "Cooldown %d" % left
	elif not shown.is_empty():
		state = shown
	(button.get_node("Column/StateLabel") as Label).text = state
	button.disabled = not reason.is_empty()
	button.tooltip_text = shown
	(button.get_node("Column/Icon") as TextureRect).texture = UiKit.icon("spell_%s" % spell_id, 48, button.disabled)
	_paint_kit_button(button, name_label, button.disabled, _spell_id == spell_id)


func _on_spell_pressed(spell_id: String) -> void:
	if setup == null or _menu.visible or _rivals_acting or _focus_playing():
		return
	if not setup.spell_block_reason(setup.human_index, spell_id).is_empty():
		return
	_placing = ""
	_ability_id = ""
	if _spell_id == spell_id:
		_spell_id = ""
	else:
		_spell_id = spell_id
		if setup.map.in_bounds(_hovered):
			_spell_direction = _sector(_hovered, _hover_local)
	_refresh_spells()
	_refresh_abilities()
	_highlight.clear()
	_rebuild_move_highlights()
	_refresh_city_panel()
	if setup.map.in_bounds(_hovered):
		_show_tip(_tip_for(_hovered, Hex.offset_to_axial(_hovered)))
		_tooltip_panel.visible = true


func _armed() -> bool:
	return not _spell_id.is_empty() or not _ability_id.is_empty()


func _cancel_targeting() -> void:
	if not _armed():
		return
	_spell_id = ""
	_ability_id = ""
	_refresh_spells()
	_refresh_abilities()
	_rebuild_move_highlights()
	_apply_combat_preview()
	if setup != null and setup.map.in_bounds(_hovered):
		_highlight.clear()
		_highlight.set_cell(_hovered, _HIGHLIGHT_SOURCE, Vector2i.ZERO)
		_show_tip(_tip_for(_hovered, Hex.offset_to_axial(_hovered)))


func _cast_at_screen(screen: Vector2) -> void:
	if setup == null or _spell_id.is_empty():
		return
	var cell := _cell_at_screen(screen)
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen
	var local := _map.to_local(world)
	var direction := _sector(cell, local)
	var reason := setup.cast_spell(setup.human_index, _spell_id, cell, direction)
	if reason.is_empty():
		_spell_id = ""
		_cancel_end_confirm()
		# The click is the tile that just changed. Refresh reads it for the
		# tooltip, combat preview, move highlights, and the open city panel.
		if setup.map.in_bounds(cell):
			_hovered = cell
			_hover_local = local
		_refresh_board()
		if _start_focus(false):
			_refresh_board()
		if setup.map.in_bounds(cell):
			_highlight.clear()
			_highlight.set_cell(cell, _HIGHLIGHT_SOURCE, Vector2i.ZERO)
		return
	_hovered = cell
	_hover_local = local
	_spell_direction = direction
	_highlight.clear()
	_rebuild_spell_highlights()
	if setup.map.in_bounds(cell):
		_show_tip(_tip_for(cell, Hex.offset_to_axial(cell)))
	else:
		var stats := _config.spell(_spell_id)
		_show_tip("%s · %d mana\n%s" % [stats.spell_name, stats.mana, reason])
	_tooltip_panel.visible = true
	_place_tooltip(screen)


## The hover tooltip. An armed spell puts its 40 px icon beside the text.
func _show_tip(text: String) -> void:
	_tooltip.text = text
	var icon: Texture2D = null
	if not _spell_id.is_empty() and not text.is_empty():
		icon = UiKit.icon("spell_%s" % _spell_id, 40)
	_tooltip_icon.texture = icon
	_tooltip_icon.visible = icon != null
	_tooltip_panel.reset_size()


func _paint_hp_bar(bar: ProgressBar, hp: int, max_hp: int) -> void:
	bar.max_value = maxi(max_hp, 1)
	bar.value = hp
	var low := max_hp > 0 and float(hp) / float(max_hp) <= _LOW_HP
	bar.theme_type_variation = &"LowHpBar" if low else &""


func _place_tooltip(screen: Vector2) -> void:
	_tooltip_panel.reset_size()
	var needed := _tooltip_panel.size
	var pos := screen + Vector2(16, 16)
	var view := get_viewport_rect().size
	if pos.x + needed.x > view.x - 8.0:
		pos.x = maxf(8.0, screen.x - needed.x - 16.0)
	if pos.y + needed.y > view.y - 8.0:
		pos.y = maxf(8.0, screen.y - needed.y - 16.0)
	_tooltip_panel.position = pos


func _paint_preview_tiles(tiles: Array, tint: Color, reason: String, skipped: Dictionary, destroyed: Dictionary) -> void:
	for cell in tiles:
		var here := cell as Vector2i
		var color := tint
		if not reason.is_empty() and here == _hovered:
			color = _INVALID
		elif skipped.has(here):
			color = _SKIPPED
		_add_highlight(here, color)
		if reason.is_empty() and destroyed.has(here):
			_add_highlight(here, _SINK, 0.74)


func _rebuild_spell_highlights() -> void:
	_clear(_moves)
	if _spell_id.is_empty() or setup == null or not setup.map.in_bounds(_hovered):
		return
	var preview := setup.spell_preview(setup.human_index, _spell_id, _hovered, _spell_direction)
	var land_id := str(preview["land"])
	var tint: Color = _LAND_TINT.get(land_id, _REACHABLE)
	var skipped := {}
	for cell in preview["skipped"]:
		skipped[cell] = true
	var destroyed := {}
	for cell in preview["destroyed"]:
		destroyed[cell] = true
	_paint_preview_tiles(preview["tiles"], tint, str(preview["reason"]), skipped, destroyed)


func _rebuild_ability_highlights() -> void:
	_clear(_moves)
	var unit := _selected_unit()
	if unit == null or setup == null or _ability_id.is_empty():
		return
	var ability := _config.ability(_ability_id)
	if ability.effect == "move":
		_add_highlight(unit.cell, _SELECTED)
		for cell in setup.move_reach_preview(unit, _ability_id).keys():
			_add_highlight(cell as Vector2i, _REACHABLE)
		return
	var targets := setup.ability_targets(unit, _ability_id)
	var area: Array[Vector2i] = []
	var reason := ""
	var skipped := {}
	var preview := {}
	if setup.map.in_bounds(_hovered):
		area = setup.ability_area(unit, _ability_id, _hovered)
		reason = setup.can_use_ability(unit, _ability_id, _hovered)
		preview = setup.ability_preview(unit, _ability_id, _hovered)
		skipped = preview.get("skipped", {})
	var covered := {}
	for cell in area:
		covered[cell] = true
	for cell in targets:
		if covered.has(cell):
			continue
		_add_highlight(cell, _ATTACK)
	if not area.is_empty():
		_paint_preview_tiles(area, _ATTACK, reason, skipped, {})
	if reason.is_empty() and bool(preview.get("push", false)):
		var dest: Vector2i = preview["push_cell"]
		if setup.map.in_bounds(dest) and dest != _hovered:
			if bool(preview.get("push_open", false)):
				_add_highlight(dest, _PLACE)
			else:
				_add_highlight(dest, _INVALID, 0.72)


func _sector(cell: Vector2i, local: Vector2) -> int:
	var center := _map.map_to_local(cell)
	var axes: Array[Vector2] = []
	var axial := Hex.offset_to_axial(cell)
	for dir in 6:
		var neighbor := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		axes.append(_map.map_to_local(neighbor) - center)
	return SpellRules.sector(local - center, axes)


func _spell_tip() -> String:
	if _spell_id.is_empty() or setup == null or not setup.map.in_bounds(_hovered):
		return ""
	var preview := setup.spell_preview(setup.human_index, _spell_id, _hovered, _spell_direction)
	var header := "%s · %d mana" % [str(preview["name"]), int(preview["cost"])]
	var reason := str(preview["reason"])
	if not reason.is_empty():
		return "%s\n%s" % [header, reason]
	var count := (preview["changed"] as Array).size()
	var line := "1 tile changes" if count == 1 else "%d tiles change" % count
	if str(preview["shape"]) == "line":
		line = "%s %s" % [line, Hex.DIRECTION_NAMES[_spell_direction]]
	var lost := (preview["destroyed"] as Array).size()
	if lost == 1:
		line = "%s, 1 building destroyed" % line
	elif lost > 1:
		line = "%s, %d buildings destroyed" % [line, lost]
	var skipped := (preview["skipped"] as Array).size()
	if skipped > 0:
		line = "%s\n%d skipped" % [line, skipped]
	return "%s\n%s" % [header, line]


func _use_ability_at_screen(screen: Vector2) -> void:
	if setup == null or _ability_id.is_empty():
		return
	var unit := _selected_unit()
	if unit == null:
		_ability_id = ""
		_refresh_board()
		return
	var cell := _cell_at_screen(screen)
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen
	var local := _map.to_local(world)
	var needed := setup.unit_needs_orders(unit)
	var reason := setup.use_ability(unit, _ability_id, cell)
	if reason.is_empty():
		_ability_id = ""
		_cancel_end_confirm()
		_take_follow(unit, needed, {})
		if setup.map.in_bounds(cell):
			_hovered = cell
			_hover_local = local
		_refresh_board()
		if _leaving or setup == null or setup.result != null:
			return
		if setup.map.in_bounds(cell):
			_highlight.clear()
			_highlight.set_cell(cell, _HIGHLIGHT_SOURCE, Vector2i.ZERO)
		return
	_hovered = cell
	_hover_local = local
	_highlight.clear()
	_rebuild_ability_highlights()
	_apply_combat_preview()
	if setup.map.in_bounds(cell):
		_show_tip(_tip_for(cell, Hex.offset_to_axial(cell)))
	else:
		_show_tip("%s\n%s" % [_config.ability(_ability_id).ability_name, reason])
	_tooltip_panel.visible = true
	_place_tooltip(screen)


func _refresh_abilities() -> void:
	if _ability_bar == null:
		return
	var unit: PlayerState.UnitState = null
	if setup != null:
		unit = _selected_unit()
	if unit == null:
		_ability_id = ""
		_ability_bar.visible = false
		_clear_ability_entries()
		return
	if not _ability_id.is_empty() and not setup.ability_block_reason(unit, _ability_id).is_empty():
		_ability_id = ""
	var stats := _config.unit(unit.unit_type)
	_ability_ap.text = "AP %d / %d" % [unit.ap, stats.ap]
	_paint_ap_pips(unit.ap, stats.ap)
	_ability_bar.visible = true
	_rebuild_ability_buttons(unit)


## One pip per AP in the pool, more after Sprint lifts AP past it.
func _paint_ap_pips(ap: int, pool: int) -> void:
	var count := maxi(ap, pool)
	while _ap_pips.get_child_count() < count:
		_ap_pips.add_child(_AP_PIP_SCENE.instantiate())
	while _ap_pips.get_child_count() > count:
		var extra := _ap_pips.get_child(_ap_pips.get_child_count() - 1)
		_ap_pips.remove_child(extra)
		extra.queue_free()
	for i in count:
		(_ap_pips.get_child(i) as TextureRect).texture = _AP_PIP_ON if i < ap else _AP_PIP_OFF


func _rebuild_ability_buttons(unit: PlayerState.UnitState) -> void:
	_clear_ability_entries()
	var gap := _ability_row.get_node("OrderGap") as Control
	var abilities := setup.unit_abilities(unit)
	gap.visible = not abilities.is_empty()
	for ability_id in abilities:
		var button := _ABILITY_SCENE.instantiate() as Button
		button.name = "Ability_%s" % ability_id
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_ability_pressed.bind(ability_id))
		_ability_row.add_child(button)
		_ability_row.move_child(button, gap.get_index())
		_paint_ability_button(button, unit, ability_id)
	if _config.skip_enabled:
		_add_order_button("skip", "Skip", "S", "No AP", setup.skip_reason(unit), _on_skip_pressed)
	if _config.fortify_enabled:
		_add_order_button("fortify", "Fortify", "F", "1 AP", setup.fortify_reason(unit), _on_fortify_pressed)
	# Found is a settler order. A movement-only reason must not put it on a scout.
	if unit.unit_type == "settler":
		_add_order_button("found", "Found", "B", "1 AP", setup.can_found(unit), _on_found_city_pressed)


func _add_order_button(order_id: String, order_name: String, hotkey: String, cost: String, reason: String, handler: Callable) -> void:
	var button := _ABILITY_SCENE.instantiate() as Button
	button.name = "Order_%s" % order_id
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(handler)
	_ability_row.add_child(button)
	_paint_order_button(button, order_name, hotkey, cost, reason)


func _paint_ability_button(button: Button, unit: PlayerState.UnitState, ability_id: String) -> void:
	var stats := _config.ability(ability_id)
	var reason := setup.ability_block_reason(unit, ability_id)
	var left := setup.ability_cooldown_left(unit, ability_id)
	(button.get_node("Column/NameLabel") as Label).text = stats.ability_name
	var cost := "No AP" if stats.ap_cost <= 0 else "%d AP" % stats.ap_cost
	(button.get_node("Column/CostLabel") as Label).text = cost
	var cooldown := "–"
	if left > 0:
		cooldown = "Cooldown %d" % left
	elif stats.cooldown > 0:
		cooldown = str(stats.cooldown)
	(button.get_node("Column/CooldownLabel") as Label).text = cooldown
	var state := "Ready"
	if _ability_id == ability_id and reason.is_empty():
		state = "Targeting"
	elif not reason.is_empty():
		state = reason
	_paint_bar_button(button, ability_id, state, reason, _ability_id == ability_id and reason.is_empty())
	var hotkey := button.get_node("Column/HotkeyLabel") as Label
	hotkey.text = ""
	hotkey.visible = false


func _paint_order_button(button: Button, order_name: String, hotkey_text: String, cost: String, reason: String) -> void:
	(button.get_node("Column/NameLabel") as Label).text = order_name
	(button.get_node("Column/CostLabel") as Label).text = cost
	(button.get_node("Column/CooldownLabel") as Label).text = "–"
	var state := "Ready" if reason.is_empty() else reason
	_paint_bar_button(button, button.name.trim_prefix("Order_"), state, reason, false)
	var hotkey := button.get_node("Column/HotkeyLabel") as Label
	hotkey.text = hotkey_text
	hotkey.visible = not hotkey_text.is_empty()


func _paint_bar_button(button: Button, icon_id: String, state: String, reason: String, targeting: bool) -> void:
	(button.get_node("Column/StateLabel") as Label).text = state
	button.disabled = not reason.is_empty()
	button.tooltip_text = reason
	var icon := button.get_node("Column/Icon") as TextureRect
	icon.texture = UiKit.icon(str(_BAR_ICONS.get(icon_id, "strength")), 24, button.disabled)
	_paint_kit_button(button, button.get_node("Column/NameLabel") as Label, button.disabled, targeting)


## Kit text colours: white, grey when disabled. Targeting uses the selected face.
func _paint_kit_button(button: Button, name_label: Label, muted: bool, targeting: bool) -> void:
	name_label.add_theme_color_override("font_color", UiKit.GREY if muted else UiKit.WHITE)
	button.theme_type_variation = &"SelectedButton" if targeting and not muted else &""


func _on_ability_pressed(ability_id: String) -> void:
	if setup == null or _menu.visible or _rivals_acting or _focus_playing():
		return
	var unit := _selected_unit()
	if unit == null or not setup.ability_block_reason(unit, ability_id).is_empty():
		return
	_placing = ""
	_spell_id = ""
	if _ability_id == ability_id:
		if _config.ability(ability_id).target == "self":
			var needed := setup.unit_needs_orders(unit)
			var reason := setup.use_ability(unit, ability_id, unit.cell)
			if reason.is_empty():
				_ability_id = ""
				_cancel_end_confirm()
				_take_follow(unit, needed, {})
				_refresh_board()
			return
		_ability_id = ""
	else:
		_ability_id = ability_id
	_refresh_spells()
	_refresh_abilities()
	_highlight.clear()
	_rebuild_move_highlights()
	_apply_combat_preview()
	if setup.map.in_bounds(_hovered):
		_show_tip(_tip_for(_hovered, Hex.offset_to_axial(_hovered)))
		_tooltip_panel.visible = true


func _clear_ability_entries() -> void:
	if _ability_row == null:
		return
	for child in _ability_row.get_children():
		if child.name == "OrderGap":
			continue
		_ability_row.remove_child(child)
		child.queue_free()
