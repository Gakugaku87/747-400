/*
 * The ND's terrain (nd_terr.c) from the command line, without X-Plane
 * (tests/static/bridge_nd_terr_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -std=c99 -o nd_terr_test.exe nd_terr_test.c
 *   nd_terr_test.exe
 * prints each check and exits 0 if all pass.
 */
#include <stdio.h>
#define NDT_NO_XPLM
#include "nd_terr.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static int near(double a, double b, double tol) { return fabs(a - b) <= tol; }

/* the test's terrain: flat at t_base_m, a hill of t_hill_m (a cone of
   t_hill_nm's radius) t_hill_ahead_nm north of (t_lat0, t_lon0), water at
   sea level west of t_sea_lon, no data south of t_nodata_lat */
static double t_lat0 = 35.0, t_lon0 = 135.0;
static float t_base_m = 300.0f, t_hill_m = 1500.0f;
static double t_hill_ahead_nm = 20.0, t_hill_nm = 8.0, t_sea_lon = -999.0, t_nodata_lat = -999.0;
static int t_probes = 0;
static int t_probe(double lat, double lon, float *elev_m, int *wet)
{
    t_probes++;
    if (lat < t_nodata_lat) return 0;
    if (lon < t_sea_lon) {
        *elev_m = 0.0f;
        *wet = 1;
        return 1;
    }
    double hl, ho;
    ndt_course_point(t_lat0, t_lon0, 0.0, t_hill_ahead_nm, &hl, &ho);
    double d = ndt_dist_nm(lat, lon, hl, ho);
    float e = t_base_m;
    if (d < t_hill_nm) e += t_hill_m * (float)(1.0 - d / t_hill_nm);
    *elev_m = e;
    *wet = 0;
    return 1;
}

static ndt_in_t t_in(float alt_ft)
{
    ndt_in_t in;
    memset(&in, 0, sizeof in);
    in.alt_ft = alt_ft;
    in.sweep_deg_s = NDT_SWEEP_DEG_S;
    in.nodata_rule = 1;
    in.max_cells = 100000;
    return in;
}

/* frames of 1/30 s for `s` seconds */
static void t_run(ndt_side_t *s, const float *view, const ndt_in_t *in, double seconds)
{
    int n = (int)(seconds * 30.0 + 0.5);
    for (int k = 0; k < n; k++) ndt_update(s, view, in, 1.0f / 30.0f, t_probe);
}

static int t_count(const ndt_side_t *s, int cls)
{
    int n = 0;
    for (int k = 0; k < ndt_list_n[s->mode]; k++)
        if (s->cls[ndt_list[s->mode][k].cell] == cls) n++;
    return n;
}

