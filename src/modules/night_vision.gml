// Night Vision 1.1.0 -- Tinkerlands' official GML mod runtime.
// Full ambient light is scoped to rendering; world time keeps running normally.

function QOL_NV_LoadSetting(_key, _default) {
    ini_open("sirans_qol.ini");
    var _enabled = ini_read_real("NightVision", _key, _default) != 0;
    ini_close();
    return _enabled;
}

function QOL_NV_State() {
    if (variable_global_exists("__QoLNightVisionState")) return variable_global_get("__QoLNightVisionState");
    var _enabled = QOL_NV_LoadSetting("enabled", 1);
    var _cables = QOL_NV_LoadSetting("show_cables", 1);
    var _s = {enabled: _enabled, showCables: _cables, cableAvailable: false, hiddenCableBuffs: [],
        cableBuffPlayer: noone, originalPlayerBuffs: undefined,
        visible: false, hovered: 0, held: false, layoutWidth: -1, layoutHeight: -1,
        previousDown: false, rect: [0, 0, 0, 0], cableRect: [0, 0, 0, 0], scale: 1, light: undefined,
        lightSaved: false, oldAmbient: 0, lowPlayer: noone, oldLowLight: undefined,
        shielded: false, savedInput: [],
        icon: asset_get_index("sprItemAccesoryEyeOfTruth"),
        cableIcon: asset_get_index("sprItemWireRed"),
        equipmentItems: method(undefined, asset_get_index("container_get_item_list")),
        activeInventoryItems: method(undefined, asset_get_index("_get_active_on_inventory_item_list")),
        hasBuff: method(undefined, asset_get_index("entity_buff_ongoing")),
        mapIcon: asset_get_index("sprGUIIngameIconMap"),
        setTooltip: method(undefined, asset_get_index("set_tooltip"))};
    variable_global_set("__QoLNightVisionState", _s);
    return _s;
}

function QOL_NV_SetEnabled(_s, _enabled) {
    if (_s.enabled == _enabled) return;
    _s.enabled = _enabled;
    QOL_NV_SaveSetting("enabled", _enabled);
}

function QOL_NV_SaveSetting(_key, _enabled) {
    ini_open("sirans_qol.ini");
    ini_write_real("NightVision", _key, _enabled ? 1 : 0);
    ini_close();
}

function QOL_NV_Label(_enabled, _cables, _available) {
    var _chinese = QOL_Language() == 1;
    if (_cables) {
        if (!_available) {
            if (_chinese) return "缆线：当前无法查看";
            return "Cables: Cable vision unavailable";
        }
        if (_chinese) return _enabled ? "缆线：显示" : "缆线：隐藏";
        return _enabled ? "Cables: ON" : "Cables: OFF";
    }
    if (_chinese) return _enabled ? "夜视：开" : "夜视：关";
    return _enabled ? "Night Vision: ON" : "Night Vision: OFF";
}

function QOL_NV_CableAvailable(_s) {
    var _player = MY_PLAYER;
    return instance_exists(_player) && _s.hasBuff(_player, E_BUFFS.cable_vision);
}

function QOL_NV_WithoutCableBuff(_buffs) {
    var _remaining = [];
    for (var _i = 0; _i < array_length(_buffs); _i++) {
        var _buff = _buffs[_i];
        if (_buff[0] != E_BUFFS.cable_vision) array_push(_remaining, _buff);
    }
    if (array_length(_remaining) != array_length(_buffs)) return _remaining;
    return undefined;
}

function QOL_NV_MaskItemCableBuff(_s, _item, _key) {
    if (_item == 0 || is_undefined(_item)) return;
    var _buffs = ds_map_find_value(_item, _key);
    if (!is_array(_buffs)) return;
    var _remaining = QOL_NV_WithoutCableBuff(_buffs);
    if (is_undefined(_remaining)) return;
    array_push(_s.hiddenCableBuffs, {item: _item, key: _key, buffs: _buffs});
    ds_map_replace(_item, _key, _remaining);
}

