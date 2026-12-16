// Plan on the game's current region collision/fog data and walk using native entity movement.
function QOL_GPS_WalkReleaseMovement(_w) {
    if (!_w.moving) return;
    if (instance_exists(_w.player)) {
        var _stop = method(_w.player, asset_get_index("entity_goto_stop"));
        _stop();
        _w.player.gotoMargin = _w.margin;
    }
    _w.moving = false;
}

function QOL_GPS_WalkCancel(_s, _status) {
    if (!is_undefined(_s.walk)) {
        QOL_GPS_WalkReleaseMovement(_s.walk);
        QOL_GPS_WalkDiscardSearch(_s.walk);
        _s.walk = undefined;
    }
    _s.walkStatus = _status;
}

function QOL_GPS_WalkTerrain() {
    if (variable_global_exists("__QOL_GPS_TERRAIN")) return variable_global_get("__QOL_GPS_TERRAIN");
    var _db = variable_global_get("__DB_INTERACTABLE"), _f = variable_global_get("__STR_E_INTERACTABLE_DATA");
    var _wall = method(undefined, asset_get_index("world_interactable_is_wall"));
    var _door = asset_get_index("objInteractableDoor");
    var _count = array_length(_db), _types = array_create(65536, 0), _encoded = buffer_create(_count, buffer_fixed, 1);
    var _sizes = array_create(_count, [1,1]);
    for (var _id = 1; _id < _count; _id++) {
        var _row = _db[_id];
        if (!is_array(_row)) continue;
        var _type = 0, _object = _row[_f.object];
        if (_object == _door) {
            // Only ordinary player-operated doors. Never spend a key or run a scripted unlock.
            var _key = _row[_f.lock_item], _script = _row[_f.cs_oninteractableinteract];
            _type = _row[_f.can_player_interact] && (is_undefined(_key) || _key <= 0)
                && (is_undefined(_script) || _script == "undefined") ? 2 : 1;
        } else if (_wall(_id)) _type = 1;
        _types[_id] = _type;
        _sizes[_id] = [_row[_f.width], _row[_f.height]];
        buffer_poke(_encoded, _id, buffer_u8, _type);
    }
    var _result = {types: _types, sizes: _sizes, encoded: buffer_base64_encode(_encoded, 0, _count),
        typeData: _encoded, typeCount: _count,
        instanceAt: method(undefined, asset_get_index("world_get_interactable_instance_ij"))};
    variable_global_set("__QOL_GPS_TERRAIN", _result);
    return _result;
}

function QOL_GPS_WalkDoor(_w, _i, _j) {
    var _id = buffer_peek(_w.ids, (_j * _w.width + _i) * 2, buffer_u16);
    return _w.terrain.types[_id] == 2 && ds_grid_get(_w.solid, _i, _j) != 0;
}

function QOL_GPS_WalkOpenDoor(_w, _i, _j, _approach = undefined) {
    var _p = _w.player;
    if (!QOL_GPS_WalkDoor(_w, _i, _j) || point_distance(_p.x, _p.y, _i * 16 + 8, _j * 16 + 8) > 21) return false;
    if (!is_undefined(_approach) && !QOL_GPS_WalkClear(_w, _p.x, _p.y, _approach[0], _approach[1])) return false;
    var _door = _w.terrain.instanceAt(_i, _j);
    if (_door == 0 || !instance_exists(_door) || _door.is_open() || _door.is_locked() || !_door.can_open()) return false;
    _door.interact_local(_p);
    return true;
}

function QOL_GPS_WalkNextCell(_p, _point) {
    var _i = floor(_p.x / 16), _j = floor(_p.y / 16);
    var _di = sign(floor(_point[0] / 16) - _i), _dj = sign(floor(_point[1] / 16) - _j);
    return [_i + _di, _j + _dj];
}

