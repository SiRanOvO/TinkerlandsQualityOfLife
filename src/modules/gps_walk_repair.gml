function QOL_GPS_WalkEdgeBlocked(_w, _a, _b) {
    for (var _i = 0; _i < array_length(_w.blockedEdges); _i++) {
        var _edge = _w.blockedEdges[_i];
        if ((_edge[0] == _a && _edge[1] == _b) || (_edge[0] == _b && _edge[1] == _a)) return true;
    }
    return false;
}

function QOL_GPS_WalkBlockStalledEdge(_w, _point) {
    if (_w.index == 0) return undefined;
    var _previous = _w.path[_w.index - 1], _p = _w.player;
    var _si = floor(_previous[0] / 16), _sj = floor(_previous[1] / 16);
    var _ti = floor(_point[0] / 16), _tj = floor(_point[1] / 16);
    var _di = sign(_ti - _si), _dj = sign(_tj - _sj);
    var _length = max(abs(_ti - _si), abs(_tj - _sj));
    if (_length == 0) return undefined;
    // The feet can cross a tile boundary without reaching that tile's
    // center. Block the untraversed center-to-center edge, not the next tile.
    var _progress = ((_p.x - _previous[0]) * _di + (_p.y - _previous[1]) * _dj) / (16 * (_di * _di + _dj * _dj));
    var _last = clamp(floor(_progress), 0, _length - 1);
    var _i = _si + _last * _di, _j = _sj + _last * _dj;
    if (abs(_point[0] - _previous[0]) != 16 * _length * abs(_di)
        || abs(_point[1] - _previous[1]) != 16 * _length * abs(_dj)) {
        // A continuous leg need not cross a lattice edge at 45 degrees.
        // Follow it from the last position until the first tile transition.
        var _dx = _point[0] - _previous[0], _dy = _point[1] - _previous[1];
        var _len = point_distance(0,0,_dx,_dy);
        var _along = clamp(((_p.x-_previous[0])*_dx + (_p.y-_previous[1])*_dy) / _len - 3, 0, _len);
        var _x = _previous[0] + _along * _dx / _len, _y = _previous[1] + _along * _dy / _len;
        _i = floor(_x / 16); _j = floor(_y / 16);
        for (var _k = 1; _k <= 24; _k++) {
            var _u = floor((_x + _dx * _k / _len) / 16), _v = floor((_y + _dy * _k / _len) / 16);
            if (_u != _i || _v != _j) { _di = _u - _i; _dj = _v - _j; break; }
        }
    }
    var _ni = _i + _di, _nj = _j + _dj;
    if (_ni < 0 || _nj < 0 || _ni >= _w.width || _nj >= _w.height) return undefined;
    var _a = _j * _w.width + _i, _b = _nj * _w.width + _ni;
    if (QOL_GPS_WalkEdgeBlocked(_w, _a, _b)) return undefined;
    array_push(_w.blockedEdges, [_a, _b]);
    return [_i, _j];
}

function QOL_GPS_WalkRepairMasks(_w, _left, _top, _size) {
    var _masks = array_create(_size * _size, undefined);
    if (_w.phased) return _masks;
    for (var _j = max(0, _top - 2); _j < min(_w.height, _top + _size + 2); _j++) {
        for (var _i = max(0, _left - 2); _i < min(_w.width, _left + _size + 2); _i++) {
            if (buffer_peek(_w.ids, (_j * _w.width + _i) * 2, buffer_u16) == 0 || QOL_GPS_WalkDoor(_w, _i, _j)) continue;
            var _inst = _w.terrain.instanceAt(_i, _j);
            if (_inst == 0 || !instance_exists(_inst) || !_inst.isSolid) continue;
            // Native player movement temporarily offsets interactables by these
            // values. Their visible positions do not describe walk collision.
            var _ox = _inst.xOffset, _oy = _inst.yOffset;
            var _l = max(0, floor((_inst.bbox_left + _ox - 5) / 16) - _left);
            var _r = min(_size - 1, floor((_inst.bbox_right + _ox + 6) / 16) - _left);
            var _t = max(0, floor((_inst.bbox_top + _oy + 1) / 16) - _top);
            var _b = min(_size - 1, floor((_inst.bbox_bottom + _oy + 5) / 16) - _top);
            var _item = [_inst, _ox, _oy];
            for (var _y = _t; _y <= _b; _y++) for (var _x = _l; _x <= _r; _x++) {
                var _key = _y * _size + _x;
                if (is_undefined(_masks[_key])) _masks[_key] = [];
                array_push(_masks[_key], _item);
            }
        }
    }
    return _masks;
}

