-- Run from the repository root with LuaJIT: luajit tests/fms/nd_mod_line_test.lua
-- (2026-12-01; the MOD audit's group 4, the ND: notes/ATA-34-61-FMC.md) What
-- the ND gets while a route modification waits, in the FMS module as XTLua
-- runs it (tests/lib/xtlua.lua), on the synthetic route ZZAA RW16R DIRECT
-- ALPHA Z1 DELTA ZZBB, active, in the air:
--  4-2 a pending OFFSET: its lines beside the route in the modification's
--      white dashes (FCOM p.1298 (11.40.22): a white dashed line until
--      executed or erased, a dashed magenta line after; p.1148 (10.40.40);
--      FMSPG p.51 (2-39)); before, none until EXEC;
--  4-1 the waypoints X-Plane's flight plan lacks for the ND module's
--      symbols (laminar/B747/fms/nd_wpts): the modification's new waypoints
--      (FCOM p.1251 (11.31.17); FMSPG p.50 (2-38)) and the other route's
--      own, no runway;
--  4-3 PLAN's centre on them (laminar/B747/fms/plan_ctr_pos: FCOM p.1333
--      (11.41.9) items 9-10; FMSPG p.124 (3.3-15));
--  4-5 the modification's line's turns at the active route's predictions of
--      the same legs, not of the legs of the same numbers;
--  4-4 a direct-to not yet executed drawn from where the airplane is now
--      (estimate), its leg's start left to EXEC.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("nd_mod_line")
local xtlua = dofile("tests/lib/xtlua.lua")
local PM = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.path_model.lua")
local json = dofile("plugins/xtlua/scripts/B747.05.xt.simconfig/json/json.lua")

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
rt:set("sim/flightmodel/weight/m_total", 250000)
rt:set("sim/flightmodel/weight/m_fuel_total", 40000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15 - 1.98 * 0.1)
for _, v in ipairs({"V1", "Vr", "V2"}) do rt:set("laminar/B747/airspeed/" .. v, 999) end
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end -- the FMCs' power
local CAPT = "laminar/B747/nd/mode/capt/sel_dial_pos"
rt:set(CAPT, 2)
rt:set("laminar/B747/nd/mode/fo/sel_dial_pos", 2)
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
    for ch in text:gmatch(".") do
        local k = ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local P = fms.ns
local function at(p, trk)
    rt:set("sim/flightmodel/position/latitude", p.lat)
    rt:set("sim/flightmodel/position/longitude", p.lon)
    rt:set("sim/flightmodel/position/hpath", trk)
    rt:set("sim/flightmodel/position/psi", trk)
    rt:set("sim/flightmodel2/position/groundspeed", 128.6)
    rt:set("sim/flightmodel/position/true_airspeed", 128.6)
    frames(0.2)
end

-- PERF INIT (the predictions), the route, active, in the air 20 NM from
-- the runway to ALPHA
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL100", "R1")
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZBB", "R1")
enter("16R", "L2")
key("func_key/next_pg")
enter("ALPHA", "R1")
key("ls_key/L1")
enter("Z1", "L2")
enter("DELTA", "R2")
frames(1.2)
local RW = {lat = 35.01, lon = 140.005}
local ALPHA, BRAVO, CHARL, DELTA = {lat = 35.5, lon = 140.5}, {lat = 36.0, lon = 140.5}, {lat = 36.5, lon = 140.5},
    {lat = 37.0, lon = 140.5}
