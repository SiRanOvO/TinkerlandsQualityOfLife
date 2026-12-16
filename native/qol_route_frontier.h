/* A static component rules out the far side of a wall without searching
   from the player. A live flood is only needed if fog cuts the indexed path. */
typedef struct {
    FlightPoint target, from, point;
    int key, distance, start, fog_cut;
    double cost;
} Frontier;

static int clamp_pixel(int p, int lo, int hi) {
    return p<lo ? lo : p>hi ? hi : p;
}

static int square_distance(FlightPoint a, FlightPoint b) {
    int dx=a.x-b.x, dy=a.y-b.y;
    return dx*dx+dy*dy;
}

static int frontier_link(const Graph *g, const FlightMap *m, const int *component, int k, int x, int y,
                         int ax, int ay, FlightPoint p, int center_clear) {
    FlightPoint anchor={x*16+ax,y*16+ay};
    if (center_clear) return flight_clear(m,anchor,p) ? k : -1;
    // The runtime's one-pixel safety margin can clip the nominal center of
    // a passage. Connect the same landing to a legal adjacent anchor instead.
    for (int d=0; d<4; ++d) if (g->legal[k] & (1<<d)) {
        int next=k+delta(d);
        if (component[next]!=component[k] || !cell_visible(m->fog,next)) continue;
        FlightPoint adjacent={anchor.x+16*vx[d],anchor.y+16*vy[d]};
        if (flight_clear(m,adjacent,p)) return next;
    }
    return -1;
}

static double frontier_cost(const Graph *graph, const FlightMap *map, const int *component, Frontier *best,
                            int ax, int ay, int link, FlightPoint point) {
    if (flight_clear(map,best->from,point)) return flight_distance(best->from,point);
    const int *live = component == graph->component ? NULL : component;
    if (find_path(graph,best->start,link,coord_x(link),coord_y(link),live) < 0) return INFINITY;
    if (!live && !collect_corners(best->start,link,map->fog,NULL)) best->fog_cut = 1;
    FlightPoint anchor = {coord_x(link)*16+ax,coord_y(link)*16+ay};
    return index_data.records[link].cost * (16.0/AXIS) + flight_distance(anchor,point);
}

static void frontier_cell(const Graph *g, const FlightMap *m, const int *component, int label,
                          int ax, int ay, int x, int y, Frontier *best) {
    int k=key_at(x,y);
    if (component[k]!=label || g->open[k]!=1 || !cell_visible(m->fog,k)) return;
    int l=x*16, t=y*16;
    FlightPoint candidate={clamp_pixel(best->target.x,l,l+15),clamp_pixel(best->target.y,t,t+15)};
    int lower=square_distance(candidate,best->target);
    if (lower>best->distance) return;
    FlightPoint anchor={l+ax,t+ay};
    int center_clear=flight_clear(m,anchor,anchor);
    int link=frontier_link(g,m,component,k,x,y,ax,ay,candidate,center_clear);
    if (link<0) {
        /* The nearest point in this tile can be clipped by a neighboring
           wall. Clamp each row to the goal and work outwards only while
           it can improve the result. The sweep validates the last leg. */
        int limit=center_clear ? square_distance(anchor,best->target) : INT32_MAX;
        if (center_clear) { candidate=anchor; link=k; }
        for (int py=t; py<t+16; ++py) {
            int dy=py-best->target.y;
            int px=clamp_pixel(best->target.x,l,l+15);
            for (int offset=0; offset<16; ++offset) {
                int improved=0;
                for (int sign=-1; sign<=1; sign+=2) {
                    int tx=px+sign*offset, dx=tx-best->target.x, d=dx*dx+dy*dy;
                    if (tx<l || tx>=l+16 || d>=limit || d>best->distance) continue;
                    improved=1;
                    FlightPoint p={tx,py};
                    int q=frontier_link(g,m,component,k,x,y,ax,ay,p,center_clear);
                    if (q>=0) { candidate=p; limit=d; link=q; }
                }
                if (!improved) break;
            }
        }
        lower=limit;
    }
    if (link<0 || lower>best->distance) return;
    double cost = -1;
    if (lower==best->distance && best->key>=0) {
        if (best->cost<0) best->cost=frontier_cost(g,m,component,best,ax,ay,best->key,best->point);
        if (flight_distance(best->from,candidate)>=best->cost) return;
        cost=frontier_cost(g,m,component,best,ax,ay,link,candidate);
        if (cost>=best->cost) return;
    }
    best->point=candidate; best->key=link; best->distance=lower; best->cost=cost;
}

static Frontier frontier_find(const Graph *g, const FlightMap *m, const int *component, int start,
                              int ax, int ay, FlightPoint from, FlightPoint target) {
    Frontier best={target,from,{0,0},-1,INT32_MAX,start,0,-1};
    int label=component[start], x=target.x/16, y=target.y/16;
    if (!label) return best;
    frontier_cell(g,m,component,label,ax,ay,x,y,&best);
    for (int ring=1;;++ring) {
        int l=x-ring, r=x+ring, t=y-ring, b=y+ring;
        int bound=INT32_MAX;
        if (l>=0) bound=target.x-(l*16+15);
        if (r<m->w && r*16-target.x<bound) bound=r*16-target.x;
        if (t>=0 && target.y-(t*16+15)<bound) bound=target.y-(t*16+15);
        if (b<m->h && b*16-target.y<bound) bound=b*16-target.y;
        if (bound==INT32_MAX || bound*bound>best.distance) break;
        int lo=l<0 ? 0 : l, hi=r>=m->w ? m->w-1 : r;
        if (t>=0) for (int i=lo; i<=hi; ++i) frontier_cell(g,m,component,label,ax,ay,i,t,&best);
        if (b<m->h) for (int i=lo; i<=hi; ++i) frontier_cell(g,m,component,label,ax,ay,i,b,&best);
        lo=t<0 ? 0 : t+1; hi=b>=m->h ? m->h-1 : b-1;
        if (l>=0) for (int j=lo; j<=hi; ++j) frontier_cell(g,m,component,label,ax,ay,l,j,&best);
        if (r<m->w) for (int j=lo; j<=hi; ++j) frontier_cell(g,m,component,label,ax,ay,r,j,&best);
    }
    return best;
}
