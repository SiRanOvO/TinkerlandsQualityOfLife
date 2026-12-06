/* Called synchronously with a GameMaker u16 cell buffer and a zeroed u32 histogram. */
__declspec(dllexport) double qol_count_interactables(const char *buffers, double cell_count, double slot_count) {
    size_t cells = (size_t)cell_count, slots = (size_t)slot_count;
    const uint16_t *ids = span(&buffers, cells * sizeof(*ids));
    uint32_t *counts = (uint32_t *)span(&buffers, slots * sizeof(*counts));
    if (!ids || !counts) return 0;
    for (size_t i = 0; i < cells; ++i) {
        uint16_t id = ids[i];
        if (id != 0 && id < slots) ++counts[id];
    }
    return 1;
}
