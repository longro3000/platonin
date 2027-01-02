# ABOUTME: Unit tests for make_chapter4.grid_level: a maze drawn as a text grid becomes level scene text (rock, ledges, walls
# ABOUTME: before foes, guard packs, lever-gate pairs, doors, rooms, mist, camera, kill line); coordinate levels stay unchanged.
import os
import re
import tempfile
import unittest

import make_chapter4
from make_chapter4 import CELL, grid_level, level

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
FOE_SCENES = {"res://scenes/prison_guard.tscn", "res://scenes/samurai.tscn", "res://scenes/archer.tscn",
              "res://scenes/temple_monk.tscn", "res://scenes/rope_ninja.tscn"}
WALL_SCENE = "res://scenes/breakable_wall.tscn"

# Every legend character at least once: a lever by its gate, a floor block over a drop, a one-way ledge, a pack of three
# and a lone guard, a rope ninja three cells under rock and a hook ring bolted under it.
EVERYTHING = [
    "########################",
    "#.......#.......#......#",
    "#.......#.......#...R..#",
    "#S.o.L..I...s...B......#",
    "#########bb###########.#",
    "#......................#",
    "#.......------.........#",
    "#.n.c.m^...a.PPP..P.oG.#",
    "########################",
]


def spec(**changes):
    base = {"root": "GridTest", "title": "Grid Test", "grid": EVERYTHING, "facings": [1, -1],
            "hides": ["shortcut", "secret"], "darkness": 0.4}
    base.update(changes)
    return base


def resources(text):
    """ext_resource id -> path."""
    return dict((rid, path) for path, rid in re.findall(r'\[ext_resource type="[^"]+" path="([^"]+)" id="([^"]+)"\]', text))


def nodes(text):
    """Every node in tree order: {"name", "parent", "scene" (the instanced scene's path or None), "type", "script" (its
    script's path or None), "groups", "props"}."""
    paths = resources(text)
    found = []
    for header, body in re.findall(r'^\[node ([^\n]*)\]\n((?:[^\[\n][^\n]*\n?)*)', text, re.M):
        instance = re.search(r'instance=ExtResource\("([^"]+)"\)', header)
        kind = re.search(r'type="([^"]+)"', header)
        groups = re.search(r'groups=\[([^\]]*)\]', header)
        parent = re.search(r'parent="([^"]+)"', header)
        props = dict(line.split(" = ", 1) for line in body.strip().splitlines())
        script = re.match(r'ExtResource\("([^"]+)"\)', props.get("script", ""))
        found.append({"name": re.search(r'name="([^"]+)"', header).group(1),
                      "parent": parent.group(1) if parent else None,
                      "scene": paths[instance.group(1)] if instance else None,
                      "script": paths[script.group(1)] if script else None,
                      "type": kind.group(1) if kind else None,
                      "groups": re.findall(r'"([^"]+)"', groups.group(1)) if groups else [], "props": props})
    return found


def vector(value):
    x, y = re.match(r"Vector2\(([-\d.]+), ([-\d.]+)\)", value).groups()
    return (float(x), float(y))


def of_scene(found, scene):
    return [node for node in found if node["scene"] == scene]


