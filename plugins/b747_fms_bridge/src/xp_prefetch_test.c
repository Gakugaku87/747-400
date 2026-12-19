/*
 * The plan's airports' procedure files read ahead (xp_prefetch.c) from the
 * command line, without X-Plane (tests/static/bridge_xp_prefetch_test.lua
 * builds and runs it):
 *   gcc -O2 -Wall -Wextra -Werror -std=c99 -o xp_prefetch_test.exe xp_prefetch_test.c
 *   xp_prefetch_test.exe <folder\>
 * prints each check and exits 0 if all pass. X-Plane's folder
 * (XPLMGetSystemPath) is a folder made in <folder\> with procedure files
 * written there; the read runs in its real thread; the hitch log's clock
 * and lines are stubs.
 */
#include <windows.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

static double now_s = 100.0;
static int onces = 0;
static char once_what[160] = "";
static char stub_root[600];   /* X-Plane's folder, ending in a separator */

static void XPLMGetSystemPath(char *p) { strcpy(p, stub_root); }
static double hl_now(void) { return now_s; }
static void hl_note(const char *what, double t0)
{
    (void)t0;
    onces++;
    snprintf(once_what, sizeof once_what, "%s", what);
}

#include "xp_prefetch.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

/* a file in X-Plane's folder of `n` bytes, or removed (n < 0) */
static void put(const char *rel, int n)
{
    char p[800];
    snprintf(p, sizeof p, "%s%s", stub_root, rel);
    remove(p);
    if (n < 0) return;
    FILE *f = fopen(p, "wb");
    if (!f) return;
    for (int i = 0; i < n; i++) fputc(i % 50 == 49 ? '\n' : 'A', f);
    fclose(f);
}

static void mkdirs(void)
{
    static const char *const d[] = {"Custom Data", "Custom Data\\CIFP", "Resources", "Resources\\default data",
        "Resources\\default data\\CIFP"};
    char p[800];
    CreateDirectoryA(stub_root, NULL);
    for (size_t i = 0; i < sizeof d / sizeof d[0]; i++) {
        snprintf(p, sizeof p, "%s%s", stub_root, d[i]);
        CreateDirectoryA(p, NULL);
    }
}

/* the FMC's plan (B747.68.route_model.lua's to_fms) */
static int plan(char *out, size_t n, const char *adep, const char *ades)
{
    int k = snprintf(out, n, "I\n1100 Version\nCYCLE 2611\n");
    if (adep) k += snprintf(out + k, n - (size_t)k, "ADEP %s\n", adep);
    if (ades) k += snprintf(out + k, n - (size_t)k, "ADES %s\n", ades);
    k += snprintf(out + k, n - (size_t)k, "NUMENR 2\n1 %s ADEP 0 35.7 140.4\n1 %s ADES 0 34.4 135.2\n",
        adep ? adep : "X", ades ? ades : "Y");
    return k;
}

/* the thread's end, 5 s at most (real time) */
static int wait_thread(void)
{
    for (int i = 0; i < 500 && xpf_running; i++) Sleep(10);
    return !xpf_running;
}

