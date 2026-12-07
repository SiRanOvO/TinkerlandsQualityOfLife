// Source records hold native biome/island IDs, not language-dependent display names.
function QOL_DiscoveryDB(_table) {
    return {rows: variable_global_get("__DB_" + _table), fields: variable_global_get("__STR_E_" + _table + "_DATA")};
}

function QOL_DiscoveryField(_db, _row, _name, _otherwise = undefined) {
    var _col = variable_struct_get(_db.fields, _name);
    if (!is_array(_row) || is_undefined(_col) || _col >= array_length(_row)) return _otherwise;
    return _row[_col] ?? _otherwise;
}

function QOL_DiscoveryRow(_db, _id) {
    if (!QOL_DiscoveryNumber(_id) || _id < 0 || _id >= array_length(_db.rows)) return undefined;
    return _db.rows[_id];
}

function QOL_DiscoveryNumber(_value) { return is_real(_value) || is_int32(_value) || is_int64(_value); }

function QOL_DiscoveryContains(_values, _value) {
    for (var _i = 0; _i < array_length(_values); _i++)
        if (_values[_i] == _value) return true;
    return false;
}

function QOL_DiscoveryNamedId(_db, _value) {
    if (QOL_DiscoveryNumber(_value)) return _value;
    if (is_string(_value))
        for (var _n = 1; _n < array_length(_db.rows); _n++)
            if (is_array(_db.rows[_n]) && _db.rows[_n][1] == _value) return _n;
    return -1;
}

function QOL_DiscoveryPlace(_index, _id, _location) {
    if (_id <= 0 || _location == 0) return;
    var _key = string(_id);
    var _places = variable_struct_get(_index, _key) ?? [];
    if (QOL_DiscoveryContains(_places, _location)) return;
    array_push(_places, _location);
    variable_struct_set(_index, _key, _places);
}

function QOL_DiscoveryLootIds(_s, _entries, _trail, _pool) {
    var _out = [];
    if (!is_array(_entries)) return _out;
    for (var _n = 0; _n < array_length(_entries); _n++) {
        var _e = _entries[_n];
        if (!is_array(_e) || array_length(_e) < 5 || !QOL_DiscoveryNumber(_e[1]) || _e[1] <= 0) continue;
        if (_e[4] == _s.itemScript && (_pool || (QOL_DiscoveryNumber(_e[3]) && _e[3] > 0))) {
            var _id = QOL_DiscoveryNamedId(_s.item, _e[0]);
            if (_id > 0 && !QOL_DiscoveryContains(_out, _id)) array_push(_out, _id);
        } else if (_e[4] == _s.poolScript && (_pool || (QOL_DiscoveryNumber(_e[3]) && _e[3] > 0))) {
            var _id = QOL_DiscoveryNamedId(_s.pool, _e[0]);
            if (_id <= 0 || QOL_DiscoveryContains(_trail, _id)) continue;
            var _key = string(_id);
            var _items = variable_struct_get(_s.poolItems, _key);
            if (is_undefined(_items)) {
                var _next = [_id];
                for (var _i = 0; _i < array_length(_trail); _i++) array_push(_next, _trail[_i]);
                var _r = QOL_DiscoveryRow(_s.pool, _id);
                _items = QOL_DiscoveryLootIds(_s, QOL_DiscoveryField(_s.pool, _r, "items"), _next, true);
                if (array_length(_trail) == 0) variable_struct_set(_s.poolItems, _key, _items);
            }
            for (var _i = 0; _i < array_length(_items); _i++)
                if (!QOL_DiscoveryContains(_out, _items[_i])) array_push(_out, _items[_i]);
        }
    }
    return _out;
}

function QOL_DiscoveryAddLoot(_s, _loot, _place) {
    var _items = QOL_DiscoveryLootIds(_s, _loot, [], false);
    for (var _i = 0; _i < array_length(_items); _i++) QOL_DiscoveryPlace(_s.items, _items[_i], _place);
}

