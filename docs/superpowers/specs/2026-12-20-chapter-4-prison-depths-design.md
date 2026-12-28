# Chapter 4, piece 1: the Prison Depths, the Super Guard and Kasumi (design)

Date: 2026-12-20. Agreed with Nguyen Bui in a design Q&A after the controller work.

## Intent

Chapter 4 is one chapter of **12 levels** in three places, each with its own background:

| Levels | Place | Status |
|---|---|---|
| 4-1 to 4-3 | Outside the temple | Built |
| 4-4 to 4-7 | The temple prison, going down | 4-4 and 4-5 built |
| 4-8 | The **Super Guard**, a two-phase semi-boss at the bottom of the prison. Beating him frees **Kasumi** | This design |
| 4-9 to 4-11 | Inside the temple, climbing to its top, with more guards than outside | Piece 2 |
| 4-12 | The chapter's final boss at the top of the temple. He teaches the chapter's skill | Piece 2 |

The work is split in two (Nguyen Bui agreed). **This design is piece 1**: 4-6, 4-7, the Super Guard at 4-8, and
Kasumi following Hopmaru once she is free. Piece 2 (the temple climb and the final boss) gets its own design talk,
and the final boss is designed together with Nguyen Bui as every boss has been.

The Super Guard fight is about **striking from above and getting back up**. On the floor he is a wall; from a ledge he
is a target. Nguyen Bui: the playstyle is "quick sneaking attack from above and then retreat to the top as fast as
possible".

This design extends `docs/superpowers/specs/2026-12-10-chapter-4-temple-prison-design.md` (batch 1). Everything that
spec says about prison levels (text grids, levers and gates, guard packs, breakable walls, lanterns, darkness, the
bot) still holds for 4-6 and 4-7 unless this document says otherwise.

## Goals

- **4-6 and 4-7**, the last two prison levels going down. 4-7 teaches the Super Guard fight's loop.
- **The Super Guard at 4-8**, a two-phase semi-boss with a charge and the monk's block, hurt for real only by a Hook
  from above.
- **Ledges that his charge breaks**, for phase 2.
- **Kasumi**, a kunoichi friend held in a cage in the arena. Beating the Super Guard frees her, and she follows
  Hopmaru to the exit by retracing his steps.
- Chapter 4 grows to 8 levels, each with a map stop.

## Non-goals

- **No new player skill.** The Super Guard teaches nothing. The final boss at 4-12 teaches the chapter's skill.
- **Kasumi does nothing but follow.** She doesn't fight, can't be hurt, and doesn't count for anything yet. Her role
  is decided later (Nguyen Bui: "let's make him move along with us first, then we will think about his role later").
- **No temple interior, no 4-9 to 4-12.** That is piece 2.
- **No new foe type in 4-6 or 4-7.** They use the foes chapter 4 already has.
- **No copy of any existing character.** Kasumi is original pixel art. Nguyen Bui's outfit reference was a
  fighting-game character, so we took only the general idea (a confident kunoichi friend) and none of that design.

## Anti-goals (would make this a failure even if it works)

- **Camping wins.** If Hopmaru can sit on a ledge forever with nothing to fear, phase 2 failed.
- **The floor wins.** If trading blows on the floor is as good as the loop, the fight lost its point. The floor must
  work, slowly and riskily, never well.
- **An unreadable rule.** A player whose side Hook or katana is blocked must see and hear that it was blocked, the
  same block flash the monk shows.
- **A fight with no way to stand.** The last ledge never breaks.
- **Kasumi in the way.** She never blocks a hit, a Hook, the camera or the player's view of a foe, and nothing can
  hit her.
- **A sidekick who gets stuck.** She never stands still while Hopmaru walks away.

## Constraints

- **Stack:** Godot 4.7 and GDScript, strict TDD. Pure rule classes get unit tests, scenes get integration tests, and
  headless e2e bots play the levels with real input. Everything runs through `./run_tests.sh`, and its output stays
  pristine.
- **Art:** text pixel grids in `art/`, registered in `scripts/sprite_builds.gd`, like every other sprite. Hopmaru is a
  16x16 cube ninja; Kasumi matches that size and shape.
- **Chapter rules that still hold** (`tests/integration/test_chapter_levels.gd`):
  - Never fewer enemies than the level before (boss levels excepted, as today). 4-6 has at least as many as 4-5.
  - `foe_pace` stays 0.65 for all of chapter 4.
  - One secret heart per chapter, already in 4-2.
  - Every required Hook gap is beyond the no-Hook reach, and pressing I a little early makes every required swing.
