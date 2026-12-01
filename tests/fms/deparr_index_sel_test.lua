-- Run from the repository root with LuaJIT: luajit tests/fms/deparr_index_sel_test.lua
-- DEP/ARR (2026-12-01; the MOD audit's group 5) in the FMS module as XTLua
-- runs it (tests/lib/xtlua.lua), on the synthetic CIFP of ZZAA (the origin
-- and the destination) and ZZBB:
--  - 5-2 DEP/ARR INDEX: the origin's ARR> (its ARRIVALS viewed, none
--    selected) and DEP OTHER ARR (OTHER's airport viewed: FCOM
--    p.1299-1300);
--  - 5-3 DEPARTURES: <ACT> on a runway the modification does not change,
--    all the options again after EXEC and ERASE (FCOM p.1302 item 5,
--    p.1404 item 2);
--  - 5-4 the columns of FCOM's figures, RTE 1 large (FCOM p.1301, p.1401).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("deparr_index_sel")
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
-- 5-2 the DEP/ARR INDEX (FCOM p.1299-1300)
key("func_key/clb")
T.check(line(1):find("DEP/ARR INDEX", 1, true) ~= nil, "the INDEX: " .. line(1))
T.equal(line(3), "<DEP     ZZAA       ARR>", "1L DEP and 1R the origin's ARR (FCOM p.1299's figure)")
T.equal(line(5), "         ZZAA       ARR>", "2R the destination's ARR")
T.equal(line(12), " DEP     OTHER      ARR ", "the 6th line's title: DEP OTHER ARR (large: FMSPG p.88)")
T.equal(line(13), "<----              ---->", "OTHER's prompts")
-- the origin's ARRIVALS: its arrivals viewed (an air turnback's: FCOM
-- p.1300, p.1343), none selected into the route
key("ls_key/R1")
T.check(line(1):find("ZZAA ARRIVALS", 1, true) ~= nil, "1R: the origin's ARRIVALS: " .. line(1))
T.equal(line(2), at("RTE 1", 10), "the route's: RTE 1")
key("ls_key/L1")
key("ls_key/R1")
T.check(shown().star == nil and shown().appr == nil, "the origin's ARRIVALS: nothing selected into the route")
T.check(not line(3):find("<SEL>", 1, true), "no <SEL>: " .. line(3))
T.check(line(13):find("ROUTE>$") ~= nil, "on the ground: ROUTE> (FCOM p.1403): " .. line(13))
-- OTHER (FCOM p.1300): a four-character identifier in the database
key("ls_key/L6")
T.check(line(1):find("DEP/ARR INDEX", 1, true) ~= nil, "6L: the INDEX again")
enter("ZZZZ", "L6")
T.equal(msg(), "NOT IN DATA BASE", "OTHER ZZZZ: NOT IN DATA BASE")
enter("ZZ1", "R6")
T.equal(msg(), "INVALID ENTRY", "OTHER ZZ1: INVALID ENTRY")
clear()
key("ls_key/L6")
T.check(line(1):find("DEP/ARR INDEX", 1, true) ~= nil, "OTHER with an empty scratchpad: nothing")
enter("ZZBB", "L6")
T.check(line(1):find("ZZBB DEPARTURES", 1, true) ~= nil, "OTHER DEP: ZZBB DEPARTURES: " .. line(1))
T.equal(msg(), "", "the scratchpad emptied")
T.equal(line(2), BLANK, "no route's RTE line on OTHER's page (estimate)")
T.equal(line(3), at("09", 22), "ZZBB's runway 09")
key("ls_key/R1")
T.equal(line(3), at("09", 22), "OTHER: viewed, not selected (FCOM p.1300)")
key("ls_key/L6")
enter("ZZBB", "R6")
T.check(line(1):find("ZZBB ARRIVALS", 1, true) ~= nil, "OTHER ARR: ZZBB ARRIVALS: " .. line(1))
T.equal(line(3), "NONE              RNV09 ", "NONE (no STAR), the approach from the 19th column (FCOM p.1401)")
T.equal(small(2), " STARS        APPROACHES", "STARS, APPROACHES (the 15th-24th: FCOM p.1401)")
key("ls_key/R1")
key("ls_key/R2")
T.check(shown().appr == nil, "OTHER: nothing selected into the route")
T.check(not line(3):find("<SEL>", 1, true), "no <SEL>: " .. line(3))

-------------------------------------------------------------------------
-- 5-3 DEPARTURES during a modification (FCOM p.1302 item 5)
key("ls_key/L6")                 -- INDEX (no modification: the route is inactive)
key("ls_key/L1")
key("ls_key/R2")                 -- 34L
T.equal(line(3), "ZULU1        <SEL>   34L", "34L selected on the inactive route: <SEL>, the SIDs that serve it")
key("func_key/fpln")
key("ls_key/R6")
key("key/execute")
T.check(st().active and not st().mod, "RTE 1 active")
key("func_key/clb")
T.check(line(1):find("ZZAA DEPARTURES", 1, true) ~= nil, "DEPARTURES on the ground")
T.equal(line(5), "YANKE1       <ACT>   34L", "34L <ACT> (5-4: <ACT> in the 14th-18th)")
-- a modification elsewhere: the STAR ALPHA1 on ARRIVALS
key("ls_key/L6")
key("ls_key/R2")
key("ls_key/L1")
T.check(st().mod ~= nil and shown().star ~= nil, "ALPHA1: a modification")
T.check(line(3):find("^ALPHA1<SEL>") ~= nil, "ALPHA1 <SEL>: " .. line(3))
-- ERASE: the lists shown again (FCOM p.1404 item 2)
key("ls_key/L6")
T.check(st().mod == nil, "6L ERASE: the modification gone")
T.equal(line(3), "ALPHA1            ILS16R", "after ERASE all the options again")
key("ls_key/L1")
T.check(st().mod ~= nil, "ALPHA1 again: a modification")
key("func_key/clb")
T.check(line(1):find("ZZAA DEPARTURES", 1, true) ~= nil, "DEPARTURES during the modification")
T.equal(line(5), "YANKE1       <ACT>   34L",
    "the runway the modification does not change: <ACT> (before, <SEL>: the audit's A12)")
key("ls_key/R1")                 -- 16R
T.equal(line(3), "ZULU1        <SEL>   16R", "16R: <SEL>")
T.equal(line(5), "YANKE1                  ", "34L no longer shows")
key("key/execute")
T.check(not st().mod, "EXEC")
T.equal(line(3), "ZULU1        <ACT>   16R", "after EXEC all the options again, 16R <ACT> (FCOM p.1302 item 5)")
T.equal(line(5), "YANKE1               34L", "34L shows again")

T.done()
