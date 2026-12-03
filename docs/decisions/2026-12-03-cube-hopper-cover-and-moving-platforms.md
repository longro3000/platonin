# Decision: Cover props as plain solid bodies; moving platforms built into Platform

Date: 2026-12-03

## Context
With line of sight in place, Nguyen Bui asked for objects to hide behind (crates, barrels) and moving
platforms to add natural difficulty.

## Decision
- **Cover:** `scenes/crate.tscn` (32x32) and `scenes/barrel.tscn` (24x32) are script-less `StaticBody2D`s
  on the world layer, in group `cover`, with their origin at the bottom center so they sit on a floor's top
  edge. Everything else follows from existing rules: the player and enemies collide with the world layer,
  arrows and shurikens stop at it, and enemy line-of-sight rays are blocked by it.
- **Moving platforms:** `Platform` now extends `AnimatableBody2D` (a `StaticBody2D` subclass) and has
  `travel`, `travel_speed` and `end_pause` exports. `PlatformPath` (pure, unit tested) gives the
  ping-pong offset over time; `Platform._physics_process` sets `position = start + offset`, with
  `sync_to_physics` on so `CharacterBody2D` riders get the platform velocity. Zero travel = static.
- **Level:** `LedgeHigh` drifts 140px right at 80px/s with 0.6s pauses; at its near end it is 50px from
  `LedgeLow`, at its far end it overhangs `GroundC`. A crate and a barrel stand on `GroundB` between the
  pit landing and the archer.
- **E2E bot:** hops any world obstacle 24px ahead, only attacks enemies with a clear line of fire,
  waits on `LedgeLow` until the moving ledge is near, rides it to its far end, then steps off.

## Rationale
No new behavior code was needed for cover. Reusing `Platform` for moving platforms keeps one tile
renderer and one placement workflow in the editor; `AnimatableBody2D` with nothing moving is
equivalent to the old static body.

## Alternatives Considered
- A separate `MovingPlatform` scene: would duplicate tile drawing and sizing.
- Destructible or pushable crates: more interesting, but not asked for yet.
- Tweened movement (`Tween`): harder to unit test and to reason about with physics frames.

## Consequences
- Standing on a crate or a moving ledge counts as a different platform, so enemies on the ground cannot
  see Hopmaru there.
- Enemies placed on a moving platform would not ride it (they move by script, not physics).
- `AnimatableBody2D.sync_to_physics` is right here because the body moves itself; it was wrong for enemy
  bodies moved by their parent (see the solid-enemies decision).

## Related Code
`scripts/platform.gd`, `scripts/platform_path.gd`, `scenes/crate.tscn`, `scenes/barrel.tscn`,
`art/props.pxl`, `scenes/main.tscn`, `tests/unit/test_platform_path.gd`,
`tests/integration/test_moving_platform.gd`, `tests/integration/test_cover_props.gd`,
`tests/e2e/route_bot.gd`, `tests/e2e/hide_behind_cover.gd`
