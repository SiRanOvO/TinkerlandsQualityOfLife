#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { LIMIT = 1000000, AXIS = 1136689, DIAGONAL = 1607521, MAX_BLOCKED = 16 };
static const int dx[] = {1, -1, 0, 0, 1, 1, -1, -1};
static const int dy[] = {0, 0, 1, -1, 1, -1, 1, -1};

typedef struct { uint64_t cost; unsigned exposure; int from; unsigned char open, tight; } Cell;
typedef struct { int key; uint64_t cost, priority; unsigned exposure; } Node;
typedef struct { Node *nodes; size_t length, capacity; } Heap;

static int hex_digit(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

static int hex_word(const char *text, uint32_t *value) {
    *value = 0;
    for (unsigned i = 0; i < 4; ++i) {
        int hi = hex_digit(text[2 * i]), lo = hex_digit(text[2 * i + 1]);
        if (hi < 0 || lo < 0) return 0;
        *value |= (uint32_t)(hi * 16 + lo) << (8 * i);
    }
    return 1;
}

static int read_cells(const char *text, Cell *cells, unsigned width, unsigned height) {
    for (unsigned x = 0; x < width; ++x) {
        for (unsigned y = 0; y < height; ++y, text += 24) {
            uint32_t type, payload, flags;
            if (!hex_word(text, &type) || (type != 0 && type != 13)
                || !hex_word(text + 8, &payload) || !hex_word(text + 16, &flags)) return 0;
            cells[y * width + x].open = (payload == 0 && (flags & UINT32_C(0x7fffffff)) == 0);
        }
    }
    return 1;
}

static int base64_digit(char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    return c == '+' ? 62 : c == '/' ? 63 : -1;
}

static int decode_bytes(const char *text, size_t length, unsigned char *out, unsigned count) {
    if (length != (size_t)((count + 2) / 3) * 4) return 0;
    unsigned decoded = 0, bits = 0, accumulator = 0;
    for (size_t i = 0; i < length && text[i] != '='; ++i) {
        int digit = base64_digit(text[i]);
        if (digit < 0) return 0;
        accumulator = (accumulator << 6) | (unsigned)digit;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            if (decoded >= count) return 0;
            out[decoded++] = (accumulator >> bits) & 255;
        }
    }
    return decoded == count;
}

static unsigned tile_type(const unsigned char *ids, const unsigned char *types, unsigned key) {
    unsigned id = ids[key * 2] | ((unsigned)ids[key * 2 + 1] << 8);
    return types[id];
}

// A phase route uses the same footprint and wall classification as movement.
// The world's live ID buffer already covers the whole region; do not repeatedly
// build and re-solve an incomplete wall grid from sampled candidate routes.
static int apply_world(const char *map, Cell *cells, int w, int h, int phased, const int bounds[4]) {
    const char *split = strchr(map, ':');
    if (!split) return 0;
    unsigned count = (unsigned)(w * h);
    unsigned char *ids = malloc(count * 2);
    unsigned char *types = calloc(65536, 1);
    const char *payload = split + 1;
    size_t n = strlen(payload);
    unsigned type_count = (unsigned)(n / 4) * 3;
    if (n && payload[n - 1] == '=') --type_count;
    if (n > 1 && payload[n - 2] == '=') --type_count;
    if (!ids || !types || n < 4 || type_count > 65536 ||
        !decode_bytes(map, (size_t)(split - map), ids, count * 2) ||
        !decode_bytes(payload, n, types, type_count)) {
        free(ids); free(types); return 0;
    }
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            unsigned key = (unsigned)(y * w + x);
            unsigned type = tile_type(ids, types, key);
            if (!phased) {
                if (!cells[key].open && type == 2) cells[key].open = 2;
                continue;
            }
            int l = x + bounds[0], t = y + bounds[1], r = x + bounds[2], b = y + bounds[3];
            if (l < 0 || r >= w || t < 0 || b >= h) continue;
            int wall = 0;
            for (int j = t; j <= b && !wall; ++j)
                for (int i = l; i <= r && !wall; ++i)
                    wall = (tile_type(ids, types, (unsigned)(j * w + i)) & 1) != 0;
            if (!wall) cells[key].open = 1;
        }
    }
    free(ids); free(types);
    return 1;
}

static int read_fog(const char *text, Cell *cells, unsigned count) {
    if (!*text) return 1;
    if (strlen(text) != (size_t)((count + 2) / 3) * 4) return 0;
    unsigned decoded = 0, bits = 0, accumulator = 0;
    for (; *text && *text != '='; ++text) {
        int digit = base64_digit(*text);
        if (digit < 0) return 0;
        accumulator = (accumulator << 6) | (unsigned)digit;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            if (decoded >= count) return 0;
            if ((accumulator >> bits) & 255) cells[decoded].open = 0;
            ++decoded;
        }
    }
    return decoded == count;
}