class GridLevelTest(unittest.TestCase):
    def setUp(self):
        self.text = grid_level(spec())
        self.nodes = nodes(self.text)

    def named(self, name):
        return next(node for node in self.nodes if node["name"] == name)

    def test_walls_are_written_before_every_foe(self):
        order = [node["scene"] for node in self.nodes]
        walls = [i for i, scene in enumerate(order) if scene == WALL_SCENE]
        foes = [i for i, scene in enumerate(order) if scene in FOE_SCENES]
        self.assertEqual(len(walls), 2)
        self.assertEqual(len(foes), 8)
        self.assertLess(max(walls), min(foes))

    def test_each_pack_gets_one_distinct_non_empty_name(self):
        guards = of_scene(self.nodes, "res://scenes/prison_guard.tscn")
        self.assertEqual([guard["props"]["pack"] for guard in guards], ['&"pack1"'] * 3 + ['&"pack2"'])

    def test_a_pack_stands_in_line_at_guard_spacing_facing_as_told(self):
        guards = of_scene(self.nodes, "res://scenes/prison_guard.tscn")
        spots = [vector(guard["props"]["position"]) for guard in guards]
        # The run of three covers cells 13..15: the line is centered on cell 14, 40px apart, feet on row 8's top.
        self.assertEqual(spots[:3], [(14.5 * CELL - 40, 8 * CELL - 16), (14.5 * CELL, 8 * CELL - 16),
                                     (14.5 * CELL + 40, 8 * CELL - 16)])
        self.assertEqual(spots[3], (18.5 * CELL, 8 * CELL - 16))
        self.assertEqual([guard["props"]["start_facing"] for guard in guards], ["1.0"] * 3 + ["-1.0"])

    def test_guard_spacing_matches_the_prison_guard(self):
        with open(os.path.join(ROOT, "scripts", "prison_guard.gd")) as script:
            source = script.read()
        spacing = re.search(r"const GUARD_SPACING := ([\d.]+)", source).group(1)
        self.assertEqual(float(spacing), make_chapter4.GUARD_SPACING)

    def test_each_lever_opens_its_gate_and_shares_its_mark(self):
        lever, gate = self.named("Lever1"), self.named("Gate1")
        self.assertEqual(lever["props"]["gate"], 'NodePath("../Gate1")')
        self.assertEqual(lever["props"]["mark"], "0")
        self.assertEqual(gate["props"]["mark"], "0")
        self.assertEqual(vector(lever["props"]["position"]), (5.5 * CELL, 4 * CELL - 32))
        # One cell tall, from the rock above row 3 down to the floor under it.
        self.assertEqual(vector(gate["props"]["position"]), (8.5 * CELL, 3.5 * CELL))
        self.assertEqual(gate["props"]["height"], "64.0")

    def test_second_levers_take_the_second_mark(self):
        grid = ["#########",
                "#..######",
                "#..I#I..#",
                "#SLI#IGL#",
                "#########"]
        found = nodes(grid_level(spec(grid=grid, facings=[], hides=[])))
        levers = [node for node in found if node["name"].startswith("Lever")]
        self.assertEqual([(lever["props"]["gate"], lever["props"]["mark"]) for lever in levers],
                         [('NodePath("../Gate1")', "0"), ('NodePath("../Gate2")', "1")])

    def test_rock_becomes_prison_platforms_inside_the_bounds(self):
        rocks = [node for node in self.nodes if node["name"].startswith("Rock")]
        self.assertEqual(len(rocks), 9)
        for rock in rocks:
            self.assertEqual(rock["props"]["style"], "7")
            x, y = vector(rock["props"]["position"])
            w, h = vector(rock["props"]["size"])
            self.assertTrue(0 <= x - w / 2 and x + w / 2 <= 24 * CELL and 0 <= y - h / 2 and y + h / 2 <= 9 * CELL,
                            rock["name"])

    def test_rock_under_rock_reaches_up_behind_it_so_no_lip_shows_inside_the_rock(self):
        # The left border below the top row: drawn before the top row, reaching a tile up into it (and, standing on the
        # floor row under it, a tile down into that).
        left = self.named("Rock2")
        self.assertEqual(vector(left["props"]["position"]), (CELL / 2, (CELL - 32 + 4 * CELL + 32) / 2))
        self.assertEqual(vector(left["props"]["size"]), (CELL, 3 * CELL + 32 + 32))
        order = [node["name"] for node in self.nodes]
        self.assertLess(order.index("Rock2"), order.index("Rock1"))
        # The floor under the start's row has open cells above it: its top is a walking surface and keeps its lip.
        floor = self.named("Rock6")
        self.assertEqual(vector(floor["props"]["size"]), (9 * CELL, CELL))

    def test_a_wall_column_standing_on_a_floor_reaches_a_tile_down_over_the_floor_s_lip(self):
        # The middle column stands on the floor row: drawn after the floor, it reaches a tile down into it, so the floor's
        # lit top lip never shows under the column. The floor, with open cells over it, keeps its top.
        grid = ["#######",
                "#..#..#",
                "#S.#.G#",
                "#######"]
        found = nodes(grid_level(spec(grid=grid, facings=[], hides=[])))
        rocks = dict((node["name"], node) for node in found if node["name"].startswith("Rock"))
        column = next(rock for rock in rocks.values() if vector(rock["props"]["position"])[0] == 3.5 * CELL
                      and vector(rock["props"]["size"])[0] == CELL)
        self.assertEqual(vector(column["props"]["size"]), (CELL, 2 * CELL + 32 + 32))
        self.assertEqual(vector(column["props"]["position"]), (3.5 * CELL, (CELL - 32 + 3 * CELL + 32) / 2))
        floor = next(rock for rock in rocks.values() if vector(rock["props"]["position"])[1] == 3.5 * CELL)
        self.assertEqual(vector(floor["props"]["size"]), (7 * CELL, CELL), "the bottom row reaches no further than the maze")
        order = [node["name"] for node in found]
        self.assertLess(order.index(floor["name"]), order.index(column["name"]))

    def test_the_level_keeps_to_the_maze(self):
        root = self.nodes[0]
        self.assertEqual(root["name"], "GridTest")
        self.assertEqual(root["props"]["kill_y"], "%d.0" % (9 * CELL + 200))
        self.assertEqual(root["props"]["darkness"], "0.4")
        self.assertEqual(root["props"]["level_title"], '"Grid Test"')
        self.assertEqual(root["props"]["maze_rows"], "PackedStringArray(%s)" % ", ".join('"%s"' % row for row in EVERYTHING))
        self.assertEqual(self.named("Backdrop")["scene"], "res://scenes/prison_backdrop.tscn")
        camera = self.named("Camera2D")["props"]
        self.assertEqual((camera["limit_left"], camera["limit_top"], camera["limit_right"], camera["limit_bottom"]),
                         ("0", "0", str(24 * CELL), str(9 * CELL)))

    def test_a_ledge_is_a_thin_one_way_platform_at_the_top_of_its_cells(self):
        ledge = self.named("Ledge1")
        self.assertEqual(ledge["props"]["one_way"], "true")
        self.assertEqual(vector(ledge["props"]["size"]), (6 * CELL, 16))
        self.assertEqual(vector(ledge["props"]["position"]), (11 * CELL, 6 * CELL + 8))

    def test_a_ledge_is_drawn_as_planks_and_rock_as_prison_stone(self):
        # A one-way ledge never looks like the solid floor: it is wooden planks, and the rock around it is stone.
        self.assertEqual(self.named("Ledge1")["props"]["style"], str(make_chapter4.PLANK))
        self.assertEqual({node["props"]["style"] for node in self.nodes if node["name"].startswith("Rock")},
                         {str(make_chapter4.PRISON)})

    def test_the_prison_styles_match_the_platform_enum(self):
        with open(os.path.join(ROOT, "scripts", "platform.gd")) as script:
            source = script.read()
        styles = [name.strip() for name in re.search(r"enum Style \{([^}]*)\}", source).group(1).split(",")]
        self.assertEqual(styles.index("PRISON"), make_chapter4.PRISON)
        self.assertEqual(styles.index("PLANK"), make_chapter4.PLANK)

    def test_the_hall_style_matches_the_platform_enum(self):
        with open(os.path.join(ROOT, "scripts", "platform.gd")) as script:
            source = script.read()
        styles = [name.strip() for name in re.search(r"enum Style \{([^}]*)\}", source).group(1).split(",")]
        self.assertEqual(styles.index("HALL"), make_chapter4.HALL)
        self.assertEqual(make_chapter4.HALL, 9)

    def test_a_ledge_lets_the_hook_see_through_it(self):
        # Standing on a grid ledge, Down + Hook reaches a foe on the floor below: the ledge joins the Player's
        # see-through group, as a hook tree's canopy does.
        self.assertEqual(self.named("Ledge1")["groups"], [make_chapter4.SEE_THROUGH_GROUP])
        self.assertEqual([node["groups"] for node in self.nodes if node["name"].startswith("Rock")],
                         [[]] * 9, "solid rock hides what is under it")

    def test_the_see_through_group_matches_the_player(self):
        with open(os.path.join(ROOT, "scripts", "player.gd")) as script:
            source = script.read()
        group = re.search(r'const SEE_THROUGH_GROUP := &"([^"]+)"', source).group(1)
        self.assertEqual(group, make_chapter4.SEE_THROUGH_GROUP)

    def test_breakable_walls_take_their_hides_in_reading_order(self):
        upright, block = self.named("Wall1"), self.named("Wall2")
        self.assertEqual(upright["props"]["hides"], '&"shortcut"')
        self.assertNotIn("floor_block", upright["props"])
        self.assertEqual(vector(upright["props"]["size"]), (CELL, CELL))
        self.assertEqual(block["props"]["hides"], '&"secret"')
        self.assertEqual(block["props"]["floor_block"], "true")
        self.assertEqual(vector(block["props"]["position"]), (10 * CELL, 4.5 * CELL))
        self.assertEqual(vector(block["props"]["size"]), (2 * CELL, CELL))
        self.assertEqual(block["props"]["style"], "7")

    def test_things_stand_on_the_floor_of_their_cell(self):
        floor = 4 * CELL
        self.assertEqual(vector(self.named("SpawnPoint")["props"]["position"]), (1.5 * CELL, floor - 16))
        self.assertEqual(vector(self.named("Lantern1")["props"]["position"]), (3.5 * CELL, floor))
        self.assertEqual(vector(self.named("Samurai1")["props"]["position"]), (12.5 * CELL, floor - 16))
        low = 8 * CELL
        self.assertEqual(vector(self.named("Goal")["props"]["position"]), (21.5 * CELL, low - 56))
        self.assertEqual(vector(self.named("Crate1")["props"]["position"]), (4.5 * CELL, low))
        self.assertEqual(vector(self.named("Monk1")["props"]["position"]), (6.5 * CELL, low - 16))
        self.assertEqual(vector(self.named("Archer1")["props"]["position"]), (11.5 * CELL, low - 16))
        spikes = self.named("Spikes1")["props"]
        self.assertEqual((vector(spikes["position"]), spikes["width"]), ((7.5 * CELL, low), "64.0"))

    def test_a_rope_ninja_hangs_from_the_rock_above(self):
        self.assertEqual(vector(self.named("Ninja1")["props"]["position"]), (2.5 * CELL, 5 * CELL))
        # Open the rock over him: the nearest rock above is then the maze's top row, far out of his rope's reach.
        too_high = list(EVERYTHING)
        too_high[4] = "##.######bb###########.#"
        with self.assertRaisesRegex(ValueError, "rope ninja"):
            grid_level(spec(grid=too_high))

    def test_a_hook_ring_is_bolted_to_the_rock_above(self):
        ring = self.named("Ring1")["props"]
        self.assertEqual(vector(ring["position"]), (20.5 * CELL, 2.5 * CELL))
        bolt = self.named("Bolt1")["props"]
        # From under the top row down to the ring's top, 8px above its center.
        self.assertEqual(vector(bolt["size"]), (32, 2.5 * CELL - 8 - CELL))
        self.assertEqual(vector(bolt["position"]), (20.5 * CELL, (CELL + 2.5 * CELL - 8) / 2))
        self.assertEqual(bolt["style"], "7")

    def test_a_ring_can_hang_higher_in_its_cell(self):
        # "ring_lift" raises the ring in its cell by that many pixels (its bolt shortens to match).
        found = nodes(grid_level(spec(ring_lift={(20, 2): 24})))
        ring = next(node for node in found if node["name"] == "Ring1")["props"]
        self.assertEqual(vector(ring["position"]), (20.5 * CELL, 2.5 * CELL - 24))
        bolt = next(node for node in found if node["name"] == "Bolt1")["props"]
        self.assertEqual(vector(bolt["size"]), (32, 2.5 * CELL - 24 - 8 - CELL))

    def test_a_ring_lift_must_name_a_ring_and_keep_it_in_its_cell(self):
        with self.assertRaisesRegex(ValueError, "no hook ring"):
            grid_level(spec(ring_lift={(3, 2): 24}))
        with self.assertRaisesRegex(ValueError, "out of its cell"):
            grid_level(spec(ring_lift={(20, 2): 32}))

    def test_no_platform_overlaps_a_breakable_wall(self):
        def rect(node):
            (x, y), (w, h) = vector(node["props"]["position"]), vector(node["props"]["size"])
            return (x - w / 2, y - h / 2, x + w / 2, y + h / 2)
        walls = [rect(node) for node in of_scene(self.nodes, WALL_SCENE)]
        platforms = of_scene(self.nodes, "res://scenes/platform.tscn")
        self.assertEqual(len(platforms), 11)
        for platform in platforms:
            left, top, right, bottom = rect(platform)
            for w_left, w_top, w_right, w_bottom in walls:
                self.assertFalse(left < w_right and w_left < right and top < w_bottom and w_top < bottom,
                                 "%s overlaps a wall's chamber" % platform["name"])

    def test_a_ring_or_rope_hangs_through_open_cells_only(self):
        under_a_wall = list(EVERYTHING)
        under_a_wall[1] = "#.......#.......#...B..#"
        with self.assertRaisesRegex(ValueError, "open cells"):
            grid_level(spec(grid=under_a_wall, hides=["shortcut", "shortcut", "secret"]))
        under_a_ledge = list(EVERYTHING)
        under_a_ledge[5] = "#.-....................#"
        with self.assertRaisesRegex(ValueError, "open cells"):
            grid_level(spec(grid=under_a_ledge))

    def test_a_hint_becomes_a_label_with_control_text(self):
        # The hint stands on the floor of its cell, centered on it, and its ControlText fills in the controls of the
        # device the player used last.
        found = nodes(grid_level(spec(hints=[(2, 3, "{move_down} + {hook} from above")])))
        hint = next(node for node in found if node["name"] == "Hint1")
        self.assertEqual((hint["type"], hint["parent"]), ("Label", "."))
        props = hint["props"]
        width = make_chapter4.HINT_WIDTH
        self.assertEqual([float(props[side]) for side in ("offset_left", "offset_right")],
                         [2.5 * CELL - width / 2, 2.5 * CELL + width / 2])
        self.assertEqual([float(props[side]) for side in ("offset_top", "offset_bottom")],
                         [4 * CELL - make_chapter4.HINT_HEIGHT, 4 * CELL])
        self.assertEqual(props["horizontal_alignment"], "1", "centered on its cell")
        text = next(node for node in found if node["parent"] == "Hint1")
        self.assertEqual((text["name"], text["type"], text["script"]),
                         ("ControlText", "Node", "res://scripts/control_text.gd"))
        self.assertEqual(text["props"]["template"], '"{move_down} + {hook} from above"')

    def test_a_level_without_hints_has_no_labels(self):
        self.assertFalse([node for node in self.nodes if node["type"] == "Label"])
        self.assertNotIn("control_text.gd", self.text)

    def test_a_hint_needs_a_floor_under_its_cell(self):
        with self.assertRaisesRegex(ValueError, "hint"):
            grid_level(spec(hints=[(2, 2, "{hook}")]))

    def test_a_wall_hiding_the_gate_reaches_over_the_goal_beside_it(self):
        # The upright wall stands right beside the goal: hiding the gate, its face covers the goal's cell too.
        hidden = [row for row in EVERYTHING]
        hidden[7] = "#.n.c.m^...a.PPP..P.oBG#"
        hidden[6] = "#.......------.......B.#"
        hidden[5] = "#....................B.#"
        found = nodes(grid_level(spec(grid=hidden, hides=["shortcut", "secret", "gate"])))
        wall = next(node for node in found if node["name"] == "Wall3")
        goal = next(node for node in found if node["name"] == "Goal")
        self.assertEqual(wall["props"]["hides"], '&"gate"')
        self.assertEqual(vector(wall["props"]["position"]), (22 * CELL, 6.5 * CELL))
        self.assertEqual(vector(wall["props"]["size"]), (2 * CELL, 3 * CELL))
        gx, gy = vector(goal["props"]["position"])
        self.assertTrue(21 * CELL < gx < 23 * CELL and 5 * CELL < gy < 8 * CELL, "the goal is behind the wall's face")

    def test_a_wall_hiding_the_gate_must_stand_beside_the_goal(self):
        with self.assertRaisesRegex(ValueError, "beside the goal"):
            grid_level(spec(hides=["gate", "secret"]))

    def test_mismatched_settings_and_misplaced_things_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "facings"):
            grid_level(spec(facings=[1]))
        with self.assertRaisesRegex(ValueError, "facing"):
            grid_level(spec(facings=[1, 0]))
        with self.assertRaisesRegex(ValueError, "hides"):
            grid_level(spec(hides=["shortcut"]))
        with self.assertRaisesRegex(ValueError, "hides"):
            grid_level(spec(hides=["shortcut", "treasure"]))
        no_start = [row.replace("S", ".") for row in EVERYTHING]
        with self.assertRaisesRegex(ValueError, "one S"):
            grid_level(spec(grid=no_start))
        floating = list(EVERYTHING)
        floating[5] = "#..s...................#"
        with self.assertRaisesRegex(ValueError, "floor"):
            grid_level(spec(grid=floating))

    def test_a_gate_must_hang_from_rock(self):
        # Clear the rock over the gate, so it would hang in the open.
        loose = list(EVERYTHING)
        loose[1] = "#...............#......#"
        loose[2] = "#...............#...R..#"
        with self.assertRaisesRegex(ValueError, "gate"):
            grid_level(spec(grid=loose))

    def test_writes_the_scene_to_the_given_path(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "maze.tscn")
            text = grid_level(spec(), path)
            with open(path) as written:
                self.assertEqual(written.read(), text)

    def test_the_header_counts_its_resources(self):
        count = self.text.count("[ext_resource")
        self.assertTrue(self.text.startswith("[gd_scene load_steps=%d format=3]\n" % (count + 1)))
        used = set(re.findall(r'ExtResource\("([^"]+)"\)', self.text))
        self.assertEqual(used, set(resources(self.text)), "every resource is used and every used one is declared")


