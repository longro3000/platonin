# Cube Hopper

Grey-box 2D platformer built in Godot 4. Run, jump, and reach the green goal.

## Play

```sh
godot --path .            # run the game
godot -e --path .         # open in the editor
```

The game opens on the **slot screen** (see Save slots), then the **chapter map** (see below). Pick a level there to play it.

Controls: Arrows or A/D to move, Space/W/Up to jump (hold for higher; press it against a wall to wall jump),
Z/L to dash. C/J swings the katana, X/K throws a shuriken. Both attack in the direction Hopmaru faces. Once the
dive strike is learned, holding Down/S while pressing C/J in the air plunges straight down. Once the Hook is learned,
I hooks the nearest ring or foe the way Hopmaru faces (Up/W + I aims overhead).
In 4-7's oubliette and the Super Guard's pit (4-8), a ring overhead is caught by jumping and then pressing Up + Hook.

**Controller.** An Xbox-layout pad works too, and you can swap between keyboard and pad at any moment. The on-screen
control text (the HUD, the Reset and Map buttons, the chapter map and the skill cards) switches to the pad's buttons as
soon as the pad is used, and back to keys when a key is pressed.

| Pad | Action |
|---|---|
| Left stick / D-pad | Move (up/down also aim the Hook) |
| A | Jump (hold for higher; wall jump too) |
| X | Katana |
| Y | Shuriken |
| B | Hook |
| LT or LB | Dash |
| Start | Chapter map |
| View (Back) | Reset the level |

Stick up does not jump; use A. The stick and D-pad run at full speed once past the dead zone, like a key press.

**Ledge peek.** Once Hopmaru has stood still for half a second near a ledge he faces, the camera gently eases down
(up to 160px) until the floor below is in view, or all the way over a pit with nothing below. Standing just before a
platform whose top is out of view, or under a one-way ledge, it eases up instead. A wall he hugs is never mistaken
for a ledge, and neither is a solid ceiling directly over him, nor more of that ceiling ahead: he never peeks up into
it. The view never ends up more than `max_peek` from Hopmaru, even where the camera's limits already hold it off him,
so a limit-held level (3-1's walkway, a prison's tunnels) peeks less than an open one. Moving or in the air, it eases
back onto him, so running past edges never moves the camera. The rules are in `scripts/ledge_peek.gd` (pure, unit
tested), and the level camera (`scripts/shake_camera.gd`) measures the world and adds its shake on top.

## Movement

- **Running jumps are short:** in the air Hopmaru tops out at 180px/s (`air_speed`), slower than his 300px/s run,
  so a plain running jump covers about 130px and falls short of the chapter's 140px pits.
- **Dash (Z):** a burst along the ground at 420px/s for 0.25s, the way he is steering (or facing). Steering
  back cancels it. 0.15s cooldown between dashes.
- **Dash jump:** press dash and jump **together**, in either order, within 0.1s of each other
  (`dash_jump_window`): he keeps dash speed in the air until landing, covering about 280px, the way across wide
  pits. Running off a ledge mid-dash does the same. Let go of the direction to slow down in the air. A dash jump
  keeps the air dash for later.
- **Pressed further apart they are two moves:** jump later in a dash and the dash ends in a plain jump (his speed
  eases down to air speed); dash a moment after jumping and it is an air dash.
- **Air dash:** once per jump, Z flies level (no gravity) at dash speed for 0.2s. Landing gives it back. Since a
  dash within 0.1s of a jump is a dash jump, an air dash (and the dash slash) starts at least about 60px up.
- **Wall slide and wall jump:** pressing into a wall in the air slows the fall to 140px/s (his `wall_slide`
  pose). Jumping there (or up to 0.1s after letting go) kicks off it: 280px/s away from the wall and up at
  600px/s, with steering ignored for 0.16s so the kick isn't cancelled, and the air dash comes back. Bouncing
  between two walls about 112px apart climbs them, about 90px per wall jump. Only level geometry counts as a wall.
