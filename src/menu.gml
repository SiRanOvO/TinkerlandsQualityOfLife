// The main menu keeps its native entry. The settings canvas owns only its own input.
function QOL_Go(_index) {
    var _s = QOL_Model();
    var _c = _s.controller;
    _c.previousMenuIndex = _c.currentMenuIndex;
    _c.currentMenuIndex = _index;
}

function QOL_Select(_s, _mod) {
    _s.selected = _mod;
    _s.sliderDrag = undefined;
    _s.optionOffset = 0;
    _s.tooltipRow = -1;
    var _modEntry = _s.groups[_mod];
    _s.values = [];
    for (var _i = 0; _i < array_length(_modEntry.rows); _i++) {
        var _row = _modEntry.rows[_i];
        var _value = _modEntry.external ? _row.read() : _row.enabled;
        array_push(_s.values, _value);
    }
}

function QOL_Open() {
    var _s = QOL_Model();
    _s.tabPage = 0;
    _s.focus = -1;
    _s.focusedInput = false;
    _s.returnPending = false;
    QOL_Select(_s, 0);
    QOL_Go(_s.menuIndex);
}

function QOL_Groups(_s) {
    var _name = "SiRan's Quality of Life Updates";
    var _groups = [{name: [_name, "术思染的生活质量更新"], shortName: ["SiRan's QoL", "SiRan's QoL"], rows: _s.entries, external: false}];
    for (var _i = 0; _i < array_length(_s.providers); _i++) {
        var _provider = _s.providers[_i];
        var _short = variable_struct_exists(_provider, "shortName") ? _provider.shortName : undefined;
        array_push(_groups, {name: _provider.name, shortName: _short, rows: _provider.options, external: true});
    }
    _s.groups = _groups;
    QOL_Select(_s, _s.selected);
}

function QOL_InstallMenu(_s, _c) {
    var _home = _c.menus[0];
    var _template = _home.components[0];
    var _spacing = _home.components[1].y - _template.y;
    _s.menuIndex = array_length(_c.menus);
    _s.controller = _c;
    _s.language = -1;
    _s.menuRevision = -1;
    var _page = {index: _s.menuIndex, components: [], data: _home.data, parent: _home.parent};
    var _pagePrototype = static_get(_home);
    static_set(_page, _pagePrototype);
    var _menus = _c.menus;
    array_push(_menus, _page);
    _c.menus = _menus;
    // The compiled menu calls a native method. Use its stock back helper to
    // signal activation on a private receiver instead of binding VM code to it.
    var _request = {currentMenuIndex: -1, previousMenuIndex: _s.menuIndex};
    var _gotoPrevious = _c.goto_previous;
    var _callbackId = method_get_index(_gotoPrevious);
    var _callback = method(_request, _callbackId);
    var _entry = {x: _template.x, y: _template.y - _spacing,
        data: {text: "", containerSprite: _template.data.containerSprite}, callback: _callback,
        index: 0, selectedSlider: undefined, parent: _template.parent, type: _template.type};
    var _entryPrototype = static_get(_template);
    static_set(_entry, _entryPrototype);
    var _components = _home.components;
    array_insert(_components, 0, _entry);
    for (var _i = 0; _i < array_length(_components); _i++) _components[_i].index = _i;
    _home.components = _components;
    _s.entryButton = _entry;
    _s.entryRequest = _request;
    _s.integerSlider = QOL_BorrowNativeSlider(_menus);
}

function QOL_ScrollOptions(_s, _step) {
    var _group = _s.groups[_s.selected];
    var _offset = clamp(_s.optionOffset + _step, 0, QOL_MaxOptionOffset(_group));
    if (_offset == _s.optionOffset) return;
    _s.optionOffset = _offset;
    _s.tooltipRow = -1;
    _s.hover = -1;
    _s.focus = -1;
}

function QOL_SetInteger(_s, _index, _value) {
    var _row = _s.groups[_s.selected].rows[_index];
    if (_value == _s.values[_index]) return;
    _row.write(_value);
    _s.values[_index] = _row.read();
}

function QOL_Action(_s, _control, _direction = 0) {
    if (_control.kind == "back") { _s.returnPending = true; return; }
    if (_control.kind == "tab") {
        QOL_Select(_s, _control.index);
        return;
    }
    if (_control.kind == "tabs") {
        _s.tabPage += _control.index;
        var _first = _s.tabPage * 4;
        QOL_Select(_s, _first);
        _s.focus = 0;
        return;
    }
    var _index = _control.index;
    var _group = _s.groups[_s.selected];
    var _row = _group.rows[_index];
    if (QOL_IsIntegerOption(_row)) {
        if (_direction != 0) QOL_SetInteger(_s, _index, clamp(_s.values[_index] + _direction, _row.minimum, QOL_IntegerMaximum(_row)));
        return;
    }
    var _value = !_s.values[_index];
    if (_group.external) {
        _row.write(_value);
        _s.values[_index] = _row.read();
    } else {
        QOL_Save(_row, _value);
        _s.values[_index] = _value;
    }
}

