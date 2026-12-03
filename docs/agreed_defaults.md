# Agreed engineering defaults

Source: approved by Design Scribe and Bryan, 2026-10-17. There is no separate Notion page for this list.

Notion is the source of truth for the prototype brief and the design doc. This file is the approved engineering decision record. If the brief and the design doc disagree, the design doc wins. These defaults are prototype rules, and every one of them is a value or a flag in `config/game_config.json`. There is one file and no silent default. A number that stays in code on purpose is listed in `docs/config.md`, not copied here as a second default.

1. Buildings (Granary, Mana Well, Lumber Mill) are placed on a player-chosen tile inside the city's borders. One building per tile; not on the city center. Lumber Mill counts forests adjacent to its own tile. Turning that tile to water destroys the building. Flag: `buildings.buildings_on_worked_tiles`.
2. Combat strength: one strength per unit (scout 5, warrior 20); archer 25 when shooting, 12 when defending; city 15. Counter-damage uses the defender's strength vs the attacker's. HP doesn't reduce strength. Hills multiply the defender's strength by 1.25.
3. One unit per tile, civilian or military. Flag: `units.one_unit_per_tile`. An enemy military unit moving onto a lone settler captures it and it becomes the captor's settler.
4. City capture: archers can reduce cities to 0 HP. A melee unit then moves in to capture. The city keeps its buildings and borders, loses 1 population (minimum 1), and resets to 50% HP. (configurable) Per unit, `can_capture` is true for the warrior and false for the scout, the archer, and the settler.
5. Line spells: the line starts at the target tile and runs 3 more tiles in the chosen hex direction (direction from the target toward the cursor). Only the target must be in range. Off-map tiles are dropped.
6. Fog: units see 2 tiles; cities see 2 tiles beyond their border. Spells can only target revealed tiles (flag: `spells.spells_require_revealed_target`). Revealed means not unrevealed: a tile the caster can see now, or one they have already explored. The AI obeys the same fog rules. Each player has their own unrevealed / revealed / visible state in core. The view draws the human's fog.
7. Movement: entering a tile that costs more than the remaining AP is allowed if AP > 0; it ends the move. The config flag stays `movement.allow_enter_over_budget_if_mp_left`. The pool is `units.<type>.ap` (scout 3, every other unit 2).
8. Food shortfall drains the growth bar; at 0 the city loses 1 pop (min 1). The settler's 1-pop cost is taken when it is finished; the city must be size 2+.
9. A new unit spawns on the city center; if any unit is already there, it goes to the nearest free tile inside the borders.
10. Volcanic damage (flat 10) at the end of the owner's turn and can kill. Units heal +10 anywhere if they didn't move or fight. A city heals if it wasn't attacked since its owner's last turn.
11. Mana per turn = 2 + floor(pop/2) (+2 with Mana Well). Spell cooldowns count the caster's own turns. The per-turn cap is `spells.max_casts_base` 1, `spells.max_casts_cities_per_step` 3, and `spells.max_casts_limit` 2: `min(2, 1 + floor(cities / 3))`, flat base when the step is 0. `spells.casts_per_turn` is not a key. Rivals act before the shared End Turn, and that End Turn is still the tick for every player: a cooldown of 2 cast on turn N is castable again on turn N+2. A per-player clock is a follow-up. See `docs/spells.md` and `docs/ai.md`.
12. Ties: more tiles, then more cities, then the human loses.
13. Spells never change tile ownership (flag: `spells.spells_change_tile_ownership`). Borders can claim water. Already-owned tiles can't be claimed.
14. Unit orders include Skip and Fortify (Fortify = +25% defense while not moving), so the End Turn warning about units with no orders is satisfiable. Skip needs no AP and sets AP to 0. Fortify and Found need at least 1 AP and then set AP to 0. Neither Skip nor Fortify sets `acted`, so idle healing is unchanged.
15. Abilities live in the top-level `abilities` table. Each unit lists ids in `units.<type>.abilities`. Strike (warrior, scout; melee, range 1), Shield Bash (warrior only), Shoot (archer; ranged, range 2), Volley (archer; radius 1), and Sprint (scout; move) ship. The settler list is empty. A damage ability requires its `ap_cost` (1) and then sets AP to 0. `effect` may be `damage`, `status`, `move`, or `terraform`. Status and terraform parse and return `Not available yet` without changing the board. A move ability adds `ap_bonus` and can set `movement_only`. The ability bar lists those abilities, then Skip, Fortify, and Found. The three orders stay orders: they end the turn, Fortify and Found need at least 1 AP, and Skip needs none. Right-click moves, including a capture, and does not attack. Attacks and other abilities come from the bar. `ability_area` is `single` or `radius`. `target` may be `enemy`, `tile`, or `self`. Sprint's movement-only gate stays in the ability gate and the order reasons.