- Numbers live in `resources/player_tuning.tres` (Dash and Wall groups).
- **Dash trail:** while dashing, and through a whole dash jump until landing, two pale blue blur copies smear right behind Hopmaru, and indigo shadows of his
  current frame drop every 0.035s, stay where they fell and fade out over 0.22s (`scripts/dash_trail.gd`,
  colors and timing exported on the Player's `DashTrail` node; silhouettes via `shaders/dash_ghost.gdshader`).
R (or the **Reset (R)** button, top right) restarts the level from scratch: enemies, dummies,
hearts and the goal all come back. M or Esc (or the **Map (M)** button) leaves for the chapter map without
clearing the level.

## Hearts, pits and lost runs

- **Pits cost a heart.** Falling below a level's `kill_y` costs one heart, even while invulnerable, and brings
  Hopmaru back on the last safe ground he stood on (`scripts/safe_ground.gd`). That is still ground only, so not
  a moving platform or crumbling plank. It is pulled 20px in from the floor's edges, and it is never within 24px
  of spikes or a log's swing (their `danger_zone()`) or a spot where he had just been hit.
- **Losing a run.** Running out of hearts, from blows or a fall, restarts the level fresh with full hearts and
  **one extra foe**. Extra foes are copies of the level's own foes standing 56px to the right of their
  originals, in order, up to double the level's foes. They last only while you keep retrying the level: each lost
  run adds one and R keeps them, but **clearing the level** or **going back to the chapter map** sends them away,
  so a rerun of a level starts at its own difficulty. They are never saved. A level holding **prison guards** gains
  whole packs instead (see Chapter 4): each lost run adds one pack of three, up to 3 packs in all. The HUD shows
  "Extra foes: N / M" (or "Extra packs: N / 2" where guards stand), and the fresh level says the run was lost.
- **Breakable walls.** A section of wall in the style around it, but plainly weak: bold cracks, missing chips, a
  rubble pile at its foot and a warmer tint (`scenes/breakable_wall.tscn`). It is solid until broken: two katana
  hits (slash, spin, dash slash or spear charge) or one Dive Strike crumble it, while shuriken and the Hook only
  clink. Once broken it stays open for the run; a reset or a lost run brings it back. Each wall says what it hides
  (`BreakableWall.hides`: a gate, a secret heart or a shortcut), and its face is drawn over what it hides.
- **Secret hearts.** Each chapter hides one secret heart in a chamber behind a breakable wall. Taking the heart
  raises his max hearts by one for good, in every level, and the chapter map says whether the chapter's heart is
  found. Chapter 1's is in 1-4: break into the rampart's face from the street. Chapter 2's is in 2-1: break back
  left from the street into the house you dropped from.
- **Hidden gates.** Some levels from chapter 2 on (2-1, 2-2, 3-1, 3-4, 3-5, 4-2 and 4-5) hide their goal gate in a
  chamber behind a breakable wall. Up to 4-2 they were picked at random when each chapter was laid out; 4-5's is part
  of its maze's design. Gates in plain sight sit on a different floor or tier from the level before's, and every gate
  is guarded by at least two foes.
- **Foe pace.** Each chapter sets how quickly its foes act (`Chapter.foe_pace`: 1.0, then 0.85 in chapter 2 and
  0.75 in chapter 3). Wind-ups and cooldowns, and a rope ninja's dazed hang and rest, take that share of their own
  time; health, damage and reach stay, so a sneak attack still fells a foe in one hit.
- **On a boss level** a lost run makes the boss tougher instead of adding a foe: +10% health and 3% shorter
  wind-ups per lost run, up to 10 runs. The HUD shows it as "Gate Warden +30%"; clearing the level or going back
  to the map calms him down again.

## Boss fights

The last level of a chapter is its boss level (`Chapter.boss_level`). A `BossArena` (`scripts/boss_arena.gd`) holds
the boss, an entry gate, an exit gate and an intro camera:

- Walking past the arena's `trigger_x` shuts the entry gate behind Hopmaru. The camera then holds the whole arena,
  which is one screen wide, so every wind-up can be seen.
- **Intro:** the first time, the camera pans to the boss under his name card (about 2s, no control). R and lost runs
  skip it.
- **Boss bar** along the bottom of the HUD, with a mark where each phase starts (half health, or thirds for Kagari); it turns red in phase two.
- **Defeat:** slow motion and a white flash, he kneels and fades, and the exit gate sinks to open the way to the
  torii. M still leaves for the map mid-fight.

### The Gate Warden (1-6 Dusk Gate)

An armored gatekeeper three times Hopmaru's height with 24 HP. Hits on his front do half damage (rounded up), and
hits on his back or while he is stunned do full damage. Each of his attacks costs one heart; touching him is harmless.
A dash passes through his charge. He walks at Hopmaru for about a second, then telegraphs one of:

| Move | Wind-up | What it does | Answer |
|---|---|---|---|
| Charge | 0.9s | runs low at 400px/s until he hits a wall, then is stunned for 1.6s | jump or dash through it, then hit his back |
| Slam | 0.8s | leaps onto Hopmaru's spot; the landing rolls a low shockwave each way at 300px/s | run from the landing, jump the wave |
| Sweep | 0.7s | only when Hopmaru is close: a low spear sweep 160px in front | back off or jump it |

He picks the charge and the slam in turn when Hopmaru is far, and the sweep when he is close. At half health he
roars (invulnerable for 1s, shoving Hopmaru away) into **phase two**. In phase two his wind-ups are 30% shorter,
his charge bounces off the first wall and only the second crash stuns him, and each slam sends a second wave.
Tuning is in `resources/gate_warden_tuning.tres`. The rules are in `scripts/warden_brain.gd` (pure, unit tested),
and the scene is `scenes/gate_warden.tscn` (`scripts/gate_warden.gd`).

**Reward: the Spear Charge.** Beating him teaches Hopmaru his spear charge (see Combat). It is saved the moment he
falls, so leaving before the goal keeps it. The first time, after the slow
motion a skill card shows its name, how to use it and a looping demo of the skill (`scripts/skill_demo.gd`: Hopmaru
charging through a dummy here), holding him still for 3s (`skill_card_time` on the BossArena). A boss's skill, name
and how-to are `skill`, `skill_name` and `skill_how_to` in its `BossTuning`; every level teaches the skills already
saved.

Every boss extends `Boss` (`scripts/boss.gd`: health, the phase and defeat signals, `prepare`, `start_fight`) with
his own pure brain and a `BossTuning` subclass for his moves, so `BossArena` and the boss bar work with any of them.

### Tsukikage, the Roof Stalker (2-5 Moon Over the Roofs)

"Shadow of the Moonlit Roofs": a hooded ninja with a chain and kama, 20 HP, full damage from any side. He perches
on one of three moving roofs 180-260px above the street, with a fixed eave 90px up at each end of the arena for
climbing to them. Each of his attacks costs one heart; touching him is harmless. A dash slips through his tiles, stars and
chain. After a short perch he winds up the next move in turn:

| Move | Wind-up | What it does | Answer |
|---|---|---|---|
| Dive strike | 0.8s, a red mark on Hopmaru's spot | drops onto the mark with a burst 80px each way, then is stuck on the street for 1.4s before leaping back to a roof | step out of the mark, then hit him while he is stuck |
| Tile rain | 0.9s, shadows on the street | 5 tiles land 180px apart, one under Hopmaru | stand between the shadows, or dash through as they land |
| Shuriken fan | 0.5s | 5 stars thrown down at the street around Hopmaru, 90px apart | stand in a gap or dash through |
| Chain sweep | 0.7s | the chain's weight sweeps the whole street, wall to wall, in 0.5s | jump it or dash through |
| Roof slash | 0.5s | only when Hopmaru lands on his roof: a slash across it, then he hops to another roof | hit him and get off, or ride up and strike before it lands |

Between moves he hops to the next roof (never Hopmaru's). At half health he roars into **phase two**: the roofs run
40% faster, wind-ups are 30% shorter, dives come in pairs (the second from where the first landed), and tile rain
sends a second wave into the first wave's gaps. Tuning is in `resources/roof_stalker_tuning.tres`; the rules are in
`scripts/stalker_brain.gd` (pure, unit tested) and the scene is `scenes/roof_stalker.tscn`
(`scripts/roof_stalker.gd`, with `scenes/tile_drop.tscn` and `scenes/thrown_star.tscn`).

**Reward: the Dive Strike** (see Combat), with its own demo on the skill card: a leap over the dummy and a plunge
onto it.

### Kagari, the Canopy Hook (3-7 Clearing of a Hundred Stalks)

A rope ninja's master with a hook on a long rope, 24 HP, in a clearing 760px wide between two stone gates, so the
whole fight fits on one screen (the camera's bottom is raised to just below the floor for the fight,
`BossArena.fight_limit_bottom`). Two wide bamboo ledges (220px, one plain jump up) stand left and right of the
middle, each in shuriken range of its wall; he clings to the walls at their height. Three stalks across the clearing
carry the **hook rings** he swings from. The bar has two marks: he roars into a new phase at 2/3 and 1/3 of his
health. Each of his attacks costs one heart; touching him is harmless. A dash slips through his stars, his swing
and his lunge. **Ground katana slashes clang off him in every phase** (no damage, a small push
back): only air spins and dash slashes (2 damage), and in phase one shuriken, get through. A steel **guard shell**
shimmers around him while no katana strike can land, and drops for his openings (his swing, his stun, all of phase
three); any hit that does nothing flashes the shell and says **BLOCK** (see Guarded foes).

| Phase | Move | Wind-up | What it does | Answer |
|---|---|---|---|---|
| 1 | Shuriken waves | 0.5s "!" | from the wall: a 3-star fan, then a faster 5-star fan, aimed at Hopmaru; stars fade out 560px from his hand | dash through (from the ledge by his wall, throwing back at him between waves) |
| 1 | Swing | - | after the big wave: a leap off the wall, three short arcs ring to ring (0.45s each), a leap onto the other wall; each arc dips to ledge height under its ring | dash through an arc, drop off the ledge (the floor is below his reach), or meet an arc with a short hop and an air spin: it lands for 2, and flinching, he swings on harmlessly to the wall |
| 2 | Hook charge | 0.7s "!", then a glowing rope for 0.45s | his hook always latches on Hopmaru (who still runs and jumps freely), then he charges down the rope, homing in faster than Hopmaru runs | dash as he arrives: he flies past, crashes and is stunned for 1.5s; air spin or dash slash him. Otherwise a heart, and he goes back to a wall |
| 3 | Lunge | 0.5s "!" | drops to the floor, walks up and lunges 130px with his blade | dash through it, then air spin or dash slash him in his 0.9s recovery |
| 3 | Rising slash | 0.15s | catches Hopmaru jumping at him while he is ready (not recovering) | only jump at him while he recovers |
| 3 | Ledge wave | 0.5s "!" | Hopmaru standing up on a ledge out of his reach draws a 3-star fan from the floor | come down and fight |

Wind-ups are 30% shorter from phase two on. Tuning is in `resources/kagari_tuning.tres` (`scripts/kagari_tuning.gd`);
the rules are in `scripts/kagari_brain.gd` (pure, unit tested) and the scene is `scenes/canopy_hook.tscn`
(`scripts/canopy_hook.gd`, whose `StrikeHurtbox` hears which kind of katana hit it took).

**Reward: the Hook** (see Combat), with its own demo on the skill card: a hook to a ring, a swing and a jump off.

## The chapter map

`scenes/chapter_map.tscn` (the main scene) shows one chapter at a time as a road with one stop per level, laid out
from the chapter's `map_stops`, in front of the chapter's `backdrop` (the village, the bamboo grove for chapter 3, or the mountain temple for chapter 4)
tinted with its `map_tint`. Under the title it shows
how many levels are cleared and whether the chapter's secret heart is found; the selected level shows its extra
foes (or, for the boss level, how much tougher the boss is). The boss level's stop is bigger and red. Grey stone stops with a keyhole are **locked**, red stops are **open**, and gold stops with a check are
**cleared**. Only 1-1 is open at first; clearing a level opens the next one, and cleared levels stay open to
replay. The road is lit gold up to the furthest cleared level and dashed beyond it.

- Left/Right walks Hopmaru between open stops (never onto a locked one); Space/Enter plays the stop he is on,
  and clicking an open stop plays it.
- **Chapters:** `resources/campaign.tres` lists the chapters in order. A chapter opens once every level of the one
  before it is cleared. Right from a chapter's last stop walks on into the next chapter (shown as
  "Chapter 2 >" once it is open), and Left from its first stop walks back. The map opens on the chapter of the
  level just cleared or left, or else on the earliest chapter not yet cleared.
- Reaching a level's torii gate shows "Level complete!" (or "Chapter complete!" on 1-6), saves the level as
  cleared, and after a short pause (`advance_delay`, 1.5s) returns to the map. There the newly opened stretch of
  road lights up and Hopmaru walks on to the next level.
- Progress (cleared levels, found secret hearts and learned skills) is saved the moment it changes, into the slot
  being played (see Save slots; `scripts/progress_store.gd`, the `Progress` autoload).
- The map key (M, Esc or pad Start) goes back to the slot screen.

## Save slots

The game starts on a slot screen (`scenes/title.tscn`) with three slots, so a friend can start their own run
while yours stays as it is. Up/Down moves the cursor, Space, Enter or pad A plays the slot (a click works too).
An empty slot starts a new game; a used one continues it on its current chapter. Each used slot's line shows its
chapter, levels cleared, skills and secret hearts. The cursor starts on the slot played last.

- **Deleting:** hold reset (R, or pad View) on a used slot for 2 seconds; letting go early cancels. The save is not
  destroyed: it is kept as `slot_N.deleted.cfg`.
- **Where saves live:** in the `saves/` folder under Godot's user folder for the game (on macOS,
  `~/Library/Application Support/Godot/app_userdata/Cube Hopper/`). Each slot has `slot_N.cfg`, plus
  `slot_N.backup.cfg` (the version before the last save), `slot_N.deleted.cfg` (the latest delete) and
  `slot_N.broken.cfg` (a save that could not be read, set aside). `slots.cfg` remembers the slot played last.
