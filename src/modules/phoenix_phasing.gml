function QOL_PhaseRiding(_p) {
    if (!_p.onMount || (_p.mountID != E_MOUNTS.day_phoenix && _p.mountID != E_MOUNTS.night_phoenix)) return false;
    var _s = global.__QOL_Phase;
    return _s.setting.enabled && array_length(_s.model.conflicts) == 0 && !_s.online();
}

function QOL_PhaseWall(_i, _j) {
    var _s = global.__QOL_Phase;
    var _id = _s.getID(_i, _j);
    return _s.isWall(_id) || (_id > 0 && variable_global_get("__DB_INTERACTABLE")[_id][E_INTERACTABLE_DATA.object] == _s.highWall);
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

function QOL_PhaseFinish(_s) {
    var _p = _s.player;
    if (!instance_exists(_p)) return;
    var _dx = _p.phyX - _s.x, _dy = _p.phyY - _s.y;
    if (_p.netRegion != _s.region || (_dx == 0 && _dy == 0)) return;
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
    global.__QOL_Phase = {player: noone, getID: method(undefined, asset_get_index("world_get_interactable_id_ij")),
        isWall: method(undefined, asset_get_index("world_interactable_is_wall")),
        online: method(undefined, asset_get_index("net_is_connected")), highWall: asset_get_index("objInteractableHighWall"),
        model: _model, setting: _setting,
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
    _s.player = _p;
    _s.region = _p.netRegion;
    _s.x = _p.phyX; _s.y = _p.phyY;
    _s.cols = surface_get_width(MINIMAP.surfaceWorld); _s.rows = surface_get_height(MINIMAP.surfaceWorld);
    _p.collides = false;
});

OnModDraw(function() { QOL_PhaseFinish(global.__QOL_Phase); });
