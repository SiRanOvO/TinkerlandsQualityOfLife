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
    for (var _i = 0, _count = array_length(_values); _i < _count; _i++)
        if (_values[_i] == _value) return true;
    return false;
}

function QOL_DiscoveryNamedId(_db, _value, _start = 1) {
    if (QOL_DiscoveryNumber(_value)) return _value;
    if (is_string(_value)) {
        var _rows = _db.rows, _count = array_length(_rows), _key = _db.fields.key;
        for (var _n = _start; _n < _count; _n++) {
            var _row = _rows[_n];
            if (is_array(_row) && _row[_key] == _value) return _n;
        }
    }
    return -1;
}

function QOL_DiscoveryEnemyPlaces(_row) {
    var _entries = QOL_DiscoveryField(QOL_DiscoveryDB("MOB"), _row, "codex_biomes", []), _places = [];
    for (var _i = 0; _i < array_length(_entries); _i++) {
        var _e = _entries[_i];
        if (is_array(_e) && array_length(_e) >= 2 && _e[1] > 0 && _e[0] != 0
            && !QOL_DiscoveryContains(_places, _e[0])) array_push(_places, _e[0]);
    }
    return _places;
}

function QOL_DiscoveryMatchesItem(_s, _value) {
    if (_value == _s.item && QOL_DiscoveryNumber(_value)) return true;
    if (!is_string(_value) || _value != _s.name) return false;
    if (is_undefined(_s.firstName)) _s.firstName = QOL_DiscoveryNamedId(_s.items, _value) == _s.item;
    return _s.firstName;
}

function QOL_DiscoveryLootHas(_s, _entries, _insidePool, _collect = undefined) {
    if (!is_array(_entries)) return false;
    var _count = array_length(_entries);
    if (_count == 0) return false;
    var _wanted = _s.item, _name = _s.name, _record = !is_undefined(_collect);
    var _itemScript = _s.itemScript, _poolScript = _s.poolScript, _poolRows = _s.pool.rows;
    var _poolCount = array_length(_poolRows), _col = _s.poolItemsCol;
    for (var _n = 0; _n < _count; _n++) {
        var _e = _entries[_n];
        if (!is_array(_e) || array_length(_e) < 5) continue;
        var _kind = _e[4], _value = _e[0];
        // Most loot rows are unrelated to this item. Skip them before resolving IDs or weights.
        if (_kind == _itemScript) {
            if (_record) variable_struct_set(_collect, string(_value), true);
            if (_value != _wanted && _value != _name) continue;
            if (QOL_DiscoveryNumber(_e[1]) && _e[1] > 0
                && (_insidePool || (QOL_DiscoveryNumber(_e[3]) && _e[3] > 0))
                && QOL_DiscoveryMatchesItem(_s, _value)) {
                _s.shortened = true;
                return true;
            }
            continue;
        }
        if (_kind != _poolScript) continue;
        var _id = is_string(_value) ? QOL_DiscoveryNamedId(_s.pool, _value) : _value;
        if ((!is_real(_id) && !is_int32(_id) && !is_int64(_id)) || _id <= 0 || _id >= _poolCount) continue;
        var _hit = _s.poolHits[_id];
        if (_hit < 0 || (_insidePool && _s.seen[_id] == _s.visit)) continue;
        if (!QOL_DiscoveryNumber(_e[1]) || _e[1] <= 0
            || (!_insidePool && (!QOL_DiscoveryNumber(_e[3]) || _e[3] <= 0))) continue;
        if (_hit > 0) return true;
        var _row = _poolRows[_id];
        if (!is_array(_row) || array_length(_row) <= _col) continue;
        if (!_insidePool) { _s.visit++; _s.visited = []; }
        _s.seen[_id] = _s.visit;
        array_push(_s.visited, _id);
        if (QOL_DiscoveryLootHas(_s, _row[_col], true, _collect)) {
            _s.poolHits[_id] = 1;
            return true;
        }
        // Only a failed root search proves that every visited pool has no path
        // to the item. A nested failure alone may have skipped a cyclic edge.
        if (!_insidePool) {
            var _visited = _s.visited, _length = array_length(_visited);
            for (var _i = 0; _i < _length; _i++) _s.poolHits[_visited[_i]] = -1;
        }
    }
    return false;
}

function QOL_DiscoveryBiomeHasFish(_entries, _hits) {
    if (!is_array(_entries)) return false;
    var _count = array_length(_entries), _max = array_length(_hits);
    for (var _i = 0; _i < _count; _i++) {
        var _e = _entries[_i];
        if (!is_array(_e) || array_length(_e) < 2) continue;
        var _id = _e[0];
        if ((is_real(_id) || is_int32(_id) || is_int64(_id))
            && _id > 0 && _id < _max && _hits[_id] && _e[1] > 0) return true;
    }
    return false;
}