- **Safe writes:** a save is written to a temporary file, read back to check it, and only then swapped in, so a crash
  mid-save leaves a readable save. A save that can't be read falls back to the slot's backup.
- **Restoring by hand:** quit the game, then in `saves/` rename `slot_N.deleted.cfg` back to `slot_N.cfg` to undo a
  delete (or `slot_N.backup.cfg` to `slot_N.cfg` if the main file is broken).
- **Older save:** the first time the game runs with slots, a `progress.cfg` from before them moves into Slot 1. The
  original is kept as `progress.migrated.cfg`.
- **Tests never touch your saves:** any run started with a script (`godot -s ...`, GUT, every e2e test) or on one of
  GUT's own scenes (its editor panel), or with `--headless`, keeps its slots under `test_saves/` instead of `saves/`.

## Chapter 1: Dusk Over the Village

Each level starts with full hearts. R restarts the level you are on (see Hearts, pits and lost runs).

| Level | Scene | Enemies | Moving platforms | What's new |
|---|---|---|---|---|
| 1-1 Training Grounds | `scenes/main.tscn` | 2 | moving ledge, lift | dummies, cover, the basics |
| 1-2 Rooftop Run | `scenes/levels/level_1_2.tscn` | 3 | bridge, lift | two foes on one roof, a crate hiding a samurai |
| 1-3 Bamboo Bridges | `scenes/levels/level_1_3.tscn` | 4 | two bridges | chained rides over one long pit, a samurai on a narrow island, a jump up to the gate |
| 1-4 Castle Wall | `scenes/levels/level_1_4.tscn` | 5 | two lifts, bridge | climbing ramparts, fighting on high stone walls |
| 1-5 Shogun's Gate | `scenes/levels/level_1_5.tscn` | 6 | bridge, lift | an archer behind a crate, two samurai at once, an archer guarding the gate |
| 1-6 Dusk Gate | `scenes/levels/level_1_6.tscn` | boss | - | the Gate Warden in a walled courtyard (see Boss fights) |

The sky darkens from dusk toward night as the chapter goes on (`Backdrop.tint`). The chapter's level
list lives in `resources/chapter_1.tres`; each level scene sets `chapter` and `level_title` on its root.
Every level instances the shared `scenes/backdrop.tscn` and `scenes/hud.tscn`.

## Chapter 2: Moonlit Castle Town

Opens once chapter 1 is cleared (`resources/chapter_2.tres`). Its theme, like its boss's, is **moving and many-tiered
platforms**: every level rides at least one moving platform. Every level before the boss stacks three tiers: tiled roofs
(y 400-520), the street (y 760) and dark cellars under it (y 1080). Wall-jump shafts 112px wide join the tiers,
and the way splits: dash jump a 140px street gap, or drop into the cellar and climb back out.

| Level | Scene | Enemies | Hazards | What's new |
|---|---|---|---|---|
| 2-1 Tiled Rooftops | `scenes/levels/level_2_1.tscn` | 9 | spikes, crumbling roof plank, a cellar log | the first wall-jump shaft up to the roofs, a cellar raft and a climb back out; **hidden gate**: off the street's end into the vault cellar, then back left into its cracked wall |
| 2-2 Canal Cellars | `scenes/levels/level_2_2.tscn` | 9 | two cellar logs, a shoji screen, a crumbling canal bridge, spikes | logs swinging out of step, steps up to a roof, a raft across to the watchtower; **hidden gate** in the tower's cracked face at roof height |
| 2-3 Lantern Keep | `scenes/levels/level_2_3.tscn` | 10 | spikes on street, roof and cellar, two logs, two shoji screens, crumbling roof bridge | a shoji gate then a dash jump, the keep climb, a cellar raft, the gate at the cellar's far end guarded by three foes |
| 2-4 Drifting Eaves | `scenes/levels/level_2_4.tscn` | 10 (3 riding rafts) | spikes, two logs and two shojis in the street, a crumbling street bridge | moving platforms with foes on them: a raft over a cellar canal (a lift climbs back out), a samurai's raft over a pit, roof rafts carrying a samurai and an archer, then a lift up to the gate on a high roof |
| 2-5 Moon Over the Roofs | `scenes/levels/level_2_5.tscn` | boss | - | Tsukikage on three moving roofs over a walled street (see Boss fights) |

## Chapter 3: Misty Bamboo Forest

Opens once chapter 2 is cleared (`resources/chapter_3.tres`). A bamboo forest at dawn (`scenes/bamboo_backdrop.tscn`:
a pale sun, misty hills and two layers of bamboo); the sky brightens toward morning level after level. Every level
has a mossy forest floor (y 760, `Platform.Style.MOSS`) cut by ravines, lashed bamboo walkways in the canopy (y 480,
`Platform.Style.BAMBOO`) out of a jump's reach, **bending bamboo** to get up to them, and **rope ninjas**. Its theme is
**swinging**: every level swings a log (hung from a walkway's underside) among spikes or crumbling planks, and its boss
swings too (3-7, see Boss fights). Its levels before the boss reach further at the end, down into
**root caves** under the forest floor (`Platform.Style.CAVE`: a rocky rim over dark earth and roots, floor at y 1040,
reached through sinkholes, left by a bending bamboo flinging up through one) and up onto **high ground** (cliffs and
ridges at y 260, reached by a bamboo standing on a walkway).

| Level | Scene | Enemies | Rope ninjas | What's new |
|---|---|---|---|---|
| 3-1 Bamboo Path | `scenes/levels/level_3_1.tscn` | 7 | 2 | spikes, a log under a walkway, the first rope ninja over open ground, a bamboo up over a ravine; **hidden gate** in the foot of the mossy bank the walkway drops onto: on past the far foes, then back |
| 3-2 Springing Stalks | `scenes/levels/level_3_2.tscn` | 7 | 2 | two bamboos in a row with an island between, crumbling planks over a ravine, a log, a third bamboo up to the gate's guarded walkway, the secret heart |
| 3-3 Canopy Walk | `scenes/levels/level_3_3.tscn` | 8 | 3 | a guarded walkway, a log and spikes on the floor below, the gate up on a guarded mossy ledge |
| 3-4 Misty Ravine | `scenes/levels/level_3_4.tscn` | 8 | 3 | a log, a bamboo raft over the ravine, an archer guarding a ninja's walkway, a last bamboo up to a walkway ending in a cliff; **hidden gate** in its cracked face |
| 3-5 Root Hollow | `scenes/levels/level_3_5.tscn` | 9 | 3 | a sinkhole into a root cave (a log, a samurai, a ninja), a bamboo flinging back out, bamboos up a walkway to a cliff; **hidden gate** in the cracked face of the crag at the cliff's end |
| 3-6 Ridge Tunnel | `scenes/levels/level_3_6.tscn` | 9 | 3 | bamboos up to a ridge, crumbling planks over a gorge, down to the floor and a sinkhole into the tunnel: a log, then a ninja swinging in before the gate |
| 3-7 Clearing of a Hundred Stalks | `scenes/levels/level_3_7.tscn` | boss | - | out of the tunnel by a bamboo into a walled clearing: Kagari, two ledges at his height, three hook rings on the stalks (see Boss fights) |

- **Bending bamboo** (`scenes/bending_bamboo.tscn`): a springy stalk 80px tall with a leafy, lashed top. Standing on
  the top bends it down 20px over 0.4s, then it **flings Hopmaru 260px up**, whether or not jump is held (a launch,
  `PlatformerMotion.launch()`); steer onto the walkway beside it once above it. Stepping off before the fling lets it
  spring back with none. The bend eases out, so the top is still at the fling: a top still sinking would hand him its
  downward speed as he leaves it. Rules in `scripts/bamboo_bend.gd` (pure, unit tested).
- **Secret heart:** walk left from 3-2's start into the mossy bank.

### The deep cells (4-6 and 4-7)

Specs marked `"deep": True` in `tools/levels/make_chapter4.py` are held to `tools/levels/maze_route.py`: the gates block
the goal while shut; a needed lever sits off the lantern path; the full route (levers pulled in `lever_order`) changes
vertical direction at least 3 times and horizontal at least 2; there is a true loop; and with the gates shut no
reachable cell strands Hopmaru (he can always get back to the start or reach a lever); and no lever in `lever_order`,
nor the goal after the last, can be reached while the gate of the lever before it is shut, so no hole or drop leads
past a shut gate. The
route model stands on a one-way ledge's slab and follows the Hook down through a see-through ledge (grid `-` ledges are
see-through to the Hook). A spec may also carry `hints`: `(col, row, template)` control-text labels standing on that
cell's floor.

