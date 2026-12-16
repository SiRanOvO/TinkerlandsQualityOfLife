OnModLoad(function() {
    global.__QOL_Penguin = {online: QOL_MW_Native("net_is_connected"), game: undefined, cap: undefined};
});

OnModUpdate(function() {
    var _state = global.__QOL_Penguin;
    var _active = instance_exists(MY_PLAYER) && QOL_Enabled("penguin_interest") && !_state.online();
    var _game = _active ? variable_global_get("__CONF__").game : undefined;
    if (_state.game == _game) return;
    if (!is_undefined(_state.game) && _state.game.BankInterestsMax == infinity)
        _state.game.BankInterestsMax = _state.cap;
    _state.game = _game;
    if (_active) {
        _state.cap = _game.BankInterestsMax;
        _game.BankInterestsMax = infinity;
    }
});
