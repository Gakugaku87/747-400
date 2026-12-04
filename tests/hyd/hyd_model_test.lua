-- Run from the repository root with LuaJIT: luajit tests/hyd/hyd_model_test.lua
-- The hydraulic model (plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.hyd_model.lua)
-- against FCOM 13.10-13.30 and the HYDIM logic of ATA29_32 (p.141, p.143,
-- p.89): the panel lights and EICAS through the normal procedures (FCOM
-- p.104, p.119, p.126), the demand pump timers, engine pump loss, the fire
-- switch, power, the brake source and accumulator, quantity.
local T = dofile("tests/lib/check.lua")("hyd_model")
local H = dofile("plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.hyd_model.lua")

local DT = 1 / 30
local function run(s, inp, seconds, dt)
    dt = dt or DT
    local out
    for _ = 1, math.max(1, math.floor(seconds / dt + 0.5)) do out = H.update(s, inp, dt) end
    return out
end
-- parked with everything off and no power
local function parked()
    local s, inp = H.new(), H.inputs()
    for n = 1, 4 do inp.dc[n], inp.ac[n] = false, false end
    return s, inp
end
-- power on: buses, the ground handling bus and APU bleed in both ducts
local function power(inp)
    for n = 1, 4 do inp.dc[n], inp.ac[n] = true, true end
    inp.gh_ac, inp.gh_dc = true, true
    inp.duct_psi[1], inp.duct_psi[2] = 30, 30
end
-- all four engines at idle, demand pumps AUTO (after Before Taxi)
local function engines_running(inp)
    power(inp)
    for n = 1, 4 do
        inp.n2[n], inp.fuel_cutoff[n], inp.demand_sel[n] = 65, false, 1
    end
end

-- preflight (FCOM p.104): engines off, DEMAND OFF, ENGINE ON: SYS FAULT,
-- DEMAND PRESS and ENGINE PRESS lit; EICAS shows HYD PRESS SYS, and the
-- pump messages give way to it (FCOM p.1582)
do
    local s, inp = parked()
    power(inp)
    inp.duct_psi[1], inp.duct_psi[2] = 0, 0
    local out = run(s, inp, 3)
    for n = 1, 4 do
        local o = out.sys[n]
        T.equal(o.psi, 0, "preflight: system " .. n .. " at 0 psi")
        T.check(o.light_sys_fault and o.light_dem_press and o.light_eng_press, "preflight: three lights on, system " .. n)
        T.check(o.press_sys, "preflight: HYD PRESS SYS " .. n)
        T.check(not o.press_eng and not o.press_dem, "preflight: no pump messages under HYD PRESS SYS " .. n)
    end
    T.check(out.brake_source_alert, "preflight: >BRAKE SOURCE")
    T.equal(out.acc_psi, 750, "preflight: the accumulator gauge shows its precharge (estimate)")
end

-- before start (FCOM p.119): system 4 AUX first: the AUX pump pressurises
-- it, SYS FAULT 4 goes out, DEMAND PRESS 4 stays on; then 1-3 AUTO with the
-- FUEL CONTROL CUTOFF run their demand pumps; ACMP 2 starts 1.5 s, ACMP 3
-- 3 s after leaving OFF (ATA29_32 p.70-72)
do
    local s, inp = parked()
    power(inp)
    run(s, inp, 1)
    inp.demand_sel[4] = -1
    local out = run(s, inp, 3)
    T.check(out.aux_running, "AUX: the AUX pump runs")
    T.check(out.sys[4].psi > 2900, "AUX: system 4 at about 3000 psi")
    T.check(out.aux_psi > 2900, "AUX: aux_pressure for the synoptic")
    T.check(not out.sys[4].light_sys_fault, "AUX: SYS FAULT 4 out")
    T.check(out.sys[4].light_dem_press, "AUX: DEMAND PRESS 4 stays on")
    T.check(out.sys[4].press_dem, "AUX: HYD PRESS DEM 4 while in AUX (FCOM p.1495)")
    T.check(not out.sys[4].dem_running, "AUX: the ADP does not run in AUX (FCOM p.1483)")
    T.equal(out.brake_source, 4, "AUX: brakes on system 4")
    for n = 1, 3 do inp.demand_sel[n] = 1 end
    out = run(s, inp, 1.0)
    T.check(out.sys[1].dem_running, "AUTO with CUTOFF: ADP 1 runs")
    T.check(not out.sys[2].dem_running, "AUTO: ACMP 2 not yet at 1.0 s")
    out = run(s, inp, 1.0)
    T.check(out.sys[2].dem_running and not out.sys[3].dem_running, "AUTO: ACMP 2 at 2.0 s, ACMP 3 not yet")
    out = run(s, inp, 1.5)
    T.check(out.sys[3].dem_running, "AUTO: ACMP 3 at 3.5 s")
    out = run(s, inp, 2)
    for n = 1, 3 do
        T.check(not out.sys[n].light_sys_fault and not out.sys[n].light_dem_press,
            "AUTO: SYS FAULT and DEMAND PRESS out, system " .. n)
        T.check(out.sys[n].light_eng_press, "AUTO: ENGINE PRESS stays on with the engine off, system " .. n)
    end
    T.check(out.sys[1].press_eng, "AUTO: HYD PRESS ENG 1 raised (the alert model hides it before start)")
