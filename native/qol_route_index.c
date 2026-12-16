#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#include "qol_route_flight.h"

/* Cardinal forced-neighbor and diagonal component rules for the no-cutting
   version of Jump Point Search (Harabor & Grastien, SoCS 2012). An index stores
   only topology, never the result of a particular start/goal query. */
enum { AXIS = 1136689, DIAGONAL = 1607521, MODE_COUNT = 2 };
static const int vx[] = {1,-1,0,0,1,1,-1,-1}, vy[] = {0,0,1,-1,1,-1,1,-1};
static const int hx[] = {0,0,0,0,0,0,1,1}, hy[] = {0,0,0,0,2,3,2,3};
static const int natural[] = {1,2,4,8,21,41,70,138};

typedef struct { uint64_t cost; int parent; unsigned generation; } Record;
typedef struct { uint64_t priority, cost; int key; unsigned position; } Entry;
typedef struct { Entry node; int next; } RadixEntry;
typedef struct {
    unsigned char *open, *legal, *junction;
    int16_t *jump;
    int *component;
    uint64_t *potentials[4];
} Graph;
static struct {
    int width, height, count, stride, capacity, heap_size, heap_capacity;
    unsigned generation;
    uint16_t *ids, *tiles;
    unsigned char *walls, *updated, *phase_updated;
    int top;
    Graph graphs[MODE_COUNT];
    Record *records;
    RadixEntry *heap;
    int buckets[64], used;
    uint64_t nonempty, last;
    int *corners;
    int *live_component;
    FlightPoint *route;
    double *dist;
    int *next;
    char *output;
} index_data;

static int digit(char c) {
    return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10
        : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;
}

static int word(const char *text, unsigned *value) {
    *value = 0;
    for (int i = 0; i < 4; ++i) {
        int a = digit(text[i * 2]), b = digit(text[i * 2 + 1]);
        if (a < 0 || b < 0) return 0;
        *value |= (unsigned)(a * 16 + b) << (8 * i);
    }
    return 1;
}

static uintptr_t number(const char **src) {
    while (**src == ' ') ++*src;
    uintptr_t n = 0;
    for (; **src >= '0' && **src <= '9'; ++*src) n = n * 10 + (**src - '0');
    return n;
}

/* Borrow GameMaker buffers only for this call. Never store a runner pointer.
   Validate the span before dereferencing any address received by the ABI. */
static const void *span(const char **src, size_t size) {
    uintptr_t p = number(src), end = p + size;
    MEMORY_BASIC_INFORMATION m;
    if (!p || end < p) return NULL;
    for (uintptr_t at = p; at < end;) {
        if (!VirtualQuery((void *)at, &m, sizeof(m)) || m.State != MEM_COMMIT
            || m.Protect & (PAGE_GUARD | PAGE_NOACCESS)) return NULL;
        uintptr_t next = (uintptr_t)m.BaseAddress + m.RegionSize;
        if (next <= at) return NULL;
        at = next;
    }
    return (const void *)p;
}

#include "qol_interactable_counts.h"
#include "qol_banner_save.h"

static void clear_graph(Graph *g) {
    for (int a = 0; a < 4; ++a) free(g->potentials[a]);
    free(g->open); free(g->legal); free(g->junction); free(g->jump); free(g->component);
    memset(g, 0, sizeof(*g));
}

static void release(void) {
    for (int i = 0; i < MODE_COUNT; ++i) clear_graph(&index_data.graphs[i]);
    free(index_data.updated);
    free(index_data.phase_updated);
    free(index_data.ids); free(index_data.tiles); free(index_data.records); free(index_data.walls);
    free(index_data.heap); free(index_data.corners); free(index_data.output);
    free(index_data.route); free(index_data.dist); free(index_data.next); free(index_data.live_component);
    memset(&index_data, 0, sizeof(index_data));
}

