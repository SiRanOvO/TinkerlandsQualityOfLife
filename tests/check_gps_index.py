"""Verify indexed searches are exact and live topology changes invalidate them."""
import argparse
import ctypes
import json
import math
import random
import struct
from pathlib import Path

from check_gps_native import neighbors, shortest


def check_case(prepare, find, live, rng):
    w, h = rng.randrange(3, 22), rng.randrange(3, 22)
    cells = [(x, y) for y in range(h) for x in range(w)]
    walls, plants, doors = set(), set(), set()
    density = rng.random() * 0.45
    for p in cells:
        if rng.random() < density:
            (walls, plants, doors)[rng.randrange(3)].add(p)
    solids = walls | plants | doors
    grid = struct.pack('<III', 603, w, h) + b''.join(
        struct.pack('<Id', 0, -float((x, y) in solids)) for x in range(w) for y in range(h)
    )
    ids = (ctypes.c_uint16 * len(cells))(*[1 if p in walls else 2 if p in doors else 0 for p in cells])
    tiles = (ctypes.c_uint16 * len(cells))()
    types = (ctypes.c_uint8 * 3)(0, 1, 2)
    fog = (ctypes.c_uint8 * (len(cells) * 4))()
    bindings = f'{ctypes.addressof(ids)} {ctypes.addressof(tiles)}'
    assert prepare(grid.hex().encode(), f'1 3 {bindings} {ctypes.addressof(types)}'.encode()) == b'ok'
    for mode in range(2):
        if mode:
            walkable = {p for p in cells if p[1] > 0 and p not in walls and (p[0], p[1]-1) not in walls}
            restrictions = set()
        else:
            walkable = set(cells) - (walls | plants)
            restrictions = doors
        if not walkable:
            continue
        for _ in range(5):
            start, goal = rng.choices(sorted(walkable), k=2)
            query = f'{mode} {start[0]} {start[1]} {goal[0]} {goal[1]} {bindings}'.encode()
            data = find(query)
            assert data, (mode, start, goal)
            target = goal[1]*w + goal[0]
            packed = float(((mode << 20) + start[1]*w + start[0]) * (1 << 20) + target)
            live_bindings = f'{bindings} {ctypes.addressof(fog)}'.encode()
            assert live(packed, live_bindings) == data
            points = [(x//16, y//16) for x, y in json.loads(data)]
            expected = shortest(start, {goal}, walkable, set(), restrictions)
            if not points:
                assert math.isinf(expected), (mode, w, h, start, goal, expected, walls, plants, doors)
                continue
            assert points[0] == start and points[-1] == goal
            distance = 0
            for (x, y), (gx, gy) in zip(points, points[1:]):
                dx, dy = gx-x, gy-y
                extent = max(abs(dx), abs(dy))
                assert extent > 0 and (not dx or not dy or abs(dx) == abs(dy))
                ddx, ddy = dx//extent, dy//extent
                for _ in range(extent):
                    step = x+ddx, y+ddy
                    assert step in dict(neighbors((x, y), walkable, set(), restrictions))
                    x, y = step
                distance += math.hypot(dx, dy)
            assert math.isclose(distance, expected), (mode, w, h, start, goal, expected, distance, walls, plants, doors)
            if len(points) > 1:
                fog[target*4+3] = 255
                assert live(packed, live_bindings) == b""
                fog[target*4+3] = 0
    tiles[0] = 2
    assert find(f'0 0 0 0 0 {bindings}'.encode()) == b'dirty'
    tiles[0] = 0
    ids[-1] ^= 1
    assert find(f'0 0 0 0 0 {bindings}'.encode()) == b'dirty'


def check_edits(prepare, find, live, changes=None, patch=None):
    """Successive versions of one map, with both walking and phasing queries."""
    w, h = 19, 13
    cells = {(x, y) for x in range(w) for y in range(h)}
    ids = (ctypes.c_uint16 * (w*h))()
    tiles = (ctypes.c_uint16 * (w*h))()
    fog = (ctypes.c_uint8 * (w*h*4))()
    types = (ctypes.c_uint8 * 3)(0, 1, 2)
    pointers = f'{ctypes.addressof(ids)} {ctypes.addressof(tiles)}'
    options = f'0 3 {pointers} {ctypes.addressof(types)}'.encode()
    initialized = False

    def update(blocked, walls, doors):
        nonlocal initialized
        old = list(ids)
        prior_tiles = list(tiles)
        data = bytearray(struct.pack('<III', 603, w, h))
        for x in range(w):
            for y in range(h):
                p = x, y
                ids[y*w+x] = 1 if p in walls else 2 if p in doors else 0
                tiles[y*w+x] = int(p in blocked)
                data.extend(struct.pack('<Id', 0, -float(p in blocked or p in walls or p in doors)))
        if initialized and changes:
            changed = json.loads(changes(pointers.encode()))
            assert changed == [[cell, old[cell], ids[cell]] for cell in range(w*h)
                               if old[cell] != ids[cell] or prior_tiles[cell] != tiles[cell]]
            edits = [cell*8 + (4 if new==1 else 2 if new==2 else int(not tiles[cell])) for cell, _, new in changed]
            if edits:
                assert patch(pointers.encode(), ' '.join(map(str,edits)).encode()) == b'ok'
            assert changes(pointers.encode()) == b'[]'
        else:
            assert prepare(data.hex().encode(), options) == b'ok'
            initialized = True

    def verify(start, goal, mode, allowed, doors):
        request = f'{mode} {start[0]} {start[1]} {goal[0]} {goal[1]} {pointers}'
        path = [(x//16,y//16) for x,y in json.loads(find(request.encode()))]
        expected = shortest(start, {goal}, allowed, set(), doors)
        if math.isinf(expected):
            assert not path
            return
        assert path[0] == start and path[-1] == goal
        cost = 0
        for (x,y),(a,b) in zip(path,path[1:]):
            n = max(abs(a-x),abs(b-y))
            assert n and abs(a-x) in (0,n) and abs(b-y) in (0,n)
            dx,dy = (a-x)//n,(b-y)//n
            for _ in range(n):
                step = x+dx,y+dy
                cost += dict(neighbors((x,y),allowed,set(),doors))[step]
                x,y = step
        assert math.isclose(cost,expected)

    update(set(),set(),set())
    # An unrelated request must not consume the change. Blocking only the
    # flank of a diagonal must invalidate that diagonal on the next request.
    update({(6,5)},set(),set())
    verify((1,1),(17,1),0,cells-{(6,5)},set())
    verify((2,2),(10,10),0,cells-{(6,5)},set())
    rng = random.Random(4162)
    wall = {(9,y) for y in range(h)}
    for i in range(40):
        obstacles = set(rng.sample(sorted(cells-wall), 26))
        obstacles.discard((1,6))
        obstacles.discard((17,6))
        door = {(9,6)}
        for blocked,walls,doors in [(set(),wall-door,set()),(obstacles,wall-door,set()),
                                    (obstacles,wall,set()),(obstacles,wall-door,door)]:
            update(blocked,walls,doors)
            verify((1,6),(17,6),1,cells-walls,set())
            verify((1,6),(17,6),0,cells-walls-blocked,doors)
    update(set(),set(),set())
    update({(9,6)},set(),set())
    packed = float((6*w+1)*(1<<20)+6*w+17)
    args = f'{pointers} {ctypes.addressof(fog)} 2 8 8 24 104 58 59 70 65'.encode()
    result = json.loads(live(packed,args))
    line = result['line'] if isinstance(result,dict) else result
    assert len(line)>2 and line[-1]==[280,104]
    update(set(),set(),set())
    assert json.loads(live(packed,args)) == {'line': [[24,104],[280,104]]}


def check_flight(prepare, live):
    w = h = 16
    start, goal = (2, 4), (12, 8)
    grid = struct.pack('<III', 603, w, h) + bytes(w * h * 12)
    ids = (ctypes.c_uint16 * (w*h))()
    tiles = (ctypes.c_uint16 * (w*h))()
    types = (ctypes.c_uint8 * 3)(0, 1, 2)
    fog = (ctypes.c_uint8 * (w*h*4))()
    grid_text = grid.hex().encode()
    buffers = f'{ctypes.addressof(ids)} {ctypes.addressof(tiles)}'
    prep = f'0 3 {buffers} {ctypes.addressof(types)}'.encode()
    bindings = f'{buffers} {ctypes.addressof(fog)}'
    packed = float(((1 << 20) + start[1]*w+start[0]) * (1 << 20) + goal[1]*w+goal[0])
    query = f'{bindings} 2 8 10 40 72 58 59 70 64'.encode()

    assert prepare(grid_text, prep) == b'ok'
    assert json.loads(live(packed, query)) == {'line': [[40, 72], [200, 136]]}
    fog[(6*w+7)*4+3] = 255
    assert not live(packed, query).startswith(b'{')
    fog[(6*w+7)*4+3] = 0
    # The foot centerline passes below this tile, but its upper edge hits it.
    ids[5*w+7] = 1
    assert live(packed, query) == b'dirty'
    assert prepare(grid_text, prep) == b'ok'
    blocked = json.loads(live(packed, query))
    assert (blocked['line'] if isinstance(blocked, dict) else blocked) != [[40, 72], [200, 136]]


def check_any_angle(prepare, live):
    w = h = 18
    cells = [(x, y) for y in range(h) for x in range(w)]
    # An isolated six-tile vertical wall. No obstacle at either endpoint.
    wall = {(8, y) for y in range(5, 11)}
    start, goal = (3, 6), (14, 9)
    grid = struct.pack('<III', 603, w, h) + b''.join(
        struct.pack('<Id', 0, -float((x, y) in wall)) for x in range(w) for y in range(h))
    ids = (ctypes.c_uint16 * len(cells))(*(int(p in wall) for p in cells))
    tiles = (ctypes.c_uint16 * len(cells))()
    types = (ctypes.c_uint8 * 3)(0, 1, 2)
    fog = (ctypes.c_uint8 * (len(cells) * 4))()
    pointers = f'{ctypes.addressof(ids)} {ctypes.addressof(tiles)}'
    assert prepare(grid.hex().encode(), f'0 3 {pointers} {ctypes.addressof(types)}'.encode()) == b'ok'
    s, g = (56, 104), (232, 152)
    for mode in (0, 1):
        packed = float(((mode << 20) + start[1]*w+start[0]) * (1 << 20) + goal[1]*w+goal[0])
        prefix = f'{pointers} {ctypes.addressof(fog)}'
        normal = json.loads(live(packed, f'{prefix} 1 8 8 56 104 58 59 70 64'.encode()))
        route = json.loads(live(packed, f'{prefix} 2 8 8 56 104 58 59 70 64'.encode()))['line']
        assert route[0] == list(s) and route[-1] == list(g)
        assert sum(math.dist(a,b) for a,b in zip(route,route[1:])) < sum(math.dist(a,b) for a,b in zip(normal,normal[1:]))
        assert any(abs(a[0]-b[0]) not in (0,abs(a[1]-b[1])) and a[1]!=b[1] for a,b in zip(route,route[1:]))
        for a,b in zip(route,route[1:]):
            for k in range(1001):
                x,y=(u+(v-u)*k/1000 for u,v in zip(a,b))
                assert x+6 < 128 or x-6 >= 144 or y < 80 or y-5 >= 176, (mode,a,b)


def check_frontier(prepare, live):
    w, h = 26, 24
    cells = [(x, y) for y in range(h) for x in range(w)]
    # The far side of this wall is open and much closer to the click than
    # many tiles in the player's component, but it must never be selected.
    solids = {(11, y) for y in range(h)}
    grid = struct.pack('<III', 603, w, h) + b''.join(
        struct.pack('<Id', 0, -float((x, y) in solids)) for x in range(w) for y in range(h))
    ids = (ctypes.c_uint16 * len(cells))(*(p in solids for p in cells))
    tiles = (ctypes.c_uint16 * len(cells))()
    types = (ctypes.c_uint8 * 2)(0, 1)
    fog = (ctypes.c_uint8 * (len(cells)*4))()
    pointers = f'{ctypes.addressof(ids)} {ctypes.addressof(tiles)}'
    assert prepare(grid.hex().encode(), f'0 2 {pointers} {ctypes.addressof(types)}'.encode()) == b'ok'

    def approach(start, goal, mode=0):
        x,y = start
        gx,gy = goal
        packed = float(((mode << 20)+(y//16)*w+x//16)*(1 << 20)+(gy//16)*w+gx//16)
        query = f'{pointers} {ctypes.addressof(fog)} 2 8 8 {x} {y} 58 59 71 65 1 {gx} {gy}'
        return json.loads(live(packed, query.encode()))

    for mode, wall_x in ((0,169),(1,167)):
        data = approach((56,120),(226,125),mode)
        assert data == {'edge': True, 'line': [[56,120],[wall_x,125]]}, data
    for x in range(11):
        fog[(9*w+x)*4+3] = 255
    # Clicked tile is open and explored, but a whole fog row splits the
    # static component: the fast wall index is not a substitute for live fog.
    data = approach((56,72),(92,167))
    assert data == {'edge': True, 'line': [[56,72],[92,143]]}, data
    # The same split now has a small visible gap: the true goal, not a
    # nearer frontier below the fog, must be reached through that gap.
    fog[(9*w+10)*4+3] = 0
    data = approach((56,72),(92,167))
    line = data['line'] if isinstance(data, dict) else data
    assert line[-1] == [88,168] and (not isinstance(data, dict) or 'edge' not in data), data

    for cell in range(len(cells)):
        fog[cell*4+3] = 0
    solids = {(10,10), (9,9)} | {(8,row) for row in range(11)}
    grid = struct.pack('<III',603,w,h) + b''.join(
        struct.pack('<Id',0,float((col,row) in solids)) for col in range(w) for row in range(h))
    ids[:] = [int(point in solids) for point in cells]
    assert prepare(grid.hex().encode(), f'0 2 {pointers} {ctypes.addressof(types)}'.encode()) == b'ok'
    data = approach((152,88),(160,175))
    assert data['edge'] and data['line'][-1] == [160,182], data


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dll', type=Path)
    dll = ctypes.CDLL(str(parser.parse_args().dll.resolve()))
    prepare, find, live = dll.qol_route_prepare, dll.qol_route_indexed, dll.qol_route_query
    prepare.argtypes, find.argtypes = [ctypes.c_char_p] * 2, [ctypes.c_char_p]
    prepare.restype = find.restype = ctypes.c_char_p
    live.argtypes, live.restype = [ctypes.c_double, ctypes.c_char_p], ctypes.c_char_p
    rng = random.Random(9872)
    for _ in range(800):
        check_case(prepare, find, live, rng)
    check_edits(prepare, find, live)
    changes, patch = dll.qol_route_changes, dll.qol_route_patch
    changes.argtypes, patch.argtypes = [ctypes.c_char_p], [ctypes.c_char_p]*2
    changes.restype = patch.restype = ctypes.c_char_p
    check_edits(prepare, find, live, changes, patch)
    check_flight(prepare, live)
    check_any_angle(prepare, live)
    check_frontier(prepare, live)
    print('800 indexed maps and successive terrain edits; both profiles shorten wall detours, stop at the safe frontier, and honor live fog splits and openings.')