end

-- after the engine starts the EDP pressurises; with AUTO the demand pump
-- stops 14 s after its pump's pressure is back (ATA29_32 p.141, p.143). The
-- same at 20, 30 and 45 fps.
for _, fps in ipairs({20, 30, 45}) do
    local dt = 1 / fps
    local s, inp = parked()
    power(inp)
    for n = 1, 4 do inp.demand_sel[n] = 1 end
    run(s, inp, 5, dt)
    inp.n2[2], inp.fuel_cutoff[2] = 65, false
    local out = run(s, inp, 1, dt)
    T.check(not out.sys[2].light_eng_press, fps .. " fps start: ENGINE PRESS 2 out")
    T.check(out.sys[2].dem_running, fps .. " fps start: ACMP 2 still runs at 1 s")
    out = run(s, inp, 12.5, dt)
    T.check(out.sys[2].dem_running, fps .. " fps start: ACMP 2 still runs at 13.5 s")
    out = run(s, inp, 1, dt)
    T.check(not out.sys[2].dem_running, fps .. " fps start: ACMP 2 stopped at 14.5 s")
    T.check(out.sys[2].psi > 2900, fps .. " fps start: system 2 on its engine pump")
end

-- an engine pump lost in flight: with AUTO the ADP takes over in 0.3 s;
-- ENGINE PRESS and HYD PRESS ENG after 2 s, no HYD PRESS SYS
do
    local s, inp = parked()
    engines_running(inp)
    inp.on_ground = false
    run(s, inp, 20)
    inp.engine_pump[1] = false
    local out = run(s, inp, 0.5)
    T.check(out.sys[1].dem_running, "EDP 1 off: ADP 1 runs")
    T.check(not out.sys[1].light_eng_press, "EDP 1 off: ENGINE PRESS not before 2 s")
    out = run(s, inp, 2)
    T.check(out.sys[1].light_eng_press and out.sys[1].press_eng, "EDP 1 off: ENGINE PRESS and HYD PRESS ENG 1")
    T.check(not out.sys[1].press_sys and out.sys[1].psi > 2800, "EDP 1 off: the system keeps its pressure")
    -- no bleed for the ADP: the system goes; DEMAND PRESS for the pump that
    -- does not run; the pump messages give way to HYD PRESS SYS
    inp.duct_psi[1] = 0
    out = run(s, inp, 1)
    T.check(not out.sys[1].light_dem_press, "no bleed: DEMAND PRESS not before 2 s")
    out = run(s, inp, 1.5)
    T.check(out.sys[1].light_dem_press and out.sys[1].press_dem, "no bleed: DEMAND PRESS and HYD PRESS DEM 1")
    out = run(s, inp, 20)
    T.check(out.sys[1].press_sys and not out.sys[1].press_dem and not out.sys[1].press_eng,
        "no bleed: HYD PRESS SYS 1 alone")
    T.check(not H.load_powered(out, "l_outbd_elevator"), "system 1 lost: left outboard elevator unpowered")
    T.check(H.load_powered(out, "l_inbd_elevator"), "system 1 lost: left inboard elevator on system 2")
    T.check(H.load_powered(out, "upper_rudder"), "system 1 lost: upper rudder on system 3")
end

-- the engine fire switch closes the supply valve and depressurises the
-- engine pump; the demand pump runs (FCOM p.905, p.1490)
do
    local s, inp = parked()
    engines_running(inp)
    inp.on_ground = false
    run(s, inp, 20)
    inp.fire_out[3] = true
    local out = run(s, inp, 3)
    T.check(not out.sys[3].sov_open, "fire 3: supply valve closed")
    T.check(not out.sys[3].edp_on, "fire 3: EDP 3 gives no pressure")
    T.check(out.sys[3].dem_running and out.sys[3].psi > 2800, "fire 3: ACMP 3 holds the system")
