extends Control

## Difficulty is chosen here, stored on GameSetup.chosen_difficulty, and
## read when the game scene starts. It is not written to disk.

var _config: GameConfig
var _selected: String = ""

@onready var _difficulty_0: Button = %Difficulty0
@onready var _difficulty_1: Button = %Difficulty1
@onready var _difficulty_2: Button = %Difficulty2
@onready var _description: Label = %DifficultyDescription


func _enter_tree() -> void:
	UiKit.install()


func _ready() -> void:
	_config = GameConfig.load_file()
	if _config == null:
		return
	var ids := _config.difficulty_order
	var buttons: Array[Button] = [_difficulty_0, _difficulty_1, _difficulty_2]
	for i in buttons.size():
		var button := buttons[i]
		if i >= ids.size():
			button.visible = false
			continue
		button.visible = true
		button.text = _config.difficulty_label(ids[i])
	_selected = GameSetup.chosen_difficulty
	if _selected.is_empty() or not _config.has_difficulty(_selected):
		_selected = _config.difficulty_default
	_show_selection()


func _on_difficulty_pressed(index: int) -> void:
	if _config == null:
		return
	var ids := _config.difficulty_order
	if index < 0 or index >= ids.size():
		return
	_selected = ids[index]
	GameSetup.chosen_difficulty = _selected
	_show_selection()


func _on_new_game_pressed() -> void:
	if _config != null and _config.has_difficulty(_selected):
		GameSetup.chosen_difficulty = _selected
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _show_selection() -> void:
	if _config == null:
		return
	var ids := _config.difficulty_order
	var buttons: Array[Button] = [_difficulty_0, _difficulty_1, _difficulty_2]
	for i in buttons.size():
		if i >= ids.size():
			continue
		buttons[i].set_pressed_no_signal(ids[i] == _selected)
	_description.text = _config.difficulty_select_line(_selected)
