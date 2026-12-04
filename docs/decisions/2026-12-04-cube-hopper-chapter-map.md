# Decision: A chapter map for picking levels, with saved, in-order unlocking

Date: 2026-12-04

## Context

Nguyen Bui asked for a menu to select levels and a road map that shows progress through the chapter. Until now
the game booted into level 1-1 and each level loaded the next after its gate. Nguyen Bui chose two rules:
levels unlock in order (saved across sessions), and clearing a level returns to the map instead of loading the
next level directly.

## Decision

- **Chapter map** (`scenes/chapter_map.tscn`, `scripts/chapter_map.gd`) is the main scene. Stops sit along a road
  over the shared village backdrop, one `MapStop` per chapter level, in order. Stops are locked, open or cleared
  (new pixel-art markers in `art/map.pxl`). `MapRoad` draws the road lit up to the furthest cleared level and
  dashed beyond it. Hopmaru's idle sprite marks the selected stop and walks between stops.
- **Input**: Left/Right move between open stops only; Space/Enter (`jump` or `ui_accept`) or a click on an open
  stop starts the level, which replaces the map via `SceneSwap.replace`.
- **Progress rules** live in pure `ChapterProgress` (unit tested): the first level is always open, later ones
  open when the previous level is cleared, and `frontier()` is where the cursor starts. Cleared levels are keyed
  by scene path, so reordering a chapter keeps them.
- **Saving**: `ProgressStore` runs as the `Progress` autoload and writes `user://progress.cfg` (a ConfigFile
  holding one string array) the moment a level's gate is reached. Game scripts reach it with
  `ProgressStore.of(node)` (a `/root/Progress` lookup).
- **Level flow**: at the gate the level saves itself as cleared, shows its message, and after `advance_delay`
  swaps in the map with `just_cleared` set. The map then lights the new stretch of road and walks Hopmaru to the
  next level. M/Esc or the HUD Map button leave a level for the map without clearing it.

## Rationale

- One screen covers both asks: picking a level and seeing progress along a road.
- Saving at the gate (not when the map appears) means quitting during the pause still counts the clear.
- Looking up the autoload by path rather than by its global name: a headless `-s` e2e script preloads game
  scripts before autoload names are registered, and `Progress.x` then fails to compile.
- Tests never touch the player's save: GUT's pre-run hook (`tests/gut_pre_run.gd`) and every e2e script point
  `Progress` at a throwaway file first.

## Alternatives Considered

- **A plain list menu**: simpler, but doesn't show a road or progress.
- **Keep auto-advancing between levels**: Nguyen Bui preferred returning to the map.
- **All levels open**: Nguyen Bui chose in-order unlocking.
- **Instantiating each level to read its title**: `Chapter.title_of` reads `level_title` from the packed scene's
  state instead, so opening the map doesn't build five levels.

## Consequences

- `Level.advanced` is gone; levels emit `left_for_map(map)` instead.
- There is no in-game way to reset progress yet; delete `user://progress.cfg` to start over.
- A second chapter will need its own map scene (or a map that lays stops out from data) and a way to move
  between chapters.

## Related Code

- `scripts/chapter_map.gd`, `scripts/map_stop.gd`, `scripts/map_road.gd`, `scripts/chapter_progress.gd`,
  `scripts/progress_store.gd`, `scripts/scene_swap.gd`, `scripts/level.gd`, `scripts/chapter.gd`
- `scenes/chapter_map.tscn`, `scenes/map_stop.tscn`, `scenes/hud.tscn`, `art/map.pxl`, `project.godot`
- `tests/unit/test_chapter_progress.gd`, `tests/integration/test_progress_store.gd`,
  `tests/integration/test_chapter_map.gd`, `tests/integration/test_level_finish.gd`, `tests/e2e/play_chapter.gd`,
  `tests/gut_pre_run.gd`
