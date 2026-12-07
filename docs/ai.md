# Simple rival AI

Ticket 16. Both non-human players play a normal turn after the human ends theirs. Win and loss are unchanged: conquest, human elimination, or the turn-50 ranking. Last-one-standing is a follow-up.

`scripts/core/rival_ai.gd` (`RivalAI`) is pure `RefCounted`. It only calls `GameSetup`. `GameSetup.play_rivals` runs it for each living non-human player, in index order, and stops if a result is set. The view calls that, then the existing `end_turn()`, from `_finish_end_turn`. Input is locked for that stretch. Headless play is the same instant path. There is no per-unit camera delay.

`ai.enabled` false makes `play_rivals` return immediately. Direct `end_turn()` from a unit test does not play rivals, so older tests stay idle.

## Turn order (D1)

Rivals spend the AP they already have. Then one global `end_turn()` resolves every city, pays snapshotted mana, heals cities and idle units, applies volcanic damage, ticks spell and ability cooldowns for every player, and either ends the match or increments the turn and refills AP. A cooldown of C cast on turn N is ready on turn N+C. Per-player clocks are a follow-up.

Inside one player: units (snapshot of ids, sorted), then one production item for each empty queue, including a city founded this turn, then at most one spell. A unit gets at most `ai.max_unit_steps` actions (8). A non-positive score fortifies, or skips when fortify is refused. A sprinted scout with leftover AP and nowhere to walk stops; End Turn clears `movement_only`. That is the same Skip refusal as the human. Fortify still lasts until the unit moves, and End Turn refills AP without clearing that order. The rival's next turn looks at the unit again anyway. AP is what ends its turn, so a unit that fortified last turn can walk or fight once its AP is back.

## Scores (D2, D3)

One ply. No search and no diplomacy. A later candidate replaces the current one only when its score is strictly higher, so ties keep the earlier unit, the earlier ability, and the earlier axial `(q, r)`. The policy does not call `randf`. Personality is a multiplier on six of these weights, in the next section. It does not add a second scorer.

An attack reads `ability_preview`: damage times `ai.weight_damage` for a unit, `ai.weight_city_damage` for a city, plus `ai.weight_kill` when the hit would remove the target, minus counter times `ai.weight_counter`, plus `ai.weight_open_push` when a push hex is open. With the shipped weights a full warrior-versus-warrior Strike is negative and Shield Bash is positive, so the bash is chosen. A healthy city is negative for Strike and positive for a shot that takes no counter.

A move scores `ai.weight_closer` times the hexes gained toward a tactical target, or `ai.weight_capture` when the step captures. Volcanic ground subtracts `ai.weight_volcanic`. Sprint scores only when the bonus reach is strictly closer than the current reach and that tile is not already reachable. Founding scores `ai.weight_found`. A negative one-ply score is still rejected. The strategic step bonus below is added only after that check, so it cannot rescue a negative step.

`RivalAI._goal` is that per-unit tactical target, recomputed on every action. It is not the lasting strategic goal. In order: a legal found tile for a settler, searched within `ai.found_radius` (5); the nearest seen enemy combatant (closer, then lower HP, then cell); a 0 HP enemy city for a unit that can capture; any known enemy city; an unrevealed tile inside `ai.explore_radius` (4) when fog is on. The found radius and the explore radius are different keys. Unseen tiles at the same distance prefer the compass direction from that player's nearest city toward the middle of the map, then the earlier axial cell. A unit with no city uses a fixed direction from its id. That heading stays put after the unit passes the middle, so it does not turn around. The old axial-only tie sent every warrior west until it fortified on the map edge.

## Personalities (ticket 34)

Each rival reads a named profile from `ai.rival_profiles`. The human has none. The shared `ai` weight table stays the base. A profile does not replace it. `GameConfig.ai_effective(player, key)` is the only lookup. For a score weight it is `roundi(base * multiplier)`. For `military_target` it is `maxi(1, roundi(base * multiplier))`. The other `ai` keys stay shared. Ties, fog, and the one-ply search are unchanged. The policy still does not call `randf`.

The six multiplied keys are `weight_found`, `weight_capture`, `weight_improve`, `weight_worsen`, `weight_explore`, and `military_target`. `RivalAI` reads found, capture, improve, worsen, and the military target through that helper. `weight_explore` is multiplied the same way and checked by the loader. The scorer still does not add it to a move: explore stays the nearest unrevealed tile inside `ai.explore_radius`, with the heading tie-break from ticket 16.

