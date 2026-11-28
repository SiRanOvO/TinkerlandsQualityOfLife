// Map Auto Explore @VERSION@
// The current native minimap keeps a display surface AND a per-region save buffer.
function QOL_MAE_State() {
    if (!variable_global_exists("__QoLMapAutoExploreState")) {
        variable_global_set("__QoLMapAutoExploreState", {
            pending: true, readyFrames: 0, nextTry: 0,
            region: -1, map: undefined, world: undefined,
            buffer: -1, surface: -1, applied: 0, errorReported: false
        });
    }
    return variable_global_get("__QoLMapAutoExploreState");
}

function QOL_MAE_Reset() {
    var _s = QOL_MAE_State();
    _s.pending = true;
    _s.readyFrames = 0;
    _s.nextTry = 0;
    _s.region = -1;
    _s.errorReported = false;
}

function QOL_MAE_Update() {
    var _s = QOL_MAE_State();
    var _player = MY_PLAYER;
    if (!instance_exists(_player)) {
        _s.pending = true;
        _s.readyFrames = 0;
        return;
    }
    if (!variable_global_exists("__MINIMAP_STRUCT")) return;
    if (!variable_global_exists("__WORLD_INFORMATION_STRUCT")) return;
    var _map = variable_global_get("__MINIMAP_STRUCT");
    var _world = variable_global_get("__WORLD_INFORMATION_STRUCT");
    if (!is_struct(_map) || !is_struct(_world)) return;
    if (!_map.initialized) {
        _s.pending = true;
        _s.readyFrames = 0;
        return;
    }
    var _region = _world.currentRegion;
    if (_player.netRegion != _region) {
        _s.pending = true;
        _s.readyFrames = 0;
        return;
    }
    if (!variable_struct_exists(_map, "bufferExplored")) return;
    var _buffers = _map.bufferExplored;
    if (!is_array(_buffers)) return;
    if (_region < 0 || _region >= array_length(_buffers)) return;
    var _buffer = _buffers[_region];
    if (!buffer_exists(_buffer)) return;
    if (!variable_struct_exists(_map, "surfaceExplored")) return;
    var _surface = _map.surfaceExplored;
    if (!surface_exists(_surface)) return;

    if (_s.region != _region || _s.map != _map || _s.world != _world
        || _s.buffer != _buffer || _s.surface != _surface) {
        _s.region = _region;
        _s.map = _map;
        _s.world = _world;
        _s.buffer = _buffer;
        _s.surface = _surface;
        _s.pending = true;
        _s.readyFrames = 0;
        _s.nextTry = 0;
        _s.errorReported = false;
    }
    if (!_s.pending) return;
    // Let the native world/region transition finish restoring its minimap first.
    _s.readyFrames += 1;
    if (_s.readyFrames < 2) return;
    var _now = get_timer() / 1000;
    if (_now < _s.nextTry) return;
    _s.nextTry = _now + 1000;

    try {
        _map.explore_all();
        // Older builds require a surface-to-buffer save; current Playtest updates both.
        if (variable_struct_exists(_map, "save_explored_area")) _map.save_explored_area(_region);
        var _size = buffer_get_size(_buffer);
        if (_size < 4) return;
        var _first = buffer_peek(_buffer, 0, buffer_u32);
        var _last = buffer_peek(_buffer, _size - 4, buffer_u32);
        if ((_first >> 24) != 0 || (_last >> 24) != 0) return;
        _s.pending = false;
        _s.applied += 1;
        _s.errorReported = false;
        show_debug_message("MapAutoExplore: revealed region " + string(_region) + " (@VERSION@)");
    } catch (_error) {
        if (!_s.errorReported) {
            show_debug_message("MapAutoExplore: retry after error " + string(_error));
            _s.errorReported = true;
        }
    }
}

OnModLoad(function() {
    QOL_MAE_Reset();
    show_debug_message("MapAutoExplore: loaded @VERSION@");
});
OnWorldGenerationStart(function() { QOL_MAE_Reset(); });
OnWorldGenerationEnd(function() { QOL_MAE_Reset(); });
OnModUpdate(function() { if (QOL_Enabled("map_auto_explore")) QOL_MAE_Update(); });
