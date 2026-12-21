// This library is embedded only in the Windows native package.
function QOL_GPS_NativeFunction() {
    if (variable_global_exists("__QOLNativeRoute")) return variable_global_get("__QOLNativeRoute");
    var _function = -1;
    try {
        var _local = environment_get_variable("LOCALAPPDATA");
        if (_local != "" && environment_get_variable("OS") == "Windows_NT") {
            var _directory = _local + "/SiRansQoL";
            if (!directory_exists(_directory)) directory_create(_directory);
            var _file = _directory + "/@QOL_ROUTE_CACHE_NAME@";
            if (!file_exists(_file)) {
                var _binary = buffer_base64_decode("@QOL_ROUTE_BINARY@");
                buffer_save(_binary, _file);
                buffer_delete(_binary);
            }
            if (file_exists(_file)) {
                var _binary = buffer_load(_file);
                var _digest = string_lower(buffer_sha1(_binary, 0, buffer_get_size(_binary)));
                buffer_delete(_binary);
                if (_digest == "@QOL_ROUTE_SHA1@") {
                    _function = external_define(_file, "qol_route_world", dll_cdecl, ty_string, 4, ty_string, ty_string, ty_string, ty_string);
                    var _prepare = external_define(_file, "qol_route_prepare", dll_cdecl, ty_string, 2, ty_string, ty_string);
                    var _find = external_define(_file, "qol_route_query", dll_cdecl, ty_string, 2, ty_real, ty_string);
                    var _changes = external_define(_file, "qol_route_changes", dll_cdecl, ty_string, 1, ty_string);
                    var _patch = external_define(_file, "qol_route_patch", dll_cdecl, ty_string, 2, ty_string, ty_string);
                    var _countInteractables = external_define(_file, "qol_count_interactables", dll_cdecl, ty_real, 3, ty_string, ty_real, ty_real);
                    variable_global_set("__QOLNativeIndex", {prepare: _prepare, find: _find, changes: _changes, patch: _patch, world: undefined,
                        region: -1, grid: -1, ready: false, cast: buffer_create(8, buffer_fixed, 1), countInteractables: _countInteractables});
                    show_debug_message("QoL GPS: Windows native planner loaded");
                }
            }
        }
    } catch (_error) {
        show_debug_message("QoL GPS: native planner load failed: " + string(_error));
    }
    variable_global_set("__QOLNativeRoute", _function);
    return _function;
}

function QOL_GPS_GridString(_solid, _width, _height) {
    var _mp = mp_grid_create(0, 0, _width, _height, 16, 16), _copy = ds_grid_create(_width, _height);
    // Smaller islands retain the main island's allocation. Only the active
    // rectangle is valid, and ds_grid_to_mp_grid needs matching dimensions.
    if (ds_grid_width(_solid) != _width || ds_grid_height(_solid) != _height) {
        ds_grid_set_grid_region(_copy, _solid, 0, 0, _width - 1, _height - 1, 0, 0);
        _solid = _copy;
    }
    ds_grid_to_mp_grid(_solid, _mp);
    mp_grid_to_ds_grid(_mp, _copy);
    mp_grid_destroy(_mp);
    var _data = ds_grid_write(_copy);
    ds_grid_destroy(_copy);
    return _data;
}

function QOL_GPS_NativeAddress(_index, _buffer) {
    buffer_poke(_index.cast, 0, buffer_u64, buffer_get_address(_buffer));
    return string(buffer_peek(_index.cast, 0, buffer_u64));
}

function QOL_GPS_NativeBuildIndex(_index, _region, _r, _grid, _ids, _tiles, _terrain) {
    var _begin = get_timer();
    _index.world = WORLD; _index.region = _region; _index.grid = _grid;
    var _fog = MINIMAP.bufferExplored[_region];
    _index.ids = _ids; _index.tiles = _tiles; _index.fog = _fog; _index.ready = false;
    var _bytes = _r.width * _r.height * 2;
    // Tile and interactable rows are packed at the region width. Spare
    // capacity at the end is outside the query, even on a 600x600 save.
    if (buffer_get_size(_ids) < _bytes || buffer_get_size(_tiles) < _bytes || buffer_get_size(_fog) < _bytes * 2) return;
    var _dataBindings = QOL_GPS_NativeAddress(_index, _ids) + " " + QOL_GPS_NativeAddress(_index, _tiles);
    _index.bindings = _dataBindings + " " + QOL_GPS_NativeAddress(_index, _fog);
    var _query = "0 " + string(_terrain.typeCount) + " " + _dataBindings + " " + QOL_GPS_NativeAddress(_index, _terrain.typeData);
    var _data = QOL_GPS_GridString(_grid, _r.width, _r.height);
    _index.ready = external_call(_index.prepare, _data, _query) == "ok";
    if (_index.ready) show_debug_message("QoL GPS: indexed region " + string(_region) + " in " + string(get_timer() - _begin) + " us");
}

