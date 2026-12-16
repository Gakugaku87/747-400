-- Run from the repository root with LuaJIT: luajit tests/fms/nd_route_idents_test.lua
-- (2026-12-16) X-Plane's flight plan keeps the first six characters of a
-- waypoint's name (s521 in X-Plane: the ND showed N35E13 for the FMC's
-- reporting point N35E139): the FMS module as XTLua runs it
-- (tests/lib/xtlua.lua) gives the ND its own, whole names (FCOM p.1250
-- (11.31.16): a latitude/longitude waypoint's name is seven characters,
-- N47W008):
--  - the ND's active and next waypoints (laminar/B747/nd/current_waypoint,
--    next_waypoint: X-Plane's row's name before);
--  - each row's name where X-Plane cut it (laminar/B747/fms/route_idents,
--    for the ND module's map symbols; "" where X-Plane's is whole);
--  - PROGRESS 1's TO and NEXT names in columns 1-7, DTG, ETA and fuel where
--    they were (FCOM p.1371 (11.42.27)'s figure): before, "%-5s" and three
--    spaces, a seven-character name pushed the line to 26 columns.
-- The test plays X-Plane: xtlua/fms from the rows the FMC loaded
-- (nd_eta_pred_test's), the names cut to six characters as X-Plane does.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("nd_route_idents")
local xtlua = dofile("tests/lib/xtlua.lua")

local types = {["xtlua/loadtoFMS"] = "string", ["xtlua/fms"] = "string"}
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do types["sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n] = "string" end
end
local rt = xtlua.new{types = types}
local fms = rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},'
    .. '"PLANE":{"thrust_ref":"EPR","engines":"PW4056","model":"747-400"},'
    .. '"FMC":{"INIT":{"active":"","op_program":"TEST","drag_ff":"+0.0/-0.0"}}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/flightmodel/position/latitude", 35)
rt:set("sim/flightmodel/position/longitude", 140)
rt:set("sim/flightmodel/weight/m_total", 300000)
rt:set("sim/flightmodel/weight/m_fuel_total", 80000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
for _, v in ipairs({"V1", "Vr", "V2"}) do rt:set("laminar/B747/airspeed/" .. v, 999) end
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end
rt:set("sim/cockpit2/clock_timer/zulu_time_hours", 8)
rt:set("sim/cockpit2/clock_timer/zulu_time_minutes", 0)
rt:set("sim/cockpit2/clock_timer/zulu_time_seconds", 0)
rt:callout("flight_start")
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do rt:set("sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n, string.rep(" ", 24)) end
end
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
frames(4)

local K, LN = "laminar/B747/fms1/", "laminar/B747/fms3/"
local function line(n) return rt:get(string.format("%sLine%02d_L", LN, n)) end
local function key(k) rt:command(K .. k) frames(0.3) end
local function enter(text, lsk)
    for _ = 1, 30 do rt:command(K .. "key/clear") end
    for ch in text:gmatch(".") do
        rt:command(K .. (ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch))
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local function xpfms() return rt:get("xtlua/loadtoFMS") or "" end
-- X-Plane with the plan the FMC loaded last, each name cut to its first
-- six characters (X-Plane's flight plan's entries)
local function xplane(active)
    local out, k = {}, 0
    for t, ident, alt, lat, lon in xpfms():gmatch("\n(%d+) (%S+) %S+ (%S+) (%S+) (%S+)") do
        k = k + 1
        local id = ident:sub(1, 6)
        out[k] = string.format('[0,%d,0,0,%s,%s,"%s","%s",%s,%s]', t == "1" and 1 or 2048, lat, lon, id, id,
            alt, tostring(k == active))
    end
    rt:set("xtlua/fms", "[" .. table.concat(out, ",") .. "]")
    frames(0.2)
    return k
end
local ND_WPT, ND_NEXT = "laminar/B747/nd/current_waypoint", "laminar/B747/nd/next_waypoint"
local IDENTS = "laminar/B747/fms/route_idents"

-- the route ZZAA RW16R, DIRECT N35E141, DIRECT ALPHA, Z1 to CHARL, ZZBB;
-- ACTIVATE, EXEC
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZBB", "R1")
enter("16R", "L2")
key("func_key/next_pg")
enter("N35E141", "R1")
enter("ALPHA", "R2")
if line(1):find("SELECT DESIRED") then key("ls_key/L1") end   -- the nearer ALPHA
enter("Z1", "L3")
enter("CHARL", "R3")
key("ls_key/R6")                 -- ACTIVATE
key("key/execute")
frames(1.2)
T.check(xpfms():find("\n28 N35E141 "), "the FMC loads N35E141 whole (a latitude/longitude point)")
local n = xplane(1)
T.equal(n, 7, "X-Plane's plan: ZZAA RW16R N35E141 ALPHA BRAVO CHARL ZZBB")
frames(2.2)
T.check(rt:get("xtlua/fms"):find('"N35E14",'), "X-Plane's plan has N35E14 (six characters)")
T.check(fms.ns.B747_fmc_route.active, "the route active")
T.equal(rt:get("laminar/B747/autopilot/ap_monitor/fmscurrentIndex"), 3, "N35E141's row the current one")

-- the ND's active and next waypoints
T.equal(rt:get(ND_WPT), "N35E141", "the ND's active waypoint N35E141, the FMC's name (before: X-Plane's N35E14)")
T.equal(rt:get(ND_NEXT), "ALPHA", "then ALPHA")
-- the rows' names for the ND module's symbols
T.equal(rt:get(IDENTS), '["","","N35E141","","","",""]', "route_idents: N35E141 on its row, \"\" elsewhere")
local id = fms.ns.B747_fms_row_ident
T.equal(id(3, "N35E14"), "N35E141", "row 3's N35E14: the FMC's N35E141")
T.equal(id(3, "XXXXXX"), "XXXXXX", "a name that is not its start: X-Plane's (another plan's row)")
T.equal(id(3, "N35E1"), "N35E1", "under six characters: X-Plane's (not cut)")
T.equal(id(4, "ALPHA"), "ALPHA", "ALPHA's row: ALPHA")
T.equal(id(99, "N35E14"), "N35E14", "no such row: X-Plane's")

-- PROGRESS 1 on the ground without predictions (no CRZ ALT): the TO line's
-- name in columns 1-7, its DTG in 9-12 as a five-character name's
T.equal(fms.ns.B747_fms_preds(), nil, "no predictions yet")
key("func_key/prog")
local to, nx = line(5), line(7)
T.equal(to:sub(1, 8), "N35E141 ", "TO: N35E141 (before: N35E14): " .. to)
T.check(to:sub(9, 12):find("^ *%d+$"), "its DTG in columns 9-12: " .. to)
T.equal(#to, 24, "24 characters")
T.equal(nx:sub(1, 8), "ALPHA   ", "NEXT ALPHA: " .. nx)
T.check(nx:sub(9, 12):find("^ *%d+$"), "its DTG in columns 9-12 as before: " .. nx)
T.equal(#nx, 24, "24 characters")

-- with predictions (PERF INIT, CRZ ALT FL250): the same columns, the ETA
-- in 14-17 and the fuel in 20-24 (FCOM p.1371's figure)
key("func_key/index")
enter("220", "L3")
enter("100", "L5")
enter("10", "L4")
enter("FL250", "R1")
frames(11)
local pred = fms.ns.B747_fms_preds()
T.check(pred ~= nil and pred.pts[1] ~= nil, "the predictions")
key("func_key/prog")
to, nx = line(5), line(7)
T.equal(to:sub(1, 8), "N35E141 ", "with predictions TO N35E141: " .. to)
T.check(to:sub(9, 12):find("^ *%d+$") and to:sub(14, 17):find("^%d%d%d%d$") and to:sub(20, 24):find("^ *%d+%.%d$"),
    "DTG 9-12, ETA 14-17, fuel 20-24: " .. to)
T.equal(#to, 24, "24 characters (before: 26)")
T.check(nx:sub(1, 8) == "ALPHA   " and nx:sub(9, 12):find("^ *%d+$") and nx:sub(14, 17):find("^%d%d%d%d$"),
    "NEXT ALPHA in the same columns as before: " .. nx)
T.equal(#nx, 24, "24 characters")

-- a VECTORS leg's row next (FCOM p.1249: VECTORS; X-Plane keeps VECTOR):
-- the ND's next waypoint VECTORS with no ETA, as VECTOR was (and the
-- active waypoint's). The synthetic procedures have no vectors leg: the
-- test names ALPHA's row so in the FMC's map and in X-Plane's plan
local function upvalue(f, name)
    for i = 1, 255 do
        local un, uv = debug.getupvalue(f, i)
        if un == nil then return nil end
        if un == name then return uv end
    end
end
local map = upvalue(fms.ns.B747_fms_row_ident, "routeMap")
T.check(map ~= nil and map.ident[4] == "ALPHA", "the FMC's map: row 4 ALPHA")
T.check(rt:get("laminar/B747/nd/next_waypoint_eta"):find("^%d%d%d%d%.%dz$"), "ALPHA's ETA with predictions: " .. rt:get("laminar/B747/nd/next_waypoint_eta"))
local savedJSON = rt:get("xtlua/fms")
-- the row with a predicted time (the FMC gives none for a row whose name
-- is not its leg's): no ETA for VECTORS all the same
local realPredT = fms.ns.B747_fms_row_pred_t
fms.ns.B747_fms_row_pred_t = function(k, past) if k == 4 then return 600 end return realPredT(k, past) end
map.ident[4] = "VECTORS"
rt:set("xtlua/fms", (savedJSON:gsub('"ALPHA","ALPHA"', '"VECTOR","VECTOR"', 1)))
frames(1.2)
T.equal(rt:get(ND_NEXT), "VECTORS", "VECTORS next (before: X-Plane's VECTOR)")
T.equal(rt:get("laminar/B747/nd/next_waypoint_eta"), "------Z", "no ETA, as VECTOR had")
fms.ns.B747_fms_row_pred_t = realPredT
map.ident[4] = "ALPHA"
rt:set("xtlua/fms", savedJSON)
frames(1.2)
T.equal(rt:get(ND_NEXT), "ALPHA", "ALPHA again")

-- X-Plane's plan empty: route_idents "[]" (XTLua does not pass a string
-- turning "")
rt:set("xtlua/fms", "[]")
frames(1.2)
T.equal(rt:get(IDENTS), "[]", "X-Plane's plan empty: []")
T.done()
