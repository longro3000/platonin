# Decision: Sneak attacks on unaware mobs instead of hidden weapon upgrades

Date: 2026-12-06

## Context

Nguyen Bui first asked for hidden mythic weapons (+1 power). Reviewing the numbers showed every value is a small
integer (slash 2, samurai 4 HP), so +1 is either nothing (katana vs mobs) or a huge jump (+100% shuriken, the spear
one-shotting samurai). They dropped the power-up idea and asked instead for a reward for clean melee play:
foes notice Hopmaru only in front of them, and melee hits on a foe that hasn't noticed him do double damage.

## Decision

- `EnemyBrain.observe(visible, facing)` filters what an enemy can see through an `aware` flag. Unaware, it notices
  Hopmaru only ahead of it, within `eye_line` (48px) of its height and its sight range. Aware, it tracks him all
  around as before. Losing sight of him makes it unaware again. A hit it survives (`alert()`) makes it aware.
- Hopmaru's melee strikes go through `Combat.melee_hit`, which calls `take_melee_hit` when a target has it. Only
  `Enemy` does (samurai, archers, rope ninjas), and it doubles the damage while `is_unaware()`.
- The rope ninja is unaware while perched, and his trigger now ignores Hopmaru behind his perch.
- Feedback: gold "4!!" number at 1.5x size, 22 gold sparks, shake 0.45 instead of 0.2.

## Rationale

- Chosen with Nguyen Bui: aware until lost (so jumping over a fighting samurai doesn't farm free double hits), all
  melee attacks count, mobs only, gold number and bigger hit.
- A separate `take_melee_hit` keeps every other `take_hit(damage, from_direction)` receiver (bosses, dummies,
  crates, shoji, the player) unchanged; shuriken keep calling `take_hit`, so they can't sneak attack by design.
- The awareness rule lives in the pure brain, so it is unit tested without scenes.

## Alternatives Considered

- Hidden mythic weapons with +1 power: too coarse on the current integers. Rescaling all HP and damage x10 would
  allow +10-15% bonuses, but Nguyen Bui chose to keep the numbers as they are.
- Front-only sight at all times: simpler, but a fighting samurai could be farmed for double damage by hopping
  over him.

## Consequences

- Foes patrolling away from Hopmaru, or reached by dropping from a ledge, are now one-hit kills with a slash.
  Levels play the same for a player who walks in from the front; the e2e bots needed no changes.
- Archers lost their taller sight (`sight_height` 160) for noticing; it now only applies once they are aware.
- Bosses are untouched; any future boss sneak rule would be a per-boss decision.

## Related Code

- `scripts/enemy_brain.gd` (`observe`, `notices`, `alert`), `scripts/enemy_tuning.gd` (`eye_line`)
- `scripts/enemy.gd` (`take_melee_hit`, `is_unaware`, `_notice_hit`), `scripts/combat.gd` (`melee_hit`)
- `scripts/rope_ninja_brain.gd` (`_in_trigger`, `is_unaware`, `alert`), `scripts/rope_ninja.gd`
- `scripts/hit_effects.gd`, `scripts/damage_number.gd`
- Tests: `tests/unit/test_enemy_brain.gd`, `tests/unit/test_rope_ninja_brain.gd`,
  `tests/integration/test_sneak_attacks.gd`, `tests/integration/test_hit_effects.gd`, `tests/e2e/sneak_attack.gd`
