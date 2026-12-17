-- Run from the repository root with LuaJIT: luajit tests/fms/pred_glue_test.lua
-- The FMC's trajectory predictions in the FMS module (6-1/6-2 step 8c;
-- notes/ATA-34-61-FMC.md §47) as XTLua runs it (tests/lib/xtlua.lua), on
-- the synthetic CIFP of ZZAA: the active route's legs ahead with their
-- distances and constraints, the E/D at the approach's runway (50 ft above
-- it: FCOM p.1258), the SID's constraints the climb's, the predictions'
-- T/D and destination on the CRZ page, UNABLE CRZ ALT for a cruise
-- altitude the short route cannot reach (FCOM p.1436), none without an
-- active route or with CRZ ALT above MAX (ATA34_2 p.611).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("pred_glue")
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
local function pad() return (line(14):gsub("%s+$", "")) end
local function clear() for _ = 1, 30 do rt:command(K .. "key/clear") end frames(0.1) end

-- no route: no predictions
key("func_key/index")
enter("100", "L5")
enter("350", "R1")
frames(11)
T.equal(fms.ns.B747_fms_preds(), nil, "no active route: no predictions")
T.equal(rt:get("laminar/B747/fms/profile/kind", 0), 0, "nor the ND's profile points")

-- the route: ZZAA to ZZAA, DIRECT ALPHA, DELTA; ZULU1 from 34L by ALPHA;
-- ALPHA1 by DELTA to the ILS 16R; ACTIVATE and EXEC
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
T.check(fms.ns.B747_fmc_route.active, "the route active")

