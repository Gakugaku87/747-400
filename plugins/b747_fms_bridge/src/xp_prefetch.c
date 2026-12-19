/*
 * The plan's airports' procedure files read ahead (2026-12-19,
 * notes/ATA-34-61-FMC.md §225; measured in §224).
 *
 * X-Plane reads an airport's data the first time a flight plan names it, in
 * XPLMLoadFMSFlightPlan on the frame's thread (the screen stops): 0.13 to
 * 1.43 s an airport pair not read before on this PC (§220), a wait on the
 * disk (an estimate there). Read ahead, a pair loaded in 1 to 2 ms, 31 to
 * 85 ms without (§224, 2026-12-19: the two airports' procedure files read
 * whole the frame before; the load's time about their disk wait).
 * So a plan of the FMC's naming an airport (its ADEP and ADES lines) not
 * read ahead yet this session waits for a thread of its own to read the
 * airport's procedure file whole (Custom Data\CIFP\<ICAO>.dat, else
 * Resources\default data\CIFP\<ICAO>.dat: the OS keeps it in its file
 * cache) and is loaded in the frame after the thread ends, XPF_WAIT s at
 * most; the read's time, the airports and the bytes in the hitch log
 * (hl_note). A plan whose airports were read ahead, or have no file, is
 * loaded at once, as before.
 *
 * Included by b747_fms_bridge.c after hitch_log.c; xp_prefetch_test.c
 * builds it with stubs of the X-Plane calls.
 */

#define XPF_KNOWN 64      /* the airports read ahead this session, kept */
/* s a plan waits for the read at most: under the FMC's 1 s (B747.68.xt.fms.lua's
   B747_fmc_route_sync takes X-Plane's plan for the new one 1 s after its
   write when the entries are as many) */
#define XPF_WAIT 0.8
#define XPF_PATH 1200

static char xpf_known[XPF_KNOWN][8];
static int xpf_nknown = 0;
/* the thread's job, written before it starts, read by it only */
static char xpf_job[2][XPF_PATH];
static int xpf_njob = 0;
static volatile LONG xpf_running = 0;   /* the thread reading */
static volatile LONG xpf_bytes = 0;     /* what it read */
static double xpf_t0 = -1.0;            /* when the read started; -1 none to log */
static char xpf_names[24];              /* "EDDF LOWW" */
static HANDLE xpf_thread = NULL;        /* the thread, till its end is seen */

/* the identifier after a line "<key><ICAO>" of the plan's text (the FMC's
   to_fms writes "ADEP RJAA", "ADES RJBB": B747.68.route_model.lua); 1 when
   found, 2 to 7 letters and digits */
static int xpf_field(const char *text, unsigned int len, const char *key, char out[8])
{
    size_t k = strlen(key);
    unsigned int i = 0;
    while (i < len) {
        if (len - i > k && strncmp(text + i, key, k) == 0) {
            unsigned int j = i + (unsigned int)k, n = 0;
            while (j < len && n < 7 && ((text[j] >= 'A' && text[j] <= 'Z') || (text[j] >= '0' && text[j] <= '9')))
                out[n++] = text[j++];
            out[n] = 0;
            if (n >= 2 && (j >= len || text[j] == '\n' || text[j] == '\r' || text[j] == ' ')) return 1;
            return 0;
        }
        while (i < len && text[i] != '\n') i++;
        i++;
    }
    return 0;
}

static int xpf_is_known(const char *id)
{
    for (int i = 0; i < xpf_nknown; i++)
        if (strcmp(xpf_known[i], id) == 0) return 1;
    return 0;
}

static void xpf_remember(const char *id)
{
    if (xpf_is_known(id)) return;
    if (xpf_nknown == XPF_KNOWN) {   /* full: forget the oldest */
        memmove(xpf_known[0], xpf_known[1], sizeof xpf_known[0] * (XPF_KNOWN - 1));
        xpf_nknown--;
    }
    size_t m = strlen(id);
    if (m >= sizeof xpf_known[0]) m = sizeof xpf_known[0] - 1;
    memcpy(xpf_known[xpf_nknown], id, m);
    xpf_known[xpf_nknown++][m] = 0;
}