static int precedes(Node a, Node b) {
    if (a.priority != b.priority) return a.priority < b.priority;
    if (a.exposure != b.exposure) return a.exposure < b.exposure;
    return a.cost > b.cost;
}

static int push(Heap *heap, Node node) {
    if (heap->length == heap->capacity) {
        size_t capacity = heap->capacity ? heap->capacity * 2 : 1024;
        if (capacity > (size_t)LIMIT * 16) return 0;
        Node *nodes = realloc(heap->nodes, capacity * sizeof(*nodes));
        if (!nodes) return 0;
        heap->nodes = nodes; heap->capacity = capacity;
    }
    size_t i = heap->length++;
    while (i && precedes(node, heap->nodes[(i - 1) / 2])) {
        heap->nodes[i] = heap->nodes[(i - 1) / 2];
        i = (i - 1) / 2;
    }
    heap->nodes[i] = node;
    return 1;
}

static Node pop(Heap *heap) {
    Node result = heap->nodes[0], last = heap->nodes[--heap->length];
    size_t i = 0;
    while (2 * i + 1 < heap->length) {
        size_t child = 2 * i + 1;
        if (child + 1 < heap->length && precedes(heap->nodes[child + 1], heap->nodes[child])) ++child;
        if (!precedes(heap->nodes[child], last)) break;
        heap->nodes[i] = heap->nodes[child];
        i = child;
    }
    heap->nodes[i] = last;
    return result;
}

static uint64_t estimate(int x, int y, int gx, int gy, int adjacent) {
    int a = abs(x - gx), b = abs(y - gy), diagonal = a < b ? a : b;
    uint64_t score = (uint64_t)(a + b - 2 * diagonal) * AXIS + (uint64_t)diagonal * DIAGONAL;
    return adjacent && score >= AXIS ? score - AXIS : score;
}

static int passable(Cell *cells, int width, int height, int x, int y) {
    return x >= 0 && x < width && y >= 0 && y < height && cells[y * width + x].open;
}

static int allowed(int a, int b, const int edges[][2], int count) {
    for (int i = 0; i < count; ++i) {
        if ((a == edges[i][0] && b == edges[i][1]) || (b == edges[i][0] && a == edges[i][1])) return 0;
    }
    return 1;
}

static int search(Cell *cells, int width, int height, int start, int gx, int gy, int adjacent,
                  int approach, const int edges[][2], int edge_count) {
    Heap queue = {0};
    int goal = gy * width + gx, result = -1;
    const uint64_t first = 1;
    uint64_t best_cost = 0;
    int64_t closest = INT64_MAX;
    int bound = adjacent && !approach;
    cells[start].cost = first;
    if (!push(&queue, (Node){start, first, first + estimate(start % width, start / width, gx, gy, bound), 0})) return -2;
    while (queue.length) {
        Node node = pop(&queue);
        if (cells[node.key].cost != node.cost || cells[node.key].exposure != node.exposure) continue;
        int x = node.key % width, y = node.key / width;
        int ex = x - gx, ey = y - gy;
        if (!adjacent ? node.key == goal : !approach && abs(ex) + abs(ey) == 1) { result = node.key; break; }
        if (approach && cells[node.key].open == 1) {
            // Rank only settled cells in the start component, not nearby but
            // disconnected ground across a wall. Equal distances favor shorter travel.
            int64_t distance = (int64_t)ex*ex + (int64_t)ey*ey;
            if (distance < closest || (distance == closest && node.cost < best_cost)) {
                result = node.key; closest = distance; best_cost = node.cost;
                // Every cardinal neighbor has the same remaining heuristic.
                if (adjacent && distance == 1) break;
            }
        }
        for (int i = 0; i < 8; ++i) {
            int nx = x + dx[i], ny = y + dy[i];
            if (!passable(cells, width, height, nx, ny)) continue;
            if (i >= 4 && (!passable(cells, width, height, nx, y) || !passable(cells, width, height, x, ny))) continue;
            int key = ny * width + nx;
            // A closed door is an interactive crossing, not a diagonal shortcut.
            if (i >= 4 && (cells[node.key].open == 2 || cells[key].open == 2 ||
                          cells[y * width + nx].open == 2 || cells[ny * width + x].open == 2)) continue;
            if (!allowed(node.key, key, edges, edge_count)) continue;
            uint64_t cost = node.cost + (i < 4 ? AXIS : DIAGONAL);
            unsigned exposure = node.exposure + cells[key].tight;
            if (cells[key].cost && (cells[key].cost < cost || (cells[key].cost == cost && cells[key].exposure <= exposure))) continue;
            cells[key].cost = cost;
            cells[key].exposure = exposure;
            cells[key].from = i;
            if (!push(&queue, (Node){key, cost, cost + estimate(nx, ny, gx, gy, bound), exposure})) {
                result = -2; goto complete;
            }
        }
    }
complete:
    free(queue.nodes);
    return result;
}

