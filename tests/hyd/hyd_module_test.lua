-- Run from the repository root with LuaJIT: luajit tests/hyd/hyd_module_test.lua
-- The hydraulic modules as XTLua runs them (tests/lib/xtlua.lua): the model
-- through its glue (B747.19.xt.hyd_power.lua) in the hydraulics module, with
-- B747.20 (selectors, EICAS memo). The panel, engines, buses and bleed ducts
-- in; the pressures, synoptic values, lights and EICAS slots out. The model's
-- behaviour itself is tested in hyd_model_test.lua; this checks the wiring
-- and the names the panels, the autopilot and the flight controls read
-- (docs/overhaul/notes/ATA-29.md §6.2).
local T = dofile("tests/lib/check.lua")("hyd_module")
local xtlua = dofile("tests/lib/xtlua.lua")

math.randomseed(1)
local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.xt.hydraulicsmodel.lua")
rt:load("plugins/xtlua_keysystems/scripts/B747.20.xt.hydraulics/B747.20.xt.hydraulics.lua")
rt:set("sim/operation/prefs/startup_running", 0)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local HYD = "laminar/B747/hydraulics/"
local SEL = HYD .. "dmd_pump/sel_dial_pos"
local CAUTION = "laminar/B747/CAS/caution_status"
local ADVISORY = "laminar/B747/CAS/advisory_status"
local STATUS = "laminar/B747/CAS/status_status"
local SW = "laminar/B747/button_switch/position"

-- cold and dark, ENGINE pumps ON; then power and APU bleed
frames(0.5)
for i = 30, 33 do rt:set(SW, i, 1) end
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
end
rt:set("laminar/B747/electrical/bus/gnd_hdlg", 1)
rt:set("laminar/B747/electrical/bus/gnd_hdlg_dc", 1)
rt:set("laminar/B747/air/duct_pressure_L", 30)
rt:set("laminar/B747/air/duct_pressure_R", 30)
frames(3)
for n = 1, 4 do
    T.equal(get(HYD .. "pressure_" .. n), 0, "preflight: system " .. n .. " at 0 psi")
    T.equal(get(HYD .. "light/sys_fault", n - 1), 1, "preflight: SYS FAULT " .. n)
    T.equal(get(HYD .. "light/dem_press", n - 1), 1, "preflight: DEMAND PRESS " .. n .. " (selector OFF)")
    T.equal(get(HYD .. "light/eng_press", n - 1), 1, "preflight: ENGINE PRESS " .. n)
    T.equal(get(CAUTION, 39 + n), 1, "preflight: HYD PRESS SYS " .. n)
end
T.equal(get(CAUTION, 9), 1, "preflight: >BRAKE SOURCE")
T.equal(get(HYD .. "light/brake_source"), 1, "preflight: BRAKE SOURCE light")
T.equal(get(HYD .. "res_1"), 1, "preflight: quantity 1.00 (no random value, HYD-16)")
-- the custom acf's HYD synoptic (codes: B747.19.hyd_model.lua M.SYN_*)
local SYN = HYD .. "synoptic/"
for n = 1, 4 do
    T.equal(get(SYN .. "edp", n - 1), 1, "preflight: synoptic EDP " .. n .. " ON amber (engine stopped)")
    T.equal(get(SYN .. "dem", n - 1), 4, "preflight: synoptic DEM " .. n .. " OFF")
    T.equal(get(SYN .. "sov", n - 1), 1, "preflight: synoptic SOV " .. n .. " open")
    T.equal(get(SYN .. "rsvr_press", n - 1), 0, "preflight: no RSVR PRESS " .. n .. " with APU bleed")
end
T.equal(get(SYN .. "aux"), 0, "preflight: synoptic AUX OFF")
-- all four lost: every list (with THRUST REV: engine type 0 is P&W) and set
for n = 1, 4 do T.equal(get(SYN .. "inop", n - 1), 2, "preflight: inoperative items of system " .. n) end
for k = 1, 6 do T.equal(get(SYN .. "inop_set", k - 1), 1, "preflight: inoperative set " .. k) end
rt:set("laminar/B747/engines/type", 1)
frames(0.1)
T.equal(get(SYN .. "inop", 0), 1, "preflight, GE: the list without THRUST REV")
rt:set("laminar/B747/engines/type", 0)
frames(0.1)

-- system 4 AUX first (FCOM p.119)
rt:set(SEL, 3, -1)
frames(3)
T.check(get(HYD .. "aux_pressure") > 2900, "AUX: aux_pressure")
T.check(get(HYD .. "pressure_4") > 2900, "AUX: system 4 pressure")
T.equal(get(HYD .. "dem_mode_4"), -1, "AUX: synoptic selector")
T.equal(get(SYN .. "aux"), 2, "AUX: synoptic AUX running")
T.equal(get(SYN .. "dem", 3), 4, "AUX: synoptic DEM 4 OFF")
T.equal(get(SYN .. "inop", 3), 0, "AUX: system 4 not lost")
T.equal(get(SYN .. "inop", 2), 2, "AUX: system 3 still lost")
T.equal(get(SYN .. "inop_set", 2), 1, "AUX: set 2+3 still lost")
T.equal(get(SYN .. "inop_set", 3), 0, "AUX: no set 2+4")
T.equal(get(SYN .. "inop_set", 5), 0, "AUX: no set 1+2+4 (system 4 gives the brakes)")
T.equal(get(HYD .. "light/sys_fault", 3), 0, "AUX: SYS FAULT 4 out")
T.equal(get(HYD .. "light/dem_press", 3), 1, "AUX: DEMAND PRESS 4 on")
T.equal(get(ADVISORY, 209), 1, "AUX: HYD PRESS DEM 4")
T.equal(get(CAUTION, 43), 0, "AUX: no HYD PRESS SYS 4")
T.equal(get(CAUTION, 9), 0, "AUX: no >BRAKE SOURCE")
T.check(get(HYD .. "indicators/hydraulic_pressure_1_2_4") > 2500, "AUX: system 4 charges the accumulator")

-- 1-3 AUTO with the FUEL CONTROL CUTOFF
for i = 0, 2 do rt:set(SEL, i, 1) end
frames(5)
for n = 1, 3 do
    T.check(get(HYD .. "dem_pressure_" .. n) > 2900, "AUTO: demand pump " .. n .. " pressure")
    T.equal(get(HYD .. "light/sys_fault", n - 1), 0, "AUTO: SYS FAULT " .. n .. " out")
    T.equal(get(HYD .. "light/dem_press", n - 1), 0, "AUTO: DEMAND PRESS " .. n .. " out")
end
T.equal(get(ADVISORY, 210), 1, "AUTO: HYD PRESS ENG 1 raised (hidden before start by the alert model)")
T.equal(get(HYD .. "valve_1"), 1, "AUTO: synoptic supply valve open, engine pump on")

-- the engines start: engine pumps take over, demand pumps 2 and 3 stop 14 s
-- later; AUX pump 4 stops when EDP 4 pressurises
for i = 0, 3 do
    rt:set("sim/flightmodel/engine/ENGN_N2_", i, 65)
    rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", i, 1)
end
rt:set(SEL, 3, 1)
frames(16)
for n = 1, 4 do
    T.check(get(HYD .. "edp_pressure_" .. n) > 2900, "engines: EDP " .. n .. " pressure")
    T.equal(get(HYD .. "light/eng_press", n - 1), 0, "engines: ENGINE PRESS " .. n .. " out")
    T.equal(get(ADVISORY, 209 + n), 0, "engines: no HYD PRESS ENG " .. n)
end
T.equal(get(HYD .. "dem_pressure_2"), 0, "engines: ACMP 2 stopped")
T.equal(get(HYD .. "aux_pressure"), 0, "engines: AUX pump stopped")
T.check(get(HYD .. "pressure_dsp_1") >= 2800, "engines: synoptic pressure")
for n = 1, 4 do
    T.equal(get(SYN .. "edp", n - 1), 0, "engines: synoptic EDP " .. n .. " empty")
    T.equal(get(SYN .. "dem", n - 1), 3, "engines: synoptic DEM " .. n .. " AUTO (cyan)")
end

