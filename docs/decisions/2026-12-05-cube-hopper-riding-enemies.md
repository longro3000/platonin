# Decision: Enemies ride moving platforms, introduced in 2-4 Drifting Eaves

Date: 2026-12-05

## Context

Chapter 2's boss fight is about moving roofs, so the chapter needed a level before it that teaches fighting on
moving platforms. Foes standing on rafts and roof rafts were the natural lesson, but enemies are Area2D nodes moved
through `global_position`: nothing carried them, so a raft slid out from under its samurai.

## Decision

- **Enemies ride.** `Enemy._ride_platform()` finds the platform under its feet once (a ray down), then each physics
  frame moves the enemy, and its patrol `home_x`, by however far that platform moved.
- **Platforms report where they are going.** A `Platform` (AnimatableBody2D with sync_to_physics) only updates its
  `global_position` after the physics step, so a rider reading it lagged a frame behind. `Platform.target_position()`
  returns the spot the platform moves to this frame, and platforms run first (`process_physics_priority = -1`).
  Tsukikage reads his roofs the same way.
- **`Platform.speed_scale`** runs a route faster (Tsukikage's phase two sets it on his roofs).
- **2-4 Drifting Eaves** (generated like the rest of chapter 2) puts a samurai on a raft over a pit and a samurai
  and an archer on roof rafts above the street, with a raft over a cellar canal and a lift back out.
- The level rules allow riders: an enemy must stand at least 100px from the edges of whatever platform it is on,
  moving or not.

## Rationale

Moving the enemy by its platform's movement keeps enemies simple Area2D nodes (no switch to physics bodies) and
reuses the patrol brain unchanged, because the brain's `home_x` moves along with the platform.

## Alternatives Considered

- **Making enemies CharacterBody2D** so the physics engine carries them: a large change to every enemy for one
  feature, and it would change how they block and are passed through.
- **Parenting enemies to their platform:** breaks the flat level layout the generator and the level tests rely on.
- **Reading `global_position` with a one-frame lag:** visible as riders sliding against the raft.

## Consequences

- Anything else that has to stand on a moving platform should use `target_position()`.
- An enemy whose platform is freed stops riding and stays where it is.

## Related Code

- `scripts/enemy.gd` (`_ride_platform`, `_platform_spot`), `scripts/platform.gd` (`target_position`, `speed_scale`)
- `scenes/levels/level_2_4.tscn`, `tests/e2e/routes.gd` (2-4 route)
- `tests/integration/test_enemy_rides_platform.gd`, `tests/integration/test_moving_platform.gd`,
  `tests/integration/test_chapter_levels.gd`
