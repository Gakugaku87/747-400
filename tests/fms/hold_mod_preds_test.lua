-- Run from the repository root with LuaJIT: luajit tests/fms/hold_mod_preds_test.lua
-- (2026-12-01, MOD audit 1-2, 1-3, 1-4) The holds' pages' predictions as
-- XTLua runs the FMS module (tests/lib/xtlua.lua), on the synthetic CIFP
-- of ZZAA:
--  - 1-2: RTE LEGS HOLD AT (the HOLD key without a hold, NEXT HOLD) shows
--    the waypoints' predictions as the LEGS page does (FCOM p.1414
--    (11.43.26)'s figure: .710/17000 on each line); before, none.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("hold_mod_preds")
local xtlua = dofile("tests/lib/xtlua.lua")

local types = {["xtlua/loadtoFMS"] = "string"}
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
rt:set("sim/flightmodel/weight/m_total", 250000)
rt:set("sim/flightmodel/weight/m_fuel_total", 40000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15 - 1.98 * 0.1)
for _, v in ipairs({"V1", "Vr", "V2"}) do rt:set("laminar/B747/airspeed/" .. v, 999) end
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end -- the FMCs' power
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
local function small(n) return rt:get(string.format("%sLine%02d_S", LN, n)) end
local function key(k) rt:command(K .. k) frames(0.3) end
local function enter(text, lsk)
    for _ = 1, 30 do rt:command(K .. "key/clear") end
    for ch in text:gmatch(".") do
        local k = ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local function lr(l, r) return l .. string.rep(" ", 24 - #l - #r) .. r end
local function exec_light() return rt:get("laminar/B747/fms/exec_light_pilot") end
local P = fms.ns
local st = P.B747_fmc_route
local KR = "laminar/B747/fms2/"
local function keyR(k) rt:command(KR .. k) frames(0.3) end
local function enterR(text, lsk)
    for ch in text:gmatch(".") do rt:command(KR .. "alphanum_key/" .. ch) end
    frames(0.1)
    keyR("ls_key/" .. lsk)
end
local R = P.B747_route_model
local function right(n) return (line(n):match("(%S+)%s*$")) end

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL100 (250 t); the
-- route ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA; ALPHA1
-- by DELTA to the ILS 16R (its missed approach's hold); ACTIVATE and EXEC
-- (mod_preds_test's)
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL100", "R1")
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZAA", "R1")
key("func_key/next_pg")
enter("ALPHA", "R1")
key("ls_key/L1")
enter("DELTA", "R2")
key("func_key/clb")
key("ls_key/L1")                 -- DEPARTURES
key("ls_key/L1")                 -- ZULU1
key("ls_key/R2")                 -- 34L
key("ls_key/L2")                 -- ALPHA
key("ls_key/L6")                 -- INDEX
key("ls_key/R2")                 -- ARRIVALS
key("ls_key/L1")                 -- ALPHA1
key("ls_key/L2")                 -- DELTA
key("ls_key/R1")                 -- ILS16R
key("func_key/fpln")
key("ls_key/R6")                 -- ACTIVATE
key("key/execute")
frames(11)
T.check(st.active and P.B747_fms_preds() ~= nil, "the route active, its predictions")

-- (1-2) RTE LEGS HOLD AT: the predictions as on ACT RTE 1 LEGS
key("func_key/legs")
local legsSmall = {}
for k = 1, 5 do legsSmall[k] = small(2 * k + 1) end
key("func_key/dep_arr")          -- HOLD
if line(1):find("RTE 1 HOLD") then key("ls_key/L6") end   -- NEXT HOLD
T.equal(line(12), "--------HOLD AT---------", "RTE LEGS HOLD AT: " .. line(1))
T.equal(line(13), lr("*****", "PPOS>"), "its boxes and PPOS> (FCOM p.1414)")
local n = 0
for k = 1, 5 do
    T.equal(small(2 * k + 1), legsSmall[k], "line " .. k .. ": the prediction as on ACT RTE 1 LEGS (before, none)")
    if legsSmall[k]:find("%d") then n = n + 1 end
end
T.check(n >= 3, "predictions on " .. n .. " lines (FCOM p.1414's figure: on each waypoint's)")

T.done()
