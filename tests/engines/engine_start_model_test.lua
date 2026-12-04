-- Run from the repository root with LuaJIT: luajit tests/engines/engine_start_model_test.lua
-- The engine start model (plugins/xtlua/scripts/B747.40.xt.engines/
-- B747.40.engine_start_model.lua) against FCOM 7.13, 7.20, 7.40 (p.859-902)
-- and ATA70_80: manual and auto starts, the autostart's light-off, hot and
-- hung start checks, retries and aborts, in-flight starts, ignition and its
-- power, the engine fuel valve and the start messages. A stand-in engine
-- (N2, EGT, light-off) answers the starter, the fuel and the igniters.
local T = dofile("tests/lib/check.lua")("engine_start_model")
local S = dofile("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.engine_start_model.lua")

local DT = 0.1
-- the stand-in engine: the starter turns N2 at 0.85 %/s (as X-Plane's did in
-- s00), fuel and a powered igniter light it above 10 % N2, then it
-- accelerates to about 68 % idle; faults: no light-off, hot, hung
local function engine()
    return {n2 = 0, egt = 15, burning = false, fault = nil}
end
local function step(e, starter, fuel, igniter, dt)
    if fuel and e.burning then
        -- keeps burning
    elseif fuel and igniter and e.n2 > 10 and e.fault ~= "no_light" then
        e.burning = true
    elseif not fuel then
        e.burning = false
    end
    if e.burning then
        local target = (e.fault == "hung") and 40 or 68
        local rate = e.n2 < 50 and 1.2 or 0.6
        if e.n2 < target then e.n2 = math.min(target, e.n2 + rate * dt) end
        local egt_target = (e.fault == "hot") and 800 or ((e.n2 < 50) and 480 or 320)
        e.egt = e.egt + (egt_target - e.egt) * math.min(1, dt / 3)
    else
        if starter then e.n2 = math.min(30, e.n2 + 0.85 * dt)
        else e.n2 = math.max(0, e.n2 - 1.0 * dt) end
        e.egt = e.egt + (15 - e.egt) * math.min(1, dt / 10)
    end
end

-- powered on the ground, PW unless told
local function setup(kind)
    local s, inp = S.new(), S.inputs()
    inp.type = kind or "PW"
    inp.ac1, inp.ac3, inp.ac_stby, inp.main_bat, inp.apu_bat = true, true, true, true, true
    return s, inp
end
-- run engine 1 for some seconds; the start valve follows its command (a
-- bleed system with enough air) unless told
local function run(s, inp, e, seconds, valve_stuck)
    local out
    for _ = 1, math.floor(seconds / DT + 0.5) do
        out = S.update(s, inp, DT)
        local o = out.eng[1]
        if valve_stuck ~= nil then inp.start_valve[1] = valve_stuck else inp.start_valve[1] = o.start_cmd end
        if o.release_start_sw then inp.start_sw[1] = false end
        step(e, o.starter, o.fuel, o.ignition, DT)
        inp.n2[1], inp.egt[1], inp.burning[1] = e.n2, e.egt, e.burning
        inp.spar_valve[1] = inp.fuel_control[1] and 1 or 0
    end
    return out
end

-- manual start, AUTOSTART OFF (FCOM p.882, p.185): START pulled motors; RUN
-- at the fuel-on speed gives fuel and an igniter; 50 % cuts the starter out
do
    local s, inp = setup("PW")
    inp.autostart = false
    inp.auto_sel = S.AUTO_1
    local e = engine()
    inp.start_sw[1] = true
    local out = run(s, inp, e, 10)
    T.check(out.eng[1].start_cmd and out.eng[1].starter, "manual: START pulled opens the start valve, the starter turns")
    T.check(not out.eng[1].fuel and not out.eng[1].ignition, "manual: no fuel or ignition before RUN")
    T.check(out.msg.autostart_off, "AUTOSTART OFF: >AUTOSTART OFF (109, FCOM p.899)")
    run(s, inp, e, 14)                                -- about 20 % N2
    inp.fuel_control[1] = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].fuel and out.eng[1].ignition, "manual: RUN gives fuel and ignition")
    T.check(out.eng[1].igniter1 and not out.eng[1].igniter2, "manual, AUTOSTART OFF, AUTO IGNITION 1: igniter 1 only")
    out = run(s, inp, e, 30)
    T.check(e.n2 > 50 and not inp.start_sw[1], "manual: the START switch drops at 50 % N2")
    T.check(not out.eng[1].starter and not out.eng[1].start_cmd, "manual: start valve and starter off after the cutout")
    T.check(not out.eng[1].ignition, "manual: the start ignition ends at the cutout")
    out = run(s, inp, e, 40)
    T.equal(out.eng[1].phase, S.OFF, "manual: the start ends at idle")
    T.check(out.eng[1].fuel, "manual: fuel stays on")
    for _, k in ipairs({"start_vlv", "starter_cutout", "fuel_vlv", "autostart", "fail", "shutdown"}) do
        T.check(not out.msg[k][1], "manual: no " .. k .. " message")
    end
end

-- ENG AUTOSTART with AUTOSTART OFF: RUN below the fuel-on speed (FCOM p.899)
do
    local s, inp = setup("PW")
    inp.autostart = false
    local e = engine()
    inp.start_sw[1] = true
    run(s, inp, e, 5)                                 -- about 4 % N2
    inp.fuel_control[1] = true
    local out = run(s, inp, e, 1)
    T.check(out.msg.autostart[1], "AUTOSTART OFF and RUN below the fuel-on N2: ENG 1 AUTOSTART")
end

