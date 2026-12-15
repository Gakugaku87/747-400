/*
 * The ILS receivers' stations (2026-12-15, the user's "ILS に進む";
 * docs/overhaul/notes/ATA-34.md §26), included by b747_fms_bridge.c: for
 * X-Plane's NAV 1 and NAV 2 (the ILS receivers L and C, and R: notes/
 * ATA-34.md §2.3), the localizer on the receiver's frequency that X-Plane's
 * receiver hears there, its antenna and its front course, for the nav
 * module's ILS coverage (B747.34.ils_rx_model.lua, read by
 * B747.34.xt.ils.lua): XTLua has no calls into the navigation data.
 *
 *   laminar/B747/ils/stn/freq   (float array[2], read only) the frequency
 *       looked up (10 kHz, as sim/cockpit2/radios/actuators/nav1_frequency_hz),
 *       0 before the first look-up
 *   laminar/B747/ils/stn/found  (float array[2]) 1 a localizer on it, 0 none
 *   laminar/B747/ils/stn/lat, laminar/B747/ils/stn/lon (float array[2]) its
 *       antenna, degrees
 *   laminar/B747/ils/stn/crs    (float array[2]) its front course, degrees true
 *
 * The localizers of X-Plane's navigation data (ILS and localizer only) are
 * read once into a table, IS_BUILD_PER_FRAME a frame after the plugin
 * starts. A receiver's station is the nearest on its frequency whose front
 * the airplane is in (within IS_FRONT_DEG of the front course seen from the
 * antenna, IS_FRONT_NM or nearer), else the nearest on it: the two ends of a
 * runway often share a frequency (278 pairs in the 2026-11 data; one
 * transmits at a time), the airplane on the approach being nearer the other
 * end's antenna (estimate of X-Plane's own choice; XPLMFindNavAid gives the
 * nearest only). Looked up when the frequency changes and every
 * IS_REFRESH_S seconds, a receiver a frame. A localizer's heading in X-Plane
 * 12's data is its magnetic course times 360 plus its true course
 * (earth_nav.dat 1200: RJAA 16R's 56669.622 = 157 x 360 + 149.622):
 * is_true_course takes the true course from that or from a plain true
 * heading. Log.txt gets the table's size and time and each receiver's
 * station when it changes (its raw heading with it).
 *
 * The part without XPLM (the course, the geometry, the choice, when to look
 * up, the reads) is tested from the command line by ils_stn_test.c, which
 * defines IS_NO_XPLM.
 */
#include <math.h>
#include <string.h>

#define IS_N 2                          /* NAV 1 and NAV 2 */
#define IS_MAX 16384                    /* the localizers kept (4,421 in the 2026-11 data) */
#define IS_BUILD_PER_FRAME 1000
#define IS_REFRESH_S 2.0f
#define IS_FRONT_DEG 90.0
#define IS_FRONT_NM 40.0
#define IS_NM_PER_RAD 3440.065
#define IS_D2R (3.14159265358979323846 / 180.0)

typedef struct {
    int freq;                           /* 10 kHz */
    float lat, lon;                     /* the antenna, degrees */
    float crs;                          /* the front course, degrees true */
    float hdg;                          /* X-Plane's heading as given (for the log) */
    char id[8];
} is_stn_t;

static is_stn_t is_tab[IS_MAX];
static int is_n = 0;                    /* the localizers in is_tab */
static float is_freq[IS_N], is_found[IS_N], is_lat[IS_N], is_lon[IS_N], is_crs[IS_N];

/* the front course, degrees true in [0, 360), from X-Plane's heading of a
   localizer: magnetic x 360 + true (X-Plane 12's data) or the true course */
static float is_true_course(float heading)
{
    double h = fmod((double)heading, 360.0);
    if (h < 0.0) h += 360.0;
    return (float)h;
}

/* the bearing (degrees true, [0, 360)) and distance (NM) from 1 to 2 */
static void is_brg_dist(double lat1, double lon1, double lat2, double lon2, double *brg, double *nm)
{
    double p1 = lat1 * IS_D2R, p2 = lat2 * IS_D2R, dl = (lon2 - lon1) * IS_D2R;
    double b = atan2(sin(dl) * cos(p2), cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)) / IS_D2R;
    *brg = b < 0.0 ? b + 360.0 : b;
    double sp = sin((p2 - p1) / 2.0), sl = sin(dl / 2.0);
    double a = sp * sp + cos(p1) * cos(p2) * sl * sl;
    *nm = 2.0 * IS_NM_PER_RAD * asin(sqrt(a > 1.0 ? 1.0 : a));
}

