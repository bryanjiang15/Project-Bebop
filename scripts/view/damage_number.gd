extends Label

## Floating "-N" for a focused hit. Rises and fades inside the linger.

var _duration: float = 1.5
var _left: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _rise: float = 48.0


func play(amount: int, seconds: float) -> void:
	text = "-%d" % amount
	_duration = maxf(seconds, 0.01)
	_left = _duration
	_origin = position
	modulate = Color(1.0, 0.35, 0.28, 1.0)
	set_process(true)


func _process(delta: float) -> void:
	_left -= delta
	var t := 1.0 - clampf(_left / _duration, 0.0, 1.0)
	position = _origin + Vector2(0.0, -_rise * t)
	modulate.a = 1.0 - t
	if _left <= 0.0:
		queue_free()
