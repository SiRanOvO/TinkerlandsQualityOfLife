// Night Vision 1.0.1 -- Tinkerlands' official GML mod runtime.
// Full ambient light is scoped to rendering; world time keeps running normally.

function NV_LoadSetting() {
    ini_open("night_vision.ini");
    var _enabled = ini_read_real("NightVision", "enabled", 1) != 0;
    ini_close();
    return _enabled;
}

function NV_State() {
    if (variable_global_exists("__NightVisionState")) return variable_global_get("__NightVisionState");
    var _enabled = NV_LoadSetting();
    var _s = {enabled: _enabled, visible: false, hovered: false, held: false,
        previousDown: false, rect: [0, 0, 0, 0], scale: 1, light: undefined,
        lightSaved: false, oldAmbient: 0, lowPlayer: noone, oldLowLight: undefined,
        shielded: false, savedInput: [],
        icon: asset_get_index("sprItemAccesoryEyeOfTruth"),
        mapIcon: asset_get_index("sprGUIIngameIconMap"),
        setTooltip: method(undefined, asset_get_index("set_tooltip"))};
    variable_global_set("__NightVisionState", _s);
    return _s;
}

function NV_SetEnabled(_s, _enabled) {
    if (_s.enabled == _enabled) return;
    _s.enabled = _enabled;
    ini_open("night_vision.ini");
    ini_write_real("NightVision", "enabled", _enabled ? 1 : 0);
    ini_close();
}

function NV_Label(_enabled) {
    var _language = "english";
    if (variable_global_exists("__LANG_ENUM") && variable_global_exists("__ALL_LANGS__")) {
        var _index = variable_global_get("__LANG_ENUM");
        var _languages = variable_global_get("__ALL_LANGS__");
        if (is_array(_languages) && is_real(_index) && _index >= 0 && _index < array_length(_languages)) {
            _language = _languages[_index];
        }
    }
    if (_language == "chinese_simplified") return _enabled ? "夜视：开" : "夜视：关";
    if (_language == "chinese_traditional") return _enabled ? "夜視：開" : "夜視：關";
    return _enabled ? "Night Vision: ON" : "Night Vision: OFF";
}

function NV_Visible() {
    if (!instance_exists(MY_PLAYER)) return false;
    if (is_struct(MINIMAP) && MINIMAP.fullscreen) return false;
    if (variable_global_exists("__PAUSE_ENTITIES") && variable_global_get("__PAUSE_ENTITIES")) return false;
    if (variable_global_exists("__DEBUG")) {
        var _debug = variable_global_get("__DEBUG");
        if (is_struct(_debug) && variable_struct_exists(_debug, "guiEnabled") && !_debug.guiEnabled) return false;
    }
    // Keep the existing menus' pointer handling and layout intact.
    var _menus = ["objGUIReforgeController", "objGUIMenuController", "objGUIMapChartController"];
    for (var _i = 0; _i < array_length(_menus); _i++) {
        var _object = asset_get_index(_menus[_i]);
        if (_object != -1 && instance_exists(_object)) return false;
    }
    return true;
}

function NV_Layout(_s, _gw, _gh) {
    var _scale = GUI_SCALE;
    if (!is_real(_scale) || _scale <= 0) _scale = _gh / 360;
    _scale = clamp(_scale, 1, min(_gw / 180, _gh / 150));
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
    var _y = round((6 + _mapCenterY) * _scale);
    _s.rect = [_x, _y, _x + _w, _y + _h];
}

function NV_Cached(_key) {
    if (!variable_global_exists(_key)) return false;
    return variable_global_get(_key);
}

function NV_ReadInput() {
    var _x = device_mouse_x_to_gui(0);
    var _y = device_mouse_y_to_gui(0);
    var _pressed = mouse_check_button_pressed(mb_left);
    var _down = mouse_check_button(mb_left);
    var _cachedPressed = NV_Cached("__K_MENU_LEFT_CLICK_PRESSED");
    var _cachedDown = NV_Cached("__K_MENU_LEFT_CLICK");
    var _focus = window_has_focus();
    return {x: _x, y: _y, pressed: _pressed || _cachedPressed, down: _down || _cachedDown, focused: _focus};
}

function NV_InputKeys() {
    return ["__MOUSE_WINDOW_X__", "__MOUSE_WINDOW_Y__", "__K_MENU_LEFT_CLICK",
        "__K_MENU_LEFT_CLICK_PRESSED", "__K_MENU_LEFT_CLICK_RELEASED",
        "__K_MENU_RIGHT_CLICK", "__K_MENU_RIGHT_CLICK_PRESSED", "__K_MENU_RIGHT_CLICK_RELEASED",
        "__K_USE_ITEM", "__K_USE_ITEM_PRESSED", "__K_USE_ITEM_RELEASED",
        "__K_USE_ITEM_ALT", "__K_USE_ITEM_ALT_PRESSED", "__K_USE_ITEM_ALT_RELEASED"];
}

