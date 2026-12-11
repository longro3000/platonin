# Chapter 4, part two: the Prison Under the Temple (design)

Date: 2026-12-10. Agreed with Nguyen Bui in a design Q&A after playing 4-1 to 4-3.

## Intent

4-3 took Hopmaru into tunnels inside the mountain. The rest of chapter 4 goes further down, into a **prison carved
under the temple**. Each level is deeper than the last, and each is a **maze that runs in every direction**, not a
left-to-right course. Bands of tunnel are stacked on top of each other and joined by wall-jump shafts and drops, and
there is more than one way through.

What makes it fun is **exploring**: finding your own way, spotting what's hidden and breaking into it. The prison
also brings a foe whose strength is **numbers**: spear guards who fight in packs.

Nguyen Bui's layout reference was a dense cave-maze screenshot. We take its **platform structure** (stacked tunnel
bands, shafts, open chambers, several routes), not its theme, look or art.

## Goals

- **Breakable walls across the whole game.** A distinct cracked, crumbling wall that says "something is behind me".
  You break it to get through. It replaces every walk-through false wall in chapters 1 to 4, and the old "40-60% of
  levels hide their gate" rule goes.
- **Lever and iron gate.** Hitting a lever raises an iron gate somewhere else in the maze, and the gate stays up.
- **Prison guard.** A spear foe who is weak alone and fights in **packs of 3**. Losing a run on a level with guards
  adds another pack, up to **3 packs**.
- **Maze levels drawn as text grids.** The prison levels are drawn one character per tile and generated into scenes.
- **The test bot travels in any direction.** Everything it does heading right, it can also do heading left, and it
  climbs and drops through mazes.
- **Four prison levels, 4-4 to 4-7, built in two batches**, with a playtest in between. The chapter boss follows at
  4-8.

## Non-goals

- **No boss yet.** The chapter 4 boss is designed together with Nguyen Bui after batch 1 is played, as every boss has
  been. 4-7 teaches the boss arena's gimmick, so 4-7's details wait for the boss design.
- **No changes to the 4-1 to 4-3 layouts or the chapter map's look.** Nguyen Bui: "the map is much much better, keep
  it this way". Only their false walls become breakable walls, and the map gains stops for the new levels.
- **No reinforcements during a level.** Extra guard packs come only from lost runs, never mid-run. A pack marching in
  mid-level was offered and turned down.
- **No new player skill.** Hopmaru gets through the prison with what he has; the boss teaches the next skill.
- **No climbing vines** (still saved for a later chapter).
- **No copy of the reference image's look**, and no copy of the guard photo. Guard art is original pixel art that
  borrows the outfit.

## Anti-goals (would make this a failure even if it works)

- **Getting lost with no way to tell where to go.** A player who stops exploring must always be able to follow the
  lit lanterns to the gate.
- **A breakable wall that looks like an ordinary wall.** The whole point is that you spot it at a glance.
- **A lever whose effect you can't see.** When an iron gate opens, the player must see it open.
- **A guard pack you can only beat by trading hits.** Jumping over, hooking one, a Dive Strike into the middle, or a
  sneak attack must all work.
- **A "maze" that is one corridor bent into a zigzag.** Every prison level has at least two real routes or branches.
- **Dead ends that cost minutes.** A wrong turn costs seconds and usually pays off (a shortcut or a breakable wall).

## Constraints

- **Stack:** Godot 4.7 and GDScript, TDD throughout. Pure rule classes get unit tests, scenes get integration tests,
  and headless e2e bots play the levels. Everything runs through `./run_tests.sh`.
- **Art:** text pixel grids in `art/`, registered in `scripts/sprite_builds.gd`, like every other sprite.
- **Chapter rules that still hold** (`tests/integration/test_chapter_levels.gd`):
  - Never fewer enemies than the level before. 4-3 has 12, so 4-4 has at least 12, a guard pack counting as 3.
  - Gates are guarded by several foes.
  - Mixed foe groups and hazard combos.
  - `foe_pace` stays 0.65 for all of chapter 4. Deeper levels get harder through layout and guard packs, not pace.
  - One secret heart per chapter. Chapter 4's is already in 4-2, so the prison levels have none.
  - Every required Hook gap is beyond the no-Hook reach, and pressing I a little early makes every required swing.