16. Shield Bash (ticket 27). These are the spec gaps that were built:
    - D1. A damage ability requires `deals_counter` and `push_distance`. Strike is `true` / `0`, Shoot is `false` / `0`, Shield Bash is `false` / `1`. `deals_counter` is the no-counter flag. `push_distance` 0 means no push. There is no `shield_bash` name check in core. A missing key fails the load.
    - D2. "Directly away" is the one of the six axial steps that continues from the warrior through the target. Range 1 makes that step unique.
    - D3. A city takes the damage and never moves. A unit the hit removes is not pushed. A settler or a 0 HP city on the destination blocks the push. A push never captures.
    - D4. Blocked means occupied, not passable (water or `move_cost` below 0), off the map, or a city center. A building does not block. Forest, hills, volcanic, and plains do not block. Fog on the destination does not block.
    - D5. The combat line is `Damage N   Counter 0   Push` when the destination is open, and `Damage N   Counter 0   No push` when it is blocked or the target is a city. An open destination uses the place tint. A blocked destination uses the invalid tint.
    - D6. The bar's existing cooldown line is the only clock. After Shield Bash it reads `Cooldown 2`, then `Cooldown 1`, then ready.

17. Volley (ticket 28). These are the spec gaps that were built:
    - D1. `area` may be `radius`. Integer `radius` is required only then (Volley: 1). Single abilities omit it. Missing `abilities.volley.radius` fails the load. Core branches on `area`, not on the ability id.
    - D2. Volley aims at a tile, so `target` is `tile`. Shoot stays `enemy`.
    - D3. Range is hex distance 1 through `abilities.volley.range` (2) to the aimed cell. The archer's own tile is not a legal center. Tiles in the disk may fall outside that range. The center must be currently visible.
    - D4. A center with no hittable enemy unit or enemy city is illegal. Volley cannot be spent on empty ground or friendlies alone. A visible enemy city in the disk is a hit.
    - D5. The combat line is `Damage N   Counter 0` for one hit and `Damage N, N   Counter 0` for several, including an enemy city's damage. Skipped tiles use the skipped tint.
    - D6. The bar's existing cooldown line is the only clock. After Volley it reads `Cooldown 3`, then `Cooldown 2`, then `Cooldown 1`, then ready.

Bryan decided that Volley damages enemy cities in its radius. The damage is the same half-of-Shoot formula, counter 0, and the city does not move. Friendly units and friendly cities stay skipped. That decision lives in `_radius_hits`.