end

-- the motor pumps need their AC bus; commanded with no motor running:
-- DEMAND PRESS and HYD PRESS DEM (FCOM p.1484, p.1495)
do
    local s, inp = parked()
    engines_running(inp)
    run(s, inp, 20)
    inp.ac[2] = false
    inp.demand_sel[2] = 2
    local out = run(s, inp, 5)
    T.check(out.sys[2].dem_commanded and not out.sys[2].dem_running, "ACMP 2 ON, no AC bus 2: commanded, not running")
    T.check(out.sys[2].light_dem_press and out.sys[2].press_dem, "ACMP 2 no AC: DEMAND PRESS and HYD PRESS DEM 2")
    T.check(out.sys[2].psi > 2800, "ACMP 2 no AC: the engine pump keeps system 2")
    inp.demand_sel[2] = 0
    out = run(s, inp, 0.5)
    T.check(out.sys[2].light_dem_press and out.sys[2].press_dem, "DEMAND 2 OFF: DEMAND PRESS and HYD PRESS DEM 2")
end

-- ADP 1 and 4 in the air: running while the flaps are out and 10 s after
-- they are up (estimate on the timer); on the ground while they move
-- (ATA29_32 p.61-64; FCOM p.1483)
do
    local s, inp = parked()
    engines_running(inp)
    inp.on_ground, inp.flaps_down = false, true
    local out = run(s, inp, 20)
    T.check(out.sys[1].dem_running and out.sys[4].dem_running, "flaps out in the air: ADP 1 and 4 run")
    T.check(not out.sys[2].dem_running, "flaps out in the air: ACMP 2 does not")
    inp.flaps_down = false
    out = run(s, inp, 9)
    T.check(out.sys[1].dem_running, "flaps up: ADP 1 still at 9 s")
    out = run(s, inp, 2)
    T.check(not out.sys[1].dem_running, "flaps up: ADP 1 stopped at 11 s")
    inp.on_ground = true
    inp.flaps_moving = true
    out = run(s, inp, 1)
    T.check(out.sys[4].dem_running, "on the ground, flaps moving: ADP 4 runs")
    inp.flaps_moving = false
    out = run(s, inp, 1)
    T.check(not out.sys[4].dem_running, "on the ground, flaps stopped: ADP 4 stops")
end

-- (2026-11-20, N19-HYD-01) the flap signal of ADP 1 from the right FCU, of
-- ADP 4 from the left; with that FCU failed no other gives it (ATA29_32
-- p.59-60: "does not transfer from FCU to FCU"; MMEL p.139: both L and R
-- FCUs out, the demand pumps ON for takeoff and landing)
do
    local s, inp = parked()
    engines_running(inp)
    inp.on_ground, inp.flaps_down = false, true
    inp.flaps_fcu[1] = false                              -- the right FCU failed
    local out = run(s, inp, 20)
    T.check(not out.sys[1].dem_running, "FCU R failed, flaps out in the air: ADP 1 does not run on the flaps")
    T.check(out.sys[4].dem_running, "FCU R failed: ADP 4 runs (the left FCU's signal)")
    inp.flaps_fcu[1], inp.flaps_fcu[4] = true, false       -- the left FCU failed instead
    out = run(s, inp, 20)
    T.check(out.sys[1].dem_running, "FCU L failed: ADP 1 runs (the right FCU's)")
    T.check(not out.sys[4].dem_running, "FCU L failed: ADP 4 stops 10 s after (no signal)")
    inp.flaps_fcu[1] = false                              -- both
    out = run(s, inp, 20)
    T.check(not out.sys[1].dem_running and not out.sys[4].dem_running, "FCU L and R failed: neither runs on the flaps")
    inp.demand_sel[1], inp.demand_sel[4] = 2, 2
    out = run(s, inp, 2)
    T.check(out.sys[1].dem_running and out.sys[4].dem_running, "the switches ON: both run (MMEL p.139)")
    inp.demand_sel[1], inp.demand_sel[4] = 1, 1
    inp.flaps_fcu[1], inp.flaps_fcu[4] = true, true
    inp.on_ground, inp.flaps_down, inp.flaps_moving = true, true, true
    inp.flaps_fcu[4] = false
    out = run(s, inp, 1)
    T.check(out.sys[1].dem_running and not out.sys[4].dem_running, "on the ground, flaps moving, FCU L failed: ADP 1 runs, ADP 4 does not")
