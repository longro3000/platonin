# Controller support design

Date: 2026-12-19. Agreed with Nguyen Bui in conversation.

## Why

Nguyen Bui finds the game simply better on a controller. Their pad is a Flydigi Direwolf 4, which macOS (and Godot)
sees as an Xbox controller. This is for playing, not for a store release.

## Goals

- Every action works on an Xbox-layout pad, with the button layout below.
- On-screen text that names controls shows the device last used: keyboard keys or pad buttons.
- The keyboard keeps working, and the player can switch between keyboard and pad at any moment.

## Non-goals

- Vibration (Nguyen Bui: "okay with no vibration for now").
- A screen for changing buttons.
- PlayStation or Switch button names.
- Analog walking speed.

## Anti-goals

- Any change to how Hopmaru moves or how levels play. The bot's runs and every level's hearts must stay the same.
- Keyboard and pad bindings kept in two places that can drift apart.

## Button layout (Nguyen Bui approved)

| Pad | Action |
|---|---|
| Left stick + D-pad | `move_left` / `move_right` / `move_up` / `move_down` (up/down also aim the Hook) |
| A | `jump` |
| X | `slash` (katana) |
| Y | `throw` (shuriken) |
| B | `hook` |
| RT and RB | `dash` |
| Start | `map` |
| View (Back) | `reset` |

`jump` keeps its keyboard keys (Space, W, Up). Stick up does not jump, because on a pad it would fire jumps while the
player aims the Hook up. `move_up` already exists for that aim.

## Approaches

- **A (picked by Nguyen Bui): add pad events to the input map in `project.godot`.** One list holds every binding. A
  small helper tracks the last device and names an action's control for that device. The text on skill cards becomes a
  template filled in when the card shows.
- **B: add pad events from code at startup.** Rejected: bindings would live in two places.
- **C: read the pad separately in the player script.** Rejected: it duplicates every move check and bypasses the named
  actions the test bot drives.

## What gets built

1. **Input map.** Each action above gets its pad events in `project.godot` (`InputEventJoypadButton` and
   `InputEventJoypadMotion`). The stick and D-pad give full-speed movement past a dead zone, the same as a key press.
   The dead zone is the builder's call, set on the move actions.
2. **Last-device helper.** An autoload watches input events. A key or mouse press sets the device to keyboard. A pad
   button or a stick push past the dead zone sets it to pad. It emits a signal when the device changes. A function names
   an action's control for the current device: keyboard names as the HUD writes them today ("Z / L", "C / J"), pad
   names "A", "B", "X", "Y", "RT", "Start", "View", "Stick".
3. **On-screen text follows the device.**
   - The HUD controls line.
   - The Reset and Map buttons ("Reset (R)" becomes "Reset (View)").
   - The skill card's how-to line. Each boss's `skill_how_to` becomes a template, for example
     `"{dash} then {slash} on the ground: …"`, `"{down} + {slash} in the air: …"`, `"{hook} ({up} + {hook} aims up,
     {down} + {hook} aims down): …"`.
   - Any other text found that names a key.

   The text updates live when the device changes.
4. **Chapter map.** Stick or D-pad left/right steps between stops. A starts the selected level through `jump`
   (Godot's `ui_accept` covers only Enter, KP Enter and Space).
5. **Tests.**
   - Unit: the helper's naming and device switching.
   - Integration:
     - every action has a pad binding;
     - a pad press fires the same action a key does;
     - the HUD and the skill card text flip when the device changes.
   - e2e: a headless run that drives Hopmaru through a level with pad events only.
   - Every existing e2e keeps its result.

## Left to the builder

- The dead-zone value.
- The helper's file name.
- How the templates are filled in.
- How to keep the stick's small drift from flipping the text to "pad" while the player types on the keyboard. The
  dead-zone threshold is enough.
