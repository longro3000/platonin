# Decision: Touching foes and bosses is harmless; only their attacks hurt

Date: 2026-12-06

## Context

Samurai and archers cost a heart on touch (`contact_damage` 1), and both bosses had a `Contact` hazard live for
most of the fight. With sneak attacks rewarding getting close (slashing from behind, spinning down from above),
bumping into a foe while lining up a hit felt unfair. Nguyen Bui asked to remove touch damage: only a foe's or a
boss's attacks should hurt.

## Decision

- Removed `EnemyTuning.contact_damage`, `Enemy._hurt_on_contact` and the `ContactHitbox` nodes from the samurai,
  archer and rope ninja scenes.
- Removed the `Contact` hazard from the Gate Warden and Tsukikage. Every boss move keeps its own hitbox: the
  Warden's charge, sweep, landing and shockwaves; Tsukikage's dive burst, roof slash, chain, tiles and fan.
- Foes stay solid and keep blocking Hopmaru; the post-hit pass-through window stays for attack hits.

## Rationale

- Removing the mechanic is simpler than leaving a knob set to 0 everywhere.
- Every boss attack already had its own telegraphed hitbox, so contact was only an untelegraphed extra.

## Alternatives Considered

- Setting `contact_damage = 0` in each tuning file: keeps dead code and a hidden way to bring the frustration back.
- Touch damage only while a foe is attacking: still punishes getting close, which sneak attacks now encourage.

## Consequences

- Fights are easier, and getting close to set up sneak attacks is safe. Tsukikage's dive now only hurts through its
  landing burst (80px), and the Warden's leap only on landing.
- Foes can't be walked through, so a foe in a corridor still has to be fought or jumped.

## Related Code

- `scripts/enemy.gd`, `scripts/enemy_tuning.gd`, `scripts/gate_warden.gd`, `scripts/roof_stalker.gd`
- `scenes/samurai.tscn`, `scenes/archer.tscn`, `scenes/rope_ninja.tscn`, `scenes/gate_warden.tscn`,
  `scenes/roof_stalker.tscn`
- Tests: `tests/integration/test_enemy_touch.gd`, `tests/integration/test_gate_warden.gd`,
  `tests/integration/test_roof_stalker.gd`, `tests/e2e/touch_enemy.gd`
