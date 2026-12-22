# Terraforming spells

Engineering record for ticket 11. Design still lives in `design_doc.md` and `prototype_brief.md`. Tunables stay in `config/game_config.json`. The area, range, and reject reasons are `scripts/core/spells.gd` (`SpellRules`). `GameSetup` spends mana, changes land, and ticks cooldowns.

## Mana pool

The pool is the one from ticket 10: `PlayerState.mana`, set at New Game from `players.starting_mana` (10). `CityRules.city_mana` is the only per-city rate. `GameSetup.mana_per_turn` sums it. The city panel shows one city's number. The top bar shows the human pool as `Mana: N (+M/turn)`. The Turn caption and `%TurnLabel` (`N / 50`) are bottom right.

End Turn snapshots every city's mana with `city_yields` before growth, production, and the border claim. After every city has resolved, each player's pool gains the sum of those snapshots. A population gain or a Mana Well finished this turn is paid on the next End Turn. Spells spend that same pool. The spell bar's mana check reads `player.mana` through `GameSetup.spell_block_reason`. There is no second income function.

## The five spells

| Id | Name | Shape | Mana | Range | Cooldown | Land |
| --- | --- | --- | --- | --- | --- | --- |
| `grow_forest` | Grow Forest | radius 1 (7 tiles) | 10 | 3 | 2 | forest |
| `raise_hills` | Raise Hills | radius 1 | 13 | 3 | 3 | hills |
| `carve_river` | Carve River | line of 4 | 17 | 3 | 3 | water |
| `ignite` | Ignite | radius 1 | 23 | 2 | 5 | volcanic |
| `restore_plains` | Restore Plains | radius 1 | 7 | 3 | 2 | plains |

The per-turn cap is `GameSetup.max_casts`. With the shipped keys that is `min(2, 1 + floor(cities / 3))`, where cities is how many that player owns right now. `spells.max_casts_cities_per_step` 0 turns the city term off and leaves a flat `spells.max_casts_base`. A radius uses the spell's `radius`. A line uses the spell's `length` (Carve River is 4, matching `spells.line_length`). Each entry also has a `name`. `spells.casts_per_turn` is not a key.

## Affected tiles

A radius is the target plus every tile within `radius`. Radius 1 is 7 tiles in the open and fewer when the disk leaves the map. A line starts on the target and walks `length - 1` more tiles in one of the six hex directions. Off-map tiles are dropped (`spells.drop_off_map`). There is no cell past the map edge to keep.

The line direction is the sector of the cursor inside the hovered hex. The six sectors are the nearest hex direction, using the same neighbor positions as the TileMap. A cursor on the exact center casts east, so the click is stable. One click casts. The player does not pick a direction in a second step.

Only the target has to be in range when `spells.only_target_must_be_in_range` is true. Range is the hex distance from the target to the nearest tile that player owns. Rival land and unowned land are legal targets. A player who owns nothing is out of range everywhere. Turning the flag off requires every affected tile to be in range too.

## What a cast changes

Every affected tile whose land is different becomes the spell's land. Tiles already of that land stay as they are and are not counted as changed. Two tiles are skipped:

- A city center, when `city.center_never_terraformed` is true. Any city's center, not only the caster's.
- A tile with a unit on it, when the new land is water and `spells.skip_water_if_land_unit_present` is true. Any other land still changes under a unit.

The cast still spends mana, starts the cooldown, and counts against the player's cap for the turn when every tile is skipped or already the right land. Ownership does not change (`spells.spells_change_tile_ownership` is false). A successful cast appends one `cast` line to the game log. A rejected cast does not. See `docs/game_log.md`.

A queued building whose chosen tile becomes water is always removed from the queue, including when `buildings.water_destroys_building` is false. Nothing is refunded: if that item was the head of the queue, the city's stored production is discarded, the same way cancelling the head works. A later item keeps the head's stored production. That flag only removes the finished building. With it on, a tile that actually becomes water loses the finished building on it, and a neighbor stays. With it off, the finished building stays and the tile remains occupied, so the reason is `Tile already has a building`. Either way the tile is water, so `placement_reason` rejects a new building with `Cannot build on water` once the slot is empty. Leaving the queued item in place would stall the queue, because that same reason stops the item from finishing and caps stored production at its cost.

A unit on a skipped water tile keeps its building too, because the land does not change. Forest, hills, volcanic ground, and plains still change under a unit, and the unit is not moved. Volcanic damage is not applied on the cast. It waits for End Turn. See `docs/combat.md`.

