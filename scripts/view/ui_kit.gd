class_name UiKit
extends RefCounted

## The arcade UI theme and its bitmap fonts. The fonts are .bmfont files read
## with FontFile.load_bitmap_font, not the BMFont importer, which rewrites the
## atlas import and fails a fresh headless import with a null texture.
## Each font is the white colour band; labels tint it with font_color.

const THEME_PATH := "res://assets/art/arcade/ui/arcade_theme.tres"
const FONT_DIR := "res://assets/art/arcade/ui/fonts/"
## Font id -> [file, native size]. Sizes are the kit's cell heights; the
## glyphs are already at screen size, so they are never scaled.
const FONTS := {
	"body": ["ui_font_5x7_shadow", 16],
	"button": ["ui_font_7x9", 18],
	"header": ["ui_font_7x9_shadow", 20],
	"subtitle": ["ui_font_7x9_outline", 22],
	"big": ["ui_font_7x9_x2", 36],
	"big_title": ["ui_font_7x9_x2_outline", 40],
}
## Theme type -> font id.
const TYPE_FONTS := {
	"Label": "body",
	"TooltipLabel": "body",
	"Button": "button",
	"HeaderLabel": "header",
	"SubtitleLabel": "subtitle",
	"PrimaryButtonLarge": "big",
	"TitleLabel": "big_title",
}

const WHITE := Color(1, 1, 1, 1)
const STEEL := Color("#c8d0d8")
const GREY := Color("#6a6068")
const YELLOW := Color("#f2e86a")
const CYAN := Color("#80e0f8")
const RED := Color("#ff5820")
const GREEN := Color("#80e850")
const TAN := Color("#f0d080")

static var _fonts: Dictionary = {}


## Loads the fonts once and puts them on the shared theme that scene roots
## reference. It is not the project theme: that loads before a fresh import
## has imported the slices. Safe to call from every scene's _ready and tests.
static func install() -> Theme:
	var theme := load(THEME_PATH) as Theme
	if theme == null:
		push_error("UI theme missing: %s" % THEME_PATH)
		return null
	if theme.default_font != null:
		return theme
	theme.default_font = font("body")
	theme.default_font_size = int(FONTS["body"][1])
	for type_name in TYPE_FONTS.keys():
		var id := str(TYPE_FONTS[type_name])
		theme.set_font("font", type_name, font(id))
		theme.set_font_size("font_size", type_name, int(FONTS[id][1]))
	return theme


static func font(id: String) -> FontFile:
	if _fonts.has(id):
		return _fonts[id]
	var entry: Array = FONTS[id]
	var path := "%s%s.bmfont" % [FONT_DIR, str(entry[0])]
	var loaded := FontFile.new()
	if loaded.load_bitmap_font(path) != OK:
		push_error("UI font failed to load: %s" % path)
	loaded.set_allow_system_fallback(false)
	loaded.set_fixed_size_scale_mode(TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY)
	_capital_x(loaded, Vector2i(int(entry[1]), 0))
	# The kit's glyph sets have no middle dot or dash; the 7x9 sets also have
	# no lowercase punctuation. Missing glyphs fall back instead of boxing.
	var fallbacks: Array[Font] = []
	if id != "body":
		fallbacks.append(font("body"))
	fallbacks.append(ThemeDB.fallback_font)
	loaded.fallbacks = fallbacks
	_fonts[id] = loaded
	return loaded


## The 5x7 set draws lowercase x as a small times sign (for "x2"), while every
## other lowercase letter is its capital. HUD text is mixed case, so x is
## pointed at the X glyph too.
static func _capital_x(font_file: FontFile, size: Vector2i) -> void:
	var small := 0x78
	var capital := 0x58
	if not font_file.has_char(small) or not font_file.has_char(capital):
		return
	font_file.set_glyph_advance(0, size.x, small, font_file.get_glyph_advance(0, size.x, capital))
	font_file.set_glyph_offset(0, size, small, font_file.get_glyph_offset(0, size, capital))
	font_file.set_glyph_size(0, size, small, font_file.get_glyph_size(0, size, capital))
	font_file.set_glyph_uv_rect(0, size, small, font_file.get_glyph_uv_rect(0, size, capital))
	font_file.set_glyph_texture_idx(0, size, small, font_file.get_glyph_texture_idx(0, size, capital))


static func icon(name: String, size: int, disabled: bool = false) -> Texture2D:
	var suffix := "_disabled" if disabled else ""
	return load("res://assets/art/arcade/ui/icons/%s_%d%s.png" % [name, size, suffix]) as Texture2D