Shipped names are `balanced` (every multiplier 1.0), `aggressive`, `settler`, and `mage`. The 0.5 / 1 / 2 table is in `docs/agreed_defaults.md` item 24. It is a build assumption so the profiles are distinguishable, not a balance pass. With the base military target of 3, those multipliers round to 3, 6, 2, and 3. Player 1 is `aggressive`. Player 2 is `settler`. `balanced` and `mage` are in the file for tests and for a later assignment.

The top bar score for a rival is `Rival N (profile) score`, from `GameSetup.score_line`. The human stays `You N`. The game log `start` player object includes `profile`, an empty string for the human. There is no diplomacy panel and no mid-match profile change. The score bar does not show the strategic goal.

## Strategic goals (ticket 35)

Each rival holds one strategic goal on `PlayerState.goal`: a type, a target cell, a target id, and how many plays it has been held. `RivalAI.play` selects it once, before units act. There is no second scorer, no unit assignment, and no search planner. Production, spells, founding rules, fog rules, and the six action-weight multipliers are unchanged. An Expand goal does not force a settler into the queue.

The five types are `expand`, `attack_city`, `hunt_army`, `defend`, and `explore`. A goal is scored only when it has a legal target. The base comes from `ai.goal_score_*`. The rival's ticket 34 multiplier is applied with the same `roundi(base * multiplier)` as a score weight. A soaked human has no profile, so the multiplier is 1.0. The mapping is Expand × `weight_found`, Attack City × `weight_capture`, Hunt Army × `military_target` (the profile multiplier, not the rounded army size), Defend × 1.0, Explore × `weight_explore`. `weight_improve` and `weight_worsen` stay spell weights.

Targets use only what that rival has seen, through the same `_knows` and `_sees_unit` helpers as ticket 16. If `fog.ai_obeys_fog` is false, those helpers open the map and Explore is not offered.

- **Expand.** With a living settler, the target is the existing found search from the earliest settler id, inside `ai.found_radius`, on a tile the rival knows. With no settler and at least one city, it is the legal known site nearest an own city, then the earlier axial cell. With neither, it is the earliest axial legal known site. It is done when that rival founds a city while Expand is current. The site becoming illegal is gone. No settler who can path to it is unreachable.
- **Attack City.** The nearest known enemy city, the human included, with no extra bias. Distance is measured from the nearest own city center, or from the nearest living unit when the rival has no city. Ties: lower current city HP, then earlier axial `(q, r)`. Two own cities at the same distance share that distance. Done when the city is ours or its owner is eliminated. Missing or no longer known is gone.
- **Hunt Army.** The nearest currently visible enemy combatant (`combatant` true, not a settler). Distance is from the nearest own combat unit, then any living unit. Ties: closer, then lower HP, then cell. The stored identity is the unit id, so the army moving does not count as gone. The cell refreshes while the goal is held. Gone, dead, captured, not a combatant, or no longer visible is done.
- **Defend.** An own city is threatened when a visible enemy combat unit is within `ai.goal_defend_threat_radius` (3) of its center. A unit in fog does not threaten it. This radius is not `ai.settle_threat` (2), and that key is unchanged. If several cities are threatened, the target is the one whose nearest visible threat is closest, then the earlier axial city. Done when no own city is still threatened. If the stored city is calm or gone and another own city is still threatened, Defend stays and retargets. That is not an early switch.
- **Explore.** The closest unrevealed tile inside `ai.explore_radius`, using the ticket 16 heading tie-break, among living settlers and combat units. It is valid only while fog is obeyed and at least one such tile exists. Done when the chosen tile is revealed, or when no unrevealed explore target remains. The next play then scores again.

Unreachable is a drop, not an invalid goal. A goal stays in the score table when no relevant unit can path to a completion tile on known passable land. The search is a breadth-first walk in `RivalAI`. It does not path through unrevealed tiles, except that the explore tile itself may be the one unrevealed step. Expand needs a settler on the found tile. Hunt needs a combat unit on a tile in that unit's damage-ability range, not on the enemy's own tile. Attack City and Defend need a combat unit on the city tile or in that range. Units do not block the walk. An enemy city is not a through-tile. Standing on a completion tile already counts.

