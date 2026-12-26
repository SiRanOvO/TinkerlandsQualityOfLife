function QOL_CodexNative(_name) { return method(undefined, asset_get_index(_name)); }

function QOL_CodexItemId(_kind, _row, _item) {
    if (_kind == "cooking") return QOL_DiscoveryNamedId(_item,
        QOL_DiscoveryField(QOL_DiscoveryDB("COOK"), _row, "product"));
    if (_kind == "cube") {
        // The inspector selects a CUBE database row. Only the runtime recipe
        // carries [output, amount, callback, cubeId] after the three grid rows.
        var _cube = QOL_DiscoveryField(QOL_DiscoveryDB("CUBE"), _row, "id");
        var _recipe = variable_global_get("__CUBE_RECIPES")[_cube];
        return QOL_DiscoveryNamedId(_item, _recipe[3][0]);
    }
    return -1;
}

function QOL_CodexHint(_kind, _row) {
    var _owner = global.__QOL_CodexDiscovery, _hint = _owner.hint;
    var _loc = variable_global_get("__LANG_ENUM"), _fish = undefined, _item = undefined, _db = undefined;
    var _known = false, _id = -1, _itemCount = 0;
    var _same = _hint.kind == _kind && _hint.row == _row && _hint.locale == _loc;
    if (_kind == "mobs") {
        var _mobId = QOL_DiscoveryField(QOL_DiscoveryDB("MOB"), _row, "id");
        _known = _owner.dropsUnlocked(_mobId);
    } else if (_kind == "npc") {
        var _npcId = QOL_DiscoveryField(QOL_DiscoveryDB("NPC"), _row, "id");
        _known = _owner.npcUnlocked(_npcId);
    } else if (_kind == "fish") {
        _fish = QOL_DiscoveryDB("FISH");
        var _loot = QOL_DiscoveryField(_fish, _row, "loot", []);
        _known = array_length(_loot) > 0 && _owner.itemKnown(_loot[0][0], false);
        _db = _fish.rows;
    } else if (_kind == "upgrades") {
        _db = variable_global_get("__DB_UPGRADE");
        var _fields = variable_global_get("__STR_E_UPGRADE_DATA");
        // The stock inspector checks the character's upgrade level, not item discovery.
        _known = _owner.hasUpgrade(_row[_fields.upgrade_key]);
    } else {
        _item = QOL_DiscoveryDB("ITEM");
        _db = _item.rows;
        _itemCount = array_length(_db);
        if (_hint.db != _db || _hint.itemCount != _itemCount) _same = false;
        _id = _same ? _hint.item : QOL_CodexItemId(_kind, _row, _item);
        _known = _id <= 0 || (_kind == "cube"
            ? QOL_DiscoveryContains(variable_global_get("__PLAYER_FLAGS").knownCubeRecipes, QOL_DiscoveryField(QOL_DiscoveryDB("CUBE"), _row, "id"))
            : _owner.itemKnown(_id, false));
    }
    // Remember the selected ID even when it yields no hint. Unlock state remains live.
    if (!_same || _hint.db != _db) {
        _hint.kind = _kind; _hint.row = _row; _hint.locale = _loc;
        _hint.db = _db; _hint.item = _id; _hint.itemCount = _itemCount; _hint.text = undefined;
    }
    if (_known) return "";
    if (!is_undefined(_hint.text)) return _hint.text;
    if (_kind == "upgrades") {
        var _key = _row[_fields.key];
        _hint.text = QOL_DiscoveryUpgradeText(_key);
        if (_hint.text == "") {
            // Keep the old item lookup for additional upgrades not in the stock guides.
            _item = QOL_DiscoveryDB("ITEM");
            _id = QOL_DiscoveryNamedId(_item, _key);
            if (_id > 0) _hint.text = QOL_CodexPlaceText(_kind, QOL_DiscoveryRecentItemPlaces(_owner, _id, _item));
        }
        return _hint.text;
    }
    var _places;
    switch (_kind) {
        case "mobs": _places = QOL_DiscoveryEnemyPlaces(_row); break;
        case "npc": _places = QOL_DiscoveryNpcPlace(_row); break;
        case "fish": _places = QOL_DiscoveryFishPlaces(_owner, _fish, QOL_DiscoveryField(_fish, _row, "id")); break;
        default: _places = QOL_DiscoveryRecentItemPlaces(_owner, _id, _item);
    }
    var _label = _kind;
    if (_kind == "fish" && QOL_DiscoveryField(_fish, _row, "is_chest", false)) _label = "item";
    _hint.text = QOL_CodexPlaceText(_label, _places);
    return _hint.text;
}

