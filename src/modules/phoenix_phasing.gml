// The player physics step advances phyX/phyY directly while collides is false.
// Filter that displacement against wall tiles without altering any world object.
function QOL_PhaseBlocked(_s, _x, _y) {
    var _left = floor((_x + _s.left) / 16), _right = floor((_x + _s.right) / 16);
    var _top = floor((_y + _s.top) / 16), _bottom = floor((_y + _s.bottom) / 16);
    if (_left < 0 || _top < 0 || _right >= _s.cols || _bottom >= _s.rows) return true;
    for (var _j = _top; _j <= _bottom; _j++) {
        for (var _i = _left; _i <= _right; _i++) {
            var _id = _s.getID(_i, _j);
            if (_s.isWall(_id)) return true;
            if (_id > 0 && variable_global_get("__DB_INTERACTABLE")[_id][E_INTERACTABLE_DATA.object] == _s.highWall) return true;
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
    global.__QOL_Phase = {player: noone, getID: method(undefined, asset_get_index("world_get_interactable_id_ij")),
        isWall: method(undefined, asset_get_index("world_interactable_is_wall")),
        online: method(undefined, asset_get_index("net_is_connected")), highWall: asset_get_index("objInteractableHighWall")};
});

OnModUpdate(function() {
    var _s = global.__QOL_Phase, _p = MY_PLAYER;
    if (instance_exists(_s.player)) {
        QOL_PhaseFinish(_s);
        _s.player.collides = true;
    }
    _s.player = noone;
    if (!instance_exists(_p) || !_p.onMount || !QOL_Enabled("phoenix_phasing") || _s.online()) return;
    if (_p.mountID != E_MOUNTS.day_phoenix && _p.mountID != E_MOUNTS.night_phoenix) return;
    if (!_p.collides || !MINIMAP.initialized || !surface_exists(MINIMAP.surfaceWorld)) return;
    _s.player = _p;
    _s.region = _p.netRegion;
    _s.x = _p.phyX; _s.y = _p.phyY;
    _s.left = _p.bbox_left - _p.x; _s.right = _p.bbox_right - _p.x;
    _s.top = _p.bbox_top - _p.y; _s.bottom = _p.bbox_bottom - _p.y;
    _s.cols = surface_get_width(MINIMAP.surfaceWorld); _s.rows = surface_get_height(MINIMAP.surfaceWorld);
    _p.collides = false;
});

OnModDraw(function() { QOL_PhaseFinish(global.__QOL_Phase); });
