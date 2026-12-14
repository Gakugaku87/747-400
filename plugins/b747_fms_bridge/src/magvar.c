/*
 * The FMC's magnetic variation model (2026-12-15, the user's "磁気偏差から
 * 始める"; docs/overhaul/notes/ATA-34-61-FMC.md §201), included by
 * b747_fms_bridge.c: X-Plane's variation (XPLMGetMagneticVariation) on a
 * 2-degree grid of the whole earth, for the FMS module's variation at any
 * point (B747.68.navdb.lua's variation, read by B747.68.magvar_glue.lua).
 *
 * The FMC works out the magnetic variation itself (FMSPG p.28: the
 * navigation function computes it; FCOM p.1242-1243 (11.31.8-9): its MAGVAR
 * covers all but the high latitudes). The sources give no table: X-Plane's
 * model stands for it (estimate), so the FMC agrees with X-Plane's own
 * instruments. Before, the FMC took the nearest VOR's station declination
 * (within about 600 NM, else the airplane's variation): a declination is the
 * one of the VOR's survey and can be degrees off, and the oceans have none.
 *
 *   laminar/B747/fms/magvar/grid   (float array, read only) MV_N values,
 *       degrees east: row r (latitude -90 + 2 r, r 0 to 90) and column c
 *       (longitude -180 + 2 c, c 0 to 179) at r * MV_NLON + c
 *   laminar/B747/fms/magvar/ready  (int, read only) 1 once it is built
 *
 * The SDK does not say XPLMGetMagneticVariation's sign: it is taken from
 * X-Plane's own conversion at the airplane (XPLMDegTrueToDegMagnetic, as
 * perf_window.c's pw_mag_less_true), and the grid waits for a place whose
 * variation tells it (0.5 degrees or more). Built MV_ROWS_PER_FRAME rows a
 * frame (MV_N calls in all), once; Log.txt gets the time it took, the hitch
 * log (hitch_log.c) a frame's part of it when slow.
 *
 * The part without XPLM (the cells, the sign, the building, the reads) is
 * tested from the command line by magvar_test.c, which defines MV_NO_XPLM.
 */
#include <math.h>
#include <string.h>

#define MV_STEP 2
#define MV_NLAT (180 / MV_STEP + 1)     /* 91 rows: 90S to 90N */
#define MV_NLON (360 / MV_STEP)         /* 180 columns: 180W to 178E */
#define MV_N (MV_NLAT * MV_NLON)
#define MV_ROWS_PER_FRAME 4

static float mv_grid[MV_N];             /* degrees east */
static int mv_rows = 0;                 /* the rows built */

static double mv_lat(int row) { return -90.0 + MV_STEP * row; }
static double mv_lon(int col) { return -180.0 + MV_STEP * col; }

/* the sign making X-Plane's raw variation degrees east, from the raw at the
   airplane and X-Plane's magnetic heading of true north there (its
   conversion: 7.8 where the variation is 7.8 degrees west); 0 when either is
   under 0.5 degrees, too near no variation to tell */
static float mv_east_sign(float raw_here, float north_mag)
{
    if (north_mag > 180.0f) north_mag -= 360.0f;
    if (fabsf(north_mag) < 0.5f || fabsf(raw_here) < 0.5f) return 0.0f;
    return fabsf(north_mag + raw_here) < fabsf(north_mag - raw_here) ? 1.0f : -1.0f;
}

typedef float (*mv_raw_fn)(double lat, double lon);

/* up to `rows` more rows of the grid from `raw` as degrees east (`sign`), in
   (-180, 180]; 1 once every row is built */
static int mv_build(mv_raw_fn raw, float sign, int rows)
{
    for (int k = 0; k < rows && mv_rows < MV_NLAT; k++, mv_rows++) {
        double lat = mv_lat(mv_rows);
        for (int c = 0; c < MV_NLON; c++) {
            float v = sign * raw(lat, mv_lon(c));
            while (v > 180.0f) v -= 360.0f;
            while (v <= -180.0f) v += 360.0f;
            mv_grid[mv_rows * MV_NLON + c] = v;
        }
    }
    return mv_rows >= MV_NLAT;
}

/* the float array's read: the values from `off`, at most `max` (the count
   when `out` is NULL, as X-Plane asks) */
