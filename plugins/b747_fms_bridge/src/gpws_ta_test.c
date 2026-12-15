/*
 * The GPWS's look-ahead terrain (gpws_ta.c) from the command line, without
 * X-Plane (tests/static/bridge_gpws_ta_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -std=c99 -o gpws_ta_test.exe gpws_ta_test.c
 *   gpws_ta_test.exe
 * prints each check and exits 0 if all pass.
 */
#include <stdio.h>
#define NDT_NO_XPLM
#include "nd_terr.c"
#include "gpws_ta.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static int near(double a, double b, double tol) { return fabs(a - b) <= tol; }

/* the test's terrain: flat at t_base_m; towers (cylinders of t_tower_nm)
   of t_tower_m at points; no data north of t_nodata_lat */
static double t_lat0 = 35.0, t_lon0 = 135.0;
static float t_base_m = 1000.0f;
#define T_TOWERS 4
static double t_tw_lat[T_TOWERS], t_tw_lon[T_TOWERS];
static float t_tw_m[T_TOWERS];
static int t_towers = 0;
static double t_tower_nm = 0.06, t_nodata_lat = 999.0;
static int t_probes = 0;
static int t_probe(double lat, double lon, float *elev_m, int *wet)
{
    t_probes++;
    if (lat > t_nodata_lat) return 0;
    float e = t_base_m;
    for (int k = 0; k < t_towers; k++)
        if (ndt_dist_nm(lat, lon, t_tw_lat[k], t_tw_lon[k]) < t_tower_nm && t_tw_m[k] > e) e = t_tw_m[k];
    *elev_m = e;
    *wet = 0;
    return 1;
}
/* a tower `ahead` NM up the true course `crs` and `right` NM to its right */
static void t_tower(double crs, double ahead, double right, float m)
{
    double la, lo;
    ndt_course_point(t_lat0, t_lon0, crs, ahead, &la, &lo);
    if (right != 0.0) ndt_course_point(la, lo, crs + 90.0, right, &la, &lo);
    t_tw_lat[t_towers] = la;
    t_tw_lon[t_towers] = lo;
    t_tw_m[t_towers] = m;
    t_towers++;
}

static gta_in_t t_in(double track, double turn, double gs)
{
    gta_in_t in;
    memset(&in, 0, sizeof in);
    in.lat = t_lat0;
    in.lon = t_lon0;
    in.track = track;
    in.turn = turn;
    in.gs = gs;
    in.air = 1;
    in.budget = 1000000;
    return in;
}

/* a whole profile at once, the caution's and warning's floors naming it */
static void t_profile(gta_t *g, gta_in_t in)
{
    gta_reset(g);
    in.now = 0.0;
    gta_step(g, &in, t_probe);
    gta_name(g, 0, g->count);
    gta_name(g, 1, g->count);
}

/* profile 1 from (t_lat0, t_lon0) and profile 2 from `on` NM up the track
   0, the caution's floors naming nc, the warning's nw */
static void t_two_profiles(gta_t *g, double on, unsigned nc, unsigned nw)
{
    gta_reset(g);
    gta_in_t in = t_in(0.0, 0.0, 300.0);
    gta_step(g, &in, t_probe);
    ndt_course_point(t_lat0, t_lon0, 0.0, on, &in.lat, &in.lon);
    in.now = 1.0;
    gta_step(g, &in, t_probe);
    gta_name(g, 0, nc);
    gta_name(g, 1, nw);
}

