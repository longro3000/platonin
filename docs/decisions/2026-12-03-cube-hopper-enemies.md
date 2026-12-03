# Decision: Stationary enemies share one brain, health model and projectile with the player

Date: 2026-12-03

## Context
Nguyen Bui asked for two unmoving enemy types (a melee samurai and a ranged archer) with the same attack abilities as the player, plus hit effects for both sides.

## Decision
- One `Enemy` script and one pure `EnemyBrain` (idle -> wind-up -> strike -> recover) drive both types; an `EnemyTuning` resource picks MELEE or RANGED and all timings.
- Every attack is telegraphed: a wind-up pose plus a "!" icon for 0.5-0.6s.
- Samurai is armored (`stagger_time = 0`); archer is staggered out of its draw by any hit.
- `Health` (pure) serves both the player (with i-frames) and enemies (without).
- The shuriken script became a shared `Projectile` (`group_name`, `target_mask`) used for shurikens and arrows.
- The player gets a `Hurtbox` Area2D on layer 4 (`Combat.PLAYER_HURTBOX_LAYER`); enemy attacks mask only that layer.
- Enemies are walk-through Area2Ds for now (like dummies), so placement doesn't block the route.
- Hit feedback lives in `HitEffects`: a `hit_flash` shader on sprites (material is `resource_local_to_scene`), damage numbers, CPUParticles2D sparks, and a trauma-based `ShakeCamera` reached via the `camera_shake` group.

## Rationale
Shared pure logic keeps behavior unit-testable and makes new enemy types a resource + art change. Telegraphs keep stationary enemies fair.

## Alternatives Considered
- Separate samurai/archer scripts: duplicate state machines.
- Solid enemy bodies: more interesting gating, but couples placement to the route and the e2e bot; deferred.

## Consequences
- New enemies: add art, an `EnemyTuning` resource and a scene from the samurai/archer template.
- The e2e bot must actually defeat every enemy; moving enemies or changing reach may require updating its `ATTACKS` steps.

## Related Code
`scripts/enemy.gd`, `scripts/enemy_brain.gd`, `scripts/health.gd`, `scripts/projectile.gd`, `scripts/hit_effects.gd`, `scripts/player.gd`