-- autostart (FCOM p.879): START arms, RUN starts; the EEC motors, puts fuel
-- and ignition on at the fuel-on speed, cuts out at 50 % and ends at idle
for _, kind in ipairs({"GE", "PW"}) do
    local s, inp = setup(kind)
    local e = engine()
    inp.start_sw[1] = true
    local out = run(s, inp, e, 3)
    T.check(not out.eng[1].start_cmd, kind .. " autostart: START alone only arms (no valve before RUN)")
    inp.fuel_control[1] = true
    out = run(s, inp, e, 2)
    T.check(out.eng[1].start_cmd and out.eng[1].phase == S.MOTOR, kind .. " autostart: RUN opens the start valve, motoring")
    T.check(not out.eng[1].fuel and not out.eng[1].ignition, kind .. " autostart: no fuel while motoring")
    T.equal(out.eng[1].fuel_valve, 1, kind .. " autostart: the engine fuel valve (HPSOV) opens with RUN")
    out = run(s, inp, e, S.FUEL_ON_N2[kind] / 0.85 - 1)
    T.check(out.eng[1].fuel and out.eng[1].ignition, kind .. " autostart: fuel and ignition at " .. S.FUEL_ON_N2[kind] .. " % N2")
    out = run(s, inp, e, 40)
    T.check(not inp.start_sw[1] and not out.eng[1].start_cmd, kind .. " autostart: cutout at 50 % N2")
    T.check(not out.eng[1].ignition, kind .. " autostart: the start ignition ends at the cutout (FCOM p.879)")
    out = run(s, inp, e, 40)
    T.equal(out.eng[1].phase, S.OFF, kind .. " autostart: complete at idle")
    T.check(out.eng[1].fuel and not out.msg.autostart[1], kind .. " autostart: running, no ENG AUTOSTART")
    T.check(not out.msg.autostart_off, kind .. " autostart: no >AUTOSTART OFF with the switch ON")
end

-- no light-off: 30 s motoring and a retry with both igniters; GE gives up
-- after 3 tries (motoring 30 s, then the valves close), 109 after 2 without
-- motoring (FCOM p.880-881)
for _, kind in ipairs({"GE", "PW"}) do
    local s, inp = setup(kind)
    local e = engine()
    e.fault = "no_light"
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, S.FUEL_ON_N2[kind] / 0.85 + S.LIGHT_OFF_S[kind][1] + 1)
    T.equal(out.eng[1].phase, S.DRY, kind .. " no light-off: dry motoring after the first window")
    T.check(not out.eng[1].fuel and not out.eng[1].ignition and out.eng[1].starter, kind .. " no light-off: fuel and ignition off, still motoring")
    out = run(s, inp, e, S.DRY_MOTOR_S + 1)
    T.check(out.eng[1].phase == S.LIGHT and out.eng[1].igniter1 and out.eng[1].igniter2, kind .. " no light-off: retry with both igniters")
    out = run(s, inp, e, 200)
    T.equal(out.eng[1].phase, S.ABORTED, kind .. " no light-off: aborted after " .. S.ATTEMPTS[kind] .. " tries")
    T.check(not inp.start_sw[1] and not out.eng[1].start_cmd and not out.eng[1].fuel, kind .. " abort: START released, valve closed, no fuel")
    T.check(out.msg.autostart[1], kind .. " abort: ENG 1 AUTOSTART (caution)")
    inp.fuel_control[1] = false
    out = run(s, inp, e, 1)
    T.check(not out.msg.autostart[1] and out.eng[1].phase == S.OFF, kind .. " abort: CUTOFF clears it")
end

-- hot start before the cutout: GE cuts the fuel and puts it back, 3 tries;
-- 109 motors 30 s and retries, 2 tries (FCOM p.880-881)
do
    local s, inp = setup("GE")
    local e = engine()
    e.fault = "hot"
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out
    local saw_dry, saw_retry = false, false
    for _ = 1, 600 do
        out = run(s, inp, e, 0.1)
        if out.eng[1].phase == S.DRY and out.eng[1].attempt == 2 then saw_dry = true end
        if out.eng[1].attempt == 2 and out.eng[1].phase == S.LIGHT then saw_retry = true end
        if out.eng[1].phase == S.ABORTED then break end
    end
    T.check(saw_dry and saw_retry, "GE hot start: fuel cut briefly and put back")
    T.check(out.msg.autostart[1], "GE hot start: aborted after 3 tries, ENG 1 AUTOSTART")
end
-- (2026-12-04, N19-ENG-24) the P&W's hot start: 520 °C and still rising
-- (PW_PPM p.502), or its start limit 535 °C; the GE's 725 °C at any rate
T.equal(S.hot_egt("PW"), 520, "P&W hot start at 520 °C (PW_PPM p.502)")
T.equal(S.hot_egt("RR"), 520, "RR as P&W")
T.equal(S.hot_egt("GE"), 725, "GE hot start at 725 °C (the start limit less the margin, as before)")
do
    -- an autostart past the light-off, then the EGT given frame by frame
    local function accel(kind)
        local s, inp = setup(kind)
        local e = engine()
        inp.start_sw[1], inp.fuel_control[1] = true, true
        local out
        for _ = 1, 400 do
            out = run(s, inp, e, 0.1)
            if out.eng[1].phase == S.ACCEL then break end
        end
        return s, inp, out
    end
    local function egts(s, inp, list)
        local out
        for _, v in ipairs(list) do
            inp.n2[1] = inp.n2[1] + 0.1           -- accelerating (not hung)
            inp.egt[1] = v
            out = S.update(s, inp, 0.1)
        end
        return out
    end
    local s, inp, out = accel("PW")
    T.equal(out.eng[1].phase, S.ACCEL, "P&W autostart: accelerating")
    out = egts(s, inp, {500, 510, 519, 519})
    T.equal(out.eng[1].phase, S.ACCEL, "P&W, rising to 519 °C: no hot start")
    out = egts(s, inp, {521})
    T.equal(out.eng[1].phase, S.DRY, "P&W, 521 °C and rising: hot start, the fuel off and motoring")
    T.equal(out.eng[1].attempt, 2, "P&W hot start: the second try after the motoring")
    -- the EGT read twice (no new value that frame) is still rising
    s, inp, out = accel("PW")
    out = egts(s, inp, {515, 515, 520})
    T.equal(out.eng[1].phase, S.DRY, "P&W, 515 read twice, then 520: still rising, hot start")
    -- the GE: at any rate
    s, inp, out = accel("GE")
    out = egts(s, inp, {700, 726})
    T.equal(out.eng[1].phase, S.DRY, "GE, 726 °C: hot start")
    -- the P&W's normal start (the stand-in's peak 480 °C): no hot start
    local s2, inp2 = setup("PW")
    local e2 = engine()
    inp2.start_sw[1], inp2.fuel_control[1] = true, true
    local o2 = run(s2, inp2, e2, 120)
    T.check(e2.n2 > 60 and o2.eng[1].attempt == 1 and not o2.msg.autostart[1], "P&W normal autostart: one try, no hot start")