function QOL_CodexPlaceText(_kind, _places) {
    if (array_length(_places) == 0) return "";
    // The third distinct name is enough to decide whether to show examples.
    var _short = _kind == "upgrades" || _kind == "cube";
    var _names = QOL_DiscoveryNames(_places, _short ? 3 : array_length(_places));
    if (array_length(_names) == 0) return "";
    var _zh = QOL_Language() == 1;
    var _place = _names[0];
    if (_short && array_length(_names) > 2) {
        if (!_zh) return "May be found in places like " + _place + " or " + _names[1] + ".";
        if (_kind == "cube") return "可能在" + _place + "、" + _names[1] + "等地获得";
        return _place + "、" + _names[1] + "等地可能获得这件物品。";
    }
    for (var _i = 1; _i < array_length(_names); _i++) _place += (_zh ? "、" : ", ") + _names[_i];
    switch (_kind) {
        case "mobs": return _zh ? _place + "可能有这个敌人" : "This enemy may appear in " + _place + ".";
        case "npc": return _zh ? _place + "可能遇到这个人" : "You may meet this person in " + _place + ".";
        case "fish": return _zh ? _place + "可能钓到这种鱼" : "You may catch this fish in " + _place + ".";
        default: return _zh ? _place + "可能获得这件物品" : "You may find this item in " + _place + ".";
    }
}

function QOL_CodexClueLines(_text, _scale, _width, _limit = 8) {
    var _lines = [];
    while (_text != "" && (_limit == 0 || array_length(_lines) < _limit)) {
        if (QOL_TextWidth(_text, _scale) <= _width) { array_push(_lines, _text); break; }
        var _low = 1, _high = string_length(_text);
        while (_low < _high) {
            var _mid = ceil((_low + _high) / 2);
            if (QOL_TextWidth(string_copy(_text, 1, _mid), _scale) <= _width) _low = _mid;
            else _high = _mid - 1;
        }
        var _end = _low;
        for (var _i = _end; _i > _end * 0.7; _i--) {
            var _c = string_char_at(_text, _i);
            if (_c == " " || _c == "、") { _end = _i; break; }
        }
        array_push(_lines, string_trim(string_copy(_text, 1, _end)));
        _text = string_trim(string_delete(_text, 1, _end));
    }
    return _lines;
}

function QOL_CodexDrawClue(_gui, _kind, _text) {
    var _scale = _gui._guiScale;
    var _npc = _kind == "npc", _upgrade = _kind == "upgrades";
    var _x = _gui._baseX + 110 * _scale;
    var _y = _gui._baseY - (_npc ? 93 : 41) * _scale;
    var _width = (_npc ? 103 : 124) * _scale;
    var _align = 5, _step = 9;
    if (_npc) _x += 22 * _scale;
    if (_kind == "cooking") {
        _x += 5 * _scale;
        _y = _gui._baseY - 12 * _scale;
        _width = 116 * _scale;
    }
    if (_upgrade) {
        // The native inspector updates the scrollbar extent from the actual
        // description bounds. The unknown text wraps differently per language.
        _x = _gui._baseX + 54 * _scale;
        var _description = _gui.sliderDescription;
        _y = _description.GetValueMax() + 8 * _scale;
        _width = 116 * _scale;
        _align = 4;
        _step = 12;
    }
    var _textScale = 0.9 * _scale, _s = global.__QOL_CodexDiscovery;
    var _cacheKey = _kind + "|" + _text + "|" + string(_scale);
    if (_upgrade) _cacheKey += "|" + string(variable_global_get("__LANG_ENUM"));
    if (_s.layout.key != _cacheKey)
        _s.layout = {key: _cacheKey, lines: QOL_CodexClueLines(_text, _textScale, _width, _upgrade ? 0 : 8)};
    for (var _i = 0; _i < array_length(_s.layout.lines); _i++)
        GUI.DrawText(_x, _y + _i * _step * _scale, _s.layout.lines[_i], _align, c_white, 1, _textScale);
}

