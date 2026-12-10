function QOL_Control(_kind, _index, _x, _y, _w, _h, _enabled = true) {
    return {kind: _kind, index: _index, x: _x, y: _y, w: _w, h: _h, enabled: _enabled};
}

function QOL_MaxOptionOffset(_group) { return max(0, array_length(_group.rows) - 6); }

function QOL_Layout(_s) {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _z = min(_gw / 640, _gh / 360);
    var _w = 382 * _z;
    var _x = round((_gw - _w) / 2);
    var _y = round((_gh - 360 * _z) / 2);
    var _items = [];
    var _first = _s.tabPage * 4;
    var _mods = array_length(_s.groups);
    var _gap = 5 * _z;
    var _tabW = (_w - 3 * _gap) / 4;
    for (var _i = 0; _i < min(4, _mods - _first); _i++) {
        var _tabX = _x + _i * (_tabW + _gap);
        var _control = QOL_Control("tab", _first + _i, _tabX, _y + 41 * _z, _tabW, 24 * _z);
        array_push(_items, _control);
    }
    if (_mods > 4) {
        var _left = QOL_Control("tabs", -1, _x - 30 * _z, _y + 41 * _z, 24 * _z, 24 * _z, _first > 0);
        var _right = QOL_Control("tabs", 1, _x + _w + 6 * _z, _y + 41 * _z, 24 * _z, 24 * _z, _first + 4 < _mods);
        array_push(_items, _left);
        array_push(_items, _right);
    }
    var _group = _s.groups[_s.selected];
    var _rows = array_length(_group.rows);
    var _rowStart = _s.optionOffset;
    for (var _i = 0; _i < min(6, _rows - _rowStart); _i++) {
        var _row = QOL_Control("row", _rowStart + _i, _x + 14 * _z, _y + (110 + 24 * _i) * _z, _w - 28 * _z, 23 * _z);
        array_push(_items, _row);
    }
    var _back = QOL_Control("back", 0, _x + (_w - 92 * _z) / 2, _y + 277 * _z, 92 * _z, 23 * _z);
    array_push(_items, _back);
    var _viewport = QOL_Control("viewport", 0, _x + 14 * _z, _y + 110 * _z, _w - 28 * _z, 144 * _z);
    return {x: _x, y: _y, z: _z, w: _w, gw: _gw, gh: _gh, controls: _items,
        optionViewport: _viewport, switchLeft: _x + _w - 62 * _z};
}

function QOL_Hit(_control, _x, _y) {
    return _x >= _control.x && _x < _control.x + _control.w && _y >= _control.y && _y < _control.y + _control.h;
}

function QOL_IntegerSliderTrack(_layout, _row) {
    var _z = _layout.z;
    return {x: _row.x + _row.w - 174 * _z, y: _row.y + _row.h / 2, w: 102 * _z};
}

function QOL_IntegerSliderPosition(_row, _value) {
    var _span = QOL_IntegerMaximum(_row) - _row.minimum, _offset = clamp(_value - _row.minimum, 0, _span);
    // Preserve practical drag resolution near the low values on very wide ranges.
    return _span <= 100 ? _offset / _span : ln(1 + _offset) / ln(1 + _span);
}

function QOL_IntegerSliderValue(_row, _position) {
    var _maximum = QOL_IntegerMaximum(_row);
    if (_position <= 0) return _row.minimum;
    if (_position >= 1) return _maximum;
    var _span = _maximum - _row.minimum;
    var _offset = _span <= 100 ? _span * _position : power(1 + _span, _position) - 1;
    return _row.minimum + round(_offset);
}

function QOL_BorrowNativeSlider(_menus) {
    // The character creator's green RGB slider supplies the prototype and shader.
    // A private receiver holds only normalized display data, never character settings.
    for (var _j = 0; _j < array_length(_menus); _j++) {
        var _components = _menus[_j].components;
        for (var _i = 0; _i < array_length(_components); _i++) {
            var _source = _components[_i], _data = _source.data;
            if (!is_struct(_data) || variable_struct_get(_data, "option") != "hairG"
                || !variable_struct_exists(_data, "shader")) continue;
            var _slider = {x: 0, y: 0, type: _source.type, index: _source.index,
                parent: _source.parent, selectedSlider: undefined, callback: undefined,
                data: {struct: {value: 0}, option: "value", valueMin: _data.valueMin, valueMax: _data.valueMax,
                    step: 1, shader: _data.shader, width: 102, hoverDisabled: true}};
            static_set(_slider, static_get(_source));
            return _slider;
        }
    }
    show_debug_message("QoL Mod Settings: native color slider not available");
    return undefined;
}

function QOL_DrawIntegerSlider(_slider, _track, _z, _position) {
    if (is_undefined(_slider)) return;
    var _oldMatrix = matrix_get(matrix_world);
    var _scale = matrix_build(0, 0, 0, 0, 0, 0, _z, _z, 1);
    _slider.x = _track.x / _z;
    // Native y is the top of the four-unit track, not the center of the row.
    _slider.y = _track.y / _z - 2;
    _slider.data.width = _track.w / _z;
    _slider.data.struct.value = lerp(_slider.data.valueMin, _slider.data.valueMax, _position);
    matrix_set(matrix_world, matrix_multiply(_scale, _oldMatrix));
    _slider.draw(0, 0);
    matrix_set(matrix_world, _oldMatrix);
}

