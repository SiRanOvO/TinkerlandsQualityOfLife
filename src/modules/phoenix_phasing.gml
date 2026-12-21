function QOL_PhaseRiding(_p) {
    if (!_p.onMount || (_p.mountID != E_MOUNTS.day_phoenix && _p.mountID != E_MOUNTS.night_phoenix)) return false;
    var _s = global.__QOL_Phase;
    return _s.setting.enabled && array_length(_s.model.conflicts) == 0 && !_s.online();
}

function QOL_PhaseWall(_i, _j) {
    var _s = global.__QOL_Phase;
    // HighWall is also the render class for non-solid vegetation such as seagrass.
    var _id = _s.getID(_i, _j);
    return _s.isWall(_id);
}

// Filter the displacement made while collides is false against wall tiles.
function QOL_PhaseBlocked(_s, _x, _y) {
    var _left = floor((_x + _s.left) / 16), _right = floor((_x + _s.right) / 16);
    var _top = floor((_y + _s.top) / 16), _bottom = floor((_y + _s.bottom) / 16);
    if (_left < 0 || _top < 0 || _right >= _s.cols || _bottom >= _s.rows) return true;
    for (var _j = _top; _j <= _bottom; _j++) {
        for (var _i = _left; _i <= _right; _i++) {
            if (QOL_PhaseWall(_i, _j)) return true;
        }
    }
    return false;
}

function QOL_PhaseIce(_tile, _fields) {
    if (!is_array(_tile)) return false;
    var _key = _tile[_fields.key];
    return _key == "xmas_ice" || _key == "xmas_ice_boss";
}

function QOL_PhaseFinish(_s) {
    var _p = _s.player;
    if (!instance_exists(_p)) return;
    if (!is_undefined(_s.originalTile)) {
        var _tile = _p.currentTileData;
        if (_tile == _s.flightTile) _p.currentTileData = _s.originalTile;
        else if (_p.onMount && _p.netRegion == _s.region && QOL_PhaseIce(_tile, _s.tileFields)) {
            // Entering a cell reloads native tile data before the next input
            // impulse is computed. Undo only that ice factor, once per step.
            var _factor = 100 / _tile[_s.tileFields.friction];
            _p.appliedHSpeed *= _factor;
            _p.appliedVSpeed *= _factor;
        }
        _s.originalTile = undefined;
    }
    var _dx = _p.phyX - _s.x, _dy = _p.phyY - _s.y;
    // A recall can dismount and relocate the player in the same update.
    if (!_p.onMount || _p.netRegion != _s.region || (_dx == 0 && _dy == 0)) return;
    var _steps = max(1, ceil(max(abs(_dx), abs(_dy))));
    var _x = _s.x, _y = _s.y;
    for (var _n = 0; _n < _steps; _n++) {
        if (_dx != 0 && !QOL_PhaseBlocked(_s, _x + _dx / _steps, _y)) _x += _dx / _steps;
        if (_dy != 0 && !QOL_PhaseBlocked(_s, _x, _y + _dy / _steps)) _y += _dy / _steps;
    }
    if (abs(_p.phyX - _x) > 0.001) { _p.phyX = _x; _p.x = round(_x); }
    if (abs(_p.phyY - _y) > 0.001) { _p.phyY = _y; _p.y = round(_y); }
    _s.x = _p.phyX;
    _s.y = _p.phyY;
}

OnModLoad(function() {
    var _model = QOL_Model(), _setting = undefined;
    for (var _i = 0; _i < array_length(_model.entries); _i++) {
        if (_model.entries[_i].id == "phoenix_phasing") { _setting = _model.entries[_i]; break; }
    }
    // Native player movement temporarily uses the foot mask, even mounted.
    // The visible rider's tall bbox would seal one-tile passages by mistake.
    var _mask = asset_get_index("sprBasePlayerCollisionMask");
    var _ox = sprite_get_xoffset(_mask), _oy = sprite_get_yoffset(_mask);
    global.__QOL_Phase = {player: noone, teleportMap: false, getID: method(undefined, asset_get_index("world_get_interactable_id_ij")),
        isWall: method(undefined, asset_get_index("world_interactable_is_wall")),
        online: method(undefined, asset_get_index("net_is_connected")),
        model: _model, setting: _setting, originalTile: undefined, tileFields: variable_global_get("__STR_E_TILE_DATA"),
        left: sprite_get_bbox_left(_mask) - _ox, top: sprite_get_bbox_top(_mask) - _oy,
        right: sprite_get_bbox_right(_mask) - _ox + 1, bottom: sprite_get_bbox_bottom(_mask) - _oy + 1};
});

OnModUpdate(function() {
    var _s = global.__QOL_Phase, _p = MY_PLAYER;
    if (instance_exists(_s.player)) {
        QOL_PhaseFinish(_s);
        _s.player.collides = true;
    }
    _s.player = noone;
    if (!instance_exists(_p) || !QOL_PhaseRiding(_p)) return;
    if (!_p.collides || !MINIMAP.initialized || !surface_exists(MINIMAP.surfaceWorld)) return;
    // A waypoint closes the map one update before native placement. Leave
    // collision to the game until that placement has completed.
    var _closing = _s.teleportMap;
    _s.teleportMap = MINIMAP.teleportMode;
    if (_s.teleportMap || _closing || _p.onRecall) return;
    _s.player = _p;
    var _tile = _p.currentTileData, _fields = _s.tileFields;
    var _ice = QOL_PhaseIce(_tile, _fields);
    _s.originalTile = _tile;
    _s.flightTile = _tile;
    if (is_array(_tile) && (_tile[_fields.speed] < 100 || _ice)) {
        _s.flightTile = array_create(array_length(_tile));
        array_copy(_s.flightTile, 0, _tile, 0, array_length(_tile));
        _s.flightTile[_fields.speed] = max(100, _tile[_fields.speed]);
        if (_ice) _s.flightTile[_fields.friction] = 100;
        _p.currentTileData = _s.flightTile;
    }
    _s.region = _p.netRegion;
    _s.x = _p.phyX; _s.y = _p.phyY;
    var _r = WORLD.regions[_s.region];
    _s.cols = _r.width; _s.rows = _r.height;
    _p.collides = false;
});

OnModDraw(function() { QOL_PhaseFinish(global.__QOL_Phase); });
