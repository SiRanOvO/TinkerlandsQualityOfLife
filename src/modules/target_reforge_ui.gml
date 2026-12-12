function QOL_AR_Number(_value) {
    var _rounded = round(_value);
    if (_value == _rounded) return string(_rounded);
    return string_format(_value, 0, 2);
}

function QOL_AR_Details(_row, _locale = undefined) {
    if (is_undefined(_locale)) _locale = QOL_Language();
    var _ui = QOL_AR_Strings(_locale);
    var _labels = _ui.stats;
    var _text = "";
    var _count = 0;
    for (var _i = 0; _i < 8; _i++) {
        var _v = _row.stats[_i];
        if (_v != 0) {
            if (_count == 3) _text += "\n";
            else if (_count > 0) _text += "  ";
            _text += _labels[_i];
            if (_i < 5) _text += " x" + QOL_AR_Number((_i == 3) ? 1 - _v : 1 + _v);
            else _text += " +" + QOL_AR_Number(_v);
            _count += 1;
        }
    }
    return _text;
}

function QOL_AR_Hit(_rect, _mx, _my) {
    return _mx >= _rect[0] && _mx <= _rect[2] && _my >= _rect[1] && _my <= _rect[3];
}

// Layout is shared by hit testing and drawing, including after dragging/resizing.
function QOL_AR_Layout(_s, _ctx, _gw, _gh) {
    var _scale = clamp(_gh / 900, 0.8, 2.4);
    var _w = min(362 * _scale, _gw - 20);
    var _options = [];
    if (_ctx.valid) _options = QOL_AR_Options(_s.catalog, _ctx.kind, _ctx.mana);
    if (array_length(_options) > 0 && !QOL_AR_HasTarget(_options, _s.target) && !_s.running) _s.target = _options[0].id;
    var _h = (_s.collapsed ? 50 : 248 + 58 * max(1, array_length(_options))) * _scale;
    if (!_s.positioned) {
        _s.panelX = _gw - _w - 16 * _scale;
        _s.panelY = (_gh - _h) / 2;
        _s.positioned = true;
    }
    _s.panelX = clamp(_s.panelX, 8, max(8, _gw - _w - 8));
    _s.panelY = clamp(_s.panelY, 8, max(8, _gh - _h - 8));
    var _x = _s.panelX;
    var _y = _s.panelY;
    _s.panel = [_x, _y, _x + _w, _y + _h];
    var _rows = [];
    var _top = _y + 74 * _scale;
    for (var _i = 0; _i < array_length(_options); _i++) {
        array_push(_rows, [_x + 11 * _scale, _top, _x + _w - 11 * _scale, _top + 53 * _scale]);
        _top += 58 * _scale;
    }
    if (array_length(_options) == 0) _top += 58 * _scale;
    var _half = (_w - 29 * _scale) / 2;
    return {x: _x, y: _y, w: _w, h: _h, scale: _scale, options: _options, rows: _rows,
        header: [_x, _y, _x + _w - 52 * _scale, _y + 42 * _scale],
        collapse: [_x + _w - 47 * _scale, _y + 12 * _scale, _x + _w - 21 * _scale, _y + 38 * _scale],
        coins: [_x + 11 * _scale, _top, _x + 11 * _scale + _half, _top + 29 * _scale],
        tokens: [_x + 18 * _scale + _half, _top, _x + _w - 11 * _scale, _top + 29 * _scale],
        start: [_x + 11 * _scale, _top + 38 * _scale, _x + _w - 11 * _scale, _top + 73 * _scale],
        statusY: _top + 81 * _scale};
}

function QOL_AR_CachedInput(_key) {
    if (!variable_global_exists(_key)) return false;
    return variable_global_get(_key) == true;
}

