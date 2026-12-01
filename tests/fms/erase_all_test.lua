-- Run from the repository root with LuaJIT: luajit tests/fms/erase_all_test.lua
-- (2026-12-01, MOD audit 1-7) The RTE HOLD and RTE DATA pages' ERASE
-- erases every pending modification, as the other pages' ERASE (the
-- route's, the VNAV pages', ENG OUT's and RTA's: FMSPG p.160 (3.4-31),
-- p.132 (3.4-3), p.182 (3.4-53); ATA34_2 p.553 (34-61 p.127), p.578),
-- as XTLua runs the FMS module (tests/lib/xtlua.lua), on the synthetic
-- CIFP of ZZAA, in the cruise at FL310 with ENG OUT> pending. Before, the
-- route's modification alone: ENG OUT's stayed, the EXEC light on. The
-- RTE HOLD page after its ERASE: the hold shown (FCOM p.1418 item 6: NEXT
-- HOLD), or the RTE LEGS page when that hold went with the modification
-- (FMSPG p.160).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("erase_all")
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
local function eo_mod() return P.B747_fms_eo().mod end

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL310 (250 t); the
-- route ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA; ALPHA1
-- by DELTA to the ILS 16R (its missed approach's hold); ACTIVATE and EXEC
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL310", "R1")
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
-- in the cruise at FL310
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 31000)
rt:set("laminar/B747/autopilot/heading/altitude_dial_ft", 31000)
frames(11)
T.check(st.active and #R.holds(st.rte) >= 1, "the route active, a hold in it (the missed approach's)")
local holds0 = #R.holds(st.rte)

-- ENG OUT> (the VNAV CRZ page's 5R): its modification pending
local function eng_out()
    key("func_key/des")
    key("ls_key/R5")
    frames(0.5)
end
eng_out()
T.check(eo_mod() == "ENG OUT" and exec_light() == 1, "ENG OUT>: its modification pending, EXEC lit: " .. tostring(eo_mod()))

-- HOLD AT DELTA (the HOLD key, NEXT HOLD: RTE LEGS HOLD AT): MOD RTE 1 HOLD
key("func_key/dep_arr")
if line(1):find("RTE 1 HOLD") then key("ls_key/L6") end
T.check(line(12) == "--------       ---------", "RTE LEGS HOLD AT: " .. line(1))
enter("DELTA", "L6")
T.check(line(1):find("MOD RTE 1 HOLD") and line(3):find("^DELTA"), "HOLD AT DELTA: MOD RTE 1 HOLD: " .. line(1) .. "|" .. line(3))
T.check(st.mod ~= nil and #R.holds(st.mod) == holds0 + 1, "the route's modification: a new hold")
T.equal(line(13):sub(1, 6), "<ERASE", "<ERASE at 6L")
-- ERASE: both modifications gone, the EXEC light off; DELTA's hold gone
-- with them: the RTE LEGS page (FMSPG p.160; before, RTE LEGS HOLD AT)
key("ls_key/L6")
T.check(st.mod == nil, "ERASE: the route's modification gone")
T.check(eo_mod() == nil, "and ENG OUT's (FMSPG p.160: any vertical and/or lateral; before, it stayed)")
T.check(exec_light() == 0, "the EXEC light off (before, on)")
T.check(line(1):find("ACT RTE 1 LEGS") and line(12) ~= "--------       ---------", "the hold gone with it: ACT RTE 1 LEGS (FMSPG p.160): " .. line(1))

-- a change to the route's hold (its LEG TIME) with ENG OUT> pending: ERASE
-- leaves its page (ACT, NEXT HOLD: FCOM p.1418 item 6)
eng_out()
key("func_key/dep_arr")
T.check(line(1):find("ACT RTE 1 HOLD"), "the HOLD key: the route's hold: " .. line(1))
local fix, time0 = line(3):match("^(%S+)"), line(9):match("^(%S+)")
enter("2", "L4")
T.check(line(1):find("MOD RTE 1 HOLD") and line(9):find("^2%.0"), "LEG TIME 2.0: MOD RTE 1 HOLD: " .. line(9))
T.check(eo_mod() == "ENG OUT", "(ENG OUT pending)")
key("ls_key/L6")
T.check(st.mod == nil and eo_mod() == nil and exec_light() == 0, "ERASE: none pending, EXEC off")
T.check(line(1):find("ACT RTE 1 HOLD") and line(3):match("^(%S+)") == fix, "the same hold's page, ACT: " .. line(1) .. "|" .. line(3))
T.check(line(13):find("^<NEXT HOLD"), "<NEXT HOLD (FCOM p.1418 item 6): " .. line(13))
T.check(line(9):match("^(%S+)") == time0 and time0 ~= "2.0", "LEG TIME back to " .. tostring(time0) .. ": " .. line(9))

-- RTE DATA: DIRECT TO DELTA and ENG OUT> on the right CDU; its ERASE
key("func_key/legs")
key("ls_key/R6")
T.check(line(1):find("ACT RTE 1 DATA"), "ACT RTE 1 DATA: " .. line(1))
keyR("func_key/des")
keyR("ls_key/R5")
keyR("func_key/legs")
enterR("DELTA", "L1")
frames(0.5)
T.check(st.mod ~= nil and eo_mod() == "ENG OUT", "DIRECT TO DELTA and ENG OUT> pending (right CDU)")
T.check(line(1):find("MOD RTE 1 DATA") and line(13):find("^<ERASE"), "MOD RTE 1 DATA, <ERASE: " .. line(13))
key("ls_key/L6")
T.check(st.mod == nil and eo_mod() == nil and exec_light() == 0, "RTE DATA's ERASE: none pending, EXEC off (before, ENG OUT's stayed)")
T.check(line(1):find("ACT RTE 1 DATA"), "ACT RTE 1 DATA: " .. line(1))

T.done()