A `-` ledge is drawn as wooden planks (`Platform.Style.PLANK`: damp boards with gaps where their ends meet), never like
the solid prison stone, so a ledge reads as one he can drop or poke through. `maze_route.jumpable_ledges` flags every
ledge cell Hopmaru reaches from below, and it flags none in any grid level but the one end of 4-7's stair told below: a
cell with a floor right under it or one open cell and then a floor (a jump reaches it), the same in the open cell past
either end of a ledge's run (his body overhangs the slab's end as he jumps), and a cell over a shaft at most two cells
wide, walled on both sides for two rows or more, straight under it or under one open row beneath it (wall jumps reach
it). Climbs end under solid rock or in open holes, and the only ledges are
those the Hook takes him down through and 4-7's oubliette stair. 4-6's two long climbs are left through an iron gate in their side. 4-7's two climbs top out side by side in a landing
under solid rock, sealed from the middle gallery above, and its goal shaft rises from the landing's west end. 4-7's
oubliette stair stays one-way, so the ring swing can set Hopmaru down on its low step, but it hangs over a floor sunk a
cell deeper, three and four cells up, where no one lands on it from below. The swing pins the low step about two cells
over the lever's floor and right beside it, so a jump off that floor's west edge pokes his head up through the low step's
east end: the one ledge cell `jumpable_ledges` may find, and it finds no other. He never gets his feet over its top, so
the Hook is still the way up. Two cells' gap between its steps is too wide
for a jump off the low step to still be rising under the high step; a dash jump carries him over onto its top.
4-7's oubliette is left only by Up + Hook; `tests/e2e/pit_escape.gd` proves it.

### The Super Guard (4-8 The Jailer's Pit)

A semi-boss in a tall, lit pit with five ledges (four breakable; the highest never breaks), a spear charge and the
monk's block. His helmet blocks the Dive Strike, so Hopmaru hurts him with the Hook from above: only a Hook thrown
standing on a ledge strikes him (Down + Hook is the usual one), and a Hook thrown from the floor, a plinth or the top of a jump is blocked.
He gets back up by Up + Hook in the strike's bounce, or from the floor by jumping and then pressing Up + Hook. He has
16 HP, a second phase at half health, and about a 1s stagger per Hook strike. **He wakes from every stagger into a charge** at the wall of Hopmaru's ledge (or at
Hopmaru on the floor), so a quick Hook loop cannot stun-lock him; a strike during the wake-up still does damage but
does not stagger him again. In phase 2 his charges crack and then crumble the ledge above. Plinths at each wall's foot
keep him out from under the ledges. Beating him opens the cage: **Kasumi**, an original kunoichi in plum, navy and gold
with a mist scarf, is freed, shows a "Kasumi joins you!" card (no skill), and follows about 0.5s behind, retracing
Hopmaru's path. Once 4-8 is cleared in a save slot she follows him in every level of every chapter, replays included,
starting beside him; in a boss arena she waits 48px outside the entry gate until the boss falls, and a replayed 4-8
shows her cage standing empty and open. Chapter 4 says "Chapter complete!" at 4-8 until the temple climb is built. The design is in
`docs/superpowers/specs/2026-12-20-chapter-4-prison-depths-design.md`; the reasons are in
`docs/decisions/2026-12-21-cube-hopper-super-guard-and-kasumi.md`.

The levels are generated from compact specs like chapter 2's, and `tests/integration/test_chapter_levels.gd`
checks the rules: moss floors and bamboo walkways, every bamboo stands on a floor and flings up beside exactly one
walkway out of a jump's reach, every rope ninja swings down over a floor with 200px to wait on short of his anchor,
and the rope ninjas and foes never get fewer level after level.

### Hazards

- **Spikes** (`scenes/spikes.tscn`): iron spikes on a floor. Touching them costs a heart and knocks Hopmaru back
  the way he came. Jump them.
- **Crumbling floor** (`scenes/crumbling_floor.tscn`): plank bridges that shake (and show cracks) once stood on,
  fall away after 0.5s, and come back 2.5s later once nothing is in their spot. Keep running.
- **Swinging log** (`scenes/swinging_log.tscn`): a log on ropes swinging across the path (`Pendulum`). A hit costs
  a heart and knocks Hopmaru along with the swing, but **a dash passes through it unharmed**. Neighbouring logs
  swing out of step (`phase`).
- **Shoji screen** (`scenes/shoji_wall.tscn`): a paper screen that blocks the way and sight. Plain slashes and
  shuriken don't tear it; **dashing into it or a dash slash** does.

The levels are generated from compact specs (tier heights, shafts with a taller wall on the far side so a climb
only comes out one way, hazards placed relative to floors), and `tests/integration/test_chapter_levels.gd` checks
the rules: three tiers, a climbable shaft, at least two kinds of hazard per level, every hazard standing on (or
hanging over) a floor, crumbling planks bridging floors at their height, a moving platform in every level, and gates
guarded and on different floors level to level (`tests/integration/test_breakable_walls.gd` checks the hidden ones). The
generators live in `tools/levels/` (`python3 tools/levels/make_chapter2.py`, run from the project root).

## Chapter 4: Mountain Temple

