#ifndef QOL_ROUTE_GRAPH_H
#define QOL_ROUTE_GRAPH_H

/* With no corner cutting, cardinal edges alone give the same components. */
static void label_component(const Graph *g, int start, int *component, const unsigned char *fog, const unsigned char *updated) {
    int *queue = index_data.corners, used = 1;
    int steps[4] = {1, -1, index_data.stride, -index_data.stride};
    queue[0] = start;
    component[start] = start;
    for (int head=0; head<used; ++head) {
        int k = queue[head];
        unsigned directions = g->legal[k] & 15;
        while (directions) {
            int d = __builtin_ctz(directions);
            directions &= directions-1;
            int next = k + steps[d];
            if (component[next] || (updated && !updated[next]) || (fog && !cell_visible(fog,next))) continue;
            component[next] = start;
            queue[used++] = next;
        }
    }
}

static const int *live_region(const Graph *graph, int start, const unsigned char *fog, const unsigned char *updated) {
    memset(index_data.live_component,0,index_data.capacity*sizeof(int));
    label_component(graph,start,index_data.live_component,fog,updated);
    return index_data.live_component;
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

static int prepare_graph(Graph *g, int mode) {
    int w = index_data.width, h = index_data.height, stride = index_data.stride, n = index_data.capacity;
    g->legal = calloc(n, 1);
    g->junction = calloc(n, 1);
    g->jump = calloc((size_t)n * 8, sizeof(int16_t));
    g->component = calloc(n, sizeof(int));
    if (!g->legal || !g->junction || !g->jump || !g->component) return 0;
    if (!mode) {
        // Only doors create explicit, unpruned jump points in their 3x3 neighborhood.
        for (int y = 0; y < h; ++y) for (int x = 0; x < w; ++x) {
            int k = key_at(x,y);
            if (g->open[k] != 2) continue;
            memset(g->junction+k-stride-1, 1, 3);
            memset(g->junction+k-1, 1, 3);
            memset(g->junction+k+stride-1, 1, 3);
        }
    }
    for (int y = 0; y < h; ++y) for (int x = 0; x < w; ++x) {
        int k = key_at(x,y);
        const unsigned char *open = g->open+k;
        if (!open[0]) continue;
        int east=open[1], west=open[-1], south=open[stride], north=open[-stride];
        unsigned legal=(east ? 1 : 0) | (west ? 2 : 0) | (south ? 4 : 0) | (north ? 8 : 0);
        // A diagonal may neither cross a blocked corner nor enter a door.
        if (open[0] == 1) {
            if (east==1 && south==1 && open[stride+1]==1) legal |= 16;
            if (east==1 && north==1 && open[1-stride]==1) legal |= 32;
            if (west==1 && south==1 && open[stride-1]==1) legal |= 64;
            if (west==1 && north==1 && open[-stride-1]==1) legal |= 128;
        }
        g->legal[k] = (unsigned char)legal;
    }
    for (int y=0; y<h; ++y) for (int x=0; x<w; ++x) {
        int k = key_at(x,y);
        if (g->open[k] && !g->component[k]) label_component(g,k,g->component,NULL,NULL);
    }
    for (int d = 0; d < 8; ++d) {
        int dx = vx[d] > 0 ? -1 : 1, step = delta(d);
        int row = key_at(dx < 0 ? w-1 : 0, vy[d] > 0 ? h-1 : 0);
        int rows = vy[d] > 0 ? -stride : stride;
        for (int r = 0; r < h; ++r, row += rows)
            for (int c = 0, k = row; c < w; ++c, k += dx) {
                if (!(g->legal[k] & (1 << d))) continue;
                int next = k + step;
                int stop = g->junction[next];
                if (d < 4) stop |= !!(successors(g,next,d) & ~(1 << d));
                else stop |= g->jump[next*8+hx[d]] > 0 || g->jump[next*8+hy[d]] > 0;
                int farther = g->jump[next*8+d];
                g->jump[k*8+d] = stop ? 1 : farther > 0 ? farther + 1 : farther - 1;
            }
    }
    return 1;
}

/* Both unweighted distances are metric lower bounds in combination:
   each cardinal move contributes (2A-D)+(D-A)=A, and each diagonal
   contributes (2A-D)+2(D-A)=D. */
static void flood(const Graph *g, int start, unsigned mask, uint32_t *restrict dist, int *restrict q) {
    memset(dist,0,index_data.capacity*sizeof(*dist));
    int count=0, steps[8];
    for (int d=0; d<8; ++d) steps[d]=delta(d);
    dist[start]=1;
    q[count++]=start;
    for (int head=0;head<count;++head) {
        int k=q[head];
        uint32_t next_distance=dist[k]+1;
        unsigned directions=g->legal[k]&mask;
        while(directions) {
            int d=__builtin_ctz(directions);
            directions &= directions-1;
            int next=k+steps[d];
            if (!dist[next]) {dist[next]=next_distance; q[count++]=next;}
        }
    }
}

static void prepare_potentials(Graph *g) {
    int w=index_data.width,h=index_data.height,n=index_data.capacity;
    if (n<65536) return;
    uint32_t *d4=malloc(n*sizeof(*d4)),*d8=malloc(n*sizeof(*d8));
    int *q=index_data.corners; // At most one entry per interior cell.
    if (d4 && d8) for (int i=0;i<4;++i) {
        int ax=(i&1)?w*7/8:w/8, ay=(i&2)?h*7/8:h/8;
        int start=key_at(ax,ay);
        if (!g->legal[start]) {
            start=-1;
            int nearest=w*w+h*h+1;
            for (int y=0;y<h;++y) {
                int dy=ay-y, dy2=dy*dy;
                if (dy2>=nearest) continue;
                for (int x=0,k=key_at(0,y);x<w;++x,++k) {
                    int dx=ax-x, radius=dx*dx+dy2;
                    if (radius<nearest && g->legal[k]) {nearest=radius; start=k;}
                }
            }
        }
        if (start<0) continue;
        uint64_t *field=malloc(n*sizeof(*field));
        if (!field) break;
        flood(g,start,15,d4,q); flood(g,start,255,d8,q);
        for (int k=0;k<n;++k) field[k] = (uint64_t)d4[k]*(DIAGONAL-AXIS)+(uint64_t)d8[k]*(2*AXIS-DIAGONAL);
        g->potentials[i]=field;
    }
    free(d4); free(d8);
}

#endif
