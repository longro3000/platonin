# Decision: Enemies walk by script with ledge and wall probes; the e2e bot fights them where they are

Date: 2026-12-03

## Context
Enemies were stationary. They now patrol, the samurai chases from further away (sight 400 -> 640px),
and the archer keeps its distance. They must never fall off platforms or walk through walls, and the
end-to-end bot can no longer rely on enemies being at fixed x positions.

## Decision
- Movement decisions live in `EnemyBrain.move_speed(to_player, from_home)` (pure, unit tested):
  idle + player seen -> close in until within attack range; idle + nobody seen -> patrol
  `patrol_distance` either side of home (which also walks it home); wind-up/attack -> stand;
  recover -> ranged enemies back away from a player within `keep_away`.
- Sight is a box: `sight_range` sideways and `sight_height` up/down, so enemies ignore Hopmaru on
  platforms far above them.
- `Enemy` stays an `Area2D` and moves only horizontally. Before each step it casts two rays against
  the world layer (excluding the player's body): down just past its front edge (ledge) and forward
  (wall). Blocked -> it stops, and a patrolling enemy turns around.
- The e2e route moves into `tests/e2e/route_bot.gd`: jumps stay at fixed x positions, but the bot
  engages any enemy on its level within reach, turns to face it, and throws (archer) or closes in
  and slashes (samurai). `play_level.gd` fails if an enemy never walked 20px from its post.

## Rationale
Enemies only walk on flat platforms, so they never need gravity; keeping them as `Area2D` avoids a
collision-layer rework (the player body shares the world layer) and keeps hurtbox behavior unchanged.
Rays give automatic ledge and wall limits without per-enemy bounds in the level. A target-relative
bot keeps the e2e meaningful as enemy behavior is tuned.

## Alternatives Considered
- `CharacterBody2D` enemies with gravity: needed only if enemies jump or get knocked off ledges.
- Hand-placed patrol bounds per enemy: more level-editing work, easy to get out of sync with platforms.
- Re-tuning the fixed-position e2e script: brittle against every speed or sight change.

## Consequences
- Enemies cannot fall, be knocked back, or follow the player between platforms.
- Enemies remain walk-through for the player.

## Related Code
`scripts/enemy_brain.gd`, `scripts/enemy.gd`, `scripts/enemy_tuning.gd`, `resources/*_tuning.tres`,
`tests/unit/test_enemy_brain.gd`, `tests/integration/test_enemy_movement.gd`, `tests/e2e/route_bot.gd`
