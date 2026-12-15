/*
 * The ILS receivers' stations (ils_stn.c) from the command line, without
 * X-Plane (tests/static/bridge_ils_stn_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -std=c99 -o ils_stn_test.exe ils_stn_test.c
 *   ils_stn_test.exe
 * prints each check and exits 0 if all pass.
 */
#include <stdio.h>
#define IS_NO_XPLM
#include "ils_stn.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static int near(double a, double b, double tol) { return fabs(a - b) <= tol; }

/* the point `nm` from (lat, lon) on true bearing `brg` (the great circle) */
static void dest(double lat, double lon, double brg, double nm, double *olat, double *olon)
{
    double p1 = lat * IS_D2R, l1 = lon * IS_D2R, b = brg * IS_D2R, d = nm / IS_NM_PER_RAD;
    double p2 = asin(sin(p1) * cos(d) + cos(p1) * sin(d) * cos(b));
    double l2 = l1 + atan2(sin(b) * sin(d) * cos(p1), cos(d) - sin(p1) * sin(p2));
    *olat = p2 / IS_D2R;
    *olon = l2 / IS_D2R;
}

static void add(int freq, double lat, double lon, float crs, const char *id)
{
    is_stn_t *s = &is_tab[is_n++];
    s->freq = freq;
    s->lat = (float)lat;
    s->lon = (float)lon;
    s->crs = crs;
    s->hdg = crs;
    snprintf(s->id, sizeof s->id, "%s", id);
}

int main(void)
{
    char what[160];

    /* the course: RJAA 16R's 56669.622 (157 x 360 + 149.622), 34L's
       121649.622 (337 x 360 + 329.622); a plain true course as it is */
    check(near(is_true_course(56669.622f), 149.622, 0.01), "16R's 56669.622: front course 149.62 true");
    check(near(is_true_course(121649.622f), 329.622, 0.01), "34L's 121649.622: front course 329.62 true");
    check(near(is_true_course(149.6f), 149.6, 1e-4), "a plain 149.6: as it is");
    check(near(is_true_course(-10.0f), 350.0, 1e-4), "-10: 350");
    check(near(is_true_course(360.0f), 0.0, 1e-4), "360: 0");

    /* the geometry from RJAA 16R's antenna (35.739652778 140.393380556,
       149.622 true): the airplane on the extended centre line 15 NM out,
       then 20 degrees east of it (the left of the course: X-Plane's dots
       plus, as the 2026-11-25 run east of it), 20 degrees west */
    is_stn_t r16 = {11150, 35.739652778f, 140.393380556f, 149.622f, 56669.622f, "IKF"};
    double lat, lon, nm, off;
    dest(r16.lat, r16.lon, 329.622, 15.0, &lat, &lon);
    off = is_off(lat, lon, &r16, &nm);
    snprintf(what, sizeof what, "on the centre line 15 NM out: off %.3f, %.3f NM", off, nm);
    check(near(off, 0.0, 0.01) && near(nm, 15.0, 0.01), what);
    dest(r16.lat, r16.lon, 349.622, 15.0, &lat, &lon);
    off = is_off(lat, lon, &r16, &nm);
    snprintf(what, sizeof what, "20 degrees east of it: off %.3f (plus)", off);
    check(near(off, 20.0, 0.01), what);
    dest(r16.lat, r16.lon, 309.622, 15.0, &lat, &lon);
    off = is_off(lat, lon, &r16, &nm);
    snprintf(what, sizeof what, "20 degrees west of it: off %.3f (minus)", off);
    check(near(off, -20.0, 0.01), what);
    dest(r16.lat, r16.lon, 149.622, 3.0, &lat, &lon);
    off = is_off(lat, lon, &r16, &nm);
    snprintf(what, sizeof what, "behind the antenna: off %.3f", off);
    check(near(fabs(off), 180.0, 0.01), what);

    /* the choice: a runway's two ends on one frequency (KORD 27R and 9L's
       111.75 as an example: 27R's antenna at the west end, 9L's at the
       east), one far away on it, one on another */
    is_n = 0;
    add(11175, 41.98, -87.93, 270.0f, "I27R");
    add(11175, 41.98, -87.88, 90.0f, "I09L");
    add(11175, 50.0, 8.0, 0.0f, "IFAR");
    add(11090, 41.98, -87.90, 90.0f, "IOTH");
    dest(41.98, -87.88, 90.0, 10.0, &lat, &lon);
    snprintf(what, sizeof what, "10 NM east, on 27R's approach: 27R's (nearer 9L's, behind it): %d", is_pick(11175, lat, lon));
    check(is_pick(11175, lat, lon) == 0, what);
    dest(41.98, -87.93, 270.0, 10.0, &lat, &lon);
    check(is_pick(11175, lat, lon) == 1, "10 NM west, on 9L's approach: 9L's");
    dest(50.0, 8.0, 0.0, 6.0, &lat, &lon);
    check(is_pick(11175, lat, lon) == 2, "behind the far one, none in front within 40 NM: the nearest");
    check(is_pick(11090, 41.9, -87.9) == 3, "another frequency: its own");
    check(is_pick(11000, 41.9, -87.9) == -1, "a frequency with none: -1");

    /* the outputs */
    is_set(0, 11175, 1);
    check(is_freq[0] == 11175.0f && is_found[0] == 1.0f && is_crs[0] == 90.0f && near(is_lon[0], -87.88, 1e-4),
        "NAV 1's outputs from 9L's");
    is_set(1, 11000, -1);
    check(is_freq[1] == 11000.0f && is_found[1] == 0.0f, "NAV 2 on a frequency with none: found 0");

    /* when to look up */
    check(is_due(11150, 11190, 0.0f) == 1, "a new frequency: at once");
    check(is_due(11150, 11150, 1.9f) == 0, "the same frequency within 2 s: not yet");
    check(is_due(11150, 11150, 2.0f) == 1, "the same frequency after 2 s: again");

    /* the reads */
    float out[4];
    check(is_copy(is_freq, NULL, 0, 0) == IS_N, "the count when asked with no buffer");
    check(is_copy(is_freq, out, 0, 4) == 2 && out[0] == 11175.0f && out[1] == 11000.0f, "both from 0");
    check(is_copy(is_freq, out, 1, 4) == 1 && out[0] == 11000.0f, "NAV 2's from 1");
    check(is_copy(is_freq, out, 2, 4) == 0 && is_copy(is_freq, out, -1, 4) == 0 && is_copy(is_freq, out, 0, 0) == 0,
        "none past the end, before the start or of none");

    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
