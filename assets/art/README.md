# Project Bebop — arcade pixel art

The in-game pixels are the arcade set (signed off Dec 13, 2026, hills v3). Hex geometry is the greybox v0.2 contract, so the tiles drop into the existing TileSet. Team tint is still `#B8B8B8` through `team_tint.gdshader`.

## Files

| File | Size (px) | What |
|---|---|---|
| `arcade/joined_<terrain>.png`, `_alt1.png`, `_alt2.png` | 1024×928 | Joined terrain sheets. Terrains: plains, forest, hills, water, volcanic. 8×8 cells of 128×116. Variant `n` is column `n % 8`, row `n // 8`. |
| `tile_highlight.png` | 128×116 | Selection ring |
| `unit_settler.png`, `unit_scout.png`, `unit_warrior.png`, `unit_archer.png` | 64×72 | Chibi units, with a matching `*_mask.png` |
| `unit_sheet.png` / `unit_sheet_mask.png` | 256×72 | The four units in one strip |
| `city_village.png`, `city_town.png` | 128×128 | Village below population 4, town at 4 or more. Roofs use the mask. |
| `arcade/popup_damage_blank.png` | 540×46, 6 frames | Damage plate, icon, caret, and shake. No label. |
| `arcade/popup_building_blank.png` | 852×46, 6 frames | Building plate, icon, and caret. No label. |
| `arcade/popup_terrain_blank.png` | 972×46, 6 frames | Short terrain plate. No label. |
| `arcade/popup_terrain_long_blank.png` | 954×34, 6 frames | Long terrain plate, 1x metrics. No label. |
| `arcade/popup_*_plate.png`, `popup_caret.png` | 48×32 (long plate 48×20), caret 9×5 | Stretch plate and caret for a label wider than that strip's text box. |
| `arcade/popup_font.png`, `popup_font*.bmfont` | 441×61 | Popup font. White, building, damage, and terrain bands. The description files are `.bmfont` so Godot's BMFont importer does not claim the atlas. The atlas uses the `keep` importer and `export_presets.cfg` includes `*.bmfont`, so an exported build can read both. |
| `arcade/vfx_grow_forest.png` | 1024×128 | Grow Forest burst, 8 frames of 128×128 |
| `arcade/ui/*.png` | various | UI kit nine-slice panels, buttons, bars, tooltip, AP pips, and the title logo. Margins are on `arcade/ui/arcade_theme.tres`. |
| `arcade/ui/icons/*_{16,24,40,48}.png` | 16–48 | Stat, spell, and area icons. `_disabled` variants for greyed buttons. |
| `arcade/ui/fonts/ui_font_*.png`, `.bmfont` | atlas | UI bitmap fonts, white band only. Read with `FontFile.load_bitmap_font` by `scripts/view/ui_kit.gd`. The PNGs use the `keep` importer so an export ships the raw atlas. |

The view draws the label in `scripts/view/popup_text.gd`. Damage is `-%d` from `hp_lost` (white on frame 0, lava after). Terrain is the resulting land name. A finished building uses its name; the village-to-town popup stays `TOWN!`. There is no upgrade strip in the game.

Frame width of a popup or the burst is the sheet width divided by the frame count. No margin, no separation.

## Godot

TileSet: hexagon, stacked, horizontal offset, `tile_size (128, 108)`, atlas region `(128, 116)`, `texture_origin (0, -4)`. One source per joined sheet (sources 0–14), highlight source 15. Bit order clockwise from E: 0 E, 1 SE, 2 SW, 3 W, 4 NW, 5 NE. Bit = 1 when that neighbor is the same terrain. Off-map and unrevealed count as different. Alternate `posmod(cell.x * 7 + cell.y * 13 + (cell.x * cell.y) % 5, 3)`.

| Sprite | Canvas | Ground point | `centered` offset |
|---|---|---|---|
| unit | 64×72 | (32, 56) | `(0, -20)` |
| city | 128×128 | (64, 74) | `(0, -10)` |

Place the sprite at `map_to_local(cell)`. That point is the ground point. Popups sit above it: 60px for a unit, 78px for a city, 52px for a bare tile (`scripts/view/frame_strip.gd`).

Spell bursts draw under `%HitFx` above units and below popups. Popups use the same layer, above the tile flash.

## Changelog

- **Dec 13, 2026:** greybox pixels replaced by the arcade set. Geometry, TileSet, anchors, and the tint shader are unchanged.
- **Dec 21, 2026:** outlined terrain row replaced by the 15 joined sheets.