function QOL_NV_HideCableOverlay(_s) {
    var _player = MY_PLAYER;
    // Mirror the sources used by the native world renderer's cable-vision check.
    var _equipment = _s.equipmentItems(_player.equipmentContainer);
    for (var _i = 0; _i < ds_list_size(_equipment); _i++) {
        var _item = ds_list_find_value(_equipment, _i);
        QOL_NV_MaskItemCableBuff(_s, _item, E_ITEM_DATA.buff_list);
        QOL_NV_MaskItemCableBuff(_s, _item, E_ITEM_DATA.set_buff);
    }
    var _inventory = _s.activeInventoryItems();
    for (var _i = 0; _i < array_length(_inventory); _i++) {
        QOL_NV_MaskItemCableBuff(_s, _inventory[_i], E_ITEM_DATA.buff_list);
    }
    var _remaining = QOL_NV_WithoutCableBuff(_player.buffs);
    if (!is_undefined(_remaining)) {
        _s.cableBuffPlayer = _player;
        _s.originalPlayerBuffs = _player.buffs;
        _player.buffs = _remaining;
    }
}

function QOL_NV_RestoreCableBuffs(_s) {
    for (var _i = 0; _i < array_length(_s.hiddenCableBuffs); _i++) {
        var _record = _s.hiddenCableBuffs[_i];
        ds_map_replace(_record.item, _record.key, _record.buffs);
    }
    if (array_length(_s.hiddenCableBuffs) > 0) _s.hiddenCableBuffs = [];
    if (instance_exists(_s.cableBuffPlayer)) {
        _s.cableBuffPlayer.buffs = _s.originalPlayerBuffs;
        _s.cableBuffPlayer = noone;
        _s.originalPlayerBuffs = undefined;
    }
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
    // Use the native toolbar's centre-to-centre pitch, vertically.
    var _cableY = round(_top + 18 * _scale);
    _s.cableRect = [_x, _cableY, _x + _w, _cableY + _h];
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
    QOL_NV_Layout(_s, _gw, _gh);
    _s.visible = _visible;
    _s.hovered = 0;
    var _capture = _s.held;
    if (!_visible || !_input.focused) {
        _s.held = false;
        _s.previousDown = _input.down;
        return _capture;
    }
    if (QOL_NV_Hit(_input, _s.rect)) _s.hovered = 1;
    else if (QOL_NV_Hit(_input, _s.cableRect)) _s.hovered = 2;
    if (_s.hovered != 0 && _input.pressed && !_s.previousDown) {
        if (_s.hovered == 1) QOL_NV_SetEnabled(_s, !_s.enabled);
        else if (_s.cableAvailable) {
            _s.showCables = !_s.showCables;
            QOL_NV_SaveSetting("show_cables", _s.showCables);
        }
        _s.held = true;
    }
    _capture = _capture || _s.held || _s.hovered != 0;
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

function QOL_NV_Draw(_s) {
    if (!_s.visible || !QOL_NV_Visible()) return;
    var _oldColor = draw_get_color();
    var _oldAlpha = draw_get_alpha();
    draw_set_color(c_white);
    draw_set_alpha(1);
    QOL_NV_DrawIcon(_s.rect, _s.icon, _s.scale, _s.enabled);
    QOL_NV_DrawIcon(_s.cableRect, _s.cableIcon, _s.scale, _s.cableAvailable && _s.showCables);
    draw_set_color(_oldColor);
    draw_set_alpha(_oldAlpha);
}

function QOL_NV_DrawSplitIconLayer(_icon, _width, _height, _x, _y, _scale, _colour, _bright, _dim) {
    // Split source pixels along the rising diagonal, without blending one half over the other.
    for (var _row = 0; _row < _height; _row++) {
        var _cut = round(_width * (1 - (_row + 0.5) / _height));
        var _dstY = _y + _row * _scale;
        if (_cut > 0) draw_sprite_part_ext(_icon, 0, 0, _row, _cut, 1, _x, _dstY, _scale, _scale, _colour, _bright);
        if (_cut < _width) draw_sprite_part_ext(_icon, 0, _cut, _row, _width - _cut, 1,
            _x + _cut * _scale, _dstY, _scale, _scale, _colour, _dim);
    }
}

function QOL_NV_DrawIcon(_r, _icon, _scale, _enabled, _diagonal = false) {
    var _iw = sprite_get_width(_icon);
    var _ih = sprite_get_height(_icon);
    var _iconScale = 16 * _scale / max(_iw, _ih);
    var _ix = round((_r[0] + _r[2] - _iw * _iconScale) / 2 + sprite_get_xoffset(_icon) * _iconScale);
    var _iy = round((_r[1] + _r[3] - _ih * _iconScale) / 2 + sprite_get_yoffset(_icon) * _iconScale);
    var _shadow = make_color_rgb(24, 15, 30);
    var _shadowOffset = max(1, round(_scale));
    if (_diagonal) {
        var _left = _ix - sprite_get_xoffset(_icon) * _iconScale;
        var _top = _iy - sprite_get_yoffset(_icon) * _iconScale;
        QOL_NV_DrawSplitIconLayer(_icon, _iw, _ih, _left + _shadowOffset, _top + _shadowOffset,
            _iconScale, _shadow, 0.7, 0.4);
        QOL_NV_DrawSplitIconLayer(_icon, _iw, _ih, _left, _top, _iconScale, c_white, 1, 0.55);
        return;
    }
    draw_sprite_ext(_icon, 0, _ix + _shadowOffset, _iy + _shadowOffset,
        _iconScale, _iconScale, 0, _shadow, _enabled ? 0.7 : 0.4);
    draw_sprite_ext(_icon, 0, _ix, _iy, _iconScale, _iconScale, 0, c_white, _enabled ? 1 : 0.55);
}

function QOL_NV_SubmitTooltip(_s) {
    if (!_s.visible || _s.hovered == 0 || !QOL_NV_Visible()) return;
    var _cables = _s.hovered == 2;
    var _r = _cables ? _s.cableRect : _s.rect;
    // Native toolbar tooltips sit to the left, with right-aligned text.
    // Submit before Draw GUI: objGUIIngameController draws the native purple
    // capsule in GUI End and clears it each frame, including after hover ends.
    var _label = "[fa_right]" + QOL_NV_Label(_cables ? _s.showCables : _s.enabled, _cables, _s.cableAvailable);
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
    show_debug_message("NightVision: loaded 1.1.0");
});

