# Decision: Cube Hopper combat uses pure timing rules plus Area2D hit detection

Date: 2026-12-03

## Context
Nguyen Bui asked for a katana melee attack and a straight-line shuriken with a 5-10 character-length range, plus a 1.5x camera zoom.

## Decision
- `CombatState` (pure RefCounted) owns cooldowns, the katana hit window and the attack pose; `Player` only wires input and nodes.
- Targets implement `take_hit(damage: int)` and sit on physics layer 3 (`Combat.HITTABLE_LAYER`). Katana hitbox masks layer 3; shuriken masks layers 1 and 3 and ignores the `Player` body.
- The katana hitbox toggles `monitoring` for the hit window; a per-swing list prevents double hits.
- Shuriken range is 256px (8 lengths of the 32px player), enforced by unit tests on both the defaults and the shipped `.tres`.
- Training dummies (Area2D, walk-through) were added as the first targets since no enemies exist yet.

## Rationale
Keeps rules unit-testable and matches the existing PlatformerMotion/Player split. A method + layer contract lets future enemies plug in without changing the player.

## Alternatives Considered
- Raycast katana: simpler but misses targets that overlap the player's front.
- RigidBody shuriken: gravity and bounces are not wanted for a straight-line throw.

## Consequences
- New hittable things must set `collision_layer = Combat.HITTABLE_LAYER` and implement `take_hit`.
- The e2e bot now throws and slashes; moving dummies or changing range/reach may require updating `THROW_AT_X`/`SLASH_AT_X`.

## Related Code
`scripts/combat_state.gd`, `scripts/combat.gd`, `scripts/shuriken.gd`, `scripts/training_dummy.gd`, `scripts/player.gd`
