class_name Minimap
extends Control

## The human's map at 2x2 image px per cell, odd rows shifted 1 px (odd-r),
## drawn at PX screen px per image px. Fog matches the board: unrevealed is
## the hidden fill, explored-but-not-visible is dimmed. Owned tiles carry the
## owner's colour, solid on the border and blended inside. The white frame is
## the camera view. A left click or drag asks the view to centre there.

signal pan_requested(map_local: Vector2)

const PX := 4
const FRAME_COLOR := Color(0.97, 0.96, 0.91, 1)
const INSIDE_BLEND := 0.35
const LAND_COLORS := {
	"plains": Color("#d8c84a"),
	"forest": Color("#2e8a3a"),
	"hills": Color("#b88a50"),
	"water": Color("#3a78d0"),
	"volcanic": Color("#3a3040"),
}

var _texture: ImageTexture
var _image_size: Vector2i = Vector2i.ZERO
var _origin: Vector2 = Vector2.ZERO
var _step: Vector2 = Vector2.ONE
var _frame: Rect2 = Rect2()


static func image_size(width: int, height: int) -> Vector2i:
	return Vector2i(width * 2 + 1, height * 2)


static func render(setup: GameSetup, config: GameConfig) -> Image:
	var size := image_size(setup.map.width, setup.map.height)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for row in setup.map.height:
		for col in setup.map.width:
			var cell := Vector2i(col, row)
			image.fill_rect(Rect2i(col * 2 + (row & 1), row * 2, 2, 2), cell_color(setup, config, cell))
	return image


static func cell_color(setup: GameSetup, config: GameConfig, cell: Vector2i) -> Color:
	var viewer := config.human_index
	var sight := setup.fog.sight(viewer, cell)
	var hidden := config.fog_hidden_color()
	if sight == FogState.Sight.UNREVEALED:
		return Color(hidden.r, hidden.g, hidden.b, 1.0)
	var color: Color = LAND_COLORS.get(setup.map.land_at(cell), hidden)
	var owner := setup.owner_at(cell)
	if owner >= 0:
		var tint := Color.html(setup.players[owner].color)
		color = tint if _on_border(setup, cell, owner) else color.lerp(tint, INSIDE_BLEND)
	color.a = 1.0
	if sight == FogState.Sight.REVEALED:
		color = color.blend(config.fog_dim_color())
	return color


static func _on_border(setup: GameSetup, cell: Vector2i, owner: int) -> bool:
	var axial := Hex.offset_to_axial(cell)
	for dir in 6:
		var next := Hex.axial_to_offset(Hex.neighbor(axial, dir))
		if not setup.map.in_bounds(next) or setup.owner_at(next) != owner:
			return true
	return false


## `origin` is the map-local centre of cell (0, 0); `step` is one column and
## one row in map-local px.
func show_map(setup: GameSetup, config: GameConfig, origin: Vector2, step: Vector2) -> void:
	_origin = origin
	_step = step
	var image := render(setup, config)
	_image_size = image.get_size()
	if _texture == null or _texture.get_size() != Vector2(_image_size):
		_texture = ImageTexture.create_from_image(image)
	else:
		_texture.update(image)
	custom_minimum_size = Vector2(_image_size * PX)
	queue_redraw()


## `view` is the camera's visible rect in map-local px.
func show_view(view: Rect2) -> void:
	var top_left := local_to_screen(view.position)
	var frame := Rect2(top_left, local_to_screen(view.end) - top_left)
	if frame.is_equal_approx(_frame):
		return
	_frame = frame
	queue_redraw()


func local_to_screen(map_local: Vector2) -> Vector2:
	var image := (map_local - _origin) / _step * 2.0 + Vector2.ONE
	return image * PX


func screen_to_local(screen: Vector2) -> Vector2:
	return (screen / PX - Vector2.ONE) / 2.0 * _step + _origin


func _draw() -> void:
	if _texture == null:
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(_image_size * PX))
	draw_texture_rect(_texture, bounds, false)
	var frame := _frame.intersection(bounds)
	if frame.has_area():
		draw_rect(frame, FRAME_COLOR, false, 2.0)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT and press.pressed:
		pan_requested.emit(screen_to_local(press.position))
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		pan_requested.emit(screen_to_local(motion.position))
		accept_event()
