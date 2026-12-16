-- Run from the repository root with LuaJIT: luajit tests/displays/nd_route_wpts_test.lua
-- (2026-12-01; the MOD audit's 4-1 and 4-3, the ND: notes/ATA-34-61-FMC.md)
-- The ND module (plugins/xtlua_nd/scripts/B747.61.xt.nd/B747.61.xt.nd.lua)
-- as XTLua runs it (tests/lib/xtlua.lua):
--  - the route waypoints X-Plane's flight plan lacks, the FMC's
--    laminar/B747/fms/nd_wpts ([latitude, longitude, "identifier", kind]):
--    a waypoint of the active route's modification (kind 1) in the waypoint
--    symbol (icon 5) with its name in white (FCOM p.1251 (11.31.17):
--    modified waypoints display in white; FMSPG p.50 (2-38)'s figure), one
--    of the other, inactive route (kind 2) the same (its colour: estimate),
--    in MAP, MAP CTR and PLAN (FCOM p.1148 (10.40.40)), once by its name;
--  - PLAN's centre the FMC's position (laminar/B747/fms/plan_ctr_pos)
--    before its row in X-Plane's flight plan (FCOM p.1333 (11.41.9) items
--    9-10; FMSPG p.124 (3.3-15)).
local T = dofile("tests/lib/check.lua")("nd_route_wpts")
local xtlua = dofile("tests/lib/xtlua.lua")

local WPTS, POS, ROW = "laminar/B747/fms/nd_wpts", "laminar/B747/fms/plan_ctr_pos", "laminar/B747/fms/plan_ctr_row"
-- X-Plane's flight plan (xtlua/fms: [5] latitude, [6] longitude, [8] the
-- identifier): AAA behind, BBB 30 NM north (the active waypoint), CCC 60 NM
local ROUTE = '[[0,512,0,0,34.9,140.0,"AAA","AAA",0,false],[0,512,0,0,35.5,140.0,"BBB","BBB",12000,true],'
    .. '[0,512,0,0,36.0,140.0,"CCC","CCC",35000,false]]'
local function start(opts)
    local rt = xtlua.new(opts)
    local nd = rt:load("plugins/xtlua_nd/scripts/B747.61.xt.nd/B747.61.xt.nd.lua")
    rt:set("laminar/B747/debug/nd", -2)     -- the symbols, not the navigation data files (none here)
    rt:set("sim/version/xplane_internal_version", 121000)             -- X-Plane 12: the F/O's own map mode
    rt:set("sim/flightmodel/position/latitude", 35.0)
    rt:set("sim/flightmodel/position/longitude", 140.0)
    rt:set("sim/cockpit2/EFIS/map_mode", 2)
    rt:set("sim/cockpit2/EFIS/map_mode_copilot", 2)
    rt:set("laminar/B747/nd/mode/capt/sel_dial_pos", 2)               -- MAP
    rt:set("laminar/B747/nd/mode/fo/sel_dial_pos", 2)
    rt:set("laminar/B747/nd/range/capt/sel_dial_pos", 3)              -- 80 NM
    rt:set("laminar/B747/nd/range/fo/sel_dial_pos", 1)                -- 20 NM
    rt:set("laminar/B747/pfd/capt/irs", 1)
    rt:set("laminar/B747/pfd/fo/irs", 1)
    rt:set("laminar/B747/autopilot/ap_monitor/fmscurrentIndex", 2)
    rt:set("xtlua/fms", ROUTE)
    rt:callout("flight_start")
    nd.ns.decodeFlightPlan()
    return rt, nd
end
local function run(rt, seconds) for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end end
-- the slot showing a name on a side ("capt", "fo"): its index, its text's
-- colour and its symbol, or nil
local function slot(rt, side, text)
    local C = "laminar/B747/nd/" .. side .. "/text/"
    for n = 0, 59 do
        if rt:get(C .. "show", n) < 0.5 then return nil end
        for _, c in ipairs({"whitetext", "bluetext", "redtext", "greentext"}) do
            if rt:get(C .. c .. n) == text then return n, c, rt:get(C .. "icon", n) end
        end
    end
    return nil
end
local function count(rt, side, text)
    local C, k = "laminar/B747/nd/" .. side .. "/text/", 0
    for n = 0, 59 do
        if rt:get(C .. "show", n) < 0.5 then break end
        for _, c in ipairs({"whitetext", "bluetext", "redtext", "greentext"}) do
            if rt:get(C .. c .. n) == text then k = k + 1 end
        end
    end
    return k
end

local rt = start()
run(rt, 0.5)
T.check(slot(rt, "capt", "BBB") ~= nil, "the flight plan's BBB as before")
T.equal(slot(rt, "capt", "MODWP"), nil, "no modification's waypoint yet")