- **Rule removed:** the 40-60% hidden-gate share (`tests/integration/test_hidden_gates.gd`). It is replaced by
  breakable-wall rules (below).
- **Rule changed:** a lost run on a level with guards adds a guard pack instead of one extra foe (see the guard).
  Levels without guards keep today's rule.

## Approaches (how it gets built)

- **A. Everything in one batch.** All the parts and all four levels at once. It's the quickest to a finished
  chapter, but any layout or guard problem gets copied into four levels before anyone plays one.
- **B. Two batches with a playtest between (chosen).**
  - Batch 1: the breakable wall across the game, the guard and his packs, the lever and iron gate, the bot learning
    any direction, the text-grid generator, and 4-4 and 4-5.
  - Nguyen Bui playtests, then the boss design Q&A.
  - Batch 2: 4-6 and 4-7, tuned from the playtest.

  This is how chapters 3 and 4 have gone.
- **C. The breakable wall shipped alone first**, then the prison. It's playable sooner, but it costs an extra round
  trip for a small change.

Nguyen Bui picked B, and the text-grid mazes.

## The pieces

### Breakable wall (replaces the false wall everywhere)

- **Look.** A section of wall in the surrounding style (stone, cave, temple and so on), but unmistakably weak:
  - bold cracks, a few blocks visibly loose or missing chips;
  - a small rubble pile at its foot;
  - a slightly different tint from the wall around it.

  The same "crack language" appears in every style, so a player who learns it once spots it everywhere.
- **What breaks it.**
  - It is solid until broken.
  - Katana hits break it: slash, spin, dash slash and spear charge each count as one hit. It takes **2 hits** (my
    call).
  - A **Dive Strike** breaks it in one, which is how a breakable block in a floor is broken from above.
  - Shuriken do not break it. "It takes a blade" is one clear rule.

  Each hit shows it (shake, dust and a deeper crack), so the first hit never looks like it did nothing.
- **Once broken.** It crumbles with dust and debris and leaves the opening clear for the rest of the run. A reset or
  a lost run restores it.
- **Where it goes.**
  - Every existing `FalseWall` becomes one, in 1-4, 2-1, 2-2, 3-1, 3-2, 3-4, 3-5 and 4-2.
  - This covers the hidden gates and the secret hearts. Each keeps its place and its chamber.
  - The old cracked/uncracked difference disappears, because every breakable wall now looks breakable.
- **Built from.** It builds on the existing `Breakable` prop (crates), which already takes katana and shuriken hits
  and stops blocking once smashed. It needs a "no shuriken" setting and a wall look. `FalseWall` and its tests are
  retired.
- **Rules (replacing `test_hidden_gates.gd`).** These are tested in every level that has a breakable wall:
  - the wall is solid before it's broken;
  - it opens onto something: a gate, a secret heart or a shortcut;
  - in an e2e, the bot breaks one with real keys.

### Lever and iron gate

- **Iron gate.** An iron portcullis that fills a tunnel or a shaft. It is solid, and you can see through its bars.
  When opened, it rises over about 0.6s and stays up.
- **Lever.** It sits on a wall. One katana hit pulls it, it snaps over, and it stays pulled. Each lever opens one
  named gate. A lever and its gate share a small painted mark, so you can tell which lever goes with which gate
  when a level has several (my call).
- **Seeing the effect.** If the gate is off screen when its lever is pulled, the camera pans to it, holds while it
  rises, and pans back. That takes about 1.5s, and Hopmaru can't be hurt meanwhile. If the gate is on screen, there
  is no pan.
- **Teaching it (Nguyen Bui).** In the first level that has a lever (4-4), the lever sits right beside its iron gate,
  both on screen together, so the player learns what a lever does by seeing it. Later levels put levers far from
  their gates.

### Prison guard (spear)

- **Look.** Original pixel art borrowing the outfit from Nguyen Bui's reference photo: a dark lacquered chest plate,
  blue cloth under the armour, a helmet with a small crescent crest, and a long wooden spear, held upright at rest
  and levelled to attack. He reads as a guard, not a samurai.
