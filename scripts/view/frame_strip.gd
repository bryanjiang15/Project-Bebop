class_name FrameStrip
extends Sprite2D

## One horizontal strip (popup or spell burst). Plays through, then frees itself.
## Popup placement follows layout_popups in the arcade art script: first lane
## above the ground point, nudge sideways, then rise at most one hex face,
## then a side step. Play motion is a short ease-out rise, front-loaded frames,
## and a crisp fade-out (view-only; not config).

const POPUP_FRAMES := 6
const VFX_FRAMES := 8
const LANE_UNIT := 60.0
const LANE_CITY := 78.0
const LANE_TILE := 52.0
const LANE_GAP := 4.0
const MAX_RISE := 108.0
const SIDE_GAP := 4.0
const HEX_FACE := 128.0
const BLOCKER_INSET := 6.0
## Pixel rise during play. Town is a touch punchier.
const RISE_PX := 10.0
const TOWN_RISE_PX := 14.0
## Fractions of lifetime. Frames finish early so the hop reads snappy.
const RISE_FRAC := 0.30
const FRAME_END_FRAC := 0.55
const FADE_FRAC := 0.25

## damage, terrain, town, building, or vfx. The view test reads this.
var cat: String = ""
## Uppercase label drawn by the Glyphs child. Empty on a burst.
var label: String = ""
var label_kind: String = ""
var label_scale: int = 2
var label_plate: bool = false
var frame_index: int = 0

var _duration: float = 0.01
var _left: float = 0.0
var _frames: int = 1
var _has_size: bool = false
var _size: Vector2 = Vector2.ZERO
var _base_pos: Vector2 = Vector2.ZERO
var _rise_px: float = RISE_PX


func play_seconds() -> float:
	return _duration


func seconds_left() -> float:
	return _left


## Placement before the play rise. Tests use this so a concurrent frame cannot flake the lane check.
func base_position() -> Vector2:
	return _base_pos


func play(strip: Texture2D, frames: int, seconds: float) -> void:
	texture = strip
	_frames = maxi(frames, 1)
	hframes = _frames
	vframes = 1
	frame = 0
	frame_index = 0
	_start(seconds)


## Blank strip when the label fits. A wider label leaves the texture empty and
## the Glyphs child builds the plate, icon, caret, and text.
func play_label(text: String, kind: String, seconds: float) -> void:
	var row := PopupText.layout(text, kind)
	label = text
	label_kind = kind
	label_scale = int(row["scale"])
	label_plate = bool(row["plate"])
	_size = row["size"]
	_has_size = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if label_plate:
		texture = null
		_frames = POPUP_FRAMES
		hframes = POPUP_FRAMES
		vframes = 1
		frame = 0
		frame_index = 0
		_start(seconds)
	else:
		play(row["strip"], POPUP_FRAMES, seconds)
	var glyphs := get_node_or_null("Glyphs") as CanvasItem
	if glyphs != null:
		glyphs.queue_redraw()


func frame_size() -> Vector2:
	if _has_size:
		return _size
	return strip_frame_size(texture, hframes)


static func strip_frame_size(strip: Texture2D, frames: int) -> Vector2:
	var count := maxi(frames, 1)
	if strip == null:
		return Vector2.ZERO
	return Vector2(float(strip.get_width()) / float(count), float(strip.get_height()))


## Top-left. `occupied` is blocker rects first (count `blocker_count`), then
## popups already placed. Blockers are inset so a label can sit close.
static func place(size: Vector2, ground: Vector2, kind: String, occupied: Array, blocker_count: int, min_y: float) -> Vector2:
	var clearance := LANE_TILE
	if kind == "unit":
		clearance = LANE_UNIT
	elif kind == "city":
		clearance = LANE_CITY
	var base_y := ground.y - clearance - size.y
	var mid_x := ground.x - size.x * 0.5
	var left_x := ground.x - HEX_FACE * 0.5 - SIDE_GAP - size.x
	var right_x := ground.x + HEX_FACE * 0.5 + SIDE_GAP
	var nudges: Array[float] = [0.0]
	var step := 4.0
	while step < HEX_FACE * 0.5 + 4.0:
		nudges.append(-step)
		nudges.append(step)
		step += 4.0
	var stride := size.y + LANE_GAP
	var max_lanes := 1 + int(MAX_RISE / maxf(1.0, stride))
	var candidates: Array[Vector2] = []
	for lane in max_lanes:
		var y := base_y - float(lane) * stride
		if y < min_y:
			break
		for dx in nudges:
			candidates.append(Vector2(mid_x + dx, y))
	var side_y := maxf(min_y, base_y)
	candidates.append(Vector2(left_x, side_y))
	candidates.append(Vector2(right_x, side_y))
	var fallback := Vector2(mid_x, maxf(min_y, base_y))
	for cand in candidates:
		if _on_target(cand, size, ground, base_y) and not _hits(Rect2(cand, size), occupied, blocker_count):
			return cand
	return fallback


static func _on_target(pos: Vector2, size: Vector2, ground: Vector2, base_y: float) -> bool:
	var center_x := pos.x + size.x * 0.5
	return absf(center_x - ground.x) <= HEX_FACE and (base_y - pos.y) <= MAX_RISE


static func _hits(rect: Rect2, occupied: Array, blocker_count: int) -> bool:
	for i in occupied.size():
		var other: Rect2 = occupied[i]
		if i < blocker_count:
			other = Rect2(
				other.position + Vector2(BLOCKER_INSET, BLOCKER_INSET),
				other.size - Vector2(BLOCKER_INSET * 2.0, BLOCKER_INSET * 2.0)
			)
		if other.size.x <= 0.0 or other.size.y <= 0.0:
			continue
		if (
			rect.position.x < other.position.x + other.size.x
			and rect.position.x + rect.size.x > other.position.x
			and rect.position.y < other.position.y + other.size.y
			and rect.position.y + rect.size.y > other.position.y
		):
			return true
	return false


func _start(seconds: float) -> void:
	_duration = maxf(seconds, 0.01)
	_left = _duration
	_base_pos = position
	_rise_px = 0.0 if cat == "vfx" else (TOWN_RISE_PX if cat == "town" else RISE_PX)
	modulate.a = 1.0
	set_process(true)


func _ease_out(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


func _process(delta: float) -> void:
	_left -= delta
	var t := 1.0 - clampf(_left / _duration, 0.0, 1.0)
	var frame_t := _ease_out(clampf(t / FRAME_END_FRAC, 0.0, 1.0))
	frame_index = mini(_frames - 1, int(frame_t * float(_frames)))
	if frame_t >= 1.0:
		frame_index = _frames - 1
	if texture != null:
		frame = frame_index
	var rise := roundf(_rise_px * _ease_out(clampf(t / RISE_FRAC, 0.0, 1.0)))
	position = _base_pos + Vector2(0.0, -rise)
	if t >= 1.0 - FADE_FRAC:
		modulate.a = clampf((1.0 - t) / FADE_FRAC, 0.0, 1.0)
	else:
		modulate.a = 1.0
	if not label.is_empty():
		var glyphs := get_node_or_null("Glyphs") as CanvasItem
		if glyphs != null:
			glyphs.queue_redraw()
	if _left <= 0.0:
		queue_free()