static int key_at(int x, int y) { return (y + 1) * index_data.stride + x + 1; }
static int coord_x(int k) { return k % index_data.stride - 1; }
static int coord_y(int k) { return k / index_data.stride - 1; }
static int delta(int direction) { return vx[direction] + vy[direction] * index_data.stride; }

static int cell_visible(const unsigned char *fog, int key) {
    return !fog[(coord_y(key)*index_data.width+coord_x(key))*4+3];
}

#include "qol_route_graph.h"

static int allocate_index(int w, int h, int count) {
    release();
    index_data.width = (int)w; index_data.height = (int)h; index_data.count = count;
    index_data.stride = (int)w + 2; index_data.capacity = ((int)h + 2) * index_data.stride;
    int n = index_data.capacity;
    index_data.records = calloc(n, sizeof(Record));
    index_data.ids = malloc(count * 2);
    index_data.tiles = malloc(count * 2);
    index_data.corners = malloc(count * sizeof(int));
    index_data.live_component = malloc(n * sizeof(int));
    index_data.route = malloc((count+2) * sizeof(FlightPoint));
    index_data.dist = malloc((count+2) * sizeof(double));
    index_data.next = malloc((count+2) * sizeof(int));
    index_data.walls = malloc(n);
    if (!index_data.records || !index_data.ids || !index_data.tiles || !index_data.corners || !index_data.route
        || !index_data.dist || !index_data.next || !index_data.live_component || !index_data.walls) {
        release(); return 0;
    }
    return 1;
}

static int rebuild_walk(void) {
    Graph *base = &index_data.graphs[0];
    int initial = !base->open;
    clear_graph(base);
    base->open = index_data.updated;
    index_data.updated = NULL;
    if (!prepare_graph(base,0)) { release(); return 0; }
    if (initial) prepare_potentials(base);
    return 1;
}

static int update_phase(void) {
    Graph *phase = &index_data.graphs[1];
    int size = index_data.capacity, stride = index_data.stride;
    unsigned char *open = index_data.phase_updated;
    if (!open) open = calloc(size,1);
    if (!open) return 0;
    index_data.phase_updated = NULL;
    int rebuild = !phase->open;
    for (int key = stride; key < size - stride; ++key) {
        open[key] = !index_data.walls[key] && (!index_data.top || !index_data.walls[key-stride]);
        if (!rebuild && open[key] && !phase->open[key]) rebuild = 1;
    }
    if (rebuild) {
        clear_graph(phase);
        phase->open = open;
        return prepare_graph(phase,1);
    }
    if (memcmp(open,phase->open,size)) index_data.phase_updated = open;
    else free(open);
    return 1;
}

static const char *finish_update(int phase_changed, int rebuild, int added) {
    if (phase_changed && !update_phase()) { release(); return ""; }
    if (rebuild) {
        if (!rebuild_walk()) return "";
    } else if (!added) {
        free(index_data.updated);
        index_data.updated = NULL;
    }
    return "ok";
}

#include "qol_route_edits.h"

