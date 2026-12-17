# Decision: The temple prison (4-4 and 4-5), breakable walls, levers, spear guards and text-grid mazes

Date: 2026-12-10

## Context
Chapter 4's second batch moves the temple underground: a prison of dark mazes that bend left, right, down and up, with
a new foe (the spear guard in packs), levers and iron gates, and a darkness the player follows lanterns through. It
also had to settle how secrets are hidden. The earlier "false wall" was an invisible shape the player could not tell
from a plain wall; the maze needed walls that read as breakable at a glance. The spec is
`docs/superpowers/specs/2026-12-10-chapter-4-temple-prison-design.md` (in the game repo).

## Decision
- **Breakable walls replace hidden gates' false walls.** A `BreakableWall` is solid until two katana hits (slash, spin,
  dash slash, spear charge) or one Dive Strike break it; shuriken and the Hook only clink. It looks weak (bold cracks,
  chips, rubble, a warmer tint), says what it hides (`hides`: a gate, a secret heart or a shortcut), stays open for the
  run, and a reset or a lost run restores it. Every false wall in chapters 1 to 4 became one. 4-5 hides its gate behind
  one.
- **Packs on lost runs.** A level holding prison guards gains whole packs of three from lost runs, not a copy of one
  foe: each lost run duplicates the first pack one `PACK_STRIDE` further behind the one before it, as a pack of its own
  (its own turns), up to `MAX_EXTRA_PACKS` = 2, so 3 packs in all. The HUD reads "Extra packs: N / 2". A level with no
  guards keeps the 56px copy rule.
- **The guard has 4 HP.** The spec said 2, but the agreed behaviour was "two katana hits" and the katana does 2 damage,
  so 2 HP was one hit and a single Dive Strike burst felled a whole pack. At 4 HP a sneak attack (double damage) still
  fells him, and a Dive Strike halves a pack. A Hook strike wounds and staggers him for 1.0s
  (`PrisonGuardTuning.hook_stagger_time`) and his whole pack holds its strikes while he is staggered; Hopmaru's bounce
  leaves him unhurt. Guards on one floor keep about 32px apart while chasing, packmates or not, so the line of spears
  stays readable and an extra pack waits behind the first instead of standing on it.
- **Mazes are drawn as text grids.** `tools/levels/maze_grid.py` parses a grid (one character per 64px cell: rock, ledge,
  breakable wall, gate, lever, guard, foes, lantern, ring, crate, start, goal) and `make_chapter4.py`'s `grid_level`
  writes the scene. `-` cells are one-way ledges (`Platform.one_way`). Breakable walls are written before foes so foes
  stay visible inside an opened wall; every `P` group gets its own pack name. Fixtures (`tests/fixtures/*.tscn`) come
  from the same generator.
- **The gate hold does not pause the tree.** When a pulled lever's gate is out of view, `Level.hold_for_gate` disables
  the level node (foes, projectiles, timers and Hopmaru stop; he is made unhurtable) while only the camera and the gate
  stay `PROCESS_MODE_ALWAYS`. The camera pans there (`PAN_TIME`), holds 0.7s while the gate rises, pans back, and play
  resumes where it stopped. The disable is deferred to the end of the frame because a pull lands inside a physics
  callback.
- **Darkness.** 4-4 is 0.4 and 4-5 is 0.6 (batch two is planned at about 0.75 and 0.9). Lanterns are unshaded, burn
  brighter than drawn, and their glow energy is 0.4 plus the darkness.
- **Camera.** A ceiling directly over Hopmaru is no ledge to peek at, unless it is a one-way ledge. The peek never puts
  the view further than `max_peek` from him, even where camera limits already hold it; this trims peeks in limit-held
  levels in every chapter (3-1's walkway peek is about -75.5).
- **Prison rule tests.** A way around every guard post (a post also blocks the open cells above it, up to rock); a way
  around every breakable wall, except a wall that hides the gate, which must be the only way to it; every prison level
  after 4-4 makes Hopmaru climb; levers stand at least about 120px apart (a katana arc); every guard has a pack name;
  extra packs stand on floor inside the enclosure.
- **The route bot** travels both ways (a per-step `heading` route key), pulls levers, waits through the gate hold, and
  waits at a gate only while its lever is pulled. Its pack answer is to jump the front guard and Dive Strike the middle
  one.

## Rationale
- A wall that announces itself keeps the secret a discovery of "I can break that" rather than of "I walked into the
  wall", and one wall type serves secrets, shortcuts and gates.
- A pack is the guard's identity (a line of spears with one strike at a time); a lost run that adds a single copy would
  not change how a fight with him plays, and a pack does.
- 4 HP preserves the "two hits" promise made to the designer over the spec's number, and keeps the Dive Strike answer
  partial instead of total.
- A text grid shows the maze's shape in the source, so a reviewer can read the level; rules over the grid (a way around
  every post and wall) catch a bent single corridor, which is the anti-goal of a maze.
- Never pausing the SceneTree keeps tests that share it safe, and a level-wide disable freezes everything the level
  owns with no per-node bookkeeping.

## Alternatives Considered
- **Keeping false walls beside breakable ones:** two kinds of secret wall, one unreadable. Rejected.
- **One extra guard per lost run:** reuses the old rule, but a guard alone is no pack. Rejected for whole packs, capped
  at 3 in all so a long losing streak stays beatable.
- **2 HP guards as the spec said:** one katana hit, and one Dive Strike felled a pack. Rejected.
- **Coordinate-listed mazes like chapters 2 to 4's first levels:** unreadable for a maze, and hard to check for ways
  around a post. Rejected for grids; the old levels' output stayed byte-identical.
- **Pausing the tree (`get_tree().paused`) for the gate hold:** would freeze tests that share the tree. Rejected.
- **Spawning guards in a route rule that only walks one corridor:** replaced by blocking each post's cells and each
  breakable wall in turn and requiring the goal to stay reachable.

## Consequences
- Open for the playtest: whether guards behind a gate that blocks their sight ignore Hopmaru in a way that reads oddly;
  the guards' retreat and patrol bounce under pack spacing; whether 4-5 at 0.6 darkness is too dark.
- Only upright iron gates exist; a horizontal floor grate needs a gate variant if a later layout wants one.
- The camera change touched every chapter's limit-held peeks; the tests pin 3-1's new value.
- A rope ninja in a grid needs rock exactly 3 cells above his floor; a level has at most 4 levers (marks 0 to 3).
- Batch two (4-6, 4-7) and the boss 4-8 build on the grid, the rules and the bot's heading.

## Related Code
- `scripts/breakable_wall.gd`, `scenes/breakable_wall.tscn`, `scripts/lever.gd`, `scripts/iron_gate.gd`
- `scripts/prison_guard.gd`, `scripts/prison_guard_tuning.gd`, `resources/prison_guard_tuning.tres`,
  `scripts/guard_pack.gd`
- `scripts/level.gd` (`hold_for_gate`, `_bring_extra_packs`, `_darken`), `scripts/shake_camera.gd`, `scripts/ledge_peek.gd`
- `tools/levels/maze_grid.py`, `tools/levels/make_chapter4.py` (`grid_level`, the 4-4 and 4-5 grids)
- `tests/integration/test_chapter_levels.gd`, `test_lever_gate.gd`, `test_lost_run_packs.gd`, `test_grid_maze.gd`
- `tests/e2e/route_bot.gd`, `routes.gd`, `maze_course.gd`, `lever_gate.gd`, `guard_pack.gd`
