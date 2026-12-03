-- The EEC model (B747.42.eec_model.lua) in the aircraft: reads the thrust
-- levers, the air data, the packs, the anti-ice valves, air/ground, the
-- flap lever, CON, the reversers and the rotor speeds every frame, and
-- gives each engine's command (laminar/B747/engines/TRA), the target of the
-- thrust control in ecc_spd (the command held back by the overspeed
-- protection), the max line of the upper EICAS (display_N1_max for GE,
-- display_EPR_max for P&W and RR), X-Plane's idle setting and the EEC
-- messages. The FMC's thrust reference and the A/T stay in
-- B747.42.xt.EEC.lua (PLAN.md 6-4). B747.42.xt.EEC.lua loads it after its
-- bindings.
dofile("B747.42.eec_model.lua")
local E = B747_eec_model

simDR_eec_pressure_alt          = find_dataref("sim/flightmodel2/position/pressure_altitude")
B747DR_eec_wing_ai_valve        = find_dataref("laminar/B747/antiice/wing/valve_pos")
B747DR_eec_pseu_pri_gnd         = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
simDR_eec_flap_handle           = find_dataref("sim/cockpit2/controls/flap_ratio")
B747DR_eec_freighter            = find_dataref("laminar/B747/freighter")
B747DR_eec_CAS_advisory         = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_eec_CAS_caution          = find_dataref("laminar/B747/CAS/caution_status")
-- (2026-11-04) the failures and the ALTN lights (notes/ATA-70-80.md §10)
B747DR_eec_fail_altn_in         = find_dataref("laminar/B747/engines/fail/eec_altn")
B747DR_eec_fail_fault_in        = find_dataref("laminar/B747/engines/fail/eec_fault")
-- (2026-12-04, N19-ENG-13) the P&W EEC's sensors: 0-3 Tt2, 4-7 Pt2, 8-11 Pt4.95
B747DR_eec_fail_sensor_in       = find_dataref("laminar/B747/engines/fail/eec_sensor")
B747DR_eec_fail_idle_min_in     = find_dataref("laminar/B747/engines/fail/idle_min")
B747DR_eec_fail_idle_app_in     = find_dataref("laminar/B747/engines/fail/idle_approach")
B747DR_eec_altn_light_out       = find_dataref("laminar/B747/engines/eec/altn_light")

-- the lever's idle end commands less than any idle, so that the thrust
-- control always comes back to X-Plane's idle there (the previous mapping's
-- values, estimate): N1 25 % (GE), EPR 0.95 (RR). P&W: the EPR model's idle
-- command (B747_epr_model.idle_command: under X-Plane's idle at every Mach,
-- the lever's travel spanning the EPRs from X-Plane's idle up; FCOM p.876:
-- the EEC calculates an EPR between idle and the maximum). Before
-- (2026-10-31), 0.95 at any Mach with the shown EPR held at 0.97: at FL300,
-- M.78 no thrust between X-Plane's idle (2 kN an engine) and 34 kN. Then
-- (to 2026-11-05) the EPR of no net thrust: over X-Plane's idle in a fast
-- descent, where the A/T's HOLD at 0.0013 had the EEC add about 2 kN an
-- engine (s148)
local IDLE_COMMAND = {GE = 25, PW = 0.95}
local function idle_command(key)
    -- (2026-11-25) the RB211's too: the EEC runs on the PW4056's scale for it
    -- (below); before, 0.95 at any Mach with its own EPR
    if key == "PW" and (B747DR_engineType == 0 or B747DR_engineType == 2) then
        return B747_epr_model.idle_command(simDR_epr_mach)
    end
    return IDLE_COMMAND[key]