local ZB001, ZB002 = {lat = 36.0, lon = 140.8264}, {lat = 35.95, lon = 140.7646}
local c1 = PM.course(RW, ALPHA)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 10000)
local START = PM.point(RW, c1, 20)
at(START, c1)
key("func_key/legs")
key("ls_key/R6")
key("key/execute")
frames(12)
local st = P.B747_fmc_route
T.check(st.active and #st.rte.legs == 4, "the route active: ALPHA BRAVO CHARL DELTA")
T.check(P.B747_fms_preds() ~= nil and P.B747_fms_preds().pts[4] ~= nil, "its predictions")

-- the ND's line: its pieces {style, pts} in order
local MOD, OFFSET, ACTIVE, INACTIVE = 2, 4, 1, 3
local function pieces()
    frames(1.5)
    local out = {}
    for k = 0, rt:get("laminar/B747/nd/line/n") - 1 do
        local pen = rt:get("laminar/B747/nd/line/pen", k)
        if pen ~= 0 then out[#out + 1] = {style = pen, pts = {}} end
        local p = out[#out]
        p.pts[#p.pts + 1] = {lat = rt:get("laminar/B747/nd/line/lat", k), lon = rt:get("laminar/B747/nd/line/lon", k)}
    end
    return out
end
local function of(list, style)
    local out = {}
    for _, p in ipairs(list) do if p.style == style then out[#out + 1] = p end end
    return out
end
-- a piece's points north of ALPHA and south of DELTA: the least and the
-- greatest distance east of the route's meridian 140.5 E (NM)
local function east(piece)
    local lo, hi = 1e9, -1e9
    for _, p in ipairs(piece.pts) do
        if p.lat > 35.6 and p.lat < 36.9 then
            local e = (p.lon - 140.5) * 60 * math.cos(math.rad(p.lat))
            lo, hi = math.min(lo, e), math.max(hi, e)
        end
    end
    return lo, hi
end
-- the waypoints for the ND module's symbols: the list decoded, the string
local WPTS = "laminar/B747/fms/nd_wpts"
local function wpts()
    frames(1.5)
    local s = rt:get(WPTS)
    return json.decode(s), s
end
local function wpt(list, id)
    for _, w in ipairs(list) do if w[3] == id then return w end end
    return nil
end
local POS = "laminar/B747/fms/plan_ctr_pos"

local ps = pieces()
T.check(#of(ps, ACTIVE) == 1 and #of(ps, MOD) == 0 and #of(ps, OFFSET) == 0, "ACT: the active route's line alone")
local list, s = wpts()
T.equal(s, "[]", "no modification, no other route: no waypoints beside X-Plane's flight plan's")

-- 4-2: a pending OFFSET R10 (RTE page 1's 6R)
key("func_key/fpln")
enter("R10", "R6")
frames(0.5)
T.check(st.mod ~= nil and st.mod.offset == 10 and st.rte.offset == nil, "OFFSET R10 entered: the modification's, not yet the route's")
ps = pieces()
local mods = of(ps, MOD)
T.equal(#mods, 2, "the modification's line and its offset's (before: the line alone)")
T.equal(#of(ps, OFFSET), 0, "no executed offset's magenta dashes yet (FCOM p.1298)")
local lo, hi = east(mods[1])
T.check(math.abs(lo) < 0.05 and math.abs(hi) < 0.05, string.format("the modification's line on the route (%.2f..%.2f NM east)", lo, hi))
lo, hi = east(mods[2] or mods[1])
T.check(math.abs(lo - 10) < 0.1 and math.abs(hi - 10) < 0.1,
    string.format("its offset's line 10 NM right of it, white dashes (FCOM p.1298 (11.40.22), p.1148): %.2f..%.2f NM east", lo, hi))
T.equal(rt:get(WPTS), "[]", "an offset adds no waypoint")
-- the pending offset taken out again (L0): the modification stays, its
-- line alone (s465's count of the line's points)
local nR10 = rt:get("laminar/B747/nd/line/n")
enter("L0", "R6")
frames(0.5)
ps = pieces()
T.check(st.mod ~= nil and st.mod.offset == nil and #of(ps, MOD) == 1, "L0 on the pending offset: the modification's line alone")
T.check(rt:get("laminar/B747/nd/line/n") < nR10, "fewer points without the offset's line")
key("func_key/legs")
key("ls_key/L6")                 -- ERASE
frames(0.5)
ps = pieces()
T.check(st.mod == nil and #of(ps, MOD) == 0, "ERASE: the white dashes gone (FCOM p.1298: until executed or erased)")
-- executed: the offset's magenta dashes as before, no white ones; a pending
-- change of it (L5): white dashes 5 NM left, the executed one's still
key("func_key/fpln")
enter("R10", "R6")
key("key/execute")
frames(0.5)
ps = pieces()
T.check(st.rte.offset == 10 and #of(ps, MOD) == 0 and #of(ps, OFFSET) == 1, "EXEC: the offset's dashed magenta line (FCOM p.1298), no white")
lo, hi = east(of(ps, OFFSET)[1])
T.check(math.abs(lo - 10) < 0.1 and math.abs(hi - 10) < 0.1, string.format("10 NM right of the route (%.2f..%.2f)", lo, hi))
enter("L5", "R6")
frames(0.5)
ps = pieces()
mods = of(ps, MOD)
T.check(#mods == 2 and #of(ps, OFFSET) == 1, "a pending L5 over the executed R10: both")
lo, hi = east(mods[2] or mods[1])
T.check(math.abs(lo + 5) < 0.1 and math.abs(hi + 5) < 0.1, string.format("the pending one's white dashes 5 NM left (%.2f..%.2f)", lo, hi))
lo, hi = east(of(ps, OFFSET)[1])
T.check(math.abs(lo - 10) < 0.1, "the executed one's magenta dashes still 10 NM right")
-- the pending deletion: no white offset line
key("func_key/legs")
key("ls_key/L6")                 -- ERASE
key("func_key/fpln")
enter("L0", "R6")
frames(0.5)
ps = pieces()
T.check(st.mod ~= nil and st.mod.offset == nil and #of(ps, MOD) == 1 and #of(ps, OFFSET) == 1,
    "a pending deletion (L0): the modification's line without an offset's, the executed one's until EXEC")
key("key/execute")
frames(0.5)
ps = pieces()
T.check(st.rte.offset == nil and #of(ps, OFFSET) == 0 and #of(ps, MOD) == 0, "EXEC: no offset")

-- 4-1: a pending approach at ZZBB (RNV09: ZB002, ZB001, RW09): its
-- waypoints for the ND's symbols, not its runway (the ND module's airports)
key("func_key/clb")              -- DEP ARR: ZZBB ARRIVALS in the air
key("ls_key/R1")                 -- RNV09
frames(0.5)
T.check(st.mod ~= nil and st.mod.legs[#st.mod.legs].fix.kind == "RWY", "RNV09 selected: the modification ends at RW09")
list, s = wpts()
T.check(#list == 2 and wpt(list, "ZB002") ~= nil and wpt(list, "ZB001") ~= nil,
    "the approach's waypoints ZB002 and ZB001, no runway: " .. s)
key("ls_key/L6")                 -- ERASE
frames(0.5)
T.check(st.mod == nil, "ERASE")

-- 4-1, 4-5: a waypoint not in the active route into the modification at
-- 2L: ALPHA ZB001 (discontinuity) BRAVO CHARL DELTA
key("func_key/legs")
enter("ZB001", "L2")
frames(0.5)
T.check(st.mod ~= nil and st.mod.legs[2].fix.ident == "ZB001" and st.mod.legs[4].fix.ident == "BRAVO", "ZB001 at 2L: the modification")
list, s = wpts()
T.equal(#list, 1, "one waypoint X-Plane's flight plan lacks: " .. s)
local w = wpt(list, "ZB001")
T.check(w ~= nil and math.abs(w[1] - ZB001.lat) < 1e-4 and math.abs(w[2] - ZB001.lon) < 1e-4,
    "ZB001 at its place for the ND's symbol (FCOM p.1251 (11.31.17): modified waypoints display in white)")
T.equal(w and w[4], 1, "kind 1: the modification's")
T.check(wpt(list, "ALPHA") == nil and wpt(list, "BRAVO") == nil, "not the active route's own (X-Plane's flight plan has them)")
-- 4-5: the line's turns ask the speeds with the active route's predictions
-- at the same legs (the modification's BRAVO is its leg 4, the active
-- route's leg 2)
do
    local seen = {}
    local kt = P.B747_fmc_turn_kt
    P.B747_fmc_turn_kt = function(i, pts)
        seen[#seen + 1] = {i = i, pts = pts}
        return kt(i, pts)
    end
    frames(1.5)                  -- the line anew, no route change
    P.B747_fmc_turn_kt = kt
    local act = P.B747_fms_preds().pts
    local byLeg, byNumber, other = 0, 0, 0
    for _, c in ipairs(seen) do
        if type(c.pts) == "table" then
            if c.pts[4] == act[2] and c.pts[5] == act[3] and c.pts[6] == act[4] and c.pts[1] == act[1] and c.pts[2] == nil then
                byLeg = byLeg + 1
            else
                other = other + 1
            end
        elseif c.i >= 4 then
            byNumber = byNumber + 1
        end
    end
    T.check(byLeg > 0 and other == 0,
        string.format("the modification's turns: the active route's predictions by the legs (%d calls; ZB001 none, the speed now)", byLeg))
    T.equal(byNumber, 0, "none by the legs' numbers (before: the modification's BRAVO at the active route's DELTA's speed)")
end

-- 4-3: PLAN, the LEGS pages' centre stepped to ZB001
rt:set(CAPT, 3)
frames(0.5)
key("func_key/legs")
T.check(line(3):find("ALPHA   <CTR>", 1, true), "PLN: <CTR> at ALPHA: " .. line(3))
T.equal(rt:get(POS, 0), 1, "the centre's position given")
T.check(math.abs(rt:get(POS, 1) - ALPHA.lat) < 1e-6 and math.abs(rt:get(POS, 2) - ALPHA.lon) < 1e-6, "ALPHA's")
key("ls_key/R6")                 -- STEP
T.check(line(5):find("ZB001   <CTR>", 1, true), "STEP: <CTR> at ZB001: " .. line(5))
T.check(rt:get(POS, 0) == 1 and math.abs(rt:get(POS, 1) - ZB001.lat) < 1e-6 and math.abs(rt:get(POS, 2) - ZB001.lon) < 1e-6,
    string.format("PLAN's centre at the modification's new waypoint (FCOM p.1333 items 9-10; before, it stayed): %.4f %.4f",
    rt:get(POS, 1), rt:get(POS, 2)))
key("ls_key/R6")                 -- STEP: over the discontinuity to BRAVO
T.check(math.abs(rt:get(POS, 1) - BRAVO.lat) < 1e-6 and math.abs(rt:get(POS, 2) - BRAVO.lon) < 1e-6, "STEP: BRAVO")
rt:set(CAPT, 2)
frames(0.3)
key("func_key/legs")
key("ls_key/L6")                 -- ERASE
frames(0.5)
T.check(st.mod == nil, "ERASE")
list, s = wpts()
T.equal(s, "[]", "the modification erased: its waypoint gone")

-- 4-1, 4-3: RTE 2 with a waypoint of its own (CHARL is the active route's)
key("func_key/fpln")
key("ls_key/L6")                 -- <RTE 2
enter("ZZAA", "L1")
enter("ZZBB", "R1")
key("func_key/next_pg")
enter("CHARL", "R1")
enter("ZB002", "R2")
frames(0.5)
local st2 = P.B747_fmc_route2
T.check(#st2.rte.legs == 2 and st2.rte.legs[2].fix.ident == "ZB002", "RTE 2: CHARL ZB002")
ps = pieces()
T.check(#of(ps, INACTIVE) == 1, "its long cyan dashes (FCOM p.1148)")
list, s = wpts()
w = wpt(list, "ZB002")
T.check(#list == 1 and w ~= nil and math.abs(w[1] - ZB002.lat) < 1e-4 and math.abs(w[2] - ZB002.lon) < 1e-4,
    "RTE 2's own waypoint for the ND's symbol (FMSPG p.50 (2-38)'s figure): " .. s)
T.equal(w and w[4], 2, "kind 2: the inactive route's")
-- with a modification too: its waypoint first, each once
key("func_key/legs")
T.check(line(1):find("ACT RTE 1 LEGS"), "the LEGS key: the active route's: " .. line(1))
enter("ZB002", "L2")
frames(0.5)
list, s = wpts()
T.check(#list == 1 and list[1][3] == "ZB002" and list[1][4] == 1, "ZB002 in the modification and in RTE 2: once, the modification's: " .. s)
key("ls_key/L6")                 -- ERASE
frames(0.5)
-- PLAN on RTE 2 LEGS: the centre on its own waypoint
rt:set(CAPT, 3)
frames(0.5)
key("func_key/legs")
key("ls_key/L6")                 -- <RTE 2 LEGS
T.check(line(1):find("RTE 2 LEGS"), "RTE 2 LEGS: " .. line(1))
key("ls_key/R6")                 -- STEP: the centre to this route's first waypoint
T.check(line(3):find("CHARL   <CTR>", 1, true), "STEP: its first waypoint the centre: " .. line(3))
T.check(math.abs(rt:get(POS, 1) - CHARL.lat) < 1e-6 and math.abs(rt:get(POS, 2) - CHARL.lon) < 1e-6, "CHARL's position")
key("ls_key/R6")                 -- STEP
T.check(line(5):find("ZB002   <CTR>", 1, true), "STEP: ZB002: " .. line(5))
T.check(rt:get(POS, 0) == 1 and math.abs(rt:get(POS, 1) - ZB002.lat) < 1e-6 and math.abs(rt:get(POS, 2) - ZB002.lon) < 1e-6,
    "PLAN's centre at RTE 2's own waypoint (before, it stayed)")
rt:set(CAPT, 2)
frames(0.3)

-- 4-4: a pending DIRECT TO CHARL from where the airplane is now
key("func_key/legs")
T.check(line(1):find("ACT RTE 1 LEGS"), "ACT RTE 1 LEGS: " .. line(1))
enter("CHARL", "L1")
frames(0.5)
T.check(st.mod ~= nil and st.mod.legs[1].dto_exec and st.mod.legs[1].fix.ident == "CHARL", "DIRECT TO CHARL: the modification")
local function gap(a, b) local _, d = PM.course(a, b) return d end
ps = pieces()
local dto = of(ps, MOD)
T.check(#dto == 1 and gap(dto[1].pts[1], START) < 0.05, "its white dashes from the airplane (the entry's place)")
-- the airplane flies on 12 NM east of there before EXEC
local NOW = PM.point(START, 90, 12)
at(NOW, 90)
ps = pieces()
dto = of(ps, MOD)
T.check(#dto == 1 and gap(dto[1].pts[1], NOW) < 0.05,
    string.format("12 NM on: the line from the airplane now (estimate; before, from the entry's place: %.2f NM off)",
    dto[1] and gap(dto[1].pts[1], NOW) or -1))
T.check(gap(st.mod.legs[1].from, START) < 0.05, "the leg's own start still the entry's (EXEC sets it)")
T.check(gap(dto[1].pts[#dto[1].pts], DELTA) < 0.05, "and on to DELTA")
-- an INTC CRS: the line as EXEC would make it, on the course into CHARL
-- as far from it as the airplane (the route model's start at EXEC)
key("func_key/legs")
enter("360", "R6")
frames(0.5)
T.equal(st.mod.legs[1].crs, 0, "INTC CRS 360")
ps = pieces()
dto = of(ps, MOD)
do
    local var = P.B747_navdb.variation(P.B747_fmc_navdb, CHARL.lat, CHARL.lon) or 0
    local want = PM.point(CHARL, (0 + var + 180) % 360, math.max(gap(NOW, CHARL), 5))
    T.check(#dto == 1 and gap(dto[1].pts[1], want) < 0.1,
        string.format("INTC CRS: the line along the course into CHARL from as far as the airplane is (%.2f NM off)",
        dto[1] and gap(dto[1].pts[1], want) or -1))
end
-- EXEC: the active leg from there, the line the active route's
key("key/execute")
frames(0.5)
T.check(st.mod == nil and st.rte.legs[1].fix.ident == "CHARL" and st.rte.legs[1].dto, "EXEC: CHARL the active waypoint")
ps = pieces()
T.check(#of(ps, MOD) == 0 and #of(ps, ACTIVE) >= 1, "the magenta line alone")

T.done()
