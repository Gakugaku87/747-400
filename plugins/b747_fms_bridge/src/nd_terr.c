/*
 * The ND's terrain (2026-12-15, the user's "3 つ目に進む"; docs/overhaul/
 * notes/ATA-34.md §28), included by b747_fms_bridge.c: the GPWS's look-ahead
 * terrain picture on the NDs (the 405 and 570's: FCOM p.1540-1543,
 * 15.10.14-17; our GPWS is the 405's set for every engine type, notes/
 * ATA-34.md §8, 2026-10-25).
 *
 *   laminar/B747/nd/terr/view  (float array[12], the ND module's:
 *       B747.61.xt.nd.lua) each ND's picture: [0] 0 none, 1 expanded (MAP,
 *       VOR, APP), 2 centred (MAP CTR) (FCOM p.1038, p.1540); [1] [2] the
 *       airplane's latitude and longitude; [3] the true direction up; [4]
 *       pixels per NM; [5] unused; the Captain's [0] to [5], the F/O's [6]
 *       to [11]
 *   laminar/B747/nd/terr/peaks (float array[8], read only) each ND's highest
 *       and lowest elevations painted (FCOM p.1542 items 3 and 4): [0] the
 *       highest (feet), [1] its colour (0 none, 2 amber, 3 green, 4 red: the
 *       ND's text colours), [2] the lowest, [3] its colour (0 none: nothing
 *       painted, or flat terrain, Honeywell p.33); the F/O's [4] to [7]
 *
 * The picture: cells of NDT_CELL pixels over the display's map (expanded:
 * ahead of the airplane symbol within the range arc and the display's sides;
 * centred: within the rose's mask, all round; the route line's parts,
 * nd_line.c), each painted when the sweep passes it ("a display sweep
 * similar to weather radar display": FCOM p.1542), from X-Plane's terrain
 * at the cell's centre (a Y probe) against the airplane's altitude:
 *   - the airplane more than 2,000 ft above the highest terrain in view
 *     (FCOM p.1541): solid green the highest, high density green the
 *     intermediate, low density green the lowest; the bands Honeywell's
 *     Peaks (p.36: solid green the top 5 % of the elevations' range, high
 *     density the top 35 % or the top 5 percentile, low density the top half
 *     or the top 15th percentile), the rest black;
 *   - else (FCOM p.1541): dotted red more than 2,000 ft above the airplane,
 *     dotted amber from 500 ft (250 ft gear down) below to 2,000 ft above,
 *     dotted green from 2,000 ft below to 500 (250) ft below; the densities
 *     Honeywell's (p.36: high density red; high density amber 1,000 to
 *     2,000 ft above, low density amber below that; high density green to
 *     1,000 ft below, low density green to 2,000 ft below); black within
 *     400 ft of the nearest runway's elevation (Honeywell p.31);
 *   - no terrain data dotted magenta (FCOM p.1541; low density: Honeywell
 *     p.31): off X-Plane's loaded scenery, where a probe misses (X-Plane 12,
 *     2026-12-15 s511: 200 km and more away, and at 0N 0E). The SDK's "0 MSL
 *     sphere" (XPLMScenery.h: exactly 0 m and dry) is not taken as no data:
 *     it took reclaimed land on Tokyo Bay at 0 m (laminar/B747/nd/terr/
 *     nodata_rule 1 for a test);
 *   - the colours' transitions with a descent of more than 1,000 fpm about
 *     30 s ahead (Honeywell p.32);
 *   - (2026-12-15, GAP NAV-62: §31) the terrain causing a look-ahead alert
 *     solid amber (caution) or solid red (warning) (FCOM p.1541): the GPWS's
 *     ribbon and floors through ndt_threat (gpws_ta.c), a cell within half
 *     its size of the ribbon and above its floor.
 * After a start (a mode, a range, a jump of the airplane) the whole view is
 * probed first (NDT_MAX_CELLS a frame), its statistics for the first pass's
 * colours, the sweep then painting from the left (estimate: the EGPWS has
 * its picture before the display sweeps it in). The terrain in view's
 * highest, lowest and percentiles come from the last whole pass.
 * Honeywell: the Mark V and Mark VII EGPWS Pilot's Guide 060-4241-000 Rev H
 * (2011-08), outside _ref. Estimates (no source): the sweep's rate (the
 * weather radar's 15 looks a minute over +-90 degrees, ATA34_1 p.231) and
 * the centred picture's whole circle; the cells' size, one probe at each
 * cell's centre, the dots' patterns; the bands' reading of Honeywell's
 * table (a percentile's band not down to the lowest terrain; flat terrain,
 * the highest and lowest in one hundred feet, all low density green); the
 * descent's bias as the airplane's altitude 30 s ahead; the runway's 400 ft
 * in the picture below 2,000 ft over the terrain only; sea level water
 * black (no cyan in the FCOM); the airplane's altitude X-Plane's (the
 * GPWS's blend of radio, barometric and GPS altitudes: FCOM p.1571); the
 * numbers in hundreds of feet to the nearest, the lowest left out when it
 * reads as the highest.
 *
 * The picture is a texture per ND (RGBA, uploaded at most every
 * NDT_UPLOAD_S), drawn in the panel's gauges phase before its instruments
 * (laminar/B747/nd/terr/phase bit 0; bit 1 after them, for a test): the
 * rose, the masks and the texts over it. The ND module hides X-Plane's EFIS
 * map with it (the weather radar's picture: "deselects weather radar
 * display", FCOM p.1540). Tests and calibration: laminar/B747/nd/terr/phase,
 * nodata_rule (0 a miss only, 1 also the 0 MSL sphere), sweep_deg_s, probe (write [0]
 * latitude, [1] longitude, [2] 1: the next frame gives [3] the result (0
 * hit, 1 error, 2 missed), [4] the elevation (m), [5] wet, [2] 0), stats
 * (read only: [0] probes in the last second, [1] a probe's mean time (us),
 * [2] [3] the Captain's and F/O's cells with no data at their last pass, [4]
 * the nearest runway's elevation (ft; -99999 none), [5] its navigation
 * data's height (as given), [6] the Captain's picture above 2,000 ft over
 * the terrain (1) or not (0), [7] its reference altitude (ft), [8] [9] the
 * Captain's cells painted solid red and solid amber, [10] [11] the F/O's).
 *
 * The part without XPLM (the cells, the sweep, the colours, the numbers,
 * the painting) is tested from the command line by nd_terr_test.c, which
 * defines NDT_NO_XPLM (tests/static/bridge_nd_terr_test.lua).
 */
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define NDT_CELL 8                      /* a cell's side, pixels */
#define NDT_CW 88                       /* cells across */
#define NDT_CH 60                       /* cells up */
#define NDT_W (NDT_CW * NDT_CELL)       /* the picture: 704 x 480 pixels */
#define NDT_H (NDT_CH * NDT_CELL)
#define NDT_NCELL (NDT_CW * NDT_CH)
#define NDT_ORG_X 352.0f                /* the airplane symbol in the picture */
#define NDT_EXP_R 465.0f                /* the map's visible parts: nd_line.c's ndl_clip */
#define NDT_EXP_XL (-329.0f)
#define NDT_EXP_XR 348.0f
#define NDT_CTR_R 225.0f
#define NDT_EARTH_NM 3440.0             /* nd_line.c's (the ND module's getDistance) */
#define NDT_D2R (3.14159265358979323846 / 180.0)
#define NDT_M_TO_FT 3.28084f
#define NDT_SWEEP_DEG_S 45.0f           /* estimate: 180 degrees in 4 s (ATA34_1 p.231) */
#define NDT_DT_MAX 0.25f                /* a frame's sweep at most (a hitch) */
#define NDT_MAX_CELLS 600               /* a side's cells a frame at most */
#define NDT_JUMP_NM 5.0                 /* a move that starts the picture again */
#define NDT_PEAKS_FT 2000.0f            /* FCOM p.1541 */
#define NDT_RWY_FT 400.0f               /* Honeywell p.31 */
#define NDT_BIAS_FPM 1000.0f            /* Honeywell p.32 */
#define NDT_BIAS_MIN 0.5f               /* 30 s */
#define NDT_SPHERE_M 0.05f              /* the "0 MSL sphere": dry within this of 0 m */
#define NDT_SEA_M 1.0f                  /* water at sea level: within this of 0 m */

