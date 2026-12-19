-- B747 test route for FlyWithLua NG+ (X-Plane 12): loads a set flight plan
-- into X-Plane's FMS, the one the aircraft's FMC and ND read (xtlua/fms).
-- Part of the 747-400 overhaul flight-test kit (docs/overhaul/TESTING.md).
-- The master copy lives in the aircraft repository at tests/flight/fwl/;
-- copy it to X-Plane 12/Resources/plugins/FlyWithLua/Scripts/ to use it.
--
-- Commands (also reachable through the X-Plane Web API):
--   FlyWithLua/B747_route/load    read Output/B747_flighttest/route.txt and load it
--   FlyWithLua/B747_route/clear   empty the flight plan
--   FlyWithLua/B747_route/dump    write every entry of the flight plan to
--                                 Output/B747_flighttest/route_dump.txt
--   FlyWithLua/B747_route/time    (v4, 2026-12-19; notes/ATA-34-61-FMC.md
--                                 section 219) the X-Plane FMS calls the FMS
--                                 bridge makes at a route change, timed one
--                                 a frame: the entries cleared one by one,
--                                 XPLMLoadFMSFlightPlan of a few plans
--                                 (airports not loaded yet and loaded, with
--                                 and without DEPRWY/DESRWY, 3 and 28 rows,
--                                 one over another without a clear), the
--                                 entries counted at once and the next
--                                 frame; appended to
--                                 Output/B747_flighttest/route_time.txt.
--                                 For a 747 with no route in its FMC (its
--                                 bridge loads nothing then); leaves the
--                                 flight plan empty
--   FlyWithLua/B747_route/time_prefetch  (v5, 2026-12-19; notes/ATA-34-61-
--                                 FMC.md section 224) as time, the first
--                                 loads of 8 airport pairs X-Plane has not
--                                 read, 4 of them after their procedure
--                                 files (Custom Data/CIFP/<ICAO>.dat, else
--                                 Resources/default data/CIFP/) were read
--                                 in the frame before, the read timed too:
--                                 whether reading the files ahead (into the
--                                 OS's file cache) makes the load quicker
--                                 (section 220's next). Once a start of
--                                 X-Plane: the airports are warm after it
-- route.txt: one entry per line, "#" starts a comment:
--   IDENT LAT LON ALT [ACTIVE]
-- IDENT is looked up among the airports, VORs, NDBs and fixes nearest to
-- LAT LON (XPLMFindNavAid, through LuaJIT's FFI); without a match the entry
-- is the position LAT LON named IDENT (X-Plane 12's
-- XPLMSetFMSFlightPlanEntryLatLonWithId: a runway threshold as the FMS's
-- DEP ARR puts it, RW26R; unnamed where the function is missing). ALT is
-- the entry's altitude in feet (0: none).
-- ACTIVE makes the entry the one being flown to (XPLMSetDestinationFMSEntry).
-- Output/B747_flighttest/route_log.txt gets what was loaded.
-- route_dump.txt: "INDEX TYPE IDENT ALT LAT LON" per entry (TYPE: X-Plane's
-- navaid type, 1 airport, 2 NDB, 4 VOR, 512 fix, 2048 position), then the
-- entry being flown to and the one displayed.

local VERSION = "5"

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true) then
    logMsg("B747 route: not the 747-400, inactive")
    return
end

local ffi = require("ffi")
local XPLM
if SYSTEM == "IBM" then
    XPLM = ffi.load("XPLM_64")
elseif SYSTEM == "LIN" then
    XPLM = ffi.load("Resources/plugins/XPLM_64.so")
else
    XPLM = ffi.load("Resources/plugins/XPLM.framework/XPLM")
end
ffi.cdef [[
    typedef int XPLMNavRef;
    typedef int XPLMNavType;
    XPLMNavRef XPLMFindNavAid(const char *inNameFragment, const char *inIDFragment, float *inLat, float *inLon,
                              int *inFrequency, XPLMNavType inType);
    void XPLMGetNavAidInfo(XPLMNavRef inRef, XPLMNavType *outType, float *outLatitude, float *outLongitude,
                           float *outHeight, int *outFrequency, float *outHeading, char *outID, char *outName,
                           char *outReg);
    int  XPLMCountFMSEntries(void);
    void XPLMSetFMSEntryInfo(int inIndex, XPLMNavRef inRef, int inAltitude);
    void XPLMSetFMSEntryLatLon(int inIndex, float inLat, float inLon, int inAltitude);
    void XPLMSetFMSFlightPlanEntryLatLonWithId(int inFlightPlan, int inIndex, float inLat, float inLon, int inAltitude,
                                               const char *inId, unsigned int inIdLength);
    void XPLMClearFMSEntry(int inIndex);
    void XPLMSetDestinationFMSEntry(int inIndex);
    void XPLMSetDisplayedFMSEntry(int inIndex);
    void XPLMGetFMSEntryInfo(int inIndex, XPLMNavType *outType, char *outID, XPLMNavRef *outRef, int *outAltitude,
                             float *outLat, float *outLon);
    int  XPLMGetDestinationFMSEntry(void);
    int  XPLMGetDisplayedFMSEntry(void);
    void XPLMLoadFMSFlightPlan(int inDevice, const char *inBuffer, unsigned int inBufferLen);
]]

local OUT_DIR = SYSTEM_DIRECTORY .. "Output/B747_flighttest/"
local NAV_TYPES = 1 + 2 + 4 + 512               -- airport, NDB, VOR, fix
local NAV_NOT_FOUND = -1
local FPL_PILOT_PRIMARY = 0                     -- xplm_Fpl_Pilot_Primary
local HAS_WITH_ID = pcall(function() return XPLM.XPLMSetFMSFlightPlanEntryLatLonWithId end)

local function read_route()
    local f = io.open(OUT_DIR .. "route.txt", "r")
    if f == nil then return {} end
    local out = {}
    for line in f:lines() do
        line = line:gsub("#.*$", "")
        local id, lat, lon, alt, rest = line:match("^%s*(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s*(%S*)")
        if id and tonumber(lat) and tonumber(lon) and tonumber(alt) then
            out[#out + 1] = {id = id, lat = tonumber(lat), lon = tonumber(lon), alt = math.floor(tonumber(alt) + 0.5),
                active = rest:upper() == "ACTIVE"}
        end
    end
    f:close()
    return out
end

function B747RT_clear()
    for i = XPLM.XPLMCountFMSEntries() - 1, 0, -1 do XPLM.XPLMClearFMSEntry(i) end
end

function B747RT_load()
    local route = read_route()
    if #route == 0 then
        logMsg("B747 route: no entries in " .. OUT_DIR .. "route.txt")
        return
    end
    B747RT_clear()
    local log = io.open(OUT_DIR .. "route_log.txt", "w")
    local active = 0
    for i, e in ipairs(route) do
        local lat, lon = ffi.new("float[1]", e.lat), ffi.new("float[1]", e.lon)
        local ref = XPLM.XPLMFindNavAid(nil, e.id, lat, lon, nil, NAV_TYPES)
        local found = ""
        if ref ~= NAV_NOT_FOUND then
            local id = ffi.new("char[32]")
            local nlat, nlon = ffi.new("float[1]"), ffi.new("float[1]")
            XPLM.XPLMGetNavAidInfo(ref, nil, nlat, nlon, nil, nil, nil, id, nil, nil)
            if ffi.string(id) == e.id then
                XPLM.XPLMSetFMSEntryInfo(i - 1, ref, e.alt)
                found = string.format("%s %.4f %.4f", ffi.string(id), nlat[0], nlon[0])
            else
                ref = NAV_NOT_FOUND
            end
        end
        if ref == NAV_NOT_FOUND and HAS_WITH_ID then
            XPLM.XPLMSetFMSFlightPlanEntryLatLonWithId(FPL_PILOT_PRIMARY, i - 1, e.lat, e.lon, e.alt, e.id, #e.id)
            found = string.format("position %.4f %.4f named %s", e.lat, e.lon, e.id)
        elseif ref == NAV_NOT_FOUND then
            XPLM.XPLMSetFMSEntryLatLon(i - 1, e.lat, e.lon, e.alt)
            found = string.format("position %.4f %.4f", e.lat, e.lon)
        end
        if e.active then active = i - 1 end
        if log then log:write(string.format("%d %s alt %d: %s%s\n", i - 1, e.id, e.alt, found, e.active and " active" or "")) end
    end
    XPLM.XPLMSetDestinationFMSEntry(active)
    XPLM.XPLMSetDisplayedFMSEntry(active)
    if log then log:close() end
    logMsg(string.format("B747 route: %d entries loaded, entry %d active", #route, active))
end

function B747RT_dump()
    local log = io.open(OUT_DIR .. "route_dump.txt", "w")
    if log == nil then return end
    local n = XPLM.XPLMCountFMSEntries()
    local typ, id, ref, alt = ffi.new("int[1]"), ffi.new("char[256]"), ffi.new("int[1]"), ffi.new("int[1]")
    local lat, lon = ffi.new("float[1]"), ffi.new("float[1]")
    for i = 0, n - 1 do
        XPLM.XPLMGetFMSEntryInfo(i, typ, id, ref, alt, lat, lon)
        log:write(string.format("%d %d %s %d %.6f %.6f\n", i, typ[0], ffi.string(id), alt[0], lat[0], lon[0]))
    end
    log:write(string.format("entries %d, flown to %d, displayed %d\n", n, XPLM.XPLMGetDestinationFMSEntry(),
        XPLM.XPLMGetDisplayedFMSEntry()))
    log:close()
    logMsg(string.format("B747 route: %d entries written", n))
end

-- (v4) the timed loads: one step a frame (the bridge loads once a frame);
-- os.clock is the wall clock in ms on Windows
local function fms_plan(head, rows)
    local t = {"I", "1100 Version", "CYCLE 2611"}
    for _, h in ipairs(head) do t[#t + 1] = h end
    t[#t + 1] = "NUMENR " .. #rows
    for _, r in ipairs(rows) do t[#t + 1] = r end
    return table.concat(t, "\n") .. "\n"
end
local function fms_row(typ, id, via, alt, lat, lon)
    return string.format("%d %s %s %.6f %.6f %.6f", typ, id, via, alt, lat, lon)
end
local EGLL = fms_row(1, "EGLL", "ADEP", 83, 51.477500, -0.461389)
local RW27R = fms_row(28, "RW27R", "DRCT", 77, 51.477700, -0.433000)
local LFPG = fms_row(1, "LFPG", "ADES", 392, 49.009722, 2.547778)
local EDDF = fms_row(1, "EDDF", "ADEP", 364, 50.033333, 8.570556)
local RW25C = fms_row(28, "RW25C", "DRCT", 364, 50.045000, 8.586944)
local LOWW = fms_row(1, "LOWW", "ADES", 600, 48.110278, 16.569722)
local KSEA = fms_row(1, "KSEA", "ADEP", 433, 47.449000, -122.309306)
local RW16L = fms_row(28, "RW16L", "DRCT", 429, 47.463800, -122.307900)
local KLAX = fms_row(1, "KLAX", "ADES", 128, 33.942500, -118.408056)
local PLAN_E = fms_plan({"ADEP EGLL", "DEPRWY RW27R", "ADES LFPG", "DESRWY RW26L"}, {EGLL, RW27R, LFPG})
local PLAN_F = fms_plan({"ADEP EDDF", "ADES LOWW"}, {EDDF, RW25C, LOWW})
local PLAN_F2 = fms_plan({"ADEP EDDF", "DEPRWY RW25C", "ADES LOWW", "DESRWY RW29"}, {EDDF, RW25C, LOWW})
local rows_d = {KSEA, RW16L}
for i = 1, 25 do
    local f = i / 26
    rows_d[#rows_d + 1] = fms_row(28, string.format("P%02d", i), "DRCT", 35000,
        47.4638 + (33.9425 - 47.4638) * f, -122.3079 + (-118.408056 + 122.3079) * f)
end
rows_d[#rows_d + 1] = KLAX
local PLAN_D = fms_plan({"ADEP KSEA", "DEPRWY RW16L", "ADES KLAX", "DESRWY RW24R"}, rows_d)
local TIME_STEPS = {
    {"clear", "what is there"},
    {"load", "E EGLL-LFPG, DEPRWY/DESRWY, 3 rows, airports cold", PLAN_E},
    {"load", "E again, no clear", PLAN_E},
    {"clear", "E"},
    {"load", "F EDDF-LOWW, no DEPRWY/DESRWY, 3 rows, cold", PLAN_F},
    {"clear", "F"},
    {"load", "F2 EDDF-LOWW, DEPRWY/DESRWY, 3 rows, warm", PLAN_F2},
    {"clear", "F2"},
    {"load", "D KSEA-KLAX, DEPRWY/DESRWY, 28 rows, cold", PLAN_D},
    {"load", "E over D, no clear", PLAN_E},
    {"clear", "after E over D"},
    {"load", "D again, warm", PLAN_D},
    {"clear", "D, 28 rows one by one"},
    {"load", "E again, warm", PLAN_E},
    {"clear", "E, left empty"},
}
-- (v5) the airport pairs, cold: small airports none of the scenarios fly
-- (2026-12-19: the big ones' files were in the OS's cache already, read in
-- 0.000 s; a cold file took 0.013 to 0.33 s on this PC's HDD), every other
-- one with its procedure files read the frame before; ADEP and ADES only,
-- as the warm-up's (2 rows, altitude 0), the reference points Custom
-- Data/earth_aptmeta.dat's. Never read these files outside this test
local function cifp_path(icao)
    for _, d in ipairs({"Custom Data/CIFP/", "Resources/default data/CIFP/"}) do
        local p = SYSTEM_DIRECTORY .. d .. icao .. ".dat"
        local f = io.open(p, "rb")
        if f then
            f:close()
            return p
        end
    end
    return nil
end
local PAIRS = {
    {{"ENTC", 69.681389, 18.917778}, {"BIEG", 65.283333, -14.401389}, true},
    {{"CYQX", 48.936944, -54.568056}, {"LPLA", 38.761944, -27.090833}, false},
    {{"FAGG", -34.006703, 22.374281}, {"FALE", -29.611772, 31.119314}, true},
    {{"NZQN", -45.021236, 168.739247}, {"NZCH", -43.489444, 172.534444}, false},
    {{"YBAS", -23.806667, 133.902222}, {"YBCS", -16.885833, 145.755278}, true},
    {{"SCIE", -36.771389, -73.062500}, {"SCTE", -41.438889, -73.093889}, false},
    {{"UHPP", 53.169444, 158.450556}, {"UHMA", 64.735000, 177.741667}, true},
    {{"VOTV", 8.479444, 76.920000}, {"VOCB", 11.026911, 77.041803}, false},
}
local PREFETCH_STEPS = {{"clear", "what is there"}}
for _, p in ipairs(PAIRS) do
    local a, b, read = p[1], p[2], p[3]
    local name = a[1] .. "-" .. b[1]
    if read then
        PREFETCH_STEPS[#PREFETCH_STEPS + 1] = {"read", name .. " procedure files", nil, {a[1], b[1]}}
    end
    PREFETCH_STEPS[#PREFETCH_STEPS + 1] = {"load", name .. ", 2 rows, cold" .. (read and ", files read" or ""),
        fms_plan({"ADEP " .. a[1], "ADES " .. b[1]},
            {fms_row(1, a[1], "ADEP", 0, a[2], a[3]), fms_row(1, b[1], "ADES", 0, b[2], b[3])})}
    PREFETCH_STEPS[#PREFETCH_STEPS + 1] = {"clear", name}
end
local time_steps = TIME_STEPS
local time_step, time_out = nil, nil
local function fms_count_ids()
    local n = XPLM.XPLMCountFMSEntries()
    local typ, id, ref, alt = ffi.new("int[1]"), ffi.new("char[256]"), ffi.new("int[1]"), ffi.new("int[1]")
    local lat, lon = ffi.new("float[1]"), ffi.new("float[1]")
    local s = {}
    for i = 0, math.min(n, 6) - 1 do
        XPLM.XPLMGetFMSEntryInfo(i, typ, id, ref, alt, lat, lon)
        s[#s + 1] = ffi.string(id)
    end
    if n > 6 then s[#s + 1] = "..." end
    return n, table.concat(s, " ")
end
local function time_start(steps, what)
    if time_step then return end
    time_steps = steps
    time_out = {"B747 route v" .. VERSION .. " timed X-Plane FMS calls" .. what .. " " .. os.date("%Y-%m-%d %H:%M:%S")
        .. " (one a frame; s, entries before, at once after, the next frame)"}
    time_step = 1
end
function B747RT_time()
    time_start(TIME_STEPS, "")
end
-- (v5) section 224
function B747RT_time_prefetch()
    time_start(PREFETCH_STEPS, ", procedure files read ahead")
end
-- (v5) a "read" step: the files read whole, as a background thread would
local function read_files(ids)
    local bytes, found = 0, {}
    for _, id in ipairs(ids) do
        local p = cifp_path(id)
        if p then
            local f = io.open(p, "rb")
            if f then
                local s = f:read("*a")
                f:close()
                bytes = bytes + #(s or "")
                found[#found + 1] = p:sub(#SYSTEM_DIRECTORY + 1)
            end
        else
            found[#found + 1] = id .. " none"
        end
    end
    return bytes, table.concat(found, ", ")
end
function B747RT_time_frame()
    if not time_step then return end
    if time_step > 1 then
        local n, ids = fms_count_ids()
        time_out[#time_out] = time_out[#time_out] .. string.format("; next frame %d: %s", n, ids)
    end
    local st = time_steps[time_step]
    if not st then
        local f = io.open(OUT_DIR .. "route_time.txt", "a")
        if f then
            f:write(table.concat(time_out, "\n"), "\n\n")
            f:close()
        end
        logMsg("B747 route: the timed loads written")
        time_step, time_out = nil, nil
        return
    end
    local before = XPLM.XPLMCountFMSEntries()
    local t0 = os.clock()
    local read
    if st[1] == "clear" then
        for i = before - 1, 0, -1 do XPLM.XPLMClearFMSEntry(i) end
    elseif st[1] == "read" then
        local bytes, found = read_files(st[4])
        read = string.format("%d bytes: %s", bytes, found)
    else
        XPLM.XPLMLoadFMSFlightPlan(0, st[3], #st[3])
    end
    local dt = os.clock() - t0
    local n, ids = fms_count_ids()
    time_out[#time_out + 1] = string.format("%2d %-5s %-52s %6.3f s  %d before, %d after: %s", time_step, st[1], st[2],
        dt, before, n, read or ids)
    time_step = time_step + 1
end
do_every_frame("B747RT_time_frame()")

create_command("FlyWithLua/B747_route/load", "B747 test route: load route.txt into the FMS", "B747RT_load()", "", "")
create_command("FlyWithLua/B747_route/clear", "B747 test route: empty the FMS", "B747RT_clear()", "", "")
create_command("FlyWithLua/B747_route/dump", "B747 test route: write the FMS entries", "B747RT_dump()", "", "")
create_command("FlyWithLua/B747_route/time", "B747 test route: time X-Plane's FMS calls (notes section 219)",
    "B747RT_time()", "", "")
create_command("FlyWithLua/B747_route/time_prefetch",
    "B747 test route: time X-Plane's first loads with the procedure files read ahead (notes section 224)",
    "B747RT_time_prefetch()", "", "")
logMsg("B747 route v" .. VERSION .. ": ready")