end
do
    local s, inp = setup("PW")
    local e = engine()
    e.fault = "hung"
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, 100)
    T.equal(out.eng[1].phase, S.ABORTED, "109 hung start: aborted at once (no motoring, no retry)")
    T.equal(out.eng[1].attempt, 1, "109 hung start: one try only")
end

-- in the air the autostart never aborts: a hung start gets the fuel cut and
-- put back, and goes on until idle or CUTOFF (FCOM p.881)
do
    local s, inp = setup("GE")
    inp.on_ground = false
    local e = engine()
    e.fault = "hung"
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, 300)
    T.check(out.eng[1].phase ~= S.ABORTED and not out.msg.autostart[1], "in-flight start: no abort, no ENG AUTOSTART")
    T.check(out.eng[1].igniter1 and out.eng[1].igniter2 or out.eng[1].phase == S.DRY, "in-flight start: both igniters")
    T.check(out.msg.fail[1], "in-flight start below 52 % N2: ENG 1 FAIL (caution)")
    -- (the FMC's step 9h3) the engine inoperative for the FMC, the AFDS and
    -- the A/T: below the ENG FAIL speed, on the ground too
    T.check(out.eng[1].inop, "below 52 % N2: inoperative")
    inp.n2[1], inp.burning[1] = 80, true
    out = S.update(s, inp, 0.1)
    T.check(not out.eng[1].inop, "80 % N2: not inoperative")
    inp.on_ground = true
    inp.n2[1], inp.burning[1] = 20, false
    out = S.update(s, inp, 0.1)
    T.check(out.eng[1].inop and not out.msg.fail[1], "on the ground at 20 % N2: inoperative (ENG FAIL inhibited there)")
end

-- ignition conditions and power (FCOM p.862-864, p.882-883)
do
    local s, inp = setup("PW")
    inp.fuel_control[1] = true
    local e = engine()
    e.n2, e.burning = 68, true
    inp.n2[1], inp.burning[1] = 68, true
    local out = run(s, inp, e, 1)
    T.check(not out.eng[1].ignition, "running: no ignition without a condition")
    inp.con = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].ignition and out.msg.con_memo, "CON ON: ignition, CON IGNITION ON memo")
    inp.con = false
    inp.flaps_out = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].ignition, "TE flaps out of UP: ignition")
    inp.flaps_out = false
    inp.nai[1] = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].ignition and not out.eng[2].ignition, "NAI 1 ON: ignition on engine 1 only (engine 2 is CUTOFF)")
    inp.nai[1] = false
    inp.con = true
    inp.ac1, inp.ac3, inp.ac_stby = false, false, false
    out = run(s, inp, e, 1)
    T.check(not out.eng[1].ignition and out.msg.eng_ignition and not out.msg.con_memo, "CON ON without power: ENG IGNITION, no memo")
    inp.ac_stby = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].igniter1 and not out.eng[1].igniter2, "PW, no AC, STBY NORM: the standby feeds igniter 1")
    inp.type = "GE"
    out = run(s, inp, e, 1)
    T.check(out.eng[1].igniter1 and out.eng[1].igniter2, "GE, no AC, STBY NORM: the standby feeds both igniters")
    inp.type = "PW"
    inp.con = false
    inp.ac1, inp.ac3 = true, true
    inp.stby_sel = S.STBY_2
    out = run(s, inp, e, 1)
    T.check(out.eng[1].igniter2 and out.msg.stby_memo, "STBY 2: igniter 2 continuously, STBY IGNITION ON memo")
    inp.fuel_control[1] = false
    out = run(s, inp, e, 1)
    T.check(not out.eng[1].ignition, "CUTOFF: no ignition at all")
end

-- the engine fuel valve: RUN and the fire switch in, on the main battery bus
-- and latching; FUEL VLV after 5 s in disagreement (FCOM p.860, p.886, p.900)
do
    local s, inp = setup("PW")
    inp.autostart = false
    local e = engine()
    inp.fuel_control[1] = true
    local out = run(s, inp, e, 1)
    T.equal(out.eng[1].fuel_valve, 1, "fuel valve open with RUN")
    inp.main_bat = false
    inp.fuel_control[1] = false
    out = run(s, inp, e, 1)
    T.equal(out.eng[1].fuel_valve, 1, "no main battery bus: the valve stays open")
    out = run(s, inp, e, 5)
    T.check(out.msg.fuel_vlv[1], "valve not closing: ENG 1 FUEL VLV after 5 s")
    inp.main_bat, inp.fuel_control[1] = true, true
    run(s, inp, e, 1)
    inp.fire_out[1] = true
    out = run(s, inp, e, 1)
    T.equal(out.eng[1].fuel_valve, 0, "fire switch: fuel valve closed")