/* a cell's kind */
enum { NDT_UNSET, NDT_LAND, NDT_SEA, NDT_NODATA };
/* a cell's colour: none (not painted), black, the FCOM's dotted red, amber
   (high and low density), green (solid, high and low density), magenta */
enum {
    NDT_C_NONE, NDT_C_BLACK, NDT_C_RED_HD, NDT_C_AMBER_HD, NDT_C_AMBER_LD, NDT_C_GREEN_SOLID,
    NDT_C_GREEN_HD, NDT_C_GREEN_LD, NDT_C_MAGENTA, NDT_C_AMBER_SOLID, NDT_C_RED_SOLID, NDT_C_N
};
/* the ND's colours (its text's images: CRT Displays/TEXT TXT.2.28.red,
   amber, green, magenta) */
static const unsigned char ndt_rgb[NDT_C_N][3] = {
    {0, 0, 0}, {0, 0, 0}, {255, 0, 0}, {255, 179, 0}, {255, 179, 0}, {0, 255, 0}, {0, 255, 0},
    {0, 255, 0}, {254, 0, 204}, {255, 179, 0}, {255, 0, 0}};
/* the dots' density, percent (Honeywell p.36, Rev D's figure: 50 % red, 50
   and 25 % yellow, 50 and 16 % green; magenta low density) */
static const unsigned char ndt_density[NDT_C_N] = {0, 0, 50, 50, 25, 100, 50, 16, 25, 100, 100};
/* the colour as the ND's text (2 amber, 3 green, 4 red) */
static const unsigned char ndt_text_colour[NDT_C_N] = {0, 0, 4, 2, 2, 3, 3, 3, 0, 2, 4};
/* (2026-12-15, NAV-62) the GPWS's look-ahead threat at a cell's centre
   (latitude, longitude, the terrain's feet; tol: half the cell, NM): 2 the
   warning's, 1 the caution's, 0 none (gpws_ta.c sets it) */
typedef int (*ndt_threat_f)(double lat, double lon, float elev_ft, double tol);
static ndt_threat_f ndt_threat = NULL;

/* a pixel of a density's pattern (the picture's pixels: the dots line up
   from cell to cell; estimate) */
static int ndt_dot(int density, int x, int y)
{
    switch (density) {
    case 100: return 1;
    case 50: return (((x >> 1) + (y >> 1)) & 1) == 0;
    case 25: return ((x >> 1) & 1) == 0 && ((y >> 1) & 1) == 0;
    case 16: return x % 5 < 2 && y % 5 < 2;
    default: return 0;
    }
}

/* the airplane symbol's height in the picture */
static float ndt_org_y(int mode) { return mode == 2 ? 240.0f : 0.0f; }

/* whether a point (pixels right and up from the airplane symbol) is on the
   map's visible part */
