# Decision: Chapter 1 — five levels played in order, with a route-driven test bot

Date: 2026-12-04

## Context

Nguyen Bui asked for four more levels that get harder, grouped with the existing level into a chapter.
The game had one level (`scenes/main.tscn`) that held its own sky, parallax and HUD, and an e2e bot whose
jump points and moving-platform handling were hard-coded for that level.

## Decision

- **Chapter resource** (`scripts/chapter.gd`, `resources/chapter_1.tres`): a number, a title and the ordered
  level scene paths. Levels ask it for their code ("1-3") and for the next scene.
- **Levels move on by themselves**: `Level` exports `chapter`, `level_title` and `advance_delay`. After the goal
  it shows "Level complete!" and, after `advance_delay` (1.5s), swaps in the next level through the same swap it
  uses for a reset (`_swap_in`), emitting `advanced(next)`. The last level shows "Chapter complete!" and stays.
  A reset during the pause wins: once a level is being replaced it is never replaced twice.
- **Shared scenes**: the sky, moon and parallax village moved to `scenes/backdrop.tscn` (with a `tint` that
  darkens later levels toward night) and the HUD to `scenes/hud.tscn`. Every level instances both.
- **Levels 1-2 to 1-5** live in `scenes/levels/`. Difficulty climbs through more enemies per level (2, 3, 4, 5, 6),
  more of them sharing a platform, and longer chains of moving platforms and lifts. No new mechanics were added.
- **Route-driven bot**: `tests/e2e/routes.gd` holds each level's route (jump points, and moving platforms to
  ride with the floor and x to wait at). `RouteBot` rides any moving platform the same way: wait until it rests
  at its start, jump on steering for its middle, ride until it rests at its far end, then walk off. It now only
  fights enemies standing on its own platform (the same rule enemies use to spot the player).
- `tests/e2e/play_chapter.gd` plays all five levels back to back through the real auto-advance.

## Rationale

- Data in a resource keeps the level order out of code, and a later chapter is just another `.tres`.
- Reusing the reset swap kept one code path for replacing a level; the old level always leaves the tree
  before the fresh one enters, so cameras and HUDs never overlap.
- Instanced shared scenes instead of copies follow the workspace rule of one shared template; Godot scene
  inheritance was rejected because nodes added in an inherited scene are drawn after the base's player.
- A per-level route plus generic reflexes keeps the bot honest (it still has to fight, time rides and smash
  crates) without teaching it full pathfinding.

## Alternatives Considered

- **Level select menu**: more UI than asked for; auto-advance plays the chapter as a sequence.
- **Fully generic bot** (detect pits and platforms itself): far more code, and still needs hints for when to
  drop off versus jump.
- **Carry hearts between levels**: made the e2e run depend on luck in earlier levels; each level starts at full health.

## Consequences

- A new level needs a route in `tests/e2e/routes.gd`; `Routes.for_level` asserts when one is missing.
- Moving platforms must start at their near end (left, or bottom for lifts); a layout test enforces it.
- Enemies must stand at least 100px from the ends of their platform; a layout test enforces it.
- Bot health at the end of each level (3, 3, 3, 2, 1 of 5) is a rough difficulty gauge; a level that kills it
  fails the chapter e2e.

## Related Code

- `scripts/chapter.gd`, `scripts/level.gd`, `scripts/backdrop.gd`
- `resources/chapter_1.tres`, `scenes/main.tscn`, `scenes/levels/*.tscn`, `scenes/backdrop.tscn`, `scenes/hud.tscn`
- `tests/unit/test_chapter.gd`, `tests/integration/test_chapter_progress.gd`, `tests/integration/test_chapter_levels.gd`
- `tests/e2e/routes.gd`, `tests/e2e/route_bot.gd`, `tests/e2e/play_chapter.gd`