/* the airport's procedure file in X-Plane's folder: 1 and its path when
   there is one (Custom Data's first, as xpw_cycle's navigation data) */
static int xpf_path(const char *id, char *out, size_t n)
{
    static const char *const dirs[2] = {"Custom Data\\CIFP\\", "Resources\\default data\\CIFP\\"};
    char root[1024];
    root[0] = 0;
    XPLMGetSystemPath(root);
    for (int i = 0; i < 2; i++) {
        snprintf(out, n, "%s%s%s.dat", root, dirs[i], id);
        FILE *f = fopen(out, "rb");
        if (f) {
            fclose(f);
            return 1;
        }
    }
    return 0;
}

static DWORD WINAPI xpf_read(LPVOID arg)
{
    (void)arg;
    static char buf[65536];
    LONG total = 0;
    for (int i = 0; i < xpf_njob; i++) {
        FILE *f = fopen(xpf_job[i], "rb");
        if (!f) continue;
        size_t got;
        while ((got = fread(buf, 1, sizeof buf, f)) > 0) total += (LONG)got;
        fclose(f);
    }
    InterlockedExchange(&xpf_bytes, total);
    InterlockedExchange(&xpf_running, 0);
    return 0;
}

/* the ended thread's handle let go */
static void xpf_reap(void)
{
    if (!xpf_thread || xpf_running) return;
    WaitForSingleObject(xpf_thread, 1000);   /* past its last line already */
    CloseHandle(xpf_thread);
    xpf_thread = NULL;
}

/* at the plugin's stop: a read under way waited for (its code goes with us) */
static void xpf_stop(void)
{
    if (!xpf_thread) return;
    WaitForSingleObject(xpf_thread, 10000);
    CloseHandle(xpf_thread);
    xpf_thread = NULL;
}

static void xpf_log(void)
{
    char what[96];
    snprintf(what, sizeof what, "X-Plane FMS plan files read ahead (%s, %ld bytes)", xpf_names, (long)xpf_bytes);
    hl_note(what, xpf_t0);
    xpf_t0 = -1.0;
}

/* the frame's loop with a plan of the FMC's to load: 1 to load it now, 0 to
   wait for its airports' files (read in a thread started here) */
static int xpf_ready(const char *text, unsigned int len)
{
    if (xpf_running) {
        if (xpf_t0 < 0.0 || hl_now() - xpf_t0 < XPF_WAIT) return xpf_t0 < 0.0;
        /* over XPF_WAIT: loaded without waiting longer, said once */
        char what[96];
        snprintf(what, sizeof what, "X-Plane FMS plan files read ahead (%s): over the wait, loaded", xpf_names);
        hl_note(what, xpf_t0);
        xpf_t0 = -1.0;
        return 1;
    }
    xpf_reap();
    /* the read just ended: its airports known now (a plan the FMC rewrote
       meanwhile with another airport read ahead next) */
    if (xpf_t0 >= 0.0) xpf_log();
    char ids[2][8];
    int n = 0;
    if (xpf_field(text, len, "ADEP ", ids[n]) && !xpf_is_known(ids[n])) n++;
    if (xpf_field(text, len, "ADES ", ids[n]) && !xpf_is_known(ids[n]) && (n == 0 || strcmp(ids[0], ids[n]) != 0))
        n++;
    if (n == 0) return 1;
    xpf_njob = 0;
    xpf_names[0] = 0;
    for (int i = 0; i < n; i++) {
        xpf_remember(ids[i]);
        if (!xpf_path(ids[i], xpf_job[xpf_njob], sizeof xpf_job[0])) continue;
        xpf_njob++;
        size_t m = strlen(xpf_names);
        snprintf(xpf_names + m, sizeof xpf_names - m, "%s%s", m ? " " : "", ids[i]);
    }
    if (xpf_njob == 0) return 1;
    xpf_t0 = hl_now();
    xpf_bytes = 0;
    xpf_running = 1;
    xpf_thread = CreateThread(NULL, 0, xpf_read, NULL, 0, NULL);
    if (!xpf_thread) {
        xpf_running = 0;
        xpf_t0 = -1.0;
        return 1;
    }
    return 0;
}
