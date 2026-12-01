-- Run from the repository root with LuaJIT: luajit tests/fms/mod_vnav_test.lua
-- (2026-12-01, the MOD audit's group 2) The VNAV pages with a modification
-- pending, in the FMS module as XTLua runs it (tests/lib/xtlua.lua), on the
-- synthetic CIFP of ZZAA (mod_preds_test's route: ZULU1 with ZZV
-- 230/3000A and ALPHA 12000A, ALPHA1 to the ILS 16R).
--   2-1: the MOD CLB page after CLB DIR> (FCOM p.1238 (11.31.4): a
--        modification shows MOD in the title, the page the modified data;
--        p.1329 (11.41.5): CLB DIR deletes the constraints): 1R from the
--        modification (before, AT ZZV 230/3000A stayed), 6R from it (before,
--        CLB DIR> stayed); the 1R DELETE makes the page MOD (before, ACT
--        with ERASE) and deletes the modification's same leg (before, the
--        active route's index on the modification's legs: another leg);
--        the MOD DES page after DES DIR> the same (FCOM p.1393 (11.43.5)).
--   2-3: ENG OUT's MOD E/O CRZ page's ETA/FUEL the engine-out predictions,
--        ALL ENG's MOD CRZ page's the all-engine ones (FCOM p.1350
--        (11.42.6); FMSPG p.115 (3.3-6); estimate: the state EXEC would
--        make). Before, the active state's on both.
--   2-4: ALL ENG's MOD CRZ page's 3L EPR blank (FMSPG p.132 (3.4-3)).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("mod_vnav")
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
local function clear() for _ = 1, 30 do rt:command(K .. "key/clear") end frames(0.1) end
local function enter(text, lsk)
    clear()
    for ch in text:gmatch(".") do
        local k = ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local function delete(lsk) clear() rt:command(K .. "key/del") frames(0.1) key("ls_key/" .. lsk) end
local function pad() return (line(14):gsub("%s+$", "")) end
local P = fms.ns
local EXEC_L = "laminar/B747/fms/exec_light_pilot"
local MCPA = "laminar/B747/autopilot/heading/altitude_dial_ft"
local VN = "laminar/B747/fms/vnav/"

-- PERF INIT: COST INDEX 100, STEP SIZE 0, CRZ ALT FL250 (250 t); the
-- route ZZAA to ZZAA by ZULU1 and ALPHA1 (mod_preds_test's), ACTIVATE, EXEC
key("func_key/index")
enter("100", "L5")
enter("0", "R5")
enter("FL250", "R1")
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
frames(1)
local st = P.B747_fmc_route
T.check(st.active, "the route active")
-- the SID's leg to a fix in a route (its index), nil without one
local function sid(r, ident)
    for i, l in ipairs(r.legs) do
        if l.proc == "SID" and l.fix and l.fix.ident == ident then return i, l end
    end
    return nil
end
local _, z0 = sid(st.rte, "ZZV")
local _, a0 = sid(st.rte, "ALPHA")
T.check(z0 and a0 and z0.alt == 3000 and z0.spd == 230 and a0.alt == 12000, "the SID's ZZV 230/3000A and ALPHA 12000A")

-- in the climb at 2,000 ft, the MCP at 20,000 (the audit's case)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 2000)
rt:set(MCPA, 20000)
frames(11)
T.equal(rt:get(VN .. "phase"), 1, "at 2,000 ft in the air: the climb")
key("func_key/des")
T.check(line(1):find("ACT .* CLB"), "the active CLB page: " .. line(1))
T.check(small(2):find("AT ZZV$") and line(3):find("230/3000A$"), "1R AT ZZV 230/3000A: " .. small(2) .. "|" .. line(3))
T.check(line(13):find("CLB DIR>$"), "6R CLB DIR>: " .. line(13))

-- 2-1: CLB DIR>: the MOD CLB page shows the modification's data (FCOM
-- p.1238 (11.31.4)): 1R ZZV's speed constraint alone (CLB DIR deletes the
-- altitude constraints only: FCOM p.1329 (11.41.5)), no CLB DIR> (none
-- left between the airplane and CRZ ALT on the modification)
key("ls_key/R6")
frames(0.5)
T.check(st.mod ~= nil and rt:get(EXEC_L) == 1, "CLB DIR: a modification, EXEC lit")
T.check(select(2, sid(st.mod, "ZZV")).alt == nil and select(2, sid(st.mod, "ALPHA")).alt == nil, "ZZV's 3000A and ALPHA's 12000A deleted on it")
T.check(line(1):find("MOD .* CLB"), "MOD ... CLB: " .. line(1))
T.check(not line(3):find("3000"), "1R not the active route's 230/3000A (before, it stayed): " .. line(3))
T.check(small(2):find("AT ZZV$") and line(3):find("230/$"), "1R AT ZZV 230/ (its speed constraint kept): " .. small(2) .. "|" .. line(3))
T.check(not line(13):find("CLB DIR>"), "no CLB DIR> on the MOD page (before, it stayed): " .. line(13))
T.check(line(13):find("^<ERASE"), "6L ERASE: " .. line(13))
-- a second push does nothing (no prompt on the MOD page)
local edits = st.edits
key("ls_key/R6")
T.equal(st.edits, edits, "6R pushed again: no change")
-- ERASE: the active page again
key("ls_key/L6")
T.check(st.mod == nil and line(1):find("ACT .* CLB") and line(3):find("230/3000A$") and line(13):find("CLB DIR>$"),
    "ERASE: ACT, 1R 230/3000A, CLB DIR> again: " .. line(1) .. "|" .. line(3) .. "|" .. line(13))
