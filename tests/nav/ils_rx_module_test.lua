-- Run from the repository root with LuaJIT: luajit tests/nav/ils_rx_module_test.lua
-- (2026-12-15, the user's 「ILS に進む」) the ILS receivers' signal in space
-- (B747.34.xt.ils.lua; notes/ATA-34.md §26) in the navigation sensors module
-- (B747.34.xt.nav) as XTLua runs it (tests/lib/xtlua.lua): the FMS bridge's
-- stations (laminar/B747/ils/stn/*, another plugin's: read a frame late),
-- X-Plane's signals, power, failures, frequencies and the position in;
-- laminar/B747/ils/rx/* out per receiver. The model is tested in
-- ils_rx_model_test.lua; this checks the wiring.
local T = dofile("tests/lib/check.lua")("ils_rx_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local STN = "laminar/B747/ils/stn/"
local types, lagged = {}, {}
for _, k in ipairs({"freq", "found", "lat", "lon", "crs"}) do
    types[STN .. k] = "array[2]"
    lagged[#lagged + 1] = STN .. k
end
local rt = xtlua.new({types = types, lagged = lagged})
rt:load("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.xt.nav.lua")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local RX = "laminar/B747/ils/rx/"
local RI, RA = "sim/cockpit2/radios/indicators/", "sim/cockpit2/radios/actuators/"
local function get(k, i) return rt:get(RX .. k, i) end

-- RJAA 16R's localizer (IKF 111.50, 149.622 true) on NAV 1 as the bridge
-- gives it; NAV 2 on 34L's 111.90, the bridge not yet there (its 111.50)
local LAT, LON, CRS = 35.739652778, 140.393380556, 149.622
local D2R = math.pi / 180
local function at(off, nm)
    local p1, l1, b, d = LAT * D2R, LON * D2R, (CRS + 180 + off) * D2R, nm / 3440.065
    local p2 = math.asin(math.sin(p1) * math.cos(d) + math.cos(p1) * math.sin(d) * math.cos(b))
    local l2 = l1 + math.atan2(math.sin(b) * math.sin(d) * math.cos(p1), math.cos(d) - math.sin(p1) * math.sin(p2))
    return p2 / D2R, l2 / D2R
end
local function place(off, nm)
    local lat, lon = at(off, nm)
    rt:set("sim/flightmodel/position/latitude", lat)
    rt:set("sim/flightmodel/position/longitude", lon)
end
for i = 0, 1 do
    rt:set(STN .. "freq", i, 11150)
    rt:set(STN .. "found", i, 1)
    rt:set(STN .. "lat", i, LAT)
    rt:set(STN .. "lon", i, LON)
    rt:set(STN .. "crs", i, CRS)
end
rt:set(RA .. "nav1_frequency_hz", 11150)
rt:set(RA .. "nav2_frequency_hz", 11190)
rt:set(RA .. "nav1_power", 1)
rt:set(RA .. "nav2_power", 1)
rt:set("sim/cockpit/electrical/avionics_on", 1)
for n = 1, 2 do
    rt:set(RI .. "nav" .. n .. "_display_horizontal", 1)
    rt:set(RI .. "nav" .. n .. "_display_vertical", 1)
    rt:set(RI .. "nav" .. n .. "_flag_glideslope", 0)
end
place(0, 12)
rt:callout("flight_start")
frames(0.5)
T.equal(get("loc_lost", 0), 1, "0.5 s: NAV 1 waiting for its first signal")
frames(1.5)
T.equal(get("loc_lost", 0), 0, "2 s: NAV 1's localizer")
T.equal(get("gs_lost", 0), 0, "2 s: NAV 1's glide slope")
T.equal(get("loc_full", 0), 0, "on the course: X-Plane's needle")
T.near(get("off_deg", 0), 0, 0.01, "NAV 1: 0 degrees off")
T.near(get("dist_nm", 0), 12, 0.01, "NAV 1: 12 NM")
-- NAV 2 on another frequency than the bridge's: no station, X-Plane's
T.equal(get("loc_lost", 1), 0, "NAV 2, its station not known: X-Plane's localizer")
T.equal(get("dist_nm", 1), -1, "NAV 2: no station, distance -1")
T.equal(get("off_deg", 1), 0, "NAV 2: no station, 0 degrees")

-- 15 degrees east, X-Plane's signal away: full scale plus
place(15, 10)
rt:set(RI .. "nav1_display_horizontal", 0)
frames(0.2)
T.equal(get("loc_full", 0), 1, "15 degrees east, X-Plane's away: full scale plus")
T.equal(get("loc_lost", 0), 0, "15 degrees east: a localizer")
T.equal(get("gs_lost", 0), 1, "15 degrees east: no glide slope")
T.near(get("off_deg", 0), 15, 0.01, "NAV 1: 15 degrees")
-- X-Plane's avionics without power: none
rt:set("sim/cockpit/electrical/avionics_on", 0)
frames(0.2)
T.check(get("loc_full", 0) == 0 and get("loc_lost", 0) == 1, "X-Plane's avionics off: no localizer")
rt:set("sim/cockpit/electrical/avionics_on", 1)
-- X-Plane's NAV 1 failed (6): none
rt:set("sim/operation/failures/rel_nav1", 6)
frames(0.2)
T.check(get("loc_full", 0) == 0 and get("loc_lost", 0) == 1, "X-Plane's NAV 1 failed: no localizer")
rt:set("sim/operation/failures/rel_nav1", 0)
frames(0.2)
T.equal(get("loc_full", 0), 1, "repaired: full scale again")
-- 40 degrees: none, X-Plane's signal or not
place(40, 10)
rt:set(RI .. "nav1_display_horizontal", 1)
frames(0.2)
T.check(get("loc_lost", 0) == 1 and get("loc_full", 0) == 0, "40 degrees: no localizer")

-- the bridge reaches NAV 2's 111.90 (34L's: 337 x 360 + 329.622 at its
-- antenna 35.77875 140.365133): the airplane south of 16R's localizer is
-- on 34L's approach, nearly on its course
rt:set(STN .. "freq", 1, 11190)
rt:set(STN .. "lat", 1, 35.77875)
rt:set(STN .. "lon", 1, 140.365133)
rt:set(STN .. "crs", 1, 329.622)
local lat, lon = at(180, 8)
rt:set("sim/flightmodel/position/latitude", lat)
rt:set("sim/flightmodel/position/longitude", lon)
frames(0.3)
T.check(get("dist_nm", 1) > 10 and math.abs(get("off_deg", 1)) < 2,
    string.format("NAV 2's 34L: %.1f NM, %.2f degrees", get("dist_nm", 1), get("off_deg", 1)))
T.equal(get("loc_lost", 1), 0, "NAV 2 on 34L's course: X-Plane's localizer")
-- NAV 1 now behind 16R's antenna: X-Plane's localizer (the back course),
-- no glide slope
T.check(math.abs(get("off_deg", 0)) > 179, "NAV 1: behind 16R's antenna")
T.equal(get("loc_lost", 0), 0, "behind the antenna: X-Plane's localizer")
T.equal(get("gs_lost", 0), 1, "behind the antenna: no glide slope")

-- without the bridge (its datarefs not there: XTLua gives 0, not an array):
-- no Lua error (it would stop the plugin), X-Plane's signals as they are
local rt2 = xtlua.new()
rt2:load("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.xt.nav.lua")
rt2:set(RA .. "nav1_frequency_hz", 11150)
rt2:set(RA .. "nav1_power", 1)
rt2:set("sim/cockpit/electrical/avionics_on", 1)
rt2:set(RI .. "nav1_display_horizontal", 1)
rt2:set(RI .. "nav1_display_vertical", 1)
rt2:callout("flight_start")
local ok, err = pcall(function() for _ = 1, 60 do rt2:frame(1 / 30) end end)
T.check(ok, "without the bridge: no error (" .. tostring(err) .. ")")
T.equal(rt2:get(RX .. "loc_lost", 0), 0, "without the bridge: X-Plane's localizer")
T.equal(rt2:get(RX .. "gs_lost", 0), 0, "and its glide slope")
T.equal(rt2:get(RX .. "dist_nm", 0), -1, "no station: distance -1")

T.done()
