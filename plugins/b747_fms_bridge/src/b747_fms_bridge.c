/*
 * B747 FMS bridge (6-1/6-2 step 5e; docs/overhaul/notes/ATA-34-61-FMC.md §23):
 * the FMC's flight plan, current and displayed waypoints to X-Plane's FMS
 * from X-Plane's own thread.
 *
 * The FMC (XTLua) wrote xtlua/loadtoFMS and xtlua/currentFMSID, which XTLua
 * applies at once on its own thread with no lock against X-Plane's (XTLua's
 * xpmtdatarefs.cpp: the FMS cleared and loaded, the FMS JSON parsed); X-Plane
 * crashed three times on 2026-10-26 right after them. XTLua writes ordinary
 * datarefs from X-Plane's thread (its update), so the FMC writes these
 * instead, and this plugin calls the FMS from its flight loop:
 *
 *   laminar/B747/fms/xp/plan       (data) an X-Plane flight plan (.fms, v1100),
 *                                   loaded into the pilot's FMS once written;
 *                                   a first line "CURRENT n" (ours, left out
 *                                   of the load) sets the current entry after
 *                                   the load (X-Plane starts a plan at its
 *                                   first entry)
 *   laminar/B747/fms/xp/current    (int)  the entry the FMS flies to, from 1
 *   laminar/B747/fms/xp/displayed  (int)  the entry the FMS shows, from 1
 *                                   (the ND's PLAN centre until 6-1/6-2 step
 *                                   6d2: X-Plane keeps it at or after the
 *                                   current one, the plan's last row now)
 *   laminar/B747/fms/xp/loads      (int)  plans loaded (read only)
 *   laminar/B747/fms/xp/bridge     (int)  1: this plugin is here (read only)
 *
 * (6-1/6-2 step 12h; notes/ATA-34-61-FMC.md §122) the sim's airline
 * operations' files: the newest .fms and .xml (SimBrief's X-Plane flight
 * plan and its OFP in XML) in the aircraft folder's simbrief folder, looked
 * for every 2 s (XTLua cannot list a folder; on a thread of its own since
 * 2026-12-19: company_scan.c); their names written into the
 * folder's _newest.txt ("FMS <name>", "OFP <name>") when they change, which
 * the FMC reads (XTLua's copy of another plugin's text dataref can stay
 * old: s201, 2026-11-01), and here too:
 *
 *   laminar/B747/fms/company/folder    (data) the folder's path, relative to
 *                                       X-Plane's folder when in it (XTLua
 *                                       opens files from there), with its
 *                                       terminating 0 (read only)
 *   laminar/B747/fms/company/fms_file  (data) the newest .fms's path, ""
 *                                       if none (read only)
 *   laminar/B747/fms/company/ofp_file  (data) the newest .xml's (read only)
 *
 * The sim's options (2026-11-01 the user; notes/ATA-34-61-FMC.md §126):
 * the sim's conveniences, not the airplane's, in X-Plane's Plugins >
 * 747-400 menu (XTLua has no menus), kept in X-Plane's Output/preferences/
 * B747-400_options.prf; the FMC (XTLua) does them:
 *
 *   laminar/B747/options/auto_step_climb  (int) 1: the automatic step climb
 *                                          at the CRZ page's step point
 *   laminar/B747/options/pause_at_td      (int) 1: the pause two minutes
 *                                          before the T/D
 *   laminar/B747/options/cdu_sim_values   (int) 1 (on until set off,
 *                                          2026-11-05 the user): PERF INIT's
 *                                          GR WT and ZFW and TAKEOFF's CG
 *                                          from the sim when their key is
 *                                          pushed with an empty scratchpad
 *   laminar/B747/options/auto_fuel_mgmt   (int) 1 (2026-11-09 the user): the
 *                                          Climb and Cruise Procedure's fuel
 *                                          switches set at the fuel messages
 *                                          (the fuel module, XTLua:
 *                                          B747.28.fuel_auto_model.lua; the
 *                                          CDU's SIM CONFIG FUEL MGMT too)
 *
 * Plugins > 747-400 > Weight and balance... shows the sim's weights and
 * CGs (wb_window.c).
 *
 * the menu's and the commands' choices kept (laminar/B747/options/
 * <name>_toggle), a dataref's write (a test's) not: the file gets only the
 * kept values, so an option a test turned off by its dataref stays as it
 * was in the file when another is chosen or the Pilot ID set (options.c,
 * 2026-11-09).
 *
 * SimBrief's latest OFP by the Pilot ID (2026-11-02 the user; notes/
 * ATA-34-61-FMC.md §131): when the FMC writes a new request number, the OFP
 * (SimBrief's https://www.simbrief.com/api/xml.fetcher.php?userid=N) and its
 * X-Plane 11/12 flight plan (the OFP's fms_downloads: directory and xpe
 * link) are downloaded on a thread of their own (WinHTTP) into the simbrief
 * folder as <origin><destination>.fms and .xml, the plan first; the folder
 * looked at again at once, then the request done:
 *
 *   laminar/B747/options/simbrief_id          (int) the Pilot ID, 0 none;
 *                                              kept in the options' file
 *                                              (the CDU's SIM CONFIG)
 *   laminar/B747/fms/company/simbrief_fetch   (int) the FMC's request
 *                                              number: a new one fetches
 *   laminar/B747/fms/company/simbrief_done    (int) the request finished
 *                                              (read only)
 *   laminar/B747/fms/company/simbrief_status  (int) 1 fetching, 2 done, 3 no
 *                                              Pilot ID, 4 no answer, 5
 *                                              SimBrief's refusal (no OFP),
 *                                              6 the OFP without an X-Plane
 *                                              plan, 7 not saved (read only)
 *
 * The ND's route line (6-1/6-2 step 6d2; notes/ATA-34-61-FMC.md §132): the
 * FMC's path drawn on each ND in the panel's gauges phase (nd_line.c).
 *
 * The failure window (2026-11-04 the user; docs/overhaul/notes/FAILURES.md):
 * Plugins > 747-400 > Failures..., the airplane's failures by ATA chapter
 * from the list failures.txt (failures_window.c).
 *
 * The takeoff and landing performance window (2026-11-25 the user; docs/
 * overhaul/notes/ATA-34-61-FMC.md §191): Plugins > 747-400 > Takeoff and
 * landing performance..., the EFB's PERFORMANCE pages worked out by the FMC
 * (XTLua: B747.68.efb_glue.lua) (perf_window.c).
 *
 * The FMC's magnetic variation model (2026-12-15; docs/overhaul/notes/
 * ATA-34-61-FMC.md §201): X-Plane's variation on a 2-degree grid of the
 * whole earth, laminar/B747/fms/magvar/grid and ready, for the FMS module's
 * variation at any point (XTLua: B747.68.magvar_glue.lua) (magvar.c).
 *
 * The ILS receivers' stations (2026-12-15; docs/overhaul/notes/ATA-34.md
 * §26): the localizer each X-Plane NAV receiver hears, its antenna and front
 * course, laminar/B747/ils/stn/..., for the nav module's ILS coverage (XTLua:
 * B747.34.xt.ils.lua) (ils_stn.c).
 *
 * The GPWS's look-ahead terrain (2026-12-15; docs/overhaul/notes/ATA-34.md
 * §31): X-Plane's terrain along the projected track, laminar/B747/gpws/ta/
 * profile, for the GPWS's look-ahead alerts (XTLua: B747.34.xt.gpws.lua),
 * and the terrain causing an alert painted on the NDs (gpws_ta.c).
 *
 * Built with docs/overhaul/tools/build_fms_bridge.sh (MinGW-w64, the X-Plane
 * SDK 4.3.0) into ../64/win.xpl. Windows only (2026-11-01 the user).
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#include "XPLMDefs.h"
#include "XPLMDataAccess.h"
#include "XPLMMenus.h"
#include "XPLMNavigation.h"
#include "XPLMPlanes.h"
#include "XPLMPlugin.h"
#include "XPLMProcessing.h"
#include "XPLMUtilities.h"

#define PLAN_MAX 65536
#define PATH_LEN 1024

static char plan[PLAN_MAX];
static int plan_len = 0;
static int plan_new = 0;
static int plan_current = 0;
static int current = 0;
static int current_new = 0;
static int displayed = 0;
static int displayed_new = 0;
static int loads = 0;
static char folder[PATH_LEN / 2];
static char fms_file[PATH_LEN];
static char ofp_file[PATH_LEN];
static char sb_abs[PATH_LEN / 2];     /* the simbrief folder, absolute */