static int ndt_visible(int mode, float x, float y)
{
    if (mode == 1)
        return y >= 0.0f && x >= NDT_EXP_XL && x <= NDT_EXP_XR && x * x + y * y <= NDT_EXP_R * NDT_EXP_R;
    if (mode == 2) return x * x + y * y <= NDT_CTR_R * NDT_CTR_R;
    return 0;
}

/* each picture's cells on its map, by their azimuth from the display's up
   (degrees, clockwise): the sweep's order */
typedef struct {
    short cell;
    float az;
} ndt_cell_t;
static ndt_cell_t ndt_list[3][NDT_NCELL];
static int ndt_list_n[3];

static int ndt_by_az(const void *a, const void *b)
{
    float x = ((const ndt_cell_t *)a)->az, y = ((const ndt_cell_t *)b)->az;
    if (x < y) return -1;
    if (x > y) return 1;
    return ((const ndt_cell_t *)a)->cell - ((const ndt_cell_t *)b)->cell;
}

static void ndt_build_lists(void)
{
    for (int mode = 1; mode <= 2; mode++) {
        int n = 0;
        for (int j = 0; j < NDT_CH; j++) {
            for (int i = 0; i < NDT_CW; i++) {
                float x0 = i * NDT_CELL - NDT_ORG_X, y0 = j * NDT_CELL - ndt_org_y(mode);
                int any = 0;
                for (int py = 0; py < NDT_CELL && !any; py++)
                    for (int px = 0; px < NDT_CELL && !any; px++)
                        any = ndt_visible(mode, x0 + px + 0.5f, y0 + py + 0.5f);
                if (!any) continue;
                float cx = x0 + NDT_CELL * 0.5f, cy = y0 + NDT_CELL * 0.5f;
                ndt_list[mode][n].cell = (short)(j * NDT_CW + i);
                ndt_list[mode][n].az = (float)(atan2(cx, cy) / NDT_D2R);
                n++;
            }
        }
        qsort(ndt_list[mode], (size_t)n, sizeof ndt_list[mode][0], ndt_by_az);
        ndt_list_n[mode] = n;
    }
}

/* the point d NM from (lat, lon) on the true course crs (degrees): the
   route line's earth (nd_line.c's ndl_course_point) */
static void ndt_course_point(double lat, double lon, double crs, double d, double *la, double *lo)
{
    double p1 = lat * NDT_D2R, l1 = lon * NDT_D2R, t = crs * NDT_D2R, a = d / NDT_EARTH_NM;
    double p2 = asin(sin(p1) * cos(a) + cos(p1) * sin(a) * cos(t));
    double l2 = l1 + atan2(sin(t) * sin(a) * cos(p1), cos(a) - sin(p1) * sin(p2));
    *la = p2 / NDT_D2R;
    *lo = fmod(l2 / NDT_D2R + 540.0, 360.0) - 180.0;
}

static double ndt_dist_nm(double la1, double lo1, double la2, double lo2)
{
    double p1 = la1 * NDT_D2R, p2 = la2 * NDT_D2R;
    double sp = sin((p2 - p1) / 2), sl = sin((lo2 - lo1) * NDT_D2R / 2);
    return 2.0 * asin(fmin(1.0, sqrt(sp * sp + cos(p1) * cos(p2) * sl * sl))) * NDT_EARTH_NM;
}

/* a probe's result as a cell's kind (rule 1: the SDK's 0 MSL sphere off
   the loaded scenery as no data) */
static int ndt_kind(int hit, float elev_m, int wet, int rule)
{
    if (!hit) return NDT_NODATA;
    if (wet && fabsf(elev_m) < NDT_SEA_M) return NDT_SEA;
    if (rule == 1 && !wet && fabsf(elev_m) < NDT_SPHERE_M) return NDT_NODATA;
    return NDT_LAND;
}

/* a probe of X-Plane's terrain: 1 when it hit (its elevation in metres,
   wet water), 0 when it missed */
typedef int (*ndt_probe_f)(double lat, double lon, float *elev_m, int *wet);

/* a frame's inputs */
typedef struct {
    float alt_ft;                       /* the airplane's altitude (MSL) */
    float vs_fpm;                       /* its vertical speed */
    int gear_down;                      /* the gear lever down */
    int rwy_ok;                         /* the nearest runway's elevation known */
    float rwy_ft;
    float sweep_deg_s;
    int nodata_rule;
    int max_cells;                      /* a side's cells a frame at most */
} ndt_in_t;

/* the colours' references for a frame */
typedef struct {
    float ref;                          /* feet: the airplane's altitude, the descent's bias in */
    float g;                            /* feet: amber's bottom below the airplane */
    int rwy_ok;
    float rwy;
} ndt_ctx_t;

typedef struct {
    int mode;                           /* the picture's: 0 none, 1 expanded, 2 centred */
    double lat, lon;                    /* the airplane's */
    float up, ppn;                      /* the true direction up, pixels per NM */
    float az;                           /* the sweep: its azimuth (degrees from up, clockwise) */
    int dir, next;                      /* its direction (+1 clockwise) and its next in ndt_list */
    int pre;                            /* the cells probed before the first pass */
    int passes;
    float elev[NDT_NCELL];              /* feet */
    unsigned char kind[NDT_NCELL];
    unsigned char cls[NDT_NCELL];       /* the colour painted */
    float hi, lo;                       /* the terrain in view: the highest and lowest (feet) */
    float p85, p95;                     /* its 85th and 95th percentiles (the last whole pass) */
    int have_pct, n_land, nodata;
    int peaks_mode;                     /* the last cell's: the airplane 2,000 ft above the highest */
    int solid[2];                       /* the cells painted solid red and solid amber (stats) */
    float peaks[4];                     /* laminar/B747/nd/terr/peaks's */
    int dirty;                          /* the picture changed since its upload */
    unsigned char img[NDT_H][NDT_W][4]; /* RGBA, the bottom row first */
} ndt_side_t;
static ndt_side_t ndt_side[2];

