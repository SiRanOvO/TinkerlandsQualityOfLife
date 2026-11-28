// Five Gift Amity 1.0.0 -- Tinkerlands native mod runtime.
// All gift preferences add one fifth of the native maximum. The game's gift
// handling, daily limit, reward unlock and save system keep their normal flow.

function QOL_FGA_Update(_enabled) {
    if (!variable_global_exists("__CONF__")) return false;
    var _conf = variable_global_get("__CONF__");
    if (!is_struct(_conf) || !variable_struct_exists(_conf, "npc")) return false;
    var _npc = _conf.npc;
    if (!is_struct(_npc) || !variable_struct_exists(_npc, "AmityMax")) return false;
    var _patch = global.__QOL_AmityPatch;
    if (!_enabled) {
        if (!is_undefined(_patch) && _patch.npc == _npc) {
            if (_npc.AmityGainLike == _patch.gain) _npc.AmityGainLike = _patch.original[0];
            if (_npc.AmityGainNeutral == _patch.gain) _npc.AmityGainNeutral = _patch.original[1];
            if (_npc.AmityGainDislike == _patch.gain) _npc.AmityGainDislike = _patch.original[2];
        }
        global.__QOL_AmityPatch = undefined;
        return true;
    }
    var _maximum = _npc.AmityMax;
    if (!is_real(_maximum) || _maximum <= 0) return false;
    var _gain = _maximum / 5;
    if (is_undefined(_patch) || _patch.npc != _npc) {
        _patch = {npc: _npc, gain: _gain, original: [_npc.AmityGainLike, _npc.AmityGainNeutral, _npc.AmityGainDislike]};
        global.__QOL_AmityPatch = _patch;
    }
    _patch.gain = _gain;
    if (_npc.AmityGainLike != _gain) _npc.AmityGainLike = _gain;
    if (_npc.AmityGainNeutral != _gain) _npc.AmityGainNeutral = _gain;
    if (_npc.AmityGainDislike != _gain) _npc.AmityGainDislike = _gain;
    return true;
}

OnModLoad(function() {
    global.__QOL_AmityPatch = undefined;
});

OnModUpdate(function() {
    var _enabled = QOL_Enabled("five_gift_amity");
    QOL_FGA_Update(_enabled);
});
