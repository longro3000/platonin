# Chapter 4, piece 2: the Temple Climb, Benkei and Kasumi's Kit (design)

Date: 2027-01-02. Agreed with Nguyen Bui in a design Q&A after the no-jump-through-floors work (NGU-43).

## Intent

Chapter 4 is 12 levels in three places. Piece 1 (4-4 to 4-8: the prison, the Super Guard, Kasumi freed) is built.
**This design is piece 2**, the rest of the chapter:

| Levels | Place | This design |
|---|---|---|
| 4-9 to 4-11 | Inside the temple, climbing to its top | The climb: locked fight rooms, then rising mist |
| 4-12 | The summit roof | **Benkei**, the chapter's final boss, a three-phase fight |
| after 4-12 | Everywhere | **Kasumi's kit**, the chapter's reward: her echo and the chain bind |

**The why, in Nguyen Bui's words and choices:**

- **The climb** should feel like "we have to go through so many enemies". The prison mazes were "too easy and shallow"
  because he could rush through them, so the climb must not let him rush past fights.
- **Mist** in 4-10 and 4-11 warns of the boss ahead: it covers part of the map, and small lights clear it a few cells
  around them.
- **Benkei**: Nguyen Bui loves the Corrupted Monk fight from Sekiro, for "the mist and the lonely high place", and the
  feeling of having "to patiently dodge boss skills, expect the unexpected of the shadow clone moves, and learn the
  boss pattern, not just spamming buttons". He creates one copy of himself, his shadow, so the reward stays tied to
  his power.
- **The reward**: Benkei holds Kasumi's tool kit; the mission is to beat him and get her belongings back. With them
  she becomes **the counter to guard packs**, and a power bar lets Hopmaru call her into a team combo.

## Goals

1. **The climb (build 1).** Three levels, 4-9 to 4-11, inside the temple, built floor by floor as a tower. On many
   floors the doors lock until the pack is beaten. Mist with light holes arrives in 4-10 and grows in 4-11. Kasumi
   follows Hopmaru through all of it, without her tools.
2. **Benkei (build 2).** A three-phase boss at 4-12 on a misty summit roof, with a shadow that repeats his attacks out
   of the mist. Beating him returns Kasumi's kit.
3. **Kasumi's kit (build 3).** Her **echo** (she strikes another foe a beat after Hopmaru's hit), a **power bar**, and
   the **chain bind** team move on RB / U.
4. Chapter 4 grows to 12 levels, each with a map stop, and 4-12 is the chapter's `boss_level`.

## Non-goals

- **No chapter 5.** Kasumi will follow into it like every other level (see "Kasumi everywhere"), but its levels are
  chapter 5's work.
- **No fully dark chapter.** Nguyen Bui noted one may come later; the mist here is not it.
- **No new foe type in 4-9 to 4-11.** The packs mix the temple monks (who block) and the spear guards (who charge).
- **Kasumi never fights before her kit comes back.** In 4-9 to 4-12 she only follows, as in 4-8.
- **No Sekiro copy.** We take the feel of the Corrupted Monk fight (mist, a lonely high place, patience, a fight
  to learn) and nothing of her: not her name, look, weapon, moves or arena. Benkei is the monk of Japanese legend
  (public domain), in our own corrupted version, and original pixel art.

## Anti-goals (would make this a failure even if it works)

- **Button spamming wins the Benkei fight.** Mashing the katana must lose; waiting for the opening must win.
- **An unfair shadow.** The shadow never strikes without its tell (the mist swirl) first.
- **Rushing the climb.** If a player can run past the locked rooms' packs, the climb failed.
- **Lost in the mist.** Hopmaru always sees himself and what stands right next to him, and the way on is never hidden
  with no light to find it.
- **Kasumi as a power spike.** Her echo must not speed up one-on-one fights or boss fights. Packs get easier; single
  foes don't.
- **An unreadable kit.** The player can always see when the bar is full and when a foe is bound.

## Constraints

- **Stack:** Godot 4.7 and GDScript, strict TDD. Pure rule classes get unit tests, scenes get integration tests, and
  headless e2e bots play the levels with real input. Everything runs through `./run_tests.sh`, and its output stays
  pristine.
