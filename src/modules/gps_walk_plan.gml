function QOL_GPS_WalkPassable(_w, _i, _j) {
    if (_i < 0 || _j < 0 || _i >= _w.width || _j >= _w.height) return false;
    if ((buffer_peek(_w.fog, (_j * _w.width + _i) * 4, buffer_u32) >> 24) != 0) return false;
    if (_w.phased) return !QOL_PhaseBlocked(_w, _i * 16 + _w.anchorX, _j * 16 + _w.anchorY);
    return !ds_grid_get(_w.solid, _i, _j) || QOL_GPS_WalkDoor(_w, _i, _j);
}

// Cache only queried cells so fog and the phoenix's wall checks do not require a full-map scan.
function QOL_GPS_WalkCell(_w, _cache, _x, _y) {
    var _key = _y * _w.width + _x;
    var _state = buffer_peek(_cache, _key, buffer_u8);
    if (_state != 0) return _state == 1;
    var _passable = QOL_GPS_WalkPassable(_w, _x, _y);
    buffer_poke(_cache, _key, buffer_u8, _passable ? 1 : 2);
    return _passable;
}

// If two straight segments attain the obstacle-free distance, no detour can be shorter.
function QOL_GPS_WalkMinimumRun(_w, _sx, _sy, _gx, _gy, _diagonalFirst) {
    var _dx = sign(_gx - _sx), _dy = sign(_gy - _sy);
    var _diagonal = min(abs(_gx - _sx), abs(_gy - _sy));
    var _straightX = abs(_gx - _sx) > _diagonal ? _dx : 0;
    var _straightY = abs(_gy - _sy) > _diagonal ? _dy : 0;
    var _straight = max(abs(_gx - _sx), abs(_gy - _sy)) - _diagonal;
    var _x = _sx, _y = _sy, _path = [[_sx * 16 + _w.anchorX, _sy * 16 + _w.anchorY]];
    for (var _segment = 0; _segment < 2; _segment++) {
        var _diagonals = (_segment == 0) == _diagonalFirst;
        var _count = _diagonals ? _diagonal : _straight;
        if (_count == 0) continue;
        var _stepX = _diagonals ? _dx : _straightX, _stepY = _diagonals ? _dy : _straightY;
        for (var _n = 0; _n < _count; _n++) {
            var _nx = _x + _stepX, _ny = _y + _stepY;
            if (!QOL_GPS_WalkPassable(_w, _nx, _ny)) return [];
            if (_diagonals && (!QOL_GPS_WalkPassable(_w, _nx, _y) || !QOL_GPS_WalkPassable(_w, _x, _ny))) return [];
            if (_diagonals && !_w.phased && (QOL_GPS_WalkDoor(_w, _x, _y) || QOL_GPS_WalkDoor(_w, _nx, _ny)
                || QOL_GPS_WalkDoor(_w, _nx, _y) || QOL_GPS_WalkDoor(_w, _x, _ny))) return [];
            _x = _nx; _y = _ny;
        }
        array_push(_path, [_x * 16 + _w.anchorX, _y * 16 + _w.anchorY]);
    }
    return _path;
}

function QOL_GPS_WalkSight(_w, _x, _y, _gx, _gy) {
    var _steps = max(1, ceil(max(abs(_gx - _x), abs(_gy - _y))));
    for (var _i = 0; _i <= _steps; _i++) {
        var _px = lerp(_x, _gx, _i / _steps), _py = lerp(_y, _gy, _i / _steps);
        var _l = floor((_px + _w.left - 1) / 16), _r = floor((_px + _w.right + 1) / 16);
        var _t = floor((_py + _w.top - 1) / 16), _b = floor((_py + _w.bottom + 1) / 16);
        if (_l < 0 || _t < 0 || _r >= _w.width || _b >= _w.height) return false;
        if (!QOL_GPS_Explored(_px, _py)) return false;
        for (var _j = _t; _j <= _b; _j++) for (var _k = _l; _k <= _r; _k++) {
            if (_w.phased) {
                var _id = buffer_peek(_w.ids, (_j * _w.width + _k) * 2, buffer_u16);
                if (_w.terrain.types[_id] == 1) return false;
            } else if (ds_grid_get(_w.solid, _k, _j)) return false;
        }
    }
    return true;
}