end
-- (2026-11-25, the RB211's rebuild: GAP_ANALYSIS.md §8, notes/ATA-70-80.md
-- §40) the RB211's value the EEC controls: the PW4056's scale's EPR of its
-- net thrust over the RB211's multiplier (B747_rr_model.pw_epr: its
-- ratings' and bypass ratio's difference); its ratings and commands are the
-- P&W's tables' (the RB211's takeoff its own table on that scale:
-- B747_eec_model.rr_to_table). The EICAS shows the RB211's own EPR
-- (B747.42.xt.EEC.RR.lua). Before, the RB211's own PID held its shown EPR
-- (the upstream's thrust / density ratio cubic) at the lever's
local function rr_variant()
    return B747_rr_model.variant(simConfigData["data"].PLANE.engines)
end
local function rr_actual(engine, delta, v)
    return B747_rr_model.pw_epr(simDR_thrust_n[engine] / 1000, delta, simDR_epr_mach, v)
end
B747_eec_rr_actual = function(engine)    -- (for the glue and the tests)
    return rr_actual(engine, math.max(0.1, simDR_epr_ambient_pa / 101325), rr_variant())
end
-- the flap lever's detents (0, 1, 5, 10, 20, 25, 30 at even steps of
-- sim/cockpit2/controls/flap_ratio) as trailing edge flap degrees
local FLAP_DETENTS = {0, 1, 5, 10, 20, 25, 30}
-- EICAS slots (laminar/B747/CAS/advisory_status, caution_status)
local ADV_IDLE_DISAGREE = 223
local ADV_LOW_IDLE = 309            -- ENG 1-4 LOW IDLE: 309-312
local ADV_EEC_MODE = 313            -- ENG 1-4 EEC MODE: 313-316
local ADV_ENG_CONTROL = 110         -- (2026-11-04) >ENG 1-4 CONTROL: 110-113
local ADV_ENG_CONTROLS = 323        -- (2026-11-04) >ENG CONTROLS
local ADV_RPM_LIM = 134             -- >ENG 1-4 RPM LIM: 134-137
local CAUTION_LIM_PROT = 75         -- >ENG 1-4 LIM PROT: 75-78

local eec_state = E.new()
local eec_inputs = E.inputs()
local eec_out = nil
local eec_last_time = nil
-- N2 for the overspeed protection, before the display rounds it (the P&W
-- display shows whole percent); B747_eec_set_n2 in the GE and P&W files
local rotor_n2 = {0, 0, 0, 0}
-- (N19-ENG-05) the EPR whose N1 (B747_epr_model.n1, the shown N1's above
-- 70 %) is n1 at the present Mach and TAT: halving between 0.5 and 1.9
-- (the N1 is flat under EPR 0.9: the low end there)
local command_epr = {0, 0, 0, 0}
local function epr_of_n1(n1)
    local P, mach, tat = B747_epr_model, simDR_epr_mach, simDR_TAT
    local lo, hi = 0.5, 1.9
    if P.n1(hi, mach, tat) <= n1 then return hi end
    for _ = 1, 20 do
        local mid = (lo + hi) / 2
        if P.n1(mid, mach, tat) < n1 then lo = mid else hi = mid end
    end
    return (lo + hi) / 2
end
B747_eec_epr_of_n1 = epr_of_n1          -- (for the tests)

