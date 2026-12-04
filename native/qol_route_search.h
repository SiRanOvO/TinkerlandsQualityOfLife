/* Consistent octile and landmark estimates keep priorities monotone.
   Equal-f insertions and removals take the bucket-zero fast path. */
static int bucket(uint64_t f) {
    uint64_t diff = f ^ index_data.last;
    return diff ? 64 - __builtin_clzll(diff) : 0;
}

static void insert(int item) {
    int b = bucket(index_data.heap[item].node.priority);
    index_data.heap[item].next = index_data.buckets[b];
    index_data.buckets[b] = item;
    index_data.nonempty |= UINT64_C(1) << b;
}

static int enqueue(Entry node) {
    if (index_data.used == index_data.heap_capacity) {
        int capacity = index_data.heap_capacity ? index_data.heap_capacity * 2 : 1024;
        RadixEntry *heap = realloc(index_data.heap, capacity * sizeof(*heap));
        if (!heap) return 0;
        index_data.heap = heap; index_data.heap_capacity = capacity;
    }
    int item = index_data.used++;
    index_data.heap[item].node = node;
    insert(item);
    index_data.heap_size++;
    return 1;
}

static Entry dequeue(void) {
    RadixEntry *heap = index_data.heap;
    if (index_data.buckets[0] < 0) {
        int b = __builtin_ctzll(index_data.nonempty);
        int p = index_data.buckets[b];
        uint64_t lowest = heap[p].node.priority;
        for (int i = heap[p].next; i >= 0; i = heap[i].next)
            if (heap[i].node.priority < lowest) lowest = heap[i].node.priority;
        index_data.last = lowest;
        index_data.buckets[b] = -1;
        index_data.nonempty &= ~(UINT64_C(1) << b);
        while (p >= 0) {
            int next = heap[p].next;
            insert(p); p = next;
        }
    }
    int p = index_data.buckets[0];
    index_data.buckets[0] = heap[p].next;
    if (index_data.buckets[0] < 0) index_data.nonempty &= ~UINT64_C(1);
    index_data.heap_size--;
    return heap[p].node;
}

static uint64_t distance8(int x, int y) {
    x = abs(x); y = abs(y);
    int diag = x < y ? x : y;
    return (uint64_t)(x + y - 2 * diag) * AXIS + (uint64_t)diag * DIAGONAL;
}

static unsigned position(int x, int y, int direction) {
    return (unsigned)x | (unsigned)y << 11 | (unsigned)(direction + 1) << 22;
}

static unsigned first_direction(unsigned mask) {
#if defined(__GNUC__) && !defined(__TINYC__)
    return __builtin_ctz(mask);
#else
    unsigned d = 0;
    while (!(mask & 1)) { mask >>= 1; ++d; }
    return d;
#endif
}

static int jump_to(const Graph *g, int k, int d, int goal_x, int goal_y) {
    int jump = g->jump[k*8+d], extent = abs(jump);
    if (!extent) return 0;
    if ((vx[d] && goal_x*vx[d] > 0) || (vy[d] && goal_y*vy[d] > 0)) {
        if (d < 4) {
            if ((!vx[d] && !goal_x && vy[d]*goal_y <= extent) ||
                (!vy[d] && !goal_y && vx[d]*goal_x <= extent)) return abs(goal_x + goal_y);
        } else if (goal_x*vx[d] > 0 && goal_y*vy[d] > 0) {
            int a = abs(goal_x), b = abs(goal_y), n = a < b ? a : b;
            if (n <= extent) {
                int k2 = k + n * delta(d);
                if (a == b || abs(g->jump[k2*8+(a>b ? hx[d] : hy[d])]) >= abs(a-b)) return n;
            }
        }
    }
    return jump > 0 ? jump : 0;
}

static uint64_t absdiff(uint64_t a,uint64_t b) { return a>b?a-b:b-a; }
static int find_path(const Graph *g, int start, int goal, int gx, int gy, const int *live) {
    unsigned gen = ++index_data.generation;
    if (!gen) {
        memset(index_data.records, 0, index_data.capacity * sizeof(Record));
        gen = ++index_data.generation;
    }
    Record *r = index_data.records;
    r[start] = (Record){0, -1, gen};
    index_data.heap_size = 0; index_data.used = 0;
    index_data.nonempty = 0; index_data.last = 0;
    memset(index_data.buckets, 0xff, sizeof(index_data.buckets));
    int sx = coord_x(start), sy = coord_y(start);
    uint64_t h0=distance8(gx-sx,gy-sy), marker=0;
    const uint64_t *field=NULL;
    if (h0>128*AXIS) for (int a=0;a<4;++a) {
        const uint64_t *f=g->potentials[a];
        if (f && f[start] && f[goal] && absdiff(f[start],f[goal])>h0) {
            field=f; marker=f[goal]; h0=absdiff(f[start],marker);
        }
    }
    if (!enqueue((Entry){h0,0,start,position(sx,sy,-1)})) return -2;
    while (index_data.heap_size) {
        Entry node = dequeue();
        if (node.cost != r[node.key].cost) continue;
        if (node.key == goal) return goal;
        int x = node.position & 2047, y = (node.position >> 11) & 2047;
        int incoming = (int)(node.position >> 22) - 1;
        unsigned next = (live || incoming < 0) ? g->legal[node.key] : successors(g,node.key,incoming);
        while (next) {
            int d = (int)first_direction(next);
            next &= next - 1;
            int n = live ? 1 : jump_to(g,node.key,d,gx-x,gy-y);
            if (!n) continue;
            int k = node.key + delta(d)*n;
            if (live && (!live[k] || (d >= 4 && (!live[node.key+vx[d]] || !live[node.key+vy[d]*index_data.stride])))) continue;
            uint64_t cost = node.cost + (uint64_t)n * (d < 4 ? AXIS : DIAGONAL);
            if (r[k].generation == gen && r[k].cost <= cost) continue;
            r[k] = (Record){cost,node.key,gen};
            int nx = x + vx[d]*n, ny = y + vy[d]*n;
            uint64_t h=distance8(gx-nx,gy-ny);
            if (field && field[k]) {
                uint64_t bound=absdiff(field[k],marker);
                if (bound>h) h=bound;
            }
            uint64_t priority=cost+h;
            if (!enqueue((Entry){priority,cost,k,position(nx,ny,d)})) return -2;
        }
    }
    return -1;
}