/* the hitch log: Output/B747_hitches.txt (hitch_log.c) */
#include "hitch_log.c"

#define NREFS 12
static XPLMDataRef refs[NREFS];

/* the plan as last written */
static int plan_get(void *ref, void *out, int offset, int max)
{
    (void)ref;
    if (!out) return plan_len;
    if (offset < 0 || offset >= plan_len || max <= 0) return 0;
    int n = plan_len - offset;
    if (n > max) n = max;
    memcpy(out, plan + offset, (size_t)n);
    return n;
}

/* XTLua writes the whole text from 0; a later part (offset) is ignored */
static void plan_set(void *ref, void *in, int offset, int len)
{
    (void)ref;
    if (!in || offset != 0 || len < 0 || len >= PLAN_MAX) return;
    memcpy(plan, in, (size_t)len);
    plan[len] = 0;
    plan_len = len;
    plan_new = 1;
}

static int current_get(void *ref) { (void)ref; return XPLMGetDestinationFMSEntry() + 1; }
static void current_set(void *ref, int v) { (void)ref; current = v; current_new = 1; }
static int displayed_get(void *ref) { (void)ref; return XPLMGetDisplayedFMSEntry() + 1; }
static void displayed_set(void *ref, int v) { (void)ref; displayed = v; displayed_new = 1; }
static int loads_get(void *ref) { (void)ref; return loads; }
static int bridge_get(void *ref) { (void)ref; return 1; }

