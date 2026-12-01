-- Run from the repository root with LuaJIT: luajit tests/fms/progress_last_test.lua
-- (2026-12-01, the MOD audit 2-8) PROGRESS 1's LAST line with its altitude
-- in the FMS module as XTLua runs it (tests/lib/xtlua.lua): the waypoint
-- passed last (waypoint_eta_display: X-Plane's plan's current row moving
-- on), its altitude then in columns 8-12 (FCOM p.1371 (11.42.27)'s figure:
-- "CYN    FL244 1332Z  53.8"; p.1374 (11.42.30) and the text: "last
-- waypoint identifier and altitude (ALT)"), FLXXX above the transition
-- altitude, the descent's transition level when passed in the descent,
-- else feet to the nearest 10 (estimate); blank before one is passed.
-- Before, no altitude (the line's name, ATA and fuel only).
local T = dofile("tests/lib/check.lua")("progress_last")
local xtlua = dofile("tests/lib/xtlua.lua")

local types = {["xtlua/fms"] = "string"}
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
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/flightmodel/position/latitude", 35)
rt:set("sim/flightmodel/position/longitude", 140)
rt:set("sim/flightmodel/weight/m_total", 250000)
rt:set("sim/flightmodel/weight/m_fuel_total", 40000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 24420)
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
local function small(n) return rt:get(string.format("%sLine%02d_S", LN, n)) end
local function key(k) rt:command(K .. k) frames(0.3) end
local CUR = "laminar/B747/autopilot/ap_monitor/fmscurrentIndex"
local ALT = "sim/cockpit2/gauges/indicators/altitude_ft_pilot"

-- X-Plane's plan as xtlua/fms has it: rows {.., lat (5), lon (6), .., ident (8)}
local function row(ident, lat, lon) return string.format('[1,0,0,0,%f,%f,0,"%s",0,false]', lat, lon, ident) end
rt:set("xtlua/fms", "[" .. table.concat({row("ZZAA", 35, 140), row("CYN", 35.2, 140.2), row("ENO", 35.4, 140.4),
    row("GVE", 35.6, 140.6), row("ZZBB", 35.8, 140.8)}, ",") .. "]")
rt:set(CUR, 2)
frames(1)
key("func_key/prog")
T.check(small(1):find("1/"), "PROGRESS 1: " .. small(1))
T.check(small(3):find("^%-%-%-%-%-") and small(3):sub(8, 12) == "     ", "no waypoint passed: no altitude: " .. small(3))
-- CYN passed at 24,420 ft (the transition altitude 18,000: FL244)
rt:set(CUR, 3)
frames(1)
key("func_key/prog")
T.equal(small(3):sub(1, 12), "CYN    FL244", "LAST CYN FL244 in columns 8-12 (FCOM p.1371's figure; before, no altitude): " .. small(3))
T.check(small(3):sub(14, 18):find("^[%d%-][%d%-][%d%-][%d%-]z$") and small(3):sub(20, 24):find("%d%.%d$"),
    "ATA (columns 14-18) and fuel (20-24) where they were: " .. small(3))
T.equal(#small(3), 24, "24 characters")
T.equal(small(2), " LAST   ALT   ATA   FUEL", "the labels as before")
-- the airplane higher now: LAST's altitude the one where CYN was passed
rt:set(ALT, 31000)
frames(1)
key("func_key/prog")
T.equal(small(3):sub(1, 12), "CYN    FL244", "later at FL310: still FL244 (where it was passed)")
-- below the transition altitude: feet to the nearest 10 (estimate)
rt:set(ALT, 12344)
rt:set(CUR, 4)
frames(1)
key("func_key/prog")
T.equal(small(3):sub(1, 12), "ENO    12340", "ENO passed at 12,344 ft: 12340: " .. small(3))
-- passed in the descent: the transition level (here 10,000) decides
local realPhase, realTl = fms.ns.B747_fms_vnav_phase, fms.ns.B747_fms_trans_lvl
fms.ns.B747_fms_vnav_phase = function() return "DES" end
fms.ns.B747_fms_trans_lvl = function() return 10000 end
rt:set(ALT, 11050)
rt:set(CUR, 5)
frames(1)
key("func_key/prog")
T.equal(small(3):sub(1, 12), "GVE    FL111", "GVE passed in the descent at 11,050 ft above TRANS LVL 10,000: FL111: " .. small(3))
fms.ns.B747_fms_vnav_phase, fms.ns.B747_fms_trans_lvl = realPhase, realTl
T.done()