/* the airplane's angle off a localizer's front course seen from its antenna,
   degrees in (-180, 180] (plus: left of the course, X-Plane's dots plus),
   and its distance */
static double is_off(double alat, double alon, const is_stn_t *s, double *nm)
{
    double brg;
    is_brg_dist(s->lat, s->lon, alat, alon, &brg, nm);
    double off = fmod(brg - s->crs - 180.0, 360.0);
    if (off <= -180.0) off += 360.0;
    if (off > 180.0) off -= 360.0;
    return off;
}

/* is_tab's index of the station a receiver on `freq` hears at the airplane:
   the nearest whose front it is in, else the nearest; -1 none */
static int is_pick(int freq, double lat, double lon)
{
    int best = -1, front = -1;
    double best_nm = 1e9, front_nm = 1e9;
    for (int k = 0; k < is_n; k++) {
        if (is_tab[k].freq != freq) continue;
        double nm, off = is_off(lat, lon, &is_tab[k], &nm);
        if (nm < best_nm) { best_nm = nm; best = k; }
        if (fabs(off) <= IS_FRONT_DEG && nm <= IS_FRONT_NM && nm < front_nm) { front_nm = nm; front = k; }
    }
    return front >= 0 ? front : best;
}

/* receiver i's outputs from is_tab's station k (-1 none) on `freq` */
static void is_set(int i, int freq, int k)
{
    is_freq[i] = (float)freq;
    is_found[i] = k >= 0 ? 1.0f : 0.0f;
    if (k < 0) return;
    is_lat[i] = is_tab[k].lat;
    is_lon[i] = is_tab[k].lon;
    is_crs[i] = is_tab[k].crs;
}

/* 1 when a receiver's station is to be looked up: its frequency changed, or
   IS_REFRESH_S seconds since its last look-up */
static int is_due(int freq_now, int freq_was, float since_s)
{
    return freq_now != freq_was || since_s >= IS_REFRESH_S;
}

/* a float array's read: the values from `off`, at most `max` (the count when
   `out` is NULL, as X-Plane asks) */
static int is_copy(const float *v, float *out, int off, int max)
{
    if (!out) return IS_N;
    if (off < 0 || off >= IS_N || max <= 0) return 0;
    int n = IS_N - off;
    if (n > max) n = max;
    memcpy(out, v + off, (size_t)n * sizeof(float));
    return n;
}

#ifndef IS_NO_XPLM
static XPLMDataRef is_ref_out[5];
static XPLMDataRef is_ref_nav[IS_N], is_ref_lat = NULL, is_ref_lon = NULL;
static int is_freq_was[IS_N] = {-1, -1}, is_k_was[IS_N] = {-2, -2};
static float is_since[IS_N];
static int is_next = 0;
static int is_built = 0, is_type = 0, is_started = 0, is_steps = 0;
static XPLMNavRef is_ref = XPLM_NAV_NOT_FOUND, is_last = XPLM_NAV_NOT_FOUND;
static double is_build_s = 0.0;

static int is_get_freq(void *r, float *o, int off, int max) { (void)r; return is_copy(is_freq, o, off, max); }
static int is_get_found(void *r, float *o, int off, int max) { (void)r; return is_copy(is_found, o, off, max); }
static int is_get_lat(void *r, float *o, int off, int max) { (void)r; return is_copy(is_lat, o, off, max); }
static int is_get_lon(void *r, float *o, int off, int max) { (void)r; return is_copy(is_lon, o, off, max); }
static int is_get_crs(void *r, float *o, int off, int max) { (void)r; return is_copy(is_crs, o, off, max); }

/* up to `count` more navaids into is_tab (the ILS type, then the localizer
   type: each type's navaids lie from its first to its last); 1 once done */
static int is_build(int count)
{
    static const XPLMNavType types[2] = {xplm_Nav_ILS, xplm_Nav_Localizer};
    while (count-- > 0 && is_type < 2) {
        if (!is_started) {
            is_ref = XPLMFindFirstNavAidOfType(types[is_type]);
            is_last = XPLMFindLastNavAidOfType(types[is_type]);
            is_started = 1;
            if (is_ref == XPLM_NAV_NOT_FOUND) { is_type++; is_started = 0; continue; }
        }
        XPLMNavType type = xplm_Nav_Unknown;
        float lat = 0.0f, lon = 0.0f, hdg = 0.0f;
        int freq = 0;
        char id[32] = "";
        XPLMGetNavAidInfo(is_ref, &type, &lat, &lon, NULL, &freq, &hdg, id, NULL, NULL);
        if ((type == xplm_Nav_ILS || type == xplm_Nav_Localizer) && is_n < IS_MAX) {
            is_stn_t *s = &is_tab[is_n++];
            s->freq = freq;
            s->lat = lat;
            s->lon = lon;
            s->crs = is_true_course(hdg);
            s->hdg = hdg;
            memcpy(s->id, id, sizeof s->id);
            s->id[sizeof s->id - 1] = 0;
        }
        is_steps++;
        if (is_ref == is_last || is_steps > 4 * IS_MAX) { is_type++; is_started = 0; continue; }
        is_ref = XPLMGetNextNavAid(is_ref);
        if (is_ref == XPLM_NAV_NOT_FOUND) { is_type++; is_started = 0; }
    }
    return is_type >= 2;
}