- **Alone, he is weak.**
  - **4 HP: two katana hits** (the katana does 2). A sneak attack still one-shots him, as with every foe.
  - His spear thrust reaches **about 110px**, further than the katana.
  - He follows the usual wind-up, attack and recovery rhythm at chapter pace.
- **Together, they are dangerous.**
  - Guards come in a **pack of 3** standing in a line.
  - **They take turns:** only one guard per pack winds up or thrusts at a time. When he recovers, the next steps in.
    You can't just stand and trade blows with the front guard.
  - **They notice together:** when one spots Hopmaru, the whole pack does.
  - Answers: jump over the pack, hook one from above or the floor, Dive Strike into the middle, sneak up from behind,
    or thin it with shuriken from range.
- **Lost runs.**
  - Every prison level starts with **one pack** at a guard post.
  - Each lost run on that level adds **another pack** behind the first, on the same floor, up to **3 packs (9
    guards)**. After that, losing adds nothing more.
  - In levels with guards, this **replaces** the one-extra-foe rule, so the two penalties never stack.
  - The banner reads "Run lost - another guard pack joins this level".
  - A rule test checks that each guard post's floor has room for 3 packs.
- **Tuning** lives in a resource like the other foes' (`resources/*_tuning.tres`), so the playtest can change numbers
  without touching code.

### Mazes drawn as text grids

- **How it works.** The prison levels are drawn as text in the level generator, one character per tile. The
  generator merges runs of wall characters into platforms and places objects from letters. This is a sketch of the
  idea; the builder settles the exact legend:

  ```
  ##########################
  #L|...#........S.....G...#
  #.##..#..####..###..####.#
  #.#...#..#..........#....#
  #.#.###..#..PPP.....#..B.#
  ```

  Here `#` is wall, `L` a lever, `|` an iron gate, `PPP` a guard pack, `B` a breakable wall and `G` the goal gate.
- **Why.** Written as coordinates, a maze is hard to read and harder to fix. A grid is what you play, so a reviewer or
  a playtest fix reads straight off it.
- 4-1 to 4-3 stay as coordinate specs. Only the prison levels use grids.

### The test bot travels in any direction

- **Today** the route bot runs right, can double back with `turns`, and climbs wall-jump shafts. But it only deals
  with rope ninjas, bending bamboo and crates while heading right, and the required-Hook-gap rule test only looks for
  gaps crossed going right.
- **Batch 1 makes every bot move work heading left as well.** That covers jumps, dashes, hooks, hook drops, crates,
  rope ninjas, bamboo and breakable walls. The bot also learns to drop down shafts on purpose, to pull levers, and
  to wait out a gate rising. The Hook-gap rule test checks gaps crossed either way.
- **Guard packs:** the bot needs a tactic that beats a pack without trading hits, such as a jump-over plus a Dive
  Strike.
- **Every prison level has a full route** in `tests/e2e/routes.gd`, and the chapter e2e plays 4-1 through the last
  built level from the map.

### The prison look

- **New platform style PRISON:** dressed, damp stone blocks, darker than temple stone. It is appended to the
  `Platform.Style` enum, which only ever grows.
- **Darkness:**
  - Each level is darker than the last.
  - The backdrop has no sky: deep rock, iron bars, chained cells and hanging chains in the background.
  - Hopmaru, foes, levers, gates and breakable walls must always read clearly against it, which is checked in renders.
- **Lanterns mark the main path.** Lit lanterns stand at each junction on the main route, on the branch that leads
  on to the gate. Side routes stay dark. A player who is lost follows the light.

### Settled for the builder (my calls, after a builder's read of this design)

- **Height, falling and the camera.**
  - Each prison level is enclosed in rock on all four sides, and its camera limits are the maze's bounds.
  - `kill_y` sits below the maze bottom per level, as 4-3 already does with its deep values. Drops and shafts are
    free: there is no fall damage.
  - The only pits are designed ones (a gap above spikes or a chasm), and they work as pits do today: a heart, then
    back on safe ground.