end

-- brake source: 4, then 1 below 1200 psi on 4, then 2 below 1500 on 1, then
-- the accumulator, charged by system 4 (ATA29_32 p.388-392, p.408)
do
    local s, inp = parked()
    engines_running(inp)
    local out = run(s, inp, 20)
    T.equal(out.brake_source, 4, "brakes: normal on system 4")
    T.check(out.normal_brakes, "brakes: normal brakes for the autobrake")
    T.check(out.acc_psi > 2900, "brakes: system 4 charges the accumulator")
    for _, n in ipairs({4}) do inp.engine_pump[n], inp.demand_sel[n] = false, 0 end
    inp.gh_ac = false
    out = run(s, inp, 30)
    T.equal(out.brake_source, 1, "brakes: system 1 when 4 is low")
    T.check(out.acc_psi > 2900, "brakes: the accumulator holds")
    inp.engine_pump[1], inp.demand_sel[1] = false, 0
    out = run(s, inp, 30)
    T.equal(out.brake_source, 2, "brakes: system 2 when 1 is low too")
    inp.engine_pump[2], inp.demand_sel[2] = false, 0
    out = run(s, inp, 30)
    T.equal(out.brake_source, 0, "brakes: the accumulator when 4, 1 and 2 are low")
    T.check(out.brake_source_alert, "brakes: >BRAKE SOURCE")
    T.check(out.brake_psi > 2900, "brakes: accumulator pressure at the brakes")
    for _ = 1, 20 do inp.brake_use_in3 = 10; H.update(s, inp, DT) end
    inp.brake_use_in3 = 0
    out = run(s, inp, 0.1)
    T.equal(out.acc_psi, 750, "brakes: an empty accumulator shows its precharge")
    T.equal(out.brake_psi, 0, "brakes: and gives no pressure")
end

-- quantity: RF on the ground only, LO lights SYS FAULT and >HYD QTY LOW;
-- at 0.00 the engine pump loses its supply, the demand pump does not
-- (FCOM p.1485, p.1489; ATA29_32 p.104, p.116)
do
    local s, inp = parked()
    engines_running(inp)
    run(s, inp, 20)
    inp.qty_use[3] = 0.3
    local out = run(s, inp, DT)
    inp.qty_use[3] = 0
    T.check(out.sys[3].rf and not out.sys[3].lo, "qty 0.70: RF on the ground")
    inp.on_ground = false
    out = run(s, inp, 0.1)
    T.check(not out.sys[3].rf, "qty 0.70: no RF in the air")
    inp.qty_use[3] = 0.4
    out = run(s, inp, DT)
    inp.qty_use[3] = 0
    out = run(s, inp, 0.1)
    T.check(out.sys[3].lo and out.sys[3].qty_low and out.sys[3].light_sys_fault, "qty 0.30: LO, >HYD QTY LOW, SYS FAULT")
    inp.qty_use[3] = 0.3
    out = run(s, inp, DT)
    inp.qty_use[3] = 0
    out = run(s, inp, 1)
    T.check(not out.sys[3].edp_on, "qty 0.00: the engine pump has no supply")
    T.check(out.sys[3].dem_running and out.sys[3].psi > 2800, "qty 0.00: the demand pump keeps the system")
    -- (2026-11-05 review 3) the leak goes on: the display stays at 0.00,
    -- the demand pump takes the reserve below the standpipe (ATA29_32
    -- p.104), then has none: the pressure goes (before, the quantity went
    -- negative and the demand pump held 2,850 psi for ever)
    inp.qty_use[3] = H.RESERVE[3] / 2
    out = run(s, inp, DT)
    inp.qty_use[3] = 0
    out = run(s, inp, 1)
    T.equal(out.sys[3].qty, 0, "half the reserve used: the display at 0.00, not below")
    T.check(out.sys[3].dem_running and out.sys[3].psi > 2800, "half the reserve: the demand pump keeps the system")
    inp.qty_use[3] = H.RESERVE[3]
    out = run(s, inp, DT)
    inp.qty_use[3] = 0
    out = run(s, inp, 10)
    T.equal(out.sys[3].qty, 0, "the reserve gone: 0.00")
    T.check(not out.sys[3].dem_running and out.sys[3].psi < 1200, "the reserve gone: no supply, the pressure gone (" .. out.sys[3].psi .. ")")
    T.check(out.sys[3].press_sys, "and HYD PRESS SYS 3")