function NV_BlockInput(_s) {
    if (_s.shielded) return;
    var _keys = NV_InputKeys();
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

function NV_RestoreInput(_s) {
    if (!_s.shielded) return;
    var _keys = NV_InputKeys();
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _saved = _s.savedInput[_i];
        if (_saved.exists) variable_global_set(_keys[_i], _saved.value);
    }
    _s.shielded = false;
}

// A press toggles once; a held click remains captured even after leaving the button.
function NV_Frame(_s, _input, _visible, _gw, _gh) {
    NV_Layout(_s, _gw, _gh);
    _s.visible = _visible;
    var _r = _s.rect;
    _s.hovered = _visible && _input.focused && _input.x >= _r[0] && _input.x <= _r[2]
        && _input.y >= _r[1] && _input.y <= _r[3];
    var _capture = _s.held;
    if (!_visible || !_input.focused) {
        _s.held = false;
        _s.previousDown = _input.down;
        return _capture;
    }
    if (_s.hovered && _input.pressed && !_s.previousDown) {
        NV_SetEnabled(_s, !_s.enabled);
        _s.held = true;
    }
    _capture = _capture || _s.held || _s.hovered;
    if (!_input.down) _s.held = false;
    _s.previousDown = _input.down;
    return _capture;
}

function NV_RestoreLight(_s) {
    if (instance_exists(_s.lowPlayer)) {
        _s.lowPlayer.lightRadius = _s.oldLowLight[0];
        _s.lowPlayer.lightColor = _s.oldLowLight[1];
        _s.lowPlayer.emitLight = _s.oldLowLight[2];
    }
    _s.lowPlayer = noone;
    NV_RestoreAmbient(_s);
}

function NV_RestoreAmbient(_s) {
    if (!_s.lightSaved) return;
    if (is_struct(_s.light) && !_s.light.__freed) _s.light.SetAmbientColor(_s.oldAmbient);
    _s.lightSaved = false;
    _s.light = undefined;
}

function NV_PrepareLowSpec(_s) {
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

function NV_ApplyLight(_s) {
    NV_RestoreAmbient(_s);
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

function NV_Draw(_s) {
    if (!_s.visible || !NV_Visible()) return;
    var _r = _s.rect;
    var _w = _r[2] - _r[0];
    var _h = _r[3] - _r[1];
    var _oldColor = draw_get_color();
    var _oldAlpha = draw_get_alpha();
    draw_set_color(c_white);
    draw_set_alpha(1);
    var _iw = sprite_get_width(_s.icon);
    var _ih = sprite_get_height(_s.icon);
    var _iconScale = 16 * _s.scale / max(_iw, _ih);
    var _ix = round(_r[0] + (_w - _iw * _iconScale) / 2 + sprite_get_xoffset(_s.icon) * _iconScale);
    var _iy = round(_r[1] + (_h - _ih * _iconScale) / 2 + sprite_get_yoffset(_s.icon) * _iconScale);
    var _shadow = make_color_rgb(24, 15, 30);
    var _shadowOffset = max(1, round(_s.scale));
    draw_sprite_ext(_s.icon, 0, _ix + _shadowOffset, _iy + _shadowOffset,
        _iconScale, _iconScale, 0, _shadow, _s.enabled ? 0.7 : 0.4);
    draw_sprite_ext(_s.icon, 0, _ix, _iy, _iconScale, _iconScale, 0, c_white, _s.enabled ? 1 : 0.55);
    draw_set_color(_oldColor);
    draw_set_alpha(_oldAlpha);
}

function NV_SubmitTooltip(_s) {
    if (!_s.visible || !_s.hovered || !NV_Visible()) return;
    var _r = _s.rect;
    // Native toolbar tooltips sit to the left, with right-aligned text.
    // Submit before Draw GUI: objGUIIngameController draws the native purple
    // capsule in GUI End and clears it each frame, including after hover ends.
    var _label = "[fa_right]" + NV_Label(_s.enabled);
    var _x = (_r[0] + _r[2]) / 2 - 20 * _s.scale;
    var _y = (_r[1] + _r[3]) / 2;
    _s.setTooltip(_label, _x, _y);
}

OnModLoad(function() {
    NV_State();
    show_debug_message("NightVision: loaded 1.0.1");
});

OnModUpdate(function() {
    var _s = NV_State();
    NV_RestoreLight(_s);
    NV_RestoreInput(_s);
    var _input = NV_ReadInput();
    var _visible = NV_Visible();
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _capture = NV_Frame(_s, _input, _visible, _gw, _gh);
    if (_capture) NV_BlockInput(_s);
    NV_PrepareLowSpec(_s);
});

OnModDraw(function() {
    var _s = NV_State();
    NV_ApplyLight(_s);
});

OnModDrawEnd(function() {
    var _s = NV_State();
    NV_SubmitTooltip(_s);
});

OnModDrawGUIEnd(function() {
    var _s = NV_State();
    NV_RestoreLight(_s);
    NV_RestoreInput(_s);
    NV_Draw(_s);
});