Food, production, movement cost, and hills defense read `MapState.land_at` when they are asked. Nothing caches a tile's yield, so a city's food, production, worked-tile choice, and a Lumber Mill's forest count change on the next read. That is true for a rival city as well as the caster's. Ownership is not written.

The view has one refresh after a successful cast, `_refresh_board`. That refresh plays one terrain popup on the target tile (not on every changed tile). The popup reads the resulting land (`FOREST`, `HILLS`, `PLAINS`, `WATER`, or `VOLCANIC`) and lasts 1.0s with the same ease-out rise and fade. Grow Forest also plays one `vfx_grow_forest.png` burst on each tile whose land actually changed (same 1.0s life, no rise). It repaints the land and rebuilds the selected unit's move highlights from `reachable_tiles`. `%CombatPreview` stays empty unless an ability is still targeted. A cast clears ability targeting. The city panel stays on the last human city the player opened, including while a unit is selected, and that same refresh rewrites its food, production, mana, growth surplus, and queue. Build buttons stay disabled until the city itself is selected again, because placement highlights give way to move highlights. There is no rival city panel. Destroying a Mana Well drops `CityRules.city_mana` for that city, and the top bar's per-turn rate updates in this same refresh. Other land changes do not change the mana formula.

## Who can cast

The button is grey, and its tooltip is the first reason that applies:

1. `Not enough mana`
2. `On cooldown`
3. `Already cast this turn` (`SpellRules.REASON_TURN`)

Mana and cooldown still win when they apply. The bar does not show the rules string for the cap. Its tooltip and state line are `Spell limit reached (x/y this turn)`, with x the casts already made and y `max_casts`.

A click on the map checks those, then the target:

4. `Cannot cast off the map`
5. `Out of range`
6. `Tile not revealed`, when `spells.spells_require_revealed_target` is true

Revealed means the caster's fog is not unrevealed. A tile they can see and a tile they have explored both qualify. That is the same split the hover tooltip uses when it shows a land id. An unrevealed tile shows `Tile not revealed` and is not a target. Affected tiles past the target may be unrevealed; the cast still changes them, and they stay unrevealed until something sees them.

An illegal click shows the reason and does not spend mana or leave targeting.

## Cooldowns

Cooldowns count the caster's own turns. Rivals now act before this clock, and the tick is still global: it is not yet one clock per player. It runs after the mana sum, idle healing, and volcanic damage, and before the turn counter increments.

A successful cast stores the spell's `cooldown` as the number of End Turns still to wait. Each End Turn subtracts 1, and 0 means ready. A spell with cooldown 2 cast on turn N is therefore blocked on turn N+1 and castable on turn N+2. `casts_this_turn` clears at the same tick, for every player. The cap itself is not stored: founding, capturing, or losing a city changes it immediately, including mid-turn. Casts already made stay spent when the cap falls. `spells.cooldown_uses_caster_turns` records the cooldown rule.

## Bar and targeting

`%SpellBar` in `scenes/game.tscn` sits in the bottom-left row. `%SpellCount` reads `Spells x/y` (casts this turn / cap) and refreshes after a cast and when the cap changes. `%SpellNotice` shows `Spell limit is now N per turn` for the rest of the turn the human can see that change, then clears. A change while rivals resolve is shown on the following turn. `%SpellButtons` is filled with one instance of `scenes/ui/spell_button.tscn` per spell, in config order. A button shows the 48 px icon, the name, the mana cost, the cooldown while waiting, and the 16 px area glyph (radius or line). A greyed button uses the disabled icon and its tooltip is the reject reason. An armed spell uses the selected frame. Spell buttons do not take keyboard focus, so Enter still ends the turn.

Clicking a spell that can be cast enters targeting. Hovering a tile outlines the affected tiles on the existing highlight sprites, tinted with the new land's color. The white hover cell stays hidden during targeting so it does not sit on top of that outline. A skipped tile is grey. An illegal target is red, and the other tiles keep the land color so the shape stays visible. A tile where the cast would destroy a finished building keeps the new-land color and gets a smaller gold highlight on top of it. The tooltip shows the spell name, the cost, and how many tiles will change. A line tooltip also names the direction. When buildings would be destroyed it adds that count on the same line, for example `4 tiles change east, 1 building destroyed`. The outline is painted by one helper shared with ability targeting. Right-click or Esc leaves targeting and does not move or open the menu. A second Esc opens the menu. Left-click casts when the target is legal. Choosing a spell cancels an armed ability, and choosing an ability cancels the spell. Outside either targeting mode, left-click still selects, right-click moves (including a capture) and does not attack, B still founds a city, and S and F are still the orders.