- **Save safety:** no test or probe touches `user://saves/` or `user://progress*.cfg`; `-s` and headless runs use
  `user://test_saves/` as today.
- **Art:** text pixel grids in `art/`, registered in `scripts/sprite_builds.gd`, in the game's palette.
- **Levels drawn as text grids** go through `tools/levels/make_chapter4.py` and are never hand-edited after
  generation. The no-jump-through-floors rules hold for every new grid: no `-` ledge jumpable from below
  (`maze_route.jumpable_ledges` returns `[]`), climbs top out sideways under rock, and no kick chain is ever required
  or opens a way past a shut door.
- **Chapter rules that still hold** (`tests/integration/test_chapter_levels.gd`): never fewer enemies than the level
  before (boss levels excepted), `foe_pace` stays 0.65, one secret heart per chapter (already in 4-2).
- **Controls:** every prompt goes through the `Controls` templates, so it reads right on keyboard and pad. The new
  action is bound to keys and buttons that are free today: **U** on the keyboard and **RB** (button 10) on the pad.
- **Numbers today** that this design leans on: a spear guard and a temple monk have 4 HP; a slash, spin, dash slash
  and Hook strike do 2; a shuriken does 1; the earlier chapter bosses have 24 HP.

## Approaches

**Build order (Nguyen Bui picked 1).**

1. **One design, three builds in order, a playtest after each (chosen).** Build 1 is the climb, build 2 is Benkei,
   build 3 is Kasumi's kit. Each one stands on the one before: 4-11 teaches the mist Benkei fights in, and the kit
   comes from beating him. Each gets its own plan and is played before the next is built on it.
2. *One big build.* Nothing to play for much longer, and a problem in the mist would be found only after Benkei and
   the kit leaned on it.
3. *Kasumi's kit first.* It could be balanced early against the prison packs, but it can't be played honestly until
   4-12 exists, since it is earned there.

**How the pieces are made (my calls; Nguyen Bui spoke in outcomes).**

- **The mist** is a layer drawn over the level with clear circles cut around Hopmaru and around each lit light. It
  grows out of the prison's `darkness` and lantern `Glow` code in `level.gd`.
- **The tower floors** are text grids built by the same generator and route checks as the prison, with new cells for
  lockable doors and unlit lanterns, so "you can't skip a locked room" and "no jump-through floors" are checked by
  tests.
- **Benkei** is a `Boss` subclass with a pure brain class (like `KagariBrain` and `SuperGuardBrain`) and pure rules
  for his guard (like `MonkGuard` and `SuperGuardRules`). His shadow replays his last attack.
- **Kasumi's echo and bind** are pure rule classes (which foe she picks, how the bar fills) plus the scene code in
  `kasumi.gd`, unit tested without the scene.

## Build 1: the climb (4-9 to 4-11)

### The temple's inside

A background of its own (the third place of the chapter): dark wooden halls, red pillars, paper screens and hanging
bells, lit warm. Each level starts where the last one's stairs ended.

### Locked fight rooms (Nguyen Bui picked them)

- A **room** is a stretch of floor with a sliding door at each way in and out. When Hopmaru walks in, the doors slide
  shut behind and ahead of him. When every foe in the room is beaten, they slide open.
- The doors are solid to Hopmaru, foes, shuriken and the Hook while shut. A shut door reads clearly as shut.
- Between rooms the level climbs: stairs, ledges (drawn as planks), wall climbs and Hook rings.
- **About 3 to 5 locked rooms per level** (my call), each level longer than 4-7.
- **Packs** mix the temple monks and the spear guards and grow as the climb goes up (my call). A lost run adds extra
  packs as in the prison, at most `Level.MAX_EXTRA_PACKS`.
- **A pit fall in a room** (losing every heart restarts the level, as today) puts Hopmaru back **outside the room's
  entry door**, never on safe ground inside it. The foes still standing stay, the entry door opens, and the exit door
  stays shut until the room's pack is beaten, so a fall can never skip a pack (my call, after the builder check).
  Safe ground is never recorded inside a locked room.
