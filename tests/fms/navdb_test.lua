-- Run from the repository root with LuaJIT: luajit tests/fms/navdb_test.lua
-- The FMC's navigation database (6-1/6-2 step 4; notes/ATA-34-61-FMC.md
-- §10): plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.navdb.lua on
-- the synthetic files in tests/fms/data/navdb (X-Plane's formats, made-up
-- points: the real data's licence does not let it go into the repository),
-- then, when this PC has them, on the data X-Plane flies with.
local T = dofile("tests/lib/check.lua")("navdb")
local N = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.navdb.lua")

local DIR = "tests/fms/data/navdb/"
local function opener(dir, skip)
    return function(name)
        if skip and skip[name] then return nil end
        return io.open(dir .. name, "rb")
    end
end

-- the AIRAC cycles: every 28 days from 2 January 2020 (2001); NN counts the
-- cycles starting in the year
T.equal(N.airac("2001"), N.days(2020, 1, 2), "AIRAC 2001: 2 January 2020")
T.equal(N.airac("2014"), N.days(2020, 12, 31), "AIRAC 2014: 31 December 2020 (14 cycles in 2020)")
T.equal(N.airac("2101"), N.days(2021, 1, 28), "AIRAC 2101: 28 January 2021")
local first, last = N.airac("2610")
T.check(first == N.days(2026, 10, 1) and last == N.days(2026, 10, 28), "AIRAC 2610: 1 to 28 October 2026")
T.equal(N.airac("2613"), N.days(2026, 12, 24), "AIRAC 2613: 24 December 2026")
T.check(N.airac("2614") == nil and N.airac("2600") == nil and N.airac("26") == nil and N.airac(nil) == nil,
    "no cycle 2614 (13 in 2026), 2600 or a malformed one")
local y, m, d = N.civil(N.days(2026, 10, 26))
T.check(y == 2026 and m == 10 and d == 26, "days and dates both ways")
T.near(N.distance(35, 140, 36, 140), 60.04, 0.05, "a degree of latitude: 60 nm")
T.near(N.dms("N35003600"), 35.01, 1e-9, "N35003600: 35.01")
T.near(N.dms("W140001800"), -140.005, 1e-9, "W140001800: -140.005")

-- loading a few bytes a call
local db = N.new(opener(DIR))
local calls = 0
while not N.load(db, 100) do
    calls = calls + 1
    assert(calls < 1000, "never ready")
end
T.check(calls > 20, "read over many calls (" .. calls .. ")")
T.equal(#db.missing, 0, "no file missing")
local cycle, f1, f2 = N.cycle_info(db)
T.check(cycle == "2610" and f1 == N.days(2026, 10, 1) and f2 == N.days(2026, 10, 28), "the data cycle from the header: 2610")

-- the airports
local a = N.airport(db, "ZZAA")
T.check(a and a.kind == N.APT and a.lat == 35 and a.lon == 140 and a.elev == 100, "ZZAA: position and elevation")
T.check(a and a.ta == 14000 and a.tl == 14000, "ZZAA: transition altitude 14,000 ft, level FL140")
local b = N.airport(db, "ZZBB")
T.check(b and b.ta == 6000 and b.tl == nil, "ZZBB: transition altitude 6,000 ft, level by ATC (-1)")
T.equal(N.airport(db, "ZZCC"), nil, "no airport ZZCC")

-- waypoints and navaids
local list = N.find(db, "ALPHA", 35, 140)
T.check(#list == 2 and list[1].region == "ZZ" and list[2].region == "YY" and list[1].kind == N.WPT,
    "ALPHA: two waypoints, the nearer first")
T.near(list[1].dist, N.distance(35, 140, 35.5, 140.5), 1e-9, "ALPHA: the distance from the position")
list = N.find(db, "ZZV", 35, 140)
T.check(#list == 2 and list[1].kind == N.VOR and list[1].region == "ZZ" and list[1].freq == 11500
    and list[1].dme == true and list[1].var == -7 and list[1].name == "ZULU VOR/DME",
    "ZZV: the VOR/DME (frequency, the DME's row, its slaved variation, name)")
T.check(list[2].region == "YY" and list[2].dme == nil, "ZZV in YY: a VOR without DME")
list = N.find(db, "IZA")
local loc = list[1]
T.check(#list == 1 and loc.kind == N.LOC and loc.freq == 10950 and loc.crs_mag == 157
    and math.abs(loc.crs_true - 149.622) < 1e-6 and loc.runway == "16R",
    "IZA: the localizer, courses magnetic 157 and true 149.622, runway 16R")
T.check(loc.gs == 3 and loc.dme == true and loc.terminal == "ZZAA", "IZA: glideslope 3.00 degrees and DME")
list = N.find(db, "ZZD")
T.check(#list == 1 and list[1].kind == N.DME and list[1].freq == 11300, "ZZD: a DME alone")
list = N.find(db, "ZA")
T.check(#list == 1 and list[1].kind == N.NDB and list[1].freq == 350, "ZA: an NDB")
T.equal(#N.find(db, "ZA001"), 0, "ZA001: a terminal waypoint, not found without its airport")
list = N.find(db, "ZA001", 35, 140, {"ZZAA"})
T.check(#list == 1 and list[1].terminal == "ZZAA" and list[1].lat == 35.05, "ZA001 with ZZAA: its terminal waypoint")
list = N.find(db, "ZA001", 36, 141, {"ZZAA", "ZZBB"})
T.check(#list == 2 and list[1].terminal == "ZZBB", "ZA001 with both airports: two, the nearer first")
list = N.find(db, "ZZAA")
T.check(#list == 1 and list[1].kind == N.APT, "ZZAA: the airport")
-- a runway of the airports listed, at its threshold (FMSPG p.82: RW30R)
T.equal(#N.find(db, "RW09"), 0, "RW09 without its airport: none")
list = N.find(db, "RW09", 36, 141, {"ZZAA", "ZZBB"})
T.check(#list == 1 and list[1].kind == "RWY" and math.abs(list[1].lat - 36) < 1e-9
    and math.abs(list[1].lon - 140.95) < 1e-9 and list[1].elev == 50, "RW09 with the airports: ZZBB's runway at its threshold")
T.equal(#N.find(db, "RW27", 36, 141, {"ZZAA", "ZZBB"}), 0, "RW27: no such runway")
local p = N.point(db, "ZZV", "ZZ", N.VOR)
T.check(p and p.lat == 35.2 and p.dme, "the point ZZV ZZ VOR")
p = N.point(db, "ZA002", "ZZ", N.WPT, "ZZAA")
T.check(p and p.terminal == "ZZAA" and p.lat == 35.06, "the point ZA002 ZZ: a terminal waypoint of ZZAA")
T.equal(N.point(db, "ALPHA", "XX", N.WPT), nil, "no point ALPHA XX")

-- airways
local function idents(path)
    if not path then return "nil" end
    local t = {}
    for i, q in ipairs(path) do t[i] = q.ident end
    return table.concat(t, " ")
end
T.equal(idents(N.airway_path(db, "Z1", "ALPHA", "DELTA")), "ALPHA BRAVO CHARL DELTA", "Z1 from ALPHA to DELTA")
T.equal(idents(N.airway_path(db, "Z1", "CHARL", "ALPHA")), "CHARL BRAVO ALPHA", "Z1 from CHARL to ALPHA")
T.equal(idents(N.airway_path(db, "Z1", "DELTA", "CHARL")), "nil", "Z1 from DELTA: one-way CHARL to DELTA")
T.equal(idents(N.airway_path(db, "Z1", "ALPHA", "ZZV")), "ALPHA BRAVO ZZV", "Z1 to the VOR ZZV (a branch)")
T.equal(idents(N.airway_path(db, "Z2", "ZZV", "BRAVO")), "ZZV BRAVO", "Z2 shares the segment with Z1")
T.equal(idents(N.airway_path(db, "Z1", "ALPHA", "ECHO")), "nil", "ECHO is not on Z1")
T.equal(N.airway_path(db, "Z9", "ALPHA", "BRAVO"), nil, "no airway Z9")
local segs = N.airway(db, "Z1")
T.check(#segs == 4 and segs[3].dir == "F" and segs[4].to.kind == N.VOR and segs[1].level == 2
    and segs[1].base == 245 and segs[1].top == 460, "Z1's segments: direction, kinds, level, base and top")

-- holds
local h = N.holds(db, "BRAVO", "ZZ")
T.check(#h == 1 and h[1].inbound == 270 and h[1].time == 1.5 and h[1].turn == "L" and h[1].min_alt == 5000
    and h[1].max_alt == 20000 and h[1].speed == 230 and h[1].kind == N.WPT,
    "the hold at BRAVO: 270, 1.5 minutes, left, 5,000 to 20,000 ft, 230 kt")
h = N.holds(db, "ZZV", "ZZ")
T.check(#h == 1 and h[1].time == 0 and h[1].dist == 5 and h[1].turn == "R" and h[1].kind == N.VOR,
    "the hold at ZZV: 5 nm legs, right")
T.equal(#N.holds(db, "CHARL", "ZZ"), 0, "no hold at CHARL")

-- the airport's CIFP
local c = N.cifp(db, "ZZAA")
local r = c and c.runways.RW16R
T.check(r and math.abs(r.lat - 35.01) < 1e-9 and math.abs(r.lon - 140.005) < 1e-9 and r.elev == 100
    and r.loc == "IZA" and r.cat == 3 and r.displaced == 0, "RW16R: threshold, elevation, localizer, category")
r = c and c.runways.RW34L
T.check(r and r.loc == nil and r.cat == nil and r.displaced == 500 and math.abs(r.lat - (34 + 59 / 60)) < 1e-9,
    "RW34L: no localizer, displaced 500 ft")
T.check(c and #c.order.sid == 2 and c.order.sid[1] == "ZULU1" and #c.sid.ZULU1.RW16R == 2 and #c.sid.ZULU1.ALPHA == 2,
    "the SID ZULU1: the runway transition RW16R (2 legs) and the transition ALPHA (2); YANKE1 after it")
local leg = c and c.sid.ZULU1.RW16R[1]
T.check(leg and leg[1] == "010" and leg[5] == "ZA001" and leg[12] == "CF" and leg[14] == "ZZV" and leg[26] == "14000",
    "the SID's first leg: its fields (sequence, fix, path terminator, navaid, transition altitude)")
T.check(c and c.star.ALPHA1 and c.star.ALPHA1.ALL and c.appch.I16R and c.appch.I16R.ZZV, "the STAR ALPHA1 and the approach I16R")
T.check(N.cifp(db, "ZZXX") == nil and db.cifp.ZZXX == false, "ZZXX: no CIFP (remembered; ZZBB has one since step 6a)")
T.check(N.cifp(db, "ZZAA") == c, "the CIFP read once")
-- a runway's length (step 7e: REF NAV DATA's LENGTH, estimate): threshold
-- to threshold with the displaced parts
local len16 = N.runway_length(c, "RW16R")
T.near(len16, N.distance(35.01, 140.005, 34 + 59 / 60, 140 + 1 / 60) * 6076.12 + 500, 0.01,
    "RW16R: to RW34L's threshold, and RW34L's 500 ft displaced")
T.near(N.runway_length(c, "RW34L"), len16, 1e-6, "RW34L: the same")
T.check(N.runway_length(N.cifp(db, "ZZBB"), "RW09") == nil, "ZZBB's RW09: no RW27, no length")
T.check(N.runway_length(c, "RW01") == nil and N.runway_length(nil, "RW16R") == nil, "no such runway, no CIFP: none")

-- a file missing: skipped
local db2 = N.new(opener(DIR, {["earth_hold.dat"] = true}))
while not N.load(db2) do end
T.check(#db2.missing == 1 and db2.missing[1] == "earth_hold.dat" and #N.holds(db2, "BRAVO", "ZZ") == 0
    and N.airport(db2, "ZZAA") ~= nil, "earth_hold.dat missing: skipped, the rest read")

-- the data X-Plane flies with, when this PC has them (Custom Data first)
local XP = "../../"
local base
for _, dir in ipairs({XP .. "Custom Data/", XP .. "Resources/default data/"}) do
    local f = io.open(dir .. "earth_nav.dat", "rb")
    if f then f:close(); base = dir; break end
end
if base then
    local real = N.new(opener(base))
    local t0, calls2 = os.clock(), 0
    while not N.load(real, 32768) do calls2 = calls2 + 1 end
    local secs = os.clock() - t0
    T.check(real.ready and #real.missing == 0 and real.n > 10000, "X-Plane's data: read (" .. real.n .. " points)")
    local rjaa = N.airport(real, "RJAA")
    T.check(rjaa and math.abs(rjaa.lat - 35.76) < 0.05 and rjaa.ta == 14000, "X-Plane's data: RJAA, transition altitude 14,000 ft")
    local nre = N.find(real, "NRE", 35.76, 140.38)
    T.check(nre[1] and nre[1].kind == N.VOR and nre[1].dme, "X-Plane's data: NRE, the nearest a VOR/DME")
    local cr = N.cifp(real, "RJAA")
    T.check(cr and cr.runways.RW16R and cr.runways.RW34L and #cr.order.sid > 0, "X-Plane's data: RJAA's runways and SIDs")
    T.near(N.runway_length(cr, "RW16R"), 13123, 100, "X-Plane's data: RJAA RW16R, 4,000 m (13,123 ft)")
    print(string.format("X-Plane's data (%s, cycle %s): %.2f s, %d calls of 32 KB", base, real.cycle or "?", secs, calls2))
end

-- the magnetic variation near a point: the nearest VOR's (step 5c)
T.equal(N.variation(db, 35.2, 140.2), -7, "near ZZV: its -7 (7 degrees west)")
T.equal(N.variation(db, 10.1, 10.1), 1, "near the other ZZV: its 1")
T.equal(N.variation(db, -60, -100), nil, "far from any VOR: none")

-- (2026-12-15, notes/ATA-34-61-FMC.md §201) the FMC's own model: X-Plane's
-- variation on the FMS bridge's 2-degree grid (plugins/b747_fms_bridge/src/
-- magvar.c), degrees east, row r at -90 + 2 r, column c at -180 + 2 c
local function grid(f)
    local v = {}
    for r = 0, 90 do
        for c = 0, 179 do v[r * 180 + c + 1] = f(-90 + 2 * r, -180 + 2 * c) end
    end
    return {step = 2, nlat = 91, nlon = 180, v = v}
end
-- a field linear in latitude and longitude: the bilinear interpolation is
-- exact inside the cells
local lin = grid(function(lat, lon) return lat / 10 - lon / 20 end)
T.near(N.model_variation(lin, 36, 140), 3.6 - 7, 1e-9, "36N 140E on a cell: the field's -3.4")
T.near(N.model_variation(lin, 35.76, 140.39), 3.576 - 7.0195, 1e-9, "RJAA's 35.76N 140.39E between cells: the field's")
T.near(N.model_variation(lin, -33.95, 151.18), -3.395 - 7.559, 1e-9, "YSSY's 33.95S 151.18E: the field's")
T.near(N.model_variation(lin, 90, 10), 9 - 0.5, 1e-9, "90N: the last row")
T.near(N.model_variation(lin, -90, 10), -9 - 0.5, 1e-9, "90S: the first row")
-- across the date line: 179E between 178E's column and 180W's (the field's
-- -8.9 and 9: halfway 0.05, as a linear field across the line is not)
T.near(N.model_variation(lin, 0, 179), (-8.9 + 9) / 2, 1e-9, "0N 179E: halfway between 178E and 180W")
T.near(N.model_variation(lin, 0, -180), 9, 1e-9, "180W: its column")
T.near(N.model_variation(lin, 0, 180), 9, 1e-9, "180E: the same column as 180W")
-- neighbours across 180 degrees (near a magnetic pole): halfway between 179
-- and -179 is 180, not 0
local pole = grid(function(lat, lon) return lon < 0 and -179 or 179 end)
T.near(math.abs(N.model_variation(pole, 0, -1)), 180, 1e-9, "between 179 and -179: 180 degrees, not 0")
T.near(N.model_variation(pole, 0, -2), -179, 1e-9, "on -179's column: -179")
-- the check against X-Plane's own variation at the airplane (west positive)
T.check(N.vmodel_ok(lin, 36, 140, 3.4), "36N 140E's -3.4 east against X-Plane's 3.4 west: fits")
T.check(N.vmodel_ok(lin, 36, 140, 4.3), "against 4.3 west: within 1 degree, fits")
T.check(not N.vmodel_ok(lin, 36, 140, -3.4), "against -3.4 west (the sign the other way): does not fit")
T.check(not N.vmodel_ok(grid(function() return 0 end), 36, 140, 3.4), "a read of zeros against 3.4 west: does not fit")
T.check(not N.vmodel_ok(grid(function() return 0 end), 51.5, 0, 0.2), "a read of zeros where X-Plane's is 0.2: does not fit")
T.check(N.vmodel_ok(lin, 51.5, 0, 0.2), "a grid with values where X-Plane's is 0.2: fits")
T.check(not N.vmodel_ok({step = 2, nlat = 91, nlon = 180, v = {1, 2}}, 36, 140, 3.4), "a short read: does not fit")
T.check(not N.vmodel_ok(nil, 36, 140, 3.4), "none: does not fit")
T.check(not N.vmodel_ok(grid(function() return 0 end), 36, 140, 1), "a read of zeros where X-Plane's is 1: does not fit")
T.check(N.vmodel_ok(lin, 36, 140, nil), "X-Plane's not to compare (outside the MAGVAR area): a grid with values fits")
-- near a magnetic pole the 2-degree grid is off more: within 30 % of
-- X-Plane's there, the sign the other way not
local steep = grid(function() return -17 end)
T.check(N.vmodel_ok(steep, 69, -100, 20), "the model's 17 west (-17 east) against X-Plane's 20 west: 3 off, within 30 % (6), fits")
T.check(not N.vmodel_ok(steep, 69, -100, -20), "against 20 east (the sign the other way): 37 off, does not fit")
local bad = grid(function(lat, lon) return lat / 10 - lon / 20 end)
bad.v[100] = 0 / 0
T.check(not N.vmodel_ok(bad, 36, 140, 3.4), "a NaN in the grid: does not fit")
bad.v[100] = 181
T.check(not N.vmodel_ok(bad, 36, 140, 3.4), "a value over 180 in the grid: does not fit")
-- in use: every point's variation from it; nil again: the nearest VOR's
N.set_vmodel(lin)
T.near(N.variation(db, 35.2, 140.2), 3.52 - 7.01, 1e-9, "near ZZV with the model: the model's, not the VOR's -7")
T.near(N.variation(db, -60, -100), -6 + 5, 1e-9, "far from any VOR with the model: the model's")
N.set_vmodel(nil)
T.equal(N.variation(db, 35.2, 140.2), -7, "the model taken away: ZZV's -7 again")
-- the MAGVAR area (FCOM p.1242-1243): outside it the FMC references true
-- north (no variation: the callers take it as true)
T.check(N.in_magvar_area(82, 0), "82N 0E: inside")
T.check(not N.in_magvar_area(82.1, 0), "82.1N: outside")
T.check(N.in_magvar_area(70, -100), "70N 100W: inside")
T.check(not N.in_magvar_area(70.1, -100), "70.1N 100W (between 80W and 130W): outside")
T.check(N.in_magvar_area(75, -70), "75N 70W (east of 80W): inside")
T.check(N.in_magvar_area(75, -140), "75N 140W (west of 130W): inside")
T.check(not N.in_magvar_area(-82.1, 0), "82.1S: outside")
T.check(N.in_magvar_area(-60, 140), "60S 140E: inside")
T.check(not N.in_magvar_area(-60.1, 140), "60.1S 140E (between 120E and 160E): outside")
T.check(N.in_magvar_area(-70, 100), "70S 100E (west of 120E): inside")
-- the same areas as the PFDs' and NDs' true north with HDG REF in NORM
-- (B747.60.hdg_ref_model.lua, 5-2 step 5d): every half degree of latitude
-- and 2.5 degrees of longitude, the bounds among them
local HR = dofile("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.hdg_ref_model.lua")
local differ = nil
for lat = -90, 90, 0.5 do
    for lon = -180, 180, 2.5 do
        if N.in_magvar_area(lat, lon) == HR.polar(lat, lon) then differ = differ or (lat .. " " .. lon) end
    end
end
T.equal(differ, nil, "the MAGVAR area: the complement of the PFDs' and NDs' polar areas")
N.set_vmodel(lin)
T.equal(N.variation(db, 85, 0), nil, "85N with the model: none (true)")
T.equal(N.variation(db, 72, -100), nil, "72N 100W with the model: none (true)")
T.near(N.variation(db, 72, -70), 7.2 + 3.5, 1e-9, "72N 70W with the model: the model's")
T.equal(N.variation(db, -65, 150), nil, "65S 150E with the model: none (true)")
N.set_vmodel(nil)

-- (step 10a) the radio navaids near a point: VORs, DMEs, localizers
local seen, n = {}, 0
for _, e in ipairs(N.radio_near(db, 35.0, 140.0, 60)) do seen[db.ident[e.i] ] = e.dist; n = n + 1 end
T.check(n == 5 and seen.ZZV and seen.ZZD and seen.IZA and seen.ZZE and seen.ZZW and not seen.ZA,
    "within 60 nm of 35N 140E: ZZV, ZZD, IZA, ZZE, ZZW, not the NDB ZA")
T.near(seen.ZZV, 15.5, 0.2, "ZZV 15.5 nm away")
T.equal(#N.radio_near(db, 35.0, 140.0, 10), 1, "within 10 nm: the localizer alone")
T.equal(#N.radio_near(db, -60, -100, 200), 0, "none far away")
T.equal(#N.radio_near(db, 89.5, 140.0, 200), 0, "near the pole: none, every cell's column")
T.done()
