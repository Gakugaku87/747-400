/*
 * The company folder's look (company_scan.c) from the command line, without
 * X-Plane (tests/static/bridge_company_scan_test.lua builds and runs it;
 * 2026-12-19, notes/ATA-34-61-FMC.md §219):
 *   gcc -O2 -Wall -Wextra -std=c99 -o company_scan_test.exe company_scan_test.c
 *   company_scan_test.exe <a folder for its own folder, ending in \ or />
 * prints each check and exits 0 if all pass. The newest .fms and .xml by
 * their times (a folder named *.fms left out), _newest.txt written when the
 * names change; then the look on its thread with a slow disk (a wait before
 * the listing): the start returns at once, the names are taken once the
 * thread has ended, no second look while one runs or a fetch runs, and the
 * stop waits for a look under way.
 */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PATH_LEN 1024
#include "company_scan.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

static double now_s(void)
{
    LARGE_INTEGER t, hz;
    QueryPerformanceFrequency(&hz);
    QueryPerformanceCounter(&t);
    return (double)t.QuadPart / (double)hz.QuadPart;
}

/* a file with its last write `age_s` seconds ago */
static void put(const char *dir, const char *name, int age_s)
{
    char p[PATH_LEN];
    snprintf(p, sizeof p, "%s%s", dir, name);
    FILE *f = fopen(p, "wb");
    if (f) {
        fputs("test\n", f);
        fclose(f);
    }
    HANDLE h = CreateFileA(p, FILE_WRITE_ATTRIBUTES, 0, NULL, OPEN_EXISTING, 0, NULL);
    if (h == INVALID_HANDLE_VALUE) return;
    FILETIME ft;
    GetSystemTimeAsFileTime(&ft);
    ULARGE_INTEGER u;
    u.LowPart = ft.dwLowDateTime;
    u.HighPart = ft.dwHighDateTime;
    u.QuadPart -= (ULONGLONG)age_s * 10000000ULL;
    ft.dwLowDateTime = u.LowPart;
    ft.dwHighDateTime = u.HighPart;
    SetFileTime(h, NULL, NULL, &ft);
    CloseHandle(h);
}

/* a file's text ("" if none; 0 then) */
static int text_of(const char *dir, const char *name, char *out, size_t n)
{
    char p[PATH_LEN];
    snprintf(p, sizeof p, "%s%s", dir, name);
    out[0] = 0;
    FILE *f = fopen(p, "rb");
    if (!f) return 0;
    size_t k = fread(out, 1, n - 1, f);
    out[k] = 0;
    fclose(f);
    return 1;
}

static void drop(const char *dir, const char *name)
{
    char p[PATH_LEN];
    snprintf(p, sizeof p, "%s%s", dir, name);
    remove(p);
}