OnModUpdate(function() {
    if (!QOL_Enabled("night_vision")) return;
    var _s = QOL_NV_State();
    QOL_NV_RestoreLight(_s);
    QOL_NV_RestoreInput(_s);
    _s.cableAvailable = QOL_NV_CableAvailable(_s);
    var _input = QOL_NV_ReadInput();
    var _visible = QOL_NV_Visible();
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _capture = QOL_NV_Frame(_s, _input, _visible, _gw, _gh);
    if (_capture) QOL_NV_BlockInput(_s);
    QOL_NV_PrepareLowSpec(_s);
});

OnModDraw(function() {
    if (!QOL_Enabled("night_vision")) return;
    var _s = QOL_NV_State();
    QOL_NV_ApplyLight(_s);
    // World Draw End reads the native cable-vision effect before compositing
    // its native overlay. Hide only that effect, and only for world rendering.
    _s.cableAvailable = QOL_NV_CableAvailable(_s);
    if (_s.cableAvailable && !_s.showCables) QOL_NV_HideCableOverlay(_s);
});

OnModDrawEnd(function() {
    if (!QOL_Enabled("night_vision")) return;
    var _s = QOL_NV_State();
    QOL_NV_SubmitTooltip(_s);
});

OnModDrawGUI(function() {
    if (!QOL_Enabled("night_vision")) return;
    QOL_NV_RestoreCableBuffs(QOL_NV_State());
});

OnModDrawGUIEnd(function() {
    if (!QOL_Enabled("night_vision")) return;
    var _s = QOL_NV_State();
    QOL_NV_RestoreLight(_s);
    QOL_NV_RestoreInput(_s);
    QOL_NV_Draw(_s);
});