__declspec(dllexport) const char *qol_route_prepare(const char *grid, const char *query) {
    unsigned format, w, h;
    size_t length = strlen(grid);
    if (length < 24 || !word(grid, &format) || format != 603 || !word(grid+8,&w) || !word(grid+16,&h)
        || !w || !h || w > 2048 || h > 2048 || w*h > 1000000 || length != 24 + (size_t)w*h*24) return "";
    int count = (int)(w*h), top = (int)number(&query);
    unsigned types_size = (unsigned)number(&query);
    const uint16_t *ids = span(&query, count * 2), *tiles = span(&query, count * 2);
    const unsigned char *types = span(&query, types_size);
    if (!ids || !tiles || !types || !types_size || types_size > 65536 || top > 1) return "";
    if ((index_data.width != (int)w || index_data.height != (int)h)
        && !allocate_index(w,h,count)) return "";
    int n = index_data.capacity;
    Graph *base = &index_data.graphs[0], *phase = &index_data.graphs[1];
    unsigned char *walls = index_data.walls;
    int phase_changed = !phase->open || index_data.top != top;
    int rebuild = !base->open, added = 0;
    index_data.top = top;
    if (!index_data.updated) index_data.updated = calloc(n,1);
    if (!index_data.updated) { release(); return ""; }
    if (!phase->open) memset(walls,1,n);
    memcpy(index_data.ids, ids, count * 2);
    memcpy(index_data.tiles, tiles, count * 2);
    grid += 24;
    for (unsigned x = 0; x < w; ++x) for (unsigned y = 0; y < h; ++y, grid += 24) {
        // The engine writes empty occupancy as positive or negative zero. Validate
        // nonzero words using the same parser, including other numeric encodings.
        int empty = memcmp(grid+8, "00000000000000", 14) == 0
            && grid[23]=='0' && (grid[22]=='0' || grid[22]=='8');
        if (!empty) {
            unsigned payload, flags;
            if (!word(grid+8,&payload) || !word(grid+16,&flags)) { release(); return ""; }
            empty = !payload && !(flags & UINT32_C(0x7fffffff));
        }
        int id = index_data.ids[y*w+x], k = key_at(x,y);
        unsigned char type = (unsigned)id < types_size ? types[id] : 0;
        phase_changed |= walls[k] != (type & 1);
        walls[k] = type & 1;
        unsigned char cell = type == 2 ? 2 : empty;
        index_data.updated[k] = cell;
        if (!rebuild && cell != base->open[k]) {
            // Only losing ordinary floor preserves the old graph as a superset.
            if (cell == 0 && base->open[k] == 1) added = 1;
            else rebuild = 1;
        }
    }
    return finish_update(phase_changed,rebuild,added);
}

#include "qol_route_search.h"

static int nearby_solids(const Graph *g, int x, int y) {
    int count = 0;
    for (int j = y-7; j <= y+7; ++j)
        for (int i = x-7; i <= x+7; ++i)
            if (j < 0 || i < 0 || j >= index_data.height || i >= index_data.width || !g->open[key_at(i,j)]) ++count;
    return count;
}

static int collect_corners(int start, int goal, const unsigned char *fog, const unsigned char *updated) {
    int n = 0, direction_x = 0, direction_y = 0;
    index_data.corners[n++] = goal;
    for (int k = goal; k != start;) {
        int p = index_data.records[k].parent;
        int x = coord_x(k)-coord_x(p), y = coord_y(k)-coord_y(p);
        int dx = (x>0)-(x<0), dy = (y>0)-(y<0);
        if (fog || updated) {
            int a = coord_x(p), b = coord_y(p), count = abs(x)>abs(y) ? abs(x) : abs(y);
            for (int step=0; step<count; ++step) {
                // An old shortest path is still optimal if every step is legal,
                // including both side cells of each no-corner-cutting diagonal.
                if (updated) {
                    int here = key_at(a,b);
                    if (!updated[here + dx + dy*index_data.stride] ||
                        (dx && dy && (!updated[here+dx] || !updated[here+dy*index_data.stride]))) return -1;
                }
                if (!fog) { a += dx; b += dy; continue; }
                int offset = b*index_data.width+a;
                if (dx && dy && (fog[(offset+dx)*4+3] || fog[(offset+dy*index_data.width)*4+3])) return 0;
                a += dx; b += dy;
                if (fog[(b*index_data.width+a)*4+3]) return 0;
            }
        }
        if ((direction_x || direction_y) && (direction_x!=dx || direction_y!=dy)) index_data.corners[n++] = k;
        direction_x=dx; direction_y=dy; k=p;
    }
    if (goal != start) index_data.corners[n++] = start;
    return n;
}

#include "qol_route_frontier.h"

static const char *straight_result(FlightPoint from, FlightPoint to, int partial) {
    static char straight[128];
    snprintf(straight,sizeof straight,"{\"line\":[[%d,%d],[%d,%d]]%s}",from.x,from.y,to.x,to.y,
             partial ? ",\"edge\":true" : "");
    return straight;
}

