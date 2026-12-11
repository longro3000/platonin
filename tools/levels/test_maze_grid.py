# ABOUTME: Unit tests for maze_grid: parsing a prison maze drawn as text, one character per cell, into rock rects, runs
# ABOUTME: (guard packs, iron gates), cells in reading order and lever-gate pairs; malformed grids are rejected.
import unittest

from maze_grid import parse


class MazeGridTest(unittest.TestCase):
    def test_rock_merges_into_few_rects(self):
        maze = parse([
            "######",
            "#.##.#",
            "#.##.#",
            "######",
        ])
        self.assertEqual(maze.rects("#"), [
            (0, 0, 6, 1),
            (0, 1, 1, 2), (2, 1, 2, 2), (5, 1, 1, 2),
            (0, 3, 6, 1),
        ])

    def test_rects_merge_only_identical_runs_on_consecutive_rows(self):
        maze = parse([
            "#######",
            "#.###.#",
            "#.##..#",
            "#######",
        ])
        self.assertEqual(maze.rects("#"), [
            (0, 0, 7, 1),
            (0, 1, 1, 2), (2, 1, 3, 1), (6, 1, 1, 2),
            (2, 2, 2, 1),
            (0, 3, 7, 1),
        ])

    def test_a_run_of_P_is_one_pack(self):
        maze = parse([
            "#########",
            "#.PPP.P.#",
            "#########",
        ])
        runs = maze.runs("P")
        self.assertEqual(len(runs), 2)
        self.assertEqual(runs[0], [(2, 1), (3, 1), (4, 1)])
        self.assertEqual(runs[1], [(6, 1)])

    def test_a_vertical_run_of_I_is_one_gate(self):
        maze = parse([
            "#######",
            "#L.I..#",
            "#..I..#",
            "#..I..#",
            "#######",
        ])
        gates = maze.runs("I", vertical=True)
        self.assertEqual(gates, [[(3, 1), (3, 2), (3, 3)]])
        # Read across the rows instead, the same cells are three runs of one.
        self.assertEqual(len(maze.runs("I")), 3)

    def test_levers_pair_with_gates_in_reading_order(self):
        # The first lever in reading order is the top-right one; the first gate is the one whose top is highest.
        maze = parse([
            "##########",
            "#.....I.L#",
            "#..I..I..#",
            "#L.I.....#",
            "##########",
        ])
        self.assertEqual(maze.cells("L"), [(8, 1), (1, 3)])
        self.assertEqual(maze.lever_gates(), [
            ((8, 1), [(6, 1), (6, 2)]),
            ((1, 3), [(3, 2), (3, 3)]),
        ])

    def test_cells_are_in_reading_order(self):
        maze = parse([
            "#####",
            "#.o.#",
            "#o.o#",
            "#####",
        ])
        self.assertEqual(maze.cells("o"), [(2, 1), (1, 2), (3, 2)])

    def test_size_is_columns_by_rows(self):
        maze = parse([
            "#####",
            "#S.G#",
            "#####",
        ])
        self.assertEqual(maze.size, (5, 3))

    def test_unequal_rows_unknown_chars_open_borders_and_unpaired_levers_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "wide"):
            parse(["#####", "#S.G#", "####"])
        with self.assertRaisesRegex(ValueError, "legend"):
            parse(["#####", "#SXG#", "#####"])
        with self.assertRaisesRegex(ValueError, "border"):
            parse(["#####", "#S.G.", "#####"])
        with self.assertRaisesRegex(ValueError, "2 levers but 1 iron gates"):
            parse(["######", "#SLLG#", "#..I.#", "######"])

    def test_an_empty_grid_is_rejected(self):
        with self.assertRaises(ValueError):
            parse([])


if __name__ == "__main__":
    unittest.main()
