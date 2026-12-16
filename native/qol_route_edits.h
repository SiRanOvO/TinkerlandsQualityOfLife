enum { EDIT_LIMIT = 256 };

__declspec(dllexport) const char *qol_route_changes(const char *bindings) {
    static char changes[EDIT_LIMIT * 24 + 3];
    int count = index_data.count, used = 0;
    const uint16_t *ids = span(&bindings,count*2), *tiles = span(&bindings,count*2);
    if (!index_data.records || !ids || !tiles) return "";
    char *out = changes;
    *out++ = '[';
    for (int cell = 0; cell < count; ++cell) {
        if (ids[cell] == index_data.ids[cell] && tiles[cell] == index_data.tiles[cell]) continue;
        if (used == EDIT_LIMIT) return "";
        out += sprintf(out,"%s[%d,%u,%u]",used++ ? "," : "",cell,index_data.ids[cell],ids[cell]);
    }
    memcpy(out,"]",2);
    return changes;
}

__declspec(dllexport) const char *qol_route_patch(const char *bindings, const char *edits) {
    int count = index_data.count, width = index_data.width;
    const uint16_t *ids = span(&bindings,count*2), *tiles = span(&bindings,count*2);
    if (!index_data.records || !ids || !tiles || !*edits) return "";
    Graph *base = &index_data.graphs[0];
    if (!index_data.updated) {
        index_data.updated = malloc(index_data.capacity);
        if (!index_data.updated) return "";
        memcpy(index_data.updated,base->open,index_data.capacity);
    }
    int rebuild = 0, phase_changed = 0;
    while (*edits) {
        const char *before = edits;
        uintptr_t packed = number(&edits);
        if (edits == before || packed >= (uintptr_t)count * 8) { release(); return ""; }
        int cell = (int)(packed >> 3), wall = !!(packed & 4);
        int key = key_at(cell % width,cell / width);
        unsigned char open = packed & 3;
        phase_changed |= index_data.walls[key] != wall;
        index_data.walls[key] = wall;
        index_data.updated[key] = open;
        if (open != base->open[key] && (open || base->open[key] != 1)) rebuild = 1;
        index_data.ids[cell] = ids[cell];
        index_data.tiles[cell] = tiles[cell];
    }
    int added = memcmp(index_data.updated,base->open,index_data.capacity) != 0;
    return finish_update(phase_changed,rebuild,added);
}