function QOL_GPS_WalkRefine(_w, _path) {
    var _n = array_length(_path);
    if (_n < 3 || array_length(_w.blockedEdges)) return _path;
    var _dist = array_create(_n, 0), _next = array_create(_n, 0);
    for (var _i = _n - 2; _i >= 0; _i--) {
        var _a = _path[_i], _b = _path[_i+1];
        _next[_i] = _i+1;
        _dist[_i] = _dist[_i+1] + point_distance(_a[0], _a[1], _b[0], _b[1]);
        for (var _j = _i+2; _j < min(_n, _i+8); _j++) {
            var _b = _path[_j], _cost = _dist[_j] + point_distance(_a[0], _a[1], _b[0], _b[1]);
            if (_cost + 0.01 < _dist[_i] && QOL_GPS_WalkSight(_w, _a[0], _a[1], _b[0], _b[1])) {
                _dist[_i] = _cost; _next[_i] = _j;
            }
        }
    }
    var _result = [_path[0]];
    for (var _j = _next[0]; _j < _n - 1; _j = _next[_j]) array_push(_result, _path[_j]);
    array_push(_result, _path[_n-1]);
    return _result;
}

// The general planner can handle temporary blocked edges or run without a DLL.
function QOL_GPS_WalkFinish(_w, _path, _goalX, _goalY) {
    if (!_w.allowClosest || array_length(_path) == 0) return _path;
    var _last = _path[array_length(_path) - 1];
    var _i = floor(_last[0] / 16), _j = floor(_last[1] / 16);
    if (_i == floor(_goalX / 16) && _j == floor(_goalY / 16)) return _path;
    var _best = point_distance(_last[0], _last[1], _goalX, _goalY), _edge = _last;
    var _left = _i * 16, _top = _j * 16;
    for (var _y = _top; _y < _top + 16; _y++) for (var _x = _left; _x < _left + 16; _x++) {
        var _distance = point_distance(_x, _y, _goalX, _goalY);
        if (_distance < _best && QOL_GPS_WalkSight(_w, _last[0], _last[1], _x, _y)) {
            _best = _distance; _edge = [_x, _y];
        }
    }
    _w.edge = true;
    if (_edge[0] != _last[0] || _edge[1] != _last[1]) array_push(_path, _edge);
    return _path;
}

// Expanding all entries with equal f in one stack avoids sorting each one in the priority queue.
function QOL_GPS_WalkBucket(_buckets, _queue, _priority) {
    var _stack = ds_map_find_value(_buckets, _priority);
    if (!is_undefined(_stack)) return _stack;
    var _stack = ds_stack_create();
    ds_map_add(_buckets, _priority, _stack);
    ds_priority_add(_queue, _priority, _priority);
    return _stack;
}

function QOL_GPS_WalkPlan(_s, _w, _limit = undefined) {
    if (is_undefined(_limit)) { QOL_GPS_WalkSolve(_s, _w); return; }
    // Fog usually lifts as the player approaches. A repair must still end at
    // the boundary accepted by this click, not resume toward the hidden click.
    var _x = _w.goalX, _y = _w.goalY, _i = _w.goalI, _j = _w.goalJ;
    _w.goalX = _limit[0]; _w.goalY = _limit[1];
    _w.goalI = floor(_limit[0] / 16); _w.goalJ = floor(_limit[1] / 16);
    QOL_GPS_WalkSolve(_s, _w);
    if (!is_undefined(_w.search)) _w.search.limit = _limit;
    else if (!is_undefined(_s.walk)) QOL_GPS_WalkApplyLimit(_w, _limit);
    _w.goalX = _x; _w.goalY = _y; _w.goalI = _i; _w.goalJ = _j;
}

