-- Run from the repository root with LuaJIT: luajit tests/fms/mod_preds_test.lua
-- (2026-12-01; the user's flight: MOD RTE 1 LEGS after a DIRECT TO showed
-- no predictions) The active route's modification's own predictions
-- (B747_fms_mod_preds) as XTLua runs the FMS module (tests/lib/xtlua.lua),
-- on the synthetic CIFP of ZZAA: the MOD RTE LEGS page shows them in small
-- font (FCOM p.1333's figure: 285/ 9280), dashes while they are being
-- made (FMSPG p.125); PROGRESS's destination line titled MOD with the
-- modification's (FCOM p.1372 (11.42.28); FMSPG p.147), DEST again after
-- EXEC or ERASE; INTC CRS's line with 14 dashes (FCOM p.1333's figure).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("mod_preds")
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
    for ch in text:gmatch(".") do
        local k = ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local P = fms.ns

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL100 (250 t)
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL100", "R1")
-- the route: ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA;
-- ALPHA1 by DELTA to the ILS 16R; ACTIVATE and EXEC (pred_glue_test's)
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
local st = P.B747_fmc_route
T.check(st.active, "the route active")
local pred = P.B747_fms_preds()
T.check(pred ~= nil and pred.dest ~= nil, "the active route's predictions")
local m0, making0 = P.B747_fms_mod_preds()
T.check(m0 == nil and making0 == false, "no modification: none of its own, none being made")

-- the predictions' lines on a LEGS page (small font, the waypoints' lines)
local function pred_lines()
    local n = 0
    for k = 1, 5 do
        if small(2 * k + 1):find("%d/%s*[%dF]") or small(2 * k + 1):find("%d%s*$") then n = n + 1 end
    end
    return n
end
key("func_key/legs")
T.check(line(1):find("ACT RTE 1 LEGS"), "ACT RTE 1 LEGS: " .. line(1))
local nAct = pred_lines()
T.check(nAct >= 1, "the active route's predictions on its LEGS page (" .. nAct .. " lines)")

-- DIRECT TO DELTA: MOD RTE 1 LEGS with the modification's predictions
enter("DELTA", "L1")
frames(0.5)
T.check(line(1):find("MOD RTE 1 LEGS"), "DIRECT TO DELTA: MOD RTE 1 LEGS: " .. line(1))
T.check(st.mod ~= nil and st.mod.legs[1].fix and st.mod.legs[1].fix.ident == "DELTA", "the modification: DELTA first")
local mp, making = P.B747_fms_mod_preds()
T.check(mp ~= nil and making == false, "the modification's predictions, made at once")
T.check(mp and mp.pts[1] ~= nil, "a prediction at DELTA")
T.check(mp and mp.dest and math.abs(mp.dest.x - pred.dest.x) > 1,
    string.format("its destination's distance its own: %.1f NM (the active route %.1f NM)", mp and mp.dest and mp.dest.x or -1, pred.dest.x))
local nMod = pred_lines()
T.check(nMod >= 1, "MOD RTE 1 LEGS: the modification's predictions in small font (FCOM p.1333's figure: " .. nMod .. " lines)")
T.check(small(3):find("%S"), "DELTA's line: " .. small(3))
T.equal(line(12), "--------------          ", "INTC CRS's line: 14 dashes (FCOM p.1333's figure; before 13)")
T.equal(small(12), "                INTC CRS", "INTC CRS small")
-- the active route's own predictions untouched (VNAV's and the ND's)
-- (each update's turns at the last predictions' speeds: a NM or two from
-- one to the next while they settle)
T.check(math.abs(P.B747_fms_preds().dest.x - pred.dest.x) < 2 and math.abs(P.B747_fms_preds().dest.x - mp.dest.x) > 5,
    string.format("the active route's predictions still the active route's (%.1f NM; %.1f before, the modification's %.1f)",
    P.B747_fms_preds().dest.x, pred.dest.x, mp.dest.x))

-- a change to the modification: none, dashes on its LEGS page until
-- update_preds makes them again (at once: the next frame)
st.edits = st.edits + 1
local m2, making2 = P.B747_fms_mod_preds()
T.check(m2 == nil and making2 == true, "a change: none of the modification's, being made")
T.check(P.B747_fms_mod_preds_stale(), "and to be made again")
local sp = P.fmsPages["LEGS"]:getSmallPage(1, "fmsL")
T.check(sp[3]:find("%-%-%-"), "dashes on DELTA's line while they are made (FMSPG p.125): " .. sp[3])
frames(0.2)
m2, making2 = P.B747_fms_mod_preds()
T.check(m2 ~= nil and making2 == false and not P.B747_fms_mod_preds_stale(), "made again at once")

-- PROGRESS: the destination's line titled MOD, the modification's
-- predictions (FCOM p.1372 (11.42.28); FMSPG p.147)
frames(1.2)
key("func_key/prog")
T.equal(small(8), string.format("%-24s", " MOD"), "PROGRESS: MOD over the destination's line")
T.equal(line(9):sub(1, 4), "ZZAA", "the modification's destination: " .. line(9))
T.equal(tonumber(line(9):sub(9, 12)), math.floor(m2.dest.x + 0.5), "its distance the modification's: " .. line(9))

-- EXEC: the modification the active route, DEST again; its predictions
-- (on their own speeds after the next update: the turns') as the
-- modification's were, within a NM
key("key/execute")
frames(11)
T.check(st.mod == nil, "EXEC: no modification")
key("func_key/prog")
T.equal(small(8), string.format("%-24s", " DEST"), "DEST again")
local p2 = P.B747_fms_preds()
T.equal(tonumber(line(9):sub(9, 12)), math.floor(p2.dest.x + 0.5), "the active route's distance: " .. line(9))
T.check(math.abs(p2.dest.x - m2.dest.x) < 1, string.format("the active route's predictions as the modification's were (%.1f, %.1f NM)", p2.dest.x, m2.dest.x))
T.check(math.abs(p2.dest.t - m2.dest.t) < 60 and math.abs(p2.dest.fuel - m2.dest.fuel) < 100,
    string.format("its time and fuel too (%.0f, %.0f s; %.0f, %.0f kg)", p2.dest.t, m2.dest.t, p2.dest.fuel, m2.dest.fuel))

-- a modification erased: DEST again
key("func_key/legs")
enter("ALPHA", "L1")
frames(1.5)
T.check(st.mod ~= nil, "DIRECT TO ALPHA: a modification")
key("func_key/prog")
T.equal(small(8), string.format("%-24s", " MOD"), "MOD")
key("func_key/legs")
key("ls_key/L6")                 -- ERASE
frames(1.5)
T.check(st.mod == nil, "ERASE: no modification")
m2, making2 = P.B747_fms_mod_preds()
T.check(m2 == nil and making2 == false, "none of its own, none being made")
key("func_key/prog")
T.equal(small(8), string.format("%-24s", " DEST"), "DEST again after ERASE")

T.done()
