# Decision: Breakable crates through a Hurtbox; the lift is a vertical Platform to a raised goal

Date: 2026-12-03

## Context
Nguyen Bui asked for breakable crates and a vertical lift, building on cover props and moving platforms.

## Decision
- **Breakable crates:** `scenes/crate.tscn` is now a `Breakable` (`scripts/breakable.gd`, a
  `StaticBody2D` on the world layer, 3 HP via `Health`). A `Hurtbox` child (36x36, a little larger than the
  32x32 body) sits on the hittable layer, so the player's katana and shuriken already target it, while
  enemy attacks (which target the player hurtbox layer) never do. Damaged crates show `crate_cracked`;
  smashed ones leave the `cover` group, disable their collision, throw splinters and fade out. Barrels
  stay plain, unbreakable `StaticBody2D`s.
- **Projectiles:** hitting a wall now finishes the projectile at the end of the frame (`call_deferred`),
  so a target hurtbox touched in the same physics step still takes the hit whichever signal comes first.
  A crate is both a wall and a target; without this, a shuriken stopped on it at random without damage.
- **Lift:** a `Platform` with `travel = (0, -100)`. The goal moved onto `GoalPerch` (a wooden ledge against
  the right wall); `Lift` runs from 60px above `GroundC` (above the samurai's head) to perch height,
  14px from it. `GateCrate` stands between the lift and the gate.
- **E2E bot:** slashes a breakable crate right ahead instead of hopping it, waits 40px clear of the lift,
  boards it at the bottom pause, rides to the top and steps off. `play_level` fails unless the lift raised
  the player 60px and the gate crate was smashed.

## Rationale
Reusing `Hurtbox` + the hittable layer makes crates targets for exactly the attacks that should break them,
with no special cases in the combat code. A raised goal makes the lift part of the main route rather than
an optional detour.

## Alternatives Considered
- Every crate unbreakable plus a separate breakable type: the request asked for breakable crates, and
  cover you can destroy adds a choice (barrels remain as permanent cover).
- Letting arrows break crates: would make hiding from the archer pointless.

## Consequences
- The player can destroy cover; the archer can then see him.
- Standing under the lift at its bottom stop leaves no headroom to jump; boarding is from the side.
- The bot's generic "jump button is released every frame" tick fixed a stuck-jump bug that early returns
  in route sections caused.

## Related Code
`scripts/breakable.gd`, `scenes/crate.tscn`, `art/props.pxl`, `scripts/projectile.gd`, `scenes/main.tscn`,
`tests/integration/test_breakable_crate.gd`, `tests/integration/test_level_scenery.gd`,
`tests/e2e/route_bot.gd`, `tests/e2e/play_level.gd`
