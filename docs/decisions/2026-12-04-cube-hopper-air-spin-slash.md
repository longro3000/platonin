# Decision: Air spin slash, limited by time in the air

Date: 2026-12-04

## Context
Nguyen Bui asked for a "cycle slash" in the air, usable once or at most twice depending on how long Hopmaru
has been airborne. He chose a spin slash that hits both sides, with a second spin unlocking with airtime.

## Decision
- The katana key keeps its meaning: forward slash on the ground, spin slash in the air.
- `AirSlashes` (pure, unit tested) counts spins per stay in the air: 1 on leaving the ground, +1 per
  `air_slash_unlock_time` (0.4s) airborne, capped at `max_air_slashes` (2); touching the floor resets it.
  `can_use()` is checked before `CombatState.try_spin()` so a spin blocked by the cooldown never spends one.
- `CombatState.try_spin()` shares the slash cooldown and records which katana move owns the hit window, so
  `is_slashing()` (forward `KatanaHitbox`) and `is_spinning()` (round `SpinHitbox`) never overlap.
- `SpinHitbox` is a circle (radius from `CombatTuning.spin_radius`, applied in `_ready` so the tuning is the
  single source) on the hittable layer mask, so it hits dummies, enemies and breakable crates. Each target
  is hit once per spin and pushed away from Hopmaru's center.
- Visuals: two `spin_*` frames in `art/hopmaru.pxl` (the second mirrors the first) and a `SpinArc` node of
  two opposite slash arcs, tweened through a full turn in the facing direction. `spin_slashed` is emitted
  per spin for tests and future sound.

## Rationale
Reusing the katana key keeps controls simple; airtime-based unlocks reward full jumps and long falls without
a new button. Splitting the counting rule from the cooldown keeps both unit testable.

## Alternatives Considered
- Forward-only air slash: rejected in favour of the spin.
- Fixing the count at takeoff by jump height: rejected in favour of unlocking with airtime.

## Consequences
- The e2e route bot only slashes on the ground, so its route is unchanged.
- Airtime counts from leaving the floor, including walking off ledges and riding off moving platforms.

## Related Code
`scripts/air_slashes.gd`, `scripts/combat_state.gd`, `scripts/combat_tuning.gd`, `scripts/player.gd`,
`scenes/player.tscn`, `art/hopmaru.pxl`, `tests/unit/test_air_slashes.gd`, `tests/unit/test_combat_state.gd`,
`tests/integration/test_spin_slash.gd`, `tests/e2e/controls.gd`