function QOL_GPS_NativeWarm() {
    if (QOL_GPS_NativeFunction() < 0 || !variable_global_exists("__QOLNativeIndex")) return;
    var _index = variable_global_get("__QOLNativeIndex"), _region = MY_PLAYER.netRegion;
    var _grids = variable_global_get("WORLD_GRID_SOLID"), _grid = _grids[_region];
    if (_index.world == WORLD && _index.region == _region && _index.grid == _grid) return;
    var _ids = variable_global_get("WORLD_BUFFER_INTERACTABLE_ID"), _tiles = variable_global_get("WORLD_BUFFER_TILE_ID");
    QOL_GPS_NativeBuildIndex(_index, _region, WORLD.regions[_region], _grid, _ids[_region], _tiles[_region], QOL_GPS_WalkTerrain());
}

function QOL_GPS_NativeQuery(_index, _w, _query) {
    var _bindings = _index.bindings;
    _bindings += " 2 " + string(_w.anchorX) + " " + string(_w.anchorY)
        + " " + string(round(_w.player.phyX)) + " " + string(round(_w.player.phyY))
        + " " + string(64 + floor(_w.left)) + " " + string(64 + floor(_w.top))
        + " " + string(64 + ceil(_w.right)) + " " + string(64 + ceil(_w.bottom));
    if (_w.allowClosest) {
        _bindings += " 1 " + string(clamp(round(_w.goalX), _w.goalI * 16, _w.goalI * 16 + 15))
            + " " + string(clamp(round(_w.goalY), _w.goalJ * 16, _w.goalJ * 16 + 15));
    }
    return external_call(_index.find, _query, _bindings);
}

// A change elsewhere need not rebuild the island for an unobstructed short walk.
// Check the entire bounding box of flight_sweep, including its one-pixel margin.
function QOL_GPS_LiveDirectRoute(_w, _sx, _sy) {
    if (_sx == _w.goalI && _sy == _w.goalJ) return undefined;
    var _x = round(_w.player.phyX), _y = round(_w.player.phyY);
    if (floor(_x / 16) != _sx || floor(_y / 16) != _sy) return undefined;
    var _tx = _w.goalI * 16 + 8, _ty = _w.goalJ * 16 + 8;
    var _l = floor((min(_x, _tx) + min(0, floor(_w.left)) - 1) / 16);
    var _t = floor((min(_y, _ty) + min(0, floor(_w.top)) - 1) / 16);
    var _r = floor((max(_x, _tx) + max(0, ceil(_w.right)) + 1) / 16);
    var _b = floor((max(_y, _ty) + max(0, ceil(_w.bottom)) + 1) / 16);
    var _width = _w.width;
    if (_l < 0 || _t < 0 || _r >= _width || _b >= _w.height || (_r - _l + 1) * (_b - _t + 1) > 32) return undefined;

    var _solid = _w.solid, _ids = _w.ids, _fog = _w.fog;
    for (var _j = _t; _j <= _b; _j++) {
        for (var _i = _l; _i <= _r; _i++) {
            var _cell = _j * _width + _i;
            if (ds_grid_get(_solid, _i, _j) != 0 || buffer_peek(_ids, _cell * 2, buffer_u16) != 65535
                || buffer_peek(_fog, _cell * 4 + 3, buffer_u8) != 0) return undefined;
        }
    }
    return {line: [[_x, _y], [_tx, _ty]]};
}

function QOL_GPS_NativeRefresh(_index, _w) {
    var _raw = external_call(_index.changes, _index.bindings);
    if (_raw == "") return false;
    var _changes = json_parse(_raw), _edits = "", _width = _w.width, _sizes = _w.terrain.sizes;
    for (var _n = 0; _n < array_length(_changes); _n++) {
        var _change = _changes[_n];
        var _old = _change[1] < array_length(_sizes) ? _sizes[_change[1]] : [1,1];
        var _new = _change[2] < array_length(_sizes) ? _sizes[_change[2]] : [1,1];
        var _left = _change[0] mod _width, _top = _change[0] div _width;
        var _right = min(_width, _left + max(1, _old[0], _new[0]));
        var _bottom = min(_w.height, _top + max(1, _old[1], _new[1]));
        for (var _j = _top; _j < _bottom; _j++) for (var _i = _left; _i < _right; _i++) {
            var _cell = _j * _width + _i;
            var _type = _w.terrain.types[buffer_peek(_w.ids, _cell * 2, buffer_u16)];
            var _state = _type == 2 ? 2 : (ds_grid_get(_w.solid, _i, _j) == 0 ? 1 : 0);
            _edits += " " + string(_cell * 8 + (_type == 1 ? 4 : 0) + _state);
        }
    }
    return external_call(_index.patch, _index.bindings, _edits) == "ok";
}

