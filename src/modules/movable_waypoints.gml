// Movable Waypoints @VERSION@
function QOL_MW_Native(_name) {
    return method(undefined, asset_get_index(_name));
}

function QOL_MW_ItemRow(_state) {
    var _items = variable_global_get("__DB_ITEM"), _fields = variable_global_get("__STR_E_ITEM_DATA");
    var _index = _state.item;
    if (_index < 0 || _index >= array_length(_items) || _items[_index][_fields.key] != "@ITEM_KEY@") {
        _index = QOL_DiscoveryNamedId(QOL_DiscoveryDB("ITEM"), "@ITEM_KEY@", 0);
        _state.item = _index;
    }
    if (_index < 0) return;
    var _item = _items[_index];
    var _name = QOL_Language() == 1 ? "路标" : "Waypoint";
    var _target = _state.online ? undefined : E_INTERACTABLES.teleport;
    if (_item[E_ITEM_DATA.build_block] == _target && _item[_fields.name] == _name) return;
    // Keep the placed block native: world saves contain `teleport`, not a Mod ID.
    _item[E_ITEM_DATA.build_block] = _target;
    _item[_fields.name] = _name;
    _items[_index] = _item;
    variable_global_set("__DB_ITEM", _items);
}

OnModLoad(function() {
    variable_global_set("__QoLMovableWaypoints", {item: -1, original: undefined, patched: undefined,
        online: false, connected: QOL_MW_Native("net_is_connected"), lang: QOL_MW_Native("lang")});
});

OnModUpdate(function() {
    if (!variable_global_exists("__QoLMovableWaypoints") || QOL_HasConflict()) return;
    var _state = variable_global_get("__QoLMovableWaypoints");
    _state.online = _state.connected();
    QOL_MW_ItemRow(_state);
    var _rows = variable_global_get("__DB_INTERACTABLE");
    var _id = E_INTERACTABLES.teleport;
    var _current = _rows[_id];
    if (_state.online || _state.item < 0 || !QOL_Enabled("movable_waypoints")) {
        if (_current == _state.patched) {
            _rows[_id] = _state.original;
            variable_global_set("__DB_INTERACTABLE", _rows);
        }
        return;
    }
    if (_current == _state.patched) return;
    var _patch = array_create(array_length(_current));
    array_copy(_patch, 0, _current, 0, array_length(_current));
    _patch[E_INTERACTABLE_DATA.harvest_pickaxe] = true;
    _patch[E_INTERACTABLE_DATA.power_required] = 9;
    _patch[E_INTERACTABLE_DATA.loot] = [["@ITEM_KEY@", 1, 1, 1, asset_get_index("db_item")]];
    _rows[_id] = _patch;
    variable_global_set("__DB_INTERACTABLE", _rows);
    _state.original = _current;
    _state.patched = _patch;
});

OnInteractableDestroy(function(_id, _i, _j) {
    if (_id != E_INTERACTABLES.teleport || !QOL_Enabled("movable_waypoints")) return;
    var _state = variable_global_get("__QoLMovableWaypoints");
    if (_state.online) return;
    var _region = variable_global_get("__WORLD_INFORMATION_STRUCT").currentRegion;
    var _markers = variable_global_get("WORLD_MINIMAP_MARKERS");
    for (var _n = array_length(_markers) - 1; _n >= 0; _n--) {
        var _marker = _markers[_n];
        if (_marker.i == _i && _marker.j == _j && _marker.region == _region && _marker.teleportable) {
            array_delete(_markers, _n, 1);
        }
    }
    variable_global_set("WORLD_MINIMAP_MARKERS", _markers);
});

OnInteractableCreate(function(_id, _i, _j) {
    if (_id != E_INTERACTABLES.teleport || !instance_exists(MY_PLAYER) || QOL_HasConflict()) return;
    var _state = variable_global_get("__QoLMovableWaypoints");
    if (_state.online) return;
    var _region = variable_global_get("__WORLD_INFORMATION_STRUCT").currentRegion;
    var _markers = variable_global_get("WORLD_MINIMAP_MARKERS");
    for (var _n = 0; _n < array_length(_markers); _n++) {
        var _marker = _markers[_n];
        if (_marker.i == _i && _marker.j == _j && _marker.region == _region && _marker.teleportable) return;
    }
    var _key = variable_global_get("E_LANG_KEY").K_GENERAL_KEYWORD_WAYPOINT;
    array_push(_markers, {i: _i, j: _j, icon: asset_get_index("sprGUIIngameIconTeleport"),
        name: _state.lang(_key), region: _region, langKey: _key, teleportable: true});
    variable_global_set("WORLD_MINIMAP_MARKERS", _markers);
});