Opens once chapter 3 is cleared (`resources/chapter_4.tres`, foe pace 0.65, faster than chapter 3's 0.75). Eight levels are built so
far (4-1 to 4-8, 4-4 to 4-8 being the prison below, ending in the Super Guard); the chapter map shows them until the temple climb and the final boss arrive. A mountain temple in the afternoon
(`scenes/temple_backdrop.tscn`: a gold-to-violet sky, a far ridge, a great wooden stage on pillars with a pagoda, red
maples and a thin waterfall). Its platforms are lacquered planks (`Platform.Style.TEMPLE`, with a red edge) over grey
stone (`STONE`), and its tunnels are cave rock (`CAVE`). Its theme is **the Hook**: every level has a swing only the
Hook makes, and its foes include the **temple monk** (see Enemies), who is guarded from the front.

| Level | Scene | Enemies | What's new |
|---|---|---|---|
| 4-1 Temple Approach | `scenes/levels/level_4_1.tscn` | 10 (4 samurai, 2 archers, 2 rope ninjas, 2 monks) | stone steps under red gates up to a veranda, three **hook trees**, a 520px gap crossed only by the Hook (near maple's branch, then the far maple's, chained), a drop from a canopy onto the courtyard's monk; the gate stands on the temple stage, guarded by a samurai, a monk and an archer |
| 4-2 The Great Stage | `scenes/levels/level_4_2.tscn` | 11 (3 samurai, 3 archers, 3 monks, 2 rope ninjas) | a walkway stage on pillars with crumbling planks and spikes, two 520px gaps swung in chains (ring, ring, then tree, ring) with an archer covering each landing, a drop onto the lower deck's monk; **hidden gate** in the cracked foot of the cliff, and the **secret heart** |
| 4-3 Into the Mountain | `scenes/levels/level_4_3.tscn` | 12 (4 samurai, 2 archers, 3 rope ninjas, 3 monks) | a stone stairway into the mountain, tunnels with a log, a 520px chasm swung by two rings bolted under the cavern roof, a rock ledge, and a bending bamboo flinging him out of the last tunnel up a shaft to the gate |
| 4-4 Under the Temple | `scenes/levels/level_4_4.tscn` | 12 (1 pack of 3 guards, 3 samurai, 2 archers, 2 monks, 2 rope ninjas) | the first **prison maze**, darkness 0.4: from the start the only way on is an iron gate beside its **lever**; the lit way runs along the top band, down a shaft, through the guard pack, down again and back left to the gate. Wrong turns pay off: the dark left end of the middle band drops to the bottom band on the far side of the shortcut wall, or into a lower tunnel; a breakable wall hides that shortcut |
| 4-5 The Lower Cells | `scenes/levels/level_4_5.tscn` | 15 (1 pack of 3 guards, 4 samurai, 1 archer, 4 monks, 3 rope ninjas) | darkness 0.6: a lever whose gate is far off (the camera pans to it), a wall-jump shaft up into a rock-enclosed goal band, two routes that rejoin (a dark band under the pack and through a shortcut wall, or a dark tunnel off the far drop); **hidden gate** behind a breakable wall |
| 4-6 The Deep Cells | `scenes/levels/level_4_6.tscn` | 15 | darkness 0.75, a deep prison maze: forks, a gated vault, a true loop and two levers pulled in order; the lit way never reaches a needed lever |
| 4-7 The Oubliette | `scenes/levels/level_4_7.tscn` | 16 | darkness 0.9, the deepest cells: a required pit left only by Up + Hook with a plain held swing (a rock lip stops kick chains); a hint label teaches Down + Hook from above and jump then Up + Hook to climb back |
| 4-8 The Jailer's Pit | `scenes/levels/level_4_8.tscn` | boss (the Super Guard) | a semi-boss fight (below); beating him frees Kasumi |

- **Hook tree** (`scenes/hook_tree.tscn`, `scripts/hook_tree.gd`): a maple whose canopy is a one-way platform he can
  stand on, with a branch to swing from (`trunk_height`, `canopy_width` and the branch's side, reach and drop are
  exports). The canopy is in `Player.SEE_THROUGH_GROUP`, so the Hook fired from it (Down + I) isn't blocked by the
  ledge he stands on, and a swing or pull started from it ends without snagging on it. A tree never catches a Hook
  fired while standing on its own canopy; once he jumps off, its branch catches as usual. Standing over an unaware
  foe, S + I drops on him for a sneak kill. A canopy must be a plain hop above a still floor, with 60px of headroom,
  and have a foe it can drop on (all checked by `test_chapter_levels.gd`); a tree that is only scenery is a bug.
- **Required Hook swings:** every gap he can only cross by the Hook is at least 40px (`HOOK_ONLY_MARGIN`) wider than
  the longest dash jump, which `test_chapter_levels.gd` simulates from `PlatformerMotion` (about 444px), and has
  points within the Hook's reach of the takeoff edge, of each other and of the landing. All four required gaps are
  520px. The swings are chained: the second point is caught mid-swing. `tests/e2e/early_hook.gd` presses I 0.2s early
  at each of them.
- **Bolted rings:** in 4-3's cavern the rings hang under spurs of the roof, with no pole.
- **Secret heart:** back under 4-2's veranda, walk left along the lower deck and break into its stone pier. 4-1
  and 4-3 have no hidden gate or secret heart: a single random roll gave both to 4-2.
- **Tuning for the playtest:** the monk's numbers, whether the archers cover the gaps (they see Hopmaru only on their
  own floor), the bamboo stub under bolted rings, the shaded scenery torii (it can read as a goal) and the bamboo art
  reused for ring poles are open for the playtest.

### The prison (4-4 and 4-5, deepening in 4-6 to 4-8)

Cells under the temple, of damp dressed stone (`Platform.Style.PRISON`, a sky-less backdrop) and drawn as **text-grid
mazes**: a level that bends left, right, down and up, with a lit way to follow and dark side routes.

- **Darkness.** A level's `darkness` tints everything on its canvas toward a cold blue-grey with a `CanvasModulate`:
  4-4 is 0.4 and 4-5 is 0.6 (the later cells are darker still). The HUD is not dimmed. Lit stone lanterns (`o`) are
  unshaded and burn brighter than drawn, and their glow pool strengthens with the darkness (0.4 plus the darkness), so
  the lit way stays easy to follow. A level needs a lantern about every two screens of its route.
