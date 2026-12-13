# Project Bebop — arcade pixel art

The in-game pixels are the arcade set (signed off Dec 13, 2026, hills v3). Hex geometry is the greybox v0.2 contract, so the tiles drop into the existing TileSet. Team tint is still `#B8B8B8` through `team_tint.gdshader`.

## Files

| File | Size (px) | What |
|---|---|---|
| `tile_plains.png`, `tile_forest.png`, `tile_hills.png`, `tile_water.png`, `tile_volcanic.png` | 128×116 | One tile per land type. The game draws the sheet, not these slices. |
| `tile_highlight.png` | 128×116 | Selection ring |
| `tile_sheet.png` | 768×116 | Atlas, 6 columns, no margin. Order: plains, forest, hills, water, volcanic, highlight. The TileSet uses columns 0–4 plus `tile_highlight.png` as the second source. |
| `unit_settler.png`, `unit_scout.png`, `unit_warrior.png`, `unit_archer.png` | 64×72 | Chibi units, with a matching `*_mask.png` |
| `unit_sheet.png` / `unit_sheet_mask.png` | 256×72 | The four units in one strip |
| `city_village.png`, `city_town.png` | 128×128 | Village below population 4, town at 4 or more. Roofs use the mask. |
| `arcade/popup_damage.png` | 6 frames | Damage popup. The baked label is the example `-3`. |
| `arcade/popup_building.png` | 6 frames | Building popup. The baked label is `TOWN!`. |
| `arcade/popup_terrain.png` | 6 frames | Short terrain popup. The baked label is `FOREST`. |
| `arcade/popup_terrain_long.png` | 6 frames | Long terrain popup. The baked label is `PLAINS>FOREST`. |
| `arcade/vfx_grow_forest.png` | 1024×128 | Grow Forest burst, 8 frames of 128×128 |

Frame width of a popup or the burst is the sheet width divided by the frame count. No margin, no separation.

## Godot

TileSet: hexagon, stacked, horizontal offset, `tile_size (128, 108)`, atlas region `(128, 116)`, `texture_origin (0, -4)`.

| Sprite | Canvas | Ground point | `centered` offset |
|---|---|---|---|
| unit | 64×72 | (32, 56) | `(0, -20)` |
| city | 128×128 | (64, 74) | `(0, -10)` |

Place the sprite at `map_to_local(cell)`. That point is the ground point. Popups sit above it: 60px for a unit, 78px for a city, 52px for a bare tile (`scripts/view/frame_strip.gd`).

Spell bursts draw under `%HitFx` above units and below popups. Popups use the same layer, above the tile flash.

## Changelog

- **Dec 13, 2026:** greybox pixels replaced by the arcade set. Geometry, TileSet, anchors, and the tint shader are unchanged.
