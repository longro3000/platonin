# Decision: Enemies see only along their own platform, with a line-of-sight ray

Date: 2026-12-03

## Context
Enemies noticed Hopmaru anywhere inside a sight box, even through walls or from another platform.
Nguyen Bui asked that enemies spot the player only on the same platform, lose him behind objects (but not
behind other enemies), and then resume patrolling from where they lost him.

## Decision
- `Player.standing_on()` remembers the floor collider from the last grounded `move_and_slide`, kept while
  airborne (so jumping doesn't break sight) and cleared by `respawn_at`.
- `Enemy` finds its own platform once, with a ray straight down, and can see the player only when
  `player.standing_on()` is that platform and a ray from enemy to player hits nothing on the world layer
  (player excluded). Enemy bodies are on their own layer, so other enemies never block the view.
- When the enemy cannot see the player, it passes `Vector2.INF` to `EnemyBrain`, so every brain decision
  (attack, chase, facing) treats the player as absent. The sight range limits still apply on top.
- `EnemyBrain` owns `home_x`. `move_speed(to_player, x)` moves `home_x` to `x` on the frame the player goes
  from seen to unseen, so the patrol continues from the spot where sight was lost.
- An attack already in wind-up still finishes; no new attack starts on a hidden player.

## Rationale
"Same platform" is a single identity check on colliders the physics engine already reports, which is
simpler and more predictable for the player than height thresholds. A single centre-to-centre ray is
enough for the current flat platforms. Keeping `home_x` in the brain makes the lost-sight rule unit
testable without scenes.

## Alternatives Considered
- Vision cones or multiple rays (head and feet): more forgiving peeking, not needed yet.
- Returning to the original post after losing sight: the request asked for patrolling from the lost spot.
- Remembering the player's last seen position and searching there: a possible later behavior.

## Consequences
- An enemy cannot see Hopmaru while he stands on the step block, on a ledge, or on another enemy's head.
- Platforms built from several touching Platform nodes would count as different platforms.

## Related Code
`scripts/enemy.gd`, `scripts/enemy_brain.gd`, `scripts/player.gd`, `tests/unit/test_enemy_brain.gd`,
`tests/integration/test_enemy_sight.gd`, `tests/e2e/hide_from_samurai.gd`