function QOL_GPS_WalkClear(_w, _x, _y, _tx, _ty) {
    var _span = max(abs(_tx - _x), abs(_ty - _y));
    var _steps = max(1, ceil(_span / 3));
    for (var _n = 1; _n <= _steps; _n++) {
        var _px = lerp(_x, _tx, _n / _steps), _py = lerp(_y, _ty, _n / _steps);
        if (_w.phased) {
            if (QOL_PhaseBlocked(_w, _px, _py)) return false;
        } else {
            var _l = floor((_px - 4) / 16), _r = floor((_px + 4) / 16);
            var _t = floor((_py - 4) / 16), _b = floor((_py + 3) / 16);
            for (var _j = _t; _j <= _b; _j++) for (var _i = _l; _i <= _r; _i++) {
                if (_i < 0 || _j < 0 || _i >= _w.width || _j >= _w.height || ds_grid_get(_w.solid, _i, _j)) return false;
            }
        }
    }
    return true;
}

function QOL_GPS_WalkAim(_w, _point) {
    var _p = _w.player;
    if (_w.index == 0) return _point;
    var _a = _w.path[_w.index - 1];
    var _dx = _point[0] - _a[0], _dy = _point[1] - _a[1];
    var _len = point_distance(0, 0, _dx, _dy);
    if (_len == 0) return _point;
    _dx /= _len; _dy /= _len;
    var _offset = (_p.x - _a[0]) * _dx + (_p.y - _a[1]) * _dy;
    var _ahead = clamp(_offset + 16, 0, _len);
    return [_a[0] + _ahead * _dx, _a[1] + _ahead * _dy];
}

function QOL_GPS_WalkLegProjection(_w, _point) {
    var _p = _w.player, _a = _w.path[_w.index - 1];
    var _dx = _point[0] - _a[0], _dy = _point[1] - _a[1];
    var _length2 = _dx * _dx + _dy * _dy;
    if (_length2 == 0) return _point;
    var _t = clamp(((_p.x - _a[0]) * _dx + (_p.y - _a[1]) * _dy) / _length2, 0, 1);
    return [_a[0] + _t * _dx, _a[1] + _t * _dy];
}

function QOL_GPS_WalkCenter(_w, _point) {
    if (_w.index == 0 || _w.recovering) return;
    var _p = _w.player, _a = _w.path[_w.index - 1];
    var _dx = _point[0] - _a[0], _dy = _point[1] - _a[1];
    var _len = point_distance(0, 0, _dx, _dy);
    _dx /= _len; _dy /= _len;
    var _error = (_p.x - _a[0]) * _dy - (_p.y - _a[1]) * _dx;
    if (abs(_error) <= 0.5) return;
    // A far goto target barely corrects sideways drift. Steer the live
    // velocity back into the lane before collision, without moving position.
    var _vt = _p.hSpeed * _dx + _p.vSpeed * _dy;
    var _max = clamp(abs(_vt) * 0.65, 0.65, 1.6);
    var _vn = clamp(-0.62 * _error, -_max, _max);
    _p.hSpeed = _vt * _dx + _vn * _dy;
    _p.vSpeed = _vt * _dy - _vn * _dx;
}

function QOL_GPS_WalkReached(_w, _point, _distance) {
    var _p = _w.player;
    if (_w.index == array_length(_w.path) - 1) {
        if (_w.edge) return point_distance(_p.phyX, _p.phyY, _point[0], _point[1]) <= 1.25;
        return _distance <= 4 || (!_p.gotoMoving && _distance <= 8);
    }
    if (_distance <= 2) return true;
    if (_distance > 12) return false;
    if (_w.index > 0) {
        var _previous = _w.path[_w.index - 1];
        var _ix = _point[0] - _previous[0], _iy = _point[1] - _previous[1];
        var _along = ((_p.x - _point[0]) * _ix + (_p.y - _point[1]) * _iy) / point_distance(0, 0, _ix, _iy);
        if (_along < -8) return false;
    }
    var _next = _w.path[_w.index + 1];
    var _mix = min(1, 12 / point_distance(_point[0], _point[1], _next[0], _next[1]));
    var _x = lerp(_point[0], _next[0], _mix), _y = lerp(_point[1], _next[1], _mix);
    return QOL_GPS_WalkClear(_w, _p.x, _p.y, _x, _y);
}