/* a text as a data dataref, its terminating 0 with it (XTLua's strings) */
static int text_get(const char *s, void *out, int offset, int max)
{
    int len = (int)strlen(s) + 1;
    if (!out) return len;
    if (offset < 0 || offset >= len || max <= 0) return 0;
    int n = len - offset;
    if (n > max) n = max;
    memcpy(out, s + offset, (size_t)n);
    return n;
}
static int folder_get(void *ref, void *out, int offset, int max) { (void)ref; return text_get(folder, out, offset, max); }
static int fms_file_get(void *ref, void *out, int offset, int max) { (void)ref; return text_get(fms_file, out, offset, max); }
static int ofp_file_get(void *ref, void *out, int offset, int max) { (void)ref; return text_get(ofp_file, out, offset, max); }

/* the folder's look: its newest .fms and .xml and _newest.txt, on a thread
   of its own (company_scan.c, 2026-12-19) */
#include "company_scan.c"
#include "xp_warm.c"
/* a plan's airports' procedure files read ahead on a thread of its own
   (xp_prefetch.c, 2026-12-19, notes/ATA-34-61-FMC.md §225) */
#include "xp_prefetch.c"
static HANDLE sb_thread = NULL;

/* the user's aircraft's folder's simbrief folder, then its newest files
   (looked for on the look's thread: the names taken by the frame loop,
   company_poll); the paths given relative to X-Plane's folder when in it
   (XTLua opens files from there: its scripts' "Custom Data/...",
   "Output/...") */
static float scan(float since_call, float since_loop, int counter, void *ref)
{
    (void)since_call; (void)since_loop; (void)counter; (void)ref;
    char name[512], path[PATH_LEN], root[PATH_LEN / 2], abs[PATH_LEN / 2];
    name[0] = 0;
    path[0] = 0;
    root[0] = 0;
    abs[0] = 0;
    XPLMGetNthAircraftModel(0, name, path);
    XPLMGetSystemPath(root);
    char *sep = strrchr(path, '\\');
    char *sep2 = strrchr(path, '/');
    if (sep2 > sep) sep = sep2;
    if (sep) {
        sep[1] = 0;
        snprintf(abs, sizeof abs, "%ssimbrief\\", path);
    }
    size_t n = strlen(root);
    if (n > 0 && _strnicmp(abs, root, n) == 0) {
        snprintf(folder, sizeof folder, "%s", abs + n);
    } else {
        snprintf(folder, sizeof folder, "%s", abs);
    }
    snprintf(sb_abs, sizeof sb_abs, "%s", abs);
    if (!abs[0]) {
        fms_file[0] = 0;
        ofp_file[0] = 0;
    } else {
        cs_start(abs, folder, sb_thread != NULL);
    }
    return 2.0f;
}