function QOL_DiscoveryWaterPlaces(_hits, _query, _collect) {
    var _places = [];
    var _biome = QOL_DiscoveryDB("BIOME");
    var _rows = _biome.rows, _count = array_length(_rows), _loot = variable_struct_get(_biome.fields, "loot"),
        _fish = variable_struct_get(_biome.fields, "fish"), _chests = variable_struct_get(_biome.fields, "fish_chests");
    for (var _i = 1; _i < _count; _i++) {
        var _row = _rows[_i];
        if (!is_array(_row)) continue;
        var _size = array_length(_row);
        if ((_loot < _size && QOL_DiscoveryLootHas(_query, _row[_loot], false, _collect))
            || (!is_undefined(_hits) && ((_fish < _size && QOL_DiscoveryBiomeHasFish(_row[_fish], _hits))
                || (_chests < _size && QOL_DiscoveryBiomeHasFish(_row[_chests], _hits))))) array_push(_places, _i);
    }
    return _places;
}

function QOL_DiscoveryFishPlaces(_owner, _fish, _id) {
    var _biome = QOL_DiscoveryDB("BIOME"), _cache = _owner.fishPlaces;
    if (is_undefined(_cache) || _cache.fish != _fish.rows || _cache.biome != _biome.rows) {
        var _count = array_length(_fish.rows), _places = array_create(_count, undefined);
        var _columns = [variable_struct_get(_biome.fields, "fish"), variable_struct_get(_biome.fields, "fish_chests")];
        for (var _b = 1; _b < array_length(_biome.rows); _b++) {
            var _row = _biome.rows[_b];
            if (!is_array(_row)) continue;
            for (var _c = 0; _c < 2; _c++) {
                var _col = _columns[_c];
                if (_col >= array_length(_row)) continue;
                var _entries = _row[_col];
                for (var _i = 0; _i < array_length(_entries); _i++) {
                    var _e = _entries[_i];
                    if (!is_array(_e) || array_length(_e) < 2 || _e[1] <= 0) continue;
                    var _fishId = _e[0];
                    if ((!is_real(_fishId) && !is_int32(_fishId) && !is_int64(_fishId))
                        || _fishId <= 0 || _fishId >= _count || !is_array(_fish.rows[_fishId])) continue;
                    var _list = _places[_fishId];
                    if (is_undefined(_list)) _places[_fishId] = [_b];
                    else if (_list[array_length(_list) - 1] != _b) {
                        array_push(_list, _b);
                        _places[_fishId] = _list;
                    }
                }
            }
        }
        _cache = {fish: _fish.rows, biome: _biome.rows, places: _places};
        _owner.fishPlaces = _cache;
    }
    return _id > 0 && _id < array_length(_cache.places) ? _cache.places[_id] ?? [] : [];
}

function QOL_DiscoveryItemPlaces(_id, _item, _recent) {
    var _row = QOL_DiscoveryRow(_item, _id);
    var _collect = is_undefined(_recent.possible) ? {} : undefined;
    // Pool reachability and its scratch table belong to this single selected item.
    var _pool = QOL_DiscoveryDB("ITEM_POOL"), _fish = QOL_DiscoveryDB("FISH");
    var _poolCount = array_length(_pool.rows);
    var _query = {item: _id, items: _item, name: QOL_DiscoveryField(_item, _row, "key"), firstName: undefined,
        pool: _pool, poolItemsCol: variable_struct_get(_pool.fields, "items"),
        poolHits: array_create(_poolCount, 0), seen: array_create(_poolCount, 0),
        visit: 0, visited: [], shortened: false,
        itemScript: asset_get_index("db_item"), poolScript: asset_get_index("db_item_pool")};
    var _fishRows = _fish.rows, _fishCount = array_length(_fishRows), _hits = undefined;
    var _fishLoot = variable_struct_get(_fish.fields, "loot");
    for (var _i = 1; _i < _fishCount; _i++) {
        var _source = _fishRows[_i];
        if (!is_array(_source) || array_length(_source) <= _fishLoot
            || !QOL_DiscoveryLootHas(_query, _source[_fishLoot], false, _collect)) continue;
        if (is_undefined(_hits)) _hits = array_create(_fishCount, false);
        _hits[_i] = true;
    }
    var _places = QOL_DiscoveryWaterPlaces(_hits, _query, _collect);
    var _mob = QOL_DiscoveryDB("MOB"), _habitatCol = variable_struct_get(_mob.fields, "codex_biomes");
    var _lootCol = variable_struct_get(_mob.fields, "loot"), _limit = max(_habitatCol, _lootCol);
    var _mobRows = _mob.rows, _mobCount = array_length(_mobRows);
    for (var _i = 1; _i < _mobCount; _i++) {
        var _row = _mobRows[_i];
        if (!is_array(_row) || array_length(_row) <= _limit) continue;
        var _habitats = _row[_habitatCol], _count = array_length(_habitats);
        if (_count == 0 || !QOL_DiscoveryLootHas(_query, _row[_lootCol], false, _collect)) continue;
        for (var _j = 0; _j < _count; _j++) {
            var _e = _habitats[_j];
            if (is_array(_e) && array_length(_e) >= 2 && _e[1] > 0 && _e[0] != 0
                && !QOL_DiscoveryContains(_places, _e[0])) array_push(_places, _e[0]);
        }
    }
    var _island = QOL_DiscoveryDB("ISLAND");
    var _islandRows = _island.rows, _islandCount = array_length(_islandRows);
    for (var _i = 1; _i < _islandCount; _i++) {
        var _row = _islandRows[_i];
        if (QOL_DiscoveryField(_island, _row, "item_list_reward_amount", 0) <= 0) continue;
        var _reward = QOL_DiscoveryField(_island, _row, "item_list_reward");
        if (!is_undefined(_collect)) variable_struct_set(_collect, string(_reward), true);
        if (QOL_DiscoveryMatchesItem(_query, _reward)) array_push(_places, -_i);
    }
    // A matching leaf can return before the next entry. Only a complete walk
    // through the reachable pools can rule out other items on later requests.
    if (!_query.shortened && !is_undefined(_collect)) _recent.possible = _collect;
    return _places;
}