function QOL_GPS_WalkOpenTurnDoor(_w, _point, _distance) {
    if (_w.phased || _distance > 5 || _w.index + 1 >= array_length(_w.path)) return false;
    var _p = _w.player, _next = _w.path[_w.index + 1];
    // The native mover can stop within a few pixels of a corner. If the
    // outgoing step is a closed door, the clearance check cannot release
    // that corner until the door on the planned route has actually opened.
    if (_point[0] != _next[0] && _point[1] != _next[1]) return false;
    var _i = floor(_point[0] / 16), _j = floor(_point[1] / 16);
    if (floor(_p.x / 16) != _i || floor(_p.y / 16) != _j) return false;
    var _di = sign(floor(_next[0] / 16) - _i), _dj = sign(floor(_next[1] / 16) - _j);
    if (_di == 0 && _dj == 0) return false;
    return QOL_GPS_WalkOpenDoor(_w, _i + _di, _j + _dj, _point);
}

function QOL_GPS_WalkStart(_s, _x, _y, _unusedLabel = "", _allowClosest = false, _paced = false) {
    if (!is_undefined(_s.walk)) QOL_GPS_WalkCancel(_s, "");
    var _p = MY_PLAYER, _r = _p.netRegion, _world = WORLD, _region = _world.regions[_r];
    var _gx = floor(_x / 16), _gy = floor(_y / 16), _fog = MINIMAP.bufferExplored[_r];
    if (_gx < 0 || _gy < 0 || _gx >= _region.width || _gy >= _region.height
        || (!_allowClosest && (buffer_peek(_fog, (_gy * _region.width + _gx) * 4, buffer_u32) >> 24) != 0)) {
        _s.walkStatus = "unexplored"; return;
    }
    var _solids = variable_global_get("WORLD_GRID_SOLID");
    var _ids = variable_global_get("WORLD_BUFFER_INTERACTABLE_ID");
    var _w = _s.walkPool;
    if (is_undefined(_w) || _w.player != _p || _w.region != _r || _w.world != _world) {
        _w = {player: _p, world: _world, region: _r, width: _region.width, height: _region.height,
            freeAt: method(_p, asset_get_index("world_place_free_ext")),
            terrain: QOL_GPS_WalkTerrain(), search: undefined, moving: false, blockedEdges: [], replans: 0, repairs: 0, go: undefined};
        _s.walkPool = _w;
    }
    _w.goalI = _gx; _w.goalJ = _gy; _w.goalX = _x; _w.goalY = _y;
    _w.allowClosest = _allowClosest; _w.paced = _paced;
    _w.solid = _solids[_r]; _w.ids = _ids[_r]; _w.fog = _fog;
    _w.hp = _p.hp; _w.margin = _p.gotoMargin;
    if (_w.replans || _w.repairs) { _w.replans = 0; _w.repairs = 0; _w.blockedEdges = []; }
    _s.walk = _w;
    QOL_GPS_WalkPlan(_s, _w);
}