int main(void)
{
    /* the map's visible part (nd_line.c's ndl_clip) */
    check(ndt_visible(1, 0.0f, 1.0f) && ndt_visible(1, 0.0f, 464.0f) && !ndt_visible(1, 0.0f, 466.0f),
        "expanded: ahead to the range arc (465 px)");
    check(!ndt_visible(1, 0.0f, -1.0f) && !ndt_visible(1, -330.0f, 10.0f) && !ndt_visible(1, 349.0f, 10.0f)
        && ndt_visible(1, -328.0f, 10.0f) && ndt_visible(1, 347.0f, 10.0f),
        "expanded: nothing behind the airplane symbol nor past the display's sides");
    check(ndt_visible(2, 0.0f, -224.0f) && ndt_visible(2, 158.0f, 158.0f) && !ndt_visible(2, 0.0f, 226.0f),
        "centred: the rose's mask, all round (225 px)");
    check(!ndt_visible(0, 0.0f, 10.0f), "no picture: nothing");

    /* the cells and the sweep's order */
    ndt_build_lists();
    int sorted = 1, in_front = 1;
    for (int k = 1; k < ndt_list_n[1]; k++) if (ndt_list[1][k].az < ndt_list[1][k - 1].az) sorted = 0;
    for (int k = 0; k < ndt_list_n[1]; k++) if (fabsf(ndt_list[1][k].az) >= 90.0f) in_front = 0;
    check(sorted && in_front, "expanded: the cells by azimuth, all ahead (within +-90 deg)");
    check(ndt_list_n[1] > 3000 && ndt_list_n[1] < NDT_NCELL, "expanded: the cells on the map (a half disc of 465 px)");
    check(ndt_list_n[2] > 2400 && ndt_list_n[2] < 3600 && ndt_list[2][0].az < -170.0f
        && ndt_list[2][ndt_list_n[2] - 1].az > 170.0f, "centred: the cells all round (a disc of 225 px)");

    /* the earth (nd_line.c's) */
    double la, lo;
    ndt_course_point(35.0, 135.0, 0.0, 60.0, &la, &lo);
    check(near(la, 35.0 + 60.0 / 3440.0 / NDT_D2R, 1e-9) && near(lo, 135.0, 1e-9), "60 NM north: a degree of latitude");
    ndt_course_point(0.0, 179.9, 90.0, 60.0, &la, &lo);
    check(near(lo, -179.9 + (60.0 / 3440.0 / NDT_D2R - 0.2), 1e-6), "east over 180: the longitude wraps");
    check(near(ndt_dist_nm(35.0, 135.0, 36.0, 135.0), 3440.0 * NDT_D2R, 1e-6), "a degree of latitude: 60.04 NM");

    /* a probe's result */
    check(ndt_kind(0, 0.0f, 0, 1) == NDT_NODATA, "a probe that missed: no data");
    check(ndt_kind(1, 0.2f, 1, 1) == NDT_SEA, "water at sea level");
    check(ndt_kind(1, 0.0f, 0, 1) == NDT_NODATA, "dry at exactly 0 m: the SDK's 0 MSL sphere off the scenery");
    check(ndt_kind(1, 0.0f, 0, 0) == NDT_LAND, "rule 0: dry 0 m is land");
    check(ndt_kind(1, 120.0f, 1, 1) == NDT_LAND, "a lake at 120 m: terrain");

    /* the colours below 2,000 ft over the terrain (FCOM p.1541; Honeywell p.36) */
    ndt_side_t *s = &ndt_side[0];
    ndt_reset(s, 1);
    s->hi = 9000.0f;
    s->lo = 1000.0f;
    ndt_ctx_t c = {10000.0f, 500.0f, 0, 0.0f};
    check(ndt_class(s, &c, NDT_LAND, 12100.0f) == NDT_C_RED_HD, "more than 2,000 ft above: dotted red");
    check(ndt_class(s, &c, NDT_LAND, 11500.0f) == NDT_C_AMBER_HD, "1,000 to 2,000 ft above: high density amber");
    check(ndt_class(s, &c, NDT_LAND, 10500.0f) == NDT_C_AMBER_LD, "up to 1,000 ft above: low density amber");
    check(ndt_class(s, &c, NDT_LAND, 9600.0f) == NDT_C_AMBER_LD, "400 ft below: amber (to 500 ft below)");
    check(ndt_class(s, &c, NDT_LAND, 9400.0f) == NDT_C_GREEN_HD, "600 ft below: high density green");
    check(ndt_class(s, &c, NDT_LAND, 8500.0f) == NDT_C_GREEN_LD, "1,500 ft below: low density green");
    check(ndt_class(s, &c, NDT_LAND, 7900.0f) == NDT_C_BLACK, "more than 2,000 ft below: black");
    c.g = 250.0f;
    check(ndt_class(s, &c, NDT_LAND, 9700.0f) == NDT_C_GREEN_HD && ndt_class(s, &c, NDT_LAND, 9800.0f) == NDT_C_AMBER_LD,
        "gear down: amber from 250 ft below");
    c.rwy_ok = 1;
    c.rwy = 9900.0f;
    check(ndt_class(s, &c, NDT_LAND, 9600.0f) == NDT_C_BLACK && ndt_class(s, &c, NDT_LAND, 10200.0f) == NDT_C_BLACK
        && ndt_class(s, &c, NDT_LAND, 10400.0f) == NDT_C_AMBER_LD, "within 400 ft of the nearest runway: black");
    check(ndt_class(s, &c, NDT_SEA, 0.0f) == NDT_C_BLACK && ndt_class(s, &c, NDT_NODATA, 0.0f) == NDT_C_MAGENTA,
        "water at sea level black (no cyan), no data magenta");

    /* above 2,000 ft over the terrain: the peaks' bands (FCOM p.1541;
       Honeywell p.36) */
    ndt_ctx_t a = {20000.0f, 500.0f, 0, 0.0f};
    s->hi = 10000.0f;
    s->lo = 0.0f;
    s->have_pct = 0;
    check(ndt_class(s, &a, NDT_LAND, 9600.0f) == NDT_C_GREEN_SOLID, "the top 5 % of the range: solid green");
    check(ndt_class(s, &a, NDT_LAND, 7000.0f) == NDT_C_GREEN_HD, "the top 35 %: high density green");
    check(ndt_class(s, &a, NDT_LAND, 5500.0f) == NDT_C_GREEN_LD, "the top half: low density green");
    check(ndt_class(s, &a, NDT_LAND, 4000.0f) == NDT_C_BLACK, "below: black");
    s->have_pct = 1;
    s->p95 = 3000.0f;
    s->p85 = 2000.0f;
    check(ndt_class(s, &a, NDT_LAND, 3500.0f) == NDT_C_GREEN_HD && ndt_class(s, &a, NDT_LAND, 2500.0f) == NDT_C_GREEN_LD
        && ndt_class(s, &a, NDT_LAND, 1500.0f) == NDT_C_BLACK, "or the top 5 and 15 percentiles");

    /* the dots */
    int n100 = 0, n50 = 0, n25 = 0, n16 = 0;
    for (int y = 0; y < 40; y++)
        for (int x = 0; x < 40; x++) {
            n100 += ndt_dot(100, x, y);
            n50 += ndt_dot(50, x, y);
            n25 += ndt_dot(25, x, y);
            n16 += ndt_dot(16, x, y);
        }
    check(n100 == 1600 && n50 == 800 && n25 == 400 && n16 == 256, "the densities: 100, 50, 25 and 16 %");

    /* a sweep at 6,000 ft over 984 ft (300 m) terrain with a 5,905 ft hill
       20 NM ahead, the 40 NM range expanded, north up */
    float view[6] = {1.0f, (float)t_lat0, (float)t_lon0, 0.0f, 465.0f / 40.0f, 0.0f};
    ndt_in_t in = t_in(6000.0f);
    ndt_reset(s, 0);
    t_probes = 0;
    ndt_update(s, view, &in, 1.0f / 30.0f, t_probe);
    check(s->mode == 1 && s->pre == ndt_list_n[1] && t_probes == ndt_list_n[1] && s->next == 0
        && t_count(s, NDT_C_NONE) == ndt_list_n[1] && near(s->hi, 5905.0, 400.0),
        "the first frame: the whole view probed, nothing painted, its highest known");
    ndt_update(s, view, &in, 1.0f / 30.0f, t_probe);
    check(s->dir == 1 && s->passes == 0 && s->next > 0 && s->next < 60, "then the sweep's first cells (45 deg/s)");
    check(s->cls[ndt_list[1][0].cell] == NDT_C_BLACK, "the plain at the left black at once (the whole view's highest)");
    t_run(s, view, &in, 4.1);
    check(s->passes == 1 && s->dir == -1, "a pass in 4 s (180 deg), then back");
    check(t_count(s, NDT_C_NONE) == 0, "every cell painted");
    check(near(s->peaks[0], (300.0f + 1500.0f) * NDT_M_TO_FT, 400.0) && s->peaks[1] == 2.0f,
        "the highest: the hill's top, amber (within 2,000 ft above)");
    check(s->peaks[2] >= 4000.0f && s->peaks[2] < 4400.0f && s->peaks[3] == 3.0f,
        "the lowest painted: the hill's slope 2,000 ft below, green");
    check(s->peaks_mode == 0, "within 2,000 ft of the highest: not the peaks' bands");
    check(t_count(s, NDT_C_AMBER_LD) > 0 && t_count(s, NDT_C_BLACK) > 0, "the hill's top amber, the plain black (5,000 ft below)");
    /* the cell at the hill's top amber, a plain cell black */
    int hill_cell = (int)((NDT_ORG_X) / NDT_CELL) + (int)((20.0f * 465.0f / 40.0f) / NDT_CELL) * NDT_CW;
    check(s->cls[hill_cell] == NDT_C_AMBER_LD || s->cls[hill_cell] == NDT_C_AMBER_HD, "the hill's cell amber");
    int px = (hill_cell % NDT_CW) * NDT_CELL, py = (hill_cell / NDT_CW) * NDT_CELL, lit = 0;
    for (int y = py; y < py + NDT_CELL; y++)
        for (int x = px; x < px + NDT_CELL; x++) lit += s->img[y][x][3] == 255;
    check(lit > 0 && lit < NDT_CELL * NDT_CELL, "its pixels dotted");
    check(s->img[0][0][3] == 0 && s->img[NDT_H - 1][0][3] == 0, "nothing outside the map");

    /* higher: the peaks' bands; the lowest number the bottom of the lowest band */
    ndt_in_t hi_in = t_in(15000.0f);
    t_run(s, view, &hi_in, 8.2);
    check(s->peaks_mode == 1, "more than 2,000 ft over the highest: the peaks' bands");
    check(t_count(s, NDT_C_GREEN_SOLID) > 0 && t_count(s, NDT_C_AMBER_LD) == 0, "the hill's top solid green, no amber");
    check(s->peaks[1] == 3.0f && s->peaks[3] == 3.0f && s->peaks[2] > 300.0f * NDT_M_TO_FT
        && s->peaks[2] < 300.0f * NDT_M_TO_FT + 150.0f,
        "both numbers green, the lowest the lowest band's bottom: the hill's foot (the top 15 percent of the cells)");
    check(t_count(s, NDT_C_BLACK) > ndt_list_n[1] / 2, "the plain (the lowest terrain) black");

    /* the descent's bias: 3,000 fpm down at 7,500 ft looks 30 s ahead (6,000 ft) */
    ndt_in_t d_in = t_in(7500.0f);
    t_run(s, view, &d_in, 8.2);
    check(s->peaks_mode == 0 && s->peaks[1] == 3.0f, "level at 7,500 ft: the hill's top green (1,600 ft below)");
    d_in.vs_fpm = -900.0f;
    t_run(s, view, &d_in, 8.2);
    check(s->peaks[1] == 3.0f, "900 fpm down: no bias");
    d_in.vs_fpm = -3000.0f;
    t_run(s, view, &d_in, 8.2);
    check(s->peaks_mode == 0 && s->peaks[1] == 2.0f, "3,000 fpm down: the colours of 1,500 ft lower (amber)");

    /* flat terrain: the highest only; above 2,000 ft over it all the lowest band */
    float t_hill_keep = t_hill_m;
    t_hill_m = 0.0f;
    ndt_in_t f_in = t_in(2000.0f);
    t_run(s, view, &f_in, 8.2);
    check(s->peaks[1] != 0.0f && s->peaks[3] == 0.0f, "flat terrain: only the highest (Honeywell p.33)");
    ndt_in_t f_hi = t_in(10000.0f);
    t_run(s, view, &f_hi, 8.2);
    check(s->peaks_mode == 1 && t_count(s, NDT_C_GREEN_LD) == ndt_list_n[1] && s->peaks[1] == 3.0f && s->peaks[3] == 0.0f,
        "flat terrain far below: low density green, the highest only");
    t_hill_m = t_hill_keep;

    /* no data and the sea */
    t_nodata_lat = t_lat0 + 0.3;    /* beyond 18 NM ahead */
    t_run(s, view, &in, 8.2);
    check(t_count(s, NDT_C_MAGENTA) > 0 && s->nodata == t_count(s, NDT_C_MAGENTA), "no data: magenta, counted");
    t_nodata_lat = -999.0;
    t_sea_lon = t_lon0 - 0.05;
    t_run(s, view, &in, 8.2);
    check(t_count(s, NDT_C_MAGENTA) == 0 && t_count(s, NDT_C_BLACK) > 0, "the sea west: black");
    t_sea_lon = -999.0;

    /* a cap on the cells a frame: the sweep waits for them */
    ndt_in_t cap = t_in(10000.0f);
    cap.max_cells = 10;
    float v2[6] = {1.0f, (float)t_lat0, (float)t_lon0, 0.0f, 465.0f / 80.0f, 0.0f};
    ndt_update(s, v2, &cap, 1.0f / 30.0f, t_probe);
    check(s->passes == 0 && s->pre == 10 && s->next == 0, "the range changed: started again; 10 cells a frame at most");
    for (int k = 0; k < 1000 && s->pre < ndt_list_n[1]; k++) ndt_update(s, v2, &cap, 1.0f / 30.0f, t_probe);
    check(s->pre == ndt_list_n[1] && s->next == 0, "the view probed in frames");
    ndt_update(s, v2, &cap, 1.0f / 30.0f, t_probe);
    ndt_update(s, v2, &cap, 0.2f, t_probe);
    check(s->next == 20 && near(s->az, ndt_list[1][19].az, 1e-6), "the sweep at the last cell painted");

    /* the picture moved: started again past a jump, kept for a move */
    t_run(s, v2, &in, 4.1);
    int passes = s->passes;
    float v3[6] = {1.0f, (float)t_lat0 + 0.02f, (float)t_lon0, 0.0f, 465.0f / 80.0f, 0.0f};
    ndt_update(s, v3, &in, 1.0f / 30.0f, t_probe);
    check(s->passes == passes, "1.2 NM on: the picture kept");
    float v4[6] = {1.0f, (float)t_lat0 + 0.2f, (float)t_lon0, 0.0f, 465.0f / 80.0f, 0.0f};
    ndt_update(s, v4, &in, 1.0f / 30.0f, t_probe);
    check(s->passes == 0, "12 NM: started again");

    /* centred, and none */
    float vc[6] = {2.0f, (float)t_lat0, (float)t_lon0, 90.0f, 232.5f / 40.0f, 0.0f};
    t_run(s, vc, &in, 8.1);
    check(s->mode == 2 && s->passes == 1 && t_count(s, NDT_C_NONE) == 0, "MAP CTR: a pass of 360 deg in 8 s");
    int behind = (int)(NDT_ORG_X / NDT_CELL) + (int)((240.0f - 100.0f) / NDT_CELL) * NDT_CW;
    check(s->cls[behind] != NDT_C_NONE, "the cells behind the airplane painted too");
    float vn[6] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    t_probes = 0;
    t_run(s, vn, &in, 1.0);
    check(s->mode == 0 && t_probes == 0 && s->peaks[1] == 0.0f && s->img[240][352][3] == 0, "no picture: no probes, cleared");

    /* the numbers' rounding */
    check(ndt_hundreds(2449.0f) == 24 && ndt_hundreds(2450.0f) == 25 && ndt_hundreds(-40.0f) == 0,
        "hundreds of feet to the nearest");

    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