local function flap_degrees(ratio)
    local x = ratio * (#FLAP_DETENTS - 1)
    local i = math.floor(x)
    if i >= #FLAP_DETENTS - 1 then return FLAP_DETENTS[#FLAP_DETENTS] end
    if i < 0 then return 0 end
    return FLAP_DETENTS[i + 1] + (FLAP_DETENTS[i + 2] - FLAP_DETENTS[i + 1]) * (x - i)
end

local function flag(v) if v then return 1 else return 0 end end

function B747_eec_flight_start()
    eec_state = E.new()
    eec_last_time = nil
end

function B747_eec_update()
    local dt = 0
    if eec_last_time ~= nil then dt = math.max(0, math.min(simDRTime - eec_last_time, 1)) end
    eec_last_time = simDRTime
    local inp = eec_inputs
    if B747DR_engineType == 1 then inp.type = "GE" else inp.type = "PW" end
    inp.alt = simDR_eec_pressure_alt
    inp.tat = simDR_TAT
    -- (2026-11-24, ENG-2) the P&W's maximum in a takeoff: the FPPM's
    -- Takeoff EPR at the OAT (B747.42.eec_model.lua's TABLE.PW.to)
    inp.oat = simDR_temperature
    inp.takeoff = B747_ref_thrust_model.is_takeoff(B747_eec_thrlim_mode())
    inp.kias = simDR_ias_pilot
    inp.packs_on = B747DR_packs_operating     -- the packs with their valves open (the pack model)
    inp.wai = B747DR_eec_wing_ai_valve[0] > 0.5 or B747DR_eec_wing_ai_valve[1] > 0.5
    inp.air = B747DR_eec_pseu_pri_gnd == 0
    inp.flaps_deg = flap_degrees(simDR_eec_flap_handle)
    inp.con = B747DR_button_switch_position[44] > 0.5
    inp.freighter = B747DR_eec_freighter == 1
    local rr = B747DR_engineType == 2
    local rrv, rrd = rr and rr_variant(), math.max(0.1, simDR_epr_ambient_pa / 101325)
    for n = 1, 4 do
        inp.nai[n] = B747DR_nacelle_ai_valve_pos[n - 1] > 0.5
        inp.lever[n] = B747DR_throttle[n - 1]
        inp.idle[n] = idle_command(inp.type)
        inp.reverser[n] = simDR_reverser_deploy_ratio[n - 1] > 0.01
        inp.altn[n] = B747DR_button_switch_position[6 + n] < 0.5    -- EEC MODE switches: [7]-[10]
        -- (N19-ENG-13) a P&W EEC's Tt2, Pt2 or Pt4.95 failure reverts it too
        inp.fail_altn[n] = B747DR_eec_fail_altn_in[n - 1] > 0.5
            or E.sensor_reverts(inp.type, rr, B747DR_eec_fail_sensor_in[n - 1] > 0.5,
                B747DR_eec_fail_sensor_in[n + 3] > 0.5, B747DR_eec_fail_sensor_in[n + 7] > 0.5)
        inp.fault[n] = B747DR_eec_fail_fault_in[n - 1] > 0.5
        inp.idle_min[n] = B747DR_eec_fail_idle_min_in[n - 1] > 0.5
        inp.idle_approach[n] = B747DR_eec_fail_idle_app_in[n - 1] > 0.5
        inp.n1[n] = B747DR_display_N1[n - 1]
        inp.n2[n] = rotor_n2[n]
        if inp.type == "GE" then inp.actual[n] = B747DR_display_N1[n - 1]
        elseif rr then inp.actual[n] = rr_actual(n - 1, rrd, rrv)
        else inp.actual[n] = B747DR_display_EPR[n - 1] end
    end
    -- (N19-ENG-05) the RR keeps its alternate mode on EPR (no sources); the
    -- P&W's is the N1 mode
    inp.rr = B747DR_engineType == 2
    eec_out = E.update(eec_state, inp, dt)
    -- (N19-ENG-05) a P&W engine in its N1 mode: the EICAS's command EPR
    -- (laminar/B747/engines/TRA, FCOM p.834) the EPR of its N1 command at
    -- the present Mach and TAT (estimate: the FCOM does not say what the
    -- indicator shows in the alternate mode). (2026-11-24, DSP-5 of the
    -- 2026-11-23 review) Not under the EPR mode's idle command (the lever's
    -- idle end, B747_epr_model.idle_command): at idle in the air the N1
    -- command (about 20 %) is under the EPR model's N1, flat under EPR 0.9
    -- there, and the halving stuck at its low end 0.5 (3,000 ft, M.34: 0.500
    -- for the EPR mode's 0.919, the marker at the scale's foot under the
    -- bar). Estimate as the rest: the marker at idle as in the EPR mode
    local idle_cmd = idle_command(inp.type)
    for n = 1, 4 do
        if eec_out.n1_mode[n] then command_epr[n] = math.max(epr_of_n1(eec_out.command[n]), idle_cmd) end
    end

    local approach = false
    for n = 1, 4 do
        approach = approach or eec_out.approach[n]
        B747DR_eec_CAS_advisory[ADV_LOW_IDLE + n - 1] = flag(eec_out.low_idle[n])
        B747DR_eec_CAS_advisory[ADV_EEC_MODE + n - 1] = flag(eec_out.altn[n])
        B747DR_eec_CAS_advisory[ADV_ENG_CONTROL + n - 1] = flag(eec_out.control_alert[n])
        B747DR_eec_altn_light_out[n - 1] = flag(eec_out.altn_light[n])
        B747DR_eec_CAS_caution[CAUTION_LIM_PROT + n - 1] = flag(eec_out.lim_prot[n])
        -- (2026-11-25, N19-ENG-23) the RB211's too; before, its own in
        -- B747.40.xt.engines.lua (its shown N1 at 111.51 %)
        B747DR_eec_CAS_advisory[ADV_RPM_LIM + n - 1] = flag(eec_out.rpm_lim[n])
    end
    B747DR_eec_CAS_advisory[ADV_IDLE_DISAGREE] = flag(eec_out.idle_disagree)
    B747DR_eec_CAS_advisory[ADV_ENG_CONTROLS] = flag(eec_out.controls_alert)
    -- the A/T: off when an EEC goes to the alternate mode and while it may
    -- not be used; EEC_status gates the A/T modes in throttle_management
    -- (the A/T model disengages the A/T on the fail: the FMC's step 9f1)
    if eec_out.at_disconnect or eec_out.at_inhibit then
        if B747DR_autothrottle_fail == 0 then B747DR_autothrottle_fail = 1 end
    end
    if eec_out.at_inhibit then EEC_status = 1 else EEC_status = 0 end
    -- X-Plane's one idle setting: approach idle when any engine selects it
    local ratio = E.idle_ratio(inp.air, inp.alt, approach)
    if math.abs(simDR_engine_high_idle_ratio - ratio) > 0.0001 then simDR_engine_high_idle_ratio = ratio end
end

-- engine 0-3: the N1 (GE) or EPR (P&W, RR) the lever commands, the one the
-- thrust control aims at (N1 for a P&W in its N1 mode), and the maximum
-- rated one. (N19-ENG-05) The command of a P&W in its N1 mode: the EPR of
-- its N1 command (for the EICAS)
function B747_eec_command(engine)
    if eec_out == nil then return 0 end
    if eec_out.n1_mode[engine + 1] then return command_epr[engine + 1] end
    return eec_out.command[engine + 1]
end

function B747_eec_target(engine)
    if eec_out == nil then return 0 end
    return eec_out.target[engine + 1]
end

function B747_eec_set_n2(engine, n2)
    rotor_n2[engine + 1] = n2
end

function B747_eec_max(engine)
    if eec_out == nil then return 0 end
    return eec_out.max[engine + 1]
end

-- (the FMC's step 9g3; notes/ATA-34-61-FMC.md §75) engine 0-3: the
-- reference thrust limit for the FMC's mode (B747.42.ref_thrust_model.lua)
-- with the FMS's takeoff derate (%) and assumed temperature (°C, -99 none);
-- the takeoff's thrust reduction (%) back for the FMC's climb derate
dofile("B747.42.ref_thrust_model.lua")
B747DR_eec_thrlim_sel = find_dataref("laminar/B747/fms/thrlim/sel")
B747DR_eec_thrlim_to_pct = find_dataref("laminar/B747/fms/thrlim/to_pct")
B747DR_eec_to_reduction = find_dataref("laminar/B747/engines/to_reduction")
-- the FMS's mode as a number (this plugin does not see the other's string
-- writes: s152's D-TO and s141's CLB came to the EEC as TO): 10 x TO 1,
-- CLB 2, CRZ 3, CON 4, GA 5, plus the rating, plus 100 with D-; the mode's
-- text back, into this plugin's ref_thr_limit_mode too (RR's branches read
-- it)
B747DR_eec_thrlim_code = find_dataref("laminar/B747/fms/thrlim/code")
local THRLIM_BASE = {"TO", "CLB", "CRZ", "CON", "GA"}
local function thrlim_mode()
    local c = math.floor(B747DR_eec_thrlim_code + 0.5)
    local d = c >= 100
    c = c % 100
    local base, n = THRLIM_BASE[math.floor(c / 10)], c % 10
    if not base then return nil end
    return (d and "D-" or "") .. base .. (n > 0 and (" " .. n) or "")
end
function B747_eec_thrlim_mode()
    local m = thrlim_mode()
    if m and B747DR_ref_thr_limit_mode ~= m then B747DR_ref_thr_limit_mode = m end
    return m or B747DR_ref_thr_limit_mode
end
local refIn = {}
function B747_eec_reference(engine)
    local inp = eec_inputs
    refIn.type, refIn.alt, refIn.tat = inp.type, inp.alt, inp.tat
    refIn.oat = inp.oat     -- (2026-11-24, ENG-2) the P&W's takeoff's
    refIn.packs_on, refIn.wai, refIn.nai = inp.packs_on, inp.wai, inp.nai[engine + 1]
    refIn.mach = simDR_epr_mach
    refIn.kias = inp.kias
    refIn.freighter = inp.freighter     -- (2026-11-19) the 405's climb derate washout
    refIn.rr = inp.rr                   -- (2026-11-25) the RB211's own takeoff table (P&W's scale)
    refIn.mode = B747_eec_thrlim_mode()
    refIn.to_pct = B747DR_eec_thrlim_to_pct
    local sel = B747DR_eec_thrlim_sel
    refIn.sel = sel > -90 and sel or nil
    local v, red = B747_ref_thrust_model.reference(refIn)
    if engine == 0 and B747DR_eec_to_reduction ~= red then B747DR_eec_to_reduction = red end
    return v