-- (2026-11-24, D of the 2026-11-23 review: SYS-7) the flaps' signal to the
-- demand pumps 1 and 4 through the glue (B747.19.xt.hyd_power.lua): on the
-- ground the flaps in transit run both (AUTO), the right FCU's for pump 1
-- and the left's for pump 4 only (N19-HYD-01; ATA29_32 p.61-62 (29 Page
-- 59-60), MMEL p.139 (27-3)); in the air the flaps down run them, ten
-- seconds on after they are up. The review's mutants on this wiring
-- (which FCU, failed never, the flaps never) passed every test
local TE_MOVING, TE_DOWN, FCU_FAIL = "laminar/B747/flt_ctrls/fcu/te_moving", "laminar/B747/flt_ctrls/fcu/te_down", "laminar/B747/flt_ctrls/fail/fcu"
rt:set(TE_MOVING, 1)
frames(3)
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "dem_pressure_4") > 2900, "on the ground, the flaps in transit: demand pumps 1 and 4 run")
rt:set(FCU_FAIL, 2, 1)
frames(3)
T.check(get(HYD .. "dem_pressure_1") == 0 and get(HYD .. "dem_pressure_4") > 2900, "the right FCU failed: pump 1 not by the flaps, pump 4 still")
rt:set(FCU_FAIL, 2, 0)
rt:set(FCU_FAIL, 0, 1)
frames(3)
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "dem_pressure_4") == 0, "the left FCU failed: pump 4 not by the flaps, pump 1 still")
rt:set(FCU_FAIL, 0, 0)
rt:set(FCU_FAIL, 1, 1)
frames(3)
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "dem_pressure_4") > 2900, "the centre FCU failed: both still (neither takes it)")
rt:set(FCU_FAIL, 1, 0)
rt:set(TE_MOVING, 0)
frames(3)
T.check(get(HYD .. "dem_pressure_1") == 0 and get(HYD .. "dem_pressure_4") == 0, "the flaps stopped: both stop")
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("laminar/B747/gear/air_ground/alt_air", 1)        -- the hydraulics' air/ground (ATA29_32 p.63)
rt:set(TE_DOWN, 1)
frames(3)
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "dem_pressure_4") > 2900, "in the air, the flaps down: both run")
rt:set(TE_DOWN, 0)
frames(5)
T.check(get(HYD .. "dem_pressure_1") > 2900, "the flaps up: on for ten seconds")
frames(8)
T.check(get(HYD .. "dem_pressure_1") == 0 and get(HYD .. "dem_pressure_4") == 0, "13 s after: both stopped")
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("laminar/B747/gear/air_ground/alt_air", 0)
frames(3)

-- ENGINE pump 1 OFF: ADP 1 keeps system 1, ENGINE PRESS and HYD PRESS ENG
rt:set(SW, 30, 0)
frames(3)
T.equal(get(HYD .. "light/eng_press", 0), 1, "EDP 1 off: ENGINE PRESS 1")
T.equal(get(ADVISORY, 210), 1, "EDP 1 off: HYD PRESS ENG 1")
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "pressure_1") > 2800, "EDP 1 off: ADP 1 holds system 1")
T.equal(get(HYD .. "valve_1"), 0, "EDP 1 off: synoptic shows the engine pump off")
T.equal(get(SYN .. "edp", 0), 4, "EDP 1 off: synoptic EDP 1 OFF")
T.equal(get(SYN .. "sov", 0), 1, "EDP 1 off: synoptic SOV 1 still open")
T.equal(get(SYN .. "dem", 0), 0, "EDP 1 off: synoptic DEM 1 running (empty)")
rt:set(SW, 30, 1)
frames(16)

-- an X-Plane leak failure drains one system in 15-30 s; >HYD QTY LOW and
-- SYS FAULT at LO; clearing the failure fills it again
rt:set("sim/operation/failures/rel_hydleak", 6)
frames(40)
local low1, low2 = get(HYD .. "res_1") <= 0.34, get(HYD .. "res_2") <= 0.34
T.check(low1 ~= low2, "leak: one of systems 1 and 2 drained")
local n = low1 and 1 or 2
T.equal(get(ADVISORY, 217 + n), 1, "leak: >HYD QTY LOW " .. n)
T.equal(get(HYD .. "light/sys_fault", n - 1), 1, "leak: SYS FAULT " .. n)
T.equal(get("laminar/B747/EICAS2/stat/LO", n), 1, "leak: LO on STATUS")
rt:set("sim/operation/failures/rel_hydleak", 0)
frames(1)
T.equal(get(HYD .. "res_" .. n), 1, "leak cleared: quantity back to 1.00")
T.equal(get(ADVISORY, 217 + n), 0, "leak cleared: no >HYD QTY LOW")

-- (2026-11-04) the failure window's inputs (notes/ATA-29.md §10):
-- laminar/B747/hydraulics/fail/edp, demand_pump, leak (1 failed)
local FAIL = HYD .. "fail/"
rt:set(FAIL .. "edp", 0, 1)
frames(3)
T.equal(get(HYD .. "light/eng_press", 0), 1, "fail EDP 1: ENGINE PRESS 1")
T.equal(get(ADVISORY, 210), 1, "fail EDP 1: HYD PRESS ENG 1")
T.equal(get(HYD .. "edp_pressure_1"), 0, "fail EDP 1: no engine pump pressure")
T.check(get(HYD .. "dem_pressure_1") > 2900 and get(HYD .. "pressure_1") > 2800, "fail EDP 1: ADP 1 (AUTO) holds system 1")
rt:set(FAIL .. "edp", 0, 0)
frames(16)
T.equal(get(HYD .. "light/eng_press", 0), 0, "EDP 1 repaired: ENGINE PRESS 1 out")
T.equal(get(ADVISORY, 210), 0, "EDP 1 repaired: no HYD PRESS ENG 1")
-- demand pump 2 ON, then failed: DEMAND PRESS 2, HYD PRESS DEM 2
rt:set(SEL, 1, 2)
frames(3)
T.check(get(HYD .. "dem_pressure_2") > 2900, "selector 2 ON: ACMP 2 runs")
rt:set(FAIL .. "demand_pump", 1, 1)
frames(3)
T.equal(get(HYD .. "dem_pressure_2"), 0, "fail demand pump 2: no pressure")
T.equal(get(HYD .. "light/dem_press", 1), 1, "fail demand pump 2: DEMAND PRESS 2")
T.equal(get(ADVISORY, 207), 1, "fail demand pump 2: HYD PRESS DEM 2")
T.check(get(HYD .. "pressure_2") > 2800, "fail demand pump 2: EDP 2 keeps system 2")
rt:set(FAIL .. "demand_pump", 1, 0)
frames(3)
T.check(get(HYD .. "dem_pressure_2") > 2900, "demand pump 2 repaired: it runs again")
T.equal(get(ADVISORY, 207), 0, "demand pump 2 repaired: no HYD PRESS DEM 2")
rt:set(SEL, 1, 1)
frames(16)
-- a leak in system 3: drains it in 120 s (estimate); repaired: full again
rt:set(FAIL .. "leak", 2, 1)
frames(30)
T.check(get(HYD .. "res_3") < 0.8 and get(HYD .. "res_3") > 0.65, "fail leak 3: a quarter gone in 30 s (" .. get(HYD .. "res_3") .. ")")
T.equal(get(HYD .. "res_1"), 1, "fail leak 3: system 1 untouched")
frames(55)
T.check(get(HYD .. "res_3") <= 0.34, "fail leak 3: LO after 85 s (" .. get(HYD .. "res_3") .. ")")
T.equal(get(ADVISORY, 220), 1, "fail leak 3: >HYD QTY LOW 3")
rt:set(FAIL .. "leak", 2, 0)
frames(1)
T.equal(get(HYD .. "res_3"), 1, "leak 3 repaired: quantity back to 1.00")
T.equal(get(ADVISORY, 220), 0, "leak 3 repaired: no >HYD QTY LOW 3")
frames(3)

-- STATUS slots (laminar/B747/CAS/status_status, ATA29_32 p.137): engines
-- running, ENGINE pump 2 OFF: HYD PRESS ENG 2 (slot 1) and nothing else
rt:set(SW, 31, 0)
frames(4)
T.equal(get(STATUS, 1), 1, "STATUS: HYD PRESS ENG 2 with its pump OFF")
T.equal(get(STATUS, 0), 0, "STATUS: no HYD PRESS ENG 1")
for slot = 4, 19 do
    T.equal(get(STATUS, slot), 0, "STATUS: slot " .. slot .. " clear")
end
rt:set(SW, 31, 1)
frames(4)
T.equal(get(STATUS, 1), 0, "STATUS: HYD PRESS ENG 2 gone with its pump ON")

