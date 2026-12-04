# Decision: Dash, air dash, dash jump and the dash slash; shorter plain jumps

Date: 2026-12-04

## Context

Nguyen Bui asked for a dash on Z, a dash slash combo (its own animation, two strikes ahead), and dash jumps that
go further, removing the "long jump". Nguyen Bui chose: keep hold-for-higher jumps but shorten a plain running
jump so wide pits need a dash jump, and allow a ground dash plus one air dash per jump.

## Decision

- **Movement stays in `PlatformerMotion`** (pure, unit tested). New `MovementTuning` numbers: `air_speed` 180
  (top air speed after a plain jump; run stays 300), `dash_speed` 420, `dash_time` 0.25, `air_dash_time` 0.2,
  `dash_cooldown` 0.15.
- **Ground dash** goes the steered (or faced) way; steering back cancels it. **Air dash** flies level, once per
  stay in the air. **Dash jump**: jumping mid ground dash, or running off a ledge mid-dash, raises the air top
  speed to dash speed until landing.
- **Reach**: a plain running jump covers ~130px (the chapter's widest pits are 140px), a dash jump ~280px. Unit
  tests pin both against the shipped tuning; an integration test checks a real 140px pit stops a running jump
  and a 200px pit is cleared by a dash jump.
- **Dash slash** lives in `CombatState` as a third katana move: two 0.1s strikes with a 0.08s gap, sharing the
  katana cooldown (0.5s). The player polls the overlaps of a longer `DashSlashHitbox` each frame during a strike
  and clears its hit list when the second strike starts, so a target in front is struck twice.
- **Art**: `dash_0/1` and `dash_slash_0/1` frames in `art/hopmaru.pxl` (crouched lean, streaming scarf, speed
  lines) and `art/dash_slash.pxl` (an upward streak, then a downward one crossing it into an X, then a fade).
- **Dash trail**: a `DashTrail` node on the Player draws two blur copies of the current frame right behind him,
  and drops shadow sprites into the level (just behind the player in draw order) that fade and free themselves.
  Both use a flat-color silhouette shader (`shaders/dash_ghost.gdshader`). Spawn timing is the pure
  `Afterimages` class, unit tested. Indigo was picked over darker navy, which vanished against the dusk village.
- **Map input grace**: while testing, a jump still being pressed as a level ended reached the chapter map and
  replayed the cleared level. The map now ignores input for 0.25s after opening, and after a clear until
  Hopmaru has walked on (`ChapterMap.is_listening()`).

## Rationale

- Lowering only the air top speed shortens jumps without changing jump height, run speed, enemy fights, or the
  standing jumps used to board moving platforms (which still have ~13px to spare).
- Polling overlaps for the dash slash avoids re-toggling `monitoring` between strikes, whose deferred updates
  would make the second strike's first frames miss.

## Alternatives Considered

- **Removing hold-for-higher**: Nguyen Bui chose to keep it.
- **Lower run speed or stronger gravity** to shorten jumps: changes the whole game's feel and enemy balance.
- **Widening pits**: unnecessary; with the shorter plain jump the existing 140px pits already need dash jumps.

## Consequences

- Levels 1-1, 1-2, 1-3 and 1-5 each have a pit that needs a dash jump; the bot's routes mark those jumps with
  `"dash": true` and it taps Z one frame before jumping.
- The dash slash fells a samurai (4 HP) in one pass if both strikes land.
- Any new pit wider than ~125px needs a dash jump; keep that in mind when building levels.

## Related Code

- `scripts/platformer_motion.gd`, `scripts/movement_tuning.gd`, `resources/player_tuning.tres`
- `scripts/combat_state.gd`, `scripts/combat_tuning.gd`, `resources/combat_tuning.tres`
- `scripts/player.gd`, `scripts/player_animation.gd`, `scenes/player.tscn`, `art/hopmaru.pxl`, `art/dash_slash.pxl`
- `scripts/chapter_map.gd`, `project.godot` (dash = Z, L), `scenes/hud.tscn`
- `tests/unit/test_platformer_motion.gd`, `tests/unit/test_combat_state.gd`, `tests/unit/test_player_animation.gd`,
  `tests/integration/test_dash.gd`, `tests/integration/test_controls.gd`, `tests/integration/test_chapter_map.gd`,
  `tests/e2e/controls.gd`, `tests/e2e/routes.gd`, `tests/e2e/route_bot.gd`, `tests/e2e/play_chapter.gd`