function QOL_GPS_WalkRepairFree(_masks, _x, _y) {
    if (is_undefined(_masks)) return true;
    for (var _i = 0; _i < array_length(_masks); _i++) {
        var _item = _masks[_i], _px = _x - _item[1], _py = _y - _item[2];
        if (collision_rectangle(_px - 6, _py - 5, _px + 5, _py - 1, _item[0], true, false) != noone) return false;
    }
    return true;
}

function QOL_GPS_WalkRepairAhead(_w, _sx, _sy) {
    var _left = _sx - 7, _top = _sy - 7, _size = 15;
    var _seen = array_create(_size * _size, -1), _queue = [7 * _size + 7];
    var _centers = array_create(_size * _size, 0);
    var _masks = QOL_GPS_WalkRepairMasks(_w, _left, _top, _size);
    _seen[_queue[0]] = _queue[0];
    var _dxs = [1,-1,0,0,1,1,-1,-1], _dys = [0,0,1,-1,1,-1,1,-1];
    for (var _head = 0; _head < array_length(_queue); _head++) {
        var _key = _queue[_head], _i = _key mod _size, _j = _key div _size;
        var _x = _i + _left, _y = _j + _top;
        for (var _n = 0; _n < 8; _n++) {
            var _dx = _dxs[_n], _dy = _dys[_n], _u = _i + _dx, _v = _j + _dy;
            if (_u < 0 || _v < 0 || _u >= _size || _v >= _size) continue;
            var _next = _v * _size + _u, _tx = _x + _dx, _ty = _y + _dy;
            if (_seen[_next] != -1 || !QOL_GPS_WalkPassable(_w, _tx, _ty)) continue;
            if (QOL_GPS_WalkEdgeBlocked(_w, _y * _w.width + _x, _ty * _w.width + _tx)) continue;
            if (_dx != 0 && _dy != 0) {
                if (!QOL_GPS_WalkPassable(_w, _tx, _y) || !QOL_GPS_WalkPassable(_w, _x, _ty)) continue;
                if (!_w.phased && (QOL_GPS_WalkDoor(_w, _x, _y) || QOL_GPS_WalkDoor(_w, _tx, _ty)
                    || QOL_GPS_WalkDoor(_w, _tx, _y) || QOL_GPS_WalkDoor(_w, _x, _ty))) continue;
            }
            if (!_w.phased && !QOL_GPS_WalkDoor(_w, _x, _y) && !QOL_GPS_WalkDoor(_w, _tx, _ty)) {
                var _px = _tx * 16 + 8, _py = _ty * 16 + 8;
                if (_centers[_next] == 0) {
                    _centers[_next] = _w.freeAt(_px, _py, _w.region) && QOL_GPS_WalkRepairFree(_masks[_next], _px, _py) ? 1 : -1;
                }
                var _mx = _px - _dx * 8, _my = _py - _dy * 8;
                var _mid = (floor(_my / 16) - _top) * _size + floor(_mx / 16) - _left;
                if (_centers[_next] == -1 || !_w.freeAt(_mx, _my, _w.region) || !QOL_GPS_WalkRepairFree(_masks[_mid], _mx, _my)) continue;
            }
            _seen[_next] = _key;
            array_push(_queue, _next);
        }
    }
    // Rejoin the existing suffix only in front of the point of contact.
    var _join = -1, _leg = -1, _advanced = 0, _resume = undefined;
    for (var _n = _w.index; _n < array_length(_w.path) && _advanced < 8; _n++) {
        var _a = _w.path[_n - 1], _b = _w.path[_n];
        var _dx = _b[0]-_a[0], _dy = _b[1]-_a[1];
        var _steps = max(1, ceil(max(abs(_dx), abs(_dy)) / 16)), _first = 0;
        if (_n == _w.index) {
            var _len = _dx*_dx + _dy*_dy;
            if (_len > 0) _first = clamp(floor(_steps*((_sx*16+_w.anchorX-_a[0])*_dx+(_sy*16+_w.anchorY-_a[1])*_dy)/_len),0,_steps);
        }
        for (var _step = _first + 1; _step <= _steps && _advanced < 8; _step++) {
            var _px = lerp(_a[0],_b[0],_step/_steps), _py = lerp(_a[1],_b[1],_step/_steps);
            var _x = floor(_px / 16), _y = floor(_py / 16);
            _advanced++;
            var _i = _x - _left, _j = _y - _top;
            if (_advanced < 2 || _i < 0 || _j < 0 || _i >= _size || _j >= _size) continue;
            var _key = _j * _size + _i;
            if (_seen[_key] != -1 && _key != _queue[0]) {
                var _cx = _x * 16 + _w.anchorX, _cy = _y * 16 + _w.anchorY;
                if ((_cx != _px || _cy != _py) && !QOL_GPS_WalkSight(_w,_cx,_cy,_px,_py)) continue;
                if (!_w.phased && !QOL_GPS_WalkRepairFree(_masks[_key],_px,_py)) continue;
                _join = _key; _leg = _n; _resume = [_px,_py];
            }
        }
    }
    if (_join == -1) return false;
    var _prefix = [], _key = _join, _prevDx = 0, _prevDy = 0;
    while (_key != _queue[0]) {
        var _from = _seen[_key];
        var _dx = (_key mod _size) - (_from mod _size), _dy = (_key div _size) - (_from div _size);
        if (_dx != _prevDx || _dy != _prevDy) {
            array_push(_prefix, [(_left + _key mod _size) * 16 + _w.anchorX, (_top + _key div _size) * 16 + _w.anchorY]);
        }
        _prevDx = _dx; _prevDy = _dy; _key = _from;
    }
    var _path = [[_sx * 16 + _w.anchorX, _sy * 16 + _w.anchorY]];
    for (var _i = array_length(_prefix) - 1; _i >= 0; _i--) array_push(_path, _prefix[_i]);
    var _last = _path[array_length(_path) - 1], _b = _w.path[_leg];
    if (_last[0] != _resume[0] || _last[1] != _resume[1]) array_push(_path,_resume);
    if (_resume[0] == _b[0] && _resume[1] == _b[1]) _leg++;
    for (var _n = _leg; _n < array_length(_w.path); _n++) array_push(_path, _w.path[_n]);
    QOL_GPS_WalkReleaseMovement(_w);
    _w.path = _path; _w.index = 0; _w.repairs++;
    return true;
}