T.check(not P.B747_fms_vnav_page_mod(1), "the CLB page not MOD")

-- 2-1: the 1R DELETE on the active page: the page MOD (before, ACT with
-- ERASE at 6L), its 1R the modification's (ZZV's speed alone)
delete("R1")
T.check(st.mod ~= nil and select(2, sid(st.mod, "ZZV")).alt == nil and select(2, sid(st.rte, "ZZV")).alt == 3000
    and select(2, sid(st.mod, "ALPHA")).alt == 12000, "1R DELETE: ZZV's 3000A off the modification, ALPHA's kept")
T.check(line(1):find("MOD .* CLB") and not line(1):find("ACT"), "the page MOD (before, ACT): " .. line(1))
T.check(line(3):find("230/$") and line(13):find("^<ERASE"), "1R 230/, ERASE: " .. line(3) .. "|" .. line(13))
key("ls_key/L6")
T.check(st.mod == nil and line(1):find("ACT .* CLB"), "ERASE: ACT again: " .. line(1))

-- 2-1: a modification made elsewhere (its legs one shorter at the front:
-- ZZV one index earlier on it); the page not MOD (its 1R the active
-- route's ZZV), its DELETE takes ZZV's constraint off the modification's
-- same leg. Before, the active route's index on the modification's legs:
-- ALPHA's 12000A went
local zi = sid(st.rte, "ZZV")
local m = P.B747_route_model.edit(st)
table.remove(m.legs, 1)
T.check(zi > 1 and sid(m, "ZZV") == zi - 1, "ZZV one index earlier on the modification: " .. zi .. ", " .. tostring(sid(m, "ZZV")))
P.B747_fmc_route_changed()
frames(0.5)
key("func_key/des")
T.check(line(1):find("ACT .* CLB") and line(3):find("230/3000A$"), "another page's modification: ACT, 1R the active route's: " .. line(1) .. "|" .. line(3))
delete("R1")
T.check(select(2, sid(st.mod, "ZZV")).alt == nil, "DELETE: ZZV's 3000A off the modification's ZZV")
T.equal(select(2, sid(st.mod, "ALPHA")).alt, 12000, "ALPHA's 12000A kept (before, deleted by the active route's index)")
T.equal(select(2, sid(st.rte, "ZZV")).alt, 3000, "the active route's ZZV 3000A until EXEC")
T.check(line(1):find("MOD .* CLB"), "the page MOD: " .. line(1))
key("ls_key/L6")
T.check(st.mod == nil, "ERASE")
-- with the modification without the leg (a DIRECT TO past ZZV): INVALID
-- DELETE (estimate), nothing deleted
key("func_key/legs")
enter("DELTA", "L1")
frames(0.5)
T.check(st.mod ~= nil and st.mod.legs[1].fix.ident == "DELTA", "DIRECT TO DELTA")
key("func_key/des")
delete("R1")
T.equal(pad(), "INVALID DELETE", "1R DELETE of ZZV, not on the modification: INVALID DELETE")
clear()
key("ls_key/L6")
T.check(st.mod == nil, "ERASE")
-- (2-3) ENG OUT> on the CLB page: the MOD E/O CLB page's 1R by the
-- engine-out predictions, its DELETE the constraint the page shows. Here
-- those predictions given with the T/C at once (no climb constraint: 1R
-- blank): DELETE INVALID DELETE (before, the all-engine predictions' ZZV
-- went, a constraint the page did not show)
key("func_key/des")
key("ls_key/R5")                 -- ENG OUT>
T.check(P.B747_fms_eo().mod == "ENG OUT" and line(1):find("MOD E/O"), "ENG OUT>: MOD E/O CLB: " .. line(1))
local realEoPreds = P.B747_fms_eo_mod_preds
P.B747_fms_eo_mod_preds = function() return {pts = {}, sc = {}, tc = 0}, false end
key("func_key/des")
T.check(not line(3):find("3000A"), "1R by the engine-out predictions (here none before their T/C): " .. line(3))
delete("R1")
T.check(pad() == "INVALID DELETE" and st.mod == nil, "DELETE: INVALID DELETE, nothing deleted (before, ZZV's 3000A): " .. pad())
clear()
P.B747_fms_eo_mod_preds = realEoPreds
key("ls_key/L6")                 -- ERASE
T.check(P.B747_fms_eo().mod == nil and line(1):find("ACT .* CLB") and line(3):find("230/3000A$"), "ERASE: ACT ... CLB, ZZV again: " .. line(1) .. "|" .. line(3))

-- 2-3 and 2-4: ENG OUT> in the cruise at FL250: the MOD E/O CRZ page's
-- ETA/FUEL from the engine-out predictions (FCOM p.1350 (11.42.6): "The
-- modified page displays engine out performance limitations"; FMSPG p.115
-- (3.3-6); the state EXEC would make: estimate). Before, the all-engine
-- ones (the audit: 0035z/36.6 on both pages)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 25000)
rt:set(MCPA, 25000)
frames(11)
T.equal(rt:get(VN .. "phase"), 2, "at FL250: the cruise")
local function ends(text, tail) return text:sub(-#tail) == tail end
local function etafuel(p)
    local _, h, mi = P.get_ETA_for_Distance(0, p.dest.t)
    return string.format("%02d%02dz/%.1f", h, mi, p.dest.fuel / 1000)
end
local eo = P.B747_fms_eo()
local act = P.B747_fms_preds()
key("func_key/des")
T.check(line(1):find("ACT .* CRZ"), "the active CRZ page: " .. line(1))
T.check(ends(line(7), etafuel(act)), "3R the active predictions' ETA/FUEL " .. etafuel(act) .. ": " .. line(7))
T.check(line(7):find("^%d%.%d%d"), "3L EPR on the active page: " .. line(7))
key("ls_key/R5")                 -- ENG OUT>
T.check(eo.mod == "ENG OUT" and line(1):find("MOD E/O .*CRZ"), "ENG OUT>: MOD E/O ... CRZ: " .. line(1))
local ep, making = P.B747_fms_eo_mod_preds()
T.check(ep ~= nil and making == false, "the engine-out modification's predictions, made at once")
T.check(ep and ep.dest.t > act.dest.t + 60,
    string.format("engine out (E/O LRC): later at the destination (%.0f s, %.0f kg; all engines %.0f s, %.0f kg)",
    ep and ep.dest.t or -1, ep and ep.dest.fuel or -1, act.dest.t, act.dest.fuel))
T.check(ends(line(7), etafuel(ep)) and not ends(line(7), etafuel(act)),
    "3R the engine-out ETA/FUEL " .. etafuel(ep) .. " (before, the all-engine " .. etafuel(act) .. "): " .. line(7))
T.check(not line(7):find("^%S"), "3L blank on the MOD page: " .. line(7))
T.check(P.B747_fms_preds().dest.t == act.dest.t or math.abs(P.B747_fms_preds().dest.t - act.dest.t) < 30,
    "the active predictions still all-engine (VNAV's, the ND's)")
-- the MOD page's speed changed: made again at once
key("ls_key/L5")                 -- <E/O SPD
local ep2, making2 = P.B747_fms_eo_mod_preds()
T.check(ep2 ~= nil and making2 == false and ep2 ~= ep, "<E/O SPD: made again at once")
T.check(ends(line(7), etafuel(ep2)), "3R with the minimum drag speed: " .. line(7))
key("ls_key/R6")                 -- LRC>
ep = P.B747_fms_eo_mod_preds()
-- EXEC: the active predictions the engine-out ones as the modification's
key("key/execute")
frames(11)
T.check(eo.active and eo.mod == nil, "EXEC: ENG OUT active")
local act2 = P.B747_fms_preds()
T.check(act2 and math.abs(act2.dest.t - ep.dest.t) < 60 and math.abs(act2.dest.fuel - ep.dest.fuel) < 300,
    string.format("the active predictions as the modification's were (%.0f, %.0f s; %.0f, %.0f kg)",
    act2 and act2.dest.t or -1, ep.dest.t, act2 and act2.dest.fuel or -1, ep.dest.fuel))
-- ALL ENG>: the MOD CRZ page's ETA/FUEL the all-engine ones, its 3L EPR
-- blank (FMSPG p.132 (3.4-3); before, shown, and the engine-out ETA/FUEL)
key("func_key/des")
key("ls_key/R5")                 -- ALL ENG>
T.check(eo.mod == "ALL ENG" and line(1):find("MOD .*CRZ") and not line(1):find("E/O"), "ALL ENG>: MOD ... CRZ: " .. line(1))
local ap = P.B747_fms_eo_mod_preds()
T.check(ap and math.abs(ap.dest.t - act.dest.t) < 60 and math.abs(ap.dest.fuel - act.dest.fuel) < 300,
    string.format("ALL ENG's predictions the all-engine ones (%.0f, %.0f s)", ap and ap.dest.t or -1, act.dest.t))
T.check(ends(line(7), etafuel(ap)) and not ends(line(7), etafuel(act2)),
    "3R the all-engine ETA/FUEL " .. etafuel(ap) .. " (before, the engine-out " .. etafuel(act2) .. "): " .. line(7))
T.check(not line(7):find("^%S"), "3L EPR blank on MOD ECON CRZ (before, shown): " .. line(7))
key("ls_key/L6")                 -- ERASE
T.check(eo.mod == nil and eo.active and P.B747_fms_eo_mod_preds() == nil, "ERASE: ENG OUT still active, no modification's predictions")
key("ls_key/R5")                 -- ALL ENG>
key("key/execute")
frames(11)
T.check(not eo.active and eo.mod == nil, "ALL ENG and EXEC: all engines again")
key("func_key/des")
T.check(line(1):find("ACT .* CRZ") and line(7):find("^%d%.%d%d"), "the active CRZ page's EPR again: " .. line(1) .. "|" .. line(7))

-- 2-1: DES DIR>: the MOD DES page's 1R the modification's (FCOM p.1393
-- (11.43.5): DES DIR deletes the constraints between the airplane and the
-- MCP altitude). In the cruise at FL250 with the T/D ahead (given: 80 NM),
-- DES NOW and EXEC (pred_glue_test's), then the descent with the MCP at
-- 10,000: the STAR's ALPHA 11000A15000B goes, ZZV 250/10000B stays (its
-- DES DIR> on the MOD page with it)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 25000)
rt:set(MCPA, 10000)
frames(11)
local realTd = P.B747_fms_vnav_td
P.B747_fms_vnav_td = function() return 80 end
key("func_key/des")
key("func_key/next_pg")
key("ls_key/R6")                 -- DES NOW>
key("key/execute")
P.B747_fms_vnav_td = realTd
frames(11)
T.equal(rt:get(VN .. "phase"), 3, "DES NOW and EXEC: the descent")
key("func_key/des")
T.check(line(1):find("ACT .* DES") and small(2):find("AT ALPHA$") and line(3):find("/11000AFL150B$"),
    "the active DES page: 1R AT ALPHA /11000AFL150B: " .. line(1) .. "|" .. small(2) .. "|" .. line(3))
