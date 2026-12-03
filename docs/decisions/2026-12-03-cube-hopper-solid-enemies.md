# Decision: Solid enemies, contact damage and a post-hit pass-through window

Date: 2026-12-03

## Context
Enemies were walk-through. Nguyen Bui asked for enemies that block the player's path, with a
Mega Man X4 style rule: a hit knocks the player back and grants a short window to walk through enemies,
and touching an enemy costs a heart.

## Decision
- Each enemy scene has a `Body` (`AnimatableBody2D`, layer 5 = `Combat.ENEMY_BODY_LAYER`, mask 0)
  sharing the enemy's 28x32 shape. The enemy itself stays an `Area2D` on the hittable layer.
- The player's collision mask is world + enemy bodies (17). `take_hit` starts
  `CombatTuning.pass_through_time` (0.5s); while it runs, the player drops the enemy-body bit from its mask.
  When it ends, the bit returns only once a shape query finds the player clear of all enemy bodies.
- Damage invulnerability (`invulnerable_time`, 1.0s with the blink) is separate from the pass-through window.
- Enemies treat a solid player as a wall in their forward probe, so a chasing samurai stops at his
  body instead of walking into it. A passing-through player is ignored.
- A defeated enemy disables its `Body` shape immediately.

- Contact damage: each enemy has a `ContactHitbox` (40x40, mask = player hurtbox) a little larger than its
  body, so touching counts even though the bodies cannot overlap. Every physics frame it calls
  `take_hit(contact_damage, Combat.away_from(enemy_x, player_x, ...))` on overlapping hurtboxes; `Health`
  ignores hits during the 1s invulnerability, so one touch costs one heart, and lingering inside an enemy
  after the invulnerability ends costs another. `contact_damage = 0` makes an enemy harmless to touch.

## Rationale
A separate layer keeps enemy bodies out of projectile masks (arrows: world + player hurtbox; shuriken:
hittable areas) and out of enemy ledge/wall probes (world layer only). Toggling one mask bit on the
player is the whole pass-through mechanic. Holding the window open while overlapping avoids the physics
engine depenetrating the player with a visible jolt.

## Alternatives Considered
- Turn the enemy itself into a physics body: would change how katana/shuriken hit detection works.
- Make pass-through equal to the full 1.0s invulnerability: the request asked for 0.5s; both stay tunable.
- Damage only when the touch begins (`area_entered`): a player still inside an enemy when invulnerability
  ends would never be hurt again, unlike Mega Man X.

## Consequences
- `AnimatableBody2D.sync_to_physics` must be **false**: with it on, a body moved by its parent's script
  never updates in the physics server, leaving an invisible wall at the spawn point (covered by
  `test_solid_body_follows_a_walking_enemy`).
- Hopmaru can stand on an enemy's head; enemies cannot be pushed.

## Related Code
`scripts/player.gd`, `scripts/enemy.gd`, `scripts/combat.gd`, `scripts/combat_tuning.gd`,
`scenes/samurai.tscn`, `scenes/archer.tscn`, `scenes/player.tscn`,
`tests/integration/test_enemy_blocking.gd`, `tests/e2e/play_level.gd`
