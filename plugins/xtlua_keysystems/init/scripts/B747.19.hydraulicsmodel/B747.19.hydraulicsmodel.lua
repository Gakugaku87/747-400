--[[
*****************************************************************************************
*        COPYRIGHT � 2020 Mark Parker/mSparks
*****************************************************************************************
hydraulicsmodel.lua
27/04/2020
]]

function null_command(phase, duration)
end
--replace create_command
function deferred_command(name,desc,nilFunc)
	c = XLuaCreateCommand(name,desc)
	--print("Deferred command: "..name)
	--XLuaReplaceCommand(c,null_command)
	return nil --make_command_obj(c)
end
--replace create_dataref
function deferred_dataref(name,type,notifier)
	--print("Deffereed dataref: "..name)
	dref=XLuaCreateDataRef(name, type,"yes",notifier)
	return wrap_dref_any(dref,type) 
end

B747DR_flight_director_pitch           = deferred_dataref("laminar/B747/autopilot/flight_director_pitch_deg", "number")
B747DR_flight_director_roll 		= deferred_dataref("laminar/B747/autopilot/flight_director_roll_deg", "number")
B747_controls_lower_rudder           = deferred_dataref("laminar/B747/cablecontrols/lower_rudder", "number")
B747_controls_upper_rudder           = deferred_dataref("laminar/B747/cablecontrols/upper_rudder", "number")

B747_controls_left_outer_elevator           = deferred_dataref("laminar/B747/cablecontrols/left_outer_elevator", "number")
B747_controls_right_outer_elevator            = deferred_dataref("laminar/B747/cablecontrols/right_outer_elevator", "number")
B747_controls_left_inner_elevator           = deferred_dataref("laminar/B747/cablecontrols/left_inner_elevator", "number")
B747_controls_right_inner_elevator          = deferred_dataref("laminar/B747/cablecontrols/right_inner_elevator", "number")

-- the control wheel angle, degrees, right wing down positive: the
-- controlObject's, for the ailerons and spoilers (B747.19.lateral_model.lua;
-- 4-1 step 4; before, a cable value for each aileron and spoiler)
B747_controls_wheel                  = deferred_dataref("laminar/B747/cablecontrols/wheel", "number")

-- FLT CONTROL HYD POWER (the overhead maintenance panel, FCOM p.940;
-- ATA27 p.10-14): the wing (ailerons, spoilers) and tail (elevators,
-- rudders) shutoff switches of systems 1-4, 1 = SHUT OFF (0 = NORM), and
-- their valves' travel toward shut, 0 = fully open. The 3D has no switches:
-- commands toggle them (4-1 step 4)
B747DR_fcsov_wing_shut          = deferred_dataref("laminar/B747/flt_ctrls/hyd_power/wing_shut", "array[4]")
B747DR_fcsov_tail_shut          = deferred_dataref("laminar/B747/flt_ctrls/hyd_power/tail_shut", "array[4]")
B747DR_fcsov_wing_valve         = deferred_dataref("laminar/B747/flt_ctrls/hyd_power/wing_valve_shut", "array[4]")
B747DR_fcsov_tail_valve         = deferred_dataref("laminar/B747/flt_ctrls/hyd_power/tail_valve_shut", "array[4]")
-- (N19-FAIL-01, the failure window) a wing or tail valve of system 1-4
-- failed closed, 1 (FCOM p.940, p.957; MMEL p.138 (27-23-2): inoperative
-- only open)
B747DR_fcsov_fail_wing          = deferred_dataref("laminar/B747/flt_ctrls/fail/fcsov_wing", "array[4]")
B747DR_fcsov_fail_tail          = deferred_dataref("laminar/B747/flt_ctrls/fail/fcsov_tail", "array[4]")
for n = 1, 4 do
	deferred_command("laminar/B747/flt_ctrls/hyd_power/wing_" .. n, "Flight Control Hyd Power Wing " .. n .. " NORM/SHUT OFF", null_command)
	deferred_command("laminar/B747/flt_ctrls/hyd_power/tail_" .. n, "Flight Control Hyd Power Tail " .. n .. " NORM/SHUT OFF", null_command)