-- (2026-12-04, N19-FAIL-01; notes/ATA-29.md §18) engine pump 2's pressure
-- switch failed (fail/edp_press_switch[1]), then its pump OFF: no ENGINE
-- PRESS 2, no HYD PRESS ENG 2, no STATUS, DEMAND 2 AUTO does not start;
-- system 2 lost (HYD PRESS SYS 2). Cleared: ACMP 2 runs
frames(12)                     -- ACMP 2 stops 14 s after the pump went ON
T.equal(get(HYD .. "dem_pressure_2"), 0, "(ACMP 2 stopped)")
rt:set(FAIL .. "edp_press_switch", 1, 1)
rt:set(SW, 31, 0)
frames(8)
T.equal(get(HYD .. "light/eng_press", 1), 0, "switch 2 failed, EDP 2 OFF: no ENGINE PRESS 2")
T.equal(get(ADVISORY, 211), 0, "no HYD PRESS ENG 2")
T.equal(get(STATUS, 1), 0, "no STATUS HYD PRESS ENG 2")
T.equal(get(HYD .. "dem_pressure_2"), 0, "DEMAND 2 AUTO does not start (MMEL p.178)")
T.equal(get(CAUTION, 41), 1, "system 2 lost: HYD PRESS SYS 2")
T.equal(get(SYN .. "edp", 1), 4, "the synoptic EDP 2 OFF (its switch)")
rt:set(FAIL .. "edp_press_switch", 1, 0)
frames(4)
T.check(get(HYD .. "dem_pressure_2") > 2900 and get(HYD .. "pressure_2") > 2800, "cleared: ACMP 2 runs, system 2 back")
T.equal(get(HYD .. "light/eng_press", 1), 1, "cleared: ENGINE PRESS 2")
rt:set(SW, 31, 1)
frames(16)
T.equal(get(HYD .. "dem_pressure_2"), 0, "EDP 2 ON: ACMP 2 stops 14 s later")
-- reservoir 3's pressurization lost (fail/rsvr_press[2]): its RSVR PRESS
-- (STATUS slot 14, the synoptic) about 10 min on, the others not (ATA29_32
-- p.38; the decay an estimate); cleared, back
rt:set(FAIL .. "rsvr_press", 2, 1)
frames(300)
T.equal(get(STATUS, 14), 0, "reservoir 3 failed, 5 min: still above 6.3 psig")
frames(330)
T.equal(get(STATUS, 14), 1, "10 min: STATUS HYD RSVR PRESS 3")
T.equal(get(SYN .. "rsvr_press", 2), 1, "the synoptic RSVR PRESS 3")
T.equal(get(STATUS, 12) + get(STATUS, 13) + get(STATUS, 15), 0, "no RSVR PRESS 1, 2, 4")
rt:set(FAIL .. "rsvr_press", 2, 0)
frames(0.2)
T.equal(get(STATUS, 14), 0, "cleared: no HYD RSVR PRESS 3")
T.equal(get(SYN .. "rsvr_press", 2), 0, "cleared: no RSVR PRESS 3 on the synoptic")

-- fire switch 3: the synoptic's SOV 3 closes; EDP 3 shows ON amber
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 1)
frames(4)
T.equal(get(SYN .. "sov", 2), 0, "fire 3: synoptic SOV 3 closed")
T.equal(get(SYN .. "edp", 2), 1, "fire 3: synoptic EDP 3 ON amber")
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 0)
-- no bleed: the reservoirs lose pressure (5 min, estimate): RSVR PRESS
rt:set("laminar/B747/air/duct_pressure_L", 0)
rt:set("laminar/B747/air/duct_pressure_R", 0)
frames(900)
T.equal(get(SYN .. "rsvr_press", 0), 1, "no bleed: synoptic RSVR PRESS 1")

-- the AFDS (B747.19.xt.afds_control.lua, 4-1 step 2b): with the A/P off
-- its elevator and aileron commands go back to neutral at 1 per second
-- (they stayed before), and there is no autotrim command
rt:set("laminar/B747/autopilot/servos_on", 0)
rt:set("laminar/B747/flt_ctrls/sim_pitch_ratio", 0.4)
rt:set("laminar/B747/flt_ctrls/sim_roll_ratio", -0.3)
frames(0.1)
T.near(get("laminar/B747/flt_ctrls/sim_pitch_ratio"), 0.3, 1e-6, "A/P off: the elevator command going back")
T.near(get("laminar/B747/flt_ctrls/sim_roll_ratio"), -0.2, 1e-6, "and the aileron command")
frames(0.5)
T.equal(get("laminar/B747/flt_ctrls/sim_pitch_ratio"), 0, "elevator command at neutral")
T.equal(get("laminar/B747/flt_ctrls/sim_roll_ratio"), 0, "aileron command at neutral")
T.equal(get("laminar/B747/flt_ctrls/stab_trim/autotrim_cmd"), 0, "no autotrim command")
-- the roll laws' command (6-3 step 2a): with roll_law 1 the servo law flies
-- roll_cmd, not X-Plane's F/D roll
rt:set("sim/time/total_running_time_sec", 1000)
rt:set("laminar/B747/autopilot/servos_on", 1)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 6)
rt:set("laminar/B747/autopilot/roll_law", 1)
rt:set("laminar/B747/autopilot/roll_cmd", 10)
rt:set("sim/cockpit2/autopilot/flight_director_roll_deg", -20)
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", 0)
frames(0.2)
T.check(get("laminar/B747/flt_ctrls/sim_roll_ratio") > 0, "the roll law's 10 right, not X-Plane's 20 left: the ailerons right")
T.near(get("laminar/B747/autopilot/flight_director_roll_deg"), 10, 1e-6, "the F/D roll: the law's")
rt:set("laminar/B747/autopilot/servos_on", 0)
rt:set("laminar/B747/autopilot/roll_law", 0)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 0)
frames(1)
T.equal(get("laminar/B747/flt_ctrls/sim_roll_ratio"), 0, "A/P off: back to neutral")
-- the A/P's attitude loop (6-3, after step 3b): the autotrim from 0.4
-- degrees of the elevator servo command until back within 0.25 (0.6 with
-- the G/S captured: ATA22 p.149; before, 0.005 of the travel in ALT HOLD,
-- no band), the travel X-Plane's (22 degrees up, 17 down); the
-- stabilizer's trim given back by the elevator integrator (ATA22 p.333)
local ELEV, AUTOTRIM = "laminar/B747/flt_ctrls/sim_pitch_ratio", "laminar/B747/flt_ctrls/stab_trim/autotrim_cmd"
rt:set("sim/aircraft/controls/acf_elev_up", 22)
rt:set("sim/aircraft/controls/acf_elev_dn", 17)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 288)   -- the gains as set (from 250 kt up)
rt:set("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot", 5000)
rt:set("sim/flightmodel2/controls/elevator_trim", 0)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 9)
rt:set("laminar/B747/autopilot/pitch_law", 1)
rt:set("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot", 2)
rt:set("laminar/B747/autopilot/pitch_cmd", 2)
rt:set("laminar/B747/autopilot/servos_on", 1)
frames(1)
-- the servo command (degrees) one frame before against the autotrim command
local function deg_of(r) return r >= 0 and r * 22 or r * 17 end
local prev = get(ELEV)
local bad, on_at, held_at, off_at = nil, nil, nil, nil
local function step(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        rt:frame(1 / 30)
        local d, cmd = deg_of(prev), get(AUTOTRIM)
        if math.abs(d) > 0.4 and cmd ~= (d > 0 and 1 or -1) then bad = bad or ("not trimming at " .. d) end
        if math.abs(d) < 0.25 and cmd ~= 0 then bad = bad or ("trimming at " .. d) end
        if cmd == 1 and not on_at then on_at = d end
        if cmd == 1 and d > 0.25 and d < 0.4 then held_at = held_at or d end
        if on_at and cmd == 0 and not off_at then off_at = d end
        prev = get(ELEV)
    end
end
-- 0.5 degree of pitch up asked: the elevator up past 0.4 degrees
rt:set("laminar/B747/autopilot/pitch_cmd", 2.5)
step(3)
T.check(on_at ~= nil and on_at > 0.4, "the autotrim from 0.4 degrees up (" .. tostring(on_at) .. ")")
-- then 0.1 degree down: the elevator back through the band as the integral
-- runs down (since 2026-11-24 the integral is a third of the proportional
-- a second: with 0.5 degree down the command went from above the band
-- to under it in a frame)
rt:set("laminar/B747/autopilot/pitch_cmd", 1.9)
step(14)
T.check(held_at ~= nil, "trimming on between 0.4 and 0.25 degrees (the band: " .. tostring(held_at) .. ")")
T.check(off_at ~= nil and off_at < 0.25, "off within 0.25 degrees (" .. tostring(off_at) .. ")")
T.check(bad == nil, "the autotrim command by the band all along (" .. tostring(bad) .. ")")
-- the G/S captured: on from 0.6 degrees
rt:set("laminar/B747/autopilot/pitch_cmd", 2)
step(4)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 2)
on_at = nil
local last_cmd = get(AUTOTRIM)
rt:set("laminar/B747/autopilot/pitch_cmd", 2.5)
for _ = 1, 150 do
    rt:frame(1 / 30)
    local d, cmd = deg_of(prev), get(AUTOTRIM)
    if cmd == 1 and last_cmd ~= 1 and not on_at then on_at = d end
    last_cmd = cmd
    prev = get(ELEV)
