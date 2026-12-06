# Decision: A combo window for the dash jump

Date: 2026-12-06

## Context

A jump at any point of the 0.25s ground dash became the long dash jump, so dash and jump pressed a moment apart
still made the far jump. Jump then dash a moment later was always an air dash. Nguyen Bui asked for a combo window:
only dash and jump pressed close together make the dash jump; further apart they should be two separate moves.

## Decision

- `MovementTuning.dash_jump_window` (0.1s, 6 frames). `PlatformerMotion` opens it when a ground dash starts and
  when a floor jump is made.
- Jump within the window of a ground dash: dash jump (carries dash speed). Later in the dash: the dash ends and it
  is a plain jump; his speed eases down to air speed.
- Dash within the window of a floor jump: the jump becomes a dash jump at once (dash speed the way he steers or
  faces, air dash kept, dash cooldown started), not an air dash. Later: an air dash as before.
- Wall jumps and launches never open the window; running off a ledge mid-dash still carries dash speed.
- `Player` emits `dashed` for the jump-then-dash combo too.
- The dash trail (blurs and dropped shadows) runs through the whole dash jump until landing (`Player.is_dash_jumping`),
  in either order, so the combo reads as one move; a plain jump late in a dash leaves no trail in the air.

## Rationale

- Symmetric in both orders, so it doesn't matter which button lands first.
- 0.1s is lenient enough to hit on purpose with two fingers, short enough that "dash a little, then jump" reads as
  two moves.
- The rule lives in the pure motion code, so it is unit tested frame by frame.

## Alternatives Considered

- Delaying the dash or the jump until the window closes, to see whether the other button comes: adds input lag to
  every dash and jump.
- Same-frame only: too strict for a human pressing two keys.

## Consequences

- An air dash, and so the air dash slash, now starts at least 0.1s into a jump, about 60px up.
- The route bots press dash then jump one frame apart, inside the window, so their routes are unchanged.

## Related Code

- `scripts/platformer_motion.gd`, `scripts/movement_tuning.gd`, `resources/player_tuning.tres`, `scripts/player.gd`
- Tests: `tests/unit/test_platformer_motion.gd`, `tests/integration/test_dash.gd`