18. Sprint (ticket 29). These are the spec gaps that were built:
    - D1. A move ability requires `ap_bonus` (int) and `movement_only` (bool). Sprint is 2 and true. Damage abilities omit both keys. Missing either key fails the load. Core branches on `effect` and those fields, not on the ability id.
    - D2. `target` `self` is the caster's tile. Sprint is `self`, range 0, area `single`. The button arms it. The preview is `reachable_tiles` at AP plus `ap_bonus`, in the move tint, and AP is unchanged until confirm. Confirm is the scout's tile or the button again. Another tile keeps targeting and does not move. Right-click or Esc cancels.
    - D3. `ap_cost` is only the gate. It is not deducted. On use, AP becomes AP plus `ap_bonus`, with no cap. End Turn discards the bonus and refills to `units.scout.ap`.
    - D4. A capture of a lone settler is a move, so it still works after Sprint. Attacking is an ability and is refused. Scout `can_capture` stays false.
    - D5. Skip, Fortify, and Found stay refused after Sprint. The shared reason is `Can only move`. The player spends leftover AP by moving, or ends it with End Turn. There is no Done control, and Skip is not an exception.
    - D6. Sprint sets `acted`, so the scout does not idle-heal. The bar's existing cooldown line is the only clock. After Sprint it reads `Cooldown 3`, then `Cooldown 2`, then `Cooldown 1`, then ready.

19. Auto-finish (ticket 31). These are the spec gaps that were built. The Notion acceptance text was still draft; this is the working rule:
    - D1. A unit is done exactly when `ap == 0`. `GameSetup.unit_turn_done` is that check. There is no second flag and no extra "cannot use an ability" test. A Fortify order with AP refilled on the next turn is not done.
    - D2. Replaced by ticket 32. Finishing the selected unit jumps to the next unit that still needs orders and centers the camera.
    - D3. A movement-only scout with AP left is not done and is not dimmed. It becomes done when a later move spends the last AP, including an over-budget step that arrives at 0. `movement_only` stays until End Turn.
    - D4. The mark is the sprite's `self_modulate` alpha 0.55, so the HP bar stays fully opaque, plus `Order Done` on the selection summary when the order is none. Skip still reads Skip and Fortify still reads Fortify. No new art. The done mark does not assign Skip, so heal and Fortify stay as they are.
    - D5. A done unit can be selected again. Its bar stays grey (`Needs at least 1 AP`, or `Can only move` when Sprint left it movement-only at 0 AP). Right-click does not move it. Clicking it does not advance the queue.

20. Orders queue (ticket 32). Bryan decided (a) finishing a unit auto-advances, and (b) Enter jumps to the next unit that still needs orders before it ends the turn. The Notion acceptance was still draft. One override of the ticket's D5: the two-press End anyway confirm stays, so a Sprinted scout that cannot spend its leftover AP can still end the turn.
    - D1. A unit needs orders exactly when `ap > 0` and `order` is empty. Skip and Fortify leave the list this turn. There is no sentry order. Fortify persists after End Turn with AP refilled, so that unit stays out until a move clears Fortify. Skip does not persist.
    - D2. The list is `players[human].units` in array order. Next is the first unit after the current id that needs orders, then it wraps. If only the selected unit needs orders, Next Unit and the first Enter stay on it. If nothing is selected, the first unit is chosen. A removed id continues at the first later id still in the list.
    - D3. Auto-advance waits `camera.auto_advance_delay_sec` (0.4s) after the finishing action, and after a camera pan already playing, then pans to the next unit over `camera.pan_sec` (0.25s) and selects it. The finished unit stays selected during the wait. Zoom stays. Next Unit and the Enter jump pan with that same duration and no wait, and the selection changes immediately. A click, Next Unit, or End Turn during the wait or the pan cancels the pending advance, and End Turn still runs. The start-of-turn pick selects immediately and uses the same pan. They always center, and they do not call `_frame_on_human`. Headless tests use a zero wait and pan unless the test opts in.
    - D4. `%NextUnitButton` is authored beside `%EndTurnButton`. `next_unit` is Period. The label is `Next Unit (.)`. The button is disabled when the list is empty. It never ends the turn.
    - D5. Enter and End Turn first jump to the next unit that needs orders and arm the existing confirm. The button and `%EndTurnWarning` show `N units need orders (Enter)` until that press, then `End anyway (Enter)` and `Units still have AP. End Turn again to continue.` A second press on that same unit, with no state change, ends the turn. When the count is 0, they read `End Turn (Enter)` and one press ends the turn. `units.end_turn_warns_if_unordered` is kept. When it is false, End Turn ends immediately and the count is hidden.
    - D6. After a successful End Turn, select the first unit that needs orders and center the camera. If none do, leave the selection and the camera alone. If the selected unit was removed and nobody needs orders, clear the selection.
    - D7. Auto-advance runs only after the selected unit becomes done or is removed. Clicking a unit that was already done does not advance.
    - D8. No multi-turn move orders. A unit does not keep walking toward a far target on later turns.

