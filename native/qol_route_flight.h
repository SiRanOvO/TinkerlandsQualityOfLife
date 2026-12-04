#include <math.h>

typedef struct { int x, y; } FlightPoint;
typedef struct {
    int w, h, stride, left, top, right, bottom;
    const unsigned char *tiles, *fog;
    int blocked_value;
} FlightMap;

/* Subdivision enumerates nearby tiles; the slab test is continuous. */
static int flight_hit(double x, double y, double dx, double dy, double l, double t, double r, double b) {
    double enter = 0, leave = 1;
    if (dx != 0) {
        double a = (l - x) / dx, z = (r - x) / dx;
        enter = fmax(enter, fmin(a, z)); leave = fmin(leave, fmax(a, z));
    } else if (x < l || x > r) return 0;
    if (dy != 0) {
        double a = (t - y) / dy, z = (b - y) / dy;
        enter = fmax(enter, fmin(a, z)); leave = fmin(leave, fmax(a, z));
    } else if (y < t || y > b) return 0;
    return enter <= leave;
}

static int flight_min_cell(double a, double b, int edge) { return (int)(a < b ? a + edge : b + edge) >> 4; }
static int flight_max_cell(double a, double b, int edge) { return (int)(a > b ? a + edge : b + edge) >> 4; }

static int flight_sweep(const FlightMap *m, FlightPoint a, FlightPoint b, FlightPoint *hit) {
    const int margin = 1;
    int l = m->left - margin, r = m->right + margin, t = m->top - margin, d = m->bottom + margin;
    if ((a.x < b.x ? a.x : b.x) + l < 0 || (a.y < b.y ? a.y : b.y) + t < 0 ||
        (a.x > b.x ? a.x : b.x) + r >= m->w * 16 || (a.y > b.y ? a.y : b.y) + d >= m->h * 16) return 0;
    int dx = abs(b.x - a.x), dy = abs(b.y - a.y), slices = ((dx > dy ? dx : dy) + 15) >> 4;
    if (slices < 1) slices = 1;
    double x = a.x, y = a.y, vx = (double)(b.x - a.x) / slices, vy = (double)(b.y - a.y) / slices;
    for (int n = 1; n <= slices; n++) {
        double nx = a.x + vx * n, ny = a.y + vy * n;
        int xmin = flight_min_cell(x, nx, l), xmax = flight_max_cell(x, nx, r);
        int ymin = flight_min_cell(y, ny, t), ymax = flight_max_cell(y, ny, d);
        for (int j = ymin; j <= ymax; ++j) for (int i = xmin; i <= xmax; ++i) {
            int px = i * 16, py = j * 16;
            if (m->tiles[(j + 1) * m->stride + i + 1] != m->blocked_value && flight_hit(x,y,nx-x,ny-y,px-r,py-d,px+16-l,py+16-t)) {
                if (hit) *hit = (FlightPoint){i,j};
                return 0;
            }
            if (m->fog[(j*m->w+i)*4+3] && flight_hit(x,y,nx-x,ny-y,px,py,px+16,py+16)) return 0;
        }
        x = nx; y = ny;
    }
    return 1;
}

static int flight_clear(const FlightMap *m, FlightPoint a, FlightPoint b) { return flight_sweep(m,a,b,NULL); }

static double flight_distance(FlightPoint a, FlightPoint b) {
    double x = a.x-b.x, y = a.y-b.y;
    return sqrt(x*x+y*y);
}

static int flight_solid(const FlightMap *m, int x, int y) {
    return x >= 0 && y >= 0 && x < m->w && y < m->h && m->tiles[(y+1)*m->stride+x+1] != m->blocked_value;
}

/* A small rectangular obstacle has at most two useful corner turns. Try
   its clearance corners instead of relying on distant tile centers. */
static int flight_rectangle(const FlightMap *m, FlightPoint a, FlightPoint b, FlightPoint hit, FlightPoint *result) {
    if (hit.x < 0 || flight_distance(a,b) > 1200) return 0;
    int l=hit.x, r=hit.x, t=hit.y, d=hit.y;
    while (flight_solid(m,l-1,hit.y)) if (--l < hit.x-12) return 0;
    while (flight_solid(m,r+1,hit.y)) if (++r > hit.x+12) return 0;
    while (flight_solid(m,hit.x,t-1)) if (--t < hit.y-12) return 0;
    while (flight_solid(m,hit.x,d+1)) if (++d > hit.y+12) return 0;
    for (int y=t; y<=d; y++) {
        if (flight_solid(m,l-1,y) || flight_solid(m,r+1,y)) return 0;
        for (int x=l; x<=r; x++) if (!flight_solid(m,x,y)) return 0;
    }
    for (int x=l; x<=r; x++) if (flight_solid(m,x,t-1) || flight_solid(m,x,d+1)) return 0;
    l=l*16-m->right-3; r=(r+1)*16-m->left+3;
    t=t*16-m->bottom-3; d=(d+1)*16-m->top+3;
    const FlightPoint p[] = {{l,t},{r,t},{r,d},{l,d}};
    int n=0, to[4]; double best=HUGE_VAL;
    for (int i=0;i<4;i++) to[i]=flight_clear(m,p[i],b);
    for (int i=0;i<4;i++) {
        if (!flight_clear(m,a,p[i])) continue;
        for (int j=0;j<4;j++) {
            if (!to[j] || (i!=j && !flight_clear(m,p[i],p[j]))) continue;
            double cost=flight_distance(a,p[i])+flight_distance(p[i],p[j])+flight_distance(p[j],b);
            if (cost >= best) continue;
            best=cost; result[0]=a; result[1]=p[i]; result[2]=p[j]; result[3]=b;
            n=i==j?3:4;
            if (n==3) result[2]=b;
        }
    }
    return n;
}

/* Find the shortest chain of swept-clear links in the ordered corridor.
   Keep the original adjacent edges (including interactive doors) so a
   rejected shortcut cannot make a previously traversable route fail. */
static int flight_refine(const FlightMap *m, FlightPoint *path, int count, double *dist, int *next) {
    if (count < 3) return count;
    dist[count-1] = 0;
    for (int i = count-2; i >= 0; --i) {
        next[i] = i+1;
        double dx = path[i+1].x-path[i].x, dy = path[i+1].y-path[i].y;
        dist[i] = dist[i+1] + sqrt(dx*dx+dy*dy);
        /* The unrestricted goal check catches long, open corridors. Nearby
           links allow the route to tighten around several consecutive turns. */
        int last = i+7 < count-1 ? i+7 : count-1;
        for (int j = i+2; j <= last; ++j) {
            dx = path[j].x-path[i].x; dy = path[j].y-path[i].y;
            double cost = dist[j] + sqrt(dx*dx+dy*dy);
            if (cost + 0.01 < dist[i] && flight_clear(m,path[i],path[j])) { dist[i]=cost; next[i]=j; }
        }
        if (last < count-1 && flight_clear(m,path[i],path[count-1])) {
            dx = path[count-1].x-path[i].x; dy = path[count-1].y-path[i].y;
            dist[i] = sqrt(dx*dx+dy*dy); next[i] = count-1;
        }
    }
    int used = 1;
    for (int i=next[0]; i<count-1; i=next[i]) path[used++] = path[i];
    path[used++] = path[count-1];
    return used;
}