end

-- start valve messages (FCOM p.902; CF6: ATA70_80 p.558-559; (2026-12-04,
-- N19-ENG-18) P&W: PW_PPM p.523)
do
    -- the valve not opening: P&W 5 s, GE 8 s
    local s, inp = setup("PW")
    inp.autostart = false
    local e = engine()
    inp.start_sw[1] = true
    local out = run(s, inp, e, 4.8, false)        -- no air: the valve stays closed
    T.check(not out.msg.start_vlv[1], "P&W, start valve not opening: no ENG 1 START VLV at 4.8 s")
    out = run(s, inp, e, 0.4, false)
    T.check(out.msg.start_vlv[1], "P&W: ENG 1 START VLV after 5 s")
    local sg, inpg = setup("GE")
    inpg.autostart = false
    local eg = engine()
    inpg.start_sw[1] = true
    out = run(sg, inpg, eg, 7.8, false)
    T.check(not out.msg.start_vlv[1], "GE: no ENG 1 START VLV at 7.8 s")
    out = run(sg, inpg, eg, 0.4, false)
    T.check(out.msg.start_vlv[1], "GE: ENG 1 START VLV after 8 s")

    -- the valve stuck open above the cutout speed: STARTER CUTOUT after 5 s;
    -- on the ground it keeps ENG START VLV off for 20 s
    local function stuck_open(kind, n2, on_ground)
        local s2, inp2 = setup(kind)
        inp2.autostart = false
        inp2.on_ground = on_ground
        local e2 = engine()
        e2.n2, e2.burning = n2, true
        inp2.fuel_control[1] = true
        inp2.n2[1], inp2.burning[1] = n2, true
        return s2, inp2, e2
    end
    local s2, inp2, e2 = stuck_open("PW", 60, true)
    out = run(s2, inp2, e2, 4.8, true)
    T.check(not out.msg.starter_cutout[1], "P&W, valve stuck open: no STARTER CUTOUT at 4.8 s")
    out = run(s2, inp2, e2, 0.4, true)
    T.check(out.msg.starter_cutout[1], "P&W, valve stuck open: STARTER CUTOUT 1 after 5 s")
    T.check(not out.msg.start_vlv[1], "on the ground: ENG 1 START VLV inhibited by STARTER CUTOUT")
    out = run(s2, inp2, e2, 19.6, true)
    T.check(not out.msg.start_vlv[1], "still inhibited 19.8 s after STARTER CUTOUT")
    out = run(s2, inp2, e2, 0.4, true)
    T.check(out.msg.start_vlv[1] and out.msg.starter_cutout[1], "20 s after STARTER CUTOUT: ENG 1 START VLV too")
    s2, inp2, e2 = stuck_open("PW", 60, false)
    out = run(s2, inp2, e2, 5.2, true)
    T.check(out.msg.starter_cutout[1] and out.msg.start_vlv[1], "in the air: both at once (the inhibit is on the ground only)")
    -- 53 % N2: above the P&W's 52 %, under the CF6's 54 %
    s2, inp2, e2 = stuck_open("PW", 53, true)
    out = run(s2, inp2, e2, 5.2, true)
    T.check(out.msg.starter_cutout[1], "P&W, stuck open at 53 % N2: STARTER CUTOUT (52 %)")
    s2, inp2, e2 = stuck_open("RR", 53, true)
    out = run(s2, inp2, e2, 5.2, true)
    T.check(out.msg.starter_cutout[1], "RR as P&W: STARTER CUTOUT at 53 % N2")
    s2, inp2, e2 = stuck_open("GE", 53, true)
    out = run(s2, inp2, e2, 6, true)
    T.check(not out.msg.starter_cutout[1], "GE, stuck open at 53 % N2: no STARTER CUTOUT (54 %)")
    s2, inp2, e2 = stuck_open("GE", 60, true)
    out = run(s2, inp2, e2, 5.2, true)
    T.check(out.msg.starter_cutout[1], "GE, stuck open at 60 % N2: STARTER CUTOUT after 5 s")
    -- P&W: the start relay still closed (the START switch still in) above
    -- 52 %, the valve closed (PW_PPM p.523); the GE's message is the valve's only
    for _, kind in ipairs({"PW", "GE"}) do
        local s3, inp3 = setup(kind)
        inp3.autostart = false
        inp3.fuel_control[1] = true
        inp3.n2[1], inp3.burning[1] = 60, true
        for _ = 1, 52 do
            inp3.start_sw[1] = true             -- held in: the switch does not drop
            out = S.update(s3, inp3, DT)
        end
        if kind == "PW" then
            T.check(out.msg.starter_cutout[1], "P&W: START switch held in above 52 %: STARTER CUTOUT after 5 s")
        else
            T.check(not out.msg.starter_cutout[1], "GE: START switch held in, valve closed: no STARTER CUTOUT")
        end
    end
    -- a normal start: neither message
    local s4, inp4 = setup("PW")
    inp4.autostart = false
    local e4 = engine()
    inp4.start_sw[1] = true
    run(s4, inp4, e4, 24)
    inp4.fuel_control[1] = true
    out = run(s4, inp4, e4, 60)
    T.check(e4.n2 > 60 and not out.msg.starter_cutout[1] and not out.msg.start_vlv[1],
        "P&W normal start: no STARTER CUTOUT or ENG START VLV")
end

-- the START switch hold-in solenoid needs the APU battery bus (ATA70_80 p.554)
do
    local s, inp = setup("PW")
    inp.apu_bat = false
    local e = engine()
    inp.start_sw[1] = true
    local out = S.update(s, inp, DT)
    T.check(out.eng[1].release_start_sw, "no APU battery bus: the START switch does not stay out")
end

