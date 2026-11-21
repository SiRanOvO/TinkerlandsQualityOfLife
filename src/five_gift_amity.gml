// Five Gift Amity 1.0.0 -- Tinkerlands native mod runtime.
// All gift preferences add one fifth of the native maximum. The game's gift
// handling, daily limit, reward unlock and save system keep their normal flow.

function FGA_Apply() {
    if (!variable_global_exists("__CONF__")) return false;
    var _conf = variable_global_get("__CONF__");
    if (!is_struct(_conf) || !variable_struct_exists(_conf, "npc")) return false;
    var _npc = _conf.npc;
    if (!is_struct(_npc) || !variable_struct_exists(_npc, "AmityMax")) return false;
    var _maximum = _npc.AmityMax;
    if (!is_real(_maximum) || _maximum <= 0) return false;
    var _gain = _maximum / 5;
    if (_npc.AmityGainLike != _gain) _npc.AmityGainLike = _gain;
    if (_npc.AmityGainNeutral != _gain) _npc.AmityGainNeutral = _gain;
    if (_npc.AmityGainDislike != _gain) _npc.AmityGainDislike = _gain;
    return true;
}

OnModLoad(function() {
    if (FGA_Apply()) show_debug_message("FiveGiftAmity: loaded 1.0.0 (all gifts add 20% of maximum)");
    else show_debug_message("FiveGiftAmity: ERROR unsupported NPC amity configuration");
});

OnModUpdate(function() {
    FGA_Apply();
});