- **Breakable wall shape.**
  - Each breakable wall is one sized rectangle that breaks as a whole unit, with a single hurtbox covering it.
  - Two kinds:
    - **Upright walls**, broken by katana hits from either side.
    - **Floor blocks**, broken by a Dive Strike from above, or by katana hits from the side when Hopmaru stands
      level with them.
- **Retrofitting the 8 levels.**
  - Each wall keeps its chamber and roughly its place. The builder may nudge a wall or its size so a face is in
    katana reach from where the player arrives. Nothing else in those levels changes.
  - The bot breaks walls the way it smashes crates: as it meets them, with no new route step unless a level needs
    one.
- **Guard posts and extra packs.**
  - A guard post carries a facing (`1` or `-1`). Extra packs stand behind the first, on the side away from where the
    pack faces.
  - The count reuses the existing per-level lost-run counter. In guard levels it is capped at 2 extra packs (3 in
    all) instead of the level's foe count.
  - In the grid, a guard post reserves a straight floor run long enough for 3 packs, which a rule test checks.
- **The bot against packs.** It must clear every prison level from the map with at least 3 of 5 hearts left. Generic
  combat may do it, but if it can't, the bot gets a pack tactic (a jump over the pack plus a Dive Strike).
- **The lever** is pulled by the same hits that break a wall (katana moves and the Dive Strike), never by shuriken.
  "It takes a blade" applies to every prison mechanism.
- **The camera pan.** The whole level holds still while the camera pans to an opening gate: foes, projectiles,
  timers and Hopmaru alike. Then play resumes exactly where it stopped. A foe mid-attack finishes that attack after
  the pan.

## The levels

All prison levels use the text grid. Each is **about 2-3 screens tall and 3-4 screens wide**, has at least two real
routes, lit lanterns on the main path, one or more guard packs, and its gate anywhere: up, down or back to the left.

### Batch 1

**4-4 (first prison level): the smallest maze, where the lever is taught.**
- About 2 screens tall and 3 wide.
- The **first lever sits right beside its iron gate**, both on screen.
- One guard pack.
- A breakable wall that opens a shortcut.
- At least 12 foes, mixing guards with chapter 4's monks, archers, samurai and rope ninjas.

**4-5: a bigger, deeper maze.**
- A **lever far from its gate**, so the camera pan shows the gate opening.
- Two routes that rejoin.
- Its goal gate behind a breakable wall.
- At least as many foes as 4-4.

### Batch 2 (after the playtest and the boss design)

- **4-6:** deeper again, with two levers whose marks tell them apart.
- **4-7:** the deepest prison level. It also teaches the boss arena's gimmick, so its details wait for the boss
  design.

## Calls made in writing this (for Nguyen Bui to check)

- **Breakable wall:** 2 katana hits or 1 Dive Strike. Shuriken bounce off it.
- **Lever and gate:** a lever and its gate share a painted mark, and the camera pans to an off-screen gate for about
  1.5s.
- **Guard:** 4 HP (two katana hits), a spear reach of about 110px, and only one thrust per pack at a time.
- **The prison look:** a new PRISON platform style, and each level darker than the last.
- **Chapter rules:** chapter 4 keeps `foe_pace` 0.65 throughout, and the "never fewer enemies" rule carries on from
  4-3's 12. That makes even the teaching maze, 4-4, busy.
- **Unchanged levels:** 4-1 to 4-3 stay coordinate-built. Only their false wall (4-2's) becomes a breakable wall.

## What's left to the builder

- The exact grid legend and tile size.
- Level titles.
- The exact crack art per style.
- Guard frame timings.
- The camera pan's easing.
- How the pack's turn-taking is coded, for example a small pack coordinator.
- Exact maze layouts, within the rules above.
- Whether the breakable wall extends `Breakable` or wraps it.

## After batch 1

1. Nguyen Bui playtests 4-4 and 4-5: the maze size, the guard packs, the lever, and how readable the breakable walls
   and the darkness are.
2. Design the chapter 4 boss together (a new skill as the reward).
3. Build batch 2 (4-6 and 4-7), then the boss at 4-8.
