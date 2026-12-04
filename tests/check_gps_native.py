"""Compare compiled GPS routes with independent Dijkstra on deterministic grids."""
import argparse
import base64
import ctypes
from heapq import heappop, heappush
import json
import math
from pathlib import Path
import random
import struct


DIRECTIONS = [(x, y) for x in (-1, 0, 1) for y in (-1, 0, 1) if x or y]


def neighbors(point, walkable, blocked, doors=()):
    x, y = point
    for dx, dy in DIRECTIONS:
        goal = x + dx, y + dy
        if goal not in walkable or frozenset((point, goal)) in blocked:
            continue
        if dx and dy:
            sides = [(goal[0], y), (x, goal[1])]
            if any(side not in walkable for side in sides) or any(cell in doors for cell in [point, goal, *sides]):
                continue
        yield goal, math.hypot(dx, dy)


def shortest(start, goals, walkable, blocked, doors=()):
    queue = [(0.0, start)]
    costs = {start: 0.0}
    while queue:
        cost, point = heappop(queue)
        if cost > costs[point]:
            continue
        if point in goals:
            return cost
        for goal, length in neighbors(point, walkable, blocked, doors):
            score = cost + length
            if score < costs.get(goal, math.inf) - 1e-9:
                costs[goal] = score
                heappush(queue, (score, goal))
    return math.inf