end
T.check(on_at ~= nil and on_at > 0.6, "G/S: the nose up autotrim from 0.6 degrees (" .. tostring(on_at) .. ")")
-- steady, the stabilizer trimmed 0.05 nose up: the elevator command 0.95
-- times that less (since 2026-11-22: the stabilizer at 1 degree a unit
-- halved the trim ratio's degrees; before 1.9)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 9)
rt:set("laminar/B747/autopilot/pitch_cmd", 2)
step(6)
local before = get(ELEV)
rt:set("sim/flightmodel2/controls/elevator_trim", 0.05)
frames(1)
T.near(before - get(ELEV), 0.95 * 0.05, 0.005, "the stabilizer 0.05 nose up: the elevator 0.0475 less (" .. before .. " to " .. get(ELEV) .. ")")
-- the attitude rate (ATA22 p.330): 1 degree a second nose up, the
-- elevator command 0.06 less at 288 kt (since 2026-11-22 at least 0.06
-- from about 200 kt up: the cruise's 3.4 s swing with the downwash's
-- correction; before 0.03)
-- (2026-11-24, the 2026-11-23 review's FCTL-1) The command is in the up
-- travel's units and nose down it is written times up over down (22 / 17):
-- the same degrees of elevator both ways, 0.06 of 22 degrees (before, the
-- ratio moved 0.06 on either side: nose down 17 / 22 of the degrees)
local e0 = get(ELEV)
rt:set("sim/flightmodel/position/Q", 1)
frames(1)
T.near(deg_of(e0) - deg_of(get(ELEV)), 0.06 * 22, 0.1, "pitching up 1 degree a second: the elevator 1.32 degrees less, 0.06 of the up travel (" .. e0 .. " to " .. get(ELEV) .. ")")
-- at 210 kt still 0.06 (the speed's schedule 0.03 x 1.42 ^ 1.5 = 0.051 is
-- under it)
rt:set("sim/flightmodel/position/Q", 0)
frames(2)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 210)
frames(1)
e0 = get(ELEV)
rt:set("sim/flightmodel/position/Q", 1)
frames(1)
T.near(deg_of(e0) - deg_of(get(ELEV)), 0.06 * 22, 0.1, "at 210 kt the pitch rate's floor: the elevator 1.32 degrees less (" .. e0 .. " to " .. get(ELEV) .. ")")
-- the gains by airspeed: at 150 kt the attitude error's (250 / 150) squared,
-- 2.78 times (under 145 kt 3 times), the attitude rate's that to the 1.5,
-- 4.6 times
rt:set("sim/flightmodel/position/Q", 0)
frames(2)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 150)
frames(1)
e0 = get(ELEV)
rt:set("sim/flightmodel/position/Q", 1)
frames(1)
T.near(deg_of(e0) - deg_of(get(ELEV)), 0.03 * ((250 / 150) ^ 2) ^ 1.5 * 22, 0.2, "at 150 kt the pitch rate's 4.6 times: the elevator 3.06 degrees less, 0.139 of the up travel (" .. e0 .. " to " .. get(ELEV) .. ")")
-- nose down the ratio is the up travel's units times 22 / 17: from a
-- nose-down elevator the same pitch rate moves the ratio 22 / 17 as far
rt:set("sim/flightmodel/position/Q", 2)
frames(1)
local e1 = get(ELEV)
T.check(e1 < e0 and e1 < 0, "pitching up 2 degrees a second: the elevator nose down (" .. e1 .. ")")
rt:set("sim/flightmodel/position/Q", 3)
frames(1)
T.near(e1 - get(ELEV), 0.03 * ((250 / 150) ^ 2) ^ 1.5 * 22 / 17, 0.01, "nose down, another degree a second: the ratio 22 / 17 of 0.139 (" .. e1 .. " to " .. get(ELEV) .. ")")
T.near(deg_of(e1) - deg_of(get(ELEV)), 0.03 * ((250 / 150) ^ 2) ^ 1.5 * 22, 0.2, "the same 3.06 degrees of elevator")
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 288)
rt:set("sim/flightmodel/position/Q", 0)
rt:set("sim/flightmodel2/controls/elevator_trim", 0)
rt:set("laminar/B747/autopilot/servos_on", 0)
rt:set("laminar/B747/autopilot/pitch_law", 0)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 0)
frames(1)
-- 6-3 step 6c (ATA22 p.147): the autotrim down to the touchdown (before,
-- none under 500 ft RA), none in ROLLOUT; in LAND 2 the full rate under
-- 120 ft with both SRMs valid (before, with the old autoland, LAND 3 too)
-- and the bias to nose up trim, the elevator held 1 degree nose down (an
-- estimate), from 120 ft (190 with one SRM) until a go-around
local FRAT, STATUS, SRMV = "laminar/B747/flt_ctrls/stab_trim/frat", "laminar/B747/autopilot/AFDS/status_annun_pilot",
    "laminar/B747/flt_ctrls/stab_trim/srm_valid"
local RA_C = "sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot"
rt:set(SRMV, 0, 1)
rt:set(SRMV, 1, 1)
rt:set(RA_C, 300)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 9)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 3)
rt:set("laminar/B747/autopilot/pitch_law", 1)
rt:set("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot", 2)
rt:set("laminar/B747/autopilot/pitch_cmd", 2)
rt:set("laminar/B747/autopilot/servos_on", 1)
frames(2)
rt:set("laminar/B747/autopilot/pitch_cmd", 2.5)
frames(3)
T.equal(get(AUTOTRIM), 1, "6c: 300 ft RA, the elevator up: nose up autotrim (before, none under 500 ft)")
T.equal(get(FRAT), 0, "not LAND 2: no full rate")
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 4)
frames(0.2)
T.equal(get(AUTOTRIM), 0, "ROLLOUT: no autotrim")
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 3)
rt:set(STATUS, 3)
rt:set(RA_C, 100)
frames(0.2)
T.check(get(AUTOTRIM) == 1 and get(FRAT) == 1, "LAND 2 at 100 ft, both SRMs: the full rate")
rt:set(STATUS, 4)
frames(0.2)
T.check(get(AUTOTRIM) == 1 and get(FRAT) == 0, "LAND 3: not the full rate")
-- the bias: the A/P in again holding the attitude (the elevator near
-- neutral, no trim; in the mock the stabilizer and the pitch stand still),
-- then LAND 2 at 100 ft: nose up trim; G/A cancels it
rt:set("laminar/B747/autopilot/servos_on", 0)
frames(3)
rt:set("laminar/B747/autopilot/pitch_cmd", 2)
rt:set("laminar/B747/autopilot/servos_on", 1)
frames(2)
T.check(math.abs(deg_of(get(ELEV))) < 0.25 and get(AUTOTRIM) == 0, "LAND 3, the attitude held: the elevator near neutral, no trim")
rt:set(STATUS, 3)
frames(0.2)
T.equal(get(AUTOTRIM), 1, "LAND 2 under 120 ft: the bias, nose up trim with the elevator near neutral")
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 1)
frames(0.2)
T.equal(get(AUTOTRIM), 0, "G/A: the bias cancelled")
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 2)
rt:set(STATUS, 4)
frames(0.2)
rt:set(RA_C, 150)
rt:set(STATUS, 3)
frames(0.2)
T.equal(get(AUTOTRIM), 0, "LAND 2 at 150 ft, both SRMs: no bias yet (from 120 ft)")
rt:set(SRMV, 1, 0)
frames(0.2)
T.equal(get(AUTOTRIM), 1, "one SRM valid: the bias from 190 ft")
rt:set(SRMV, 1, 1)
rt:set(STATUS, 0)
rt:set(RA_C, 5000)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 9)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 0)
rt:set("laminar/B747/autopilot/servos_on", 0)
rt:set("laminar/B747/autopilot/pitch_law", 0)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 0)
frames(1)
-- the A/P going in (6-3 step 3c; ATA22 p.332, p.348: the elevator and
-- aileron trim integrators synchronized to the surfaces while the A/P is
-- off): it holds the column and the wheel where the pilot had them, at
-- once (before, nothing for 2 s, then from neutral and the integrators'
-- last values)
local AIL = "laminar/B747/flt_ctrls/sim_roll_ratio"
rt:set("sim/cockpit2/controls/yoke_pitch_ratio", 0.15)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", -0.1)
rt:set("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot", 7)
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", 0)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 1)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 6)
rt:set("laminar/B747/autopilot/pitch_law", 1)
rt:set("laminar/B747/autopilot/pitch_cmd", 7)
rt:set("laminar/B747/autopilot/roll_law", 1)
rt:set("laminar/B747/autopilot/roll_cmd", 0)
frames(2)
T.equal(get(ELEV), 0, "A/P off: no A/P elevator command, the pilot flies")
T.equal(get(AIL), 0, "and no A/P aileron command")
rt:set("laminar/B747/autopilot/servos_on", 1)
frames(1 / 30)
-- the pilot lets go
rt:set("sim/cockpit2/controls/yoke_pitch_ratio", 0)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
frames(0.5)
T.near(get(ELEV), 0.15, 0.02, "A/P in: the elevator where the column was (" .. get(ELEV) .. ")")
T.near(get(AIL), -0.1, 0.02, "and the ailerons where the wheel was (" .. get(AIL) .. ")")
frames(2)
T.near(get(ELEV), 0.15, 0.02, "held there, the pitch on the command (" .. get(ELEV) .. ")")
-- the inner roll loop (6-3 step 4d; ATA22 p.348-349): the aileron trim
-- integrator takes the bank's error in (a wing held down, as a sideslip's
-- roll does, gets more aileron with time; before, 0.05 a degree and no more),
-- the roll rate and the yaw rate against it (the same gains at all speeds)
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", -2)
frames(1)
local a1 = get(AIL)
frames(4)
T.check(get(AIL) > a1 + 0.1, ("2 degrees left held: the integral adds right aileron (%.3f, then %.3f)"):format(a1, get(AIL)))
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", 0)
frames(3)
local a0 = get(AIL)
rt:set("sim/flightmodel/position/P", -3)
frames(1)
T.check(get(AIL) > a0 + 0.05, "rolling left 3 degrees a second on the command: right aileron (the roll rate)")
rt:set("sim/flightmodel/position/P", 0)
rt:set("sim/flightmodel/position/R", 2)
frames(1)
T.check(get(AIL) < a0, "yawing right: left aileron against the roll it brings")
rt:set("sim/flightmodel/position/R", 0)
-- a single channel's aileron command limited to 25 degrees of wheel (6-3
-- step 5a; ATA22 p.316, p.320); with two channels the whole wheel
rt:set("laminar/B747/autopilot/cmd_L_mode/status", 1)
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", -20)
frames(4)
T.near(get(AIL), 25 / 90, 1e-3, "5a: a single channel, 20 degrees left held: 25 degrees of wheel (" .. get(AIL) .. ")")
rt:set("laminar/B747/autopilot/cmd_C_mode/status", 1)
frames(3)
T.check(get(AIL) > 25 / 90 + 0.1, "two channels: past it (" .. get(AIL) .. ")")
rt:set("laminar/B747/autopilot/cmd_L_mode/status", 0)
rt:set("laminar/B747/autopilot/cmd_C_mode/status", 0)
rt:set("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot", 0)
rt:set("laminar/B747/autopilot/servos_on", 0)
rt:set("laminar/B747/autopilot/pitch_law", 0)
rt:set("laminar/B747/autopilot/roll_law", 0)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 0)
rt:set("laminar/B747/autopilot/FMA/active_roll_mode", 0)
frames(1)

