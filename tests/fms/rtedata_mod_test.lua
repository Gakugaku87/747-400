-- Run from the repository root with LuaJIT: luajit tests/fms/rtedata_mod_test.lua
-- (2026-12-01, MOD audit 1-1) MOD RTE DATA as XTLua runs the FMS module
-- (tests/lib/xtlua.lua), on the synthetic CIFP of ZZAA:
--  - each row the modification's waypoint with the modification's own
--    predictions (B747_fms_mod_preds: FMSPG p.120 (3.3-11), FCOM p.1360
--    (11.42.16): RTE DATA is the LEGS pages' data; FMSPG p.147), dashes
--    while they are being made (FMSPG p.125), none after its E/D; before,
--    the active route's predictions by the row's number (DIRECT TO DELTA:
--    DELTA's row the first waypoint's ETA and fuel);
--  - 1R-5R the row's waypoint's WIND page, the WIND pages the route shown,
--    an entry on both routes' same leg, RTE DATA> back to its row (before,
--    the active route's leg of the same number);
--  - <ERASE at 6L on the 109's layout too (ATA34_2 p.578: on all MOD
--    pages), and on the 570's in place of <LEGS.
-- (MOD audit 1-6) MOD RTE LEGS's 6R RTE DATA> on a modification not a
-- direct-to (ATA34_2 p.577 (34-61 p.151)); before, blank and KEY/FUNCTION
-- INOP.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("rtedata_mod")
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
local R, W = P.B747_route_model, P.B747_wind_model
-- a row's ETA and fuel as RTE DATA shows them
local function row_text(p)
    local _, h, m = P.get_ETA_for_Distance(0, p.t)
    return string.format("%02d%02dz         %5.1f     ", h, m, P.perf_out(p.fuel / 1000))