21. Idle cities in the orders queue (ticket 33). The Notion ticket left two open defaults unconfirmed. These were build assumptions for the first pass; if Bryan contradicts one later, stop rather than stacking more behavior.
    - D1. Order is units first (existing unit-array order), then idle human cities in `GameSetup.cities` array order (founding order). One combined list that wraps. Next Unit, Enter, auto-advance, and the start-of-turn pick all walk this list. Cities are not interleaved between units.
    - D2. Membership is live from `city.queue.is_empty()` on each call. A city whose queue empties mid-turn (founded this turn, `cancel_queue` emptied it, a capture left the human an empty queue, or a spell dropped the last queued building) joins immediately. A successful `enqueue` removes it immediately. A rejected enqueue does not. Rival cities never join. A city with any queued item, including a stuck one, does not.
    - D3. Auto-advance after a unit finishes can land on an idle city, with the same `camera.auto_advance_delay_sec` pause and `camera.pan_sec` pan. After the player successfully queues an item in an idle city that was in the list, also auto-advance with that same pause and pan. If enqueue is rejected, the city stays selected and stays in the list.
    - D4. The count includes idle cities. The phrase is `1 needs orders (Enter)` / `N need orders (Enter)`. `End anyway (Enter)` stays. If any units still need orders, the confirm warning is `Units still have AP. End Turn again to continue.` If only cities remain, it is `Cities still need production. End Turn again to continue.` A second press on the same landed unit or city, with no state change, ends the turn. Queueing something, a click, or Next Unit clears the confirm.
    - D5. Jumping to a city selects that city, clears the unit selection, pans to its tile, and opens `%CityPanel`. Jumping to a unit clears the city selection. No new config key; reuse the ticket 32 camera keys and `units.end_turn_warns_if_unordered`.

22. Simple rival AI (ticket 16). Both non-human players play a full turn after the human's End Turn succeeds, then the existing global clock runs once. The policy is `scripts/core/rival_ai.gd`. The numbers are the top-level `ai` object. The decisions are in `docs/ai.md`:
    - D1. Rivals act on the AP they already have, in index order. Cities, mana, healing, volcanic damage, and cooldowns stay on the one shared `end_turn()`.
    - D2. One-ply scores. No search, personality, or diplomacy. Ties keep the earlier unit id, ability id, and axial `(q, r)`.
    - D3. The same seed and state produce the same actions. The policy does not call `randf`.
    - D4. `fog.ai_obeys_fog` true (shipped) limits the AI to what that player can see or has revealed. False opens the map for goals. Combat and spells still go through core.
    - D5. No water. No volcanic step or founding when that hit would kill this End Turn. No Carve River through a friendly unit or own city center. No Ignite that would kill a friendly. Attacking from a volcanic tile already occupied is allowed.
    - D6. An empty queue gets one item. Army target is `ai.military_target` (3): warrior, then archer, then scout. One settler only when the player has exactly one city, none walking or queued, and that city is large enough. Otherwise a legal building or another unit.
    - D7. Rival actions are instant. Input locks, the board refreshes once, and the existing start-of-turn pick runs. There is no per-unit delay.
    - D8. Every AI number is an `ai.*` key, including `ai.max_unit_steps` (8), `ai.found_radius` (5), `ai.improve_lands`, and `ai.worsen_lands`. `ai.explore_radius` (4) stays its own key. `ai.enabled` false skips rival turns. The shipped value is true. Combatant and building candidates come from the unit table and `CityRules.BUILDING_IDS`. The fill order and the building placement order are the policy, not a second copy of those stats.
    - D9. The five-game soak stays green. `tests/soak_ai.gd` plays every player, including the human, with `RivalAI` for 20 turns or until a result.