-- lateral control (B747.19.lateral_model.lua, 4-1 step 4): the controlObject
-- rows make the control wheel's angle from the pilots', the A/P's and the
-- aileron trim's inputs (run here as XTLua runs them); the hydraulics
-- module makes the aileron programmers' and the spoiler mixers' commands
-- through its pressure gates, and X-Plane's surfaces
local function co_frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        rt:apply_control_objects()
        rt:frame(1 / 30)
    end
end
local FC = "laminar/B747/flt_ctrls/"
local WHEEL = "laminar/B747/cablecontrols/wheel"
local share45 = (45 - 11) / (90 - 11)       -- the spoilers' share of roll at 45 degrees of wheel
rt:set(FC .. "left_outer_aileron_lockout", 1)
rt:set(FC .. "right_outer_aileron_lockout", -1)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0.5)
co_frames(2)
T.near(get(WHEEL), 45, 1e-3, "half the wheel's travel: 45 degrees")
T.near(get(FC .. "l_aileron_inner"), 20, 0.05, "45 degrees of wheel: left inboard aileron full down (in proportion before: 10)")
T.near(get(FC .. "r_aileron_inner"), -20, 0.05, "right inboard aileron full up")
T.near(get(FC .. "l_aileron_outer"), 15, 0.05, "left outboard aileron 15 down")
T.near(get(FC .. "r_aileron_outer"), -24.65, 0.05, "right outboard aileron 24.65 up (25 at 47 degrees)")
T.near(get("sim/flightmodel/controls/wing2l_ail1def"), 20, 0.05, "X-Plane's left inboard aileron")
T.near(get("sim/flightmodel/controls/wing4r_ail2def"), -24.65, 0.05, "X-Plane's right outboard aileron")
T.near(get(FC .. "spoilers", 12), 45 * share45, 0.05, "roll right: right spoiler 12 up past the pickup")
T.near(get(FC .. "spoilers", 8), 20 * share45, 0.05, "right spoiler 8 (20 at most)")
T.near(get(FC .. "spoilers", 1), 0, 1e-3, "left spoiler 1 stays down")
T.near(get("sim/flightmodel/controls/wing2r_spo1def"), 45 * share45, 0.05, "X-Plane's wing 2 spoiler (spoiler 9: nothing moved it before)")
rt:set(FC .. "left_outer_aileron_lockout", 0)
co_frames(2)
T.near(get(FC .. "l_aileron_outer"), 0, 0.05, "outboard ailerons locked out: neutral")
rt:set(FC .. "left_outer_aileron_lockout", 1)
-- the aileron trim: 6 units (X-Plane's full trim) are 47 degrees of wheel
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
rt:set("sim/cockpit2/controls/aileron_trim", 1)
co_frames(2)
T.near(get(WHEEL), 47, 0.01, "full aileron trim: the wheel's neutral 47 degrees over (ATA27 p.76; a full wheel before)")
T.near(get(FC .. "l_aileron_inner"), 20, 0.05, "full trim: the inboard aileron at 20")
rt:set("sim/cockpit2/controls/aileron_trim", 0)
-- the speedbrakes at the flight detent with roll: the left wing's spoilers
-- go down from their speedbrake positions; spoilers 6 and 7 on X-Plane's
-- speedbrake 1 (no surface before)
rt:set("laminar/B747/flt_ctrls/speedbrake_lever", 0.53)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0.5)
co_frames(2)
T.near(get(FC .. "spoilers", 3), 45 - 45 * share45, 0.05, "flight detent, roll right: left spoiler 3 lowered from 45")
T.near(get(FC .. "spoilers", 10), 45, 0.05, "right spoiler 10 at 45")
T.near(get(FC .. "spoilers", 5), 20 - 20 * share45, 0.05, "left spoiler 5 lowered from 20")
T.near(get(FC .. "spoilers", 6), 20, 0.05, "spoiler 6 at 20")
T.near(get("sim/flightmodel2/wing/speedbrake1_deg", 0), 20, 0.05, "X-Plane's speedbrake 1, left: spoiler 6")
T.near(get("sim/flightmodel2/wing/speedbrake1_deg", 1), 20, 0.05, "X-Plane's speedbrake 1, right: spoiler 7")
T.near(get("sim/flightmodel/controls/wing2l_spo1def"), 45 - 45 * share45, 0.05, "X-Plane's wing 2 spoiler, left: spoiler 4")
T.near(get("sim/flightmodel/controls/wing3l_spo2def"), 45 - 45 * share45, 0.05, "X-Plane's wing 3 spoiler 2, left: spoiler 3")
-- in the air the speedbrake's share on X-Plane's surfaces at 0.36 (補正:
-- notes/AERO.md §3.15), the 3D's at the real angles, the roll's share in full
rt:set("laminar/B747/gear/air_ground/pri_air", 1)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 200)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
co_frames(4)
T.near(get(FC .. "spoilers", 3), 45, 0.05, "in the air, flight detent: spoiler 3 at 45 (the 3D)")
T.near(get("sim/flightmodel/controls/wing3l_spo2def"), 45 * 0.36, 0.1, "X-Plane's spoiler 3 at 0.36 of its speedbrake 45")
T.near(get("sim/flightmodel2/wing/speedbrake1_deg", 0), 20 * 0.36, 0.1, "X-Plane's speedbrake 1 (spoiler 6) at 0.36 of 20")
-- (2026-12-04, GAP N19-FCTL-02) faster, the spoilers' blowdown: at 340 kt
-- EAS spoiler 3 no higher than 28.29 x q(358.5 kt) / q(340 kt), 31.5 degrees
-- (NASA_SIM p.387), the 3D's too; X-Plane's at the share of that, the share
-- 0.36 x 240 / IAS above 240 kt as before (FCTM p.138's 340 kt); spoiler 6
-- not blown down
do
    local function q_eas(kt) return 0.5 * 1.225 * (kt * 0.514444) ^ 2 end
    local b3 = 28.29 * q_eas(358.5) / q_eas(340)
    local k = 0.36 * 240 / 340
    rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 340)
    rt:set("sim/flightmodel/misc/Qstatic", q_eas(340))
    co_frames(1)
    T.near(get(FC .. "spoilers", 3), b3, 0.05, "340 kt EAS: spoiler 3 blown down to " .. b3)
    T.near(get("sim/flightmodel/controls/wing3l_spo2def"), k * b3, 0.05, "X-Plane's at 0.36 x 240 / 340 of it (" .. k * b3 .. "; FCTM's 340 kt)")
    T.near(get(FC .. "spoilers", 6), 20, 0.05, "spoiler 6 at its 20")
    T.near(get("sim/flightmodel2/wing/speedbrake1_deg", 0), 20 * k, 0.1, "X-Plane's speedbrake 1 (spoiler 6) at 0.36 x 240 / 340 of 20")
    rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 200)
    rt:set("sim/flightmodel/misc/Qstatic", q_eas(200))
    co_frames(1)
    T.near(get(FC .. "spoilers", 3), 45, 0.05, "200 kt: spoiler 3 at 45 again")
    rt:set("sim/flightmodel/misc/Qstatic", 0)