/* each frame: an ended look's names for the datarefs */
static void company_poll(void)
{
    cs_take(fms_file, ofp_file);
}

/* SimBrief's latest OFP by the Pilot ID (simbrief_fetch.c, no X-Plane
   calls): the request, the thread's job */
#include "simbrief_fetch.c"
#include "nd_line.c"
static int sb_id = 0, sb_req = 0, sb_taken = 0, sb_done = 0, sb_status = SBF_NONE;
static struct {
    int id;
    char folder[PATH_LEN / 2];
    char pub[PATH_LEN / 2];
    char fms[PATH_LEN];
    char ofp[PATH_LEN];
} sb_job;

/* the thread: the folder made, the fetch, then the folder looked at (the
   FMC reads _newest.txt once the request is done; 2026-12-19: before, the
   frame loop looked and made the folder), its result the exit code */
static DWORD WINAPI sb_fetch(LPVOID arg)
{
    (void)arg;
    CreateDirectoryA(sb_job.folder, NULL);
    DWORD code = (DWORD)sb_fetch_ofp(sb_job.id, sb_job.folder);
    look(sb_job.folder, sb_job.pub, sb_job.fms, sb_job.ofp);
    return code;
}

/* every frame: a new request starts the thread (once no look runs: one
   _newest.txt, written in order); a finished thread's files taken, then
   the request done */
static void sb_poll(void)
{
    if (sb_thread) {
        if (WaitForSingleObject(sb_thread, 0) != WAIT_OBJECT_0) return;
        DWORD code = SBF_NO_ANSWER;
        GetExitCodeThread(sb_thread, &code);
        CloseHandle(sb_thread);
        sb_thread = NULL;
        snprintf(fms_file, sizeof fms_file, "%s", sb_job.fms);
        snprintf(ofp_file, sizeof ofp_file, "%s", sb_job.ofp);
        sb_status = (int)code;
        sb_done = sb_taken;
        return;
    }
    if (sb_req == sb_taken || cs_running()) return;
    sb_taken = sb_req;
    if (sb_id <= 0 || !sb_abs[0]) {
        sb_status = sb_id <= 0 ? SBF_NO_ID : SBF_NOT_SAVED;
        sb_done = sb_taken;
        return;
    }
    sb_job.id = sb_id;
    snprintf(sb_job.folder, sizeof sb_job.folder, "%s", sb_abs);
    snprintf(sb_job.pub, sizeof sb_job.pub, "%s", folder);
    sb_job.fms[0] = 0;
    sb_job.ofp[0] = 0;
    sb_status = SBF_FETCHING;
    sb_thread = CreateThread(NULL, 0, sb_fetch, NULL, 0, NULL);
    if (!sb_thread) {
        sb_status = SBF_NO_ANSWER;
        sb_done = sb_taken;
    }
}

static int sb_id_get(void *ref) { (void)ref; return sb_id; }
static int sb_req_get(void *ref) { (void)ref; return sb_req; }
static void sb_req_set(void *ref, int v) { (void)ref; sb_req = v; }
static int sb_done_get(void *ref) { (void)ref; return sb_done; }
static int sb_status_get(void *ref) { (void)ref; return sb_status; }

/* an entry from 1 to the FMS's, when it has it */
static void set_entry(void (*set)(int), int n)
{
    if (n >= 1 && n <= XPLMCountFMSEntries()) set(n - 1);
}

static void fw_poll(void);   /* the failure window's armed failures (failures_window.c) */