function QOL_CodexDrawInspector(_gui, _kind, _original) {
    var _row = _gui.selectedItemData;
    if (!QOL_Enabled("recipes_preview") || !is_array(_row) || is_undefined(_gui._baseX)) return method_call(_original, []);
    var _text = QOL_CodexHint(_kind, _row);
    var _bridge = global.__QOL_DiscoveryNative;
    if (_kind == "upgrades" && _bridge.clues != -1 && _bridge.lastClues) {
        if (_text != "") QOL_EnsureChineseGlyphs(QOL_Model());
        // Feed the hint to the stock description renderer for this draw only.
        _gui.__QOL_LockedUpgradeClue = _text;
        try { method_call(_original, []); }
        catch (_error) {
            _gui.__QOL_LockedUpgradeClue = "";
            throw _error;
        }
        _gui.__QOL_LockedUpgradeClue = "";
        return;
    }
    if (_text == "") return method_call(_original, []);
    if (QOL_Language() == 1) QOL_EnsureChineseGlyphs(QOL_Model());
    if (_kind == "mobs") {
        var _g = variable_global_get("__LANG"), _state = global.__QOL_CodexDiscovery;
        if (_state.langGrid != _g || _state.langLocale != variable_global_get("__LANG_ENUM")) {
            _state.langGrid = _g;
            _state.langLocale = variable_global_get("__LANG_ENUM");
            _state.enemyTextRow = ds_grid_value_y(_g, 0, 0, 0, ds_grid_height(_g) - 1,
                "K_NOTIFICATION_CODEX_DEFEAT_TO_UNLOCK");
        }
        var _k = _state.enemyTextRow;
        if (_k < 0) return method_call(_original, []);
        var _old = ds_grid_get(_g, 1, _k);
        ds_grid_set(_g, 1, _k, _text);
        try { method_call(_original, []); }
        catch (_error) {
            ds_grid_set(_g, 1, _k, _old);
            throw _error;
        }
        ds_grid_set(_g, 1, _k, _old);
        return;
    }
    method_call(_original, []);
    return QOL_CodexDrawClue(_gui, _kind, _text);
}

OnModLoad(function() {
    var _names = ["mobs", "npc", "fish", "cooking", "cube", "upgrades"], _scripts = [];
    for (var _i = 0; _i < array_length(_names); _i++)
        array_push(_scripts, [asset_get_index("codex_content_" + _names[_i] + "_inspector"), _names[_i]]);
    global.__QOL_CodexDiscovery = {guiObject: asset_get_index("objGUICodexController"), scripts: _scripts,
        hint: {kind: "", row: undefined, locale: -1, item: -1, itemCount: 0, db: undefined, text: ""},
        recentItems: {rows: undefined, places: {}, order: [], next: 0}, fishPlaces: undefined, upgradeNames: {},
        bind: QOL_CodexNative("gml_method"), dropsUnlocked: QOL_CodexNative("codex_drops_unlocked"),
        npcUnlocked: QOL_CodexNative("npc_is_unlocked"), itemKnown: QOL_CodexNative("check_known_ingredient"),
        hasUpgrade: QOL_CodexNative("player_has_upgrade"),
        layout: {key: "", lines: []}, langGrid: undefined, langLocale: -1, enemyTextRow: -1};
});

OnModUpdate(function() {
    var _s = global.__QOL_CodexDiscovery, _gui = instance_find(_s.guiObject, 0);
    if (!instance_exists(_gui) || !QOL_Enabled("recipes_preview") || !is_array(_gui.selectedItemData)) return;
    var _original = _gui.contentInspector;
    for (var _i = 0; _i < array_length(_s.scripts); _i++) {
        var _type = _s.scripts[_i];
        if (_original != _type[0]) continue;
        var _scope = {gui: _gui, kind: _type[1], original: method(_gui, _original)};
        _gui.contentInspector = _s.bind(_scope, function() {
            return QOL_CodexDrawInspector(gui, kind, original);
        });
        break;
    }
});