Also: volcanic damage uses the brief's flat value, not the design doc's chance-based proposal.

23. Volcanic starts (ticket 30). Starting settlers and warriors are not placed on volcanic ground. These are the spec gaps that were built:
    - D1. Volcanic was a normal passable start tile. Start placement rejects that land. Volcanic damage, a turn-1 grace, and painting the tile after spawn are not the fix.
    - D2. The unit's own cell is not volcanic. Neighbors may be. Walking onto volcanic ground later, and founding there, stay legal. A settler on that ground is still removed at End Turn.
    - D3. The check is `_place_starts` and `_open_start_cell` only. `_can_spawn_at` and `_spawn_cell` still allow a unit trained at a volcanic city center.
    - D4. No new config key. The land id is `volcanic`. Start quality and the land mix are unchanged.
    - D5. Seeds `1327562250` and `71165890`, plus seeds 1 through 200, keep every player's settler and warrior on passable non-volcanic ground, on the first map.
    - D6. Smoke and the stability soak no longer paint plains under settlers. Tests that set a tile volcanic after spawn still prove the hazard and the elimination.

24. AI personality weights (ticket 34). The ticket and section 9 of the 4X reference are suggestions, not signed-off numbers. These are build assumptions. If Bryan contradicts one, stop.
    - D1. Named multipliers, not a second copy of the weight table. The existing `ai` weights stay the shared base. A profile multiplies only `weight_found`, `weight_capture`, `weight_improve`, `weight_worsen`, `weight_explore`, and `military_target`.
    - D2. `ai.profiles` is an object of profiles, and every profile requires those six multipliers. `ai.rival_profiles` is one name per non-human player, in player-index order. The loader fails on a missing key, a missing name, or the wrong length. `GameConfig.ai_effective` is `roundi(base * multiplier)` for a score weight and `maxi(1, roundi(base * multiplier))` for `military_target`. No silent 1.0.
    - D3. Shipped names are `balanced`, `aggressive`, `settler`, and `mage`. The multipliers are 0.5 / 1 / 2 so a test can tell them apart. They are not a balance pass. `balanced` is 1 on every key. `aggressive` is found 0.5, capture 2, improve 1, worsen 2, explore 0.5, military 2. `settler` is found 2, capture 0.5, improve 1, worsen 0.5, explore 2, military 0.5. `mage` is found 1, capture 1, improve 2, worsen 2, explore 1, military 1. With base `military_target` 3, that rounds to 3 / 6 / 2 / 3.
    - D4. Player 1 (Rival 2) is `aggressive`. Player 2 (Rival 3) is `settler`. `mage` and `balanced` are in the file and are not the default pairing.
    - D5. The game log `start` player object includes `profile` (empty for the human). The score label is `Rival N (profile) score`. No new panel, and the profile does not change mid-match.
    - D6. The same seed and profiles produce the same actions. No `randf`. The one-ply tie-break is unchanged. `weight_explore` is profiled by the helper. The scorer still does not multiply a move by it, which is how ticket 16 left that key.

Decided by Bryan: engine Godot (use 4.7 stable), art is isometric 2D (2D art that reads as 3D), Civ 6-style hex map. Bryan is on macOS and plays a downloadable macOS build each milestone.

Greybox art v0.2 lives in `assets/art/` (source note in that folder's `README.md`). The TileSet face is 128×108 with texture origin `(0, -4)`. The art is already isometric, so the project does not apply a second squash.