static void ndt_reset(ndt_side_t *s, int mode)
{
    memset(s->kind, 0, sizeof s->kind);
    memset(s->cls, 0, sizeof s->cls);
    memset(s->img, 0, sizeof s->img);
    memset(s->peaks, 0, sizeof s->peaks);
    s->mode = mode;
    s->dir = 1;
    s->next = 0;
    s->pre = 0;
    s->az = (mode && ndt_list_n[mode] > 0) ? ndt_list[mode][0].az : 0.0f;
    s->passes = 0;
    s->hi = -1e30f;
    s->lo = 1e30f;
    s->p85 = s->p95 = 0.0f;
    s->have_pct = s->n_land = s->nodata = 0;
    s->peaks_mode = 0;
    s->solid[0] = s->solid[1] = 0;
    s->dirty = 1;
}

/* hundreds of feet to the nearest */
static long ndt_hundreds(float ft) { return (long)floorf(ft / 100.0f + 0.5f); }

/* a cell's colour */
static int ndt_class(const ndt_side_t *s, const ndt_ctx_t *c, int kind, float e)
{
    if (kind == NDT_NODATA) return NDT_C_MAGENTA;
    if (kind == NDT_SEA) return NDT_C_BLACK;
    if (kind != NDT_LAND) return NDT_C_NONE;
    if (c->ref - s->hi > NDT_PEAKS_FT) {
        float r = s->hi - s->lo;
        /* flat terrain (the highest and the lowest in one hundred feet:
           Honeywell p.33's "no appreciable difference") all the lowest
           band; a percentile's band not down to the lowest terrain (a
           plain's many cells at one elevation): estimates */
        if (ndt_hundreds(s->hi) == ndt_hundreds(s->lo)) return NDT_C_GREEN_LD;
        if (e >= s->hi - 0.05f * r) return NDT_C_GREEN_SOLID;
        if (e >= s->hi - 0.35f * r || (s->have_pct && e >= s->p95 && e > s->lo)) return NDT_C_GREEN_HD;
        if (e >= s->hi - 0.50f * r || (s->have_pct && e >= s->p85 && e > s->lo)) return NDT_C_GREEN_LD;
        return NDT_C_BLACK;
    }
    if (c->rwy_ok && fabsf(e - c->rwy) <= NDT_RWY_FT) return NDT_C_BLACK;
    float d = e - c->ref;
    if (d > 2000.0f) return NDT_C_RED_HD;
    if (d > 1000.0f) return NDT_C_AMBER_HD;
    if (d >= -c->g) return NDT_C_AMBER_LD;
    if (d >= -1000.0f) return NDT_C_GREEN_HD;
    if (d >= -2000.0f) return NDT_C_GREEN_LD;
    return NDT_C_BLACK;
}

/* a cell painted in a colour: its pixels on the map's visible part */
static void ndt_paint(ndt_side_t *s, int cell, int cls)
{
    int i = cell % NDT_CW, j = cell / NDT_CW;
    float oy = ndt_org_y(s->mode);
    const unsigned char *rgb = ndt_rgb[cls];
    int dens = ndt_density[cls];
    for (int py = j * NDT_CELL; py < (j + 1) * NDT_CELL; py++) {
        for (int px = i * NDT_CELL; px < (i + 1) * NDT_CELL; px++) {
            unsigned char *p = s->img[py][px];
            int on = dens && ndt_dot(dens, px, py) && ndt_visible(s->mode, px + 0.5f - NDT_ORG_X, py + 0.5f - oy);
            p[0] = on ? rgb[0] : 0;
            p[1] = on ? rgb[1] : 0;
            p[2] = on ? rgb[2] : 0;
            p[3] = on ? 255 : 0;
        }
    }
    int was = s->cls[cell];
    if (was == NDT_C_RED_SOLID) s->solid[0]--;
    else if (was == NDT_C_AMBER_SOLID) s->solid[1]--;
    if (cls == NDT_C_RED_SOLID) s->solid[0]++;
    else if (cls == NDT_C_AMBER_SOLID) s->solid[1]++;
    s->cls[cell] = (unsigned char)cls;
    s->dirty = 1;
}

/* a cell's centre on the earth */
static void ndt_cell_pos(const ndt_side_t *s, const ndt_cell_t *c, double *lat, double *lon)
{
    int i = c->cell % NDT_CW, j = c->cell / NDT_CW;
    double cx = (i + 0.5) * NDT_CELL - NDT_ORG_X, cy = (j + 0.5) * NDT_CELL - ndt_org_y(s->mode);
    double d = sqrt(cx * cx + cy * cy) / s->ppn;
    ndt_course_point(s->lat, s->lon, s->up + c->az, d, lat, lon);
}

/* a cell probed: its kind and elevation kept (its centre in *pla, *plo
   when given); 1 when it is land */
static int ndt_probe_cell(ndt_side_t *s, const ndt_cell_t *c, const ndt_in_t *in, ndt_probe_f probe,
                          double *pla, double *plo)
{
    double la, lo;
    ndt_cell_pos(s, c, &la, &lo);
    if (pla) *pla = la;
    if (plo) *plo = lo;
    float em = 0.0f;
    int wet = 0;
    int hit = probe(la, lo, &em, &wet);
    int kind = ndt_kind(hit, em, wet, in->nodata_rule);
    s->kind[c->cell] = (unsigned char)kind;
    s->elev[c->cell] = em * NDT_M_TO_FT;
    return kind == NDT_LAND;
}

