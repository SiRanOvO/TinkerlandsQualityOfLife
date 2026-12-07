function QOL_FuelNative(_name) {
    return method(undefined, asset_get_index(_name));
}

function QOL_FuelPay(_x, _y, _region, _price) {
    if (!QOL_Enabled("chest_monster_fuel") || !is_real(_price) || _price <= 0 || floor(_price) != _price) return false;
    if (!is_real(_region) || !instance_exists(MY_PLAYER) || QOL_FuelNative("net_is_connected")()) return false;
    var _s = global.__QOL_ChestFuel;
    var _ci = floor(_x / 16), _cj = floor(_y / 16);
    var _plan = [], _remaining = _price;
    var _countedAstral = false;
    for (var _n = 0; _n < array_length(_s.cells) && _remaining > 0; _n++) {
        var _offset = _s.cells[_n], _i = _ci + _offset[0], _j = _cj + _offset[1];
        var _id = _s.idAt(_i, _j, _region);
        if (!(is_real(_id) || is_int32(_id) || is_int64(_id)) || _id <= 0 || _id >= array_length(_s.rows)) continue;
        var _row = _s.rows[_id];
        if (!is_array(_row)) continue;
        var _object = _row[E_INTERACTABLE_DATA.object];
        if (is_undefined(_object) || (_object != _s.chest && !object_is_ancestor(_object, _s.chest))) continue;
        var _box = _s.instanceAt(_i, _j, _region);
        if (_box == 0 || !instance_exists(_box)) {
            _s.activate(_i, _j, _region);
            _box = _s.instanceAt(_i, _j, _region);
        }
        if (_box == 0 || !instance_exists(_box)) continue;
        var _lock = _box.persistentData.lockItem;
        if (!is_undefined(_lock) && _lock > 0) continue;
        // Astral chests share the player's container, even before opening the nearby chest.
        var _astral = _object == _s.astral;
        if (_astral && _countedAstral) continue;
        var _container = _astral ? variable_global_get("__PLAYER_INFO").containerAstral : _box.container;
        if (!Container.Exists(_container)) continue;
        if (_astral) _countedAstral = true;
        var _stock = _s.count(_container, _s.item);
        if (_stock <= 0) continue;
        var _use = min(_stock, _remaining);
        array_push(_plan, [_box, _use, _container, _astral]);
        _remaining -= _use;
    }
    if (_remaining > 0) return false;
    for (var _n = 0; _n < array_length(_plan); _n++) {
        var _box = _plan[_n][0];
        _s.remove(_plan[_n][2], _s.item, _plan[_n][1]);
        if (!_plan[_n][3]) {
            _box.on_deactivate();
            _s.save(_box, false);
        }
    }
    return true;
}

OnModLoad(function() {
    var _cells = [];
    // Nearest first. Compare cell centres; the third cardinal tile is included.
    for (var _distance = 1; _distance <= 9; _distance++)
        for (var _j = -3; _j <= 3; _j++)
            for (var _i = -3; _i <= 3; _i++)
                if (_i * _i + _j * _j == _distance) array_push(_cells, [_i, _j]);
    var _items = variable_global_get("__DB_ITEM"), _fuel = -1;
    for (var _n = 1; _n < array_length(_items); _n++) {
        if (is_array(_items[_n]) && _items[_n][1] == "monster_fuel") { _fuel = _n; break; }
    }
    global.__QOL_ChestFuel = {item: _fuel, cells: _cells, rows: variable_global_get("__DB_INTERACTABLE"),
        chest: asset_get_index("objInteractableChest"), astral: asset_get_index("objInteractableChestAstral"),
        idAt: QOL_FuelNative("world_get_interactable_id_ij"),
        instanceAt: QOL_FuelNative("world_get_interactable_instance_ij"), activate: QOL_FuelNative("world_activate_chunk_at_ij"),
        count: QOL_FuelNative("container_count_item"), remove: QOL_FuelNative("container_item_delete"),
        save: QOL_FuelNative("interactable_save")};
    if (_fuel > 0) variable_global_set("__QOL_ChestFuelPay", QOL_FuelNative("gml_method")({}, function(_x, _y, _region, _price) {
        return QOL_FuelPay(_x, _y, _region, _price);
    }));
});
