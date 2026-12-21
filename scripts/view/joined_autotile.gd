class_name JoinedAutotile
extends RefCounted

## Script autotile for the joined terrain sheets. Godot terrain peering bits
## are not used. Bit order, sheet layout, and the alternate hash follow
## assets/art/arcade joined README: clockwise from E, variant n at
## (n % 8, n / 8), alt = posmod(x * 7 + y * 13 + (x * y) % 5, 3).

const LANDS: PackedStringArray = ["plains", "forest", "hills", "water", "volcanic"]
const HIGHLIGHT_SOURCE := 15
const SIDES: Array[int] = [
	TileSet.CELL_NEIGHBOR_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_TOP_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_SIDE,
]


static func alternate(cell: Vector2i) -> int:
	return posmod(cell.x * 7 + cell.y * 13 + (cell.x * cell.y) % 5, 3)


static func source_id(land_id: String, alt: int) -> int:
	return LANDS.find(land_id) * 3 + alt


static func atlas_coords(idx: int) -> Vector2i:
	return Vector2i(idx % 8, idx / 8)


static func joined_index(layer: TileMapLayer, cell: Vector2i, terrain_of: Callable) -> int:
	var terrain := str(terrain_of.call(cell))
	var idx := 0
	if terrain.is_empty():
		return idx
	for i in 6:
		var neighbor := layer.get_neighbor_cell(cell, SIDES[i])
		if str(terrain_of.call(neighbor)) == terrain:
			idx |= 1 << i
	return idx