int main(int argc, char **argv)
{
    if (argc < 2) { printf("usage: company_scan_test.exe <folder\\>\n"); return 2; }
    char dir[PATH_LEN / 2], sub[PATH_LEN], fms[PATH_LEN], ofp[PATH_LEN], text[256];
    const char *pub = "Aircraft/747-400-master/simbrief/";
    snprintf(dir, sizeof dir, "%sb747_company_scan_test\\", argv[1]);
    CreateDirectoryA(dir, NULL);
    const char *old[] = {"RJAARJBB.fms", "KSEAKLAX.fms", "RJAARJBB.xml", "_newest.txt"};
    for (int i = 0; i < 4; i++) drop(dir, old[i]);
    snprintf(sub, sizeof sub, "%sNEWER.fms", dir);
    RemoveDirectoryA(sub);

    /* the folder empty */
    look(dir, pub, fms, ofp);
    check(fms[0] == 0 && ofp[0] == 0, "an empty folder: no .fms, no .xml");
    check(text_of(dir, "_newest.txt", text, sizeof text) && strcmp(text, "FMS \nOFP \n") == 0,
        "its _newest.txt says so");

    /* the newest of each by their times; a folder named *.fms left out */
    put(dir, "RJAARJBB.fms", 100);
    put(dir, "KSEAKLAX.fms", 10);
    put(dir, "RJAARJBB.xml", 50);
    CreateDirectoryA(sub, NULL);
    look(dir, pub, fms, ofp);
    check(strcmp(fms, "Aircraft/747-400-master/simbrief/KSEAKLAX.fms") == 0,
        "the newer .fms (10 s old, not 100 s), as the path XTLua opens");
    check(strcmp(ofp, "Aircraft/747-400-master/simbrief/RJAARJBB.xml") == 0, "the only .xml");
    check(text_of(dir, "_newest.txt", text, sizeof text) && strcmp(text, "FMS KSEAKLAX.fms\nOFP RJAARJBB.xml\n") == 0,
        "_newest.txt with their names");

    /* _newest.txt written only when the names change */
    drop(dir, "_newest.txt");
    look(dir, pub, fms, ofp);
    check(!text_of(dir, "_newest.txt", text, sizeof text), "the same names: _newest.txt not written again");
    put(dir, "RJAARJBB.fms", 0);
    look(dir, pub, fms, ofp);
    check(text_of(dir, "_newest.txt", text, sizeof text) && strcmp(text, "FMS RJAARJBB.fms\nOFP RJAARJBB.xml\n") == 0,
        "RJAARJBB.fms written again (now the newest): _newest.txt again");

    /* the look on its thread, the disk slow (0.4 s before the listing) */
    put(dir, "RJAARJBB.fms", 3);
    put(dir, "KSEAKLAX.fms", 0);
    InterlockedExchange(&cs_delay_ms, 400);
    double t0 = now_s();
    int started = cs_start(dir, pub, 0);
    double dt = now_s() - t0;
    check(started == 1 && dt < 0.05, "the start returns at once (the frame loop's), the slow listing on the thread");
    check(cs_running() == 1, "a look runs");
    check(cs_start(dir, pub, 0) == 0, "no second look while one runs");
    char f2[PATH_LEN], o2[PATH_LEN];
    snprintf(f2, sizeof f2, "%s", "kept");
    snprintf(o2, sizeof o2, "%s", "kept");
    check(cs_take(f2, o2) == 0 && strcmp(f2, "kept") == 0, "not ended yet: nothing taken, the names as they were");
    int taken = 0;
    double waited = 0.0;
    for (int i = 0; i < 300 && !taken; i++) {
        Sleep(10);
        taken = cs_take(f2, o2);
        waited = now_s() - t0;
    }
    check(taken && waited >= 0.35, "taken once the thread has ended (after the slow disk's 0.4 s)");
    check(strcmp(f2, "Aircraft/747-400-master/simbrief/KSEAKLAX.fms") == 0 && strcmp(o2, "Aircraft/747-400-master/simbrief/RJAARJBB.xml") == 0,
        "the thread's names: KSEAKLAX.fms written again, the newest");
    check(text_of(dir, "_newest.txt", text, sizeof text) && strcmp(text, "FMS KSEAKLAX.fms\nOFP RJAARJBB.xml\n") == 0,
        "and its _newest.txt");
    check(cs_running() == 0, "no look runs after it is taken");

    /* none started while a fetch's thread runs, nor without a folder */
    InterlockedExchange(&cs_delay_ms, 0);
    check(cs_start(dir, pub, 1) == 0 && cs_running() == 0, "a fetch's thread running: no look");
    check(cs_start("", pub, 0) == 0 && cs_running() == 0, "no folder: no look");

    /* the stop: a look under way waited for */
    put(dir, "KSEAKLAX.fms", 3);
    put(dir, "RJAARJBB.fms", 0);
    InterlockedExchange(&cs_delay_ms, 300);
    t0 = now_s();
    check(cs_start(dir, pub, 0) == 1, "a look started");
    cs_stop();
    dt = now_s() - t0;
    check(cs_running() == 0 && dt >= 0.25, "the stop waits for it");
    check(text_of(dir, "_newest.txt", text, sizeof text) && strcmp(text, "FMS RJAARJBB.fms\nOFP RJAARJBB.xml\n") == 0,
        "which ran to its end");

    /* a folder that is not there */
    char none[PATH_LEN];
    snprintf(none, sizeof none, "%sno_such_folder\\", dir);
    look(none, pub, fms, ofp);
    check(fms[0] == 0 && ofp[0] == 0, "a folder that is not there: no names, no error");

    for (int i = 0; i < 4; i++) drop(dir, old[i]);
    RemoveDirectoryA(sub);
    RemoveDirectoryA(dir);
    printf("%s, %d failed\n", fails ? "some failed" : "all passed", fails);
    return fails ? 1 : 0;
}
