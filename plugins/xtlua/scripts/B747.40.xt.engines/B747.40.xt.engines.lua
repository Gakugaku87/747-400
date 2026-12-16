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

--Marauder28
dofile("json/json.lua")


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




--*************************************************************************************--
--** 					            GLOBAL VARIABLES                				 **--
--*************************************************************************************--



--*************************************************************************************--
--** 					            LOCAL VARIABLES                 				 **--
--*************************************************************************************--
function deferred_command(name,desc,realFunc)
	return replace_command(name,realFunc)
end
--replace deferred_dataref
function deferred_dataref(name,nilType,callFunction)
  if callFunction~=nil then
    print("WARN:" .. name .. " is trying to wrap a function to a dataref -> use xlua")
    end
    return find_dataref(name)
end
local B747_hold_rev_on_engine		= {0, 0, 0, 0}
local B747_hold_rev_on_all			= 0
local B747_rev_held_all             = false    -- the all-engine reverse command asks, until cancelled (B747_reverse_asked)
-- an engine's reverse command let go: its reverse lever at reverse idle, the
-- reverser out, until the thrust levers come forward (B747_prop_mode)
local B747_rev_idle_engine          = {[0] = false, false, false, false}
local REV_IDLE                      = -0.01    -- X-Plane's throttle_jet_rev_ratio at reverse idle (as canx_revHold)
-- (2026-11-20) the reverse thrust levers can be raised only when the
-- forward thrust levers are closed (FCOM p.893 (7.20.23), p.859): the
-- airplane's levers (laminar/B747/engine/throttle: the A/T's servo or the
-- hand, B747.42.xt.EEC.lua), read every frame by B747_prop_mode (an XTLua
-- read now and then gives that dataref's previous read). Before, X-Plane's
-- throttle only (the hardware's or the keyboard's lever), so after an A/T
-- landing (the flare retard's IDLE closes the airplane's levers) with that
-- lever left forward, the reverse commands did nothing (s340, 2026-11-20:
-- X-Plane's throttle at 0.5, the airplane's levers at 0)
B747DR_eng_fwd_lever            = find_dataref("laminar/B747/engine/throttle")
local FWD_CLOSED                    = 0.05     -- as THRUST LEVER CLOSED (B747.45.xt.fltCtrls.lua)
local fwd_closed                    = {[0] = true, true, true, true}
local function fwd_levers_read()
    for e = 0, 3 do fwd_closed[e] = B747DR_eng_fwd_lever[e] < FWD_CLOSED end
end

--local B747_igniter_status = {0, 0, 0, 0}

-- each engine's oil and vibration spread is drawn by the indication model
-- (B747.40.engine_display_model.lua) when a flight starts
math.randomseed(os.time())

local B747_ref_thr_limit_mode = "NONE"
local B747_ref_thr_limit = {
    ["NONE"]    = 0.00,
    ["TO"]      = 1.40,
    ["TO1"]     = 1.00,
    ["TO2"]     = 1.00,
    ["D-TO"]    = 1.00,
    ["D-TO1"]   = 1.00,
    ["D-TO2"]   = 1.00,
    ["CLB"]     = 1.00,
    ["CLB1"]    = 1.00,
    ["CLB2"]    = 1.00,
    ["CRZ"]     = 1.00,
    ["CON"]     = 1.00,
    ["GA"]      = 1.00
}
toderate=deferred_dataref("laminar/B747/engine/derate/TO","number") 

throttlederate=find_dataref("sim/aircraft/engine/acf_throtmax_FWD")
simDR_version=find_dataref("sim/version/xplane_internal_version")
--Simulator Config Options
simConfigData = {}

--*************************************************************************************--
--** 				              FIND X-PLANE DATAREFS              		    	 **--
--*************************************************************************************--
B747DR_display_EGT					= deferred_dataref("laminar/B747/engines/display_EGT", "array[4]")
simDR_startup_running           = find_dataref("sim/operation/prefs/startup_running")
simDR_radarAlt1           	= find_dataref("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot")
simDR_all_wheels_on_ground      = find_dataref("sim/flightmodel/failures/onground_any")
simDR_reallyall_wheels_on_ground      = find_dataref("sim/flightmodel/failures/onground_all")
-- reversers: PSEU ground relays (TR 1/4 primary, TR 2/3 alternate, ATA29_32 p.299)
B747DR_engines_pseu_pri_gnd     = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
B747DR_engines_pseu_alt_gnd     = find_dataref("laminar/B747/gear/air_ground/alt_gnd")
simDR_thrust_rev_deploy_ratio   = find_dataref("sim/flightmodel2/engines/thrust_reverser_deploy_ratio")
simDR_autoReverse=find_dataref("sim/cockpit2/switches/auto_reverse_on")
B747DR_speedbrake_lever     	= find_dataref("laminar/B747/flt_ctrls/speedbrake_lever")
B747DR_reverser_lockout            = deferred_dataref("laminar/B747/engines/reverser_lockout", "number")
--simDR_autothrottle_on           = find_dataref("sim/cockpit2/autopilot/autothrottle_on")

simDR_prop_mode                 = find_dataref("sim/cockpit2/engine/actuators/prop_mode")

simDR_engine_throttle_jet       = find_dataref("sim/cockpit2/engine/actuators/throttle_jet_rev_ratio")
simDR_engine_throttle_jet_all   = find_dataref("sim/cockpit2/engine/actuators/throttle_jet_rev_ratio_all")
--simCMD_autopilot_autothrottle_on		= find_command("sim/autopilot/autothrottle_on")
--simCMD_autopilot_autothrottle_off		= find_command("sim/autopilot/autothrottle_off")
simCMD_autopilot_glideslope_mode		= find_command("sim/autopilot/glide_slope")
B747DR_ap_approach_mode     	= deferred_dataref("laminar/B747/autopilot/approach_mode", "number")

simCMD_autopilot_appr_mode					= find_command("sim/autopilot/approach")
simDR_autopilot_TOGA_vert_status    	= find_dataref("sim/cockpit2/autopilot/TOGA_status")
simDR_autopilot_TOGA_lat_status     	= find_dataref("sim/cockpit2/autopilot/TOGA_lateral_status")
B747DR_autopilot_TOGA_status     	= deferred_dataref("laminar/B747/autopilot/TOGA_status","number")
-- the TO/GA switches' pushes, for the AFDS (6-3 step 1e: G/A's conditions
-- and the old autoland's go-around are the autopilot module's)
B747DR_ap_toga_pushes = deferred_dataref("laminar/B747/autopilot/toga_pushes", "number")
-- (N19-FAIL-01) the failure window's TO/GA SWITCHES (BOTH) (init
-- B747.70.autopilot): no go-around discrete from either switch (ATA22
-- p.220: the two on thrust levers 2 and 3 give the FCCs it), so no push
-- counted for the AFDS, the A/T and the FMC's thrust limit, nor the EGT's
-- amber inhibit (FCOM p.872: after the switch is pushed). MMEL p.62: the
-- F/D's go-around and windshear guidance lost, the thrust levers by hand.
-- One switch alone is not offered: X-Plane's TO/GA command is either switch
B747DR_ap_fail_toga = find_dataref("laminar/B747/autopilot/fail/toga_switches")
-- (2026-12-04, X-Plane s485) read every frame (after_physics), not in the
-- command: xtlua_keysystems owns the dataref, and XTLua's read of another
-- plugin's dataref returns the value fetched at its previous read, so the
-- command's own read let the first push through and stopped the second
local toga_switches_failed = false
simCMD_autopilot_TOGA_mode         = find_command("sim/autopilot/take_off_go_around")
simDRTime					= find_dataref("sim/time/total_running_time_sec")
B747DR_ap_lastCommand              		= deferred_dataref("laminar/B747/autopilot/lastCommand", "number")
simDR_hydraulic_sys_press_01    = find_dataref("sim/operation/failures/hydraulic_pressure_ratio")
simDR_hydraulic_sys_press_02    = find_dataref("sim/operation/failures/hydraulic_pressure_ratio2")