function QOL_GPS_WalkReplan(_s, _w, _point) {
    var _x = _w.player.x, _y = _w.player.y;
    var _anchor = QOL_GPS_WalkBlockStalledEdge(_w, _point);
    // Neighboring contacts are not necessarily the same collision. Try each
    // distinct blocked edge locally, but do not keep circling one corner.
    if (_w.replans + _w.repairs == 0 || point_distance(_x, _y, _w.repairX, _w.repairY) >= 24) {
        _w.repairX = _x; _w.repairY = _y;
        _w.localAttempts = 0;
        _w.localReplanned = false;
    }
    // Collision can stop the feet just across the tile edge, before reaching
    // its center. Re-anchor on the approach side, not inside the blocked edge.
    if (!is_undefined(_anchor) && _w.localAttempts < 2 && QOL_GPS_WalkRepairAhead(_w, _anchor[0], _anchor[1])) {
        _w.localAttempts++;
        return;
    }
    if (_w.localReplanned || _w.replans >= 16 || array_length(_w.blockedEdges) == 0) {
        QOL_GPS_WalkCancel(_s, "unreachable"); return;
    }
    _w.localReplanned = true;
    _w.replans++;
    QOL_GPS_WalkPlan(_s, _w, _w.edge ? _w.path[array_length(_w.path) - 1] : undefined);
}
