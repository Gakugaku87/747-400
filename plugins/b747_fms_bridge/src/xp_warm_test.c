/*
 * The X-Plane FMS warm-up (xp_warm.c) from the command line, without X-Plane
 * (tests/static/bridge_xp_warm_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -Werror -std=c99 -o xp_warm_test.exe xp_warm_test.c
 *   xp_warm_test.exe <folder\>
 * prints each check and exits 0 if all pass. X-Plane's calls are stubs: a
 * flight plan's entries are its NUMENR, a clear takes one away; X-Plane's
 * folder (XPLMGetSystemPath) a folder made in <folder\> with the navigation
 * data's headers written there (§223's AIRAC cycle).
 */
#include <windows.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

typedef void *XPLMDataRef;
typedef int XPLMNavRef;
typedef int XPLMNavType;
#define XPLM_NAV_NOT_FOUND (-1)
#define xplm_Nav_Airport 1
#define XPLM_MSG_PLANE_LOADED 102
#define XPLM_MSG_AIRPORT_LOADED 103

static int entries = 0, loads = 0, clears = 0, finds = 0, onces = 0;
static int no_ref = 0, no_airport = 0;
static char airport_id[32] = "RJAA";
static double ac_lat = 35.70, ac_lon = 140.40;
static float find_lat = 0.0f, find_lon = 0.0f;
static char loaded_text[1024] = "";
static char once_what[64] = "";
static int once_count = -9;
static double now_s = 100.0;
static char stub_root[600];   /* X-Plane's folder, ending in a separator */

static void XPLMGetSystemPath(char *p) { strcpy(p, stub_root); }
static int XPLMCountFMSEntries(void) { return entries; }
static void XPLMClearFMSEntry(int i) { (void)i; if (entries > 0) entries--; clears++; }
static void XPLMLoadFMSFlightPlan(int dev, const char *text, unsigned int len)
{
    (void)dev;
    loads++;
    snprintf(loaded_text, sizeof loaded_text, "%.*s", (int)len, text);
    const char *p = strstr(loaded_text, "NUMENR ");
    entries = p ? atoi(p + 7) : 0;
    now_s += 0.5;   /* a first load's time */
}
static XPLMDataRef XPLMFindDataRef(const char *name) { return no_ref ? NULL : (XPLMDataRef)name; }
static double XPLMGetDatad(XPLMDataRef r) { return strstr((const char *)r, "latitude") ? ac_lat : ac_lon; }
static XPLMNavRef XPLMFindNavAid(const char *name, const char *id, float *lat, float *lon, int *freq, XPLMNavType type)
{
    (void)name; (void)id; (void)freq;
    finds++;
    find_lat = lat ? *lat : 0.0f;
    find_lon = lon ? *lon : 0.0f;
    return (no_airport || type != xplm_Nav_Airport) ? XPLM_NAV_NOT_FOUND : 7;
}
static void XPLMGetNavAidInfo(XPLMNavRef ref, XPLMNavType *type, float *lat, float *lon, float *h,
    int *freq, float *hdg, char *id, char *name, char *reg)
{
    (void)ref; (void)type; (void)h; (void)freq; (void)hdg; (void)name; (void)reg;
    if (lat) *lat = 35.764722f;
    if (lon) *lon = 140.386389f;
    if (id) snprintf(id, 32, "%s", airport_id);
}
static double hl_now(void) { return now_s; }
static void hl_once(const char *what, double t0, int count)
{
    onces++;
    snprintf(once_what, sizeof once_what, "%s %.3f", what, hl_now() - t0);
    once_count = count;
}

#include "xp_warm.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

/* a file in X-Plane's folder: its text, or removed (text NULL) */
static void put(const char *rel, const char *text)
{
    char p[800];
    snprintf(p, sizeof p, "%s%s", stub_root, rel);
    remove(p);
    if (!text) return;
    FILE *f = fopen(p, "wb");
    if (!f) return;
    fputs(text, f);
    fclose(f);
}

