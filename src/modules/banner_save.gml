// Header entries are NUL-terminated. The world descriptor precedes
// @STRUCTS@. Let the engine advance past the preview and other text fields.
function QOL_MB_SaveHeader(_source, _end) {
    if (_end <= 0 || buffer_peek(_source, _end, buffer_string) != "@END@") return undefined;
    buffer_seek(_source, buffer_seek_start, 0);
    var _basic = false, _world = undefined, _text = "";
    while (buffer_tell(_source) < _end) {
        var _previous = _text;
        _text = buffer_read(_source, buffer_string);
        if (!is_string(_text)) return undefined;
        if (_text == "@BASIC_DATA@") _basic = true;
        if (_text == "@STRUCTS@" && _basic) {
            try { _world = json_parse(_previous); }
            catch (_error) { return undefined; }
        }
        if (_text == "@BINARY@") {
            if (!is_struct(_world) || !is_array(variable_struct_get(_world, "regions"))
                || !variable_struct_exists(_world, "hasCaves")) return undefined;
            return _world;
        }
    }
    return undefined;
}

// Read length-prefixed chunks without assuming a fixed compression block size.
function QOL_MB_SaveSection(_source, _position, _end) {
    if (_position + 8 > _end) return undefined;
    var _bytes = buffer_peek(_source, _position, buffer_u32);
    var _parts = buffer_peek(_source, _position + 4, buffer_u32);
    _position += 8;
    if ((_bytes == 0) != (_parts == 0)) return undefined;
    var _chunks = [];
    for (var _n = 0; _n < _parts; _n++) {
        if (_position + 4 > _end) return undefined;
        var _length = buffer_peek(_source, _position, buffer_u32);
        _position += 4;
        if (_length == 0 || _length > _end - _position) return undefined;
        array_push(_chunks, [_position, _length]);
        _position += _length;
    }
    return {next: _position, bytes: _bytes, chunks: _chunks};
}

function QOL_MB_ScanSavedIds(_catalog, _source, _section, _cells, _banned, _scan) {
    var _remaining = _section.bytes;
    for (var _n = 0; _n < array_length(_section.chunks); _n++) {
        var _part = _section.chunks[_n];
        var _packed = buffer_create(_part[1], buffer_fixed, 1);
        buffer_copy(_source, _part[0], _part[1], _packed, 0);
        var _ids = buffer_decompress(_packed);
        buffer_delete(_packed);
        if (!buffer_exists(_ids)) return false;
        var _bytes = buffer_get_size(_ids);
        if (_bytes <= 0 || _bytes mod 2 != 0 || _bytes > _remaining) { buffer_delete(_ids); return false; }
        // An outer island may share the main island's buffer capacity.
        var _count = min(_cells, _bytes div 2);
        if (_count > 0) QOL_MB_Accumulate(_catalog, _ids, _count, _banned, _scan);
        _cells -= _count;
        buffer_delete(_ids);
        _remaining -= _bytes;
    }
    return _remaining == 0 && _cells == 0;
}

// Interaction ID and interaction-reference grids (u16) are followed by
// world and exploration map surfaces (u32) of the same capacity. On islands
// half as wide and tall as the main map an earlier pair also fits. The ship
// uses the same section order with different dimensions, so check the offset
// across the regular regions. Pocket maps have a separate surface layout.
function QOL_MB_InteractionGrid(_sections, _stride, _regions) {
    var _found = undefined;
    for (var _offset = 0; _offset + 3 < _stride; _offset++) {
        var _match = true;
        for (var _n = 0; _n < array_length(_regions); _n++) {
            var _r = _regions[_n], _at = _r.base + _offset;
            var _bytes = _sections[_at].bytes;
            if (_bytes < _r.cells * 2 || _bytes mod 2 || _sections[_at + 1].bytes != _bytes
                || _sections[_at + 2].bytes != _bytes * 2 || _sections[_at + 3].bytes != _bytes * 2) {
                _match = false;
                break;
            }
        }
        if (!_match) continue;
        if (!is_undefined(_found)) return undefined;
        _found = _offset;
    }
    return _found;
}