end

-- DC lost: the engine pump cannot be depressurised (estimate, ATA29_32
-- p.44); HYDIM 1 down: HYD CONTROL 1 (estimate)
do
    local s, inp = parked()
    engines_running(inp)
    run(s, inp, 5)
    inp.engine_pump[1] = false
    inp.dc[1] = false
    local out = run(s, inp, 3)
    T.check(out.sys[1].edp_on, "no DC 1: EDP 1 pressurises with its switch OFF")
    T.check(out.sys[4].control, "no DC 1: HYD CONTROL 4 (HYDIM-4 on DC bus 1, estimate)")
    T.check(not out.sys[1].control, "no DC 1: no HYD CONTROL 1 (HYDIM-1 on DC bus 4)")
    T.check(out.sys[4].status_hydim and not out.sys[1].status_hydim, "no DC 1: STATUS HYDIM 4 only")
end

-- STATUS messages (ATA29_32 p.137): HYD PRESS ENG with the engine pump
-- below 1400 psi, HYD PRESS DEM only while the demand pump runs low with
-- its engine running, HYD RSVR PRESS without bleed, HYD OVHT SYS above 104 °C
do
    local s, inp = parked()
    power(inp)
    local out = run(s, inp, 3)
    T.check(out.sys[2].status_eng, "STATUS: HYD PRESS ENG 2 with the engine stopped")
    T.check(not out.sys[2].status_dem, "STATUS: no HYD PRESS DEM 2 with the engine stopped")
    T.check(not out.sys[2].status_rsvr and not out.sys[2].status_hydim, "STATUS: reservoir and HYDIM fine")
    engines_running(inp)
    out = run(s, inp, 20)
    for n = 1, 4 do
        T.check(not out.sys[n].status_eng and not out.sys[n].status_dem, "STATUS: none with engine " .. n .. " running")
    end
    inp.demand_sel[3] = 2                       -- DEMAND 3 ON, with no AC bus 3: no pressure
    inp.ac[3] = false
    out = run(s, inp, 5)
    T.check(out.sys[3].status_dem, "STATUS: HYD PRESS DEM 3 with its pump commanded and low")
    inp.duct_psi[1], inp.duct_psi[2] = 0, 0
    out = run(s, inp, 900)
    T.check(out.sys[1].status_rsvr, "STATUS: HYD RSVR PRESS 1 without bleed")
    inp.oat = 90                                 -- 90 + 30 °C with the pumps running
    out = run(s, inp, 3600)
    T.check(out.sys[1].status_ovht, "STATUS: HYD OVHT SYS 1 above 104 °C")
end

