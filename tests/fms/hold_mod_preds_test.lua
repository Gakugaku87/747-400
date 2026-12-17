-- Run from the repository root with LuaJIT: luajit tests/fms/hold_mod_preds_test.lua
-- (2026-12-01, MOD audit 1-2, 1-3, 1-4) The holds' pages' predictions as
-- XTLua runs the FMS module (tests/lib/xtlua.lua), on the synthetic CIFP
-- of ZZAA:
--  - 1-2: RTE LEGS HOLD AT (the HOLD key without a hold, NEXT HOLD) shows
--    the waypoints' predictions as the LEGS page does (FCOM p.1414
--    (11.43.26)'s figure: .710/17000 on each line); before, none.
--  - 1-3: MOD RTE 1 HOLD's FIX ETA and HOLD AVAIL from the modification's
--    own predictions (FMSPG p.158 (3.4-29)'s figure; FMSPG p.147), dashes
--    while they are made (FMSPG p.125); before, the active route's: a new
--    hold's dashed until EXEC, a hold's FIX ETA during a DIRECT TO the
--    active route's.
--  - 1-4: RTE HOLD's SPD/TGT ALT without a constraint the predicted speed
--    and altitude in small font as on the hold's LEGS line (FCOM p.1418
--    (11.43.30) item 7, p.1415's figure), dashes when the predicted
--    altitude at the fix is not the cruise altitude (FMSPG p.161 (3.4-32):
--    the predictions' cruise, within 500 ft, estimate);
--    with a target altitude, the predicted speed small before it; before,
--    "---/-----" always without a constraint.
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
T.equal(line(12), "--------       ---------", "RTE LEGS HOLD AT: " .. line(1))
T.equal(line(13), lr("*****", "PPOS>"), "its boxes and PPOS> (FCOM p.1414)")
local n = 0
for k = 1, 5 do
    T.equal(small(2 * k + 1), legsSmall[k], "line " .. k .. ": the prediction as on ACT RTE 1 LEGS (before, none)")
    if legsSmall[k]:find("%d") then n = n + 1 end
end
T.check(n >= 3, "predictions on " .. n .. " lines (FCOM p.1414's figure: on each waypoint's)")

-- (1-3) MOD RTE 1 HOLD: FIX ETA and HOLD AVAIL from the modification's own
-- predictions (FMSPG p.158 (3.4-29)'s figure: FIX ETA 2044.5z on MOD RTE 1
-- HOLD), dashes while they are made (FMSPG p.125); before, dashes until
-- EXEC (the hold not in the active route)
local function eta(t)
    local _, h, m, f = P.get_ETA_for_Distance(0, t)
    return string.format("%02d%02d.%d", h, m, math.min(9, math.floor(f * 10)))
end
local function hold_i(r, ident)
    for i, l in ipairs(r.legs) do
        if R.is_hold(l) and l.fix and l.fix.ident == ident then return i end
    end
end
enter("DELTA", "L6")
T.check(line(1):find("MOD RTE 1 HOLD") and line(3):find("^DELTA"), "HOLD AT DELTA: MOD RTE 1 HOLD: " .. line(1))
local hi = hold_i(st.mod, "DELTA")
T.check(hi ~= nil, "the modification's hold at DELTA")
-- at once: dashes while the modification's predictions are made
local pg = P.fmsPages["RTEHOLD"]:getPage(1, "fmsL")
local mp0, making0 = P.B747_fms_mod_preds()
if making0 then
    T.equal(pg[5]:sub(-7), "----.- ", "dashes while the predictions are made (FMSPG p.125)")
end
frames(0.2)
local mp = P.B747_fms_mod_preds()
T.check(mp ~= nil and mp.pts[hi] ~= nil, "the modification's predictions at its hold")
local modEta = eta(mp.pts[hi].t)
T.equal(right(5), modEta, "FIX ETA the modification's crossing of DELTA " .. modEta .. " (before: ----.-)")
local avail = right(9)
T.check(avail and avail:find("^%d+%+%d%d$"), "HOLD AVAIL from the modification's (before: -+--): " .. tostring(avail))
-- a change: dashes again until they are made
st.edits = st.edits + 1
pg = P.fmsPages["RTEHOLD"]:getPage(1, "fmsL")
T.equal(pg[5]:sub(-7), "----.- ", "a change: FIX ETA dashed while they are made")
T.equal(pg[9]:sub(-4), "-+--", "HOLD AVAIL too")
frames(0.2)
T.equal(right(5), eta(P.B747_fms_mod_preds().pts[hi].t), "made again")
-- EXEC: the active route's, as the modification's were (within a minute)
key("key/execute")
frames(11)
T.check(st.mod == nil and line(1):find("ACT RTE 1 HOLD"), "EXEC: ACT RTE 1 HOLD: " .. line(1))
local ai = hold_i(st.rte, "DELTA")
local pred = P.B747_fms_preds()
T.equal(right(5), eta(pred.pts[ai].t), "FIX ETA the active route's")
T.check(math.abs(pred.pts[ai].t - mp.pts[hi].t) < 60,
    string.format("as the modification's was (%.0f, %.0f s)", pred.pts[ai].t, mp.pts[hi].t))
local actEta = right(5)

-- a DIRECT TO DELTA pending (right CDU): this hold's page, MOD, its FIX ETA
-- the modification's (direct), not the active route's (along the route)
keyR("func_key/legs")
enterR("DELTA", "L1")
frames(0.5)
T.check(st.mod ~= nil and line(1):find("MOD RTE 1 HOLD") and line(3):find("^DELTA"), "DIRECT TO DELTA: MOD RTE 1 HOLD at DELTA: " .. line(1))
mp = P.B747_fms_mod_preds()
hi = hold_i(st.mod, "DELTA")
T.check(mp and hi and mp.pts[hi], "the modification's predictions at the hold")
T.equal(right(5), eta(mp.pts[hi].t), "FIX ETA the modification's (FMSPG p.147)")
T.check(right(5) ~= actEta, "not the active route's " .. actEta .. " (before)")
keyR("ls_key/L6")                -- ERASE (right CDU)
frames(0.3)
T.check(st.mod == nil and right(5) == actEta, "ERASE: the active route's again")

-- (1-4) RTE HOLD's SPD/TGT ALT: without a constraint the predictions in
-- small font as on the hold's LEGS line (FCOM p.1418 (11.43.30) item 7;
-- p.1415's figure 272/19000 small), when the predicted altitude at the
-- fix is the cruise altitude (FMSPG p.161 (3.4-32)), else dashes; before,
-- "---/-----" always without a constraint
T.check(line(1):find("ACT RTE 1 HOLD") and line(3):find("^DELTA"), "ACT RTE 1 HOLD at DELTA: " .. line(1))
pred = P.B747_fms_preds()
ai = hold_i(st.rte, "DELTA")
local q = pred.pts[ai]
T.check(q and math.abs(q.h - 10000) < 1, string.format("(the predicted altitude at DELTA's hold %.0f ft: CRZ ALT FL100)", q and q.h or -1))
local legsPg, legsRow = math.ceil(ai / 5), (ai - 1) % 5 + 1
local legsSmall = P.fmsPages["LEGS"]:getSmallPage(legsPg, "fmsL")[2 * legsRow + 1]
T.check(legsSmall:find("%d+/%s*%d+ $"), "the hold's LEGS line: its predicted speed/altitude: " .. legsSmall)
T.equal(line(3), lr("DELTA", ""), "1R: no large text (before: ---/-----)")
T.equal(small(3), legsSmall, "1R: the LEGS line's prediction in small font (FCOM p.1418 item 7)")
local qspd = q.machMode and string.format(".%03d", math.floor(q.mach * 1000 + 0.5)) or string.format("%3d", math.floor(q.cas + 0.5))
-- (2026-12-01, MOD audit group 6) in the LEGS field's columns: the speed
-- in 15-17 (a Mach in 14-17), the altitude in 19-23 (FCOM p.1417's "220/
-- 4000 "); before, right-aligned to 24
T.equal(small(3), string.rep(" ", 13) .. string.format("%4s/%5d ", qspd, math.floor(q.h / 10 + 0.5) * 10),
    "speed/altitude in columns 14-23: " .. small(3))
-- (2026-12-17, §210) the predicted speed the holding command speed at
-- the target altitude, here the cruise altitude (FMSPG p.224 (4-13);
-- ATA34_2 p.574: the best speed for the target altitude; the
-- deceleration to it before the hold always in the cruise, FMSPG p.225):
-- the holding table's at the FMC's weight (PI 11.6), in knots. Before,
-- the cruise's speed
local gwKg = P.B747_fms_gw_kg()
local cmd = P.B747_fms_hold_cmd(st.rte.legs[ai], gwKg, 10000)
local best = P.B747_perf_db.hold(P.B747_fms_perf(), gwKg, 10000)
T.check(cmd ~= nil and math.abs(cmd - best) < 1e-6, string.format("its command speed the holding table's at FL100 (%.1f kt)", best))
T.check(not q.machMode and math.abs(q.cas - cmd) < 0.5, string.format("the hold's predicted speed it: %.1f kt", q.cas))
local hs = P.B747_fms_pred_input(10000).legs[ai].hold_spd
T.check(hs and math.abs(hs - cmd) < 1e-6, "the predictions' leg carries it (hold_spd)")
T.check(small(3):find(string.format("%3d/", math.floor(cmd + 0.5)), 1, true), "1R small: " .. small(3))
-- its speed constraint the lower (FMSPG p.224), below its best
local lim = math.floor(best) - 20
T.near(P.B747_fms_hold_cmd({spd = lim}, gwKg, 10000), lim, 1e-6, string.format("a %d kt constraint on it: %d", lim, lim))
T.near(P.B747_fms_hold_cmd({spd = best + 30}, gwKg, 10000), best, 1e-6, "one over the best: the best")
-- below the speed transition's altitude within its speed (FMSPG p.162)
local _, desS = P.B747_fms_schedules(P.B747_fms_perf())
local b6 = P.B747_perf_db.hold(P.B747_fms_perf(), gwKg, 6000)
T.near(P.B747_fms_hold_cmd({}, gwKg, 6000), math.min(b6, desS.trans_cas), 1e-6,
    string.format("at 6,000 ft within the transition's %d kt (best %.1f)", desS.trans_cas, b6))
T.check(P.B747_fms_hold_cmd({}, nil, 10000) == nil, "without the weight none")
-- (2026-12-17) Vgmin the FMC's minimum maneuvering speed at the hold's
-- altitude (B747_fms_vmin_at: the speed envelope function, ATA34_2 p.610;
-- the flight instruments' rule, FCOM p.973, loaded from their folder),
-- not the one shown at the present altitude. Before, the one shown for
-- every hold (s527 of 12-17: a hold at 15,000 ft entered at FL355 had
-- 234 kt, FL355's buffet; 221 kt by FL210)
do
    local MS = dofile("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.minspeed_model.lua")
    local function rule(kg, ft) return MS.vmin_man(0, ft, kg, P.B747_vref_model.vref(30, kg, P.B747_fms_vref_elev()), 1.3) end
    T.check(P.B747_fms_minspeed_loaded == true, "the flight instruments' minimum speed model loaded from their folder (../B747.60.xt.fltInst)")
    local vm = P.B747_fms_vmin_at(gwKg, 15000)
    T.near(vm, rule(gwKg, 15000), 1e-9, string.format("the minimum maneuvering speed at 15,000 ft for %.0f kg: %.1f kt (FCOM p.973's rule, MNVR MARGIN 1.3)", gwKg, vm or -1))
    rt:set("laminar/B747/airspeed/Vminm", 300)
    rt:set("laminar/B747/pfd/show_mins", 1)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 10000)
    T.near(P.B747_fms_hold_cmd({}, gwKg, 10000), best, 1e-6, string.format("a shown minimum of 300 kt not taken for a hold at FL100 (%.1f kt; before 300)", best))
    -- GE, 340 t: the holding table's below the minimum maneuvering speed
    -- at FL350 (1.3 g to the low speed buffet: 279 against 290 kt)
    rt:set("laminar/B747/engines/type", 1)
    local ge35 = P.B747_perf_db.hold(P.B747_fms_perf(), 340000, 35000)
    local v35 = rule(340000, 35000)
    T.check(ge35 < v35 - 5, string.format("(GE, 340 t, FL350: the table's %.1f kt under the minimum %.1f kt)", ge35, v35))
    T.near(P.B747_fms_hold_cmd({}, 340000, 35000), v35, 1e-6, string.format("GE, 340 t, a hold at FL350: the minimum maneuvering speed there (%.1f kt) from FL100", v35))
    T.near(P.B747_fms_hold_cmd({}, 340000, 20000), P.B747_perf_db.hold(P.B747_fms_perf(), 340000, 20000), 1e-6, "at FL200 the table's (above the minimum there)")
    -- without the model the one shown, for a hold within 1,000 ft of the
    -- present altitude only (estimate)
    P.B747_fms_minspeed_loaded = false
    T.check(P.B747_fms_vmin_at(gwKg, 15000) == nil, "without the model no minimum at an altitude")
    rt:set("laminar/B747/engines/type", 0)
    T.near(P.B747_fms_hold_cmd({}, gwKg, 10500), 300, 1e-6, "without it the shown 300 kt for a hold 500 ft away")
    T.near(P.B747_fms_hold_cmd({}, gwKg, 15000), P.B747_perf_db.hold(P.B747_fms_perf(), gwKg, 15000), 1e-6, "and not for one 5,000 ft away")
    P.B747_fms_minspeed_loaded = true
    rt:set("laminar/B747/airspeed/Vminm", 0)
    rt:set("laminar/B747/pfd/show_mins", 0)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
end
-- the predicted altitude at the fix not the cruise altitude: dashes
-- (FMSPG p.161)
local h0 = q.h
q.h = 8000
local pg = P.fmsPages["RTEHOLD"]:getPage(1, "fmsL")
local spg = P.fmsPages["RTEHOLD"]:getSmallPage(1, "fmsL")
T.equal(pg[3], lr("DELTA", " ---/----- "), "predicted 8,000 ft under FL100: dashes (FMSPG p.161), in the field's columns")
T.equal(spg[3], string.rep(" ", 24), "none small")
-- within 500 ft of FL100 in the cruise (an airplane level a little off
-- CRZ ALT: the predictions' cruise there): the predictions
q.h = 10300
spg = P.fmsPages["RTEHOLD"]:getSmallPage(1, "fmsL")
T.check(spg[3]:find("/10300 $"), "predicted 10,300 ft in the cruise: shown: " .. spg[3])
q.h = h0
-- past the predictions' T/D (the descent): dashes
local td0 = pred.td
pred.td = q.x - 1
pg = P.fmsPages["RTEHOLD"]:getPage(1, "fmsL")
T.equal(pg[3], lr("DELTA", " ---/----- "), "past the T/D: dashes")
pred.td = td0
-- a target altitude (8000, the hold's constraint: FCOM p.1418 item 7):
-- large, the predicted speed small before it as on the LEGS line;
-- MOD RTE 1 HOLD its own predictions
enter("8000", "R1")
frames(0.3)
T.check(st.mod ~= nil and line(1):find("MOD RTE 1 HOLD"), "8000 at 1R: MOD RTE 1 HOLD: " .. line(1))
T.equal(line(3), lr("DELTA", "    / 8000 "), "the constraint large, the altitude in 19-23: " .. line(3))
T.check(small(3):find("^%s+%.?%d%d%d       $") and #small(3) == 24, "the predicted speed small before it, in 14-17: [" .. small(3) .. "]")
-- (2026-12-17, §210) the hold with an altitude constraint in the
-- descent: its command speed at 8,000 ft the predicted speed (the
-- descent's deceleration to it before the fix, FMSPG p.225 (4-14))
do
    local mi = hold_i(st.mod, "DELTA")
    local ms8 = P.B747_fms_pred_input(10000, st.mod)
    local hs8 = ms8 and ms8.legs[mi].hold_spd
    T.check(hs8 and math.abs(hs8 - P.B747_fms_hold_cmd(st.mod.legs[mi], P.B747_fms_gw_kg(), 8000)) < 1e-6,
        string.format("the MOD's leg: its command speed at 8,000 ft (%s kt)", tostring(hs8)))
    T.check(hs8 and small(3):find(string.format("%3d", math.floor(hs8 + 0.5)), 1, true), "1R small its speed: [" .. small(3) .. "]")
end
local mhi = hold_i(st.mod, "DELTA")
local mlegs = P.fmsPages["LEGS"]:getSmallPage(math.ceil(mhi / 5), "fmsL")[2 * ((mhi - 1) % 5 + 1) + 1]
T.equal(small(3), mlegs, "as on its MOD RTE 1 LEGS line")
key("ls_key/L6")                 -- ERASE
T.check(st.mod == nil and line(3) == lr("DELTA", ""), "ERASE: the predictions again: " .. line(3))
-- (2026-12-16) a target altitude at the cruise altitude (FL100): taken on
-- a hold's leg (FMSPG p.127 (3.3-18)) and kept in the paths' legs (FMSPG
-- p.131 (3.4-2): a cruise altitude entry deletes a hold's constraints
-- above it, the other waypoints' at or above it; FCOM p.1253 (11.31.19):
-- the others at or above it not valid, notes/ATA-34-61-FMC.md §207)
enter("FL100", "R1")
frames(0.3)
T.check(st.mod ~= nil and line(1):find("MOD RTE 1 HOLD"), "FL100 (the cruise altitude) at 1R taken: " .. line(1))
mhi = hold_i(st.mod, "DELTA")
local ms = P.B747_fms_pred_input(10000, st.mod)
local mc = ms and ms.legs[mhi].con
T.check(mc ~= nil and mc.kind == "AT" and mc.a == 10000, "the hold's AT 10000 at the cruise altitude kept in the paths' legs")
key("ls_key/L6")                 -- ERASE
T.check(st.mod == nil and line(3) == lr("DELTA", ""), "ERASE again: " .. line(3))
-- the missed approach's hold (after the E/D: no predictions) its
-- constraint alone
key("func_key/next_pg")
T.check(line(3):find("^ZZV%s+/ 4000A$") and small(3) == string.rep(" ", 24), "the missed approach's hold: / 4000A large, none small: " .. line(3))

T.done()