/* a cell the sweep passes: probed and painted (the terrain in view's
   highest and lowest kept up to date) */
static void ndt_do_cell(ndt_side_t *s, const ndt_cell_t *c, const ndt_in_t *in, const ndt_ctx_t *ctx,
                        ndt_probe_f probe)
{
    double la, lo;
    int land = ndt_probe_cell(s, c, in, probe, &la, &lo);
    float e = s->elev[c->cell];
    if (land) {
        if (e > s->hi) s->hi = e;
        if (e < s->lo) s->lo = e;
    }
    s->peaks_mode = ctx->ref - s->hi > NDT_PEAKS_FT;
    int cls = ndt_class(s, ctx, s->kind[c->cell], e);
    if (land && ndt_threat) {
        int th = ndt_threat(la, lo, e, 0.5 * NDT_CELL / s->ppn);
        if (th == 2) cls = NDT_C_RED_SOLID;
        else if (th == 1) cls = NDT_C_AMBER_SOLID;
    }
    ndt_paint(s, c->cell, cls);
}

static int ndt_by_float(const void *a, const void *b)
{
    float x = *(const float *)a, y = *(const float *)b;
    return x < y ? -1 : (x > y ? 1 : 0);
}

/* the terrain in view's statistics from the cells probed: its highest and
   lowest, its 85th and 95th percentiles, the cells without data */
static float ndt_tmp[NDT_NCELL];
static void ndt_stats(ndt_side_t *s)
{
    const ndt_cell_t *L = ndt_list[s->mode];
    int n = ndt_list_n[s->mode], m = 0, nodata = 0;
    float hi = -1e30f, lo = 1e30f;
    for (int k = 0; k < n; k++) {
        int cell = L[k].cell, kind = s->kind[cell];
        float e = s->elev[cell];
        if (kind == NDT_NODATA) nodata++;
        if (kind != NDT_LAND) continue;
        ndt_tmp[m++] = e;
        if (e > hi) hi = e;
        if (e < lo) lo = e;
    }
    s->hi = hi;
    s->lo = lo;
    s->n_land = m;
    s->nodata = nodata;
    s->have_pct = m > 0;
    if (m > 0) {
        qsort(ndt_tmp, (size_t)m, sizeof ndt_tmp[0], ndt_by_float);
        s->p85 = ndt_tmp[(int)(0.85f * (m - 1))];
        s->p95 = ndt_tmp[(int)(0.95f * (m - 1))];
    }
}

/* a whole pass's end: the statistics for the next, the numbers from the
   cells painted */
static void ndt_pass_end(ndt_side_t *s)
{
    const ndt_cell_t *L = ndt_list[s->mode];
    int n = ndt_list_n[s->mode], chi = 0, clo = 0;
    float phi = -1e30f, plo = 1e30f;
    ndt_stats(s);
    for (int k = 0; k < n; k++) {
        int cell = L[k].cell;
        if (s->kind[cell] != NDT_LAND) continue;
        int col = ndt_text_colour[s->cls[cell]];
        if (!col) continue;
        float e = s->elev[cell];
        if (e > phi) { phi = e; chi = col; }
        if (e < plo) { plo = e; clo = col; }
    }
    memset(s->peaks, 0, sizeof s->peaks);
    if (chi) {
        s->peaks[0] = phi;
        s->peaks[1] = (float)chi;
        s->peaks[2] = plo;
        s->peaks[3] = ndt_hundreds(plo) == ndt_hundreds(phi) ? 0.0f : (float)clo;
    }
    s->passes++;
}

/* a side's frame: its view (laminar/B747/nd/terr/view's six), the inputs,
   the time since the last; the cells the sweep passes probed and painted */
static void ndt_update(ndt_side_t *s, const float *view, const ndt_in_t *in, float dt, ndt_probe_f probe)
{
    int mode = (int)(view[0] + 0.5f);
    if (mode < 0 || mode > 2 || !(view[4] > 0.0f)) mode = 0;
    double lat = view[1], lon = view[2];
    if (mode != s->mode)
        ndt_reset(s, mode);
    else if (mode && (fabsf(view[4] - s->ppn) > 1e-4f * s->ppn || ndt_dist_nm(lat, lon, s->lat, s->lon) > NDT_JUMP_NM))
        ndt_reset(s, mode);
    if (!mode || ndt_list_n[mode] <= 0) return;
    s->lat = lat;
    s->lon = lon;
    s->up = view[3];
    s->ppn = view[4];
    ndt_ctx_t ctx;
    ctx.ref = in->alt_ft;
    if (in->vs_fpm < -NDT_BIAS_FPM) ctx.ref += in->vs_fpm * NDT_BIAS_MIN;
    ctx.g = in->gear_down ? 250.0f : 500.0f;
    ctx.rwy_ok = in->rwy_ok;
    ctx.rwy = in->rwy_ft;
    const ndt_cell_t *L = ndt_list[mode];
    int n = ndt_list_n[mode], count = 0, turns = 0;
    /* first the whole view probed (the cells a frame at most), its
       statistics for the first pass's colours: the EGPWS has the picture
       before the display sweeps it in (estimate) */
    if (s->pre < n) {
        while (s->pre < n && count < in->max_cells) {
            ndt_probe_cell(s, &L[s->pre], in, probe, NULL, NULL);
            s->pre++;
            count++;
        }
        if (s->pre >= n) ndt_stats(s);
        return;
    }
    if (dt < 0.0f) dt = 0.0f;
    if (dt > NDT_DT_MAX) dt = NDT_DT_MAX;
    float target = s->az + s->dir * in->sweep_deg_s * dt;
    /* at an end the pass is over: the sweep turns back from the cell
       before the last (the last just painted) */
    while (count < in->max_cells) {
        if (s->dir > 0 && s->next >= n) {
            float end = L[n - 1].az;
            ndt_pass_end(s);
            s->dir = -1;
            s->next = n - 2;
            target = end - (target - end);
            if (++turns > 1) break;
            continue;
        }
        if (s->dir < 0 && s->next < 0) {
            float end = L[0].az;
            ndt_pass_end(s);
            s->dir = 1;
            s->next = n > 1 ? 1 : 0;
            target = end + (end - target);
            if (++turns > 1) break;
            continue;
        }
        const ndt_cell_t *c = &L[s->next];
        if (s->dir > 0 ? c->az > target : c->az < target) break;
        ndt_do_cell(s, c, in, &ctx, probe);
        s->next += s->dir;
        count++;
    }
    if (count >= in->max_cells && s->next - s->dir >= 0 && s->next - s->dir < n)
        s->az = L[s->next - s->dir].az;
    else
        s->az = fmaxf(L[0].az, fminf(L[n - 1].az, target));
}

