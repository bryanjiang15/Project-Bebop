# Config

One file: `config/game_config.json`. `scripts/core/game_config.gd` is the only loader. `GameConfig.required_paths()` lists every key. `GameConfig.load_file()` push_errors and quits when a key is missing or the type is wrong. There is no second file and no silent default. Restart calls `load_file()` again.

`tests/run_tests.gd` (`_test_config_inventory`) is the inventory. It fails when a required path is missing from the shipped file, when a brief section 5 row or an agreed-default flag in `_config_checklist()` has no path, and when the old rival-AI step, found-radius, and land-list constants come back. A new brief tunable is added to that checklist. The test stays red until the path is a required key.

## Keys

Brief section 5, the Oct 29 ability table in `docs/prototype_brief.md`, the flags in `docs/agreed_defaults.md`, and the `ai` object. Shipped balance numbers are not retuned here.

Ticket 18 moved the last AI search literals into that same object. The behavior is unchanged:

| Key | Shipped value | What it is |
| --- | --- | --- |
| `ai.max_unit_steps` | 8 | Actions one unit may take in its turn |
| `ai.found_radius` | 5 | How far a settler looks for a founding tile |
| `ai.improve_lands` | forest, hills, plains | Lands a spell result treats as an improvement |
| `ai.worsen_lands` | water, volcanic | Lands a spell result treats as a worsening |

`ai.explore_radius` is already 4. It is the explore disk, not the found search.

Ticket 35 adds the strategic-goal numbers. All of them are required. A missing path fails the load the same way as any other key. They are build assumptions, recorded as D1–D11 in `docs/agreed_defaults.md`. The five goal type ids and the log reasons stay in code.

| Key | Shipped value | What it is |
| --- | --- | --- |
| `ai.goal_min_turns` | 3 | Plays a goal must be held before a higher score may replace it |
| `ai.goal_step_bonus` | 12 | Added per hex a following unit closes on the strategic target |
| `ai.goal_defend_threat_radius` | 3 | Visible enemy combat units this close threaten an own city |
| `ai.goal_score_expand` | 45 | Base score for Expand, before the `weight_found` multiplier |
| `ai.goal_score_attack_city` | 40 | Base score for Attack City, before the `weight_capture` multiplier |
| `ai.goal_score_hunt_army` | 35 | Base score for Hunt Army, before the `military_target` multiplier |
| `ai.goal_score_defend` | 80 | Base score for Defend. Personality does not multiply it |
| `ai.goal_score_explore` | 15 | Base score for Explore, before the `weight_explore` multiplier |

`ai.settle_threat` stays 2. Defend does not read it.

Ticket 36 adds the threat-map numbers. All of them are required. `ai.threat_enabled` false skips the map and keeps the ticket 35 scores. The two fill-ins that are not in Bryan's Q1–Q7 answers are D1 and D2 in `docs/agreed_defaults.md`.

| Key | Shipped value | What it is |
| --- | --- | --- |
| `ai.threat_enabled` | true | Build the map, apply it, and write the `threat` log line |
| `ai.threat_danger_pct` | 100 | A tile is lethal when threat is at least this percent of current HP |
| `ai.threat_move_penalty` | 60 | Subtracted from a lethal step before the negative-score check |
| `ai.threat_target_hex_penalty` | 2 | Hexes added per Hunt Army supporter or Attack City guard |
| `ai.focus_wounded_weight` | 40 | Times the target's missing percent, divided by 100, on an attack |
| `ai.focus_tile_bonus` | 24 | Flat bonus for a step that can strike a wounded visible enemy |
| `ai.focus_tile_min_missing_pct` | 30 | Missing percent a target needs before that flat bonus applies |

Ticket 42 adds the attitude numbers. All of them are required. `ai.attitude_enabled` false stores no value, draws no level, and writes no `attitude` line. The scorer still does not read the value. The level names and the tooltip phrases stay in code. D1–D6 in `docs/agreed_defaults.md` are the fill-ins.

| Key | Shipped value | What it is |
| --- | --- | --- |
| `ai.attitude_enabled` | true | Compute, show, and log attitude |
| `ai.attitude_clamp` | 100 | The value is clamped to ± this |
| `ai.attitude_hostile_max` | -40 | Hostile at or below this |
| `ai.attitude_wary_max` | -10 | Wary at or below this, and above Hostile |
| `ai.attitude_friendly_min` | 10 | Friendly at or above this |
| `ai.attitude_targeting_city` | -30 | Goal is Attack City on a human city |
| `ai.attitude_targeting_army` | -20 | Goal is Hunt Army on a human unit |
| `ai.attitude_near_hexes` | 6 | Seen human city within this many hexes of the nearest own city |
| `ai.attitude_near_penalty` | -10 | Added once when that neighbor test passes |
| `ai.attitude_ahead_pct` | 25 | Human score must be at least this percent above the rival |
| `ai.attitude_ahead_penalty` | -10 | Added when the human is that far ahead |
| `ai.attitude_grievance_hit` | 4 | Human hit on a rival unit, including counter-damage |
| `ai.attitude_grievance_kill` | 15 | Added as well when that hit removes the unit. A settler capture adds only this |
| `ai.attitude_grievance_city_hit` | 6 | Human hit on a rival city |
| `ai.attitude_grievance_city_capture` | 40 | Human capture of a rival city |
| `ai.attitude_grievance_cap` | 60 | The counter stops here |
| `ai.attitude_grievance_decay` | 3 | Subtracted after each rival's attitude snapshot, floored at 0 |

The loader rejects the three level cutoffs unless hostile is below wary and wary is below friendly.