end

B747_duct_pressure_L           = deferred_dataref("laminar/B747/air/duct_pressure_L", "number")
B747_duct_pressure_R           = deferred_dataref("laminar/B747/air/duct_pressure_R", "number")

B747DR_hyd_sys_pressure_1      = deferred_dataref("laminar/B747/hydraulics/pressure_1", "number")
B747DR_hyd_sys_pressure_2      = deferred_dataref("laminar/B747/hydraulics/pressure_2", "number")
B747DR_hyd_sys_pressure_3      = deferred_dataref("laminar/B747/hydraulics/pressure_3", "number")
B747DR_hyd_sys_pressure_4      = deferred_dataref("laminar/B747/hydraulics/pressure_4", "number")
B747DR_hyd_sys_pressure_dsp_1      = deferred_dataref("laminar/B747/hydraulics/pressure_dsp_1", "number")
B747DR_hyd_sys_pressure_dsp_2      = deferred_dataref("laminar/B747/hydraulics/pressure_dsp_2", "number")
B747DR_hyd_sys_pressure_dsp_3      = deferred_dataref("laminar/B747/hydraulics/pressure_dsp_3", "number")
B747DR_hyd_sys_pressure_dsp_4      = deferred_dataref("laminar/B747/hydraulics/pressure_dsp_4", "number")
B747DR_hyd_sys_pressure_13      = deferred_dataref("laminar/B747/hydraulics/pressure_13", "number")
B747DR_hyd_sys_pressure_23      = deferred_dataref("laminar/B747/hydraulics/pressure_23", "number")
B747DR_hyd_sys_pressure_24      = deferred_dataref("laminar/B747/hydraulics/pressure_24", "number")
B747DR_hyd_sys_pressure_234      = deferred_dataref("laminar/B747/hydraulics/pressure_234", "number")

B747DR_hyd_sys_pressure_use_1  = deferred_dataref("laminar/B747/hydraulics/pressure_use_1", "number")
B747DR_hyd_sys_pressure_use_2  = deferred_dataref("laminar/B747/hydraulics/pressure_use_2", "number")
B747DR_hyd_sys_pressure_use_3  = deferred_dataref("laminar/B747/hydraulics/pressure_use_3", "number")
B747DR_hyd_sys_pressure_use_4  = deferred_dataref("laminar/B747/hydraulics/pressure_use_4", "number")

B747DR_hyd_sys_temp_1      = deferred_dataref("laminar/B747/hydraulics/temp_1", "number")
B747DR_hyd_sys_temp_2      = deferred_dataref("laminar/B747/hydraulics/temp_2", "number")
B747DR_hyd_sys_temp_3      = deferred_dataref("laminar/B747/hydraulics/temp_3", "number")
B747DR_hyd_sys_temp_4      = deferred_dataref("laminar/B747/hydraulics/temp_4", "number")

B747DR_hyd_sys_res_1      = deferred_dataref("laminar/B747/hydraulics/res_1", "number")
B747DR_hyd_sys_res_2      = deferred_dataref("laminar/B747/hydraulics/res_2", "number")
B747DR_hyd_sys_res_3      = deferred_dataref("laminar/B747/hydraulics/res_3", "number")
B747DR_hyd_sys_res_4      = deferred_dataref("laminar/B747/hydraulics/res_4", "number")

B747DR_hyd_sys_restotal_1      = deferred_dataref("laminar/B747/hydraulics/restotal_1", "number")
B747DR_hyd_sys_restotal_2      = deferred_dataref("laminar/B747/hydraulics/restotal_2", "number")
B747DR_hyd_sys_restotal_3      = deferred_dataref("laminar/B747/hydraulics/restotal_3", "number")
B747DR_hyd_sys_restotal_4      = deferred_dataref("laminar/B747/hydraulics/restotal_4", "number")

