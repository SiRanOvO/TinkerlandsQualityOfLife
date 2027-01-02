function QOL_GPS_Layout(_s) {
    var _z = GUI_SCALE;
    var _controls = [], _x = 8 * _z, _y = 38 * _z, _w = 140 * _z;
    if (_s.full) {
        for (var _i = 0; _i < 2; _i++) array_push(_controls,
            QOL_Control("filter", _i, _x + 8 * _z, _y + (25 + 17 * _i) * _z, _w - 16 * _z, 16 * _z));
        for (var _i = 0; _i < 6; _i++) array_push(_controls,
            QOL_Control("kind", _i, _x + (8 + 21 * _i) * _z, _y + 62 * _z, 19 * _z, 19 * _z));
    }
    return {z: _z, x: _x, y: _y, w: _w, h: 88 * _z, open: _s.full, controls: _controls, popup: undefined};
}

function QOL_GPS_SameTarget(_a, _b) {
    if (is_undefined(_a) || is_undefined(_b) || _a.category != _b.category) return false;
    if (_a.category == 3) return _a.uid == _b.uid;
    if (_a.category == 4) return _a.key == _b.key;
    return _a.inst == _b.inst;
}

function QOL_GPS_MarkerPopup(_s, _l, _input, _overPanel) {
    var _selected = _s.selected;
    if (!_s.full || _s.storageError || _s.kind >= 0 || is_undefined(_selected) || _selected.category < 3
        || (!is_undefined(_s.drag) && _s.drag.moved)) return false;
    var _t = undefined;
    for (var _i = 0; _i < array_length(_s.targets); _i++) {
        if (QOL_GPS_SameTarget(_selected, _s.targets[_i])) { _t = _s.targets[_i]; break; }
    }
    if (is_undefined(_t)) return false;
    var _z = _l.z, _gw = display_get_gui_width(), _gh = display_get_gui_height();
    var _sx = MINIMAP.x + _t.x / 16 * MINIMAP.scale, _sy = MINIMAP.y + _t.y / 16 * MINIMAP.scale;
    if (_sx < 6 * _z || _sx > _gw - 6 * _z || _sy < 35 * _z || _sy > _gh - 6 * _z) return false;
    var _near = !_overPanel && point_distance(_input.x, _input.y, _sx, _sy) <= 9 * _z;
    var _delete = QOL_GPS_OrdinaryMarker(_t), _w = 104 * _z, _h = (_delete ? 40 : 23) * _z;
    var _x = clamp(_sx - _w / 2, 4 * _z, _gw - _w - 4 * _z);
    var _y = _sy + 8 * _z;
    if (_y + _h > _gh - 4 * _z) _y = _sy - _h - 8 * _z;
    if (_x < _l.x + _l.w && _y < _l.y + _l.h && _y + _h > _l.y) _x = _l.x + _l.w + 2 * _z;
    var _over = point_in_rectangle(_input.x, _input.y, _x, _y, _x + _w, _y + _h);
    var _bridge = point_in_rectangle(_input.x, _input.y,
        min(_x, _sx - 8 * _z), min(_sy, _y + _h), max(_x + _w, _sx + 8 * _z), max(_sy, _y));
    if (!_near && !(_s.markerHover && (_over || _bridge))) return false;
    _l.popup = {x: _x, y: _y, w: _w, h: _h};
    array_push(_l.controls, QOL_Control("rename", 0, _x + 5 * _z, _y + 3 * _z, _w - 10 * _z, 17 * _z));
    if (_delete) array_push(_l.controls, QOL_Control("delete", 0, _x + 5 * _z, _y + 20 * _z, _w - 10 * _z, 17 * _z));
    return true;
}

function QOL_GPS_MapPoint(_x, _y) {
    var _tx = (_x - MINIMAP.x) / MINIMAP.scale;
    var _ty = (_y - MINIMAP.y) / MINIMAP.scale;
    var _r = WORLD.regions[MY_PLAYER.netRegion];
    if (_y < 35 * GUI_SCALE || _tx < 0 || _ty < 0 || _tx >= _r.width || _ty >= _r.height) return undefined;
    return [floor(_tx) * 16 + 8, floor(_ty) * 16 + 8];
}

function QOL_GPS_HitTarget(_s, _x, _y) {
    var _targets = _s.targets, _mx = MINIMAP.x, _my = MINIMAP.y, _scale = MINIMAP.scale / 16;
    var _best = undefined, _distance = 9 * GUI_SCALE, _left = _x - _distance, _right = _x + _distance;
    for (var _i = array_length(_targets) - 1; _i >= 0; _i--) {
        var _t = _targets[_i], _sx = _mx + _t.x * _scale;
        if (_sx < _left || _sx > _right) continue;
        var _sy = _my + _t.y * _scale;
        var _d = point_distance(_x, _y, _sx, _sy);
        if (_d < _distance) { _best = _t; _distance = _d; }
    }
    return _best;
}