- **The chapter's `boss_level` stays empty.** It names the chapter's final boss, who waits at 4-12 (piece 2). The
  Super Guard's level is a level with a `BossArena`, which `level.gd` already handles on its own.
- **Controls:** every prompt goes through the `Controls` templates (`{hook}`, `{move_down}` and so on), so it reads
  right on keyboard and pad.

## Approaches (how it gets built)

**The Super Guard.** One sensible way, and Nguyen Bui agreed: build him like the Gate Warden and Kagari.

- A `Boss` subclass with a pure brain class of its own (like `WardenBrain` and `KagariBrain`), unit tested without
  the scene.
- His guard is a pure rules class in the style of `MonkGuard`.
- `BossArena` already ends a fight without teaching a skill when the boss's `skill` is empty. It learns to open a
  cage instead.
- *Rejected:* a scaled-up `TempleMonk` enemy with a level script for the phases. It loses the boss bar, the intro,
  the name card, the phase signals and the rage-on-lost-run rule that every boss has.

**How Kasumi follows.** Nguyen Bui picked option 1.

1. **She retraces his steps (chosen).** She replays Hopmaru's recorded path about half a second behind him: the same
   jumps, the same swings. She has no physics, so she can never get stuck in a maze, on a gate or on a wall. She
   blinks back to him in a smoke puff after a respawn. It is simple, and her look does the work.
2. *Her own physics and a small AI.* She would look more alive, and that is what she'll need if she fights later.
   But in the prison mazes she would get stuck and blink often, and it costs much more now. It can replace option 1
   once her role is decided.

## The pieces

### The Super Guard (4-8)

**Who he is.** The prison's champion jailer: a guard far bigger than the prison guards, in the same lacquered armour
and blue cloth, with a heavy spear and a tall crested helmet. Display name **"Super Guard"** (Nguyen Bui's name for
him). His epithet is the builder's (something like "Warden of the Deep Cells").

**His guard (Nguyen Bui).** He blocks like the temple monk, but more. On the floor he is a wall.

- **Blocked from every side:** slash, spin, dash slash, spear charge and the Dive Strike. Each blocked hit shows the
  monk's block flash and does no damage. (My call: the Dive Strike is blocked too, so the one answer from above is
  the Hook, as Nguyen Bui described.)