-- the predictions' input and result
local s = fms.ns.B747_fms_pred_input(35000)
local legs = fms.ns.B747_fmc_route.rte.legs
T.equal(#s.legs, #legs, "every leg ahead (" .. #legs .. ")")
local rwy, sid, star = nil, 0, false
for i, l in ipairs(legs) do
    if l.fix and l.fix.kind == "RWY" and l.proc ~= "SID" then rwy = i end
    if l.proc == "SID" then sid = i end
end
T.equal(s.ed, rwy, "the E/D: the approach's runway leg (" .. tostring(rwy) .. ")")
T.near(s.legs[rwy].con.a, (legs[rwy].fix.elev or 0) + 50, 1e-6, "its altitude 50 ft above the threshold")
-- (2026-12-16) FCOM p.1253 (11.31.19): altitude constraints must be below
-- the cruise altitude to be valid: those at or above it none in the paths'
-- legs; a window with its upper bound alone at or above it its lower bound
-- (an AT OR ABOVE: estimate). Before, every constraint whatever the
-- cruise altitude
do
    local function find(proc, kind)
        for i, l in ipairs(s.legs) do
            if legs[i].proc == proc and l.con and l.con.kind == kind then return i end
        end
    end
    local clb, win, below = find("SID", "A"), find("STAR", "W"), find("STAR", "B")
    for i, l in ipairs(s.legs) do
        if legs[i].proc == "SID" and l.con and l.con.kind == "A" and l.con.a > s.legs[clb].con.a then clb = i end
    end
    local hi, wa, wb, ba = s.legs[clb].con.a, s.legs[win].con.a, s.legs[win].con.b, s.legs[below].con.a
    T.check(hi < wa and wb < hi and ba < wb, "the route's SID AT OR ABOVE " .. hi .. ", STAR window " .. wa .. "/" .. wb
        .. ", AT OR BELOW " .. ba)
    local s2 = fms.ns.B747_fms_pred_input(hi)
    T.equal(s2.legs[clb].con, nil, "cruise altitude at the SID's AT OR ABOVE " .. hi .. ": no constraint there")
    T.check(s2.legs[win].con and s2.legs[win].con.kind == "A" and s2.legs[win].con.a == wb,
        "the window's upper bound above it: an AT OR ABOVE at its lower bound " .. wb)
    T.check(s2.legs[below].con and s2.legs[below].con.kind == "B" and s2.legs[below].con.a == ba,
        "the AT OR BELOW " .. ba .. " under it kept")
    s2 = fms.ns.B747_fms_pred_input(wb)
    T.equal(s2.legs[win].con, nil, "cruise altitude at the window's lower bound: no constraint there")
    s2 = fms.ns.B747_fms_pred_input(ba)
    T.equal(s2.legs[below].con, nil, "cruise altitude at the AT OR BELOW " .. ba .. ": none there")
    T.check(s2.legs[rwy].con ~= nil and s2.ed == rwy, "the E/D kept")
end
-- (2026-11-08, step 9i's review, finding 3) the climb's legs: the SID's,
-- then in the climb the enroute legs (no procedure) on to the predictions'
-- T/C, here (no predictions yet) within half the route, never past the
-- arrival's first leg (B747_vnav_model.clb_last; before, the SID's only)
local half, acc, want = 0, 0, 0
for _, l in ipairs(s.legs) do half = half + l.dist end
half = half / 2
for i, l in ipairs(s.legs) do
    acc = acc + l.dist
    if l.proc == "SID" then want = i
    elseif l.proc == nil and acc <= half + 0.01 then want = i
    else break end
end
T.check(want >= sid, "the SID's legs among the climb's")
T.equal(s.clb_last, want, "the climb's legs: the SID's and the enroute legs within half the route (" .. want .. ")")
T.check(s.legs[want + 1] == nil or s.legs[want + 1].proc ~= "SID", "none of the SID's after them")
local fixed = true
for i, l in ipairs(legs) do
    local prev = legs[i - 1] and legs[i - 1].fix
    local same = prev and l.fix and prev.ident == l.fix.ident
    if l.fix and i > 1 and not same and not (s.legs[i].dist > 0) then fixed = false end
end
T.check(fixed, "each leg with a point: its distance from the one before")
local total = 0
for _, l in ipairs(s.legs) do total = total + l.dist end
T.check(total > 20 and total < 400, string.format("the route %.0f NM", total))
T.check(s.clb.cas > 0 and s.des.cas > 0 and s.crzspd.mach, "the speeds from the FMC's data")

-- UNABLE CRZ ALT: at 390 t the route cannot reach FL320 (MAX FL326)
-- before its descent
rt:set("sim/flightmodel/weight/m_total", 390000)
key("func_key/index")
enter("320", "R1")
T.equal(pad(), "UNABLE CRZ ALT", string.format("CRZ ALT FL320 at 390 t over %.0f NM: UNABLE CRZ ALT", total))
clear()
frames(11)
local r = fms.ns.B747_fms_preds()
T.check(r ~= nil, "the predictions")
T.check(r.tc == nil and r.td and r.ed and r.crz < 32000, string.format("no T/C: the climb meets the descent at %.0f ft, T/D at %.0f NM", r.crz, r.td or -1))
T.near(r.dest.t, r.pts[#r.pts].t, 1e-6, "the destination's time: the last leg's")
T.check(r.dest.fuel < 40000 and r.dest.fuel > 25000, string.format("its fuel %.0f kg (40 t now)", r.dest.fuel))
-- 250 t, STEP SIZE 0, FL100: no message, T/C and T/D, every leg at or
-- below FL100
rt:set("sim/flightmodel/weight/m_total", 250000)
enter("0", "R5")
-- (2026-12-16) the entry deletes the constraints FL100 does not take
-- (FMSPG p.131 (3.4-2)): the SID's 12000A, the STAR's block up to 15000
-- and its 10000B; the others kept (the legs ending at an altitude have
-- none). Put back before FL350 below: what follows was written with them
local proCons = {}
for _, l in ipairs(fms.ns.B747_fmc_route.rte.legs) do
    if l.alt then proCons[l] = {l.spd, l.alt, l.alt2, l.akind} end
end
enter("FL100", "R1")
T.equal(pad(), "", "FL100: no message")
do
    local gone, kept = {}, 0
    for _, l in ipairs(fms.ns.B747_fmc_route.rte.legs) do
        local c = proCons[l]
        if c and l.alt == nil then gone[#gone + 1] = math.max(c[2], c[3] or c[2]) .. (c[4] or "") end
        if c and l.alt ~= nil then kept = kept + 1 end
    end
    T.equal(table.concat(gone, " "), "12000A 15000AB 10000B", "FL100: the SID's 12000A, the STAR's block and 10000B deleted")
    T.equal(kept, 7, "the 7 others kept")
end
frames(11)
r = fms.ns.B747_fms_preds()
T.check(r.tc and r.td and r.tc < r.td, string.format("FL100: T/C %.0f NM before the T/D %.0f NM", r.tc or -1, r.td or -1))
for i, p in ipairs(r.pts) do
    T.check(p.h <= 10000 + 1, "leg " .. i .. " at or below FL100: " .. math.floor(p.h))
end
-- (step 9e4) the approach's glide path angles (the CIFP's -3.00 on the FAF
-- and the runway, their legs': FCOM p.1262): the FAF predicted on the
-- runway's 3-degree line
local faf = nil
for i, l in ipairs(legs) do if l.proc == "APPR" and l.faf then faf = i end end
local sFl = fms.ns.B747_fms_pred_input(10000)
local G3 = 1852 / 0.3048 * math.tan(math.rad(3))
T.check(faf and sFl.legs[faf].gp == 3 and sFl.legs[rwy].gp == 3, "the FAF's and the runway's legs: their glide path angle 3.00")
T.near(r.pts[faf].h, r.pts[rwy].h + sFl.legs[rwy].dist * G3, 2,
    string.format("the FAF on the runway's 3-degree line: %.0f ft, %.1f NM out", r.pts[faf].h, sFl.legs[rwy].dist))
-- the ND's profile points (step 8d3; FCOM p.1149): T/C, T/D and E/D where
-- they are on the legs' great circles; no S/C with STEP SIZE 0
local PR = "laminar/B747/fms/profile/"
local prof = {}
for k = 0, 7 do
    local kind = rt:get(PR .. "kind", k)
    if kind > 0 then prof[kind] = {lat = rt:get(PR .. "lat", k), lon = rt:get(PR .. "lon", k)} end
end
T.check(prof[1] and prof[3] and prof[4] and not prof[2], "FL100, STEP SIZE 0: T/C, T/D and E/D, no S/C")
local rwFix = legs[rwy].fix
T.check(math.abs(prof[4].lat - rwFix.lat) < 1e-4 and math.abs(prof[4].lon - rwFix.lon) < 1e-4, "the E/D at the runway's threshold")
-- (step LF2: a leg's distance with the turn into it, the ND's point that
-- far less along its great circle)
local function on_leg(p, x)
    local RM = fms.ns.B747_route_model
    local acc = 0
    for _, l in ipairs(fms.ns.B747_fms_pred_input(10000).legs) do
        if l.dist > 0 and x <= acc + l.dist then
            local turn = l.turn or 0
            local _, d0 = RM.course(l.p0.lat, l.p0.lon, p.lat, p.lon)
            local _, d1 = RM.course(p.lat, p.lon, l.p1.lat, l.p1.lon)
            return math.abs(d0 - math.max(0, x - acc - turn)) < 0.05 and math.abs(d0 + d1 - (l.dist - turn)) < 0.05
        end
        acc = acc + l.dist
    end
    return false
end
T.check(on_leg(prof[3], r.td), string.format("the T/D on its leg, %.1f NM along the route", r.td))
T.check(on_leg(prof[1], r.tc), string.format("the T/C on its leg, %.1f NM along the route", r.tc))

-- the predictions' winds (step 8e3; notes §53): a WIND page's entry at
-- FL100 straight down the longest leg, propagated everywhere; on the
-- ground (the climb) its share by the altitude from here (FMSPG p.233)
local Wm = fms.ns.B747_wind_model
local sIn = fms.ns.B747_fms_pred_input(10000)
local kLong, xMid, acc = 1, 0, 0
for k, l in ipairs(sIn.legs) do
    if l.dist > sIn.legs[kLong].dist then kLong = k end
end
for k, l in ipairs(sIn.legs) do
    if k == kLong then xMid = acc + l.dist / 2 end
    acc = acc + l.dist
end
local LL = sIn.legs[kLong]
local crsLong = fms.ns.B747_route_model.course(LL.p0.lat, LL.p0.lon, LL.p1.lat, LL.p1.lon)
local r0 = fms.ns.B747_fms_preds()
local st = fms.ns.B747_fmc_route
Wm.add_alt(st.rte, 10000)
Wm.set_wind(st.rte, kLong, 10000, math.floor(crsLong + 0.5) % 360, 100)
fms.ns.B747_fms_preds_now()
frames(1)
local s2 = fms.ns.B747_fms_pred_input(10000)
local share = Wm.mix((10000 - 100) / Wm.MIX_FT_PER_NM)
T.near(s2.field.wind(xMid, 10000, "crz"), 100 * (1 - share), 1.5,
    string.format("the longest leg's middle at FL100: a %.0f kt headwind (the forecast's 100, %.0f %% measured calm)", 100 * (1 - share), share * 100))
local r1 = fms.ns.B747_fms_preds()
T.check(r1 ~= r0 and math.abs(r1.dest.t - r0.dest.t) > 30, string.format("the predictions with the wind: the destination %.1f min apart", (r1.dest.t - r0.dest.t) / 60))
Wm.delete_alt(st.rte, 10000)
fms.ns.B747_fms_preds_now()
frames(1)

-- (2026-12-18, §212) the measured wind the IRUs' (ATA34_2 p.280, p.504):
-- X-Plane's wind at the airplane (the air's motion in OpenGL coordinates,
-- m/s), not X-Plane's indicated wind (s526: up to 15 kt from a turn's
-- inside without any); at the airplane's altitude all measured (FMSPG
-- p.233)
rt:set("sim/weather/aircraft/wind_now_x_msc", 20 / 1.94384)      -- 20 kt from 270
rt:set("sim/weather/aircraft/wind_now_z_msc", 0)
rt:set("sim/cockpit2/gauges/indicators/wind_heading_deg_mag", 90)
rt:set("sim/cockpit2/gauges/indicators/wind_speed_kts", 40)
T.near(fms.ns.B747_fms_wind_true(), 270, 1e-6, "(§212) the measured wind from 270 (X-Plane's at the airplane)")
T.near(fms.ns.B747_fms_wind_kt(), 20, 1e-6, "at 20 kt (the indicated 40 from 090 not read)")
local s3 = fms.ns.B747_fms_pred_input(10000)
local wu, wv = s3.field.vec(0, rt:get("sim/cockpit2/gauges/indicators/altitude_ft_pilot"), "clb")
T.check(math.abs(wu - 20) < 1e-6 and math.abs(wv) < 1e-6,
    string.format("the predictions' winds at the airplane the IRUs': the air 20 kt east (%.2f, %.2f)", wu, wv))
-- (2026-12-18) the ND's wind line (the FMC's) with a TAS over 100 kt and a
-- wind over 5 kt (ATA34_2 p.504); before, from 100 kt IAS at any wind (the
-- stock's). The TAS the FMS's from the Mach and the total air temperature
do
    local keep = {}
    for _, n in ipairs({"laminar/B747/efis/hdg_ref/true", "sim/cockpit2/gauges/indicators/mach_pilot",
            "sim/cockpit2/temperature/outside_air_LE_temp_degc", "laminar/B747/gauges/indicators/airspeed_kts_pilot"}) do
        keep[n] = rt:get(n)
    end
    local function line(mach, ias, kt)
        rt:set("sim/cockpit2/gauges/indicators/mach_pilot", mach)
        rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", ias)
        rt:set("sim/weather/aircraft/wind_now_x_msc", kt / 1.94384)
        fms.ns.nd_speed_wind_display()
        return rt:get("laminar/B747/nd/wind_line")
    end
    rt:set("laminar/B747/efis/hdg_ref/true", 1)                    -- TRU: the line true
    rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 0)
    T.equal(line(0.5, 250, 20), "270`/20", "the ND's wind line at M.50 (a TAS of about 320 kt) and 20 kt from 270")
    T.equal(line(0.5, 250, 5), "", "a wind of 5 kt: no wind data (over 5 only)")
    T.equal(line(0.5, 250, 6), "270`/6", "6 kt: the line")
    T.equal(line(0.15, 102, 20), "", "a TAS of 96 kt: none, the IAS over 100 kt (a cold day) not read")
    T.equal(line(0.1634, 95, 20), "270`/20", "a TAS of 105 kt with the IAS under 100 kt (a high airport): the line")
    for n, v in pairs(keep) do rt:set(n, v) end
end
rt:set("sim/weather/aircraft/wind_now_x_msc", 0)
rt:set("sim/cockpit2/gauges/indicators/wind_speed_kts", 0)


-- PROGRESS page 1 from the predictions (step 8d; FCOM p.1371-1373): TO
-- the first leg with a point, NEXT the one after, DEST; TO T/C on the
-- ground (the climb)
key("func_key/prog")
local legsR = fms.ns.B747_fmc_route.rte.legs
local to, nxt
for i, l in ipairs(legsR) do
    if l.fix and r.pts[i] then
        if not to then to = i elseif not nxt then nxt = i break end
    end