function QOL_GPS_DeleteSelected(_s) {
    if (!QOL_GPS_OrdinaryMarker(_s.selected) || _s.storageError) return;
    if (QOL_GPS_IsDeathPin(_s.selected)) {
        variable_struct_remove(_s.deathPins, _s.path);
        _s.markerRevision++;
        QOL_GPS_Select(_s, undefined);
        return;
    }
    if (_s.selected.category == 4) {
        var _edit = QOL_GPS_NativeEdit(_s, _s.selected.key, true);
        _edit.hidden = true;
        QOL_GPS_SavePins(_s);
        _s.selected = undefined;
        return;
    }
    for (var _i = 0; _i < array_length(_s.pins); _i++) {
        if (_s.pins[_i].uid != _s.selected.uid) continue;
        array_delete(_s.pins, _i, 1);
        QOL_GPS_SavePins(_s);
        _s.selected = undefined;
        return;
    }
}

function QOL_GPS_Activate(_s, _c) {
    switch (_c.kind) {
        case "filter":
            _s.filters[_c.index] = !_s.filters[_c.index];
            QOL_GPS_SavePreferences(_s);
            break;
        case "kind":
            if (!_s.storageError) _s.kind = _s.kind == _c.index ? -1 : _c.index;
            break;
        case "delete": QOL_GPS_DeleteSelected(_s); break;
        case "rename":
            _s.renamePending = !_s.storageError && !is_undefined(_s.selected) && _s.selected.category >= 3;
            break;
    }
}