-- >ENG SHUTDOWN in the air with CUTOFF; 405 has no autostart (FCOM p.861, p.902)
do
    local s, inp = setup("PW")
    inp.on_ground = false
    local out = S.update(s, inp, DT)
    T.check(out.msg.shutdown[1], "air, CUTOFF: >ENG 1 SHUTDOWN")
    inp.on_ground = true
    out = S.update(s, inp, DT)
    -- (2026-11-12 review SF-3) on the ground too (FCOM p.902, p.1586-1587;
    -- ATA70_80 p.230); before, not on the ground (an estimate)
    T.check(out.msg.shutdown[1], "ground, CUTOFF: >ENG 1 SHUTDOWN too")
    inp.fuel_control[1] = true
    out = S.update(s, inp, DT)
    T.check(not out.msg.shutdown[1], "ground, RUN: no >ENG 1 SHUTDOWN")
    inp.fuel_control[1] = false
    inp.autostart_installed, inp.autostart = false, false
    out = S.update(s, inp, DT)
    T.check(not out.msg.autostart_off, "405 (no autostart): no >AUTOSTART OFF")
end

-- ======== (2026-11-10) the failure window's igniter failures
-- (laminar/B747/engines/fail/igniter, inp.ign_fail1/2): a failed igniter
-- does not fire, so X-Plane's ignition (o.ignition) comes only from a
-- working one; igniter1/igniter2 stay the selected and powered ones. With
-- one igniter selected for a ground start (AUTO IGNITION 1 or 2, GE SINGLE)
-- and that one failed, no light-off: the autostart's no EGT rise, 30 s of
-- motoring and the retry with both igniters (FCOM p.880-881 (7.20.10-11),
-- p.863 (7.13.5))

-- one start of engine 1 (START and RUN together), to its end or the abort;
-- the try it lit on, and for each try the igniters selected while it waited
-- for the light-off ("1", "2" or "12")
local function autostart_once(s, inp, e, seconds)
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out, lit_attempt
    local tries = {}
    for _ = 1, math.floor(seconds / DT + 0.5) do
        out = run(s, inp, e, DT)
        local o = out.eng[1]
        if e.burning and not lit_attempt then lit_attempt = o.attempt end
        if o.phase == S.LIGHT then
            tries[o.attempt] = (o.igniter1 and "1" or "") .. (o.igniter2 and "2" or "")
        end
        if o.phase == S.ABORTED or (o.phase == S.OFF and e.burning) then break end
    end
    return out, lit_attempt, tries
end
-- CUTOFF and spooled down
local function shut_down(s, inp, e)
    inp.fuel_control[1] = false
    run(s, inp, e, 80)
end

-- 109, AUTO IGNITION 1 with the autostart: the EEC alternates the igniters
-- every ground start (FCOM p.863), igniter 1 on the first (2026-11-10:
-- before, igniter 2 on the first, e.starts counted with the start under way)
do
    local s, inp = setup("PW")
    inp.auto_sel = S.AUTO_1
    inp.ign_fail1[1] = true
    local e = engine()
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, S.FUEL_ON_N2.PW / 0.85 + 1)
    local o = out.eng[1]
    T.check(o.phase == S.LIGHT and o.fuel and o.igniter1 and not o.igniter2 and not o.ignition and not e.burning,
        "109 SINGLE, igniter 1 failed: the first ground start selects igniter 1, fuel on, no spark, no light-off")
    out = run(s, inp, e, S.LIGHT_OFF_S.PW[1])
    o = out.eng[1]
    T.check(o.phase == S.DRY and not o.fuel and not o.ignition and o.starter and not e.burning,
        "109 SINGLE, igniter 1 failed: no light-off in 20 s, fuel and ignition off, motoring")
    out = run(s, inp, e, S.DRY_MOTOR_S - 1)
    T.check(out.eng[1].phase == S.DRY and not e.burning, "109 SINGLE, igniter 1 failed: still motoring after 29 s")
    out = run(s, inp, e, 2)
    o = out.eng[1]
    T.check(o.attempt == 2 and o.igniter1 and o.igniter2 and o.ignition and e.burning,
        "109 SINGLE, igniter 1 failed: after 30 s of motoring the retry with both igniters lights (igniter 2)")
    out = run(s, inp, e, 80)
    T.check(out.eng[1].phase == S.OFF and e.burning and not out.msg.autostart[1],
        "109 SINGLE, igniter 1 failed: the start completes at idle, no ENG AUTOSTART")
    shut_down(s, inp, e)
    local lit
    out, lit = autostart_once(s, inp, e, 150)
    T.check(out.eng[1].phase == S.OFF and e.burning and lit == 1,
        "109 SINGLE, igniter 1 failed: the second ground start (igniter 2) lights on the first try")
end
-- 109, AUTO IGNITION 1, igniter 2 failed: the first ground start (igniter 1)
-- lights on the first try
do
    local s, inp = setup("PW")
    inp.auto_sel = S.AUTO_1
    inp.ign_fail2[1] = true
    local e = engine()
    local out, lit = autostart_once(s, inp, e, 200)
    T.check(out.eng[1].phase == S.OFF and e.burning and lit == 1 and not out.msg.autostart[1],
        "109 SINGLE, igniter 2 failed: the first ground start (igniter 1) lights on the first try, completes")