/* the navigation data's files (earth_nav.dat's first lines, as X-Plane's) */
#define CUSTOM "Custom Data\\earth_nav.dat"
#define DEFAULT "Resources\\default data\\earth_nav.dat"
#define HEAD_2611 "I\r\n1200 Version - data cycle 2611, build 20261102, metadata NavXP1200. Copyright (c) 2026 Navigraph\r\n\r\n 2 "
#define HEAD_2406 "I\n1200 Version - data cycle 2406, build 20251002, metadata NavXP1200. Copyright (c) 2025 Navigraph\n\n 2 "

static void reset(void)
{
    entries = loads = clears = finds = onces = 0;
    no_ref = no_airport = 0;
    snprintf(airport_id, sizeof airport_id, "RJAA");
    loaded_text[0] = 0;
    once_what[0] = 0;
    once_count = -9;
    xpw_due = 1;
}

int main(int argc, char **argv)
{
    if (argc < 2) { printf("usage: xp_warm_test.exe <folder\\>\n"); return 2; }
    char t[512], c[5], d[700];

    /* X-Plane's folder: <folder\>b747_xp_warm\ with Custom Data and
       Resources\default data */
    snprintf(stub_root, sizeof stub_root, "%sb747_xp_warm\\", argv[1]);
    CreateDirectoryA(stub_root, NULL);
    snprintf(d, sizeof d, "%sCustom Data", stub_root);
    CreateDirectoryA(d, NULL);
    snprintf(d, sizeof d, "%sResources", stub_root);
    CreateDirectoryA(d, NULL);
    snprintf(d, sizeof d, "%sResources\\default data", stub_root);
    CreateDirectoryA(d, NULL);

    /* the plan's text */
    int n = xpw_text(t, sizeof t, "RJAA", "2611", 35.764722f, 140.386389f);
    check(n == (int)strlen(t) && n > 0, "the plan's text: its length");
    const char *want = "I\n1100 Version\nCYCLE 2611\nADEP RJAA\nADES RJAA\nNUMENR 2\n1 RJAA ADEP 0.000000 35.76";
    check(strncmp(t, want, strlen(want)) == 0,
        "the plan's text: X-Plane's 1100 plan of the navigation data's cycle, the airport from and to, two rows");
    check(strstr(t, "\n1 RJAA ADES 0.000000 35.76") != NULL && strstr(t, " 140.38") != NULL && t[n - 1] == '\n',
        "the plan's text: the second row the airport again, each row ending in a new line");
    check(xpw_text(t, sizeof t, "", "2611", 1.0f, 2.0f) == 0, "the plan's text: none without the airport's name");
    check(xpw_text(t, sizeof t, "RJAA", "", 1.0f, 2.0f) == 0 && xpw_text(t, sizeof t, "RJAA", NULL, 1.0f, 2.0f) == 0,
        "the plan's text: none without the cycle");
    check(xpw_text(t, 40, "RJAA", "2611", 1.0f, 2.0f) == 0, "the plan's text: none when it does not fit");

    /* the cycle: Custom Data's earth_nav.dat when there, else default
       data's (as the FMC and X-Plane) */
    put(CUSTOM, HEAD_2611);
    put(DEFAULT, HEAD_2406);
    check(xpw_cycle(c) == 1 && strcmp(c, "2611") == 0, "the cycle: Custom Data's (2611), not default data's (2406)");
    put(CUSTOM, NULL);
    check(xpw_cycle(c) == 1 && strcmp(c, "2406") == 0, "the cycle: no Custom Data's file, default data's (2406)");
    put(CUSTOM, "I\n1200 Version - build 20261102, metadata NavXP1200.\n\n");
    check(xpw_cycle(c) == 0, "the cycle: Custom Data's file without one: none (X-Plane reads that file)");
    put(CUSTOM, "I\n1200 Version - data cycle 26, build 20261102\n");
    check(xpw_cycle(c) == 0, "the cycle: two digits: none");
    put(CUSTOM, "I\n1200 Version - data cycle 26110, build 20261102\n");
    check(xpw_cycle(c) == 0, "the cycle: five digits: none");
    put(CUSTOM, NULL);
    put(DEFAULT, NULL);
    check(xpw_cycle(c) == 0, "the cycle: neither file: none");

    /* the warm-up: X-Plane's plan empty, the nearest airport loaded and
       cleared at once, its time in the hitch log */
    put(CUSTOM, HEAD_2611);
    put(DEFAULT, HEAD_2406);
    reset();
    xpw_run(0);
    check(xpw_due == 0, "the warm-up done: no longer due");
    check(finds == 1 && find_lat > 35.69f && find_lat < 35.71f && find_lon > 140.39f && find_lon < 140.41f,
        "the nearest airport to the aircraft's position");
    check(loads == 1 && strstr(loaded_text, "ADEP RJAA\nADES RJAA\n") != NULL, "its plan loaded once into X-Plane's FMS");
    check(strstr(loaded_text, "\nCYCLE 2611\n") != NULL,
        "its plan of the cycle X-Plane has loaded (2611): no alert of another cycle (§223)");
    check(entries == 0 && clears == 2, "and cleared at once: X-Plane's plan empty again (two entries cleared)");
    check(onces == 1 && strcmp(once_what, "X-Plane FMS warm-up 0.500") == 0 && once_count == 2,
        "the hitch log: its name, its time and the entries loaded, written whatever the time");

    /* not again until due */
    loads = finds = onces = 0;
    xpw_message(42, NULL);
    check(xpw_due == 0, "another message: not due");
    xpw_message(XPLM_MSG_PLANE_LOADED, (void *)(intptr_t)1);
    check(xpw_due == 0, "another aircraft's load (an AI's): not due");
    xpw_message(XPLM_MSG_PLANE_LOADED, (void *)(intptr_t)0);
    check(xpw_due == 1, "the user's aircraft's load: due again");
    xpw_due = 0;
    xpw_message(XPLM_MSG_AIRPORT_LOADED, NULL);
    check(xpw_due == 1, "a new flight (the user's aircraft at an airport): due again");

    /* a plan in X-Plane's FMS already: X-Plane has read; nothing touched */
    reset();
    entries = 3;
    xpw_run(0);
    check(xpw_due == 0 && loads == 0 && clears == 0 && entries == 3 && onces == 0,
        "X-Plane's plan not empty: no warm-up, the plan kept, nothing in the hitch log");

    /* the FMC's plan to be loaded this frame: that load reads the airports */
    reset();
    xpw_run(1);
    check(xpw_due == 0 && loads == 0 && finds == 0 && onces == 0, "the FMC's plan waiting: no warm-up");

    /* no airport near, no name, no position */
    reset();
    no_airport = 1;
    xpw_run(0);
    check(xpw_due == 0 && loads == 0 && onces == 0, "no airport found: no warm-up, not due again");
    reset();
    airport_id[0] = 0;
    xpw_run(0);
    check(xpw_due == 0 && loads == 0 && onces == 0, "an airport without a name: no warm-up");
    reset();
    no_ref = 1;
    xpw_run(0);
    check(xpw_due == 0 && loads == 0 && finds == 0 && onces == 0, "no position dataref: no warm-up");

    /* no cycle in the navigation data: no plan (it would bring X-Plane's
       alert of another cycle) */
    reset();
    put(CUSTOM, "I\n1200 Version - build 20261102, metadata NavXP1200.\n\n");
    xpw_run(0);
    check(xpw_due == 0 && finds == 1 && loads == 0 && onces == 0,
        "no cycle in the navigation data: no warm-up, nothing in the hitch log, not due again");

    put(CUSTOM, NULL);
    put(DEFAULT, NULL);
    snprintf(d, sizeof d, "%sResources\\default data", stub_root);
    RemoveDirectoryA(d);
    snprintf(d, sizeof d, "%sResources", stub_root);
    RemoveDirectoryA(d);
    snprintf(d, sizeof d, "%sCustom Data", stub_root);
    RemoveDirectoryA(d);
    RemoveDirectoryA(stub_root);

    printf("%s, %d failed\n", fails ? "FAILED" : "all passed", fails);
    return fails ? 1 : 0;
}
