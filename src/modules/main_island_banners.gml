function QOL_MB_IslandRegion(_world, _region) {
    var _name = _world.regions[_region].name;
    return _name == "Overworld" || (_name == "Caves" && _world.hasCaves);
}

function QOL_MB_BannerCatalog() {
    var _objects = variable_global_get("__DB_INTERACTABLE"), _mobs = variable_global_get("__DB_MOB");
    var _data = variable_global_get("__STR_E_INTERACTABLE_DATA"), _mobData = variable_global_get("__STR_E_MOB_DATA");
    var _items = QOL_DiscoveryDB("ITEM");
    var _catalog = {slots: array_length(_objects), mobs: {}};
    for (var _i = 1; _i < array_length(_objects); _i++) {
        var _row = _objects[_i];
        if (!is_array(_row) || _row[_data.object] != objInteractableBanner) continue;
        var _references = _row[_data.ref_mob];
        if (!is_array(_references)) continue;
        // A single-species banner names the mob on the item that places it.
        // The Venomous Plant object references Vampire, but drops its own banner.
        // Keep whole groups (e.g. mermen) from the placed object.
        var _loot = _row[_data.loot];
        if (array_length(_references) == 1 && is_array(_loot) && array_length(_loot) == 1) {
            var _item = QOL_DiscoveryRow(_items, _loot[0][0]);
            if (is_array(_item) && _item[_items.fields.build_block] == _i && is_numeric(_item[_items.fields.ref_mob]))
                _references = [[_item[_items.fields.ref_mob]]];
        }
        var _matching = [];
        for (var _n = 0; _n < array_length(_references); _n++) {
            var _id = _references[_n][0];
            if (!_mobs[_id][_mobData.is_critter]) array_push(_matching, _id);
        }
        if (array_length(_matching) > 0) variable_struct_set(_catalog.mobs, string(_i), _matching);
    }
    return _catalog;
}

function QOL_MB_BeginCount(_catalog) {
    if (!@GPS_NATIVE_ENABLED@ || QOL_GPS_NativeFunction() < 0) return undefined;
    var _index = variable_global_get("__QOLNativeIndex"), _bytes = _catalog.slots * 4;
    var _counts = buffer_create(_bytes, buffer_fixed, 1);
    buffer_fill(_counts, 0, buffer_u32, 0, _bytes);
    return {index: _index, counts: _counts, address: QOL_GPS_NativeAddress(_index, _counts)};
}

function QOL_MB_Accumulate(_catalog, _ids, _cells, _banned, _scan) {
    var _slots = _catalog.slots;
    if (!is_undefined(_scan)) {
        var _input = QOL_GPS_NativeAddress(_scan.index, _ids);
        if (external_call(_scan.index.countInteractables, _input + " " + _scan.address, _cells, _slots) == 1) return;
    }
    var _seen = array_create(_slots, false);
    for (var _n = 0; _n < _cells; _n++) {
        var _id = buffer_peek(_ids, _n * 2, buffer_u16);
        if (_id == 0 || _id >= _slots || _seen[_id]) continue;
        _seen[_id] = true;
        var _mobs = variable_struct_get(_catalog.mobs, string(_id));
        if (!is_undefined(_mobs)) QOL_MB_MarkMobs(_banned, _mobs);
    }
}

function QOL_MB_FinishCount(_catalog, _scan, _banned) {
    if (is_undefined(_scan)) return;
    var _keys = variable_struct_get_names(_catalog.mobs);
    for (var _i = 0; _i < array_length(_keys); _i++) {
        var _key = _keys[_i];
        if (buffer_peek(_scan.counts, real(_key) * 4, buffer_u32) != 0)
            QOL_MB_MarkMobs(_banned, variable_struct_get(_catalog.mobs, _key));
    }
    buffer_delete(_scan.counts);
}

function QOL_MB_ScanRegion(_s, _ids, _cells, _banned) {
    var _catalog = _s.catalog, _scan = QOL_MB_BeginCount(_catalog);
    QOL_MB_Accumulate(_catalog, _ids, _cells, _banned, _scan);
    QOL_MB_FinishCount(_catalog, _scan, _banned);
}

function QOL_MB_MarkMobs(_banned, _mobs) {
    for (var _n = 0; _n < array_length(_mobs); _n++) variable_struct_set(_banned, string(_mobs[_n]), true);
}