end
-- both igniters of engine 1 failed: no light-off on either try; 109 aborts
-- after 2 without motoring, GE after 3 with 30 s of motoring; ENG 1
-- AUTOSTART (caution, FCOM p.899)
for _, kind in ipairs({"PW", "GE"}) do
    local s, inp = setup(kind)
    inp.auto_sel = S.AUTO_1
    inp.ign_fail1[1], inp.ign_fail2[1] = true, true
    local e = engine()
    local out, lit, tries = autostart_once(s, inp, e, 400)
    local o = out.eng[1]
    T.check(o.phase == S.ABORTED and o.attempt == S.ATTEMPTS[kind] and not lit and not e.burning,
        kind .. " both igniters failed: aborted after " .. S.ATTEMPTS[kind] .. " tries, never lit")
    local first = "1"
    T.check(#tries == S.ATTEMPTS[kind] and tries[1] == first and tries[2] == "12" and (tries[3] or "12") == "12",
        kind .. " both igniters failed: the first try on igniter " .. first .. ", the retries on both (" .. table.concat(tries, ", ") .. ")")
    T.check(out.msg.autostart[1], kind .. " both igniters failed: ENG 1 AUTOSTART")
    T.check(not o.fuel and not o.start_cmd and not inp.start_sw[1], kind .. " both igniters failed: fuel and start air off, START released")
    local n2 = e.n2
    run(s, inp, e, 5)
    T.check(e.n2 < n2 - 3, string.format("%s both igniters failed: no motoring after the abort (N2 %.1f to %.1f)", kind, n2, e.n2))
end
-- GE SINGLE (AUTO IGNITION 1 or 2): the EEC alternates after every second
-- ground start (FCOM p.863), igniter 1 on the first; igniter 1 failed
do
    local s, inp = setup("GE")
    inp.auto_sel = S.AUTO_1
    inp.ign_fail1[1] = true
    local e = engine()
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, S.FUEL_ON_N2.GE / 0.85 + 1)
    local o = out.eng[1]
    T.check(o.phase == S.LIGHT and o.igniter1 and not o.igniter2 and not o.ignition and not e.burning,
        "GE SINGLE, igniter 1 failed: the first ground start on igniter 1, no light-off")
    out = run(s, inp, e, S.LIGHT_OFF_S.GE[1] + S.DRY_MOTOR_S + 1)
    o = out.eng[1]
    T.check(o.attempt == 2 and o.igniter1 and o.igniter2 and e.burning,
        "GE SINGLE, igniter 1 failed: 20 s, 30 s of motoring, the retry with both igniters lights")
    out = run(s, inp, e, 80)
    T.check(out.eng[1].phase == S.OFF and e.burning and not out.msg.autostart[1], "GE SINGLE, igniter 1 failed: the start completes")
end
-- manual start (AUTOSTART OFF), AUTO IGNITION 1, igniter 1 failed: RUN gives
-- fuel and selects igniter 1, nothing lights, the EGT stays at the outside
-- air's (the crew's abort: no EGT rise in 20 s, FCOM p.185 (SP.7.3)); the
-- selector to 2 lights it
do
    local s, inp = setup("PW")
    inp.autostart = false
    inp.auto_sel = S.AUTO_1
    inp.ign_fail1[1] = true
    local e = engine()
    inp.start_sw[1] = true
    run(s, inp, e, 40)                                -- the maximum motoring, 30 %
    inp.fuel_control[1] = true
    local out = run(s, inp, e, 30)
    local o = out.eng[1]
    T.check(o.fuel and o.igniter1 and not o.igniter2 and not o.ignition and not e.burning,
        "manual, igniter 1 failed and selected: fuel on, no spark, no light-off in 30 s")
    T.near(e.egt, 15, 0.01, "manual, igniter 1 failed: the EGT stays at the outside air's")
    T.check(not out.msg.autostart[1] and o.phase == S.LIGHT, "manual, igniter 1 failed: no message, the model waits (the crew's abort)")
    inp.auto_sel = S.AUTO_2
    out = run(s, inp, e, 1)
    T.check(out.eng[1].igniter2 and out.eng[1].ignition and e.burning, "manual, igniter 1 failed: AUTO IGNITION 2 lights it")
end
-- ENG IGNITION watches the selection and the power, not the plugs: CON ON
-- with both igniters failed, no ignition reaches X-Plane, and no message
-- (FCOM p.900; estimate); the CON IGNITION ON memo stays
do
    local s, inp = setup("PW")
    inp.fuel_control[1] = true
    local e = engine()
    e.n2, e.burning = 68, true
    inp.n2[1], inp.burning[1] = 68, true
    inp.con = true
    inp.ign_fail1[1], inp.ign_fail2[1] = true, true
    local out = run(s, inp, e, 1)
    local o = out.eng[1]
    T.check(o.igniter1 and o.igniter2 and not o.ignition, "CON ON, both igniters failed: selected and powered, none firing")
    T.check(not out.msg.eng_ignition and out.msg.con_memo, "CON ON, both igniters failed: no ENG IGNITION, the CON IGNITION ON memo")
    inp.ign_fail2[1] = false
    out = run(s, inp, e, 1)
    T.check(out.eng[1].ignition, "CON ON, igniter 1 failed: igniter 2 fires")
end

-- (2026-12-04, N19-FAIL-01) the failure window's engine fuel valve stuck
-- where it is. Stuck closed at CUTOFF: an autostart gets no fuel (the fuel
-- needs all three valves, FCOM p.886), no light-off, the autostart gives up
-- (ENG 1 AUTOSTART); ENG 1 FUEL VLV 5 s after RUN (FCOM p.900, ATA70_80
-- p.168)
do
    local s, inp = setup("PW")
    local e = engine()
    run(s, inp, e, 1)
    inp.fuel_valve_fail[1] = true
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, 4.9)
    T.check(out.eng[1].fuel_valve == 0 and not out.msg.fuel_vlv[1], "fuel valve 1 stuck closed, RUN: closed, no ENG 1 FUEL VLV at 4.9 s")
    out = run(s, inp, e, 0.2)
    T.check(out.msg.fuel_vlv[1], "fuel valve 1 stuck closed, RUN: ENG 1 FUEL VLV after 5 s")
    out = run(s, inp, e, S.FUEL_ON_N2.PW / 0.85)
    T.check(out.eng[1].phase == S.LIGHT and out.eng[1].ignition and not out.eng[1].fuel,
        "fuel valve 1 stuck closed: the autostart's fuel-on, ignition, but no fuel")
    out = run(s, inp, e, S.LIGHT_OFF_S.PW[1] + S.DRY_MOTOR_S + S.LIGHT_OFF_S.PW[2] + 1)
    T.check(not e.burning and out.msg.autostart[1], "fuel valve 1 stuck closed: no light-off, ENG 1 AUTOSTART")
    inp.fuel_control[1] = false
    out = run(s, inp, e, 0.2)
    T.check(not out.msg.fuel_vlv[1], "CUTOFF: the stuck closed valve where commanded, no ENG 1 FUEL VLV")
    inp.fuel_valve_fail[1] = false
    inp.fuel_control[1] = true
    out = run(s, inp, e, 0.2)
    T.equal(out.eng[1].fuel_valve, 1, "repaired: RUN opens the fuel valve")
