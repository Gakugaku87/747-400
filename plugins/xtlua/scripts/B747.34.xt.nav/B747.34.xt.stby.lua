-- The standby instruments (2026-12-15, the user's 「3 つ目に進む」: GAP
-- NAV-14; docs/overhaul/notes/ATA-34.md §27) in the aircraft. The 3D
-- cockpit's standby instruments (Cockpit_Panel.obj, 747-400_cockpit.obj:
-- the 3D set's, changed with these) read:
--   the standby airspeed indicator: X-Plane's standby pitot-static
--       (sim/cockpit2/gauges/indicators/airspeed_kts_stby: auxiliary pitot
--       1 and the alternate static, ATA34_1 p.76; no flag, no power but its
--       lighting, p.80). Before, the Captain's selected ADC.
--   the standby altimeter: X-Plane's standby altitude with its own baro
--       setting (altitude_ft_stby, barometer_setting_in_hg_stby; the knob
--       X-Plane's sim/instruments/barometer_stby_up and _down; the
--       alternate static, p.76; no flag, p.78). Before, X-Plane's pilot
--       side with the Captain's baro setting (its knob set the Captain's).
--       Not made: the vibrator (28 V DC; without it the altimeter sticks,
--       p.78; how much, no source gives).
--   the standby attitude indicator: the gyro model's sphere
--       (B747.34.stby_model.lua). Before, X-Plane's AHRS.
-- This glue reads the main battery bus, the gyro's failure, the cage
-- command, the airplane's true attitude, position and ground speed, and
-- writes:
--   laminar/B747/flt_inst/stby/att_pitch_deg, att_roll_deg  the sphere
--   laminar/B747/flt_inst/stby/att_flag   1: the GYRO flag in view (the 3D
--       has none)
--   laminar/B747/flt_inst/stby/att_rotor  the rotor's speed, 0 to 1
--   laminar/B747/flt_inst/stby/baro_hpa   the altimeter's hPa counter: its
--       inches of mercury in hPa, whole (the two counters turn together:
--       p.78)
-- B747.34.xt.nav.lua loads it.

dofile("B747.34.stby_model.lua")
local SB = B747_stby_model

B747DR_stby_bus_bat_main        = find_dataref("laminar/B747/electrical/bus/bat_main")
B747DR_stby_fail_att            = find_dataref("laminar/B747/flt_inst/stby/fail/att")
B747DR_stby_att_pitch           = find_dataref("laminar/B747/flt_inst/stby/att_pitch_deg")
B747DR_stby_att_roll            = find_dataref("laminar/B747/flt_inst/stby/att_roll_deg")
B747DR_stby_att_flag            = find_dataref("laminar/B747/flt_inst/stby/att_flag")
B747DR_stby_att_rotor           = find_dataref("laminar/B747/flt_inst/stby/att_rotor")
B747DR_stby_baro_hpa            = find_dataref("laminar/B747/flt_inst/stby/baro_hpa")
simDR_stby_baro_inhg            = find_dataref("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_stby")
simDR_stby_time                 = find_dataref("sim/time/total_running_time_sec")
simDR_stby_paused               = find_dataref("sim/time/paused")
simDR_stby_theta                = find_dataref("sim/flightmodel/position/true_theta")
simDR_stby_phi                  = find_dataref("sim/flightmodel/position/true_phi")
simDR_stby_psi                  = find_dataref("sim/flightmodel/position/true_psi")
simDR_stby_lat                  = find_dataref("sim/flightmodel/position/latitude")
simDR_stby_gs                   = find_dataref("sim/flightmodel/position/groundspeed")
simDR_stby_hpath                = find_dataref("sim/flightmodel/position/hpath")
simDR_stby_eng_running          = find_dataref("sim/flightmodel/engine/ENGN_running")
local STBY_HPA_PER_INHG = 33.8639
local STBY_D2R = math.pi / 180

local stby_state = SB.new()
local stby_inputs = SB.inputs()
local stby_t, stby_started, stby_cage = nil, false, false

-- the cage knob (no 3D knob: a command to hold), pulled while held
function B747_stby_att_cage_CMDhandler(phase, duration)
    if phase == 0 then
        stby_cage = true
    elseif phase == 2 then
        stby_cage = false
    end
end
B747CMD_stby_att_cage           = deferred_command("laminar/B747/flt_inst/stby/att_cage", "Standby attitude: cage (pull and hold)", B747_stby_att_cage_CMDhandler)

function B747_stby_flight_start()
    stby_state = SB.new()
    stby_t, stby_started, stby_cage = nil, false, false
end

function B747_stby()
    local t = simDR_stby_time
    local dt = 0
    if stby_t ~= nil and simDR_stby_paused == 0 then dt = math.max(0, math.min(1, t - stby_t)) end
    stby_t = t
    local inp = stby_inputs
    inp.power = B747DR_stby_bus_bat_main > 0.5
    inp.fail = B747DR_stby_fail_att > 0.5
    inp.cage = stby_cage
    inp.pitch, inp.roll, inp.hdg = simDR_stby_theta, simDR_stby_phi, simDR_stby_psi
    inp.lat = simDR_stby_lat
    local gs, trk = simDR_stby_gs, simDR_stby_hpath * STBY_D2R
    inp.vn, inp.ve = gs * math.cos(trk), gs * math.sin(trk)
    if not stby_started then
        stby_started = true
        local running = false
        for i = 0, 3 do
            if simDR_stby_eng_running[i] == 1 then running = true end
        end
        SB.start(stby_state, inp, running)
    end
    local out = SB.update(stby_state, inp, dt)
    B747DR_stby_att_pitch = out.pitch
    B747DR_stby_att_roll = out.roll
    local flag = B747_nav_flag(out.flag)
    if B747DR_stby_att_flag ~= flag then B747DR_stby_att_flag = flag end
    if B747DR_stby_att_rotor ~= out.rotor then B747DR_stby_att_rotor = out.rotor end
    local hpa = math.floor(simDR_stby_baro_inhg * STBY_HPA_PER_INHG + 0.5)
    if B747DR_stby_baro_hpa ~= hpa then B747DR_stby_baro_hpa = hpa end
end
