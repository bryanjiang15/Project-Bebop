class_name PopupText
extends Node2D

## Draws one popup label on the blank strip, or on a stretch plate when the
## text is wider than that strip's fixed box. Metrics are the blank-strip
## contract: scale 2 is font size 22, scale 1 is 11, baseline is top + 10*scale.

const FRAMES := 6
const LONG_BOX := 129
const HOP: Array[int] = [0, 2, 4, 6, 6, 8]
const SHAKE: Array[int] = [8, 12, 4, 10, 6, 8]

const STRIP_DAMAGE: Texture2D = preload("res://assets/art/arcade/popup_damage_blank.png")
const STRIP_BUILDING: Texture2D = preload("res://assets/art/arcade/popup_building_blank.png")
const STRIP_TERRAIN: Texture2D = preload("res://assets/art/arcade/popup_terrain_blank.png")
const STRIP_TERRAIN_LONG: Texture2D = preload("res://assets/art/arcade/popup_terrain_long_blank.png")
const PLATE_DAMAGE: Texture2D = preload("res://assets/art/arcade/popup_damage_plate.png")
const PLATE_BUILDING: Texture2D = preload("res://assets/art/arcade/popup_building_plate.png")
const PLATE_TERRAIN: Texture2D = preload("res://assets/art/arcade/popup_terrain_plate.png")
const PLATE_TERRAIN_LONG: Texture2D = preload("res://assets/art/arcade/popup_terrain_long_plate.png")
const CARET: Texture2D = preload("res://assets/art/arcade/popup_caret.png")
const _FONT_WHITE := "res://assets/art/arcade/popup_font.bmfont"
const _FONT_BUILDING := "res://assets/art/arcade/popup_font_building.bmfont"
const _FONT_DAMAGE := "res://assets/art/arcade/popup_font_damage.bmfont"
const _FONT_TERRAIN := "res://assets/art/arcade/popup_font_terrain.bmfont"

static var FONT_WHITE: FontFile
static var FONT_BUILDING: FontFile
static var FONT_DAMAGE: FontFile
static var FONT_TERRAIN: FontFile

## Frame-0 stars on the damage blank, relative to the contract anchors.
const SPARK_WHITE := Color(248.0 / 255.0, 244.0 / 255.0, 232.0 / 255.0, 1.0)
const SPARK_LAVA := Color(1.0, 224.0 / 255.0, 64.0 / 255.0, 1.0)
const STAR_WHITE: Array[Vector2i] = [
	Vector2i(-2, -2), Vector2i(0, -2), Vector2i(2, -2),
	Vector2i(0, -1),
	Vector2i(-3, 0), Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	Vector2i(0, 1),
	Vector2i(-2, 2), Vector2i(0, 2), Vector2i(2, 2),
	Vector2i(0, 3),
]
const STAR_LAVA: Array[Vector2i] = [
	Vector2i(0, -2),
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
	Vector2i(0, 2),
]

static var _fonts_ready: bool = false


static func damage_text(hp_lost: int) -> String:
	return "-%d" % hp_lost


static func terrain_text(land: String) -> String:
	return land.to_upper()


static func building_text(building_id: String) -> String:
	match building_id:
		"granary":
			return "GRANARY"
		"mana_well":
			return "MANA WELL"
		"lumber_mill":
			return "LUMBER MILL"
		_:
			return building_id.to_upper()


static func measure(text: String, scale: int) -> int:
	if text.is_empty():
		return 0
	var width := 0
	for i in text.length():
		if text.unicode_at(i) == 32:
			width += 4 * scale
		else:
			width += 10 * scale
	if text.unicode_at(text.length() - 1) != 32:
		width -= scale
	return width


static func layout(text: String, kind: String) -> Dictionary:
	prepare_fonts()
	var scale := _scale_for(text)
	var tw := measure(text, scale)
	var plate := false
	if scale == 1:
		plate = not (kind == "terrain" and tw <= LONG_BOX)
	elif tw > _box(kind):
		if kind == "terrain":
			scale = 1
			tw = measure(text, scale)
			plate = tw > LONG_BOX
		else:
			plate = true
	var plate_w := (36 if scale == 2 else 22) + tw
	var plate_h := 32 if scale == 2 else 20
	var strip := strip_for(kind, scale)
	var size := Vector2(float(strip.get_width()) / float(FRAMES), float(strip.get_height()))
	if plate:
		var side := 16 if kind == "damage" and scale == 2 else 8
		size = Vector2(plate_w + side, 46 if scale == 2 else 34)
	return {
		"scale": scale,
		"plate": plate,
		"tw": tw,
		"plate_w": plate_w,
		"plate_h": plate_h,
		"size": size,
		"strip": strip,
	}


static func frame_size(text: String, kind: String) -> Vector2:
	return layout(text, kind)["size"]


static func prepare_fonts() -> void:
	if _fonts_ready:
		return
	_fonts_ready = true
	# Loaded here, not through the BMFont importer. That importer rewrites the
	# atlas import and headless import then reports a null texture.
	FONT_WHITE = _load_font(_FONT_WHITE)
	FONT_BUILDING = _load_font(_FONT_BUILDING)
	FONT_DAMAGE = _load_font(_FONT_DAMAGE)
	FONT_TERRAIN = _load_font(_FONT_TERRAIN)