function QOL_GPS_WalkApplyLimit(_w, _limit) {
    if (is_undefined(_limit) || _w.edge) return;
    var _last = _w.path[array_length(_w.path) - 1];
    if (_last[0] != _limit[0] || _last[1] != _limit[1]) array_push(_w.path, _limit);
    _w.edge = true;
}

function QOL_GPS_WalkSolve(_s, _w) {
    if (_w.moving) QOL_GPS_WalkReleaseMovement(_w);
    _w.index = 0;
    _w.edge = false;
    var _p = _w.player, _width = _w.width, _height = _w.height;
    _w.phased = QOL_PhaseRiding(_p);
    _w.anchorX = 8; _w.anchorY = 8;
    var _phase = global.__QOL_Phase;
    _w.left = _phase.left; _w.right = _phase.right;
    _w.top = _phase.top; _w.bottom = _phase.bottom;
    if (_w.phased) {
        _w.cols = _width; _w.rows = _height;
        // Center the native collision footprint in each grid cell.
        _w.anchorX = clamp(round(7.5 - (_w.left + _w.right) / 2), 0, 15);
        _w.anchorY = clamp(round(7.5 - (_w.top + _w.bottom) / 2), 0, 15);
    }
    var _gx = _w.goalI, _gy = _w.goalJ, _goal = _gy * _width + _gx;
    var _sx = floor(_p.x / 16), _sy = floor(_p.y / 16), _start = _sy * _width + _sx;
    if (@GPS_NATIVE_ENABLED@) {
        var _path = QOL_GPS_NativePlan(_w, _sx, _sy);
        if (!is_undefined(_path)) {
            if (is_struct(_path)) {
                _w.edge = variable_struct_exists(_path, "edge");
                _path = _path.line;
            } else _path = QOL_GPS_WalkFinish(_w, _path, _w.goalX, _w.goalY);
            if (array_length(_path) == 0) QOL_GPS_WalkCancel(_s, "unreachable");
            else { _w.path = _path; _s.walkStatus = "ready"; }
            return;
        }
    }
    if (_start != _goal && array_length(_w.blockedEdges) == 0) {
        var _x = round(_p.phyX), _y = round(_p.phyY), _tx = _gx * 16 + 8, _ty = _gy * 16 + 8;
        if (QOL_GPS_WalkSight(_w, _x, _y, _tx, _ty)) {
            _w.path = [[_x,_y],[_tx,_ty]]; _s.walkStatus = "ready"; return;
        }
    }
    _w.path = [];
    var _adjacent = !QOL_GPS_WalkPassable(_w, _gx, _gy);
    if (!_w.allowClosest && _adjacent && !QOL_GPS_WalkPassable(_w, _gx - 1, _gy) && !QOL_GPS_WalkPassable(_w, _gx + 1, _gy)
        && !QOL_GPS_WalkPassable(_w, _gx, _gy - 1) && !QOL_GPS_WalkPassable(_w, _gx, _gy + 1)) {
        QOL_GPS_WalkCancel(_s, "unreachable"); return;
    }
    var _blocked = array_length(_w.blockedEdges) > 0;
    if (!_adjacent && !_blocked) {
        _w.path = QOL_GPS_WalkMinimumRun(_w, _sx, _sy, _gx, _gy, true);
        if (array_length(_w.path) == 0 && abs(_gx - _sx) != abs(_gy - _sy) && _gx != _sx && _gy != _sy) {
            _w.path = QOL_GPS_WalkMinimumRun(_w, _sx, _sy, _gx, _gy, false);
        }
        if (array_length(_w.path) > 0) { _s.walkStatus = "ready"; return; }
    }
    var _size = _width * _height;
    var _di = [1, -1, 0, 0, 1, 1, -1, -1], _dj = [0, 0, 1, -1, 1, -1, 1, -1];
    var _cache = buffer_create(_size, buffer_fixed, 1);
    // Each record holds a score and a predecessor. A negative score is settled.
    var _records = buffer_create(_size * 12, buffer_fixed, 1);
    var _queue = ds_priority_create(), _buckets = ds_map_create();
    var _deltas = [1, -1, _width, -_width, _width + 1, 1 - _width, _width - 1, -_width - 1];
    var _bitDirections = array_create(129, 0);
    for (var _n = 0; _n < 8; _n++) _bitDirections[1 << _n] = _n;
    // This continued-fraction ratio for sqrt(2) preserves route ordering below 1,136,689 steps.
    var _axis = _size < 1136689 ? 1136689 : 1;
    var _diag = _axis == 1 ? sqrt(2) : 1607521;
    var _penalty = _diag - 2 * _axis;
    buffer_poke(_cache, _start, buffer_u8, 1);
    buffer_poke(_records, _start * 12, buffer_f64, 1);
    var _first = QOL_GPS_WalkBucket(_buckets, _queue, 0);
    ds_stack_push(_first, _start);
    _w.search = {queue: _queue, buckets: _buckets, cache: _cache, records: _records,
        stack: undefined, priority: 0, found: -1, closest: infinity, foundCost: 0,
        gx: _gx, gy: _gy, goalX: _w.goalX, goalY: _w.goalY, goal: _goal, start: _start,
        adjacent: _adjacent, blocked: _blocked, di: _di, dj: _dj, deltas: _deltas,
        bitDirections: _bitDirections, axis: _axis, diag: _diag, penalty: _penalty, limit: undefined};
    // Only gameplay requests are paced. Explicit single-shot probes still time
    // the complete search, including the same path selection and refinement.
    if (_w.paced) _s.walkStatus = "planning";
    else QOL_GPS_WalkAdvance(_s, _w, infinity);
}