-- HYD synoptic pump symbols (ATA29_32 p.105-106, FCOM p.1486-1488): a pump
-- giving pressure is the empty symbol; DEM AUTO cyan while not commanded,
-- OFF amber with the selector OFF (and system 4 on AUX), ON or AUTO amber
-- when commanded and low; EDP OFF with its switch OFF, ON amber when low;
-- AUX OFF white, cyan on standby, white running, amber when it cannot run
do
    local s, inp = parked()
    power(inp)
    local out = run(s, inp, 3)
    for n = 1, 4 do
        T.equal(out.sys[n].syn_edp, H.SYN_ON_AMBER, "synoptic: EDP " .. n .. " ON amber with the engine stopped")
        T.equal(out.sys[n].syn_dem, H.SYN_OFF, "synoptic: DEM " .. n .. " OFF with the selector OFF")
    end
    T.equal(out.syn_aux, H.SYN_AUX_OFF, "synoptic: AUX OFF while not selected")
    inp.demand_sel[4] = -1                      -- AUX: the AUX pump runs on the ground
    out = run(s, inp, 3)
    T.equal(out.syn_aux, H.SYN_AUX_ON, "synoptic: AUX running (white, empty)")
    T.equal(out.sys[4].syn_dem, H.SYN_OFF, "synoptic: DEM 4 OFF with the selector on AUX (FCOM p.1486)")
    inp.gh_ac = false                           -- no ground handling bus: the AUX pump stops
    out = run(s, inp, 3)
    T.equal(out.syn_aux, H.SYN_AUX_AMBER, "synoptic: AUX amber when it cannot run (estimate)")
    inp.gh_ac = true

    engines_running(inp)
    inp.demand_sel[4] = -1
    out = run(s, inp, 20)
    for n = 1, 4 do
        T.equal(out.sys[n].syn_edp, H.SYN_ON, "synoptic: EDP " .. n .. " empty with its engine running")
    end
    for n = 1, 3 do
        T.equal(out.sys[n].syn_dem, H.SYN_AUTO, "synoptic: DEM " .. n .. " AUTO (cyan) while not needed")
    end
    T.equal(out.syn_aux, H.SYN_AUX_STANDBY, "synoptic: AUX cyan while EDP 4 gives pressure")
    inp.demand_sel[4] = 1

    inp.engine_pump[2] = false                  -- ENGINE pump 2 OFF: DEM 2 runs on demand
    out = run(s, inp, 5)
    T.equal(out.sys[2].syn_edp, H.SYN_OFF, "synoptic: EDP 2 OFF with its switch OFF")
    T.equal(out.sys[2].syn_dem, H.SYN_ON, "synoptic: DEM 2 running in AUTO shows the empty symbol")
    inp.ac[2] = false                           -- and no AC bus 2: commanded, no pressure
    out = run(s, inp, 5)
    T.equal(out.sys[2].syn_dem, H.SYN_AUTO_AMBER, "synoptic: DEM 2 AUTO amber, commanded and low")
    inp.demand_sel[2] = 2
    out = run(s, inp, 1)
    T.equal(out.sys[2].syn_dem, H.SYN_ON_AMBER, "synoptic: DEM 2 ON amber with the selector ON and low")
    inp.ac[2], inp.engine_pump[2], inp.demand_sel[2] = true, true, 1

    inp.fire_out[3] = true                      -- fire switch 3: SOV closed, EDP 3 depressurised
    out = run(s, inp, 5)
    T.check(not out.sys[3].sov_open, "synoptic: SOV 3 closed by the fire switch")
    T.equal(out.sys[3].syn_edp, H.SYN_ON_AMBER, "synoptic: EDP 3 ON amber (switch ON, no pressure)")
    T.check(out.sys[3].sov_open == false and out.sys[2].sov_open, "synoptic: only SOV 3 closed")
end

-- HYD synoptic inoperative items (FCOM p.1490): a lost system (pressure low,
-- as HYD PRESS SYS) shows its items; a set while all its systems are lost
do
    local s, inp = parked()
    power(inp)
    local out = run(s, inp, 3)
    for n = 1, 4 do T.check(out.sys[n].syn_inop, "inoperative: system " .. n .. " lost when parked") end
    for k = 1, #H.SYN_SETS do T.check(out.syn_inop_set[k], "inoperative: set " .. k .. " with all four lost") end
    engines_running(inp)
    out = run(s, inp, 20)
    for n = 1, 4 do T.check(not out.sys[n].syn_inop, "inoperative: system " .. n .. " with pressure") end
    for k = 1, #H.SYN_SETS do T.check(not out.syn_inop_set[k], "inoperative: no set " .. k .. " with pressure") end
    for _, n in ipairs({1, 3}) do inp.engine_pump[n], inp.demand_sel[n] = false, 0 end
    out = run(s, inp, 20)
    T.check(out.sys[1].syn_inop and out.sys[3].syn_inop, "inoperative: systems 1 and 3 lost with their pumps off")
    T.check(not out.sys[2].syn_inop and not out.sys[4].syn_inop, "inoperative: systems 2 and 4 not")
    for k, set in ipairs(H.SYN_SETS) do
        local want = #set == 2 and set[1] == 1 and set[2] == 3
        T.equal(out.syn_inop_set[k], want, "inoperative: set " .. table.concat(set, "+") .. (want and " shown" or " not shown"))
    end
end


