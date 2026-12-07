function QOL_CodexNative(_name) { return method(undefined, asset_get_index(_name)); }

function QOL_CodexItemId(_kind, _row, _sources) {
    if (_kind == "cooking") return QOL_DiscoveryNamedId(_sources.item,
        QOL_DiscoveryField(QOL_DiscoveryDB("COOK"), _row, "product"));
    if (_kind == "cube" && array_length(_row) > 3 && is_array(_row[3]) && array_length(_row[3]) > 0)
        return QOL_DiscoveryNamedId(_sources.item, _row[3][0]);
    if (_kind == "upgrades") return QOL_DiscoveryNamedId(_sources.item, _row[1]);
    return -1;
}

function QOL_CodexHint(_kind, _row) {
    var _owner = global.__QOL_CodexDiscovery;
    if (is_undefined(_owner.sources)) _owner.sources = QOL_DiscoverySources();
    var _s = _owner.sources, _places = [];
    if (_kind == "mobs") {
        if (_owner.dropsUnlocked(_row[0])) return "";
        _places = variable_struct_get(_s.mobs, string(_row[0])) ?? [];
    } else if (_kind == "npc") {
        if (_owner.npcUnlocked(_row[0])) return "";
        _places = QOL_DiscoveryNpcPlace(_row);
    } else if (_kind == "fish") {
        var _db = QOL_DiscoveryDB("FISH");
        var _loot = QOL_DiscoveryField(_db, _row, "loot", []);
        if (array_length(_loot) > 0 && _owner.itemKnown(_loot[0][0], false)) return "";
        _places = variable_struct_get(_s.fish, string(_row[0])) ?? [];
        if (QOL_DiscoveryField(_db, _row, "is_chest", false)) _kind = "item";
    } else {
        var _item = QOL_CodexItemId(_kind, _row, _s);
        if (_item <= 0 || _owner.itemKnown(_item, false)) return "";
        _places = variable_struct_get(_s.items, string(_item)) ?? [];
    }
    var _names = QOL_DiscoveryNames(_places);
    if (array_length(_names) == 0) return "";
    var _zh = QOL_Language() == 1;
    var _place = _names[0];
    for (var _i = 1; _i < array_length(_names); _i++) _place += (_zh ? "、" : ", ") + _names[_i];
    switch (_kind) {
        case "mobs": return _zh ? _place + "可能有这个敌人" : "This enemy may appear in " + _place + ".";
        case "npc": return _zh ? _place + "可能遇到这个人" : "You may meet this person in " + _place + ".";
        case "fish": return _zh ? _place + "可能钓到这种鱼" : "You may catch this fish in " + _place + ".";
        default: return _zh ? _place + "可能获得这件物品" : "You may find this item in " + _place + ".";
    }
}

function QOL_CodexClueLines(_text, _scale, _width) {
    var _lines = [];
    while (_text != "" && array_length(_lines) < 8) {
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
    var _npc = _kind == "npc", _description = _kind == "cooking" || _kind == "upgrades";
    var _centerX = _gui._baseX + 110 * _scale;
    var _top = _gui._baseY - (_npc ? 100 : 48) * _scale;
    var _width = (_npc ? 103 : 124) * _scale;
    if (_npc) _centerX += 22 * _scale;
    if (_description) {
        _centerX += 5 * _scale;
        _top = _gui._baseY - 19 * _scale;
        _width = 116 * _scale;
    }
    var _textScale = 0.9 * _scale, _s = global.__QOL_CodexDiscovery;
    var _cacheKey = _kind + "|" + _text + "|" + string(_scale);
    if (_s.layout.key != _cacheKey) _s.layout = {key: _cacheKey, lines: QOL_CodexClueLines(_text, _textScale, _width)};
    for (var _i = 0; _i < array_length(_s.layout.lines); _i++)
        GUI.DrawText(_centerX, _top + (7 + _i * 9) * _scale, _s.layout.lines[_i], 5, c_white, 1, _textScale);
}

function QOL_CodexDrawInspector(_gui, _kind, _original) {
    var _row = _gui.selectedItemData;
    if (QOL_HasConflict() || !is_array(_row) || is_undefined(_gui._baseX)) return method_call(_original, []);
    var _text = QOL_CodexHint(_kind, _row);
    if (_text == "") return method_call(_original, []);
    QOL_EnsureChineseGlyphs(QOL_Model());
    if (_kind == "mobs") {
        var _g = variable_global_get("__LANG"), _state = global.__QOL_CodexDiscovery;
        var _key = "K_NOTIFICATION_CODEX_DEFEAT_TO_UNLOCK";
        if (_state.langGrid != _g || _state.langLocale != variable_global_get("__LANG_ENUM")) {
            _state.langGrid = _g;
            _state.langLocale = variable_global_get("__LANG_ENUM");
            _state.enemyTextRow = -1;
            for (var _i = 0; _i < ds_grid_height(_g); _i++)
                if (ds_grid_get(_g, 0, _i) == _key) { _state.enemyTextRow = _i; break; }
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
    global.__QOL_CodexDiscovery = {guiObject: asset_get_index("objGUICodexController"), scripts: _scripts, sources: undefined,
        bind: QOL_CodexNative("gml_method"), dropsUnlocked: QOL_CodexNative("codex_drops_unlocked"),
        npcUnlocked: QOL_CodexNative("npc_is_unlocked"), itemKnown: QOL_CodexNative("check_known_ingredient"),
        layout: {key: "", lines: []}, langGrid: undefined, langLocale: -1, enemyTextRow: -1};
});

OnModUpdate(function() {
    var _s = global.__QOL_CodexDiscovery, _gui = instance_find(_s.guiObject, 0);
    if (!instance_exists(_gui) || QOL_HasConflict() || !is_array(_gui.selectedItemData)) return;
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