function QOL_GPS_WalkUpdate(_s) {
    var _w = _s.walk;
    if (is_undefined(_w)) return;
    var _p = MY_PLAYER;
    if (!instance_exists(_p) || _p != _w.player || _p.netRegion != _w.region || _p.hp <= 0
        || _p.hp < _w.hp || _p.onDashing || _p.onJumping || _p.onRecall || _p.onHook
        || _p.in_cutscene || _p.onMinecart) {
        QOL_GPS_WalkCancel(_s, "stopped"); return;
    }
    _w.hp = _p.hp;
    if (MINIMAP.teleportMode) { QOL_GPS_WalkCancel(_s, "stopped"); return; }
    if (!_s.full && !_s.walkRightHeld && (_p.inputMoveHorizontal || _p.inputMoveVertical
        || QOL_NV_Cached("__K_USE_ITEM") || QOL_NV_Cached("__K_USE_ITEM_ALT"))) {
        QOL_GPS_WalkCancel(_s, "stopped"); return;
    }
    if (!is_undefined(_w.search)) {
        if (_w.phased != QOL_PhaseRiding(_p)) {
            var _limit = _w.search.limit;
            QOL_GPS_WalkDiscardSearch(_w);
            _w.blockedEdges = [];
            QOL_GPS_WalkPlan(_s, _w, _limit);
        } else QOL_GPS_WalkAdvance(_s, _w, 3000);
        return;
    }
    if (_s.full || !_s.visible || MINIMAP.teleportMode || _s.walkRightHeld) {
        QOL_GPS_WalkReleaseMovement(_w);
        _s.walkStatus = "ready";
        return;
    }
    if (!_p.canMove) { QOL_GPS_WalkReleaseMovement(_w); _s.walkStatus = "ready"; return; }
    if (_w.phased != QOL_PhaseRiding(_p)) {
        _w.blockedEdges = [];
        QOL_GPS_WalkPlan(_s, _w);
        if (is_undefined(_s.walk) || !is_undefined(_w.search)) return;
    }
    var _index = _w.index;
    while (_w.index < array_length(_w.path)) {
        var _point = _w.path[_w.index];
        var _distance = point_distance(_p.x, _p.y, _point[0], _point[1]);
        if (!QOL_GPS_WalkReached(_w, _point, _distance)
            && (!QOL_GPS_WalkOpenTurnDoor(_w, _point, _distance) || !QOL_GPS_WalkReached(_w, _point, _distance))) break;
        _w.index++;
    }
    if (_w.index >= array_length(_w.path)) {
        _p.hSpeed = 0; _p.vSpeed = 0;
        QOL_GPS_WalkCancel(_s, "arrived"); return;
    }
    var _point = _w.path[_w.index];
    var _aim = QOL_GPS_WalkAim(_w, _point);
    var _cell = QOL_GPS_WalkNextCell(_p, _aim);
    QOL_GPS_WalkOpenDoor(_w, _cell[0], _cell[1]);
    var _now = get_timer();
    var _remaining = point_distance(_p.x, _p.y, _point[0], _point[1]);
    var _turn = _w.index != _index;
    var _recovery = undefined, _aligned = false;
    if (_w.moving && !_turn && _w.recovering) {
        // A slow frame can carry the player forward during recovery. Use the
        // live projection, then stop recovering as soon as the lane is regained.
        _recovery = QOL_GPS_WalkLegProjection(_w, _point);
        _aligned = point_distance(_p.x, _p.y, _recovery[0], _recovery[1]) <= 1.5;
    }
    var _stallUs = _w.moving && _w.recovering ? 140000 : 125000;
    if (!_w.moving || _turn || _aligned) {
        _w.bestDistance = _remaining; _w.progressAt = _now;
        _w.recovering = false;
        if (_turn && _w.moving) {
            // Carry scalar speed into the validated outgoing direction.
            var _speed = point_distance(0, 0, _p.hSpeed, _p.vSpeed);
            var _len = point_distance(_p.x, _p.y, _aim[0], _aim[1]);
            if (_len > 0) {
                _p.hSpeed = _speed * (_aim[0] - _p.x) / _len;
                _p.vSpeed = _speed * (_aim[1] - _p.y) / _len;
            }
        }
    } else if (_remaining < _w.bestDistance - 1 || (delta_time > _stallUs && _remaining < _w.bestDistance)) {
        // One slow frame can consume the whole timeout before the next movement
        // step. Count subpixel progress on that frame, but not a stationary foot.
        _w.bestDistance = _remaining; _w.progressAt = _now;
    } else if (_now - _w.progressAt > _stallUs) {
        if (!_w.recovering && _w.index > 0) {
            // A side drift in a narrow turn needs re-centering, not a new route.
            _recovery = QOL_GPS_WalkLegProjection(_w, _point);
            if (point_distance(_p.x, _p.y, _recovery[0], _recovery[1]) > 1.5) {
                _w.recovering = true;
                _w.progressAt = _now;
            }
        }
        if (_now - _w.progressAt > _stallUs) {
            QOL_GPS_WalkReplan(_s, _w, _point); return;
        }
    }
    if (_w.recovering) _aim = _recovery;
    if (_w.edge && !_w.recovering && _w.index == array_length(_w.path) - 1 && _remaining <= 16) {
        // Finish under native collision at low speed. The normal goto
        // acceleration can skip past a one-pixel fog landing on a long frame.
        if (_p.gotoMoving) QOL_GPS_WalkReleaseMovement(_w);
        var _dx = _point[0] - _p.phyX, _dy = _point[1] - _p.phyY;
        var _len = point_distance(0, 0, _dx, _dy);
        var _speed = min(1.5, _len * 0.7 / max(1, variable_global_get("__DT")));
        _p.hSpeed = _speed * _dx / _len; _p.vSpeed = _speed * _dy / _len;
        _w.moving = true;
        _s.walkStatus = "walking";
        return;
    }
    QOL_GPS_WalkCenter(_w, _point);
    if (!_w.moving || !_p.gotoMoving || _turn || point_distance(_w.aimX, _w.aimY, _aim[0], _aim[1]) >= 3) {
        if (is_undefined(_w.go)) _w.go = method(_p, asset_get_index("entity_goto"));
        _w.go(_aim[0], _aim[1]);
        _p.gotoMargin = 1;
        _w.aimX = _aim[0]; _w.aimY = _aim[1];
        _w.moving = true;
    }
    _s.walkStatus = "walking";
}