function QOL_AR_ReadInput() {
    // Evaluate native calls separately: the mod VM miscompiles nested call arguments.
    var _mx = device_mouse_x_to_gui(0);
    var _my = device_mouse_y_to_gui(0);
    var _lp = mouse_check_button_pressed(mb_left);
    var _ld = mouse_check_button(mb_left);
    var _rp = mouse_check_button_pressed(mb_right);
    var _cachedLP = QOL_AR_CachedInput("__K_MENU_LEFT_CLICK_PRESSED");
    var _cachedLD = QOL_AR_CachedInput("__K_MENU_LEFT_CLICK");
    var _cachedRP = QOL_AR_CachedInput("__K_MENU_RIGHT_CLICK_PRESSED");
    var _escape = keyboard_check_pressed(vk_escape);
    var _f6 = keyboard_check_pressed(vk_f6);
    var _focus = window_has_focus();
    return {x: _mx, y: _my, leftPressed: _lp || _cachedLP, leftDown: _ld || _cachedLD,
        rightPressed: _rp || _cachedRP, cancel: _escape || _f6, focused: _focus};
}

function QOL_AR_InputKeys() {
    return ["__MOUSE_WINDOW_X__", "__MOUSE_WINDOW_Y__", "__K_MENU_LEFT_CLICK",
        "__K_MENU_LEFT_CLICK_PRESSED", "__K_MENU_LEFT_CLICK_RELEASED",
        "__K_MENU_RIGHT_CLICK", "__K_MENU_RIGHT_CLICK_PRESSED", "__K_MENU_RIGHT_CLICK_RELEASED"];
}

function QOL_AR_BlockNativeUI(_s) {
    if (_s.shielded) return;
    var _keys = QOL_AR_InputKeys();
    _s.savedInput = [];
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _key = _keys[_i];
        var _exists = variable_global_exists(_key);
        var _value = undefined;
        if (_exists) _value = variable_global_get(_key);
        array_push(_s.savedInput, {exists: _exists, value: _value});
        if (_exists) variable_global_set(_key, _i < 2 ? -100000 : false);
    }
    _s.shielded = true;
}

function QOL_AR_RestoreNativeUI(_s) {
    if (!_s.shielded) return;
    var _keys = QOL_AR_InputKeys();
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _saved = _s.savedInput[_i];
        if (_saved.exists) variable_global_set(_keys[_i], _saved.value);
    }
    _s.shielded = false;
}

// Run once before native Draw GUI events. Drawing itself never changes state.
function QOL_AR_Frame(_s, _ctx, _input, _now, _gw, _gh) {
    _s.pointerX = _input.x;
    _s.pointerY = _input.y;
    var _layout = QOL_AR_Layout(_s, _ctx, _gw, _gh);
    var _inside = QOL_AR_Hit(_s.panel, _input.x, _input.y);
    if (!_input.focused || _input.cancel) {
        _s.dragging = false;
        if (_s.running) QOL_AR_Stop(_s, "cancelled", "cancelled");
        return _inside;
    }
    if (_s.dragging) {
        if (_input.leftDown) {
            _s.panelX = _input.x - _s.dragOffsetX;
            _s.panelY = _input.y - _s.dragOffsetY;
            QOL_AR_Layout(_s, _ctx, _gw, _gh);
        } else _s.dragging = false;
        return true;
    }
    if (_input.leftPressed) {
        if (QOL_AR_Hit(_layout.header, _input.x, _input.y)) {
            _s.dragging = true;
            _s.dragOffsetX = _input.x - _layout.x;
            _s.dragOffsetY = _input.y - _layout.y;
            if (_s.running) QOL_AR_Stop(_s, "cancelled", "dragging");
            return true;
        }
        if (_inside) {
            if (QOL_AR_Hit(_layout.collapse, _input.x, _input.y) && !_s.running) {
                _s.collapsed = !_s.collapsed;
            } else if (!_s.collapsed) {
                if (QOL_AR_Hit(_layout.start, _input.x, _input.y)) {
                    if (_s.running) QOL_AR_Stop(_s, "cancelled", "manual");
                    else QOL_AR_Start(_s, _ctx, _now);
                } else if (!_s.running) {
                    for (var _i = 0; _i < array_length(_layout.rows); _i++) {
                        if (QOL_AR_Hit(_layout.rows[_i], _input.x, _input.y)) _s.target = _layout.options[_i].id;
                    }
                    if (QOL_AR_Hit(_layout.coins, _input.x, _input.y)) _s.payment = 0;
                    if (QOL_AR_Hit(_layout.tokens, _input.x, _input.y)) _s.payment = 1;
                }
            }
        } else if (_s.running) QOL_AR_Stop(_s, "cancelled", "manual");
    }
    if (_input.rightPressed && _s.running) QOL_AR_Stop(_s, "cancelled", "manual");
    // Start executes its first attempt on the same click, then keeps the normal cadence.
    try {
        QOL_AR_Tick(_s, _ctx, _now);
    } catch (_error) {
        QOL_AR_Stop(_s, "error", "error");
        show_debug_message("TargetReforge: error " + string(_error));
    }
    return _inside;
}

