class_name EventCamera
extends RefCounted

## Presentation queue for the human's damage events. Time is advanced by the
## caller, so tests and headless play do not wait on a real timer.
## Core decides which hits belong here. This only orders and plays them.

var linger_sec: float = 0.0
var pan_sec: float = 0.0
## Map a cell to the camera position that frames it, and a position back to a cell.
## Tests leave these empty and treat the cell as its own position.
var pos_of: Callable = Callable()
var cell_of: Callable = Callable()
## Called once when linger starts for a notice. The view spawns flash and number.
var on_linger: Callable = Callable()
## Cells this sequence has focused, in play order.
var played: Array[Vector2i] = []
## Flash and damage-number records, one pair per focused linger. Tests read this.
var fx: Array[Dictionary] = []

var _queue: Array[Dictionary] = []
var _notice: Dictionary = {}
var _saved: Vector2 = Vector2.ZERO
var _current: Vector2 = Vector2.ZERO
var _from: Vector2 = Vector2.ZERO
var _goal: Vector2 = Vector2.ZERO
var _phase: String = ""
var _phase_left: float = 0.0
var _phase_elapsed: float = 0.0


func playing() -> bool:
	return not _phase.is_empty()


func blocks_input() -> bool:
	return playing()


func phase() -> String:
	return _phase


func position() -> Vector2:
	return _current


func notice() -> Dictionary:
	return _notice.duplicate()


## Ignored while a sequence is playing, including the pan back.
func try_pan(delta: Vector2) -> bool:
	if playing():
		return false
	_current += delta
	_saved = _current
	return true


func enqueue(notices: Array, camera_pos: Vector2) -> void:
	if notices.is_empty():
		return
	var starting := not playing()
	if starting:
		_saved = camera_pos
		_current = camera_pos
		played = []
		fx = []
	for notice in notices:
		_queue.append((notice as Dictionary).duplicate())
	if starting:
		_start_next()
		_flush_instant()


func advance(seconds: float) -> void:
	var remaining := maxf(seconds, 0.0)
	var guard := 0
	while playing() and guard < 256:
		guard += 1
		if _phase_left > 0.0:
			if remaining <= 0.0:
				return
			var step := minf(remaining, _phase_left)
			_phase_elapsed += step
			_phase_left -= step
			remaining -= step
			_place()
			if _phase_left > 0.0000001:
				return
		_complete_phase()
		if remaining <= 0.0 and _phase_left > 0.0:
			return


func _flush_instant() -> void:
	var guard := 0
	while playing() and _phase_left <= 0.0 and guard < 256:
		guard += 1
		_complete_phase()


func _complete_phase() -> void:
	if _phase == "pan":
		_current = _goal
		_begin("linger", linger_sec, _current)
		_emit_linger_fx()
	elif _phase == "linger":
		_start_next()
	elif _phase == "return":
		_current = _saved
		_phase = ""
		_phase_left = 0.0
		_notice = {}


func _start_next() -> void:
	if _queue.is_empty():
		_notice = {}
		var back := 0.0 if _current.is_equal_approx(_saved) else pan_sec
		_begin("return", back, _saved)
		return
	_sort_head_batch()
	_notice = _queue.pop_front()
	var cell: Vector2i = _notice["cell"]
	played.append(cell)
	var goal := _point(cell)
	var dur := 0.0 if _current.is_equal_approx(goal) else pan_sec
	_begin("pan", dur, goal)


## One shared batch is one moment. Nearest to the camera where that moment
## starts, then the order the hits were recorded.
func _sort_head_batch() -> void:
	if _queue.size() < 2:
		return
	var batch := int(_queue[0]["batch"])
	var end := 1
	while end < _queue.size() and int(_queue[end]["batch"]) == batch:
		end += 1
	if end == 1:
		return
	var head: Array[Dictionary] = []
	for index in end:
		head.append(_queue[index])
	var origin := _cell(_current)
	head.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := _dist(origin, a["cell"])
		var db := _dist(origin, b["cell"])
		if da != db:
			return da < db
		return int(a["seq"]) < int(b["seq"])
	)
	for index in end:
		_queue[index] = head[index]


func _begin(next_phase: String, duration: float, goal: Vector2) -> void:
	_phase = next_phase
	_from = _current
	_goal = goal
	_phase_elapsed = 0.0
	_phase_left = maxf(duration, 0.0)
	if _phase_left <= 0.0:
		_current = goal


## One flash and one damage number per focused linger. Non-focused hits never
## reach this queue, so they spawn none.
func _emit_linger_fx() -> void:
	if _notice.is_empty():
		return
	var lost := int(_notice.get("hp_lost", 0))
	var after := int(_notice.get("hp_after", 0))
	var cell: Vector2i = _notice["cell"]
	fx.append({
		"type": "flash",
		"cell": cell,
		"hp_lost": lost,
		"hp_after": after,
		"kind": str(_notice.get("kind", "")),
		"cause": str(_notice.get("cause", "")),
	})
	fx.append({
		"type": "damage",
		"cell": cell,
		"hp_lost": lost,
		"hp_after": after,
		"kind": str(_notice.get("kind", "")),
		"cause": str(_notice.get("cause", "")),
	})
	if on_linger.is_valid():
		on_linger.call(_notice.duplicate())


func _place() -> void:
	if _phase == "linger" or pan_sec <= 0.0:
		return
	var t := clampf(_phase_elapsed / pan_sec, 0.0, 1.0)
	_current = _from.lerp(_goal, t)


func _point(cell: Vector2i) -> Vector2:
	if pos_of.is_valid():
		return pos_of.call(cell)
	return Vector2(cell)


func _cell(pos: Vector2) -> Vector2i:
	if cell_of.is_valid():
		return cell_of.call(pos)
	return Vector2i(roundi(pos.x), roundi(pos.y))


func _dist(origin: Vector2i, cell: Vector2i) -> int:
	return Hex.distance(Hex.offset_to_axial(origin), Hex.offset_to_axial(cell))
