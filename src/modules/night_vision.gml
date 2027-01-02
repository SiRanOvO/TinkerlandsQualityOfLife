// Night Vision -- Tinkerlands' official GML mod runtime.
// Full ambient light is scoped to rendering; world time keeps running normally.

function QOL_NV_LoadSetting() {
    ini_open("sirans_qol.ini");
    var _enabled = ini_read_real("NightVision", "enabled", 1) != 0;
    ini_close();
    return _enabled;
}

function QOL_NV_State() {
    if (variable_global_exists("__QoLNightVisionState")) return variable_global_get("__QoLNightVisionState");
    var _s = {enabled: QOL_NV_LoadSetting(),
        visible: false, hovered: false, held: false, layoutWidth: -1, layoutHeight: -1,
        previousDown: false, rect: [0, 0, 0, 0], scale: 1, light: undefined,
        lightSaved: false, oldAmbient: 0, lowPlayer: noone, oldLowLight: undefined,
        shielded: false, savedInput: [],
        icon: asset_get_index("sprItemAccesoryEyeOfTruth"),
        mapIcon: asset_get_index("sprGUIIngameIconMap"),
        setTooltip: method(undefined, asset_get_index("set_tooltip"))};
    variable_global_set("__QoLNightVisionState", _s);
    return _s;
}

function QOL_NV_SetEnabled(_s, _enabled) {
    if (_s.enabled == _enabled) return;
    _s.enabled = _enabled;
    ini_open("sirans_qol.ini");
    ini_write_real("NightVision", "enabled", _enabled ? 1 : 0);
    ini_close();
}

function QOL_NV_Label(_enabled) {
    if (QOL_Language() == 1) return _enabled ? "夜视：开" : "夜视：关";
    return _enabled ? "Night Vision: ON" : "Night Vision: OFF";
}

function QOL_NV_Visible() {
    if (!instance_exists(MY_PLAYER)) return false;
    if (is_struct(MINIMAP) && MINIMAP.fullscreen) return false;
    if (variable_global_exists("__PAUSE_ENTITIES") && variable_global_get("__PAUSE_ENTITIES")) return false;
    if (variable_global_exists("__DEBUG")) {
        var _debug = variable_global_get("__DEBUG");
        if (is_struct(_debug) && variable_struct_exists(_debug, "guiEnabled") && !_debug.guiEnabled) return false;
    }
    // Keep the existing menus' pointer handling and layout intact.
    var _menus = global.__QOL_HUDMenus;
    for (var _i = 0; _i < array_length(_menus); _i++) {
        var _object = _menus[_i];
        if (_object != -1 && instance_exists(_object)) return false;
    }
    return true;
}

function QOL_NV_Layout(_s, _gw, _gh) {
    var _scale = GUI_SCALE;
    if (!is_real(_scale) || _scale <= 0) _scale = _gh / 360;
    _scale = clamp(_scale, 1, min(_gw / 180, _gh / 150));
    if (_s.layoutWidth == _gw && _s.layoutHeight == _gh && _s.scale == _scale) return false;
    _s.layoutWidth = _gw;
    _s.layoutHeight = _gh;
    _s.scale = _scale;
    // Keep the native 16-pixel icon size, beside the minimap's upper-left corner.
    // The native minimap frame begins at (guiWidth - 110 * scale, 6 * scale).
    var _w = 16 * _scale;
    var _h = 16 * _scale;
    // The native map sprite is 15 x 13 with origin (7, 6): its visual centre
    // lies half a source pixel past the draw anchor on both axes.
    var _mapCenterX = sprite_get_width(_s.mapIcon) / 2 - sprite_get_xoffset(_s.mapIcon);
    var _mapCenterY = sprite_get_height(_s.mapIcon) / 2 - sprite_get_yoffset(_s.mapIcon);
    var _x = round(_gw - (128 - _mapCenterX) * _scale);
    var _top = (6 + _mapCenterY) * _scale;
    var _y = round(_top);
    _s.rect = [_x, _y, _x + _w, _y + _h];
    return true;
}

function QOL_NV_Cached(_key) {
    if (!variable_global_exists(_key)) return false;
    return variable_global_get(_key);
}

function QOL_NV_ReadInput() {
    var _x = device_mouse_x_to_gui(0);
    var _y = device_mouse_y_to_gui(0);
    var _pressed = mouse_check_button_pressed(mb_left);
    var _down = mouse_check_button(mb_left);
    var _cachedPressed = QOL_NV_Cached("__K_MENU_LEFT_CLICK_PRESSED");
    var _cachedDown = QOL_NV_Cached("__K_MENU_LEFT_CLICK");
    var _focus = window_has_focus();
    return {x: _x, y: _y, pressed: _pressed || _cachedPressed, down: _down || _cachedDown, focused: _focus};
}

