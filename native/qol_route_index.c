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
    unsigned char *walls;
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

static void release(void) {
    for (int i = 0; i < MODE_COUNT; ++i) {
        Graph *g = &index_data.graphs[i];
        for (int a = 0; a < 4; ++a) free(g->potentials[a]);
        free(g->open); free(g->legal); free(g->junction); free(g->jump); free(g->component);
    }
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

/* With no corner cutting, cardinal edges alone give the same components. */
static void label_component(const Graph *g, int start, int *component, const unsigned char *fog) {
    int *queue = index_data.corners, used = 1;
    queue[0] = start;
    component[start] = start;
    for (int head=0; head<used; ++head) {
        int k = queue[head];
        unsigned directions = g->legal[k] & 15;
        while (directions) {
            int d = __builtin_ctz(directions);
            directions &= directions-1;
            int next = k + delta(d);
            if (component[next] || (fog && !cell_visible(fog,next))) continue;
            component[next] = start;
            queue[used++] = next;
        }
    }
}

static unsigned successors(const Graph *g, int k, int d) {
    if (g->junction[k]) return g->legal[k];
    unsigned mask = natural[d];
    const unsigned char *open = g->open + k;
    int w = index_data.stride;
    if (d == 0) mask |= (!open[-1-w] ? 40 : 0) | (!open[-1+w] ? 20 : 0);
    if (d == 1) mask |= (!open[1-w] ? 136 : 0) | (!open[1+w] ? 68 : 0);
    if (d == 2) mask |= (!open[-1-w] ? 66 : 0) | (!open[1-w] ? 17 : 0);
    if (d == 3) mask |= (!open[-1+w] ? 130 : 0) | (!open[1+w] ? 33 : 0);
    return g->legal[k] & mask;
}

static int prepare_graph(Graph *g, int mode, const unsigned char *walls, int top) {
    int w = index_data.width, h = index_data.height, stride = index_data.stride, n = index_data.capacity;
    g->legal = calloc(n, 1);
    g->junction = calloc(n, 1);
    g->jump = calloc((size_t)n * 8, sizeof(int16_t));
    g->component = calloc(n, sizeof(int));
    if (!g->legal || !g->junction || !g->jump || !g->component) return 0;
    for (int y = 0; y < h; ++y)
        for (int x = 0; x < w; ++x) {
            int k = key_at(x,y);
            if (mode) g->open[k] = !walls[k] && (!top || !walls[k-stride]);
            if (!g->open[k]) continue;
            /* A door changes the neighboring diagonal rules. Treat the entire
               affected 3x3 neighborhood as explicit, unpruned jump points. */
            if (!mode) for (int j = -1; j <= 1; ++j)
                for (int i = -1; i <= 1; ++i)
                    if (g->open[k+j*stride+i] == 2) g->junction[k] = 1;
        }
    for (int y = 0; y < h; ++y)
        for (int x = 0; x < w; ++x) {
            int k = key_at(x,y);
            if (!g->open[k]) continue;
            for (int d = 0; d < 8; ++d) {
                if (!g->open[k+delta(d)]) continue;
                if (d >= 4 && (g->open[k] != 1 || g->open[k+delta(d)] != 1
                    || g->open[k+vx[d]] != 1 || g->open[k+vy[d]*stride] != 1)) continue;
                g->legal[k] |= 1 << d;
            }
        }
    for (int y=0; y<h; ++y) for (int x=0; x<w; ++x) {
        int k = key_at(x,y);
        if (g->open[k] && !g->component[k]) label_component(g,k,g->component,NULL);
    }
    for (int d = 0; d < 8; ++d)
        for (int r = 0; r < h; ++r)
            for (int c = 0; c < w; ++c) {
                int k = key_at(vx[d] > 0 ? w - c - 1 : c, vy[d] > 0 ? h - r - 1 : r);
                if (!(g->legal[k] & (1 << d))) continue;
                int next = k + delta(d);
                int stop = g->junction[next];
                if (d < 4) stop |= !!(successors(g,next,d) & ~(1 << d));
                else stop |= g->jump[next*8+hx[d]] > 0 || g->jump[next*8+hy[d]] > 0;
                int farther = g->jump[next*8+d];
                g->jump[k*8+d] = stop ? 1 : farther > 0 ? farther + 1 : farther - 1;
            }
    return 1;
}

/* Both unweighted distances are metric lower bounds in combination:
   each cardinal move contributes (2A-D)+(D-A)=A, and each diagonal
   contributes (2A-D)+2(D-A)=D. */
static void flood(const Graph *g, int start, unsigned mask, uint32_t *dist, int *q) {
    memset(dist,0,index_data.capacity*sizeof(*dist));
    int count=0;
    dist[start]=1;
    q[count++]=start;
    for (int head=0;head<count;++head) {
        int k=q[head];
        unsigned directions=g->legal[k]&mask;
        while(directions) {
            int d=__builtin_ctz(directions);
            directions &= directions-1;
            int next=k+delta(d);
            if (!dist[next]) {dist[next]=dist[k]+1; q[count++]=next;}
        }
    }
}

static void prepare_potentials(Graph *g) {
    int w=index_data.width,h=index_data.height,n=index_data.capacity;
    if (n<65536) return;
    uint32_t *d4=malloc(n*sizeof(*d4)),*d8=malloc(n*sizeof(*d8));
    int *q=malloc(n*sizeof(*q));
    if (d4 && d8 && q) for (int i=0;i<4;++i) {
        int ax=(i&1)?w*7/8:w/8, ay=(i&2)?h*7/8:h/8;
        int start=-1, nearest=w*w+h*h+1;
        for (int y=0;y<h;++y) for (int x=0;x<w;++x) {
            int k=key_at(x,y), dx=ax-x, dy=ay-y, radius=dx*dx+dy*dy;
            if (g->legal[k] && radius<nearest) {nearest=radius; start=k;}
        }
        if (start<0) continue;
        uint64_t *field=malloc(n*sizeof(*field));
        if (!field) break;
        flood(g,start,15,d4,q); flood(g,start,255,d8,q);
        for (int k=0;k<n;++k) field[k] = (uint64_t)d4[k]*(DIAGONAL-AXIS)+(uint64_t)d8[k]*(2*AXIS-DIAGONAL);
        g->potentials[i]=field;
    }
    free(d4); free(d8); free(q);
}

__declspec(dllexport) const char *qol_route_prepare(const char *grid, const char *query) {
    unsigned format, w, h;
    if (strlen(grid) < 24 || !word(grid, &format) || format != 603 || !word(grid+8,&w) || !word(grid+16,&h)
        || !w || !h || w > 2048 || h > 2048 || w*h > 1000000 || strlen(grid) != 24 + (size_t)w*h*24) return "";
    int count = (int)(w*h), top = (int)number(&query);
    unsigned types_size = (unsigned)number(&query);
    const uint16_t *ids = span(&query, count * 2), *tiles = span(&query, count * 2);
    const unsigned char *types = span(&query, types_size);
    if (!ids || !tiles || !types || !types_size || types_size > 65536 || top > 1) return "";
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
    Graph *base = &index_data.graphs[0], *phase = &index_data.graphs[1];
    base->open = calloc(n,1); phase->open = calloc(n,1);
    unsigned char *walls = index_data.walls = malloc(n);
    if (!index_data.records || !index_data.ids || !index_data.tiles || !index_data.corners || !index_data.route
        || !index_data.dist || !index_data.next || !index_data.live_component || !base->open || !phase->open || !walls) {
        release(); return "";
    }
    memset(walls,1,n);
    memcpy(index_data.ids, ids, count * 2);
    memcpy(index_data.tiles, tiles, count * 2);
    grid += 24;
    for (unsigned x = 0; x < w; ++x) for (unsigned y = 0; y < h; ++y, grid += 24) {
        unsigned payload, flags;
        if (!word(grid+8,&payload) || !word(grid+16,&flags)) { release(); return ""; }
        int id = index_data.ids[y*w+x], k = key_at(x,y);
        unsigned char type = (unsigned)id < types_size ? types[id] : 0;
        walls[k] = type & 1;
        base->open[k] = type == 2 ? 2 : !payload && !(flags & UINT32_C(0x7fffffff));
    }
    int ok = prepare_graph(base,0,walls,0) && prepare_graph(phase,1,walls,top);
    if (!ok) { release(); return ""; }
    prepare_potentials(base);
    return "ok";
}

#include "qol_route_search.h"

static int nearby_solids(const Graph *g, int x, int y) {
    int count = 0;
    for (int j = y-7; j <= y+7; ++j)
        for (int i = x-7; i <= x+7; ++i)
            if (j < 0 || i < 0 || j >= index_data.height || i >= index_data.width || !g->open[key_at(i,j)]) ++count;
    return count;
}

#include "qol_route_frontier.h"

static int collect_corners(int start, int goal, const unsigned char *fog) {
    int n = 0, direction_x = 0, direction_y = 0;
    index_data.corners[n++] = goal;
    for (int k = goal; k != start;) {
        int p = index_data.records[k].parent;
        int x = coord_x(k)-coord_x(p), y = coord_y(k)-coord_y(p);
        int dx = (x>0)-(x<0), dy = (y>0)-(y<0);
        if (fog) {
            int a = coord_x(p), b = coord_y(p), count = abs(x)>abs(y) ? abs(x) : abs(y);
            for (int step=0; step<count; ++step) {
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

static const char *straight_result(FlightPoint from, FlightPoint to, int partial) {
    static char straight[128];
    snprintf(straight,sizeof straight,"{\"line\":[[%d,%d],[%d,%d]]%s}",from.x,from.y,to.x,to.y,
             partial ? ",\"edge\":true" : "");
    return straight;
}

static const char *indexed(unsigned mode, unsigned sx, unsigned sy, unsigned gx, unsigned gy, const char *bindings, int live_fog) {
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
        m = (FlightMap){index_data.width,index_data.height,index_data.stride,l,t,r,b,mode ? index_data.walls : g->open,fog,mode ? 0 : 1};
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
    if (!allow_closest && !g->open[goal]) return "";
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
        partial = component[requested]!=component[start] || (fog && !cell_visible(fog,requested));
        if (partial) {
            if (!allow_closest) return g->component[requested]!=g->component[start] ? "[]" : "";
            Frontier edge = frontier_find(g,&edge_map,component,start,ax,ay,from,click);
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
        n=collect_corners(a,z,live ? NULL : fog);
        if (n) break;
        if (!allow_closest) return "";
        memset(index_data.live_component,0,index_data.capacity*sizeof(int));
        label_component(g,start,index_data.live_component,fog);
        live=index_data.live_component;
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
    return indexed(mode,sx,sy,gx,gy,query,0);
}

__declspec(dllexport) const char *qol_route_query(double packed, const char *bindings) {
    if (!index_data.records || !(packed >= 0 && packed < 2199023255552.0)) return "";
    uint64_t code = (uint64_t)packed;
    unsigned mode = (unsigned)(code >> 40);
    unsigned start = (unsigned)((code >> 20) & 1048575), goal = (unsigned)(code & 1048575);
    unsigned w = (unsigned)index_data.width;
    return indexed(mode,start%w,start/w,goal%w,goal/w,bindings,1);
}
