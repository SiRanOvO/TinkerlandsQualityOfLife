// GPS overlays do not write terrain, exploration or native waypoint data.
function QOL_GPS_State() {
    if (variable_global_exists("__QOL_GPS")) return variable_global_get("__QOL_GPS");
    ini_open("sirans_qol.ini");
    var _filters = [ini_read_real("GPS", "filter0", 1) != 0, ini_read_real("GPS", "filter3", 1) != 0];
    ini_close();
    var _s = {filters: _filters, kind: -1,
        scope: "", path: "", pins: [], nativeEdits: [], originalMarkers: undefined, nameLocale: -1, nextId: 1, storageError: false,
        markerRevision: 0, fixedTargets: undefined, editLookup: undefined, iconGeometry: {},
        pinSprites: [asset_get_index("sprGUIIngameIconPOI"), asset_get_index("sprGUIIngameIconStorage"),
            asset_get_index("sprItemMineralRawCopper"), asset_get_index("sprGUIIngameIconBoss"),
            asset_get_index("sprGUIIngameIconTeleport"), asset_get_index("sprGUIIngameIconCheck"), asset_get_index("sprTombStone")],
        deathPins: {}, nextDeathId: -2,
        entities: [], targets: [], bossCursors: [], selected: undefined, status: "", scanAt: 0,
        npcName: method(undefined, asset_get_index("npc_get_name")),
        walk: undefined, walkPool: undefined, walkStatus: "", walkRightHeld: false,
        visible: false, full: false, held: false, previousDown: false, shielded: false,
        savedInput: [], drag: undefined, renamePending: false, markerHover: false, blankPress: undefined, hover: -1, input: undefined,
        online: method(undefined, asset_get_index("net_is_connected")),
        setTooltip: method(undefined, asset_get_index("set_tooltip"))};
    variable_global_set("__QOL_GPS", _s);
    return _s;
}

function QOL_GPS_Text(_english, _chinese) { return QOL_Language() == 1 ? _chinese : _english; }

function QOL_GPS_PinName(_kind) {
    return QOL_Language() == 1
        ? ["地点", "宝箱", "资源", "Boss", "传送点", "已完成", "最近死亡地点"][_kind]
        : ["Location", "Chest", "Resource", "Boss", "Teleport", "Completed", "Last death"][_kind];
}

function QOL_GPS_PinSprite(_kind) {
    return QOL_GPS_State().pinSprites[_kind];
}

function QOL_GPS_IsDeathPin(_target) { return _target.category == 3 && _target.kind == 6; }

function QOL_GPS_DeathPin(_s) { return variable_struct_get(_s.deathPins, _s.path); }

function QOL_GPS_SavePreferences(_s) {
    ini_open("sirans_qol.ini");
    ini_write_real("GPS", "filter0", _s.filters[0] ? 1 : 0);
    ini_write_real("GPS", "filter3", _s.filters[1] ? 1 : 0);
    ini_close();
}

function QOL_GPS_SavePins(_s) {
    _s.markerRevision++;
    if (_s.storageError || _s.path == "") return false;
    var _file = file_text_open_write(_s.path);
    if (_file < 0) { _s.storageError = true; return false; }
    file_text_write_string(_file, json_stringify({version: 2, scope: _s.scope, nextId: _s.nextId, pins: _s.pins, nativeEdits: _s.nativeEdits}));
    file_text_close(_file);
    return true;
}

function QOL_GPS_LoadPins(_s, _scope) {
    QOL_GPS_WalkCancel(_s, "");
    _s.scope = _scope;
    _s.path = "sirans_gps_" + sha1_string_utf8(_scope) + ".json";
    _s.pins = [];
    _s.nativeEdits = [];
    _s.editLookup = undefined;
    _s.fixedTargets = undefined;
    _s.nameLocale = -1;
    _s.nextId = 1;
    _s.selected = undefined;
    _s.drag = undefined;
    _s.renamePending = false;
    _s.markerHover = false;
    _s.blankPress = undefined;
    _s.kind = -1;
    _s.storageError = false;
    if (!file_exists(_s.path)) return;
    var _file = file_text_open_read(_s.path);
    if (_file < 0) { _s.storageError = true; return; }
    var _text = "";
    while (!file_text_eof(_file)) { _text += file_text_read_string(_file); file_text_readln(_file); }
    file_text_close(_file);
    try {
        var _data = json_parse(_text);
        if ((_data.version != 1 && _data.version != 2 && _data.version != 3) || _data.scope != _scope || !is_array(_data.pins)
            || !is_real(_data.nextId) || _data.nextId < 1) throw "Invalid GPS document";
        var _maxKind = _data.version == 3 ? 6 : 5;
        var _pins = [];
        for (var _i = 0; _i < array_length(_data.pins); _i++) {
            var _p = _data.pins[_i];
            if (!is_real(_p.uid) || _p.uid < 1 || _p.uid >= _data.nextId || !is_real(_p.kind)
                || _p.kind < 0 || _p.kind > _maxKind || floor(_p.kind) != _p.kind || !is_real(_p.x)
                || !is_real(_p.y) || !is_real(_p.region)) throw "Invalid GPS pin";
            if (_data.version == 1) _p.name = "";
            if (!is_string(_p.name)) throw "Invalid GPS name";
            // Version 3 was the candidate that persisted death pins.
            if (_p.kind != 6) array_push(_pins, _p);
        }
        if (_data.version >= 2) {
            if (!is_array(_data.nativeEdits)) throw "Invalid native marker edits";
            for (var _i = 0; _i < array_length(_data.nativeEdits); _i++) {
                var _edit = _data.nativeEdits[_i];
                if (!is_string(_edit.key) || !is_string(_edit.name) || !is_bool(_edit.hidden)) throw "Invalid native marker edit";
                if (variable_struct_exists(_edit, "x") && (!is_real(_edit.x) || !variable_struct_exists(_edit, "y") || !is_real(_edit.y))) throw "Invalid native marker position";
            }
            _s.nativeEdits = _data.nativeEdits;
        }
        _s.pins = _pins;
        _s.nextId = _data.nextId;
    } catch (_error) {
        _s.storageError = true;
        show_debug_message("GPS: cannot read " + _s.path + ": " + string(_error));
    }
}