int main(int argc, char **argv)
{
    if (argc < 2) {
        fprintf(stderr, "usage: xp_prefetch_test <folder\\>\n");
        return 2;
    }
    snprintf(stub_root, sizeof stub_root, "%sb747_xp_prefetch\\", argv[1]);
    mkdirs();
    char t[512], id[8];
    int n;

    /* the plan's airports */
    n = plan(t, sizeof t, "RJAA", "RJBB");
    check(xpf_field(t, (unsigned)n, "ADEP ", id) && strcmp(id, "RJAA") == 0, "ADEP: RJAA");
    check(xpf_field(t, (unsigned)n, "ADES ", id) && strcmp(id, "RJBB") == 0, "ADES: RJBB");
    n = plan(t, sizeof t, NULL, "RJBB");
    check(!xpf_field(t, (unsigned)n, "ADEP ", id), "no ADEP line: none");
    check(!xpf_field("I\r\nADEPX RJAA\r\n", 16, "ADEP ", id), "ADEPX: not the ADEP line");
    check(xpf_field("I\r\nADEP RJAA\r\nADES RJBB\r\n", 26, "ADES ", id) && strcmp(id, "RJBB") == 0,
        "CR LF lines: RJBB");
    check(!xpf_field("ADEP rjaa\n", 10, "ADEP ", id), "lower case: none (the FMC writes upper case)");
    check(!xpf_field("ADEP RJAA\n", 6, "ADEP ", id), "the text's length kept: 6 bytes give R, no airport");
    check(xpf_field("ADEP RJAA\n", 9, "ADEP ", id) && strcmp(id, "RJAA") == 0, "9 bytes: RJAA");

    /* both files in Custom Data: read in the thread, the load waits */
    put("Custom Data\\CIFP\\RJAA.dat", 3000);
    put("Custom Data\\CIFP\\RJBB.dat", 2000);
    put("Resources\\default data\\CIFP\\RJAA.dat", 9999);
    n = plan(t, sizeof t, "RJAA", "RJBB");
    check(xpf_ready(t, (unsigned)n) == 0, "new airports: the load waits (the read started)");
    check(wait_thread(), "the thread ends");
    now_s += 0.3;
    check(xpf_ready(t, (unsigned)n) == 1, "the read ended: the load goes on");
    check(onces == 1 && strstr(once_what, "(RJAA RJBB, 5000 bytes)") != NULL,
        "the hitch log: the airports and Custom Data's bytes (not default data's 9999)");
    check(xpf_ready(t, (unsigned)n) == 1 && onces == 1, "the same plan again: at once, nothing read");

    /* one new airport: its file only */
    put("Custom Data\\CIFP\\RJCC.dat", 700);
    n = plan(t, sizeof t, "RJAA", "RJCC");
    check(xpf_ready(t, (unsigned)n) == 0 && wait_thread() && xpf_ready(t, (unsigned)n) == 1, "RJAA-RJCC: waits once");
    check(onces == 2 && strstr(once_what, "(RJCC, 700 bytes)") != NULL, "RJCC's file only");

    /* Custom Data without the file: default data's */
    put("Resources\\default data\\CIFP\\RJDD.dat", 400);
    n = plan(t, sizeof t, "RJDD", "RJDD");
    check(xpf_ready(t, (unsigned)n) == 0 && wait_thread() && xpf_ready(t, (unsigned)n) == 1, "RJDD-RJDD: waits once");
    check(onces == 3 && strstr(once_what, "(RJDD, 400 bytes)") != NULL,
        "default data's file, once for the same ADEP and ADES");

    /* no file at all: at once, not tried again */
    n = plan(t, sizeof t, "ZZZZ", "RJAA");
    check(xpf_ready(t, (unsigned)n) == 1 && onces == 3, "no file: loaded at once, nothing logged");
    check(xpf_is_known("ZZZZ"), "ZZZZ remembered (not looked for again)");

    /* the wait: XPF_WAIT s at most */
    xpf_running = 1;   /* a read that does not end */
    xpf_t0 = now_s;
    snprintf(xpf_names, sizeof xpf_names, "SLOW");
    check(xpf_ready(t, (unsigned)n) == 0, "a read going on: the load waits");
    now_s += 0.7;
    check(xpf_ready(t, (unsigned)n) == 0, "0.7 s: waits still");
    now_s += 0.2;
    check(xpf_ready(t, (unsigned)n) == 1 && onces == 4 && strstr(once_what, "(SLOW): over the wait") != NULL,
        "0.9 s: loaded, said once in the hitch log");
    check(xpf_ready(t, (unsigned)n) == 1 && onces == 4, "the read still going: loaded at once, said no more");
    put("Custom Data\\CIFP\\RJEE.dat", 100);
    n = plan(t, sizeof t, "RJEE", "RJEE");
    check(xpf_ready(t, (unsigned)n) == 1 && !xpf_is_known("RJEE"),
        "a new airport while that read goes on: loaded at once, not read ahead (later)");
    xpf_running = 0;
    check(xpf_ready(t, (unsigned)n) == 0 && wait_thread() && xpf_ready(t, (unsigned)n) == 1 && onces == 5,
        "after it: RJEE read ahead");
    check(xpf_thread == NULL, "its thread's handle let go once its end was seen");

    /* the plan rewritten by the FMC during the read with another new
       airport: that one read ahead after it */
    put("Custom Data\\CIFP\\RJFF.dat", 300);
    put("Custom Data\\CIFP\\RJGG.dat", 200);
    n = plan(t, sizeof t, "RJFF", "RJEE");
    check(xpf_ready(t, (unsigned)n) == 0 && wait_thread(), "RJFF-RJEE: waits for RJFF's read");
    n = plan(t, sizeof t, "RJGG", "RJEE");
    check(xpf_ready(t, (unsigned)n) == 0 && onces == 6 && strstr(once_what, "(RJFF, 300 bytes)") != NULL,
        "rewritten as RJGG-RJEE meanwhile: RJFF's read logged, RJGG's started");
    check(wait_thread() && xpf_ready(t, (unsigned)n) == 1 && onces == 7 && strstr(once_what, "(RJGG, 200 bytes)") != NULL,
        "then loaded, RJGG's read logged");

    /* the plugin's stop with a read under way: waited for */
    put("Custom Data\\CIFP\\RJHH.dat", 2000000);
    n = plan(t, sizeof t, "RJHH", "RJHH");
    check(xpf_ready(t, (unsigned)n) == 0 && xpf_thread != NULL, "RJHH: a read started");
    xpf_stop();
    check(xpf_thread == NULL && xpf_running == 0, "the stop: the thread waited for, its handle let go");

    /* the airports kept: the oldest forgotten past XPF_KNOWN */
    for (int i = 0; i < XPF_KNOWN; i++) {
        char k[8];
        snprintf(k, sizeof k, "K%03d", i);
        xpf_remember(k);
    }
    check(xpf_nknown == XPF_KNOWN && !xpf_is_known("RJAA") && xpf_is_known("K063"), "64 kept, the oldest gone");

    put("Custom Data\\CIFP\\RJAA.dat", -1);
    put("Custom Data\\CIFP\\RJBB.dat", -1);
    put("Custom Data\\CIFP\\RJCC.dat", -1);
    put("Custom Data\\CIFP\\RJEE.dat", -1);
    put("Custom Data\\CIFP\\RJFF.dat", -1);
    put("Custom Data\\CIFP\\RJGG.dat", -1);
    put("Custom Data\\CIFP\\RJHH.dat", -1);
    put("Resources\\default data\\CIFP\\RJAA.dat", -1);
    put("Resources\\default data\\CIFP\\RJDD.dat", -1);
    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