static const char *search_index(unsigned mode, unsigned sx, unsigned sy, unsigned gx, unsigned gy, const char *bindings, int live_fog) {
    if (!index_data.records) return "";
    if (mode >= MODE_COUNT || sx >= (unsigned)index_data.width || gx >= (unsigned)index_data.width ||
        sy >= (unsigned)index_data.height || gy >= (unsigned)index_data.height) return "";
    size_t bytes = (size_t)index_data.count * 2;
    const void *ids = span(&bindings,bytes);
    if (!ids || memcmp(ids,index_data.ids,bytes)) return "dirty";
    if (mode == 0) {
        const void *tiles = span(&bindings,bytes);
        if (!tiles || memcmp(tiles,index_data.tiles,bytes)) return "dirty";
    } else {
        number(&bindings); /* Terrain flags do not affect the phoenix's wall mask. */
    }
    const unsigned char *fog = live_fog ? span(&bindings,bytes * 2) : NULL;
    if (live_fog && !fog) return "";
    Graph *g = &index_data.graphs[mode];
    int start = key_at(sx,sy), requested = key_at(gx,gy), goal = requested;
    const unsigned char *updated = mode ? index_data.phase_updated : index_data.updated;
    if (updated && !updated[start]) return "";
    unsigned flight = fog ? (unsigned)number(&bindings) : 0;
    int ax = 8, ay = 8;
    int around_count = 0;
    FlightPoint around[4];
    FlightPoint from = {0}, click = {(int)gx*16+8,(int)gy*16+8}, landing = {0};
    int allow_closest = 0, partial = 0;
    FlightMap m = {0};
    if (flight) {
        ax = (int)number(&bindings); ay = (int)number(&bindings);
        from = (FlightPoint){(int)number(&bindings), (int)number(&bindings)};
        int l = (int)number(&bindings)-64, t = (int)number(&bindings)-64;
        int r = (int)number(&bindings)-64, b = (int)number(&bindings)-64;
        if (ax > 15 || ay > 15 || from.x < 0 || from.y < 0 || from.x >= index_data.width * 16 || from.y >= index_data.height * 16
            || l > r || t > b || l < -32 || t < -32 || r > 32 || b > 32) return "";
        m = (FlightMap){index_data.width,index_data.height,index_data.stride,l,t,r,b,mode ? index_data.walls : (updated ? updated : g->open),fog,mode ? 0 : 1};
        allow_closest = flight == 2 && number(&bindings) != 0;
        if (allow_closest) {
            click.x = (int)number(&bindings); click.y = (int)number(&bindings);
            if (click.x/16 != (int)gx || click.y/16 != (int)gy || click.x<0 || click.y<0) return "";
        }
        if (flight == 2 && (sx != gx || sy != gy)
            && (!allow_closest || (g->component[start]==g->component[goal] && cell_visible(fog,goal)))) {
            FlightPoint to = {(int)gx * 16 + 8, (int)gy * 16 + 8};
            FlightPoint hit = {-1,-1};
            if (flight_sweep(&m,from,to,&hit)) return straight_result(from,to,0);
            if (g->open[start] == 1 && g->open[goal] == 1) around_count = flight_rectangle(&m,from,to,hit,around);
        }
    }
    if (!g->open[start] || (fog && !cell_visible(fog,start))) return "";
    if (!allow_closest && !(updated ? updated : g->open)[goal]) return "";
    int n, reverse;
    const int *live = NULL;
    FlightMap edge_map=m;
    if (!mode && flight) {
        /* Foot sprite right/bottom are passed as exclusive. At low speed
           the native walker also keeps a lower collision probe against walls. */
        edge_map.right-=2;
        if (edge_map.right<5) edge_map.right=5;
        if (edge_map.bottom<3) edge_map.bottom=3;
    }
    for (;;) {
        const int *component = live ? live : g->component;
        partial = component[requested]!=component[start] || (fog && !cell_visible(fog,requested)) || (updated && !updated[requested]);
        if (partial) {
            if (!allow_closest) return !fog || g->component[requested]!=g->component[start] ? "[]" : "";
            if (updated && !live) {
                live = live_region(g,start,fog,updated);
                continue;
            }
            Frontier edge = frontier_find(g,&edge_map,component,start,ax,ay,from,click);
            if (!live && edge.fog_cut) {
                live = live_region(g,start,fog,updated);
                continue;
            }
            if (edge.key<0) return "";
            goal = edge.key; landing = edge.point;
            if (flight_clear(&edge_map,from,landing)) return straight_result(from,landing,1);
        } else goal = requested;
        int tx=coord_x(goal), ty=coord_y(goal);
        // The same undirected path can be searched from the more constrained end.
        reverse = mode == 0 && !live && distance8(tx-(int)sx,ty-(int)sy)>128*AXIS
            && nearby_solids(g,tx,ty)>nearby_solids(g,sx,sy);
        int a=reverse ? goal : start, z=reverse ? start : goal;
        int found=find_path(g,a,z,coord_x(z),coord_y(z),live);
        if (found == -2) return "";
        if (found == -1) return "[]";
        n=collect_corners(a,z,live ? NULL : fog,live ? NULL : updated);
        if (n > 0) break;
        if (!n && !allow_closest) return "";
        live = live_region(g,start,fog,updated);
    }
    for (int i=0; i<n; ++i) {
        int k = index_data.corners[reverse ? i : n-i-1];
        index_data.route[i] = (FlightPoint){coord_x(k)*16+ax,coord_y(k)*16+ay};
    }
    if (partial && square_distance(index_data.route[n-1],landing)) index_data.route[n++]=landing;
    int original_count = n;
    if (flight == 2) n = flight_refine(partial ? &edge_map : &m,index_data.route,n,index_data.dist,index_data.next);
    int continuous = n < original_count;
    if (!partial && around_count) {
        double old = 0, newer = 0;
        for (int i=1;i<n;i++) old += flight_distance(index_data.route[i-1],index_data.route[i]);
        for (int i=1;i<around_count;i++) newer += flight_distance(around[i-1],around[i]);
        if (newer < old) { n=around_count; memcpy(index_data.route,around,n*sizeof(*around)); continuous=1; }
    }
    free(index_data.output);
    index_data.output = malloc((size_t)n * 26 + 32);
    if (!index_data.output) return "";
    char *out = index_data.output;
    if (continuous || partial) out += sprintf(out,"{\"line\":");
    *out++ = '[';
    for (int i=0; i<n; ++i) {
        FlightPoint p = index_data.route[i];
        out += sprintf(out,"[%d,%d]%s",p.x,p.y,i+1<n?",":"]");
    }
    if (partial) memcpy(out,",\"edge\":true}",14);
    else if (continuous) memcpy(out,"}",2);
    return index_data.output;
}



__declspec(dllexport) const char *qol_route_indexed(const char *query) {
    unsigned mode = (unsigned)number(&query), sx = (unsigned)number(&query), sy = (unsigned)number(&query);
    unsigned gx = (unsigned)number(&query), gy = (unsigned)number(&query);
    return search_index(mode,sx,sy,gx,gy,query,0);
}

__declspec(dllexport) const char *qol_route_query(double packed, const char *bindings) {
    if (!index_data.records || !(packed >= 0 && packed < 2199023255552.0)) return "";
    uint64_t code = (uint64_t)packed;
    unsigned mode = (unsigned)(code >> 40);
    unsigned start = (unsigned)((code >> 20) & 1048575), goal = (unsigned)(code & 1048575);
    unsigned w = (unsigned)index_data.width;
    return search_index(mode,start%w,start/w,goal%w,goal/w,bindings,1);
}
