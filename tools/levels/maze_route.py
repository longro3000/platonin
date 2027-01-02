# ABOUTME: Route rules over a parsed prison maze (maze_grid.Maze): reachability with gates and doors shut or open, shortest
# ABOUTME: paths, the route through the levers, reversals, off-path levers, ledges jumped through, locked rooms, mist lights.
from __future__ import annotations

import math
from collections import deque

from maze_grid import ROCK, in_rects, touches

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
# What Hopmaru stands on (rock, a ledge's slab, an unbroken breakable wall or floor block), and what he kicks off in a
# shaft (rock, an unbroken breakable wall or block, a shut iron gate).
STANDS_ON = "#-Bb"
KICKS_OFF = "#BbI"
# A shaft this many cells wide or less, walled on both sides, is climbed by wall jumps, if its walls stand at least
# SHAFT_ROWS rows tall.
SHAFT_WIDTH = 2
SHAFT_ROWS = 2
# The way on: what Hopmaru must find to go on (a lever, a door, the goal), and the lanterns, lit or waiting for a slash,
# whose clear circle in mist (MistRules.LANTERN_CLEAR, 256px) reaches this many cells, in rows or columns.
WAYS_ON = "LDG"
LANTERNS = "ou"
LANTERN_CLEAR_CELLS = 4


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


def _narrow(maze, col, row) -> bool:
    """True when the open run along a row through (col, row) is at most SHAFT_WIDTH cells wide between walls he kicks
    off."""
    cols, _rows = maze.size
    left = right = col
    while left - 1 >= 0 and maze.at(left - 1, row) not in KICKS_OFF:
        left -= 1
    while right + 1 < cols and maze.at(right + 1, row) not in KICKS_OFF:
        right += 1
    return right - left + 1 <= SHAFT_WIDTH


def _jumpable(maze, col, row) -> bool:
    """True when Hopmaru reaches the slab of the ledge cell from below (see jumpable_ledges)."""
    _cols, rows = maze.size
    below = [maze.at(col, y) for y in range(row + 1, min(row + 3, rows))]
    # A floor right under the ledge's cell, or one open cell and then a floor: a jump reaches the slab.
    if _floor_in_reach(maze, col, row):
        return True
    # The same past an end of the ledge's run, beside an open cell: a jump from there, his body over the slab's end,
    # pokes up through it.
    for side in (-1, 1):
        beside = col + side
        if 0 <= beside < maze.size[0] and maze.at(beside, row) not in STANDS_ON + KICKS_OFF and \
                _floor_in_reach(maze, beside, row):
            return True
    # A narrow walled shaft under it, or under one open row beneath it: wall jumps climb to the slab.
    if _shaft_rows(maze, col, row + 1) >= SHAFT_ROWS:
        return True
    return bool(below) and below[0] not in KICKS_OFF and _shaft_rows(maze, col, row + 2) >= SHAFT_ROWS


def _floor_in_reach(maze, col, row) -> bool:
    """True when a floor stands right under (col, row), or one open cell under it: a jump from it reaches that row's top."""
    _cols, rows = maze.size
    below = [maze.at(col, y) for y in range(row + 1, min(row + 3, rows))]
    if below and below[0] in STANDS_ON:
        return True
    return len(below) == 2 and below[1] in STANDS_ON


def _shaft_rows(maze, col, top) -> int:
    """How many rows straight down from (col, top) are open and narrow, walled on both sides (see _narrow)."""
    _cols, rows = maze.size
    walled = 0
    y = top
    while y < rows and maze.at(col, y) not in STANDS_ON + KICKS_OFF and _narrow(maze, col, y):
        walled += 1
        y += 1
    return walled


def jumpable_ledges(maze) -> list:
    """The one-way ledge cells Hopmaru reaches from below, so he jumps up through what looks like a floor: those with a
    floor under their cell, or one open cell and then a floor (his jump of about 105px), the same in an open cell beside
    a run's end (his body overhangs the slab's end as he jumps), and those over a shaft at most
    SHAFT_WIDTH cells wide, walled on both sides for at least SHAFT_ROWS rows straight down from under the ledge or from
    one open row under it (wall jumps). In reading order."""
    return [cell for cell in maze.cells(LEDGE) if _jumpable(maze, *cell)]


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


def reachable(maze, start, goal, gates_shut: bool, opened=(), doors_shut: bool = False) -> bool:
    """True when a walk leads from start to goal; with gates_shut, every iron gate is as solid as rock but those of the
    levers in opened (indices in reading order), which stand open. Sliding doors stand open unless doors_shut, when
    every one is as solid as rock, as in a shut room: the gates never shut them."""
    gates = [gate for index, gate in enumerate(maze.gates()) if index not in opened]
    shut = _gate_cells(gates) if gates_shut else set()
    if doors_shut:
        shut |= _gate_cells(maze.doors())
    return _search(maze, start, goal, shut) is not None


def room_skippable(maze, room_cells, doors) -> bool:
    """True when a walk leads from the start to the goal with the room's doors (those of doors touching room_cells, up,
    down, left or right) shut and every other door and gate open: the room lies beside the way, not on it."""
    touching = [door for door in doors if touches(door, room_cells)]
    return _search(maze, maze.cells("S")[0], maze.cells("G")[0], _gate_cells(touching)) is not None


def unlit_ways_on(maze, mist_rects) -> list:
    """The levers, doors and goal inside the mist ((col, row, w, h) rects, in cells) with no lantern, lit or unlit,
    within LANTERN_CLEAR_CELLS cells in rows or columns: a way on nobody can see. In reading order."""
    lanterns = [cell for char in LANTERNS for cell in maze.cells(char)]
    found = []
    for cell in sorted((cell for char in WAYS_ON for cell in maze.cells(char)), key=lambda cell: (cell[1], cell[0])):
        col, row = cell
        if in_rects(cell, mist_rects) and not any(max(abs(col - x), abs(row - y)) <= LANTERN_CLEAR_CELLS
                                                  for x, y in lanterns):
            found.append(cell)
    return found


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