function QOL_DiscoveryRecentItemPlaces(_owner, _id, _item) {
    var _tables = [_item.rows, variable_global_get("__DB_ITEM_POOL"), variable_global_get("__DB_FISH"),
        variable_global_get("__DB_BIOME"), variable_global_get("__DB_MOB"), variable_global_get("__DB_ISLAND")];
    var _recent = _owner.recentItems;
    for (var _i = 0; _i < array_length(_tables); _i++) {
        if (!is_undefined(_recent.rows) && _recent.rows[_i] == _tables[_i]
            && _recent.counts[_i] == array_length(_tables[_i])) continue;
        var _counts = [];
        for (var _j = 0; _j < array_length(_tables); _j++) array_push(_counts, array_length(_tables[_j]));
        _recent = {rows: _tables, counts: _counts, possible: undefined, places: {}, order: [], next: 0};
        _owner.recentItems = _recent;
        break;
    }
    var _key = string(_id), _places = variable_struct_get(_recent.places, _key);
    if (!is_undefined(_places)) return _places;
    if (!is_undefined(_recent.possible) && !variable_struct_exists(_recent.possible, _key)) {
        var _row = QOL_DiscoveryRow(_item, _id);
        if (!is_array(_row) || !variable_struct_exists(_recent.possible, _row[_item.fields.key])) return [];
    }
    _places = QOL_DiscoveryItemPlaces(_id, _item, _recent);
    var _slot = _recent.next;
    if (_slot < array_length(_recent.order)) variable_struct_remove(_recent.places, _recent.order[_slot]);
    _recent.order[_slot] = _key;
    _recent.next = (_slot + 1) mod 32;
    variable_struct_set(_recent.places, _key, _places);
    return _places;
}

function QOL_DiscoveryNpcPlace(_row) {
    var _npc = QOL_DiscoveryDB("NPC");
    var _place = QOL_DiscoveryField(_npc, _row, "appear_in_biome", 0);
    if (QOL_DiscoveryNumber(_place) && _place > 0) return [_place];
    // Independently documented first encounters without an appear_in_biome field.
    var _key = _row[_npc.fields.key], _biome = QOL_DiscoveryDB("BIOME");
    switch (_key) {
        case "blacksmith": return [QOL_DiscoveryNamedId(_biome, "desert")];
        case "chef": return [QOL_DiscoveryNamedId(_biome, "snow")];
        case "carpenter": return [QOL_DiscoveryNamedId(_biome, "caves")];
        case "cartographer": return [QOL_DiscoveryNamedId(_biome, "ship")];
    }
    return [];
}

function QOL_DiscoveryNames(_places, _limit) {
    var _biome = QOL_DiscoveryDB("BIOME"), _island = QOL_DiscoveryDB("ISLAND"), _names = [];
    for (var _i = 0; _i < array_length(_places) && array_length(_names) < _limit; _i++) {
        var _place = _places[_i], _db = _place < 0 ? _island : _biome;
        var _name = QOL_DiscoveryField(_db, QOL_DiscoveryRow(_db, abs(_place)), "name", "");
        if (is_string(_name) && _name != "" && _name != "Null" && _name != "undefined" && !QOL_DiscoveryContains(_names, _name))
            array_push(_names, _name);
    }
    return _names;
}