function QOL_GPS_WalkAdvance(_s, _w, _budget) {
    var _q = _w.search, _width = _w.width, _height = _w.height;
    var _queue = _q.queue, _buckets = _q.buckets, _records = _q.records, _cache = _q.cache;
    var _gx = _q.gx, _gy = _q.gy, _goal = _q.goal, _adjacent = _q.adjacent, _blocked = _q.blocked;
    var _deltas = _q.deltas, _di = _q.di, _dj = _q.dj, _bitDirections = _q.bitDirections;
    var _axis = _q.axis, _diag = _q.diag, _penalty = _q.penalty;
    var _until = get_timer() + _budget, _visits = 0;
    var _done = false;
    while (!_done) {
        if (is_undefined(_q.stack)) {
            if (ds_priority_empty(_queue)) break;
            _q.priority = ds_priority_delete_min(_queue);
            _q.stack = ds_map_find_value(_buckets, _q.priority);
        }
        var _stack = _q.stack, _priority = _q.priority;
        while (!ds_stack_empty(_stack)) {
            // A priority bucket can contain most of the map, so yield inside it.
            if (_budget != infinity && _visits mod 32 == 0 && get_timer() >= _until) return;
            _visits++;
            var _key = ds_stack_pop(_stack), _record = _key * 12;
            var _cost = buffer_peek(_records, _record, buffer_f64);
            if (_cost < 0) continue;
            var _x = _key mod _width, _y = _key div _width;
            var _ex = _x - _gx, _ey = _y - _gy;
            if (!_adjacent ? _key == _goal : !_w.allowClosest && abs(_ex) + abs(_ey) == 1) {
                _q.found = _key; _done = true; break;
            }
            if (_w.allowClosest) {
                var _distance = _ex*_ex + _ey*_ey;
                if ((_distance < _q.closest || (_distance == _q.closest && _cost < _q.foundCost))
                    && QOL_GPS_WalkPassable(_w, _x, _y) && (_w.phased || !QOL_GPS_WalkDoor(_w, _x, _y))) {
                    _q.found = _key; _q.closest = _distance; _q.foundCost = _cost;
                    if (_adjacent && _distance == 1) { _done = true; break; }
                }
            }
            buffer_poke(_records, _record, buffer_f64, -_cost);
            var _open = 0;
            var _right = _x + 1 < _width && QOL_GPS_WalkCell(_w, _cache, _x + 1, _y);
            var _left = _x > 0 && QOL_GPS_WalkCell(_w, _cache, _x - 1, _y);
            var _down = _y + 1 < _height && QOL_GPS_WalkCell(_w, _cache, _x, _y + 1);
            var _up = _y > 0 && QOL_GPS_WalkCell(_w, _cache, _x, _y - 1);
            if (_right) _open |= 1 | (_down ? 16 : 0) | (_up ? 32 : 0);
            if (_left) _open |= 2 | (_down ? 64 : 0) | (_up ? 128 : 0);
            if (_down) _open |= 4;
            if (_up) _open |= 8;
            while (_open != 0) {
                var _bit = _open & -_open;
                _open -= _bit;
                var _n = _bitDirections[_bit];
                var _next = _key + _deltas[_n], _offset = _next * 12;
                var _nextCost = _cost + (_n < 4 ? _axis : _diag);
                var _old = buffer_peek(_records, _offset, buffer_f64);
                if (_old < 0 || (_old > 0 && _nextCost >= _old)) continue;
                var _nx = _x + _di[_n], _ny = _y + _dj[_n];
                if (_n >= 4) {
                    if (!QOL_GPS_WalkCell(_w, _cache, _nx, _ny)) continue;
                    if (!_w.phased && (QOL_GPS_WalkDoor(_w, _x, _y) || QOL_GPS_WalkDoor(_w, _nx, _ny)
                        || QOL_GPS_WalkDoor(_w, _nx, _y) || QOL_GPS_WalkDoor(_w, _x, _ny))) continue;
                }
                if (_blocked && QOL_GPS_WalkEdgeBlocked(_w, _key, _next)) continue;
                var _dx = abs(_nx - _gx), _dy = abs(_ny - _gy);
                var _h = (_dx + _dy) * _axis + _penalty * min(_dx, _dy);
                if (_adjacent && !_w.allowClosest) _h = max(0, _h - _axis);
                buffer_poke(_records, _offset, buffer_f64, _nextCost);
                buffer_poke(_records, _offset + 8, buffer_s32, _n);
                var _f = _nextCost + _h;
                var _bucket = _f == _priority ? _stack : QOL_GPS_WalkBucket(_buckets, _queue, _f);
                ds_stack_push(_bucket, _next);
            }
        }
        ds_map_delete(_buckets, _priority);
        ds_stack_destroy(_stack);
        _q.stack = undefined;
    }
    var _found = _q.found, _start = _q.start;
    if (_found != -1) {
        var _corners = [_found], _key = _found, _direction = -1;
        while (_key != _start) {
            var _step = buffer_peek(_records, _key * 12 + 8, buffer_s32);
            if (_direction != -1 && _step != _direction) array_push(_corners, _key);
            _direction = _step;
            _key -= _deltas[_step];
        }
        if (_found != _start) array_push(_corners, _start);
        for (var _n = array_length(_corners) - 1; _n >= 0; _n--) {
            var _key = _corners[_n];
            array_push(_w.path, [(_key mod _width) * 16 + _w.anchorX, (_key div _width) * 16 + _w.anchorY]);
        }
    }
    QOL_GPS_WalkDiscardSearch(_w);
    if (_found == -1) QOL_GPS_WalkCancel(_s, "unreachable");
    else {
        _w.path = QOL_GPS_WalkFinish(_w, QOL_GPS_WalkRefine(_w, _w.path), _q.goalX, _q.goalY);
        QOL_GPS_WalkApplyLimit(_w, _q.limit);
        _s.walkStatus = "ready";
    }
}

function QOL_GPS_WalkDiscardSearch(_w) {
    var _q = _w.search;
    if (is_undefined(_q)) return;
    if (!is_undefined(_q.stack)) ds_stack_destroy(_q.stack);
    while (!ds_priority_empty(_q.queue)) {
        var _priority = ds_priority_delete_min(_q.queue);
        ds_stack_destroy(ds_map_find_value(_q.buckets, _priority));
    }
    ds_map_destroy(_q.buckets); ds_priority_destroy(_q.queue);
    buffer_delete(_q.records); buffer_delete(_q.cache);
    _w.search = undefined;
}
