# ABOUTME: Unit tests for maze_route (reachability, shortest paths, the route through the levers, reversals, off-path levers,
# ABOUTME: the Hook down a ledge, ledges jumped through, locked rooms, the way on in mist) and chapter 4's grid level rules.
import os
import re
import unittest

import make_chapter4
import maze_route
from maze_grid import Maze, parse
from maze_route import (full_route, horizontal_reversals, off_path_levers, path, reachable, room_skippable,
                        stranded_cells, unlit_ways_on, vertical_reversals)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")

# Two levers in order: lever 0 (top left) opens the top gate, the only way round to lever 1 (bottom right), whose gate
# shuts the short way along the bottom; the goal is up from lever 1.
IN_ORDER = parse([
    "#########",
    "#L..I..G#",
    "#.#####.#",
    "#S..I..L#",
    "#########",
])

# The lantern path runs along the top row; lever 0 stands on it, lever 1 at the foot of a branch four cells down.
BRANCHED = parse([
    "############",
    "#S..L..I..G#",
    "#.##########",
    "#I##########",
    "#I##########",
    "#L##########",
    "############",
])


def adjacent(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1


class ReachableTest(unittest.TestCase):
    def test_shut_gates_block_the_goal_and_open_ones_let_him_through(self):
        start, goal = IN_ORDER.cells("S")[0], IN_ORDER.cells("G")[0]
        self.assertFalse(reachable(IN_ORDER, start, goal, gates_shut=True))
        self.assertTrue(reachable(IN_ORDER, start, goal, gates_shut=False))

    def test_a_lever_short_of_every_gate_is_reachable_with_them_shut(self):
        start = IN_ORDER.cells("S")[0]
        self.assertTrue(reachable(IN_ORDER, start, IN_ORDER.cells("L")[0], gates_shut=True))
        self.assertFalse(reachable(IN_ORDER, start, IN_ORDER.cells("L")[1], gates_shut=True))

    def test_the_gates_of_pulled_levers_stand_open_while_the_rest_stay_shut(self):
        # One corridor through both gates: the goal is reached only with both open.
        corridor = parse(["#########", "#SLIL.IG#", "#########"])
        start, goal = corridor.cells("S")[0], corridor.cells("G")[0]
        self.assertTrue(reachable(corridor, start, goal, gates_shut=True, opened=[0, 1]))
        self.assertFalse(reachable(corridor, start, goal, gates_shut=True, opened=[0]))
        self.assertFalse(reachable(corridor, start, goal, gates_shut=True, opened=[1]))


    def test_a_shut_door_blocks_the_way(self):
        corridor = parse(["#######", "#S.D.G#", "#######"])
        start, goal = corridor.cells("S")[0], corridor.cells("G")[0]
        self.assertFalse(reachable(corridor, start, goal, gates_shut=False, doors_shut=True))
        self.assertTrue(reachable(corridor, start, goal, gates_shut=False))

    def test_shut_gates_leave_doors_open(self):
        # A door is shut only by its room, never with the gates: the lever rules see every door open.
        corridor = parse(["#######", "#S.D.G#", "#######"])
        self.assertTrue(reachable(corridor, corridor.cells("S")[0], corridor.cells("G")[0], gates_shut=True))


class LockedRoomTest(unittest.TestCase):
    def test_a_room_on_the_only_way_cannot_be_skipped(self):
        maze = parse(["##########", "#S.D..D.G#", "##########"])
        self.assertFalse(room_skippable(maze, maze.room((4, 1)), maze.doors()))

    def test_a_room_beside_the_way_can_be_skipped(self):
        # A bypass corridor under the room leads round it to the goal.
        maze = parse(["##########", "#S.D..D.G#", "#.######.#", "#........#", "##########"])
        self.assertTrue(room_skippable(maze, maze.room((4, 1)), maze.doors()))

    def test_only_the_room_s_own_doors_shut(self):
        # A door of another room further on stays open while this room is checked: the first room sits beside the way.
        maze = parse(["##############", "#S.D..D.D..DG#", "#.######.#####", "#........#####", "##############"])
        doors = maze.doors()
        self.assertTrue(room_skippable(maze, maze.room((4, 1)), doors))
        self.assertFalse(room_skippable(maze, maze.room((9, 1)), doors))


# A lever and its gate, a door and the goal in a row: mist_rects over parts of it say which of them stand in mist.
IN_A_ROW = ["############", "#S.LI..D..G#", "############"]


def _with(rows, col, char):
    """rows with the cell (col, 1) holding char."""
    return [row[:col] + char + row[col + 1:] if number == 1 else row for number, row in enumerate(rows)]


class MistTest(unittest.TestCase):
    def test_a_lit_or_unlit_lantern_near_a_goal_in_mist_lights_the_way(self):
        # Four cells from the goal, three from the lever: near enough to light them all.
        for lantern in "ou":
            maze = parse(_with(IN_A_ROW, 6, lantern))
            self.assertEqual(unlit_ways_on(maze, [(3, 0, 9, 3)]), [], lantern)

    def test_a_goal_in_mist_with_no_lantern_near_is_reported(self):
        maze = parse(IN_A_ROW)
        self.assertEqual(unlit_ways_on(maze, [(3, 0, 9, 3)]), [(3, 1), (7, 1), (10, 1)], "lever, door and goal")
        # Out of the mist, the lever and the door need no light.
        self.assertEqual(unlit_ways_on(maze, [(8, 0, 4, 3)]), [(10, 1)])
        # Five cells from the goal, a lantern is too far to light it.
        self.assertEqual(unlit_ways_on(parse(_with(IN_A_ROW, 5, "u")), [(8, 0, 4, 3)]), [(10, 1)])

    def test_no_mist_hides_nothing(self):
        self.assertEqual(unlit_ways_on(parse(IN_A_ROW), []), [])


class PathTest(unittest.TestCase):
    def test_a_shortest_path_steps_cell_by_cell_through_open_gates(self):
        start, goal = IN_ORDER.cells("S")[0], IN_ORDER.cells("G")[0]
        found = path(IN_ORDER, start, goal)
        self.assertEqual(found[0], start)
        self.assertEqual(found[-1], goal)
        self.assertTrue(all(adjacent(a, b) for a, b in zip(found, found[1:])))
        # Up the left side and along the top, or along the bottom and up the right: 8 steps either way.
        self.assertEqual(len(found), 9)

    def test_no_path_is_an_error(self):
        walled = parse(["#######", "#S.#.G#", "#######"])
        with self.assertRaises(ValueError):
            path(walled, walled.cells("S")[0], walled.cells("G")[0])

    def test_a_one_way_ledge_is_passed_going_up_but_never_dropped_through(self):
        # The only way between the two rooms is the ledge in the floor between them: Hopmaru climbs up through it, but
        # stands on it from above.
        below = parse(["#####", "#.S.#", "##-##", "#.G.#", "#####"])
        above = parse(["#####", "#.G.#", "##-##", "#.S.#", "#####"])
        self.assertFalse(reachable(below, below.cells("S")[0], below.cells("G")[0], False))
        self.assertEqual(path(above, above.cells("S")[0], above.cells("G")[0]), [(2, 3), (2, 2), (2, 1)])

    def test_dropping_onto_a_ledge_stands_on_its_slab_and_never_slips_under_it(self):
        # The slab is the top of the ledge's cell: from above Hopmaru lands on it, so the room beside the cell under the
        # slab is reached only from below.
        slab = parse(["######", "#S.###", "##-..#", "####G#", "######"])
        self.assertFalse(reachable(slab, slab.cells("S")[0], slab.cells("G")[0], False))

    def test_under_a_ledge_he_walks_and_drops_freely(self):
        # Under the slab its cell is open: he walks in from the side and drops on down.
        under = parse(["#####", "#S###", "#.-##", "##G##", "#####"])
        self.assertTrue(reachable(under, under.cells("S")[0], under.cells("G")[0], False))

    def test_a_ledge_is_walked_along_and_left_off_its_end(self):
        along = parse(["######", "#S...#", "#---.#", "#G...#", "######"])
        self.assertTrue(reachable(along, along.cells("S")[0], along.cells("G")[0], False))

    def test_open_cells_on_the_grid_s_bottom_row_end_the_walk_there(self):
        # A step down from the bottom row leaves the grid: it is no step, not a look past the last row. (parse insists
        # on a rock border, so the grid is built as a Maze directly.)
        open_bottom = Maze(["#####", "#S.G#", "#...#"])
        self.assertEqual(path(open_bottom, open_bottom.cells("S")[0], open_bottom.cells("G")[0]), [(1, 1), (2, 1), (3, 1)])
        self.assertTrue(reachable(open_bottom, open_bottom.cells("S")[0], (3, 2), False))


class HookThroughLedgeTest(unittest.TestCase):
    """Standing on a one-way ledge, a Hook cast at something below carries Hopmaru down through it (the Player passes
    through the see-through ledge he stands on until the pull or swing ends)."""

    def test_a_foe_below_in_the_hook_s_reach_is_a_way_down_through_the_ledge(self):
        # The ledge is the only gap in the floor; the samurai stands three cells below it.
        over_a_foe = parse(["#########", "#S......#", "##---####", "#.......#", "#..s...G#", "#########"])
        self.assertTrue(reachable(over_a_foe, over_a_foe.cells("S")[0], over_a_foe.cells("G")[0], False))

    def test_a_ring_below_the_ledge_is_a_way_down_through_it(self):
        # The ring hangs under the rock beside the ledge, lower than the ledge: the swing passes under it.
        over_a_ring = parse(["#########", "#S......#", "##---####", "#.......#", "#....R..#", "#......G#",
                             "#########"])
        self.assertTrue(reachable(over_a_ring, over_a_ring.cells("S")[0], over_a_ring.cells("G")[0], False))

    def test_with_nothing_to_hook_below_the_ledge_stays_one_way(self):
        bare = parse(["#########", "#S......#", "##---####", "#.......#", "#.......#", "#......G#", "#########"])
        self.assertFalse(reachable(bare, bare.cells("S")[0], bare.cells("G")[0], False))

    def test_a_foe_beyond_the_hook_s_reach_is_no_way_down(self):
        # Seven cells below the ledge: past 260px.
        deep = parse(["#######", "#S....#", "##-####", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#",
                      "#.s..G#", "#######"])
        self.assertFalse(reachable(deep, deep.cells("S")[0], deep.cells("G")[0], False))

    def test_a_foe_behind_rock_is_no_way_down(self):
        # The samurai is in reach of the ledge but the rock of the floor beside it hides him.
        hidden = parse(["##########", "#S.......#", "##-#######", "#..#.....#", "#..#s....#", "##########"])
        self.assertFalse(reachable(hidden, hidden.cells("S")[0], (2, 3), False))

    def test_the_hook_s_numbers_match_hopmaru_s_tuning(self):
        with open(os.path.join(ROOT, "scripts", "movement_tuning.gd")) as script:
            source = script.read()
        with open(os.path.join(ROOT, "resources", "player_tuning.tres")) as resource:
            tuning = resource.read()
        for name, value in (("hook_reach", maze_route.HOOK_REACH), ("hook_rope_length", maze_route.HOOK_ROPE)):
            shipped = re.search(r"^%s = ([\d.]+)$" % name, tuning, re.M) or \
                re.search(r"@export var %s: float = ([\d.]+)" % name, source)
            self.assertEqual(float(shipped.group(1)), value, name)


class JumpableLedgeTest(unittest.TestCase):
    """A one-way ledge Hopmaru can reach from below: he would jump up through what looks like a floor."""

    def test_a_ledge_one_cell_over_a_floor_can_be_jumped_through(self):
        # One open cell under the ledge, then rock: a jump from the rock passes up through the slab.
        over_a_floor = parse(["#######", "#.....#", "#.---.#", "#S....#", "#######"])
        self.assertEqual(maze_route.jumpable_ledges(over_a_floor), [(2, 2), (3, 2), (4, 2)])

    def test_a_ledge_straight_over_rock_can_be_jumped_through(self):
        # Rock right under the ledge's cell: he stands just under the slab.
        on_rock = parse(["#######", "#.....#", "#.--..#", "#.##S.#", "#######"])
        self.assertEqual(maze_route.jumpable_ledges(on_rock), [(2, 2), (3, 2)])

    def test_a_ledge_over_a_narrow_walled_shaft_can_be_reached_by_wall_jumps(self):
        # A shaft two cells wide, walled on both sides all the way down: wall jumps climb to the slab. A breakable wall
        # in a side is as solid as rock until it breaks.
        shaft = parse(["########", "#......#", "###--###", "###..###", "###..B.#", "###....#", "#S.....#",
                       "########"])
        self.assertEqual(maze_route.jumpable_ledges(shaft), [(3, 2), (4, 2)])

    def test_a_narrow_shaft_walled_from_a_row_under_the_ledge_reaches_it(self):
        # The shaft's walls start one row under the ledge, with a wider open row between: wall jumps up the shaft carry
        # him into that row and on up to the slab.
        widening = parse(["#########", "#.......#", "##.--..##", "##.....##", "###..####", "###..####", "###..####",
                          "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(widening), [(3, 2), (4, 2)])

    def test_a_one_wide_shaft_under_a_ledge_reaches_it(self):
        # A shaft a single cell wide, walled from a row under the ledge: wall jumps climb it as they do a wider one.
        one_wide = parse(["#######", "#.....#", "#.-...#", "#.....#", "##.####", "##.####", "##.####", "#S....#",
                          "#######"])
        self.assertEqual(maze_route.jumpable_ledges(one_wide), [(2, 2)])

    def test_a_shaft_whose_walls_start_two_rows_under_the_ledge_is_no_climb(self):
        # Two wide open rows between the slab and the shaft's walls: past the walls' top there is nothing left to kick.
        gap = parse(["#########", "#.......#", "##.--..##", "##.....##", "##.....##", "###..####", "###..####",
                     "###..####", "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(gap), [])

    def test_a_ledge_high_over_an_open_floor_cannot_be_reached(self):
        # Two open cells under the ledge and no shaft walls: no jump reaches the slab and no wall is there to kick off.
        high = parse(["#########", "#.......#", "#..---..#", "#.......#", "#.......#", "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(high), [])

    def test_a_shaft_one_row_deep_under_a_ledge_is_no_climb(self):
        # Walled for a single row, then open: the walls end before he could kick his way up them.
        short = parse(["#########", "#.......#", "###--####", "###..####", "#.......#", "#.......#", "#S......#",
                       "#########"])
        self.assertEqual(maze_route.jumpable_ledges(short), [])

    def test_a_ledge_ending_over_a_floor_a_cell_lower_beside_it_can_be_poked_through(self):
        # Open under the ledge, but past its east end one open cell and then a floor: a jump from that floor with his
        # body over the slab's end pokes his head up through it.
        beside = parse(["#########", "#.......#", "#..---..#", "#.......#", "#.....###", "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(beside), [(5, 2)])

    def test_a_ledge_ending_beside_a_floor_right_under_its_row_can_be_poked_through(self):
        # Past its west end the floor is right under the ledge's row: he stands beside the slab's end, just under it.
        beside = parse(["#########", "#.......#", "#..---..#", "#.#.....#", "#.......#", "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(beside), [(3, 2)])

    def test_a_ledge_ending_against_a_wall_is_not_reached_past_its_end(self):
        # Rock at the ledge's own row past its end, floor or not under it: no jump comes up beside the slab there.
        walled = parse(["#########", "#.......#", "#..---###", "#.....###", "#.......#", "#S......#", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(walled), [])

    def test_a_ledge_ending_high_over_the_floor_beside_it_is_not_reached(self):
        # Two open cells past its end before the floor: out of a jump's reach there too.
        high = parse(["#########", "#.......#", "#..---..#", "#.......#", "#.......#", "#S....###", "#########"])
        self.assertEqual(maze_route.jumpable_ledges(high), [])

    def test_a_solid_floor_with_a_hole_has_no_jumpable_ledge(self):
        # A climb topped by an open hole in solid rock: nothing to jump up through.
        holed = parse(["########", "#......#", "###..###", "###..###", "###..###", "#S.....#", "########"])
        self.assertEqual(maze_route.jumpable_ledges(holed), [])


class StrandedTest(unittest.TestCase):
    def test_a_room_up_a_ledge_with_no_way_back_down_strands_him(self):
        # The goal room is up the ledge; its gate is shut until the lever, which is back down past the ledge.
        rows = ["#########", "#G.I..#.#", "####-##.#", "#S....L.#", "#########"]
        maze = parse(rows)
        self.assertIn((5, 1), stranded_cells(maze))
        self.assertNotIn((5, 3), stranded_cells(maze))

    def test_a_room_he_can_drop_back_out_of_strands_nobody(self):
        rows = ["#########", "#G.I....#", "####-##.#", "#S....L.#", "#########"]
        self.assertEqual(stranded_cells(parse(rows)), set())


class FullRouteTest(unittest.TestCase):
    def test_the_route_visits_each_lever_in_order_and_ends_at_the_goal(self):
        route = full_route(IN_ORDER, [0, 1])
        first, second = IN_ORDER.cells("L")
        self.assertEqual(route[0], IN_ORDER.cells("S")[0])
        self.assertEqual(route[-1], IN_ORDER.cells("G")[0])
        self.assertLess(route.index(first), route.index(second))
        self.assertTrue(all(adjacent(a, b) for a, b in zip(route, route[1:])))

    def test_a_gate_stays_shut_until_its_lever_is_pulled(self):
        # The short way to lever 1 is through its own gate along the bottom; shut, the route goes round the top.
        route = full_route(IN_ORDER, [0, 1])
        self.assertNotIn((4, 3), route)
        self.assertIn((4, 1), route)

    def test_a_lever_order_that_cannot_be_walked_is_an_error(self):
        with self.assertRaises(ValueError):
            full_route(IN_ORDER, [1, 0])

    def test_blocked_cells_turn_the_route_round_them(self):
        # A ring of corridor: blocking the top's first cell sends the walk round the bottom.
        ring = parse(["#######", "#S...G#", "#.###.#", "#.....#", "#######"])
        open_route = full_route(ring, [])
        detour = full_route(ring, [], blocked={(2, 1)})
        self.assertNotIn((2, 1), detour)
        self.assertGreater(len(detour), len(open_route))

    def test_blocking_the_only_way_is_an_error(self):
        # Lever 0's only way is up the left side: the bottom's gate stays shut until lever 1, pulled after it.
        with self.assertRaises(ValueError):
            full_route(IN_ORDER, [0, 1], blocked={(1, 2)})


class ReversalTest(unittest.TestCase):
    def test_a_zigzag_down_and_up_reverses_twice_vertically(self):
        zigzag = [(0, 0), (0, 1), (0, 2), (1, 2), (1, 1), (1, 0), (2, 0), (2, 1)]
        self.assertEqual(vertical_reversals(zigzag), 2)
        self.assertEqual(horizontal_reversals(zigzag), 0)

    def test_sideways_steps_between_reversals_do_not_count_as_turning_back(self):
        back_and_forth = [(0, 0), (1, 0), (2, 0), (2, 1), (1, 1), (1, 2), (2, 2), (3, 2)]
        self.assertEqual(horizontal_reversals(back_and_forth), 2)
        self.assertEqual(vertical_reversals(back_and_forth), 0)

    def test_the_route_in_order_turns_back_on_itself(self):
        # Up to lever 0, along the top, down to lever 1, up to the goal.
        route = full_route(IN_ORDER, [0, 1])
        self.assertEqual(vertical_reversals(route), 2)
        self.assertEqual(horizontal_reversals(route), 0)


class OffPathLeverTest(unittest.TestCase):
    def test_a_lever_down_a_branch_is_off_the_lantern_path(self):
        self.assertEqual(off_path_levers(BRANCHED), [1])

    def test_levers_on_the_way_are_not(self):
        self.assertEqual(off_path_levers(IN_ORDER), [])


DEEP = [(name, spec) for name, spec in make_chapter4.LEVELS.items() if spec.get("deep")]
GRID = [(name, spec) for name, spec in make_chapter4.LEVELS.items() if "grid" in spec]
ROOMED = [(name, spec) for name, spec in GRID if spec.get("rooms")]
# A lantern lights a cell of the full route within this many cells (in rows or columns).
LANTERN_LIGHT = 2
# The only ledge cells a grid level may let Hopmaru reach from below, by level. 4-7's oubliette stair: the ring swing
# sets him down on its low step, which pins that step about 2 cells over the lever floor and right beside it, so a jump
# from the lever floor's west edge pokes his head up through the step's east end (up to about 15px over its top). He
# can't land there, so the Hook is still required, and the step is drawn as planks, so a one-way ledge never looks like
# solid floor. See docs/decisions/2026-12-30-cube-hopper-no-jump-through-floors.md.
ACCEPTED_POKES = {"level_4_7.tscn": [(43, 29)]}


def _near(cell, cells, within):
    return any(max(abs(cell[0] - other[0]), abs(cell[1] - other[1])) <= within for other in cells)


def _breakable_walls(maze):
    """Each breakable wall (a vertical run of B) as the cells it closes."""
    return [set(run) for run in maze.runs("B", vertical=True)]


def _guard_posts(maze):
    """Each guard post (a run of P along a row) as the cells it closes: its own and every open cell straight above them
    up to the rock, as a pack holds its corridor's whole height."""
    posts = []
    for run in maze.runs("P"):
        post = set()
        for col, row in run:
            while row >= 0 and maze.at(col, row) != "#":
                post.add((col, row))
                row -= 1
        posts.append(post)
    return posts


class DeepMazeTest(unittest.TestCase):
    """The deeper prison mazes: the player has to stop and work them out."""

    def test_there_is_a_deep_maze(self):
        self.assertTrue(DEEP, "chapter 4 has a maze marked deep")

    def test_gates_shut_block_the_goal(self):
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            self.assertFalse(reachable(maze, maze.cells("S")[0], maze.cells("G")[0], gates_shut=True), name)

    def test_no_ledge_can_be_jumped_up_through(self):
        # No grid level lets Hopmaru reach a one-way ledge from below: climbs end under solid rock or in open holes, and
        # the ledges left are those only the Hook takes him down through and the steps a ring swing sets him down on,
        # hung over the floor where no one lands on them from below. The one end accepted is in ACCEPTED_POKES.
        for name, spec in GRID:
            self.assertEqual(maze_route.jumpable_ledges(parse(spec["grid"])), ACCEPTED_POKES.get(name, []), name)

    def test_each_lever_and_the_goal_wait_on_the_gate_of_the_lever_before_them(self):
        # No drop, hole or side way leads Hopmaru past a gate he hasn't opened: while the gate of the lever before it is
        # shut (those of the levers before that standing open), a lever is out of reach, and so is the goal while the
        # last lever's gate is shut, so every lever is pulled, in order.
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            start, levers = maze.cells("S")[0], maze.cells("L")
            order = spec["lever_order"]
            for k in range(1, len(order) + 1):
                target = levers[order[k]] if k < len(order) else maze.cells("G")[0]
                what = "lever %d" % order[k] if k < len(order) else "the goal"
                early = reachable(maze, start, target, gates_shut=True, opened=order[:k - 1])
                self.assertFalse(early, "%s: %s is reached before lever %d's gate opens" % (name, what, order[k - 1]))

    def test_a_needed_lever_is_off_the_lantern_path(self):
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            needed = set(spec["lever_order"])
            self.assertTrue(needed & set(off_path_levers(maze)), "%s: a lever the way on needs sits down a branch" % name)

    def test_the_route_turns_back(self):
        for name, spec in DEEP:
            route = full_route(parse(spec["grid"]), spec["lever_order"])
            self.assertGreaterEqual(vertical_reversals(route), 3, "%s: down, up, down and up again" % name)
            self.assertGreaterEqual(horizontal_reversals(route), 2, "%s: across the level more than once" % name)

    def test_lanterns_light_the_full_route_levers_included(self):
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            route = full_route(maze, spec["lever_order"])
            lanterns = maze.cells("o")
            levers = maze.cells("L")
            for index in spec["lever_order"]:
                self.assertTrue(_near(levers[index], lanterns, LANTERN_LIGHT), "%s: a lantern lights lever %d" % (name, index))
            for lantern in lanterns:
                self.assertTrue(_near(lantern, route, LANTERN_LIGHT), "%s: the lantern at %s stands on the full route" % (
                    name, lantern))

    def test_a_breakable_wall_opens_a_shortcut_on_the_full_route(self):
        # The loop: broken, a wall cuts the way through the levers short; unbroken, the long way round still leads on.
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            walls = set().union(*_breakable_walls(maze))
            short = full_route(maze, spec["lever_order"])
            long = full_route(maze, spec["lever_order"], blocked=walls)
            self.assertGreater(len(long), len(short), "%s: a breakable wall shortens the full route" % name)

    def test_nowhere_he_can_reach_with_the_gates_shut_strands_him(self):
        # Wherever he gets to before pulling a lever, he can still get back to the start or on to a lever.
        for name, spec in DEEP:
            stranded = stranded_cells(parse(spec["grid"]))
            self.assertFalse(stranded, "%s: stranded at %s" % (name, sorted(stranded)[:6]))

    def test_the_full_route_goes_around_every_wall_and_pack(self):
        # The bypass rules hold on the way through the levers, not only on the straight way to the goal (which a deep
        # maze's gates may keep short).
        for name, spec in DEEP:
            maze = parse(spec["grid"])
            for closed in _breakable_walls(maze) + _guard_posts(maze):
                try:
                    full_route(maze, spec["lever_order"], blocked=closed)
                except ValueError as error:
                    self.fail("%s: no way round %s: %s" % (name, sorted(closed), error))


class ClimbLevelTest(unittest.TestCase):
    """The temple climb's grid levels: no locked room is skipped, and the way on is never unlit in the mist."""

    def test_no_room_can_be_skipped(self):
        for name, spec in ROOMED:
            maze = parse(spec["grid"])
            for seed in spec["rooms"]:
                self.assertFalse(room_skippable(maze, maze.room(seed), maze.doors()),
                                 "%s: the room at %s can be skipped" % (name, seed))

    def test_every_way_on_in_mist_has_a_lantern_near_it(self):
        # Every lever, door and goal in the mist has a lantern, lit or waiting for a slash, within its clear circle.
        for name, spec in GRID:
            self.assertEqual(unlit_ways_on(parse(spec["grid"]), spec.get("mist", [])), [], name)


if __name__ == "__main__":
    unittest.main()