- **Shuriken chip him for 1** from any side. That is the slow, risky floor game (Nguyen Bui: "deal little damage with
  shuriken").
- **The Hook from above** gets through. A Hook that Hopmaru throws **standing on a ledge**, **higher than the top of
  his helmet**, pulls Hopmaru onto him for `hook_strike_damage` (2) and **staggers him for about 1 second**. "Higher"
  is judged **where Hopmaru was when the Hook caught him**, not at contact: the pull always ends level with the foe (my
  call, after the builder check). A Hook thrown from the floor, a plinth or the top of a jump is blocked, however high
  the jump took him (Nguyen Bui's call, 2026-12-28: a jump from the floor clears his helmet, which let a floor game
  win without a ledge).
- **A Hook from the side** (Hopmaru not above his helmet when it caught) still pulls Hopmaru in, then is blocked with
  the block flash on contact. It does no damage, and Hopmaru drops beside him.
- The stagger does **not** open his guard: katana hits stay blocked while he staggers. The second is for getting
  away, not for a combo (my call, because a combo would make the floor pay).

**The loop (my proposal, Nguyen Bui agreed):**

1. From a ledge, **Down + Hook** pulls Hopmaru onto him: 2 damage and a stagger.
2. Within that second, **Up + Hook** catches a ring under the ceiling and swings Hopmaru back up to a ledge.

Both Hook aims were taught in chapter 3 (Kagari), so the fight tests them.

**His moves (phase 1).**

- **Charge.** A telegraphed wind-up (he levels the spear and scrapes his feet), then a run along the floor to the
  arena wall. It hits hard (more than a prison guard's thrust) and knocks Hopmaru back. He slams into the wall and is
  briefly stunned, the way the Gate Warden is. A Hopmaru on a ledge is safe from it.
- **Thrust.** When Hopmaru is on the floor close by, a quick spear thrust with a reach longer than the katana's, like
  a prison guard's.
- **Walk.** Between attacks he walks toward wherever Hopmaru is below, or under the ledge Hopmaru stands on, and
  looks up at him.
- **While Hopmaru stands on a ledge in phase 1** he waits under it, looking up. Camping is safe in phase 1, but it
  earns nothing: the only damage comes from going down (my call, after the builder check). After each stagger he
  wakes into a charge at the ledge's wall (see "He wakes from every stagger into a charge" in Calls made).

**Phase 2 (Nguyen Bui picked it): the ledges fall.**

- It starts at **half his health** (my call), with a roar like the other bosses' phase change.
- **He charges the wall under Hopmaru's ledge** whenever Hopmaru stands on a breakable ledge; when Hopmaru is on the
  floor he charges at Hopmaru, as in phase 1; when Hopmaru is on the never-breaking ledge he charges the wall under it
  too (it shakes, nothing breaks) (my call, after the builder check). This is what makes camping lose.
- His charges now **crack the arena wall** they hit. A ledge on a cracked wall shakes and **crumbles** (two charges
  into the same wall: crack, then fall; my call, so the player sees it coming).
- Hopmaru leans more and more on the ceiling rings.
- **The last ledge never breaks** (my call): one ledge, the highest, is built into solid rock and is never cracked,
  so a careful player always has somewhere to stand. It is far enough from the others that standing on it alone is
  not comfortable.
- His wind-ups get a little quicker in phase 2, as the other bosses' do.

**Numbers (my calls, all in his tuning resource for the playtest):**

- **16 HP** (a semi-boss, below the chapter bosses' 24). That is 4 Hook strikes per phase.
- Phase 2 at **half his maximum health**, so a lost run's extra health moves it with the maximum.
- Stagger after a Hook strike: about 1.0s.
- **Lost runs** make him stronger, up to his `max_rage`, like every boss (`level.gd` already does this for a level
  with an arena): each one adds a little health and shortens his wind-ups. The banner reads "Run lost - the Super
  Guard grows stronger".

### The arena (4-8)

- **A tall pit at the very bottom of the prison**, wider than a screen. The floor is his.
- **Its geometry fits the Hook's current reach** (`hook_reach` 260px, `hook_cone_degrees` 50): every ledge is within
  Down + Hook reach of the floor below it, and every ring within Up + Hook reach of where a Hook strike leaves Hopmaru
  (he bounces up a little after a strike). The Hook's reach and cone don't change, so earlier chapters' required-gap
  rules are untouched (my call, after the builder check). The pit is as tall as that allows.
- **Ledges** stand out from both side walls at two or three heights. There are 5 in all (my call), and 4 of them can
  break in phase 2.
- **Hook rings** hang under the ceiling, placed so that from wherever a Hook strike lands Hopmaru on the floor, Up +
  Hook catches a ring that swings him to a ledge.
- **Lit by braziers.** The prison grows darker level by level, but the arena is lit so the fight reads.
- **Kasumi's cage** hangs on a chain in the background, above the middle of the pit, clearly visible during the
  intro. The intro shows the Super Guard's name card, then the cage.
- **Entry:** Hopmaru comes in high, on a ledge, so his first view is the Super Guard below him: the right way to fight
  is the first thing he sees. **Exit:** a gate low in a side wall that opens on the win, leading to stairs going up
  (where 4-9 will start in piece 2). A `Goal` stands at the top of those stairs and ends the level, as in 3-7's boss
  level; Kasumi follows Hopmaru up to it (my call, after the builder check).
- `BossArena` today closes an entry gate and opens an exit gate, and fences the boss between them. This arena is
  taller than it is wide. Fitting it into `BossArena` (gate placement, the camera's limits for a tall arena) is the
  builder's.

### Ledges his charge breaks

- A ledge fixed to one arena wall. When a charge hits that wall in phase 2, the wall cracks (visible cracks in the
  breakable-wall "crack language", dust). The next charge into it makes its ledge shake and crumble away.
- A crumbled ledge stays gone for the rest of the fight. A lost run or a reset brings them all back.
- If Hopmaru stands on a ledge as it crumbles, he falls with it. There is no damage from the fall itself.
- It is a new piece, not `CrumblingFloor`: that one falls when Hopmaru stands on it and comes back. The builder may
  share code with it.

### Kasumi

**Who she is.** A kunoichi from Hopmaru's village and his friend, held in the Super Guard's cage. Original pixel art:

- The same 16x16 cube body as Hopmaru, so they clearly come from the same village.
- A **plum-purple top over a dark navy suit**, with a **gold sash**.
- **Her detail:** a **mist-grey scarf** whose long tails trail behind her, and a short tuft of hair. Kasumi means
  "mist". (A well-known fighting-game kunoichi is also called Kasumi and wears a long ponytail with a yellow ribbon,
  so Kasumi has no ponytail and no yellow ribbon.)
- A pair of **kunai** at her hip, for looks only.
- Frames: idle, run, jump/fall, swing, plus the smoke puff she blinks in with. A caged pose (sitting, holding the
  bars) for the arena.

**Freeing her.** When the Super Guard falls, the arena plays its usual slow motion and fade. Then the cage's chain
breaks, the cage drops to the floor and its door falls open, and Kasumi steps out next to Hopmaru in a smoke puff
(my call for the moment). There is no skill card. A short line such as "Kasumi joins you!" shows where the skill
card would, using the same card timing (my call).

**How she follows (Nguyen Bui picked option 1).**

- She **replays Hopmaru's path** about **0.5s behind him**: his position, facing and pose (run, jump, swing) from
  half a second ago.
- **When he stops, she stops** a short way behind him (about 20px) and doesn't walk into him.
- She has **no physics and no collision**. Nothing hits her, she hits nothing, foes ignore her, and the Hook never
  picks her.
- She **blinks back** to a spot just behind him in a smoke puff whenever Hopmaru is put somewhere without travelling
  there: a respawn on safe ground after a pit, a reset, or a level start.
- She draws **behind Hopmaru**, so she never hides him or a foe.

**Where she follows in piece 1:** only in 4-8, from the moment she is freed until the level ends. Piece 2 decides how
she appears in the temple levels and remembers that she has been freed. A replay of 4-8 frees her again.

### 4-6: deeper, two levers, the first ledges

- Deeper and darker than 4-5. A text-grid maze, at least two real routes, lit lanterns on the main path, its gate
  anywhere.
- **Two levers whose painted marks tell them apart** (from the batch 1 spec).
- **The first ledges over guard floors:** a guard pack patrols a floor with a ledge above it and a ring under the
  ceiling. Down + Hook onto a guard, then Up + Hook to the ring, is one optional way past. Going the long way round
  also works.
- At least as many foes as 4-5.

### 4-7: the deepest level, the loop taught

- The deepest and darkest prison level.
- **It teaches the drop-and-swing loop as a requirement** (Nguyen Bui: 4-7 teaches the semi-boss arena's trick):
  - At least one **required** spot where the way on is down in a pit with a guard pack, and the pit's walls are too
    tall to wall-jump out. The only way back up is Up + Hook to a ring. A lever sits in the pit, for example.
  - Several spots where a ledge over a guard pack invites Down + Hook onto one guard, then Up + Hook back up before
    the pack turns. Optional, but clearly the fast way.
- The first time it is required, a hint shows the two moves using the `Controls` templates:
  "{move_down} + {hook} from above, {jump} then {move_up} + {hook} to get back up". It names the jump because the way
  back up from the floor is jump, then Up + Hook (Nguyen Bui's call, 2026-12-28).
- At least as many foes as 4-6.

### The chapter map and data

- `resources/chapter_4.tres` lists 8 levels and 8 map stops. The three new stops continue the descent on the map
  (going down and right, in the style of the 4-4 and 4-5 stops).
- The 4-8 stop wears the boss marker (my call: a semi-boss is still a boss to the player). How `Chapter` knows which
  level is the semi-boss's is the builder's; `boss_level` keeps meaning the chapter's final boss.
- **4-8 counts as a boss level for the chapter rules** (my call, after the builder check): like the other boss
  levels, it is excepted from "never fewer enemies than the level before", and 4-9 in piece 2 counts on from 4-7.
- **Until piece 2 lands, 4-8 is chapter 4's last level**, so clearing it says "Chapter complete!" as clearing 4-5
  does today. Piece 2 fixes that by adding levels.

### The bot and the tests

- Every new level has a full route in `tests/e2e/routes.gd`, and the chapter e2e plays 4-1 through 4-8 from the map.
- **A Super Guard e2e** (like `beat_boss.gd` and `kagari_bot.gd`) beats him with real input, using the loop: Down +
  Hook from a ledge, Up + Hook to a ring, and riding out phase 2 as the ledges fall. It must win with at least 3 of 5
  hearts left.
- An e2e (or the same one) shows a side Hook and a katana hit being blocked, and a shuriken chipping 1.
- Rule tests: in phase 2 the never-breaking ledge exists and is reachable; every spot a Hook strike can land has a
  ring in Up + Hook reach that leads to a ledge; 4-7 has a required pit that can only be left by the Hook.
- Kasumi: unit tests for the follow rules (delay, stopping behind him, blinking back), an integration test that she
  appears when the Super Guard falls and follows, and that nothing can hit her or Hook her.

## Calls made in writing this (for Nguyen Bui to check)

- **The Dive Strike is blocked** by his helmet, so the Hook is the one answer from above.
- **The stagger doesn't open his guard.** It is a second to get away, not a combo window.
- **16 HP, phase 2 at half his maximum**, about a 1-second stagger, 4 Hook strikes per phase.
- **Camping:** safe but useless in phase 1; in phase 2 he charges the wall under Hopmaru's ledge.
- **He wakes from every stagger into a charge** (Nguyen Bui's call, 2026-12-27, so a quick Hook loop can't stun-lock
  him). In both phases, after the stagger and a half-second rest he winds up at once and charges the wall of the ledge
  Hopmaru is on, or at Hopmaru on the floor. A strike from that rest until the charge ends still does its 2 damage but
  doesn't stagger him again. So the fight goes strike, back up to a ledge, he charges (in phase 2 the ledge cracks),
  Hopmaru moves; phase 1's charges into a wall break nothing.
- **The "from above" check** uses where Hopmaru was when the Hook caught; a side Hook still pulls him in and is
  blocked on contact.
- **A strike counts only when the Hook was thrown from a ledge** (chosen by Nguyen Bui, 2026-12-28). A Hook thrown
  from the floor, a plinth or the top of a jump is blocked like a side Hook.
- **The arena fits today's Hook reach** (260px); the Hook itself doesn't change.
- **4-8 counts as a boss level** for the enemy-count rule, and ends at a `Goal` at the top of the exit stairs.
- **Ledges:** 5 in all, 4 of them breakable; two charges into a wall (crack, then crumble); the highest never breaks.
- **The arena:** a tall, lit pit; Hopmaru enters high on a ledge; Kasumi's cage hangs in view; the exit is a low gate
  to stairs going up.
- **Kasumi:** plum top, navy suit, gold sash, mist-grey scarf, kunai; about 0.5s behind; blinks in smoke; freed with
  a "Kasumi joins you!" card in place of a skill card; follows only in 4-8 in piece 1.
- **4-6** offers the loop as an option; **4-7** requires it once, with a hint.
- **The map:** 4-8's stop wears the boss marker, and chapter 4 says "Chapter complete!" at 4-8 until piece 2.

## What's left to the builder

- His epithet, his sprite and frame timings, his charge and thrust numbers within the rules above.
- The exact arena layout, ring and ledge positions, within the rules above.
- How `BossArena` handles a tall arena and a cage instead of a skill.
- How the breaking ledge is built and whether it shares code with `CrumblingFloor`.
- How Kasumi records and replays the path (a small pure trail class is the natural shape).
- How `Chapter` marks the semi-boss level for the map.
- 4-6 and 4-7 maze layouts and titles, within the batch 1 rules and this design.

## The batch 1 playtest (Nguyen Bui, 2026-12-21)

- **Maze size is good for now.** 4-6 and 4-7 stay in 4-4's and 4-5's size range. Later chapters may go bigger.
- **Guard toughness is about right** (4 HP, a 1-second Hook stagger). **Lost-run packs read fine.**
- **"It's not that dark."** The planned darkness for 4-6 (about 0.75) and 4-7 (about 0.9) stands. A future chapter
  may be fully dark.
- **Gates blocking guard sight, the camera changes and the lever and spear art are fine.**
- **"A maze is too easy and shallow."** Nguyen Bui rushed straight through. The next mazes must be deeper (below).

### Deeper mazes for 4-6 and 4-7 (my calls from that feedback)

A maze is shallow when the way on is the way you were already going. 4-6 and 4-7 make the player stop and work out
the maze:

- **The goal can't be reached without a detour.** With every iron gate shut, the goal gate is unreachable. At least
  one lever the way on needs sits **off the lantern path**, down a branch.
- **The main route turns back on itself.** It changes vertical direction at least 3 times (down, up, down) and
  crosses the level left to right more than once, not one sweep.
- **Two levers in order (4-6).** One lever opens the gate to the branch that holds the second lever. Their marks tell
  them apart.
- **A loop.** Somewhere a lever or a breakable wall opens a shortcut back to a junction the player already passed.
- **Dead ends always hold something:** a lever, a guard pack guarding a shortcut, or a breakable wall. A wrong turn
  still costs seconds, not minutes (the batch 1 anti-goal stands).
- **The lanterns still lead to the gate**, but they only light junctions on the full route, levers included, so the
  player who follows the light still makes the detour.
- **Rule tests check it on the text grid:** a reachability search with all gates shut finds no path to the goal; the
  lantern route changes vertical direction at least 3 times; each dead end holds a lever, a pack or a wall.