function QOL_NV_InputKeys() {
    return ["__MOUSE_WINDOW_X__", "__MOUSE_WINDOW_Y__", "__K_MENU_LEFT_CLICK",
        "__K_MENU_LEFT_CLICK_PRESSED", "__K_MENU_LEFT_CLICK_RELEASED",
        "__K_MENU_RIGHT_CLICK", "__K_MENU_RIGHT_CLICK_PRESSED", "__K_MENU_RIGHT_CLICK_RELEASED",
        "__K_USE_ITEM", "__K_USE_ITEM_PRESSED", "__K_USE_ITEM_RELEASED",
        "__K_USE_ITEM_ALT", "__K_USE_ITEM_ALT_PRESSED", "__K_USE_ITEM_ALT_RELEASED"];
}

function QOL_NV_BlockInput(_s) {
    if (_s.shielded) return;
    var _keys = QOL_NV_InputKeys();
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

function QOL_NV_RestoreInput(_s) {
    if (!_s.shielded) return;
    var _keys = QOL_NV_InputKeys();
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _saved = _s.savedInput[_i];
        if (_saved.exists) variable_global_set(_keys[_i], _saved.value);
    }
    _s.shielded = false;
}

function QOL_NV_Hit(_input, _r) {
    return _input.x >= _r[0] && _input.x <= _r[2] && _input.y >= _r[1] && _input.y <= _r[3];
}

// A press toggles once; a held click remains captured even after leaving the button.
function QOL_NV_Frame(_s, _input, _visible, _gw, _gh) {
    if (QOL_NV_Layout(_s, _gw, _gh)) {
        _s.eyeDraw = QOL_NV_IconLayout(_s.rect, _s.icon, _s.scale);
    }
    _s.visible = _visible;
    _s.hovered = false;
    var _capture = _s.held;
    if (!_visible || !_input.focused) {
        _s.held = false;
        _s.previousDown = _input.down;
        return _capture;
    }
    _s.hovered = QOL_NV_Hit(_input, _s.rect);
    if (_s.hovered && _input.pressed && !_s.previousDown) {
        QOL_NV_SetEnabled(_s, !_s.enabled);
        _s.held = true;
    }
    _capture = _capture || _s.held || _s.hovered;
    if (!_input.down) _s.held = false;
    _s.previousDown = _input.down;
    return _capture;
}

function QOL_NV_RestoreLight(_s) {
    if (instance_exists(_s.lowPlayer)) {
        _s.lowPlayer.lightRadius = _s.oldLowLight[0];
        _s.lowPlayer.lightColor = _s.oldLowLight[1];
        _s.lowPlayer.emitLight = _s.oldLowLight[2];
    }
    _s.lowPlayer = noone;
    QOL_NV_RestoreAmbient(_s);
}

function QOL_NV_RestoreAmbient(_s) {
    if (!_s.lightSaved) return;
    if (is_struct(_s.light) && !_s.light.__freed) _s.light.SetAmbientColor(_s.oldAmbient);
    _s.lightSaved = false;
    _s.light = undefined;
}

function QOL_NV_PrepareLowSpec(_s) {
    if (!_s.enabled || !instance_exists(MY_PLAYER)) return;
    var _options = variable_global_get("__USER_OPTIONS");
    if (!_options.lowspecMode || !variable_instance_exists(MY_PLAYER, "lightRadius")) return;
    var _player = MY_PLAYER;
    _s.lowPlayer = _player;
    _s.oldLowLight = [_player.lightRadius, _player.lightColor, _player.emitLight];
    // The low-spec compositor calculates its mask directly from these fields.
    _player.lightRadius = 32768;
    _player.lightColor = c_white;
    _player.emitLight = true;
}

function QOL_NV_ApplyLight(_s) {
    QOL_NV_RestoreAmbient(_s);
    if (!_s.enabled || !instance_exists(MY_PLAYER)) return;
    var _object = asset_get_index("objLightingController");
    if (_object == -1 || !instance_exists(_object)) return;
    var _controller = instance_find(_object, 0);
    if (!variable_instance_exists(_controller, "renderer") || !is_struct(_controller.renderer)) return;
    var _light = _controller.renderer;
    if (_light.__freed) return;
    _s.light = _light;
    _s.oldAmbient = _light.GetAmbientColor();
    _s.lightSaved = true;
    _light.SetAmbientColor(c_white);
}

function QOL_NV_IconLayout(_r, _icon, _scale) {
    var _iw = sprite_get_width(_icon), _ih = sprite_get_height(_icon);
    var _z = 16 * _scale / max(_iw, _ih);
    var _x = round((_r[0] + _r[2] - _iw * _z) / 2 + sprite_get_xoffset(_icon) * _z);
    var _y = round((_r[1] + _r[3] - _ih * _z) / 2 + sprite_get_yoffset(_icon) * _z);
    return {sprite: _icon, x: _x, y: _y, scale: _z, shadow: make_color_rgb(24, 15, 30),
        offset: max(1, round(_scale))};
}