function QOL_MB_Refresh(_s, _world) {
    var _buffers = variable_global_get("WORLD_BUFFER_INTERACTABLE_ID");
    var _newIsland = _s.world != _world || _s.islandId != _world.islandID || _s.islandName != _world.name;
    var _live = _s.live;
    for (var _i = 0; !_newIsland && _i < array_length(_live); _i++) {
        var _area = _live[_i];
        _newIsland = _area.ids != _buffers[_area.region];
    }
    if (!_s.dirty && !_s.savedDirty && !_newIsland) return;
    if (_s.savedDirty || _newIsland) {
        _live = [];
        for (var _i = 0; _i < array_length(_world.regions); _i++) {
            if (!QOL_MB_IslandRegion(_world, _i)) continue;
            var _r = _world.regions[_i];
            array_push(_live, {region: _i, ids: _buffers[_i], cells: _r.width * _r.height});
        }
        _s.live = _live;
        var _scope = QOL_MB_SaveScope(_s, _world);
        _s.savedBanned = QOL_MB_ReadOtherIslands(_s, _scope);
        _s.root = _scope.root;
        _s.slot = _scope.slot;
        _s.savedDirty = false;
    }
    var _banned = {};
    QOL_MB_MergeBanned(_banned, _s.savedBanned);
    for (var _i = 0; _i < array_length(_live); _i++)
        QOL_MB_ScanRegion(_s, _live[_i].ids, _live[_i].cells, _banned);
    _s.banned = _banned;
    _s.world = _world;
    _s.islandId = _world.islandID;
    _s.islandName = _world.name;
    _s.dirty = false;
}

function QOL_MB_Invalidate(_id) {
    if (!variable_global_exists("__QOL_MainBanners")) return;
    var _s = variable_global_get("__QOL_MainBanners");
    if (is_numeric(_id) && variable_struct_exists(_s.catalog.mobs, string(_id))) _s.dirty = true;
}

function QOL_MB_NaturalCandidate(_i, _j, _region, _player, _arg4, _arg5) {
    var _s = variable_global_get("__QOL_MainBanners");
    var _mob = _s.nativeCandidate(_i, _j, _region, _player, _arg4, _arg5);
    if (is_undefined(_mob) || !QOL_Enabled("main_island_banners") || _s.online()) return _mob;
    // Invasions replace the normal spawn pool. Let the native result stand
    // so a distant banner cannot remove every enemy needed for progress.
    var _event = variable_global_get("__EVENT");
    if (_event.current > 0 && !_event.normalSpawnEnabled) return _mob;
    var _world = variable_global_get("__WORLD_INFORMATION_STRUCT");
    if (!QOL_MB_IslandRegion(_world, _region)) return _mob;
    QOL_MB_Refresh(_s, _world);
    if (variable_struct_exists(_s.banned, string(_mob))) return undefined;
    return _mob;
}

OnInteractableCreate(function(_id, _i, _j) { QOL_MB_Invalidate(_id); });
OnInteractableDestroy(function(_id, _i, _j) { QOL_MB_Invalidate(_id); });
OnWorldGenerationEnd(function() {
    if (!variable_global_exists("__QOL_MainBanners")) return;
    var _s = variable_global_get("__QOL_MainBanners");
    _s.savedDirty = true;
});

OnModUpdate(function() {
    if (!QOL_Enabled("main_island_banners") || !instance_exists(MY_PLAYER) || !MINIMAP.initialized) return;
    var _world = variable_global_get("__WORLD_INFORMATION_STRUCT");
    if (!QOL_MB_IslandRegion(_world, _world.currentRegion)) return;
    if (!variable_global_exists("__QOL_MainBanners")) {
        var _s = {catalog: QOL_MB_BannerCatalog(), online: method(undefined, asset_get_index("net_is_connected")),
            director: undefined, nativeCandidate: undefined, dirty: true, world: undefined,
            islandId: undefined, islandName: undefined, live: [], banned: {},
            root: "", slot: "", savedDirty: true, savedBanned: {}};
        // A named Apollo function is a mod-local script ID; native YYC needs a callback value.
        _s.hook = function(_i, _j, _region, _player, _arg4, _arg5) {
            return QOL_MB_NaturalCandidate(_i, _j, _region, _player, _arg4, _arg5);
        };
        variable_global_set("__QOL_MainBanners", _s);
    }
    var _s = variable_global_get("__QOL_MainBanners");
    if (_s.online()) return;
    QOL_MB_Refresh(_s, _world);
    var _director = ENEMY_DIRECTOR;
    if (_s.director == _director) return;
    if (!is_undefined(_s.director) && _s.director.get_mob == _s.hook) _s.director.get_mob = _s.nativeCandidate;
    _s.director = _director;
    _s.nativeCandidate = _director.get_mob;
    _director.get_mob = _s.hook;
});