function QOL_BeginSliderDrag(_s, _layout, _control, _controlIndex, _input) {
    if (is_undefined(_s.integerSlider) || !_input.pointerFocused) return false;
    var _track = QOL_IntegerSliderTrack(_layout, _control);
    var _pad = 3 * _layout.z;
    if (_input.x < _track.x - _pad || _input.x > _track.x + _track.w + _pad) return false;
    var _row = _s.groups[_s.selected].rows[_control.index];
    var _value = _s.values[_control.index];
    var _current = QOL_IntegerSliderPosition(_row, _value);
    var _fraction = (_input.x - _track.x) / _track.w;
    var _grab = abs(_fraction - _current) * _track.w <= _pad;
    _s.sliderDrag = {controlIndex: _controlIndex, index: _control.index,
        offset: _grab ? _fraction - _current : 0, lastX: _input.x,
        value: _grab ? _value : QOL_IntegerSliderValue(_row, _fraction)};
    if (_input.pointerReleased) QOL_UpdateSliderDrag(_s, _layout, _input);
    _s.tooltipRow = -1;
    return true;
}

function QOL_UpdateSliderDrag(_s, _layout, _input) {
    var _drag = _s.sliderDrag;
    if (!_input.pointerFocused || (!_input.pointerDown && !_input.pointerReleased)) {
        _s.sliderDrag = undefined;
        return;
    }
    if (_drag.lastX != _input.x) {
        var _track = QOL_IntegerSliderTrack(_layout, _layout.controls[_drag.controlIndex]);
        var _row = _s.groups[_s.selected].rows[_drag.index];
        _drag.lastX = _input.x;
        _drag.value = QOL_IntegerSliderValue(_row, (_input.x - _track.x) / _track.w - _drag.offset);
    }
    if (_input.pointerReleased) {
        _s.sliderDrag = undefined;
        QOL_SetInteger(_s, _drag.index, _drag.value);
    }
}

function QOL_Step(_s, _layout, _input) {
    // The native menu also reads this gesture later in the frame. Keep it
    // covered through press, hold and release; reopen on the first clean frame.
    if (_s.returnPending) {
        if (_input.busy) return;
        _s.returnPending = false;
        QOL_Go(0);
        return;
    }
    var _controls = _layout.controls;
    var _count = array_length(_controls);
    if (_input.back) {
        _s.sliderDrag = undefined;
        _s.returnPending = true;
        return;
    }
    if (!is_undefined(_s.sliderDrag)) { QOL_UpdateSliderDrag(_s, _layout, _input); return; }
    if (_input.wheel != 0 && QOL_Hit(_layout.optionViewport, _input.x, _input.y)) {
        QOL_ScrollOptions(_s, _input.wheel);
        _s.focusedInput = false;
        return;
    }
    var _direction = variable_struct_get(_input, "adjust") ?? 0;
    if (_direction != 0 && _s.focusedInput && _s.focus >= 0 && _s.focus < _count) {
        var _focused = _controls[_s.focus];
        if (_focused.kind == "row" && QOL_IsIntegerOption(_s.groups[_s.selected].rows[_focused.index])) {
            QOL_Action(_s, _focused, _direction);
            return;
        }
    }
    if (_input.move != 0) {
        if (_s.focusedInput && _s.focus >= 0 && _s.focus < _count && _controls[_s.focus].kind == "row") {
            var _next = _controls[_s.focus].index + _input.move;
            var _rows = array_length(_s.groups[_s.selected].rows);
            if (_next >= 0 && _next < _rows && (_next < _s.optionOffset || _next >= _s.optionOffset + 6)) {
                QOL_ScrollOptions(_s, _input.move);
                var _newControls = QOL_Layout(_s).controls;
                for (var _i = 0; _i < array_length(_newControls); _i++) {
                    if (_newControls[_i].kind == "row" && _newControls[_i].index == _next) { _s.focus = _i; break; }
                }
                _s.focusedInput = true;
                _s.tooltipRow = _next;
                _s.tooltipFocus = true;
                _s.tooltipAt = _input.now;
                return;
            }
        }
        _s.focusedInput = true;
        for (var _i = 0; _i < _count; _i++) {
            _s.focus = _s.focus < 0 ? (_input.move > 0 ? 0 : _count - 1) : (_s.focus + _input.move + _count) mod _count;
            if (_controls[_s.focus].enabled) break;
        }
    } else if (_input.x != _s.mouseX || _input.y != _s.mouseY || _input.click) {
        _s.focusedInput = false;
    }
    _s.mouseX = _input.x;
    _s.mouseY = _input.y;
    var _show = -1;
    var _hover = -1;
    for (var _i = 0; _i < _count; _i++) {
        var _control = _controls[_i];
        if (!_control.enabled) continue;
        if (_s.focusedInput) {
            if (_s.focus != _i) continue;
            if (_control.kind == "row") _show = _control.index;
            if (_input.confirm) { QOL_Action(_s, _control); break; }
        } else if (QOL_Hit(_control, _input.x, _input.y)) {
            _hover = _i;
            if (_control.kind == "row") _show = _control.index;
            if (_input.click && _control.kind == "row" && QOL_IsIntegerOption(_s.groups[_s.selected].rows[_control.index])) {
                if (QOL_BeginSliderDrag(_s, _layout, _control, _i, _input)) { _show = -1; break; }
            } else if (_input.click && (_control.kind != "row" || _input.x >= _layout.switchLeft)) {
                QOL_Action(_s, _control);
                break;
            }
        }
    }
    _s.hover = _hover;
    if (_show != _s.tooltipRow || _s.focusedInput != _s.tooltipFocus) {
        _s.tooltipRow = _show;
        _s.tooltipFocus = _s.focusedInput;
        _s.tooltipAt = _input.now;
    }
}

