/*
 * The GPWS's look-ahead terrain (2026-12-15, the user's "PWSから" after the
 * PWS: GAP NAV-62; docs/overhaul/notes/ATA-34.md §31), included by
 * b747_fms_bridge.c after nd_terr.c: X-Plane's terrain along the airplane's
 * projected track for the GPWS's look-ahead alerts (B747.34.gpws_model.lua:
 * FCOM p.1571-1573, 15.20.25-27; the GPWC's world terrain data base is
 * X-Plane's scenery here), and the terrain causing an alert painted on the
 * NDs (FCOM p.1541: solid amber a caution, solid red a warning).
 *
 *   laminar/B747/gpws/ta/profile (float array[GTA_BINS], the GPWS init
 *       script's: B747.34.nav.lua; written here) the highest terrain (feet
 *       MSL) in each bin of GTA_BIN_NM ahead of the airplane, across the
 *       ribbon; GTA_NODATA where every probe missed (no terrain data: FCOM
 *       p.1541's note)
 *   laminar/B747/gpws/ta/geom (float array[8], written here) [0] the
 *       profiles made (+1 each), [1] GTA_BIN_NM, [2] GTA_BINS, [3] [4] the
 *       profile's start (latitude, longitude), [5] its true track, [6] its
 *       turn rate (degrees a second, right +), [7] its ground speed (kt)
 *   laminar/B747/gpws/ta/floor (float array[2 GTA_BINS + 3], the GPWS
 *       module's: B747.34.xt.gpws.lua; read here) each bin's caution floor
 *       [0, N) and warning floor [N, 2N) (feet MSL; GTA_NONE and above: no
 *       alert there), [2N] the alert (0 none: the floors unused, as at the
 *       start before the GPWS writes them; 1 caution, 2 warning), [2N+1]
 *       [2N+2] the numbers (geom[0]) of the profiles the caution's and the
 *       warning's floors were set on (0 none): the ND's terrain above them
 *       in those profiles' ribbons is painted solid amber or red (nd_terr.c's
 *       ndt_threat), a cell holding a bin's highest probe compared at that
 *       height: the alert's own terrain (2026-12-16, s516: the cell's one
 *       probe at its centre below it, and the floors over a newer profile,
 *       its bins in reach elsewhere, left a warning with no red). The last
 *       GTA_KEEP profiles are kept for that, a named one copied while kept
 *
 * The ribbon (Honeywell p.29: "a width starting at 1/4 nm and extending out
 * at +-3 deg laterally, more if turning"): its centre line the airplane's
 * true track, turning at its current rate (estimate: "more if turning" as
 * the turn's arc, at most GTA_TURN_MAX_DEG); probes GTA_STEP_NM apart at
 * most across it, at a quarter and three quarters of each bin along it.
 * A profile from the airplane's position at most every GTA_PERIOD_S, about
 * GTA_PROBES_FRAME probes a frame (X-Plane's probe 3.3 us: §28), in the air
 * only (the GPWS alerts there only). Honeywell: the Mark V and Mark VII
 * EGPWS Pilot's Guide 060-4241-000 Rev H (2011-08), outside _ref. Estimates
 * (no source): the probes' spacing and the period, the turn's arc, a bin
 * with no data only when every probe in it missed, a cell holding a bin's
 * highest probe as one within sqrt(2) half cells of it (the ND's cells are
 * turned with its picture: up to four cells around the probe).
 *
 * The part without XPLM (the ribbon, a profile, the threat at a point) is
 * tested from the command line by gpws_ta_test.c (NDT_NO_XPLM: tests/
 * static/bridge_gpws_ta_test.lua).
 */

#define GTA_BINS 40
#define GTA_BIN_NM 0.25
#define GTA_HALF0_NM 0.125              /* Honeywell p.29: 1/4 nm wide at the airplane */
#define GTA_TAN_SPREAD 0.052407779      /* tan(3 deg): +-3 degrees */
#define GTA_STEP_NM 0.125               /* estimate */
#define GTA_TURN_MAX_DEG 90.0           /* estimate */
#define GTA_TURN_MAX_DEG_S 6.0          /* a turn rate read as at most this */
#define GTA_TURN_TAU_S 1.0              /* the turn rate's smoothing */
#define GTA_MIN_GS_KT 30.0              /* slower: no turn in the ribbon */
#define GTA_PERIOD_S 0.5                /* estimate */
#define GTA_PROBES_FRAME 80
#define GTA_NODATA (-99999.0f)
#define GTA_NONE 1.0e6f
#define GTA_KEEP 8                      /* 4 s of profiles: the GPWS names one a frame or two late */