B747DR_hyd_dem_pressure_1      = deferred_dataref("laminar/B747/hydraulics/dem_pressure_1", "number")
B747DR_hyd_dem_pressure_2      = deferred_dataref("laminar/B747/hydraulics/dem_pressure_2", "number")
B747DR_hyd_dem_pressure_3      = deferred_dataref("laminar/B747/hydraulics/dem_pressure_3", "number")
B747DR_hyd_dem_pressure_4      = deferred_dataref("laminar/B747/hydraulics/dem_pressure_4", "number")

B747DR_hyd_edp_pressure_1      = deferred_dataref("laminar/B747/hydraulics/edp_pressure_1", "number")
B747DR_hyd_edp_pressure_2      = deferred_dataref("laminar/B747/hydraulics/edp_pressure_2", "number")
B747DR_hyd_edp_pressure_3      = deferred_dataref("laminar/B747/hydraulics/edp_pressure_3", "number")
B747DR_hyd_edp_pressure_4      = deferred_dataref("laminar/B747/hydraulics/edp_pressure_4", "number")
B747DR_hyd_aux_pressure      = deferred_dataref("laminar/B747/hydraulics/aux_pressure", "number")

B747DR_hyd_dem_mode_1      = deferred_dataref("laminar/B747/hydraulics/dem_mode_1", "number")--off auto on
B747DR_hyd_dem_mode_2      = deferred_dataref("laminar/B747/hydraulics/dem_mode_2", "number")
B747DR_hyd_dem_mode_3      = deferred_dataref("laminar/B747/hydraulics/dem_mode_3", "number")
B747DR_hyd_dem_mode_4      = deferred_dataref("laminar/B747/hydraulics/dem_mode_4", "number")-- -1 aux off auto on
-- CRT Displays/EICAS Lower/HYD/valve_on
B747DR_hyd_valve_1      = deferred_dataref("laminar/B747/hydraulics/valve_1", "number")
B747DR_hyd_valve_2      = deferred_dataref("laminar/B747/hydraulics/valve_2", "number")
B747DR_hyd_valve_3      = deferred_dataref("laminar/B747/hydraulics/valve_3", "number")
B747DR_hyd_valve_4      = deferred_dataref("laminar/B747/hydraulics/valve_4", "number")
simDR_hyd_press_1_2               = deferred_dataref("laminar/B747/hydraulics/indicators/hydraulic_pressure_1_2_4", "number")



