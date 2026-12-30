# Decision: No floor in the prison mazes can be jumped up through

Date: 2026-12-30 (work began 2026-12-29; Linear NGU-63)

## Context
In a playtest of 4-6 "The Deep Cells", Nguyen Bui jumped up through the thin floor at the top of the long climb and called it a bug.

The prison mazes' one-way ledges (`-`) stop only what comes down onto them. They were drawn in the same stone as solid floor, so passing up through one looked broken. Only 4-6 and 4-7 use them, and they do two jobs:

- **Kind 1: climb and stair tops.** These are reached from below on purpose. They looked like floor, and going up through them read as a bug.
- **Kind 2: Hook-down ledges.** Down + Hook takes Hopmaru down through these. 4-7's hint ledge needs it, and it teaches 4-8.

## Decision
- **Climb tops.** Every Kind 1 climb top in 4-6 and 4-7 is solid rock, and each climb is left sideways under a rock roof.
  - 4-6: the goal's gate sits at the top of the vault climb, the hall's west climb is filled in, and the long climb is left through the first lever's gate.
  - 4-7: both climbs top out into one landing under solid rock.
- **The oubliette stair in 4-7** stays one-way but out of reach from below (Nguyen Bui chose "Out of reach"):
  - The floor under it is dug a row deeper, so the low step is 3 cells up and the high step 4.
  - The rock lip now ends at col 36, two cells shorter than before. The high step is a one-way step at col 37.
  - A 2-cell gap between the steps is crossed by a dash jump.
- **Planks.** Every one-way ledge in the chapter 4 mazes is drawn as wooden planks (`Platform.Style.PLANK`), not stone, so passing through one reads as intended (Nguyen Bui chose "Plank look"). 4-8's cracking ledges keep their own look.
- **One accepted poke.** A jump from the lever floor beside the low step can lift Hopmaru's head up to about 15 px above the step's east end. His feet stay about 17 px under its top, so he never lands there.
- **The rules.**
  - `maze_route.jumpable_ledges` flags a `-` cell that can be jumped up through. It flags:
    - a floor one or two cells under it;
    - a shaft at most 2 wide, walled for 2 rows, starting one or two rows under it;
    - for a ledge run's end cell, a floor beside it in the next column.
    Every chapter 4 grid level returns `[]`, except the accepted `(43, 29)` in 4-7, which is named in `ACCEPTED_POKES`.
  - `test_each_lever_and_the_goal_wait_on_the_gate_of_the_lever_before_them` proves no hole lets him fall past a gate he hasn't opened.
  - `pit_escape.gd` proves these:
    - no jump off the low step, including coyote and dash-off-edge jumps, rises through a one-way step;
    - no jump from the catch floor lands on the low step;
    - the oubliette still can't be left without the Hook.

## Rationale
- Solid rock can't be passed through, so climb tops are fixed for good.
- The stair can't simply be solid. The ring swing sets him down 128 px over the catch floor, so a solid step there is in reach of a jump plus a wall kick plus an air dash, and the Hook would no longer be needed.
- A solid high step was tried. Kicks off its east face gave 12 escapes in 1908 leaps.
- No layout puts the low step fully out of reach. The swing pins it about 2 cells over the lever floor, right beside it: 32 px short vertically, and about 13 px short horizontally of what a coyote dash needs.
- Drawing the one-way ledges as planks fixes the confusion at its root. Every one-way ledge now looks like a thing you can pass through.

## Alternatives Considered
- **Make every ledge solid.** This was Nguyen Bui's first pick. It was set aside because the Hook-down ledges are needed for 4-7 and 4-8.
- **Solid stair reached by a two-ring swing.** It would need a new move, a rewritten swing test and bot route, and in simulation some releases fell short.
- **Solid steps with the Hook not needed.** This breaks 4-7's purpose.
- **Pump the swing or raise its lift.** That changes the feel of every Hook swing in the game.
- **Accept the poke with stone drawing.** This was offered. Nguyen Bui preferred planks.

## Consequences
- **4-6 plays differently.** The goal is reached by climbing out of the vault, and the loop ends at the goal cell. The 4-6 vault's east-hole climb rests on a hand-drawn pillar at (24,17); it is off the bot's route and needs a human playtest.
- **4-7's stair** now needs a dash jump from the low step to the high step. The oubliette's hint does not mention it; whether it should is still open for Nguyen Bui. 4-7's middle gallery dark way now ends at the oubliette's drop.
- **Known, accepted reach to Kind 2 ledges:**
  - Kick chains can rise through the hall's Hook-down ledges in 4-7 (beside cols 20 and 38).
  - The ring swing reaches the 4-6 hall ledge from below.
  Neither bypasses a gate. Both are drawn as planks, so neither reads as a broken floor.
- **Not a rule.** Kick chains up a single face beside a ledge are checked by hand, not by `jumpable_ledges`.

## Related Code
- `tools/levels/maze_route.py` (`jumpable_ledges`, `reachable(opened=...)`)
- `tools/levels/test_maze_route.py` (`ACCEPTED_POKES`, per-level rules)
- `tools/levels/make_chapter4.py` (4-6 and 4-7 grids and comment blocks, PLANK ledges)
- `scripts/platform.gd` (`Style.PLANK`), and the plank tiles in `assets/tiles/`
- `tests/e2e/pit_escape.gd`, `tests/e2e/routes.gd`
- Spec: `docs/superpowers/specs/2026-12-29-no-jump-through-floors-design.md`