function QOL_GPS_NativeIndexed(_w, _sx, _sy) {
    var _index = variable_global_get("__QOLNativeIndex");
    if (array_length(_w.blockedEdges) > 0 || is_undefined(_index)) return undefined;
    if (_w.phased && (_w.anchorX + _w.left < 0 || _w.anchorX + _w.right >= 16
        || _w.anchorY + _w.top < 0 || _w.anchorY + _w.bottom >= 16)) return undefined;
    if (_index.world != _w.world || _index.region != _w.region || _index.grid != _w.solid) QOL_GPS_NativeWarm();
    if (!_index.ready) return undefined;
    var _tiles = variable_global_get("WORLD_BUFFER_TILE_ID")[_w.region];
    var _raw = "dirty";
    var _query = ((_w.phased ? 1048576 : 0) + _sy * _w.width + _sx) * 1048576 + _w.goalJ * _w.width + _w.goalI;
    if (_index.ids == _w.ids && _index.tiles == _tiles && _index.fog == _w.fog) {
        _raw = QOL_GPS_NativeQuery(_index, _w, _query);
        if (_raw == "dirty" && !_w.phased) {
            var _direct = QOL_GPS_LiveDirectRoute(_w, _sx, _sy);
            if (!is_undefined(_direct)) return _direct;
        }
        if (_raw == "dirty" && QOL_GPS_NativeRefresh(_index, _w)) _raw = QOL_GPS_NativeQuery(_index, _w, _query);
    }
    if (_raw == "dirty") {
        QOL_GPS_NativeBuildIndex(_index, _w.region, WORLD.regions[_w.region], _w.solid, _w.ids, _tiles, _w.terrain);
        if (!_index.ready) return undefined;
        _raw = QOL_GPS_NativeQuery(_index, _w, _query);
    }
    if (_raw == "" || _raw == "dirty") return undefined;
    return json_parse(_raw);
}

function QOL_GPS_NativeFog(_w) {
    var _fog = "", _mae = QOL_MAE_State();
    if (_w.allowClosest || _mae.pending || _mae.region != _w.region || _mae.buffer != _w.fog || _mae.world != WORLD) {
        var _size = _w.width * _w.height, _alpha = buffer_create(_size, buffer_fixed, 1);
        buffer_copy_stride(_w.fog, 3, 1, 4, _size, _alpha, 0, 1);
        _fog = buffer_base64_encode(_alpha, 0, _size);
        buffer_delete(_alpha);
    }
    return _fog;
}

function QOL_GPS_NativeGridCall(_library, _data, _fog, _query, _map) {
    try {
        var _raw = external_call(_library, _data, _fog, _query, _map);
        if (_raw == "") return undefined;
        return json_parse(_raw);
    } catch (_error) {
        variable_global_set("__QOLNativeRoute", -1);
        show_debug_message("QoL GPS: native planner call failed: " + string(_error));
        return undefined;
    }
}

function QOL_GPS_NativePlan(_w, _sx, _sy) {
    var _fast = QOL_GPS_NativeIndexed(_w, _sx, _sy);
    if (!is_undefined(_fast)) {
        if (is_struct(_fast) || !_w.allowClosest || array_length(_fast)) return _fast;
    }
    var _library = QOL_GPS_NativeFunction();
    if (_library < 0) return undefined;
    var _width = _w.width, _height = _w.height, _size = _width * _height * 2;
    if (buffer_get_size(_w.ids) < _size) return undefined;
    var _fog = QOL_GPS_NativeFog(_w);
    var _query = string(_width) + " " + string(_height) + " " + (_w.phased ? "1 " : "0 ");
    if (_w.phased) {
        _query += string(8 + floor((_w.anchorX + _w.left) / 16)) + " " + string(8 + floor((_w.anchorY + _w.top) / 16))
            + " " + string(8 + floor((_w.anchorX + _w.right) / 16)) + " " + string(8 + floor((_w.anchorY + _w.bottom) / 16)) + " ";
    }
    var _edges = _w.blockedEdges, _count = array_length(_edges);
    _query += string(_sx) + " " + string(_sy) + " " + string(_w.goalI) + " " + string(_w.goalJ) + " " + string(_count);
    for (var _i = 0; _i < _count; _i++) {
        var _edge = _edges[_i];
        _query += " " + string(_edge[0]) + " " + string(_edge[1]);
    }
    if (_w.allowClosest) _query += " 1";
    var _data = _w.phased ? "" : QOL_GPS_GridString(_w.solid, _width, _height);
    var _map = buffer_base64_encode(_w.ids, 0, _size) + ":" + _w.terrain.encoded;
    var _path = QOL_GPS_NativeGridCall(_library, _data, _fog, _query, _map);
    if (_w.phased && !is_undefined(_path)) {
        for (var _i = 0; _i < array_length(_path); _i++) {
            var _point = _path[_i];
            _path[_i] = [_point[0] + _w.anchorX - 8, _point[1] + _w.anchorY - 8];
        }
    }
    return is_undefined(_path) ? undefined : QOL_GPS_WalkRefine(_w, _path);
}