# Two locked rooms in a row: the first, with a pack of two and a pack spot, between a door two cells tall and one a cell
# tall; the second, bigger, with a monk and a spot two cells wide, between two doors a cell tall.
ROOMS = [
    "#########################",
    "###D....####.........####",
    "#S.D.PPx.D.D..m..xx..D.G#",
    "#########################",
]


def room_spec(**changes):
    base = {"root": "RoomTest", "title": "Room Test", "grid": ROOMS, "facings": [1], "hides": [], "darkness": 0.3,
            "rooms": [(5, 1), (14, 1)]}
    base.update(changes)
    return base


def with_cell(rows, col, row, char):
    return [line[:col] + char + line[col + 1:] if number == row else line for number, line in enumerate(rows)]


class GridRoomTest(unittest.TestCase):
    def setUp(self):
        self.nodes = nodes(grid_level(room_spec()))

    def named(self, name):
        return next(node for node in self.nodes if node["name"] == name)

    def test_a_door_becomes_a_sliding_door_hung_from_rock_to_a_floor(self):
        doors = of_scene(self.nodes, "res://scenes/sliding_door.tscn")
        self.assertEqual([door["name"] for door in doors], ["Door1", "Door2", "Door3", "Door4"])
        # Two cells tall, from the rock above row 1 down to the floor under row 2, centered on its doorway as an iron
        # gate is.
        self.assertEqual(vector(doors[0]["props"]["position"]), (3.5 * CELL, 2 * CELL))
        self.assertEqual(doors[0]["props"]["height"], "128.0")
        self.assertEqual(vector(doors[1]["props"]["position"]), (9.5 * CELL, 2.5 * CELL))
        self.assertEqual(doors[1]["props"]["height"], "64.0")
        with self.assertRaisesRegex(ValueError, "door at col 9 row 2 must hang from rock"):
            grid_level(room_spec(grid=with_cell(ROOMS, 9, 1, ".")))
        with self.assertRaisesRegex(ValueError, "door at col 9 row 1 must reach down to a floor"):
            grid_level(room_spec(grid=with_cell(with_cell(ROOMS, 9, 1, "D"), 9, 2, ".")))

    def test_a_room_lists_its_doors_its_foes_and_its_spans(self):
        first, second = self.named("Room1"), self.named("Room2")
        self.assertEqual(first["scene"], "res://scenes/locked_room.tscn")
        self.assertEqual(first["parent"], ".", "a room watches ../Player, so it is a child of the level")
        self.assertEqual(first["props"]["doors"], 'Array[NodePath]([NodePath("../Door1"), NodePath("../Door2")])')
        self.assertEqual(first["props"]["foes"],
                         'Array[NodePath]([NodePath("../Pack1Guard1"), NodePath("../Pack1Guard2")])')
        # One rect per row of the room's cells: its cells exactly, the doorways outside them.
        self.assertEqual(first["props"]["spans"], "Array[Rect2]([Rect2(256, 64, 256, 64), Rect2(256, 128, 320, 64)])")
        self.assertEqual(second["props"]["doors"], 'Array[NodePath]([NodePath("../Door3"), NodePath("../Door4")])')
        self.assertEqual(second["props"]["foes"], 'Array[NodePath]([NodePath("../Monk1")])')
        self.assertEqual(second["props"]["spans"], "Array[Rect2]([Rect2(768, 64, 576, 64), Rect2(768, 128, 576, 64)])")
        order = [node["name"] for node in self.nodes]
        foes = [i for i, node in enumerate(self.nodes) if node["scene"] in FOE_SCENES]
        self.assertLess(max(foes), order.index("Room1"), "rooms come after every foe")

    def test_a_room_seed_in_rock_or_a_room_with_one_door_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "rock or a door"):
            grid_level(room_spec(rooms=[(5, 1), (9, 1)]))
        with self.assertRaisesRegex(ValueError, "rock or a door"):
            grid_level(room_spec(rooms=[(5, 1), (9, 2)]))
        # Without its last door, the second room runs on to the goal: one door is no locked room.
        with self.assertRaisesRegex(ValueError, "room at col 14 row 1 has 1 door"):
            grid_level(room_spec(grid=with_cell(ROOMS, 21, 2, ".")))

    def test_the_kill_line_lies_below_every_room_by_more_than_hopmaru_s_body(self):
        # A fall in a shut room brings him back outside it: the kill line must be past the room's floor before he is.
        make_chapter4._check_kill_line(201, [(0, 0, 64, 168)])
        with self.assertRaisesRegex(ValueError, "kill line"):
            make_chapter4._check_kill_line(200, [(0, 0, 64, 64), (0, 100, 64, 68)])

    def test_pack_spots_are_ordered_by_their_room_s_size(self):
        spots = [node for node in self.nodes if node["name"].startswith("ExtraPackSpot")]
        self.assertEqual([spot["type"] for spot in spots], ["Marker2D", "Marker2D"])
        # The second room has more floor: its spot comes first, at the middle of its run of two, on the floor.
        self.assertEqual([spot["name"] for spot in spots], ["ExtraPackSpot1", "ExtraPackSpot2"])
        self.assertEqual(vector(spots[0]["props"]["position"]), (18 * CELL, 3 * CELL))
        self.assertEqual(spots[0]["props"]["metadata/room"], 'NodePath("../Room2")')
        self.assertEqual(vector(spots[1]["props"]["position"]), (7.5 * CELL, 3 * CELL))
        self.assertEqual(spots[1]["props"]["metadata/room"], 'NodePath("../Room1")')

    def test_a_pack_spot_outside_every_room_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "pack spot at col 2 row 2 is outside every room"):
            grid_level(room_spec(grid=with_cell(ROOMS, 2, 2, "x")))
        with self.assertRaisesRegex(ValueError, "pack spot at col 5 row 1 has no floor"):
            grid_level(room_spec(grid=with_cell(ROOMS, 5, 1, "x"), rooms=[(6, 1), (14, 1)]))


