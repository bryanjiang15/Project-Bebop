extends Node2D

## Short red overlay on a focused hit. Duration is view-only (0.25s), capped by the linger.

@onready var _tint: CanvasItem = $Tint

var _duration: float = 0.35
var _left: float = 0.0
var _peak_alpha: float = 0.7


func play(seconds: float) -> void:
	if _tint == null:
		_tint = get_node_or_null("Tint") as CanvasItem
	_duration = maxf(seconds, 0.01)
	_left = _duration
	if _tint != null:
		_peak_alpha = _tint.modulate.a
		_paint(1.0)
	set_process(true)


func _process(delta: float) -> void:
	_left -= delta
	var t := 1.0 - clampf(_left / _duration, 0.0, 1.0)
	# Bright at the start of the linger, then fade out before the hold ends.
	_paint(1.0 - t)
	if _left <= 0.0:
		queue_free()


func _paint(strength: float) -> void:
	if _tint == null:
		return
	var color := _tint.modulate
	color.a = _peak_alpha * strength
	_tint.modulate = color