Selection, once per `play()`:

1. No current goal: pick the highest score. `turns_held` starts at 0. The log reason is `picked`.
2. A goal that is still current increments `turns_held` before the decision.
3. If the stored target is gone, unreachable, or done, log that drop, clear the goal, and pick again on the same play (`picked`). Defend's retarget case is not a drop.
4. If an own city is threatened and the current goal is not Defend, log `early_switch_threat` for the old goal, assign Defend at `turns_held` 0, and log `picked`. That switch happens even when the Defend target is unreachable.
5. While `turns_held` is under `ai.goal_min_turns`, or the highest score is the current type, refresh that type's target and log `held`. A newly picked goal is first allowed to change for score at the start of the play three calls later, after three complete plays.
6. Otherwise the highest score replaces it. The log is one `picked` line. There is no drop reason for a score change.

Ties on the final score keep the current goal when it is one of the ties. Otherwise the order is Defend, Attack City, Hunt Army, Expand, Explore. That order does not override a higher score.

Followers add `ai.goal_step_bonus` (12) times the hexes gained toward the strategic target, on a move and on Sprint. It does not replace `ai.weight_closer`. Attacks and founds do not get it. Settlers follow Expand and Explore. Combat units (scout, warrior, archer) follow Attack City, Hunt Army, Defend, and Explore. A warrior during Expand, and a settler during a military goal, keep the old one-ply score.

Sprint's one-ply term is still `ai.weight_sprint` plus `ai.weight_closer` times only the extra hexes past the current reach. The step bonus uses that same extra, not the full closing distance, and only when the one-ply term is not negative. With the shipped closer 16, sprint 24, and step 12, a scout who can walk the whole way toward the same target scores the walk higher than Sprint (28×3 against 24+28×2). Tests that still need to prove Sprint set `ai.goal_step_bonus` to 0. The shipped bonus is not retuned for that.

The game log writes one structured `goal` event per pick, hold, drop, or early switch. A drop or early switch that picks a replacement on the same evaluation writes both lines. There is no goal caption on the HUD. The field list is in `docs/game_log.md`. The bases, the bonus, the minimum turns, the defend radius, the tie order, and the off-by-one are build assumptions in `docs/agreed_defaults.md` item 25.

## Fog (D4)

`fog.ai_obeys_fog` true, the shipped value, limits units, cities, and spell targets to what that player can see or has already revealed. The AI may walk toward unrevealed tiles inside the explore radius. False lets goals use the whole map. Attacks and casts still go through core, so an unseen unit and an unrevealed spell target are still rejected.

## Hazards (D5)

Water is never entered or founded on. A volcanic step or a volcanic founding is refused when that End Turn's hit would kill the unit. A step sets `acted`, so it is not healed first. Settlers have no HP and are always refused. Staying on volcanic ground to attack is allowed. Carve River is refused when any affected tile holds a friendly unit or the caster's city, including a tile core would skip. Ignite is refused when a changed tile holds a friendly the hit would kill, counting idle healing when the unit has not acted. The land check uses the real tile, including under fog.

## Production and spells (D6)

An empty queue gets one item. While combat units plus queued combat items are under that player's effective `military_target`, the next missing combatant is warrior, then archer, then scout, then another warrior. The base `ai.military_target` is still 3. A profile multiplies it, then `maxi(1, roundi(...))` is the number the queue uses. That order is the fill policy. The candidates are the unit table's combatants, so a type that is not a combatant is skipped and a new combatant is added at the end. A settler is queued only when the player has exactly one city, no settler walking or queued, and that city's population is at least `units.settler.min_city_size`. Otherwise a Granary, a Lumber Mill when a border plot has an adjacent forest, or a Mana Well, in that placement order. Those ids come from `CityRules.BUILDING_IDS`. Buildings go through `placement_tiles` and `enqueue` with that cell.

Spells run in config order. Line spells try all six directions. The best score has to beat `ai.min_spell_score` and every earlier candidate. A result land in `ai.improve_lands` (forest, hills, plains) is an improvement. A result land in `ai.worsen_lands` (water, volcanic) is a worsening. Improving own land, or unowned land within `city.border_max_radius + 1` of an own city, adds that player's effective `weight_improve`. The same change on a rival subtracts it. Worsening a rival's land adds the effective `weight_worsen`. Worsening own land subtracts it. The extra hex past `city.border_max_radius` is that rule, not its own key. `RivalAI._cast` repeats that search up to `GameSetup.max_casts`. It stops early when it is out of mana, when no candidate clears `ai.min_spell_score`, or when the cap is reached. A spell on cooldown is not chosen again in the same turn.

