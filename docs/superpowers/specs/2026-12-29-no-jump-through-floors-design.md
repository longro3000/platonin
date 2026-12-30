# No Jump-Through Floors in the Prison Mazes

Date: 2026-12-29. Status: approved by Nguyen Bui ("yes please let's go with your suggestion").

## Why

While playtesting 4-6, Nguyen Bui jumped up through the thin floor at the top of the long climb and read it as a bug: "I can jump through the narrow floor, let's fix that".

The cause is in how the levels are built. A grid `-` cell is a one-way ledge (`Platform.one_way`), drawn in the same stone as a solid floor. Hopmaru jumps up through it from below and stands on it from above.

The prison mazes use these ledges for two jobs:
1. **Climb and stair tops** that Hopmaru jumps up through.
2. **Hook-down ledges** that he only ever drops through, with Down + Hook onto a guard below.

## Decision (Nguyen Bui chose Claude's suggestion)

**Kind 1 becomes solid.** No floor in 4-6 or 4-7 may be jumped up through. These are the cells:
- 4-6 row 7, cols 15–16: the top of the loop's climb from the vault to the top band.
- 4-6 row 7, cols 28–29: the top of the hall's west climb to the top band.
- 4-6 row 15, cols 28–29: the long climb's grate into the cell row.
- 4-7 row 18, cols 14–15 and cols 24–25: the short climb's and long climb's tops.
- 4-7 rows 28–29, cols 39–43: the oubliette's two-step stair to the rim.

Each climb top becomes an open hole in solid rock. Hopmaru sees the gap and wall-jumps up and out of it.

The stair becomes solid steps:
- The ring swing still lets him go onto the low step from above.
- Each higher step is jumped onto from beside or below its edge, never through it.

**Kind 2 stays one-way.** No player can reach these from below; only the Hook takes Hopmaru down through them:
- 4-6 row 12, cols 40–50: the hall's ledge over the pack.
- 4-7 row 8, cols 21–27 and cols 39–45: the hall's two pack ledges.
- 4-7 row 28, cols 51–55: the oubliette's hint ledge, where Down + Hook is required, as 4-8 needs it.

**4-8 is out of scope.** The arena's CrackingLedges are untouched.

## What has to stay true

**Every maze_route rule still passes for both levels:**
- gates shut block the goal;
- a needed lever is off the lantern path;
- enough vertical and horizontal reversals;
- a loop;
- no stranded cells;
- the levers can be walked in order.

An open hole is two-way for falling, so a hole may never let Hopmaru drop past a gate he hasn't opened. For example, the top band must not drop straight into 4-6's gate-locked vault.

Where a climb's one-way job matters, it is redrawn so the gate logic holds. Ways to do that:
- the climb tops out through a side opening;
- a cracked wall opens it from the far side only;
- the climb ends inside the locked part.

Two more requirements:
- **Kick chains are still never required.** A wall kick, then an air dash, then another wall kick must not open a way the gates are meant to stop. 4-7's rock lip stays.
- **The route bot still clears both levels in the chapter 4 end-to-end run.** `pit_escape` and the 4-7 hint still pass.

## New rule: no ledge can be jumped up through

Add `maze_route.jumpable_ledges(maze) -> list` (cells). A `-` cell counts as jumpable from below when either:
- the cell directly under it is open with a floor straight under that (Hopmaru's jump of about 105 px clears one 64 px cell); or
- the open column under it is a shaft at most 2 cells wide with rock on both sides for at least 2 rows, so wall jumps reach it.

Every chapter 4 grid level must have none. This is checked alongside the existing per-level rule tests.

## The stair (Nguyen Bui, 2026-12-29, "Out of reach")

A solid low step can't work. The ring swing sets Hopmaru down 128 px over the catch floor, and a probe showed that a jump, a wall kick off the step's face and an air dash land on a solid step there without the Hook.

The stair's two steps therefore stay one-way, with two changes:
- The floor under them is dug one row deeper, so no one can touch them from below.
- The high step is shifted aside, so Hopmaru hops onto it from the low step instead of jumping up through it.

`jumpable_ledges` must flag neither step.

## One-way ledges look like planks (Nguyen Bui, 2026-12-30, "Plank look")

No layout keeps the low step's east end out of reach.
- The ring swing sets Hopmaru down on that step, which pins it about 2 cells over the lever floor and right beside it.
- So a jump from the lever floor's west edge lifts his head up through the step's end, up to about 15 px over its top (31 px past its underside), while his feet stay about 17 px under it. He can't land there, and the Hook is still required.

The root confusion is that one-way ledges are drawn in the same stone as solid floor. So:
- Every one-way ledge in chapter 4's mazes (`-` cells: the stair steps and the Hook-down ledges) is drawn as wooden planks in the prison palette, not stone. Going down or up through one then reads as intended. 4-8's cracking ledges keep their own look.
- For the stair, "no one can touch them from below" becomes "no one lands on them from below". Only the low step's east end, poked from the lever floor, is accepted.
- The rule `jumpable_ledges` also checks the column beside a ledge run's end. The only cell it may flag is that accepted end at 4-7 col 43 row 29; any other flagged cell fails.

## Left to the builder

- The exact redraw of each climb top and the stair.
- How each gate keeps its one-way job.
- The route bot's routes and the level comments that describe the lit way.
- The comments must keep describing the level as it is.