/* every frame: the table until built, then one receiver's frequency, its
   station looked up when due */
static float is_loop(float since_call, float since_loop, int counter, void *ref)
{
    (void)since_loop; (void)counter; (void)ref;
    char msg[256];
    if (!is_built) {
        double t0 = hl_now();
        is_built = is_build(IS_BUILD_PER_FRAME);
        is_build_s += hl_now() - t0;
        hl_work("ils stations", t0, -1);
        if (is_built) {
            snprintf(msg, sizeof msg, "b747_fms_bridge: ils: %d localizers read (%.1f ms)%s\n", is_n,
                is_build_s * 1000.0, is_n >= IS_MAX ? ", the table full" : "");
            XPLMDebugString(msg);
        }
        return -1.0f;
    }
    for (int k = 0; k < IS_N; k++) is_since[k] += since_call;
    int i = is_next;
    is_next = (is_next + 1) % IS_N;
    int f = XPLMGetDatai(is_ref_nav[i]);
    if (!is_due(f, is_freq_was[i], is_since[i])) return -1.0f;
    int k = is_pick(f, XPLMGetDatad(is_ref_lat), XPLMGetDatad(is_ref_lon));
    is_set(i, f, k);
    if (k >= 0 && k != is_k_was[i]) {
        const is_stn_t *s = &is_tab[k];
        snprintf(msg, sizeof msg, "b747_fms_bridge: ils: NAV %d %d.%02d: %s at %.5f %.5f, heading %.3f: "
            "front course %.2f true\n", i + 1, f / 100, f % 100, s->id, s->lat, s->lon, s->hdg, s->crs);
        XPLMDebugString(msg);
    }
    is_k_was[i] = k;
    is_freq_was[i] = f;
    is_since[i] = 0.0f;
    return -1.0f;
}

static XPLMDataRef is_register(const char *name, XPLMGetDatavf_f get)
{
    return XPLMRegisterDataAccessor(name, xplmType_FloatArray, 0,
        NULL, NULL,                 /* int */
        NULL, NULL,                 /* float */
        NULL, NULL,                 /* double */
        NULL, NULL,                 /* int array */
        get, NULL,                  /* float array */
        NULL, NULL,                 /* data */
        NULL, NULL);                /* refcons */
}

static void is_start(void)
{
    is_ref_out[0] = is_register("laminar/B747/ils/stn/freq", is_get_freq);
    is_ref_out[1] = is_register("laminar/B747/ils/stn/found", is_get_found);
    is_ref_out[2] = is_register("laminar/B747/ils/stn/lat", is_get_lat);
    is_ref_out[3] = is_register("laminar/B747/ils/stn/lon", is_get_lon);
    is_ref_out[4] = is_register("laminar/B747/ils/stn/crs", is_get_crs);
    is_ref_nav[0] = XPLMFindDataRef("sim/cockpit2/radios/actuators/nav1_frequency_hz");
    is_ref_nav[1] = XPLMFindDataRef("sim/cockpit2/radios/actuators/nav2_frequency_hz");
    is_ref_lat = XPLMFindDataRef("sim/flightmodel/position/latitude");
    is_ref_lon = XPLMFindDataRef("sim/flightmodel/position/longitude");
    if (is_ref_nav[0] && is_ref_nav[1] && is_ref_lat && is_ref_lon)
        XPLMRegisterFlightLoopCallback(is_loop, 1.0f, NULL);
    else
        XPLMDebugString("b747_fms_bridge: ils: X-Plane's NAV frequency or position not found\n");
}

static void is_stop(void)
{
    XPLMUnregisterFlightLoopCallback(is_loop, NULL);
    for (int k = 0; k < 5; k++) {
        if (is_ref_out[k]) XPLMUnregisterDataAccessor(is_ref_out[k]);
        is_ref_out[k] = NULL;
    }
}
#endif