#ifndef NDT_NO_XPLM
#include "XPLMScenery.h"
#ifndef GL_CLAMP_TO_EDGE
#define GL_CLAMP_TO_EDGE 0x812F
#endif
#define NDT_TEX_W 1024
#define NDT_TEX_H 512
#define NDT_UPLOAD_S (1.0 / 15.0)
#define NDT_RWY_S 10.0                  /* the nearest airport looked up again */

static XPLMDataRef ndt_view_ref, ndt_alt_ref, ndt_vs_ref, ndt_gear_ref, ndt_plat_ref, ndt_plon_ref;
static XPLMDataRef ndt_power_ref, ndt_bright_ref, ndt_render_ref, ndt_pos_ref[2];
static XPLMDataRef ndt_own[7];
static XPLMProbeRef ndt_probe_ref = NULL;
static int ndt_tex[2], ndt_tex_ok = 0;
static double ndt_uploaded[2];
static float ndt_view[12];
static int ndt_phase = 1, ndt_nodata_rule = 0;
static float ndt_sweep = NDT_SWEEP_DEG_S;
static float ndt_probe_io[6], ndt_stat_out[12], ndt_peaks_out[8];
static int ndt_rwy_ok = 0;
static float ndt_rwy_ft = 0.0f, ndt_rwy_height = 0.0f;
static double ndt_rwy_t = -1e9, ndt_stat_t = 0.0, ndt_probe_s = 0.0;
static int ndt_probes = 0;

typedef struct {
    float *a;
    int n;
} ndt_arr_t;
static ndt_arr_t ndt_arr_peaks = {ndt_peaks_out, 8}, ndt_arr_stats = {ndt_stat_out, 12},
                 ndt_arr_probe = {ndt_probe_io, 6};
static int ndt_arr_get(void *ref, float *out, int off, int max)
{
    const ndt_arr_t *r = (const ndt_arr_t *)ref;
    if (!out) return r->n;
    if (off < 0) return 0;
    int k = 0;
    for (; k < max && off + k < r->n; k++) out[k] = r->a[off + k];
    return k;
}
static void ndt_arr_set(void *ref, float *in, int off, int max)
{
    const ndt_arr_t *r = (const ndt_arr_t *)ref;
    if (!in || off < 0) return;
    for (int k = 0; k < max && off + k < r->n; k++) r->a[off + k] = in[k];
}
static XPLMDataRef ndt_arr_ref(const char *name, ndt_arr_t *a, int writable)
{
    return XPLMRegisterDataAccessor(name, xplmType_FloatArray, writable, NULL, NULL, NULL, NULL, NULL, NULL,
        NULL, NULL, ndt_arr_get, writable ? ndt_arr_set : NULL, NULL, NULL, a, a);
}

static int ndt_xp_probe(double lat, double lon, float *elev_m, int *wet)
{
    double x, y, z, la, lo, al;
    XPLMWorldToLocal(lat, lon, 0.0, &x, &y, &z);
    XPLMProbeInfo_t info;
    memset(&info, 0, sizeof info);
    info.structSize = sizeof info;
    double t0 = hl_now();
    XPLMProbeResult r = XPLMProbeTerrainXYZ(ndt_probe_ref, (float)x, (float)y, (float)z, &info);
    ndt_probe_s += hl_now() - t0;
    ndt_probes++;
    if (r != xplm_ProbeHitTerrain) return 0;
    XPLMLocalToWorld(info.locationX, info.locationY, info.locationZ, &la, &lo, &al);
    *elev_m = (float)al;
    *wet = info.is_wet ? 1 : 0;
    return 1;
}

/* the nearest airport's elevation: the terrain at its reference point (its
   navigation data's height kept for the notes) */
static void ndt_runway(double lat, double lon)
{
    float la = (float)lat, lo = (float)lon, alat = 0.0f, alon = 0.0f, h = 0.0f, em = 0.0f;
    int wet = 0;
    ndt_rwy_ok = 0;
    XPLMNavRef r = XPLMFindNavAid(NULL, NULL, &la, &lo, NULL, xplm_Nav_Airport);
    if (r == XPLM_NAV_NOT_FOUND) return;
    XPLMGetNavAidInfo(r, NULL, &alat, &alon, &h, NULL, NULL, NULL, NULL, NULL);
    ndt_rwy_height = h;
    if (ndt_xp_probe(alat, alon, &em, &wet) && ndt_kind(1, em, wet, ndt_nodata_rule) == NDT_LAND) {
        ndt_rwy_ok = 1;
        ndt_rwy_ft = em * NDT_M_TO_FT;
    }
}

