function QOL_AP_State() {
    if (variable_global_exists("__QOL_AutoPickup")) return variable_global_get("__QOL_AutoPickup");
    ini_open("sirans_qol.ini");
    var _mode = ini_read_real("AutoPickup", "mode", 0);
    ini_close();
    if (_mode != 1 && _mode != 2) _mode = 0;
    var _s = {mode: _mode, blocked: [], extended: [], online: method(undefined, asset_get_index("net_is_connected")),
        icon: asset_get_index("sprItemBackpack"), mapIcon: asset_get_index("sprGUIIngameIconMap"),
        tipSprite: asset_get_index("sprGUIIngameContainer9SliceAltRounded"), rect: [0, 0, 0, 0], scale: 1,
        visible: false, hovered: false, held: false, previousDown: false, shielded: false, savedInput: []};
    variable_global_set("__QOL_AutoPickup", _s);
    return _s;
}

function QOL_AP_Cycle(_s) {
    _s.mode = (_s.mode + 1) mod 3;
    ini_open("sirans_qol.ini");
    ini_write_real("AutoPickup", "mode", _s.mode);
    ini_close();
}

function QOL_AP_RestoreDrops(_s) {
    // Same-frame undo: blocked triples (id, delay, ease), extended pairs (id, leash).
    var _blocked = _s.blocked, _extended = _s.extended;
    var _b = array_length(_blocked), _e = array_length(_extended);
    if (!_b && !_e) return;
    for (var _i = 0; _i < _b; _i += 3) {
        var _drop = _blocked[_i];
        if (instance_exists(_drop)) {
            _drop.pickupDelay = _blocked[_i + 1];
            _drop.followEase = _blocked[_i + 2];
        }
    }
    for (var _i = 0; _i < _e; _i += 2) {
        var _drop = _extended[_i];
        if (instance_exists(_drop)) _drop.followMaxDistance = _extended[_i + 1];
    }
    _s.blocked = [];
    _s.extended = [];
}

function QOL_AP_UpdateDrops(_s, _player) {
    if (!instance_exists(objItem)) return;
    var _mode = _s.mode, _region = _player.netRegion, _px = _player.x, _py = _player.y;
    var _left = 0, _top = 0, _right = 0, _bottom = 0, _blocked = [], _extended = [];
    if (_mode == 0) {
        var _view = view_get_camera(0);
        _left = camera_get_view_x(_view);
        _top = camera_get_view_y(_view);
        _right = _left + camera_get_view_width(_view);
        _bottom = _top + camera_get_view_height(_view);
    }
    with (objItem) {
        if (netRegion != _region) continue;
        var _delay = pickupDelay;
        if (_delay > 0) continue;
        var _allowed = false, _distance2 = 0;
        if (_mode == 0) _allowed = x >= _left && x < _right && y >= _top && y < _bottom;
        else if (_mode == 1) {
            var _dx = x - _px;
            if (abs(_dx) <= 24) {
                var _dy = y - _py;
                _distance2 = _dx * _dx + _dy * _dy;
                _allowed = _distance2 <= 24 * 24;
            }
        }
        if (!_allowed) {
            array_push(_blocked, id, _delay, followEase);
            pickupDelay = 1000;
            followEase = -1;
            if (followEntity == _player) followEntity = noone;
        } else if (followEase >= 0) {
            followEntity = _player;
            if (_mode == 0) {
                var _dx = x - _px, _dy = y - _py;
                _distance2 = _dx * _dx + _dy * _dy;
            }
            var _leash = followMaxDistance;
            if (_distance2 >= sqr(_leash)) {
                array_push(_extended, id, _leash);
                followMaxDistance = sqrt(_distance2) + 16;
            }
        }
    }
    _s.blocked = _blocked;
    _s.extended = _extended;
}

function QOL_AP_UpdateButton(_s) {
    var _input = QOL_NV_ReadInput();
    _s.visible = QOL_NV_Visible();
    _s.hovered = false;
    if (_s.visible) {
        QOL_NV_Layout(_s, display_get_gui_width(), display_get_gui_height());
        // Third position on the vertical strip, clear of both visual controls.
        _s.rect[1] += round(36 * _s.scale);
        _s.rect[3] += round(36 * _s.scale);
    }
    if (_s.visible && _input.focused) {
        _s.hovered = QOL_NV_Hit(_input, _s.rect);
        if (_s.hovered && _input.pressed && !_s.previousDown) {
            QOL_AP_Cycle(_s);
            _s.held = true;
        }
        if (_s.hovered || _s.held) QOL_NV_BlockInput(_s);
    }
    if (!_input.down || !_input.focused) _s.held = false;
    _s.previousDown = _input.down;
}

OnModUpdate(function() {
    if (!QOL_Enabled("auto_pickup")) return;
    var _s = QOL_AP_State(), _player = MY_PLAYER;
    QOL_AP_RestoreDrops(_s);
    QOL_NV_RestoreInput(_s);
    _s.visible = false;
    if (!instance_exists(_player) || _s.online()) return;
    QOL_AP_UpdateButton(_s);
    if (!variable_global_get("__PAUSE_ENTITIES")) QOL_AP_UpdateDrops(_s, _player);
});

OnModDraw(function() {
    if (variable_global_exists("__QOL_AutoPickup")) QOL_AP_RestoreDrops(variable_global_get("__QOL_AutoPickup"));
});

function QOL_AP_DrawTooltip(_s) {
    var _chinese = QOL_Language() == 1;
    if (_chinese) QOL_EnsureChineseGlyphs(QOL_Model());
    var _labels = _chinese ? ["自动拾取：扩大", "自动拾取：缩小", "自动拾取：关闭"]
        : ["Auto pickup: Expanded", "Auto pickup: Reduced", "Auto pickup: Off"];
    var _label = _labels[_s.mode], _z = _s.scale;
    var _width = QOL_TextWidth(_label, _z) + 14 * _z;
    var _x = _s.rect[0] - _width - 5 * _z, _cy = (_s.rect[1] + _s.rect[3]) / 2;
    GUI.DrawContainer(_x, _cy - 8 * _z, _width, 16 * _z, _s.tipSprite, _z, false);
    GUI.DrawText(_x + 7 * _z, _cy, _label, 4, c_white, 1, _z);
}

OnModDrawGUIEnd(function() {
    if (!QOL_Enabled("auto_pickup")) return;
    var _s = QOL_AP_State();
    QOL_NV_RestoreInput(_s);
    if (!_s.visible || !QOL_NV_Visible()) return;
    QOL_NV_DrawIcon(_s.rect, _s.icon, _s.scale, _s.mode != 2, _s.mode == 1);
    if (_s.hovered) QOL_AP_DrawTooltip(_s);
});