end
-- stuck open with the engine running: CUTOFF still stops the fuel (the
-- metering and spar valves close: FCOM p.886), the valve stays open, ENG 1
-- FUEL VLV after 5 s; the fire switch does not close it either; repaired, it
-- closes and the message goes
do
    local s, inp = setup("PW")
    inp.fuel_control[1] = true
    local e = engine()
    e.n2, e.burning, e.egt = 68, true, 320
    inp.n2[1], inp.burning[1] = 68, true
    run(s, inp, e, 1)
    inp.fuel_valve_fail[1] = true
    inp.fuel_control[1] = false
    local out = run(s, inp, e, 1)
    T.check(out.eng[1].fuel_valve == 1 and not out.eng[1].fuel and not e.burning,
        "fuel valve 1 stuck open, CUTOFF: the valve open, no fuel, the engine stops")
    out = run(s, inp, e, 3.9)
    T.check(not out.msg.fuel_vlv[1], "fuel valve 1 stuck open, CUTOFF: no ENG 1 FUEL VLV at 4.9 s")
    out = run(s, inp, e, 0.2)
    T.check(out.msg.fuel_vlv[1], "fuel valve 1 stuck open, CUTOFF: ENG 1 FUEL VLV after 5 s")
    inp.fire_out[1] = true
    out = run(s, inp, e, 1)
    T.equal(out.eng[1].fuel_valve, 1, "fuel valve 1 stuck open: the fire switch does not close it")
    inp.fire_out[1] = false
    inp.fuel_valve_fail[1] = false
    out = run(s, inp, e, 0.2)
    T.check(out.eng[1].fuel_valve == 0 and not out.msg.fuel_vlv[1], "repaired: the valve closes, no ENG 1 FUEL VLV")
end

-- (2026-12-04, N19-FAIL-01) the N2 speed card failed: the START switch is
-- not let go at 50 % N2 (ATA70_80 p.554, p.570; MMEL p.273): the start valve
-- stays open and the start's ignition on (FCOM p.882-883), STARTER CUTOUT 1
-- (P&W above 52 % for 5 s); the crew pushes the switch in: the valve closes,
-- the ignition stops, the message goes. A manual start, AUTOSTART OFF
do
    local s, inp = setup("PW")
    inp.autostart = false
    inp.auto_sel = S.AUTO_1
    inp.speed_card_fail[1] = true
    local e = engine()
    inp.start_sw[1] = true
    run(s, inp, e, 40)                                -- the maximum motoring, 30 %
    inp.fuel_control[1] = true
    local out = run(s, inp, e, 20)                    -- lit, past 50 %
    T.check(e.burning and e.n2 > S.CUTOUT_N2, "speed card 1 failed: lit, past 50 % N2 (" .. e.n2 .. ")")
    T.check(inp.start_sw[1] and not out.eng[1].release_start_sw, "speed card 1 failed: the START switch not let go at 50 %")
    T.check(out.eng[1].start_cmd and inp.start_valve[1], "speed card 1 failed: the start valve still open")
    T.check(out.eng[1].igniter1 and out.eng[1].ignition, "speed card 1 failed: the start's ignition still on")
    out = run(s, inp, e, 20)
    T.check(e.n2 > 60 and out.msg.starter_cutout[1], "speed card 1 failed: STARTER CUTOUT 1 (P&W: above 52 % for 5 s)")
    T.check(not out.eng[1].starter, "speed card 1 failed: X-Plane's starter let go above 60 % all the same")
    inp.start_sw[1] = false                           -- the crew pushes it in
    out = run(s, inp, e, 0.3)
    T.check(not out.eng[1].start_cmd and not inp.start_valve[1], "START 1 pushed in: the start valve closes")
    T.check(not out.eng[1].igniter1 and not out.eng[1].ignition, "START 1 pushed in: the ignition stops")
    T.check(not out.msg.starter_cutout[1] and not out.msg.start_vlv[1], "START 1 pushed in: no STARTER CUTOUT 1, no ENG 1 START VLV")
end
-- GE autostart with the speed card failed: the start completes at idle, the
-- START switch still out keeps the valve open; STARTER CUTOUT 1 above 54 %
-- for 5 s (ATA70_80 p.558); repaired, the card lets the switch go
do
    local s, inp = setup("GE")
    inp.speed_card_fail[1] = true
    local e = engine()
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, 90)
    T.check(e.burning and out.eng[1].phase == S.OFF and not out.msg.autostart[1], "GE, speed card 1 failed: the autostart completes")
    T.check(inp.start_sw[1] and out.eng[1].start_cmd and inp.start_valve[1], "GE, speed card 1 failed: the START switch out, the start valve open")
    T.check(out.msg.starter_cutout[1], "GE, speed card 1 failed: STARTER CUTOUT 1")
    inp.speed_card_fail[1] = false
    out = run(s, inp, e, 0.3)
    T.check(not inp.start_sw[1] and not out.eng[1].start_cmd, "GE, speed card 1 repaired: the START switch let go, the valve closes")