function QOL_FirstWords(_text) {
    var _words = 0;
    var _inside = false;
    for (var _i = 1; _i <= string_length(_text); _i++) {
        var _char = string_char_at(_text, _i);
        if (_char == " " || _char == chr(9)) { _inside = false; continue; }
        if (_inside) continue;
        _inside = true;
        _words += 1;
        if (_words == 4) { var _result = string_copy(_text, 1, _i - 1); return string_trim(_result); }
    }
    return _text;
}

function QOL_TextWidth(_text, _scale) {
    var _id = asset_get_index("scribble");
    var _scribble = method(undefined, _id);
    var _element = _scribble(_text);
    var _fonts = variable_global_get("__FONTS");
    _element.starting_format(_fonts.normalString, c_white);
    var _id = asset_get_index("draw_get_text_scale");
    var _convert = method(undefined, _id);
    return _element.get_width() * _convert(_scale);
}

function QOL_Fit(_text, _scale, _width) {
    if (QOL_TextWidth(_text, _scale) <= _width) return _text;
    while (string_length(_text) > 0 && QOL_TextWidth(_text + "…", _scale) > _width) {
        _text = string_delete(_text, string_length(_text), 1);
    }
    return _text + "…";
}

function QOL_Box(_x, _y, _w, _h, _colour, _alpha = 1) {
    draw_set_color(_colour);
    draw_set_alpha(_alpha);
    draw_rectangle(_x, _y, _x + _w, _y + _h, false);
    draw_set_color(c_white);
    draw_set_alpha(1);
}

function QOL_Tooltip(_s, _l, _row, _control) {
    var _z = _l.z;
    var _text = _row.description[_s.language];
    if (_text == "") return;
    var _scale = _z * 1.1;
    var _maxW = _l.w - 38 * _z;
    var _lines = [];
    while (QOL_TextWidth(_text, _scale) > _maxW && array_length(_lines) < 2) {
        var _prefix = _text;
        while (QOL_TextWidth(_prefix, _scale) > _maxW) _prefix = string_delete(_prefix, string_length(_prefix), 1);
        var _end = string_length(_prefix);
        for (var _i = _end; _i > _end * 0.7; _i--) {
            if (string_char_at(_prefix, _i) == " ") { _end = _i; break; }
        }
        array_push(_lines, string_copy(_prefix, 1, _end));
        _text = string_trim(string_delete(_text, 1, _end));
    }
    var _last = QOL_Fit(_text, _scale, _maxW);
    array_push(_lines, _last);
    var _count = array_length(_lines);
    var _w = 0;
    for (var _i = 0; _i < _count; _i++) _w = max(_w, QOL_TextWidth(_lines[_i], _scale));
    _w += 18 * _z;
    var _h = (19 + 12 * (_count - 1)) * _z;
    var _gap = 8 * _z;
    var _x = _s.tooltipFocus ? _control.x + _gap : _s.mouseX + 12 * _z;
    var _y = _s.tooltipFocus ? _control.y + _control.h : _s.mouseY + 12 * _z;
    if (_x + _w + _gap > _l.gw && !_s.tooltipFocus) _x = _s.mouseX - _w - 12 * _z;
    if (_y + _h + _gap > _l.gh) _y = (_s.tooltipFocus ? _control.y : _s.mouseY - 8 * _z) - _h;
    _x = clamp(_x, _gap, _l.gw - _w - _gap);
    _y = clamp(_y, _gap, _l.gh - _h - _gap);
    GUI.DrawContainer(_x, _y, _w, _h, _s.entryButton.data.containerSprite, _z, false);
    for (var _i = 0; _i < _count; _i++) {
        GUI.DrawText(_x + 9 * _z, _y + (9.5 + 12 * _i) * _z, _lines[_i], 4, c_white, 1, _scale);
    }
}