-- the FMC's: MODWP 15 NM north-east (the modification's), RTE2W 45 NM
-- north (the other route's), FARWP 200 NM away, BBB again (X-Plane's flight
-- plan shows it already)
rt:set(WPTS, '[[35.2,140.15,"MODWP",1],[35.75,140.0,"RTE2W",2],[38.3,140.0,"FARWP",1],[35.5,140.0,"BBB",1]]')
run(rt, 0.5)
local n, c, icon = slot(rt, "capt", "MODWP")
T.check(n ~= nil, "MAP: the modification's waypoint drawn (before: none, the white dashes' corner alone)")
T.equal(c, "whitetext", "its name in white (FCOM p.1251 (11.31.17): modified waypoints display in white)")
T.equal(icon, 5, "in the waypoint symbol (icon 5: FMSPG p.50 (2-38)'s figure)")
n, c, icon = slot(rt, "capt", "RTE2W")
T.check(n ~= nil and c == "whitetext" and icon == 5, "the other route's waypoint: the waypoint symbol and its name (white: estimate)")
T.equal(slot(rt, "capt", "FARWP"), nil, "beyond the range: none")
T.equal(count(rt, "capt", "BBB"), 1, "a name the flight plan shows already: once")
local _, cb = slot(rt, "capt", "BBB")
T.equal(cb, "redtext", "the flight plan's own (the active waypoint, magenta)")
T.check(slot(rt, "fo", "MODWP") ~= nil, "the F/O's ND at 20 NM: the modification's waypoint 15 NM away")
T.equal(slot(rt, "fo", "RTE2W"), nil, "not the one 45 NM away")
-- the first slots' route data lines stay the flight plan's
T.equal(rt:get("laminar/B747/nd/capt/text/rdata_color", n), 0, "no route data on it (not X-Plane's flight plan's)")

-- MAP CTR, PLAN (FCOM p.1148: the route's waypoints in MAP, MAP CTR and
-- PLAN); not VOR
rt:set("laminar/B747/nd/capt/centred", 1)
run(rt, 0.5)
T.check(slot(rt, "capt", "MODWP") ~= nil, "MAP CTR: drawn")
rt:set("laminar/B747/nd/capt/centred", 0)
rt:set("laminar/B747/nd/mode/capt/sel_dial_pos", 3)                   -- PLN
rt:set("sim/cockpit2/EFIS/map_mode", 4)
run(rt, 0.5)
T.check(slot(rt, "capt", "MODWP") ~= nil and slot(rt, "capt", "RTE2W") ~= nil, "PLAN: both drawn")
rt:set("laminar/B747/nd/mode/capt/sel_dial_pos", 1)                   -- VOR
rt:set("sim/cockpit2/EFIS/map_mode", 1)
run(rt, 0.5)
T.equal(slot(rt, "capt", "MODWP"), nil, "VOR: none")
rt:set("laminar/B747/nd/mode/capt/sel_dial_pos", 2)
rt:set("sim/cockpit2/EFIS/map_mode", 2)

-- the list emptied (ERASE, EXEC): gone; a string that does not decode or
-- an entry of another shape: none, the module still running
rt:set(WPTS, "[]")
run(rt, 0.5)
T.equal(slot(rt, "capt", "MODWP"), nil, "the list empty: gone")
T.check(slot(rt, "capt", "BBB") ~= nil, "the flight plan's stay")
rt:set(WPTS, '[[35.2,140.15,"MODWP",1],[35.3,')
run(rt, 0.5)
T.equal(slot(rt, "capt", "MODWP"), nil, "a string that does not decode: none")
rt:set(WPTS, '[[35.2,"x","BAD01",1],[35.2,140.15,7,1],7,[35.25,140.1,"GOOD1",1]]')
run(rt, 0.5)
T.check(slot(rt, "capt", "GOOD1") ~= nil and slot(rt, "capt", "BAD01") == nil, "entries of another shape left out, the others drawn")
T.check(slot(rt, "capt", "BBB") ~= nil, "the module still running")

-- PLAN's centre: the FMC's position before its row
local function view(k) return rt:get("laminar/B747/nd/line/view[" .. k .. "]") end
rt:set(WPTS, '[[35.2,140.15,"MODWP",1]]')
rt:set("laminar/B747/nd/mode/capt/sel_dial_pos", 3)                   -- PLN
rt:set("sim/cockpit2/EFIS/map_mode", 4)
rt:set(ROW, 3)
run(rt, 0.5)
T.equal(view(0), 3, "PLAN")
T.check(math.abs(view(1) - 36.0) < 1e-6 and math.abs(view(2) - 140.0) < 1e-6, "no position: the centre the row's (CCC), as before")
rt:set(POS, 1, 35.2)
rt:set(POS, 2, 140.15)
rt:set(POS, 0, 1)
run(rt, 0.2)
T.check(math.abs(view(1) - 35.2) < 1e-6 and math.abs(view(2) - 140.15) < 1e-6,
    "the FMC's centre position: PLAN centred on the modification's waypoint (FCOM p.1333 items 9-10; before, the row's)")
