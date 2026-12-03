# Decision: Reset the level by swapping in a fresh scene instance

Date: 2026-12-03

## Context
Players need a quick way to restart the level (R key or an on-screen button), which brings back
defeated enemies, training dummies, hearts and the goal. Enemies free themselves when defeated, so
restoring state piece by piece would mean tracking and re-spawning everything the level contains.

## Decision
`Level.restart()` defers a swap: it loads a fresh instance of its own `scene_file_path`, removes
itself from the tree, adds the fresh copy at the same index, hands over `SceneTree.current_scene`
if it held it, emits `restarted(fresh)`, then frees itself. The R key (`reset` action, read in
`_unhandled_input`) and the HUD `ResetButton` both call it. The button uses `focus_mode = none`
so Space (jump) can never press it.

## Rationale
A fresh instance is the scene's real starting state by construction, so a reset can never drift
from what a new game looks like as more objects are added. Unlike `reload_current_scene()`, the
swap also works when the level is not the current scene (GUT tests, e2e `SceneTree` scripts),
so the exact code players run is what the tests exercise.

## Alternatives Considered
- `get_tree().reload_current_scene()`: one line, but needs the level to be the current scene,
  which is not true under GUT; tests would need a different code path.
- Resetting each object in place: every new kind of object would need its own reset logic, and
  freed enemies would have to be re-created anyway.

## Consequences
- Anything outside the level that holds a reference to the old level must listen to `restarted`
  and switch to the fresh one (the e2e bot does this).
- Calling `restart()` repeatedly in one frame swaps only once (`_restarting` guard).
- The deferred swap means the old level finishes its current frame before leaving.

## Related Code
`scripts/level.gd`, `scenes/main.tscn` (HUD/ResetButton), `project.godot` (`reset` action),
`tests/integration/test_level_reset.gd`, `tests/e2e/reset_level.gd`
