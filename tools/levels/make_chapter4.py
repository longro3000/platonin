# ABOUTME: Writes chapter 4's level scenes (mountain temple: stone steps, lacquered walkways, hook trees, hook rings, monks,
# ABOUTME: tunnels inside the mountain, bending bamboo) from compact specs, and the prison under it (and grid test fixtures) from mazes drawn as text grids. Run from the project root: python3 tools/levels/make_chapter4.py (then reimport in Godot).
import sys
import os
from maze_grid import in_rects, parse, touches
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
STONE, CAVE, TEMPLE = 2, 5, 6
# The temple grounds' floor, and the great stage deck up on its pillars.
FLOOR, STAGE = 760, 520
# The great stage's lower decks, a tier down from the stage on their own pillars.
LOWER = 660
# Tunnels inside the mountain: the floor above them is a slab down to SLAB_BOTTOM, their floor is at CAVE_FLOOR.
SLAB_BOTTOM, CAVE_FLOOR = 800, 1040
# The mountain over its tunnels rises out of a jump's reach to MOUNTAIN_TOP; where it vaults over a cavern its underside
# is at VAULT.
MOUNTAIN_TOP, VAULT = 260, 680
# A ring's art reaches this far above its center: a ring bolted in a roof hangs this far under it.
RING_TOP = 8
ROPE = 170          # rope ninja rope_length: the bottom of his swing is a standing ninja's height over the floor
# Hidden gates and the secret heart, picked at random for 4-1..4-3:
#   python3 -c "import random; h=random.sample(['4-1','4-2','4-3'], random.choice([1,2])); print('hidden:', h, 'secret:', random.choice(['4-1','4-2','4-3']))"
#   hidden: ['4-2'] secret: 4-2
HEADER = '''[gd_scene load_steps=%d format=3]

[ext_resource type="Script" path="res://scripts/level.gd" id="1_level"]
[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="2_player"]
[ext_resource type="PackedScene" path="res://scenes/platform.tscn" id="3_platform"]
[ext_resource type="PackedScene" path="res://scenes/goal.tscn" id="4_goal"]
[ext_resource type="PackedScene" path="res://scenes/stone_lantern.tscn" id="5_lantern"]
[ext_resource type="PackedScene" path="res://scenes/temple_backdrop.tscn" id="6_backdrop"]
[ext_resource type="PackedScene" path="res://scenes/hud.tscn" id="7_hud"]
[ext_resource type="Resource" path="res://resources/chapter_4.tres" id="8_chapter"]
[ext_resource type="PackedScene" path="res://scenes/samurai.tscn" id="11_samurai"]
[ext_resource type="PackedScene" path="res://scenes/archer.tscn" id="12_archer"]
[ext_resource type="Script" path="res://scripts/shake_camera.gd" id="13_camera"]
[ext_resource type="PackedScene" path="res://scenes/rope_ninja.tscn" id="14_ninja"]
[ext_resource type="PackedScene" path="res://scenes/temple_monk.tscn" id="16_monk"]
[ext_resource type="PackedScene" path="res://scenes/spikes.tscn" id="17_spikes"]
[ext_resource type="PackedScene" path="res://scenes/crate.tscn" id="18_crate"]
'''
LOG_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/swinging_log.tscn" id="19_log"]
'''
CRUMBLE_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/crumbling_floor.tscn" id="20_crumble"]
'''
BREAKABLE_WALL_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/breakable_wall.tscn" id="21_breakable_wall"]
'''
SECRET_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/secret_heart.tscn" id="22_secret_heart"]
'''
TREE_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/hook_tree.tscn" id="23_tree"]
'''
RING_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/hook_ring.tscn" id="24_ring"]
'''
TORII_RESOURCE = '''[ext_resource type="Texture2D" path="res://assets/sprites/torii.png" id="25_torii"]
'''
BAMBOO_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/bending_bamboo.tscn" id="15_bamboo"]
'''
SCENES = {"samurai": "11_samurai", "archer": "12_archer", "monk": "16_monk", "lantern": "5_lantern", "crate": "18_crate"}
TOP_Y = 140
BOTTOM_Y = 900
KILL_Y = 1000
RAVINE_SHADE = "Color(0.13, 0.1, 0.14, 0.94)"
CAVE_SHADE = "Color(0.06, 0.05, 0.07, 0.97)"
# Levels with tunnels reach further down: the camera and the kill line go below the cave floor.
DEEP_BOTTOM = 1200
DEEP_KILL = 1300
# The torii art is 48px tall, drawn at 2x and centred: this far above the floor its posts stand on.
TORII_HALF_HEIGHT = 48
# Gates up the approach are shaded a little, so they read as scenery set back from the path, not as the goal's gate.
TORII_SHADE = "Color(0.74, 0.7, 0.78, 1)"


def num(v):
    return ("%d" % v) if float(v).is_integer() else ("%g" % v)


def vec(x, y):
    return "Vector2(%s, %s)" % (num(x), num(y))


def level(spec):
    header = HEADER + (LOG_RESOURCE if "logs" in spec else "") + (CRUMBLE_RESOURCE if "crumbles" in spec else "") \
        + (BREAKABLE_WALL_RESOURCE if "secret" in spec or "gate_wall" in spec else "") \
        + (SECRET_RESOURCE if "secret" in spec else "") + (TREE_RESOURCE if "trees" in spec else "") \
        + (RING_RESOURCE if "rings" in spec else "") + (TORII_RESOURCE if "gates" in spec else "") \
        + (BAMBOO_RESOURCE if "bamboos" in spec else "")
    out = [header % (header.count("[ext_resource") + 1)]
    kill = spec.get("kill", KILL_Y)
    out.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %s.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\n' % (spec["root"], kill, spec["title"]))
    out.append('[node name="Backdrop" parent="." instance=ExtResource("6_backdrop")]\nposition = Vector2(0, 200)\ntint = Color(%s, %s, %s, 1)\n' % spec["tint"])
    for ravine in spec.get("ravines", []):
        # The drop below a gap, from its floors' height (the temple grounds' floor unless given) down to the kill line.
        name, left, right = ravine[:3]
        top = ravine[3] if len(ravine) > 3 else FLOOR
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, kill, RAVINE_SHADE))
    for name, left, right, top, bottom in spec.get("caves", []):
        # The dark of a tunnel inside the mountain, behind its walls and floor.
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, bottom, CAVE_SHADE))
    out.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(*spec["spawn"]))
    tops, spans, bottoms = {}, {}, {}
    for p in spec["platforms"]:
        name, left, right, top, bottom = p[:5]
        tops[name] = top
        bottoms[name] = bottom
        spans[name] = (left, right)
    for name, x, on in spec.get("gates", []):
        # Red gates up the approach: scenery behind everything else, their posts standing on the floor.
        left, right = spans[on]
        assert left < x < right, (name, on)
        out.append('[node name="%s" type="Sprite2D" parent="."]\nself_modulate = %s\nposition = %s\nscale = Vector2(2, 2)\ntexture = ExtResource("25_torii")\n' % (name, TORII_SHADE, vec(x, tops[on] - TORII_HALF_HEIGHT)))
    for p in spec["platforms"]:
        name, left, right, top, bottom, style = p[:6]
        w, h = right - left, bottom - top
        lines = ['[node name="%s" parent="." instance=ExtResource("3_platform")]' % name,
                 "position = %s" % vec(left + w / 2, top + h / 2), "size = %s" % vec(w, h)]
        if style:
            lines.append("style = %d" % style)
        if len(p) > 6:
            lines.append("tile_offset = %s" % vec(*p[6]))
        out.append("\n".join(lines) + "\n")
    for crumble in spec.get("crumbles", []):
        name, left, right = crumble[:3]
        top = crumble[3] if len(crumble) > 3 else FLOOR
        out.append('[node name="%s" parent="." instance=ExtResource("20_crumble")]\nposition = %s\nwidth = %s.0\n' % (name, vec((left + right) / 2, top + 8), right - left))
    for name, x, on, height in spec.get("bamboos", []):
        left, right = spans[on]
        assert left < x < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("15_bamboo")]\nposition = %s\nheight = %s.0\n' % (name, vec(x, tops[on]), height))
    for tree in spec.get("trees", []):
        # A hook tree's origin is its trunk's foot, on the floor's top.
        name, x, on, trunk_height, canopy_width, branch_side = tree[:6]
        left, right = spans[on]
        assert left < x < right, (name, on)
        lines = ['[node name="%s" parent="." instance=ExtResource("23_tree")]' % name, "position = %s" % vec(x, tops[on]),
                 "trunk_height = %s.0" % trunk_height, "canopy_width = %s.0" % canopy_width, "branch_side = %d" % branch_side]
        if len(tree) > 6:
            lines.append("branch_reach = %s.0" % tree[6])
        out.append("\n".join(lines) + "\n")
    for name, x, y, stalk_on in spec.get("rings", []):
        # A ring on a stalk standing on a floor, on a pole rising out of the drop from as low as the given y, or (without
        # either) bolted in place, such as into a cave roof.
        lines = ['[node name="%s" parent="." instance=ExtResource("24_ring")]' % name, "position = %s" % vec(x, y)]
        if isinstance(stalk_on, str):
            left, right = spans[stalk_on]
            assert left < x < right and y < tops[stalk_on], (name, stalk_on)
            lines.append("stalk_height = %s.0" % (tops[stalk_on] - y))
        elif stalk_on is not None:
            assert y < stalk_on, name
            lines.append("stalk_height = %s.0" % (stalk_on - y))
        out.append("\n".join(lines) + "\n")
    # Breakable walls come before every foe in the tree, so an opened wall's dark inside is drawn under a foe who
    # follows Hopmaru into its chamber.
    if "secret" in spec:
        name, left, right, top, bottom, offset = spec["secret"]["wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\nhides = &"secret"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), STONE, vec(*offset)))
        out.append('[node name="SecretHeart" parent="." instance=ExtResource("22_secret_heart")]\nposition = %s\n' % vec(*spec["secret"]["heart"]))
    if "gate_wall" in spec:
        # A hidden gate: a breakable wall over the chamber; the Goal comes after it, so it is drawn over the chamber's
        # dark inside but under the wall's face until Hopmaru breaks it.
        name, left, right, top, bottom, offset = spec["gate_wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\nhides = &"gate"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), STONE, vec(*offset)))
    for kind, name, x, on in spec["things"]:
        top = tops[on]
        left, right = spans[on]
        assert left < x < right, (name, on)
        if kind == "ninja":
            out.append('[node name="%s" parent="." instance=ExtResource("14_ninja")]\nposition = %s\n' % (name, vec(x, top - 16 - ROPE)))
            continue
        y = top - 16 if kind in ("samurai", "archer", "monk") else top
        out.append('[node name="%s" parent="." instance=ExtResource("%s")]\nposition = %s\n' % (name, SCENES[kind], vec(x, y)))
    for name, x, on, width in spec.get("spikes", []):
        left, right = spans[on]
        assert left < x - width / 2 and x + width / 2 < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("17_spikes")]\nposition = %s\nwidth = %s.0\n' % (name, vec(x, tops[on]), width))
    for log in spec.get("logs", []):
        name, x, ceiling, swing, phase = log[:5]
        # Hung from a walkway's or slab's underside so its hitbox swings through the middle of a player standing on the
        # floor below (the temple grounds' floor, or the named floor).
        floor_top = tops[log[5]] if len(log) > 5 else FLOOR
        anchor_y = bottoms[ceiling]
        rope = floor_top - 16 + 6 - anchor_y
        lines = ['[node name="%s" parent="." instance=ExtResource("19_log")]' % name, "position = %s" % vec(x, anchor_y),
                 "rope_length = %s.0" % rope, "swing_degrees = %s.0" % swing]
        if phase:
            lines.append("phase = %s" % phase)
        out.append("\n".join(lines) + "\n")
    gx, on = spec["goal"]
    out.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(gx, tops[on] - 56))
    out.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    out.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = -40\nlimit_top = %d\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (spec.get("top", TOP_Y), spec["width"] + 40, spec.get("bottom", BOTTOM_Y)))
    out.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    return "\n".join(out)


# --- Prison mazes drawn as text grids (the legend is maze_grid.LEGEND) ---

# One grid character is a CELL x CELL square; cell (col, row) spans x col*CELL..(col+1)*CELL, y row*CELL..(row+1)*CELL.
CELL = 64
# Platform.Style values: the prison's dressed stone, and the wooden planks every one-way ledge is drawn as, so a ledge
# Hopmaru can drop or jump through never looks like the solid rock around it; and the temple halls' dark wood and red
# pillars, for the rock of the climb above the prison (its ledges stay planks).
PRISON = 7
PLANK = 8
HALL = 9
# A rock rect under more rock reaches this far (one 16px tile at 2x) up into it, drawn first, so the rock drawn after it
# hides its lit top lip: no lip shows inside solid rock. Likewise a rock rect standing on more rock (a wall column on a
# floor) reaches this far down into it, drawn after it, over the lit lip of the floor's top.
TILE = 32
# A one-way ledge is this thick, at the top of its cells.
LEDGE = 16
# Every one-way ledge joins the Player's see-through group (Player.SEE_THROUGH_GROUP), as a hook tree's canopy does:
# standing on it, Down + Hook reaches a foe on the floor below.
SEE_THROUGH_GROUP = "hook_see_through"
# Pixels between guards in a pack's line: PrisonGuard.GUARD_SPACING.
GUARD_SPACING = 40
# The kill line sits this far below the maze's bottom.
GRID_KILL_DROP = 200
# How far above the floor a thing's origin stands: foes and the spawn point are 32px tall and centered, the goal's gate
# is 112px tall, and a lever is mounted at a slash's height on the wall.
STANDING = 16
GOAL_RISE = 56
LEVER_RISE = 32
# Hopmaru's body is this tall: a fall in a shut room must cross the room's floor by more than it before the kill line,
# so the room lets him go (its entry door opening) before he is brought back outside it.
PLAYER_BODY = 2 * STANDING
# Levers and gates share a painted mark: IronGate.MARK_COLORS has four.
MARKS = 4
# What a breakable wall may hide: BreakableWall.HIDDEN_THINGS.
HIDDEN_THINGS = ("gate", "secret", "shortcut")
# What a thing can stand on.
FLOORS = "#-bB"
# A hint is a label this wide and tall, standing on its cell's floor and centered on the cell, so a line of control text
# fits it on keyboard or pad.
HINT_WIDTH = 640
HINT_HEIGHT = 32
# The resources a grid level may use, in header order: (id, type, path). Only those the level uses are written.
GRID_RESOURCES = [
    ("1_level", "Script", "res://scripts/level.gd"),
    ("2_player", "PackedScene", "res://scenes/player.tscn"),
    ("3_platform", "PackedScene", "res://scenes/platform.tscn"),
    ("4_goal", "PackedScene", "res://scenes/goal.tscn"),
    ("5_lantern", "PackedScene", "res://scenes/stone_lantern.tscn"),
    ("7_hud", "PackedScene", "res://scenes/hud.tscn"),
    ("8_chapter", "Resource", "res://resources/chapter_4.tres"),
    ("11_samurai", "PackedScene", "res://scenes/samurai.tscn"),
    ("12_archer", "PackedScene", "res://scenes/archer.tscn"),
    ("13_camera", "Script", "res://scripts/shake_camera.gd"),
    ("14_ninja", "PackedScene", "res://scenes/rope_ninja.tscn"),
    ("16_monk", "PackedScene", "res://scenes/temple_monk.tscn"),
    ("17_spikes", "PackedScene", "res://scenes/spikes.tscn"),
    ("18_crate", "PackedScene", "res://scenes/crate.tscn"),
    ("21_breakable_wall", "PackedScene", "res://scenes/breakable_wall.tscn"),
    ("24_ring", "PackedScene", "res://scenes/hook_ring.tscn"),
    ("26_prison_backdrop", "PackedScene", "res://scenes/prison_backdrop.tscn"),
    ("27_lever", "PackedScene", "res://scenes/lever.tscn"),
    ("28_iron_gate", "PackedScene", "res://scenes/iron_gate.tscn"),
    ("29_prison_guard", "PackedScene", "res://scenes/prison_guard.tscn"),
    ("30_control_text", "Script", "res://scripts/control_text.gd"),
    ("31_sliding_door", "PackedScene", "res://scenes/sliding_door.tscn"),
    ("32_locked_room", "PackedScene", "res://scenes/locked_room.tscn"),
    ("33_mist", "PackedScene", "res://scenes/mist.tscn"),
    ("34_mist_ambush", "PackedScene", "res://scenes/mist_ambush.tscn"),
    ("35_hall_backdrop", "PackedScene", "res://scenes/temple_hall_backdrop.tscn"),
]
# Lone foes: (grid character, node name, resource id).
GRID_FOES = [("s", "Samurai", "11_samurai"), ("a", "Archer", "12_archer"), ("m", "Monk", "16_monk")]


def _floor_y(cell):
    """The top of the floor under a cell: its bottom edge."""
    return (cell[1] + 1) * CELL


def _mid_x(cell):
    return cell[0] * CELL + CELL / 2


def _rock_above(maze, cell, what):
    """The y of the underside of the nearest rock straight above a cell, for what hangs from it (a ring's bolt, a rope
    ninja's rope) through open cells only, never through a wall, a ledge or a gate."""
    col, row = cell
    while maze.at(col, row - 1) != "#":
        row -= 1
        if maze.at(col, row) != ".":
            raise ValueError("%s at col %d row %d must hang from the rock above through open cells only" % (
                what, cell[0], cell[1]))
    return row * CELL


def _needs_floor(maze, cell, what):
    col, row = cell
    if maze.at(col, row + 1) not in FLOORS:
        raise ValueError("%s at col %d row %d has no floor under it" % (what, col, row))


def _platform(name, left, top, right, bottom, extra=(), groups=(), style=PRISON):
    joins = (' groups=[%s]' % ", ".join('"%s"' % group for group in groups)) if groups else ""
    lines = ['[node name="%s" parent="."%s instance=ExtResource("3_platform")]' % (name, joins),
             "position = %s" % vec((left + right) / 2, (top + bottom) / 2), "size = %s" % vec(right - left, bottom - top),
             "style = %d" % style]
    return "\n".join(lines + list(extra)) + "\n"


def _instance(name, rid, position, extra=()):
    lines = ['[node name="%s" parent="." instance=ExtResource("%s")]' % (name, rid), "position = %s" % vec(*position)]
    return "\n".join(lines + list(extra)) + "\n"


def _check_spec(maze, spec, walls):
    for char, what in (("S", "start"), ("G", "goal")):
        if len(maze.cells(char)) != 1:
            raise ValueError("a maze needs exactly one S and one G: it has %d %s cells" % (len(maze.cells(char)), what))
    packs = maze.runs("P")
    if len(spec["facings"]) != len(packs):
        raise ValueError("%d facings for %d guard packs" % (len(spec["facings"]), len(packs)))
    for facing in spec["facings"]:
        if facing not in (1, -1):
            raise ValueError("a pack's facing is 1 or -1, not %r" % (facing,))
    if len(spec["hides"]) != len(walls):
        raise ValueError("%d hides for %d breakable walls" % (len(spec["hides"]), len(walls)))
    for hidden in spec["hides"]:
        if hidden not in HIDDEN_THINGS:
            raise ValueError("a breakable wall hides one of %s, not %r" % (HIDDEN_THINGS, hidden))
    if len(maze.cells("L")) > MARKS:
        raise ValueError("%d levers, but only %d marks to tell them apart" % (len(maze.cells("L")), MARKS))
    for char, what in (("S", "the start"), ("G", "the goal"), ("L", "a lever"), ("P", "a guard"), ("s", "a samurai"),
                       ("a", "an archer"), ("m", "a monk"), ("n", "a rope ninja"), ("o", "a lantern"),
                       ("u", "an unlit lantern"), ("c", "a crate"), ("^", "spikes"), ("x", "a pack spot")):
        for cell in maze.cells(char):
            _needs_floor(maze, cell, what)
    for col, row, _template in spec.get("hints", []):
        _needs_floor(maze, (col, row), "a hint")


def _hung(maze, run, what):
    """The (x, y, height) of a gate or door filling a vertical run of cells: centered on the run, which must hang from the
    rock above it and reach down to a floor."""
    (col, top_row), bottom_row = run[0], run[-1][1]
    if top_row == 0 or maze.at(col, top_row - 1) != "#":
        raise ValueError("the %s at col %d row %d must hang from rock" % (what, col, top_row))
    if maze.at(col, bottom_row + 1) not in "#-":
        raise ValueError("the %s at col %d row %d must reach down to a floor" % (what, col, top_row))
    top, bottom = top_row * CELL, (bottom_row + 1) * CELL
    return _mid_x(run[0]), (top + bottom) / 2, bottom - top


def _spans(cells):
    """A room's cells as px rects (x, y, w, h): one per row's run of cells, top row first."""
    runs = []
    for col, row in sorted(cells, key=lambda cell: (cell[1], cell[0])):
        if runs and runs[-1][1] == row and runs[-1][0] + runs[-1][2] == col:
            runs[-1][2] += 1
        else:
            runs.append([col, row, 1])
    return [(col * CELL, row * CELL, w * CELL, CELL) for col, row, w in runs]


def _check_kill_line(kill_y, spans):
    """Raises ValueError unless the kill line lies more than PLAYER_BODY below every span's bottom."""
    for x, y, w, h in spans:
        if kill_y - (y + h) <= PLAYER_BODY:
            raise ValueError("the kill line at y %s is not more than %dpx below the room span at (%s, %s)" % (
                num(kill_y), PLAYER_BODY, num(x), num(y)))


def _rect2s(rects):
    return "Array[Rect2]([%s])" % ", ".join("Rect2(%s)" % ", ".join(num(v) for v in rect) for rect in rects)


def _node_paths(names):
    return "Array[NodePath]([%s])" % ", ".join('NodePath("../%s")' % name for name in names)


def _over_the_goal(maze, rect):
    """A wall that hides the gate reaches one cell sideways over the goal standing right beside it, so its face hides
    the gate until it breaks: (col, w) of the widened wall."""
    col, row, w, h = rect
    goal_col, goal_row = maze.cells("G")[0]
    if row <= goal_row < row + h:
        if goal_col == col + w:
            return col, w + 1
        if goal_col == col - 1:
            return col - 1, w + 1
    raise ValueError("the wall at col %d row %d hides the gate, so it must stand right beside the goal" % (col, row))


def _hint(number, cell, template):
    """A label standing on the cell's floor, centered on it, whose ControlText child fills in the template's controls."""
    x, floor = _mid_x(cell), _floor_y(cell)
    label = ['[node name="Hint%d" type="Label" parent="."]' % number,
             "offset_left = %s" % num(x - HINT_WIDTH / 2), "offset_top = %s" % num(floor - HINT_HEIGHT),
             "offset_right = %s" % num(x + HINT_WIDTH / 2), "offset_bottom = %s" % num(floor),
             "theme_override_colors/font_outline_color = Color(0.102, 0.11, 0.173, 1)",
             "theme_override_constants/outline_size = 6", "horizontal_alignment = 1"]
    text = ['[node name="ControlText" type="Node" parent="Hint%d"]' % number, 'script = ExtResource("30_control_text")',
            'template = "%s"' % template]
    return "\n".join(label) + "\n\n" + "\n".join(text) + "\n"


def grid_level(spec, out_path=None):
    """A prison level's scene text from a maze drawn as a text grid: spec["grid"] (its rows), "root", "title", "darkness",
    "facings" (1 or -1 per guard pack, in reading order) and "hides" (per breakable wall, in reading order); "tint" and
    "hints" ((col, row, template) each: a control text label standing on that cell's floor) and "ring_lift" ({(col, row):
    pixels} raising a hook ring that far above its cell's middle) are optional, as are "style" (the Platform.Style of
    its rock, bolts and breakable walls; PRISON by default), "backdrop" (its backdrop's resource id; the prison's by
    default), "rooms" (a seed cell per locked room: the room is every cell joined to it short of rock and doors, with
    two or more doors), "mist" ((col, row, w, h) rects, in cells) and "ambushes" (the cells of foes that step out of the
    mist). Written to out_path when given. Breakable walls come before every foe in the tree, so an opened wall's dark
    inside never draws over a foe walking through it; a wall that hides the gate also covers the goal beside it. Rooms
    come after every foe, as children of the level, since each watches its ../Player."""
    maze = parse(spec["grid"])
    cols, rows = maze.size
    width, height = cols * CELL, rows * CELL
    walls = sorted([(rect, False) for rect in maze.rects("B")] + [(rect, True) for rect in maze.rects("b")],
                   key=lambda wall: (wall[0][1], wall[0][0]))
    _check_spec(maze, spec, walls)
    style = spec.get("style", PRISON)
    body = []
    body.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %d.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\ndarkness = %s\nmaze_rows = PackedStringArray(%s)\n'
                % (spec["root"], height + GRID_KILL_DROP, spec["title"], num(spec["darkness"]),
                   ", ".join('"%s"' % row for row in maze.rows)))
    backdrop = '[node name="Backdrop" parent="." instance=ExtResource("%s")]\n' % spec.get("backdrop", "26_prison_backdrop")
    if "tint" in spec:
        backdrop += "tint = Color(%s, %s, %s, 1)\n" % spec["tint"]
    body.append(backdrop)
    start = maze.cells("S")[0]
    body.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(_mid_x(start), _floor_y(start) - STANDING))
    # Rock, bottom rows first: a rect under more rock reaches a tile up into it and is drawn over by it, and a rect
    # standing on more rock reaches a tile down over it.
    rocks = []
    for number, (col, row, w, h) in enumerate(maze.rects("#"), 1):
        top, bottom = row * CELL, (row + h) * CELL
        if row > 0 and all(maze.at(x, row - 1) == "#" for x in range(col, col + w)):
            top -= TILE
        if row + h < rows and all(maze.at(x, row + h) == "#" for x in range(col, col + w)):
            bottom += TILE
        rocks.append((row, col, _platform("Rock%d" % number, col * CELL, top, (col + w) * CELL, bottom, style=style)))
    body.extend(text for _, _, text in sorted(rocks, key=lambda rock: (-rock[0], rock[1])))
    for number, run in enumerate(maze.runs("-"), 1):
        (left_col, row), right_col = run[0], run[-1][0]
        body.append(_platform("Ledge%d" % number, left_col * CELL, row * CELL, (right_col + 1) * CELL, row * CELL + LEDGE,
                              ["one_way = true"], [SEE_THROUGH_GROUP], PLANK))
    rings = []
    lifts = spec.get("ring_lift", {})
    for cell, lift in lifts.items():
        if cell not in maze.cells("R"):
            raise ValueError("a ring lift at col %d row %d names no hook ring" % cell)
        if not 0 <= lift <= CELL / 2 - RING_TOP:
            raise ValueError("a ring lift of %dpx at col %d row %d raises the ring out of its cell" % ((lift,) + cell))
    for number, cell in enumerate(maze.cells("R"), 1):
        # A ring hangs at its cell's middle (or as high above it as its lift), on a spur of rock reaching down from the
        # rock above to the ring's top.
        x, y = _mid_x(cell), cell[1] * CELL + CELL / 2 - lifts.get(cell, 0)
        roof = _rock_above(maze, cell, "a hook ring")
        if roof < y - RING_TOP:
            body.append(_platform("Bolt%d" % number, x - 16, roof, x + 16, y - RING_TOP, style=style))
        rings.append(_instance("Ring%d" % number, "24_ring", (x, y)))
    levers = []
    for number, (lever, gate) in enumerate(maze.lever_gates(), 1):
        x, y, gate_height = _hung(maze, gate, "iron gate")
        body.append(_instance("Gate%d" % number, "28_iron_gate", (x, y),
                              ["height = %d.0" % gate_height, "mark = %d" % (number - 1)]))
        levers.append(_instance("Lever%d" % number, "27_lever", (_mid_x(lever), _floor_y(lever) - LEVER_RISE),
                                ['gate = NodePath("../Gate%d")' % number, "mark = %d" % (number - 1)]))
    doors = maze.doors()
    for number, door in enumerate(doors, 1):
        x, y, door_height = _hung(maze, door, "sliding door")
        body.append(_instance("Door%d" % number, "31_sliding_door", (x, y), ["height = %d.0" % door_height]))
    rooms = []  # (cells, door numbers), one per seed
    for seed in spec.get("rooms", []):
        cells = maze.room(seed)
        numbers = [number for number, door in enumerate(doors, 1) if touches(door, cells)]
        if len(numbers) < 2:
            raise ValueError("the room at col %d row %d has %d door(s): a locked room needs one at each way in and out"
                             % (seed[0], seed[1], len(numbers)))
        rooms.append((cells, numbers))
    spans = [_spans(cells) for cells, _numbers in rooms]
    _check_kill_line(height + GRID_KILL_DROP, [span for room_spans in spans for span in room_spans])
    for number, (((col, row, w, h), floor_block), hidden) in enumerate(zip(walls, spec["hides"]), 1):
        if hidden == "gate":
            col, w = _over_the_goal(maze, (col, row, w, h))
        extra = ["style = %d" % style] + (["floor_block = true"] if floor_block else []) + ['hides = &"%s"' % hidden]
        body.append(_instance("Wall%d" % number, "21_breakable_wall", ((col + w / 2) * CELL, (row + h / 2) * CELL),
                              ["size = %s" % vec(w * CELL, h * CELL)] + extra))
    for number, run in enumerate(maze.runs("^"), 1):
        body.append(_instance("Spikes%d" % number, "17_spikes", ((run[0][0] + len(run) / 2) * CELL, _floor_y(run[0])),
                              ["width = %d.0" % (len(run) * CELL)]))
    # Lit and unlit lanterns, numbered together in reading order.
    for number, cell in enumerate(sorted(maze.cells("o") + maze.cells("u"), key=lambda cell: (cell[1], cell[0])), 1):
        unlit = ["lit = false"] if maze.at(*cell) == "u" else []
        body.append(_instance("Lantern%d" % number, "5_lantern", (_mid_x(cell), _floor_y(cell)), unlit))
    for number, cell in enumerate(maze.cells("c"), 1):
        body.append(_instance("Crate%d" % number, "18_crate", (_mid_x(cell), _floor_y(cell))))
    for number, (col, row, template) in enumerate(spec.get("hints", []), 1):
        body.append(_hint(number, (col, row), template))
    body.extend(rings)
    body.extend(levers)
    # Foes, after every breakable wall; foes lists (cell, node name) in tree order.
    foes = []
    for number, (run, facing) in enumerate(zip(maze.runs("P"), spec["facings"]), 1):
        # One guard per P, standing GUARD_SPACING apart in a line centered on the run.
        middle = (run[0][0] + len(run) / 2) * CELL
        for i, cell in enumerate(run):
            x = middle + (i - (len(run) - 1) / 2) * GUARD_SPACING
            body.append(_instance("Pack%dGuard%d" % (number, i + 1), "29_prison_guard", (x, _floor_y(cell) - STANDING),
                                  ['pack = &"pack%d"' % number, "start_facing = %d.0" % facing]))
            foes.append((cell, "Pack%dGuard%d" % (number, i + 1)))
    for char, name, rid in GRID_FOES:
        for number, cell in enumerate(maze.cells(char), 1):
            body.append(_instance("%s%d" % (name, number), rid, (_mid_x(cell), _floor_y(cell) - STANDING)))
            foes.append((cell, "%s%d" % (name, number)))
    for number, cell in enumerate(maze.cells("n"), 1):
        # Hung from the rock above: the bottom of his swing is a standing ninja's height over the floor, or a little
        # higher, so the rock must be three cells above his floor.
        anchor, floor_y = _rock_above(maze, cell, "a rope ninja"), _floor_y(cell)
        if not ROPE + STANDING <= floor_y - anchor <= ROPE + STANDING + CELL / 2:
            raise ValueError("the rope ninja at col %d row %d needs rock %d-%dpx above his floor, not %d" % (
                cell[0], cell[1], ROPE + STANDING, ROPE + STANDING + CELL // 2, floor_y - anchor))
        body.append(_instance("Ninja%d" % number, "14_ninja", (_mid_x(cell), anchor)))
        foes.append((cell, "Ninja%d" % number))
    for number, ((cells, numbers), room_spans) in enumerate(zip(rooms, spans), 1):
        body.append('[node name="Room%d" parent="." instance=ExtResource("32_locked_room")]\ndoors = %s\nfoes = %s\n'
                    'spans = %s\n' % (number, _node_paths("Door%d" % door for door in numbers),
                                      _node_paths(name for cell, name in foes if cell in cells), _rect2s(room_spans)))
    # Extra pack spots, the rooms with the most floor first (a stable sort, so ties keep reading order).
    floor = [sum(1 for col, row in cells if maze.at(col, row + 1) in FLOORS) for cells, _numbers in rooms]
    spots = []
    for run in maze.runs("x"):
        room = next((index for index, (cells, _numbers) in enumerate(rooms) if run[0] in cells), None)
        if room is None:
            raise ValueError("the pack spot at col %d row %d is outside every room" % run[0])
        spots.append((run, room))
    spots.sort(key=lambda spot: -floor[spot[1]])
    for number, (run, room) in enumerate(spots, 1):
        body.append('[node name="ExtraPackSpot%d" type="Marker2D" parent="."]\nposition = %s\nmetadata/room = NodePath("../Room%d")\n'
                    % (number, vec((run[0][0] + len(run) / 2) * CELL, _floor_y(run[0])), room + 1))
    mist = spec.get("mist", [])
    named = dict(foes)
    for number, cell in enumerate(spec.get("ambushes", []), 1):
        if not in_rects(cell, mist):
            raise ValueError("the ambush at col %d row %d lies outside the mist" % cell)
        if cell not in named:
            raise ValueError("the ambush at col %d row %d stands on no foe" % cell)
        body.append('[node name="Ambush%d" parent="." instance=ExtResource("34_mist_ambush")]\nfoe = NodePath("../%s")\n'
                    % (number, named[cell]))
    goal = maze.cells("G")[0]
    body.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(_mid_x(goal), _floor_y(goal) - GOAL_RISE))
    body.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    body.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = 0\nlimit_top = 0\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (width, height))
    if mist:
        body.append('[node name="Mist" parent="." instance=ExtResource("33_mist")]\nrects = %s\n'
                    % _rect2s([(col * CELL, row * CELL, w * CELL, h * CELL) for col, row, w, h in mist]))
    body.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    used = "".join(body)
    header = "".join('[ext_resource type="%s" path="%s" id="%s"]\n' % (kind, path, rid)
                     for rid, kind, path in GRID_RESOURCES if 'ExtResource("%s")' % rid in used)
    text = "\n".join(["[gd_scene load_steps=%d format=3]\n\n%s" % (header.count("[ext_resource") + 1, header)] + body)
    if out_path:
        with open(out_path, "w") as scene:
            scene.write(text)
    return text


WALL_L = ("WallLeft", -40, 0, -100, KILL_Y, STONE)


def wall_r(x):
    return ("WallRight", x, x + 40, -100, KILL_Y, STONE)


# The outer walls of a level that reaches down into the tunnels.
WALL_L_DEEP = ("WallLeft", -40, 0, -100, DEEP_KILL, STONE)


def wall_r_deep(x):
    return ("WallRight", x, x + 40, -100, DEEP_KILL, STONE)


def floor(name, left, right):
    return (name, left, right, FLOOR, KILL_Y, STONE)


def step(name, left, right, top):
    """Stone steps, terraces and ledges: solid down to the kill line, their top wherever the slope puts it."""
    return (name, left, right, top, KILL_Y, STONE)


def walkway(name, left, right, top=STAGE):
    """A lacquered wooden walkway or deck, 32px thick (the great stage's deck unless given another height)."""
    return (name, left, right, top, top + 32, TEMPLE)


def pillars(prefix, deck, xs):
    """The tall wooden pillars a deck stands on, 24px wide, from under the deck down to the kill line."""
    name, left, right, top, bottom = deck[:5]
    assert all(left + 24 < x < right - 24 for x in xs), (prefix, name)
    return [("%s%d" % (prefix, i + 1), x - 12, x + 12, bottom, KILL_Y, TEMPLE) for i, x in enumerate(xs)]


def ground(name, left, right, top=FLOOR):
    """Stone ground (or a cliff, with a higher top) solid down past a deep level's kill line."""
    return (name, left, right, top, DEEP_KILL, STONE)


def slab(name, left, right):
    """The temple grounds' floor as a slab over a tunnel."""
    return (name, left, right, FLOOR, SLAB_BOTTOM, STONE)


def cave(name, left, right, top=CAVE_FLOOR):
    """A tunnel's rock floor (or a ledge in it, with a higher top), solid down past the kill line."""
    return (name, left, right, top, DEEP_KILL, CAVE)


def rock(name, left, right, bottom):
    """The mountain over a tunnel, from out of a jump's reach down to the tunnel's roof."""
    return (name, left, right, MOUNTAIN_TOP, bottom, CAVE)


def roof_bolt(name, ring_x, ring_y, roof):
    """A spur of rock hanging from a tunnel's roof down to the top of the ring bolted under it."""
    return (name, ring_x - 16, ring_x + 16, roof, ring_y - RING_TOP, CAVE)


# A bending bamboo stands 40px clear of the roof's end and 60px short of the floor it flings onto, 80px tall (a jump up
# onto it); its fling tops out 260px above its top, 60px over that floor, so steering right once above it lands on it.
# Trees are (name, trunk x, floor, trunk height, canopy width, branch side[, branch reach]). A tree's hook point hangs
# 120px (or the branch reach) out to its branch side and 40px under its canopy top; standing on its canopy, Down + I
# hooks a foe below. Every canopy has a floor beside it, a hop below it, to climb on from.
LEVELS = {
  # Up the stone steps under red gates to a veranda, a hop onto a maple over a samurai at the edge of the gap, then two
  # maples' long branches to swing across it (a far veranda gives the far maple a perch too); up to an overlook, onto
  # the canopy above the first monk, through the courtyard and up the last steps to the stage, where the gate stands
  # guarded.
  "level_4_1.tscn": {
    "root": "TempleApproach", "title": "Temple Approach", "tint": ("1", "0.97", "0.92"), "spawn": (100, 720),
    "width": 5500,
    "platforms": [WALL_L, floor("FloorA", 0, 1200),
      step("StepA", 1200, 1340, 710), step("StepB", 1340, 1480, 660), step("StepC", 1480, 1620, 610),
      step("StepD", 1620, 1760, 560),
      # The veranda runs on from the top step over the terrace, ending a hop short of the near maple's canopy.
      walkway("Veranda", 1760, 2050, 560), step("Terrace", 1760, 2200, 700),
      # The far veranda hangs over FloorB a hop below the far maple's canopy; a hop up from the step beyond reaches it.
      step("FloorB", 2720, 3120, 700), walkway("VerandaFar", 2860, 3060, 580), step("StepFar", 3120, 3300, 640),
      step("Overlook", 3300, 3600, 600),
      floor("Courtyard", 3600, 4400),
      step("StepF", 4400, 4540, 700), step("StepG", 4540, 4680, 640), step("StepH", 4680, 4820, 580),
      walkway("Stage", 4820, 5500), step("StageBase", 4820, 5500, STAGE + 32),
      wall_r(5500)],
    "ravines": [("Ravine", 2200, 2720, 700)],
    "gates": [("ToriiLower", 420, "FloorA"), ("ToriiUpper", 1690, "StepD")],
    # The gap is 520px, too wide for a dash jump and its air dash (they clear about 444px): the near maple's point is
    # 140px out from the terrace's edge, the far maple's 240px on from it, and 140px short of the far floor.
    "trees": [("TreeNear", 2180, "Terrace", 200, 160, 1, 160), ("TreeFar", 2740, "FloorB", 200, 160, -1, 160),
      ("TreeCourtyard", 3720, "Courtyard", 200, 200, 1)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternOverlook", 3420, "Overlook"),
      ("lantern", "LanternEnd", 5470, "Stage"),
      ("samurai", "SamuraiFloorA", 640, "FloorA"),
      ("ninja", "NinjaFloorA", 1000, "FloorA"),
      ("archer", "ArcherVeranda", 1910, "Veranda"),
      ("samurai", "SamuraiTerrace", 2090, "Terrace"),
      ("samurai", "SamuraiFloorB", 2830, "FloorB"),
      ("monk", "MonkCourtyard", 3720, "Courtyard"),
      ("ninja", "NinjaCourtyard", 4100, "Courtyard"),
      ("samurai", "SamuraiGate", 5000, "Stage"), ("monk", "MonkGate", 5180, "Stage"),
      ("archer", "ArcherGate", 5340, "Stage")],
    "goal": (5420, "Stage"),
  },
  # Up the steps onto the great stage, out over the drop on its pillars: past a monk and over crumbling planks to the
  # stage's end, then two rings on poles out of the ravine swing across to a veranda (an archer covers the gap from its
  # far end). From the veranda's end, a hop onto a maple above the lower deck's monk, and down on him; from that deck
  # the maple's branch and a third ring swing across to the next lower deck (a rope ninja, an archer far along it), on
  # over spikes to the mountainside, where the gate hides in the cracked foot of the cliff, guarded. Back under the
  # veranda, its stone pier hides the chapter's secret heart.
  "level_4_2.tscn": {
    "root": "GreatStage", "title": "The Great Stage", "tint": ("1", "0.95", "0.88"), "spawn": (100, 720),
    "width": 6700,
    "platforms": [WALL_L, floor("FloorA", 0, 1400),
      step("StepA", 1400, 1520, 710), step("StepB", 1520, 1640, 660), step("StepC", 1640, 1760, 610),
      step("StepD", 1760, 1880, 560),
      walkway("DeckA1", 1880, 2360), walkway("DeckA2", 2600, 3100),
      # The veranda: the landing across the rings' gap, and the perch a hop below the maple's canopy. Its stone pier
      # (the secret's chamber in its foot) stands on the lower deck under it.
      walkway("VerandaB", 3620, 4140), ("PierB", 3640, 3660, STAGE + 32, KILL_Y, STONE),
      walkway("DeckB2", 3660, 4300, LOWER), walkway("DeckC", 4820, 5600, LOWER),
      step("FloorEnd", 5600, 6700, LOWER),
      # The cliff at the end of the stage: the gate's chamber in its foot (6300..6480, 540..660).
      ("CliffRock", 6300, 6700, -100, 540, STONE), ("CliffFace", 6480, 6700, 540, LOWER, STONE, (180, 640)),
      wall_r(6700)]
      + pillars("PillarA1", walkway("DeckA1", 1880, 2360), [2000, 2240])
      + pillars("PillarA2", walkway("DeckA2", 2600, 3100), [2700, 2880, 3040])
      + pillars("PillarB", walkway("DeckB2", 3660, 4300, LOWER), [3860, 4060, 4240])
      + pillars("PillarC", walkway("DeckC", 4820, 5600, LOWER), [4940, 5180, 5420]),
    "ravines": [("RavineStage", 1880, 3620, STAGE), ("RavineLower", 3620, 5600, LOWER)],
    "gates": [("ToriiLower", 480, "FloorA")],
    "crumbles": [("CrumbleA", 2360, 2480, STAGE), ("CrumbleB", 2480, 2600, STAGE)],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64), ("SpikesFloorEnd", 5652, "FloorEnd", 64)],
    # Both gaps are 520px, too wide for a dash jump and its air dash. The rings stand 140px out from the stage's end and
    # 240px apart, 144px over a standing Hopmaru; the maple's point and the third ring are spaced the same over the
    # lower gap.
    "rings": [("RingA1", 3240, 360, KILL_Y), ("RingA2", 3480, 360, KILL_Y), ("RingC", 4680, 500, KILL_Y)],
    "trees": [("TreeB", 4280, "DeckB2", 200, 200, 1, 160)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternStage", 2300, "DeckA1"),
      ("lantern", "LanternVeranda", 3680, "VerandaB"), ("lantern", "LanternGate", 6250, "FloorEnd"),
      # Each of the grounds' foes is met alone: the last samurai can't see the rope ninja's waiting spot.
      ("samurai", "SamuraiFloorA", 640, "FloorA"),
      ("ninja", "NinjaFloorA", 900, "FloorA"),
      ("samurai", "SamuraiSteps", 1240, "FloorA"),
      ("monk", "MonkDeckA", 2120, "DeckA1"),
      ("samurai", "SamuraiDeckA", 2860, "DeckA2"),
      ("archer", "ArcherVerandaB", 4000, "VerandaB"),
      ("monk", "MonkDeckB", 4190, "DeckB2"),
      # The archer stands out of sight of the spot where Hopmaru waits out the rope ninja's swing.
      ("ninja", "NinjaDeckC", 5080, "DeckC"), ("archer", "ArcherDeckC", 5480, "DeckC"),
      ("monk", "MonkGate", 6040, "FloorEnd"), ("archer", "ArcherGate", 6180, "FloorEnd")],
    "secret": {"wall": ("SecretPier", 3660, 3780, STAGE + 32, LOWER, (20, 0)), "heart": (3720, 634)},
    "gate_wall": ("GateCliff", 6300, 6480, 540, LOWER, (0, 640)),
    "goal": (6390, "FloorEnd"),
  },
  # From the temple grounds up to a terrace, a hop onto a maple over the court's monk and down on him; under a red gate
  # and down a stone stairway into the mountain. Along the first tunnel (a rope ninja, a monk) to a chasm in its floor,
  # swung across by two rings bolted under spurs of the cavern's roof; on past a samurai and a log, up a rock ledge past
  # a monk, a rope ninja in the last tunnel, then a bending bamboo flings him up the shaft at the mountain's foot onto
  # the grounds beyond, where the gate stands guarded.
  "level_4_3.tscn": {
    "root": "IntoTheMountain", "title": "Into the Mountain", "tint": ("1", "0.93", "0.84"), "spawn": (100, 720),
    "width": 7000, "bottom": DEEP_BOTTOM, "kill": DEEP_KILL,
    "caves": [("StairWell", 2300, 2540, FLOOR, CAVE_FLOOR), ("Tunnel", 2540, 5700, VAULT, CAVE_FLOOR),
      ("Shaft", 5700, 5800, FLOOR, CAVE_FLOOR), ("Chasm", 3700, 4220, CAVE_FLOOR, DEEP_KILL)],
    "platforms": [WALL_L_DEEP, ground("FloorA", 0, 1300),
      ground("StepA", 1300, 1420, 710), ground("StepB", 1420, 1540, 660),
      # The terrace ends a hop short of and below the maple's canopy over the court.
      ground("Terrace", 1540, 1800, 620), ground("Court", 1800, 2300),
      # The stairway down into the mountain, under its face from the third step on.
      ground("StairA", 2300, 2420, 816), ground("StairB", 2420, 2540, 872), ground("StairC", 2540, 2660, 928),
      ground("StairD", 2660, 2780, 984),
      cave("CaveA", 2780, 3700), cave("CaveB", 4220, 4900), cave("CaveLedge", 4900, 5300, 990), cave("CaveD", 5300, 5800),
      rock("MountainA", 2540, 3600, SLAB_BOTTOM), rock("MountainB", 3600, 4320, VAULT),
      rock("MountainC", 4320, 5700, SLAB_BOTTOM),
      roof_bolt("RoofBoltA", 3840, 880, VAULT), roof_bolt("RoofBoltB", 4080, 880, VAULT),
      ground("FloorC", 5800, 7000),
      wall_r_deep(7000)],
    "gates": [("ToriiLower", 480, "FloorA"), ("ToriiStair", 2220, "Court")],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64)],
    "trees": [("TreeCourt", 1940, "Court", 200, 200, 1)],
    # The chasm is 520px, too wide for a dash jump and its air dash. The rings hang 140px out from the tunnel floor's end
    # and 240px apart, 144px over a standing Hopmaru, like the great stage's.
    "rings": [("RingCaveA", 3840, 880, None), ("RingCaveB", 4080, 880, None)],
    "logs": [("LogCaveB", 4700, "MountainC", 40, 0, "CaveB")],
    "bamboos": [("BambooOut", 5740, "CaveD", 80)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternCaveA", 2900, "CaveA"),
      ("lantern", "LanternCaveD", 5380, "CaveD"), ("lantern", "LanternGate", 6440, "FloorC"),
      ("samurai", "SamuraiFloorA", 760, "FloorA"),
      ("ninja", "NinjaFloorA", 1060, "FloorA"),
      ("archer", "ArcherTerrace", 1660, "Terrace"),
      ("monk", "MonkCourt", 1990, "Court"),
      ("ninja", "NinjaCaveA", 3000, "CaveA"),
      # Out of sight of the spot where Hopmaru waits out the rope ninja's swing.
      ("monk", "MonkCaveA", 3560, "CaveA"),
      ("samurai", "SamuraiCaveB", 4400, "CaveB"),
      ("monk", "MonkLedge", 5120, "CaveLedge"),
      ("ninja", "NinjaCaveD", 5520, "CaveD"),
      ("samurai", "SamuraiFloorC", 6100, "FloorC"),
      ("samurai", "SamuraiGate", 6560, "FloorC"), ("archer", "ArcherGate", 6780, "FloorC")],
    "goal": (6900, "FloorC"),
  },
  # The first prison level, where the lever is taught: from the start the only way on is the iron gate beside its lever.
  # The lit way runs right along the top band, down the shaft, right through the guard pack, down the far shaft and
  # back left along the bottom to the gate. Wrong turns pay off and skip the pack: left from the foot of the first shaft
  # (or through the side tunnel above it), the dark end of the middle band drops either to the bottom band's far side,
  # through the shortcut wall to the gate, or into the lower tunnel, which drops into the bottom band.
  "level_4_4.tscn": {
    "root": "UnderTheTemple", "title": "Under the Temple", "darkness": 0.4, "facings": [-1], "hides": ["shortcut"],
    "grid": [
      "############################################################",
      "#..............I..........................##################",
      "#..............I..........................##################",
      "#..S.o...s...L.I........n........a....o...##################",
      "########################################..##################",
      "##################........................##################",
      "##################........................##################",
      "##################........................##################",
      "##################..####################..##################",
      "#.........................................................##",
      "#.........................................................##",
      "#..............m...........................o...PPP....o...##",
      "##..######..############################################..##",
      "##..####..................................................##",
      "##..####..................................................##",
      "##..####............n.........c...........................##",
      "##..########################################..##########..##",
      "#........................B................................##",
      "#........................B................................##",
      "#........................B................................##",
      "#.....................s..B..Go.s...m.........a.......o....##",
      "############################################################",
    ],
  },
  # Deeper into the prison: the lit way runs right along the top band, over a hole, through the guard pack and down
  # the far drop; left along the landing band and down the deep drop to the bottom band; left along it to the lever,
  # whose gate is far off up in the goal band (the camera pans to it); then up the wall-jump shaft beside the lever
  # into the goal band, right through the risen gate to the cracked wall the gate hides behind. Both drops are wide
  # enough to fall clear of their walls. Two routes rejoin at the far drop: dropping into the hole leads along the dark
  # band under the pack and through the shortcut wall. Falling down the far drop, the dark tunnel off it to the left
  # drops into another that leads back out over the deep drop.
  "level_4_5.tscn": {
    "root": "LowerCells", "title": "The Lower Cells", "darkness": 0.6, "facings": [-1], "hides": ["shortcut", "gate"],
    "grid": [
      "################################################################",
      "#.............................................................##",
      "#.............................................................##",
      "#..S.o........s...n.......o.............PPP...........o.......##",
      "######################.#################################......##",
      "######################............B...........................##",
      "######################............B...........................##",
      "######################......n.....B................s..........##",
      "########################################################......##",
      "####..........................................................##",
      "####..........................................................##",
      "####................c.........m...............................##",
      "####..##################################################......##",
      "####..##################################......................##",
      "####..##################################......................##",
      "####..##################################............m.....o...##",
      "####..##################################......##################",
      "####..........................................##################",
      "####..........................................##################",
      "####..........n...............s...............##################",
      "########################################......##################",
      "########################################......##################",
      "########################################......##################",
      "########################################......##################",
      "########################################......##################",
      "#....................I........B..#######......##################",
      "#....................I........B..#######......##################",
      "#....o...............I..a...moBG.#######......##################",
      "#..#####################################......##################",
      "#..#..........................................................##",
      "#..#..........................................................##",
      "#.....L..o............s.............m.....o...................##",
      "################################################################",
    ],
  },
  # The deep cells, where the maze makes Hopmaru stop and work it out: two levers pulled in order, the way down to the
  # first and back up forking at every block. The goal waits in a sunken cell at the top left, near the start but
  # behind the second lever's gate, which only the climb out of the vault leads to. The lit way: right along the top
  # band and down the hole at its end onto the hall's one-way ledge, over the guard pack, whose backs are to it (Down +
  # Hook onto a guard, Up + Hook to the ring by the ledge's west end and swing back up: the optional drop-and-swing);
  # right off the ledge and down the hall's east drop into the upper cell block; left and down its hole into the middle
  # block; left and down its hole into the bottom block; right, past its guards, to the first lever at the block's far
  # end (the camera pans to its gate). Back left under the crawl into the foot of the long climb and up it to its rock
  # roof, out of its side through the risen gate and down the hole beside it into the vault, to the second lever (the
  # camera pans to the goal's gate); west through the cracked wall beside it into the vault's west end, into the foot
  # of the vault climb and up it to its rock roof, out of its side through the risen gate onto the foot of the goal
  # climb, up the goal climb and down into the goal cell: the loop, back round to the top left. With both gates shut
  # the goal can't be reached, and with the first lever's gate shut neither can the second lever. The way goes down, up,
  # down, up and down again, and right, left, right and left.
  # Where the way forks, and what the wrong turn holds:
  #   - the hall: left, through or over the pack, to its west end, walled off (the ring swings him back up onto the
  #     ledge);
  #   - the upper block: on over its hole to the cracked wall at its west end, which opens into the long climb (up to
  #     the first lever's gate, or down to the bottom block): a shortcut;
  #   - the middle block: on over its hole to its own cracked wall, into the long climb lower down: a shortcut;
  #   - the bottom block: left under the crawl and up the long climb before the lever, to the shut gate in its side at
  #     the top (once the lever is pulled, the way on); right, the first lever.
  # The vault's west end, at the vault climb's foot, is reached two ways: through the cracked wall beside the second
  # lever, or up the climb from the vault's east end into the cell row and down the hole at the cell row's west end.
  # Dead ends, and what each holds:
  #   - the goal cell and its climb, behind the second lever's gate (gate-locked);
  #   - the cell row past the first lever's gate, the vault under it and the vault climb (gate-locked): the second
  #     lever, and the cracked wall between the vault and its west end (the loop's shortcut);
  #   - the bottom block's east end: the first lever;
  #   - the upper block's west end and the middle block's west end: a cracked wall each, into the long climb;
  #   - the hall's west end, and the top band's west end, the two cells past the start: nothing;
  #   - the upper block's east end, the two cells past the drop into it, and the middle block's east end, the one cell
  #     past the hole into it: nothing.
  # No floor here is jumped up through: the long climb and the vault climb each end under solid rock and are left
  # through a gate in their side, so nothing above falls into them, and the hall's ledge, the one one-way ledge, hangs
  # three cells over the hall's floor, out of a jump's reach, with no wall under it to kick up. It is drawn as wooden
  # planks, as every one-way ledge is, so it never looks like the solid stone floors.
  "level_4_6.tscn": {
    "root": "DeepCells", "title": "The Deep Cells", "darkness": 0.75, "facings": [-1],
    "hides": ["shortcut", "shortcut", "shortcut"], "deep": True, "lever_order": [1, 0],
    "grid": [
      "############################################################",
      "#...........################################################",
      "#...........################################################",
      "#........#..################################################",
      "#.Go.s.m.#..######............................##############",
      "##########..######............................##############",
      "##########..######..S.o.s......o...n.....o....##############",
      "##########..################################..##############",
      "##########...I...###########################..##############",
      "##########o..I...##############.........................####",
      "###############..##############.........................####",
      "###############..##############.......R.................####",
      "###############..#.........I..#.........-----------.....####",
      "###############..#.........I..#.........................####",
      "###############..#....a....I..#.......PPP...........o...####",
      "###############..#..#####..#..########################..####",
      "###############..#..#####..#..########################..####",
      "###############..#..#...#..#..B...........................##",
      "###############..#..#......#..B...........................##",
      "###############.....B.Lmo..#..B.....a.......s......o......##",
      "############################..##################..##########",
      "############################..##################..##########",
      "############################..##################..##########",
      "############################..B....................#########",
      "############################..B....................#########",
      "############################..B.........n...o.s....#########",
      "############################..###..#########################",
      "############################..###..#########################",
      "############################..#...........................##",
      "############################..#...........................##",
      "############################...o......o......m......s.o.L.##",
      "############################################################",
      "############################################################",
    ],
  },
  # The oubliette, the deepest cells, where the Super Guard's drop-and-swing is first required. The lit way: left along
  # the top gallery from the start and down the hole at its end onto the hall's west shelf; right along the hall over
  # two sunken floors, each with a guard pack under a one-way ledge and a ring past the ledge's end (the optional
  # drop-and-swing: Down + Hook onto a guard, Up + Hook to the ring before the pack turns), off the first ledge, up the
  # steps and over the second; down the hall's east drop, across the middle gallery's east end and down the hole under
  # it onto the oubliette's ledge, where the hint shows the two moves. Down + Hook onto the pack under it, which faces
  # east, away from the way west. The oubliette holds without the Hook. Kick, air dash, kick climbs any rock face as
  # high as it goes, so its west rim is a lip of rock jutting three cells out over the floor: a climb up the wall under
  # it stops at its underside, four cells over the sunken floor beneath it, too far in for a kick and an air dash to get
  # round its end. The east wall rises to the oubliette's roof, far from any way out. West of the lever's floor the
  # oubliette's floor sinks a cell deeper, under the lip and the stair. The stair of two one-way ledges up to the rim
  # stands out in the open over that sunken floor, its low step three cells over it and its high step four, so no one
  # lands on either from below, and far from any wall (a step of rock would give a kick off its side). Two cells' gap
  # between them is too wide for a jump off the low step to still be rising when it comes under the high step, so he
  # never passes up through it; a dash jump carries him over the gap onto its top. The notch in the floor keeps the pack
  # on the east side, too far off for a jump from a guard's head (or a leap off the hint's ledge) to reach the stair.
  # West over the notch to the first lever east of the stair (the camera pans to its gate). Up + Hook to the ring there,
  # hold the way west and let go onto the low step, then a dash jump over the gap onto the high step and up onto the
  # rim. The ring hangs over the low step's east end, raised in its cell (ring_lift), and a one-way ledge hides a ring
  # from the Hook below it, so he catches it only from the floor east of it, where a plain held swing (no pumping)
  # clears the low step with room to spare whenever he lets go.
  # Left through the risen gate and down into the bottom chamber; left under the crawl, past the foot of the long climb
  # and under the second crawl, to the second lever at the corridor's end (the camera pans to the goal's gate, far up
  # in the goal cell). Through the cracked wall beside it and up the short climb behind it, out of its top into the
  # landing under solid rock, up the step at the landing's west end and up the goal shaft above it into the goal cell:
  # the loop. The long climb, back east under the crawl, tops out in the landing's east end, under the landing's roof,
  # and a dash jump over the short climb's top (two cells, past a plain jump's reach) leads on west to the step. The
  # goal shaft is two cells wide, climbed by wall jumps and fallen back down, so the goal cell never traps him before
  # its gate opens. Left through the risen gate to the goal. With both gates shut the goal can't be reached; the
  # lantern path (along the oubliette's upper reaches to the rim and on through both gates) passes the second lever but
  # not the first, down on the oubliette's floor. The way goes down, up out of the oubliette, down to the bottom and up
  # the short climb and the goal shaft; left, right and left again.
  # Where the way forks, and what the wrong turn holds:
  #   - the hall's west shelf: the hole down to the middle gallery, the dark way round both packs (it leads east along
  #     the gallery, past its archer and monk, to the hole over the oubliette), or on east over the ledges;
  #   - falling down the hall's east drop through the middle gallery: steer out onto it (the dark way again, west), or
  #     fall on onto the oubliette's ledge;
  #   - the oubliette's ledge: Down + Hook onto the pack (the fast way, as the hint says) or off the ledge's end down
  #     beside the pack;
  #   - the rim: through the first lever's gate, shut until it's pulled (before that, the rim is a dead end over the
  #     oubliette, and back down is the only way);
  #   - the bottom chamber: the long climb up into the landing (the long way round, west along it over the short
  #     climb's top to the goal shaft), or on under the crawls to the second lever.
  # Dead ends, and what each holds:
  #   - the goal cell, behind the second lever's gate (gate-locked): down the shaft is the way back;
  #   - the rim, behind the first lever's gate (gate-locked): the stair's top;
  #   - the bottom corridor's west end: the second lever, and the cracked wall into the short climb (the loop);
  #   - the oubliette: the first lever, and its pack (the ring is the way out);
  #   - the sunken floor under the lip and the stair: nothing (a hop back up onto the lever's floor);
  #   - the top gallery's east end, the cell past the start: nothing.
  # The short climb and the long climb top out in the landing under solid rock, sealed from the middle gallery above, so
  # nothing reached before the first lever falls into the bottom: the landing, the goal shaft and the goal cell are
  # reached only from below, through the first lever's gate. The oubliette's stair is one way up: its ledges bear
  # Hopmaru from above, nothing below them is in the Hook's reach to carry him down through them (maze_route's
  # hook_carries_down), and both steps hang two open cells or more over the floors under them, where no one lands on
  # them from below. The ring swing pins the low step about two cells over the lever's floor and right beside it, so a
  # jump off that floor's west edge pokes his head up through the low step's east end, the one cell maze_route's
  # jumpable_ledges finds here; he never gets his feet over its top (pit_escape proves it), so the Hook is still the
  # way up. The other ledges, over the hall's packs and the oubliette's, are out of reach from below and let the Hook
  # down where it leads nowhere the way doesn't. Every one of them is drawn as wooden planks, never like the solid
  # stone, so a ledge he drops or pokes through reads as one.
  "level_4_7.tscn": {
    "root": "Oubliette", "title": "The Oubliette", "darkness": 0.9, "facings": [-1, -1, 1], "hides": ["shortcut"],
    "deep": True, "lever_order": [1, 0],
    "hints": [(52, 27, "{move_down} + {hook} from above, {jump} then {move_up} + {hook} to get back up")],
    "ring_lift": {(43, 27): 24},
    "grid": [
      "##############################################################",
      "#....................#########################################",
      "#....................#########################################",
      "#.......n....s...o.S.#########################################",
      "##..##########################################################",
      "##...................................................#########",
      "##...................................................#########",
      "##...o.......................R......o..........R.....#########",
      "################..###-------........###-------.......#########",
      "################..###..............####..............#########",
      "#...I........###..###....PPP......#####....PPP.......#########",
      "#...I........###..#################################..#########",
      "#.GoIs.m.....###..#################################..#########",
      "###########..##......................................#########",
      "###########..##......................................#########",
      "###########..##......................................#########",
      "###########..##......................................#########",
      "###########..##...............#.....a.....m..........#########",
      "###########..######################################..#########",
      "###########...............#########################..#########",
      "#############.............#########################..#########",
      "##############..########..########........................####",
      "##############..########..########........................####",
      "##############..########..########........................####",
      "##############..########..#...I...........................####",
      "##############..########..#...I...........................####",
      "##############..########..#...I.o.........................####",
      "##############..########..#...#######......R..............####",
      "##############..B......#..#...####...-.............-----..####",
      "##############..B......#..#...####......----..............####",
      "##############..B.L.os........####............Lo....PPP...####",
      "##################################..........####..############",
      "##############################################################",
    ],
  },
}

# Grid test fixtures, by path from the project root: built with the same generator as the prison levels.
FIXTURES = {
  # Every legend character once or more: a lever by its gate, a floor block over the drop, a one-way ledge, a pack of
  # three, a rope ninja three cells under rock and a hook ring bolted under it.
  "tests/fixtures/grid_maze.tscn": {
    "root": "GridMaze", "title": "Grid Maze", "darkness": 0.4, "facings": [1], "hides": ["shortcut", "shortcut"],
    "grid": [
      "########################",
      "#.......#.......#......#",
      "#.......#.......#...R..#",
      "#S.o.L..I...s...B......#",
      "#########bb###########.#",
      "#......................#",
      "#.......------.........#",
      "#.n.c.m^...a...PPP..oG.#",
      "########################",
    ],
  },
  # Lost-run packs in locked rooms: a pack of three by the start, outside every room, then a small room (five floor
  # cells, a monk) and a big one (nine floor cells, a samurai), each between two doors and with a pack spot whose line
  # of three fits on its floor. The big room is listed second, so its spot (the first) names Room2.
  "tests/fixtures/room_maze.tscn": {
    "root": "RoomMaze", "title": "Room Maze", "darkness": 0.3, "facings": [-1], "hides": [],
    "rooms": [(12, 2), (24, 2)],
    "grid": [
      "#####################################",
      "#.........#.....#######.........#...#",
      "#S..PPP...D.x..mD.....D.x....s..D..G#",
      "#####################################",
    ],
  },
  # Mist over the middle of a dark hall: Hopmaru starts and the goal stands outside it. In the mist, a lit lantern with a
  # samurai inside its circle, a monk past every light, then an unlit lantern with a second monk inside the circle it
  # clears once lit, and last, past every light, a second samurai who hides in the mist until Hopmaru comes near.
  "tests/fixtures/mist_maze.tscn": {
    "root": "MistMaze", "title": "Mist Maze", "darkness": 0.3, "facings": [], "hides": [],
    "mist": [(3, 1, 24, 3)], "ambushes": [(24, 3)],
    "grid": [
      "##############################",
      "#............................#",
      "#............................#",
      "#S...o..s...m....u..m...s...G#",
      "##############################",
    ],
  },
  # A locked room in the mist, twelve cells long between two doors, with one samurai hiding in the mist at its far end:
  # Hopmaru walking in by the left door shuts the room while the samurai is still past his wake reach.
  "tests/fixtures/mist_room_maze.tscn": {
    "root": "MistRoomMaze", "title": "Mist Room Maze", "darkness": 0.3, "facings": [], "hides": [],
    "rooms": [(17, 3)], "mist": [(12, 1, 12, 3)], "ambushes": [(22, 3)],
    "grid": [
      "############################",
      "#..........D............D..#",
      "#..........D............D..#",
      "#......S...D..........s.D.G#",
      "############################",
    ],
  },
  # A small temple hall drawn in the hall style under the hall backdrop: a lantern, a monk and a guard pack on the
  # floor, and a one-way ledge (still planks) jutting from a block of rock high above, out of a jump's reach.
  "tests/fixtures/hall_maze.tscn": {
    "root": "HallMaze", "title": "Hall Maze", "darkness": 0.2, "facings": [-1], "hides": [],
    "style": HALL, "backdrop": "35_hall_backdrop",
    "grid": [
      "##########################",
      "#........................#",
      "#........................#",
      "#........------###.......#",
      "#..............###.......#",
      "#........................#",
      "#S...o....m.......PPP...G#",
      "##########################",
    ],
  },
  # The route bot's maze course: from the top right it heads left past a lever (its gate far off in the middle band,
  # so the level holds for the pan), a crate and a rope ninja, drops down the shaft to the bottom band, runs right to
  # pull the lever beside its gate, climbs the wall-jump shaft to the middle band, heads left through the breakable
  # wall, the guard pack and the far gate, and drops to the goal at the bottom left.
  "tests/e2e/fixtures/maze_course.tscn": {
    "root": "MazeCourse", "title": "Maze Course", "darkness": 0.4, "facings": [1], "hides": ["shortcut"],
    "grid": [
      "########################################",
      "#############..........................#",
      "#############..........................#",
      "#############.............n......c..L.S#",
      "#############..#########################",
      "#############..#....I..........B......##",
      "#############..#....I..........B......##",
      "#############..#....I..PPP.....B......##",
      "#############..#..##################..##",
      "#..........................I.......#..##",
      "#..........................I.......#..##",
      "#.G.o.....................LI..........##",
      "########################################",
    ],
  },
}


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else ROOT
    for fname, spec in LEVELS.items():
        out_path = "%s/scenes/levels/%s" % (root, fname)
        if "grid" in spec:
            grid_level(spec, out_path)
        else:
            open(out_path, "w").write(level(spec))
    for path, spec in FIXTURES.items():
        grid_level(spec, "%s/%s" % (root, path))
    print("wrote", len(LEVELS) + len(FIXTURES))


if __name__ == "__main__":
    main()
