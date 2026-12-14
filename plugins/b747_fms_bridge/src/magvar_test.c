/*
 * The FMC's magnetic variation grid (magvar.c) from the command line, without
 * X-Plane (tests/static/bridge_magvar_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -std=c99 -o magvar_test.exe magvar_test.c
 *   magvar_test.exe
 * prints each check and exits 0 if all pass.
 */
#include <stdio.h>
#define MV_NO_XPLM
#include "magvar.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static int near(float a, float b, float tol) { return fabsf(a - b) <= tol; }

/* a made-up field, degrees west (as an API giving west positive would) */
static float west_field(double lat, double lon) { return (float)(lat / 10.0 - lon / 20.0); }
/* one jumping across 180 degrees */
static float wrap_field(double lat, double lon) { (void)lat; return lon < 0.0 ? 179.0f : 181.0f; }

int main(void)
{
    /* the sign: RJAA's 7.8 degrees west (X-Plane's magnetic heading of true
       north 7.8): a raw of -7.8 is east positive, +7.8 east negative */
    check(mv_east_sign(-7.8f, 7.8f) == 1.0f, "a raw of -7.8 against true north's 7.8: east positive");
    check(mv_east_sign(7.8f, 7.8f) == -1.0f, "a raw of 7.8 against true north's 7.8: east negative");
    /* 5 degrees east: true north's magnetic heading 355 */
    check(mv_east_sign(5.0f, 355.0f) == 1.0f, "a raw of 5 against 355 (5 east): east positive");
    check(mv_east_sign(-5.0f, 355.0f) == -1.0f, "a raw of -5 against 355: east negative");
    check(mv_east_sign(0.3f, 0.3f) == 0.0f, "0.3 degrees: too near no variation to tell");
    check(mv_east_sign(-7.8f, 0.2f) == 0.0f, "true north's 0.2: not told");

    /* the cells */
    check(MV_NLAT == 91 && MV_NLON == 180 && MV_N == 16380, "91 rows by 180 columns, 16,380 values");
    check(mv_lat(0) == -90.0 && mv_lat(45) == 0.0 && mv_lat(90) == 90.0, "the rows' latitudes: 90S, the equator, 90N");
    check(mv_lon(0) == -180.0 && mv_lon(90) == 0.0 && mv_lon(179) == 178.0, "the columns' longitudes: 180W, 0, 178E");

    /* building: MV_ROWS_PER_FRAME rows at a time, east from a west field */
    int frames = 0, done = 0;
    while (!done && frames < 100) { done = mv_build(west_field, -1.0f, MV_ROWS_PER_FRAME); frames++; }
    check(done && frames == (MV_NLAT + MV_ROWS_PER_FRAME - 1) / MV_ROWS_PER_FRAME, "built in 23 frames of 4 rows");
    /* row 63 is 36N, column 160 is 140E: west 3.6 - 7 = -3.4, east 3.4 */
    check(near(mv_grid[63 * MV_NLON + 160], 3.4f, 1e-4f), "36N 140E: 3.4 east from the field's -3.4 west");
    check(near(mv_grid[0], -(-9.0f + 9.0f), 1e-4f), "90S 180W: 0");
    check(mv_build(west_field, -1.0f, MV_ROWS_PER_FRAME) == 1 && mv_rows == MV_NLAT, "built stays built");

    /* the reads */
    float out[8];
    check(mv_copy(NULL, 0, 0) == MV_N, "the count when asked with no buffer");
    check(mv_copy(out, MV_N - 3, 8) == 3 && near(out[0], mv_grid[MV_N - 3], 0.0f), "the last three from MV_N - 3");
    check(mv_copy(out, MV_N, 8) == 0 && mv_copy(out, -1, 8) == 0 && mv_copy(out, 0, 0) == 0, "none past the end, before the start or of none");
    check(mv_copy(out, 63 * MV_NLON + 160, 1) == 1 && near(out[0], 3.4f, 1e-4f), "one value at its index");

    /* (-180, 180]: a raw of 181 is -179 */
    mv_rows = 0;
    mv_build(wrap_field, 1.0f, MV_NLAT);
    check(near(mv_grid[0], 179.0f, 1e-4f) && near(mv_grid[MV_NLON - 1], -179.0f, 1e-4f), "181 degrees as -179, 179 as it is");

    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
