# ABOUTME: Parses a prison maze drawn as text, one character per cell, into rock rects, runs of cells (a guard pack, an
# ABOUTME: iron gate, a sliding door), cells in reading order, lever-gate pairs and rooms. Pure parsing: make_chapter4.py turns it into a scene.
from __future__ import annotations

# One character per cell. make_chapter4.grid_level says how each becomes a node.
LEGEND = {
    "#": "rock",
    "-": "one-way ledge",
    ".": "open",
    "B": "breakable wall (upright)",
    "b": "breakable floor block",
    "^": "spikes",
    "I": "iron gate (a vertical run is one gate)",
    "D": "sliding door (a vertical run is one door)",
    "L": "lever",
    "G": "goal",
    "S": "start",
    "P": "prison guard (a horizontal run is one pack)",
    "s": "samurai",
    "a": "archer",
    "m": "monk",
    "n": "rope ninja (anchored at the rock above)",
    "o": "lit stone lantern",
    "u": "unlit stone lantern",
    "R": "hook ring (bolted to the rock above)",
    "c": "crate",
    "x": "extra pack spot (a horizontal run is one spot)",
}
ROCK = "#"
DOOR = "D"


class Maze:
    """A parsed grid. Cells are (col, row), counted from the top-left; reading order is row by row, left to right."""

    def __init__(self, rows: list[str]):
        self.rows = list(rows)

    @property
    def size(self) -> tuple[int, int]:
        """(columns, rows)."""
        return (len(self.rows[0]), len(self.rows))

    def at(self, col: int, row: int) -> str:
        return self.rows[row][col]

    def cells(self, char: str) -> list[tuple[int, int]]:
        """Every cell holding char, in reading order."""
        return [(col, row) for row, line in enumerate(self.rows) for col, here in enumerate(line) if here == char]

    def runs(self, char: str, vertical: bool = False) -> list[list[tuple[int, int]]]:
        """Groups of adjacent cells holding char: along a row, or down a column when vertical. Ordered by each run's first
        cell in reading order."""
        found = []
        for col, row in self.cells(char):
            before = (col, row - 1) if vertical else (col - 1, row)
            if self._holds(before, char):
                continue  # inside a run already started
            run = []
            while self._holds((col, row), char):
                run.append((col, row))
                if vertical:
                    row += 1
                else:
                    col += 1
            found.append(run)
        return found

    def rects(self, chars: str) -> list[tuple[int, int, int, int]]:
        """(col, row, w, h) rectangles covering every cell holding one of chars. Each row's runs are merged first, then a
        run identical to one on the row above extends that rectangle down. Ordered by top-left cell in reading order."""
        done = []
        open_rects = {}  # (col, w) -> [col, row, w, h] still growing
        for row, line in enumerate(self.rows):
            spans = []
            col = 0
            while col < len(line):
                if line[col] in chars:
                    start = col
                    while col < len(line) and line[col] in chars:
                        col += 1
                    spans.append((start, col - start))
                else:
                    col += 1
            growing = {}
            for span in spans:
                rect = open_rects.pop(span, None)
                if rect is None:
                    rect = [span[0], row, span[1], 0]
                rect[3] += 1
                growing[span] = rect
            done.extend(open_rects.values())
            open_rects = growing
        done.extend(open_rects.values())
        return sorted((tuple(rect) for rect in done), key=lambda rect: (rect[1], rect[0]))

    def gates(self) -> list[list[tuple[int, int]]]:
        """Each iron gate: a vertical run of I, in reading order of its top cell."""
        return self.runs("I", vertical=True)

    def doors(self) -> list[list[tuple[int, int]]]:
        """Each sliding door: a vertical run of D, in reading order of its top cell."""
        return self.runs(DOOR, vertical=True)

    def room(self, seed: tuple[int, int]) -> set[tuple[int, int]]:
        """The cells joined to seed, up, down, left and right, through anything but rock and sliding doors (one-way
        ledges too): a locked room, walled by rock and shut by its doors. Raises ValueError when seed is rock or a door."""
        if self.at(*seed) in ROCK + DOOR:
            raise ValueError("a room's seed at col %d row %d lies in rock or a door" % seed)
        cols, rows = self.size
        found = {seed}
        frontier = [seed]
        while frontier:
            col, row = frontier.pop()
            for step in ((col + 1, row), (col - 1, row), (col, row + 1), (col, row - 1)):
                if 0 <= step[0] < cols and 0 <= step[1] < rows and step not in found and \
                        self.at(*step) not in ROCK + DOOR:
                    found.add(step)
                    frontier.append(step)
        return found

    def lever_gates(self) -> list[tuple[tuple[int, int], list[tuple[int, int]]]]:
        """(lever cell, gate cells) pairs: the n-th lever in reading order opens the n-th gate."""
        return list(zip(self.cells("L"), self.gates()))

    def _holds(self, cell: tuple[int, int], char: str) -> bool:
        col, row = cell
        return 0 <= row < len(self.rows) and 0 <= col < len(self.rows[row]) and self.rows[row][col] == char


def touches(run: list[tuple[int, int]], cells: set[tuple[int, int]]) -> bool:
    """True when a cell of run lies right beside (up, down, left or right of) one of cells: a door into a room."""
    return any((col + dx, row + dy) in cells for col, row in run for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))


def in_rects(cell: tuple[int, int], rects: list[tuple[int, int, int, int]]) -> bool:
    """True when cell lies inside one of the (col, row, w, h) rects."""
    col, row = cell
    return any(x <= col < x + w and y <= row < y + h for x, y, w, h in rects)


def parse(rows: list[str]) -> Maze:
    """A Maze from its rows. Raises ValueError on no rows, rows of unequal length, a character not in LEGEND, a border
    that is not all rock, or a lever count that differs from the gate count."""
    if not rows or not rows[0]:
        raise ValueError("a maze needs at least one row of cells")
    width = len(rows[0])
    for number, line in enumerate(rows):
        if len(line) != width:
            raise ValueError("row %d is %d cells wide, not %d: %r" % (number, len(line), width, line))
        for col, char in enumerate(line):
            if char not in LEGEND:
                raise ValueError("row %d col %d holds %r, which is not in the legend" % (number, col, char))
    border = rows[0] + rows[-1] + "".join(line[0] + line[-1] for line in rows)
    if set(border) != {ROCK}:
        raise ValueError("the maze's border must be all rock (%r)" % ROCK)
    maze = Maze(rows)
    levers, gates = len(maze.cells("L")), len(maze.gates())
    if levers != gates:
        raise ValueError("%d levers but %d iron gates: each lever opens one gate" % (levers, gates))
    return maze