-- (2026-11-04) the pump failures (notes/ATA-29.md §10): engine pump 2
-- failed: no flow, HYD PRESS ENG 2, the demand pump (AUTO) takes over and
-- the system keeps its pressure; its demand pump failed too: HYD PRESS SYS 2
do
    local s, inp = parked()
    engines_running(inp)
    local out = run(s, inp, 30)
    T.check(out.sys[2].powered and not out.sys[2].press_eng, "pumps failures: system 2 normal")
    inp.edp_failed[2] = true
    out = run(s, inp, 30)
    T.check(not out.sys[2].edp_on and out.sys[2].edp_psi == 0, "engine pump 2 failed: no flow")
    T.check(out.sys[2].press_eng, "engine pump 2 failed: HYD PRESS ENG 2")
    T.check(out.sys[2].dem_running and out.sys[2].powered, "the demand pump (AUTO) runs: system 2 keeps its pressure")
    inp.dem_failed[2] = true
    out = run(s, inp, 30)
    T.check(not out.sys[2].dem_running and not out.sys[2].powered, "demand pump 2 failed too: system 2 without pressure")
    T.check(out.sys[2].press_sys, "both pumps failed: HYD PRESS SYS 2")
    inp.edp_failed[2], inp.dem_failed[2] = false, false
    out = run(s, inp, 30)
    T.check(out.sys[2].powered and not out.sys[2].press_sys and not out.sys[2].press_eng, "repaired: system 2 normal")
    -- demand pump 1 (air driven) failed with the selector ON: HYD PRESS DEM 1
    inp.demand_sel[1] = 2
    inp.dem_failed[1] = true
    out = run(s, inp, 30)
    T.check(not out.sys[1].dem_running and out.sys[1].press_dem, "demand pump 1 failed, ON: HYD PRESS DEM 1")
end

-- (2026-11-04) the overheat failure (notes/ATA-29.md §11): with a pump
-- running the case drain fluid passes 104 °C in about 70 s (estimate):
-- HYD OVHT SYS, SYS FAULT; its pumps off, it cools (the normal lag)
do
    local s, inp = parked()
    engines_running(inp)
    local out = run(s, inp, 600)
    T.check(not out.sys[3].ovht and out.sys[3].temp < 60, "overheat: system 3 normal at " .. out.sys[3].temp)
    inp.overheat[3] = true
    out = run(s, inp, 40)
    T.check(not out.sys[3].ovht, "overheat: not yet after 40 s (" .. out.sys[3].temp .. ")")
    out = run(s, inp, 50)
    T.check(out.sys[3].ovht and out.sys[3].light_sys_fault and out.sys[3].status_ovht,
        "overheat: past 104 °C after 90 s, SYS FAULT (" .. out.sys[3].temp .. ")")
    T.check(not out.sys[2].ovht, "overheat: system 2 untouched")
    -- no pump running: no heat, the fluid cools
    inp.engine_pump[3] = false
    inp.demand_sel[3] = 0
    out = run(s, inp, 600)
    T.check(not out.sys[3].ovht, "overheat: pumps off, cooled below 104 °C (" .. out.sys[3].temp .. ")")
    inp.overheat[3] = false
end

-- (2026-11-13; the 2026-11-12 review HA-1, 案 26) the flow left for the gear
-- (spare_gpm): what the pumps give less the leakage and the flight controls;
-- what the gear takes is a load (estimates; FCTM p.286 (8.8): windmilling
-- engine pumps, the flight controls kept)
do
    local s, inp = parked()
    engines_running(inp)
    for n = 1, 4 do inp.demand_sel[n] = 0 end     -- the engine pumps alone
    local out = run(s, inp, 5)
    T.check(math.abs(out.sys[1].spare_gpm - (37.5 * 0.65 - 0.5)) < 1e-6,
        "65 % N2: 23.9 gpm left for the gear (" .. out.sys[1].spare_gpm .. ")")
    -- all engines windmilling at 10 % N2, the fuel cut off
    for n = 1, 4 do inp.n2[n], inp.fuel_cutoff[n] = 10, true end
    out = run(s, inp, 5)
    T.check(math.abs(out.sys[4].spare_gpm - 3.25) < 1e-6, "10 % N2: 3.25 gpm left for the gear")
    T.check(out.sys[4].psi > 2950, "no gear moving: about 3000 psi (" .. out.sys[4].psi .. ")")
    inp.gear_gpm[4] = out.sys[4].spare_gpm       -- the gear takes it all
    out = run(s, inp, 30)
    T.check(math.abs(out.sys[4].psi - 2850) < 1, "the gear taking all of it: the pump's rated 2850 psi, the flight controls powered (" .. out.sys[4].psi .. ")")
    T.check(math.abs(out.sys[4].spare_gpm - 3.25) < 1e-6, "the gear's own take not counted in what is left for it")
    T.check(not out.sys[4].press_eng and not out.sys[4].press_sys, "no HYD PRESS message")
    inp.demand_gpm[4] = 1
    out = run(s, inp, 1)
    T.check(math.abs(out.sys[4].spare_gpm - 2.25) < 1e-6, "the flight controls taking 1 gpm: 2.25 left for the gear")
end

