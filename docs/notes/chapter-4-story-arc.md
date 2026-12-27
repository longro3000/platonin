# Chapter 4 story arc (noted, not designed yet)

Nguyen Bui's outline for the rest of chapter 4, noted on 2026-12-19. Each part still gets its own design talk before
anything is built.

## Part one: the prison

- The prison levels lead to a **semi-boss** at the bottom of the prison. The semi-boss fight has **two phases**.
- Beating the semi-boss **frees a fellow ninja** held in the prison. He joins Hopmaru as a **sidekick**.
- At first the sidekick only **moves along with Hopmaru**. His real role (fighting, helping with puzzles, anything
  else) is decided later.

## Part two: the temple

- Hopmaru and the sidekick climb back up to the **temple on the ground level**, then up to the **top of the temple**.
- The **final boss of chapter 4** waits at the top.

## Settled on 2026-12-20

- Chapter 4 stays one chapter of **12 levels**:
  - 4-1 to 4-3: outside the temple (built).
  - 4-4 to 4-7: the prison, going down (4-4 to 4-7 built).
  - 4-8: the semi-boss, two phases. Beating him frees the sidekick (built).
  - 4-9 to 4-11: the climb **inside the temple** to its top.
  - 4-12: the final boss at the top. **He teaches the chapter's skill.**
- Each part has its own background, so the chapter reads as three places: outside the temple, the temple prison,
  then the temple's inside on the way up.
- The temple's inside has **more guards** than the outside.
- 4-7 teaches the semi-boss arena's trick; 4-11 teaches the final boss arena's trick.

- The semi-boss is the **Super Guard**: a spear charge plus the temple monk's block. Hopmaru deals real damage only
  with the Hook from above (Down + Hook from a ledge), then swings back up on a ceiling ring (Up + Hook). On the
  floor with him, Hopmaru only chips him with shuriken and risks the charge.
- **Phase 2:** his charges crack the arena walls and the ledges crumble one by one, so Hopmaru leans more and more on
  the rings.

## Open

- What the final boss is and the skill he teaches.
- The sidekick's look and name; his role stays "moves along with Hopmaru" for now.
- Which guards fill the temple's inside, and how its levels are laid out.

These notes change the plan in `docs/superpowers/specs/2026-12-10-chapter-4-temple-prison-design.md`, which still
puts one chapter boss at 4-8.

## Batch 1 playtest (Nguyen Bui, 2026-12-21)

- Maze size is good for now; later chapters may go bigger.
- Guard toughness and lost-run packs are about right.
- "It's not that dark": a future chapter may be fully dark.
- Gates, camera changes and the lever and spear art are fine.
- "A maze is too easy and shallow": 4-6 and 4-7 must be deeper (see the prison depths design).

## Piece 1 built (2026-12-27)

- 4-6 The Deep Cells and 4-7 The Oubliette (a required Hook pit) are built, with 4-8 The Jailer's Pit: the Super Guard.
- The sidekick is **Kasumi**, an original kunoichi (plum, navy and gold, mist scarf). She follows about 0.5s behind,
  retracing Hopmaru's path; her role stays "moves along with Hopmaru".
- Still open: the temple climb (4-9 to 4-11), the final boss and his skill, and Kasumi following past 4-8.
- See `docs/decisions/2026-12-21-cube-hopper-super-guard-and-kasumi.md`.
