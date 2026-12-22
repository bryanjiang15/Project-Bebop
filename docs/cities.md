# City yields, growth, borders, and production

Engineering record for ticket 9. Design still lives in `design_doc.md` and `prototype_brief.md`. Tunables stay in `config/game_config.json`. The rules are `scripts/core/city_rules.gd`, applied by `GameSetup`.

## When a city resolves

End Turn and the Enter key are still one global clock. Living rivals act first, through `RivalAI`, on the AP they already have. Then **every city resolves on that End Turn**, before the turn counter increments and before AP refills. `ai.enabled` false skips the rival turn and leaves this clock as it was. For each city, in id order:

1. Snapshot food, production, and mana from the current population, territory, and buildings.
2. Growth uses that food.
3. Production uses that production. A settler sees the population after growth.
4. The border clock ticks once.

After every city has resolved, each player's mana pool gains the sum of its cities' snapshotted mana. A player with no cities gains 0. Idle units then heal, volcanic damage is applied, spell cooldowns tick once, the turn counter increments, and movement refills. The volcanic rule is in `docs/combat.md`.

A newly finished building changes yields on the next turn and queues one building popup on its tile. The popup reads that building's name (`GRANARY`, `MANA WELL`, or `LUMBER MILL`). It plays for 0.55s with the same snappy rise and fade as the other art popups. It is not drawn on a tile the human has not revealed. The same turn's snapshot was taken before it existed, so a Mana Well completed this turn is paid on the next End Turn. The top bar's per-turn figure reads the live building list, so it shows the new rate as soon as the building exists.

## Yields

The city center always contributes its land yield plus `city.center_food` and `city.center_production`. It is not a citizen-worked tile.

Each population point works one other owned tile. The choice is the best land yield, and only the land yield: building bonuses are added to the city afterward and do not change which tiles are worked. The order is:

1. Higher food + production.
2. Higher food.
3. Nearer the city center.
4. Smaller axial q, then smaller axial r.

Water can be worked. It still cannot hold a unit.

Mana from this city is `CityRules.city_mana`: `city.mana_base + floor(population / city.mana_per_population_divisor)`, plus `buildings.mana_well_mana` for each Mana Well. `city_yields` uses that same function, so the city panel and the pool share one number. The player's per-turn gain is the sum of `city_mana` across that player's cities (`GameSetup.mana_per_turn`). Removing a well from the building list drops the rate. Turning that well's tile to water removes it, and the city panel and the top bar show the new rate in the cast's refresh.

Each player starts with `players.starting_mana` (10), stored on `PlayerState.mana`. Mana is pooled per player. The human's pool is the only one shown. `%ManaLabel` in the top bar of `scenes/game.tscn` reads `Mana: N (+M/turn)`. The turn readout is the Turn caption plus `%TurnLabel` (`N / turn_limit`, for example Turn 12 / 50) in the bottom-right turn panel. The top bar also shows empire food and production per turn, the sums of every city's `city_yields`. No new config keys were added. The keys are `players.starting_mana`, `city.mana_base`, `city.mana_per_population_divisor`, `buildings.mana_well_mana`, and `turn_limit`. Spells spend this same pool. The cast rules are in `docs/spells.md`.

A Granary adds `buildings.granary_food` to the city. A Lumber Mill adds `buildings.lumber_mill_production_per_adjacent_forest` for each of the six neighbors of **its** tile that is forest. The mill's own tile does not count. Two copies of a building on different tiles both apply.

## Growth

Surplus is food minus `city.food_per_population * population`. The threshold is `city.growth_base + city.growth_per_population * population` (shipped `8 + 4 × population`). Surplus is added to the stored bar. Each time the bar reaches the threshold, population increases by 1 and that threshold is subtracted, then the threshold is read again for the new population. Leftover food can cross more than one threshold in the same turn. The map sprite is `city_village` until population reaches 4 (`GameSetup.TOWN_POPULATION`), then `city_town`. Crossing that line queues one popup that reads `TOWN!`. That popup lasts 0.70s (slightly longer than a routine building or terrain cue) with a 14px rise.

When `growth.shortfall_drains_bar` is true, a negative surplus drains the bar. If the bar would go below 0, it becomes 0 and the city loses `growth.starve_population_loss` population, not below `growth.starve_population_min`. That loss happens once per turn. A settler's population cost is separate and is taken when the settler finishes.

## Borders

Founding still claims the disk of `city.border_start_radius`. After that, every `city.border_turns_per_growth` End Turns the city claims **one** tile, up to `city.border_max_radius` from the center. The tile has to share an edge with this city's territory. It is the best land yield under the same order as worked tiles. `borders.can_claim_water` and `borders.can_claim_owned_tiles` still apply, so water can be claimed and an owned tile is not taken.

`city.radius` becomes the distance of the farthest tile this city owns. City vision stays a disk of that radius plus `fog.city_vision_beyond_border`, and it is recomputed after the claim. If nothing legal is left, the panel says the borders are full.

## Production queue

`GameSetup.enqueue` adds a unit or a building. Production stored on the city is spent on the first item. When the stored amount reaches `units.<type>.cost` or `buildings.costs.<id>`, that item finishes and the remainder stays for the next item, including later items in the same turn. An empty queue stores nothing.