end
-- (2026-11-23 review FCTL-5) the lever moved in the air: X-Plane's spoiler
-- follows the 3D's at 0.36 of it frame by frame. Before, the frame the lever
-- went DN it jumped from 16.2 to 40.5 degrees (the whole lag of the 3D's
-- spoiler, with nothing taken off), and going out it stayed at 0 for 9 frames
do
    local XSP3, SPL, SBL = "sim/flightmodel/controls/wing3l_spo2def", FC .. "spoilers", "laminar/B747/flt_ctrls/speedbrake_lever"
    local function watch(lever, seconds)
        rt:set(SBL, lever)
        local peak, off, first = 0, 0, nil
        for f = 1, math.floor(seconds * 30 + 0.5) do
            rt:apply_control_objects()
            rt:frame(1 / 30)
            local x, a = get(XSP3), get(SPL, 3)
            peak, off = math.max(peak, x), math.max(off, math.abs(x - 0.36 * a))
            first = first or x
        end
        return peak, off, first
    end
    local peak, off = watch(0, 2)
    T.check(peak <= 45 * 0.36 + 0.01, "in the air, lever DN: X-Plane's spoiler 3 never above its 16.2 degrees (" .. peak .. ")")
    T.check(off < 0.01, "... and at 0.36 of the 3D's spoiler 3 every frame (" .. off .. " off)")
    local _, off2, first = watch(0.53, 4)
    T.check(first > 0, "lever back to the flight detent: X-Plane's spoiler 3 moves the first frame (" .. first .. ")")
    T.check(off2 < 0.01, "... at 0.36 of the 3D's every frame (" .. off2 .. " off)")
    T.near(get(XSP3), 45 * 0.36, 0.01, "... and at 16.2 again")
end
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0.5)
co_frames(2)
T.near(get("sim/flightmodel/controls/wing3l_spo2def"), 0, 0.1, "roll right: X-Plane's left spoiler 3 down to 0 (the 3D's 45 less the roll's 19.4)")
T.near(get("sim/flightmodel/controls/wing3r_spo2def"), 45 * 0.36, 0.1, "the right spoiler 10: 0.36 of 45 (the 3D's at its stop)")
rt:set("laminar/B747/gear/air_ground/pri_air", 0)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
rt:set("laminar/B747/flt_ctrls/speedbrake_lever", 0)
-- (the spoilers at 75 degrees a second since 2026-12-04, GAP N19-FCTL-03;
-- before, a tenth of the way each frame: 4 s for the last 0.05)
co_frames(4)
for n = 1, 12 do T.near(get(FC .. "spoilers", n), 0, 0.05, "lever DN, wheel centred: spoiler " .. n .. " down") end

-- FLT CONTROL HYD POWER (4-1 step 4): the switches by command (the 3D has
-- none), a valve's travel 2 s (estimate), >FLT CONT VLVS while one is not
-- fully open (FCOM p.940, p.957); the wing valves take their systems from
-- the ailerons and spoilers, the tail valves from the elevators, rudders
-- and yaw dampers
local HP = "laminar/B747/flt_ctrls/hyd_power/"
local hyd_ns = rt.modules[1].ns
rt:command(HP .. "wing_1")
co_frames(1)
T.equal(get(HP .. "wing_shut", 0), 1, "WING 1 switch at SHUT OFF")
T.near(get(HP .. "wing_valve_shut", 0), 0.5, 0.05, "its valve halfway after 1 s")
T.equal(get(ADVISORY, 143), 1, ">FLT CONT VLVS while a valve is not fully open")
co_frames(1.5)
T.equal(get(HP .. "wing_valve_shut", 0), 1, "the valve shut after 2 s")
rt:command(HP .. "wing_3")
co_frames(2.5)
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0.5)
co_frames(2)
T.near(get(FC .. "l_aileron_inner"), 0, 0.5, "WING 1 and 3 shut: the left inboard aileron (systems 1, 3) does not move")
T.near(get(FC .. "r_aileron_inner"), -20, 0.05, "the right inboard aileron (systems 2, 4) does")
rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
rt:command(HP .. "wing_1")
rt:command(HP .. "wing_3")
co_frames(3)
T.equal(get(HP .. "wing_valve_shut", 0), 0, "WING 1 open again")
T.equal(get(ADVISORY, 143), 0, "all open: no >FLT CONT VLVS")
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(3), true, "the upper yaw damper: system 3 through tail valve 3")
rt:command(HP .. "tail_3")
co_frames(2.5)
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(3), false, "TAIL 3 shut: no hydraulics for the upper yaw damper")
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(2), true, "the lower one keeps system 2")
rt:command(HP .. "tail_3")
co_frames(2.5)
T.equal(get(HP .. "tail_valve_shut", 2), 0, "TAIL 3 open again")

