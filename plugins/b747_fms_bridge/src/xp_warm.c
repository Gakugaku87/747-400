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
 * Included by b747_fms_bridge.c after the XPLM headers and hitch_log.c;
 * xp_warm_test.c builds it with stubs of the X-Plane calls.
 */

static int xpw_due = 1;   /* the aircraft's plugin just started: due */

/* the plan: the airport twice (from and to: X-Plane's plan wants both), its
   altitude 0 (the plan is cleared at once); its length, 0 if it does not
   fit or the airport has no name */
static int xpw_text(char *out, size_t n, const char *id, float lat, float lon)
{
    if (!id || !id[0]) return 0;
    int k = snprintf(out, n,
        "I\n1100 Version\nCYCLE 0000\nADEP %s\nADES %s\nNUMENR 2\n"
        "1 %s ADEP 0.000000 %.6f %.6f\n1 %s ADES 0.000000 %.6f %.6f\n",
        id, id, id, lat, lon, id, lat, lon);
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
    char text[512];
    int len = xpw_text(text, sizeof text, id, alat, alon);
    if (!len) return;
    double t0 = hl_now();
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