A human city with an empty production queue needs orders and joins the same turn queue as units that still have AP (`GameSetup.city_needs_orders`, then `items_needing_orders`). Next Unit, Period, Enter, End Turn, and auto-advance can land on that city, pan to it, and open `%CityPanel`. A successful `enqueue` removes it from the list and auto-advances with the same pause and pan as finishing a unit. A rejected enqueue does not. Rival cities stay out. Details of the combined list and the End anyway copy are in `docs/combat.md` (Orders) and `docs/agreed_defaults.md` item 21.

Cancelling the item in front discards the stored production. Cancelling a later item does not. Moving an item keeps the stored production and applies it to whichever item is now first.

A queued building remembers the tile chosen at enqueue time. If that tile becomes water, the item is dropped and nothing is refunded, even when `buildings.water_destroys_building` is false. That flag only removes a finished building. When the dropped item was the head, stored production is discarded. When it was later in the queue, the head keeps its stored production. The queue row and the construction marker disappear in the same refresh as the cast.

A settler can be queued and can finish only when the population is at least `units.settler.min_city_size`. When `growth.settler_population_taken_when_finished` is true, finishing subtracts `units.settler.population_cost` and the result is not allowed to pass below `growth.starve_population_min`. If the city is too small, or no legal spawn tile exists, the item stays in front and stored production stops at its cost until it can finish. Cities resolve before volcanic damage, so a settler that finishes onto a volcanic city center is removed later in that same End Turn. See `docs/combat.md`.

Units spawn through `GameSetup.spawn_unit`. The tile is the city center when `units.spawn_on_city_center` allows it and the tile is empty. Otherwise, when `units.spawn_nearest_free_if_blocked` is true, the nearest passable tile inside this city's borders is used (distance, then smaller q, then smaller r). Water is not a spawn tile. A tile already holding a unit is not empty.

## Buildings

A building is placed on a tile the player picks. The tile is inside this city's borders, not the city center when `buildings.not_on_city_center` is true, and empty when `buildings.one_per_tile` is true. A queued building reserves its tile the same way. The same building can be built twice on two tiles.

The panel button starts placement. The next left click on a legal tile enqueues it. An illegal tile leaves placement on and shows one of:

- `Cannot build on the city center`
- `Not in city borders`
- `Tile already has a building`
- `Cannot build on water`
- `Cannot build off the map`

`buildings.water_destroys_building` removes the finished building when a spell turns its tile into water. Water is not a legal placement tile after that, so the slot is free and unusable. A building on a neighbor tile is left alone. With the flag off, the finished building stays and the tile remains occupied. A queued building on the new water is dropped either way.

While the building is queued, its tile shows `scenes/view/construction_marker.tscn`: a hollow diamond in the owner's color, a pale cross, and a label `<Kind> (building)`. The diamond is placeholder art. The Asset Artist replaces that scene later through the Producer. Every queued building gets a marker from the moment it is queued, not only the item in front, and a queued unit gets none. The marker appears in the same refresh as the enqueue. It is replaced by `scenes/view/building_marker.tscn` when the building finishes, and it is removed in the same refresh as a cancel, a flood that drops the item, or a capture that clears the queue. Only the human player's own construction is drawn. A rival's queued building never gets a marker, even on a tile the human has already revealed. An unrevealed tile is skipped.

## HP, healing, and capture

Founding sets HP to `city.hp`. The city panel line is `HP current / max`. The map marker draws the same pair under the name, in red at 0. Combat, the capture move, and the heal rule are in `docs/combat.md`.

End Turn heals `city.heal` after mana is paid and before unit healing, unless `city.heals_if_not_attacked` is true and the city was attacked since its owner's last turn. A captured city keeps its buildings and its border tiles, which change owner with it. It loses `city.capture_population_loss` population, not below `city.capture_population_min`, resets HP with `city.capture_hp_fraction`, and drops the queue and the stored production. The food bar and the border clock stay. The panel closes when the city no longer belongs to the human. A player with no cities and no settlers is eliminated; the rule is in `docs/win_loss.md`.

## Panel

`%CityPanel` in `scenes/game.tscn` opens when the human left-clicks their city. It stays open while a unit is selected, and a cast or a capture refreshes its HP, food, production, mana, growth surplus, and queue from core in that same refresh. Build buttons enable only while the city is the selection. Clicking empty ground closes the panel. Food, production, mana, the growth bar, the border line, and the queue are filled from core. The build buttons are instances of `scenes/ui/menu_button.tscn`. Each queue row is an instance of `scenes/ui/queue_row.tscn`. A finished building is an instance of `scenes/view/building_marker.tscn` on `Actors`, drawn once its tile has been explored. A queued building is an instance of `scenes/view/construction_marker.tscn` on that same node, for the human owner only.

A left click still selects a human unit, and a right click still moves it. An attack comes from the ability bar. If the tile has the human's unit and the human's city, the first click selects the unit and the next click selects the city. Enter still ends the turn, and it does nothing while the in-game menu is open. City actions also do nothing while that menu is open.

While a city is selected, gold highlights mark the worked tiles. During building placement, cyan highlights mark the legal tiles.
