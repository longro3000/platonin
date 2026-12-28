# Decision: The deep prison mazes (4-6, 4-7), the Super Guard (4-8) and Kasumi

Date: 2026-12-21

## Context
Chapter 4's prison needed to go deeper after the first batch's playtest ("a maze is too easy and shallow"), and its
bottom needed the semi-boss who frees a sidekick. The spec is
`docs/superpowers/specs/2026-12-20-chapter-4-prison-depths-design.md`; its "Calls made" section is the authority for
the fight. Two rulings came from Nguyen Bui while building (2026-12-26 and 2026-12-27).

## Decision

### The deep mazes (4-6 The Deep Cells, 4-7 The Oubliette)
- **Deep-maze rules are checked by `tools/levels/maze_route.py`** for every spec marked `"deep": True`:
  - the gates block the goal while shut;
  - a needed lever sits off the lantern path;
  - the full route (levers pulled in the spec's `lever_order`) changes vertical direction at least 3 times and
    horizontal at least 2;
  - the maze holds a true loop;
  - with the gates shut, no reachable cell strands Hopmaru: from every one he can get back to the start or reach a
    lever.
  Reason: "deep" was a feeling; a route model turns it into rules that fail loudly when a maze goes shallow or a
  gate trap strands him.
- **The route model matches the Hook's real behaviour.** It stands on a one-way ledge's slab, and follows the Hook
  down through a see-through ledge. Grid `-` ledges are see-through to the Hook (`Player.SEE_THROUGH_GROUP`).
  Reason: a model that disagrees with the game proves nothing.
- **4-7 has a required pit (the oubliette),** left only by Up + Hook with a plain held swing. A rock lip over the pit
  stops kick chains (wall kick, air dash, wall kick). Kick chains are untaught, so they are never a required move.
  `tests/e2e/pit_escape.gd` proves the pit cannot be left without the Hook. Reason: 4-7 teaches the Super Guard
  arena's trick (jump, then Up + Hook), and a required move must be the only way out.
- **Level specs gain two keys:** `deep` (hold the maze to the deep rules above) and `hints` (control-text labels
  standing on a cell's floor, e.g. 4-7's "Down + Hook from above, jump then Up + Hook to get back up").

### The Super Guard and his arena (4-8 The Jailer's Pit)
- **A strike always leaves Hopmaru where Up + Hook works.** Plinths at each wall's foot keep the guard out from under
  the ledges. Reason: the fight must never strand the player on the floor with no ring.
- **A strike counts only when the Hook was thrown from a ledge** (Nguyen Bui's call, 2026-12-28). The hurtbox
  reads the see-through ledge the Player passed through as the Hook fired (`Player.hook_through()`); a Hook thrown
  from the floor, a plinth (a plain platform, not a ledge) or the top of a jump is blocked like a side Hook. Reason:
  a jump from the floor lifts Hopmaru above the helmet's top, and a floor bot won with jump-then-Hook strikes without
  ever standing on a ledge.
- **The way back up is "jump, then Up + Hook"** (Nguyen Bui's call, 2026-12-26). Standing still on the floor, the Hook
  cannot reach a ring while keeping 5 ledges. Reason: it matches 4-7's lesson and keeps the arena tall.
- **He wakes from every stagger into a charge** at Hopmaru's wall (Nguyen Bui's call, 2026-12-27). A strike during
  the wake-up does damage but does not stagger him again. Reason: a fast player could keep striking him the
  moment each stagger ended, stun-locking him so he never charged and no ledge ever cracked.
- **The map's eight stops (4-4 to 4-8) are spaced so all fit clear of the corner chapter labels.**

### Kasumi
- **An original kunoichi:** plum, navy and gold with a mist scarf.
- **Freed by the cage ending;** she then retraces Hopmaru's path (a recorded trail, about 0.5s behind).
- **The card reads "Kasumi joins you!"** and teaches no skill. Reason: the semi-boss frees a sidekick, not a skill;
  her real role is decided later.

## Rationale
Rules that a script checks keep the mazes honest as they get harder, and real-input probes keep the fights fair: the
two exploits found late (the kick-chain escape and floor-standing Hook reach) were both invisible to model-based
tests and caught by playing the real inputs.

## Alternatives Considered
- Letting the Hook reach rings from the floor: rejected, it removes the need for the jump-then-hook lesson.
- Letting a fast player keep the Super Guard stunned: rejected, it skips phase 2's crumbling ledges.
- Making kick chains a legitimate way out of the pit: rejected, they are never taught.

## Consequences
- 4-6 and 4-7 are held to rules that later prison mazes can reuse by setting `deep`.
- The Super Guard's rhythm is strike, back up, he charges, move; tuning lives in `resources`/`SuperGuardTuning`.
- Kasumi follows only in 4-8 for now; later levels need her to follow across levels.

## Related Code
`tools/levels/maze_route.py`, `tools/levels/make_chapter4.py`, `tests/e2e/pit_escape.gd`,
`scripts/super_guard*.gd`, `scripts/kasumi.gd`, `scripts/kasumi_cage.gd`, `scripts/follow_trail.gd`,
`tests/e2e/super_guard_bot.gd`, `tests/e2e/beat_boss.gd`, and the spec named above.