/* a profile: where it starts and how the airplane goes, each bin's highest
   terrain and where it was probed, centre, track there and half width */
typedef struct {
    double lat, lon, track, turn, gs;
    float hi[GTA_BINS];
    double hlat[GTA_BINS], hlon[GTA_BINS];
    double clat[GTA_BINS], clon[GTA_BINS], chdg[GTA_BINS];
    float half[GTA_BINS];
} gta_profile_t;

typedef struct {
    gta_profile_t work, done;           /* the one being made, the last whole one */
    int bin;                            /* the work's next bin (GTA_BINS: none being made) */
    int have;                           /* done holds a whole profile */
    unsigned count;                     /* the profiles made: done's number */
    double started;                     /* s, the work's start */
    gta_profile_t kept[GTA_KEEP];       /* the last whole ones, number n at n % GTA_KEEP */
    unsigned kept_n[GTA_KEEP];          /* their numbers (0: none) */
    float floor_c[GTA_BINS], floor_w[GTA_BINS];     /* the GPWS's */
    gta_profile_t pin[2];               /* the profiles the caution's [0] and warning's [1] floors name */
    unsigned pin_n[2];                  /* their numbers (0: none) */
} gta_t;
static gta_t gta;

static void gta_reset(gta_t *g)
{
    memset(g, 0, sizeof *g);
    g->bin = GTA_BINS;
    g->started = -1e9;
    for (int k = 0; k < GTA_BINS; k++) g->floor_c[k] = g->floor_w[k] = GTA_NONE;
}

/* the point s NM along a profile's projected track and the track there:
   the turn's arc up to GTA_TURN_MAX_DEG, then straight on */
static void gta_track_point(const gta_profile_t *p, double s, double *la, double *lo, double *hdg)
{
    double rate = p->gs > GTA_MIN_GS_KT ? p->turn * 3600.0 / p->gs : 0.0;  /* degrees a NM */
    double arc = s, phi = rate * s;
    if (fabs(phi) > GTA_TURN_MAX_DEG) {
        arc = GTA_TURN_MAX_DEG / fabs(rate);
        phi = phi > 0.0 ? GTA_TURN_MAX_DEG : -GTA_TURN_MAX_DEG;
    }
    double chord = arc, bearing = p->track;
    if (fabs(phi) > 1e-9) {
        double ph = phi * NDT_D2R;
        chord = 2.0 * (arc / ph) * sin(ph / 2.0);
        bearing = p->track + phi / 2.0;
    }
    double a, b;
    ndt_course_point(p->lat, p->lon, bearing, chord, &a, &b);
    double h = fmod(p->track + phi + 720.0, 360.0);
    if (s > arc) ndt_course_point(a, b, h, s - arc, &a, &b);
    *la = a;
    *lo = b;
    *hdg = h;
}

static double gta_half_nm(double s) { return GTA_HALF0_NM + s * GTA_TAN_SPREAD; }

/* a bin probed: its highest terrain and where, its centre, track and half
   width; the probes made */
static int gta_do_bin(gta_profile_t *p, int k, ndt_probe_f probe)
{
    float hi = -1e30f;
    double hla = 0.0, hlo = 0.0;
    int n_probes = 0, hits = 0;
    for (int j = 0; j < 2; j++) {
        double s = (k + 0.25 + 0.5 * j) * GTA_BIN_NM, la, lo, h;
        gta_track_point(p, s, &la, &lo, &h);
        double w = gta_half_nm(s);
        int n = (int)ceil(w / GTA_STEP_NM);
        for (int i = -n; i <= n; i++) {
            double pla = la, plo = lo;
            if (i) ndt_course_point(la, lo, h + 90.0, w * i / n, &pla, &plo);
            float em = 0.0f;
            int wet = 0;
            n_probes++;
            if (!probe(pla, plo, &em, &wet)) continue;
            hits++;
            float ft = em * NDT_M_TO_FT;
            if (ft > hi) {
                hi = ft;
                hla = pla;
                hlo = plo;
            }
        }
    }
    p->hi[k] = hits ? hi : GTA_NODATA;
    gta_track_point(p, (k + 0.5) * GTA_BIN_NM, &p->clat[k], &p->clon[k], &p->chdg[k]);
    p->hlat[k] = hits ? hla : p->clat[k];
    p->hlon[k] = hits ? hlo : p->clon[k];
    p->half[k] = (float)gta_half_nm((k + 1) * GTA_BIN_NM);
    return n_probes;
}