int main(void)
{
    double la, lo, h;
    gta_profile_t p;
    memset(&p, 0, sizeof p);
    p.lat = t_lat0;
    p.lon = t_lon0;
    p.gs = 300.0;

    /* the projected track */
    gta_track_point(&p, 6.0, &la, &lo, &h);
    check(near(la, t_lat0 + 6.0 / 3440.0 / NDT_D2R, 1e-9) && near(lo, t_lon0, 1e-9) && near(h, 0.0, 1e-9),
        "no turn: 6 NM straight up the track");
    p.turn = 3.0;   /* 36 degrees a NM at 300 kt: a quarter turn in 2.5 NM */
    double r = 2.5 / (90.0 * NDT_D2R);
    gta_track_point(&p, 2.5, &la, &lo, &h);
    check(near(ndt_dist_nm(la, lo, t_lat0 + r / 3440.0 / NDT_D2R, t_lon0), r, 0.01) && near(h, 90.0, 1e-6),
        "3 deg/s right at 300 kt: a quarter turn of 1.59 NM's radius in 2.5 NM");
    double la2, lo2;
    gta_track_point(&p, 4.5, &la2, &lo2, &h);
    check(near(ndt_dist_nm(la, lo, la2, lo2), 2.0, 0.01) && near(h, 90.0, 1e-6),
        "the turn up to 90 degrees, then straight on (estimate)");
    p.turn = -3.0;
    gta_track_point(&p, 2.5, &la, &lo, &h);
    check(near(h, 270.0, 1e-6) && lo < t_lon0, "a left turn: to the west");
    p.turn = 3.0;
    p.gs = 20.0;
    gta_track_point(&p, 2.0, &la, &lo, &h);
    check(near(h, 0.0, 1e-9), "below 30 kt: no turn");

    /* a profile over flat terrain */
    gta_t g;
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    int flat = 1;
    for (int k = 0; k < GTA_BINS; k++) if (!near(g.done.hi[k], 1000.0f * NDT_M_TO_FT, 0.5)) flat = 0;
    check(g.have && g.count == 1 && flat, "flat terrain at 1,000 m: every bin 3,281 ft");
    check(near(g.done.half[0], 0.125 + 0.25 * GTA_TAN_SPREAD, 1e-6)
        && near(g.done.half[GTA_BINS - 1], 0.125 + 10.0 * GTA_TAN_SPREAD, 1e-6),
        "the ribbon: 1/4 nm wide at the airplane, +-3 deg (Honeywell p.29)");
    check(t_probes > 500 && t_probes < 1000, "a profile: some 700 probes");

    /* towers: on the track, and off it within and beyond the ribbon */
    t_tower(0.0, 5.1, 0.0, 2000.0f);       /* bin 20 (5.0-5.25 NM) */
    t_tower(0.0, 1.1, 0.35, 2500.0f);      /* 0.35 NM right at 1.1 NM: outside (half 0.18 NM) */
    t_tower(0.0, 8.1, 0.35, 3000.0f);      /* 0.35 NM right at 8.1 NM: inside (half 0.55 NM) */
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    check(near(g.done.hi[20], 2000.0f * NDT_M_TO_FT, 0.5), "a tower on the track at 5.1 NM: in bin 20");
    check(near(g.done.hi[19], 1000.0f * NDT_M_TO_FT, 0.5) && near(g.done.hi[21], 1000.0f * NDT_M_TO_FT, 0.5),
        "only there");
    check(near(g.done.hi[4], 1000.0f * NDT_M_TO_FT, 0.5), "0.35 NM aside at 1.1 NM: outside the ribbon");
    check(near(g.done.hi[32], 3000.0f * NDT_M_TO_FT, 0.5), "0.35 NM aside at 8.1 NM: inside it");
    /* the turn's arc */
    t_towers = 0;
    t_tower(0.0, r, 3.0, 2000.0f);         /* past the quarter turn, 1.4 NM on */
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    float top = -1e30f;
    for (int k = 0; k < GTA_BINS; k++) if (g.done.hi[k] > top) top = g.done.hi[k];
    check(near(top, 1000.0f * NDT_M_TO_FT, 0.5), "straight on: a tower 1.6 NM north and 3 NM east not seen");
    t_profile(&g, t_in(0.0, 3.0, 300.0));
    top = -1e30f;
    for (int k = 0; k < GTA_BINS; k++) if (g.done.hi[k] > top) top = g.done.hi[k];
    check(near(top, 2000.0f * NDT_M_TO_FT, 0.5), "turning right at 3 deg/s: seen past the arc");
    t_towers = 0;

    /* no data */
    t_nodata_lat = t_lat0 + 6.0 / 3440.0 / NDT_D2R;
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    check(g.done.hi[30] == GTA_NODATA && g.done.hi[10] > 0.0f, "beyond the scenery: no data (FCOM p.1541)");
    t_nodata_lat = 999.0;

    /* frames: the budget, the period, in the air only */
    gta_reset(&g);
    gta_in_t in = t_in(0.0, 0.0, 300.0);
    in.budget = GTA_PROBES_FRAME;
    int frames = 0, done = 0;
    for (; frames < 100 && !done; frames++) {
        in.now = frames / 30.0;
        done = gta_step(&g, &in, t_probe);
    }
    check(done && frames > 5 && frames < 15 && g.count == 1, "80 probes a frame: a profile in some 9 frames");
    int idle = 1;
    for (; frames / 30.0 < GTA_PERIOD_S - 1e-9; frames++) {
        in.now = frames / 30.0;
        if (gta_step(&g, &in, t_probe) || g.bin < GTA_BINS) idle = 0;
    }
    check(idle && g.count == 1, "the next not before 0.5 s");
    for (int k = 0; k < 40 && g.count < 2; k++, frames++) {
        in.now = frames / 30.0;
        gta_step(&g, &in, t_probe);
    }
    check(g.count == 2, "then the next");
    in.air = 0;
    gta_step(&g, &in, t_probe);
    check(!g.have, "on the ground: none");

    /* the threat: the GPWS's floors over the ribbon */
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    g.floor_c[10] = 3000.0f;                /* bin 10: 2.5 to 2.75 NM */
    g.floor_w[10] = 3500.0f;
    ndt_course_point(t_lat0, t_lon0, 0.0, 2.6, &la, &lo);
    check(gta_threat_at(&g, la, lo, 3600.0f, 0.0) == 2, "above the warning floor in the ribbon: the warning's (red)");
    check(gta_threat_at(&g, la, lo, 3200.0f, 0.0) == 1, "above the caution floor only: the caution's (amber)");
    check(gta_threat_at(&g, la, lo, 2900.0f, 0.0) == 0, "below both: none");
    ndt_course_point(la, lo, 90.0, 0.4, &la2, &lo2);
    check(gta_threat_at(&g, la2, lo2, 3600.0f, 0.0) == 0, "0.4 NM aside (half 0.27 NM): outside");
    check(gta_threat_at(&g, la2, lo2, 3600.0f, 0.2) == 2, "with half a cell of 0.2 NM: inside");
    ndt_course_point(t_lat0, t_lon0, 0.0, 3.0, &la, &lo);
    check(gta_threat_at(&g, la, lo, 3600.0f, 0.0) == 0, "another bin with no floors: none");
    g.floor_c[10] = g.floor_w[10] = GTA_NONE;

    /* a narrow peak: a bin's highest probe, the cell holding it compared at
       its height (2026-12-16 s516: the cell's centre below it, no red) */
    t_towers = 0;
    t_tower_nm = 0.01;
    t_tower(0.0, (8 + 0.25) * GTA_BIN_NM, 0.0, 1500.0f);   /* on a probe: bin 8's first row, on the track */
    t_profile(&g, t_in(0.0, 0.0, 300.0));
    check(near(g.done.hi[8], 1500.0f * NDT_M_TO_FT, 0.5)
              && ndt_dist_nm(g.done.hlat[8], g.done.hlon[8], t_tw_lat[0], t_tw_lon[0]) < 0.001,
          "a peak of 0.01 NM radius on a probe: bin 8's highest, and where it was probed");
    g.floor_c[8] = 4000.0f;
    g.floor_w[8] = 4500.0f;
    ndt_course_point(t_tw_lat[0], t_tw_lon[0], 45.0, 0.12, &la, &lo);
    check(gta_threat_at(&g, la, lo, 3281.0f, 0.1) == 2,
          "a cell of half 0.1 NM holding it, its centre 0.12 NM off on the flat: the warning's (red)");
    check(gta_threat_at(&g, la, lo, 3281.0f, 0.08) == 0, "a cell of half 0.08 NM there: not holding it, its own terrain");
    ndt_course_point(t_tw_lat[0], t_tw_lon[0], 90.0, 0.2, &la, &lo);
    check(gta_threat_at(&g, la, lo, 3281.0f, 0.1) == 0, "0.2 NM aside in the ribbon: its own terrain, below the floors");
    gta_name(&g, 0, 0);
    gta_name(&g, 1, 0);
    double pla, plo;                        /* the cell holding the peak's probe */
    ndt_course_point(t_tw_lat[0], t_tw_lon[0], 45.0, 0.12, &pla, &plo);
    check(gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 0, "the floors naming no profile: none");

    /* the floors on the profile they were set on (2026-12-16 s516 run 5: a
       newer profile, from 0.05 NM on, misses the peak; the warning held or
       followed by it painted no red) */
    t_two_profiles(&g, 0.05, 2, 2);
    g.floor_c[8] = 4000.0f;
    g.floor_w[8] = 4500.0f;
    check(g.count == 2 && near(g.kept[1].hi[8], 1500.0f * NDT_M_TO_FT, 0.5)
              && near(g.done.hi[8], 1000.0f * NDT_M_TO_FT, 0.5) && near(g.done.hi[7], 1000.0f * NDT_M_TO_FT, 0.5),
          "profile 1 has the peak in bin 8; profile 2, 0.05 NM on, misses it");
    check(gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 0, "the floors over the newer profile: no red (s516 run 5)");
    gta_name(&g, 1, 1);
    check(gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 2, "over the profile they were set on: red at the peak");
    g.floor_c[8] = 3000.0f;                 /* the caution's on profile 2: its bin 8 above 3,000 ft */
    ndt_course_point(t_lat0, t_lon0, 0.0, 2.15, &la, &lo);
    ndt_course_point(la, lo, 90.0, 0.2, &la, &lo);
    check(gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 2 && gta_threat_at(&g, la, lo, 3281.0f, 0.1) == 1,
          "the caution on one profile, the warning on another: red at the peak, amber beside it");
    gta_in_t in3 = t_in(0.0, 0.0, 300.0);
    for (int k = 3; k <= 2 + GTA_KEEP; k++) {
        ndt_course_point(t_lat0, t_lon0, 0.0, 0.05 * (k - 1), &in3.lat, &in3.lon);
        in3.now = k;
        gta_step(&g, &in3, t_probe);
    }
    check(g.count == 2 + GTA_KEEP && g.kept_n[1] == 9 && gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 2,
          "8 more profiles: profile 1 no longer kept, its copy still painted");
    gta_name(&g, 1, 0);
    gta_name(&g, 1, 1);
    check(g.pin_n[1] == 0 && gta_threat_at(&g, pla, plo, 3281.0f, 0.1) == 1,
          "named again after that: not kept, no warning painted (the caution's still)");
    g.floor_c[8] = g.floor_w[8] = GTA_NONE;

    /* the ND's picture: the hook turns the threat's cells solid */
    ndt_build_lists();
    ndt_threat = gta_ndt_threat;
    t_towers = 0;
    t_tower(0.0, 2.0, 0.0, 1500.0f);
    t_tower_nm = 0.6;
    t_profile(&gta, t_in(0.0, 0.0, 300.0));    /* the hook's */
    for (int k = 0; k < GTA_BINS; k++) {
        gta.floor_c[k] = (k >= 7 && k < 9) ? 4000.0f : GTA_NONE;  /* 1.75 to 2.25 NM */
        gta.floor_w[k] = (k == 8) ? 4500.0f : GTA_NONE;             /* 2.0 to 2.25 NM */
    }
    ndt_side_t *sd = &ndt_side[0];
    ndt_reset(sd, 0);
    float view[6] = {1.0f, (float)t_lat0, (float)t_lon0, 0.0f, 465.0f / 10.0f, 0.0f};   /* expanded, 10 NM */
    ndt_in_t nin;
    memset(&nin, 0, sizeof nin);
    nin.alt_ft = 6000.0f;
    nin.sweep_deg_s = NDT_SWEEP_DEG_S;
    nin.max_cells = 100000;
    for (int k = 0; k < 30 * 6; k++) ndt_update(sd, view, &nin, 1.0f / 30.0f, t_probe);
    int red = 0, amber = 0, other = 0;
    for (int k = 0; k < ndt_list_n[1]; k++) {
        int c = sd->cls[ndt_list[1][k].cell];
        if (c == NDT_C_RED_SOLID) red++;
        else if (c == NDT_C_AMBER_SOLID) amber++;
        else if (c == NDT_C_GREEN_LD || c == NDT_C_GREEN_HD) other++;
    }
    check(red > 0 && amber > 0, "the tower in the ribbon: solid red above the warning floor, solid amber above the caution's (FCOM p.1541)");
    check(red + amber < 40 && other > 0, "only there: the tower's other cells dotted as before");
    check(sd->solid[0] == red && sd->solid[1] == amber, "the solid cells counted (laminar/B747/nd/terr/stats [8] [9])");

    /* the narrow peak in the picture: no cell's centre on it */
    t_towers = 0;
    t_tower_nm = 0.01;
    t_tower(0.0, (8 + 0.25) * GTA_BIN_NM, 0.0, 1500.0f);
    t_profile(&gta, t_in(0.0, 0.0, 300.0));
    for (int k = 0; k < GTA_BINS; k++) {
        gta.floor_c[k] = (k == 8) ? 4000.0f : GTA_NONE;
        gta.floor_w[k] = (k == 8) ? 4500.0f : GTA_NONE;
    }
    ndt_reset(sd, 0);
    for (int k = 0; k < 30 * 6; k++) ndt_update(sd, view, &nin, 1.0f / 30.0f, t_probe);
    int red2 = 0, amber2 = 0, on_peak = 0;
    for (int k = 0; k < ndt_list_n[1]; k++) {
        int cell = ndt_list[1][k].cell, c = sd->cls[cell];
        if (c == NDT_C_RED_SOLID) red2++;
        else if (c == NDT_C_AMBER_SOLID) amber2++;
        if (sd->kind[cell] == NDT_LAND && sd->elev[cell] > 4000.0f) on_peak++;
    }
    check(on_peak == 0, "no cell's centre on the peak (its own probe on the flat)");
    check(red2 >= 1 && red2 <= 4 && amber2 == 0,
          "the cells holding bin 8's highest probe solid red, one to four (the warning's own terrain: FCOM p.1541)");
    check(sd->solid[0] == red2 && sd->solid[1] == 0, "and counted");

    /* the picture with a newer profile made (s516 run 5): the warning on
       the profile it was set on solid red, on the newer none */
    t_two_profiles(&gta, 0.05, 1, 1);
    for (int k = 0; k < GTA_BINS; k++) {
        gta.floor_c[k] = (k == 8) ? 4000.0f : GTA_NONE;
        gta.floor_w[k] = (k == 8) ? 4500.0f : GTA_NONE;
    }
    ndt_reset(sd, 0);
    for (int k = 0; k < 30 * 6; k++) ndt_update(sd, view, &nin, 1.0f / 30.0f, t_probe);
    int red3 = sd->solid[0];
    gta_name(&gta, 0, 2);
    gta_name(&gta, 1, 2);
    ndt_reset(sd, 0);
    for (int k = 0; k < 30 * 6; k++) ndt_update(sd, view, &nin, 1.0f / 30.0f, t_probe);
    check(red3 >= 1 && red3 <= 4 && sd->solid[0] == 0,
          "a newer profile made: solid red on the profile the warning was set on, none on the newer (s516 run 5)");
    ndt_threat = NULL;

    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
