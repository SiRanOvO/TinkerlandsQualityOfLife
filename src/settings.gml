function QOL_Setting(_id, _name, _description, _default) {
    return {id: _id, name: _name, description: _description, enabled: _default};
}

function QOL_EnsureChineseGlyphs(_s) {
    var _fonts = variable_global_get("__FONTS"), _locale = variable_global_get("__LANG_ENUM");
    if (_s.chineseFont == _fonts.normal && _s.fontLocale == _locale && _s.fontRevision == _s.revision) return;
    var _text = "@CHINESE_GLYPHS@";
    for (var _i = 0; _i < array_length(_s.providers); _i++) {
        var _p = _s.providers[_i];
        _text += _p.name[1];
        if (variable_struct_exists(_p, "shortName")) _text += _p.shortName[1];
        for (var _j = 0; _j < array_length(_p.options); _j++) {
            _text += _p.options[_j].name[1] + _p.options[_j].description[1];
        }
    }
    var _ensure = method(undefined, asset_get_index("font_ttf_ensure"));
    _ensure(_text, _fonts.normalString);
    _s.chineseFont = _fonts.normal;
    _s.fontLocale = _locale;
    _s.fontRevision = _s.revision;
}

function QOL_Model() {
    if (variable_global_exists("__SIRAN_QOL_STATE")) return variable_global_get("__SIRAN_QOL_STATE");
    var _questText = {label: "刷新任务", help: "刷新当前 NPC 的任务，原任务进度会清空。",
        unavailable: "当前没有其他可用任务"};
    var _entries = [
        QOL_Setting("target_reforge", ["Target Reforge", "更好的重铸"], ["Repeat reforging until the selected affix rolls.", "自动重铸，命中所选词条时停止。"], true),
        QOL_Setting("fisherman_table", ["Fisherman Table", "替换渔夫家具为桌子"], ["Allow the Fisherman to move in with a regular table.", "渔夫入住只需普通桌子，其他条件不变。"], true),
        QOL_Setting("five_gift_amity", ["Five Gift Amity", "NPC送礼简化"], ["Each accepted gift adds one fifth of maximum amity.", "每次送礼增加五分之一的好感上限。"], true),
        QOL_Setting("map_auto_explore", ["Map Auto Explore", "地图自动探索"], ["Reveal the current region; disabling keeps explored areas.", "自动探索当前区域；关闭后保留已探索地图。"], false),
        QOL_Setting("movable_waypoints", ["Movable Waypoints", "可移动路标"], ["Disabling prevents dismantling; carried waypoints stay usable.", "关闭后不能拆路标，已有路标仍可放置。"], true),
        QOL_Setting("night_vision", ["Night Vision", "夜视"], ["Show the Night Vision toggle beside the minimap.", "在小地图旁显示夜视开关。"], true),
        QOL_Setting("quest_refresh", ["NPC Quest Refresh", _questText.label], ["Replace the current repeatable quest with a different eligible one.", _questText.help], false),
        QOL_Setting("phoenix_phasing", ["Phoenix Mount Phasing", "凤凰坐骑虚化"], ["Day and Night Phoenixes ignore terrain slowdowns and pass through obstacles except walls.", "白昼凤凰和暗夜凤凰可穿过非墙障碍，免受水域等地形减速影响。"], false),
        QOL_Setting("gps", ["GPS", "GPS"], ["Track entities, place map pins and navigate to one selected target.", "显示实体雷达、管理地图标记，并指引前往一个选中目标。"], false),
        QOL_Setting("auto_pickup", ["Auto Pickup Range Adjustment", "自动拾取范围修改"], ["Use the backpack button beside the minimap to change auto pickup in singleplayer.", "单人游戏中点击小地图旁的背包按钮切换自动拾取范围。"], false),
        QOL_Setting("main_island_banners", ["Banner Range Adjustment", "旗帜生效范围修改"], ["A monster banner blocks matching natural spawns across this save's islands, without affecting statues.", "任意岛放下一面怪物旗帜，就阻止对应怪物在本存档各岛自然生成，不影响雕像。"], true),
        QOL_Setting("chest_monster_fuel", ["Fuel Machine Chest Supply", "自动燃料取用"], ["Use Monster Fuel from chests within three tiles of a wired Fuel Machine.", "燃料机可自动取用三格内箱子的怪物燃料。"], true),
        QOL_Setting("penguin_interest", ["Restore Penguin Interest", "恢复企鹅利率"], ["Earn interest on your full vault balance without the 10 gold payout cap.", "按金库实际存款计息，取消每次最多领取 10 金币的限制。"], true),
        QOL_Setting("recipes_preview", ["Recipes Preview", "图鉴预览"], ["Preview locked Codex entries, recipes, island rewards and Bard songs without unlocking them.", "预览图鉴、配方、岛屿收集奖励和吟游诗人曲目，保留原版解锁条件。"], true),
        QOL_Setting("perfect_pitch", ["Perfect Pitch", "绝对音感"], ["No rests. 50% wider window. Tap slow instruments up to 4/s.", "乐器假拍变真拍，判定时间延长 50%。慢速乐器连点可达每秒 4 次。"], true)
    ];
    var _byId = {};
    ini_open("sirans_qol.ini");
    for (var _i = 0; _i < array_length(_entries); _i++) {
        var _entry = _entries[_i];
        _entry.enabled = ini_read_real("features", _entry.id, _entry.enabled) != 0;
        variable_struct_set(_byId, _entry.id, _entry);
    }
    ini_close();
    var _s = {entries: _entries, byId: _byId, questText: _questText, providers: [], conflicts: [], controller: undefined, revision: 0,
        menuIndex: -1, language: -1, chineseFont: -1, fontLocale: -1, fontRevision: -1, menuRevision: -1,
        tabPage: 0, selected: 0, optionOffset: 0, groups: [], values: [],
        integerSlider: undefined, sliderDrag: undefined,
        focus: -1, focusedInput: false, hover: -1, mouseX: -1, mouseY: -1,
        tooltipRow: -1, tooltipFocus: false, tooltipAt: 0};
    variable_global_set("__SIRAN_QOL_STATE", _s);
    return _s;
}