static float loop(float since_call, float since_loop, int counter, void *ref)
{
    (void)since_call; (void)since_loop; (void)counter; (void)ref;
    hl_frame();
    if (xpw_due) xpw_run(plan_new);
    /* (2026-12-19, notes/ATA-34-61-FMC.md §225) a plan naming an airport
       not read ahead yet this session waits for its procedure files' read
       (0.8 s at most; X-Plane's warm-up waits with it) */
    if (plan_new && xpf_ready(plan, (unsigned int)plan_len)) {
        double hl_t0 = hl_now();
        plan_new = 0;
        const char *text = plan;
        unsigned int len = (unsigned int)plan_len;
        plan_current = 0;
        if (strncmp(plan, "CURRENT ", 8) == 0) {
            plan_current = atoi(plan + 8);
            const char *nl = strchr(plan, '\n');
            if (nl) {
                text = nl + 1;
                len = (unsigned int)(plan_len - (int)(text - plan));
            }
        }
        /* (2026-12-19, notes/ATA-34-61-FMC.md §220) X-Plane's load
           replaces the plan there (X-Plane 12: a plan of 3 loaded over 28
           entries left 3): no clearing first (before, every entry one by
           one: 28 in 0.02 s, more with more); timed in its parts for the
           hitch log (hl_plan) */
        int before = XPLMCountFMSEntries();
        XPLMLoadFMSFlightPlan(0, text, len);
        double hl_t1 = hl_now();
        loads++;
        set_entry(XPLMSetDestinationFMSEntry, plan_current);
        hl_plan(hl_t0, hl_t1, hl_now(), before, XPLMCountFMSEntries());
    }
    /* a plan waiting for its airports' files (§225): the current and
       displayed entries written since set after its load, in their order */
    if (current_new && !plan_new) {
        current_new = 0;
        set_entry(XPLMSetDestinationFMSEntry, current);
    }
    if (displayed_new && !plan_new) {
        displayed_new = 0;
        set_entry(XPLMSetDisplayedFMSEntry, displayed);
    }
    company_poll();
    sb_poll();
    fw_poll();
    return -1.0f;
}

/* the sim's options (their names in the file, the values in use and kept:
   options.c); the menu's items */
#include "options.c"
static const char *opt_label[NOPTS] = {"Auto step climb", "Pause 2 min before T/D",
    "CDU: GR WT, ZFW and CG from the sim", "Auto fuel management"};
static const char *opt_desc[NOPTS] = {"Toggle the automatic step climb",
    "Toggle the pause two minutes before the top of descent",
    "Toggle the CDU's GR WT, ZFW and takeoff CG entered from the sim with an empty scratchpad",
    "Toggle the automatic fuel management (the climb and cruise fuel switches at the fuel messages)"};
static XPLMDataRef opt_ref[NOPTS];
static XPLMCommandRef opt_cmd[NOPTS];
static XPLMMenuID menu = NULL;
static int menu_item = -1;

/* Output/preferences/B747-400_options.prf, by X-Plane's preferences file */
static void opts_path(char *out, size_t n)
{
    char prefs[PATH_LEN];
    prefs[0] = 0;
    XPLMGetPrefsPath(prefs);
    char *a = strrchr(prefs, '\\'), *b = strrchr(prefs, '/');
    if (b > a) a = b;
    if (a) a[1] = 0; else prefs[0] = 0;
    snprintf(out, n, "%sB747-400_options.prf", prefs);
}

static void opts_load(void)
{
    char p[PATH_LEN];
    opts_path(p, sizeof p);
    opts_read(p, &sb_id);
}

/* the kept values (not a test's, written to the datarefs) and the Pilot ID */
static void opts_save(void)
{
    char p[PATH_LEN];
    opts_path(p, sizeof p);
    opts_write(p, sb_id);
}

/* the Pilot ID (the CDU's): kept */
static void sb_id_set(void *ref, int v)
{
    (void)ref;
    if (v < 0) v = 0;
    if (v == sb_id) return;
    sb_id = v;
    opts_save();
}

/* an option on or off, the menu's check mark with it, kept (and the file
   written) if `keep` */
