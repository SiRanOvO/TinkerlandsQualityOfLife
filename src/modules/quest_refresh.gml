function QOL_QR_InPool(_pool, _questID) {
    for (var _i = 0; _i < array_length(_pool); _i++) {
        if (_pool[_i][0] == _questID) return true;
    }
    return false;
}

function QOL_QR_Context() {
    var _dialogue = instance_find(asset_get_index("objGUINPCController"), 0);
    if (!instance_exists(_dialogue) || !instance_exists(_dialogue.npc) || _dialogue.afterFrame < 2) return undefined;

    var _npc = _dialogue.npc.npcID;
    var _get = method(undefined, asset_get_index("npc_get_quest"));
    var _quest = _get(_npc);
    if (!is_struct(_quest) || _quest.completed) return undefined;
    var _pool = variable_global_get("__DB_NPC")[_npc][E_NPC_DATA.quests];
    if (!is_array(_pool) || array_length(_pool) < 2 || !QOL_QR_InPool(_pool, _quest.questID)) return undefined;

    // Match the native quest widget, not its localized label or the NPC's other options.
    for (var _i = 0; _i < array_length(_dialogue.options); _i++) {
        var _option = _dialogue.options[_i];
        if (_option[2] == asset_get_index("sprGUIIngameIconQuest") && is_struct(_option[3])
            && variable_struct_exists(_option[3], "extraCallback")
            && is_undefined(_option[3].extraCallback)) {
            return {dialogue: _dialogue, npc: _npc, quest: _quest, pool: _pool};
        }
    }
    return undefined;
}

function QOL_QR_Replace(_ctx) {
    var _choose = method(undefined, asset_get_index("npc_quest_choose"));
    var _old = _ctx.quest;
    for (var _n = 0; _n < array_length(_ctx.pool); _n++) {
        var _next = _choose(_ctx.npc);
        if (_next == _old.questID || !QOL_QR_InPool(_ctx.pool, _next)) continue;
        var _constructor = method(undefined, asset_get_index("Quest"));
        var _replacement = new _constructor(_next, _ctx.npc);
        var _active = variable_global_get("__QUESTS");
        for (var _i = 0; _i < array_length(_active); _i++) {
            if (_active[_i] != _old) continue;
            _active[_i] = _replacement;
            variable_global_set("__QUESTS", _active);
            _ctx.dialogue.text = variable_global_get("__DB_QUEST")[_next][variable_global_get("__STR_E_QUEST_DATA").description];
            return true;
        }
        return false;
    }
    return false;
}

function QOL_QR_ButtonRect(_quest) {
    var _scale = GUI_SCALE;
    var _targets = _quest.get_targets_as_array();
    var _rewards = variable_global_get("__DB_QUEST")[_quest.questID][variable_global_get("__STR_E_QUEST_DATA").reward];
    // The native centred stack shifts up by half a 16-unit row for each target/reward row.
    var _extraRows = array_length(_targets) + array_length(_rewards) - 3;
    var _abandon = asset_get_index("sprGUIIngameContractAbandon");
    // Keep the native icon's fractional GUI column until the window is rasterized.
    var _x = display_get_gui_width() / 2 + 151.75 * _scale;
    var _y = display_get_gui_height() / 2 + (22 - 8 * _extraRows) * _scale;
    return [_x - sprite_get_xoffset(_abandon) * _scale, _y - sprite_get_yoffset(_abandon) * _scale,
        sprite_get_width(_abandon) * _scale, sprite_get_height(_abandon) * _scale];
}

OnModLoad(function() {
    global.__QOL_QuestRefresh = {button: undefined, pressedOn: noone, statusFor: noone,
        sprite: asset_get_index("sprGUIIngameIconRecycle"), setTooltip: method(undefined, asset_get_index("set_tooltip"))};
});

OnModDrawEnd(function() {
    var _state = global.__QOL_QuestRefresh;
    var _ctx = QOL_Enabled("quest_refresh") ? QOL_QR_Context() : undefined;
    if (is_undefined(_ctx)) {
        _state.button = undefined;
        _state.pressedOn = noone;
        _state.statusFor = noone;
        return;
    }
    var _r = QOL_QR_ButtonRect(_ctx.quest);
    _state.button = _r;
    var _mx = variable_global_get("__MOUSE_WINDOW_X__"), _my = variable_global_get("__MOUSE_WINDOW_Y__");
    var _hover = _mx >= _r[0] && _mx < _r[0] + _r[2] && _my >= _r[1] && _my < _r[1] + _r[3];
    if (variable_global_get("__K_MENU_LEFT_CLICK_PRESSED")) {
        _state.pressedOn = _hover ? _ctx.dialogue : noone;
        _state.statusFor = noone;
    }
    if (variable_global_get("__K_MENU_LEFT_CLICK_RELEASED")) {
        if (_hover && _state.pressedOn == _ctx.dialogue && !QOL_QR_Replace(_ctx)) {
            _state.statusFor = _ctx.dialogue;
        }
        _state.pressedOn = noone;
    }
    if (_hover) {
        var _unavailable = _state.statusFor == _ctx.dialogue;
        var _message = _unavailable ? "No other eligible quest found" : "Refresh Quest";
        if (QOL_Language() != 0) {
            var _chinese = QOL_Model().questText;
            _message = _unavailable ? _chinese.unavailable : _chinese.label;
        }
        // Put the native tooltip below the stack so both actions remain visible.
        _state.setTooltip(_message, _mx, _r[1] + _r[3] + 18 * GUI_SCALE);
    } else {
        _state.statusFor = noone;
    }
});

OnModDrawGUIEnd(function() {
    var _state = global.__QOL_QuestRefresh, _r = _state.button;
    if (is_undefined(_r)) return;
    var _filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_sprite_stretched(_state.sprite, 0, _r[0], _r[1], _r[2], _r[3]);
    gpu_set_texfilter(_filter);
});