function QOL_MB_ReadSavedIsland(_s, _source) {
    var _end = buffer_get_size(_source) - string_byte_length("@END@") - 1;
    var _world = QOL_MB_SaveHeader(_source, _end);
    if (is_undefined(_world)) return undefined;
    var _position = buffer_tell(_source), _sections = [];
    while (_position < _end) {
        var _section = QOL_MB_SaveSection(_source, _position, _end);
        if (is_undefined(_section)) return undefined;
        array_push(_sections, _section);
        _position = _section.next;
    }
    var _regions = _world.regions, _count = array_length(_regions);
    if (!_count || array_length(_sections) mod _count != 0) return undefined;
    var _stride = array_length(_sections) div _count;
    var _targets = [], _layout = [];
    for (var _i = 0; _i < _count; _i++) {
        var _r = _regions[_i];
        if (!is_struct(_r) || !is_string(variable_struct_get(_r, "name"))) return undefined;
        var _scanRegion = QOL_MB_IslandRegion(_world, _i);
        if (!_scanRegion && _r.name != "Ship") continue;
        var _width = variable_struct_get(_r, "width"), _height = variable_struct_get(_r, "height");
        if (!is_numeric(_width) || !is_numeric(_height) || _width <= 0 || _height <= 0
            || floor(_width) != _width || floor(_height) != _height) return undefined;
        var _part = {base: _i * _stride, cells: _width * _height};
        array_push(_layout, _part);
        if (_scanRegion) array_push(_targets, _part);
    }
    if (!array_length(_targets)) return undefined;
    var _offset = QOL_MB_InteractionGrid(_sections, _stride, _layout);
    if (is_undefined(_offset)) return undefined;
    var _banned = {}, _catalog = _s.catalog, _scan = QOL_MB_BeginCount(_catalog);
    for (var _n = 0; _n < array_length(_targets); _n++) {
        var _target = _targets[_n], _ids = _sections[_target.base + _offset];
        if (QOL_MB_ScanSavedIds(_catalog, _source, _ids, _target.cells, _banned, _scan)) continue;
        if (!is_undefined(_scan)) buffer_delete(_scan.counts);
        return undefined;
    }
    QOL_MB_FinishCount(_catalog, _scan, _banned);
    return _banned;
}

function QOL_MB_SaveScope(_s, _world) {
    var _info = variable_global_get("__LOAD_INFORMATION");
    var _path = string_replace_all(_info.world, "\\", "/");
    var _loadedFile = filename_ext(_path) == ".tsav";
    var _root = "worlds/" + _info.mainIslandName + "/";
    if (_loadedFile) _root = filename_dir(_path);
    else if (_s.slot == _info.mainIslandName && _s.root != "") _root = _s.root;
    if (string_char_at(_root, string_length(_root)) != "/") _root += "/";
    var _file = _loadedFile ? filename_name(_path) : _world.name + ".tsav";
    if (!_world.isRandomIsland) _file = "main.tsav";
    return {root: _root, slot: _info.mainIslandName, liveFile: string_lower(_file)};
}

function QOL_MB_MergeBanned(_into, _from) {
    var _names = variable_struct_get_names(_from);
    for (var _n = 0; _n < array_length(_names); _n++) variable_struct_set(_into, _names[_n], true);
}

function QOL_MB_ReadOtherIslands(_s, _scope) {
    var _files = [];
    var _entry = file_find_first(_scope.root + "*.tsav", 0);
    while (_entry != "") {
        var _name = filename_name(_entry);
        var _lower = string_lower(_name);
        if (_lower != _scope.liveFile && (_lower == "main.tsav" || string_pos("randomisland", _lower) == 1)
            && string_pos("_bk", _lower) == 0) array_push(_files, _name);
        _entry = file_find_next();
    }
    file_find_close();

    var _banned = {};
    for (var _n = 0; _n < array_length(_files); _n++) {
        var _source = buffer_load(_scope.root + _files[_n]);
        if (!buffer_exists(_source)) continue;
        var _from = QOL_MB_ReadSavedIsland(_s, _source);
        buffer_delete(_source);
        if (is_undefined(_from)) show_debug_message("QoL World Banners: unsupported island save " + _files[_n]);
        else QOL_MB_MergeBanned(_banned, _from);
    }
    return _banned;
}
