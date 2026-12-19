/*
 * The hitch log (hitch_log.c) from the command line, without X-Plane
 * (tests/static/bridge_hitch_test.lua builds and runs it; 2026-11-13, the
 * 2026-11-12 review D-6, 案 22):
 *   gcc -O2 -Wall -Wextra -std=c99 -o hitch_log_test.exe hitch_log_test.c
 *   hitch_log_test.exe <a folder for its Output\B747_hitches.txt, ending in \ or />
 * prints each check and exits 0 if all pass. X-Plane's functions are
 * stand-ins: the system path is the folder, the sim's time a variable.
 */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PATH_LEN 1024
typedef void *XPLMDataRef;
#define xplmType_Float 2
static char stub_root[PATH_LEN];
static float stub_sim = 0.0f;
static float (*stub_getf)(void *) = NULL;
static void (*stub_setf)(void *, float) = NULL;
static void XPLMGetSystemPath(char *p) { strcpy(p, stub_root); }
static float XPLMGetDataf(XPLMDataRef r) { (void)r; return stub_sim; }
static XPLMDataRef XPLMFindDataRef(const char *n) { (void)n; return (XPLMDataRef)&stub_sim; }
static XPLMDataRef XPLMRegisterDataAccessor(const char *name, int type, int writable, void *ri, void *wi,
    float (*rf)(void *), void (*wf)(void *, float), void *rd, void *wd, void *rvi, void *wvi,
    void *rvf, void *wvf, void *rb, void *wb, void *rr, void *wr)
{
    (void)name; (void)type; (void)writable; (void)ri; (void)wi; (void)rd; (void)wd; (void)rvi; (void)wvi;
    (void)rvf; (void)wvf; (void)rb; (void)wb; (void)rr; (void)wr;
    stub_getf = rf;
    stub_setf = wf;
    return (XPLMDataRef)&stub_getf;
}
static void XPLMUnregisterDataAccessor(XPLMDataRef r) { (void)r; }

#include "hitch_log.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static long file_size(const char *path)
{
    FILE *f = fopen(path, "rb");
    if (!f) return -1;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fclose(f);
    return n;
}

static int file_lines(const char *path, char *first, size_t nf, char *last, size_t nl)
{
    char line[600];
    int n = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return -1;
    first[0] = last[0] = 0;
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\r\n")] = 0;
        if (n == 0) snprintf(first, nf, "%s", line);
        snprintf(last, nl, "%s", line);
        n++;
    }
    fclose(f);
    return n;
}