end

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL100 (250 t); the
-- route ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA; ALPHA1
-- by DELTA to the ILS 16R; ACTIVATE and EXEC (mod_preds_test's)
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

-- ACT RTE 1 DATA (the active LEGS page's 6R)
key("func_key/legs")
key("ls_key/R6")
T.check(line(1):find("ACT RTE 1 DATA"), "ACT RTE 1 DATA: " .. line(1))
local pred = P.B747_fms_preds()
T.equal(small(3), row_text(pred.pts[1]), "the first row the active route's first waypoint's ETA and fuel")
T.equal(line(13), lr("", "LEGS>"), "the 109: 6L blank, LEGS> at 6R (FCOM p.1362)")
local activeRow1 = small(3)

-- DIRECT TO DELTA on the right CDU: this CDU's page MOD RTE 1 DATA
keyR("func_key/legs")
enterR("DELTA", "L1")
frames(0.5)
T.check(st.mod ~= nil and st.mod.legs[1].fix.ident == "DELTA", "DIRECT TO DELTA (right CDU): the modification")
T.check(line(1):find("MOD RTE 1 DATA"), "MOD RTE 1 DATA: " .. line(1))
T.check(line(3):find("^      DELTA "), "row 1 DELTA: " .. line(3))
local mp, making = P.B747_fms_mod_preds()
T.check(mp ~= nil and not making, "the modification's predictions")
T.equal(small(3), row_text(mp.pts[1]), "DELTA's row: the modification's ETA and fuel at DELTA (FMSPG p.147)")
T.check(small(3) ~= activeRow1, "not the active route's first waypoint's (before: " .. activeRow1 .. ")")
local dI
for i, l in ipairs(st.rte.legs) do if l.fix and l.fix.ident == "DELTA" and not dI then dI = i end end
T.check(dI and math.abs(mp.pts[1].t - pred.pts[dI].t) > 30,
    string.format("(DELTA direct: %.0f s; along the active route %.0f s)", mp.pts[1].t, dI and pred.pts[dI].t or -1))
-- every row of every page: the modification's predictions at its own legs
local bad, rows = 0, 0
for pg = 1, P.fmsPages["RTEDATA"]:getNumPages() do
    local sp = P.fmsPages["RTEDATA"]:getSmallPage(pg, "fmsL")
    for k = 1, 5 do
        local i = (pg - 1) * 5 + k
        local l, p = st.mod.legs[i], mp.pts[i]
        if l and not (l.disc or l.pending) then
            rows = rows + 1
            local want = (p and not (mp.ed_i and i > mp.ed_i)) and row_text(p) or string.rep(" ", 24)
            if sp[2 * k + 1] ~= want then bad = bad + 1 end
        end
    end
end
T.check(rows > 5 and bad == 0, string.format("all %d rows the modification's own (%d otherwise)", rows, bad))
-- none after the E/D (the missed approach's)
local after = nil
for i = (mp.ed_i or 999) + 1, #st.mod.legs do
    local l = st.mod.legs[i]
    if l and not (l.disc or l.pending) then after = i break end
end
T.check(mp.ed_i ~= nil and after ~= nil, "the modification's E/D and a waypoint after it")
if after then
    local sp = P.fmsPages["RTEDATA"]:getSmallPage(math.ceil(after / 5), "fmsL")
    T.equal(sp[2 * ((after - 1) % 5 + 1) + 1], string.rep(" ", 24), "none after the E/D: " .. R.leg_name(st.mod.legs[after]))
end
-- a change: dashes while the predictions are made (FMSPG p.125)
st.edits = st.edits + 1
local sp = P.fmsPages["RTEDATA"]:getSmallPage(1, "fmsL")
T.equal(sp[3], "----z         ---.-     ", "a change: dashes while they are made")
frames(0.2)
mp = P.B747_fms_mod_preds()
T.check(mp ~= nil and small(3) == row_text(mp.pts[1]), "made again: " .. small(3))
-- ERASE at 6L on the 109's layout (ATA34_2 p.578; before, blank)
T.equal(line(13), lr("<ERASE", "LEGS>"), "<ERASE at 6L, LEGS> at 6R")
-- the 570's: <ERASE in place of <LEGS
rt:set("laminar/B747/engines/type", 1)
frames(0.3)
T.check(line(13):find("^<ERASE"), "the 570: <ERASE at 6L in place of <LEGS: " .. line(13))
rt:set("laminar/B747/engines/type", 0)
frames(0.3)

-- 1R: DELTA's WIND page (before, the active route's first waypoint's)
key("ls_key/R1")
T.check(line(1):find("DELTA WINDS", 1, true), "1R on MOD RTE DATA: DELTA WINDS: " .. line(1))
local nMod = 0
for _, l in ipairs(st.mod.legs) do if not (l.disc or l.pending) then nMod = nMod + 1 end end
T.equal(small(1), string.format("%23s ", "1/" .. nMod), "page 1 of the modification's " .. nMod .. " waypoints")
enter("FL350", "L1")
enter("270/50", "R4")
T.check(W.wind(st.mod, 1, 35000) == 270, "an entry: on the modification's DELTA")
T.check(dI and W.wind(st.rte, dI, 35000) == 270 and st.rte.legs[dI].wind and st.rte.legs[dI].wind[35000],
    "and on the active route's DELTA, entered there (its same leg)")
T.check(not (st.rte.legs[1].wind and st.rte.legs[1].wind[35000]), "not on the active route's first leg")
T.equal(#W.alts(st.rte), 1, "FL350 on the active route too")
-- NEXT PAGE: the modification's second waypoint
key("func_key/next_pg")
T.check(line(1):find(R.leg_name(st.mod.legs[2]) .. " WINDS", 1, true), "NEXT PAGE: the modification's second waypoint: " .. line(1))
key("func_key/prev_pg")
-- RTE DATA>: back, W> at DELTA's row
key("ls_key/R6")
T.check(line(1):find("MOD RTE 1 DATA") and line(3):find("^      DELTA .*W>$"), "RTE DATA>: DELTA's row with W>: " .. line(3))

-- ERASE: ACT RTE 1 DATA, the active route's DELTA keeps its wind
key("ls_key/L6")
T.check(st.mod == nil and exec_light() == 0, "ERASE: the modification gone")
T.check(line(1):find("ACT RTE 1 DATA"), "ACT RTE 1 DATA: " .. line(1))
T.equal(line(13), lr("", "LEGS>"), "6L blank again")
T.check(W.wind(st.rte, dI, 35000) == 270, "the wind entered stays on the active route (entries at once)")

-- (MOD audit 1-6) a modification not a direct-to (a constraint): MOD RTE 1
-- LEGS's 6R RTE DATA> (ATA34_2 p.577 (34-61 p.151): on active or modified
-- RTE LEGS pages; before, blank and KEY/FUNCTION INOP), to MOD RTE 1 DATA
key("func_key/legs")
enter("FL090", "R2")
T.check(st.mod ~= nil and line(1):find("MOD RTE 1 LEGS"), "a constraint: MOD RTE 1 LEGS: " .. line(1))
T.equal(line(13), lr("<ERASE", "RTE DATA>"), "<ERASE and RTE DATA> (before, 6R blank)")
key("ls_key/R6")
T.check(line(1):find("MOD RTE 1 DATA"), "RTE DATA>: MOD RTE 1 DATA (before, KEY/FUNCTION INOP): " .. line(1))
T.equal((line(14):gsub("%s+$", "")), "", "no message")
frames(0.3)
mp = P.B747_fms_mod_preds()
T.check(mp ~= nil and small(3) == row_text(mp.pts[1]), "its first row the modification's: " .. small(3))
key("ls_key/L6")
T.check(st.mod == nil, "ERASE")
-- a direct-to: INTC CRS at 6R before RTE DATA> (FMSPG p.144)
key("func_key/legs")
enter("DELTA", "L1")
T.check(small(12):find("INTC CRS") and not line(13):find("RTE DATA>"), "DIRECT TO: INTC CRS at 6R: " .. line(13))
key("ls_key/L6")
-- the active route without a modification: RTE DATA> as before
T.equal(line(13), lr("<RTE 2 LEGS", "RTE DATA>"), "ACT RTE 1 LEGS: <RTE 2 LEGS and RTE DATA>")

T.done()