## Personalities

Ticket 34. The base `ai` weights stay. `ai.profiles` is an object of named multiplier sets. Every profile requires `weight_found`, `weight_capture`, `weight_improve`, `weight_worsen`, `weight_explore`, and `military_target`, each a number, plus `attitude_base`, an int. `attitude_base` is not a multiplier and `ai_effective` does not read it. `ai.rival_profiles` is one profile name per non-human player, in player-index order. A missing key, a missing multiplier, a missing base, an unknown name, or the wrong length fails the load. There is no silent 1.0. Shipped bases are balanced 0, aggressive -25, settler 15, mage 0.

`GameConfig.ai_effective` applies `roundi(base * multiplier)` for the five score weights and `maxi(1, roundi(base * multiplier))` for `military_target`. The human has no profile and keeps the base. Shipped assignment: player 1 `aggressive`, player 2 `settler`. `balanced` is all 1.0. `mage` is in the file and is not the default pairing. The multiplier table is an assumption, recorded in `docs/agreed_defaults.md`.

Combatant candidates are the unit table where `combatant` is true. The fill order is warrior, then archer, then scout, then any other combatant. Building candidates are `CityRules.BUILDING_IDS`. The placement order is granary, then lumber mill, then mana well. Those two orders are the policy. They are not a second copy of the unit or building stats.

## Difficulty

Ticket 37. A top-level `difficulty` table, not an `ai` weight. `difficulty.default` is a level id. `difficulty.order` is the menu button order; Godot's JSON object key order is not stable, so the levels object is not the source of that order. `difficulty.levels` has one object per level. Each level requires `label`, `rival_extra_units`, and `human_extra_units`. `rival_extra_units` is placed on every non-human player. `human_extra_units` is placed on `players.human_index`. Both lists use the same unit ids as `players.starting_units`. An unknown default, a missing field, an empty label, an unknown unit id, or an `order` that is not exactly the defined levels fails the load. There is no silent level.

| Key | Shipped value | What it is |
| --- | --- | --- |
| `difficulty.default` | normal | Level when the menu has not chosen one |
| `difficulty.order` | easy, normal, hard | Menu button order; must list each level once |
| `difficulty.levels.easy` | human settler, warrior | The human's head start. Rivals get nothing |
| `difficulty.levels.normal` | both lists empty | Today's start |
| `difficulty.levels.hard` | rival settler, warrior | Each rival's head start. The human gets nothing |

The grant sentence is built from those lists. The empty-list and human wording is D1 in `docs/agreed_defaults.md`. It is not its own key.

## Spell cap

`spells.casts_per_turn` is gone. The cap is `GameSetup.max_casts` and nowhere else:

`N = min(max_casts_limit, max_casts_base + floor(cities / max_casts_cities_per_step))`

when `spells.max_casts_cities_per_step` is not 0. A 0 step leaves a flat `spells.max_casts_base` and does not apply the limit. Shipped values are base 1, step 3, limit 2. Cities is the count that player owns right now.

## Event camera

Both keys are required. A missing path fails the load the same way as any other key. `camera.event_focus_pan_sec` and the one-by-one order are D1 and D2 in `docs/agreed_defaults.md`. There is no on/off key.

| Key | Shipped value | What it is |
| --- | --- | --- |
| `camera.event_focus_linger_sec` | 1.5 | Hold on an event after the pan arrives |
| `camera.event_focus_pan_sec` | 0.3 | Pan to each event, and the pan back |

## Not a key

These stay in code:

- Tile size and texture origin, on `assets/art/bebop_tileset.tres` only.
- Reject and reason strings, and the order ids `skip` and `fortify`. `MatchResult.REASON_SCORE` is the string `Turn 50 score`.
- Map-generator hash and noise constants, and the seed mix in `GameSetup`.
- Hex geometry that matches the TileMapLayer, including the stacked-row ratio in `Hex`.
- View-only numbers in `scripts/view/game_view.gd`, `scripts/view/joined_autotile.gd`, `scripts/view/frame_strip.gd`, and `scripts/view/popup_text.gd`: click slop, highlight and land tints, done-alpha 0.55, HP bar geometry, scene preloads, the joined-tile bit order and coordinate hash, the hit-flash / popup lifetimes (flash 0.25s, damage / building 0.55s, terrain / grow-forest VFX 1.0s, `TOWN!` 0.70s, capped by the linger), the strip play motion (10px rise, 14px for town, frames done by 0.55 of life, fade in the last 0.25), the popup lanes (60px above a unit ground point, 78 above a city, 52 above a bare tile, 108px max stack rise), and the popup font sizes (22 at scale 2, 11 at scale 1). `GameSetup.TOWN_POPULATION` (4) is the village-to-town sprite threshold.
- Control layout, which stays in `.tscn` files.
- The "at least 1 AP" gate on Found and Fortify. Each ability already has `abilities.<id>.ap_cost`. There is no second global minimum.
- One hex past `city.border_max_radius` in the AI's "near my city" spell check. That is the rule, not its own key.
- Sentinel distances, the six hex directions, and the production-loop guard.
- The difficulty grant sentence. The unit lists are keys. The empty-list and human wording is D1 in `docs/agreed_defaults.md`.
- Attitude level names (`Hostile`, `Wary`, `Neutral`, `Friendly`) and the tooltip phrases. The cutoffs and the modifier amounts are keys.

## Two volcanic numbers

`land.volcanic.hazard_damage` and `volcanic.damage` are both required. Both ship at 10. End-of-turn damage reads `volcanic.damage`. The loader does not delete either key and does not copy one onto the other.
