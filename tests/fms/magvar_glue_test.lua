-- Run from the repository root with LuaJIT: luajit tests/fms/magvar_glue_test.lua
-- (2026-12-15, the user's 「磁気偏差から始める」; notes/ATA-34-61-FMC.md §201)
-- the FMC's magnetic variation model in the FMS module as XTLua runs it
-- (tests/lib/xtlua.lua; B747.68.magvar_glue.lua): the nearest VOR's until
-- the FMS bridge's grid is ready, then the grid's at every point once it
-- fits X-Plane's own variation at the airplane; a grid the other way round
-- given up after ten reads, the nearest VOR's kept.
local T = dofile("tests/lib/check.lua")("magvar_glue")
local xtlua = dofile("tests/lib/xtlua.lua")
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"

local GRID, READY = "laminar/B747/fms/magvar/grid", "laminar/B747/fms/magvar/ready"
local STATE, HERE = "laminar/B747/fms/magvar/state", "laminar/B747/fms/magvar/here"
-- a made-up field, degrees east (tests/fms/navdb_test.lua's)
local function field(lat, lon) return lat / 10 - lon / 20 end

-- the FMS module at RJAA (35.76N 140.39E, near the synthetic ZZV), or at
-- lat/lon, with X-Plane's variation there `west` (west positive, as its
-- dataref)
local function start(west, lat, lon)
    local rt = xtlua.new{types = {[GRID] = "array[16380]", [READY] = "number"}}
    local fms = rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
    rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},"PLANE":{"thrust_ref":"EPR","engines":"PW4056"}}')
    rt:set("laminar/B747/newsimconfig", 1)
    rt:set("sim/operation/prefs/startup_running", 1)
    rt:set("sim/flightmodel/failures/onground_any", 1)
    rt:set("sim/flightmodel/weight/m_fuel_total", 100000)
    rt:set("sim/flightmodel/weight/m_total", 270000)
    rt:set("sim/flightmodel/position/latitude", lat or 35.76)
    rt:set("sim/flightmodel/position/longitude", lon or 140.39)
    rt:set("sim/flightmodel/position/magnetic_variation", west)
    rt:callout("flight_start")
    return rt, fms
end
local function frames(rt, seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function fill(rt, f)
    for r = 0, 90 do
        for c = 0, 179 do rt:set(GRID, r * 180 + c, f(-90 + 2 * r, -180 + 2 * c)) end
    end
end
-- the FMC's variation at a point (B747.68.navdb.lua's, as its pages ask)
local function var(fms, lat, lon)
    return fms.ns.B747_navdb.variation(fms.ns.B747_fmc_navdb, lat, lon)
end

-- X-Plane's 3.44 west at RJAA, the field's -3.4435 east there: fits
local rt, fms = start(3.44)
frames(rt, 4)
T.equal(rt:get(STATE), 0, "the bridge's grid not ready: waiting")
T.equal(var(fms, 35.2, 140.2), -7, "waiting: near ZZV, its -7 (7 west)")
T.equal(var(fms, -60, -100), nil, "waiting: far from any VOR, none (the airplane's then)")
fill(rt, field)
rt:set(READY, 1)
frames(rt, 5)
T.equal(rt:get(STATE), 1, "the grid ready and fitting X-Plane's at the airplane: in use")
T.near(rt:get(HERE), field(35.76, 140.39), 1e-3, "its variation at the airplane: the field's -3.44 east")
T.near(var(fms, 35.2, 140.2), field(35.2, 140.2), 1e-6, "near ZZV: the grid's -3.49, not the VOR's -7")
T.near(var(fms, -60, -100), field(-60, -100), 1e-6, "far from any VOR: the grid's -1")
T.near(var(fms, 0, 179), (field(0, 178) + field(0, -180)) / 2, 1e-6, "179E: between 178E and 180W")
rt:set("sim/flightmodel/position/latitude", 21.32)
rt:set("sim/flightmodel/position/longitude", -157.92)
frames(rt, 3)
T.near(rt:get(HERE), field(21.32, -157.92), 1e-3, "flown on to PHNL: the variation there")
-- the PPOS hold's course (the airplane's track as the FMC's courses): by the
-- model's variation inside the MAGVAR area, true outside it (FCOM p.1242)
rt:set("sim/flightmodel/position/hpath", 90)
T.near(fms.ns.B747_fmc_track_mag(), 90 - field(21.32, -157.92), 1e-6, "PHNL: the track 090 true, magnetic by the model's")
rt:set("sim/flightmodel/position/latitude", 85)
rt:set("sim/flightmodel/position/longitude", 0)
T.near(fms.ns.B747_fmc_track_mag(), 90, 1e-6, "85N (outside the MAGVAR area): true")

-- a grid ready at first as zeros (XTLua's first read of another plugin's
-- array), its values at the next read: in use from then
rt, fms = start(3.44)
frames(rt, 4)
rt:set(READY, 1)
frames(rt, 5)
T.equal(rt:get(STATE), 0, "a grid of zeros: not in use, waiting")
T.equal(var(fms, 35.2, 140.2), -7, "a grid of zeros: ZZV's -7 kept")
fill(rt, field)
frames(rt, 3)
T.equal(rt:get(STATE), 1, "its values at the next read: in use")

-- X-Plane's -3.44 (east) against the grid's -3.44 east: the other way round,
-- given up after ten reads (20 s), the nearest VOR's kept
rt, fms = start(-3.44)
frames(rt, 4)
fill(rt, field)
rt:set(READY, 1)
frames(rt, 10)
T.equal(rt:get(STATE), 0, "the grid the other way round: still trying after 10 s")
frames(rt, 15)
T.equal(rt:get(STATE), -1, "after ten reads: given up")
T.equal(var(fms, 35.2, 140.2), -7, "given up: ZZV's -7 kept")

-- a start outside the MAGVAR area (85N): X-Plane's variation there not
-- compared (the model unused there, the grid off near the magnetic poles),
-- only the grid's values: in use, the FMC's variation there none (true)
rt, fms = start(-40, 85, 0)
frames(rt, 4)
fill(rt, field)
rt:set(READY, 1)
frames(rt, 5)
T.equal(rt:get(STATE), 1, "85N, X-Plane's 40 east against the grid's 8.5: values only, in use")
T.equal(var(fms, 85, 0), nil, "85N: none (true)")
T.near(var(fms, 35.2, 140.2), field(35.2, 140.2), 1e-6, "near ZZV: the grid's")
T.done()