B747DR_hyd_dmd_pmp_sel_pos      = deferred_dataref("laminar/B747/hydraulics/dmd_pump/sel_dial_pos", "array[4]")
-- the hydraulic model's P5 lights (B747.19.xt.hyd_power.lua, read by the
-- lighting module): ENGINE PRESS, DEMAND PRESS and SYS FAULT of systems 1-4,
-- and the BRAKE SOURCE light (1 = on)
B747DR_hyd_light_eng_press      = deferred_dataref("laminar/B747/hydraulics/light/eng_press", "array[4]")
-- (2026-11-13; the 2026-11-12 review HA-1, 案 26) the flow each system can
-- give the gear's actuators, gpm (B747.19.hyd_model.lua: after the leakage
-- and the flight controls); read by the gear module (xtlua)
B747DR_hyd_spare_gpm            = deferred_dataref("laminar/B747/hydraulics/spare_gpm", "array[4]")
B747DR_hyd_light_dem_press      = deferred_dataref("laminar/B747/hydraulics/light/dem_press", "array[4]")
B747DR_hyd_light_sys_fault      = deferred_dataref("laminar/B747/hydraulics/light/sys_fault", "array[4]")
B747DR_hyd_light_brake_source   = deferred_dataref("laminar/B747/hydraulics/light/brake_source", "number")
-- the brake source the model chooses (0 accumulator, 1, 2, 4: system 4, then
-- 1, then 2) and its pressure (the accumulator's for 0), psi; the gear
-- module's brakes read them (4-2 step 2)
B747DR_hyd_brake_source         = deferred_dataref("laminar/B747/hydraulics/brake_source", "number")
B747DR_hyd_brake_psi            = deferred_dataref("laminar/B747/hydraulics/brake_psi", "number")
-- the HYD synoptic of the custom acf (B747.19.xt.hyd_power.lua): the engine
-- and demand pump symbols of systems 1-4 and the AUX pump symbol (codes
-- M.SYN_* in B747.19.hyd_model.lua), the supply shutoff valves (1 = open),
-- RSVR PRESS (1 = shown), the inoperative items of systems 1-4 (0 none,
-- 1 the list, 2 the list with THRUST REV) and of the sets M.SYN_SETS (1 = shown)
B747DR_hyd_syn_edp              = deferred_dataref("laminar/B747/hydraulics/synoptic/edp", "array[4]")
B747DR_hyd_syn_dem              = deferred_dataref("laminar/B747/hydraulics/synoptic/dem", "array[4]")
B747DR_hyd_syn_aux              = deferred_dataref("laminar/B747/hydraulics/synoptic/aux", "number")
B747DR_hyd_syn_sov              = deferred_dataref("laminar/B747/hydraulics/synoptic/sov", "array[4]")
B747DR_hyd_syn_rsvr_press       = deferred_dataref("laminar/B747/hydraulics/synoptic/rsvr_press", "array[4]")
B747DR_hyd_syn_inop             = deferred_dataref("laminar/B747/hydraulics/synoptic/inop", "array[4]")
B747DR_hyd_syn_inop_set         = deferred_dataref("laminar/B747/hydraulics/synoptic/inop_set", "array[6]")
-- (2026-11-04) the failures for the failure window (1 failed; the model's
-- inputs: docs/overhaul/notes/ATA-29.md §10): engine pump 1-4, demand pump
-- 1-4 (no flow), a leak in system 1-4 (its fluid drains in 120 s)
B747DR_hyd_fail_edp             = deferred_dataref("laminar/B747/hydraulics/fail/edp", "array[4]")
B747DR_hyd_fail_demand          = deferred_dataref("laminar/B747/hydraulics/fail/demand_pump", "array[4]")
B747DR_hyd_fail_leak            = deferred_dataref("laminar/B747/hydraulics/fail/leak", "array[4]")
-- (2026-11-04) the fluid overheat of system 1-4 (notes/ATA-29.md §11)
B747DR_hyd_fail_overheat        = deferred_dataref("laminar/B747/hydraulics/fail/overheat", "array[4]")
-- (2026-12-04, N19-FAIL-01) engine pump 1-4's pressure switch never sees low
-- pressure (MMEL p.178), reservoir 1-4's pressurization lost (MMEL p.176;
-- notes/ATA-29.md §18)
B747DR_hyd_fail_edp_ps          = deferred_dataref("laminar/B747/hydraulics/fail/edp_press_switch", "array[4]")
B747DR_hyd_fail_rsvr            = deferred_dataref("laminar/B747/hydraulics/fail/rsvr_press", "array[4]")
B747DR_rudder_ratio   = deferred_dataref("laminar/B747/flt_ctrls/rudder_ratio", "number")
-- the SRMs' rudder ratio changers (B747.45.xt.srm.lua, 4-1 step 2a): the
-- upper and lower rudders' authority (1 = 32 degrees); rudder_ratio is the
-- lower's. The pedals and the rudder trim together, -1..1 of the full
-- travel (B747.19.xt.hydraulics_override.lua): the ratio changers limit
-- them together (ATA27 p.596, p.634)
B747DR_rudder_ratio_upr = deferred_dataref("laminar/B747/flt_ctrls/rudder_ratio_upr", "number")
B747DR_rudder_ratio_lwr = deferred_dataref("laminar/B747/flt_ctrls/rudder_ratio_lwr", "number")
B747DR_rudder_input   = deferred_dataref("laminar/B747/flt_ctrls/rudder_input", "number")
-- the FCCs' autotrim to the SRMs (B747.19.xt.afds_control.lua to
-- B747.45.xt.srm.lua, 4-1 step 2b): the trim command (-1 nose down, 0, 1
-- nose up) and full-rate autotrim (1)
B747DR_autotrim_cmd   = deferred_dataref("laminar/B747/flt_ctrls/stab_trim/autotrim_cmd", "number")
B747DR_autotrim_frat  = deferred_dataref("laminar/B747/flt_ctrls/stab_trim/frat", "number")