static void opt_set(int i, int v, int keep)
{
    if (i < 0 || i >= NOPTS) return;
    opts_change(i, v, keep);
    if (menu) XPLMCheckMenuItem(menu, i, opts[i] ? xplm_Menu_Checked : xplm_Menu_Unchecked);
    if (keep) opts_save();
}

/* the failure window's, the weight and balance window's, the ground
   handling window's and the performance window's menu items
   (failures_window.c, wb_window.c, gh_window.c, perf_window.c) */
#define FWN_MENU_REF 100
#define WBW_MENU_REF 101
#define GHW_MENU_REF 102
#define PWN_MENU_REF 103
static void fw_menu_pick(void);
static void wb_menu_pick(void);
static void gh_menu_pick(void);
static void pw_menu_pick(void);

static void menu_handler(void *menu_ref, void *item_ref)
{
    (void)menu_ref;
    int i = (int)(intptr_t)item_ref;
    if (i >= 0 && i < NOPTS) opt_set(i, !opts[i], 1);
    if (i == FWN_MENU_REF) fw_menu_pick();
    if (i == WBW_MENU_REF) wb_menu_pick();
    if (i == GHW_MENU_REF) gh_menu_pick();
    if (i == PWN_MENU_REF) pw_menu_pick();
}

static int opt_toggle(XPLMCommandRef cmd, XPLMCommandPhase phase, void *ref)
{
    (void)cmd;
    int i = (int)(intptr_t)ref;
    if (phase == xplm_CommandBegin && i >= 0 && i < NOPTS) opt_set(i, !opts[i], 1);
    return 0;
}

static int opt_get(void *ref) { return opts[(int)(intptr_t)ref]; }
static void opt_write(void *ref, int v) { opt_set((int)(intptr_t)ref, v, 0); }

/* an int dataref: its getter and setter (NULL: read only) */
static XPLMDataRef int_ref(const char *name, XPLMGetDatai_f get, XPLMSetDatai_f set)
{
    return XPLMRegisterDataAccessor(name, xplmType_Int, set != NULL,
        get, set,           /* int */
        NULL, NULL,         /* float */
        NULL, NULL,         /* double */
        NULL, NULL,         /* int array */
        NULL, NULL,         /* float array */
        NULL, NULL,         /* data */
        NULL, NULL);        /* refcons */
}

/* a read-only data dataref */
static XPLMDataRef text_ref(const char *name, XPLMGetDatab_f get)
{
    return XPLMRegisterDataAccessor(name, xplmType_Data, 0,
        NULL, NULL,         /* int */
        NULL, NULL,         /* float */
        NULL, NULL,         /* double */
        NULL, NULL,         /* int array */
        NULL, NULL,         /* float array */
        get, NULL,          /* data */
        NULL, NULL);        /* refcons */
}

#include "failures_window.c"
#include "wb_window.c"
#include "gh_window.c"
#include "perf_window.c"
#include "magvar.c"
#include "ils_stn.c"
#include "nd_terr.c"
#include "gpws_ta.c"