function QOL_ReadInput() {
    var _left = keyboard_check_pressed(vk_left), _right = keyboard_check_pressed(vk_right);
    var _previous = keyboard_check_pressed(vk_up);
    var _next = keyboard_check_pressed(vk_down);
    var _confirm = keyboard_check_pressed(vk_enter) || keyboard_check_pressed(vk_space);
    var _back = keyboard_check_pressed(vk_escape);
    var _pressed = mouse_check_button_pressed(mb_left), _down = mouse_check_button(mb_left);
    var _released = mouse_check_button_released(mb_left);
    var _busy = _pressed || _down || _released
        || variable_global_get("__K_MENU_LEFT_CLICK") || variable_global_get("__K_MENU_LEFT_CLICK_PRESSED")
        || variable_global_get("__K_MENU_LEFT_CLICK_RELEASED");
    for (var _i = 0; _i < 3; _i++) {
        var _key = [vk_escape, vk_enter, vk_space][_i];
        _busy = _busy || keyboard_check(_key) || keyboard_check_released(_key);
    }
    for (var _i = 0; _i < 4; _i++) {
        if (!gamepad_is_connected(_i)) continue;
        _previous = _previous || gamepad_button_check_pressed(_i, gp_padu);
        _next = _next || gamepad_button_check_pressed(_i, gp_padd);
        _left = _left || gamepad_button_check_pressed(_i, gp_padl);
        _right = _right || gamepad_button_check_pressed(_i, gp_padr);
        _confirm = _confirm || gamepad_button_check_pressed(_i, gp_face1);
        _back = _back || gamepad_button_check_pressed(_i, gp_face2);
        _busy = _busy || gamepad_button_check(_i, gp_face1) || gamepad_button_check_released(_i, gp_face1)
            || gamepad_button_check(_i, gp_face2) || gamepad_button_check_released(_i, gp_face2);
    }
    return {x: device_mouse_x_to_gui(0), y: device_mouse_y_to_gui(0), click: _pressed,
        pointerDown: _down, pointerReleased: _released, pointerFocused: window_has_focus(),
        move: _next || _right ? 1 : (_previous || _left ? -1 : 0), adjust: _right - _left,
        confirm: _confirm, back: _back, busy: _busy,
        wheel: mouse_wheel_down() - mouse_wheel_up(), now: get_timer()};
}

OnModUpdate(function() {
    var _inMenu = instance_exists(objMenuMain);
    if (!_inMenu && !instance_exists(MY_PLAYER)) return;
    var _s = QOL_Model(), _language = QOL_Language();
    if (_language == 1) QOL_EnsureChineseGlyphs(_s); else _s.chineseFont = -1;
    if (!_inMenu) return;
    var _main = instance_find(objMenuMain, 0);
    var _controller = _main.menuController;
    if (_controller != _s.controller) QOL_InstallMenu(_s, _controller);
    if (_language != _s.language || _s.menuRevision != _s.revision) {
        _s.language = _language;
        _s.menuRevision = _s.revision;
        var _title = ["Mod Settings", "模组设置"];
        _s.entryButton.data.text = _title[_language];
        QOL_Groups(_s);
    }
    if (_s.entryRequest.currentMenuIndex == _s.menuIndex) {
        _s.entryRequest.currentMenuIndex = -1;
        if (_controller.currentMenuIndex == 0) QOL_Open();
        return;
    }
    if (_controller.currentMenuIndex != _s.menuIndex) { _s.sliderDrag = undefined; return; }
    var _layout = QOL_Layout(_s);
    var _input = QOL_ReadInput();
    QOL_Step(_s, _layout, _input);
});