B747DR_yaw_damper_lwr   = deferred_dataref("laminar/B747/flt_ctrls/yaw_damper_lwr", "number")
B747DR_yaw_damper_upr   = deferred_dataref("laminar/B747/flt_ctrls/yaw_damper_upr", "number")
B747DR_elevator_ratio   = deferred_dataref("laminar/B747/flt_ctrls/elevator_ratio", "number")
B747DR_rudder_lwr_pos   = deferred_dataref("laminar/B747/flt_ctrls/rudder_lwr_pos", "number")
B747DR_rudder_upr_pos   = deferred_dataref("laminar/B747/flt_ctrls/rudder_upr_pos", "number")
B747DR_l_elev_inner   = deferred_dataref("laminar/B747/flt_ctrls/l_elev_inner", "number")
B747DR_r_elev_inner   = deferred_dataref("laminar/B747/flt_ctrls/r_elev_inner", "number")
B747DR_l_elev_outer   = deferred_dataref("laminar/B747/flt_ctrls/l_elev_outer", "number")
B747DR_r_elev_outer   = deferred_dataref("laminar/B747/flt_ctrls/r_elev_outer", "number")

B747DR_sim_pitch_ratio   = deferred_dataref("laminar/B747/flt_ctrls/sim_pitch_ratio", "number")
B747DR_sim_roll_ratio   = deferred_dataref("laminar/B747/flt_ctrls/sim_roll_ratio", "number")
--B747DR_yaw_damp_ratio   = deferred_dataref("laminar/B747/flt_ctrls/sim_yaw_damp_ratio", "number")
B747DR_custom_pitch_ratio   = deferred_dataref("laminar/B747/flt_ctrls/custom_pitch_ratio", "number")
B747DR_custom_roll_ratio   = deferred_dataref("laminar/B747/flt_ctrls/custom_roll_ratio", "number")
B747DR_l_aileron_inner   = deferred_dataref("laminar/B747/flt_ctrls/l_aileron_inner", "number")
B747DR_r_aileron_inner   = deferred_dataref("laminar/B747/flt_ctrls/r_aileron_inner", "number")
B747DR_l_aileron_outer   = deferred_dataref("laminar/B747/flt_ctrls/l_aileron_outer", "number")
B747DR_r_aileron_outer   = deferred_dataref("laminar/B747/flt_ctrls/r_aileron_outer", "number")

B747DR_l_aileron_outer_lockout   = deferred_dataref("laminar/B747/flt_ctrls/left_outer_aileron_lockout", "number")
B747DR_r_aileron_outer_lockout   = deferred_dataref("laminar/B747/flt_ctrls/right_outer_aileron_lockout", "number")
B747DR_spoilers      = deferred_dataref("laminar/B747/flt_ctrls/spoilers", "array[13]") --0 unused

