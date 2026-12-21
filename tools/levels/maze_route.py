# ABOUTME: Route rules over a parsed prison maze (maze_grid.Maze): reachability with the iron gates shut or open, shortest
# ABOUTME: paths, the full route through the levers in order, how often a route turns back, and levers off the lantern path.
from __future__ import annotations

from collections import deque

from maze_grid import ROCK

# A one-way ledge: Hopmaru jumps up through it and stands on it, but never drops down through it.
LEDGE = "-"
# A lever further than this many cells (in rows or columns) from every cell of the lantern path sits off it.
OFF_PATH = 2
STEPS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def _search(maze, start, goal, shut):
    """A shortest walk from start to goal through any cell but rock and the shut cells, as a list of cells, or None.
    A flood fill: it steps up, down, left and right alike, ignoring how a platformer climbs, but for one-way ledges,
    which it never steps down out of."""
    cols, rows = maze.size
    came_from = {start: None}
    frontier = deque([start])
    while frontier:
        cell = frontier.popleft()
        if cell == goal:
            walk = []
            while cell is not None:
                walk.append(cell)
                cell = came_from[cell]
            return walk[::-1]
        for dx, dy in STEPS:
            if dy == 1 and maze.at(*cell) == LEDGE:
                continue
            col, row = cell[0] + dx, cell[1] + dy
            step = (col, row)
            if 0 <= col < cols and 0 <= row < rows and step not in came_from and maze.at(col, row) != ROCK \
                    and step not in shut:
                came_from[step] = cell
                frontier.append(step)
    return None


def _gate_cells(gates):
    return {cell for gate in gates for cell in gate}


def reachable(maze, start, goal, gates_shut: bool) -> bool:
    """True when a walk leads from start to goal; with gates_shut, every iron gate is as solid as rock."""
    shut = _gate_cells(maze.gates()) if gates_shut else set()
    return _search(maze, start, goal, shut) is not None


def path(maze, start, goal) -> list:
    """A shortest walk from start to goal with every iron gate open. Raises ValueError when there is none."""
    walk = _search(maze, start, goal, set())
    if walk is None:
        raise ValueError("no way from %s to %s" % (start, goal))
    return walk


def full_route(maze, lever_order: list, blocked=frozenset()) -> list:
    """The walk from the start to each lever in lever_order (indices in reading order) and on to the goal, each leg a
    shortest one. A gate stays shut until its lever is pulled; the blocked cells are as solid as rock throughout. Raises
    ValueError when a leg can't be walked."""
    levers = maze.cells("L")
    gates = maze.gates()  # the n-th lever opens the n-th gate
    opened = set()
    stops = [maze.cells("S")[0]] + [levers[index] for index in lever_order] + [maze.cells("G")[0]]
    route = [stops[0]]
    for leg, (here, there) in enumerate(zip(stops, stops[1:])):
        shut = _gate_cells([gate for index, gate in enumerate(gates) if index not in opened]) | set(blocked)
        walk = _search(maze, here, there, shut)
        if walk is None:
            raise ValueError("no way from %s to %s with the gates shut but those of levers %s" % (
                here, there, sorted(opened)))
        route.extend(walk[1:])
        if leg < len(lever_order):
            opened.add(lever_order[leg])
    return route


def _reversals(steps) -> int:
    """Changes of sign among the non-zero steps."""
    signs = [1 if step > 0 else -1 for step in steps if step != 0]
    return sum(1 for a, b in zip(signs, signs[1:]) if a != b)


def vertical_reversals(route) -> int:
    """How often the route turns from going down to going up, or back."""
    return _reversals([b[1] - a[1] for a, b in zip(route, route[1:])])


def horizontal_reversals(route) -> int:
    """How often the route turns from heading right to heading left, or back."""
    return _reversals([b[0] - a[0] for a, b in zip(route, route[1:])])


def off_path_levers(maze) -> list:
    """The levers (indices in reading order) more than OFF_PATH cells, in rows or columns, from every cell of a shortest
    walk from the start to the goal with the gates open: the lantern path a player would take without them."""
    lantern_path = path(maze, maze.cells("S")[0], maze.cells("G")[0])
    return [index for index, (col, row) in enumerate(maze.cells("L"))
            if all(max(abs(col - x), abs(row - y)) > OFF_PATH for x, y in lantern_path)]