end

-- (2026-12-04, N19-FAIL-01) the EEC's autostart failed (MMEL p.278; FCOM
-- p.899): with AUTOSTART ON, START and RUN start nothing (estimate: an abort
-- at once), ENG 1 AUTOSTART on the ground, the START switch let go; CUTOFF
-- clears it; AUTOSTART OFF, the manual start works
do
    local s, inp = setup("PW")
    inp.autostart_fail[1] = true
    local e = engine()
    inp.start_sw[1] = true
    local out = run(s, inp, e, 1)
    T.check(not out.eng[1].start_cmd and not out.msg.autostart[1], "autostart 1 failed, START only (armed): nothing yet")
    inp.fuel_control[1] = true
    out = run(s, inp, e, 1)
    local o = out.eng[1]
    T.check(o.phase == S.ABORTED and not o.start_cmd and not o.fuel and not o.ignition,
        "autostart 1 failed, RUN: no start valve, fuel or ignition")
    T.check(out.msg.autostart[1], "autostart 1 failed, on the ground: ENG 1 AUTOSTART")
    T.check(not inp.start_sw[1], "autostart 1 failed: the START switch let go")
    T.near(e.n2, 0, 0.01, "autostart 1 failed: the engine does not turn")
    inp.fuel_control[1] = false
    out = run(s, inp, e, 0.2)
    T.check(not out.msg.autostart[1], "CUTOFF: no ENG 1 AUTOSTART")
    inp.autostart = false
    inp.start_sw[1] = true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].start_cmd and out.eng[1].starter, "autostart 1 failed, AUTOSTART OFF: the manual start motors")
    run(s, inp, e, 30)
    inp.fuel_control[1] = true
    out = run(s, inp, e, 40)
    T.check(e.burning and e.n2 > S.CUTOUT_N2 and not inp.start_sw[1], "autostart 1 failed, AUTOSTART OFF: the manual start lights and cuts out")
end
-- the autostart failing during a start aborts it at once; in the air there
-- is no ENG AUTOSTART (a ground start's message: FCOM p.899)
do
    local s, inp = setup("PW")
    local e = engine()
    inp.start_sw[1], inp.fuel_control[1] = true, true
    local out = run(s, inp, e, S.FUEL_ON_N2.PW / 0.85 + 1)
    T.check(out.eng[1].fuel and not out.msg.autostart[1], "autostart: past the fuel-on speed, fuel on")
    inp.autostart_fail[1] = true
    out = run(s, inp, e, 0.2)
    T.check(out.eng[1].phase == S.ABORTED and not out.eng[1].fuel and out.msg.autostart[1],
        "autostart 1 failing during the start: aborted, no fuel, ENG 1 AUTOSTART")
    inp.fuel_control[1] = false
    run(s, inp, e, 0.2)
    inp.on_ground = false
    inp.start_sw[1], inp.fuel_control[1] = true, true
    out = run(s, inp, e, 1)
    T.check(out.eng[1].phase == S.ABORTED and not out.eng[1].start_cmd and not out.msg.autostart[1],
        "autostart 1 failed, in the air: no start, no ENG 1 AUTOSTART")
end

-- (2026-12-04, N19-FAIL-01) the continuous ignition's selection (MMEL
-- p.270): by the flaps failed, the flaps out select no igniter; the P&W's
-- ENG IGNITION (CON ON or TE flaps out of UP: FCOM p.900, 109) shows, the
-- GE's (CON ON only, 570) does not; the NAI still selects its engine. By
-- engine 2's NAI failed, NAI 2 ON selects nothing for engine 2
for _, kind in ipairs({"PW", "GE"}) do
    local s, inp = setup(kind)
    local e = engine()
    e.n2, e.burning = 68, true
    for n = 1, 4 do inp.fuel_control[n], inp.n2[n], inp.burning[n] = true, 68, true end
    inp.flaps_out = true
    local out = run(s, inp, e, 1)
    T.check(out.eng[2].igniter1 and out.eng[2].igniter2 and not out.msg.eng_ignition, kind .. ", flaps out: the igniters selected")
    inp.ign_flaps_fail = true
    out = run(s, inp, e, 1)
    T.check(not out.eng[2].igniter1 and not out.eng[2].igniter2, kind .. ", the flaps' selection failed: no igniter with the flaps out")
    T.equal(out.msg.eng_ignition, kind == "PW", kind .. ", the flaps' selection failed: ENG IGNITION on the P&W only")
    inp.nai[2] = true
    out = run(s, inp, e, 1)
    T.check(out.eng[2].igniter1 and not out.eng[3].igniter1, kind .. ", the flaps' selection failed: NAI 2 still selects engine 2")
    inp.con = true
    out = run(s, inp, e, 1)
    T.check(out.eng[3].igniter1 and not out.msg.eng_ignition, kind .. ", the flaps' selection failed: CON ON selects all, no ENG IGNITION")
    inp.con, inp.ign_flaps_fail = false, false
    inp.ign_nai_fail[2] = true
    out = run(s, inp, e, 1)
    T.check(out.eng[2].igniter1, kind .. ", NAI 2's selection failed, the flaps out: engine 2 selected by the flaps")
    inp.flaps_out = false
    inp.nai[1] = true
    out = run(s, inp, e, 1)
    T.check(not out.eng[2].igniter1 and not out.eng[2].igniter2, kind .. ", NAI 2's selection failed, flaps up: NAI 2 selects nothing")
    T.check(out.eng[1].igniter1 and not out.msg.eng_ignition, kind .. ", NAI 1 selects engine 1; no ENG IGNITION")
end

T.done()
