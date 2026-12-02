// Update the shared small/full-map terrain surface without touching exploration.
function QOL_LiveMapQueue(_i, _j) {
    var _player = MY_PLAYER;
    if (!instance_exists(_player) || !MINIMAP.initialized) return;
    var _region = variable_global_get("__WORLD_INFORMATION_STRUCT").currentRegion;
    if (_region != _player.netRegion) return;
    var _pending = global.__QOL_LiveMap;
    if (_pending.map != MINIMAP || _pending.region != _region) {
        _pending.map = MINIMAP;
        _pending.region = _region;
        _pending.cells = undefined;
    }
    if (is_undefined(_pending.cells)) _pending.cells = {};
    variable_struct_set(_pending.cells, string(_i) + ":" + string(_j), [_i, _j]);
}

OnModLoad(function() {
    global.__QOL_LiveMap = {map: undefined, region: -1, cells: undefined};
});
OnWorldGenerationStart(function() {
    global.__QOL_LiveMap = {map: undefined, region: -1, cells: undefined};
});
OnInteractableCreate(function(_id, _i, _j) { QOL_LiveMapQueue(_i, _j); });
OnInteractableDestroy(function(_id, _i, _j) { QOL_LiveMapQueue(_i, _j); });

OnModUpdate(function() {
    var _pending = global.__QOL_LiveMap;
    var _cells = _pending.cells;
    if (is_undefined(_cells)) return;

    var _map = _pending.map;
    var _player = MY_PLAYER;
    var _region = _pending.region;
    if (!instance_exists(_player) || _map != MINIMAP || _region != _player.netRegion
        || _region != variable_global_get("__WORLD_INFORMATION_STRUCT").currentRegion) {
        _pending.cells = undefined;
        return;
    }
    if (!_map.initialized || !is_undefined(_map.renderCoroutine) || !surface_exists(_map.surfaceWorld)) return;
    var _surface = _map.surfaceWorld;
    var _width = surface_get_width(_surface);
    var _height = surface_get_height(_surface);
    var _buffer = _map.bufferWorld[_region];
    var _keys = variable_struct_get_names(_cells);
    _pending.cells = undefined;
    for (var _n = 0; _n < array_length(_keys); _n++) {
        var _cell = variable_struct_get(_cells, _keys[_n]);
        var _i = _cell[0], _j = _cell[1];
        if (_i < 0 || _i >= _width || _j < 0 || _j >= _height) continue;
        _map.render_cell(_i, _j);
        // Surface restoration reads the per-region terrain buffer, not the current pixels.
        buffer_poke(_buffer, (_j * _width + _i) * 4, buffer_u32, surface_getpixel_ext(_surface, _i, _j));
    }
});