function QOL_GPS_AddPin(_s, _kind, _x, _y) {
    if (_s.storageError) return undefined;
    var _pin = {uid: _s.nextId, kind: _kind, name: "", x: _x, y: _y, region: MY_PLAYER.netRegion};
    _s.nextId++;
    array_push(_s.pins, _pin);
    if (!QOL_GPS_SavePins(_s)) return undefined;
    return _pin;
}

function QOL_GPS_LoadCurrentScope(_s, _world) {
    var _load = variable_global_get("__LOAD_INFORMATION");
    var _scope = filename_dir(_load.world) + "|" + _world.name + "|" + string(_world.islandID);
    if (_s.scope != _scope) { QOL_GPS_LoadPins(_s, _scope); _s.scanAt = 0; }
}

OnPlayerDeath(function() {
    if (!QOL_Enabled("gps") || !instance_exists(MY_PLAYER)) return;
    var _s = QOL_GPS_State();
    if (_s.online()) return;
    var _world = variable_global_get("__WORLD_INFORMATION_STRUCT");
    if (_world.currentRegion != MY_PLAYER.netRegion) return;
    QOL_GPS_LoadCurrentScope(_s, _world);
    // Capture before the native respawn moves the player. Replace just this island's previous death.
    if (!is_undefined(_s.selected) && QOL_GPS_IsDeathPin(_s.selected)) {
        QOL_GPS_Select(_s, undefined);
        _s.renamePending = false;
    }
    var _pin = {uid: _s.nextDeathId, kind: 6, name: "", x: MY_PLAYER.x, y: MY_PLAYER.y, region: MY_PLAYER.netRegion};
    _s.nextDeathId--;
    variable_struct_set(_s.deathPins, _s.path, _pin);
    _s.markerRevision++;
});

function QOL_GPS_Select(_s, _target) {
    QOL_GPS_WalkCancel(_s, "");
    _s.selected = _target;
    _s.markerHover = false;
    _s.status = "";
}

function QOL_GPS_UpdateSelection(_s) {
    var _t = _s.selected;
    if (is_undefined(_t)) return;
    if (_t.category >= 3) {
        if (_t.region != MY_PLAYER.netRegion) {
            _s.status = "region";
            return;
        }
    } else {
        if (!instance_exists(_t.inst) || _t.inst.netRegion != MY_PLAYER.netRegion || !_t.inst.visible || _t.inst.hp <= 0) {
            _s.selected = undefined;
            _s.status = "lost";
            return;
        }
        _t.x = _t.inst.x;
        _t.y = _t.inst.y;
        if (!QOL_GPS_Explored(_t.x, _t.y)) {
            _s.selected = undefined;
            _s.status = "lost";
            return;
        }
    }
    _s.status = point_distance(MY_PLAYER.x, MY_PLAYER.y, _t.x, _t.y) <= 32
        ? "arrived" : "";
}

OnModUpdate(function() {
    var _s = QOL_GPS_State();
    QOL_NV_RestoreInput(_s);
    _s.visible = QOL_Enabled("gps") && instance_exists(MY_PLAYER) && MINIMAP.initialized
        && surface_exists(MINIMAP.surfaceWorld) && !_s.online();
    if (!_s.visible) {
        QOL_GPS_WalkCancel(_s, "");
        _s.markerHover = false; _s.blankPress = undefined;
        _s.drag = undefined; _s.held = false; _s.walkRightHeld = false; return;
    }
    var _world = variable_global_get("__WORLD_INFORMATION_STRUCT");
    if (_world.currentRegion != MY_PLAYER.netRegion) { QOL_GPS_WalkCancel(_s, ""); _s.visible = false; return; }
    QOL_GPS_LoadCurrentScope(_s, _world);
    if (@GPS_NATIVE_ENABLED@) QOL_GPS_NativeWarm();
    var _now = get_timer();
    if (_now >= _s.scanAt) { QOL_GPS_Scan(_s); _s.scanAt = _now + 200000; }
    _s.full = MINIMAP.fullscreen;
    _s.visible = _s.full || QOL_NV_Visible();
    // Only the map needs the list. Keep tracking the selected entity and
    // finishing captured gestures even when a menu hides the HUD.
    if (_s.visible) _s.targets = QOL_GPS_Targets(_s);
    else _s.drag = undefined;
    if (!is_undefined(_s.selected)) QOL_GPS_UpdateSelection(_s);
    QOL_GPS_Input(_s);
    if (!is_undefined(_s.walk)) QOL_GPS_WalkUpdate(_s);
});

OnModDrawGUIEnd(function() {
    var _s = QOL_GPS_State();
    QOL_NV_RestoreInput(_s);
    var _draw = _s.visible && !MINIMAP.teleportMode && !instance_exists(asset_get_index("objGUITextInput"));
    if ((!_draw || _s.full) && array_length(_s.bossCursors)) _s.bossCursors = [];
    if (_draw) QOL_GPS_Draw(_s);
});
