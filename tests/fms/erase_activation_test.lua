-- Run from the repository root with LuaJIT: luajit tests/fms/erase_activation_test.lua
-- (2026-12-01, MOD audit 1-5) ERASE at 6L of the RTE and LEGS pages with a
-- pending activation (ACTIVATE pushed, no EXEC yet), as XTLua runs the FMS
-- module (tests/lib/xtlua.lua), on the synthetic CIFP of ZZAA: FMSPG p.92
-- (3.2-32): after ACTIVATE the EXEC key lights and the ERASE prompt shows
-- at 6L, deleting the pending activation; p.120 (3.3-11)'s NOTE: the LEGS
-- pages' 6L ERASE with an activation or a modification pending. Before,
-- <RTE 2 and <RTE 2 LEGS until EXEC. RTE 2's own: its LEGS page's ERASE
-- drops RTE 2's activation, the active RTE 1 and its modification kept.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("erase_activation")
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

-- the route ZZAA to ZZBB, DIRECT ALPHA, Z1 to CHARL (hold_preds_test's)
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZBB", "R1")
key("func_key/next_pg")
enter("ALPHA", "R1")
key("ls_key/L1")
enter("Z1", "L2")
enter("CHARL", "R2")
T.check(not st.active and not st.activating and exec_light() == 0, "RTE 1 entered, inactive")
T.equal(line(13), lr("<RTE 2", "ACTIVATE>"), "<RTE 2 and ACTIVATE> before ACTIVATE")

-- ACTIVATE on the RTE page: EXEC lit, ERASE at 6L on the RTE and LEGS pages
key("ls_key/R6")
T.check(st.activating and exec_light() == 1, "ACTIVATE: the activation pending, EXEC lit (FMSPG p.92)")
T.check(line(13):find("^<ERASE"), "RTE 1 page 2: <ERASE at 6L (FMSPG p.92; before <RTE 2): " .. line(13))
key("func_key/prev_pg")
T.check(line(13):find("^<ERASE"), "RTE 1 page 1: <ERASE at 6L: " .. line(13))
key("func_key/legs")
T.check(line(1):find("RTE 1 LEGS"), "RTE 1 LEGS: " .. line(1))
T.check(line(13):find("^<ERASE"), "RTE 1 LEGS: <ERASE at 6L (FMSPG p.120's NOTE; before <RTE 2 LEGS): " .. line(13))
-- ERASE on the LEGS page: the activation gone, the EXEC light off
key("ls_key/L6")
T.check(not st.activating and not st.active and exec_light() == 0, "LEGS's ERASE: the activation dropped, EXEC off")
T.check(line(1):find("RTE 1 LEGS"), "still RTE 1 LEGS: " .. line(1))
T.equal(line(13), lr("<RTE 2 LEGS", "ACTIVATE>"), "<RTE 2 LEGS and ACTIVATE> again")
T.check(st.rte.dest and st.rte.dest.ident == "ZZBB" and #st.rte.legs > 2, "the route itself kept")
-- ACTIVATE on the LEGS page, ERASE on the RTE page
key("ls_key/R6")
T.check(st.activating and exec_light() == 1, "ACTIVATE> on RTE 1 LEGS: pending again")
T.check(line(13):find("^<ERASE"), "<ERASE at 6L")
key("func_key/fpln")
key("ls_key/L6")
T.check(not st.activating and exec_light() == 0, "the RTE page's ERASE: the activation dropped")
T.equal(line(13):sub(1, 6), "<RTE 2", "<RTE 2 again: " .. line(13))
-- ACTIVATE and EXEC: active, <RTE 2 (no modification)
key("ls_key/R6")
key("key/execute")
T.check(st.active and not st.activating and exec_light() == 0, "ACTIVATE and EXEC: RTE 1 active")
T.check(line(1):find("ACT RTE 1") and line(13):find("^<RTE 2"), "ACT RTE 1, <RTE 2: " .. line(13))

-- RTE 2: a copy of RTE 1 (RTE COPY), activated on its LEGS page; a change
-- to RTE 1 on the right CDU (its modification): RTE 2 LEGS's ERASE drops
-- RTE 2's activation alone (before, no ERASE there, and the LEGS pages'
-- rteerase took the active route)
key("ls_key/L5")                 -- <RTE COPY
local st2 = P.B747_fmc_route_num(2)
T.check(st2.rte.dest and st2.rte.dest.ident == "ZZBB" and not st2.active, "RTE COPY: RTE 2 a copy, inactive")
key("func_key/legs")
key("ls_key/L6")                 -- <RTE 2 LEGS
T.check(line(1):find("^%s+RTE 2 LEGS"), "RTE 2 LEGS: " .. line(1))
T.check(line(13):find("ACTIVATE>$"), "ACTIVATE> on the inactive RTE 2: " .. line(13))
key("ls_key/R6")
T.check(st2.activating and exec_light() == 1, "RTE 2 activated (pending)")
T.check(line(13):find("^<ERASE"), "RTE 2 LEGS: <ERASE at 6L: " .. line(13))
local KR = "laminar/B747/fms2/"
local function lineR(n) return rt:get(string.format("%sLine%02d_L", KR, n)) end
rt:command(KR .. "func_key/legs")
frames(0.3)
for ch in ("FL200"):gmatch(".") do rt:command(KR .. "alphanum_key/" .. ch) end
frames(0.1)
rt:command(KR .. "ls_key/R2")
frames(0.3)
T.check(st.mod ~= nil and lineR(1):find("MOD RTE 1 LEGS"), "the right CDU: a constraint, MOD RTE 1 LEGS: " .. lineR(1))
key("ls_key/L6")
T.check(not st2.activating and not st2.active, "RTE 2 LEGS's ERASE: RTE 2's activation dropped")
T.check(P.B747_fmc_route == st and st.active and st.mod ~= nil, "RTE 1 active, its modification kept (each route's ERASE its own)")
T.equal(line(13), lr("<RTE 1 LEGS", "ACTIVATE>"), "<RTE 1 LEGS and ACTIVATE> again on RTE 2 LEGS")
T.check(exec_light() == 1, "the EXEC light for RTE 1's modification")
rt:command(KR .. "ls_key/L6")
frames(0.3)
T.check(st.mod == nil and exec_light() == 0, "RTE 1's ERASE on the right CDU: none pending, EXEC off")

T.done()