int main(int argc, char **argv)
{
    if (argc < 2) { printf("usage: hitch_log_test.exe <folder\\>\n"); return 2; }
    snprintf(stub_root, sizeof stub_root, "%s", argv[1]);
    char out[PATH_LEN + 64], path[PATH_LEN + 64];
    snprintf(out, sizeof out, "%sOutput", stub_root);
    CreateDirectoryA(out, NULL);
    snprintf(path, sizeof path, "%sOutput\\B747_hitches.txt", stub_root);
    remove(path);
    hl_start();
    check(stub_getf != NULL && stub_setf != NULL, "laminar/B747/diag/hitch_gap_s registered");

    char line[400];
    check(hl_frame_line(line, sizeof line, 0.5, 1, "", 0) == 1 && strcmp(line, "frame 0.50 s after the one before") == 0,
        "a frame 0.5 s after the one before, the sim's time moving: written");
    check(hl_frame_line(line, sizeof line, 0.2, 1, "", 0) == 0, "0.2 s (under 0.25 s): not written");
    check(hl_frame_line(line, sizeof line, 3.0, 0, "", 0) == 0, "the sim's time not moving (paused): not written");
    check(hl_frame_line(line, sizeof line, 0.5, 1, "X-Plane FMS plan load 0.120 s (12 entries)", 0) == 1
        && strstr(line, "; the bridge in it: X-Plane FMS plan load 0.120 s (12 entries)") != NULL,
        "the bridge's work in the frame's line");
    check(hl_frame_line(line, sizeof line, 25.0, 1, "", 0) == 1 && strstr(line, "frame 25.00 s") != NULL
        && strstr(line, "(20 s or more") != NULL,
        "25 s: written, marked (before: left out at 20 s or more)");
    check(hl_frame_line(line, sizeof line, 19.9, 1, "", 0) == 1 && strstr(line, "(20 s or more") == NULL,
        "19.9 s: written, not marked");
    stub_setf(NULL, 0.1f);
    check(stub_getf(NULL) > 0.09f && hl_frame_line(line, sizeof line, 0.15, 1, "", 0) == 1,
        "the threshold written lower (0.1 s): 0.15 s written");
    stub_setf(NULL, 0.25f);

    /* the frame loop: a frame 0.3 s after the one before, the sim's time
       moving, with the bridge's work in it */
    char first[600], last[600];
    hl_frame();
    stub_sim += 1.0f;
    hl_work("test work", hl_now(), 3);
    Sleep(300);
    hl_frame();
    int n = file_lines(path, first, sizeof first, last, sizeof last);
    check(n == 1 && strstr(last, "bridge: frame 0.") != NULL
        && strstr(last, "; the bridge in it: test work 0.000 s (3 entries)") != NULL,
        "the frame loop: a 0.3 s frame written with the bridge's work in it");
    hl_frame();
    check(file_lines(path, first, sizeof first, last, sizeof last) == 1, "the next frame at once, the sim's time still: nothing more");
    remove(path);

    /* (2026-12-19) the X-Plane FMS plan load's parts (hl_plan; no
       clearing since notes §220), and other work after it in the same
       frame's line */
    hl_did[0] = 0;
    hl_plan(10.0, 10.85, 10.86, 31, 3);
    check(strcmp(hl_did, "X-Plane FMS plan load 0.860 s (3 entries over 31; load 0.850 s, current 0.010 s)") == 0,
        "the plan load: the whole, the new plan's entries over the old plan's, each part's time");
    hl_work("gpws look-ahead", hl_now() - 0.3, -1);
    check(strstr(hl_did, "current 0.010 s), gpws look-ahead 0.") != NULL, "other slow work after it, after a comma");
    char wide[600];
    check(hl_frame_line(wide, sizeof wide, 0.95, 1, hl_did, 0) == 1
        && strstr(wide, "; the bridge in it: X-Plane FMS plan load 0.860 s (3 entries over 31; load 0.850 s") != NULL
        && strstr(wide, "gpws look-ahead 0.") != NULL,
        "the frame's line holds both whole (before: 200 characters of work at most)");
    hl_did[0] = 0;
    hl_force = 0;

    /* a plan load of 0.1 s or more written with its frame whatever the
       gap; a shorter one not */
    check(hl_frame_line(wide, sizeof wide, 0.15, 1, "X-Plane FMS plan load 0.120 s (12 entries)", 1) == 1
        && strstr(wide, "frame 0.15 s after the one before; the bridge in it: X-Plane FMS plan load 0.120 s") != NULL,
        "forced (a long plan load): a 0.15 s frame written");
    check(hl_frame_line(wide, sizeof wide, 0.15, 0, "X-Plane FMS plan load 0.120 s (12 entries)", 1) == 0,
        "forced but the sim's time not moving: not written");
    hl_plan(20.0, 20.11, 20.12, 12, 12);
    check(hl_force == 1, "a 0.12 s plan load forces its frame's line");
    hl_did[0] = 0;
    hl_force = 0;
    hl_plan(20.0, 20.05, 20.06, 12, 12);
    check(hl_force == 0, "a 0.06 s one does not");
    char p2[PATH_LEN + 64];
    snprintf(p2, sizeof p2, "%sOutput\\B747_hitches.txt", stub_root);
    remove(p2);
    hl_frame();
    stub_sim += 0.1f;
    hl_plan(hl_now() - 0.15, hl_now() - 0.01, hl_now(), 30, 28);
    hl_frame();
    int k2 = file_lines(p2, first, sizeof first, last, sizeof last);
    check(k2 == 1 && strstr(last, "; the bridge in it: X-Plane FMS plan load 0.15") != NULL
        && strstr(last, "(28 entries over 30; load 0.14") != NULL,
        "the frame loop: a frame right after a 0.15 s plan load written, under the 0.25 s threshold");
    check(hl_force == 0 && hl_did[0] == 0, "and the next frame starts clean");

    /* (2026-12-19, notes §220) work done once a load (the X-Plane FMS
       warm-up, hl_once): kept with its entries however short, its frame's
       line written whatever the gap */
    hl_once("X-Plane FMS warm-up", hl_now() - 0.01, 2);
    check(strncmp(hl_did, "X-Plane FMS warm-up 0.01", 24) == 0 && strstr(hl_did, " s (2 entries)") != NULL
        && hl_force == 1, "the warm-up: kept with its entries though short, its frame forced");
    check(hl_frame_line(wide, sizeof wide, 0.03, 1, hl_did, hl_force) == 1
        && strstr(wide, "the bridge in it: X-Plane FMS warm-up 0.01") != NULL,
        "its frame's line written though 0.03 s after the one before");
    hl_did[0] = 0;
    hl_force = 0;
    /* (2026-12-19, notes §225) a thread's work said once (the plan's
       airport files read ahead, hl_note): its time without entries, its
       frame forced */
    hl_note("X-Plane FMS plan files read ahead (RJAA RJBB, 5000 bytes)", hl_now() - 0.05);
    check(strncmp(hl_did, "X-Plane FMS plan files read ahead (RJAA RJBB, 5000 bytes) 0.05", 62) == 0
        && strstr(hl_did, "entries") == NULL && hl_force == 1,
        "a thread's work: its time without entries, its frame forced");
    hl_did[0] = 0;
    hl_force = 0;
    remove(p2);

    /* no lines-a-session cap (before: 300) */
    for (int i = 0; i < 400; i++) {
        snprintf(line, sizeof line, "test line %d", i);
        hl_write(line);
    }
    n = file_lines(path, first, sizeof first, last, sizeof last);
    check(n == 400, "400 lines in a session: all written (before: 300)");
    check(strstr(last, "bridge: test line 399") != NULL, "the last one: test line 399");

    /* the file past HL_FILE_MAX: its newest lines kept */
    FILE *f = fopen(path, "ab");
    for (int i = 0; f && i < 4000; i++) fprintf(f, "2026-11-13 00:00:00.000 bridge: filler line %04d .......................................\n", i);
    if (f) fclose(f);
    check(file_size(path) > HL_FILE_MAX, "a file past 256 KB");
    hl_write("the newest line");
    long size = file_size(path);
    check(size > 0 && size <= HL_FILE_KEEP + 200, "trimmed to its newest 128 KB or so");
    n = file_lines(path, first, sizeof first, last, sizeof last);
    check(strncmp(first, "(older lines dropped", 20) == 0, "its first line says so");
    check(strstr(last, "bridge: the newest line") != NULL, "the newest line kept, last");
    /* every line after the first a whole one */
    f = fopen(path, "rb");
    int whole = 1, k = 0;
    while (f && fgets(line, sizeof line, f)) {
        if (k > 0 && !(line[0] >= '0' && line[0] <= '9' && strstr(line, " bridge: ") != NULL)) whole = 0;
        k++;
    }
    if (f) fclose(f);
    check(whole && k == n, "whole lines only");
    hl_write("one more");
    check(file_size(path) == size + (long)strlen("2026-11-13 00:00:00.000 bridge: one more\n"),
        "under 256 KB again: the next line appended, nothing dropped");

    hl_stop();
    remove(path);
    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