end
local function eta4(t) local _, h, m = fms.ns.get_ETA_for_Distance(0, t) return string.format("%02d%02d", h, m) end
local function row_ok(n, name, p)
    local tail = string.format("%4d %s  %5.1f", math.floor(p.x + 0.5), eta4(p.t), p.fuel / 1000)
    return line(n):find("^" .. name) and line(n):sub(-#tail) == tail
end
T.check(row_ok(5, legsR[to].fix.ident, r.pts[to]), "TO " .. legsR[to].fix.ident .. ": its distance, ETA and fuel predicted: " .. line(5))
T.check(row_ok(7, legsR[nxt].fix.ident, r.pts[nxt]), "NEXT " .. legsR[nxt].fix.ident .. ": " .. line(7))
T.check(row_ok(9, "ZZAA", r.dest), "DEST ZZAA: " .. line(9))
-- (2026-12-01, MOD audit group 6) the time in 13-16, z at 17, the slash at
-- 18, the distance right-aligned in 19-22, NM small at 23-24 (FCOM p.1371's
-- ".780        1402z/  82NM"); before, right-aligned to 24, NM large
local tcText = string.format("%sz/%4d  ", eta4(r.tc_t), math.floor(r.tc + 0.5))
T.check(small(10):find("TO T/C$") and line(11):sub(-#tcText) == tcText and small(11) == string.rep(" ", 22) .. "NM",
    "TO T/C: its ETA and distance: " .. small(10) .. "|" .. line(11))
T.check(small(10):find("^ ECON SPD"), "the speed's mode: ECON SPD: " .. small(10))

-- LEGS: the predicted speed and altitude in small font (step 8d; FCOM
-- p.1332): before an altitude constraint's slash the speed alone, without a
-- constraint speed/altitude, none under a speed and altitude constraint
key("func_key/legs")
local function spd_of(p) return p.machMode and string.format(".%03d", math.floor(p.mach * 1000 + 0.5)) or string.format("%3d", math.floor(p.cas + 0.5)) end
local function alt_of(p) return p.h > 18000 and string.format("FL%03d", math.floor(p.h / 100 + 0.5)) or string.format("%5d", math.floor(p.h / 10 + 0.5) * 10) end
local cons1 = fms.ns.B747_route_model.constraint_text(legsR[1], 18000)
-- (2026-12-01, MOD audit group 6) the LEGS field's columns: the speed
-- in 15-17 (a Mach in 14-17), the slash at 18, the altitude in 19-23
-- (FCOM p.1330's "BANDR         346/17000 ", "VAMPS 328/ 8000A" with 328
-- small); before, right-aligned to 24
local function fld(spd, alt) return string.rep(" ", 13) .. string.format("%4s/%5s ", spd, alt) end
T.equal(small(3), string.rep(" ", 13) .. string.format("%4s", spd_of(r.pts[1])) .. string.rep(" ", 7),
    "(600) with " .. cons1 .. ": its predicted speed before the slash, in 14-17: " .. small(3) .. "|" .. line(3))
T.equal(small(5), fld(spd_of(r.pts[2]), alt_of(r.pts[2])),
    "(INTC) without a constraint: speed/altitude in the field's columns: " .. small(5))
T.equal((small(7):gsub("%s+$", "")), "", "ZZV with 230/3000A: none: " .. line(7))
-- (2026-11-19, notes/ATA-34-61-FMC.md §170 2) a speed constraint alone
-- ("210/", as a procedure's): large before the altitude's five places, the
-- predicted altitude there in small font (FCOM p.1330's figure and p.1332:
-- constraints large, predictions small). Before, "210/" at the end and no
-- prediction (§48)
legsR[2].spd = 210
fms.ns.B747_fms_preds_now()
frames(1)
local rS = fms.ns.B747_fms_preds()
T.equal(line(5):sub(-11), " 210/      ", "(INTC) with 210 alone: 210/ in 15-18, before the altitude's places: " .. line(5))
T.equal(small(5), string.rep(" ", 18) .. alt_of(rS.pts[2]) .. " ",
    "(INTC) with 210 alone: its predicted altitude after the slash in 19-23, small: " .. small(5))
T.equal(#alt_of(rS.pts[2]), 5, "the predicted altitude's five places")
legsR[2].spd = nil
fms.ns.B747_fms_preds_now()
frames(1)
T.equal(small(5), fld(spd_of(r.pts[2]), alt_of(r.pts[2])),
    "(INTC) without it again: speed/altitude: " .. small(5))
key("func_key/next_pg")
key("func_key/next_pg")
T.check(line(5):find("^RW16R") and small(5):find("240"), "the runway (the E/D): its speed: " .. small(5))
T.equal((small(7):gsub("%s+$", "")), "", "the missed approach after the E/D: none: " .. line(7))
-- (step 9e4) the glide path angles on the legs into the FAF and the
-- runway (the CIFP's -3.00 there): GP 3.00 at the right of the title line
-- (FCOM p.1405)
T.check(line(3):find("^ZA001") and small(2):find(" GP  3%.00`$"), "the FAF's leg: GP  3.00`: " .. small(2))
T.check(small(4):find("NM GP  3%.00`$"), "the runway's leg: GP  3.00`: " .. small(4))
key("func_key/legs")

-- RTE DATA (step 8d2; FCOM p.1360-1363): from the active LEGS page's 6R;
-- each waypoint's ETA and fuel in small font (FCOM p.1362), ">" for its
-- winds; LEGS> back on the 109, <LEGS on the 570 (the GE airplane)
key("func_key/legs")
T.check(line(13):find("RTE DATA>$"), "the active LEGS page: RTE DATA> at 6R: " .. line(13))
key("ls_key/R6")
T.check(line(1):find("ACT RTE 1 DATA"), "RTE DATA: " .. line(1))
T.equal(small(2), " ETA    WPT   FUEL  WIND", "its titles")
local function fuel_of(p) return string.format("%5.1f", p.fuel / 1000) end
T.check(line(3):find("^      %(600%) +>$"), "(600): its name at the 7th place, > at the 24th: " .. line(3))
T.equal(small(3), eta4(r.pts[1].t) .. "z         " .. fuel_of(r.pts[1]) .. "     ",
    "its ETA at the 1st to 5th places and fuel at the 15th to 19th, small")
T.check(line(7):find("^      ZZV") and small(7):sub(15, 19) == fuel_of(r.pts[3]), "ZZV: its fuel: " .. small(7))
T.equal(line(12), "--------------          ", "the 109's line above 6")
key("func_key/next_pg")
T.equal(small(9), "-- ROUTE DISCONTINUITY -", "the discontinuity (leg 9) on page 2's fourth row")
T.check(line(3):find("^      DELTA"), "page 2 from leg 6, DELTA: " .. line(3))
rt:set("laminar/B747/engines/type", 1)
frames(0.3)
T.check(line(13):find("^<LEGS +SEND>$"), "the 570: <LEGS at 6L, REQUEST SEND> at 6R (step 12h2: FCOM p.1363; before, no SEND): " .. line(13))
key("ls_key/R6")
T.check(line(1):find("ACT RTE 1 DATA"), "the 570: 6R nothing: " .. line(1))
key("ls_key/L6")
T.check(line(1):find("ACT RTE 1 LEGS"), "the 570: <LEGS: the LEGS page: " .. line(1))
rt:set("laminar/B747/engines/type", 0)
key("ls_key/R6")
key("ls_key/R6")
T.check(line(1):find("ACT RTE 1 LEGS"), "the 109: LEGS>: the LEGS page: " .. line(1))

-- the CRZ page: the destination's ETA and fuel the predictions'
key("func_key/des")
key("func_key/next_pg")
local _, eh, em = fms.ns.get_ETA_for_Distance(0, r.dest.t)
T.check(line(7):find(string.format("%02d%02dz/%.1f$", eh, em, r.dest.fuel / 1000)), "the destination's ETA and fuel: " .. line(7))
T.check(small(6):find("ZZAA ETA/FUEL"), "the destination's identifier: " .. small(6))

-- CRZ ALT above MAX: the fuel predictions not shown (ATA34_2 p.611), the
-- rest made (2026-11-05 review 4: before, none at all: no path, no T/D, no
-- VNAV descent at CRZ ALT = MAX)
rt:set("sim/flightmodel/weight/m_total", 390000)
key("func_key/index")
enter("FL410", "R1")
T.check(pad():find("^MAX ALT FL"), "FL410 at 390 t: MAX ALT: " .. pad())
clear()
frames(11)
local rMax = fms.ns.B747_fms_preds()
T.check(rMax ~= nil and rMax.no_fuel == true, "above MAX: the predictions, their fuel not shown (before: none)")
key("func_key/des")
key("func_key/next_pg")
T.check(line(7):find("%d%d%d%dz/$"), "the CRZ page's ETA/FUEL: the ETA alone: " .. line(7))

-- the FMC's VNAV (step 9b; notes §56) on the ground: the climb, VNAV SPD
-- with THR REF, the FMC altitude CRZ ALT (the SID's constraints at or
-- above only), the climb's 250 kt below 10,000 ft; valid once the gross
-- weight is in (PERF INIT's ZFW: FCOM p.645)
local VN = "laminar/B747/fms/vnav/"
T.equal(rt:get(VN .. "valid"), 0, "no ZFW on PERF INIT: VNAV not valid (PERF/VNAV UNAVAILABLE)")
T.equal(rt:get(VN .. "perf"), 0, "(step 9c) no gross weight: the VNAV switch's data not in")
key("func_key/index")
enter("210", "L3")
frames(0.5)
T.equal(rt:get(VN .. "valid"), 1, "ZFW 210: valid")
T.equal(rt:get(VN .. "phase"), 1, "on the ground: the climb")
T.equal(rt:get(VN .. "mode"), 1, "VNAV SPD")
T.equal(rt:get(VN .. "at"), 5, "THR REF")
T.equal(rt:get(VN .. "alt"), 41000, "the FMC altitude: CRZ ALT FL410")
-- (FMC-08) the SID's 230 kt at ZZV ahead (ZULU1 from 34L's CF), not under
-- VREF 30 + 100 (FCOM p.1326; VREF 30 the speed tape's in X-Plane): 120,
-- the constraint's 230 (FCOM p.1329: the slower); 140, 240; 150, the
-- transition's 250 (SPD TRANS the greater of VREF + 100 and 250: p.1255)
local VF30 = "laminar/B747/airspeed/Vf30"
rt:set(VF30, 120)
frames(0.5)
T.near(rt:get(VN .. "cas"), 230, 0.5, "(FMC-08) VREF 30 120: the SID's 230 kt at ZZV")
rt:set(VF30, 140)
frames(0.5)
T.near(rt:get(VN .. "cas"), 240, 0.5, "VREF 30 140: not under VREF + 100, 240")
rt:set(VF30, 150)
frames(0.5)
T.near(rt:get(VN .. "cas"), 250, 0.5, "VREF 30 150: 250 kt below SPD TRANS's 10,000 ft")
T.equal(rt:get(VN .. "perf"), 1, "(step 9c) the VNAV switch's data in: GW, COST INDEX 100, CRZ ALT (FCOM p.1433)")
-- (step 9c) the takeoff's target (FCOM p.1255): V2 160 entered on TAKEOFF
-- REF, on the ground stopped: V2 + 10
key("ls_key/L6")
key("ls_key/L5")
T.check(line(1):find("TAKEOFF REF"), "TAKEOFF REF: " .. line(1))
enter("160", "R3")
frames(0.5)
T.equal(rt:get("laminar/B747/airspeed/V2"), 160, "V2 160")
T.near(rt:get(VN .. "cas"), 170, 0.5, "the takeoff's target: V2 + 10 (not the climb's 250 kt)")
-- (step 9c) the distance to go to the E/D goes on from the active leg's
-- point when LNAV sequences between the predictions (before, from the
-- point passed: s140 went 700 ft off the path after ATMUG). CRZ ALT FL350
-- again for the predictions (none above MAX), the procedures' constraints
-- the FL100 entry deleted put back as the navigation data has them
for _, l in ipairs(fms.ns.B747_fmc_route.rte.legs) do
    local c = proCons[l]
    if c and l.alt == nil then l.spd, l.alt, l.alt2, l.akind = c[1], c[2], c[3], c[4] end
end
fms.ns.B747_fmc_route_changed()
key("func_key/index")
enter("350", "R1")
frames(11)
T.check(fms.ns.B747_fms_preds() ~= nil, "FL350: the predictions")
local st, RM = fms.ns.B747_fmc_route, fms.ns.B747_route_model
-- (2026-12-16) an AT OR BELOW at the cruise altitude at the STAR's first
-- point (DELTA), before the idle path's T/D (one a cruise altitude entry
-- leaves: a procedure's inserted after it, or under a CRZ ALT the MCP
-- altitude changed; an entry deletes it, FMSPG p.131): not valid (FCOM
-- p.1253 (11.31.19)), the T/D where it was. Before, it anchored the
-- descent's path at DELTA, its T/D there (offline: 142.4 NM to 129.0 NM)
do
    local p0 = fms.ns.B747_fms_preds()
    local k
    for i, l in ipairs(st.rte.legs) do
        if l.proc == "STAR" and l.fix then k = i break end
    end
    local l = st.rte.legs[k]
    T.check(p0.td ~= nil and p0.pts[k].x < p0.td - 5,
        string.format("%s at %.1f NM before the T/D at %.1f NM", l.fix.ident, p0.pts[k].x, p0.td or -1))
    local alt0, kind0 = l.alt, l.akind
    l.alt, l.akind = 35000, "B"
    st.edits = st.edits + 1
    frames(11)
    local p1 = fms.ns.B747_fms_preds()
    T.near(p1.td, p0.td, 0.1, l.fix.ident .. " AT OR BELOW FL350 (the cruise altitude): the T/D where it was")
    l.alt, l.akind = alt0, kind0
    st.edits = st.edits + 1
    frames(11)
    T.near(fms.ns.B747_fms_preds().td, p0.td, 0.1, "the constraint taken away: the same")
end
local d0 = fms.ns.B747_fms_vnav_dist()
T.check(d0 ~= nil, "a distance to go to the E/D: " .. tostring(d0))
local n1, f1, f2, n2 = nil, nil, nil, nil
for i, l in ipairs(st.rte.legs) do
    if l.fix then
        if not f1 then n1, f1 = i, l.fix elseif not f2 then n2, f2 = i, l.fix end
    end
end
-- the leg into the next point as the predictions have it: its great
-- circle and the turn at the point before (step 6d3: the SID's turn after
-- (600) moves (INTC), the CF to ZZV longer, ZZV's fly-by turn there)
local d12x = fms.ns.B747_fms_pred_input(35000).legs[n2].dist
local lat, lon = rt:get("sim/flightmodel/position/latitude"), rt:get("sim/flightmodel/position/longitude")
local _, a1 = RM.course(lat, lon, f1.lat, f1.lon)
local _, a2 = RM.course(lat, lon, f2.lat, f2.lon)
local _, d12 = RM.course(f1.lat, f1.lon, f2.lat, f2.lon)
-- sequenced with the airplane halfway on to the next point (the one passed
-- behind it): the distance from the next point, not from the one passed
RM.sequence(st, n1)
local mlat, mlon = (f1.lat + f2.lat) / 2, (f1.lon + f2.lon) / 2
rt:set("sim/flightmodel/position/latitude", mlat)
rt:set("sim/flightmodel/position/longitude", mlon)
frames(0.1)
local _, m1 = RM.course(mlat, mlon, f1.lat, f1.lon)
local _, m2 = RM.course(mlat, mlon, f2.lat, f2.lon)
local rem2 = d0 - a1 - d12x
T.near(fms.ns.B747_fms_vnav_dist(), m2 + rem2, 0.01,
    string.format("%s sequenced: on from %s (%.1f NM; from %s %.1f)", f1.ident, f2.ident, fms.ns.B747_fms_vnav_dist(),
        f1.ident, m1 + d12 + rem2))
rt:set("sim/flightmodel/position/latitude", lat)
rt:set("sim/flightmodel/position/longitude", lon)

-- (step 9d1) the MCP altitude selector's push (FCOM p.649): in the climb
-- (on the ground) the next climb constraint between the airplane and the
-- MCP altitude goes from the active route itself (no modification), one a
-- push; none left, CRZ ALT the MCP altitude above it
frames(11)
local PUSHES = "laminar/B747/autopilot/alt_sel_pushes"
local MCPA = "laminar/B747/autopilot/heading/altitude_dial_ft"
local CRZA = "laminar/B747/autopilot/dist/cruise_alt"
local function cons()
    local n = 0
    for _, l in ipairs(st.rte.legs) do if l.alt then n = n + 1 end end
    return n
end
local function push() rt:set(PUSHES, rt:get(PUSHES) + 1) frames(0.2) end
rt:set(MCPA, 37000)
frames(0.2)
local n0 = cons()
T.check(n0 > 0, "constraints on the route: " .. n0)
push()
T.equal(cons(), n0 - 1, "a push: one constraint less")
T.check(st.mod == nil, "no modification to execute")
T.equal(rt:get(CRZA), 35000, "CRZ ALT kept while a constraint goes")
local n = 1
while rt:get(CRZA) == 35000 and n < 12 do push() n = n + 1 end
T.equal(rt:get(CRZA), 37000, string.format("none left in the climb: CRZ ALT the MCP's 37,000 ft (%d pushes)", n))
T.check(cons() > 0, "the descent's constraints kept: " .. cons())


-- (step 9d2a) in the air at CRZ ALT FL370: the cruise. The selector's push
-- with the MCP below CRZ ALT (FCOM p.649): more than 50 NM before the T/D
-- and above the descent's highest constraint, a cruise descent (CRZ ALT
-- the MCP's: p.1261) with a SPD RESTR above the MCP deleted (p.1257);
-- within 50 NM, the early descent (the descent phase, VNAV SPD with THR,
-- CRZ ALT kept: p.1260); more than 50 NM with the MCP under the highest
-- descent constraint, the early descent too (p.1389). The T/D's distance
-- here given (the short route has no cruise at FL370)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 37000)
rt:set(MCPA, 37000)
frames(11)
T.equal(rt:get(VN .. "phase"), 2, "in the air at CRZ ALT FL370: the cruise")
local top = fms.ns.B747_fms_des_top()
T.check(top and top < 29000, "the descent's highest constraint: " .. tostring(top))
local realTd = fms.ns.B747_fms_vnav_td
fms.ns.B747_fms_vnav_td = function() return 80 end
local function data(id) return (fms.ns.fmsModules.data[id]:gsub("%s+$", "")) end
-- (the VNAV key in flight: the active page, here the CRZ page: ATA34_2
-- p.552; before, the CLB page always)
key("func_key/des")
key("func_key/next_pg")
enter("240/33000", "L4")
T.equal(data("desrestalt"), "33000", "SPD RESTR 240/33000 on the DES page")
rt:set(MCPA, 31000)
frames(0.2)
push()
T.equal(rt:get(CRZA), 31000, "80 NM before the T/D, MCP FL310: CRZ ALT FL310 (the cruise descent)")
T.equal(rt:get(VN .. "phase"), 2, "the cruise phase")
T.check(rt:get(VN .. "mode") == 2 and rt:get(VN .. "at") == 3,
    "VNAV PTH with SPD (step 9h4c: FCOM p.1268-1269, the A/T keeping the cruise speed; before, VNAV SPD with THR)")
T.near(rt:get(VN .. "vs"), -1250, 1e-6, "1,250 fpm down")
T.check(data("desrestalt") == "-----" and data("desrestspd") == "---", "the SPD RESTR above it deleted")
T.equal(data("desspdtransalt"), "10000", "SPD TRANS's 10,000 ft below it kept")
T.check(line(1):find("ACT ECON DES") == nil, "the DES page not active: " .. line(1))
key("func_key/prev_pg")
T.check(line(1):find("ACT ECON CRZ DES"), "the CRZ page: ACT ECON CRZ DES (FCOM p.1347): " .. line(1))
local n0 = cons()
fms.ns.B747_fms_vnav_td = function() return 30 end
rt:set(MCPA, 29000)
frames(0.2)
push()
T.equal(rt:get(VN .. "phase"), 3, "30 NM before the T/D, MCP FL290: the early descent (the descent phase)")
T.check(rt:get(VN .. "mode") == 1 and rt:get(VN .. "at") == 4, "VNAV SPD with THR")
T.equal(rt:get(CRZA), 31000, "CRZ ALT kept")
T.equal(cons(), n0, "the descent's constraints kept (those after the T/D)")
-- (2026-11-11 review) past the T/D still level at CRZ ALT in the AFDS's VNAV
-- ALT (FMA 5: the T/D's hold, the MCP since set below, the phase DES): the
-- push that ends it is a cruise push (FCOM p.649: it begins the descent),
-- the descent's constraints kept. Before, it deleted the next one
do
    local PITCH = "laminar/B747/autopilot/FMA/active_pitch_mode"
    local altWas, pitchWas, tdWas = rt:get("sim/cockpit2/gauges/indicators/altitude_ft_pilot"), rt:get(PITCH), fms.ns.B747_fms_vnav_td
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 31000)
    fms.ns.B747_fms_vnav_td = function() return -3 end
    rt:set(PITCH, 5)
    rt:set(MCPA, 2000)
    frames(0.2)
    T.equal(rt:get(VN .. "phase"), 3, "past the T/D, the MCP below: the descent phase")
    local nHold = cons()
    push()
    T.equal(cons(), nHold, "level at CRZ ALT in VNAV ALT past the T/D, the push: the descent's constraints kept")
    rt:set(PITCH, pitchWas)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", altWas)
    fms.ns.B747_fms_vnav_td = tdWas
    rt:set(MCPA, 29000)
    frames(0.2)
end
-- (step 12b) the CDU on the CRZ page went to the DES page by itself
-- (FCOM p.1345)
T.check(line(1):find("ACT ECON DES"), "the DES page active: " .. line(1))
-- the cruise again (on the ground and up): more than 50 NM, the MCP under
-- the highest descent constraint: the early descent
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
frames(0.2)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 31000)
rt:set(MCPA, 31000)
frames(0.5)
T.equal(rt:get(VN .. "phase"), 2, "at FL310 in the air: the cruise")
fms.ns.B747_fms_vnav_td = function() return 120 end
rt:set(MCPA, math.floor((top - 1000) / 100) * 100)
frames(0.2)
push()
T.equal(rt:get(VN .. "phase"), 3, "120 NM before the T/D, the MCP under the highest constraint: the early descent")
-- (2026-11-05 review 4) in a cruise climb (the climb's phase, the CRZ
-- page's CRZ CLB: FCOM p.1347) the push with the MCP below CRZ ALT is the
-- cruise's: here a cruise descent to the MCP altitude (before, nothing:
-- the climb went on to the old CRZ ALT)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
frames(0.2)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 31000)
rt:set(MCPA, 31000)
frames(0.5)
rt:set(MCPA, 37000)
frames(0.2)
push()
T.equal(rt:get(CRZA), 37000, "MCP FL370 pushed at FL310: CRZ ALT FL370")
local _, chg = fms.ns.B747_fms_vnav_page()
T.check(rt:get(VN .. "phase") == 1 and chg == "CLB", "the cruise climb (CRZ CLB): " .. tostring(chg))
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 33000)
frames(0.5)
rt:set(MCPA, 32000)
frames(0.2)
push()
T.equal(rt:get(CRZA), 32000, "at FL330 in it, MCP FL320 pushed: CRZ ALT FL320 (before: FL370 kept)")
_, chg = fms.ns.B747_fms_vnav_page()
T.check(rt:get(VN .. "phase") == 2 and chg == "DES", "the cruise descent (CRZ DES; before, the climb on): " .. tostring(chg))
-- CRZ ALT FL310 again for what follows (the push's cruise descent), ECON's
-- speeds from it (update_econ: within 5 s)
rt:set(MCPA, 31000)
frames(0.2)
push()
T.equal(rt:get(CRZA), 31000, "MCP FL310 pushed: CRZ ALT FL310")
frames(6)
fms.ns.B747_fms_vnav_td = realTd
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
frames(0.2)

-- (step 9d2b) the VNAV pages' 6R (FCOM p.1329, p.1393; FMSPG p.116,
-- p.3.5-4 to 3.5-6). CLB DIR: in the climb at 5,000 ft with a SID
-- constraint ahead and the MCP at 10,000 ft: CLB DIR> on the active CLB
-- page. AT 12,000 (above the MCP altitude) and AT 10,000 (at it: FMSPG
-- p.116) stay on its modification; AT OR BELOW 8,000 (between the
-- airplane and the MCP altitude) goes. The push makes a modification
-- (EXEC lit, MOD ... CLB, ERASE at 6L), ERASE drops it, EXEC makes it
-- the active route's
local EXEC_L = "laminar/B747/fms/exec_light_pilot"
local sid = nil
for i, l in ipairs(st.rte.legs) do
    if not sid and l.proc == "SID" and l.fix and not l.altterm then sid = i end
end
T.check(sid ~= nil, "a SID leg with a point: " .. tostring(sid))
local c1 = st.rte.legs[sid]
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 5000)
rt:set(MCPA, 10000)
local function clb_dir(a, akind)
    c1.alt, c1.alt2, c1.akind = a, nil, akind
    fms.ns.B747_fmc_route_changed()
    frames(11)
    key("func_key/des")
    key("ls_key/R6")
end
clb_dir(12000, "")
T.equal(rt:get(VN .. "phase"), 1, "in the air at 5,000 ft: the climb")
T.check(st.mod ~= nil and st.mod.legs[sid].alt == 12000, "AT 12,000 above the MCP altitude: kept")
key("ls_key/L6")
clb_dir(10000, "")
T.check(st.mod ~= nil and st.mod.legs[sid].alt == 10000, "AT 10,000 at the MCP altitude: kept (FMSPG p.116)")
key("ls_key/L6")
clb_dir(8000, "B")
T.check(st.mod ~= nil and rt:get(EXEC_L) == 1, "CLB DIR: a modification, EXEC lit")
T.check(line(1):find("MOD .* CLB"), "MOD ... CLB: " .. line(1))
T.check(line(13):find("^<ERASE"), "ERASE at 6L: " .. line(13))
T.check(st.mod.legs[sid].alt == nil, "AT OR BELOW 8,000 between the airplane and the MCP altitude: deleted on it")
T.equal(c1.alt, 8000, "the active route's 8,000 still")
key("ls_key/L6")
T.check(st.mod == nil and rt:get(EXEC_L) == 0 and line(1):find("ACT .* CLB"), "ERASE: no modification, ACT ... CLB: " .. line(1))
T.check(line(13):find("CLB DIR>$"), "CLB DIR> at 6R: " .. line(13))
key("ls_key/R6")
key("key/execute")
-- (EXEC makes the modification the active route: its legs, not c1)
T.check(st.mod == nil and st.rte.legs[sid].alt == nil, "again with EXEC: the active route's 8,000 deleted")
T.check(line(1):find("ACT .* CLB") and not line(13):find("CLB DIR>"), "ACT ... CLB, no CLB DIR> (no constraint left): " .. line(1) .. "|" .. line(13))
-- DES NOW: in the cruise at FL310 with the T/D ahead (here given: 80 NM)
-- DES NOW> on the DES page; the push: MOD ... DES, EXEC lit; EXEC: the
-- early descent (the descent phase, VNAV SPD with THR)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
frames(0.2)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 31000)
rt:set(MCPA, 10000)
frames(0.5)
T.equal(rt:get(VN .. "phase"), 2, "at FL310: the cruise")
fms.ns.B747_fms_vnav_td = function() return 80 end
-- (the VNAV key in flight: the active page, here the CRZ page: ATA34_2
-- p.552; before, the CLB page always)
key("func_key/des")
key("func_key/next_pg")
T.check(line(13):find("DES NOW>$") and not line(1):find("ACT"), "the DES page: DES NOW> at 6R, not active: " .. line(13) .. "|" .. line(1))
key("ls_key/R6")
T.check(st.mod ~= nil and rt:get(EXEC_L) == 1 and line(1):find("MOD .* DES"), "DES NOW: MOD ... DES, EXEC lit: " .. line(1))
T.equal(rt:get(VN .. "phase"), 2, "not yet executed: the cruise")
key("key/execute")
T.equal(rt:get(VN .. "phase"), 3, "EXEC: the descent phase (the early descent)")
T.check(rt:get(VN .. "mode") == 1 and rt:get(VN .. "at") == 4, "VNAV SPD with THR")
T.check(st.mod == nil and line(1):find("ACT .* DES"), "ACT ... DES: " .. line(1))
-- DES DIR: in the descent with constraints between the airplane and the
-- E/D: DES DIR> (FMSPG p.3.5-4); the push and EXEC: those between the
-- airplane and the MCP altitude deleted (FCOM p.1393), those below kept
local top2 = fms.ns.B747_fms_des_top()
T.check(top2 ~= nil, "a descent constraint: " .. tostring(top2))
T.check(line(13):find("DES DIR>$"), "DES DIR> at 6R in the descent: " .. line(13))
local function above(h)
    local n = 0
    for _, l in ipairs(st.rte.legs) do
        if l.alt and l.proc ~= "SID" and math.max(l.alt, l.alt2 or l.alt) > h then n = n + 1 end
    end
    return n
