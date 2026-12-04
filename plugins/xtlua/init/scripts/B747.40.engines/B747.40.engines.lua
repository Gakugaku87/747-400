--[[
*****************************************************************************************
* Program Script Name	:	B747.40.engines
* Author Name			:	Jim Gregory
*
*   Revisions:
*   -- DATE --	--- REV NO ---		--- DESCRIPTION ---
*   2016-04-26	0.01a				Start of Dev
*
*
*
*
*****************************************************************************************
*        COPYRIGHT � 2016 JIM GREGORY / LAMINAR RESEARCH - ALL RIGHTS RESERVED	        *
*****************************************************************************************
--]]


--*************************************************************************************--
--** 					              XLUA GLOBALS              				     **--
--*************************************************************************************--

--[[

SIM_PERIOD - this contains the duration of the current frame in seconds (so it is alway a
fraction).  Use this to normalize rates,  e.g. to add 3 units of fuel per second in a
per-frame callback you’d do fuel = fuel + 3 * SIM_PERIOD.

--]]


--*************************************************************************************--
--** 					               CONSTANTS                    				 **--
--*************************************************************************************--

--NUM_THRUST_LEVERS = 5


function null_command(phase, duration)
end
--replace create command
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
--** 				        CREATE READ-ONLY CUSTOM DATAREFS               	         **--
--*************************************************************************************--
B747DR_throttle						= deferred_dataref("laminar/B747/engine/throttle", "array[4]")
B747DR_throttle_reversor			= deferred_dataref("laminar/B747/engine/throttle_reversor", "array[4]")
B747DR_thrust_mnp_show				= deferred_dataref("laminar/B747/engine/thrust_mnp_show", "array[4]")
B747DR_thrust_mnp_show_all			= deferred_dataref("laminar/B747/engine/thrust_mnp_show_all", "number")

B747DR_reverse_mnp_show				= deferred_dataref("laminar/B747/engine/rev_mnp_show", "array[4)")
B747DR_reverse_mnp_show_all			= deferred_dataref("laminar/B747/engine/rev_mnp_show_all", "number")