static float ndt_loop(float since, float since_loop, int counter, void *ref)
{
    (void)since_loop; (void)counter; (void)ref;
    double now = hl_now(), t0 = now;
    if (!ndt_view_ref) ndt_view_ref = XPLMFindDataRef("laminar/B747/nd/terr/view");
    memset(ndt_view, 0, sizeof ndt_view);
    if (ndt_view_ref) XPLMGetDatavf(ndt_view_ref, ndt_view, 0, 12);
    float scale = ndl_cal_scale > 0.01f ? ndl_cal_scale : 0.01f;
    ndt_view[4] *= scale;
    ndt_view[10] *= scale;
    int shown = (ndt_view[0] > 0.5f) || (ndt_view[6] > 0.5f);
    double plat = XPLMGetDatad(ndt_plat_ref), plon = XPLMGetDatad(ndt_plon_ref);
    if (shown && now - ndt_rwy_t > NDT_RWY_S) {
        ndt_runway(plat, plon);
        ndt_rwy_t = now;
    }
    ndt_in_t in;
    in.alt_ft = (float)(XPLMGetDatad(ndt_alt_ref) * NDT_M_TO_FT);
    in.vs_fpm = XPLMGetDataf(ndt_vs_ref);
    in.gear_down = XPLMGetDatai(ndt_gear_ref) == 1;
    in.rwy_ok = ndt_rwy_ok;
    in.rwy_ft = ndt_rwy_ft;
    in.sweep_deg_s = ndt_sweep > 0.0f ? ndt_sweep : NDT_SWEEP_DEG_S;
    in.nodata_rule = ndt_nodata_rule;
    in.max_cells = NDT_MAX_CELLS;
    for (int side = 0; side < 2; side++) {
        ndt_update(&ndt_side[side], ndt_view + side * 6, &in, since, ndt_xp_probe);
        memcpy(ndt_peaks_out + side * 4, ndt_side[side].peaks, sizeof ndt_side[side].peaks);
    }
    if (ndt_probe_io[2] > 0.5f) {
        float em = 0.0f;
        int wet = 0;
        int hit = ndt_xp_probe(ndt_probe_io[0], ndt_probe_io[1], &em, &wet);
        ndt_probe_io[3] = hit ? 0.0f : 2.0f;
        ndt_probe_io[4] = em;
        ndt_probe_io[5] = (float)wet;
        ndt_probe_io[2] = 0.0f;
    }
    if (now - ndt_stat_t >= 1.0) {
        ndt_stat_out[0] = (float)ndt_probes;
        ndt_stat_out[1] = ndt_probes > 0 ? (float)(ndt_probe_s / ndt_probes * 1e6) : 0.0f;
        ndt_probes = 0;
        ndt_probe_s = 0.0;
        ndt_stat_t = now;
    }
    ndt_stat_out[2] = (float)ndt_side[0].nodata;
    ndt_stat_out[3] = (float)ndt_side[1].nodata;
    ndt_stat_out[4] = ndt_rwy_ok ? ndt_rwy_ft : -99999.0f;
    ndt_stat_out[5] = ndt_rwy_height;
    ndt_stat_out[6] = (float)ndt_side[0].peaks_mode;
    ndt_stat_out[7] = in.alt_ft + (in.vs_fpm < -NDT_BIAS_FPM ? in.vs_fpm * NDT_BIAS_MIN : 0.0f);
    for (int side = 0; side < 2; side++) {
        ndt_stat_out[8 + 2 * side] = (float)(ndt_side[side].mode ? ndt_side[side].solid[0] : 0);
        ndt_stat_out[9 + 2 * side] = (float)(ndt_side[side].mode ? ndt_side[side].solid[1] : 0);
    }
    if (shown) hl_work("nd terrain", t0, -1);
    return -1.0f;
}

/* the pixel store for an upload from our own buffers (another's settings
   could read past them), put back after */
static void ndt_unpack_begin(void)
{
    glPushClientAttrib(GL_CLIENT_PIXEL_STORE_BIT);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
    glPixelStorei(GL_UNPACK_ROW_LENGTH, 0);
    glPixelStorei(GL_UNPACK_SKIP_ROWS, 0);
    glPixelStorei(GL_UNPACK_SKIP_PIXELS, 0);
}

static void ndt_make_textures(void)
{
    static unsigned char zero[NDT_TEX_W * NDT_TEX_H * 4];
    XPLMGenerateTextureNumbers(ndt_tex, 2);
    for (int k = 0; k < 2; k++) {
        XPLMBindTexture2d(ndt_tex[k], 0);
        ndt_unpack_begin();
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, NDT_TEX_W, NDT_TEX_H, 0, GL_RGBA, GL_UNSIGNED_BYTE, zero);
        glPopClientAttrib();
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    }
    ndt_tex_ok = 1;
}