function QOL_NV_DrawIcon(_d, _enabled) {
    draw_sprite_ext(_d.sprite, 0, _d.x + _d.offset, _d.y + _d.offset,
        _d.scale, _d.scale, 0, _d.shadow, _enabled ? 0.7 : 0.4);
    draw_sprite_ext(_d.sprite, 0, _d.x, _d.y, _d.scale, _d.scale, 0, c_white, _enabled ? 1 : 0.55);
}

function QOL_NV_SubmitTooltip(_s) {
    if (!_s.visible || !_s.hovered || !QOL_NV_Visible()) return;
    var _r = _s.rect;
    // Native toolbar tooltips sit to the left, with right-aligned text.
    // Submit before Draw GUI: objGUIIngameController draws the native purple
    // capsule in GUI End and clears it each frame, including after hover ends.
    var _label = "[fa_right]" + QOL_NV_Label(_s.enabled);
    var _x = (_r[0] + _r[2]) / 2 - 20 * _s.scale;
    var _y = (_r[1] + _r[3]) / 2;
    _s.setTooltip(_label, _x, _y);
}

OnModLoad(function() {
    // GPS and pickup also use this visibility check when Night Vision is disabled.
    global.__QOL_HUDMenus = [asset_get_index("objGUIReforgeController"),
        asset_get_index("objGUIMenuController"), asset_get_index("objGUIMapChartController")];
    if (!QOL_Enabled("night_vision")) return;
    QOL_NV_State();
    show_debug_message("NightVision: loaded");
});

OnModUpdate(function() {
    var _vision = QOL_Enabled("night_vision"), _pickup = QOL_Enabled("auto_pickup");
    if (!_vision && !_pickup) return;
    var _player = MY_PLAYER;
    if (_vision) {
        var _s = QOL_NV_State();
        QOL_NV_RestoreLight(_s);
        QOL_NV_RestoreInput(_s);
    }
    if (_pickup) {
        var _a = QOL_AP_State();
        QOL_AP_RestoreDrops(_a);
        QOL_NV_RestoreInput(_a);
        _a.visible = false;
    }
    if (!instance_exists(_player)) {
        if (_vision) {
            _s.visible = false;
            _s.hovered = false;
            _s.held = false;
            _s.previousDown = mouse_check_button(mb_left) || QOL_NV_Cached("__K_MENU_LEFT_CLICK");
        }
        return;
    }
    if (_pickup) _pickup = !_a.online();
    if (!_vision && !_pickup) return;
    // Both buttons belong to the same minimap strip. Read the HUD and pointer
    // once, except when the first button consumes native mouse actions.
    var _input = QOL_NV_ReadInput(), _visible = QOL_NV_Visible();
    var _gw = display_get_gui_width(), _gh = display_get_gui_height();
    if (_vision) {
        if (QOL_NV_Frame(_s, _input, _visible, _gw, _gh)) {
            QOL_NV_BlockInput(_s);
            if (_pickup) _input = QOL_NV_ReadInput();
        }
        QOL_NV_PrepareLowSpec(_s);
    }
    if (_pickup) {
        QOL_AP_UpdateButton(_a, _input, _visible, _gw, _gh);
        if (!variable_global_get("__PAUSE_ENTITIES")) QOL_AP_UpdateDrops(_a, _player);
    }
});

OnModDraw(function() {
    if (!QOL_Enabled("night_vision")) return;
    QOL_NV_ApplyLight(QOL_NV_State());
});

OnModDrawEnd(function() {
    if (!QOL_Enabled("night_vision")) return;
    var _s = QOL_NV_State();
    QOL_NV_SubmitTooltip(_s);
});

OnModDrawGUIEnd(function() {
    var _vision = QOL_Enabled("night_vision"), _pickup = QOL_Enabled("auto_pickup");
    if (_vision) {
        var _v = QOL_NV_State();
        QOL_NV_RestoreLight(_v);
        QOL_NV_RestoreInput(_v);
        _vision = _v.visible;
    }
    if (_pickup) {
        var _a = QOL_AP_State();
        QOL_NV_RestoreInput(_a);
        _pickup = _a.visible;
    }
    // The map or a menu may have opened after Update. Check once for the whole strip.
    if ((!_vision && !_pickup) || !QOL_NV_Visible()) return;
    if (_vision) QOL_NV_DrawIcon(_v.eyeDraw, _v.enabled);
    if (_pickup) QOL_AP_DrawButton(_a);
});