-- (2026-12-04, N19-FAIL-01; notes/ATA-29.md §18) an engine pump's pressure
-- switch failed (never low; MMEL p.178 34-1 2): its engine pump lost, the
-- demand pump's AUTO does not start it (run on demand: ATA29_32 p.141,
-- p.143), no ENGINE PRESS light, no HYD PRESS ENG, no STATUS, the synoptic
-- EDP not amber; the system pressure is lost (HYD PRESS SYS from its own
-- transmitter). System 3 with the engine pump lost alone: the demand pump
-- runs. Cleared: the demand pump starts
do
    local s, inp = parked()
    engines_running(inp)
    local out = run(s, inp, 20)
    T.check(not out.sys[2].dem_running and not out.sys[3].dem_running, "(normal: the demand pumps on AUTO not running)")
    inp.edp_ps_failed[2] = true
    out = run(s, inp, 1)
    T.check(not out.sys[2].light_eng_press and out.sys[2].psi > 2800, "switch 2 failed, pump fine: nothing seen")
    inp.edp_failed[2], inp.edp_failed[3] = true, true
    out = run(s, inp, 10)
    T.check(not out.sys[2].dem_running and not out.sys[2].dem_commanded, "EDP 2 lost, its switch failed: DEMAND 2 AUTO does not start")
    T.check(not out.sys[2].light_eng_press and not out.sys[2].press_eng and not out.sys[2].status_eng,
        "no ENGINE PRESS 2 light, no HYD PRESS ENG 2, no STATUS")
    T.equal(out.sys[2].syn_edp, H.SYN_ON, "the synoptic EDP 2 not amber")
    T.check(out.sys[2].psi < 1200 and out.sys[2].press_sys and out.sys[2].light_sys_fault, "system 2 lost: HYD PRESS SYS 2, SYS FAULT 2")
    T.check(out.sys[3].dem_running and out.sys[3].psi > 2800, "EDP 3 lost alone: DEMAND 3 AUTO runs, system 3 kept")
    T.check(out.sys[3].light_eng_press and out.sys[3].press_eng, "ENGINE PRESS 3 light, HYD PRESS ENG 3")
    inp.edp_ps_failed[2] = false
    out = run(s, inp, 5)
    T.check(out.sys[2].dem_running and out.sys[2].psi > 2800, "the switch cleared: DEMAND 2 runs, system 2 back")
    T.check(out.sys[2].light_eng_press and out.sys[2].press_eng, "ENGINE PRESS 2 light, HYD PRESS ENG 2")
end
-- system 4's AUX pump runs only when both pressure switches are low (ATA29_32
-- p.86-89): with the engine pump's switch failed it does not
do
    local s, inp = parked()
    power(inp)
    inp.demand_sel[4] = -1
    local out = run(s, inp, 3)
    T.check(out.aux_running and out.sys[4].psi > 2800, "(AUX 4 running before start)")
    inp.edp_ps_failed[4] = true
    out = run(s, inp, 5)
    T.check(not out.aux_running and out.sys[4].psi < 1200, "switch 4 failed: the AUX pump stops, system 4 lost")
    inp.edp_ps_failed[4] = false
    out = run(s, inp, 3)
    T.check(out.aux_running, "cleared: the AUX pump runs again")
end

-- a reservoir's pressurization lost (MMEL p.176 31-1; ATA29_32 p.38: one
-- module and one switch per reservoir): only that reservoir's pressure
-- decays (as without bleed, RSVR_DECAY_S: estimate); STATUS HYD RSVR PRESS
-- and the synoptic's RSVR PRESS for that system alone; cleared, back
do
    local s, inp = parked()
    power(inp)
    local out = run(s, inp, 3)
    for n = 1, 4 do T.check(not out.sys[n].rsvr_low, "(bleed: reservoir " .. n .. " pressurized)") end
    inp.rsvr_failed[2] = true
    out = run(s, inp, 300)
    T.check(not out.sys[2].status_rsvr, "5 min: reservoir 2 still above 6.3 psig")
    out = run(s, inp, 300)
    T.check(out.sys[2].status_rsvr and out.sys[2].rsvr_low, "10 min: STATUS HYD RSVR PRESS 2 (ATA29_32 p.38)")
    T.check(not out.sys[1].status_rsvr and not out.sys[3].status_rsvr and not out.sys[4].status_rsvr,
        "reservoirs 1, 3, 4 pressurized")
    inp.rsvr_failed[2] = false
    out = run(s, inp, 0.1)
    T.check(not out.sys[2].status_rsvr, "cleared: reservoir 2 pressurized again")
end
T.done()