T.check(line(13):find("DES DIR>$"), "6R DES DIR>: " .. line(13))
key("ls_key/R6")
frames(0.5)
local _, ma = nil, nil
for _, l in ipairs(st.mod and st.mod.legs or {}) do if l.proc == "STAR" and l.fix and l.fix.ident == "ALPHA" then ma = l end end
T.check(st.mod ~= nil and ma and ma.alt == nil, "DES DIR: ALPHA's window deleted on the modification")
T.check(line(1):find("MOD .* DES"), "MOD ... DES: " .. line(1))
T.check(small(2):find("AT ZZV$") and line(3):find("250/10000B$"),
    "1R the modification's next: AT ZZV 250/10000B (before, the active route's ALPHA): " .. small(2) .. "|" .. line(3))
T.check(line(13):find("DES DIR>$"), "DES DIR> on the MOD page from its ZZV 10000B (between the airplane and the E/D: FCOM p.1393): " .. line(13))
key("ls_key/L6")
T.check(st.mod == nil and line(1):find("ACT .* DES") and line(3):find("/11000AFL150B$"), "ERASE: the active page's ALPHA again: " .. line(3))

-- (2026-12-01; X-Plane's s451) the MCP at 2,000 ft: DES DIR deletes the
-- STAR's and the approach's constraints down to it (ZA001 3000A the last);
-- the runway's own leg (the E/D's) is left, below the MCP, and is no
-- constraint between the airplane and the E/D (FCOM p.1393 (11.43.5)): no
-- DES DIR> on the MOD page. Before, the runway's leg kept it up: RJBB's
-- CIFP in X-Plane gives RW06L 63 ft over an E/D of 59 ft (the threshold's
-- elevation + 50), so here the runway's leg 4 ft over the E/D too
for _, l in ipairs(st.rte.legs) do
    if l.fix and l.fix.kind == "RWY" and l.proc ~= "SID" then l.alt = l.alt + 4 end
end
rt:set(MCPA, 2000)
frames(0.5)
key("func_key/des")
T.check(line(13):find("DES DIR>$"), "the MCP at 2,000 ft: DES DIR> (ALPHA's window, ZZV, ZA002 and ZA001 ahead): " .. line(13))
key("ls_key/R6")
frames(0.5)
T.check(line(1):find("MOD .* DES"), "DES DIR to 2,000 ft: MOD ... DES: " .. line(1))
local left = {}
for _, l in ipairs(st.mod and st.mod.legs or {}) do
    if l.alt and l.fix and l.fix.kind == "RWY" then left[#left + 1] = l.fix.ident end
end
T.check(#left == 1, "the runway's leg left (below the MCP): " .. table.concat(left, " "))
T.check(not line(13):find("DES DIR>"), "no DES DIR> with only the runway's leg (the E/D's) left before the E/D: " .. line(13))
key("ls_key/L6")
T.check(st.mod == nil, "ERASE")

T.done()