PLUGIN_API int XPluginStart(char *name, char *sig, char *desc)
{
    strcpy(name, "B747 FMS bridge");
    strcpy(sig, "sparky744.b747.fmsbridge");
    strcpy(desc, "The B747's FMC flight plan to X-Plane's FMS, the company's files, the sim's options.");
    hl_start();
    refs[0] = XPLMRegisterDataAccessor("laminar/B747/fms/xp/plan", xplmType_Data, 1,
        NULL, NULL,         /* int */
        NULL, NULL,         /* float */
        NULL, NULL,         /* double */
        NULL, NULL,         /* int array */
        NULL, NULL,         /* float array */
        plan_get, plan_set, /* data */
        NULL, NULL);        /* refcons */
    refs[1] = int_ref("laminar/B747/fms/xp/current", current_get, current_set);
    refs[2] = int_ref("laminar/B747/fms/xp/displayed", displayed_get, displayed_set);
    refs[3] = int_ref("laminar/B747/fms/xp/loads", loads_get, NULL);
    refs[4] = int_ref("laminar/B747/fms/xp/bridge", bridge_get, NULL);
    refs[5] = text_ref("laminar/B747/fms/company/folder", folder_get);
    refs[6] = text_ref("laminar/B747/fms/company/fms_file", fms_file_get);
    refs[7] = text_ref("laminar/B747/fms/company/ofp_file", ofp_file_get);
    /* the sim's options: Plugins > 747-400, their datarefs and commands */
    opts_load();
    refs[8] = int_ref("laminar/B747/options/simbrief_id", sb_id_get, sb_id_set);
    refs[9] = int_ref("laminar/B747/fms/company/simbrief_fetch", sb_req_get, sb_req_set);
    refs[10] = int_ref("laminar/B747/fms/company/simbrief_done", sb_done_get, NULL);
    refs[11] = int_ref("laminar/B747/fms/company/simbrief_status", sb_status_get, NULL);
    XPLMRegisterFlightLoopCallback(loop, -1.0f, NULL);
    XPLMRegisterFlightLoopCallback(scan, 1.0f, NULL);
    ndl_start();
    XPLMMenuID plugins = XPLMFindPluginsMenu();
    menu_item = XPLMAppendMenuItem(plugins, "747-400", NULL, 0);
    menu = XPLMCreateMenu("747-400", plugins, menu_item, menu_handler, NULL);
    for (int i = 0; i < NOPTS; i++) {
        char dname[128], cname[128];
        void *ref = (void *)(intptr_t)i;
        XPLMAppendMenuItem(menu, opt_label[i], ref, 0);
        snprintf(dname, sizeof dname, "laminar/B747/options/%s", opt_key[i]);
        opt_ref[i] = XPLMRegisterDataAccessor(dname, xplmType_Int, 1,
            opt_get, opt_write, /* int */
            NULL, NULL,         /* float */
            NULL, NULL,         /* double */
            NULL, NULL,         /* int array */
            NULL, NULL,         /* float array */
            NULL, NULL,         /* data */
            ref, ref);          /* refcons */
        snprintf(cname, sizeof cname, "laminar/B747/options/%s_toggle", opt_key[i]);
        opt_cmd[i] = XPLMCreateCommand(cname, opt_desc[i]);
        XPLMRegisterCommandHandler(opt_cmd[i], opt_toggle, 1, ref);
        opt_set(i, opts[i], 0);
    }
    fw_start(menu);
    wb_start(menu);
    gh_start(menu);
    pw_start(menu);
    mv_start();
    is_start();
    ndt_start();
    gta_start();
    return 1;
}

PLUGIN_API void XPluginStop(void)
{
    XPLMUnregisterFlightLoopCallback(loop, NULL);
    XPLMUnregisterFlightLoopCallback(scan, NULL);
    ndl_stop();
    hl_stop();
    cs_stop();
    xpf_stop();
    /* a fetch under way: told to stop, waited for (its code goes with us) */
    if (sb_thread) {
        InterlockedExchange(&sb_cancel, 1);
        WaitForSingleObject(sb_thread, 60000);
        CloseHandle(sb_thread);
        sb_thread = NULL;
    }
    for (int i = 0; i < NREFS; i++) XPLMUnregisterDataAccessor(refs[i]);
    for (int i = 0; i < NOPTS; i++) {
        XPLMUnregisterCommandHandler(opt_cmd[i], opt_toggle, 1, (void *)(intptr_t)i);
        XPLMUnregisterDataAccessor(opt_ref[i]);
    }
    fw_stop();
    wb_stop();
    gh_stop();
    pw_stop();
    mv_stop();
    is_stop();
    gta_stop();
    ndt_stop();
    if (menu) XPLMDestroyMenu(menu);
    if (menu_item >= 0) XPLMRemoveMenuItem(XPLMFindPluginsMenu(), menu_item);
    menu = NULL;
    menu_item = -1;
}

PLUGIN_API int XPluginEnable(void) { return 1; }

PLUGIN_API void XPluginDisable(void) {}

PLUGIN_API void XPluginReceiveMessage(XPLMPluginID from, int msg, void *param)
{
    (void)from;
    xpw_message(msg, param);   /* the X-Plane FMS warm-up due again (xp_warm.c) */
    fw_message(msg);
    wb_message(msg);
    gh_message(msg);
    pw_message(msg);
}