/* a frame's inputs */
typedef struct {
    double lat, lon, track, turn, gs;   /* the airplane's: degrees, degrees a second, kt */
    int air;                            /* in the air */
    double now;                         /* s */
    int budget;                         /* the probes this frame at most */
} gta_in_t;

/* a frame: a profile started every GTA_PERIOD_S, its bins probed within the
   budget; 1 when a profile was finished */
static int gta_step(gta_t *g, const gta_in_t *in, ndt_probe_f probe)
{
    if (!in->air) {
        g->bin = GTA_BINS;
        g->have = 0;
        return 0;
    }
    if (g->bin >= GTA_BINS && in->now - g->started >= GTA_PERIOD_S) {
        gta_profile_t *p = &g->work;
        p->lat = in->lat;
        p->lon = in->lon;
        p->track = in->track;
        p->turn = fmax(-GTA_TURN_MAX_DEG_S, fmin(GTA_TURN_MAX_DEG_S, in->turn));
        p->gs = in->gs;
        g->bin = 0;
        g->started = in->now;
    }
    int probes = 0;
    while (g->bin < GTA_BINS && probes < in->budget) probes += gta_do_bin(&g->work, g->bin++, probe);
    if (g->bin >= GTA_BINS && probes > 0) {
        g->done = g->work;
        g->have = 1;
        g->count++;
        g->kept[g->count % GTA_KEEP] = g->done;
        g->kept_n[g->count % GTA_KEEP] = g->count;
        return 1;
    }
    return 0;
}

/* the profile the GPWS's caution (which 0) or warning (1) floors name (n,
   0: none) copied while kept: painted on it however many follow */
static void gta_name(gta_t *g, int which, unsigned n)
{
    if (n == g->pin_n[which]) return;
    g->pin_n[which] = 0;
    if (n == 0 || g->kept_n[n % GTA_KEEP] != n) return;
    g->pin[which] = g->kept[n % GTA_KEEP];
    g->pin_n[which] = n;
}

/* a point's offset north and east of another (NM; cl the cosine of the
   latitude) */
static void gta_offset(double lat, double lon, double lat0, double lon0, double cl, double *dn, double *de)
{
    double deg_nm = NDT_EARTH_NM * NDT_D2R, dlo = lon - lon0;
    if (dlo > 180.0) dlo -= 360.0;
    else if (dlo < -180.0) dlo += 360.0;
    *dn = (lat - lat0) * deg_nm;
    *de = dlo * deg_nm * cl;
}

/* a point of the ND's picture in a profile's ribbon above its floors (tol:
   half the point's cell, NM; elev_ft the cell's terrain; cl the cosine of
   the latitude); a cell holding a bin's highest probe compared at its
   height */
static int gta_over(const gta_profile_t *p, const float *fl, double lat, double lon, double cl,
                    float elev_ft, double tol)
{
    double dn, de;
    for (int k = 0; k < GTA_BINS; k++) {
        if (fl[k] >= GTA_NONE) continue;
        float e = elev_ft;
        gta_offset(lat, lon, p->hlat[k], p->hlon[k], cl, &dn, &de);
        if (p->hi[k] > e && dn * dn + de * de <= 2.0 * tol * tol) {
            e = p->hi[k];                   /* the bin's highest probe in the cell: in the ribbon */
        } else {
            gta_offset(lat, lon, p->clat[k], p->clon[k], cl, &dn, &de);
            double h = p->chdg[k] * NDT_D2R;
            double along = dn * cos(h) + de * sin(h), across = de * cos(h) - dn * sin(h);
            if (fabs(along) > GTA_BIN_NM / 2.0 + tol || fabs(across) > p->half[k] + tol) continue;
        }
        if (e > fl[k]) return 1;
    }
    return 0;
}

/* the threat at a point of the ND's picture: 2 above the warning floors in
   their profile's ribbon, 1 above the caution floors in theirs, 0 none */
static int gta_threat_at(const gta_t *g, double lat, double lon, float elev_ft, double tol)
{
    double cl = cos(lat * NDT_D2R);
    if (g->pin_n[1] && gta_over(&g->pin[1], g->floor_w, lat, lon, cl, elev_ft, tol)) return 2;
    if (g->pin_n[0] && gta_over(&g->pin[0], g->floor_c, lat, lon, cl, elev_ft, tol)) return 1;
    return 0;
}

static int gta_ndt_threat(double lat, double lon, float elev_ft, double tol)
{
    return gta_threat_at(&gta, lat, lon, elev_ft, tol);
}

