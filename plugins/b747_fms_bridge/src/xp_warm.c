/*
 * The X-Plane FMS warm-up (2026-12-19, notes/ATA-34-61-FMC.md §220).
 *
 * X-Plane reads an airport's data the first time a flight plan names it, in
 * XPLMLoadFMSFlightPlan on the frame's thread (the screen stops): an airport
 * pair not read before 0.13 to 0.15 s, the first plan after X-Plane's start
 * 0.50 s, the same airports again 0.002 s (tests/flight/fwl/B747_route.lua's
 * time, 2026-12-19 04:28); in the hitch log the first plan after a restart
 * 0.81 s (s253's FAOR-VHHH, 2026-12-19 01:30), the same plan later in a
 * session under 0.1 s (04:46 to 05:03). So the nearest airport's plan is
 * loaded and cleared once after the aircraft's load and each new flight's,
 * when those frames are long anyway: the departure airport's read then,
 * not at the route's first entry (the destination's still there). A
 * one-time cost at X-Plane's first load was guessed and not confirmed: in
 * X-Plane at 06:15 the warm-up took 0.115 s, and plans of airports not
 * read before 0.16, 0.77 and 1.43 s after it (at 04:28 0.13 to 0.50 s): a
 * wait on the disk, an estimate. Only when X-Plane's plan is empty (a plan
 * there: X-Plane has read before) and no plan of the FMC's waits to be
 * loaded this frame; written to the hitch log whatever its time
 * (hl_once).
 *
 * (2026-12-19, notes/ATA-34-61-FMC.md §223) The plan carries the AIRAC
 * cycle of the navigation data X-Plane has loaded (xpw_cycle): X-Plane 12
 * shows an alert for a plugin's plan of another cycle ("This flight plan was
 * saved with a different AIRAC cycle than currently loaded in X-Plane ...
 * Plugin-generated flight plan"), and the plan's CYCLE 0000 brought one at
 * every warm-up (5 in X-Plane, 2026-12-19 07:36 to 07:47: the start's
 * load, then each scenario's new flight and aircraft reload); no cycle
 * found, no warm-up.
 *
 * Included by b747_fms_bridge.c after the XPLM headers and hitch_log.c;
 * xp_warm_test.c builds it with stubs of the X-Plane calls.
 */

static int xpw_due = 1;   /* the aircraft's plugin just started: due */

/* the AIRAC cycle of the navigation data X-Plane has loaded: "data cycle
   NNNN" in earth_nav.dat's header ("1200 Version - data cycle 2611, build
   ..."), Custom Data's when it has the file, else Resources/default data's
   (as the FMC's navigation database: B747.68.xt.fms.lua's navdb_folder, its
   plans' CYCLE from the same header); 1 and its four digits in `out`, 0
   when the file X-Plane reads has none */
static int xpw_cycle(char out[5])
{
    static const char *const files[2] = {
        "Custom Data\\earth_nav.dat", "Resources\\default data\\earth_nav.dat"};
    char root[1024], path[1200], head[256];
    root[0] = 0;
    XPLMGetSystemPath(root);
    for (int i = 0; i < 2; i++) {
        snprintf(path, sizeof path, "%s%s", root, files[i]);
        FILE *f = fopen(path, "rb");
        if (!f) continue;
        size_t n = fread(head, 1, sizeof head - 1, f);
        fclose(f);
        head[n] = 0;
        const char *p = strstr(head, "data cycle ");
        if (!p) return 0;
        p += 11;
        for (int k = 0; k < 4; k++)
            if (p[k] < '0' || p[k] > '9') return 0;
        if (p[4] >= '0' && p[4] <= '9') return 0;
        memcpy(out, p, 4);
        out[4] = 0;
        return 1;
    }
    return 0;
}

/* the plan: the airport twice (from and to: X-Plane's plan wants both), its
   altitude 0 (the plan is cleared at once), the navigation data's cycle; its
   length, 0 if it does not fit or the airport or the cycle has no name */
static int xpw_text(char *out, size_t n, const char *id, const char *cycle, float lat, float lon)
{
    if (!id || !id[0] || !cycle || !cycle[0]) return 0;
    int k = snprintf(out, n,
        "I\n1100 Version\nCYCLE %s\nADEP %s\nADES %s\nNUMENR 2\n"
        "1 %s ADEP 0.000000 %.6f %.6f\n1 %s ADES 0.000000 %.6f %.6f\n",
        cycle, id, id, id, lat, lon, id, lat, lon);
    return (k > 0 && (size_t)k < n) ? k : 0;
}

/* once due, in the frame's loop before the FMC's plan is loaded;
   `waiting` a plan of the FMC's to load this frame */
static void xpw_run(int waiting)
{
    xpw_due = 0;
    if (waiting || XPLMCountFMSEntries() > 0) return;
    XPLMDataRef rlat = XPLMFindDataRef("sim/flightmodel/position/latitude");
    XPLMDataRef rlon = XPLMFindDataRef("sim/flightmodel/position/longitude");
    if (!rlat || !rlon) return;
    float lat = (float)XPLMGetDatad(rlat), lon = (float)XPLMGetDatad(rlon);
    XPLMNavRef ref = XPLMFindNavAid(NULL, NULL, &lat, &lon, NULL, xplm_Nav_Airport);
    if (ref == XPLM_NAV_NOT_FOUND) return;
    char id[32] = "";
    float alat = 0.0f, alon = 0.0f;
    XPLMGetNavAidInfo(ref, NULL, &alat, &alon, NULL, NULL, NULL, id, NULL, NULL);
    double t0 = hl_now();   /* the cycle's read in the warm-up's time */
    char cycle[5], text[512];
    if (!xpw_cycle(cycle)) return;
    int len = xpw_text(text, sizeof text, id, cycle, alat, alon);
    if (!len) return;
    XPLMLoadFMSFlightPlan(0, text, (unsigned int)len);
    int loaded = XPLMCountFMSEntries();
    for (int i = loaded - 1; i >= 0; i--) XPLMClearFMSEntry(i);
    hl_once("X-Plane FMS warm-up", t0, loaded);
}

/* X-Plane's messages: a new flight (the user's aircraft at a new airport)
   or the user's aircraft's load makes it due again */
static void xpw_message(int msg, void *param)
{
    if (msg == XPLM_MSG_AIRPORT_LOADED || (msg == XPLM_MSG_PLANE_LOADED && (intptr_t)param == 0))
        xpw_due = 1;
}