def check_case(plan, rng, mode=None):
    width, height = rng.randrange(5, 24), rng.randrange(5, 24)
    cells = {(x, y) for x in range(width) for y in range(height)}
    start, goal = [(rng.randrange(width), rng.randrange(height)) for _ in range(2)]
    solids = {point for point in sorted(cells) if point != start and rng.random() < 0.29}
    fog = {point for point in sorted(cells) if point not in (start, goal) and rng.random() < 0.08}
    doors = set()
    if mode is None:
        walkable = cells - solids - fog
    else:
        walls = {point for point in sorted(solids) if rng.random() < 0.55}
        doors = {point for point in sorted(solids - walls) if rng.random() < 0.40}
        if mode == "phase":
            # Deliberately asymmetric footprint: the head is one tile above the feet.
            walkable = {p for p in cells - fog if p in cells - walls and (p[0], p[1] - 1) in cells - walls}
            walkable.add(start)
            doors = set()
        else:
            walkable = (cells - solids | doors) - fog
        id_payload = b''.join(struct.pack('<H', 1 if (x, y) in walls else 2 if (x, y) in doors else 0)
                             for y in range(height) for x in range(width))
        world = base64.b64encode(id_payload) + b":" + base64.b64encode(bytes([0, 1, 2]))
    open_edges = sorted({tuple(sorted((a, b))) for a in walkable for b, _ in neighbors(a, walkable, set())})
    blocked = {frozenset(edge) for edge in rng.sample(open_edges, min(10, len(open_edges)))}
    goals = {goal} if goal in walkable else {
        point for point in walkable if abs(point[0] - goal[0]) + abs(point[1] - goal[1]) == 1
    }
    # A colliding start may leave its tile, but cannot act as a clear side cell.
    if mode == "phase" and (start[1] == 0 or any(point in walls for point in (start, (start[0], start[1] - 1)))):
        walkable.remove(start)
        if start == goal:
            goals = {p for p in walkable if abs(p[0] - goal[0]) + abs(p[1] - goal[1]) == 1}
    result = shortest(start, goals, walkable, blocked, doors)
    grid = struct.pack('<III', 603, width, height) + b''.join(
        struct.pack('<Id', 0, -float((x, y) in solids)) for x in range(width) for y in range(height)
    )
    fog_bytes = bytes(255 if (x, y) in fog else 0 for y in range(height) for x in range(width))
    edge_keys = [y * width + x for edge in sorted(map(sorted, blocked)) for x, y in edge]
    query = ' '.join(map(str, (*start, *goal, len(blocked), *edge_keys))).encode('ascii')
    fog_string = base64.b64encode(fog_bytes)
    if mode is None:
        raw = plan(grid.hex().encode('ascii'), fog_string, query)
    else:
        phase = mode == "phase"
        prefix = f"{width} {height} {'1 8 7 8 8' if phase else '0'} ".encode('ascii')
        raw = plan(b'' if phase else grid.hex().encode('ascii'), fog_string, prefix + query, world)
    assert raw, 'library rejected the fixture'
    route = [(x // 16, y // 16) for x, y in json.loads(raw)]
    if not route:
        assert math.isinf(result), (start, goal, result)
        return
    assert route[0] == start and route[-1] in goals
    distance = 0.0
    for (ax, ay), (bx, by) in zip(route, route[1:]):
        nx, ny = bx - ax, by - ay
        length = max(abs(nx), abs(ny))
        assert length and (not nx or not ny or abs(nx) == abs(ny))
        dx, dy = nx // length, ny // length
        for _ in range(length):
            step = ax + dx, ay + dy
            assert step in dict(neighbors((ax, ay), walkable, blocked, doors)), ((ax, ay), step)
            ax, ay = step
        distance += math.hypot(nx, ny)
    assert math.isclose(distance, result), (start, goal, distance, result)


def check_ground_approach(plan):
    width, height = 15, 13
    start, target = (0, 6), (7, 6)
    cells = {(x, y) for x in range(width) for y in range(height)}
    solid = {(x, y) for x in range(4, 11) for y in range(3, 10)} - {(7, 5)}
    # The free tile one step from the target is isolated inside the obstacle.
    # Also hide the near left landing; it must not win as an explored endpoint.
    fog = {(3, 6)}
    walkable = cells - solid - fog
    grid = struct.pack('<III', 603, width, height) + b''.join(
        struct.pack('<Id', 0, -float((x, y) in solid)) for x in range(width) for y in range(height)
    )
    fog_string = base64.b64encode(bytes(255 if (x, y) in fog else 0 for y in range(height) for x in range(width)))
    raw = grid.hex().encode('ascii')
    assert json.loads(plan(raw, fog_string, b'0 6 7 6 0')) == []
    route = [(x // 16, y // 16) for x, y in json.loads(plan(raw, fog_string, b'0 6 7 6 0 1'))]
    goals = {p for p in walkable if abs(p[0] - target[0]) + abs(p[1] - target[1]) == 4}
    assert route[0] == start and route[-1] in {(7, 2), (7, 10)}
    distance = sum(math.dist(a, b) for a, b in zip(route, route[1:]))
    assert math.isclose(distance, shortest(start, goals, walkable, set()))


def check_unreachable_target(plan):
    width, height = 21, 19
    cells = {(x, y) for y in range(height) for x in range(width)}
    start, target = (1, 3), (17, 10)
    for kind in ('wall', 'fog'):
        barrier = {(x, y) for x in range(10, 12) for y in range(height)}
        solids, fog = (barrier, set()) if kind == 'wall' else (set(), barrier | {target})
        walkable = cells - solids - fog
        grid = struct.pack('<III', 603, width, height) + b''.join(
            struct.pack('<Id', 0, -float((x, y) in solids)) for x in range(width) for y in range(height))
        fog_data = base64.b64encode(bytes(255 if (x, y) in fog else 0 for y in range(height) for x in range(width)))
        raw = grid.hex().encode('ascii')
        assert json.loads(plan(raw, fog_data, b'1 3 17 10 0')) == []
        route = [(x // 16, y // 16) for x, y in json.loads(plan(raw, fog_data, b'1 3 17 10 0 1'))]
        # The barrier splits the map from top to bottom. The unique closest
        # reachable tile is 8 away, outside the previous six-tile limit.
        landing = (9, 10)
        assert route[0] == start and route[-1] == landing, (kind, route)
        distance = sum(math.dist(a, b) for a, b in zip(route, route[1:]))
        assert math.isclose(distance, shortest(start, {landing}, walkable, set())), (kind, route)

    # Of two ends of the reachable corridors, use Euclidean rather than taxicab
    # proximity: (8,8) is closer to (12,12) than (6,12) despite more grid steps.
    corridor = {(x, 12) for x in range(2, 7)} | {(2, y) for y in range(8, 13)} | {(x, 8) for x in range(2, 9)}
    grid = struct.pack('<III', 603, width, height) + b''.join(
        struct.pack('<Id', 0, -float((x, y) not in corridor)) for x in range(width) for y in range(height))
    route = [(x // 16, y // 16) for x, y in json.loads(plan(grid.hex().encode(), b'', b'2 12 12 12 0 1'))]
    assert route[-1] == (8, 8), route


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dll', type=Path)
    args = parser.parse_args()
    dll = ctypes.CDLL(str(args.dll.resolve()))
    plan = dll.qol_route
    plan.restype = ctypes.c_char_p
    plan.argtypes = [ctypes.c_char_p] * 3
    generator = random.Random(9673)
    for _ in range(1000):
        check_case(plan, generator)
    check_ground_approach(plan)
    check_unreachable_target(plan)
    world = dll.qol_route_world
    world.restype = ctypes.c_char_p
    world.argtypes = [ctypes.c_char_p] * 4
    for mode in ("doors", "phase"):
        for _ in range(250):
            check_case(world, generator, mode)
    print('1,500 deterministic grids plus blocked, disconnected and fog approaches match independent Dijkstra.')
