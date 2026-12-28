# ABOUTME: Route rules over a parsed prison maze (maze_grid.Maze): reachability with the iron gates shut or open, shortest
# ABOUTME: paths, the full route through the levers in order, how often a route turns back, and levers off the lantern path.
from __future__ import annotations

import math
from collections import deque

from maze_grid import ROCK

# A one-way ledge: a slab at the top of its cell. Hopmaru jumps up through it and stands on it, and drops down through it
# only on the Hook.
LEDGE = "-"
# A lever further than this many cells (in rows or columns) from every cell of the lantern path sits off it.
OFF_PATH = 2
STEPS = ((1, 0), (-1, 0), (0, 1), (0, -1))
# Grid geometry, as make_chapter4.py builds it: a cell's size, and how far above its floor a foe's (and Hopmaru's)
# center stands.
CELL = 64
STANDING = 16
# The Hook (Hopmaru's MovementTuning): how far it reaches, and the rope a caught ring reels him in to.
HOOK_REACH = 260.0
HOOK_ROPE = 120.0
# What the Hook catches: a ring, or a foe.
RING = "R"
FOES = "Psamn"
# Along the Hook's line, sight is checked this often (pixels).
SIGHT_STEP = 4.0


def _hook_point(maze, cell):
    """Where the Hook catches what stands in a cell: a ring at the cell's middle, a foe standing on its floor."""
    col, row = cell
    if maze.at(col, row) == RING:
        return (col * CELL + CELL / 2, row * CELL + CELL / 2)
    return (col * CELL + CELL / 2, (row + 1) * CELL - STANDING)


def _ledge_run(maze, cell):
    """The one-way ledge cells joined along a row with the given one: the ledge Hopmaru stands on."""
    col, row = cell
    run = {cell}
    for step in (-1, 1):
        x = col + step
        while maze.at(x, row) == LEDGE:
            run.add((x, row))
            x += step
    return run


def _in_sight(maze, eye, point, standing_on):
    """True when no rock, nor any one-way ledge but the one he stands on, lies on the line from eye to point. Iron gates
    and breakable walls may be open, so they never hide anything."""
    length = math.dist(eye, point)
    steps = max(1, int(length / SIGHT_STEP))
    for i in range(1, steps):
        x = eye[0] + (point[0] - eye[0]) * i / steps
        y = eye[1] + (point[1] - eye[1]) * i / steps
        cell = (int(x // CELL), int(y // CELL))
        here = maze.at(*cell)
        if here == ROCK or (here == LEDGE and cell not in standing_on):
            return False
    return True


def hook_carries_down(maze, ledge) -> bool:
    """True when, standing on the ledge cell, Hopmaru has something below it to Hook: a foe whose spot is lower than the
    ledge, or a ring whose swing hangs lower, in reach and in plain sight. The Player passes through the see-through
    ledge he stands on while the pull or swing lasts, so the Hook carries him down through it. Any aim counts."""
    col, row = ledge
    top = row * CELL
    eye = (col * CELL + CELL / 2, top - STANDING)
    standing_on = _ledge_run(maze, ledge)
    for char in RING + FOES:
        for target in maze.cells(char):
            point = _hook_point(maze, target)
            lowest = point[1] + (HOOK_ROPE if char == RING else 0.0)
            if lowest > top and math.dist(eye, point) <= HOOK_REACH and _in_sight(maze, eye, point, standing_on):
                return True
    return False


def _steps(maze, cell, shut, carries):
    """The cells one step from cell (up, down, left, right) through anything but rock and the shut cells. A one-way
    ledge's slab is the top of its cell: it is never stepped down into from above (he stands on the slab) unless the Hook
    carries Hopmaru down through it (carries caches hook_carries_down); under the slab its cell is open."""
    cols, rows = maze.size
    for dx, dy in STEPS:
        col, row = cell[0] + dx, cell[1] + dy
        if not (0 <= col < cols and 0 <= row < rows):
            continue
        if dy == 1 and maze.at(col, row) == LEDGE:
            if (col, row) not in carries:
                carries[(col, row)] = hook_carries_down(maze, (col, row))
            if not carries[(col, row)]:
                continue
        if maze.at(col, row) != ROCK and (col, row) not in shut:
            yield (col, row)


def _search(maze, start, goal, shut):
    """A shortest walk from start to goal through any cell but rock and the shut cells, as a list of cells, or None.
    A flood fill: it steps up, down, left and right alike, ignoring how a platformer climbs, but for one-way ledges,
    which it steps down into only where the Hook carries Hopmaru down through them (see _steps)."""
    came_from = {start: None}
    frontier = deque([start])
    carries = {}
    while frontier:
        cell = frontier.popleft()
        if cell == goal:
            walk = []
            while cell is not None:
                walk.append(cell)
                cell = came_from[cell]
            return walk[::-1]
        for step in _steps(maze, cell, shut, carries):
            if step not in came_from:
                came_from[step] = cell
                frontier.append(step)
    return None


def stranded_cells(maze) -> set:
    """The cells a walk reaches from the start with every iron gate shut from which it can get neither back to the start
    nor on to a lever: where a player who went the wrong way before pulling a lever would be stuck."""
    shut = _gate_cells(maze.gates())
    carries = {}
    reached = {maze.cells("S")[0]}
    frontier = deque(reached)
    while frontier:
        for step in _steps(maze, frontier.popleft(), shut, carries):
            if step not in reached:
                reached.add(step)
                frontier.append(step)
    free = {maze.cells("S")[0]} | set(maze.cells("L"))
    changed = True
    while changed:
        changed = False
        for cell in reached - free:
            if any(step in free for step in _steps(maze, cell, shut, carries)):
                free.add(cell)
                changed = True
    return reached - free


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