end

-- (the FMC's step 9g4) the EICAS's target thrust cursor (ATA34_2 p.652):
-- magenta in the climb with VNAV engaged, in the descent with VNAV at idle
-- and anti-ice on, and with the A/T arm switch off (the pilots' manual
-- thrust); green else, at the reference. The second: the cursor at idle
-- (the descent's target: estimate; the others' targets the reference)
B747DR_eec_vnav_state = find_dataref("laminar/B747/autopilot/vnav_state")
B747DR_eec_fvn_phase = find_dataref("laminar/B747/fms/vnav/phase")
B747DR_eec_fvn_at = find_dataref("laminar/B747/fms/vnav/at")
B747DR_eec_at_armed = find_dataref("laminar/B747/autothrottle/armed")
function B747_eec_cursor()
    local inp = eec_inputs
    local ai = inp.wai
    for n = 1, 4 do ai = ai or inp.nai[n] end
    local vnav = B747DR_eec_vnav_state == 2
    local idle = vnav and B747DR_eec_fvn_phase == 3 and B747DR_eec_fvn_at == 2 and ai
    local magenta = (vnav and B747DR_eec_fvn_phase == 1) or idle or B747DR_eec_at_armed == 0
    return magenta, idle
end
-- engine 0-3: its idle command (the lever's idle end)
function B747_eec_idle(engine) return eec_inputs.idle[engine + 1] end

-- engine 0-3: X-Plane's throttle from the EEC's thrust control (GE and P&W,
-- forward thrust, engine running); ecc_spd in B747.42.xt.EEC.lua sets it
-- after the displays are worked out, and resets it otherwise. Its time step
-- at most X-Plane's 0.05 s a frame (2026-10-31: below 20 fps X-Plane's time
-- runs slower while SIM_PERIOD stays real time). (2026-11-12 review D-1)
-- This cap never acts: XTLua's SIM_PERIOD is always 0.02 and its worker
-- ticks on while X-Plane stands still; init.lua now gates the ticks on
-- X-Plane's clock. Kept as a guard
local EEC_DT_MAX = 0.05
-- (2026-11-10) the open-loop test (the EEC's init script; tests/flight/
-- measure/eec_steps_*.json): while test_open is 1 each engine's throttle is
-- the one it had when the test began plus test_step_pm per mille, and the
-- control starts again from X-Plane's throttle after it
B747DR_eec_test_open_in         = find_dataref("laminar/B747/engines/eec/test_open")
B747DR_eec_test_step_pm_in      = find_dataref("laminar/B747/engines/eec/test_step_pm")
local test_base = {}
local function test_throttle(engine)
    local n = engine + 1
    if B747DR_eec_test_open_in < 0.5 then
        test_base[n] = nil
        return nil
    end
    if test_base[n] == nil then test_base[n] = simDR_engn_thro_use[engine] end
    E.reset_thrust_control(eec_state, n)
    return math.max(0, math.min(1, test_base[n] + B747DR_eec_test_step_pm_in / 1000))
end
-- (2026-11-10) the slope of the value the thrust control follows against
-- X-Plane's throttle (B747.42.eec_model.lua, M.KP): the display formula's
-- slope against the thrust (P&W: the EPR model, B747_epr_model.epr; GE in
-- the air: its N1 polynomial, B747_ge_n1_of_thrust) times X-Plane's thrust
-- for each unit of throttle; nil only without air data (the model's tables
-- then; until 2026-11-25, ENG-4, also where the GE's display was X-Plane's
-- N1: the takeoff). X-Plane's thrust for each unit of
-- throttle (kN, alike for both types): X-Plane's thrust goes about as the
-- throttle to the n-th power, so n x the thrust over the throttle, n =
-- N_A - N_B x delta (the open-loop test, 2026-11-10, tests/flight/measure/
-- eec_steps_*.json, and the takeoff roll of s11: n x thrust / throttle =
-- the measured slope with n 1.9 on the takeoff roll, 2.2 at 6,000 ft, 2.7
-- at 11,000 ft, 3.0 at FL250, 3.2 at FL390; the formula within -9 to +2 %
-- of the measured 470, 241, 187, 177, 142 kN). The present thrust and
-- throttle, the throttle at least THR_MIN, the result within C_RANGE
-- (estimates). Near idle X-Plane's thrust hardly moves with the throttle
-- (C_RANGE's low end; the slope's at SLOPE_MIN).
-- The first version (THRUST_C x delta^THRUST_P, from the cruise points
-- alone) gave 246 on the takeoff roll and the takeoff EPR 0.005 short at
-- 59 kt (s11 2026-11-10: too strong a proportional part held the throttle
-- back). The second took the larger of the present thrust and the
-- target's (for a spool-up, whose thrust lags its throttle): from idle
-- that made the slope about ten times X-Plane's, the throttle opened
-- slowly and the A/T overshot 250 kt by 6 kt at 10,000 ft (s220
-- 2026-11-10; offline from idle to EPR 1.01: 16 s, now 4 s, the previous
-- law 2.9 s with 0.03 over); the takeoff alike either way (10 to 11 s)
local N_A, N_B = 3.5, 1.6
local THR_MIN = 0.2
local C_RANGE = {50, 600}
local SLOPE_MIN = {PW = 0.2, GE = 15, PWN1 = 15}   -- EPR, N1 % for each unit of throttle
local SLOPE_GE_FLOOR_KN = 2                 -- (2026-11-11 review) see plant_slope
local function thrust_per_throttle(f, thr, delta)
    local c = (N_A - N_B * delta) * f / math.max(THR_MIN, thr)
    return math.max(C_RANGE[1], math.min(C_RANGE[2], c))
end
local function plant_slope(key, engine, delta)
    local f = simDR_thrust_n[engine] / 1000
    local dydf
    if key == "GE" then
        -- (2026-11-11 review) the difference over 1 kN, from SLOPE_GE_FLOOR_KN
        -- at least: under it the curve's there (the N1 model's x^q is
        -- steepest at no thrust; an estimate, the review's "a floor of a few
        -- kN"). Before, from 0 to f + 0.5 kN: the interval shrank toward
        -- -0.5 kN (the slope up to 5 to 10 times the cruise's, at -0.5 a
        -- division by 0) and under it the difference was 0 (the floor's 15):
        -- around an idle descent's thrust the slope jumped a hundredfold (on
        -- the review's stand-in plant at FL250: from -1 to -3 kN an 8 kN step
        -- peaked at 15 to 19 kN, from -0.3 to +0.5 kN 20 to 28 s to 90 %; now
        -- no overshoot and 16 to 20 s)
        local lo = math.max(SLOPE_GE_FLOOR_KN, f - 0.5)
        dydf = B747_ge_n1_of_thrust((lo + 1) * 1000) - B747_ge_n1_of_thrust(lo * 1000)
    elseif key == "PWN1" then
        -- (N19-ENG-05) the P&W in its N1 mode: the EPR model's N1 (the
        -- shown N1's above 70 %; under that the shown N1 is the older
        -- formula's: estimate) through its EPR
        local P, M, tat = B747_epr_model, simDR_epr_mach, simDR_TAT
        dydf = P.n1(P.epr(f + 0.5, delta, M), M, tat) - P.n1(P.epr(f - 0.5, delta, M), M, tat)
    elseif B747DR_engineType == 2 then
        -- (2026-11-25) the RB211: the PW4056's scale's EPR of its thrust
        -- over its multiplier (rr_actual)
        local R, M, v = B747_rr_model, simDR_epr_mach, rr_variant()
        dydf = R.pw_epr(f + 0.5, delta, M, v) - R.pw_epr(f - 0.5, delta, M, v)
    else
        local M = simDR_epr_mach
        dydf = (B747_epr_model.epr(f + 0.5, delta, M) - B747_epr_model.epr(f - 0.5, delta, M)) / 1.0
    end
    -- NaN or infinite: no air data yet (the GE's pressure ratio 0)
    if dydf ~= dydf or dydf == math.huge or dydf == -math.huge then return nil end
    local c = thrust_per_throttle(f, simDR_engn_thro_use[engine], delta)
    return math.max(SLOPE_MIN[key], dydf * c)
end
B747_eec_plant_slope = plant_slope      -- (for the tests)
-- (2026-11-10) the takeoff roll, where the thrust control learns the
-- throttle's rate (B747.42.eec_model.lua, M.RAMP_W): the PSEU's ground and
-- above ROLL_GS (estimate: rolling, not held on the brakes)
simDR_eec_groundspeed           = find_dataref("sim/flightmodel/position/groundspeed")
local ROLL_GS = 30 * 0.514444       -- m/s
-- (N19-ENG-05) a P&W in its N1 mode on its N1 loop (key PWN1: the shown N1,
-- the idle end of the N1 schedule); the model starts the control again from
-- X-Plane's throttle as the mode changes
function B747_eec_throttle(engine)
    if eec_out == nil then return 0 end
    local test = test_throttle(engine)
    if test ~= nil then return test end
    local key = eec_inputs.type
    local n = engine + 1
    -- (2026-12-04, N19-ENG-12) the P&W's FMU overspeed solenoid: the
    -- minimum flow stop (X-Plane's idle, estimate); the thrust control
    -- starts again from there when it lets go
    if eec_out.fmu_overspeed[n] then
        E.reset_thrust_control(eec_state, n)
        return 0
    end
    local actual = B747DR_display_EPR[engine]
    -- (2026-11-25) the RB211's on the P&W's scale (rr_actual)
    if B747DR_engineType == 2 then actual = B747_eec_rr_actual(engine) end
    local idle
    if eec_out.n1_mode[n] then
        key, actual, idle = "PWN1", B747DR_display_N1[engine], E.pw_altn_n1(0, simDR_TAT)
    else
        if key == "GE" then actual = B747DR_display_N1[engine] end
        idle = idle_command(key)
    end
    local delta = math.max(0.1, simDR_epr_ambient_pa / 101325)
    local roll = B747DR_eec_pseu_pri_gnd == 1 and simDR_eec_groundspeed > ROLL_GS
    return E.thrust_control(eec_state, key, n, eec_out.target[n], actual, simDR_engn_thro_use[engine], idle,
        math.min(SIM_PERIOD, EEC_DT_MAX), plant_slope(key, engine, delta), delta, roll)
end

function B747_eec_reset_throttle(engine)
    E.reset_thrust_control(eec_state, engine + 1)
end

-- (N19-ENG-12) engine 0-3: the P&W's FMU overspeed solenoid holds it (for the tests)
function B747_eec_fmu_overspeed(engine)
    return eec_out ~= nil and eec_out.fmu_overspeed[engine + 1]
end

-- (ENG-31) GE in reverse with both cowls deployed: X-Plane's reverse
-- throttle the ECU's (B747_eec_model.reverse_throttle: 90 % of the maximum
-- rated thrust at full reverse), the share as the source gives it (in
-- thrust), not a control on the N1
function B747_eec_reverse_throttle(engine)
    return E.reverse_throttle(-B747DR_throttle_reversor[engine])
end
-- (2026-11-20, GAP_ANALYSIS.md N19-ENG-03) P&W in reverse with both sleeves
-- deployed: the EEC's N1 mode (B747_eec_model.pw_reverse_n1: 87 % at full
-- reverse, biased by Tt2: the TAT), held on the shown N1 by the thrust
-- control on its own N1 loop (B747_eec_model.THRUST.PWREV: its rates and
-- slopes, the gains for the pressure ratio: estimates) from X-Plane's
-- throttle, in its
-- own state, started again whenever the sleeves are not deployed (the glue
-- in B747.42.xt.EEC.lua). The lever from reverse idle (X-Plane's -0.01:
-- B747.40.xt.engines.lua) to full. Before, X-Plane's throttle the lever's
local rev_state = E.new()
local REV_IDLE_LEVER = 0.02
function B747_eec_reverse_pw_throttle(engine)
    local lever = (-B747DR_throttle_reversor[engine] - REV_IDLE_LEVER) / (1 - REV_IDLE_LEVER)
    local target, idle = E.pw_reverse_n1(lever, simDR_TAT), E.pw_reverse_n1(0, simDR_TAT)
    local delta = math.max(0.1, simDR_epr_ambient_pa / 101325)
    return E.thrust_control(rev_state, "PWREV", engine + 1, target, B747DR_display_N1[engine], simDR_engn_thro_use[engine],
        idle, math.min(SIM_PERIOD, EEC_DT_MAX), nil, delta, false)
end
function B747_eec_reset_reverse(engine)
    E.reset_thrust_control(rev_state, engine + 1)
end
-- (2026-11-24, the stage 4 review's PNL-4) the EICAS's command EPR
-- (laminar/B747/engines/TRA) of a P&W with its reverser out: the EPR of
-- the reverse N1 command (the lever's with the sleeves deployed, reverse
-- idle while they move) at the present Mach and TAT, as the N1 mode's
-- (N19-ENG-05). FCOM p.832 (7.10.4): the 109's command EPR stays in reverse
-- (the reference EPR goes); p.833 (7.10.5): the reversing engine's mark at
-- its bar's end; p.873: the command is the actual EPR once stable. What it
-- shows in reverse is in neither the FCOM nor PW_PPM (estimate). Before,
-- the forward lever's idle command (the mark was hidden in reverse)
function B747_eec_reverse_command(engine)
    local lever = 0
    if simDR_reverser_deploy_ratio[engine] > 0.98 then
        lever = (-B747DR_throttle_reversor[engine] - REV_IDLE_LEVER) / (1 - REV_IDLE_LEVER)
    end
    return epr_of_n1(E.pw_reverse_n1(lever, simDR_TAT))
end
-- X-Plane's maximum reverse throttle (sim/aircraft/engine/acf_throtmax_REV):
-- GE 1, the ECU's share above giving the thrust; P&W the custom acf's 0.8
-- as before (the N1 control above sets the throttle under it); RR its own
-- (B747.42.xt.EEC.RR.lua)
local REV_MAX = {[0] = 0.8, [1] = 1.0}
function B747_eec_reverse_max()
    local want = REV_MAX[B747DR_engineType]
    if want and math.abs(simDR_reverser_max - want) > 1e-6 then simDR_reverser_max = want end
end

-- an engine at full throttle still short of its target by more than this
-- (N1 % or EPR): X-Plane's engine cannot give the thrust, and the GE and P&W
-- files raise X-Plane's maximum thrust a little each frame (the previous
-- code's remedy, estimate)
local THRUST_SHORT = {GE = 0.2, PW = 0.005}
-- (2026-11-11 review) a running engine's only (a shut down or failed engine
-- at full throttle is short for good); before, any: its throttle at full
-- raised every engine's maximum for as long
function B747_eec_thrust_short()
    if eec_out == nil or B747DR_eec_test_open_in > 0.5 then return false end
    for engine = 0, 3 do
        -- (N19-ENG-05) a P&W in its N1 mode on N1, as the GE
        local key = eec_inputs.type
        if eec_out.n1_mode[engine + 1] then key = "GE" end
        local actual = B747DR_display_EPR[engine]
        if key == "GE" then actual = B747DR_display_N1[engine]
        -- (2026-11-25) the RB211's on the P&W's scale, as its target (before,
        -- its shown EPR, on its own scale, never fell short)
        elseif B747DR_engineType == 2 then actual = B747_eec_rr_actual(engine) end
        if simDR_engine_running[engine] == 1 and simDR_engn_thro_use[engine] >= 0.999
            and actual < eec_out.target[engine + 1] - THRUST_SHORT[key] then
            return true
        end
    end
    return false
end
-- (2026-11-11 review) the maximum thrust raised for a short engine (by
-- BOOST_N a frame), at most BOOST_MAX times the rated (estimate). Before,
-- without a top: 6 kN a second for as long as one stayed short.
-- (2026-11-20) BOOST_MAX 1.10 -> 1.30: X-Plane's engine is not flat rated -
-- at full throttle its thrust falls with the air's density, the real
-- engine's EEC holds the rating (EPR or N1) to the flat-rate corner and
-- beyond. 1.10 was short for the P&W: at FAOR (5,214 ft, 24 deg C) the
-- takeoff EPR at rest took 1.098 times the rated and at 100 kt the throttle
-- was at full with the EPR 0.031 under the maximum (1.553 against 1.584);
-- at 10,000 ft and ISA+23 (s10's 50 deg C at sea level) the full forward EPR
-- stayed at 1.45 against the maximum 1.57, in ALTN too (no overboost, no
-- >ENG LIM PROT). The GE took 1.024 times at FAOR. 1.30 covers those (the
-- 10,000 ft case's estimate about 1.27); still a top for a failure that
-- leaves a target out of reach (notes/ATA-70-80.md §26)
local BOOST_N, BOOST_MAX = 200, 1.30
function B747_eec_boosted_max(current, rated)
    return math.max(current, math.min(current + BOOST_N, rated * BOOST_MAX))
end
