/*
 * The company folder's look (the aircraft folder's simbrief folder:
 * SimBrief's .fms and .xml; b747_fms_bridge.c's header, notes/
 * ATA-34-61-FMC.md §122), included by b747_fms_bridge.c; no X-Plane calls.
 *
 * (2026-12-19, notes/ATA-34-61-FMC.md §219) on a thread of its own. Before,
 * the frame loop (X-Plane's main thread, the one that draws) listed the
 * folder every 2 s, and with the disk busy (a scenery load, the page file
 * on the same disk) the listing stopped X-Plane's frame 0.5 to 0.75 s
 * (Output/B747_hitches.txt, "the bridge in it: folder scan", 4 times from
 * 2026-12-15 to 12-18). Now the frame loop gives the paths (X-Plane's
 * calls) and starts a thread for the listing and _newest.txt, and takes
 * the names once the thread has ended. A SimBrief fetch's thread looks at
 * its own end (b747_fms_bridge.c: sb_fetch): a look and a fetch are never
 * started while the other runs, so _newest.txt is written in order.
 * company_scan_test.c (tests/static/bridge_company_scan_test.lua) runs it
 * without X-Plane.
 */

/* the folder `abs`'s newest file "*.ext" (into out as `pub` and its name,
   "" if none) */
static void newest(const char *abs, const char *pub, const char *ext, char *out)
{
    char pattern[PATH_LEN];
    WIN32_FIND_DATAA fd;
    FILETIME best = {0, 0};
    out[0] = 0;
    if (!abs[0]) return;
    snprintf(pattern, sizeof pattern, "%s*.%s", abs, ext);
    HANDLE h = FindFirstFileA(pattern, &fd);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) continue;
        if (CompareFileTime(&fd.ftLastWriteTime, &best) > 0) {
            best = fd.ftLastWriteTime;
            snprintf(out, PATH_LEN, "%s%s", pub, fd.cFileName);
        }
    } while (FindNextFileA(h, &fd));
    FindClose(h);
}

/* a path's file name */
static const char *file_name(const char *p)
{
    const char *a = strrchr(p, '\\'), *b = strrchr(p, '/');
    if (b > a) a = b;
    return a ? a + 1 : p;
}

/* the folder's _newest.txt, "FMS <name>" and "OFP <name>" lines, written
   when they change (the FMC reads it: XTLua's copy of a text dataref of
   another plugin's can stay old). Only one thread at a time writes it (a
   look's or a fetch's) */
static char list_written[2 * PATH_LEN + 16];
static void write_list(const char *abs, const char *fms, const char *ofp)
{
    char text[2 * PATH_LEN + 16], p[PATH_LEN];
    if (!abs[0]) return;
    snprintf(text, sizeof text, "FMS %s\nOFP %s\n", fms[0] ? file_name(fms) : "",
        ofp[0] ? file_name(ofp) : "");
    if (strcmp(text, list_written) == 0) return;
    snprintf(p, sizeof p, "%s_newest.txt", abs);
    FILE *f = fopen(p, "wb");
    if (!f) return;
    fputs(text, f);
    fclose(f);
    snprintf(list_written, sizeof list_written, "%s", text);
}

/* the newest .fms and .xml of the folder `abs` (absolute, ending in a
   separator) as `pub` (the path XTLua opens) and their names, and its
   _newest.txt */
static void look(const char *abs, const char *pub, char *fms, char *ofp)
{
    newest(abs, pub, "fms", fms);
    newest(abs, pub, "xml", ofp);
    write_list(abs, fms, ofp);
}

/* the look's thread and its job (the thread reads the paths and writes the
   names; the frame loop reads the names only once the thread has ended) */
static HANDLE cs_thread = NULL;
static struct {
    char abs[PATH_LEN / 2];
    char pub[PATH_LEN / 2];
    char fms[PATH_LEN];
    char ofp[PATH_LEN];
} cs_job;
static volatile LONG cs_delay_ms = 0;   /* the tests' slow disk: a wait before the look */

static DWORD WINAPI cs_run(LPVOID arg)
{
    (void)arg;
    if (cs_delay_ms > 0) Sleep((DWORD)cs_delay_ms);
    look(cs_job.abs, cs_job.pub, cs_job.fms, cs_job.ofp);
    return 0;
}

/* a look of `abs` as `pub` started on its thread: 1, or 0 when one runs
   already, `busy` (a fetch's thread) or no folder */
static int cs_start(const char *abs, const char *pub, int busy)
{
    if (cs_thread || busy || !abs[0]) return 0;
    snprintf(cs_job.abs, sizeof cs_job.abs, "%s", abs);
    snprintf(cs_job.pub, sizeof cs_job.pub, "%s", pub);
    cs_job.fms[0] = 0;
    cs_job.ofp[0] = 0;
    cs_thread = CreateThread(NULL, 0, cs_run, NULL, 0, NULL);
    return cs_thread != NULL;
}

/* 1 while a look's thread has not been taken */
static int cs_running(void)
{
    return cs_thread != NULL;
}

/* an ended look's names into fms and ofp (PATH_LEN each): 1 when taken, 0
   when none has ended */
static int cs_take(char *fms, char *ofp)
{
    if (!cs_thread || WaitForSingleObject(cs_thread, 0) != WAIT_OBJECT_0) return 0;
    CloseHandle(cs_thread);
    cs_thread = NULL;
    snprintf(fms, PATH_LEN, "%s", cs_job.fms);
    snprintf(ofp, PATH_LEN, "%s", cs_job.ofp);
    return 1;
}

/* at the plugin's stop: a look under way waited for, its names dropped */
static void cs_stop(void)
{
    if (!cs_thread) return;
    WaitForSingleObject(cs_thread, 60000);
    CloseHandle(cs_thread);
    cs_thread = NULL;
}
