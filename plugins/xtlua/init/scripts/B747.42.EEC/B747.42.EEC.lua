--[[
*****************************************************************************************
* Program Script Name	:	B747.42.EEC
* Author Name			:	Marauder28
*
*   Revisions:
*   -- DATE --	--- REV NO ---		--- DESCRIPTION ---
*   2020-11-19	0.01a				Start of Dev
*	2021-05-27	0.1					Initial Release
*
*
*
*****************************************************************************************
*
*****************************************************************************************
--]]

--*************************************************************************************--
--** 					         EARLY FUNCTION DEFITIONS                            **--
--*************************************************************************************--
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


--*************************************************************************************--
--** 				        CREATE READ-WRITE CUSTOM DATAREFS                        **--
--*************************************************************************************--
--THRUST CALC
B747DR_TO_throttle				= deferred_dataref("laminar/B747/engines/thrustref_throttle", "number")
B747DR_display_N1				= deferred_dataref("laminar/B747/engines/display_N1", "array[4]")
B747DR_display_N1_ref			= deferred_dataref("laminar/B747/engines/display_N1_ref", "array[4]")
B747DR_display_N1_max			= deferred_dataref("laminar/B747/engines/display_N1_max", "array[4]")
B747DR_display_N2				= deferred_dataref("laminar/B747/engines/display_N2", "array[4]")
B747DR_display_N3				= deferred_dataref("laminar/B747/engines/display_N3", "array[4]")
B747DR_display_EPR				= deferred_dataref("laminar/B747/engines/display_EPR", "array[4]")
B747DR_display_EPR_ref			= deferred_dataref("laminar/B747/engines/display_EPR_ref", "array[4]")
B747DR_display_EPR_max			= deferred_dataref("laminar/B747/engines/display_EPR_max", "array[4]")
-- (the FMC's step 9g3) the takeoff's thrust reduction (%: the derate and the
-- assumed temperature) for the FMC's climb derate (FCOM p.1273)
B747DR_eec_to_reduction			= deferred_dataref("laminar/B747/engines/to_reduction", "number")
B747DR_display_GE_EGT			= deferred_dataref("laminar/B747/engines/display_GE_EGT", "array[4]")
B747DR_display_EGT				= deferred_dataref("laminar/B747/engines/display_EGT", "array[4]")
B747DR_ref_line_magenta 		= deferred_dataref("laminar/B747/engines/display_ref_line_magenta", "number")
B747DR_throttle_resolver_angle 	= deferred_dataref("laminar/B747/engines/TRA", "array[4]")
B747DR_log_level = deferred_dataref("laminar/B747/engines/logging", "number")  --true / false

B747DR_pidthrottleP = deferred_dataref("laminar/B747/flt_ctrls/pid/throttle/p", "number")
--B747DR_pidthrottleHP = deferred_dataref("laminar/B747/flt_ctrls/pid/throttle/highp", "number")
--B747DR_pidthrottleLP = deferred_dataref("laminar/B747/flt_ctrls/pid/throttle/lowp", "number")
B747DR_pidthrottleI = deferred_dataref("laminar/B747/flt_ctrls/pid/throttle/i", "number")
B747DR_pidthrottleD = deferred_dataref("laminar/B747/flt_ctrls/pid/throttle/d", "number")

B747DR_pideccI = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/N1/i", "number")
B747DR_pideccD = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/N1/d", "number")
B747DR_pideccP = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/N1/p", "number")

B747DR_pidepr_eccI = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/epr/i", "number")
B747DR_pidepr_eccD = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/epr/d", "number")
B747DR_pidepr_eccP = deferred_dataref("laminar/B747/flt_ctrls/pid/ecc/epr/p", "number")

-- (2026-11-04) the failures for the failure window (1 failed; the EEC
-- model's inputs: docs/overhaul/notes/ATA-70-80.md §10): the EEC reverts to
-- the alternate mode by itself; an EEC system fault (degraded). The EECs
-- in the alternate mode, for the ALTN lights (1)
B747DR_eec_fail_altn = deferred_dataref("laminar/B747/engines/fail/eec_altn", "array[4]")
B747DR_eec_fail_fault = deferred_dataref("laminar/B747/engines/fail/eec_fault", "array[4]")
-- (2026-12-04, N19-ENG-13) the P&W EEC's sensors common to both channels
-- (1 failed): 0-3 Tt2 of engines 1-4, 4-7 Pt2, 8-11 Pt4.95; each reverts
-- that EEC to the alternate mode (PW_PPM p.220; B747.42.eec_model.lua's
-- sensor_reverts)
B747DR_eec_fail_sensor = deferred_dataref("laminar/B747/engines/fail/eec_sensor", "array[12]")
-- (2026-11-04) the idle selection stuck at minimum or at approach idle
-- (ENG n LOW IDLE, >IDLE DISAGREE: notes/ATA-70-80.md §12)
B747DR_eec_fail_idle_min = deferred_dataref("laminar/B747/engines/fail/idle_min", "array[4]")
B747DR_eec_fail_idle_approach = deferred_dataref("laminar/B747/engines/fail/idle_approach", "array[4]")
B747DR_eec_altn_light = deferred_dataref("laminar/B747/engines/eec/altn_light", "array[4]")
-- (2026-11-10) a hot start (the start's EGT far over its normal peak) and an
-- EGT rising while the engine runs (EGT OVERTEMP): the EGT model's inputs
-- (B747.42.egt_model.lua, P&W and GE)
B747DR_eec_fail_hot_start = deferred_dataref("laminar/B747/engines/fail/hot_start", "array[4]")
B747DR_eec_fail_egt_high = deferred_dataref("laminar/B747/engines/fail/egt_high", "array[4]")
-- (2026-11-10) the thrust control's open-loop test, for measuring X-Plane's
-- engine (B747.42.xt.eec_thrust.lua, tests/flight/measure/eec_steps_*.json):
-- test_open 1 holds each engine's throttle at its value when the test began
-- plus test_step_pm per mille (integers: the Web API writes no fractions to
-- XTLua's datarefs). Not used in flight
B747DR_eec_test_open = deferred_dataref("laminar/B747/engines/eec/test_open", "number")
B747DR_eec_test_step_pm = deferred_dataref("laminar/B747/engines/eec/test_step_pm", "number")