function QOL_GPS_WalkStatusText(_s) {
    if (_s.walkStatus == "planning") return QOL_GPS_Text("Planning route", "正在规划路线");
    return _s.walkStatus == "walking" ? QOL_GPS_Text("Auto walking", "自动寻路中") : "";
}

function QOL_GPS_WalkDrawSegment(_view, _ax, _ay, _bx, _by, _z) {
    var _x1 = _view.x + _ax / 16 * _view.scale, _y1 = _view.y + _ay / 16 * _view.scale;
    var _x2 = _view.x + _bx / 16 * _view.scale, _y2 = _view.y + _by / 16 * _view.scale;
    if (max(_x1, _x2) < _view.left || min(_x1, _x2) > _view.right
        || max(_y1, _y2) < _view.top || min(_y1, _y2) > _view.bottom) return;
    var _dx = _x2 - _x1, _dy = _y2 - _y1, _from = 0, _to = 1;
    if (_dx != 0) {
        var _left = (_view.left - _x1) / _dx, _right = (_view.right - _x1) / _dx;
        _from = max(_from, min(_left, _right)); _to = min(_to, max(_left, _right));
    }
    if (_dy != 0) {
        var _top = (_view.top - _y1) / _dy, _bottom = (_view.bottom - _y1) / _dy;
        _from = max(_from, min(_top, _bottom)); _to = min(_to, max(_top, _bottom));
    }
    if (_from > _to) return;
    _x2 = _x1 + _dx * _to; _y2 = _y1 + _dy * _to;
    _x1 += _dx * _from; _y1 += _dy * _from;
    draw_set_color(make_color_rgb(31, 24, 42));
    draw_line_width(_x1, _y1, _x2, _y2, 3 * _z);
    draw_set_color(make_color_rgb(84, 235, 208));
    draw_line_width(_x1, _y1, _x2, _y2, 1.4 * _z);
}

function QOL_GPS_WalkDraw(_s) {
    var _w = _s.walk, _z = GUI_SCALE;
    if (!is_undefined(_w) && is_undefined(_w.search)) {
        var _view = _s.full
            ? {x: MINIMAP.x, y: MINIMAP.y, scale: MINIMAP.scale,
                left: 6 * _z, right: display_get_gui_width() - 6 * _z,
                top: 35 * _z, bottom: display_get_gui_height() - 6 * _z}
            : QOL_GPS_MinimapView();
        var _ax = MY_PLAYER.x, _ay = MY_PLAYER.y;
        for (var _i = _w.index; _i < array_length(_w.path); _i++) {
            var _point = _w.path[_i];
            QOL_GPS_WalkDrawSegment(_view, _ax, _ay, _point[0], _point[1], _z);
            _ax = _point[0]; _ay = _point[1];
        }
        var _end = _w.path[array_length(_w.path) - 1];
        var _landing = _w.phased || floor(_end[0] / 16) != _w.goalI || floor(_end[1] / 16) != _w.goalJ;
        var _gx = _view.x + (_landing ? _end[0] : _w.goalX) / 16 * _view.scale;
        var _gy = _view.y + (_landing ? _end[1] : _w.goalY) / 16 * _view.scale;
        if (point_in_rectangle(_gx, _gy, _view.left + 4 * _z, _view.top + 4 * _z,
            _view.right - 4 * _z, _view.bottom - 4 * _z)) {
            draw_set_color(c_yellow); draw_circle(_gx, _gy, 3 * _z, false);
        }
    }
    var _text = QOL_GPS_WalkStatusText(_s);
    if (_text == "") return;
    var _gw = display_get_gui_width();
    var _y = (_s.full && _s.walkStatus == "planning" ? 48 : 28) * _z;
    GUI.DrawText(_gw / 2, _y, _text, 5, c_yellow, 1, _z);
}