-- (2026-12-04, GAP N19-FCTL-03) the surfaces at the 747-100's average rates
-- in X-Plane's time (NASA_SIM p.42: B747.19.surface_model.lua), slower with
-- one of a surface's two systems shut off; before, a set amount each XTLua
-- tick (the elevators and ailerons about 50 degrees a second, the rudders
-- and spoilers a tenth of the way left). Watched frame by frame: the
-- largest move in a frame, as degrees a second
do
    local function watch(name, i, seconds)
        local worst, last = 0, get(name, i)
        for _ = 1, math.floor(seconds * 30 + 0.5) do
            rt:apply_control_objects()
            rt:frame(1 / 30)
            local v = get(name, i)
            worst = math.max(worst, math.abs(v - last) * 30)
            last = v
        end
        return worst, last
    end
    local function rate(name, i, input, value, seconds, want, what)
        rt:set(input, value)
        local r = watch(name, i, seconds)
        T.near(r, want, 0.3, what .. " (" .. r .. ")")
    end
    local PITCH, ROLL, YAW = "sim/cockpit2/controls/yoke_pitch_ratio", "sim/cockpit2/controls/yoke_roll_ratio", "sim/cockpit2/controls/yoke_heading_ratio"
    -- a frame before the surfaces start: the control objects' two rows (the
    -- yoke's ratio to the custom ratio to the cable's command) take one
    local LAG = 1 / 30
    -- the elevators (inboard on two systems, outboard on one) and the
    -- ailerons (two each), all systems
    rate(FC .. "l_elev_inner", nil, PITCH, 1, 0.3, 37, "the left inboard elevator up at 37 degrees a second")
    T.near(get(FC .. "l_elev_outer"), get(FC .. "l_elev_inner"), 0.01, "the outboard with it")
    rate(FC .. "l_elev_inner", nil, PITCH, -1, 0.3, 37, "down at 37")
    rt:set(PITCH, 0)
    co_frames(2)
    rate(FC .. "l_aileron_inner", nil, ROLL, 0.5, 0.2, 40, "the left inboard aileron down at 40")
    T.near(get(FC .. "r_aileron_inner"), -45 * (0.2 - LAG), 0.3, "the right one up at 45")
    rt:set(ROLL, 0)
    co_frames(2)
    rate(FC .. "l_aileron_outer", nil, ROLL, 0.5, 0.2, 45, "the left outboard aileron down at 45")
    T.near(get(FC .. "r_aileron_outer"), -55 * (0.2 - LAG), 0.3, "the right one up at 55")
    rt:set(ROLL, 0)
    co_frames(2)
    -- TAIL 2 and WING 1 shut: the left inboard elevator (1, 2) on one, up at
    -- 26, down at 30; the right (3, 4) and the left outboard (1) as before.
    -- The left inboard aileron (1, 3) down at 27, up at 35; the left
    -- outboard (1, 2) down at 22, up at 45; the right ones as before
    rt:command(HP .. "tail_2")
    rt:command(HP .. "wing_1")
    co_frames(2.5)
    rate(FC .. "l_elev_inner", nil, PITCH, 1, 0.3, 26, "TAIL 2 shut: the left inboard elevator up at 26")
    T.near(get(FC .. "r_elev_inner"), -37 * (0.3 - LAG), 0.3, "the right inboard at 37")
    T.near(get(FC .. "l_elev_outer"), -37 * (0.3 - LAG), 0.3, "the left outboard (system 1 only) at 37")
    rate(FC .. "l_elev_inner", nil, PITCH, -1, 0.3, 30, "down at 30")
    rt:set(PITCH, 0)
    co_frames(2)
    rate(FC .. "l_aileron_inner", nil, ROLL, 0.5, 0.2, 27, "WING 1 shut: the left inboard aileron down at 27")
    T.near(get(FC .. "l_aileron_outer"), 22 * (0.2 - LAG), 0.3, "the left outboard down at 22")
    T.near(get(FC .. "r_aileron_inner"), -45 * (0.2 - LAG), 0.3, "the right inboard up at 45")
    rt:set(ROLL, 0)
    co_frames(2)
    rate(FC .. "l_aileron_inner", nil, ROLL, -0.5, 0.2, 35, "the left inboard up at 35")
    T.near(get(FC .. "l_aileron_outer"), -45 * (0.2 - LAG), 0.3, "the left outboard up at 45")
    rt:set(ROLL, 0)
    co_frames(2)
    rt:command(HP .. "tail_2")
    rt:command(HP .. "wing_1")
    co_frames(2.5)
    -- the rudders (upper 1, 3; lower 2, 4) at 50, with TAIL 1 shut the upper
    -- at 40 (the ratio changers at 1 here: no SRM module)
    rt:set(FC .. "rudder_ratio_upr", 1)
    rt:set(FC .. "rudder_ratio_lwr", 1)
    rate(FC .. "rudder_upr_pos", nil, YAW, 1, 0.3, 50, "the upper rudder at 50")
    T.near(get(FC .. "rudder_lwr_pos"), get(FC .. "rudder_upr_pos"), 0.5, "the lower with it")
    rt:set(YAW, 0)
    co_frames(2)
    rt:command(HP .. "tail_1")
    co_frames(2.5)
    rate(FC .. "rudder_upr_pos", nil, YAW, 1, 0.3, 40, "TAIL 1 shut: the upper rudder at 40")
    T.near(get(FC .. "rudder_lwr_pos"), 50 * (0.3 - LAG), 0.3, "the lower at 50")
    rt:set(YAW, 0)
    co_frames(2)
    rt:command(HP .. "tail_1")
    co_frames(2.5)
    -- the spoilers at 75, 6 and 7 at 25 (the flight detent: 0 to 20)
    rate(FC .. "spoilers", 10, ROLL, 1, 0.3, 75, "right spoiler 10 up at 75")
    rt:set(ROLL, 0)
    co_frames(2)
    rate(FC .. "spoilers", 6, "laminar/B747/flt_ctrls/speedbrake_lever", 0.53, 0.3, 25, "spoiler 6 at 25")
    T.near(get(FC .. "spoilers", 3), 75 * 0.3, 0.3, "spoiler 3 at 75 (the lever no control object: no frame's lag)")
    rt:set("laminar/B747/flt_ctrls/speedbrake_lever", 0)
    co_frames(2)
end

-- (2026-12-04, GAP N19-FCTL-02) the spoilers' blowdown: no higher than in
-- inverse proportion to the dynamic pressure through the 747-100's point
-- (NASA_SIM p.387: 358.5 kt EAS, full wheel, spoilers 1 and 12 at 41.84
-- degrees, 2-4 and 9-11 at 28.29, 5 and 8 at their 20)
do
    local function q_eas(kt) return 0.5 * 1.225 * (kt * 0.514444) ^ 2 end
    rt:set("sim/flightmodel/misc/Qstatic", q_eas(358.5))
    rt:set("sim/cockpit2/controls/yoke_roll_ratio", 1)
    co_frames(2)
    T.near(get(FC .. "spoilers", 12), 41.84, 0.05, "full wheel at 358.5 kt EAS: spoiler 12 at 41.84")
    for _, n in ipairs({9, 10, 11}) do T.near(get(FC .. "spoilers", n), 28.29, 0.05, "spoiler " .. n .. " at 28.29") end
    T.near(get(FC .. "spoilers", 8), 20, 0.05, "spoiler 8 at its 20")
    rt:set("sim/flightmodel/misc/Qstatic", q_eas(250))
    co_frames(1)
    T.near(get(FC .. "spoilers", 10), 45, 0.05, "at 250 kt EAS spoiler 10 at 45 again")
    rt:set("sim/flightmodel/misc/Qstatic", 0)
    rt:set("sim/cockpit2/controls/yoke_roll_ratio", 0)
    co_frames(2)
end

-- the old pitch law (B747.19.xt.afds_control.lua, until 6-3 step 3) with no
-- pitch law (here no AFDS model loaded: pitch_law 0): its capture window
-- latches no ALT HOLD, with no pitch mode nor with V/S inside it
-- (2026-11-09's audit: the mode flags are the AFDS model's; before, with
-- V/S it latched ALT HOLD, against afds_sync)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 0)
rt:set("laminar/B747/autopilot/altitude_hold_status", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 10000)
rt:set("laminar/B747/autopilot/altitude_dial_ft", 10050)
rt:set("laminar/B747/autopilot/ap_monitor/alt_capture_window", 500)
frames(3)
T.equal(get("laminar/B747/autopilot/altitude_hold_status"), 0, "no pitch mode: no ALT HOLD latched near the target")
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 7)
frames(3)
T.equal(get("laminar/B747/autopilot/altitude_hold_status"), 0, "V/S inside the window: no ALT HOLD latched by the old law (the AFDS model's)")
rt:set("laminar/B747/autopilot/altitude_hold_status", 2)
rt:set("laminar/B747/autopilot/FMA/active_pitch_mode", 0)
frames(3)
T.equal(get("laminar/B747/autopilot/altitude_hold_status"), 2, "and ALT HOLD set by the AFDS model not cleared by it")
rt:set("laminar/B747/autopilot/altitude_hold_status", 0)

-- the flaps' angle X-Plane gets (2026-10-30, a correction: notes/AERO.md
-- §3.10): the FCU's 20 degrees give X-Plane's wings the angle of the FCOM's
-- lift, the 3D flaps the actual 20; 30 as it is; between detents straight
for i = 0, 3 do rt:set("laminar/B747/flt_ctrls/fcu/te_deg", i, 20) end
frames(0.1)
T.near(get("laminar/B747/flt_ctrls/flaps", 1), 20, 1e-6, "flaps 20: the 3D flaps at 20")
T.near(get("sim/flightmodel/controls/wing3l_fla2def"), 15.1, 1e-6, "flaps 20: X-Plane's outboard flaps at 15.1")
T.near(get("sim/flightmodel/controls/wing1l_fla1def"), 15.1, 1e-6, "and the inboard")
for i = 0, 3 do rt:set("laminar/B747/flt_ctrls/fcu/te_deg", i, 30) end
frames(0.1)
T.near(get("sim/flightmodel/controls/wing2r_fla2def"), 30, 1e-6, "flaps 30: 30")
for i = 0, 3 do rt:set("laminar/B747/flt_ctrls/fcu/te_deg", i, 7.5) end
frames(0.1)
T.near(get("sim/flightmodel/controls/wing3r_fla2def"), 3.2 + 2.5 * (8.2 - 3.2) / 5, 1e-6, "7.5 on the way: straight between 5 and 10")
for i = 0, 3 do rt:set("laminar/B747/flt_ctrls/fcu/te_deg", i, 0) end
frames(0.1)
T.equal(get("sim/flightmodel/controls/wing3l_fla2def"), 0, "up: 0")

-- the yaw dampers (6-3 step 6a): the model's modes and INOP through its
-- glue (B747.19.xt.yaw_damper.lua): the switches, the buses, the IRUs, the
-- air/ground and the failures in; yaw_damper_upr_on, lwr_on (1 engaged)
-- and the modes out (the model: tests/autopilot/yd_model_test.lua)
local YDM, YD_UPR, YD_LWR = "laminar/B747/flt_ctrls/yaw_damper_mode", "laminar/B747/flt_ctrls/yaw_damper_upr_on",
    "laminar/B747/flt_ctrls/yaw_damper_lwr_on"
rt:set(SW, 82, 1)
rt:set(SW, 83, 1)
rt:set("laminar/B747/electrical/bus/stby_main", 1)
rt:set("laminar/B747/electrical/bus/bat_main", 1)
for i = 0, 2 do
    rt:set("laminar/B747/irs/att_valid", i, 0)
    rt:set("laminar/B747/irs/nav_valid", i, 0)