static int mv_copy(float *out, int off, int max)
{
    if (!out) return MV_N;
    if (off < 0 || off >= MV_N || max <= 0) return 0;
    int n = MV_N - off;
    if (n > max) n = max;
    memcpy(out, mv_grid + off, (size_t)n * sizeof(float));
    return n;
}

#ifndef MV_NO_XPLM
#include "XPLMScenery.h"

static XPLMDataRef mv_ref_grid = NULL, mv_ref_ready = NULL;
static float mv_sign = 0.0f;            /* the raw times it is east; 0 not known */
static double mv_build_s = 0.0;         /* the building's time (hitch_log.c's clock), seconds */
static int mv_frames = 0;               /* the frames it took */

static int mv_ready_get(void *ref) { (void)ref; return mv_rows >= MV_NLAT; }
static int mv_grid_get(void *ref, float *out, int off, int max) { (void)ref; return mv_copy(out, off, max); }
static float mv_raw(double lat, double lon) { return XPLMGetMagneticVariation(lat, lon); }

/* the sign once it is known (again every 10 s until the airplane is where
   the variation tells it), then the rows a frame until all are built */
static float mv_loop(float since_call, float since_loop, int counter, void *ref)
{
    (void)since_call; (void)since_loop; (void)counter; (void)ref;
    char msg[256];
    if (mv_sign == 0.0f) {
        XPLMDataRef plat = XPLMFindDataRef("sim/flightmodel/position/latitude");
        XPLMDataRef plon = XPLMFindDataRef("sim/flightmodel/position/longitude");
        if (!plat || !plon) return 10.0f;
        double lat = XPLMGetDatad(plat), lon = XPLMGetDatad(plon);
        float raw = XPLMGetMagneticVariation(lat, lon);
        float north = XPLMDegTrueToDegMagnetic(0.0f);
        mv_sign = mv_east_sign(raw, north);
        if (mv_sign == 0.0f) return 10.0f;
        snprintf(msg, sizeof msg, "b747_fms_bridge: magvar: at %.3f %.3f XPLMGetMagneticVariation %.2f, "
            "true north's magnetic heading %.2f: the raw is east %s\n", lat, lon, raw, north,
            mv_sign > 0.0f ? "positive" : "negative");
        XPLMDebugString(msg);
    }
    double t0 = hl_now();
    int done = mv_build(mv_raw, mv_sign, MV_ROWS_PER_FRAME);
    mv_build_s += hl_now() - t0;
    mv_frames++;
    hl_work("magvar grid", t0, -1);
    if (!done) return -1.0f;
    snprintf(msg, sizeof msg, "b747_fms_bridge: magvar: the grid built (%d points, %d degrees; %.1f ms in %d frames)\n",
        MV_N, MV_STEP, mv_build_s * 1000.0, mv_frames);
    XPLMDebugString(msg);
    return 0.0f;
}

static void mv_start(void)
{
    mv_ref_grid = XPLMRegisterDataAccessor("laminar/B747/fms/magvar/grid", xplmType_FloatArray, 0,
        NULL, NULL,                 /* int */
        NULL, NULL,                 /* float */
        NULL, NULL,                 /* double */
        NULL, NULL,                 /* int array */
        mv_grid_get, NULL,          /* float array */
        NULL, NULL,                 /* data */
        NULL, NULL);                /* refcons */
    mv_ref_ready = XPLMRegisterDataAccessor("laminar/B747/fms/magvar/ready", xplmType_Int, 0,
        mv_ready_get, NULL,         /* int */
        NULL, NULL,                 /* float */
        NULL, NULL,                 /* double */
        NULL, NULL,                 /* int array */
        NULL, NULL,                 /* float array */
        NULL, NULL,                 /* data */
        NULL, NULL);                /* refcons */
    XPLMRegisterFlightLoopCallback(mv_loop, 2.0f, NULL);
}

static void mv_stop(void)
{
    XPLMUnregisterFlightLoopCallback(mv_loop, NULL);
    if (mv_ref_grid) XPLMUnregisterDataAccessor(mv_ref_grid);
    if (mv_ref_ready) XPLMUnregisterDataAccessor(mv_ref_ready);
    mv_ref_grid = mv_ref_ready = NULL;
}
#endif