function QOL_Save(_entry, _value) {
    ini_open("sirans_qol.ini");
    ini_write_real("features", _entry.id, _value ? 1 : 0);
    ini_close();
    _entry.enabled = _value;
}

function QOL_Conflicts() {
    var _names = {"TargetReforge@main": "TargetReforge", "FishermanTable@main": "FishermanTable",
        "FiveGiftAmity@main": "FiveGiftAmity", "MapAutoExplore@MapAutoExplore": "Map Auto Explore",
        "MovableWaypoints@main": "Movable Waypoints", "NightVision@main": "NightVision"};
    var _found = [];
    var _scripts = variable_global_get("__DB_SCRIPT"), _key = variable_global_get("__STR_E_SCRIPT_DATA").key;
    for (var _i = 0; _i < array_length(_scripts); _i++) {
        var _row = _scripts[_i];
        if (!is_array(_row) || array_length(_row) <= _key || !is_string(_row[_key])) continue;
        if (!variable_struct_exists(_names, _row[_key])) continue;
        var _name = variable_struct_get(_names, _row[_key]);
        array_push(_found, _name);
    }
    return _found;
}

function QOL_HasConflict() {
    return array_length(variable_global_get("__SIRAN_QOL_STATE").conflicts) > 0;
}

function QOL_Enabled(_key) {
    // The first OnModLoad initializes this model before any feature hooks run.
    var _s = variable_global_get("__SIRAN_QOL_STATE");
    if (array_length(_s.conflicts) > 0) return false;
    var _entry = variable_struct_get(_s.byId, _key);
    return !is_undefined(_entry) && _entry.enabled;
}

function QOL_MigrateVisualSettings() {
    ini_open("sirans_qol.ini");
    var _done = ini_read_real("migration", "night_vision", 0) != 0;
    ini_close();
    if (_done) return;
    ini_open("night_vision.ini");
    var _night = ini_read_real("NightVision", "enabled", 1);
    ini_close();
    ini_open("sirans_qol.ini");
    ini_write_real("NightVision", "enabled", _night);
    ini_write_real("migration", "night_vision", 1);
    ini_close();
}

function QOL_IsIntegerOption(_row) { return variable_struct_get(_row, "kind") == "integer"; }

function QOL_IntegerMaximum(_row) {
    return variable_struct_exists(_row, "maximum") ? _row.maximum : 100;
}

function QOL_RegisterProvider(_provider) {
    if (!is_struct(_provider) || !variable_struct_exists(_provider, "id")
        || !variable_struct_exists(_provider, "name") || !variable_struct_exists(_provider, "options")) return false;
    if (!is_string(_provider.id) || _provider.id == "" || !is_array(_provider.name)
        || array_length(_provider.name) != 3 || !is_array(_provider.options)
        || array_length(_provider.options) == 0) return false;
    if (variable_struct_exists(_provider, "shortName")) {
        if (!is_array(_provider.shortName) || array_length(_provider.shortName) != 3) return false;
        for (var _i = 0; _i < 3; _i++) if (!is_string(_provider.shortName[_i])) return false;
    }
    var _model = QOL_Model();
    for (var _i = 0; _i < array_length(_model.providers); _i++) {
        if (_model.providers[_i].id == _provider.id) return false;
    }
    var _keys = {};
    for (var _i = 0; _i < array_length(_provider.options); _i++) {
        var _row = _provider.options[_i];
        if (!is_struct(_row) || !variable_struct_exists(_row, "id")
            || !variable_struct_exists(_row, "name") || !variable_struct_exists(_row, "description")
            || !variable_struct_exists(_row, "read") || !variable_struct_exists(_row, "write")) return false;
        if (!is_string(_row.id) || _row.id == "" || variable_struct_exists(_keys, _row.id)
            || !is_array(_row.name) || array_length(_row.name) != 3
            || !is_array(_row.description) || array_length(_row.description) != 3) return false;
        if (variable_struct_exists(_row, "kind")) {
            if (!QOL_IsIntegerOption(_row)) return false;
            var _min = variable_struct_get(_row, "minimum"), _max = QOL_IntegerMaximum(_row);
            if (!is_numeric(_min) || !is_numeric(_max) || floor(_min) != _min || floor(_max) != _max || _min >= _max) return false;
        }
        variable_struct_set(_keys, _row.id, true);
    }
    array_push(_model.providers, _provider);
    _model.revision += 1;
    return true;
}

OnModLoad(function() {
    var _s = QOL_Model();
    _s.conflicts = QOL_Conflicts();
    if (!QOL_HasConflict()) QOL_MigrateVisualSettings();
    variable_global_set("__SIRAN_MOD_SETTINGS", {version: 1, integerOptions: true, register: QOL_RegisterProvider});
});