end
frames(0.5)
T.check(get(YDM, 0) == 6 and get(YD_UPR) == 0 and get(YD_LWR) == 0, "YD: the IRUs aligning: the fault INOP mode, both INOP")
for i = 0, 2 do
    rt:set("laminar/B747/irs/att_valid", i, 1)
    rt:set("laminar/B747/irs/nav_valid", i, 1)
end
frames(0.2)
T.check(get(YDM, 0) == 2 and get(YD_UPR) == 1 and get(YD_LWR) == 1, "YD: the IRUs into NAV: the ground operation, engaged")
rt:set(SW, 83, 0)
frames(0.2)
T.check(get(YDM, 1) == 0 and get(YD_LWR) == 0, "YD: the lower switch OFF: off, INOP")
rt:set(SW, 83, 1)
frames(1)
T.check(get(YDM, 1) == 1 and get(YD_LWR) == 0, "YD: ON again on the ground: the power-up test, INOP")
frames(4.5)
T.check(get(YDM, 1) == 2 and get(YD_LWR) == 1, "YD: after 5 s engaged")
rt:set("laminar/B747/gear/air_ground/pri_air", 1)
frames(1)
T.equal(get(YDM, 0), 3, "YD: in the air the fade-in")
rt:set("laminar/B747/electrical/bus/ac", 0, 0)
frames(0.2)
T.check(get(YDM, 1) == 0 and get(YD_LWR) == 0 and get(YD_UPR) == 1, "YD: AC 1 lost: the lower off (FCE power supply 1R), the upper on")
rt:set("laminar/B747/electrical/bus/ac", 0, 1)
rt:set("laminar/B747/flt_ctrls/fail/yaw_damper", 0, 1)
frames(0.2)
T.check(get(YDM, 0) == 6 and get(YD_UPR) == 0, "YD: the upper's failure: the fault INOP mode")
rt:set("laminar/B747/flt_ctrls/fail/yaw_damper", 0, 0)
frames(0.2)
T.check(get(YDM, 0) == 3 and get(YD_UPR) == 1, "YD: a short fault: autorecovery, the fade-in")
-- GAP N19-AFDS-03: the turn coordination's inputs through the glue. At
-- 150 kt rolling right 2.5 degrees a second: each rudder 0.69 x 2.5 degrees
-- right of its 4 (before, none at 0 AOA); a steady turn at 60 degrees of
-- bank and 20 of pitch (the body roll rate -turn rate x sin(pitch), the
-- pitch rate read too): none
local YDU, YDL = "laminar/B747/flt_ctrls/yaw_damper_upr", "laminar/B747/flt_ctrls/yaw_damper_lwr"
rt:set("laminar/B747/airdata/valid", 0, 1)
rt:set("laminar/B747/airdata/valid", 2, 1)
rt:set("sim/flightmodel/position/indicated_airspeed", 150)
rt:set("sim/flightmodel/position/true_airspeed", 80)
rt:set("sim/flightmodel/position/groundspeed", 80)
frames(6)
T.check(get(YDM, 0) == 4 and get(YDM, 1) == 4, "YD: both in the flight mode")
rt:set("sim/flightmodel/position/P", 2.5)
frames(1)
T.near(get(YDU), 0.69 * 2.5 / 4, 0.01, "N19-AFDS-03: rolling right 2.5 deg/s at 150 kt: the upper rudder 1.7 degrees right (" .. get(YDU) .. ")")
T.near(get(YDL), 0.69 * 2.5 / 4, 0.01, "and the lower (" .. get(YDL) .. ")")
-- (2026-12-04, GAP N19-FCTL-04) the actuator at most 15 degrees of rudder a
-- second in X-Plane's time (the 747-100's: NASA_SIM p.279), 3.75 of the
-- ratio of 4: the upper damper OFF, its rudder back to the centre from
-- 0.431 in 0.115 s (before, 6.7 of the ratio a second); the lower stays
do
    local last, worst = get(YDU), 0
    rt:set(SW, 82, 0)
    for _ = 1, 9 do
        rt:frame(1 / 30)
        worst = math.max(worst, math.abs(get(YDU) - last) * 30)
        last = get(YDU)
    end
    T.near(worst, 15 / 4, 0.01, "N19-FCTL-04: the upper damper OFF, its rudder back at 15 degrees a second (" .. worst * 4 .. ")")
    T.near(get(YDU), 0, 1e-6, "... centred")
    T.near(get(YDL), 0.69 * 2.5 / 4, 0.01, "the lower's stays")
    rt:set(SW, 82, 1)
    frames(6)
    T.near(get(YDU), 0.69 * 2.5 / 4, 0.01, "the upper ON again, after its fade-in (" .. get(YDU) .. ")")
end
do
    local w = math.deg(9.80665 * math.tan(math.rad(60)) / 80)
    local th, ph = math.rad(20), math.rad(60)
    rt:set("sim/flightmodel/position/phi", 60)
    rt:set("sim/flightmodel/position/theta", 20)
    rt:set("sim/flightmodel/position/P", -w * math.sin(th))
    rt:set("sim/flightmodel/position/Q", w * math.sin(ph) * math.cos(th))
    rt:set("sim/flightmodel/position/R", w * math.cos(ph) * math.cos(th))
    frames(3)
    T.near(get(YDU), 0, 0.005, "a steady turn at 60 degrees of bank, 20 of pitch: no rudder (the pitch rate in: " .. get(YDU) .. ")")
end
for _, d in ipairs({"phi", "theta", "P", "Q", "R", "indicated_airspeed", "true_airspeed", "groundspeed"}) do
    rt:set("sim/flightmodel/position/" .. d, 0)
end
frames(1)


-- (2026-11-04) the overheat failure (notes/ATA-29.md §11): system 2's
-- fluid past 104 °C: HYD OVHT SYS 2 (advisory 203), SYS FAULT 2
rt:set(FAIL .. "overheat", 1, 1)
frames(100)
T.equal(get(ADVISORY, 203), 1, "fail overheat 2: HYD OVHT SYS 2")
T.equal(get(HYD .. "light/sys_fault", 1), 1, "fail overheat 2: SYS FAULT 2")
T.equal(get(ADVISORY, 202), 0, "fail overheat 2: not HYD OVHT SYS 1")
rt:set(FAIL .. "overheat", 1, 0)
-- (2026-11-24, the 2026-11-23 review's PNL-8 = SYS-4) the fluid's base
-- temperature the fuel's (laminar/B747/fuel/temperature: the heat
-- exchangers in the main tanks, ATA29_32 p.76; estimate). From 2026-11-12
-- (review HA-2) the static air at the airplane (about -24 C in the cruise),
-- before that the planet's mean sea-level temperature (15 C always)
T.check(rt.bound["laminar/B747/fuel/temperature"] ~= nil, "the fuel temperature looked up")
T.check(rt.bound["sim/weather/aircraft/temperature_ambient_deg_c"] == nil, "not the static air's")
T.check(rt.bound["sim/physics/earth_temp_c"] == nil, "not the planet's mean sea-level temperature")
-- (D of the 2026-11-23 review: SYS-7) the base through the glue: the fluid
-- of a system with a pump running goes toward the fuel's + 30 C (the
-- review's mutant with the base fixed at 15 passed every test)
rt:set("laminar/B747/fuel/temperature", -20)
frames(3600)
T.check(math.abs(get(HYD .. "temp_1") - 10) < 2, "the fuel at -20 C, an hour on: system 1's fluid about 10 C (" .. get(HYD .. "temp_1") .. ")")
rt:set("laminar/B747/fuel/temperature", 20)
frames(3600)
T.check(math.abs(get(HYD .. "temp_1") - 50) < 2, "the fuel at 20 C: about 50 C, FCOM p.1485's example (" .. get(HYD .. "temp_1") .. ")")

-- (2026-11-13; the 2026-11-12 review HA-1, 案 26) the flow left for the gear
-- (spare_gpm, read by the gear module) and the gear's take
-- (laminar/B747/gear/hyd_gpm, written by it) as a load
local spare = get(HYD .. "spare_gpm", 3)
T.check(spare > 20, "spare_gpm[3]: system 4 with its engine pump at 65 % N2, " .. spare .. " gpm for the gear")
local p4 = get(HYD .. "pressure_4")
rt:set("laminar/B747/gear/hyd_gpm", 3, spare)
frames(10)
T.check(get(HYD .. "pressure_4") < p4 - 50, "the gear's take: system 4's pressure lower (" .. p4 .. " -> " .. get(HYD .. "pressure_4") .. ")")
T.check(math.abs(get(HYD .. "spare_gpm", 3) - spare) < 0.5, "and spare_gpm[3] without the gear's own take")
rt:set("laminar/B747/gear/hyd_gpm", 3, 0)
T.done()
