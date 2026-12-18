/*
 * SimBrief's answer to the OFP's request (simbrief_fetch.c's sb_answer) from
 * the command line, without X-Plane or the network
 * (tests/static/bridge_simbrief_answer_test.lua builds and runs it):
 *   gcc -O2 -Wall -Wextra -Werror -std=c99 -o simbrief_answer_test.exe simbrief_answer_test.c -lwinhttp
 *   simbrief_answer_test.exe
 * prints each check and exits 0 if all pass. The answers are SimBrief's
 * shapes (notes/ATA-34-61-FMC.md §221): its errors with HTTP 400 and
 * <fetch><status>Error: ...</status>, as seen 2026-12-19.
 */
#include "simbrief_fetch.c"

static int fails = 0;

static void check(int ok, const char *what)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) fails++;
}

/* SimBrief's error answer, as it came on 2026-12-19 for an unknown Pilot ID */
static const char *UNKNOWN =
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OFP>\n  <fetch>\n    <userid></userid>\n"
    "    <static_id></static_id>\n    <status>Error: Unknown UserID</status>\n    <time>0</time>\n"
    "  </fetch>\n</OFP>\n";
static const char *NO_PLAN =
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OFP>\n  <fetch>\n    <userid>1</userid>\n"
    "    <static_id></static_id>\n    <status>Error: No flight plan on file for the specified user</status>\n"
    "    <time>0</time>\n  </fetch>\n</OFP>\n";
/* an OFP's beginning (the fetch, the origin and the destination) */
static const char *OFP =
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<OFP>\n  <fetch>\n    <userid>1</userid>\n"
    "    <status>Success</status>\n  </fetch>\n  <params>\n    <airac>2611</airac>\n  </params>\n"
    "  <origin>\n    <icao_code>RJAA</icao_code>\n    <iata_code>NRT</iata_code>\n  </origin>\n"
    "  <destination>\n    <icao_code>RJBB</icao_code>\n  </destination>\n</OFP>\n";

int main(void)
{
    char o[16] = "", d[16] = "";

    check(sb_answer(0, NULL, o, d) == SBF_NO_ANSWER, "no answer (no connection, a time-out): no answer");
    check(sb_answer(400, UNKNOWN, o, d) == SBF_REFUSED,
        "SimBrief's HTTP 400 with Error: Unknown UserID: SimBrief's refusal (before: no answer)");
    check(sb_answer(400, NO_PLAN, o, d) == SBF_REFUSED,
        "SimBrief's HTTP 400 with Error: No flight plan on file: SimBrief's refusal (before: no answer)");
    check(sb_answer(503, "<html><body><h1>503 Service Unavailable</h1></body></html>", o, d) == SBF_NO_ANSWER,
        "a server's error page without SimBrief's status: no answer");
    check(sb_answer(200, "<html><body>Sign in to the network</body></html>", o, d) == SBF_NO_ANSWER,
        "a page of a proxy on the way (200, no status): no answer");
    check(sb_answer(200, "", o, d) == SBF_NO_ANSWER, "an empty answer: no answer");
    check(sb_answer(200, OFP, o, d) == 0 && strcmp(o, "RJAA") == 0 && strcmp(d, "RJBB") == 0,
        "an OFP: on, its origin RJAA and destination RJBB");
    check(sb_answer(500, OFP, o, d) == SBF_REFUSED, "Success under another HTTP status than 200: refused");
    char bad[1024];
    snprintf(bad, sizeof bad, "%s", OFP);
    char *s = strstr(bad, "Success");
    memcpy(s, "Pending", 7);
    check(sb_answer(200, bad, o, d) == SBF_REFUSED, "another status than Success with 200: refused");
    snprintf(bad, sizeof bad, "%s", OFP);
    s = strstr(bad, "<destination>");
    *s = 0;
    check(sb_answer(200, bad, o, d) == SBF_REFUSED, "an OFP without its destination: refused");
    snprintf(bad, sizeof bad, "%s", OFP);
    s = strstr(bad, "RJBB");
    s[2] = '/';
    check(sb_answer(200, bad, o, d) == SBF_REFUSED, "an airport not a plain name (RJ/B): refused");
    check(SBF_NO_ANSWER == 4 && SBF_REFUSED == 5, "the codes the FMC reads (4 no answer, 5 no OFP for the Pilot ID)");

    (void)sb_fetch_ofp;   /* the fetch itself needs the network: simbrief_fetch_test.c */
    printf("%s, %d failed\n", fails ? "FAILED" : "all passed", fails);
    return fails ? 1 : 0;
}