- **Lever and iron gate** (`scripts/lever.gd`, `scripts/iron_gate.gd`). A gate is a portcullis that fills a tunnel or
  shaft: solid to Hopmaru, see-through between its bars, but it blocks foes' sight, so a pack behind it doesn't notice
  him. Its lever sits on a wall; any katana move (slash, spin, dash slash, spear charge) or a Dive Strike pulls it over
  for good, while shuriken and the Hook only clink. The gate then rises over 0.6s and stays up. Each lever and gate
  pair share a painted mark (red, gold, blue or green; at most 4 levers per level), and levers stand at least about
  120px (a katana arc) apart so every gate is seen opening. A gate out of view **holds the level**: foes, projectiles,
  timers and Hopmaru freeze (he can't be hurt) while the camera pans to the gate, holds 0.7s while it rises, and pans
  back, then play resumes where it stopped. The SceneTree is never paused: the level node is disabled and only the
  camera and the gate run (`Level.hold_for_gate`).
- **The prison guard** (`scenes/prison_guard.tscn`, `scripts/prison_guard.gd`, `resources/prison_guard_tuning.tres`):
  a spearman in a dark lacquered chest plate over blue cloth, with a crescent-crested helmet and a long wooden spear. He
  has 4 HP, so two katana hits fell him (the katana does 2); a sneak attack still fells him in one. His thrust reaches
  110px after a 0.5s wind-up, and he chases at 120px/s. Guards stand in **packs of three** (a horizontal run of `P` in
  the grid, 40px apart). When one notices Hopmaru they all do, and only one guard per pack strikes at a time
  (`scripts/guard_pack.gd`, pure and unit tested: none may wind up while a packmate is winding up, thrusting or
  recovering). Guards on one floor keep about 32px apart while chasing, packmates or not, so the line of spears never
  bunches into one and an extra pack never walks into the first. A Hook strike wounds a guard and staggers him for
  1.0s (`hook_stagger_time`), and while he is staggered his whole pack holds its strikes; Hopmaru's bounce off him
  leaves him unhurt. A running jump over the front guard and a Dive Strike into the middle one split a pack; **lost
  runs** add a pack behind the first (up to 3 packs in all).
- **Breakable walls** (see Hearts, pits and lost runs) are the maze's shortcuts and secrets; every hidden section in
  chapters 1 to 4 is a breakable wall. Every level draws its breakable walls before its foes, so a foe stays visible
  inside an opened wall.
- **Grid legend** (`tools/levels/maze_grid.py`; `make_chapter4.py`'s `grid_level` turns a grid into a scene; 64px per
  cell, cells counted from the top-left):

  | Cell | Meaning | Cell | Meaning |
  |---|---|---|---|
  | `#` | rock | `-` | one-way ledge (`Platform.one_way`, drawn as planks) |
  | `.` | open | `B` | breakable wall (upright) |
  | `b` | breakable floor block | `^` | spikes |
  | `I` | iron gate (a vertical run is one gate) | `L` | lever |
  | `S` | start | `G` | goal |
  | `P` | prison guard (a horizontal run is one pack) | `s` `a` `m` | samurai, archer, monk |
  | `n` | rope ninja, anchored at the rock above (it needs rock exactly 3 cells over his floor) | `o` | lit stone lantern |
  | `R` | hook ring bolted to the rock above | `c` | crate |

  The generator pairs each lever with a gate by reading order, gives every `P` group a distinct pack name, and
  encloses the maze in rock with a kill line below it.
- **Rules the tests hold every prison level to** (`test_chapter_levels.gd`): a way around every guard post (a post
  blocks its `P` cells and the open cells above them up to rock, so a pack can't be jumped over unnoticed in a bent
  corridor), a way around every breakable wall except a wall that hides the gate, which must be the only way to it; every
  prison level after 4-4 makes Hopmaru climb (a wall-jump shaft or one-way ledges); levers stand at least about 120px
  apart; foes stay visible inside every opened wall; every guard has a pack name; and each extra pack stands on floor,
  inside the enclosure.

The levels are generated from compact specs (`python3 tools/levels/make_chapter4.py`, run from the project root, then
reimport), and `tests/integration/test_chapter_levels.gd` checks the rules above, that every hook point is spaced for a
swing, and that foes never get fewer level after level.

## Combat

- **Katana:** short reach in front, 2 damage, hits each target once per swing.
- **Dash slash** (learned with the spear charge): pressing the katana key mid **air** dash strikes twice straight
  ahead, 2 damage per
  strike, reaching 76px in front (`dash_slash_*` in `resources/combat_tuning.tres`). A target still in front for
  the second strike is hit again, so it deals up to 4: enough to fell a samurai in one pass. Its own pose and an
  X-shaped double streak. 0.5s before the katana is ready again.
- Before the Gate Warden is beaten there is no dash combo: the katana key mid-dash slashes forward on the ground and
  spins in the air, as it does without a dash.
- **Spear charge** (learned by beating the Gate Warden): once learned, the katana key mid-dash **on the ground**
  starts a fresh dash-length run (105px) with the Warden's spear out. Everything within 72px in front is struck
  once for 3 damage and tossed 48px back behind Hopmaru (never off its floor), crates and shoji are smashed, and
  nothing hurts him during the run. In the air it stays a dash slash. 0.6s cooldown (`spear_charge_*` in
  `resources/combat_tuning.tres`).
- **Dive strike** (learned by beating Tsukikage): holding Down/S and pressing the katana key **in the air** plunges
  straight down at 700px/s, whatever else is pressed. Each target the blade meets on the way down is struck once for
  3 damage; on landing, everything else within 48px of his feet takes a 2-damage burst (crates included). The katana
  is ready 0.3s after landing (`dive_strike_*` and `dive_burst_*` in `resources/combat_tuning.tres`). Before it is
  learned, and without Down, the katana key in the air stays the air spin.
- **Hook** (learned by beating Kagari): I fires the Hook the way Hopmaru faces, or overhead while Up/W is held, or
  straight down while Down/S is held; a one-way ledge he stands on (a tree's canopy) doesn't block it. It
  catches the nearest **hook ring** or foe within 260px along that aim (within 50 degrees of it) and in plain sight;
  the ring it would catch glows. A press with nothing to catch keeps looking for 0.25s (`hook_catch_window`), so I
  pressed just before a ring comes into reach (falling toward it, or mid swing before the next ring) still catches
  it. On a ring he is reeled in to a 120px rope and swings like a pendulum (left/right
  pump it); Jump lets go with the swing's speed and a lift, Dash lets go and dashes, and a hit or a wall ends it. On
  a foe he is pulled straight to it at 720px/s and strikes it for 2 damage, bouncing off (`hook_*` and
  `swing_*` in `scripts/movement_tuning.gd`, `hook_strike_damage` in `resources/combat_tuning.tres`). The rules are
  `scripts/hook_aim.gd` (picking the target) and `scripts/hook_swing.gd` (the pendulum), both pure and unit tested;
  rings are `scenes/hook_ring.tscn` (a bamboo stalk with an iron ring on top).
- **Air spin slash:** pressing the katana key in the air spins the blade in a full circle around Hopmaru,
  hitting everything on both sides (2 damage, 44px radius). Every jump or fall allows 1 spin right away; after
  0.4s in the air a 2nd unlocks; never more than 2 per stay in the air, and landing resets the count. Spins
  share the katana cooldown.
- **Guarded foes:** a foe whose guard is up wears a shimmering steel shell (`GuardAura`, `scripts/guard_aura.gd`):
  every katana strike on it will be blocked. A hit that strikes home but does no damage flashes the shell white and
  says **BLOCK** in steel blue over the foe, with an arc springing toward the striker and sparks thrown back
  (`HitEffects.blocked`, `scripts/block_flash.gd`), so it is clear the hit landed and was stopped. Kagari wears one;
  any foe can, by keeping `guarded` in step with its rules and calling `block()` on a hit it shrugs off.
- **Shuriken:** flies in a straight line for 256px (8 character lengths), 1 damage, stopped by walls.
- **Training dummies:** 3 HP, walk-through targets placed on the route.
- **Hopmaru's health:** 5 hearts (HUD, top left). A hit knocks him back, stuns him briefly, then
  gives ~1s of blinking invulnerability. At 0 hearts the run is lost (see Hearts, pits and lost runs).
- **Only attacks hurt:** touching a foe or a boss, bumping into it or landing on its head, never costs a heart.
  Only their attacks do (a samurai's slash, an arrow, a rope ninja's swing, every boss move).
- **Solid enemies:** living enemies block Hopmaru's path. After any hit he can walk through enemies for 0.5s
  (`pass_through_time`) and stays passable while still inside one, so he is never shoved out. Enemy bodies never
  stop arrows or shurikens, and a defeated enemy stops blocking at once.
- **Sneak attacks:** a melee hit (katana slash, air spin, dash slash, spear charge, dive strike or its burst) on a
  foe that **hasn't noticed Hopmaru** does **double damage**, shown as a larger gold number with "!!" ("4!!"), gold
  sparks and a harder shake. Slash a samurai from behind or spin down onto him from above and he falls in one hit.
  Any hit a foe survives makes it aware of him and turns it to face the hit; shuriken never sneak attack, but they
  alert it too. Mobs only: bosses, training dummies and crates always take plain damage. A rope ninja is unaware
  while perched, and notices Hopmaru only ahead of his perch (the side he swings to), so drop in behind him.
  Sneak attacks go through `Combat.melee_hit`, which calls `take_melee_hit` on foes that have it
  (`Enemy.SNEAK_ATTACK_MULTIPLIER`).
- Numbers live in `resources/combat_tuning.tres`. Anything on physics layer 3 with a
  `take_hit(damage: int, from_direction: float)` method can be struck (see `scripts/combat.gd`).

## Enemies

Both patrol a short beat around their post and show a **"!" wind-up** before every attack.
They only **spot Hopmaru on their own platform**, within their sight range, with **nothing solid in
between**: hide behind a wall or block (e.g. left of the step block on the samurai's ground) and they
won't see you. Other enemies don't block the view. And they only **notice him ahead of them**, on their eye
line (within 48px of their height, `eye_line`): behind an enemy, or above it mid-jump, he goes unnoticed. Once
it has noticed him it tracks him all around, as long as he stays in sight; once it loses him it is unaware again. Mid-jump, Hopmaru still counts as on the platform he
jumped from. When an enemy loses sight of him, it patrols around **the spot where it lost him** instead
of returning to its post. They stop at ledges and walls. They are solid: they block Hopmaru and stop walking when they bump into him.
An enemy posted on a **moving platform rides it**, patrolling around a post that travels with the platform; it
spots Hopmaru once he boards. Riders follow `Platform.target_position()`, the spot the platform moves to this
frame (its synced `global_position` only catches up after the physics step).

| Enemy | HP | Sight | Movement | Attack | Hit reaction | Tuning |
|---|---|---|---|---|---|---|
| Samurai | 4 | 640px | Chases at 150px/s until within slashing range | Melee katana slash (red arc), 0.5s wind-up | Armored: keeps swinging | `resources/samurai_tuning.tres` |
| Archer | 2 | 480px | Walks into arrow range; backs away while reloading if Hopmaru is within 140px | Straight-line arrow, 400px range, 0.6s draw | Staggered out of the draw | `resources/archer_tuning.tres` |
| Rope ninja | 4 | Hopmaru below and ahead of his perch, within 220px of his anchor | Hangs from a rope in the bamboo canopy, perched 65 degrees up to the right | Swings down through the bottom and back up the far side (1.5 passes, 1.2s), 0.5s wind-up | Hangs dazed and harmless at the bottom for 1.2s, then climbs back up (0.7s) and rests (1s) | `resources/rope_ninja_tuning.tres` |
| Prison guard | 4 | 400px | Patrols at 40px/s, chases at 120px/s, in a pack of three that keeps about 32px apart | Spear thrust (110px reach), 0.5s wind-up, 0.9s cooldown, one guard per pack at a time | A Hook strike staggers him for 1.0s and his pack holds its strikes meanwhile | `resources/prison_guard_tuning.tres` |
| Temple monk | 4 | 640px | Patrols at 40px/s, chases at 120px/s until within glaive reach | Long glaive sweep (90px reach), 0.6s wind-up, 1s cooldown | Guarded: while he has noticed Hopmaru, slashes, air spins, Dash Slashes, Spear Charges and shuriken from his front are blocked (BLOCK). The Hook and the Dive Strike get through, and a Hook strike breaks his guard and staggers him for 1.2s | `resources/temple_monk_tuning.tres` |

**The rope ninja** (`scenes/rope_ninja.tscn`, chapter 3) is placed at his rope's anchor; the bottom of his
170px rope is a standing ninja's height over the floor. Once Hopmaru comes within range below, a "!" wind-up, then
he swings across. Only the swing is dangerous, and **a dash slips through it**; touching him is harmless, as with every foe.
Wait out the swing at the edge of its reach, then cut him down while he hangs dazed (two slashes, or one dive strike
plus anything). The rules are in `scripts/rope_ninja_brain.gd` (pure, unit tested); he is an `Enemy`, so lost runs
add extra rope ninjas like any other foe.

**The temple monk** (`scenes/temple_monk.tscn`, chapter 4) is a samurai with a glaive that outreaches him by 34px. His
guard (`scripts/monk_guard.gd`, pure and unit tested) shows as a shimmering shell while it is up; a blocked Spear Charge
doesn't shove him. Hit him from behind, from above with the Dive Strike, or with the Hook, which breaks his guard and
staggers him out of his wind-up or sweep (`EnemyBrain.stagger`; other hits don't interrupt him), so a slash from his
front lands. Unaware, he has no guard: a sneak slash fells him, and so does a Hook dropped from a tree canopy (S + I).

## Level features

- **Lever and iron gate:** a lever pulled by the katana's moves or a Dive Strike raises the iron gate with the same
  painted mark, and a gate out of view holds the level while the camera pans to it (see the prison, under Chapter 4).

- **Cover:** a crate (`scenes/crate.tscn`) and a barrel (`scenes/barrel.tscn`) stand on the archer's
  ground. They are solid world objects: they block Hopmaru, arrows and shurikens, turn patrolling
  enemies around, and hide him from enemies on the other side. You can jump on them, but standing on
  top counts as another platform, and mid-jump enemies can see you over them.
- **Breakable crates:** crates take 3 damage (2 katana slashes or 3 shurikens). They crack when hit and
  burst into splinters when smashed, after which they no longer block or hide anything. Barrels are
  unbreakable. Only Hopmaru's attacks break crates.
- **Lift and the gate perch:** the torii gate stands on a perch high against the right wall. A lift next to
  it rises from just above the samurai's ground to the perch and back (1s pause at each end). Board it from
  the side: standing underneath it leaves no room to jump. A breakable crate guards the gate.
- **Moving ledge:** the high wooden ledge drifts back and forth over the pit between the low ledge and the
  samurai's ground. Any `Platform` moves when given a `travel` offset (with `travel_speed` and
  `end_pause`); riders are carried along. Miss the timing and you fall back to the start.

Hit feedback (`scripts/hit_effects.gd`): white flash shader, floating damage numbers, spark bursts,
screen shake, and a fade-out on defeat.

## Test

```sh
./run_tests.sh
```

- `tests/unit/` — GUT tests for `PlatformerMotion` (pure movement rules)
- `tests/integration/` — GUT tests for the player scene and level rules with real physics
- `tests/e2e/play_chapter.gd -- <n>` — the bot opens the chapter map, checks that a locked stop can't be picked,
  then picks each level of chapter n with real key presses and clears it (without dying, every enemy on its
  route defeated), coming back to the map each time; every level must end up cleared in the save file. For
  chapter 2 it starts with chapter 1 cleared, returns from 1-6 and must walk on into chapter 2 with Right (likewise
  into chapter 3). In chapter 3 it jumps onto each bending bamboo, waits for the fling and steers onto the walkway,
  and waits out each rope ninja's swing 180px short of his anchor before slashing him while he hangs dazed
- `tests/e2e/play_level.gd` — a headless bot plays the real level with input events and must reach the goal without dying,
  defeating every enemy (each must have walked from its post), riding the moving ledge and the lift, smashing
  the gate crate, never standing inside
  a solid enemy, and passing through enemies only for as long as his hits allow
- `tests/e2e/play_level.gd -- pad` — the same playthrough with pad button and trigger events only (`RouteBot.use_pad`);
  it must reach the goal the same way and finish with `Controls.device` set to PAD. A bot action with no pad
  mapping fails the run
- `tests/e2e/touch_enemy.gd` — runs at an archer with its bow put away and presses against it for a second: the
  archer must block him, and touching it must cost no hearts
- `tests/e2e/hide_behind_cover.gd` — hides behind the crate (the archer must not draw), then left of the
  step block (the samurai must keep patrolling), then waits on top of the block and hops down in front of the samurai
  as he walks toward it (he must spot him; foes only notice what is ahead of them)
- `tests/e2e/sneak_attack.gd` — plays 1-1 to the step block, waits until the gate samurai walks away, climbs over
  behind him and slashes once: he must not notice, and the slash must be a "4!!" sneak attack that fells him
- `tests/e2e/controls.gd` — presses the physical keys: X must throw a shuriken, C must slash on the ground and spin
  after jumping with Space, Z must dash, and Z then C must be a plain slash (no dash combo before the Gate Warden)
- `tests/e2e/spear_charge.gd` — with the spear charge saved, Z then C on the ground must spear charge through both
  training dummies in 1-1, and Z then C in the air must still dash slash
- `tests/e2e/lose_a_run.gd` — holds Right into 1-1's first pit: each fall must cost a heart and bring Hopmaru back
  by the pit's edge; the last must restart the level with an extra foe that R keeps, the chapter map must send it
  away, and 1-1 played again from the map must start with its own foes
- `tests/e2e/ledge_peek.gd` — RouteBot plays 2-1 down to the street, stops near its end over the cellar, and the
  camera must ease down until the cellar floor is in view
- `tests/e2e/find_secret.gd` — in 1-4, fights past the samurai with Right and C, breaks the rampart's wall with J
  twice, walks in and takes the heart; the map must say it is found and 1-1 must then start with 6 hearts
- `tests/e2e/route_bot.gd` — the shared bot: follows each level's route in `tests/e2e/routes.gd` (where to jump or
  dash jump, which moving platforms to ride, which shafts to wall-jump up, where to dash through shoji screens,
  and when in a log's swing it is safe to dash past it), hops barrels, smashes crates and breakable walls in its way (the
  way it is heading), and fights enemies on its own
  platform that it has a clear shot at
- `tests/e2e/beat_boss.gd -- <n> [level]` — fights chapter n's boss (the Gate Warden in 1-6, Tsukikage in 2-5, Kagari in 3-7), or the boss fight a level file names (`-- 4 level_4_8`: the Super Guard), at rage 3
  (three earlier lost runs) with real key presses and must win without losing the run: the gate must shut, the
  intro must hold Hopmaru, the boss must roar into phase two, the final blow must play in slow motion, the skill
  card must hold him while the boss's skill is learned and saved, and the goal must then clear the chapter
- `tests/e2e/warden_bot.gd` — the bot's Gate Warden brain: jumps the charge (stepping out from the wall first, for
  phase two's bounce) and the sweep, punishes the stun from close up, runs from a slam's landing and jumps its waves
- `tests/e2e/stalker_bot.gd` — the bot's Roof Stalker brain: stays on the street, steps clear of the dive mark, the
  tile shadows and the fan's star paths, jumps the chain, and slashes Tsukikage while he is stuck after a dive
- `tests/e2e/kagari_bot.gd` — the bot's Canopy Hook brain: in phase one climbs onto the ledge by his wall, throws
  from within range, turns and dashes through his stars, dashes off the ledge once his big wave is out and waits
  out the swing on the floor beside the next ledge; dashes as his hook charge arrives and air spins him while he is
  stunned; dashes through his lunge and air spins him in his recovery
- `tests/e2e/kagari_guard.gd` — in 3-7 with real keys: J beside Kagari on his wall must say BLOCK and do nothing;
  then from the left ledge, a short hop and J as his last arc swings in must strike him and cost Hopmaru no heart
- `tests/e2e/hook.gd` — in 3-7 with real keys: I must do nothing before the Hook is learned; once learned, W + I must
  catch the shrine ring overhead, swing Hopmaru a rope's length below it, and Space must let go and land him
- `tests/e2e/temple_monk.gd` — real keys against a monk at chapter 4's pace: J from his front must say BLOCK and do
  nothing, the Hook must break his guard and stagger him, a slash must then land within 1.2s with no heart lost, and
  a Hook dropped from a tree canopy onto an unaware monk must fell him
- `tests/e2e/hook_course.gd` — RouteBot with the Hook learned crosses two pits (a ring, then a ring and a tree's branch),
  drops from a canopy onto a monk and breaks a guarded monk's guard (at least 3 swings and 2 pulls)
- `tests/e2e/early_hook.gd -- <case>` — in 4-1, 4-2 (`4-2-rings` and `4-2-tree`) and 4-3 (`4-3-cave`): running at a
  required swing, I pressed 0.2s before the near point is in reach catches it, and I pressed mid-swing before the far
  one is in reach catches that, landing him across the gap
- `tools/levels/test_maze_grid.py`, `tools/levels/test_grid_level.py` — Python unittest for the grid parser (`maze_grid.py`)
  and for `grid_level` (rock, ledges, walls before foes, pack names, lever-gate pairs, camera, kill line); the first step
  of `run_tests.sh`
- `tests/integration/test_prison_guard.gd`, `test_guard_aura.gd`, `test_lever_gate.gd`, `test_breakable_wall.gd`,
  `test_breakable_walls.gd`, `test_lost_run_packs.gd`, `test_prison_look.gd`, `test_grid_maze.gd`,
  `test_route_bot_gates.gd` — the guard and his packs, guarded foes' shell and BLOCK, levers and the gate hold, the
  breakable wall and every wall in the game, lost-run packs, the prison look and darkness, a generated grid maze
  (`tests/fixtures/grid_maze.tscn`), and the bot at a gate; `tests/unit/test_guard_pack.gd` holds the turn rule
- `tests/e2e/lever_gate.gd` — on the lever course with real keys: J at a lever whose gate is in view raises it with no
  hold and Hopmaru walks through; J at a lever with a far gate holds the level for the camera pan
- `tests/e2e/guard_pack.gd` — a prison pack with real keys: jump the front guard, Dive Strike the middle one, then
  slash all three down, keeping at least 3 of 5 hearts
- `tests/e2e/maze_course.gd` — RouteBot with real key presses in a grid-drawn maze: it heads left, right and left again
  (a route step's `heading` key), pulls levers, waits out the gate pan, goes through crates, a rope ninja, a drop, a
  wall-jump climb, a breakable wall and a guard pack, and waits at a gate only while its lever is pulled
- `tests/e2e/dive_strike.gd` — Down + C in the air must spin before the skill is learned; once learned, S + C in the
  air must plunge straight down at full speed onto the training dummy and land
- `tests/e2e/save_slots.gd` — boots the slot screen with Slot 1 seeded, starts a new game in empty Slot 2 with real
  input, clears 1-1 with RouteBot, goes back with the map key; Slot 2 must read 1 cleared, Slot 3 empty, and Slot 1's
  file must be byte-identical
- `tests/e2e/script_run_saves.gd` — a `-s` run that never redirects `Progress` must save under `user://test_saves/` and
  must not create `user://saves/`
- `tests/e2e/reset_level.gd` — the bot defeats the archer, presses R, then clicks the HUD reset button; each reset must bring back a fresh level

## Art

Theme: an original ninja village at dusk, and a bamboo forest at dawn in chapter 3. All art is text pixel grids in `art/` (palette letters per
pixel, one block per frame):

| Source | Builds | Used by |
|---|---|---|
| `hopmaru.pxl` | `assets/sprites/hopmaru.png` (sheet) | player, Hopmaru the ninja |
| `stone_lantern.pxl` | `assets/sprites/stone_lantern.png` (sheet) | `scenes/stone_lantern.tscn` |
| `torii.pxl` | `assets/sprites/torii.png` | goal gate |
| `slash_arc.pxl`, `dash_slash.pxl`, `shuriken.pxl`, `training_dummy.pxl` | `assets/sprites/*.png` (sheets) | combat effects and targets |
| `samurai.pxl`, `archer.pxl` | `assets/sprites/*.png` (sheets) | enemies (idle, windup, attack, hurt, walk) |
| `arrow.pxl` | `assets/sprites/arrow.png` | archer projectile |
| `icons.pxl` | `assets/ui/*.png` | hearts and the "!" wind-up warning |
| `props.pxl` | `assets/props/*.png` | crate (intact, cracked) and barrel cover |
| `hazards.pxl`, `log.pxl` | `assets/hazards/*.png` | spikes, plank (intact, cracked), shoji panel, swinging log |
| `tiles.pxl` | `assets/tiles/*.png` | `Platform` styles: GROUND, WOOD, STONE |
| `pickups.pxl` | `assets/pickups/*.png` | secret heart |
| `gate_warden.pxl`, `shockwave.pxl` | `assets/sprites/*.png` (sheets) | the Gate Warden (112x48 frames, drawn at 2x) and his slam's wave |
| `tsukikage.pxl`, `stalker_fx.pxl` | `assets/sprites/*.png` (sheets) | Tsukikage (24x24 frames, drawn at 2x), a falling roof tile and his chain's weight |
| `mountains.pxl`, `moon.pxl`, `village.pxl` | `assets/background/*.png` | parallax layers in `scenes/backdrop.tscn` |
| `grove.pxl`, `sun.pxl` | `assets/background/*.png` | the bamboo grove and dawn sun in `scenes/bamboo_backdrop.tscn` (the hills reuse the mountains, tinted green) |
| `forest_tiles.pxl` | `assets/tiles/*.png` | `Platform` styles MOSS (forest floor), BAMBOO (lashed walkways) and CAVE (root caves) |
| `bamboo.pxl` | `assets/bamboo/*.png` | the bending bamboo's stalk and leafy top, and the leaves over a rope ninja's anchor |
| `rope_ninja.pxl` | `assets/sprites/rope_ninja.png` (sheet) | the rope ninja (perch, windup, swing, hang, climb, hurt) |
| `temple_monk.pxl` | `assets/sprites/temple_monk.png` (sheet) | the temple monk (idle, windup, attack, hurt, walk) |
| `kagari.pxl` | `assets/sprites/kagari.png` (sheet) | Kagari (24x24 frames, drawn at 2x: cling, windup, throw, swing, charge, stunned, lunge, rising, roar, hurt, defeated) |
| `hook_ring.pxl` | `assets/sprites/hook_ring.png` (sheet) | the hook ring (plain and lit) and the Hook's head |

After editing any `.pxl`, rebuild:

```sh
godot --headless -s res://tools/build_sprites.gd
```

The source -> PNG list lives in `scripts/sprite_builds.gd`. A test fails if any PNG is stale.
Frame order in animated `.pxl` files must stay in sync with the `AtlasTexture` regions in their scenes.

## Tuning the feel

All movement numbers live in `resources/player_tuning.tres` (open it in the editor inspector).
Level layouts are in `scenes/main.tscn` and `scenes/levels/`; platforms resize live in the editor via their
`size` property. Moving platforms must start at their near end (left, or bottom for lifts), and enemies stand
at least 100px from the ends of their platform (`tests/integration/test_chapter_levels.gd` checks both).

If you change jump numbers or a level, re-run `./run_tests.sh`: the bot's jump points and ride spots for that
level (in `tests/e2e/routes.gd`) may need adjusting. A new level needs its own route there.