#ifndef NDT_NO_XPLM
static XPLMDataRef gta_lat_ref, gta_lon_ref, gta_track_ref, gta_gs_ref, gta_ground_ref;
static XPLMDataRef gta_profile_ref, gta_geom_ref, gta_floor_ref;   /* the GPWS's, found when there */
static double gta_prev_track = -1.0, gta_turn = 0.0;

static float gta_loop(float since, float since_loop, int counter, void *ref)
{
    (void)since_loop; (void)counter; (void)ref;
    double t0 = hl_now();
    if (!gta_floor_ref) gta_floor_ref = XPLMFindDataRef("laminar/B747/gpws/ta/floor");
    if (!gta_profile_ref) gta_profile_ref = XPLMFindDataRef("laminar/B747/gpws/ta/profile");
    if (!gta_geom_ref) gta_geom_ref = XPLMFindDataRef("laminar/B747/gpws/ta/geom");
    float f[2 * GTA_BINS + 3];
    int n = gta_floor_ref ? XPLMGetDatavf(gta_floor_ref, f, 0, 2 * GTA_BINS + 3) : 0;
    int alert = n > 2 * GTA_BINS + 2 && f[2 * GTA_BINS] > 0.5f;
    for (int k = 0; k < GTA_BINS; k++) {
        gta.floor_c[k] = alert ? f[k] : GTA_NONE;
        gta.floor_w[k] = alert ? f[GTA_BINS + k] : GTA_NONE;
    }
    for (int w = 0; w < 2; w++) {
        float v = alert ? f[2 * GTA_BINS + 1 + w] : 0.0f;
        gta_name(&gta, w, v >= 0.5f ? (unsigned)(v + 0.5f) : 0u);
    }
    gta_in_t in;
    in.lat = XPLMGetDatad(gta_lat_ref);
    in.lon = XPLMGetDatad(gta_lon_ref);
    in.track = XPLMGetDataf(gta_track_ref);
    in.gs = XPLMGetDataf(gta_gs_ref) * 1.943844;
    in.air = XPLMGetDatai(gta_ground_ref) == 0;
    in.now = t0;
    in.budget = GTA_PROBES_FRAME;
    /* the turn rate from the track's change, smoothed */
    if (gta_prev_track >= 0.0 && since > 0.0f && in.gs > GTA_MIN_GS_KT) {
        double d = fmod(in.track - gta_prev_track + 540.0, 360.0) - 180.0;
        double k = fmin(1.0, since / GTA_TURN_TAU_S);
        gta_turn += (d / since - gta_turn) * k;
    } else {
        gta_turn = 0.0;
    }
    gta_prev_track = in.track;
    in.turn = gta_turn;
    if (gta_step(&gta, &in, ndt_xp_probe) && gta_profile_ref && gta_geom_ref) {
        float geom[8];
        geom[0] = (float)gta.count;
        geom[1] = (float)GTA_BIN_NM;
        geom[2] = (float)GTA_BINS;
        geom[3] = (float)gta.done.lat;
        geom[4] = (float)gta.done.lon;
        geom[5] = (float)gta.done.track;
        geom[6] = (float)gta.done.turn;
        geom[7] = (float)gta.done.gs;
        XPLMSetDatavf(gta_profile_ref, gta.done.hi, 0, GTA_BINS);
        XPLMSetDatavf(gta_geom_ref, geom, 0, 8);
    }
    if (in.air) hl_work("gpws look-ahead", t0, -1);
    return -1.0f;
}

static void gta_start(void)
{
    gta_reset(&gta);
    gta_lat_ref = XPLMFindDataRef("sim/flightmodel/position/latitude");
    gta_lon_ref = XPLMFindDataRef("sim/flightmodel/position/longitude");
    gta_track_ref = XPLMFindDataRef("sim/flightmodel/position/hpath");
    gta_gs_ref = XPLMFindDataRef("sim/flightmodel/position/groundspeed");
    gta_ground_ref = XPLMFindDataRef("sim/flightmodel/failures/onground_any");
    if (gta_lat_ref && gta_lon_ref && gta_track_ref && gta_gs_ref && gta_ground_ref && ndt_probe_ref) {
        ndt_threat = gta_ndt_threat;
        XPLMRegisterFlightLoopCallback(gta_loop, -1.0f, NULL);
    } else {
        XPLMDebugString("b747_fms_bridge: gpws look-ahead: X-Plane's position or a probe not found\n");
    }
}

static void gta_stop(void)
{
    XPLMUnregisterFlightLoopCallback(gta_loop, NULL);
    ndt_threat = NULL;
}
#endif
