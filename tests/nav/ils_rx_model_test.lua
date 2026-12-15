-- Run from the repository root with LuaJIT: luajit tests/nav/ils_rx_model_test.lua
-- (2026-12-15, the user's 「ILS に進む」) the ILS receivers' signal in space
-- (plugins/xtlua/scripts/B747.34.xt.nav/B747.34.ils_rx_model.lua; notes/
-- ATA-34.md §26): ICAO Annex 10 Vol I's coverage (3.1.3.3.1, 3.1.3.7.4,
-- 3.1.5.3.1) over X-Plane's signals at RJAA 16R's localizer (IKF 111.50,
-- 149.622 true), the points of the 2026-11-25 run east of its course
-- (ils_sector_edge: X-Plane's signal to 17.6 degrees, none from 19.4) and of
-- s425 (its glide slope 24 degrees off); the acquisition's waits.
local T = dofile("tests/lib/check.lua")("ils_rx_model")
local R = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.ils_rx_model.lua")

local LAT, LON, CRS = 35.739652778, 140.393380556, 149.622
local D2R = math.pi / 180

-- the point `nm` from (lat, lon) on true bearing `brg`
local function dest(lat, lon, brg, nm)
    local p1, l1, b, d = lat * D2R, lon * D2R, brg * D2R, nm / R.NM_PER_RAD
    local p2 = math.asin(math.sin(p1) * math.cos(d) + math.cos(p1) * math.sin(d) * math.cos(b))
    local l2 = l1 + math.atan2(math.sin(b) * math.sin(d) * math.cos(p1), math.cos(d) - math.sin(p1) * math.sin(p2))
    return p2 / D2R, l2 / D2R
end
-- the airplane `off` degrees off the front course (plus: left of it, east
-- here), `nm` from the antenna
local function at(off, nm) return dest(LAT, LON, CRS + 180 + off, nm) end

-- the inputs: X-Plane's signals up, its receiver on, the station known
local function inputs(lat, lon, o)
    local inp = R.inputs()
    inp.xp_loc, inp.xp_gs, inp.xp_on, inp.freq = true, true, true, 11150
    inp.stn, inp.stn_lat, inp.stn_lon, inp.stn_crs = true, LAT, LON, CRS
    inp.lat, inp.lon = lat, lon
    for k, v in pairs(o or {}) do inp[k] = v end
    return inp
end
-- a new receiver with these inputs for `seconds` (past the first
-- acquisition's wait), 20 frames a second
local function settle(inp, seconds)
    local s, out = R.new(), nil
    for k = 0, math.floor((seconds or 3) * 20) do out = R.update(s, inp, k * 0.05) end
    return out, s
end
local function case(off, nm, o)
    local lat, lon = at(off, nm)
    return settle(inputs(lat, lon, o))
end

-- the geometry
local lat, lon = at(0, 15)
local off, dist = R.geometry(lat, lon, LAT, LON, CRS)
T.near(off, 0, 0.01, "on the centre line 15 NM out: 0 degrees")
T.near(dist, 15, 0.01, "on the centre line 15 NM out: 15 NM")
lat, lon = at(20, 15)
T.near((R.geometry(lat, lon, LAT, LON, CRS)), 20, 0.01, "east of it: plus (X-Plane's dots plus)")
lat, lon = at(-20, 15)
T.near((R.geometry(lat, lon, LAT, LON, CRS)), -20, 0.01, "west of it: minus")
lat, lon = dest(LAT, LON, CRS, 3)
T.near(math.abs((R.geometry(lat, lon, LAT, LON, CRS))), 180, 0.01, "behind the antenna: 180")

-- the localizer within 10 degrees to 25 NM: X-Plane's signal and needle
local out = case(0, 15)
T.check(not out.loc_lost and out.loc_full == 0, "on the course 15 NM out: X-Plane's localizer")
T.check(not out.gs_lost, "on the course: X-Plane's glide slope")
out = case(9.70, 15.22)
T.check(not out.loc_lost and out.loc_full == 0, "the run's 9.7 degrees: X-Plane's (its 2.5 dots)")
T.check(out.gs_lost, "9.7 degrees: past the glide slope's 8")
out = case(5, 24.5)
T.check(not out.loc_lost, "5 degrees 24.5 NM: X-Plane's")
out = case(5, 25.5)
T.check(out.loc_lost, "5 degrees 25.5 NM: past 25 NM, none")
out = case(0, 15, {xp_loc = false})
T.check(out.loc_lost and out.loc_full == 0, "on the course, X-Plane's signal away: none")

-- 10 to 35 degrees to 17 NM: full scale, X-Plane's signal or not
out = case(11.84, 15.34)
T.check(not out.loc_lost and out.loc_full == 1, "the run's 11.8 degrees east: full scale plus")
out = case(19.41, 15.94, {xp_loc = false})
T.check(not out.loc_lost and out.loc_full == 1, "the run's 19.4 degrees, X-Plane's signal gone: still full scale plus")
out = case(-15, 10, {xp_loc = false})
T.check(not out.loc_lost and out.loc_full == -1, "15 degrees west, no X-Plane signal: full scale minus")
out = case(34, 16.5, {xp_loc = false})
T.check(not out.loc_lost and out.loc_full == 1, "34 degrees 16.5 NM: full scale")
out = case(34.97, 18.41, {xp_loc = false})
T.check(out.loc_lost and out.loc_full == 0, "the run's 35.0 degrees 18.4 NM: past 17 NM, none")
out = case(12, 20)
T.check(out.loc_lost and out.loc_full == 0, "12 degrees 20 NM: past 17 NM, none even with X-Plane's")
out = case(36.28, 16)
T.check(out.loc_lost and out.loc_full == 0, "36.3 degrees: past 35, none")
out = case(60, 5)
T.check(out.loc_lost and out.gs_lost, "60 degrees 5 NM, X-Plane's signals up: neither")
out = case(15, 10, {xp_loc = false, xp_on = false})
T.check(out.loc_lost and out.loc_full == 0, "full scale's area, X-Plane's receiver off or failed: none")
T.check(out.gs_lost, "15 degrees: no glide slope")

-- behind the antenna: X-Plane's localizer (the back course), no glide
-- slope (in s509 the AFDS captured X-Plane's 3.3 NM behind 16R's localizer)
lat, lon = dest(LAT, LON, CRS, 5)
out = settle(inputs(lat, lon))
T.check(not out.loc_lost and out.loc_full == 0, "behind the antenna: X-Plane's localizer")
T.check(out.gs_lost, "behind the antenna: no glide slope, X-Plane's there or not")
out = settle(inputs(lat, lon, {xp_loc = false, xp_gs = false}))
T.check(out.loc_lost and out.gs_lost, "behind, X-Plane's away: neither")

-- the glide slope within 8 degrees
out = case(7.9, 8)
T.check(not out.gs_lost, "7.9 degrees: X-Plane's glide slope")
out = case(8.1, 8)
T.check(out.gs_lost, "8.1 degrees: none")
out = case(-24, 3.3)
T.check(out.gs_lost, "s425's 24 degrees off 3.3 NM: no glide slope (X-Plane's had no flag)")
out = case(0, 8, {xp_gs = false})
T.check(out.gs_lost, "on the course, X-Plane's glide slope flagged: none")

-- no station known: X-Plane's as they are
out = settle(inputs(35.9, 140.2, {stn = false}))
T.check(not out.loc_lost and not out.gs_lost and out.loc_full == 0, "no station: X-Plane's signals")
T.check(out.off == 0 and out.dist == -1, "no station: off 0, distance -1")
out = settle(inputs(35.9, 140.2, {stn = false, xp_loc = false}))
T.check(out.loc_lost, "no station, X-Plane's away: none")

-- the acquisition: the first signal waits ACQ_S
lat, lon = at(0, 10)
local inp = inputs(lat, lon)
local s = R.new()
local function step(t) return R.update(s, inp, t) end
T.check(step(0).loc_lost, "the first frame: waiting")
T.check(step(1.45).loc_lost and step(1.45).gs_lost, "1.45 s: still waiting")
T.check(not step(1.5).loc_lost and not step(1.5).gs_lost, "1.5 s: the localizer and glide slope")
-- a 0.5 s flicker: no wait
inp.xp_loc = false
T.check(step(5.0).loc_lost, "X-Plane's signal away: none at once")
inp.xp_loc = true
T.check(not step(5.5).loc_lost, "back after 0.5 s: at once (the AFDS confirms losses over 1 s)")
-- a 1.2 s loss: waits again
inp.xp_loc = false
step(10.0)
inp.xp_loc = true
T.check(step(11.2).loc_lost, "back after 1.2 s: waiting (X-Plane's needle coming from 0)")
T.check(step(12.65).loc_lost, "1.45 s after: still waiting")
T.check(not step(12.7).loc_lost, "1.5 s after: the localizer")
T.check(not step(12.7).gs_lost, "the glide slope not lost meanwhile")
-- a new frequency: both wait
inp.freq = 11190
T.check(step(20.0).loc_lost and step(20.0).gs_lost, "a new frequency: waiting")
T.check(not step(21.5).loc_lost and not step(21.5).gs_lost, "1.5 s after: both")
-- in the full scale's area too
lat, lon = at(15, 10)
inp.lat, inp.lon = lat, lon
T.check(step(22.0).loc_full == 1, "15 degrees: full scale")
inp.freq = 11150
T.check(step(23.0).loc_lost and step(23.0).loc_full == 0, "a new frequency at 15 degrees: waiting")
T.check(step(24.5).loc_full == 1, "1.5 s after: full scale")

-- s425's return toward the course (2026-11-24): X-Plane's signal back at
-- its sector's edge with its needle from 0; full scale until 10 degrees,
-- X-Plane's needle (at its full scale there) after
inp = inputs(at(22, 15))
inp.xp_loc = false
s = R.new()
out = step(0)
T.check(out.loc_full == 1, "22 degrees, X-Plane's signal away: full scale")
inp.lat, inp.lon = at(19, 15)
inp.xp_loc = true
out = step(0.1)
T.check(not out.loc_lost and out.loc_full == 1, "19 degrees, X-Plane's back (its needle from 0): still full scale")
inp.lat, inp.lon = at(9, 15)
out = step(3)
T.check(not out.loc_lost and out.loc_full == 0, "9 degrees, 3 s later: X-Plane's needle")

T.done()
