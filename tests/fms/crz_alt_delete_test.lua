-- Run from the repository root with LuaJIT: luajit tests/fms/crz_alt_delete_test.lua
-- (2026-12-16) A cruise altitude entry deletes the route's constraints it
-- does not take, as XTLua runs the FMS module (tests/lib/xtlua.lua), on the
-- synthetic CIFP of ZZAA: a holding pattern's above it, the other
-- waypoints' at or above it (FMSPG p.131 (3.4-2); p.127 (3.3-18): changes
-- to the CRZ ALT may delete constraints in a route), in the active route
-- and its modification, the speed with the altitude; nothing to execute.
-- Before, they stayed on the LEGS, CLB and DES pages (the paths left them
-- out: FCOM p.1253; notes/ATA-34-61-FMC.md §207, §208).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("crz_alt_delete")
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
local P = fms.ns
local st = P.B747_fmc_route
local R = P.B747_route_model

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL350 (250 t); the
-- route ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA; ALPHA1
-- by DELTA to the ILS 16R (its missed approach's hold); ACTIVATE and EXEC
-- (hold_mod_preds_test's)
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL350", "R1")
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
T.check(st.active and P.B747BR_cruiseAlt == 35000, "the route active, CRZ ALT FL350")

local function find(r, ident, fn)
    for i, l in ipairs(r.legs) do
        if l.fix and l.fix.ident == ident and fn(l) then return i end
    end
end
local function of(p) return function(l) return l.proc == p and not R.is_hold(l) and not l.missed end end
local function hold(l) return R.is_hold(l) and not l.missed end
local function missedHold(l) return R.is_hold(l) and l.missed == true end
-- the procedures' constraints (the synthetic CIFP): the SID's ZZV 230/3000A
-- and ALPHA 12000A, the STAR's ALPHA block 11000-15000 and ZZV 250/10000B,
-- the missed approach's hold at ZZV 4000A
local function con(i)
    local l = st.rte.legs[i]
    return l and string.format("%s/%s%s%s", tostring(l.spd), tostring(l.alt), l.alt2 and ("-" .. l.alt2) or "", l.akind or "")
end
local sidZzv, sidAlpha = find(st.rte, "ZZV", of("SID")), find(st.rte, "ALPHA", of("SID"))
local starAlpha, starZzv = find(st.rte, "ALPHA", of("STAR")), find(st.rte, "ZZV", of("STAR"))
T.equal(con(sidZzv), "230/3000A", "the SID's ZZV")
T.equal(con(sidAlpha), "nil/12000A", "the SID's ALPHA")
T.equal(con(starAlpha), "nil/11000-15000AB", "the STAR's ALPHA: the block")
T.equal(con(starZzv), "250/10000B", "the STAR's ZZV")
-- 250/FL200 at DELTA; a hold at DELTA, its TGT ALT 12000 (the route
-- model, as the LEGS and RTE HOLD pages make them); EXEC
local delta = find(st.rte, "DELTA", of("STAR"))
T.equal(R.set_constraint(st, delta, {spd = 250, alt = 20000, akind = ""}, 35000), nil, "250/FL200 at DELTA")
local ih = R.hold_at(st, delta, 35000)
T.check(ih ~= nil, "HOLD AT DELTA")
T.equal(R.set_constraint(st, ih, {alt = 12000, akind = ""}, 35000), nil, "the hold's TGT ALT 12000")
key("key/execute")
frames(2)
T.check(st.mod == nil and hold(st.rte.legs[ih]) and con(ih) == "nil/12000", "EXEC: the hold at DELTA, 12000: " .. tostring(con(ih)))
-- recount (the hold inserted)
sidZzv, sidAlpha = find(st.rte, "ZZV", of("SID")), find(st.rte, "ALPHA", of("SID"))
starAlpha, starZzv = find(st.rte, "ALPHA", of("STAR")), find(st.rte, "ZZV", of("STAR"))
delta, ih = find(st.rte, "DELTA", of("STAR")), find(st.rte, "DELTA", hold)
local mh = find(st.rte, "ZZV", missedHold)
T.equal(con(mh), "nil/4000A", "the missed approach's hold at ZZV")
-- a modification pending: 13000 at the SID's ZZV (its 230/3000A replaced)
T.equal(R.set_constraint(st, sidZzv, {alt = 13000, akind = ""}, 35000), nil, "13000 at the SID's ZZV: a modification")
T.check(st.mod ~= nil, "MOD")

-- VNAV (the CLB page on the ground): CRZ ALT FL120 at 1L
key("func_key/des")
T.check(line(1):find("CLB"), "the VNAV key: " .. line(1))
enter("FL120", "L1")
T.equal(P.B747BR_cruiseAlt, 12000, "CRZ ALT FL120")
-- the active route: the constraints at or above FL120 deleted, the hold's
-- at it kept (FMSPG p.131)
T.equal(con(sidAlpha), "nil/nil", "the SID's 12000A deleted")
T.equal(con(starAlpha), "nil/nil", "the STAR's block up to 15000 deleted")
T.equal(con(delta), "nil/nil", "DELTA's 250/FL200 deleted, its speed with it")
T.equal(con(ih), "nil/12000", "the hold's 12000 at the cruise altitude kept")
T.equal(con(sidZzv), "230/3000A", "the SID's 230/3000A kept")
T.equal(con(starZzv), "250/10000B", "the STAR's 250/10000B kept")
T.equal(con(mh), "nil/4000A", "the missed approach's hold's 4000A kept")
-- the modification alike, still pending
local m = st.mod and st.mod.legs or {}
local mZzv, mAlpha = find(st.mod, "ZZV", of("SID")), find(st.mod, "ALPHA", of("SID"))
T.check(st.mod ~= nil and m[mZzv].alt == nil and m[mAlpha].alt == nil, "the modification's 13000 and 12000A deleted, still MOD")
T.equal(m[find(st.mod, "DELTA", hold)].alt, 12000, "the modification's hold's 12000 kept")
-- the LEGS page: the SID's ALPHA without its constraint (the
-- modification's), the STAR's ZZV with its own
key("func_key/legs")
local shown = {}
for _ = 1, 4 do
    for n = 3, 11, 2 do shown[#shown + 1] = line(n) end
    key("func_key/next_pg")
end
local function row(ident, text)
    for _, s in ipairs(shown) do
        if s:find("^" .. ident .. "%s") and s:find(text, 1, true) then return true end
    end
end
T.check(not row("ALPHA", "12000A"), "LEGS: no ALPHA 12000A")
T.check(row("ZZV", "250/10000B"), "LEGS: ZZV 250/10000B")
-- ERASE: the active route's ZZV 230/3000A
key("func_key/legs")
key("ls_key/L6")                 -- ERASE
T.check(st.mod == nil and con(sidZzv) == "230/3000A", "ERASE: the active route's 230/3000A")
-- a higher cruise altitude deletes none
key("func_key/des")
enter("FL350", "L1")
T.equal(P.B747BR_cruiseAlt, 35000, "CRZ ALT FL350 again")
T.check(con(starZzv) == "250/10000B" and con(ih) == "nil/12000" and con(sidZzv) == "230/3000A", "nothing deleted")
-- the hold at 12000 now below the cruise altitude: an entry at FL120 and
-- above the hold's 12000 (FL115) deletes it
key("func_key/des")
enter("FL115", "L1")
T.check(P.B747BR_cruiseAlt == 11500 and con(ih) == "nil/nil", "CRZ ALT FL115: the hold's 12000 above it deleted: " .. tostring(con(ih)))
T.equal(con(starZzv), "250/10000B", "the STAR's 250/10000B kept")

T.done()
