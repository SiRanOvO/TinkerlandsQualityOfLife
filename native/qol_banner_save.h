/* Find the native v28/v30 save block header. Decompression stays in GameMaker. */
static const unsigned char *banner_tag(const unsigned char *p, const unsigned char *end,
                                      const char *tag, size_t len) {
    while ((size_t)(end - p) >= len) {
        p = memchr(p, '@', (size_t)(end - p) - len + 1);
        if (!p) return NULL;
        if (!memcmp(p, tag, len)) return p + len;
        ++p;
    }
    return NULL;
}

__declspec(dllexport) double qol_banner_save_binary(const char *address, double length) {
    size_t size = (size_t)length;
    const unsigned char *data = span(&address, size);
    if (!data || size < 24 || memcmp(data + size - 6, "@END@", 6)) return -1;
    const unsigned char *end = data + size;
    const unsigned char *basic = banner_tag(data, end, "@BASIC_DATA@", sizeof("@BASIC_DATA@"));
    if (!basic || end - basic < 3 || (memcmp(basic, "28", 3) && memcmp(basic, "30", 3))) return -1;
    const unsigned char *structs = banner_tag(basic, end, "@STRUCTS@", sizeof("@STRUCTS@"));
    if (!structs) return -1;
    const unsigned char *binary = banner_tag(structs, end, "@BINARY@", sizeof("@BINARY@"));
    return binary ? (double)(binary - data) : -1;
}