- **Lost-run packs join the rooms** (my call, after the builder check): each extra pack is added to a locked room,
  the rooms with the most floor first, never outside a room. The route check counts them as that room's foes.

### Mist and lights

- **4-9: no mist.** It teaches the locked rooms.
- **4-10: mist in patches** (Nguyen Bui: mist in 4-10 and 4-11).
- **4-11: mostly mist.**
- **Hopmaru clears a small circle** of about 1.5 cells (96 px) around himself, so he is never lost (my call).
- **A lit lantern clears about 4 cells** (256 px) around it.
- **Unlit lanterns.** Some lanterns start unlit. A slash lights one, and its circle stays clear for good in that run
  (my call).
- **Foes in the mist** show only their faint eyes until Hopmaru's circle or a light reaches them (my call).
- **The way on** always has a light near it, lit or unlit, so the player can find it.

### What 4-11 teaches (the boss arena's trick)

In 4-11 some guards **step out of mist banks** after a **mist swirl** at the spot they come from, about half a second
before they appear: the same tell Benkei's shadow uses. By 4-12 that tell is second nature.

### Kasumi everywhere (Nguyen Bui picked it, after the builder check)

**Once she is freed (4-8 cleared in this slot), she follows Hopmaru in every level of every chapter**, replays
included, exactly as she does in 4-8 (the `FollowTrail` retrace, no physics, smoke puff after a respawn). She starts
each level beside Hopmaru. Locked doors don't stop her; she retraces his path. Before 4-8 is cleared she appears
nowhere but her cage.

- **Replaying 4-8** with her already free: the cage stands open and empty, and she follows from the start (my call).
- **Boss and semi-boss arenas:** she follows to the arena and waits at its entry, never inside the fight (the 4-8
  "Kasumi in the way" rules hold everywhere).
- This is build 1's work, so she is with Hopmaru for the whole climb.

### The levels

| Level | Name (builder may change) | Mist | What it adds |
|---|---|---|---|
| 4-9 | The Lower Halls | None | Locked rooms, bigger mixed packs |
| 4-10 | The Upper Halls | Patches | Mist, unlit lanterns, eyes in the mist |
| 4-11 | The Rooftop Stairs | Mostly | Guards step out of the mist after a swirl; ends at a door onto the summit |

## Build 2: Benkei (4-12)

### Who he is