static int read_number(const char **text, int *value) {
    char *tail;
    long parsed = strtol(*text, &tail, 10);
    if (*text == tail || parsed < 0 || parsed >= LIMIT) return 0;
    *text = tail; *value = (int)parsed;
    return 1;
}

static char *output;

// The runner invokes the DLL synchronously on the game thread and copies the result.
// Empty string requests script fallback. A valid empty array means no route exists.
static const char *solve(const char *grid, const char *fog, const char *query, const char *world) {
    uint32_t format, width = 0, height = 0;
    int sx, sy, gx, gy, edge_count;
    int phased = 0, approach = 0, bounds[4] = {0};
    int edges[MAX_BLOCKED][2];
    size_t length = strlen(grid);
    if (world) {
        int w, h;
        if (!read_number(&query, &w) || !read_number(&query, &h) || !read_number(&query, &phased) || phased > 1) return "";
        width = (unsigned)w; height = (unsigned)h;
        if (phased) {
            for (int i = 0; i < 4; ++i) {
                if (!read_number(&query, &bounds[i]) || bounds[i] > 16) return "";
                bounds[i] -= 8;
            }
            if (bounds[0] > bounds[2] || bounds[1] > bounds[3]) return "";
        }
    }
    if (!phased) {
        uint32_t grid_width, grid_height;
        if (length < 24 || !hex_word(grid, &format) || format != 603 || !hex_word(grid + 8, &grid_width)
            || !hex_word(grid + 16, &grid_height)) return "";
        if (world && (width != grid_width || height != grid_height)) return "";
        width = grid_width; height = grid_height;
    }
    if (width == 0 || height == 0 || height > LIMIT / width) return "";
    unsigned count = width * height;
    if ((!phased && length != 24 + (size_t)count * 24) || !read_number(&query, &sx) || !read_number(&query, &sy)
        || !read_number(&query, &gx) || !read_number(&query, &gy) || !read_number(&query, &edge_count)
        || (unsigned)sx >= width || (unsigned)gx >= width || (unsigned)sy >= height || (unsigned)gy >= height
        || edge_count > MAX_BLOCKED) return "";
    for (int i = 0; i < edge_count; ++i) {
        if (!read_number(&query, &edges[i][0]) || !read_number(&query, &edges[i][1])
            || (unsigned)edges[i][0] >= count || (unsigned)edges[i][1] >= count) return "";
    }
    if (*query && (!read_number(&query, &approach) || approach > 1 || *query)) return "";
    Cell *cells = calloc(count, sizeof(*cells));
    if (!cells) return "";
    if ((!phased && !read_cells(grid + 24, cells, width, height)) ||
        (world && !apply_world(world, cells, (int)width, (int)height, phased, bounds)) ||
        !read_fog(fog, cells, count)) { free(cells); return ""; }
    if (world && !phased) {
        for (unsigned y = 1; y + 1 < height; ++y) for (unsigned x = 1; x + 1 < width; ++x) {
            unsigned key = y * width + x;
            // Break equal-length ties away from collision edges; never make a
            // physically longer path win merely because it is more open.
            if (cells[key].open == 1) {
                cells[key].tight = !cells[key - 1].open + !cells[key + 1].open
                    + !cells[key - width].open + !cells[key + width].open;
            }
        }
    }
    int start = sy * (int)width + sx, goal = gy * (int)width + gx;
    int found = search(cells, (int)width, (int)height, start, gx, gy, !cells[goal].open, approach, edges, edge_count);
    if (found < 0) { free(cells); return found == -1 ? "[]" : ""; }
    int *corners = malloc((size_t)count * sizeof(*corners));
    if (!corners) { free(cells); return ""; }
    unsigned used = 0;
    corners[used++] = found;
    for (int key = found, previous = -1; key != start;) {
        int direction = cells[key].from;
        if (previous != -1 && previous != direction) corners[used++] = key;
        previous = direction;
        key -= dy[direction] * (int)width + dx[direction];
    }
    if (found != start) corners[used++] = start;
    free(cells);
    free(output);
    output = malloc((size_t)used * 26 + 3);
    if (!output) { free(corners); return ""; }
    char *out = output;
    *out++ = '[';
    for (unsigned i = used; i > 0; --i) {
        int key = corners[i - 1];
        out += sprintf(out, "[%d,%d]%s", (key % (int)width) * 16 + 8,
            (key / (int)width) * 16 + 8, i > 1 ? "," : "]");
    }
    free(corners);
    return output;
}

__declspec(dllexport) const char *qol_route(const char *grid, const char *fog, const char *query) {
    return solve(grid, fog, query, NULL);
}

__declspec(dllexport) const char *qol_route_world(const char *grid, const char *fog, const char *query, const char *world) {
    return solve(grid, fog, query, world);
}
