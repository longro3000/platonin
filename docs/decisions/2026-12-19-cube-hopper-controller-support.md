# Decision: Controller support through the input map

Date: 2026-12-19

## Context
Nguyen Bui finds the game better on a controller (a Flydigi Direwolf 4, seen by macOS and Godot as an Xbox pad). Every
action had to work on an Xbox-layout pad, on-screen text had to name the device last used, and the keyboard had to keep
working with live switching. No change to how Hopmaru moves or how levels play: every e2e keeps its result.

## Decision
- Approach A: pad events live in `project.godot`'s input map, next to the keyboard events. Layout: left stick and D-pad
  move (up/down also aim the Hook), A jump, X slash, Y throw, B hook, LT and LB dash, Start map, View reset.
- Dash sits on the left hand (LT and LB). Nguyen Bui moved it there from RT/RB on 2026-12-20: the left index finger
  dashes while the right thumb stays on the face buttons, so dash-then-katana (the Spear Charge) and dash while
  jumping need no thumb slide.
- Stick up does not jump. `jump` keeps Space, W and Up on the keyboard.
- The stick gives full-speed movement past a 0.5 dead zone (on the move actions and `dash`), the same as a key press.
  There is no analog walking speed.
- An autoload (`Controls`, `scripts/control_prompts.gd`) tracks the last device. A joypad button or a stick/trigger push
  of at least 0.5 sets PAD; a key or mouse press sets KEYBOARD.
- On-screen text is templates filled in when shown: `{action}` names the action's control for the current device, and
  `{action+}` names every control for the current device ("LT / LB", "Stick / D-pad" on the pad). The HUD, Reset and
  Map buttons, the chapter map and the skill cards update live when the device changes.
- The one keyboard wording change: the dive strike card reads "Down / S + C" where it read "Down (or S) + C".
- The chapter map steps once per stick push, by tracking held moves, so a held stick does not race across stops.
- Unknown template tokens are left as written, not raised as errors, to keep test output pristine. A test checks that
  every boss template fills with no braces left.
- An e2e (`play_level.gd -- pad`) plays the whole level with pad events only (`RouteBot.use_pad`) and asserts
  `Controls.device` ended on PAD. The bot fails the run if it sends an action with no pad mapping.

## Rationale
One list holds every binding, so keyboard and pad cannot drift apart. The named actions stay the interface for the
player script and the test bot. The 0.5 dead zone is also enough to keep stick drift from flipping the on-screen text
to the pad while someone types. Stick up on a pad would fire jumps while the player aims the Hook up, and `move_up`
already exists for that aim.

## Alternatives Considered
- B: add pad events from code at startup. Rejected: bindings would live in two places.
- C: read the pad separately in the player script. Rejected: it duplicates every move check and bypasses the named
  actions the test bot drives.
- Analog walking speed, vibration, a rebinding screen and PlayStation or Switch names: out of scope for this work.

## Consequences
- The input map is the single source of truth, and tests read it (five existing tests now filter input-map events to
  `InputEventKey` before reading keycodes, since actions now also hold pad events).
- Skill text is authored as templates, so any new text that names a control must use them.
- Pad coverage in e2e is one level (the route bot's level 1 run), not every chapter.

## Related Code
- `project.godot` (input map)
- `scripts/control_prompts.gd`
- `tests/integration/test_pad_controls.gd`
- `tests/e2e/route_bot.gd` (`use_pad`, `send`)
- `tests/e2e/play_level.gd` (`-- pad`)
- `docs/superpowers/specs/2026-12-19-controller-support-design.md`
