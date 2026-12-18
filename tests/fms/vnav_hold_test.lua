-- Run from the repository root with LuaJIT: luajit tests/fms/vnav_hold_test.lua
-- (2026-12-16) A holding pattern flown in the descent (notes/
-- ATA-34-61-FMC.md §209), as XTLua runs the FMS module (tests/lib/
-- xtlua.lua), in closed loop: the airplane turned by LNAV's roll command
-- (3 degrees a second) and moved by VNAV PTH's vertical speed, on the
-- synthetic CIFP of ZZAA (the STAR ALPHA1 by DELTA, a hold at its ALPHA).
-- FMSPG p.227 (4-16): in the descent the FMC never commands a climb; in a
-- hold it descends to the path's altitude (an AT OR BELOW the lower of it
-- and the path, an AT OR ABOVE the higher, a window's bounds) and levels
-- off where the airplane is below it; p.161 (3.4-32): a hold without a
-- target altitude in level flight, the descent resumed after its exit, the
-- predictions on an immediate exit. Before, VNAV's path along its distance
-- to go to the airplane's place on the racetrack (up and down by 1,600 ft
-- in a loop) and the waypoints passed placed behind the airplane by its
-- distance from the fix while the fix was ahead by it too: VNAV PTH went
-- down with the path on each inbound leg and never up (an AT 12,000 at the
-- fix: 2,385 ft under it in three loops; the 2026-11-11 review's AT
-- 8,000 about 1,950 ft).
-- (2026-12-17) VNAV PTH's vertical speed flown through the AFDS's V/S law
-- (B747.70.afds_pitch_model.lua, its 0.05 g) on an airplane lagged as
-- X-Plane's 747 (vnav_path_blend_test's: the attitude 2 s behind the
-- command, the flight path 3 s behind the attitude), its angle of attack
-- up in the turns, the MCP altitude captured. Before, the vertical speed
-- at once and the FMC altitude captured, which hid s526's (2026-12-16) 445
-- ft under the level at the entry: the path levelled only over the fix,
-- from 1,560 fpm. Now the level is the path's floor past the fix ahead,
-- that corner rounded (B747.68.vnav_model.lua).
-- (2026-12-17, §211) the glue's marks on the legs passed (des_seq: in the
-- descent, past the T/D in the cruise, cleared by a missed approach) for
-- the predictions' constraints behind the airplane, which the descent path
-- bent by every constraint behind needs (blocks 1 and 3).
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("vnav_hold")
local xtlua = dofile("tests/lib/xtlua.lua")
local AP = dofile("plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.afds_pitch_model.lua")
-- (2026-12-18, §213) opts.mode: VNAV's law from the VNAV mode model as the
-- autopilot's afds_vnav_mode makes it (its captures of the FMC altitude:
-- a hold's level, hold_lvl)
local VM = dofile("plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.vnav_mode_model.lua")
local RAD = math.pi / 180
-- the angle of attack wings level (degrees: s526's at 250 kt and 15,000 ft,
-- 0.6 degrees of pitch at 1,560 fpm down)
local ALPHA = 3.5
local function clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end
-- (2026-12-18, §213) opts.spd: the airplane's speed moved (estimates from
-- s526 of 2026-12-18): the drag less the idle thrust IDLE_D of the weight
-- at 225 kt, IDLE_DK more a knot (level at idle 0.75 kt/s slower at 225
-- kt, s526's 242 to 216 kt in 35 s; the idle path about 300 ft/NM at 280
-- kt); the A/T on speed (VNAV's A/T mode not IDLE or HOLD) closing the
-- error over SPD_TAU s, at most THR_MAX kt/s over idle; the TAS TAS_K of
-- the IAS (the loop's 300 kt at 250); the angle of attack ALPHA at 250
-- kt, as the inverse square of the IAS (the lift's coefficient)
local IDLE_D, IDLE_DK, SPD_TAU, THR_MAX, TAS_K = 0.039, 0.00018, 8, 2.5, 1.2
-- (2026-12-18) opts.cl: the angle of attack from the lift of the weight in
-- a level turn on X-Plane's 747 (custom acf; s526's record: CL_ALPHA
-- 0.0687 a degree, the zero lift at -2.78 degrees; notes/ATA-22.md §81),
-- the dynamic pressure from the IAS, the weight WEIGHT_KG; the AFDS's laws
-- given the dynamic pressure, the weight and the bank (§81's limits)
local WEIGHT_KG, ALPHA0 = 250000, -2.78
local function q_of(ias) return 0.5 * 1.225 * (ias * 0.514444) ^ 2 end
local function alpha_cl(ias, bank)
    return WEIGHT_KG * 9.80665 / (q_of(ias) * AP.WING_AREA * math.cos(bank * RAD)) / AP.CL_ALPHA + ALPHA0
end

-- a flight: PERF INIT (COST INDEX 100, STEP SIZE 0, CRZ ALT FL350, 250 t),
-- the route ZZAA to ZZAA, ZULU1 from 34L by ALPHA, ALPHA1 by DELTA to the
-- ILS 16R (crz_alt_delete_test's); in the air at 16,000 ft on the STAR 42
-- NM before ALPHA, its earlier legs passed, LNAV and VNAV engaged, the
-- MCP altitude 3,000 ft; fixCon the STAR's ALPHA's constraint in place of
-- its window (nil: kept), then HOLD AT ALPHA (holdCon its TGT ALT) and EXEC;
-- opts (2026-12-17): alt the airplane's altitude, mcp the MCP's, keep_alt
-- not put on the path, nohold no hold
local function flight(fixCon, holdCon, opts)
    opts = opts or {}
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
    for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end
    rt:callout("flight_start")
    for _, cdu in ipairs({"cdu1", "cdu2"}) do
        for n = 0, 15 do rt:set("sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n, string.rep(" ", 24)) end
    end
    local function frames(seconds)
        for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
    end
    frames(4)
    local K = "laminar/B747/fms1/"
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
    local st, R = P.B747_fmc_route, P.B747_route_model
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
    local alpha
    for i, l in ipairs(st.rte.legs) do
        if l.fix and l.fix.ident == "ALPHA" and l.proc == "STAR" and not R.is_hold(l) then alpha = i break end
    end
    -- the airplane
    local a = {lat = 36.2, lon = 140.5, hdg = 180, ias = opts.ias or 250, alt = opts.alt or 16000, bank = 0, vs = 0}
    a.tas = a.ias * TAS_K
    local function put()
        rt:set("sim/flightmodel/position/latitude", a.lat)
        rt:set("sim/flightmodel/position/longitude", a.lon)
        rt:set("sim/flightmodel/position/psi", a.hdg)
        rt:set("sim/flightmodel/position/hpath", a.hdg)
        rt:set("sim/flightmodel/position/phi", a.bank)
        rt:set("sim/flightmodel/position/true_airspeed", a.tas / 1.94384)
        rt:set("sim/flightmodel2/position/groundspeed", a.tas / 1.94384)
        rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", a.alt)
        rt:set("sim/cockpit2/gauges/indicators/vvi_fpm_pilot", a.vs)
        rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", a.ias)
    end
    rt:set("sim/flightmodel/failures/onground_any", 0)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
    put()
    R.sequence(st, alpha - 1, nil, false)
    if fixCon then
        local l = st.rte.legs[1]
        l.alt, l.alt2, l.akind = fixCon.alt, nil, fixCon.akind
    end
    -- (2026-12-18, §213) opts.free: the STAR past ALPHA without its
    -- constraints (ZZV at or below FL100, 250 kt: the speed transition
    -- and ZZV's deceleration reach back past ALPHA); the descent into ALPHA
    -- on idle at the descent speed, as s526 into IRNMN at 280 kt
    if opts.free then
        for i = 2, #st.rte.legs do
            local l = st.rte.legs[i]
            if l.proc == "STAR" then l.alt, l.alt2, l.akind, l.spd = nil, nil, nil, nil end
        end
    end
    -- (2026-12-18) opts.no_trans: the DES page's SPD TRANS deleted (FCOM
    -- p.1392: the descent speed then down to the approach)
    if opts.no_trans then
        P.setFMSData("destranspd", "---")
        P.setFMSData("desspdtransalt", "-----")
    end
    P.B747_fmc_route_changed()
    rt:set("laminar/B747/autopilot/heading/altitude_dial_ft", opts.mcp or 3000)
    rt:set("laminar/B747/autopilot/vnav_state", 2)
    rt:set("laminar/B747/autopilot/lnav_state", 2)
    frames(3)
    P.B747_fms_preds_now()
    frames(3)
    -- on the path, on its vertical speed
    if not opts.keep_alt then a.alt = a.alt - rt:get("laminar/B747/fms/vnav/path_dev") end
    a.vs = math.min(rt:get("laminar/B747/fms/vnav/vs"), 0)
    a.gam = math.deg(math.asin(a.vs / 60 * 0.3048 / (a.tas * 1852 / 3600)))
    a.ap, a.ai = AP.new(), AP.inputs()
    a.vm, a.vi = VM.new(), {}
    a.ai.active, a.ai.mode, a.ai.pitch = true, "VNAV", a.gam + ALPHA * (opts.spd and (250 / a.ias) ^ 2 or 1)
    if opts.cl then a.ai.pitch = a.gam + alpha_cl(a.ias, 0) end
    put()
    frames(0.1)
    if not opts.nohold then
        local ih = R.hold_at(st, 1, 35000)
        if holdCon then R.set_constraint(st, ih, holdCon, 35000) end
        key("key/execute")
    end
    local f = {rt = rt, P = P, st = st, R = R, a = a, t = 0, key = key}
    -- fly `secs` (0.1 s steps); each(f) after each step (true: stop)
    function f.fly(secs, each)
        local dt = 0.1
        for _ = 1, math.floor(secs / dt + 0.5) do
            rt:frame(dt)
            f.t = f.t + dt
            local roll = rt:get("laminar/B747/fms/lnav/roll")
            a.cmd = (a.cmd or a.bank) + clamp(roll - (a.cmd or a.bank), -3 * dt, 3 * dt)
            a.bank = a.cmd
            a.hdg = (a.hdg + 9.80665 * math.tan(a.bank * RAD) / (a.tas * 1852 / 3600) / RAD * dt) % 360
            local d = a.tas * dt / 3600
            a.lat = a.lat + d * math.cos(a.hdg * RAD) / 60
            a.lon = a.lon + d * math.sin(a.hdg * RAD) / 60 / math.cos(a.lat * RAD)
            -- VNAV PTH's V/S through the AFDS's V/S law on the lagged
            -- airplane (above), the MCP's 3,000 ft captured
            local ai = a.ai
            local mcp = opts.mcp or 3000
            ai.alt, ai.vs, ai.tas, ai.ias = a.alt, a.vs, a.tas, a.ias
            if opts.cl then ai.q, ai.weight, ai.bank = q_of(a.ias), WEIGHT_KG, a.bank end
            local V = "laminar/B747/fms/vnav/"
            if opts.mode then
                -- (2026-12-18, §213) the VNAV mode model's law (the
                -- autopilot's afds_vnav_mode): the FMC altitude captured
                -- where the FMC holds it (hold_lvl), the ALT law there
                local vi = a.vi
                -- (the FMC's data valid as in X-Plane: this flight's FMC has no
                -- ZFW, which the VNAV model's valid wants)
                vi.engaged, vi.valid = true, true
                vi.phase, vi.mode = rt:get(V .. "phase"), rt:get(V .. "mode")
                vi.fmc_alt, vi.vs, vi.at = rt:get(V .. "alt"), rt:get(V .. "vs"), rt:get(V .. "at")
                vi.path_dev = rt:get(V .. "path_dev")
                vi.td_hold = rt:get(V .. "td_hold") == 1
                vi.hold_lvl = (rt:get(V .. "hold_lvl") or 0) == 1
                vi.on_app = rt:get(V .. "on_app") == 1
                vi.mcp, vi.alt, vi.settled, vi.pushes = mcp, a.alt, true, 0
                vi.cap_mcp = AP.capture(ai, mcp)
                vi.cap_fmc = AP.capture(ai, vi.fmc_alt)
                local vo = VM.update(a.vm, vi)
                ai.vnav_law, ai.vnav_vs, ai.vnav_alt = vo.law or nil, vo.law_vs, vo.law_alt
                a.at = vo.at
            else
                ai.vnav_law, ai.vnav_vs = "VS", rt:get(V .. "mode") == 2 and rt:get(V .. "vs") or 0
                a.at = rt:get(V .. "at")
            end
            local c = AP.update(a.ap, ai, dt)
            if c then ai.pitch = ai.pitch + (c - ai.pitch) * dt / 2 end
            local alpha = ALPHA
            if opts.spd then
                -- (2026-12-18, §213) the speed: idle's along the path, or
                -- the A/T on VNAV's speed
                local idle = 9.80665 * (-(IDLE_D + IDLE_DK * (a.ias - 225)) - math.sin(a.gam * RAD)) / 0.514444
                local acc = idle
                if a.at ~= 1 and a.at ~= 2 then acc = clamp((rt:get(V .. "cas") - a.ias) / SPD_TAU, idle, idle + THR_MAX) end
                a.ias = a.ias + acc * dt
                a.tas = a.ias * TAS_K
                alpha = ALPHA * (250 / a.ias) ^ 2
            end
            if opts.cl then
                a.gam = a.gam + ((ai.pitch - alpha_cl(a.ias, a.bank)) - a.gam) * dt / 3
            else
                a.gam = a.gam + ((ai.pitch - alpha / math.cos(a.bank * RAD)) - a.gam) * dt / 3
            end
            local vs = a.tas * 1852 / 3600 * math.sin(a.gam * RAD) / 0.3048 * 60
            local alt = a.alt + vs / 60 * dt
            if alt < mcp and a.alt >= mcp then alt, vs, a.gam = mcp, 0, 0 end
            a.alt, a.vs = alt, vs
            put()
            if each and each(f) then return true end
        end
        return false
    end
    function f.hold() return P.B747_fmc_lnav.hp end
    function f.dev() return rt:get("laminar/B747/fms/vnav/path_dev") end
    function f.dist() return rt:get("laminar/B747/fms/vnav/dist") end
    -- fly until the hold is entered (LNAV's phase past "to")
    function f.enter()
        local pathAt = nil
        f.fly(900, function()
            local h = f.hold()
            if h and h.phase ~= "to" then return true end
            pathAt = a.alt - f.dev()
        end)
        return pathAt
    end
    -- fly `secs` in the hold: the airplane's lowest and highest
    -- altitudes, VNAV's path, its distance to go, the hold's loops
    function f.watch(secs)
        local w = {lo = 1e9, hi = -1e9, plo = 1e9, phi = -1e9, dlo = 1e9, dhi = -1e9, vsHi = -1e9, cmdHi = -1e9, atOther = 0,
            devLo = 1e9, devHi = -1e9}
        f.fly(secs, function()
            local p = a.alt - f.dev()
            w.devLo, w.devHi = math.min(w.devLo, f.dev()), math.max(w.devHi, f.dev())
            w.lo, w.hi = math.min(w.lo, a.alt), math.max(w.hi, a.alt)
            w.plo, w.phi = math.min(w.plo, p), math.max(w.phi, p)
            w.dlo, w.dhi = math.min(w.dlo, f.dist()), math.max(w.dhi, f.dist())
            w.vsHi = math.max(w.vsHi, a.vs)
            w.cmdHi = math.max(w.cmdHi, f.rt:get("laminar/B747/fms/vnav/vs"))
            if f.rt:get("laminar/B747/fms/vnav/at") ~= 3 then w.atOther = w.atOther + 1 end
        end)
        local h = f.hold()
        w.loops = h and h.loops or -1
        return w
    end
    return f
end
local function ft(v) return string.format("%.0f", v) end

-- 1. ALPHA's constraint AT 12,000 (the review's case), the hold without
-- one: level at the path's 12,000 at the fix through three loops
do
    local f = flight({alt = 12000, akind = ""})
    local P, st, R, a = f.P, f.st, f.R, f.a
    T.check(R.is_hold(st.rte.legs[2]) and st.rte.legs[2].fix.ident == "ALPHA", "HOLD AT ALPHA after it")
    -- (2026-12-17, §210) no deceleration before it without an altitude
    -- constraint on it in the descent (FMSPG p.225 (4-14))
    local cmd12 = P.B747_fms_hold_cmd(st.rte.legs[2], P.B747_fms_gw_kg(), 12000)
    local casLo = 1e9
    f.fly(900, function()
        local h = f.hold()
        if h and h.phase ~= "to" then return true end
        local _, d = R.course(P.B747_fmc_lat(), P.B747_fmc_lon(), st.rte.legs[1].fix.lat, st.rte.legs[1].fix.lon)
        if d < 30 then casLo = math.min(casLo, f.rt:get("laminar/B747/fms/vnav/cas")) end
    end)
    T.check(cmd12 and casLo > cmd12 + 5, string.format("(§210) the last 30 NM before it the descent's speed: %.1f kt the least (its command speed %.1f)", casLo, cmd12 or -1))
    local pathAt = a.alt - f.dev()
    T.check(f.hold() ~= nil and R.is_hold(st.rte.legs[1]), "the hold entered over ALPHA: " .. tostring(f.hold() and f.hold().phase))
    T.near(pathAt or 0, 12000, 100, "the path at ALPHA's crossing (its corner rounded: §165 FMC-3): " .. ft(pathAt or 0))
    T.near(a.alt, 12000, 100, "the airplane there: " .. ft(a.alt))
    -- (the predictions made again from the fix: a cycle)
    f.fly(30)
    local w = f.watch(1100)
    T.check(w.loops >= 3, "three loops flown: " .. w.loops)
    T.near(w.lo, 12000, 40, "the lowest altitude in them, the entry's turn's sink: " .. ft(w.lo) .. " (before: 9,615 ft; 2026-12-16's 11,701: levelled over the fix only)")
    T.check(w.hi - w.lo < 40, "level, the turns' swings (s526: 18 ft): " .. ft(w.lo) .. " to " .. ft(w.hi))
    T.check(w.phi - w.plo < 1, "VNAV's path the same all round: " .. ft(w.plo) .. " to " .. ft(w.phi) .. " (before: 10,454 to 12,018)")
    T.near(w.plo, 12000, 1, "at the fix's 12,000")
    T.check(w.dhi - w.dlo < 1e-6, string.format("its distance to go the fix's: %.3f to %.3f NM", w.dlo, w.dhi))
    T.near(f.rt:get("laminar/B747/fms/vnav/alt"), 12000, 1, "the FMC altitude the hold's level (before: ZZV's path, 4,885 ft)")
    T.equal(f.rt:get("laminar/B747/fms/vnav/phase"), 3, "VNAV in the descent")
    T.equal(w.atOther, 0, "the A/T on speed (3) all round: FCOM p.1258, a path too shallow for idle (estimate; before: IDLE)")
    -- (2026-12-17, §210) in it the holding command speed at the altitude
    -- (FMSPG p.224 (4-13): the best holding speed, PI 11.6), not the
    -- descent's
    local c = f.rt:get("laminar/B747/fms/vnav/cas")
    T.near(c, P.B747_fms_hold_cmd(st.rte.legs[1], P.B747_fms_gw_kg(), a.alt), 0.5,
        string.format("(§210) VNAV's speed in it its command speed: %.1f kt (the descent's before: %.1f)", c, casLo))
    T.equal(f.rt:get("laminar/B747/fms/vnav/mach_mode"), 0, "in knots")
    -- the predictions from the fix, the way back to it ahead of them
    local s = P.B747_fms_pred_input_last()
    T.check(s and s.legs[1].dist < 1e-6 and s.lead ~= nil, "the predictions' legs from the fix, a lead")
    local _, d = R.course(P.B747_fmc_lat(), P.B747_fmc_lon(), st.rte.legs[1].fix.lat, st.rte.legs[1].fix.lon)
    T.near(s and s.lead and s.lead.t or 0, d / 300 * 3600, 60,
        string.format("its time the way back at the ground speed: %.0f s (%.1f NM)", s and s.lead and s.lead.t or 0, d))
    -- 1,500 ft over the level: down to it, not under it
    a.alt = a.alt + 1500
    w = f.watch(300)
    T.check(w.lo > 12000 - 20 and a.alt - 12000 < 50, "1,500 ft over it: down to it (" .. ft(a.alt) .. ", the lowest " .. ft(w.lo) .. ")")
    -- 800 ft under it: level there, no climb (FMSPG p.227)
    a.alt = a.alt - 800
    local was = a.alt
    w = f.watch(200)
    T.check(w.cmdHi <= 0 and math.abs(a.alt - was) < 40, "800 ft under it: level, VNAV's V/S never up (" .. ft(was) .. " to " .. ft(a.alt) .. ")")
    -- back at it; EXIT HOLD: the descent resumed on the path once over
    -- the fix (FMSPG p.161)
    a.alt = 12000
    T.equal(R.hold_exit(st, 1), nil, "EXIT HOLD")
    f.key("key/execute")
    local out, dLo, dHi = false, 1e9, -1e9
    f.fly(3)  -- (the deviation from 800 ft under it gone: the path's next cycle)
    f.fly(400, function()
        if not R.is_hold(st.rte.legs[1]) then out = true return true end
        dLo, dHi = math.min(dLo, f.dev()), math.max(dHi, f.dev())
    end)
    T.check(out and st.rte.legs[1].fix and st.rte.legs[1].fix.ident == "ZZV", "the hold left over ALPHA: ZZV next")
    -- (2026-12-17) the exit's corner rounded before the fix (EXIT ARMED:
    -- the way back to it), the level the ceiling past it a while
    T.check(dLo > -50 and dHi < 50, string.format("EXIT ARMED back to the fix: on the path (%s to %s ft off it)", ft(dLo), ft(dHi)))
    T.near(f.dev(), 0, 50, "on the path there: " .. ft(f.dev()) .. " ft")
    w = f.watch(60)
    T.check(w.devLo > -50 and w.devHi < 50,
        string.format("the minute after it on the path: %s to %s ft off it (before: 280 ft over it 21 s on, the path down from the fix at once)", ft(w.devLo), ft(w.devHi)))
    T.check(a.alt < 12000 - 1000 and math.abs(f.dev()) < 100,
        string.format("a minute on: down the path (%s ft, %s ft off it)", ft(a.alt), ft(f.dev())))
    -- (2026-12-17) the legs passed in the descent marked by the glue's
    -- sequencing (des_seq: the predictions' behind_list, section 165's
    -- FMC-2b; the path bent by every constraint behind since section 211
    -- moves without them), ALPHA's AT 12,000 behind the airplane; a missed
    -- approach (the AFDS's G/A in the descent: FCOM p.1261-1262) clears
    -- them (the review's F1: before, a second descent's path took the first
    -- one's constraints behind it, 1,200 to 1,500 ft low)
    local marked, aLeg = 0, nil
    for _, l in ipairs(st.rte.passed) do
        if l.des_seq then marked = marked + 1 end
        if l.fix and l.fix.ident == "ALPHA" and l.proc == "STAR" and not R.is_hold(l) then aLeg = l end
    end
    T.check(aLeg and aLeg.des_seq and marked == 2, string.format("ALPHA and its hold passed in the descent marked by the glue (%d)", marked))
    local s = P.B747_fms_pred_input_last()
    local bl = s and s.behind_list
    T.check(bl and bl[1] and bl[1].con.kind == "AT" and bl[1].con.a == 12000 and bl[1].x < 0,
        string.format("the predictions: ALPHA's AT 12,000 behind (%s)", bl and bl[1] and string.format("%.1f NM", bl[1].x) or "none"))
    f.rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 1)
    f.fly(1)
    marked = 0
    for _, l in ipairs(st.rte.passed) do if l.des_seq then marked = marked + 1 end end
    T.equal(f.rt:get("laminar/B747/fms/vnav/phase"), 2, "G/A in the descent: the missed approach, its CRZ ALT 4,000 under the airplane (the cruise)")
    T.equal(marked, 0, "the descent's marks cleared")
end

-- 3. (2026-12-17) at the cruise altitude FL350 past the T/D with the MCP
-- not set down (VNAV ALT: the late descent), no hold: ALPHA passed marked
-- (the glue's sequencing past the T/D in the cruise, the review's F2: before,
-- not marked and dropped from behind the airplane at the next sequencing)
do
    local f = flight({alt = 12000, akind = ""}, nil, {alt = 35000, mcp = 35000, keep_alt = true, nohold = true})
    local P, st, R, a = f.P, f.st, f.R, f.a
    T.equal(f.rt:get("laminar/B747/fms/vnav/phase"), 2, "at FL350, the MCP there: the cruise")
    local td = P.B747_fms_vnav_td()
    T.check(td and td <= 0, "the T/D behind: " .. tostring(td))
    f.fly(900, function()
        return not (st.rte.legs[1].fix and st.rte.legs[1].fix.ident == "ALPHA")
    end)
    local aLeg = nil
    for _, l in ipairs(st.rte.passed) do
        if l.fix and l.fix.ident == "ALPHA" and l.proc == "STAR" then aLeg = l end
    end
    T.check(aLeg ~= nil and st.rte.legs[1].fix and st.rte.legs[1].fix.ident == "ZZV", "ALPHA passed: ZZV next")
    T.check(aLeg and aLeg.des_seq, "ALPHA passed past the T/D in the cruise: marked")
    T.near(a.alt, 35000, 50, "still at FL350: " .. ft(a.alt))
    T.equal(f.rt:get("laminar/B747/fms/vnav/phase"), 2, "still the cruise phase")
end

-- 2. the hold's TGT ALT 11000B (AT OR BELOW under the path's 11,859 at
-- ALPHA, the STAR's window 11,000-15,000 kept): its level 11,000
do
    local f = flight(nil, {alt = 11000, akind = "B"})
    local st, R, a = f.st, f.R, f.a
    T.equal(st.rte.legs[2].alt, 11000, "the hold's TGT ALT 11000B")
    -- (2026-12-17, §210) with it the descent's deceleration to its command
    -- speed at 11,000 ft before ALPHA (FMSPG p.225 (4-14)): VNAV's target
    -- the path's deceleration's from its start on
    local P = f.P
    local cmd11 = P.B747_fms_hold_cmd(st.rte.legs[2], P.B747_fms_gw_kg(), 11000)
    local dStart, casAt = nil, nil
    f.fly(900, function()
        local h = f.hold()
        if h and h.phase ~= "to" then return true end
        local c = f.rt:get("laminar/B747/fms/vnav/cas")
        local _, d = R.course(P.B747_fmc_lat(), P.B747_fmc_lon(), st.rte.legs[1].fix.lat, st.rte.legs[1].fix.lon)
        if not dStart and cmd11 and math.abs(c - cmd11) < 0.5 then dStart = d end
        casAt = c
    end)
    T.check(dStart and dStart > 1 and dStart < 30, string.format("(§210) VNAV's speed its command speed %.1f kt from %.1f NM before ALPHA", cmd11 or -1, dStart or -1))
    T.near(casAt or 0, cmd11 or -1, 0.5, "at ALPHA it")
    f.fly(30)
    local w = f.watch(800)
    T.check(w.loops >= 2, "two loops flown: " .. w.loops)
    T.near(w.lo, 11000, 40, "the lowest altitude, the entry's turn's sink: " .. ft(w.lo) .. " (2026-12-16's 10,753)")
    T.check(w.hi - w.lo < 40, "level, the turns' swings (s526: 18 ft): " .. ft(w.lo) .. " to " .. ft(w.hi))
    T.near(w.plo, 11000, 1, "VNAV's path level at the AT OR BELOW's 11,000: " .. ft(w.plo))
    T.check(w.phi - w.plo < 1, "the same all round")
    T.near(f.rt:get("laminar/B747/fms/vnav/alt"), 11000, 1, "the FMC altitude 11,000")
    T.near(f.rt:get("laminar/B747/fms/vnav/cas"), P.B747_fms_hold_cmd(st.rte.legs[1], P.B747_fms_gw_kg(), a.alt), 0.5,
        "(§210) in it its command speed at the altitude")
end

-- 4. (2026-12-18, §212) ALPHA without a constraint, the hold without a TGT
-- ALT: its level the path's at ALPHA, which moves with the wind (s526's
-- IRNMN in its window: about 30 ft a knot since section 211; here the
-- STAR's window at ALPHA holds the path at its 11,000). X-Plane's indicated wind in X-Plane's turns (s526, 2026-12-17:
-- from the turn's inside, 7.4 kt at 17 degrees of bank, 14.5 at 30) stays
-- out of the predictions: the FMC's measured wind is the IRUs' (X-Plane's
-- wind at the airplane, calm here). Before, the predictions took it in
-- their winds and their turns' speeds: s526's hold level at IRNMN 13,853
-- to 14,308 ft in two loops, VNAV PTH down to its lowest (FMSPG p.227: no
-- climb)
do
    local f = flight({akind = ""}, nil)
    local st, R, a, rt, P = f.st, f.R, f.a, f.rt, f.P
    local GW = "sim/cockpit2/gauges/indicators/"
    local kMax = 0
    -- X-Plane's indicated wind: from the turn's inside, 0.48 kt a degree of
    -- bank (s526's); the magnetic heading the true one here
    local function gauge()
        local kt = 0.48 * math.abs(a.bank)
        kMax = math.max(kMax, kt)
        rt:set("sim/flightmodel/position/mag_psi", a.hdg)
        rt:set(GW .. "wind_heading_deg_mag", (a.hdg + (a.bank >= 0 and 90 or -90)) % 360)
        rt:set(GW .. "wind_speed_kts", kt)
    end
    T.check(R.is_hold(st.rte.legs[2]), "HOLD AT ALPHA")
    T.check(not st.rte.legs[1].alt, "ALPHA without a constraint")
    f.fly(900, function()
        gauge()
        local h = f.hold()
        return h and h.phase ~= "to"
    end)
    T.check(f.hold() ~= nil and R.is_hold(st.rte.legs[1]), "the hold entered over ALPHA")
    f.fly(60, function() gauge() end)
    local lo, hi, alo, ahi, plo, phi = 1e9, -1e9, 1e9, -1e9, 1e9, -1e9
    f.fly(800, function()
        gauge()
        local v = rt:get("laminar/B747/fms/vnav/alt")
        lo, hi = math.min(lo, v), math.max(hi, v)
        alo, ahi = math.min(alo, a.alt), math.max(ahi, a.alt)
        local p = a.alt - f.dev()
        plo, phi = math.min(plo, p), math.max(phi, p)
    end)
    local h = f.hold()
    T.check(h and h.loops >= 2, "two loops flown: " .. (h and h.loops or -1))
    T.check(kMax > 8, string.format("X-Plane's indicated wind up to %.1f kt in the turns", kMax))
    T.check(lo > 3000 and hi < 16000, string.format("the FMC altitude the path's at ALPHA: %s to %s", ft(lo), ft(hi)))
    T.check(hi - lo < 1, string.format("the FMC altitude the same all round: %s to %s (s526 before: 13,853 to 14,308)", ft(lo), ft(hi)))
    T.check(phi - plo < 1, string.format("VNAV's path the same all round: %s to %s", ft(plo), ft(phi)))
    T.check(ahi - alo < 40, string.format("the airplane level: %s to %s", ft(alo), ft(ahi)))
    local s = P.B747_fms_pred_input_last()
    local u, v = s.field.vec(0, a.alt, "des")
    T.check(math.abs(u) < 1e-6 and math.abs(v) < 1e-6, string.format("the predictions' wind at the airplane the IRUs' calm (%.2f, %.2f)", u, v))
end

-- 5. (2026-12-18, §213) s526's entry: the hold at ALPHA without a
-- constraint, the STAR past it free (its level the idle path's at ALPHA,
-- about 10,650 ft), come down at 295 kt and about 2,100 fpm, the hold's
-- command speed taken on entry (224.5 kt: §210), the airplane's speed and
-- angle of attack moved (opts.spd) and VNAV's law from the VNAV mode model
-- (opts.mode). The hold's level the FMC altitude ahead of it (hold_lvl),
-- the AFDS capturing it on the way down (VNAV PTH, the ALT law) and
-- keeping it through the entry's turn and the deceleration (FCOM p.665:
-- the AFDS maintains the FMC altitude or the descent path; FMSPG p.227
-- (4-16): the FMC descends until reaching the hold's level). Before, flown
-- on the FMC's V/S alone (never up): the entry at about 1,000 fpm,
-- levelled in its turn about 60 ft under the level, then sinking at about
-- 45 fpm in the deceleration to 126 ft under it (s526 of 2026-12-18, at
-- 280 kt and 1,940 fpm: 228 ft)
do
    local f = flight({akind = ""}, nil, {spd = true, ias = 295, alt = 27000, free = true, mode = true})
    local st, R, a, rt, P = f.st, f.R, f.a, f.rt, f.P
    local V = "laminar/B747/fms/vnav/"
    T.check(R.is_hold(st.rte.legs[2]) and not st.rte.legs[1].alt, "HOLD AT ALPHA, ALPHA without a constraint")
    local function to_fix()
        local fx = st.rte.legs[1].fix
        local _, d = R.course(P.B747_fmc_lat(), P.B747_fmc_lon(), fx.lat, fx.lon)
        return d
    end
    local lvl20, hl20, capD, capAlt, vsIn = nil, nil, nil, nil, 0
    f.fly(900, function()
        local h = f.hold()
        if h and h.phase ~= "to" then return true end
        local d = to_fix()
        if not lvl20 and d < 20 then lvl20, hl20 = rt:get(V .. "alt"), rt:get(V .. "hold_lvl") end
        if not capD and a.vm.out.kind == "fmc" then capD, capAlt = d, a.alt end
        vsIn = math.min(vsIn, rt:get(V .. "vs"))
    end)
    T.check(f.hold() ~= nil and R.is_hold(st.rte.legs[1]), "the hold entered over ALPHA")
    T.check(vsIn < -1900, string.format("the descent into it at %.0f fpm (s526: 1,940)", vsIn))
    T.check(capD and capD > 1, string.format("(§213) its level captured before the fix: %.2f NM before it at %s ft", capD or -1, ft(capAlt or 0)))
    T.equal(a.vm.out.fma, 6, "(§213) VNAV PTH")
    T.equal(a.ai.vnav_law, "ALT", "(§213) on the ALT law")
    -- at the entry on the corner's rounding (path_blend's 30 s about the
    -- fix: about the V/S times 3.75 s over the level), the capture begun
    -- before the fix ending past it (at CAPTURE_G from 2,100 fpm about 29
    -- s); s526 of 2026-12-18 05:19: 119 ft over it at 727 fpm
    local eOver, eVs = a.alt - rt:get(V .. "alt"), a.vs
    T.check(eOver > -40 and eOver < 200, string.format("(§213) at the entry %.0f ft over its level (the corner's rounding)", eOver))
    T.check(eVs > -1000 and eVs < 300, string.format("(§213) at the entry %.0f fpm (the capture begun before the fix)", eVs))
    -- the entry's turn and the deceleration to the hold's command speed;
    -- its level the FMC altitude 5 s in (the old FMS's the next
    -- constraint's at the entry)
    local t0, lo, lo90, hi90, lvl = f.t, 1e9, 1e9, -1e9, nil
    f.fly(600, function()
        lo = math.min(lo, a.alt)
        if not lvl and f.t - t0 >= 5 then lvl = rt:get(V .. "alt") end
        if f.t - t0 > 90 then lo90, hi90 = math.min(lo90, a.alt), math.max(hi90, a.alt) end
    end)
    T.check(lvl > 9000 and lvl < 12000, "its level the path's at ALPHA: " .. ft(lvl))
    T.equal(hl20, 1, "(§213) 20 NM before the fix: hold_lvl")
    T.near(lvl20 or 0, lvl, 30, "(§213) the FMC altitude there its level: " .. ft(lvl20 or 0) .. " (before: the approach's 4,000)")
    T.check(lo > lvl - 30, string.format("(§213) the lowest after the entry %s ft, %.0f under its level (before: 126 under; s526 228)", ft(lo), lvl - lo))
    T.check(lo90 > lvl - 25 and hi90 < lvl + 25, string.format("(§213) from 90 s on within 25 ft of it: %s to %s", ft(lo90), ft(hi90)))
    T.near(a.ias, 224.5, 2, string.format("slowed to the hold's command speed: %.1f kt", a.ias))
    T.equal(a.vm.out.kind, "fmc", "(§213) the level held")
    -- EXIT HOLD: hold_lvl gone where the corner begins before the fix (the
    -- windows' half and the lead: about 1.6 NM at 270 kt), the descent on
    -- the path after it
    T.equal(R.hold_exit(st, 1), nil, "EXIT HOLD")
    f.key("key/execute")
    local goneD, out, tOut, dLo, dHi, lawAt = nil, false, nil, 1e9, -1e9, nil
    f.fly(1200, function()
        if not goneD and rt:get(V .. "hold_lvl") ~= 1 then goneD = to_fix() end
        if goneD and not lawAt and a.ai.vnav_law ~= "ALT" then lawAt = to_fix() end
        if goneD then dLo, dHi = math.min(dLo, f.dev()), math.max(dHi, f.dev()) end
        if not out and not R.is_hold(st.rte.legs[1]) then out, tOut = true, f.t end
        return out and f.t - tOut > 90
    end)
    T.check(goneD and goneD > 1.3 and goneD < 1.9, string.format("(§213) hold_lvl gone %.2f NM before the fix", goneD or -1))
    T.check(lawAt and goneD and math.abs(lawAt - goneD) < 0.1, "(§213) the level left there: the V/S law")
    T.check(out, "the hold left over ALPHA")
    T.check(dLo > -50 and dHi < 50, string.format("on the path from there to 90 s past the fix: %.0f to %+.0f ft", dLo, dHi))
end

-- 6. (2026-12-18, PROGRESS's next item 27) s526's exit: the path past the
-- hold the idle path at the descent speed (block 5's is shallow, about
-- -420 fpm, and slow, 224 to 240 kt, the speed transition's 240 kt at
-- 10,000 ft just under its level). Here the DES page's SPD TRANS deleted
-- (FCOM p.1392: the descent speed down to the approach), so the hold's
-- level (the idle path's at ALPHA) is higher and the airplane leaves it
-- accelerating from the hold's 224.5 kt to the descent speed on that idle
-- path, as s526 from 220 to 280 kt at -1,060 to -1,709 fpm; its angle of
-- attack from the lift (opts.cl: 6.5 to 2.4 degrees in s526's), the AFDS
-- given the dynamic pressure, the weight and the bank (notes/ATA-22.md
-- §81). This block guards the FMS's side of the exit (the hold's level and
-- hold_lvl, the path and the speed past it) through VNAV's law: on this
-- airplane the V/S law's command stays within its limits (the same +100
-- ft with §81's shift taken out), so §81 is tests/autopilot/
-- hold_exit_test.lua's. s526 of 2026-12-18 in X-Plane: 157 ft over the
-- path at the most (198 before §81; the scenario's limit 200)
do
    local f = flight({akind = ""}, nil, {spd = true, cl = true, ias = 295, alt = 27000, free = true, mode = true, no_trans = true})
    local st, R, a, rt, P = f.st, f.R, f.a, f.rt, f.P
    local V = "laminar/B747/fms/vnav/"
    T.check(R.is_hold(st.rte.legs[2]) and not st.rte.legs[1].alt, "(6) HOLD AT ALPHA, ALPHA without a constraint")
    T.check(P.getFMSData("desspdtransalt") == "-----", "(6) SPD TRANS deleted")
    f.fly(900, function()
        local h = f.hold()
        return h and h.phase ~= "to"
    end)
    T.check(f.hold() ~= nil and R.is_hold(st.rte.legs[1]), "(6) the hold entered over ALPHA")
    local t0, lvl = f.t, nil
    f.fly(420, function()
        if not lvl and f.t - t0 >= 5 then lvl = rt:get(V .. "alt") end
    end)
    T.check(lvl and lvl > 12000, string.format("(6) its level the idle path's at ALPHA, over block 5's: %s", ft(lvl or 0)))
    T.near(a.ias, 224.5, 2, string.format("(6) slowed to the hold's command speed: %.1f kt", a.ias))
    T.check(math.abs(a.alt - lvl) < 25, string.format("(6) level in the hold: %s ft", ft(a.alt)))
    T.equal(R.hold_exit(st, 1), nil, "(6) EXIT HOLD")
    f.key("key/execute")
    local goneD, out, tOut, dLo, dHi, iasHi, vsLo, cmdLo, aLo, aHi = nil, false, nil, 1e9, -1e9, 0, 0, 0, 1e9, -1e9
    f.fly(1200, function()
        if not goneD and rt:get(V .. "hold_lvl") ~= 1 then goneD = true end
        if goneD then
            dLo, dHi = math.min(dLo, f.dev()), math.max(dHi, f.dev())
            iasHi = math.max(iasHi, a.ias)
            vsLo = math.min(vsLo, a.vs)
            cmdLo = math.min(cmdLo, rt:get(V .. "vs"))
            local al = alpha_cl(a.ias, a.bank)
            aLo, aHi = math.min(aLo, al), math.max(aHi, al)
        end
        if not out and not R.is_hold(st.rte.legs[1]) then out, tOut = true, f.t end
        return out and f.t - tOut > 120
    end)
    T.check(out, "(6) the hold left over ALPHA")
    T.check(cmdLo < -1400, string.format("(6) the path past it steep: the FMC's V/S down to %.0f fpm (s526: -1,709)", cmdLo))
    T.check(iasHi > 270, string.format("(6) accelerated to the descent speed: %.1f kt (s526: 280)", iasHi))
    T.check(aHi - aLo > 3, string.format("(6) the angle of attack %.1f to %.1f degrees (s526: 6.5 to 2.4)", aHi, aLo))
    T.check(dHi < 150, string.format("(6) over the path at the most %+.0f ft (s526 in X-Plane: 157; the scenario's limit 200)", dHi))
    T.check(dLo > -60, string.format("(6) never far under it: %.0f ft", dLo))
end

T.done()