static func _load_font(path: String) -> FontFile:
	var font := FontFile.new()
	var err := font.load_bitmap_font(path)
	if err != OK:
		push_error("popup font failed to load: %s" % path)
	font.set_allow_system_fallback(false)
	font.set_fixed_size_scale_mode(TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY)
	return font


static func font_for(kind: String, frame: int) -> FontFile:
	prepare_fonts()
	if kind == "damage":
		return FONT_WHITE if frame == 0 else FONT_DAMAGE
	if kind == "building":
		return FONT_BUILDING
	return FONT_TERRAIN


static func strip_for(kind: String, scale: int) -> Texture2D:
	if kind == "terrain" and scale == 1:
		return STRIP_TERRAIN_LONG
	if kind == "damage":
		return STRIP_DAMAGE
	if kind == "building":
		return STRIP_BUILDING
	return STRIP_TERRAIN


static func plate_for(kind: String, scale: int) -> Texture2D:
	if scale == 1:
		return PLATE_TERRAIN_LONG
	if kind == "damage":
		return PLATE_DAMAGE
	if kind == "building":
		return PLATE_BUILDING
	return PLATE_TERRAIN


static func plate_origin(kind: String, scale: int, frame: int) -> Vector2i:
	var i := clampi(frame, 0, FRAMES - 1)
	var x := SHAKE[i] if kind == "damage" and scale == 2 else 4
	return Vector2i(x, HOP[i])


static func text_baseline(origin: Vector2i, scale: int) -> Vector2:
	var dx := 32 if scale == 2 else 18
	var dy := 25 if scale == 2 else 14
	return Vector2(origin.x + dx, origin.y + dy)


static func caret_pos(origin: Vector2i, plate_w: int, plate_h: int) -> Vector2i:
	return Vector2i(origin.x + int(plate_w / 2) - 4, origin.y + plate_h - 1)


static func _scale_for(text: String) -> int:
	var compact := text.replace(" ", "")
	if text.contains(">") or compact.length() > 6:
		return 1
	return 2


static func _box(kind: String) -> int:
	if kind == "damage":
		return 38
	if kind == "building":
		return 98
	return 118


func _draw() -> void:
	var host := get_parent()
	if host == null:
		return
	var text := str(host.get("label"))
	if text.is_empty():
		return
	var kind := str(host.get("label_kind"))
	var frame := int(host.get("frame_index"))
	var row := layout(text, kind)
	var scale := int(row["scale"])
	var origin := plate_origin(kind, scale, frame)
	if bool(row["plate"]):
		var plate_w := int(row["plate_w"])
		var plate_h := int(row["plate_h"])
		_draw_plate(plate_for(kind, scale), Rect2(Vector2(origin), Vector2(plate_w, plate_h)))
		_draw_icon(kind, scale, origin)
		if kind == "damage" and frame == 0:
			_draw_star(Vector2i(origin.x + plate_w - 3, origin.y + 2), STAR_WHITE, SPARK_WHITE)
			_draw_star(Vector2i(origin.x + plate_w + 2, origin.y + plate_h - 3), STAR_LAVA, SPARK_LAVA)
		var caret := caret_pos(origin, plate_w, plate_h)
		draw_texture(CARET, Vector2(caret))
	draw_string(font_for(kind, frame), text_baseline(origin, scale), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11 * scale, Color.WHITE)


func _draw_icon(kind: String, scale: int, origin: Vector2i) -> void:
	var sheet := strip_for(kind, 2)
	var src := Rect2(12, 4, 24, 24) if kind == "damage" else Rect2(8, 4, 24, 24)
	var icon := 24 if scale == 2 else 12
	draw_texture_rect_region(sheet, Rect2(origin.x + 4, origin.y + 4, icon, icon), src)


func _draw_plate(tex: Texture2D, dest: Rect2) -> void:
	var margin := 4
	var tw := tex.get_width()
	var th := tex.get_height()
	var dx: Array[float] = [dest.position.x, dest.position.x + margin, dest.end.x - margin, dest.end.x]
	var dy: Array[float] = [dest.position.y, dest.position.y + margin, dest.end.y - margin, dest.end.y]
	var sx: Array[int] = [0, margin, tw - margin, tw]
	var sy: Array[int] = [0, margin, th - margin, th]
	for row in 3:
		for col in 3:
			var src := Rect2(sx[col], sy[row], sx[col + 1] - sx[col], sy[row + 1] - sy[row])
			var dst := Rect2(dx[col], dy[row], dx[col + 1] - dx[col], dy[row + 1] - dy[row])
			draw_texture_rect_region(tex, dst, src)


func _draw_star(anchor: Vector2i, pixels: Array[Vector2i], color: Color) -> void:
	for off in pixels:
		draw_rect(Rect2(Vector2(anchor + off), Vector2.ONE), color, true)