function QOL_AR_Button(_s, _rect, _selected, _enabled, _scale) {
    var _hover = QOL_AR_Hit(_rect, _s.pointerX, _s.pointerY);
    draw_set_alpha(1);
    draw_set_color(c_white);
    var _sprite = _selected ? _s.skin.selected : (_hover && _enabled ? _s.skin.hover : _s.skin.row);
    var _w = _rect[2] - _rect[0];
    var _h = _rect[3] - _rect[1];
    GUI.DrawContainer(_rect[0], _rect[1], _w, _h, _sprite, _scale, false);
}

function QOL_AR_Draw(_s, _ctx) {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _layout = QOL_AR_Layout(_s, _ctx, _gw, _gh);
    var _scale = _layout.scale;
    var _textScale = _scale * 1.4;
    var _detailScale = max(1, _scale * 1.05);
    var _w = _layout.w;
    var _rowH = 58 * _scale;
    var _options = _layout.options;
    var _h = _layout.h;
    var _x = _layout.x;
    var _y = _layout.y;
    var _oldColor = draw_get_color();
    var _oldAlpha = draw_get_alpha();
    var _locale = QOL_Language();
    var _ui = QOL_AR_Strings(_locale);
    var _cream = make_color_rgb(255, 235, 202);
    var _muted = make_color_rgb(215, 182, 155);
    var _gold = make_color_rgb(255, 217, 128);
    var _green = make_color_rgb(162, 220, 145);
    _s.panel = [_x, _y, _x + _w, _y + _h];
    draw_set_alpha(1);
    draw_set_color(c_white);
    GUI.DrawContainer(_x, _y, _w, _h, _s.skin.panel, _scale * 1.5, false);
    GUI.DrawText(_x + 24 * _scale, _y + 25 * _scale, _ui.title, 4, _cream, 1, _textScale);
    QOL_AR_Button(_s, _layout.collapse, false, !_s.running, _scale);
    var _toggle = _layout.collapse;
    GUI.DrawText((_toggle[0] + _toggle[2]) / 2, (_toggle[1] + _toggle[3]) / 2,
        _s.collapsed ? "+" : "-", 5, _cream, 1, _scale);
    if (!_s.collapsed) {
        var _top = _y + 47 * _scale;
        var _current = _ui.slot;
        if (_ctx.valid) {
            var _name = QOL_AR_AffixName(_ctx.affix, _locale);
            _current = _ui.current + _name;
        }
        GUI.DrawText(_x + 16 * _scale, _top, _current, 7, _cream, 1, _textScale * 0.9);
        _top += 27 * _scale;
        for (var _i = 0; _i < array_length(_options); _i++) {
            var _row = _options[_i];
            var _selected = _row.id == _s.target;
            QOL_AR_Button(_s, _layout.rows[_i], _selected, !_s.running, _scale);
            var _affixName = QOL_AR_AffixName(_row.id, _locale);
            var _title = (_selected ? "> " : "  ") + _affixName;
            var _titleColor = _selected ? _gold : _cream;
            var _details = QOL_AR_Details(_row, _locale);
            var _wrapped = string_pos("\n", _details) > 0;
            var _titleY = _top + (_wrapped ? 4 : 7) * _scale;
            var _detailsY = _top + (_wrapped ? 18 : 27) * _scale;
            GUI.DrawText(_x + 20 * _scale, _titleY, _title, 7, _titleColor, 1, _textScale);
            GUI.DrawText(_x + 20 * _scale, _detailsY, _details, 7, _muted, 1, _detailScale);
            _top += _rowH;
        }
        if (array_length(_options) == 0) _top += _rowH;
        var _half = (_w - 29 * _scale) / 2;
        QOL_AR_Button(_s, _layout.coins, _s.payment == 0, !_s.running, _scale);
        QOL_AR_Button(_s, _layout.tokens, _s.payment == 1, !_s.running, _scale);
        GUI.DrawText(_x + 11 * _scale + _half / 2, _top + 14.5 * _scale, _ui.coins, 5, _cream, 1, _textScale);
        GUI.DrawText(_x + 18 * _scale + _half * 1.5, _top + 14.5 * _scale, _ui.tokens, 5, _cream, 1, _textScale);
        _top += 38 * _scale;
        QOL_AR_Button(_s, _layout.start, _s.running, _ctx.valid || _s.running, _scale);
        var _action = _s.running ? _ui.stop : _ui.start;
        GUI.DrawText(_x + _w / 2, _top + 17.5 * _scale, _action, 5, _cream, 1, _textScale);
        _top += 43 * _scale;
        var _statusColor = _s.status == "success" ? _green : _cream;
        var _message = _ui.idle;
        if (variable_struct_exists(_ui, _s.message)) _message = variable_struct_get(_ui, _s.message);
        GUI.DrawText(_x + 16 * _scale, _top, _message, 7, _statusColor, 1, _textScale * 0.82);
        _top += 20 * _scale;
        var _countText = _ui.attempts + string(_s.attempts);
        GUI.DrawText(_x + 16 * _scale, _top, _countText, 7, _muted, 1, _textScale * 0.85);
        _top += 19 * _scale;
        var _amount = _s.spentPayment == 0 ? QOL_AR_Money(_s.spent, _locale) : QOL_AR_Number(_s.spent) + _ui.tokenUnit;
        var _spentText = _ui.spent + _amount;
        GUI.DrawText(_x + 16 * _scale, _top, _spentText, 7, _muted, 1, _textScale * 0.85);
        _top += 19 * _scale;
        GUI.DrawText(_x + 21 * _scale, _top, _ui.footer, 7, _muted, 1, _textScale * 0.85);
    }
    draw_set_color(_oldColor);
    draw_set_alpha(_oldAlpha);
}