B747DR_engine_fuel_valve_pos        = deferred_dataref("laminar/B747/engines/fuel_valve_pos", "array[4)")
-- the start valve commands from the engine start model (1 open), read by the bleed glue
B747DR_engine_start_valve_cmd       = deferred_dataref("laminar/B747/engines/start_valve_cmd", "array[4]")
-- (the FMC's step 9h3) 1 with the engine inoperative (N2 under the ENG FAIL
-- speed), from the engine start model, read by the FMC, the AFDS and the A/T
B747DR_engine_inop                  = deferred_dataref("laminar/B747/engines/inop", "array[4]")
B747DR_EICAS2_fuel_on_ind_status    = deferred_dataref("laminar/B747/engines/fuel_on_indicator_status", "array[4)")
B747DR_EICAS2_oil_press_status      = deferred_dataref("laminar/B747/engines/EICAS2_oil_press_status", "array[4)")
B747DR_EICAS2_engine_vibration      = deferred_dataref("laminar/B747/engines/vibration", "array[4)")
B747DR_EICAS2_engine_disturbance    = deferred_dataref("laminar/B747/engines/disturbance", "number")
B747DR_engine_vibration_position    = deferred_dataref("laminar/B747/engine/vibration_position", "array[4)")
B747DR_engine_oil_press_psi         = deferred_dataref("laminar/B747/engines/oil_press_psi", "array[4)")
B747DR_engine_oil_temp_degC         = deferred_dataref("laminar/B747/engines/oil_temp_degC", "array[4)")
B747DR_engine_oil_qty_liters        = deferred_dataref("laminar/B747/engines/oil_qty_liters", "array[4)")
B747DR_elec_apu_oil      			= deferred_dataref("laminar/B747/apu/oil", "number")
B747DR_engine_apu_n2      	        = deferred_dataref("laminar/B747/apu/n2", "number")
-- (2026-11-04) the APU's failures for the failure window (1 failed; the APU
-- model's inputs: docs/overhaul/notes/ATA-49.md §11): a limit exceeded, the
-- APU bleed duct's leak
B747DR_apu_fail_limit               = deferred_dataref("laminar/B747/apu/fail/limit", "number")
B747DR_apu_fail_duct_leak           = deferred_dataref("laminar/B747/apu/fail/duct_leak", "number")
-- the inlet door's actuator jammed (APU DOOR: notes/ATA-49.md §12)
B747DR_apu_fail_door                = deferred_dataref("laminar/B747/apu/fail/door", "number")
-- (2026-11-04) the engines' scavenge oil filter clogging (1 failed; ENG n
-- OIL FILT on the CF6: docs/overhaul/notes/ATA-70-80.md §11)
B747DR_engine_fail_oil_filter       = deferred_dataref("laminar/B747/engines/fail/oil_filter", "array[4]")
B747DR_EPR_max_limit                = deferred_dataref("laminar/B747/engines/EPR/max_limit", "array[4)")
B747DR_EGT_amber_inhibit            = deferred_dataref("laminar/B747/engines/EGT/amber_inhibit", "array[4)")
-- (2026-11-04) the oil overheating (ENG n OIL TEMP: notes/ATA-70-80.md §12)
B747DR_engine_fail_oil_temp         = deferred_dataref("laminar/B747/engines/fail/oil_temp", "array[4]")
-- (2026-11-10) one igniter failed (1 failed; the engine start model's
-- inputs): 0-3 igniter 1 of engines 1-4, 4-7 igniter 2 (X-Plane's
-- rel_ignitr fails both of an engine's)
B747DR_engine_fail_igniter          = deferred_dataref("laminar/B747/engines/fail/igniter", "array[8]")
-- (2026-12-04, N19-FAIL-01) the failure window's (1 failed; the engine start
-- model's inputs, docs/overhaul/notes/ATA-70-80.md §44): the engine fuel
-- valve stuck where it is; the N2 speed card (the START switch not let go
-- at 50 % N2); the EEC's autostart; the continuous ignition's selection by
-- the TE flaps (all engines) and by each engine's nacelle anti-ice
B747DR_engine_fail_fuel_valve       = deferred_dataref("laminar/B747/engines/fail/fuel_valve", "array[4]")
B747DR_engine_fail_speed_card       = deferred_dataref("laminar/B747/engines/fail/speed_card", "array[4]")
B747DR_engine_fail_autostart        = deferred_dataref("laminar/B747/engines/fail/autostart", "array[4]")
B747DR_engine_fail_ign_flaps        = deferred_dataref("laminar/B747/engines/fail/ign_flaps", "number")
B747DR_engine_fail_ign_nai          = deferred_dataref("laminar/B747/engines/fail/ign_nai", "array[4]")
-- the reverse thrust lever's interlock not released: reverse idle only (the
-- reverser model's input, notes/ATA-70-80.md §44)
B747DR_engine_fail_rev_interlock    = deferred_dataref("laminar/B747/engines/fail/rev_interlock", "array[4]")
B747DR_EGT_amber_on                 = deferred_dataref("laminar/B747/engines/EGT/amber_on", "array[4)")
B747DR_EGT_white_on                 = deferred_dataref("laminar/B747/engines/EGT/white_on", "array[4)")
B747DR_EGT_red_on                   = deferred_dataref("laminar/B747/engines/EGT/red_on", "array[4]")
B747DR_EGT_start_limit_on           = deferred_dataref("laminar/B747/engines/EGT/start_limit_on", "array[4]")
-- the red readouts and tapes and the red boxes (2-3 step 3, B747.40.xt.engine_display.lua)
B747DR_EGT_box_red                  = deferred_dataref("laminar/B747/engines/EGT/box_red", "array[4]")
B747DR_N1_red_on                    = deferred_dataref("laminar/B747/engines/N1/red_on", "array[4]")
B747DR_N1_box_red                   = deferred_dataref("laminar/B747/engines/N1/box_red", "array[4]")
B747DR_N2_red_on                    = deferred_dataref("laminar/B747/engines/N2/red_on", "array[4]")
B747DR_N2_box_red                   = deferred_dataref("laminar/B747/engines/N2/box_red", "array[4]")
B747DR_N3_red_on                    = deferred_dataref("laminar/B747/engines/N3/red_on", "array[4]")
B747DR_N3_box_red                   = deferred_dataref("laminar/B747/engines/N3/box_red", "array[4]")
B747DR_EPR_red_on                   = deferred_dataref("laminar/B747/engines/EPR/red_on", "array[4]")
-- the secondary EICAS's oil and vibration colours and labels (2-3 step 3)
B747DR_oil_press_amber              = deferred_dataref("laminar/B747/engines/oil_press_amber", "array[4]")
B747DR_oil_qty_magenta              = deferred_dataref("laminar/B747/engines/oil_qty_magenta", "array[4]")
-- (2026-12-04) each engine type's oil limits on the panel (N19-ENG-15, 16):
-- the oil temperature's colour (0 white, 1 amber, 2 red) and the oil
-- pointers' values on the panel's fixed tapes (B747.40.engine_display_model.lua)
B747DR_oil_temp_color               = deferred_dataref("laminar/B747/engines/oil_temp_color", "array[4]")
B747DR_oil_temp_tape                = deferred_dataref("laminar/B747/engines/oil_temp_tape", "array[4]")
B747DR_oil_press_tape               = deferred_dataref("laminar/B747/engines/oil_press_tape", "array[4]")
B747DR_vib_source                   = deferred_dataref("laminar/B747/engines/vib_source", "array[4]")
-- the secondary engine exceedances of any engine: N2, oil, vibration (5-2
-- step 6b, the EICAS formats)
B747DR_sec_exceed                   = deferred_dataref("laminar/B747/engines/sec_exceed", "array[3]")

B747DR_init_engines_CD              = deferred_dataref("laminar/B747/engines/init_CD", "number")

B747DR_engine_TOGA_mode             = deferred_dataref("laminar/B747/engines/TOGA_mode", "number")

B747DR_ref_thr_limit_mode           = deferred_dataref("laminar/B747/engines/ref_thr_limit_mode", "string")

B747DR_autothrottle_fail            = deferred_dataref("laminar/B747/engines/autothrottle_fail", "number")
B747DR_autothrottle_active            = deferred_dataref("laminar/B747/engines/autothrottle_active", "number")
B747DR_reverser_lockout            = deferred_dataref("laminar/B747/engines/reverser_lockout", "number")


-- AI
B747CMD_ai_engines_quick_start		= deferred_command("laminar/B747/ai/engines_quick_start", "number", B747_ai_engines_quick_start_CMDhandler)


B747DR_engine_fire				= deferred_dataref("laminar/B747/annunciators/engine_fires", "array[5)")






