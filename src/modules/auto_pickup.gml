function QOL_AP_State() {
    if (variable_global_exists("__QOL_AutoPickup")) return variable_global_get("__QOL_AutoPickup");
    ini_open("sirans_qol.ini");
    var _mode = ini_read_real("AutoPickup", "mode", 0);
    ini_close();
    if (_mode != 1 && _mode != 2) _mode = 0;
    var _s = {mode: _mode, blocked: [], extended: [], online: method(undefined, asset_get_index("net_is_connected")),
        icon: asset_get_index("sprItemBackpack"), mapIcon: asset_get_index("sprGUIIngameIconMap"),
        tipSprite: asset_get_index("sprGUIIngameContainer9SliceAltRounded"), rect: [0, 0, 0, 0], scale: 1,
        layoutWidth: -1, layoutHeight: -1,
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
    var _expanded = _s.mode == 0, _reduced = _s.mode == 1;
    var _region = _player.netRegion, _px = _player.x, _py = _player.y;
    var _left = _px - 24, _right = _px + 24, _top = 0, _bottom = 0, _blocked = [], _extended = [];
    if (_expanded) {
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
        var _allowed, _distance;
        if (_expanded) {
            _allowed = x >= _left && x < _right && y >= _top && y < _bottom;
        } else if (_reduced && x >= _left && x <= _right) {
            _distance = point_distance(x, y, _px, _py);
            _allowed = _distance <= 24;
        } else _allowed = false;

        if (!_allowed) {
            array_push(_blocked, id, _delay, followEase);
            pickupDelay = 1000;
            followEase = -1;
            if (followEntity == _player) followEntity = noone;
        } else if (followEase >= 0) {
            followEntity = _player;
            if (_expanded) _distance = point_distance(x, y, _px, _py);
            var _leash = followMaxDistance;
            if (_distance >= abs(_leash)) {
                array_push(_extended, id, _leash);
                followMaxDistance = _distance + 16;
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
    if (_s.visible && QOL_NV_Layout(_s, display_get_gui_width(), display_get_gui_height())) {
        // Third position on the vertical strip, clear of both visual controls.
        _s.rect[1] += round(36 * _s.scale);
        _s.rect[3] += round(36 * _s.scale);
        _s.buttonDraw = QOL_NV_IconLayout(_s.rect, _s.icon, _s.scale);
        _s.split = undefined;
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

function QOL_AP_SplitRows(_d) {
    var _icon = _d.sprite, _z = _d.scale;
    var _left = _d.x - sprite_get_xoffset(_icon) * _z;
    var _top = _d.y - sprite_get_yoffset(_icon) * _z;
    var _w = sprite_get_width(_icon), _h = sprite_get_height(_icon);
    var _rows = [];
    // Keep the original source strips and draw order. Resampling an intermediate
    // surface changes edge pixels at fractional GUI scales.
    for (var _layer = 0; _layer < 2; _layer++) {
        var _offset = _layer ? 0 : _d.offset;
        var _colour = _layer ? c_white : _d.shadow;
        var _bright = _layer ? 1 : 0.7, _dim = _layer ? 0.55 : 0.4;
        var _x = _left + _offset;
        for (var _row = 0; _row < _h; _row++) {
            var _cut = round(_w * (1 - (_row + 0.5) / _h));
            var _y = _top + _offset + _row * _z;
            if (_cut > 0) array_push(_rows, [0, _row, _cut, _x, _y, _colour, _bright]);
            if (_cut < _w) array_push(_rows, [_cut, _row, _w - _cut, _x + _cut * _z, _y, _colour, _dim]);
        }
    }
    return _rows;
}

function QOL_AP_DrawButton(_s) {
    var _d = _s.buttonDraw;
    if (_s.mode == 1) {
        if (is_undefined(_s.split)) _s.split = QOL_AP_SplitRows(_d);
        var _rows = _s.split, _count = array_length(_rows), _icon = _d.sprite, _z = _d.scale;
        for (var _i = 0; _i < _count; _i++) {
            var _r = _rows[_i];
            draw_sprite_part_ext(_icon, 0, _r[0], _r[1], _r[2], 1, _r[3], _r[4], _z, _z, _r[5], _r[6]);
        }
    } else QOL_NV_DrawIcon(_d, _s.mode != 2);
    if (_s.hovered) QOL_AP_DrawTooltip(_s);
}