static int ndt_draw(XPLMDrawingPhase phase, int before, void *ref)
{
    (void)phase; (void)ref;
    if (!((ndt_phase >> (before ? 0 : 1)) & 1)) return 1;
    if (!ndt_side[0].mode && !ndt_side[1].mode) return 1;
    int pass = ndt_render_ref ? XPLMGetDatai(ndt_render_ref) : 0;
    if (pass < 0 || pass > 7 || !((ndl_passes >> pass) & 1)) return 1;
    if (!ndt_tex_ok) ndt_make_textures();
    XPLMSetGraphicsState(0, 1, 0, 0, 1, 0, 0);
    double now = hl_now();
    for (int side = 0; side < 2; side++) {
        ndt_side_t *s = &ndt_side[side];
        if (!s->mode) continue;
        if (ndt_power_ref) {
            float p = 0.0f;
            XPLMGetDatavf(ndt_power_ref, &p, ndl_power_index[side], 1);
            if (p < 0.1f) continue;
        }
        float bright = 1.0f;
        if (ndt_bright_ref) {
            XPLMGetDatavf(ndt_bright_ref, &bright, ndl_rheostat[side], 1);
            if (bright < 0.0f) bright = 0.0f;
            if (bright > 1.0f) bright = 1.0f;
        }
        XPLMBindTexture2d(ndt_tex[side], 0);
        if (s->dirty && now - ndt_uploaded[side] >= NDT_UPLOAD_S) {
            ndt_unpack_begin();
            glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, NDT_W, NDT_H, GL_RGBA, GL_UNSIGNED_BYTE, s->img);
            glPopClientAttrib();
            s->dirty = 0;
            ndt_uploaded[side] = now;
        }
        int pos = ndt_pos_ref[side] ? (int)(XPLMGetDataf(ndt_pos_ref[side]) + 0.5f) : 0;
        if (pos < 0) pos = 0;
        if (pos > 2) pos = 2;
        float ox = ndl_ox[side] + ndl_pos_dx[side][pos] + ndl_cal_dx;
        float oy = (s->mode == 2 ? ndl_oy_ctr : ndl_oy_exp) + ndl_pos_dy[pos] + ndl_cal_dy;
        float x0 = ox - NDT_ORG_X, y0 = oy - ndt_org_y(s->mode);
        float u = (float)NDT_W / NDT_TEX_W, v = (float)NDT_H / NDT_TEX_H;
        glColor4f(bright, bright, bright, 1.0f);
        glBegin(GL_QUADS);
        glTexCoord2f(0.0f, 0.0f); glVertex2f(x0, y0);
        glTexCoord2f(0.0f, v); glVertex2f(x0, y0 + NDT_H);
        glTexCoord2f(u, v); glVertex2f(x0 + NDT_W, y0 + NDT_H);
        glTexCoord2f(u, 0.0f); glVertex2f(x0 + NDT_W, y0);
        glEnd();
    }
    return 1;
}

static void ndt_start(void)
{
    ndt_build_lists();
    ndt_reset(&ndt_side[0], 0);
    ndt_reset(&ndt_side[1], 0);
    ndt_probe_ref = XPLMCreateProbe(xplm_ProbeY);
    ndt_alt_ref = XPLMFindDataRef("sim/flightmodel/position/elevation");
    ndt_vs_ref = XPLMFindDataRef("sim/flightmodel/position/vh_ind_fpm");
    ndt_gear_ref = XPLMFindDataRef("sim/cockpit2/controls/gear_handle_down");
    ndt_plat_ref = XPLMFindDataRef("sim/flightmodel/position/latitude");
    ndt_plon_ref = XPLMFindDataRef("sim/flightmodel/position/longitude");
    ndt_power_ref = XPLMFindDataRef("laminar/B747/electrical/display_has_power");
    ndt_bright_ref = XPLMFindDataRef("sim/cockpit2/switches/instrument_brightness_ratio");
    ndt_render_ref = XPLMFindDataRef("sim/graphics/view/panel_render_type");
    ndt_pos_ref[0] = XPLMFindDataRef("laminar/B747/flt_inst/display/capt/nd_pos");
    ndt_pos_ref[1] = XPLMFindDataRef("laminar/B747/flt_inst/display/fo/nd_pos");
    ndt_own[0] = ndt_arr_ref("laminar/B747/nd/terr/peaks", &ndt_arr_peaks, 0);
    ndt_own[1] = ndt_arr_ref("laminar/B747/nd/terr/stats", &ndt_arr_stats, 0);
    ndt_own[2] = ndt_arr_ref("laminar/B747/nd/terr/probe", &ndt_arr_probe, 1);
    ndt_own[3] = ndl_int_ref("laminar/B747/nd/terr/phase", &ndt_phase);
    ndt_own[4] = ndl_int_ref("laminar/B747/nd/terr/nodata_rule", &ndt_nodata_rule);
    ndt_own[5] = ndl_float_ref("laminar/B747/nd/terr/sweep_deg_s", &ndt_sweep);
    ndt_own[6] = NULL;
    if (ndt_alt_ref && ndt_vs_ref && ndt_gear_ref && ndt_plat_ref && ndt_plon_ref && ndt_probe_ref) {
        XPLMRegisterFlightLoopCallback(ndt_loop, -1.0f, NULL);
        XPLMRegisterDrawCallback(ndt_draw, xplm_Phase_Gauges, 1, NULL);
        XPLMRegisterDrawCallback(ndt_draw, xplm_Phase_Gauges, 0, NULL);
    } else {
        XPLMDebugString("b747_fms_bridge: nd terrain: X-Plane's position or a probe not found\n");
    }
}

static void ndt_stop(void)
{
    XPLMUnregisterFlightLoopCallback(ndt_loop, NULL);
    XPLMUnregisterDrawCallback(ndt_draw, xplm_Phase_Gauges, 1, NULL);
    XPLMUnregisterDrawCallback(ndt_draw, xplm_Phase_Gauges, 0, NULL);
    for (int k = 0; k < 7; k++) {
        if (ndt_own[k]) XPLMUnregisterDataAccessor(ndt_own[k]);
        ndt_own[k] = NULL;
    }
    if (ndt_probe_ref) XPLMDestroyProbe(ndt_probe_ref);
    ndt_probe_ref = NULL;
    if (ndt_tex_ok) {
        GLuint t[2] = {(GLuint)ndt_tex[0], (GLuint)ndt_tex[1]};
        glDeleteTextures(2, t);
        ndt_tex_ok = 0;
    }
}
#endif