**Benkei** (Nguyen Bui's pick): a corrupted version of the legendary warrior monk. In the legend he guarded a bridge
and took a sword from every warrior who passed. Ours grew so obsessed with collecting weapons that he was consumed by
his desire for war and weapons (Nguyen Bui). He is the temple's old head monk; he went up to the summit to master the
mist and never came back, and the monks below still serve him. **Kasumi's tool kit is the latest piece of his
collection**, and its smoke tricks are what give his shadow shape (my call for the story link).

Display name **"Benkei"**; his epithet is the builder's.

### His look (my proposal, Nguyen Bui liked it)

- **Thin** (Nguyen Bui picked it): about the Super Guard's height but half his width, a hollow old giant, more ghost
  than muscle.
- Shaved head, long white eyebrows trailing past his jaw, grey skin, pale blue eyes. His face is bare: no hood, veil
  or mask.
- The temple monks' white-and-saffron turned to ash: a grey-violet robe, a faded, torn saffron shawl, and a hem that
  frays into mist so his feet never quite show.
- A big dark string of prayer beads that swings as he moves.
- A tall, dark-wood **six-ring staff** with a brass head. The rings catch the light just before each attack.
- **Kasumi's kit** at his hip: a plum-purple bundle tied with a gold cord (her colors), her chain coiled over it.
- **His shadow**: his exact shape in deep navy-black, with no other color but his pale blue eyes and a faint glint on
  the rings. Its edges flicker.

### His arena

The summit roof, above the clouds: narrow, with a long drop on both sides, mist drifting across it and no guards. **The roof bristles with his collection**: swords driven into the roof tiles,
spears leaning in the mist, broken bows. There are a few ledges above the roof for dodging and for the shadow to
appear on. Kasumi waits at the stairs and never enters the fight.

### How he fights

- **His guard.** He turns aside every hit (slash, spin, dash slash, spear charge, dive strike, Hook strike **and
  shuriken**) with a block flash, **except during the opening after each of his big attacks**. A katana hit at the
  wrong time is parried and answered with a quick counter; a shuriken at the wrong time is just knocked away. In an
  opening a shuriken does its usual 1 and the katana its usual 2, so the katana is the way to win and shuriken are a
  way to use an opening from range. This is what stops button spamming, from close or far (Nguyen Bui's anti-goal;
  the shuriken and Hook rules are my call, after the builder check: unlimited 1-damage shuriken would otherwise beat
  him from a safe distance).
- **His rings flash** before every attack: a bright glint on the staff head with a ring of light that shows through
  the mist, so in thick mist the player sees him coming. **The game has no sound yet**, so the tells are visual only
  (my call, after the builder check); the ring jingle and the wind wait for an audio system, a separate piece of work.
- **Health:** 30 (my call, a little over the earlier bosses' 24, as the chapter's last fight). Phases change at ⅔ and
  ⅓.

**His moves:**

| Move | What it does | How to dodge | Opening |
|---|---|---|---|
| Sweep | A low, wide staff swing along the floor | Jump it | Right after it |
| Smash | He leaps and slams the staff down; a shockwave runs both ways along the floor | Jump it or be on a ledge | While he pulls the staff free |
| Thrust | A long lunge across the arena | Jump over or dash under | When he stops at its end |
| Mist step | He sinks into the mist and rises somewhere else | Nothing to dodge | None; it only moves him |
| Chain cast (phase 3) | He throws Kasumi's stolen chain; if it catches Hopmaru he is bound for a moment | Jump or dash out of its line | A short one after a miss |

### Three phases (Nguyen Bui split the first one in two)

1. **Phase 1, full health to ⅔: learn him.** Sweep, Smash, Thrust and Mist step, no shadow, light mist. The player
   learns his wind-ups and openings one-on-one.
2. **Phase 2, ⅔ to ⅓: the shadow joins.** At the threshold he stops, his rings ring once, and the shadow peels off
   him (my call). The shadow echoes **Sweep and Smash** only.
3. **Phase 3, ⅓ to defeat: the mist thickens.** The mist rolls in and hides parts of the roof and its edges. The
   shadow echoes **every** attack, and he adds the **chain cast**.

### The shadow (Nguyen Bui picked "same move, unknown place")

- It **repeats his last attack about half a second after him** (the same rhythm Kasumi's echo will have).
- It **steps out of the mist somewhere new** each time: behind Hopmaru, on a ledge above, or across the gap.
- **Timing (my call, after the builder check):** the mist swirl at the shadow's spot starts **when Benkei's wind-up
  starts**, so the player sees where the echo will come from while still reading Benkei. The shadow appears and
  plays the **same wind-up** Benkei did, then strikes, landing about half a second after Benkei's strike. It never
  strikes without the swirl first.
- **It never echoes the chain cast** (my call): there is only one chain, Kasumi's, and it is in Benkei's hands. So a
  bind is never followed by a shadow's strike it can't escape.
- It can't be hurt and it doesn't block; it is gone again after its attack.
- The player always knows *what* is coming (the move Benkei just did); the surprise is *where*.

### Defeat and the reward

- **He dies standing**, as in the legend, then fades into the mist, and the plum bundle drops at Hopmaru's feet.
- Kasumi runs up and takes her kit back. The skill card teaches it (see build 3) the way every boss teaches a skill.
- **Dying** restarts the fight at phase 1 (my call). If the fight plays too long, a checkpoint at a later phase can
  be added after playtests.
- A lost run makes him tougher the way every boss gets tougher (`BossTuning` rage).

## Build 3: Kasumi's kit

Learned when Benkei falls, as one skill (my call: `Player.learn_skill(&"kasumi_kit")`, saved in `ChapterProgress`
skills like every boss skill). She keeps it for the rest of the game, and it works **in every level she follows in**
(every level, once she is free), so replays of the prison mazes and the temple climb are where the echo and the bind
first earn their keep. The bar shows on the HUD only once the kit is learned, and RB / U does nothing before then.

### The echo (Nguyen Bui: she spreads the damage)

- About **half a second** after Hopmaru lands a hit, Kasumi strikes a **different** foe: the one nearest to the foe
  he hit, within about **4 cells** (256 px).
- She uses **the same kind of move**: after his slash she slashes, after his spin she spins, after his Hook strike she
  pulls with her chain.
- **1 damage** per echo (his katana does 2; a guard has 4), so she softens foes and never finishes a whole pack.
- **No second foe in reach, no echo.** A lone guard or a lone boss gets nothing from her. If a boss brings helpers,
  she works on the helpers.
- **Shuriken hits don't echo.**
- Her echo goes through the foe's usual rules: a monk whose front blocks a slash blocks hers too (my call).
- She still **can't be hurt** and never gets in the way (the 4-8 rules hold).

### The power bar

- It fills from every hit **either of them** lands, and is full after about **10 hits** (my call). Her echoes only
  fire with more than one foe, so it fills fastest in pack fights and slowly against a lone boss.
- Once full it **stays full** until used, through rooms, levels and deaths. Its fill is **saved in the slot** with
  the rest of the chapter progress, so quitting doesn't empty it (my call, after the builder check).
- It shows under Hopmaru's health with her face beside it and **glows when full**.

### The chain bind (Nguyen Bui picked it)

- **Press RB on the pad or U on the keyboard** with a full bar. With the bar not full, nothing happens.
- Kasumi throws her chain around **every foe within about 5 cells** (320 px) of Hopmaru. They are **bound for 2
  seconds**: they can't move, attack, charge **or block**, so the katana and the spin hurt blockers like the temple
  monks and the Super Guard during that window. The chain does no damage itself; Hopmaru does the striking.
- A bound foe is drawn with her chain wrapped around it, so the window is readable.
- **Bosses break free after 1 second** (my call): a short opening, not a free win. Each later boss may have its own
  reaction, designed with that boss.
- Using it empties the bar.

## Numbers (proposed; tuned in playtests)

| Thing | Value |
|---|---|
| Hopmaru's clear circle in mist | ~96 px (1.5 cells) |
| Lit lantern's clear circle | ~256 px (4 cells) |
| Mist swirl tell before a guard or the shadow appears | ~0.5 s |
| Locked rooms per climb level | 3 to 5 |
| Benkei's health, phase marks | 30; ⅔ and ⅓ |
| Shadow delay after his attack | ~0.5 s |
| Chain cast bind on Hopmaru | ~0.6 s (builder's call, short) |
| Kasumi's echo delay, reach, damage | ~0.5 s; 256 px from the foe hit; 1 |
| Bar fills after | ~10 hits |
| Chain bind reach, time, boss time | 320 px from Hopmaru; 2 s; 1 s |

## Left to the builder

- The exact grids of 4-9 to 4-11, their room layouts and the pack in each room, inside the rules above.
- How rooms are marked in the grid (which cells are doors, how a room knows its foes).
- How mist patches are described for a level (cells, regions or a per-level amount) and how the mist is drawn.
- Benkei's wind-up times, opening lengths, counter damage and pattern order, inside the rules above.
- Art for the temple interior, doors, unlit lanterns, Benkei, his shadow, his collection, the mist swirl, Kasumi's
  echo attacks, her chain and the bar's face.
- The skill card's text, through the `Controls` templates.

## Tests

- **Unit:** room lock rules; mist clear-circle rules; Benkei's brain (pattern, phases, openings, shadow timing and
  spot choice, tell before every appearance); his guard rules; the echo's foe choice; the bar's filling; the bind's
  reach and times.
- **Integration:** the doors lock and open; a lit lantern clears the mist and stays lit; Benkei's phases change at
  the marks; the shadow never appears without a swirl first; the kit is learned and saved when he falls; bound foes
  can't block.
- **Level rules (Python):** every new grid passes the route checks, including "a locked room can't be skipped" and
  `jumpable_ledges == []`.
- **E2E bots:** a bot climbs each of 4-9 to 4-11 with real input; a bot beats Benkei; a bot clears a prison pack in a replay with the
  echo and the chain bind; Kasumi follows in a replay of an earlier chapter's level once freed and not before.