B747DR_flap_ratio = deferred_dataref("laminar/B747/cablecontrols/flap_ratio", "number")
B747DR_flap1 = deferred_dataref("laminar/B747/cablecontrols/flap1", "number")
B747DR_flap2 = deferred_dataref("laminar/B747/cablecontrols/flap2", "number")
B747DR_flap3 = deferred_dataref("laminar/B747/cablecontrols/flap3", "number")
B747DR_flap4 = deferred_dataref("laminar/B747/cablecontrols/flap4", "number")
B747DR_flap_deployed_ratio        = deferred_dataref("laminar/B747/gauges/indicators/flap_deployed_ratio", "number")
B747DR_flap_deployed_ratio1        = deferred_dataref("laminar/B747/gauges/indicators/flap_deployed_ratio1", "number")
B747DR_flap_deployed_ratio2        = deferred_dataref("laminar/B747/gauges/indicators/flap_deployed_ratio2", "number")
B747DR_flap_deployed_ratio3        = deferred_dataref("laminar/B747/gauges/indicators/flap_deployed_ratio3", "number")
B747DR_flap_deployed_ratio4        = deferred_dataref("laminar/B747/gauges/indicators/flap_deployed_ratio4", "number")
B747DR_yaw_damper_upr_on             = deferred_dataref("laminar/B747/flt_ctrls/yaw_damper_upr_on", "number")
B747DR_yaw_damper_lwr_on             = deferred_dataref("laminar/B747/flt_ctrls/yaw_damper_lwr_on", "number")
-- the yaw damper modules' modes, upper and lower (6-3 step 6a, B747.19.yd_model.lua):
-- 0 off, 1 power-up test, 2 ground operation, 3 fade-in, 4 flight, 5 fade-out, 6 fault INOP
B747DR_yd_mode                       = deferred_dataref("laminar/B747/flt_ctrls/yaw_damper_mode", "array[2]")
B747DR_outer_spoilers      = deferred_dataref("laminar/B747/flt_ctrls/outer_spoilers", "array[2]") --for stat display
B747DR_flaps      = deferred_dataref("laminar/B747/flt_ctrls/flaps", "array[5]") --0 unuse

B747DR_pidRollP = deferred_dataref("laminar/B747/flt_ctrls/pid/roll/p", "number")
B747DR_pidRollI = deferred_dataref("laminar/B747/flt_ctrls/pid/roll/i", "number")
B747DR_pidRollDL = deferred_dataref("laminar/B747/flt_ctrls/pid/roll/dl", "number")
B747DR_pidRollDH = deferred_dataref("laminar/B747/flt_ctrls/pid/roll/dh", "number")
B747DR_pidRollD = deferred_dataref("laminar/B747/flt_ctrls/pid/roll/d", "number")

B747DR_pidPitchPL = deferred_dataref("laminar/B747/flt_ctrls/pid/pitch/pl", "number")
B747DR_pidPitchPH = deferred_dataref("laminar/B747/flt_ctrls/pid/pitch/ph", "number")
B747DR_pidPitchP = deferred_dataref("laminar/B747/flt_ctrls/pid/pitch/p", "number")
B747DR_pidPitchI = deferred_dataref("laminar/B747/flt_ctrls/pid/pitch/i", "number")
B747DR_pidPitchD = deferred_dataref("laminar/B747/flt_ctrls/pid/pitch/d", "number")
-- (2026-11-22) the A/P's inner pitch loop's attitude rate gain in percent of
-- its own (0: its own; B747.19.xt.afds_control.lua), for finding the
-- cruise's pitch swing in X-Plane
B747DR_dbg_ap_rate_pct = deferred_dataref("laminar/B747/debug/ap_pitch_rate_pct", "number")
-- (2026-11-24) the same for the attitude error's gain (the proportional
-- and the integral), for finding the low speed's pitch swing (the
-- 2026-11-23 review's FCTL-1)
B747DR_dbg_ap_gain_pct = deferred_dataref("laminar/B747/debug/ap_pitch_gain_pct", "number")
B747DR_dbg_ap_int_pct = deferred_dataref("laminar/B747/debug/ap_pitch_int_pct", "number")

B747DR_pidyawP = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/p", "number")
B747DR_pidyawI = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/i", "number")
B747DR_pidyawD = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/d", "number")

B747DR_pidyawDslipH = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/d/slip/h", "number")
B747DR_pidyawDslipL = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/d/slip/l", "number")
B747DR_pidyawPslipH = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/p/slip/h", "number")
B747DR_pidyawPslipL = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/p/slip/l", "number")

B747DR_pidyawDrollH = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/d/roll/h", "number")
B747DR_pidyawDrollL = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/d/roll/l", "number")
B747DR_pidyawProllH = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/p/roll/h", "number")
B747DR_pidyawProllL = deferred_dataref("laminar/B747/flt_ctrls/pid/yaw/p/roll/l", "number")