end
rt:set(MCPA, math.floor((top2 - 1000) / 100) * 100)
frames(0.2)
local below0 = above(0) - above(rt:get(MCPA))
T.check(above(rt:get(MCPA)) > 0, "constraints above the MCP altitude: " .. above(rt:get(MCPA)))
key("ls_key/R6")
T.check(st.mod ~= nil and line(1):find("MOD .* DES"), "DES DIR: MOD ... DES: " .. line(1))
key("key/execute")
T.check(above(rt:get(MCPA)) == 0, "EXEC: none above the MCP altitude left")
T.equal(above(0), below0, "those below it kept: " .. below0)
-- (step 9d3) speed intervention (FCOM p.643; ATA34_2 p.623): the AP's
-- laminar/B747/autopilot/spd_intervention with the MCP's speed (a Mach as
-- Mach x 100 on the dial): the FMC's target the MCP's; the active page's
-- title MCP SPD (ATA34_2 p.563) and PROGRESS's 5L (p.568); shut, the FMC's
-- own again
local SPDINT, DIAL, ISMACH = "laminar/B747/autopilot/spd_intervention", "laminar/B747/autopilot/ias_dial_value",
    "sim/cockpit2/autopilot/airspeed_is_mach"
local cas0 = rt:get(VN .. "cas")
rt:set(DIAL, 270)
rt:set(ISMACH, 0)
rt:set(SPDINT, 1)
frames(0.5)
T.near(rt:get(VN .. "cas"), 270, 1e-6, "speed intervention: the FMC's target the MCP's 270 kt")
T.check(line(1):find("ACT MCP SPD DES"), "the DES page: ACT MCP SPD DES (ATA34_2 p.563): " .. line(1))
key("func_key/prog")
frames(1.2)
T.check(small(10):find("^ MCP SPD"), "PROGRESS 5L: MCP SPD (ATA34_2 p.568): " .. small(10))
rt:set(DIAL, 80.5)
rt:set(ISMACH, 1)
frames(0.5)
T.check(rt:get(VN .. "mach_mode") == 1 and math.abs(rt:get(VN .. "mach") - 0.805) < 1e-6, "the MCP in Mach: M.805")
rt:set(SPDINT, 0)
rt:set(ISMACH, 0)
frames(1.2)
-- (ECON DES's, as made now: its 5 s update may come in between)
T.near(rt:get(VN .. "cas"), tonumber(data("desspd")), 0.5, "shut: the FMC's own target again (ECON DES's)")
T.check(math.abs(cas0 - 270) > 5, "(the target before it not the MCP's)")
T.check(small(10):find("^ ECON SPD"), "PROGRESS 5L: ECON SPD again: " .. small(10))
-- (the VNAV key in flight: the active DES page: ATA34_2 p.552)
key("func_key/des")
T.check(line(1):find("ACT ECON DES"), "the DES page: ACT ECON DES again: " .. line(1))
-- (FMC-08) a waypoint's speed constraint passed in the descent, in force on
-- (FCOM p.1393: the lesser of the constraint's and the performance speed;
-- FMSPG p.3.5-3): the arrival's first point given 250 kt (the synthetic
-- CIFP has none) and passed: VNAV's target 250, the DES page's ACT 250KT
-- DES (FCOM p.1391), the predictions' spd_behind; one passed before the
-- descent not (the descent's only)
do
    local iS = nil
    for i, l in ipairs(st.rte.legs) do
        if l.fix and l.proc == "STAR" then iS = i break end
    end
    T.check(iS ~= nil, "(FMC-08) the arrival's first point ahead")
    local sidSpd = nil
    for _, l in ipairs(st.rte.passed) do if l.spd then sidSpd = l end end
    T.check(sidSpd ~= nil and sidSpd.proc == "SID" and sidSpd.spd == 230,
        "the SID's ZZV (230 kt) passed in the climb: " .. tostring(sidSpd and sidSpd.fix and sidSpd.fix.ident))
    T.equal(fms.ns.B747_fms_des_spd(), nil, "not in force in the descent: no descent speed constraint passed yet")
    st.rte.legs[iS].spd = 250
    RM.sequence(st, iS)
    -- (2026-12-17) LNAV's sequencing ends a frame (after_physics) and makes
    -- the predictions at once (B747_fmc_route_changed): those of the next
    -- frame, made before VNAV's, with its 250 in force. Before, the speed
    -- in force before it (here none) until the next predictions 10 s on
    -- (s273 of 2026-12-17: VNAV's path 387 ft lower past SYMON, 321 past
    -- CLIFY)
    fms.ns.B747_fmc_route_changed()
    rt:frame(1 / 30)
    local pin = fms.ns.B747_fms_pred_input_last()
    local p1 = pin and pin.spd_behind_list and pin.spd_behind_list[1]
    local eff = (p1 and p1.spd) or (pin and pin.spd_behind)
    T.check(eff == 250, "the predictions the frame after the sequencing: its 250 in force (" .. tostring(eff) .. ")")
    frames(0.5)
    T.equal(fms.ns.B747_fms_des_spd(), 250, "its 250 passed in the descent: in force")
    T.near(rt:get(VN .. "cas"), 250, 0.5, "VNAV's target 250 (ECON DES's faster)")
    key("func_key/des")
    T.check(line(1):find("ACT 250KT DES"), "the DES page: ACT 250KT DES (FCOM p.1391): " .. line(1))
    -- (2026-11-09) in that segment 2L SEL SPD with its speed (FCOM p.1392;
    -- ATA34_2 p.564: the segment's speed moves to 2L); 3L SPD TRANS shown
    -- above its altitude, blank below; 4L SPD RESTR dashes below its
    -- altitude, its speed then in 2L where the lower
    local ALTDR = "sim/cockpit2/gauges/indicators/altitude_ft_pilot"
    local alt0 = rt:get(ALTDR)
    T.check(line(5):find("^250 "), "the DES page's 2L: the constraint's 250: " .. line(5))
    T.check(small(4):find("SEL SPD"), "its label SEL SPD: " .. small(4))
    T.check(line(7):find("^240/10000"), "3L SPD TRANS above 10,000 ft (" .. math.floor(alt0) .. "): " .. line(7))
    rt:set(ALTDR, 9000)
    frames(0.2)
    key("func_key/des")
    T.check(line(7):find("^%s*$"), "below 10,000 ft: 3L blank: [" .. line(7) .. "]")
    T.check(small(6):find("SPD TRANS"), "(its label kept: " .. small(6) .. ")")
    T.check(line(5):find("^240 ") and line(1):find("ACT 240KT DES"),
        "2L and the title the transition's 240 (under the constraint's 250): " .. line(5) .. "|" .. line(1))
    fms.ns.fmsModules.data.desrestspd, fms.ns.fmsModules.data.desrestalt = "220", "9500"
    frames(0.5)
    key("func_key/des")
    T.check(line(9):find("^%-%-%-/%-%-%-%-%-"), "below SPD RESTR 220/9500: 4L dashes: " .. line(9))
    T.check(line(5):find("^220 ") and small(4):find("SEL SPD"), "2L the restriction's 220 (the lower): " .. line(5))
    T.check(line(1):find("ACT 220KT DES"), "the title ACT 220KT DES: " .. line(1))
    fms.ns.fmsModules.data.desrestspd, fms.ns.fmsModules.data.desrestalt = "---", "-----"
    rt:set(ALTDR, alt0)
    frames(0.5)
    key("func_key/des")
    T.check(line(7):find("^240/10000") and line(9):find("^%-%-%-/%-%-%-%-%-") and line(5):find("^250 "),
        "back above: 3L shown, 4L dashes (none entered), 2L 250: " .. line(5) .. "|" .. line(7) .. "|" .. line(9))
    local sS = fms.ns.B747_fms_pred_input(35000)
    -- (2026-12-17) in the descent at its place behind the airplane
    -- (spd_behind_list), none as the base: the path behind the airplane as
    -- before its sequencing (B747.68.pred_model.lua's des_spds)
    local b1 = sS.spd_behind_list and sS.spd_behind_list[1]
    T.check(sS.spd_behind == nil and b1 ~= nil and b1.spd == 250 and b1.x <= 0,
        string.format("the predictions: its 250 at its place behind the airplane (%s NM), no base (%s)",
            tostring(b1 and b1.x), tostring(sS.spd_behind)))
    local rS = fms.ns.B747_pred_model.predict(sS)
    local hi, n = 0, 0
    for _, p in pairs(rS.pts) do
        if rS.ed and p.x <= rS.ed + 1e-6 then
            n = n + 1
            if p.cas > hi then hi = p.cas end
        end
    end
    T.check(n > 0 and hi <= 250.5, string.format("the %d waypoints ahead to the E/D at most %.0f kt", n, hi))
end
-- (step 9e2) on approach (FCOM p.1261): the approach's first point passed
-- in the air (laminar/B747/fms/vnav/on_app); END OF DES (p.1391): the E/D
-- (the runway leg, 50 ft above its threshold) passed: the DES page's title
-- ACT END OF DES, VNAV still valid, on approach over
local ONAPP = VN .. "on_app"
T.equal(rt:get(ONAPP), 0, "before the approach: not on approach")
local function pass_to(pred)
    for i, l in ipairs(st.rte.legs) do
        if pred(l) then return RM.sequence(st, i) end
    end
    return false
end
T.check(pass_to(function(l) return l.proc == "APPR" and l.fix ~= nil end), "the approach's first point passed")
frames(0.5)
T.check(rt:get(ONAPP) == 1 and fms.ns.B747_fms_on_app(), "on approach")
-- (2026-11-09) the point passed in the descent kept behind the airplane
-- with its constraint, for the path's line from it (pred_model's behind)
do
    local pl = st.rte.passed[#st.rte.passed]
    local sB = fms.ns.B747_fms_pred_input(35000)
    T.check(pl.alt ~= nil, "the approach's first point has a constraint: " .. tostring(pl.alt))
    T.check(sB.behind and sB.behind.x <= 0 and sB.behind.x > -5 and sB.behind.con and sB.behind.con.a ~= nil,
        string.format("the predictions keep it behind: %s NM, %s", sB.behind and string.format("%.2f", sB.behind.x) or "none",
        sB.behind and sB.behind.con and (sB.behind.con.kind .. " " .. tostring(sB.behind.con.a)) or "-"))
end
-- (2026-11-11, s271 after the review's FMC-2) the others passed in the
-- descent (des_seq: the route model's sequence in DES marks them) kept
-- behind too, the nearest first, each farther back (behind_list), across
-- the discontinuity between the STAR and the approach; one passed before
-- the descent (not marked) ends the list. Before, the last only: the path
-- bends to keep the constraints behind each point, and one dropped at a
-- sequencing moved the path ahead (s271: 530 ft under it after MUPTT)
do
    local P = st.rte.passed
    local za, zzv, disc = P[#P], nil, nil
    for k = #P - 1, 1, -1 do
        if P[k].disc then disc = P[k] end
        if P[k].fix and P[k].alt then zzv = P[k] break end
    end
    T.check(zzv ~= nil and disc ~= nil, "(the STAR's ZZV AT OR BELOW 10,000 and the discontinuity passed before it)")
    -- (passed above with the route model's sequence alone: marked here as
    -- the glue's sequencing in DES would)
    local s0 = fms.ns.B747_fms_pred_input(35000)
    T.check(s0.behind_list and #s0.behind_list == 1 and s0.behind_list[1] == s0.behind,
        "not marked: the last passed only, as before (" .. tostring(s0.behind_list and #s0.behind_list) .. ")")
    za.des_seq, zzv.des_seq = true, true
    local sL = fms.ns.B747_fms_pred_input(35000)
    local bl = sL.behind_list
    T.check(bl and #bl == 2 and bl[1].con.a == za.alt and bl[2].con.kind == "B" and bl[2].con.a == 10000,
        string.format("both passed in the descent behind: %s", bl and #bl or "none"))
    T.check(bl and bl[2] and bl[2].x < bl[1].x - 1 and sL.behind == bl[1],
        string.format("the nearest first (%.1f NM), ZZV farther back across the discontinuity (%.1f NM); behind the nearest",
        bl and bl[1] and bl[1].x or 0, bl and bl[2] and bl[2].x or 0))
    -- the predictions with them: no error, the path from both
    local okP, rL = pcall(fms.ns.B747_pred_model.predict, sL)
    T.check(okP and rL and rL.dp ~= nil, "the predictions with the list: " .. (okP and "a path" or tostring(rL)))
    za.des_seq, zzv.des_seq = nil, nil
end
T.check(pass_to(function(l) return l.proc == "APPR" and l.fix ~= nil and l.fix.kind == "RWY" end), "the runway (the E/D) passed")
frames(0.5)
T.check(fms.ns.B747_fms_end_des() and rt:get(ONAPP) == 0, "END OF DES; on approach over")
-- (the VNAV key in flight: the active DES page: ATA34_2 p.552)
key("func_key/des")
T.check(line(1):find("ACT END OF DES"), "the DES page: ACT END OF DES (FCOM p.1391): " .. line(1))
frames(11)
T.check(fms.ns.B747_fms_end_des() and rt:get(VN .. "valid") == 1, "after the predictions again: END OF DES kept, VNAV valid")
fms.ns.B747_fms_vnav_td = realTd
-- (step 9e3) the missed approach (FCOM p.1261-1262, p.1264; ATA34_2 p.472):
-- the AFDS's G/A in the air (the FMA's pitch TO/GA) at END OF DES at
-- 1,500 ft: the climb, VNAV SPD with THR REF, CRZ ALT the missed
-- approach's highest altitude (ZZV's hold at 4,000 A over the CA's 1,000),
-- END OF DES over, VNAV valid
local FMAP = "laminar/B747/autopilot/FMA/active_pitch_mode"
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 1500)
rt:set(FMAP, 6)
frames(0.5)
T.check(fms.ns.B747_fms_end_des() and rt:get(VN .. "phase") == 3, "1,500 ft, VNAV PTH: END OF DES")
-- (step 6d5) X-Plane's plan and the ND's line end at the runway before the
-- G/A (the missed approach left out)
local function after_rwy()
    frames(1.2)
    local n, last = 0, nil
    for row in (rt:get("xtlua/loadtoFMS") or ""):gmatch("[^\r\n]+") do
        if row:find(" ADES ") then break end
        n = n + 1
        if row:match("^28 RW") then last = n end
    end
    return last and n - last or -1
end
local function nd_end()
    local k = rt:get("laminar/B747/nd/line/n") - 1
    return {lat = rt:get("laminar/B747/nd/line/lat", k), lon = rt:get("laminar/B747/nd/line/lon", k)}
end
local function near(p, lat, lon) return math.abs(p.lat - lat) < 1e-4 and math.abs(p.lon - lon) < 1e-4 end
T.equal(after_rwy(), 0, "before the G/A: no row after the runway in X-Plane's plan")
T.check(near(nd_end(), 35.01, 140.005), "before the G/A: the ND's line ends at RW16R")
rt:set(FMAP, 1)
frames(0.5)
T.equal(rt:get(CRZA), 4000, "G/A: CRZ ALT the missed approach's highest 4,000 (FCOM p.1262)")
T.check(rt:get(VN .. "phase") == 1 and rt:get(VN .. "mode") == 1 and rt:get(VN .. "at") == 5 and rt:get(VN .. "alt") == 4000,
    "the climb: VNAV SPD with THR REF to 4,000")
T.check(not fms.ns.B747_fms_end_des() and rt:get(VN .. "valid") == 1, "END OF DES over, VNAV valid")
-- (step 6d5) after it the missed approach in X-Plane's plan ((1000), ZZV,
-- its hold) and on the ND's line, to the hold's fix (FCOM p.147: the
-- missed approach route tracked)
T.check(after_rwy() >= 3, "after the G/A: the missed approach's rows after the runway")
T.check(near(nd_end(), 35.2, 140.2), "after the G/A: the ND's line round ZZV's hold")
-- the approach again after it (its legs anew before the missed approach's,
-- as the ARRIVALS page puts them): the first approach's legs passed no
-- longer on approach, the new one's first point passed on approach; at
-- 3,500 ft with the MCP at 1,000 the descent on its path; G/A there: on
-- approach over, the climb at once and on (its path gone: s150 went back
-- to the descent past the old T/D in the same frame, the MCP 255 ft
-- below), the descent's constraints below the airplane deleted (the legs
-- kept), those above and the missed approach's kept, its runway ahead no
-- E/D
local again = {}
for _, l in ipairs(st.rte.passed) do
    if l.proc == "APPR" and not l.missed then
        local c = {}
        for k, v in pairs(l) do c[k] = v end
        c.orig = nil
        again[#again + 1] = c
    end
end
T.check(#again >= 3 and again[1].fix and again[2].fix, "the approach's legs again: " .. #again)
for k = #again, 1, -1 do table.insert(st.rte.legs, 1, again[k]) end
fms.ns.B747_fmc_route_changed()
-- (the airplane between its first two points: LNAV's sequencing leaves
-- the legs ahead of it)
local lat0, lon0 = rt:get("sim/flightmodel/position/latitude"), rt:get("sim/flightmodel/position/longitude")
rt:set("sim/flightmodel/position/latitude", (again[1].fix.lat + again[2].fix.lat) / 2)
rt:set("sim/flightmodel/position/longitude", (again[1].fix.lon + again[2].fix.lon) / 2)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 3500)
rt:set(MCPA, 1000)
rt:set(FMAP, 6)
frames(0.5)
T.equal(rt:get(ONAPP), 0, "the first approach's legs passed: not on approach")
T.check(pass_to(function(l) return l.proc == "APPR" and l.fix ~= nil end), "the new approach's first point passed")
frames(0.5)
T.equal(rt:get(ONAPP), 1, "on approach (its own legs)")
T.check(rt:get(VN .. "phase") == 3 and fms.ns.B747_fms_vnav_dist() ~= nil,
    "the descent on its path (the MCP at 1,000 ft): " .. rt:get(VN .. "phase"))
local cons = {}
for _, l in ipairs(st.rte.legs) do
    if l.alt and not l.altterm then cons[#cons + 1] = {l = l, alt = l.alt, hi = math.max(l.alt, l.alt2 or l.alt), ma = l.missed} end
end
rt:set(FMAP, 1)
rt:frame(1 / 30)
T.equal(rt:get(VN .. "phase"), 1, "G/A: the climb at once")
frames(0.5)
T.equal(rt:get(ONAPP), 0, "on approach over (FCOM p.1261)")
T.check(rt:get(VN .. "phase") == 1 and rt:get(VN .. "valid") == 1, "the climb on, VNAV valid")
local gone, kept = 0, 0
for _, c in ipairs(cons) do
    if not c.ma and c.hi < 3500 then
        T.check(c.l.alt == nil, "below 3,500 ft: " .. c.alt .. " deleted")
        gone = gone + 1
    else
        T.equal(c.l.alt, c.alt, (c.ma and "the missed approach's " or "above: ") .. c.alt .. " kept")
        kept = kept + 1
    end
end
T.check(gone >= 1, "constraints deleted: " .. gone .. ", kept: " .. kept)
local nRwy = nil
for i, l in ipairs(st.rte.legs) do
    if not nRwy and l.fix and l.fix.kind == "RWY" then nRwy = i end
end
T.check(nRwy ~= nil, "its runway ahead still (the waypoint kept)")
T.equal(fms.ns.B747_fms_pred_input(4000).ed, nil, "no E/D at it (FCOM p.1262: the climb to CRZ ALT)")
-- the runway passed: no END OF DES; at 4,000 ft the cruise, VNAV PTH, the
-- target the most restrictive of the descent's speed transition, the best
-- holding speed and ECON cruise (p.1262)
T.check(pass_to(function(l) return l.fix ~= nil and l.fix.kind == "RWY" end), "the runway passed")
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 3990)
frames(11)
T.check(not fms.ns.B747_fms_end_des() and rt:get(ONAPP) == 0, "no END OF DES, not on approach")
T.check(rt:get(VN .. "phase") == 2 and rt:get(VN .. "mode") == 2 and rt:get(VN .. "at") == 3 and rt:get(VN .. "alt") == 4000,
    "the cruise at 4,000: VNAV PTH with SPD")
key("func_key/des")
T.check(line(1):find("ACT .*CRZ"), "the VNAV key: the active CRZ page (ATA34_2 p.552): " .. line(1))
local perf = fms.ns.B747_fms_perf()
local _, desS = fms.ns.B747_fms_schedules(perf)
local holdKt = fms.ns.B747_perf_db.hold(perf, fms.ns.B747_fms_gw_kg(), 3990)
local want = math.min(desS.trans_cas or 999, holdKt)
T.near(rt:get(VN .. "cas"), want, 0.5, string.format("the target %.0f kt (SPD TRANS %s, best holding %.0f)",
    want, tostring(desS.trans_cas), holdKt))
rt:set(FMAP, 6)
frames(0.2)
rt:set(FMAP, 1)
frames(0.5)
T.check(rt:get(VN .. "phase") == 2 and rt:get(CRZA) == 4000, "G/A again in the cruise (not the descent nor on approach): nothing")
-- on the ground: over (in the air again at 4,000: ECON cruise)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
frames(0.2)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 3990)
rt:set(FMAP, 6)
frames(0.5)
T.check(rt:get(VN .. "phase") == 2 and rt:get(VN .. "cas") > want + 20, "on the ground it ended: ECON cruise again " .. math.floor(rt:get(VN .. "cas")))
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
rt:set("sim/flightmodel/position/latitude", lat0)
rt:set("sim/flightmodel/position/longitude", lon0)
frames(0.2)

-- (step 6d3) the ND's profile point in a leg with no fix (a conditional
-- leg after a turn: its distance the turn into it alone): at its start.
-- Before, it read the leg's missing end and the error stopped every module
-- of the XTLua plugin (s150: the T/C after the G/A in the missed
-- approach's VI)
local PA, PB = {lat = 35, lon = 140}, {lat = 35.1, lon = 140}
local pl = {{dist = 6, p0 = PA, p1 = PB}, {dist = 4, p0 = PB, turn = 4}}
local q = fms.ns.B747_fms_pred_point(pl, 8)
T.check(q ~= nil and q.lat == PB.lat and q.lon == PB.lon, "a point in the leg with no fix: at its start")
q = fms.ns.B747_fms_pred_point(pl, 3)
T.check(q ~= nil and math.abs(q.lat - 35.05) < 0.001 and math.abs(q.lon - 140) < 0.001, "3 nm along the first leg")
T.equal(fms.ns.B747_fms_pred_point(pl, 11), nil, "beyond the legs: none")
T.done()
