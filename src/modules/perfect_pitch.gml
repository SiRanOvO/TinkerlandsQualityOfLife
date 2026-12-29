OnModLoad(function() {
    global.__QOL_Pitch = {sheet: undefined, hand: undefined, pending: undefined, replay: undefined,
        online: QOL_MW_Native("net_is_connected"), bagOpen: QOL_MW_Native("container_get_open"),
        bind: QOL_MW_Native("gml_method")};
});

function QOL_PitchStart(_s, _p, _sheet) {
    // Native hits occupy the end of a countdown. Delay the first deadline by
    // half the extra width to widen both edges without changing the beat period.
    var _extra = _sheet.margin * 0.5;
    _sheet.time += _extra * 0.5;
    _sheet.margin += _extra;
    _sheet.pattern = array_create(array_length(_sheet.pattern), true);

    // The native update reapplies 1010 before it checks for a missed beat.
    // Mask only that bonus during the call, even if gear changes mid-song.
    var _scope = {player: _p, nativeUpdate: method(_sheet, _sheet.update)};
    _sheet.update = _s.bind(_scope, function() {
        var _data = player.bonus.data, _pattern = variable_struct_get(_data, "music_pattern_1010");
        if (!_pattern) return method_call(nativeUpdate, []);
        _data.music_pattern_1010 = 0;
        try { method_call(nativeUpdate, []); }
        catch (_error) {
            _data.music_pattern_1010 = _pattern;
            throw _error;
        }
        _data.music_pattern_1010 = _pattern;
    });
}

// entity_action_handler advances index by speed * __DT / 4. The native
// swing speed already includes equipment and other attack speed bonuses.
function QOL_PitchSwing(_s, _p, _sheet) {
    var _action = _p.action;
    if (_action.current != 1) return;
    // Allow 1 ms for differences between animation and input sampling.
    var _interval = 60 * (1 / 4 + 0.001);
    if (_action.index == 0) {
        _s.hand = undefined;
        var _item = _p.equippedItemInUse;
        if (is_undefined(_item) || Item.GetProperty(_item, E_ITEM_DATA.id) != _sheet.itemID) return;
        _s.duration = sprite_get_number(_action.sprite) * 4;
        if (_action.speed * _interval >= _s.duration) return;
        _s.hand = _item == _p.equippedItemAlt ? "__K_USE_ITEM_ALT" : "__K_USE_ITEM";
        _s.released = false;
    }
    if (is_undefined(_s.hand)) return;
    if (!variable_global_get(_s.hand)) _s.released = true;
    if (!_s.released || !_action.performed) return;
    // Finish the recovery of a tap in the time left after its native hit.
    var _done = _action.index * 4, _elapsed = _done / _action.speed;
    _action.speed = max(_action.speed, (_s.duration - _done) / max(1, _interval - _elapsed));
    _s.hand = undefined;
}

function QOL_PitchCanPlay(_s, _p) {
    var _open = _s.bagOpen;
    return _p.inputAllowed && !_p.isDead && !_p.in_cutscene && QOL_NV_Visible()
        && !_open(variable_global_get("__INVENTORY"));
}

// A previous swing can still be finishing inside the timing window. Pass one
// actual press to the normal attack handler as soon as that hand is free.
OnModUpdate(function() {
    var _s = global.__QOL_Pitch, _tap = _s.pending;
    if (is_undefined(_tap)) return;
    var _p = MY_PLAYER, _sheet = _s.sheet, _key = _tap.key;
    _s.pending = undefined;
    if (!instance_exists(_p) || variable_global_get("__K_USE_ITEM_PRESSED")
        || variable_global_get("__K_USE_ITEM_ALT_PRESSED")) return;
    var _down = variable_global_get(_key), _released = variable_global_get(_key + "_RELEASED");
    if (_tap.release) {
        // The off-hand use flag stays set until the game reads a release.
        if (_p.usingItem != _tap.item || _down || _released) return;
    } else {
        if (_p.musicSheet != _sheet || _sheet.locked || _sheet.patternCurrent != _tap.beat
            || (_tap.alt ? _p.equippedItemAlt : _p.equippedItem) != _tap.item || !QOL_PitchCanPlay(_s, _p)) return;
        if (!_p.canUseActions) { _s.pending = _tap; return; }
    }
    _s.replay = {key: _key, down: _down, released: _released};
    variable_global_set(_key, !_tap.release);
    variable_global_set(_key + "_PRESSED", !_tap.release);
    variable_global_set(_key + "_RELEASED", _tap.release);
    if (!_down && !_tap.release) { _tap.release = true; _s.pending = _tap; }
});

// A new sheet appears after OnModUpdate. Prepare it before the first ring is drawn.
// At this point the native use handler has also identified any item the player tried to use.
OnModDraw(function() {
    var _s = global.__QOL_Pitch, _p = MY_PLAYER, _saved = _s.replay;
    if (!is_undefined(_saved)) {
        variable_global_set(_saved.key, _saved.down);
        variable_global_set(_saved.key + "_PRESSED", false);
        variable_global_set(_saved.key + "_RELEASED", _saved.released);
        _s.replay = undefined;
    }
    var _sheet = instance_exists(_p) ? _p.musicSheet : undefined;
    if (_sheet != _s.sheet) {
        _s.sheet = _sheet;
        _s.pending = undefined;
        _s.active = is_struct(_sheet) && QOL_Enabled("perfect_pitch") && !_s.online();
        if (_s.active) QOL_PitchStart(_s, _p, _sheet);
    }
    if (!is_struct(_sheet) || !_s.active) return;
    QOL_PitchSwing(_s, _p, _sheet);
    if (_sheet.locked || _sheet.time > _sheet.margin
        || _p.canUseActions || _p.action.current != 1 || is_undefined(_p.usingItem)) return;
    var _alt = _p.usingItem == _p.equippedItemAlt;
    var _key = _alt ? "__K_USE_ITEM_ALT" : "__K_USE_ITEM";
    if (!variable_global_get(_key + "_PRESSED")
        || Item.GetProperty(_p.usingItem, E_ITEM_DATA.id) != _sheet.itemID || !QOL_PitchCanPlay(_s, _p)) return;
    _s.pending = {beat: _sheet.patternCurrent, item: _p.usingItem, alt: _alt, key: _key, release: false};
});
