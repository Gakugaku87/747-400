--[[
*****************************************************************************************
* Program Script Name	:	B747.25.fuel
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

NUM_FUEL_TOGGLE_SW = 4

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

--*************************************************************************************--
--** 					            GLOBAL VARIABLES                				 **--
--*************************************************************************************--

B747 = {}
B747.fuel = {}

-- CREATE FUEL TANK TABLES
local tankName = {"center_tank", "main1_tank", "main2_tank", "main3_tank", "main4_tank", "stab_tank", "res2_tank", "res3_tank"}
for _, tank_name in ipairs(tankName) do
    B747.fuel[tank_name] = {}
end

B747.fuel.engine1 = {}
B747.fuel.engine2 = {}
B747.fuel.engine3 = {}
B747.fuel.engine4 = {}

-- PUMPS
B747.fuel.center_tank.ovrd_jett_pump_L 	= {}
B747.fuel.center_tank.ovrd_jett_pump_R 	= {}
B747.fuel.center_tank.scvg_pump_L1		= {}
B747.fuel.center_tank.scvg_pump_L2		= {}
B747.fuel.center_tank.scvg_pump_R1		= {}
B747.fuel.center_tank.scvg_pump_R2		= {}

B747.fuel.main1_tank.main_pump_fwd		= {}
B747.fuel.main1_tank.main_pump_aft		= {}

B747.fuel.main2_tank.main_pump_fwd		= {}
B747.fuel.main2_tank.main_pump_aft		= {}
B747.fuel.main2_tank.ovrd_jett_pump_fwd	= {}
B747.fuel.main2_tank.ovrd_jett_pump_aft	= {}
B747.fuel.main2_tank.apu_dc_pump		= {}

B747.fuel.main3_tank.main_pump_fwd		= {}
B747.fuel.main3_tank.main_pump_aft		= {}
B747.fuel.main3_tank.ovrd_jett_pump_fwd	= {}
B747.fuel.main3_tank.ovrd_jett_pump_aft	= {}

B747.fuel.main4_tank.main_pump_fwd		= {}
B747.fuel.main4_tank.main_pump_aft		= {}

B747.fuel.stab_tank.xfr_jett_pump_L		= {}
B747.fuel.stab_tank.xfr_jett_pump_R		= {}

    B747.fuel.center_tank.ovrd_jett_pump_L.on		= deferred_dataref("laminar/B747/fuel/center_tank/ovrd_jett_pump_L_on", "number")
    B747.fuel.center_tank.ovrd_jett_pump_R.on		= deferred_dataref("laminar/B747/fuel/center_tank/ovrd_jett_pump_R_on", "number")
    B747.fuel.center_tank.scvg_pump_L1.on			= deferred_dataref("laminar/B747/fuel/center_tank/scvg_pump_L1_on", "number")
    B747.fuel.center_tank.scvg_pump_L2.on			= deferred_dataref("laminar/B747/fuel/center_tank/scvg_pump_L2_on", "number")
    B747.fuel.center_tank.scvg_pump_R1.on			= deferred_dataref("laminar/B747/fuel/center_tank/scvg_pump_R1_on", "number")
    B747.fuel.center_tank.scvg_pump_R2.on			= deferred_dataref("laminar/B747/fuel/center_tank/scvg_pump_R2_on", "number")

    B747.fuel.main1_tank.main_pump_fwd.on			= deferred_dataref("laminar/B747/fuel/main1_tank/main_pump_fwd_on", "number")
    B747.fuel.main1_tank.main_pump_aft.on			= deferred_dataref("laminar/B747/fuel/main1_tank/main_pump_aft_on", "number")

    B747.fuel.main2_tank.main_pump_fwd.on			= deferred_dataref("laminar/B747/fuel/main2_tank/main_pump_fwd_on", "number")
    B747.fuel.main2_tank.main_pump_aft.on			= deferred_dataref("laminar/B747/fuel/main2_tank/main_pump_aft_on", "number")
    B747.fuel.main2_tank.ovrd_jett_pump_fwd.on	    = deferred_dataref("laminar/B747/fuel/main2_tank/ovrd_jett_pump_fwd_on", "number")
    B747.fuel.main2_tank.ovrd_jett_pump_aft.on	    = deferred_dataref("laminar/B747/fuel/main2_tank/ovrd_jett_pump_aft_on", "number")
    B747.fuel.main2_tank.apu_dc_pump.on			    = deferred_dataref("laminar/B747/fuel/main2_tank/apu_dc_pump_on", "number")

    B747.fuel.main3_tank.main_pump_fwd.on			= deferred_dataref("laminar/B747/fuel/main3_tank/main_pump_fwd_on", "number")
    B747.fuel.main3_tank.main_pump_aft.on			= deferred_dataref("laminar/B747/fuel/main3_tank/main_pump_aft_on", "number")
    B747.fuel.main3_tank.ovrd_jett_pump_fwd.on	    = deferred_dataref("laminar/B747/fuel/main3_tank/ovrd_jett_pump_fwd_on", "number")
    B747.fuel.main3_tank.ovrd_jett_pump_aft.on	    = deferred_dataref("laminar/B747/fuel/main3_tank/ovrd_jett_pump_aft_on", "number")

    B747.fuel.main4_tank.main_pump_fwd.on			= deferred_dataref("laminar/B747/fuel/main4_tank/main_pump_fwd_on", "number")
    B747.fuel.main4_tank.main_pump_aft.on			= deferred_dataref("laminar/B747/fuel/main4_tank/main_pump_aft_on", "number")

    B747.fuel.stab_tank.xfr_jett_pump_L.on		    = deferred_dataref("laminar/B747/fuel/stab_tank/xfr_jett_pump_L_on", "number")
    B747.fuel.stab_tank.xfr_jett_pump_R.on		    = deferred_dataref("laminar/B747/fuel/stab_tank/xfr_jett_pump_R_on", "number")

-- VALVES
B747.fuel.center_tank.refuel_vlv_L		= {}
B747.fuel.center_tank.refuel_vlv_R		= {}
B747.fuel.center_tank.jett_vlv_L		= {}
B747.fuel.center_tank.jett_vlv_R		= {}
B747.fuel.center_tank.stab_xfr_vlv_L	= {}
B747.fuel.center_tank.stab_xfr_vlv_R	= {}
B747.fuel.center_tank.flow_eq_vlv		= {}

B747.fuel.main1_tank.refuel_vlv			= {}
B747.fuel.main1_tank.main_xfr_vlv		= {}

B747.fuel.main2_tank.refuel_vlv_L		= {}
B747.fuel.main2_tank.refuel_vlv_R		= {}
B747.fuel.main2_tank.jett_vlv			= {}
B747.fuel.main2_tank.apu_vlv			= {}

B747.fuel.main3_tank.refuel_vlv_L		= {}
B747.fuel.main3_tank.refuel_vlv_R		= {}
B747.fuel.main3_tank.jett_vlv			= {}

B747.fuel.main4_tank.refuel_vlv			= {}
B747.fuel.main4_tank.main_xfr_vlv		= {}

B747.fuel.stab_tank.refuel_vlv			= {}
B747.fuel.stab_tank.isolation_vlv_L		= {}
B747.fuel.stab_tank.xfr_jett_vlv_L		= {}
B747.fuel.stab_tank.isolation_vlv_R		= {}
B747.fuel.stab_tank.xfr_jett_vlv_R		= {}

B747.fuel.res2_tank.refuel_vlv			= {}
B747.fuel.res2_tank.xfr_vlv_A			= {}
B747.fuel.res2_tank.xfr_vlv_B			= {}

B747.fuel.res3_tank.refuel_vlv			= {}
B747.fuel.res3_tank.xfr_vlv_A			= {}
B747.fuel.res3_tank.xfr_vlv_B			= {}

B747.fuel.engine1.xfeed_vlv			    = {}
B747.fuel.engine2.xfeed_vlv			    = {}
B747.fuel.engine3.xfeed_vlv			    = {}
B747.fuel.engine4.xfeed_vlv			    = {}

B747.fuel.spar_vlv1						= {}
B747.fuel.spar_vlv2						= {}
B747.fuel.spar_vlv3						= {}
B747.fuel.spar_vlv4						= {}

B747.fuel.jett_nozzle_vlv_L				= {}
B747.fuel.jett_nozzle_vlv_R				= {}

    -- VALVE TARGET POS
    B747.fuel.center_tank.refuel_vlv_L.target_pos	= 0
    B747.fuel.center_tank.refuel_vlv_R.target_pos	= 0
    B747.fuel.center_tank.jett_vlv_L.target_pos		= 0
    B747.fuel.center_tank.jett_vlv_R.target_pos		= 0
    B747.fuel.center_tank.stab_xfr_vlv_L.target_pos = 0
    B747.fuel.center_tank.stab_xfr_vlv_R.target_pos	= 0
    B747.fuel.center_tank.flow_eq_vlv.target_pos    = 0

    B747.fuel.main1_tank.refuel_vlv.target_pos		= 0
    B747.fuel.engine1.xfeed_vlv.target_pos		    = 0
    B747.fuel.main1_tank.main_xfr_vlv.target_pos    = 0

    B747.fuel.main2_tank.refuel_vlv_L.target_pos	= 0
    B747.fuel.main2_tank.refuel_vlv_R.target_pos	= 0
    B747.fuel.engine2.xfeed_vlv.target_pos		    = 0
    B747.fuel.main2_tank.jett_vlv.target_pos		= 0
    B747.fuel.main2_tank.apu_vlv.target_pos			= 0

    B747.fuel.main3_tank.refuel_vlv_L.target_pos	= 0
    B747.fuel.main3_tank.refuel_vlv_R.target_pos	= 0
    B747.fuel.engine3.xfeed_vlv.target_pos		    = 0
    B747.fuel.main3_tank.jett_vlv.target_pos	    = 0

    B747.fuel.main4_tank.refuel_vlv.target_pos		= 0
    B747.fuel.engine4.xfeed_vlv.target_pos		    = 0
    B747.fuel.main4_tank.main_xfr_vlv.target_pos	= 0

    B747.fuel.stab_tank.refuel_vlv.target_pos		= 0
    B747.fuel.stab_tank.isolation_vlv_L.target_pos	= 0
    B747.fuel.stab_tank.xfr_jett_vlv_L.target_pos	= 0
    B747.fuel.stab_tank.isolation_vlv_R.target_pos	= 0
    B747.fuel.stab_tank.xfr_jett_vlv_R.target_pos	= 0

    B747.fuel.res2_tank.refuel_vlv.target_pos		= 0
    B747.fuel.res2_tank.xfr_vlv_A.target_pos        = 0
    B747.fuel.res2_tank.xfr_vlv_B.target_pos		= 0

    B747.fuel.res3_tank.refuel_vlv.target_pos		= 0
    B747.fuel.res3_tank.xfr_vlv_A.target_pos		= 0
    B747.fuel.res3_tank.xfr_vlv_B.target_pos		= 0

    B747.fuel.spar_vlv1.target_pos					= 0
    B747.fuel.spar_vlv2.target_pos					= 0
    B747.fuel.spar_vlv3.target_pos					= 0
    B747.fuel.spar_vlv4.target_pos					= 0

    B747.fuel.jett_nozzle_vlv_L.target_pos			= 0
    B747.fuel.jett_nozzle_vlv_R.target_pos			= 0

    B747.fuel.center_tank.refuel_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/center_tank/refuel_vlv_L_pos", "number")
    B747.fuel.center_tank.refuel_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/center_tank/refuel_vlv_R_pos", "number")
    B747.fuel.center_tank.jett_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/center_tank/jett_vlv_L_pos", "number")
    B747.fuel.center_tank.jett_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/center_tank/jett_vlv_R_pos", "number")
    B747.fuel.center_tank.stab_xfr_vlv_L.pos    = deferred_dataref("laminar/B747/fuel/center_tank/stab_xfr_vlv_L_pos", "number")
    B747.fuel.center_tank.stab_xfr_vlv_R.pos    = deferred_dataref("laminar/B747/fuel/center_tank/stab_xfr_vlv_R_pos", "number")
    B747.fuel.center_tank.flow_eq_vlv.pos	    = deferred_dataref("laminar/B747/fuel/center_tank/flow_eq_vlv_pos", "number")

    B747.fuel.main1_tank.refuel_vlv.pos		    = deferred_dataref("laminar/B747/fuel/main1_tank/refuel_vlv_pos", "number")
    B747.fuel.main1_tank.main_xfr_vlv.pos	    = deferred_dataref("laminar/B747/fuel/main1_tank/main_xfr_vlv_pos", "number")

    B747.fuel.main2_tank.refuel_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/main2_tank/refuel_vlv_L_pos", "number")
    B747.fuel.main2_tank.refuel_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/main2_tank/refuel_vlv_R_pos", "number")
    B747.fuel.main2_tank.jett_vlv.pos		    = deferred_dataref("laminar/B747/fuel/main2_tank/jett_vlv_pos", "number")
    B747.fuel.main2_tank.apu_vlv.pos		    = deferred_dataref("laminar/B747/fuel/main2_tank/apu_vlv_pos", "number")

    B747.fuel.main3_tank.refuel_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/main3_tank/refuel_vlv_L_pos", "number")
    B747.fuel.main3_tank.refuel_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/main3_tank/refuel_vlv_R_pos", "number")
    B747.fuel.main3_tank.jett_vlv.pos		    = deferred_dataref("laminar/B747/fuel/main3_tank/jett_vlv_pos", "number")

    B747.fuel.main4_tank.refuel_vlv.pos	        = deferred_dataref("laminar/B747/fuel/main4_tank/refuel_vlv_pos", "number")
    B747.fuel.main4_tank.main_xfr_vlv.pos	    = deferred_dataref("laminar/B747/fuel/main4_tank/main_xfr_vlv_pos", "number")

    B747.fuel.stab_tank.refuel_vlv.pos		    = deferred_dataref("laminar/B747/fuel/stab_tank/refuel_vlv_pos", "number")
    B747.fuel.stab_tank.isolation_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/stab_tank/isolation_vlv_L_pos", "number")
    B747.fuel.stab_tank.xfr_jett_vlv_L.pos	    = deferred_dataref("laminar/B747/fuel/stab_tank/xfr_jett_vlv_L_pos", "number")
    B747.fuel.stab_tank.isolation_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/stab_tank/isolation_vlv_R_pos", "number")
    B747.fuel.stab_tank.xfr_jett_vlv_R.pos	    = deferred_dataref("laminar/B747/fuel/stab_tank/xfr_jett_vlv_R_pos", "number")

    B747.fuel.res2_tank.refuel_vlv.pos		    = deferred_dataref("laminar/B747/fuel/res2_tank/refuel_vlv_pos", "number")
    B747.fuel.res2_tank.xfr_vlv_A.pos		    = deferred_dataref("laminar/B747/fuel/res2_tank/xfr_vlv_A_pos", "number")
    B747.fuel.res2_tank.xfr_vlv_B.pos		    = deferred_dataref("laminar/B747/fuel/res2_tank/xfr_vlv_B_pos", "number")

    B747.fuel.res3_tank.refuel_vlv.pos		    = deferred_dataref("laminar/B747/fuel/res3_tank/refuel_vlv_pos", "number")
    B747.fuel.res3_tank.xfr_vlv_A.pos		    = deferred_dataref("laminar/B747/fuel/res3_tank/xfr_vlv_A_pos", "number")
    B747.fuel.res3_tank.xfr_vlv_B.pos		    = deferred_dataref("laminar/B747/fuel/res3_tank/xfr_vlv_B_pos", "number")

    B747.fuel.engine1.xfeed_vlv.pos		        = deferred_dataref("laminar/B747/fuel/engine1/xfeed_vlv_pos", "number")
    B747.fuel.engine2.xfeed_vlv.pos		        = deferred_dataref("laminar/B747/fuel/engine2/xfeed_vlv_pos", "number")
    B747.fuel.engine3.xfeed_vlv.pos		        = deferred_dataref("laminar/B747/fuel/engine3/xfeed_vlv_pos", "number")
    B747.fuel.engine4.xfeed_vlv.pos		        = deferred_dataref("laminar/B747/fuel/engine4/xfeed_vlv_pos", "number")

    B747.fuel.spar_vlv1.pos					    = deferred_dataref("laminar/B747/fuel/spar_vlv1_pos", "number")
    B747.fuel.spar_vlv2.pos					    = deferred_dataref("laminar/B747/fuel/spar_vlv2_pos", "number")
    B747.fuel.spar_vlv3.pos				        = deferred_dataref("laminar/B747/fuel/spar_vlv3_pos", "number")
    B747.fuel.spar_vlv4.pos				        = deferred_dataref("laminar/B747/fuel/spar_vlv4_pos", "number")

    B747.fuel.jett_nozzle_vlv_L.pos			    = deferred_dataref("laminar/B747/fuel/jett_nozzle_vlv_L_pos", "number")
    B747.fuel.jett_nozzle_vlv_R.pos			    = deferred_dataref("laminar/B747/fuel/jett_nozzle_vlv_R_pos", "number")



--*************************************************************************************--
--** 					            LOCAL VARIABLES                 				 **--
--*************************************************************************************--


B747DR_fuel_jettison_sel_dial_pos       = deferred_dataref("laminar/B747/fuel/fuel_jettison/sel_dial_pos", "number")
B747DR_fuel_control_toggle_switch_pos   = deferred_dataref("laminar/B747/fuel/fuel_control/toggle_sw_pos", "array[4]")

B747DR_stab_fuel_pump_press_low_L       = deferred_dataref("laminar/B747/fuel/stab_pump_L/pressure_low", "number")
B747DR_stab_fuel_pump_press_low_R       = deferred_dataref("laminar/B747/fuel/stab_pump_R/pressure_low", "number")

-- (2026-11-04) failures, 1 failed (the fuel model's inputs, for the failure
-- window; docs/overhaul/notes/ATA-28.md §11): each pump in the order of
-- B747_fuel_model.PUMPS (below), each valve stuck in the order of
-- B747_fuel_model.VALVES (X FEED 1-4, the spar valves 1-4, the reserve
-- transfer valves 2A, 2B, 3A, 3B, the main 1 and 4 transfer valves, the
-- jettison valves CTR L, CTR R, main 2, main 3, the nozzle valves L, R, the
-- APU fuel valve), the temperature sensor, FJCC A and B
B747DR_fuel_fail_pump                   = deferred_dataref("laminar/B747/fuel/fail/pump", "array[16]")
B747DR_fuel_fail_valve                  = deferred_dataref("laminar/B747/fuel/fail/valve", "array[21]")
B747DR_fuel_fail_temp                   = deferred_dataref("laminar/B747/fuel/fail/temp", "number")
B747DR_fuel_fail_fjcc                   = deferred_dataref("laminar/B747/fuel/fail/fjcc", "array[2]")
-- (2026-12-04, N19-FAIL-01) FSMC A and B; both failed, no fuel management
-- command (MMEL p.161 22-2; notes/ATA-28.md §18)
B747DR_fuel_fail_fsmc                   = deferred_dataref("laminar/B747/fuel/fail/fsmc", "array[2]")

-- overhead panel lights from the fuel model (1 on), read by the lighting
-- module: PRESS in the order of B747_fuel_model.PUMPS (MAIN 1 FWD, 1 AFT,
-- 2 FWD, 2 AFT, 3 FWD, 3 AFT, 4 FWD, 4 AFT, OVRD 2 FWD, 2 AFT, 3 FWD, 3 AFT,
-- CTR L, CTR R, STAB L, STAB R); X FEED 1-4 VALVE; NOZZLE L, R VALVE
B747DR_fuel_light_pump_press            = deferred_dataref("laminar/B747/fuel/light/pump_press", "array[16]")
B747DR_fuel_light_xfeed_valve           = deferred_dataref("laminar/B747/fuel/light/xfeed_valve", "array[4]")
B747DR_fuel_light_nozzle_valve          = deferred_dataref("laminar/B747/fuel/light/nozzle_valve", "array[2]")

-- the synoptic from the fuel model (FCOM p.1447-1449, ATA26_28 p.421-422),
-- read by the panel: each pump's symbol in the order above (0 white, 1 cyan
-- armed, 2 green, 3 amber low, 4 magenta jettison, 5 magenta with flow);
-- main tanks 1-4 amber (1); engines 1-4 in suction feed (1); the fuel to
-- remain on the primary EICAS (state 0 magenta, 1 white after the jettison,
-- 2 its flash's dark half; display in the display's units x 1000)
B747DR_fuel_syn_pump                    = deferred_dataref("laminar/B747/fuel/synoptic/pump", "array[16]")
B747DR_fuel_syn_main_amber              = deferred_dataref("laminar/B747/fuel/synoptic/main_amber", "array[4]")
B747DR_fuel_syn_suction                 = deferred_dataref("laminar/B747/fuel/synoptic/suction", "array[4]")
-- (2026-11-11) crossfeed valves 1-4: the flow through each between the
-- manifold and its engine's line (1)
B747DR_fuel_syn_xf_flow                 = deferred_dataref("laminar/B747/fuel/synoptic/xf_flow", "array[4]")
-- (2026-12-16) engines 1-4: the line from the main tank's pumps to the
-- engine (1: a main pump with pressure, or the engine drawn from its own
-- main alone; the panel's amber for suction feed from `suction`)
B747DR_fuel_syn_main_flow               = deferred_dataref("laminar/B747/fuel/synoptic/main_flow", "array[4]")
B747DR_fuel_ftr_state                   = deferred_dataref("laminar/B747/fuel/fuel_to_remain/state", "number")
B747DR_fuel_ftr_display                 = deferred_dataref("laminar/B747/fuel/fuel_to_remain/display", "number")

B747DR_stab_xfr_status                  = deferred_dataref("laminar/B747/fuel/stab_xfr_status", "number")
B747DR_res2_xfr_status                  = deferred_dataref("laminar/B747/fuel/res2_xfr_status", "number")
B747DR_res3_xfr_status                  = deferred_dataref("laminar/B747/fuel/res3_xfr_status", "number")
B747DR_ctr_scvg_L_status                = deferred_dataref("laminar/B747/fuel/ctr_scvg_L_status", "number")
B747DR_ctr_scvg_R_status                = deferred_dataref("laminar/B747/fuel/ctr_scvg_R_status", "number")

B747DR_fuel_temperature                 = deferred_dataref("laminar/B747/fuel/temperature", "number")

B747DR_jett_time                        = deferred_dataref("laminar/B747/fuel/jettison_time", "number")


B747DR_gen_fuel_XFmfld_status           = deferred_dataref("laminar/B747/fuel/gen_XFmfld_status", "number")

B747DR_gen_fuel_engine1_status          = deferred_dataref("laminar/B747/fuel/engine1_status", "number")
B747DR_gen_fuel_engine2_status          = deferred_dataref("laminar/B747/fuel/engine2_status", "number")
B747DR_gen_fuel_engine3_status          = deferred_dataref("laminar/B747/fuel/engine3_status", "number")
B747DR_gen_fuel_engine4_status          = deferred_dataref("laminar/B747/fuel/engine4_status", "number")

B747DR_gen_fuel_OJpump2_status          = deferred_dataref("laminar/B747/fuel/oj_pump2_status", "number")
B747DR_gen_fuel_OJpump3_status          = deferred_dataref("laminar/B747/fuel/oj_pump3_status", "number")

B747DR_gen_jett_valve_status            = deferred_dataref("laminar/B747/fuel/jett_vlv_status", "number")
B747DR_gen_jett_OJctrL_status           = deferred_dataref("laminar/B747/fuel/jett/OJctrL_status", "number")
B747DR_gen_jett_OJctrR_status           = deferred_dataref("laminar/B747/fuel/jett/OJctrR_status", "number")
B747DR_gen_jett_OJmain2_status          = deferred_dataref("laminar/B747/fuel/jett/OJmain2_status", "number")
B747DR_gen_jett_OJmain3_status          = deferred_dataref("laminar/B747/fuel/jett/OJmain3_status", "number")
B747DR_gen_jett_OJstab_status           = deferred_dataref("laminar/B747/fuel/jett/OJstab_status", "number")
B747DR_gen_jett_mfldL1_status           = deferred_dataref("laminar/B747/fuel/jett/mfldL1_status", "number")
B747DR_gen_jett_mfldL2_status           = deferred_dataref("laminar/B747/fuel/jett/mfldL2_status", "number")
B747DR_gen_jett_mfldL3_status           = deferred_dataref("laminar/B747/fuel/jett/mfldL3_status", "number")
B747DR_gen_jett_mfldR1_status           = deferred_dataref("laminar/B747/fuel/jett/mfldR1_status", "number")
B747DR_gen_jett_mfldR2_status           = deferred_dataref("laminar/B747/fuel/jett/mfldR2_status", "number")
B747DR_gen_jett_mfldR3_status           = deferred_dataref("laminar/B747/fuel/jett/mfldR3_status", "number")
B747DR_gen_jett_Xmfld_status            = deferred_dataref("laminar/B747/fuel/jett/mXmfld_status", "number")

B747DR_gen_xfeed_vlv1_status            = deferred_dataref("laminar/B747/fuel/gen/xfeed_vlv1_status", "number")
B747DR_gen_xfeed_vlv2_status            = deferred_dataref("laminar/B747/fuel/gen/xfeed_vlv2_status", "number")
B747DR_gen_xfeed_vlv3_status            = deferred_dataref("laminar/B747/fuel/gen/xfeed_vlv3_status", "number")
B747DR_gen_xfeed_vlv4_status            = deferred_dataref("laminar/B747/fuel/gen/xfeed_vlv4_status", "number")
B747DR_refuel							= deferred_dataref("laminar/B747/fuel/refuel", "number")
B747DR_fuel_preselect					= deferred_dataref("laminar/B747/fuel/preselect", "number")
B747DR_fuel_add							= deferred_dataref("laminar/B747/fuel/add_fuel", "number")

B747DR_init_fuel_CD                     = deferred_dataref("laminar/B747/fuel/init_CD", "number")


-- FUEL TO REMAIN
B747DR_fuel_to_remain_rheo      = deferred_dataref("laminar/B747/fuel/fuel_to_remain/rheostat", "number")

-- FUEL TANK WEIGHT DISPLAY QTY (8 TANKS)
B747DR_fuel_tank_display_qty			= deferred_dataref("laminar/B747/fuel/fuel_tank_display_qty", "array[8]")

-- FUEL TOTAL WEIGHT DISPLAY QTY
B747DR_fuel_total_display_qty			= deferred_dataref("laminar/B747/fuel/fuel_total_display_qty", "number")

-- FUEL FLOW PER SECOND
B747DR_fuel_flow_sec_display			= deferred_dataref("laminar/B747/fuel/fuel_flow_sec_display", "array[4]")

-- FUEL DISPLAY TOGGLE (EICAS)
B747DR_fuel_display_units_eicas			= deferred_dataref("laminar/B747/fuel/fuel_display_units_eicas", "number")

-- Temp location for fuel preselect for displaying in correct units
B747DR_fuel_preselect_temp				= deferred_dataref("laminar/B747/fuel/fuel_preselect_temp", "number")


--*************************************************************************************--
--** 				              CREATE CUSTOM COMMANDS              			     **--
--*************************************************************************************--

-- FUEL JETTISON SELECTOR
B747CMD_fuel_jettison_sel_up 	= deferred_command("laminar/B747/fuel/fuel_jett/el_dial_up", "Fuel Jettison Selector Dial Up", B747_fuel_jettison_sel_up_CMDhandler)
B747CMD_fuel_jettison_sel_dn 	= deferred_command("laminar/B747/fuel/fuel_jett/sel_dial_dn", "Fuel Jettison Selector Dial Down", B747_fuel_jettison_sel_dn_CMDhandler)



-- TQ FUEL CONTROL SWITCHES
B747CMD_fuel_control_switch1 	= deferred_command("laminar/B747/fuel/fuel_control_1/toggle_switch", "Fuel Control Switch 1", B747_fuel_control_switch1_CMDhandler)
B747CMD_fuel_control_switch2 	= deferred_command("laminar/B747/fuel/fuel_control_2/toggle_switch", "Fuel Control Switch 2", B747_fuel_control_switch2_CMDhandler)
B747CMD_fuel_control_switch3 	= deferred_command("laminar/B747/fuel/fuel_control_3/toggle_switch", "Fuel Control Switch 3", B747_fuel_control_switch3_CMDhandler)
B747CMD_fuel_control_switch4 	= deferred_command("laminar/B747/fuel/fuel_control_4/toggle_switch", "Fuel Control Switch 4", B747_fuel_control_switch4_CMDhandler)
B747DR_dsp_synoptic_display                     = find_dataref("laminar/B747/dsp/synoptic_display")
B747DR_fuelswitch_pseu_pri_air                  = find_dataref("laminar/B747/gear/air_ground/pri_air")

-- a FUEL CONTROL target written (by the command handlers or anyone else):
-- a switch moved to CUTOFF in flight brings up the secondary engine display
-- (FCOM p.843, p.872); it used to come up at every write (ENG-23)
local fuelswitch_last = {1, 1, 1, 1}
function B747_fuelswitch_DRhandler()
    for i = 0, 3 do
        local now = B747_fuel_control_toggle_sw_pos_target[i]
        if now < 0.5 and fuelswitch_last[i + 1] >= 0.5 and B747DR_fuelswitch_pseu_pri_air == 1 then
            B747DR_dsp_synoptic_display = 1
        end
        fuelswitch_last[i + 1] = now
    end
end
B747_fuel_control_toggle_sw_pos_target = deferred_dataref("laminar/B747/fuel/switch_target", "array[4]", B747_fuelswitch_DRhandler)--{}
B747DR_engine_fuel_valve_pos        = find_dataref("laminar/B747/engines/fuel_valve_pos")

-- AI
B747CMD_ai_fuel_quick_start		= deferred_command("laminar/B747/ai/fuel_quick_start", "number", B747_ai_fuek_quick_start_CMDhandler)
simDR_override_fuel_system          = find_dataref("sim/operation/override/override_fuel_system")
simDR_engine_has_fuel               = find_dataref("sim/flightmodel2/engines/has_fuel_flow_before_mixture")
B747DR_engine_used_fuel               = deferred_dataref("laminar/B747/fuel/totaliser","array[5]")
function aircraft_load()

    -- (2026-11-02) X-Plane's own fuel system until the fuel module (scripts/
    -- B747.25.xt.fuel) has settled after the flight's start: XTLua loads that
    -- module tens of seconds after the flight starts, and with the override
    -- set here no one gave the engines fuel meanwhile (an engines-running
    -- start flamed out)
    simDR_override_fuel_system = 0

end

function aircraft_unload()
    
    simDR_override_fuel_system = 0

end