simDR_engine_nacelle_heat_on    = find_dataref("sim/cockpit2/ice/ice_inlet_heat_on_per_engine")
simDR_engine_starter_status     = find_dataref("sim/cockpit2/engine/actuators/ignition_key")				-- CHANGE TO STARTER IS RUNNING  ??
simDR_engine_auto_ignite_on     = find_dataref("sim/cockpit2/engine/actuators/auto_ignite_on")
simDR_engine_igniter_on         = find_dataref("sim/cockpit2/engine/actuators/igniter_on")
B747DR_display_N1				= find_dataref("laminar/B747/engines/display_N1")
B747DR_display_N2				= find_dataref("laminar/B747/engines/display_N2")
-- (2026-11-25) the RB211's core's speed (its shown N2 is the IP's)
B747DR_eng_display_N3			= find_dataref("laminar/B747/engines/display_N3")

simDR_engine_EGT_degC           = find_dataref("sim/cockpit2/engine/indicators/EGT_deg_C")
simDR_engine_fuel_mix_ratio     = find_dataref("sim/cockpit2/engine/actuators/mixture_ratio")
simDR_engine_oil_pressure       = find_dataref("sim/cockpit2/engine/indicators/oil_pressure_psi")
simDR_engine_oil_temp           = find_dataref("sim/cockpit2/engine/indicators/oil_temperature_deg_C")
simDR_engine_oil_qty_ratio      = find_dataref("sim/cockpit2/engine/indicators/oil_quantity_ratio")

simDR_engine_fire		= find_dataref("sim/flightmodel2/engines/is_on_fire")
simDR_flap_deploy_ratio         = find_dataref("laminar/B747/cablecontrols/flap_ratio")
--simDR_allThrottle           	= find_dataref("sim/cockpit2/engine/actuators/throttle_ratio_all")
simDR_engine_running            = find_dataref("sim/flightmodel/engine/ENGN_running")
simDR_apu_running            	= find_dataref("sim/cockpit/engine/APU_running")

simDR_thrust_rev_fail_01        = find_dataref("sim/operation/failures/rel_revers0")
simDR_thrust_rev_fail_02        = find_dataref("sim/operation/failures/rel_revers1")
simDR_thrust_rev_fail_03        = find_dataref("sim/operation/failures/rel_revers2")
simDR_thrust_rev_fail_04        = find_dataref("sim/operation/failures/rel_revers3")
simDR_thrust_spoolTime	        = find_dataref("sim/aircraft/engine/acf_spooltime_turbine")
simDR_autopilot_TOGA_vert_status = find_dataref("sim/cockpit2/autopilot/TOGA_status")

    simDR_ind_airspeed_kts_pilot        	= find_dataref("laminar/B747/gauges/indicators/airspeed_kts_pilot")



--*************************************************************************************--
--** 				              FIND CUSTOM DATAREFS             			    	 **--
--*************************************************************************************--
B747DR_acfType               = find_dataref("laminar/B747/acfType")
B747DR_button_switch_position               = find_dataref("laminar/B747/button_switch/position")
B747DR_toggle_switch_position               = find_dataref("laminar/B747/toggle_switch/position")

B747DR_fuel_control_toggle_switch_pos       = find_dataref("laminar/B747/fuel/fuel_control/toggle_sw_pos")

B747DR_bleedAir_engine1_start_valve_pos     = find_dataref("laminar/B747/air/engine1/bleed_start_valve_pos")
B747DR_bleedAir_engine2_start_valve_pos     = find_dataref("laminar/B747/air/engine2/bleed_start_valve_pos")
B747DR_bleedAir_engine3_start_valve_pos     = find_dataref("laminar/B747/air/engine3/bleed_start_valve_pos")
B747DR_bleedAir_engine4_start_valve_pos     = find_dataref("laminar/B747/air/engine4/bleed_start_valve_pos")

B747DR_engine01_fire_ext_switch_pos_disch   = find_dataref("laminar/B747/fire/engine01/ext_switch/pos_disch")
B747DR_engine02_fire_ext_switch_pos_disch   = find_dataref("laminar/B747/fire/engine02/ext_switch/pos_disch")
B747DR_engine03_fire_ext_switch_pos_disch   = find_dataref("laminar/B747/fire/engine03/ext_switch/pos_disch")
B747DR_engine04_fire_ext_switch_pos_disch   = find_dataref("laminar/B747/fire/engine04/ext_switch/pos_disch")


B747DR_CAS_warning_status           = find_dataref("laminar/B747/CAS/warning_status")
B747DR_CAS_caution_status                   = find_dataref("laminar/B747/CAS/caution_status")
B747DR_CAS_advisory_status                  = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_CAS_memo_status                      = find_dataref("laminar/B747/CAS/memo_status")
B747DR_ap_autoland            	= find_dataref("laminar/B747/autopilot/autoland")

B747DR_engineType					= deferred_dataref("laminar/B747/engines/type", "number")

B747DR_ap_FMA_autothrottle_mode     = deferred_dataref("laminar/B747/autopilot/FMA/autothrottle_mode", "number")

--*************************************************************************************--
--** 				               FIND X-PLANE COMMANDS                   	    	 **--
--*************************************************************************************--

simCMD_igniter_on_1         = find_command("sim/igniters/igniter_contin_on_1")
simCMD_igniter_on_2         = find_command("sim/igniters/igniter_contin_on_2")
simCMD_igniter_on_3         = find_command("sim/igniters/igniter_contin_on_3")
simCMD_igniter_on_4         = find_command("sim/igniters/igniter_contin_on_4")

simCMD_igniter_off_1        = find_command("sim/igniters/igniter_contin_off_1")
simCMD_igniter_off_2        = find_command("sim/igniters/igniter_contin_off_2")
simCMD_igniter_off_3        = find_command("sim/igniters/igniter_contin_off_3")
simCMD_igniter_off_4        = find_command("sim/igniters/igniter_contin_off_4")

simCMD_starter_on_1         = find_command("sim/starters/engage_starter_1")
simCMD_starter_on_2         = find_command("sim/starters/engage_starter_2")
simCMD_starter_on_3         = find_command("sim/starters/engage_starter_3")
simCMD_starter_on_4         = find_command("sim/starters/engage_starter_4")

simCMD_starter_off_1        = find_command("sim/starters/shut_down_1")
simCMD_starter_off_2        = find_command("sim/starters/shut_down_2")
simCMD_starter_off_3        = find_command("sim/starters/shut_down_3")
simCMD_starter_off_4        = find_command("sim/starters/shut_down_4")






--*************************************************************************************--
--** 				               FIND CUSTOM COMMANDS              			     **--
--*************************************************************************************--

B747CMD_engine_start_switch1        = find_command("laminar/B747/toggle_switch/engine_start1")
B747CMD_engine_start_switch2        = find_command("laminar/B747/toggle_switch/engine_start2")
B747CMD_engine_start_switch3        = find_command("laminar/B747/toggle_switch/engine_start3")
B747CMD_engine_start_switch4        = find_command("laminar/B747/toggle_switch/engine_start4")

B747CMD_engine_start_switch1_off    = find_command("laminar/B747/toggle_switch/engine_start1_off")
B747CMD_engine_start_switch2_off    = find_command("laminar/B747/toggle_switch/engine_start2_off")
B747CMD_engine_start_switch3_off    = find_command("laminar/B747/toggle_switch/engine_start3_off")
B747CMD_engine_start_switch4_off    = find_command("laminar/B747/toggle_switch/engine_start4_off")

simCMD_ThrottleUp=find_command("sim/engines/throttle_up")



--*************************************************************************************--
--** 				       READ-WRITE CUSTOM DATAREF HANDLERS     	        	     **--
--*************************************************************************************--




--*************************************************************************************--
--** 				              CUSTOM COMMAND HANDLERS            			     **--
--*************************************************************************************--
local callEngineReverse={}
callEngineReverse[0]=-1
callEngineReverse[1]=-1
callEngineReverse[2]=-1
callEngineReverse[3]=-1

function B747_thrust_rev_toggle_1_CMDhandler(phase, duration)
	if phase == 0 then
			
		if callEngineReverse[0]<=0 then 
            callEngineReverse[0]=1
        else
            callEngineReverse[0]=-1
            run_after_time(canx_revHold, 0.5)
        end					
	end	
end	

function B747_thrust_rev_toggle_2_CMDhandler(phase, duration)
	if phase == 0 then
			
		if callEngineReverse[1]<=0 then 
            callEngineReverse[1]=1
        else
            callEngineReverse[1]=-1
            run_after_time(canx_revHold, 0.5)
        end						
	end		
end	

function B747_thrust_rev_toggle_3_CMDhandler(phase, duration)
	if phase == 0 then
			
		if callEngineReverse[2]<=0 then 
            callEngineReverse[2]=1
        else
            callEngineReverse[2]=-1
            run_after_time(canx_revHold, 0.5)
        end						
	end		
end

function B747_thrust_rev_toggle_4_CMDhandler(phase, duration)
	if phase == 0 then
			
		if callEngineReverse[3]<=0 then 
            callEngineReverse[3]=1
        else
            callEngineReverse[3]=-1
            run_after_time(canx_revHold, 0.5)
        end					
	end	
end

function B747_thrust_rev_toggle_all_CMDhandler(phase, duration)
	if phase == 0 then
		
		-- AIRCRAFT MUST BE ON THE GROUND
		-- PREVENTS USER TOGGLING "REVERSE" MODE WHEN ENGINE 4 THROTTLE LEVER IS NOT AT IDLE
		print("toggle reverse")
        local canc=false
        for i = 0, 3 do
            if callEngineReverse[i]<=0 then 
                callEngineReverse[i]=1
            else
                callEngineReverse[i]=-1
                canc=true
            end
        end
        if canc then run_after_time(canx_revHold, 0.5) end
	end
end	






function B747_thrust_rev_hold_max_1_CMDhandler(phase, duration)
    callEngineReverse[0]=-1

    if phase < 2 then
	    
		-- AIRCRAFT MUST BE ON THE GROUND
		-- PREVENTS "REVERSE" MODE WHEN ENGINE 1 THROTTLE LEVER IS NOT AT IDLE

		if B747DR_reverser_lockout == 0 and (simDR_engine_throttle_jet[0] < 0.05 or fwd_closed[0]) then											-- AIRCRAFT IS ON THE GRUOND

				if B747_reverser_can_deploy(0) then simDR_prop_mode[0] = 3 end  -- power and ground (B747.40.xt.reverser.lua)
				if B747_reverser_can_deploy(0) then simDR_engine_throttle_jet[0] = B747_animate_value(simDR_engine_throttle_jet[0],B747_reverser_full(0),-1,1,1) end
				B747_hold_rev_on_engine[0] = 1
		else 
            simDR_engine_throttle_jet[0]=B747_animate_value(simDR_engine_throttle_jet[0],0,0,1,1)	
		end	
		
	end		
	
	if phase == 2 then
		
		if B747_hold_rev_on_engine[0] == 1 then
			--simDR_prop_mode[0] = 1														
			simDR_engine_throttle_jet[0] = REV_IDLE
			B747_hold_rev_on_engine[0] = 0
			B747_rev_idle_engine[0] = true
		end
					
    end
    
end

function B747_thrust_rev_hold_max_2_CMDhandler(phase, duration)

    callEngineReverse[1]=-1
    if phase < 2 then
	    
		-- AIRCRAFT MUST BE ON THE GROUND
		-- PREVENTS "REVERSE" MODE WHEN ENGINE 2 THROTTLE LEVER IS NOT AT IDLE

		if B747DR_reverser_lockout == 0 and (simDR_engine_throttle_jet[1] < 0.05 or fwd_closed[1]) then											-- AIRCRAFT IS ON THE GRUOND
				if B747_reverser_can_deploy(1) then simDR_prop_mode[1] = 3 end
				if B747_reverser_can_deploy(1) then simDR_engine_throttle_jet[1] = B747_animate_value(simDR_engine_throttle_jet[1],B747_reverser_full(1),-1,1,1) end
				B747_hold_rev_on_engine[1] = 1
		else 
            simDR_engine_throttle_jet[1]=B747_animate_value(simDR_engine_throttle_jet[1],0,0,1,1)	
		end	
		
	end		
	
	if phase == 2 then
		
		if B747_hold_rev_on_engine[1] == 1 then
			--simDR_prop_mode[1] = 1														
			simDR_engine_throttle_jet[1] = REV_IDLE
			B747_hold_rev_on_engine[1] = 0
			B747_rev_idle_engine[1] = true
		end
					
    end
    
end

function B747_thrust_rev_hold_max_3_CMDhandler(phase, duration)
    callEngineReverse[2]=-1
    if phase < 2 then
	    
		-- AIRCRAFT MUST BE ON THE GROUND
		-- PREVENTS "REVERSE" MODE WHEN ENGINE 3 THROTTLE LEVER IS NOT AT IDLE

		if B747DR_reverser_lockout == 0 and (simDR_engine_throttle_jet[2] < 0.05 or fwd_closed[2]) then											-- AIRCRAFT IS ON THE GRUOND
				if B747_reverser_can_deploy(2) then simDR_prop_mode[2] = 3 end
				if B747_reverser_can_deploy(2) then simDR_engine_throttle_jet[2] = B747_animate_value(simDR_engine_throttle_jet[2],B747_reverser_full(2),-1,1,1) end
				B747_hold_rev_on_engine[2] = 1
		else 
            simDR_engine_throttle_jet[2]=B747_animate_value(simDR_engine_throttle_jet[2],0,0,1,1)		
		end	
		
	end		
	
	if phase == 2 then
		
		if B747_hold_rev_on_engine[2] == 1 then
			--simDR_prop_mode[2] = 1														
			simDR_engine_throttle_jet[2] = REV_IDLE
			B747_hold_rev_on_engine[2] = 0
			B747_rev_idle_engine[2] = true
		end
					
    end
    
end

function B747_thrust_rev_hold_max_4_CMDhandler(phase, duration)

    callEngineReverse[3]=-1

    if phase < 2 then
	    
		-- AIRCRAFT MUST BE ON THE GROUND
		-- PREVENTS "REVERSE" MODE WHEN ENGINE 4 THROTTLE LEVER IS NOT AT IDLE

		if B747DR_reverser_lockout == 0 and (simDR_engine_throttle_jet[3] < 0.05 or fwd_closed[3]) then											-- AIRCRAFT IS ON THE GRUOND
				if B747_reverser_can_deploy(3) then simDR_prop_mode[3] = 3 end
				if B747_reverser_can_deploy(3) then simDR_engine_throttle_jet[3] = B747_animate_value(simDR_engine_throttle_jet[3],B747_reverser_full(3),-1,1,1) end
				B747_hold_rev_on_engine[3] = 1
		else 
            simDR_engine_throttle_jet[3]=B747_animate_value(simDR_engine_throttle_jet[3],0,0,1,1)		
		end	
		
	end		
	
	if phase == 2 then
		
		if B747_hold_rev_on_engine[3] == 1 then
			--simDR_prop_mode[3] = 1														
			simDR_engine_throttle_jet[3] = REV_IDLE
			B747_hold_rev_on_engine[3] = 0
			B747_rev_idle_engine[3] = true
		end
					
    end
    
end
function canx_rev()
     simDR_engine_throttle_jet_all = 0.0
     for e = 0, 3 do B747_rev_idle_engine[e] = false end

     B747_hold_rev_on_all = 0
     B747_rev_held_all = false

 end
function canx_revHold()
   -- simDR_engine_throttle_jet_all = 0.0
    simDR_engine_throttle_jet_all = -0.01
    B747_hold_rev_on_all = 0
    B747_rev_held_all = false
    if is_timer_scheduled(canx_rev) then
        stop_timer(canx_rev)
    end
    run_after_time(canx_rev, 3.0)
end

-- engine 0-3: the levers or commands ask for reverse (the toggle's latch, a
-- held reverse command), for ENG n REVERSER in the reverser model
-- (B747.40.xt.reverser.lua) even while it keeps an unpowered reverser in
function B747_reverse_asked(i)
    return callEngineReverse[i] == 1 or B747_hold_rev_on_engine[i] == 1 or B747_rev_held_all or B747_rev_idle_engine[i]
end

function B747_thrust_rev_hold_max_all_CMDhandler(phase, duration)
    -- asked until the reverse is cancelled (canx_rev*, or the levers forward
    -- in B747_prop_mode), as the reversers stay out after the command ends
    if phase < 2 then B747_rev_held_all = true end
	callEngineReverse[0]=-1
    callEngineReverse[1]=-1
    callEngineReverse[2]=-1
    callEngineReverse[3]=-1
    -- (the A/T off without AUTOTHROT DISC on the reversers: the A/T model's,
    -- the FMC's step 9f1; before, its fail here: the message every reverse.
    -- 2026-11-05 review 3: the old writes of VNAV's state, its descent and
    -- the flight phase here went to names never bound in this module, so
    -- did nothing: removed; the AFDS and A/T models own them)
    if phase < 2 then
	    
		-- AIRCRAFT MUST BE ON THE GROUND
		-- each engine whose forward thrust lever is closed (the airplane's,
		-- or X-Plane's at idle as before) or already in reverse (FCOM
		-- p.893); before, all of X-Plane's throttles at idle

		if B747DR_reverser_lockout == 0 then											-- AIRCRAFT IS ON THE GRUOND
				for e = 0, 3 do  -- not the engines whose reverser cannot deploy (was throttle_jet_rev_ratio_all = -1)
					local closed = fwd_closed[e] or simDR_engine_throttle_jet[e] <= 0.0
					if closed and B747_reverser_can_deploy(e) then  -- power and ground (B747.40.xt.reverser.lua)
						simDR_prop_mode[e] = 3
						simDR_engine_throttle_jet[e] = B747_reverser_full(e)   -- full reverse, or reverse idle with the interlock failed (N19-FAIL-01)
					end
				end
				B747_hold_rev_on_all = 1
		--else
		--  simDR_engine_throttle_jet_all=B747_animate_value(simDR_engine_throttle_jet_all,0,0,1,1)
		end
        if is_timer_scheduled(canx_revHold) then
            stop_timer(canx_revHold)
        end
        
		
	end		
	
	-- let go: the reverse levers back to reverse idle (2026-10-25 the user;
	-- upstream left full reverse on until 65 kt), the reversers out until the
	-- thrust levers come forward (B747_prop_mode); as above, not on an engine
	-- whose reverser cannot deploy (X-Plane would start moving it)
	if phase == 2 and B747_rev_held_all then
		for e = 0, 3 do
			if B747_reverser_can_deploy(e) then simDR_engine_throttle_jet[e] = REV_IDLE end
		end
		B747_hold_rev_on_all = 0
		if is_timer_scheduled(canx_revHold) then stop_timer(canx_revHold) end
		if is_timer_scheduled(canx_rev) then stop_timer(canx_rev) end
	end
    
end












function B747_engine_TOGA_power_CMDhandler(phase, duration)
    -- (2026-12-16) the reversers left alone: the switches go to the A/T, the
    -- FMC's position and the AFDS only (FCOM p.656 (4.10.18)). Before, every
    -- pass (held, the switches failed too) cleared the reverse toggle's
    -- request and wrote X-Plane's prop mode forward for a frame: the
    -- reversers stayed out (B747_prop_mode keeps a deployed one in reverse)
    -- and the next toggle asked for reverse again instead of stowing
	-- (N19-FAIL-01) both switches failed: nothing goes out
	if phase == 0 and not toga_switches_failed then
        B747_engine_display_toga()  -- the EGT amber inhibit (FCOM p.872)
        -- the AFDS takes the push from the count (6-3 step 1e)
        -- (the A/T's TO and G/A too: the A/T model's, the FMC's step 9f1;
        -- before, the A/T active and its fail reset here, TOGA_mode 0.9)
        B747DR_ap_toga_pushes = B747DR_ap_toga_pushes + 1
	end
end





function B747_ai_engines_quick_start_CMDhandler(phase, duration)
    if phase == 0 then
	  	B747_set_engines_all_modes()
	  	B747_set_engines_CD()
	  	B747_set_engines_ER()
	  	B747_set_engines_all_modes2()
	end    	
end	





--*************************************************************************************--
--** 				        CREATE READ-ONLY CUSTOM DATAREFS               	         **--
--*************************************************************************************--

B747DR_thrust_mnp_show				= deferred_dataref("laminar/B747/engine/thrust_mnp_show", "array[4]")
B747DR_thrust_mnp_show_all			= deferred_dataref("laminar/B747/engine/thrust_mnp_show_all", "number")

B747DR_reverse_mnp_show				= deferred_dataref("laminar/B747/engine/rev_mnp_show", "array[4)")
B747DR_reverse_mnp_show_all			= deferred_dataref("laminar/B747/engine/rev_mnp_show_all", "number")

B747DR_engine_fuel_valve_pos        = deferred_dataref("laminar/B747/engines/fuel_valve_pos", "array[4)")
B747DR_EICAS2_fuel_on_ind_status    = deferred_dataref("laminar/B747/engines/fuel_on_indicator_status", "array[4)")
B747DR_EICAS2_oil_press_status      = deferred_dataref("laminar/B747/engines/EICAS2_oil_press_status", "array[4)")
B747DR_EICAS2_engine_vibration      = deferred_dataref("laminar/B747/engines/vibration", "array[4)")
B747DR_EICAS2_engine_disturbance    = deferred_dataref("laminar/B747/engines/disturbance", "number")
B747DR_EICAS2_wingFlex			    =find_dataref("sim/flightmodel2/wing/wing_tip_deflection_deg")
B747DR_engine_vibration_position    = deferred_dataref("laminar/B747/engine/vibration_position", "array[4)")
B747DR_engine_oil_press_psi         = deferred_dataref("laminar/B747/engines/oil_press_psi", "array[4)")
B747DR_engine_oil_temp_degC         = deferred_dataref("laminar/B747/engines/oil_temp_degC", "array[4)")
B747DR_engine_oil_qty_liters        = deferred_dataref("laminar/B747/engines/oil_qty_liters", "array[4)")
B747DR_EPR_max_limit                = deferred_dataref("laminar/B747/engines/EPR/max_limit", "array[4)")
B747DR_EGT_amber_inhibit            = deferred_dataref("laminar/B747/engines/EGT/amber_inhibit", "array[4)")
B747DR_EGT_amber_on                 = deferred_dataref("laminar/B747/engines/EGT/amber_on", "array[4)")
B747DR_EGT_white_on                 = deferred_dataref("laminar/B747/engines/EGT/white_on", "array[4)")

B747DR_init_engines_CD              = deferred_dataref("laminar/B747/engines/init_CD", "number")

B747DR_engine_TOGA_mode             = deferred_dataref("laminar/B747/engines/TOGA_mode", "number")

B747DR_ref_thr_limit_mode           = deferred_dataref("laminar/B747/engines/ref_thr_limit_mode", "string")

B747DR_autothrottle_fail            = deferred_dataref("laminar/B747/engines/autothrottle_fail", "number")


--*************************************************************************************--
--** 				       CREATE READ-WRITE CUSTOM DATAREFS                         **--
--*************************************************************************************--
-- Holds all SimConfig options

B747DR_simconfig_data					= deferred_dataref("laminar/B747/simconfig", "string")
B747DR_newsimconfig_data				= deferred_dataref("laminar/B747/newsimconfig", "number")



--*************************************************************************************--
--** 				              CREATE CUSTOM COMMANDS              			     **--
--*************************************************************************************--



--*************************************************************************************--
--** 				             REPLACE X-PLANE COMMANDS                  	    	 **--
--*************************************************************************************--

B747CMD_thrust_rev_toggle_1      	= replace_command("sim/engines/thrust_reverse_toggle_1", B747_thrust_rev_toggle_1_CMDhandler)
B747CMD_thrust_rev_toggle_2      	= replace_command("sim/engines/thrust_reverse_toggle_2", B747_thrust_rev_toggle_2_CMDhandler)
B747CMD_thrust_rev_toggle_3      	= replace_command("sim/engines/thrust_reverse_toggle_3", B747_thrust_rev_toggle_3_CMDhandler)
B747CMD_thrust_rev_toggle_4     	= replace_command("sim/engines/thrust_reverse_toggle_4", B747_thrust_rev_toggle_4_CMDhandler)

B747CMD_thrust_rev_toggle_all		= replace_command("sim/engines/thrust_reverse_toggle", B747_thrust_rev_toggle_all_CMDhandler)



B747CMD_thrust_rev_hold_1_max    	= replace_command("sim/engines/thrust_reverse_hold_1", B747_thrust_rev_hold_max_1_CMDhandler)
B747CMD_thrust_rev_hold_2_max    	= replace_command("sim/engines/thrust_reverse_hold_2", B747_thrust_rev_hold_max_2_CMDhandler)
B747CMD_thrust_rev_hold_3_max    	= replace_command("sim/engines/thrust_reverse_hold_3", B747_thrust_rev_hold_max_3_CMDhandler)
B747CMD_thrust_rev_hold_4_max    	= replace_command("sim/engines/thrust_reverse_hold_4", B747_thrust_rev_hold_max_4_CMDhandler)

B747CMD_thrust_rev_hold_max_all     = replace_command("sim/engines/thrust_reverse_hold", B747_thrust_rev_hold_max_all_CMDhandler)



B747CMD_TOGA_power					= replace_command("sim/engines/TOGA_power", B747_engine_TOGA_power_CMDhandler)		
B747CMD_TOGA_power2					= replace_command("sim/autopilot/take_off_go_around", B747_engine_TOGA_power_CMDhandler)	

-- AI
B747CMD_ai_engines_quick_start		= deferred_command("laminar/B747/ai/engines_quick_start", "number", B747_ai_engines_quick_start_CMDhandler)



--*************************************************************************************--
--** 				              WRAP X-PLANE COMMANDS                  	    	 **--
--*************************************************************************************--




--*************************************************************************************--
--** 					            OBJECT CONSTRUCTORS         		    		 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				                   CREATE OBJECTS               				 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				                  SYSTEM FUNCTIONS           	    			 **--
--*************************************************************************************--

----- TERNARY CONDITIONAL ---------------------------------------------------------------
function B747_ternary(condition, ifTrue, ifFalse)
    if condition then return ifTrue else return ifFalse end
end





----- RESCALE FLOAT AND CLAMP TO OUTER LIMITS -------------------------------------------
function B747_rescale(in1, out1, in2, out2, x)

    if x < in1 then return out1 end
    if x > in2 then return out2 end
    return out1 + (out2 - out1) * (x - in1) / (in2 - in1)

end










function B747_set_animation_position(current_value, target, min, max, speed)

    local fps_factor = math.min(1.0, speed * SIM_PERIOD)

    if target >= (max - 0.001) and current_value >= (max - 0.01) then
        return max
    elseif target <= (min + 0.001) and current_value <= (min + 0.01) then
       return min
    else
        return current_value + ((target - current_value) * fps_factor)
    end

end
----- PROP MODE -------------------------------------------------------------------------
local LastSpeedBrake=0
local clearingReverse=false
local lastThrottleAll=0
function B747_prop_mode()
    fwd_levers_read()
    if simDR_radarAlt1 > 25.1 then
        callEngineReverse[0]=0
        callEngineReverse[1]=0
        callEngineReverse[2]=0
        callEngineReverse[3]=0
    end
    -- Mode 0 is feathered, 1 is normal, 2 is in beta, and reverse (prop or jet) is mode 3
    local refreshGroundstate=simDR_all_wheels_on_ground
    -- locked out until the PSEU says ground: both main gear sides down, not the
    -- nose gear too (GEAR-01; ATA29_32 p.299, p.322)
    if B747DR_engines_pseu_pri_gnd == 0 and B747DR_engines_pseu_alt_gnd == 0 then
        B747DR_reverser_lockout = 1
    else 
        B747DR_reverser_lockout = 0
    end
    -- any engine in reverse (ENG-32: this used an undefined i, so the term was never true)
    local anyReverse = simDR_prop_mode[0] == 3 or simDR_prop_mode[1] == 3 or simDR_prop_mode[2] == 3 or simDR_prop_mode[3] == 3
    if anyReverse and simDR_engine_throttle_jet_all<0 or
        (simDR_thrust_rev_deploy_ratio[0]<0.01 and simDR_thrust_rev_deploy_ratio[1]<0.01 and simDR_thrust_rev_deploy_ratio[2]<0.01 and simDR_thrust_rev_deploy_ratio[3]<0.01)
        then
        clearingReverse=false
    elseif simDR_engine_throttle_jet_all>-0.0001 and simDR_engine_throttle_jet_all>lastThrottleAll then
        clearingReverse=true
        B747_rev_held_all = false
    end
    lastThrottleAll=simDR_engine_throttle_jet_all
    for i = 0, 3 do
       --print("in clear prop mode "..i.." with "..callEngineReverse[i])
       if clearingReverse then
        simDR_prop_mode[i] = 1
        callEngineReverse[i]=0
        B747_rev_idle_engine[i] = false
      -- elseif callEngineReverse[i]==0 then 
        --    simDR_prop_mode[i] = 1
         --   print("do clear prop mode "..i.." with "..B747DR_display_N1[i])
        --elseif B747DR_speedbrake_lever<LastSpeedBrake and callEngineReverse[i]==1 and B747DR_reverser_lockout == 0 then
        --    simDR_prop_mode[i] = 1
        --    callEngineReverse[i]=-1
          --  print("alt do clear prop mode "..i.." with "..B747DR_display_N1[i])
          -- 
        elseif (callEngineReverse[i]==1 and B747DR_reverser_lockout == 0 and (simDR_engine_throttle_jet_all<=0 or fwd_closed[i])) or simDR_thrust_rev_deploy_ratio[i]>0.01 and not(clearingReverse) then
            simDR_prop_mode[i] = 3
            -- (the A/T: the A/T model's, the FMC's step 9f1; the old
            -- unbound writes of VNAV's state and the flight phase removed:
            -- 2026-11-05 review 3)
        end
    end 
    -- AIRCRAFT IS "ON THE GROUND" 
	LastSpeedBrake=B747DR_speedbrake_lever
end	

			

	
function B747_set_tq_levers_mnp_show()
	
	
	-- THRUST LEVER MANIPULATOR HIDE/SHOW
	B747DR_thrust_mnp_show[0]	= 1-- B747_ternary(simDR_engine_throttle_jet[0] < 0.0 or (B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1), 0, 1)
	B747DR_thrust_mnp_show[1]	= 1-- B747_ternary(simDR_engine_throttle_jet[1] < 0.0 or (B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1), 0, 1)
	B747DR_thrust_mnp_show[2]	= 1-- B747_ternary(simDR_engine_throttle_jet[2] < 0.0 or (B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1), 0, 1)
	B747DR_thrust_mnp_show[3]	= 1-- B747_ternary(simDR_engine_throttle_jet[3] < 0.0 or (B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1), 0, 1)
	
	B747DR_thrust_mnp_show_all	= 1 -- B747_ternary(simDR_engine_throttle_jet_all < 0.0 or (B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1), 0, 1) -- B747_ternary(B747DR_ap_autothrottle_armed == 1 and B747DR_ap_FMA_autothrottle_mode > 1, 0, 1)
	
	
	
	-- REVERSE LEVER MANIPULATOR HIDE/SHOW
	B747DR_reverse_mnp_show[0] 	= B747_ternary(simDR_engine_throttle_jet[0] > 0.0 or B747DR_reverser_lockout==1, 0, 1)
	B747DR_reverse_mnp_show[1] 	= B747_ternary(simDR_engine_throttle_jet[1] > 0.0 or B747DR_reverser_lockout==1, 0, 1)
	B747DR_reverse_mnp_show[2] 	= B747_ternary(simDR_engine_throttle_jet[2] > 0.0 or B747DR_reverser_lockout==1, 0, 1)
	B747DR_reverse_mnp_show[3] 	= B747_ternary(simDR_engine_throttle_jet[3] > 0.0 or B747DR_reverser_lockout==1, 0, 1)
	
	B747DR_reverse_mnp_show_all	= B747_ternary(simDR_engine_throttle_jet_all > 0.0 or B747DR_reverser_lockout==1, 0, 1)

		    	 	 
end














----- X-PLANE SPOOL TIME ----------------------------------------------------------------
-- X-Plane has one spool time for all engines. 26 s while an engine is
-- starting on the ground (its start valve open, or the start model between
-- the fuel and idle): a start then takes about a minute to idle from any
-- state; 5 s otherwise, which the EEC's thrust control is tuned for (both
-- the previous code's values). The previous code chose by the engines
-- running (5 s with all four, 26 s with none, unchanged in between), so a
-- start ran three times faster with other engines running (ENG-35).
local SPOOL_START_S, SPOOL_S = 26, 5
function B747_engine_spool_time()
    local spool = SPOOL_S
    if B747DR_engines_pseu_pri_gnd == 1 then
        for i = 0, 3 do
            local phase = B747_engine_start_phase(i)
            if B747DR_engine_start_valve_cmd[i] == 1 or (phase ~= "off" and phase ~= "aborted") then
                spool = SPOOL_START_S
            end
        end
    end
    if simDR_thrust_spoolTime ~= spool then simDR_thrust_spoolTime = spool end
end







----- N2 FUEL-ON INDICATOR --------------------------------------------------------------
-- the fuel-on indicator: FUEL CONTROL at CUTOFF (FCOM p.844, p.851) and the
-- engine fire switch not pulled (the CF6's EIU, ATA70_80 p.346; the same for
-- P&W and RR, an estimate)
function B747_secondary_EICAS2_fuel_on_status()

    B747DR_EICAS2_fuel_on_ind_status[0] = B747_ternary((B747DR_fuel_control_toggle_switch_pos[0] < 0.05 and B747DR_engine01_fire_ext_switch_pos_arm <= 0.5), 1, 0)
    B747DR_EICAS2_fuel_on_ind_status[1] = B747_ternary((B747DR_fuel_control_toggle_switch_pos[1] < 0.05 and B747DR_engine02_fire_ext_switch_pos_arm <= 0.5), 1, 0)
    B747DR_EICAS2_fuel_on_ind_status[2] = B747_ternary((B747DR_fuel_control_toggle_switch_pos[2] < 0.05 and B747DR_engine03_fire_ext_switch_pos_arm <= 0.5), 1, 0)
    B747DR_EICAS2_fuel_on_ind_status[3] = B747_ternary((B747DR_fuel_control_toggle_switch_pos[3] < 0.05 and B747DR_engine04_fire_ext_switch_pos_arm <= 0.5), 1, 0)

end




----- ENGINE OIL AND VIBRATION SECONDARY EICAS DISPLAY ----------------------------------
-- the oil pressure, temperature and quantity and the vibration come from the
-- indication model (B747_engine_display(), B747.40.xt.engine_display.lua);
-- the engines' 3D shake below follows the displayed vibration

----- ENGINE VIBRATION (3D) -------------------------------------------------------------
local int, frac = math.modf(os.clock())
local seed = math.random(1, frac*1000.0)
math.randomseed(seed)
local B747_engine_vibPhase = {}
local B747_engine_lastClock = {}
local B747_engine_lastPos = {}
local lastWingFlex=0
for i = 0, 3 do
  B747_engine_vibPhase[i] =  math.random(0, 6)
  B747_engine_lastClock[i] = os.clock()
  B747_engine_lastPos[i]=0
end
function B747_animate_value(current_value, target, min, max, speed)

    --[[local fps_factor = math.min(0.1, speed * SIM_PERIOD)

    if target >= (max - 0.001) and current_value >= (max - 0.01) then
        return max
    elseif target <= (min + 0.001) and current_value <= (min + 0.01) then
       return min
    else
        return current_value + ((target - current_value) * fps_factor)
    end]]--
    local fps_factor = math.min(0.1, speed * SIM_PERIOD)
	local nextValue=current_value + ((target - current_value) * fps_factor)
    if nextValue >= (max - 0.001) then
        return max
    elseif nextValue <= (min + 0.001) then
       return min
    else
        return nextValue
    end

end
function B747_secondary_EICAS2_engine_vibration()
    --local vibrationRate=0
    local timeNow=0
    local phaseNow=0
    local thrust=0
    local wingFlex=0
    
    if simDR_version<115602 or simDR_version>=120012 then
        wingFlex=B747DR_EICAS2_wingFlex[0]
    else
        wingFlex=B747DR_EICAS2_wingFlex
    end
    local disturbance=math.sqrt((wingFlex-lastWingFlex)*(wingFlex-lastWingFlex))
    
    B747DR_EICAS2_engine_disturbance=B747_animate_value(B747DR_EICAS2_engine_disturbance,1,1,5,10)+disturbance
    B747DR_EICAS2_engine_disturbance=math.min(B747DR_EICAS2_engine_disturbance,4)
    lastWingFlex=B747_animate_value(lastWingFlex,wingFlex,-30,30,20)
    local airspeedReduction=(400-simDR_ind_airspeed_kts_pilot)/400
    for i = 0, 3 do
    timeNow=B747_engine_lastClock[i]+(os.clock()-B747_engine_lastClock[i])
    -- the core's speed: (2026-11-25) the RB211's N3 (its shown N2 is the IP's)
    local core = B747DR_engineType == 2 and B747DR_eng_display_N3[i] or B747DR_display_N2[i]
    thrust=math.max((core-60)/10,0)
    phaseNow=(timeNow*thrust)-(B747_engine_lastClock[i]*thrust)
    B747_engine_lastPos[i]=B747_engine_lastPos[i]+phaseNow
    
    B747DR_engine_vibration_position[i] =airspeedReduction*B747DR_EICAS2_engine_vibration[i]*(B747DR_EICAS2_engine_disturbance*math.sin(B747_engine_lastPos[i]+ B747_engine_vibPhase[i]))/5

    B747_engine_lastClock[i] = os.clock()
    end
    
end






----- EPR -------------------------------------------------------------------------------
function B747_EPR()

    B747_ref_thr_limit_mode = "NONE"

    -- SET EPR MAX LIMIT
    for i = 0, 3 do
        B747DR_EPR_max_limit[i] = 2.0
    end
--[[
    -- TOGA
    if B747DR_engine_TOGA_mode == 1 then
        B747_ref_thr_limit_mode = "TO"
    end
--]]
end




----- THRUST LIMIT MODE -----------------------------------------------------------------
function B747_thrust_limit_mode_label()

    if B747_ref_thr_limit_mode == "NONE" then
        B747DR_ref_thr_limit_mode = " "
    else
        B747DR_ref_thr_limit_mode = B747_ref_thr_limit_mode
    end

end








----- EICAS MESSAGES --------------------------------------------------------------------
-- (ENG FAIL, >ENG SHUTDOWN, STARTER CUTOUT and CON IGNITION ON come from the
-- engine start glue, B747.40.xt.engine_start.lua)
function B747_engines_EICAS_msg()

    

    -- ENG n OIL TEMP and ENG n OIL PRESS: from the indication model (B747.40.xt.engine_display.lua)

    -- ENG n REVERSER: from the reverser model (B747.40.xt.reverser.lua)

    -- >ENG n RPM LIM: from the EEC's overspeed protection for every engine type
    -- (B747.42.xt.eec_thrust.lua). (2026-11-25, N19-ENG-23) the RB211's too,
    -- its N1 limit the TCDS's on the TCDS's scale; before, here, its shown N1
    -- at 111.51 % on the upstream's scale, which the EEC holding it below
    -- never let show


    
end








----- MONITOR AI FOR AUTO-BOARD CALL ----------------------------------------------------
function B747_engines_monitor_AI()

    if B747DR_init_engines_CD == 1 then
        B747_set_engines_all_modes()
        B747_set_engines_CD()
        B747_set_engines_all_modes2()
        B747DR_init_engines_CD = 2
    end
    
end





----- SET STATE FOR ALL MODES -----------------------------------------------------------
function B747_set_engines_all_modes()

	B747DR_init_engines_CD = 0

end





function B747_set_engines_all_modes2()
--[[
    for i = 0, 3 do
        B747_old_throttle_lever_input[i+1] = simDR_engine_throttle_input[i]
    end
--]]
end





----- SET STATE TO COLD & DARK ----------------------------------------------------------
function B747_set_engines_CD()


end





----- SET STATE TO ENGINES RUNNING ------------------------------------------------------
function B747_set_engines_ER()
	
    simDR_thrust_spoolTime=5
	
end








----- FLIGHT START ----------------------------------------------------------------------
function B747_flight_start_engines()

    -- ALL MODES ------------------------------------------------------------------------
	B747_set_engines_all_modes()
    B747DR_engine_TOGA_mode = 0


    -- COLD & DARK ----------------------------------------------------------------------
    if simDR_startup_running == 0 then

        B747_set_engines_CD()



    -- ENGINES RUNNING ------------------------------------------------------------------
    elseif simDR_startup_running == 1 then
	
		B747_set_engines_ER()


    end


    -- ALL MODES POST PROCESS -----------------------------------------------------------
    B747_set_engines_all_modes2()
    B747_engine_start_flight_start()

end
-- the fire switches (the engine start glue and the fuel-on indicator read them)
    B747DR_engine01_fire_ext_switch_pos_arm     = deferred_dataref("laminar/B747/fire/engine01/ext_switch/pos_arm", "number")
    B747DR_engine02_fire_ext_switch_pos_arm     = deferred_dataref("laminar/B747/fire/engine02/ext_switch/pos_arm", "number")
    B747DR_engine03_fire_ext_switch_pos_arm     = deferred_dataref("laminar/B747/fire/engine03/ext_switch/pos_arm", "number")
    B747DR_engine04_fire_ext_switch_pos_arm     = deferred_dataref("laminar/B747/fire/engine04/ext_switch/pos_arm", "number")    





--*************************************************************************************--
--** 				                  EVENT CALLBACKS           	    			 **--
--*************************************************************************************--

dofile("B747.40.xt.engine_start.lua")
dofile("B747.40.xt.engine_display.lua")
dofile("B747.40.xt.reverser.lua")

function aircraft_load() end

function aircraft_unload() end

function flight_start()
    simDR_autoReverse=0
    B747_flight_start_engines()
    B747_engine_display_flight_start()
    B747_reverser_flight_start()

end

--function flight_crash() end
debug_engines     = deferred_dataref("laminar/B747/debug/engines", "number")
function before_physics()
    if debug_engines>0 then return end
    B747_engine_start()

end
local setSimConfig=false
function hasSimConfig()
	if B747DR_newsimconfig_data==1 then
		if string.len(B747DR_simconfig_data) > 1 then
			simConfigData["data"] = json.decode(B747DR_simconfig_data)
			setSimConfig=true
		else
			return false
		end
	end
	return setSimConfig
end
function after_physics()
    toga_switches_failed = B747DR_ap_fail_toga > 0.5     -- (s485) for the TO/GA command
    if hasSimConfig()==false then return end
    if debug_engines>0 then return end
    local apModeRefresh=B747DR_ap_approach_mode

    B747_prop_mode()
    B747_reverser()                 -- power and ground, ENG n REVERSER (B747.40.xt.reverser.lua)

    B747_set_tq_levers_mnp_show()

    --B747_electronic_engine_control()

    B747_engine_spool_time()
    B747_engine_display()           -- EGT colours and start limit line, oil, vibration (B747.40.xt.engine_display.lua)

    B747_secondary_EICAS2_fuel_on_status()
    B747_secondary_EICAS2_engine_vibration()

    B747_EPR() 
    --B747_thrust_limit_mode_label()

    B747_engines_EICAS_msg()

    B747_engines_monitor_AI()
end

--function after_replay() end





--*************************************************************************************--
--** 				               SUB-MODULE PROCESSING       	        			 **--
--*************************************************************************************--

-- dofile("")



