-- Run from the repository root with LuaJIT: luajit tests/fms/deparr_arr_rwy_test.lua
-- ARRIVALS (2026-12-01; the MOD audit's group 5, 5-1) in the FMS module as
-- XTLua runs it (tests/lib/xtlua.lua), on the synthetic CIFP of ZZAA (the
-- origin and the destination): the destination's RUNWAYS under its
-- approaches (FCOM p.1343, p.1406), a runway alone with VFR APPR>, RWY EXT
-- and FPA (p.1406-1408; FMSPG p.199-201), the approach intercept "<fix>
-- INTC>" at 6R in flight (FCOM p.1404-1405; FMSPG p.196-199), ROUTE> only
-- on the ground or for an inactive route (FCOM p.1403); CRS REVERSAL AT FA
-- FIX with an intercept course.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("deparr_arr_rwy")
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
local BLANK = string.rep(" ", 24)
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
local function msg() return (line(14):gsub("%s+$", "")) end
-- `s` at column `col` of a blank line
local function at(s, col) return string.rep(" ", col - 1) .. s .. string.rep(" ", 25 - col - #s) end
local R = fms.ns.B747_route_model
local N = fms.ns.B747_navdb
local db = fms.ns.B747_fmc_navdb
local function st() return fms.ns.B747_fmc_route end
local function shown() return R.shown(st()) end
local function last_legs(r, n)
    local out = {}
    for i = math.max(1, #r.legs - n + 1), #r.legs do
        local l = r.legs[i]
        out[#out + 1] = l.disc and "DISC" or R.leg_name(l)
    end
    return table.concat(out, " ")
end
local function leg_of(r, ident)
    for _, l in ipairs(r.legs) do if l.fix and l.fix.ident == ident then return l end end
    return nil
end
local function air(on)
    rt:set("sim/flightmodel/failures/onground_any", on and 0 or 1)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", on and 0 or 1)
    frames(0.5)
end
-- a course as the CDU shows it (magnetic at `p`)
local function mag(crs, p)
    local var = N.variation(db, p.lat, p.lon) or 0
    return math.floor((crs - var) % 360 + 0.5) % 360
end
local thr16 = {lat = 35.01, lon = 140.005}   -- RW16R's threshold (ZZAA.dat)
local thr34 = {lat = 34.983333, lon = 140.016667}
local rwy16 = R.course(thr16.lat, thr16.lon, thr34.lat, thr34.lon)

-- RTE 1 ZZAA to ZZAA, DIRECT ALPHA, DIRECT DELTA, not active
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZAA", "R1")
key("func_key/next_pg")
enter("ALPHA", "R1")
key("ls_key/L1")                 -- SELECT DESIRED WPT: the nearer ALPHA
enter("DELTA", "R2")

-------------------------------------------------------------------------
-- 5-1 ARRIVALS: the destination's runways, a runway alone (inactive route)
key("func_key/clb")              -- the DEP/ARR INDEX (no active route)
key("ls_key/R2")
T.check(line(1):find("ZZAA ARRIVALS", 1, true) ~= nil, "2R: ZZAA ARRIVALS")
T.equal(small(2), " STARS        APPROACHES", "the titles small")
T.equal(line(2), at("RTE 1", 10), "RTE 1 large, the 10th-14th columns (FCOM p.1401)")
T.equal(line(3), "ALPHA1            ILS16R", "ALPHA1, ILS16R")
T.equal(small(4), at("RUNWAYS", 18), "RUNWAYS under the approaches")
T.equal(line(5), "BRAVO1               16R", "BRAVO1, the runway 16R")
T.equal(line(7), at("34L", 22), "the runway 34L")
key("ls_key/R2")
T.equal(shown().appr and shown().appr.kind, "RWY", "16R selected: a runway alone in the route")
T.equal(last_legs(shown(), 2), "DISC RW16R", "the runway after a discontinuity, the route's end")
T.equal(small(2), " STARS           RUNWAYS", "RUNWAYS over it (FCOM p.1407)")
T.equal(line(3), "ALPHA1       <SEL>   16R", "<SEL> in the 14th-18th, the runway in the 22nd (FCOM p.1407)")
T.equal(line(5), "BRAVO1         VFR APPR>", "VFR APPR> at 2R")
T.equal(small(6), at("RWY EXT", 18), "RWY EXT at 3R")
T.equal(line(7), at("--.-", 19), "its dashes to the 22nd")
T.equal(small(7), at("NM", 23), "NM small")
T.equal(line(9), BLANK, "no FPA without the VFR approach")
T.check(line(13):find("ROUTE>$") ~= nil, "an inactive route: ROUTE> (FCOM p.1403)")
-- RWY EXT (FCOM p.1407; FMSPG p.200)
enter("26", "R3")
T.equal(msg(), "INVALID ENTRY", "RWY EXT 26: INVALID ENTRY (1.0-25.0)")
enter("0.5", "R3")
T.equal(msg(), "INVALID ENTRY", "RWY EXT 0.5: INVALID ENTRY")
clear()
key("key/del")
key("ls_key/R3")
T.equal(msg(), "INVALID DELETE", "RWY EXT DELETE: INVALID DELETE (estimate)")
enter("5", "R3")
T.equal(msg(), "", "RWY EXT 5")
T.equal(line(7), at(" 5.0", 19), "5.0")
T.equal(line(5), "BRAVO1                  ", "the entry deletes VFR APPR> (FCOM p.1407)")
T.equal(last_legs(shown(), 3), "DISC RX16R RW16R", "the runway extension fix RX16R before the runway (FMSPG p.200)")
do
    local rx = leg_of(shown(), "RX16R").fix
    local c, d = R.course(rx.lat, rx.lon, thr16.lat, thr16.lon)
    T.near(d, 5, 0.01, "RX16R 5 nm from the threshold")
    T.near(c, rwy16, 0.1, "on the centreline")
    T.check(leg_of(shown(), "RX16R").alt == nil, "no constraint at RX16R (the sources give none)")
end
enter("12.5", "R3")
T.near(shown().appr.ext, 12.5, 1e-9, "RWY EXT 12.5")
-- the runway again: its extension gone, VFR APPR> back
key("ls_key/R1")
T.equal(shown().appr.ext, nil, "the runway selected again: no extension")
T.equal(line(5), "BRAVO1         VFR APPR>", "VFR APPR> again")
-- VFR APPR> (FCOM p.1407-1408)
key("ls_key/R2")
T.equal(shown().appr.kind, "VFR", "VFR APPR>: the VFR approach")
T.equal(line(3), "ALPHA1       <SEL>VFR16R", "<SEL>VFR16R (FCOM p.1408)")
T.equal(line(5), "BRAVO1                  ", "no VFR APPR>")
T.equal(line(7), at(" 8.0", 19), "RWY EXT 8.0")
T.equal(small(8), at("FPA", 22), "FPA at 4R")
T.equal(line(9), at("3.0", 22), "3.0")
T.equal(last_legs(shown(), 3), "DISC FA16R RW16R", "following discontinuity, FA16R and the runway")
do
    local fa = leg_of(shown(), "FA16R")
    local c, d = R.course(fa.fix.lat, fa.fix.lon, thr16.lat, thr16.lon)
    T.near(d, 8, 0.01, "FA16R 8 nm from the threshold")
    T.near(c, rwy16, 0.1, "on the centreline")
    T.check(fa.spd == 170 and fa.alt == 2100 and fa.akind == "", "170 kt / 2,000 ft above the threshold (100 ft): 170/2100")
    local rw = leg_of(shown(), "RW16R")
    T.check(rw.alt == 150 and rw.vangle == -3, "the runway at 50 ft above it, 3.0 degrees down")
    T.equal(fa.via, "VFR16R", "the legs' VIA: VFR16R")
end
enter("5", "R3")
T.equal(msg(), "INVALID ENTRY", "the VFR approach's RWY EXT cannot be changed (FCOM p.1408)")
enter("4.0", "R4")
T.equal(msg(), "INVALID ENTRY", "FPA 4.0: INVALID ENTRY (2.4-3.7)")
enter("2.3", "R4")
T.equal(msg(), "INVALID ENTRY", "FPA 2.3: INVALID ENTRY")
enter("3.5", "R4")
T.equal(msg(), "", "FPA 3.5")
T.equal(line(9), at("3.5", 22), "3.5")
T.equal(leg_of(shown(), "RW16R").vangle, -3.5, "the path 3.5 degrees down")
enter("2.4", "R4")
T.equal(leg_of(shown(), "RW16R").vangle, -2.4, "FPA 2.4: valid")
-- in flight with the route inactive: ROUTE> still (FCOM p.1403)
air(true)
T.check(line(13):find("ROUTE>$") ~= nil, "in flight, an inactive route: ROUTE>: " .. line(13))
air(false)

-- the STAR ALPHA1 with the VFR approach (ALPHA1 serves all the runways),
-- ACTIVATE and EXEC
key("ls_key/L1")
T.check(shown().star and shown().star.name == "ALPHA1" and shown().appr.kind == "VFR", "ALPHA1 with the VFR approach")
key("func_key/fpln")
key("ls_key/R6")
key("key/execute")
T.check(st().active and not st().mod, "RTE 1 active")

-------------------------------------------------------------------------
-- 5-1 the approach intercept in flight (FCOM p.1404-1405; FMSPG p.196-199),
-- the airplane 60 NM from ZZAA (no waypoint sequenced while the page is used)
rt:set("sim/flightmodel/position/latitude", 36)
rt:set("sim/flightmodel/position/longitude", 139.5)
air(true)
key("func_key/clb")
T.check(line(1):find("ZZAA ARRIVALS", 1, true) ~= nil, "the DEP ARR key in the air: ARRIVALS")
T.check(shown().appr and shown().appr.kind == "VFR", "the active route's arrival: the VFR approach")
T.equal(line(13), "<INDEX       FA16R INTC>", "6R: FA16R INTC>, no ROUTE> in flight (FCOM p.1403, p.1408)")
-- ILS16R: its first fix ZA002 (FCOM p.1404: CI32R INTC>)
key("ls_key/R1")
T.equal(line(3), "ALPHA1<ACT>  <SEL>ILS16R", "ILS16R selected")
T.equal(line(13), "<ERASE       ZA002 INTC>", "its first fix: ZA002 INTC>")
-- its transition ZZV: the FAF ZA001 (FCOM p.1405: PELLY INTC)
key("ls_key/R2")
T.equal(line(5), "DELTA        <SEL>ZZV   ", "the transition ZZV")
T.equal(line(13), "<ERASE       ZA001 INTC>", "a transition selected: the FAF ZA001 INTC>")
-- INTC>: MOD RTE 1 LEGS, ZA001 the active waypoint, the approach course
key("ls_key/R6")
frames(0.6)
T.check(line(1):find("MOD RTE 1 LEGS", 1, true) ~= nil, "INTC>: the RTE LEGS page with the modification: " .. line(1))
T.check(line(3):find("^ZA001") ~= nil, "ZA001 the active waypoint: " .. line(3))
local legs = st().mod.legs
T.check(legs[1].fix.ident == "ZA001" and legs[1].dto, "the legs before it gone, a direct-to's leg")
do
    local ra = fms.ns.B747_fmc_navdb and leg_of(st().mod, "RW16R").fix
    local want = mag(R.course(legs[1].fix.lat, legs[1].fix.lon, ra.lat, ra.lon), legs[1].fix)
    T.equal(legs[1].crs, want, "its intercept course: ZA001 to the runway (FMSPG p.197)")
    T.equal(line(13), string.format("<ERASE%18s", string.format("%03d`", want)), "INTC CRS at 6R: " .. line(13))
end
T.check(not line(9):find("ABEAM", 1, true) and not line(11):find("RTE COPY", 1, true),
    "no ABEAM PTS or RTE COPY prompt (FMSPG p.197)")
key("key/execute")
T.check(not st().mod and st().rte.legs[1].fix.ident == "ZA001", "EXEC: ZA001 the active waypoint")
-- a runway alone: RW16R INTC> with the runway's course; with RWY EXT RX16R
key("func_key/clb")
key("ls_key/R2")                 -- the runway 16R (after ILS16R, under RUNWAYS)
T.equal(shown().appr and shown().appr.kind, "RWY", "16R alone")
T.equal(line(13), "<ERASE       RW16R INTC>", "RW16R INTC> (FCOM p.1407)")
enter("10", "R3")
T.equal(line(13), "<ERASE       RX16R INTC>", "with RWY EXT: RX16R INTC> (FMSPG p.199)")
key("ls_key/R6")
T.check(st().mod.legs[1].fix.ident == "RX16R", "RX16R the active waypoint")
T.equal(st().mod.legs[1].crs, mag(rwy16, leg_of(st().mod, "RX16R").fix), "its course the runway's")
key("ls_key/L6")                 -- ERASE on LEGS
T.check(not st().mod, "ERASE")
key("func_key/clb")
key("ls_key/R2")
key("ls_key/R6")
T.check(st().mod.legs[1].fix.ident == "RW16R", "RW16R INTC>: the runway the active waypoint")
T.equal(st().mod.legs[1].crs, mag(rwy16, thr16), "the course the runway's heading (FMSPG p.197)")
key("ls_key/L6")
-- the origin's and OTHER's ARRIVALS in flight: no INTC, no ROUTE> (FMSPG p.196)
key("func_key/clb")
key("ls_key/L6")
key("ls_key/R1")
T.equal(line(13), "<INDEX                  ", "the origin's ARRIVALS in flight: 6R blank")
air(false)
T.check(line(13):find("ROUTE>$") ~= nil, "on the ground: ROUTE>")

-- CRS REVERSAL AT FA FIX (FCOM p.1435) with an intercept course: the FAF
-- entered on that course, not from the airplane (2026-12-01: the approach
-- intercept to a FAF from beyond it gave the message until EXEC)
do
    local za1 = {kind = "WPT", ident = "ZA001", lat = 35.05, lon = 140.05}
    local beyond = {lat = 34.9, lon = 139.9}
    local legs = {{fix = za1, faf = true, dto = true, from = beyond}, {fix = {kind = "RWY", ident = "RW16R", lat = thr16.lat, lon = thr16.lon}}}
    local r = {legs = legs, passed = {}}
    T.check(R.crs_reversal(st(), r), "a direct-to to the FAF from beyond it: CRS REVERSAL AT FA FIX")
    legs[1].crs = mag(R.course(za1.lat, za1.lon, thr16.lat, thr16.lon), za1)
    T.check(not R.crs_reversal(st(), r), "with the approach's course as its intercept course: none")
end

T.done()