function QOL_DiscoverySources() {
    var _s = {mobs: {}, fish: {}, items: {}, poolItems: {},
        item: QOL_DiscoveryDB("ITEM"), pool: QOL_DiscoveryDB("ITEM_POOL"),
        itemScript: asset_get_index("db_item"), poolScript: asset_get_index("db_item_pool")};
    var _biome = QOL_DiscoveryDB("BIOME"), _mob = QOL_DiscoveryDB("MOB"), _fish = QOL_DiscoveryDB("FISH");
    var _island = QOL_DiscoveryDB("ISLAND");
    for (var _id = 1; _id < array_length(_biome.rows); _id++) {
        var _row = _biome.rows[_id];
        QOL_DiscoveryAddLoot(_s, QOL_DiscoveryField(_biome, _row, "loot"), _id);
        var _fields = ["fish", "fish_chests"];
        for (var _f = 0; _f < array_length(_fields); _f++) {
            var _entries = QOL_DiscoveryField(_biome, _row, _fields[_f], []);
            for (var _i = 0; _i < array_length(_entries); _i++) {
                var _entry = _entries[_i];
                if (!is_array(_entry) || array_length(_entry) < 2 || _entry[1] <= 0) continue;
                var _fishRow = QOL_DiscoveryRow(_fish, _entry[0]);
                if (!is_array(_fishRow)) continue;
                QOL_DiscoveryPlace(_s.fish, _entry[0], _id);
                QOL_DiscoveryAddLoot(_s, QOL_DiscoveryField(_fish, _fishRow, "loot"), _id);
            }
        }
    }
    for (var _id = 1; _id < array_length(_mob.rows); _id++) {
        var _row = _mob.rows[_id];
        var _places = QOL_DiscoveryField(_mob, _row, "codex_biomes", []);
        var _loot = QOL_DiscoveryLootIds(_s, QOL_DiscoveryField(_mob, _row, "loot"), [], false);
        for (var _i = 0; _i < array_length(_places); _i++) {
            var _entry = _places[_i];
            if (!is_array(_entry) || array_length(_entry) < 2 || _entry[1] <= 0) continue;
            QOL_DiscoveryPlace(_s.mobs, _id, _entry[0]);
            for (var _j = 0; _j < array_length(_loot); _j++) QOL_DiscoveryPlace(_s.items, _loot[_j], _entry[0]);
        }
    }
    for (var _id = 1; _id < array_length(_island.rows); _id++) {
        var _row = _island.rows[_id];
        if (QOL_DiscoveryField(_island, _row, "item_list_reward_amount", 0) <= 0) continue;
        var _reward = QOL_DiscoveryNamedId(_s.item, QOL_DiscoveryField(_island, _row, "item_list_reward"));
        QOL_DiscoveryPlace(_s.items, _reward, -_id);
    }
    return _s;
}

function QOL_DiscoveryNpcPlace(_row) {
    var _npc = QOL_DiscoveryDB("NPC");
    var _place = QOL_DiscoveryField(_npc, _row, "appear_in_biome", 0);
    if (QOL_DiscoveryNumber(_place) && _place > 0) return [_place];
    // Independently documented first encounters without an appear_in_biome field.
    var _key = _row[1], _biome = QOL_DiscoveryDB("BIOME");
    switch (_key) {
        case "blacksmith": return [QOL_DiscoveryNamedId(_biome, "desert")];
        case "chef": return [QOL_DiscoveryNamedId(_biome, "snow")];
        case "carpenter": return [QOL_DiscoveryNamedId(_biome, "caves")];
        case "cartographer": return [QOL_DiscoveryNamedId(_biome, "ship")];
    }
    return [];
}

function QOL_DiscoveryNames(_places) {
    var _biome = QOL_DiscoveryDB("BIOME"), _island = QOL_DiscoveryDB("ISLAND"), _names = [];
    for (var _i = 0; _i < array_length(_places); _i++) {
        var _place = _places[_i], _db = _place < 0 ? _island : _biome;
        var _name = QOL_DiscoveryField(_db, QOL_DiscoveryRow(_db, abs(_place)), "name", "");
        if (is_string(_name) && _name != "" && _name != "Null" && _name != "undefined" && !QOL_DiscoveryContains(_names, _name))
            array_push(_names, _name);
    }
    return _names;
}