T.equal(view(5), 1, "the F/O's ND in MAP")
T.check(math.abs(view(6) - 35.0) < 1e-6 and math.abs(view(7) - 140.0) < 1e-6, "its centre the airplane")
run(rt, 0.5)
n = slot(rt, "capt", "MODWP")
T.check(n ~= nil, "the waypoint drawn")
T.near(rt:get("laminar/B747/nd/capt/text/distance", n), 0, 1e-3, "at the display's centre")
rt:set("sim/cockpit2/EFIS/map_mode_copilot", 4)
rt:set("laminar/B747/nd/mode/fo/sel_dial_pos", 3)
run(rt, 0.2)
T.check(math.abs(view(6) - 35.2) < 1e-6 and math.abs(view(7) - 140.15) < 1e-6, "the F/O's PLAN: the same centre (one for the FMC)")
-- a position not there yet (another plugin's dataref reads 0 at first):
-- not the equator's
rt:set(POS, 1, 0)
rt:set(POS, 2, 0)
run(rt, 0.2)
T.check(math.abs(view(1) - 36.0) < 1e-6 and math.abs(view(2) - 140.0) < 1e-6, "the position 0, 0: the row's")
rt:set(POS, 1, 35.2)
rt:set(POS, 2, 140.15)
rt:set(POS, 0, 0)
run(rt, 0.2)
T.check(math.abs(view(1) - 36.0) < 1e-6 and math.abs(view(2) - 140.0) < 1e-6, "the position off (a conditional leg's row): the row's")

-- as XTLua reads another plugin's string (a read gives the value of the
-- read before): drawn by the second pass of the symbols
local rl = start{lagged = {WPTS}}
run(rl, 0.5)
rl:set(WPTS, '[[35.2,140.15,"MODWP",1]]')
run(rl, 0.7)
T.check(slot(rl, "capt", "MODWP") ~= nil, "the FMC's string read a pass late: drawn")
rl:set(WPTS, "[]")
run(rl, 0.7)
T.equal(slot(rl, "capt", "MODWP"), nil, "and gone")

-- (2026-12-16) the FMC's names where X-Plane's flight plan cut them to six
-- characters (laminar/B747/fms/route_idents: one string a row of
-- xtlua/fms, "" where X-Plane's is whole; s521 in X-Plane: N35E13 for the
-- FMC's N35E139; FCOM p.1250 (11.31.16): seven characters, N47W008),
-- read a pass late as XTLua reads another plugin's string
local IDENTS = "laminar/B747/fms/route_idents"
local CUT = '[[0,512,0,0,34.9,140.0,"AAA","AAA",0,false],[0,512,0,0,35.5,140.0,"N35E14","N35E14",12000,true],'
    .. '[0,512,0,0,36.0,140.0,"CCC","CCC",35000,false]]'
local ri, ndi = start{lagged = {IDENTS}}
ri:set("xtlua/fms", CUT)
ndi.ns.decodeFlightPlan()
run(ri, 0.5)
T.check(slot(ri, "capt", "N35E14") ~= nil, "without the FMC's names: X-Plane's N35E14")
ri:set(IDENTS, '["","N35E140",""]')
run(ri, 0.7)
n, c = slot(ri, "capt", "N35E140")
T.check(n ~= nil, "the FMC's N35E140 on the ND (before: X-Plane's N35E14)")
T.equal(c, "redtext", "the active waypoint's colour (magenta) as before")
T.equal(slot(ri, "capt", "N35E14"), nil, "not N35E14")
T.check(slot(ri, "capt", "CCC") ~= nil, "the next row X-Plane's CCC")
-- a name X-Plane's does not start (the two plugins' plans a read apart):
-- X-Plane's
ri:set(IDENTS, '["","ZZZ0001",""]')
run(ri, 0.7)
T.check(slot(ri, "capt", "N35E14") ~= nil and slot(ri, "capt", "ZZZ0001") == nil, "a name X-Plane's does not start: X-Plane's")
-- a string that does not decode: X-Plane's, the module still running
ri:set(IDENTS, '["","N35E1')
run(ri, 0.7)
T.check(slot(ri, "capt", "N35E14") ~= nil, "a string that does not decode: X-Plane's")
ri:set(IDENTS, '["","N35E140",""]')
run(ri, 0.7)
T.check(slot(ri, "capt", "N35E140") ~= nil, "and the FMC's again")

T.done()
