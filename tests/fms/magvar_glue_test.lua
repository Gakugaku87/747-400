-- Run from the repository root with LuaJIT: luajit tests/fms/magvar_glue_test.lua
-- (2026-12-15, the user's 「磁気偏差から始める」; notes/ATA-34-61-FMC.md §201)
-- the FMC's magnetic variation model in the FMS module as XTLua runs it
-- (tests/lib/xtlua.lua; B747.68.magvar_glue.lua): the nearest VOR's until
-- the FMS bridge's grid is ready, then the grid's at every point once it
-- fits X-Plane's own variation at the airplane; a grid the other way round
-- given up after ten reads, the nearest VOR's kept.
-- (2026-12-18, notes/ATA-34-61-FMC.md §215) the grid read as XTLua reads
-- another plugin's array (the mock's lagged array: an element's read gives
-- the value fetched after its read before, the first 0), at most 128
-- elements a frame (a read costs the whole array's length in XTLua: the
-- 16,380 at once took the module's frame 0.58 s at every load), in two
-- passes of 128 frames: the model in use after the second, with the grid's
-- values, not the first pass's zeros.
local T = dofile("tests/lib/check.lua")("magvar_glue")
local xtlua = dofile("tests/lib/xtlua.lua")
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"

local GRID, READY = "laminar/B747/fms/magvar/grid", "laminar/B747/fms/magvar/ready"
local STATE, HERE = "laminar/B747/fms/magvar/state", "laminar/B747/fms/magvar/here"
local N, CHUNK = 16380, 128
local PASS = math.ceil(N / CHUNK)       -- a pass's frames: 128
local CHECK = 61                        -- the 2-s check's wait at 30 frames a second, at most
-- a made-up field, degrees east (tests/fms/navdb_test.lua's)
local function field(lat, lon) return lat / 10 - lon / 20 end

-- the FMS module at RJAA (35.76N 140.39E, near the synthetic ZZV), or at
-- lat/lon, with X-Plane's variation there `west` (west positive, as its
-- dataref)
local function start(west, lat, lon)
    local rt = xtlua.new{types = {[GRID] = "array[16380]", [READY] = "number"}, lagged = {GRID}}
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
local function reads(rt) return rt.array_reads[GRID] or 0 end
-- frames one at a time until the state is `want`, at most `seconds`: the
-- frames taken (nil: not), and the most reads of the grid in one frame
local function until_state(rt, want, seconds)
    local most = 0
    for k = 1, math.floor(seconds * 30 + 0.5) do
        local r0 = reads(rt)
        rt:frame(1 / 30)
        most = math.max(most, reads(rt) - r0)
        if rt:get(STATE) == want then return k, most end
    end
    return nil, most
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
T.equal(reads(rt), 0, "not ready: the grid not read")
T.equal(var(fms, 35.2, 140.2), -7, "waiting: near ZZV, its -7 (7 west)")
T.equal(var(fms, -60, -100), nil, "waiting: far from any VOR, none (the airplane's then)")
fill(rt, field)
rt:set(READY, 1)
local k, most = until_state(rt, 1, 15)
T.check(k and k >= 2 * PASS and k <= 2 * PASS + CHECK,
    ("the grid ready and fitting X-Plane's at the airplane: in use after the two passes (%s frames; %d to %d)"):format(tostring(k), 2 * PASS, 2 * PASS + CHECK))
T.check(most <= CHUNK, ("at most %d of the grid's reads a frame (%d; all at once before: 16,380)"):format(CHUNK, most))
T.equal(reads(rt), 2 * N, "every element read twice: 32,760 reads")
T.near(rt:get(HERE), field(35.76, 140.39), 1e-3, "its variation at the airplane: the field's -3.44 east")
T.near(var(fms, 35.2, 140.2), field(35.2, 140.2), 1e-6, "near ZZV: the grid's -3.49, not the VOR's -7")
T.near(var(fms, -60, -100), field(-60, -100), 1e-6, "far from any VOR: the grid's -1 (the second pass's value, not the first's 0)")
T.near(fms.ns.B747_navdb.vmodel.v[1], field(-90, -180), 1e-6, "the first element the grid's (90S 180W: 4.5 east), not the first pass's 0")
T.near(fms.ns.B747_navdb.vmodel.v[N], field(90, 178), 1e-6, "the last element the grid's (90N 178E)")
frames(rt, 5)
T.equal(reads(rt), 2 * N, "in use: the grid not read again")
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

-- a grid of zeros when ready (refused: vmodel_ok), its values at the next
-- read: in use from then
rt, fms = start(3.44)
frames(rt, 4)
rt:set(READY, 1)
k = until_state(rt, 1, (2 * PASS + CHECK) / 30)
T.equal(k, nil, "a grid of zeros: not in use after the first read's two passes")
T.equal(var(fms, 35.2, 140.2), -7, "a grid of zeros: ZZV's -7 kept")
fill(rt, field)
k = until_state(rt, 1, 15)
T.check(k and k <= 2 * PASS + CHECK, ("its values at the next read: in use (%s frames)"):format(tostring(k)))
T.near(var(fms, 35.2, 140.2), field(35.2, 140.2), 1e-6, "then near ZZV: the grid's")

-- X-Plane's -3.44 (east) against the grid's -3.44 east: the other way round,
-- given up after ten reads, the nearest VOR's kept
rt, fms = start(-3.44)
frames(rt, 4)
fill(rt, field)
rt:set(READY, 1)
frames(rt, 10)
T.equal(rt:get(STATE), 0, "the grid the other way round: still trying after 10 s")
k, most = until_state(rt, -1, 10 * (2 * PASS + CHECK) / 30)
T.check(k ~= nil, "after ten reads: given up")
T.equal(reads(rt), 10 * 2 * N, "ten reads of two passes each")
T.check(most <= CHUNK, ("at most %d reads a frame while trying (%d)"):format(CHUNK, most))
T.equal(var(fms, 35.2, 140.2), -7, "given up: ZZV's -7 kept")
frames(rt, 5)
T.equal(reads(rt), 10 * 2 * N, "given up: the grid not read again")

-- a start outside the MAGVAR area (85N): X-Plane's variation there not
-- compared (the model unused there, the grid off near the magnetic poles),
-- only the grid's values: in use, the FMC's variation there none (true)
rt, fms = start(-40, 85, 0)
frames(rt, 4)
fill(rt, field)
rt:set(READY, 1)
k = until_state(rt, 1, 15)
T.check(k ~= nil, "85N, X-Plane's 40 east against the grid's 8.5: values only, in use")
T.equal(var(fms, 85, 0), nil, "85N: none (true)")
T.near(var(fms, 35.2, 140.2), field(35.2, 140.2), 1e-6, "near ZZV: the grid's")
T.done()