## Presentation (D7) and tunables (D8)

The live game and the tests apply every rival action immediately, refresh once, then run the existing start-of-turn unit pick. There is no extra pan and no 0.4s wait per rival unit.

Every number is a key under `ai` in `config/game_config.json`, including `ai.max_unit_steps`, `ai.found_radius`, `ai.improve_lands`, and `ai.worsen_lands`. A missing key fails the load. Shipped `ai.enabled` is true. The map of keys versus numbers that stay in code is `docs/config.md`.

## Soaks (D9)

`tests/soak_games.gd` still plays the five seeds and prints `SOAK OK`. Rivals act on the score seeds. Seed 12345 still reaches the turn limit. Seed 12073 now ends Eliminated on turn 25, because the aggressive rival holds Attack City and takes the scripted human's city. The soak's turn-limit check is one game, not two. Smoke lets them act on the opening turns, then sets `ai.enabled` false before the scripted heal and volcanic measurements so those HP numbers stay the human's. A restart loads the file again and the AI is back on. The conquest seed captures both rival settlers before their turn. The second capture refills the hunter's AP; that refill is only the fixture, because a capture spends AP and a living rival would walk away. Starting units are not placed on volcanic ground, so the soak does not paint those tiles.

`tests/soak_ai.gd` plays seed 16016 with `RivalAI` for every player, including the human, for 20 turns or until a result. It prints `AI SOAK OK`.

Behavior tests in `tests/run_tests.gd` cover founding, a volcanic walk, a too-close settler, a warrior enqueue, a single settler queue (that case pins `balanced`, so the shared military target of 3 still applies), a damage ability, cooldown, closing in, a blocked Shield Bash, Volley on a city, Sprint, one improving cast, a refused suicidal spell, fog, water, a lethal volcano, fortify when nothing is useful, a fortified unit that still acts after AP refills, explore that heads toward the middle instead of the west edge, a human elimination that stops the later rival, `ai.enabled` false, a logged cast, the same four rounds from seed 12345 twice, effective weights for the four profiles, and the same mage rounds twice. `tests/personality_compare.gd` plays seed 16016 for 40 turns with both rivals on `aggressive`, then `settler`, then `mage`, and prints `PERSONALITY OK`. The human founds once in that script and then does not act. It requires the settler run to found more cities, the aggressive run to field more military and take more captures, and the mage run to cast more improve spells than either. With the goal layer, that seed's counts are aggressive founded 2, military 6, captures 1, improve 33; settler founded 4, military 4, captures 0, improve 45; mage founded 4, military 5, captures 0, improve 51. The required directions still hold, so the assertions were not changed. The settler run still removes more units (kills 15 against aggressive 10), and no profile casts a worsen spell, because a radius of own land still outscores a worsen tile under `ai.min_spell_score`. Those two stay printed misses. The multipliers stay as shipped.

`tests/goal_compare.gd` plays that same seed for 40 turns, once per profile, and counts `picked` and `held` goal events for both rivals. Settler Expand is 80 and aggressive Expand is 28. Aggressive Attack City plus Hunt Army is 19 (13 and 6) and settler is 0. Both required directions hold. Mage is Expand 49 and Defend 31, with no Attack City or Hunt Army, and is not a required direction. Explore is 0 for every profile: once a site or a city exists, the other bases outscore it. That is the shipped D6 table, not a retune. On the aggressive run the first rival is eliminated after turn 22, so that profile logs 62 picked or held lines. Settler and mage both survive all 40 turns and log 80. It prints `GOAL OK`. The bases in `ai.goal_score_*` are not retuned from that table.

`tests/ai_end_turn.gd` starts from the main menu on the default config, with a rolled seed and no painted map. It ends turns through `%EndTurnButton` and through Enter, including the second "End anyway" press, and requires a rival unit to change cells within 8 turns. It also requires every drawn unit sprite to sit on that unit's cell, and a hidden unit to have no sprite. CI runs it as "Run AI end turn".