function QOL_GPS_Input(_s) {
    var _input = QOL_NV_ReadInput();
    _s.input = _input;
    _s.hover = -1;
    // The collapsed HUD has no GPS controls. Keep release handling on the
    // regular path if the map closed during a drag, rename or right click.
    if (!_s.full && !_s.held && !_s.walkRightHeld && !_s.renamePending && is_undefined(_s.drag)) {
        if (!variable_struct_exists(_s, "layout") || _s.layout.open || _s.layout.z != GUI_SCALE)
            _s.layout = QOL_GPS_Layout(_s);
        _s.previousDown = _input.down;
        _s.markerHover = false;
        _s.blankPress = undefined;
        return;
    }
    _s.layout = QOL_GPS_Layout(_s);
    var _l = _s.layout;
    if (instance_exists(asset_get_index("objGUITextInput")) || MINIMAP.teleportMode) {
        _s.drag = undefined; _s.held = false; _s.walkRightHeld = false; _s.renamePending = false; _s.previousDown = _input.down;
        _s.markerHover = false; _s.blankPress = undefined;
        return;
    }
    if (!_s.visible || !_input.focused) {
        if (_s.held || _s.walkRightHeld) QOL_NV_BlockInput(_s);
        _s.drag = undefined;
        _s.renamePending = false;
        _s.held = false;
        _s.walkRightHeld = false;
        _s.markerHover = false; _s.blankPress = undefined;
        _s.previousDown = _input.down;
        return;
    }
    if (_s.renamePending) {
        var _busy = _input.pressed || _input.down || mouse_check_button_released(mb_left)
            || QOL_NV_Cached("__K_MENU_LEFT_CLICK_RELEASED");
        _s.previousDown = _input.down;
        if (_busy) {
            QOL_NV_BlockInput(_s);
        } else {
            // Native dialogs must receive real pointer coordinates after the
            // captured gesture has finished, including its release frame.
            _s.renamePending = false;
            _s.held = false;
            QOL_NV_RestoreInput(_s);
            QOL_GPS_RenameSelected(_s);
        }
        return;
    }
    var _overPanel = _l.open && point_in_rectangle(_input.x, _input.y, _l.x, _l.y, _l.x + _l.w, _l.y + _l.h);
    _s.markerHover = QOL_GPS_MarkerPopup(_s, _l, _input, _overPanel);
    var _popup = _l.popup;
    var _overPopup = !is_undefined(_popup) && point_in_rectangle(_input.x, _input.y, _popup.x, _popup.y, _popup.x + _popup.w, _popup.y + _popup.h);
    for (var _i = 0; _i < array_length(_l.controls); _i++) {
        if (QOL_Hit(_l.controls[_i], _input.x, _input.y)) { _s.hover = _i; break; }
    }
    var _rightPressed = mouse_check_button_pressed(mb_right) || QOL_NV_Cached("__K_MENU_RIGHT_CLICK_PRESSED");
    var _rightDown = mouse_check_button(mb_right) || QOL_NV_Cached("__K_MENU_RIGHT_CLICK");
    var _capture = _s.held || _s.walkRightHeld || _overPanel || _overPopup || _s.hover >= 0;
    if (_rightPressed && !_s.walkRightHeld && _s.full && !_overPanel && !_overPopup) {
        var _point = QOL_GPS_MapPoint(_input.x, _input.y);
        if (!is_undefined(_point)) {
            var _target = QOL_GPS_HitTarget(_s, _input.x, _input.y);
            _s.kind = -1; _s.drag = undefined;
            _s.blankPress = undefined;
            if (is_undefined(_target)) {
                _s.selected = undefined; _s.status = "";
                QOL_GPS_WalkStart(_s, _point[0], _point[1], "", true, true);
            } else {
                QOL_GPS_Select(_s, _target);
                QOL_GPS_WalkStart(_s, _target.x, _target.y, "", true, true);
            }
            _s.walkRightHeld = true;
        }
    } else if (_input.pressed && !_s.previousDown && !_s.walkRightHeld) {
        if (_s.hover >= 0) {
            QOL_GPS_Activate(_s, _l.controls[_s.hover]);
            _s.held = true;
        } else if (_s.full && !_overPanel && !_overPopup) {
            var _t = QOL_GPS_HitTarget(_s, _input.x, _input.y);
            var _point = QOL_GPS_MapPoint(_input.x, _input.y);
            if (_s.kind >= 0 && !is_undefined(_point)) {
                var _pin = QOL_GPS_AddPin(_s, _s.kind, _point[0], _point[1]);
                _s.targets = QOL_GPS_Targets(_s);
                if (!is_undefined(_pin)) {
                    QOL_GPS_Select(_s, {inst: noone, category: 3, uid: _pin.uid, kind: _pin.kind, name: _pin.name,
                        region: _pin.region, x: _pin.x, y: _pin.y, sprite: QOL_GPS_PinSprite(_pin.kind), label: QOL_GPS_PinName(_pin.kind)});
                }
                _s.kind = -1;
                _s.held = true;
            } else if (!is_undefined(_t)) {
                QOL_GPS_Select(_s, _t);
                if (QOL_GPS_OrdinaryMarker(_t) && !QOL_GPS_IsDeathPin(_t) && !_s.storageError) {
                    _s.drag = {x: _input.x, y: _input.y, moved: false};
                }
                _s.held = true;
            } else if (!is_undefined(_point)) {
                _s.blankPress = [_input.x, _input.y];
            }
        }
    }
    if (!is_undefined(_s.blankPress)) {
        var _origin = _s.blankPress;
        if (!_s.full || point_distance(_input.x, _input.y, _origin[0], _origin[1]) > 4 * _l.z) _s.blankPress = undefined;
        else if (!_input.down) {
            if (!_overPanel && !_overPopup) QOL_GPS_Select(_s, undefined);
            _s.blankPress = undefined;
        }
    }
    if (!is_undefined(_s.drag)) {
        var _drag = _s.drag;
        if (point_distance(_drag.x, _drag.y, _input.x, _input.y) > 4 * _l.z) _drag.moved = true;
        if (!_input.down) {
            var _point = _overPanel || _overPopup ? undefined : QOL_GPS_MapPoint(_input.x, _input.y);
            if (_s.full && _drag.moved && !is_undefined(_point)) {
                var _target = _s.selected;
                if (_target.category == 4) {
                    var _edit = QOL_GPS_NativeEdit(_s, _target.key, true);
                    _edit.x = _point[0]; _edit.y = _point[1];
                } else {
                    for (var _i = 0; _i < array_length(_s.pins); _i++) {
                        var _p = _s.pins[_i];
                        if (_p.uid != _target.uid) continue;
                        _p.x = _point[0]; _p.y = _point[1];
                        break;
                    }
                }
                _target.x = _point[0]; _target.y = _point[1];
                QOL_GPS_SavePins(_s);
            }
            _s.drag = undefined;
        }
    }
    // Retain capture through the release frame of a map interaction.
    if (_capture || _s.held || _s.walkRightHeld) QOL_NV_BlockInput(_s);
    if (!_input.down) _s.held = false;
    if (!_rightPressed && !_rightDown) _s.walkRightHeld = false;
    _s.previousDown = _input.down;
}