class GridMistTest(unittest.TestCase):
    def test_an_unlit_lantern_is_written_unlit(self):
        found = nodes(grid_level(spec(grid=with_cell(EVERYTHING, 3, 3, "u"))))
        lanterns = of_scene(found, "res://scenes/stone_lantern.tscn")
        self.assertEqual([lantern["name"] for lantern in lanterns], ["Lantern1", "Lantern2"])
        self.assertEqual(vector(lanterns[0]["props"]["position"]), (3.5 * CELL, 4 * CELL))
        self.assertEqual(lanterns[0]["props"]["lit"], "false")
        self.assertNotIn("lit", lanterns[1]["props"], "a lit lantern keeps the scene's default")

    def test_mist_rects_are_written_in_pixels(self):
        found = nodes(grid_level(spec(mist=[(1, 1, 4, 2), (10, 5, 3, 3)])))
        mist = next(node for node in found if node["name"] == "Mist")
        self.assertEqual((mist["scene"], mist["parent"]), ("res://scenes/mist.tscn", "."))
        self.assertEqual(mist["props"]["rects"], "Array[Rect2]([Rect2(64, 64, 256, 128), Rect2(640, 320, 192, 192)])")
        order = [node["name"] for node in found]
        self.assertEqual(order.index("Mist") + 1, order.index("HUD"), "the mist draws over the level, under the HUD")
        plain = grid_level(spec())
        self.assertNotIn("mist", plain, "a level without mist has no Mist and no mist resource")

    def test_an_ambush_names_the_foe_that_steps_out(self):
        found = nodes(grid_level(spec(mist=[(10, 1, 5, 3), (12, 6, 4, 2)], ambushes=[(12, 3), (14, 7)])))
        ambushes = of_scene(found, "res://scenes/mist_ambush.tscn")
        self.assertEqual([(node["name"], node["props"]["foe"]) for node in ambushes],
                         [("Ambush1", 'NodePath("../Samurai1")'), ("Ambush2", 'NodePath("../Pack1Guard2")')])

    def test_an_ambush_outside_the_mist_or_on_no_foe_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "ambush at col 12 row 3 lies outside the mist"):
            grid_level(spec(mist=[(1, 1, 4, 2)], ambushes=[(12, 3)]))
        with self.assertRaisesRegex(ValueError, "ambush at col 12 row 3 lies outside the mist"):
            grid_level(spec(ambushes=[(12, 3)]))
        with self.assertRaisesRegex(ValueError, "ambush at col 13 row 3 stands on no foe"):
            grid_level(spec(mist=[(10, 1, 5, 3)], ambushes=[(13, 3)]))

    def test_style_and_backdrop_default_to_the_prison(self):
        found = nodes(grid_level(spec()))
        stone = [node for node in found if node["name"].startswith(("Rock", "Bolt", "Wall"))]
        self.assertEqual({node["props"]["style"] for node in stone}, {str(make_chapter4.PRISON)})
        self.assertEqual(next(node for node in found if node["name"] == "Backdrop")["scene"],
                         "res://scenes/prison_backdrop.tscn")
        # Told otherwise, the rock, its bolts and the breakable walls take the level's style; ledges stay planks.
        hall = nodes(grid_level(spec(style=9, backdrop="35_hall_backdrop")))
        stone = [node for node in hall if node["name"].startswith(("Rock", "Bolt", "Wall"))]
        self.assertEqual({node["props"]["style"] for node in stone}, {"9"})
        self.assertEqual(next(node for node in hall if node["name"] == "Ledge1")["props"]["style"],
                         str(make_chapter4.PLANK))
        self.assertEqual(next(node for node in hall if node["name"] == "Backdrop")["scene"],
                         "res://scenes/temple_hall_backdrop.tscn")


class CoordinateLevelsTest(unittest.TestCase):
    def test_coordinate_levels_regenerate_unchanged(self):
        for fname, level_spec in make_chapter4.LEVELS.items():
            if "grid" in level_spec:
                continue
            with open(os.path.join(ROOT, "scenes", "levels", fname)) as scene:
                self.assertEqual(level(level_spec), scene.read(), fname)

    def test_grid_fixtures_are_up_to_date(self):
        for path, fixture in make_chapter4.FIXTURES.items():
            with open(os.path.join(ROOT, path)) as scene:
                self.assertEqual(grid_level(fixture), scene.read(), path)


if __name__ == "__main__":
    unittest.main()