OnModLoad(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    show_debug_message("TargetReforge: loaded " + string(array_length(_s.catalog)) + " highest-tier targets.");
});

OnModUpdate(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    if (!_s.running) return;
    if (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(vk_f6)) {
        QOL_AR_Stop(_s, "cancelled", "manual");
        return;
    }
    if (!window_has_focus()) {
        QOL_AR_Stop(_s, "unfocused", "unfocused");
        return;
    }
    var _ctx = QOL_AR_Context();
    if (is_undefined(_ctx)) QOL_AR_Stop(_s, "closed", "closed");
});

OnModDrawEnd(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    var _ctx = QOL_AR_Context();
    if (is_undefined(_ctx)) {
        // The native GUI can open between Draw End and Draw GUI End.
        _s.pointerX = device_mouse_x_to_gui(0);
        _s.pointerY = device_mouse_y_to_gui(0);
        _s.dragging = false;
        if (_s.running) QOL_AR_Stop(_s, "closed", "closed");
        return;
    }
    var _input = QOL_AR_ReadInput();
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    // current_time is not exposed by this game's mod interpreter.
    var _now = get_timer() / 1000;
    var _capture = QOL_AR_Frame(_s, _ctx, _input, _now, _gw, _gh);
    if (_capture) QOL_AR_BlockNativeUI(_s);
});

OnModDrawGUIEnd(function() {
    if (!QOL_Enabled("target_reforge")) return;
    var _s = QOL_AR_State();
    QOL_AR_RestoreNativeUI(_s);
    var _ctx = QOL_AR_Context();
    if (!is_undefined(_ctx)) QOL_AR_Draw(_s, _ctx);
});