function QOL_Draw(_s, _l) {
    var _z = _l.z;
    var _x = _l.x;
    var _y = _l.y;
    var _w = _l.w;
    var _muted = make_color_rgb(167, 157, 192);
    var _accent = make_color_rgb(103, 205, 232);
    var _highlight = make_color_rgb(218, 159, 109);
    var _line = make_color_rgb(122, 110, 151);
    var _container = _s.entryButton.data.containerSprite;
    var _group = _s.groups[_s.selected];
    var _language = _s.language;
    var _enabled = ["On", "开"];
    var _disabled = ["Off", "关"];
    var _back = ["Back", "返回"];
    var _oldColor = draw_get_color();
    var _oldAlpha = draw_get_alpha();
    GUI.DrawContainer(_x, _y + 72 * _z, _w, 237 * _z, _container, _z, false);
    var _title = QOL_Fit(_group.name[_language], _z * 1.55, _w - 38 * _z);
    GUI.DrawText(_x + 18 * _z, _y + 92 * _z, _title, 4, _accent, 1, _z * 1.55);
    var _tooltip = undefined;
    var _controls = _l.controls;
    for (var _i = 0; _i < array_length(_controls); _i++) {
        var _c = _controls[_i];
        var _hot = _s.focusedInput ? _s.focus == _i : _s.hover == _i;
        var _midY = _c.y + _c.h / 2;
        if (_c.kind == "row") {
            var _row = _group.rows[_c.index];
            var _integer = QOL_IsIntegerOption(_row);
            var _track = _integer ? QOL_IntegerSliderTrack(_l, _c) : undefined;
            var _fieldLeft = _integer ? _track.x : _l.switchLeft;
            var _label = QOL_Fit(_row.name[_language], _z * 1.38, _fieldLeft - _c.x - 21 * _z);
            var _on = _s.values[_c.index];
            if (_hot) QOL_Box(_c.x, _c.y, _c.w, _c.h, _s.focusedInput ? _highlight : _line, 0.17);
            GUI.DrawText(_c.x + 5 * _z, _midY, _label, 4, c_white, 1, _z * 1.38);
            var _lineStart = _c.x + QOL_TextWidth(_label, _z * 1.38) + 12 * _z;
            QOL_Box(_lineStart, _midY + 3 * _z, _fieldLeft - _lineStart + (_integer ? -3 : 4) * _z, _z, _line, 0.6);
            if (_integer) {
                var _drag = _s.sliderDrag;
                if (!is_undefined(_drag) && _drag.index == _c.index) _on = _drag.value;
                QOL_DrawIntegerSlider(_s.integerSlider, _track, _z, QOL_IntegerSliderPosition(_row, _on));
                var _number = string(_on);
                var _numberScale = _z * 1.26;
                var _numberWidth = QOL_TextWidth(_number, _numberScale);
                if (_numberWidth > 58 * _z) _numberScale *= 58 * _z / _numberWidth;
                GUI.DrawText(_c.x + _c.w - 6 * _z, _midY, _number, 6, _accent, 1, _numberScale);
            } else {
                var _value = _on ? _enabled[_language] : _disabled[_language];
                var _valueColor = _on ? make_color_rgb(139, 214, 114) : make_color_rgb(231, 149, 155);
                GUI.DrawText(_c.x + _c.w - 6 * _z, _midY, _value, 6, _valueColor, 1, _z * 1.38);
            }
            if (_s.tooltipRow == _c.index) _tooltip = _c;
            continue;
        }
        var _text = _c.index < 0 ? "<" : ">";
        var _active = false;
        if (_c.kind == "tab") {
            var _tab = _s.groups[_c.index];
            _active = _s.selected == _c.index;
            _text = is_array(_tab.shortName) ? _tab.shortName[_language] : "";
            if (_text == "") _text = QOL_FirstWords(_tab.name[_language]);
        } else if (_c.kind == "back") {
            _text = _back[_language];
        }
        var _size = _z * 1.22;
        _text = QOL_Fit(_text, _size, _c.w - 12 * _z);
        GUI.DrawContainer(_c.x, _c.y, _c.w, _c.h, _container, _z, false);
        var _colour = !_c.enabled ? _muted : (_active || _hot ? c_yellow : c_white);
        GUI.DrawText(_c.x + _c.w / 2, _midY, _text, 5, _colour, 1, _size);
    }
    if (!is_undefined(_tooltip) && get_timer() - _s.tooltipAt >= 450000) {
        var _row = _group.rows[_tooltip.index];
        QOL_Tooltip(_s, _l, _row, _tooltip);
    }
    draw_set_color(_oldColor);
    draw_set_alpha(_oldAlpha);
}

OnModDrawGUIEnd(function() {
    if (!instance_exists(objMenuMain)) return;
    var _s = QOL_Model();
    if (is_undefined(_s.controller)) return;
    if (_s.controller.currentMenuIndex == 0 && QOL_HasConflict()) {
        var _w = display_get_gui_width();
        var _h = display_get_gui_height();
        var _z = min(_w / 640, _h / 360);
        var _texts = ["Mod conflict: remove the standalone packs and restart", "Mod 冲突：请移除旧版独立包并重启"];
        var _names = "";
        for (var _i = 0; _i < array_length(_s.conflicts); _i++) {
            if (_i > 0) _names += " / ";
            _names += _s.conflicts[_i];
        }
        GUI.DrawContainer(_w / 2 - 225 * _z, 10 * _z, 450 * _z, 35 * _z, _s.entryButton.data.containerSprite, _z, false);
        GUI.DrawText(_w / 2, 20 * _z, _texts[_s.language], 5, c_yellow, 1, _z * 1.2);
        GUI.DrawText(_w / 2, 33 * _z, _names, 5, c_white, 1, _z * 0.94);
    }
    if (_s.controller.currentMenuIndex != _s.menuIndex) return;
    var _layout = QOL_Layout(_s);
    QOL_Draw(_s, _layout);
});
