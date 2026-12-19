--[[
*****************************************************************************************
* Program Script Name	:	B747.70.autopilot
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
*        COPYRIGHT � 2016 JIM GREGORY / LAMINAR RESEARCH - ALL RIGHTS RESERVED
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

NUM_AUTOPILOT_BUTTONS = 18
function null_command(phase, duration)
end
-- (WARN-20, 2026-12-19; notes/ATA-31-warning.md §25) the MCP's switches
-- the FMC's crew alertness monitor watches (FCOM p.1559: switch actions on
-- the MCP): each push changes laminar/B747/fms/crew_action to 1,000,000
-- and this module's count (B747.68.xt.fms.lua's update_alertness). Not the
-- control wheels' A/P disengage switches, the thrust levers' A/T
-- disconnect switches nor the stabilizer trim's disengage
do
	local n = 0
	local MCP = {
		["laminar/B747/autopilot/button_switch/thrust_mode"] = true,
		["laminar/B747/autopilot/button_switch/speed_mode"] = true,
		["laminar/B747/button_switch/press_airspeed"] = true,
		["laminar/B747/button_switch/press_altitude"] = true,
		["laminar/B747/autopilot/ias_mach/sel_button"] = true,
		["laminar/B747/autopilot/button_switch/flch_mode"] = true,
		["laminar/B747/autopilot/button_switch/vs_mode"] = true,
		["laminar/B747/autopilot/button_switch/alt_hold_mode"] = true,
		["laminar/B747/autopilot/button_switch/VNAV"] = true,
		["laminar/B747/autopilot/button_switch/LNAV"] = true,
		["laminar/B747/autopilot/button_switch/heading_select"] = true,
		["laminar/B747/autopilot/button_switch/hdg_hold_mode"] = true,
		["laminar/B747/autopilot/button_switch/cmd_L"] = true,
		["laminar/B747/autopilot/button_switch/cmd_C"] = true,
		["laminar/B747/autopilot/button_switch/cmd_R"] = true,
		["laminar/B747/autopilot/slide_switch/disengage_bar"] = true,
		["laminar/B747/autopilot/approach"] = true,
		["laminar/B747/autopilot/button_switch/loc_mode"] = true,
	}
	B747DR_ap_crew_action = find_dataref("laminar/B747/fms/crew_action")
	-- a handler counting its push first (the MCP's knobs, X-Plane's
	-- commands replaced below, too)
	function B747_ap_crew(func)
		return function(phase, duration)
			if phase == 0 then
				n = (n + 1) % 1000000
				B747DR_ap_crew_action = 1000000 + n
			end
			return func(phase, duration)
		end
	end
	function deferred_command(name, desc, realFunc)
		if MCP[name] and realFunc then realFunc = B747_ap_crew(realFunc) end
		return wrap_command(name, realFunc, null_command)
	end
end
function replace_char(pos, str, r)
	return str:sub(1, pos - 1) .. r .. str:sub(pos + 1)
end
--replace deferred_dataref
function deferred_dataref(name, nilType, callFunction)
	if callFunction ~= nil then
		print("WARN:" .. name .. " is trying to wrap a function to a dataref -> use xlua")
	end
	return find_dataref(name)
end

--*************************************************************************************--
--** 					            GLOBAL VARIABLES                				 **--
--*************************************************************************************--
B747CMD_fdr_log_lnav           = find_command("laminar/B747/fdr/lnav")
B747CMD_fdr_log_vnav           = find_command("laminar/B747/fdr/vnav")
B747CMD_fdr_log_apon           = find_command("laminar/B747/fdr/apon")
B747CMD_fdr_log_apdisconnect           = find_command("laminar/B747/fdr/apdisconnect")
B747CMD_fdr_log_flch           = find_command("laminar/B747/fdr/flch")
B747CMD_fdr_log_vs           = find_command("laminar/B747/fdr/vs")
B747CMD_fdr_log_alt           = find_command("laminar/B747/fdr/alt")
B747CMD_fdr_log_toga           = find_command("laminar/B747/fdr/toga")
B747CMD_fdr_log_loc           = find_command("laminar/B747/fdr/loc")
B747CMD_fdr_log_app           = find_command("laminar/B747/fdr/app")
B747CMD_fdr_log_altmod           = find_command("laminar/B747/fdr/altmod")
B747CMD_fdr_log_spdmod           = find_command("laminar/B747/fdr/spdmod")
B747CMD_fdr_log_spd           = find_command("laminar/B747/fdr/spd")
B747CMD_fdr_log_headsel           = find_command("laminar/B747/fdr/headsel")
B747CMD_fdr_log_headhold          = find_command("laminar/B747/fdr/headhold")
--*************************************************************************************--
--** 					            LOCAL VARIABLES                 				 **--
--*************************************************************************************--

local B747_ap_button_switch_position_target = {}
for i = 0, NUM_AUTOPILOT_BUTTONS - 1 do
	B747_ap_button_switch_position_target[i] = 0
end

local B747_ap_last_AFDS_status = 0
local B747_ap_last_FMA_autothrottle_mode = 0
local B747_ap_last_FMA_roll_mode = 0
local B747_ap_last_FMA_pitch_mode = 0
local fmsData = {}
function B747_rescale(in1, out1, in2, out2, x)
	if x < in1 then
		return out1
	end
	if x > in2 then
		return out2
	end
	return out1 + (out2 - out1) * (x - in1) / (in2 - in1)
end
function getFMSData(name)
	return fmsData[name]
end
function setFMSData(id, value)
	if string.len(B747DR_FMSdata) > 0 then
		fmsData = json.decode(B747DR_FMSdata)
	else
		fmsData = json.decode("[]")
	end
	fmsData[id] = value
	B747DR_FMSdata = json.encode(fmsData)
end

function getTriSpaceSolver(ab,ac,cb)
	local ac2=(ac*ac)
	local retVal=((ab*ab)-(cb*cb)+ac2)/(2*ab);
	if ac2-(retVal*retVal)>0 then
		return {retVal,math.sqrt(ac2-(retVal*retVal))};
	else
		return {retVal,0};
	end
end

local beganDescentAny = false
function beganDescent()
	return beganDescentAny
end
function setDescent(val)
	beganDescentAny = val
end

--*************************************************************************************--
--** 				             FIND X-PLANE DATAREFS           			    	 **--
--*************************************************************************************--
B747DR_airspeed_Vf0 = find_dataref("laminar/B747/airspeed/Vf0", "number")
B747DR_airspeed_Vf1 = find_dataref("laminar/B747/airspeed/Vf1")
B747DR_airspeed_Vf5 = find_dataref("laminar/B747/airspeed/Vf5")
B747DR_airspeed_Vf10 = find_dataref("laminar/B747/airspeed/Vf10")
B747DR_airspeed_Vf20 = find_dataref("laminar/B747/airspeed/Vf20")
B747DR_airspeed_Vf25 = find_dataref("laminar/B747/airspeed/Vf25")
B747DR_airspeed_Vf30 = find_dataref("laminar/B747/airspeed/Vf30")
B747DR_CAS_warning_status = find_dataref("laminar/B747/CAS/warning_status")
simDR_autopilot_flight_dir_active = find_dataref("sim/cockpit2/annunciators/flight_director")
simDR_autopilot_flight_dir_mode = find_dataref("sim/cockpit2/autopilot/flight_director_mode")
B747DR_autothrottle_active = find_dataref("laminar/B747/engines/autothrottle_active")
simDR_autopilot_autothrottle_on = find_dataref("sim/cockpit2/autopilot/autothrottle_on")
simCMD_ATOff = find_command("sim/autopilot/autothrottle_hard_off")
simCMD_ATOffXP11 = find_command("sim/autopilot/autothrottle_off")
simCMD_ThrottleDown = find_command("sim/engines/throttle_down")
simCMD_ThrottleUp = find_command("sim/engines/throttle_up")
simDRTime = find_dataref("sim/time/total_running_time_sec")
simDR_autopilot_autothrottle_enabled = find_dataref("sim/cockpit2/autopilot/autothrottle_enabled")
simDR_autopilot_autothrottle_arm = find_dataref("sim/cockpit2/autopilot/autothrottle_arm")
simDR_autopilot_bank_limit = find_dataref("sim/cockpit2/autopilot/bank_angle_mode")
simDR_autopilot_airspeed_is_mach = find_dataref("sim/cockpit2/autopilot/airspeed_is_mach")
simDR_autopilot_altitude_ft = find_dataref("laminar/B747/autopilot/altitude_dial_ft")
simDR_disabled_autopilot_altitude_ft = find_dataref("sim/cockpit2/autopilot/altitude_dial_ft")
simDR_autopilot_hold_altitude_ft = find_dataref("laminar/B747/autopilot/altitude_hold_ft")
simDR_autopilot_tod_index = find_dataref("sim/cockpit2/radios/indicators/fms_tod_before_index_pilot")
simDR_autopilot_tod_distance = find_dataref("sim/cockpit2/radios/indicators/fms_distance_to_tod_pilot")
B747DR_alt_capture_window        = deferred_dataref("laminar/B747/autopilot/ap_monitor/alt_capture_window", "number")
B747DR_switching_servos_on = deferred_dataref("laminar/B747/autopilot/ap_monitor/servos_on_time", "number")
B747DR_display_N1 = find_dataref("laminar/B747/engines/display_N1")
B747DR_display_N2 = find_dataref("laminar/B747/engines/display_N2")
simDR_true_heading			= find_dataref("sim/flightmodel/position/psi")
-- the heading reference (5-2 step 5d): the display glue's (1 true north),
-- the HDG REF switch (the toggle switches' 31st, 1 TRUE)
B747DR_ap_hdg_ref_true			= find_dataref("laminar/B747/efis/hdg_ref/true")
B747DR_ap_toggle_sw			= find_dataref("laminar/B747/toggle_switch/position")
simDR_ap_mag_psi			= find_dataref("sim/flightmodel/position/mag_psi")
B747DR_fmc_notifications = find_dataref("laminar/B747/fms/notification")
B747BR_distance_to_dest  = deferred_dataref("laminar/B747/autopilot/dist/distance_to_dest", "number")
B747BR_toc				= deferred_dataref("laminar/B747/autopilot/dist/distance_to_toc", "number")
B747DR_ils_dots = deferred_dataref("laminar/B747/autopilot/ils_dots", "number") --display only
B747BR_vnavProfile 	= find_dataref("laminar/B747/autopilot/dist/vnavProfile")
B747BR_totalDistance = find_dataref("laminar/B747/autopilot/dist/remaining_distance")
B747BR_eod_index = deferred_dataref("laminar/B747/autopilot/dist/eod_index", "number")
B747BR_nextDistanceInFeet = find_dataref("laminar/B747/autopilot/dist/next_distance_feet")
B747BR_cruiseAlt = find_dataref("laminar/B747/autopilot/dist/cruise_alt")
B747BR_fpe				= find_dataref("laminar/B747/autopilot/dist/flight_path_error")
B747BR_tod = find_dataref("laminar/B747/autopilot/dist/top_of_descent")
B747BR_todLat = deferred_dataref("laminar/B747/autopilot/dist/top_of_descent_lat", "number")
B747BR_todLong = deferred_dataref("laminar/B747/autopilot/dist/top_of_descent_long", "number")
B747BR_tocLat				= deferred_dataref("laminar/B747/autopilot/dist/top_of_climb_lat", "number")
B747BR_tocLong				= deferred_dataref("laminar/B747/autopilot/dist/top_of_climb_long", "number")
B747DR_ND_Wind_Bearing = find_dataref("laminar/B747/nd/wind_bearing")
B747DR_throttle		= find_dataref("laminar/B747/engine/throttle")
simDR_wind_speed_kts = find_dataref("sim/cockpit2/gauges/indicators/wind_speed_kts")
simDR_autopilot_course = find_dataref("sim/cockpit/gps/course")
simDR_autopilot_destination_type = find_dataref("sim/cockpit/gps/destination_type")
simDR_autopilot_destination_index = find_dataref("sim/cockpit/gps/destination_index")
simDR_autopilot_airspeed_kts = find_dataref("sim/cockpit2/autopilot/airspeed_dial_kts")
simDR_autopilot_airspeed_kts_mach = find_dataref("sim/cockpit2/autopilot/airspeed_dial_kts_mach")
B747DR_fms_setCurrent = find_dataref("xtlua/currentFMSID")
B747DR_fms_xp_bridge = find_dataref("laminar/B747/fms/xp/bridge")
B747DR_fms_xp_current = find_dataref("laminar/B747/fms/xp/current")
-- the FMC's LNAV (6-1/6-2 step 6c; notes/ATA-34-61-FMC.md §29): its
-- steering's validity (LNAV engages on it: ATA34_2 p.619) and bank
-- command, and whether it sequences its active route itself
B747DR_fms_lnav_valid = find_dataref("laminar/B747/fms/lnav/valid")
B747DR_fms_lnav_roll = find_dataref("laminar/B747/fms/lnav/roll")
B747DR_fms_lnav_route = find_dataref("laminar/B747/fms/lnav/route")
-- (6-1/6-2 step 11d2; notes/ATA-34-61-FMC.md §99) the FMCs working
-- (B747.68.xt.fms.lua's update_fmc_link) and the FMC master selector (0 L,
-- 1 R): the AFDS's LNAV and VNAV and the A/T are the master FMC's (ATA22
-- p.202, p.206; ATA34_2 p.496)
B747DR_ap_fmc_ok = find_dataref("laminar/B747/fms/fmc_ok")
B747DR_ap_fmc_master_sel = find_dataref("laminar/B747/flt_inst/fmc_master_src/ctr_pnl/sel_dial_pos")
local function fmc_master() return B747DR_ap_fmc_master_sel > 0.5 and 1 or 0 end
local function fmc_master_ok() return B747DR_ap_fmc_ok[fmc_master()] > 0.5 end
-- X-Plane's FMS's current entry (from 1): through the FMS bridge plugin when
-- it is there (X-Plane's thread), else XTLua's currentFMSID (XTLua's own
-- thread with no lock against X-Plane's: 6-1/6-2 step 5e)
function B747_set_fms_current(n)
	if B747DR_fms_xp_bridge == 1 then
		B747DR_fms_xp_current = n
	else
		B747DR_fms_setCurrent = n
	end
end
--simDR_autopilot_heading_deg         	= find_dataref("sim/cockpit2/autopilot/heading_dial_deg_mag_pilot")
simDR_autopilot_heading_deg = find_dataref("sim/cockpit/autopilot/heading_mag")
simDR_autopilot_vs_fpm = find_dataref("sim/cockpit2/autopilot/vvi_dial_fpm")
B747DR_autopilot_vs_fpm = find_dataref("laminar/B747/cockpit2/autopilot/vvi_dial_fpm")
simDR_hsi_vdef_dots_pilot           = find_dataref("sim/cockpit2/radios/indicators/hsi_vdef_dots_pilot")

simDR_hsi_ldef_dots_nav1           = find_dataref("sim/cockpit2/radios/indicators/nav1_hdef_dots_pilot")
simDR_hsi_ldef_dots_nav2           = find_dataref("sim/cockpit2/radios/indicators/nav2_hdef_dots_pilot")
simDR_hsi_nav1_horizontal_signal           = find_dataref("sim/cockpit2/radios/indicators/nav1_display_horizontal")
simDR_hsi_nav2_horizontal_signal           = find_dataref("sim/cockpit2/radios/indicators/nav2_display_horizontal")
simDR_hsi_nav1_vertical_signal           = find_dataref("sim/cockpit2/radios/indicators/nav1_display_vertical")
simDR_hsi_nav2_vertical_signal           = find_dataref("sim/cockpit2/radios/indicators/nav2_display_vertical")


simDR_autopilot_state = find_dataref("sim/cockpit/autopilot/autopilot_state")
simDR_autopilot_vs_status = find_dataref("laminar/B747/autopilot/vvi_status")
simDR_autopilot_flch_status = find_dataref("laminar/B747/autopilot/speed_status")
simDR_autopilot_TOGA_vert_status = find_dataref("sim/cockpit2/autopilot/TOGA_status")
B747DR_autopilot_TOGA_status     	= deferred_dataref("laminar/B747/autopilot/TOGA_status","number")
simDR_autopilot_TOGA_lat_status = find_dataref("sim/cockpit2/autopilot/TOGA_lateral_status")
simDR_autopilot_heading_status = find_dataref("sim/cockpit2/autopilot/heading_status")
simDR_autopilot_heading_hold_status = find_dataref("sim/cockpit2/autopilot/heading_hold_status")
simDR_autopilot_alt_hold_status = find_dataref("laminar/B747/autopilot/altitude_hold_status")
B747DR_ap_approach_mode = find_dataref("laminar/B747/autopilot/approach_mode")
B747DR_ap_lnavHeading_mode     	= deferred_dataref("laminar/B747/autopilot/lnavHeading_mode", "number")
--simDR_autopilot_nav_status = find_dataref("sim/cockpit2/autopilot/nav_status")
--simDR_autopilot_gs_status = find_dataref("sim/cockpit2/autopilot/glideslope_status")
simDR_autopilot_nav_status = find_dataref("laminar/B747/autopilot/actual_nav_status")
simDR_autopilot_gs_status = find_dataref("laminar/B747/autopilot/actual_glideslope_status")


B747DR_autopilot_nav_status = find_dataref("laminar/B747/autopilot/nav_status")
B747DR_autopilot_gs_status = find_dataref("laminar/B747/autopilot/glideslope_status")
simDR_nav1_gs_flag = find_dataref("sim/cockpit2/radios/indicators/nav1_flag_glideslope")
simDR_nav2_gs_flag = find_dataref("sim/cockpit2/radios/indicators/nav2_flag_glideslope")
simDR_autopilot_approach_status = find_dataref("sim/cockpit2/autopilot/approach_status")
simDR_autopilot_roll_sync_degrees = find_dataref("sim/cockpit2/autopilot/sync_hold_roll_deg")
simDR_autopilot_roll_status = find_dataref("sim/cockpit2/autopilot/roll_status")
simDR_autopilot_servos_on = find_dataref("laminar/B747/autopilot/servos_on")

simDR_autopilot_fms_vnav = find_dataref("sim/cockpit2/autopilot/fms_vnav")
simDR_autopilot_pitch = find_dataref("sim/cockpit2/autopilot/pitch_status")
B747DR_capt_ap_roll = find_dataref("laminar/B747/autopilot/capt_roll_ref")
B747DR_fo_ap_roll = find_dataref("laminar/B747/autopilot/fo_roll_ref")
B747DR_ap_target_roll = find_dataref("sim/cockpit2/autopilot/flight_director_roll_deg")
simDR_ap_aileron_trim = find_dataref("sim/cockpit2/controls/aileron_trim")
simDR_fo_roll = find_dataref("sim/cockpit2/gauges/indicators/roll_AHARS_deg_copilot")
simDR_capt_roll = find_dataref("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot")
simDR_airspeed_mach = find_dataref("sim/flightmodel/misc/machno")
simDR_vvi_fpm_pilot = find_dataref("sim/cockpit2/gauges/indicators/vvi_fpm_pilot")
simDR_ind_airspeed_kts_pilot = find_dataref("laminar/B747/gauges/indicators/airspeed_kts_pilot")
simDR_groundspeed = find_dataref("sim/flightmodel/position/groundspeed")
simDR_latitude = find_dataref("sim/flightmodel/position/latitude")
simDR_longitude = find_dataref("sim/flightmodel/position/longitude")
B747DR_airspeed_Vmc = find_dataref("laminar/B747/airspeed/Vmc")
B747DR_airspeed_Vmo = find_dataref("laminar/B747/airspeed/Vmo")
simDR_flap_ratio_control = find_dataref("sim/cockpit2/controls/flap_ratio") -- FLAP HANDLE
simDR_autopilot_nav_source = find_dataref("sim/cockpit2/radios/actuators/HSI_source_select_pilot")
simDR_AHARS_roll_deg_pilot = find_dataref("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot")
--simDR_AHARS_heading_deg_pilot       	= find_dataref("sim/cockpit2/gauges/indicators/ground_track_mag_pilot")--find_dataref("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_pilot")
simDR_AHARS_heading_deg_pilot = find_dataref("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_pilot")
simDR_nav1_radio_course_deg = find_dataref("sim/cockpit2/radios/actuators/nav1_course_deg_mag_pilot")
simDR_pressureAlt1 = find_dataref("sim/cockpit2/gauges/indicators/altitude_ft_pilot")
-- (2026-11-13) the AFDS's altitude: its FCC's ADC at that pilot's baro
-- setting (B747.34.xt.airdata.lua's laminar/B747/airdata/alt_capt, _fo).
-- FCC L and C take the Captain's selected ADC, FCC R the F/O's (ATA22
-- p.204: normally the left ADC and the right; the AIR DATA switch selects
-- the center one). One AFDS model flies here: the F/O's ADC with CMD R
-- alone, else the Captain's (estimate: more than one A/P, or the F/Ds
-- only, as FCC L). The V/S is the IRU's inertial V/S (B747_afds_ivs: ATA22
-- p.344; ALT's damping too, p.346). Before, X-Plane's Captain's altimeter
-- and VSI, and its VVI (vh_ind_fpm, X-Plane's of the Captain's static
-- system): with the Captain's static port blocked they stopped, and V/S
-- -2,500 pitched to -10 degrees from FL350 into the sea (s318)
B747DR_afds_alt_capt = find_dataref("laminar/B747/airdata/alt_capt")
B747DR_afds_alt_fo = find_dataref("laminar/B747/airdata/alt_fo")
-- the F/O's ADC: CMD R alone (FCC R)
function B747_afds_fo()
	return B747DR_ap_cmd_R_mode > 0.5 and B747DR_ap_cmd_L_mode < 0.5 and B747DR_ap_cmd_C_mode < 0.5
end
-- (2026-12-18) X-Plane's altimeters lag the airplane about 1 s (their
-- static systems) while the V/S is the IRU's inertial: the FCC's altitude
-- the ADC's with that lag taken out with the inertial V/S (the pitch
-- model's ADC_LAG_S: 補正 of X-Plane's lag; ATA22 p.212, the IRUs give the
-- FCCs an inertial altitude). Before, the capture took the altitude 82 ft
-- low at 4,900 fpm (s313)
-- (2026-12-18, the review's) the FCC's ADC's barometric altitude as it is,
-- X-Plane's lag in it: the level latched where the airplane is (ALT HOLD's,
-- V/S 000's, VNAV's and FLCH's: ATA22 p.346, the barometric altitude when
-- ALT HOLD started; FCOM p.650 (4.10.12), the altitude when the switch is
-- pushed, the one the PFD shows), the laws flying B747_afds_alt (the lag
-- taken out): level, the two the same. Before, the latch the lag taken out
-- too, the level V/S / 60 ft past the altitude shown at the push (33 ft at
-- 2,000 fpm)
function B747_afds_adc_alt()
	return B747_afds_fo() and B747DR_afds_alt_fo or B747DR_afds_alt_capt
end
function B747_afds_alt()
	return B747_afds_adc_alt() + B747_afds_ivs() / 60 * B747_afds_pitch_model.ADC_LAG_S
end
-- (2026-11-13) and its TAS (kt): that ADC's Mach (laminar/B747/airdata/
-- mach_capt, _fo) at the static air temperature (X-Plane's outside air
-- temperature: the TAT probe's, not the static port's; estimate: the
-- ADC's own TAS not modelled). ATA22 p.204: the ADC gives its FCC the Mach
-- and the TAS. Before, X-Plane's Captain's TAS gauge: with the Captain's
-- static port blocked it read high, and ALT's capture of FL300 pitched up
-- too slowly (s318: 1,500 fpm down 260 ft above it 25 s on)
B747DR_afds_mach_capt = find_dataref("laminar/B747/airdata/mach_capt")
B747DR_afds_mach_fo = find_dataref("laminar/B747/airdata/mach_fo")
simDR_afds_sat = find_dataref("sim/cockpit2/temperature/outside_air_temp_degc")
function B747_afds_tas()
	local m = B747_afds_fo() and B747DR_afds_mach_fo or B747DR_afds_mach_capt
	return m * 38.967854 * math.sqrt(math.max(150, simDR_afds_sat + 273.15))
end
-- (2026-11-06) the pressure altitude, for the MCP Mach's CAS (ap_mach_cas)
simDR_ap_mach_press_alt = find_dataref("sim/flightmodel2/position/pressure_altitude")
simDR_radarAlt1 = find_dataref("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot")
simDR_radarAlt2 = find_dataref("sim/cockpit2/guages/indicators/radio_altimeter_height_ft_copilot")
simDR_allThrottle = 0 --find_dataref("sim/cockpit2/engine/actuators/throttle_ratio_all")
simDR_override_throttles = find_dataref("sim/operation/override/override_throttles")
simDR_override_fms_progress = find_dataref("sim/operation/override/override_fms_advance")
simDR_descent = find_dataref("sim/cockpit2/autopilot/des_adjust")
simDR_pitch = find_dataref("sim/cockpit2/autopilot/sync_hold_pitch_deg")
-- (1-2) the air/ground of the AFDS and the A/T: the PSEU's primary
-- ground (the AFDS's relays R7332, R330, R627: ATA29_32 p.299, p.303;
-- notes/ATA-32.md §16). Before, X-Plane's onground_any (any wheel)
simDR_onGround = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
--simDR_pitch2           	= find_dataref("sim/cockpit2/autopilot/fpa")
B744_fpm = find_dataref("laminar/B747/vsi/fpm")
B747BR_showFMA				= deferred_dataref("laminar/B747/autopilot/FMA/showFMA", "number")
simDR_AHARS_pitch_heading_deg_pilot = find_dataref("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot")
--simDR_AHARS_pitch_heading_deg_pilot=find_dataref("sim/cockpit2/gauges/indicators/ground_track_mag_pilot")
simDR_elevator = find_dataref("sim/flightmodel2/controls/elevator_trim")
simDR_rudder = find_dataref("sim/flightmodel2/controls/rudder_trim")
--simDR_roll=find_dataref("sim/cockpit2/controls/total_roll_ratio")

--simDR_elevator =find_dataref("sim/joystick/artstab_pitch_ratio")--	float	y	[-1..1]	The artificial stability input modifications for pitch. Use override_artstab
simDR_roll = find_dataref("sim/joystick/artstab_roll_ratio")
 --	float	y	[-1..1]	The artificial stability input modifications for roll. Use override_artstab
--simDR_rudder=find_dataref("sim/joystick/artstab_heading_ratio")

simDR_reqHeading = find_dataref("sim/cockpit2/radios/actuators/hsi_obs_deg_mag_pilot")

--simDR_overRideStab = find_dataref("sim/operation/override/override_artstab")
simDR_nav1_radio_nav_type = find_dataref("sim/cockpit2/radios/indicators/nav1_type")
toderate = deferred_dataref("laminar/B747/engine/derate/TO", "number")
clbderate = deferred_dataref("laminar/B747/engine/derate/CLB", "number")
throttlederate = find_dataref("sim/aircraft/engine/acf_throtmax_FWD") -- can use this for engine type?
--[[
    0 = UNKNONW
    4 = VOR
    8 = ILS WITHOUT GLIDESLOPE
   16 = LOCALIZER (ONLY)
   32 = GLIDESLOPE
   40 = ILS WITH GLIDESLOPE
-]]

--*************************************************************************************--
--** 				              FIND CUSTOM DATAREFS             			    	 **--
--*************************************************************************************--

B747DR_toggle_switch_position = find_dataref("laminar/B747/toggle_switch/position")
B747DR_CAS_caution_status = find_dataref("laminar/B747/CAS/caution_status")
B747DR_CAS_advisory_status = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_ap_CAS_status = find_dataref("laminar/B747/CAS/status_status")
B747DR_speedbrake_lever = find_dataref("laminar/B747/flt_ctrls/speedbrake_lever")
B747DR_ap_autoland = deferred_dataref("laminar/B747/autopilot/autoland", "number")
B747DR_ap_autoland = 0
B744DR_autolandPitch = find_dataref("laminar/B747/autopilot/autolandPitch")
B747DR_lastap_dial_airspeed = deferred_dataref("laminar/B747/autopilot/ap_monitor/last_airspeed", "number")
B747DR_max_dial_machspeed = deferred_dataref("laminar/B747/autopilot/ap_monitor/max_dial_machspeed", "number")
B747DR_target_descentAlt = deferred_dataref("laminar/B747/autopilot/ap_monitor/target_descentAlt", "number")
B747DR_target_descentSpeed = deferred_dataref("laminar/B747/autopilot/ap_monitor/target_descentSpeed", "number")
B747DR_descentSpeedGradient = deferred_dataref("laminar/B747/autopilot/ap_monitor/descentSpeedGradient", "number")
B747DR_switchingIASMode = deferred_dataref("laminar/B747/autopilot/ap_monitor/switchingIASMode", "number")
--B747DR_fmstargetIndex = deferred_dataref("laminar/B747/autopilot/ap_monitor/fmstargetIndex", "number")
B747DR_fmstargetDistance           = deferred_dataref("laminar/B747/autopilot/ap_monitor/fmstargetDistance", "number")
B747DR_fmscurrentIndex = deferred_dataref("laminar/B747/autopilot/ap_monitor/fmscurrentIndex", "number")
B747DR_mcp_hold = deferred_dataref("laminar/B747/autopilot/ap_monitor/mcp_hold", "number")
B747DR_mcp_hold_pressed = deferred_dataref("laminar/B747/autopilot/ap_monitor/mcp_hold_pressed", "number")
--*************************************************************************************--
--** 				             FIND X-PLANE COMMANDS                   	    	 **--
--*************************************************************************************--

--simCMD_autopilot_autothrottle_on = find_command("sim/autopilot/autothrottle_on")
simCMD_autopilot_autothrottle_off = find_command("sim/autopilot/autothrottle_off")
simDR_version=find_dataref("sim/version/xplane_internal_version")
--simCMD_autopilot_toggle_knots_mach  	= find_command("sim/autopilot/knots_mach_toggle")
simCMD_autopilot_roll_center_sync_mode = find_command("sim/autopilot/override_center")
simCMD_autopilot_roll_right_sync_mode = find_command("sim/autopilot/override_right")
simCMD_autopilot_servos_on = find_command("sim/autopilot/servos_on")
simCMD_autopilot_servos_fdir_off = find_command("sim/autopilot/servos_fdir_off")
simCMD_autopilot_servos2_on = find_command("sim/autopilot/servos2_on")
simCMD_autopilot_servos2_fdir_off = find_command("sim/autopilot/servos_fdir2_off")
simCMD_autopilot_servos3_on = find_command("sim/autopilot/servos3_on")
simCMD_autopilot_servos3_fdir_off = find_command("sim/autopilot/servos_fdir3_off")
simCMD_autopilot_servos_off = find_command("sim/autopilot/servos_off_any")
simCMD_autopilot_fdir_off = find_command("sim/autopilot/servos_fdir_off")
simCMD_autopilot_fdir_servos_down_one = find_command("sim/autopilot/fdir_servos_down_one")
simCMD_autopilot_pitch_sync = find_command("sim/autopilot/pitch_sync")
simCMD_autopilot_set_nav1_as_nav_source = find_command("sim/autopilot/hsi_select_nav_1")
simCMD_autopilot_nav_mode = find_command("sim/autopilot/NAV")
simCMD_autopilot_wing_leveler = find_command("sim/autopilot/wing_leveler")
simCMD_autopilot_heading_select = find_command("sim/autopilot/heading")
simCMD_autopilot_vert_speed_mode = find_command("sim/autopilot/vertical_speed")
simCMD_autopilot_flch_mode = find_command("sim/autopilot/level_change")

--simCMD_autopilot_alt_hold_mode = find_command("sim/autopilot/altitude_hold")
simCMD_autopilot_glideslope_mode = find_command("sim/autopilot/glide_slope")


--*************************************************************************************--
--** 				              FIND CUSTOM COMMANDS              			     **--
--*************************************************************************************--

B747DR_engine_TOGA_mode = find_dataref("laminar/B747/engines/TOGA_mode")

B747DR_autothrottle_fail = find_dataref("laminar/B747/engines/autothrottle_fail")

B747DR_hyd_sys_pressure_1      = deferred_dataref("laminar/B747/hydraulics/pressure_1", "number") -- AP C
B747DR_hyd_sys_pressure_2      = deferred_dataref("laminar/B747/hydraulics/pressure_2", "number") -- AP R
B747DR_hyd_sys_pressure_3      = deferred_dataref("laminar/B747/hydraulics/pressure_3", "number") -- AP L

B747DR_radioModes = deferred_dataref("laminar/B747/radio/tuningmodes", "string")
B747DR_FMSdata = deferred_dataref("laminar/B747/fms/data", "string")
--B747DR_efis_baro_capt_set_dial_pos              = deferred_dataref("laminar/B747/efis/baro/capt/set_dial_pos", "number")
B747DR_efis_baro_std_capt_switch_pos = deferred_dataref("laminar/B747/efis/baro_std/capt/switch_pos", "number")
B747DR_efis_baro_capt_preselect = deferred_dataref("laminar/B747/efis/baro/capt/preselect", "number")
B747DR_efis_baro_std_fo_switch_pos = deferred_dataref("laminar/B747/efis/baro_std/fo/switch_pos", "number")
simDR_altimeter_baro_inHg = find_dataref("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot")
simDR_altimeter_baro_inHg_fo = find_dataref("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_copilot")
--B747DR_efis_baro_fo_set_dial_pos                = deferred_dataref("laminar/B747/efis/baro/fo/set_dial_pos", "number")
B747DR_efis_baro_fo_preselect = deferred_dataref("laminar/B747/efis/baro/fo/preselect", "number")
B747DR_ap_button_switch_position =
	deferred_dataref("laminar/B747/autopilot/button_switch/position", "array[" .. tostring(NUM_AUTOPILOT_BUTTONS) .. "]")
B747DR_ap_bank_limit_sel_dial_pos = deferred_dataref("laminar/B747/autopilot/bank_limit/sel_dial_pos", "number")
B747DR_ap_ias_mach_window_open = deferred_dataref("laminar/B747/autopilot/ias_mach/window_open", "number")
B747DR_ap_vs_window_open = deferred_dataref("laminar/B747/autopilot/vert_spd/window_open", "number")
B747DR_ap_vs_show_thousands = deferred_dataref("laminar/B747/autopilot/vert_speed/show_thousands", "number")
--B747DR_ap_hdg_hold_mode             	= deferred_dataref("laminar/B747/autopilot/heading_hold_mode", "number")
--B747DR_ap_hdg_sel_mode              	= deferred_dataref("laminar/B747/autopilot/heading_sel_mode", "number")
B747DR_autopilot_altitude_ft = find_dataref("laminar/B747/autopilot/heading/altitude_dial_ft")
B747DR_autopilot_altitude_ft_pfd = deferred_dataref("laminar/B747/autopilot/heading/altitude_dial_ft_pfd", "number")
B747DR_ap_heading_deg = deferred_dataref("laminar/B747/autopilot/heading/degrees", "number")
B747DR_ap_target_heading_deg = deferred_dataref("laminar/B747/autopilot/heading/target", "number")
B747DR_ap_activate_target_heading_deg   = deferred_dataref("laminar/B747/autopilot/heading/active_target", "number")
B747DR_ap_target_speed               	= deferred_dataref("laminar/B747/autopilot/speed/target", "number")
B747DR_ap_target_altitude               	= deferred_dataref("laminar/B747/autopilot/altitude/target", "number")
B747DR_ap_target_vertspeed               	= deferred_dataref("laminar/B747/autopilot/vertspeed/target", "number")
B747DR_ap_target_flaps   = deferred_dataref("laminar/B747/autopilot/flaps/target", "number")
B747DR_ap_ias_dial_value = deferred_dataref("laminar/B747/autopilot/ias_dial_value", "number")
B747DR_ap_ias_bug_value = deferred_dataref("laminar/B747/autopilot/ias_bug_value", "number")
B747DR_ap_ias_bug_value_pfd = deferred_dataref("laminar/B747/autopilot/ias_bug_value_pfd", "number")
B747DR_ap_ias_mach_dial_value = deferred_dataref("laminar/B747/autopilot/ias_mach_dial_value", "number") -- display only
B747DR_airspeed_V2 = deferred_dataref("laminar/B747/airspeed/V2", "number")
B747DR_ap_vnav_system = deferred_dataref("laminar/B747/autopilot/vnav_system", "number")
B747DR_ap_vnav_target_alt = deferred_dataref("laminar/B747/autopilot/vnav_target_alt", "number")
B747DR_ap_vnav_state = deferred_dataref("laminar/B747/autopilot/vnav_state", "number")
B747DR_ap_lnav_state = deferred_dataref("laminar/B747/autopilot/lnav_state", "number")
B747DR_ap_lnav_xtk_error           	= deferred_dataref("laminar/B747/autopilot/lnav/xtk_error", "number")
B747DR_ap_lnav_xtk_target           	= deferred_dataref("laminar/B747/autopilot/lnav/xtk_target", "number")
B747DR_ap_inVNAVdescent = deferred_dataref("laminar/B747/autopilot/vnav_descent", "number")
B747DR_ap_inDescent 		= deferred_dataref("laminar/B747/autopilot/vnav/after_tod", "number")
B747DR_ap_flightPhase = deferred_dataref("laminar/B747/autopilot/flightPhase", "number")
B747DR_ap_active_land = deferred_dataref("laminar/B747/autopilot/active_land", "number")
-- 0 take off
-- 1 climb
-- 2 cruise
-- 3 descend
-- 4 landing
B747DR_airspeed_Mms = deferred_dataref("laminar/B747/airspeed/Mms", "number")
B747DR_ap_vvi_fpm = deferred_dataref("laminar/B747/autopilot/vvi_fpm", "number")
B747DR_ap_alt_show_thousands = deferred_dataref("laminar/B747/autopilot/altitude/show_thousands", "number")
B747DR_ap_alt_show_tenThousands = deferred_dataref("laminar/B747/autopilot/altitude/show_tenThousands", "number")
B747DR_ap_cmd_L_mode = deferred_dataref("laminar/B747/autopilot/cmd_L_mode/status", "number")
B747DR_ap_cmd_C_mode = deferred_dataref("laminar/B747/autopilot/cmd_C_mode/status", "number")
B747DR_ap_cmd_R_mode = deferred_dataref("laminar/B747/autopilot/cmd_R_mode/status", "number")
B747DR_ap_autothrottle_armed = deferred_dataref("laminar/B747/autothrottle/armed", "number")
B747DR_ap_mach_decimal_visibiilty = deferred_dataref("laminar/B747/autopilot/mach_dec_vis", "number")
B747DR_ap_fpa = deferred_dataref("laminar/B747/autopilot/navadata/fpa", "number")
B747DR_ap_vb = deferred_dataref("laminar/B747/autopilot/navadata/vb", "number")

B747DR_ap_FMA_autothrottle_mode_box_status =
	deferred_dataref("laminar/B747/autopilot/FMA/autothrottle/mode_box_status", "number")
B747DR_ap_roll_mode_box_status = deferred_dataref("laminar/B747/autopilot/FMA/roll/mode_box_status", "number")
B747DR_ap_pitch_mode_box_status = deferred_dataref("laminar/B747/autopilot/FMA/pitch/mode_box_status", "number")
B747DR_ap_ATT     	                = deferred_dataref("laminar/B747/autopilot/att_rate", "number")
B747DR_ap_FMA_autothrottle_mode = deferred_dataref("laminar/B747/autopilot/FMA/autothrottle_mode", "number")
--[[
    0 = NONE
    1 = HOLD
    2 = IDLE
    3 = SPD
    4 = THR
    5 = THR REF
--]]
B747DR_ap_FMA_armed_roll_mode = deferred_dataref("laminar/B747/autopilot/FMA/armed_roll_mode", "number")
--[[
    0 = NONE
    1 = TOGA
    2 = LNAV
    3 = LOC
    4 = ROLLOUT
    5 = ATT
    6 = HDG SEL
    7 = HDG HOLD
--]]
B747DR_ap_FMA_active_roll_mode = deferred_dataref("laminar/B747/autopilot/FMA/active_roll_mode", "number")
--[[
    0 = NONE
    1 = TOGA
    2 = LNAV
    3 = LOC
    4 = ROLLOUT
    5 = ATT
    6 = HDG SEL
    7 = HDG HOLD
--]]
B747DR_ap_FMA_armed_pitch_mode = deferred_dataref("laminar/B747/autopilot/FMA/armed_pitch_mode", "number")
--[[
    0 = NONE
    1 = TOGA
    2 = G/S
    3 = FLARE
    4 = VNAV
    7 = V/S
    8 = FLCH SPD
    9 = ALT
--]]
B747DR_ap_FMA_active_pitch_mode = deferred_dataref("laminar/B747/autopilot/FMA/active_pitch_mode", "number")
--[[
    0 = NONE
    1 = TOGA
    2 = G/S
    3 = FLARE
    4 = VNAV SPD
    5 = VNAV ALT
    6 = VNAV PATH
    7 = V/S
    8 = FLCH SPD
    9 = ALT
--]]
B747DR_ap_AFDS_mode_box_status_pilot = deferred_dataref("laminar/B747/autopilot/AFDS/mode_box_status_pilot", "number")
B747DR_ap_AFDS_mode_box_status_copilot =
	deferred_dataref("laminar/B747/autopilot/AFDS/mode_box_status_copilot", "number")
B747DR_ap_AFDS_mode_box2_status_pilot = deferred_dataref("laminar/B747/autopilot/AFDS/mode_box2_status_pilot", "number")
B747DR_ap_AFDS_mode_box2_status_copilot =
	deferred_dataref("laminar/B747/autopilot/AFDS/mode_box2_status_copilot", "number")

B747DR_ap_AFDS_status_annun_pilot = deferred_dataref("laminar/B747/autopilot/AFDS/status_annun_pilot", "number")
B747DR_ap_AFDS_status_annun_copilot = deferred_dataref("laminar/B747/autopilot/AFDS/status_annun_copilot", "number")
--[[
    0 = NONE
    1 = FD
    2 = CMD
    3 = LAND 2
    4 = LAND 3
    5 = NO AUTOLAND
--]]
--Marauder28
B747DR_ref_thr_limit_mode = deferred_dataref("laminar/B747/engines/ref_thr_limit_mode", "string")
--[[
    ["NONE"]
    ["TO"]
    ["TO 1"]
    ["TO 2"]
    ["D-TO"]
    ["D-TO 1"]
    ["D-TO 2"]
    ["CLB"]
    ["CLB 1"]
    ["CLB 2"]
    ["CRZ"]
    ["CON"]
    ["GA"]
]]
-- Holds all SimConfig options
B747DR_simconfig_data = deferred_dataref("laminar/B747/simconfig", "string")
B747DR_newsimconfig_data = deferred_dataref("laminar/B747/newsimconfig", "number")
--Simulator Config Options
simConfigData = {}

--Marauder28
if string.len(B747DR_simconfig_data) > 1 then
	simConfigData["data"] = json.decode(B747DR_simconfig_data)
end
--Marauder28

--Marauder28

--*************************************************************************************--
--** 				       READ-WRITE CUSTOM DATAREF HANDLERS     	        	     **--
--*************************************************************************************--

--*************************************************************************************--
--** 				       CREATE READ-WRITE CUSTOM DATAREFS                         **--
--*************************************************************************************--

--*************************************************************************************--
--** 				             CUSTOM COMMAND HANDLERS            			     **--
--*************************************************************************************--
function B747_animate_value(current_value, target, min, max, speed)
	local fps_factor = math.min(0.1, speed * SIM_PERIOD)

	if target >= (max - 0.001) and current_value >= (max - 0.01) then
		return max
	elseif target <= (min + 0.001) and current_value <= (min + 0.01) then
		return min
	else
		return current_value + ((target - current_value) * fps_factor)
	end
end
function isATEnabled()
	if B747DR_toggle_switch_position[29] == 1 and B747DR_autothrottle_fail == 0 then return true end
	return false
end
dofile("B747.70.xt.autopilot.vnav.lua")

-- the FCCs' mode logic (6-3 step 1a; notes/ATA-22.md §10): the engage
-- state, AUTOPILOT DISC, the F/Ds and the default modes. The other modes
-- are still the code below; the defaults asked for go to it
dofile("B747.70.afds_model.lua")
B747DR_ap_engine_type = find_dataref("laminar/B747/engines/type")
local afds = B747_afds_model.new()
-- the roll laws (step 2a; notes/ATA-22.md §16): the command the A/P flies
-- (the hydraulics module's servo law reads it) and the F/Ds show; without
-- a law there the old law. ROLLOUT's rudder (step 4c) and runway align's
-- (step 4d): the pedals' ratio the A/P adds with more than one channel (the
-- hydraulics module: the rudder and the nose wheel steering, FCOM p.659)
dofile("B747.70.afds_roll_model.lua")
local afdsRoll = B747_afds_roll_model.new()
local afdsRollIn = B747_afds_roll_model.inputs()
local afdsRollEngaged = false   -- (2026-11-24 review AFDS-5) an A/P channel engaged at the last roll law
B747DR_ap_roll_cmd = find_dataref("laminar/B747/autopilot/roll_cmd")
B747DR_ap_roll_law = find_dataref("laminar/B747/autopilot/roll_law")
B747DR_ap_roll_valid = find_dataref("laminar/B747/autopilot/roll_valid")
B747DR_ap_rudder_cmd = find_dataref("laminar/B747/autopilot/rudder_cmd")
-- (2026-11-13) the TAS: its FCC's ADC's (B747_afds_tas); before, X-Plane's
-- Captain's TAS gauge (sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot)
-- the pitch laws (steps 3a and 3b; notes/ATA-22.md §18, §19): the command
-- the A/P flies (the hydraulics module's servo law reads it) and the F/Ds
-- show; without a law there (G/S, FLARE) the old law
dofile("B747.70.afds_pitch_model.lua")
local afdsPitch = B747_afds_pitch_model.new()
local afdsPitchEngaged = false   -- (2026-11-12 review AFDS-5) an A/P channel engaged at the last pitch law
local afdsPitchIn = B747_afds_pitch_model.inputs()
B747DR_ap_pitch_cmd = find_dataref("laminar/B747/autopilot/pitch_cmd")
B747DR_ap_pitch_law = find_dataref("laminar/B747/autopilot/pitch_law")
B747DR_ap_pitch_target = find_dataref("laminar/B747/autopilot/pitch_target")
simDR_afds_pitch = find_dataref("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot")
-- (2026-11-13) the IRU's inertial V/S (fpm; ATA22 p.344, p.346): X-Plane's
-- velocity up at the airplane, its local frame's (OpenGL: y up at the
-- frame's origin) y velocity with the horizontal velocity along the
-- earth's curve from the origin to the airplane (the up vector there
-- (x/R, 1, z/R) to first order). local_vy alone was off by the ground
-- speed times the distance over the earth's radius (X-Plane: -234 fpm
-- against the VVI's -58 at 48 km from the origin and 150 m/s; this -48).
-- Before, X-Plane's sim/flightmodel/position/vh_ind_fpm, which follows
-- the Captain's static system: with that port blocked it read 0 while
-- the airplane went down at 6,000 fpm, and ALT's capture never pitched
-- up (s318). Estimate: the IRUs' baro-inertial loop (their vertical
-- channel damped by an ADC's altitude) not modelled
simDR_afds_vy = find_dataref("sim/flightmodel/position/local_vy")
simDR_afds_vx = find_dataref("sim/flightmodel/position/local_vx")
simDR_afds_vz = find_dataref("sim/flightmodel/position/local_vz")
simDR_afds_px = find_dataref("sim/flightmodel/position/local_x")
simDR_afds_pz = find_dataref("sim/flightmodel/position/local_z")
local AFDS_EARTH_R = 6371000
function B747_afds_ivs()
	return (simDR_afds_vy + (simDR_afds_vx * simDR_afds_px + simDR_afds_vz * simDR_afds_pz) / AFDS_EARTH_R) * 196.850394
end
-- the ALT law's gain by the lift coefficient (2026-11-07, notes/ATA-22.md
-- §53): the dynamic pressure (Pa; X-Plane's "Ambient Q", labelled psf in
-- DataRefs.txt but 10,128 Pa at 250 kt and 9,000 ft) and the gross weight
simDR_afds_q = find_dataref("sim/flightmodel/misc/Qstatic")
simDR_afds_weight = find_dataref("sim/flightmodel/weight/m_total")
-- the speed laws' (step 3b): the minimum maneuvering and the maximum speeds
-- (the speed tape's, for the FMC's of FCOM p.675), the PLI (valid when the
-- PFDs show it: estimate), GPWS's windshear
B747DR_afds_vminm = find_dataref("laminar/B747/airspeed/Vminm")
-- (2026-11-13) the minimum maneuvering speed the FMC supplies the AFDS and
-- the A/T (FCOM p.675) from the first flap retraction after takeoff, as
-- the PFD shows its band (FCOM p.973: laminar/B747/pfd/show_mins); none in
-- the FMC's driftdown (FCOM p.675: no speed protection with an engine
-- failure above the maximum engine-out altitude). Before, the speed
-- always: at 350.7 t with flaps 20 at 30 degrees C the takeoff's target
-- was held at its 182 kt + 5, over V2 160 (and over V2 to V2 + 10 with an
-- engine out: ATA22 p.264) (s326)
B747DR_afds_show_mins = find_dataref("laminar/B747/pfd/show_mins")
local function afds_vmin()
	if B747DR_ap_fvn_dd > 0.5 or B747DR_afds_show_mins < 0.5 then return 0 end
	return B747DR_afds_vminm > 0 and B747DR_afds_vminm or 0
end
B747DR_afds_vmax = find_dataref("laminar/B747/airspeed/Vmax")
-- the FMC's VNAV (6-1/6-2 step 9c; the FMS module's: notes/
-- ATA-34-61-FMC.md §56-57): valid, the phase (1 climb, 2 cruise, 3
-- descent), the sub-mode asked for (1 SPD, 2 PTH), the target speed, the
-- FMC altitude, PTH's vertical speed, the path's deviation, the A/T mode
B747DR_ap_fvn_valid = find_dataref("laminar/B747/fms/vnav/valid")
B747DR_ap_fvn_phase = find_dataref("laminar/B747/fms/vnav/phase")
B747DR_ap_fvn_mode = find_dataref("laminar/B747/fms/vnav/mode")
B747DR_ap_fvn_cas = find_dataref("laminar/B747/fms/vnav/cas")
B747DR_ap_fvn_mach = find_dataref("laminar/B747/fms/vnav/mach")
B747DR_ap_fvn_mach_mode = find_dataref("laminar/B747/fms/vnav/mach_mode")
B747DR_ap_fvn_alt = find_dataref("laminar/B747/fms/vnav/alt")
B747DR_ap_fvn_vs = find_dataref("laminar/B747/fms/vnav/vs")
B747DR_ap_fvn_path_dev = find_dataref("laminar/B747/fms/vnav/path_dev")
B747DR_ap_fvn_at = find_dataref("laminar/B747/fms/vnav/at")
-- (step 9e1) the FMC's descent message: 1 THRUST REQUIRED, 2 DRAG REQUIRED
B747DR_ap_fvn_msg = find_dataref("laminar/B747/fms/vnav/msg")
B747DR_ap_fvn_perf = find_dataref("laminar/B747/fms/vnav/perf")
-- (step 9h4b) the FMC's engine-out driftdown (1): THR without its HOLD
B747DR_ap_fvn_dd = find_dataref("laminar/B747/fms/vnav/dd")
-- (step 9i) VNAV's engage and sub-modes (B747.70.vnav_mode_model.lua;
-- notes/ATA-34-61-FMC.md §150): the FMC on approach, its cruise kept by the
-- MCP altitude past the T/D
dofile("B747.70.vnav_mode_model.lua")
B747DR_ap_fvn_on_app = find_dataref("laminar/B747/fms/vnav/on_app")
B747DR_ap_fvn_td_hold = find_dataref("laminar/B747/fms/vnav/td_hold")
-- (2026-12-18) the FMC altitude a holding pattern's level in the descent
B747DR_ap_fvn_hold_lvl = find_dataref("laminar/B747/fms/vnav/hold_lvl")
local vnavMode = B747_vnav_mode_model.new()
local vnavModeIn = {}
-- (step 9d1) the MCP altitude selector's pushes, counted
B747DR_ap_alt_sel_pushes = deferred_dataref("laminar/B747/autopilot/alt_sel_pushes", "number")
-- (step 9g1) the THR switch's pushes, counted for the FMC's thrust limit
-- (CLB after the takeoff or a go-around: FCOM p.642)
B747DR_ap_thr_pushes = deferred_dataref("laminar/B747/autopilot/thr_pushes", "number")
-- (step 9d3) speed intervention for the FMC (B747_ap_ias_mach_mode)
B747DR_ap_spd_intervention = deferred_dataref("laminar/B747/autopilot/spd_intervention", "number")
B747DR_afds_pli = find_dataref("laminar/B747/pfd/pli")
B747DR_afds_pli_show = find_dataref("laminar/B747/pfd/pli_show")
B747DR_afds_windshear = find_dataref("laminar/B747/gpws/windshear")
-- the speed laws' reference: the IAS/MACH window's when open (a Mach's
-- knots: X-Plane's dial), else the old VNAV's (X-Plane's dial)
local function afds_speed_ref()
	if B747DR_ap_ias_mach_window_open == 1 and simDR_autopilot_airspeed_is_mach == 0 then return B747DR_ap_ias_dial_value end
	return simDR_autopilot_airspeed_kts
end
-- VNAV's speed (step 9c): the FMC's target speed on the speed dial while
-- VNAV is engaged with the IAS/MACH window shut (FCOM p.645), a Mach as
-- Mach x 100 with the dial in Mach (B747_ap_ias_mach_mode puts the dial on
-- X-Plane's, the speed laws' and the A/T's reference, and the speed bug);
-- the units changed as the old VNAV changed them (a quarter second). The
-- ND's VNAV path pointer from the FMC's path in the descent (FCOM p.1149:
-- the panel's after_tod and flight_path_error). Before, the old VNAV's
-- (B747_vnav_speed, setDescentVSpeed)
local function afds_fmc_vnav()
	local des = B747DR_ap_fvn_valid == 1 and B747DR_ap_fvn_phase == 3
	local td = des and 1 or 0
	if B747DR_ap_inDescent ~= td then B747DR_ap_inDescent = td end
	B747BR_fpe = des and B747DR_ap_fvn_path_dev or 0
	if afds.pitch ~= "VNAV" or B747DR_ap_ias_mach_window_open == 1 or B747DR_switchingIASMode ~= 0 then return end
	if getVNAVState("manualVNAVspd") == 1 then return end
	local mach = B747DR_ap_fvn_mach_mode == 1
	local v = mach and math.floor(B747DR_ap_fvn_mach * 1000 + 0.5) / 10 or math.floor(B747DR_ap_fvn_cas + 0.5)
	if v <= 0 then return end
	if mach ~= (simDR_autopilot_airspeed_is_mach == 1) then
		simDR_autopilot_airspeed_is_mach = mach and 1 or 0
		B747DR_switchingIASMode = 1
		run_after_time(B747_updateIAS, 0.25)
	end
	if B747DR_ap_ias_dial_value ~= v then B747DR_ap_ias_dial_value = v end
end
-- G/S's inputs to the pitch laws (step 3c): NAV 1's glide slope deviation
-- (X-Plane's dots: plus above the beam), both receivers' glide slope with
-- no flag, the radio altitude, the ground speed, the inertial vertical
-- speed (the capture's too)
simDR_afds_gs_dots_nav1 = find_dataref("sim/cockpit2/radios/indicators/nav1_vdef_dots_pilot")
-- the gear altitude (step 4b; ATA22 p.346: the radio altitude, the pitch
-- and the antenna's distance to the gear): X-Plane's radio altitude reads
-- AFDS_RA_ZERO ft and AFDS_RA_ARM ft x sin pitch as the main gear touches
-- (estimate: a line through s114's four touchdowns, 3.12 ft at 5.0
-- degrees to 3.48 at 7.0; s109's lift-off, 3 ft at 3.1, on it)
local AFDS_RA_ZERO, AFDS_RA_ARM = 2.3, 10
local function afds_gear_alt()
	return simDR_radarAlt1 - AFDS_RA_ZERO - AFDS_RA_ARM * math.sin(math.rad(simDR_afds_pitch))
end
-- (2026-12-15, the user's 「ILS に進む」) the ILS receivers' coverage (the
-- nav module's B747.34.xt.ils.lua; notes/ATA-34.md §26), per X-Plane
-- receiver (0 NAV 1, 1 NAV 2): no localizer or no glide slope here whatever
-- X-Plane shows, the localizer needle full scale (-1, 1) without X-Plane's
-- signal; 0 (before the nav module writes them) leaves X-Plane's. Read all
-- once a frame (afds_sensors: another plugin's, a read gives the value
-- fetched at the read before); a frame late, X-Plane's signals read with them
B747DR_afds_ils_loc_lost = find_dataref("laminar/B747/ils/rx/loc_lost")
B747DR_afds_ils_loc_full = find_dataref("laminar/B747/ils/rx/loc_full")
B747DR_afds_ils_gs_lost = find_dataref("laminar/B747/ils/rx/gs_lost")
local afdsIlsRx = {loc_lost = {0, 0}, loc_full = {0, 0}, gs_lost = {0, 0}}
local function afds_ils_rx_read()
	local r = afdsIlsRx
	for n = 0, 1 do
		r.loc_lost[n + 1] = B747DR_afds_ils_loc_lost[n]
		r.loc_full[n + 1] = B747DR_afds_ils_loc_full[n]
		r.gs_lost[n + 1] = B747DR_afds_ils_gs_lost[n]
	end
end
-- receiver n's localizer: valid, and its deviation (X-Plane's dots, or the
-- full scale's 2.5)
local function afds_loc_rx(n)
	local r = afdsIlsRx
	local full = r.loc_full[n + 1]
	if full > 0.5 then return true, 2.5 end
	if full < -0.5 then return true, -2.5 end
	local sig = n == 0 and simDR_hsi_nav1_horizontal_signal or simDR_hsi_nav2_horizontal_signal
	return sig == 1 and r.loc_lost[n + 1] < 0.5, n == 0 and simDR_hsi_ldef_dots_nav1 or simDR_hsi_ldef_dots_nav2
end
-- receiver n's glide slope: valid
local function afds_gs_rx(n)
	local v, f = simDR_hsi_nav1_vertical_signal, simDR_nav1_gs_flag
	if n == 1 then v, f = simDR_hsi_nav2_vertical_signal, simDR_nav2_gs_flag end
	return v == 1 and f == 0 and afdsIlsRx.gs_lost[n + 1] < 0.5
end
local function afds_gs_inputs(p)
	p.gs_dots = simDR_afds_gs_dots_nav1
	p.gs_valid = afds_gs_rx(0) and afds_gs_rx(1)
	p.ra = simDR_radarAlt1
	p.gs = simDR_groundspeed * 1.94384
	p.vs = B747_afds_ivs()
	-- FLARE and NOSE LETDOWN (step 4b)
	p.gear_alt = afds_gear_alt()
	p.letdown = afds.letdown
end
-- the pitch laws' inputs: the attitude, the inertial vertical speed (ATA22
-- p.344), the TAS, the altitude, the MCP's V/S, VNAV's law and its target;
-- the speed laws' (step 3b): the IAS, the reference
-- (T/O's V2 and G/A's MCP speed too), the speed protection, the PLI, the
-- flaps, a windshear; G/S's (step 3c)
local function afds_pitch_inputs(p)
	p.pitch = simDR_afds_pitch
	p.vs = B747_afds_ivs()
	p.q, p.weight = simDR_afds_q, simDR_afds_weight
	-- (2026-12-18) the bank, from the attitude's source: the angle of
	-- attack's change in a roll (B747.70.afds_pitch_model.lua's CL_ALPHA)
	p.bank = simDR_AHARS_roll_deg_pilot
	p.tas = B747_afds_tas()
	p.alt = B747_afds_alt()
	-- (2026-12-18) V/S 000's level, the ADC's as it is (B747_afds_adc_alt)
	p.adc_alt = B747_afds_adc_alt()
	p.vs_sel = simDR_autopilot_vs_fpm
	-- VNAV's law (the FMC's step 9i: B747.70.vnav_mode_model.lua's, made
	-- once a frame by afds_vnav_mode after the AFDS model): VNAV SPD on the
	-- speed law at the FMC's target speed (the speed dial: afds_fmc_vnav),
	-- VNAV PTH on the V/S law (the descent's path, the cruise descent) or
	-- the ALT law (the cruise; the levels: VNAV ALT, the FMC altitude
	-- captured); before, here (afds_vnav_level, steps 9a-9e)
	local vo = vnavMode.out
	p.vnav_law, p.vnav_vs, p.vnav_alt = vo.law or nil, vo.law_vs, vo.law_alt
	local ref = afds_speed_ref()
	p.ias = simDR_ind_airspeed_kts_pilot
	p.spd_sel = ref
	-- (2026-11-12; notes/ATA-22.md §62) the speed law's way, for its
	-- near-level path (B747.70.afds_pitch_model.lua's SPD_LEVEL_FPM): VNAV
	-- SPD's the FMC's (the VNAV mode model's: the climb up, its descents
	-- down), in the FMC's driftdown at its least rate of descent (the FMC's
	-- V/S there: FCOM p.1268, slowing to the E/O speed the rate of descent
	-- decreases to a minimum of 300 fpm); FLCH's to the MCP altitude it
	-- captures (the capture's own: set 3 s after the knob)
	local way, way_fpm = 0, nil
	if afds.pitch == "VNAV" then
		way = vo.way or 0
		if way < 0 and B747DR_ap_fvn_dd > 0.5 and B747DR_ap_fvn_vs < 0 then way_fpm = -B747DR_ap_fvn_vs end
	elseif afds.pitch == "FLCH" then
		local d = simDR_autopilot_altitude_ft - B747_afds_alt()
		way = d > 0 and 1 or (d < 0 and -1 or 0)
	end
	p.way, p.way_fpm = way, way_fpm
	p.mcp_ias = ref
	-- (2026-11-13) none in the FMC's driftdown (FCOM p.675; VNAV flies E/O
	-- LRC SPD, p.1268), none before the first flap retraction after
	-- takeoff (FCOM p.973): afds_vmin
	p.v_min = afds_vmin()
	p.v_max = B747DR_afds_vmax
	p.pli = B747DR_afds_pli_show > 0.5 and B747DR_afds_pli or nil
	p.flaps_up = simDR_flap_ratio_control < 0.01
	p.windshear = B747DR_afds_windshear > 0.5
	-- (2026-11-13; the 2026-11-12 review AFDS-3, B3) the speed laws' rate in
	-- the air's gusts (the pitch model's GUST_TAU): the inertial acceleration
	-- along the air path (kt/s, the A/T's path_accel), X-Plane's time
	-- acceleration
	p.accel_in = B747_at_model.path_accel(simDR_at_acc_x, simDR_at_acc_y, simDR_at_acc_z,
		simDR_at_vel_x, simDR_at_vel_y, simDR_at_vel_z, simDR_at_wind_x, simDR_at_wind_y, simDR_at_wind_z)
	p.time_accel = simDR_at_sim_speed > 1
	-- (the FMC's step 9h3b) an engine inoperative (the engines' signal:
	-- B747.40.engine_start_model.lua) for T/O's and G/A's speeds
	local eo = false
	for e = 0, 3 do
		if B747DR_at_eng_inop[e] > 0.5 then eo = true end
	end
	p.eo = eo
	afds_gs_inputs(p)
end
-- the magnetic track (LOC and G/S capture within 120 and 80 degrees of the
-- localizer course: 6-3 step 1d)
simDR_afds_track_mag = find_dataref("sim/cockpit2/gauges/indicators/ground_track_mag_pilot")
local afdsIn = {fd = {L = false, R = false}, hyd = {0, 0, 0}}
-- the autoland status's redundancy (step 4a; ATA22 p.256): the FCCs'
-- power (L AC 3 and DC 3, C AC 1 and DC 1, R AC 2 and DC 2: ATA22 p.191,
-- p.304), the autoland sensors: the IRUs, the radio altimeters and the ILS
-- receivers valid (X-Plane has two: ILS C as L, an estimate), their glide
-- slope only until FLARE (G/S ends there: ATA22 p.342; X-Plane flags it in
-- the last feet, and LAND 3 went to NO AUTOLAND before the touchdown:
-- step 4c); the channels armed for multi-channel (their CMD lights)
B747DR_afds_bus_ac = find_dataref("laminar/B747/electrical/bus/ac")
B747DR_afds_bus_dc = find_dataref("laminar/B747/electrical/bus/dc")
B747DR_afds_irs_nav_valid = find_dataref("laminar/B747/irs/nav_valid")
B747DR_afds_ra_valid = find_dataref("laminar/B747/ra/valid")
B747DR_ap_cmd_armed = deferred_dataref("laminar/B747/autopilot/cmd_armed", "array[3]")
-- the engage interlocks (step 5a; ATA22 p.302-322): each FCC powered (its
-- AC and DC bus), the MCP (DC 3 or DC 2: p.191, p.209), the 28V DC STBY
-- bus (the battery bus: p.190), the inner loop sensors (the IRUs' attitude,
-- the ADCs), each SRM's autotrim valid (B747.45.xt.srm.lua), the control
-- wheel (degrees, the captain's)
B747DR_afds_bus_bat = find_dataref("laminar/B747/electrical/bus/bat_main")
B747DR_afds_irs_att_valid = find_dataref("laminar/B747/irs/att_valid")
B747DR_afds_adc_valid = find_dataref("laminar/B747/airdata/valid")
B747DR_afds_autotrim_valid = find_dataref("laminar/B747/flt_ctrls/stab_trim/autotrim_valid")
B747DR_afds_wheel = find_dataref("laminar/B747/cablecontrols/wheel")
-- (ELEC-18: BCU 2's BUS ISOLATED, B747.03.xt.elec_buses.lua; the request
-- out, afds_sync)
B747DR_afds_bus_isolated = find_dataref("laminar/B747/electrical/bus_isolated")
B747DR_ap_bus_isolate_req = find_dataref("laminar/B747/autopilot/bus_isolate_req")
-- (N19-FAIL-01) the failure window's FCC L, C, R and FCC SERVO L, C, R
-- (init B747.70.autopilot): each makes its channel invalid (the AFDS model)
B747DR_afds_fail_fcc = find_dataref("laminar/B747/autopilot/fail/fcc")
B747DR_afds_fail_servo = find_dataref("laminar/B747/autopilot/fail/servo")
local AFDS_FCC_BUS = {2, 0, 1}
local afdsFcc = {L = false, C = false, R = false}
local afdsFccFail = {L = false, C = false, R = false}
local afdsServoFail = {L = false, C = false, R = false}
local afdsTrim = {L = false, R = false}
-- the FCCs powered (L, C, R as AFDS_FCC_BUS): how many
local function afds_power()
	local n = 0
	for k, ch in ipairs(B747_afds_model.CHANNELS) do
		local i = AFDS_FCC_BUS[k]
		afdsFcc[ch] = B747DR_afds_bus_ac[i] > 0.5 and B747DR_afds_bus_dc[i] > 0.5
		if afdsFcc[ch] then n = n + 1 end
	end
	return n
end
local function afds_interlocks(inp)
	inp.fcc = afdsFcc
	for k, ch in ipairs(B747_afds_model.CHANNELS) do
		afdsFccFail[ch] = B747DR_afds_fail_fcc[k - 1] > 0.5
		afdsServoFail[ch] = B747DR_afds_fail_servo[k - 1] > 0.5
	end
	inp.fcc_fail, inp.servo_fail = afdsFccFail, afdsServoFail
	inp.mcp = B747DR_afds_bus_dc[2] > 0.5 or B747DR_afds_bus_dc[1] > 0.5
	inp.stby = B747DR_afds_bus_bat > 0.5
	local iru, adc = 0, 0
	for i = 0, 2 do
		if B747DR_afds_irs_att_valid[i] > 0.5 then iru = iru + 1 end
		if B747DR_afds_adc_valid[i] > 0.5 then adc = adc + 1 end
	end
	inp.iru, inp.adc = iru, adc
	afdsTrim.L = B747DR_afds_autotrim_valid[0] > 0.5
	afdsTrim.R = B747DR_afds_autotrim_valid[1] > 0.5
	inp.trim = afdsTrim
	inp.wheel = B747DR_afds_wheel
	inp.bus_isolated = B747DR_afds_bus_isolated > 0.5
end
-- the autoland capability (step 5b; ATA22 p.384): the channels valid, the
-- FCCs' power, the IRUs (NAV), the radio altimeters, the ILS receivers
-- (X-Plane's failures, not the signal: NAV 1 as L and C, NAV 2 as R, the
-- localizer's and glide slope's failures all three), the SRMs (their
-- validity: B747.45.xt.srm.lua), the FCUs (their failures)
simDR_afds_fail_nav1 = find_dataref("sim/operation/failures/rel_nav1")
simDR_afds_fail_nav2 = find_dataref("sim/operation/failures/rel_nav2")
simDR_afds_fail_loc = find_dataref("sim/operation/failures/rel_loc")
simDR_afds_fail_gs = find_dataref("sim/operation/failures/rel_gls")
B747DR_afds_srm_valid = find_dataref("laminar/B747/flt_ctrls/stab_trim/srm_valid")
B747DR_afds_fcu_fail = find_dataref("laminar/B747/flt_ctrls/fail/fcu")
-- (2026-12-16) the ILS antenna relays not where they are told (L, C, R: the
-- navigation module's B747.34.xt.ils.lua, another plugin's, read every
-- frame), for the FCCs' antenna switch monitors (the AFDS model's
-- M.GS_ANT_RA note; ATA22 p.214, p.216)
B747DR_afds_ils_loc_disagree = find_dataref("laminar/B747/ils/ant/loc_disagree")
B747DR_afds_ils_gs_disagree = find_dataref("laminar/B747/ils/ant/gs_disagree")
local AFDS_XP_FAILED = 6
local afdsCap = {}
local afdsLocAnt, afdsGsAnt = {false, false, false}, {false, false, false}
local function afds_cap(inp)
	local c = afdsCap
	local n = 0
	for _, ch in ipairs(B747_afds_model.CHANNELS) do
		if B747_afds_model.valid(ch, inp) then n = n + 1 end
	end
	c.channels, c.power = n, inp.power
	local iru, ra, fcu = 0, 0, 0
	for i = 0, 2 do
		if B747DR_afds_irs_nav_valid[i] > 0.5 then iru = iru + 1 end
		if B747DR_afds_ra_valid[i] > 0.5 then ra = ra + 1 end
		if B747DR_afds_fcu_fail[i] < 0.5 then fcu = fcu + 1 end
	end
	c.iru, c.ra, c.fcu = iru, ra, fcu
	local ils = 0
	if simDR_afds_fail_loc ~= AFDS_XP_FAILED and simDR_afds_fail_gs ~= AFDS_XP_FAILED then
		ils = (simDR_afds_fail_nav1 ~= AFDS_XP_FAILED and 2 or 0) + (simDR_afds_fail_nav2 ~= AFDS_XP_FAILED and 1 or 0)
	end
	c.ils = ils
	c.srm = (B747DR_afds_srm_valid[0] > 0.5 and 1 or 0) + (B747DR_afds_srm_valid[1] > 0.5 and 1 or 0)
	inp.cap = c
	for i = 0, 2 do
		afdsLocAnt[i + 1] = B747DR_afds_ils_loc_disagree[i] > 0.5
		afdsGsAnt[i + 1] = B747DR_afds_ils_gs_disagree[i] > 0.5
	end
	inp.loc_ant, inp.gs_ant = afdsLocAnt, afdsGsAnt
end
-- the mode failures (step 5c; ATA22 p.382): the ILS receivers with a
-- localizer and with a glide slope (a signal and not failed: NAV 1 as L and
-- C, NAV 2 as R), the radio altimeters and IRUs at NAV (afds_cap's), the
-- IRUs with a heading, both pilots' selected ADCs, the pitch, NAV 1's
-- frequency; out, the FMA's amber lines and the F/Ds' command bars
B747DR_afds_irs_hdg_valid = find_dataref("laminar/B747/irs/hdg_valid")
B747DR_afds_adc_valid_capt = find_dataref("laminar/B747/airdata/valid_capt")
B747DR_afds_adc_valid_fo = find_dataref("laminar/B747/airdata/valid_fo")
B747DR_ap_FMA_roll_fail = find_dataref("laminar/B747/autopilot/FMA/roll_fail")
B747DR_ap_FMA_pitch_fail = find_dataref("laminar/B747/autopilot/FMA/pitch_fail")
B747DR_ap_fd_roll_bar = find_dataref("laminar/B747/autopilot/fd/roll_bar")
B747DR_ap_fd_pitch_bar = find_dataref("laminar/B747/autopilot/fd/pitch_bar")
-- ILS TUNE INHIBIT and RA TEST INHIBIT (step 5d): a localizer alive, the
-- heading against NAV 1's course, the ground speed; out, the inhibits
B747DR_ap_ils_tune_inhibit = find_dataref("laminar/B747/autopilot/ils_tune_inhibit")
B747DR_ap_ra_test_inhibit = find_dataref("laminar/B747/autopilot/ra_test_inhibit")
local function afds_mode_inputs(inp)
	local loc_ok = simDR_afds_fail_loc ~= AFDS_XP_FAILED
	local gs_ok = simDR_afds_fail_gs ~= AFDS_XP_FAILED
	local nav1, nav2 = simDR_afds_fail_nav1 ~= AFDS_XP_FAILED, simDR_afds_fail_nav2 ~= AFDS_XP_FAILED
	local loc1 = loc_ok and nav1 and (afds_loc_rx(0))
	local loc2 = loc_ok and nav2 and (afds_loc_rx(1))
	inp.loc_rx = (loc1 and 2 or 0) + (loc2 and 1 or 0)
	local gs1 = gs_ok and nav1 and afds_gs_rx(0)
	local gs2 = gs_ok and nav2 and afds_gs_rx(1)
	inp.gs_rx = (gs1 and 2 or 0) + (gs2 and 1 or 0)
	inp.ra_n, inp.iru_nav = afdsCap.ra, afdsCap.iru
	local hdg = 0
	for i = 0, 2 do
		if B747DR_afds_irs_hdg_valid[i] > 0.5 then hdg = hdg + 1 end
	end
	inp.iru_hdg = hdg
	inp.adc_sel = B747DR_afds_adc_valid_capt > 0.5 and B747DR_afds_adc_valid_fo > 0.5
	inp.pitch_att = simDR_afds_pitch
	inp.ils_freq = simDR_nav1Freq
	-- (step 5d)
	inp.loc_alive = loc1 or loc2
	inp.loc_hdg_err = getHeadingDifference(simDR_radio_nav_obs_deg[0], simDR_ap_mag_psi)
	inp.gs_kt = simDR_groundspeed * 1.94384
end
local function afds_sensors()
	local iru, ra = 0, 0
	for i = 0, 2 do
		if B747DR_afds_irs_nav_valid[i] > 0.5 then iru = iru + 1 end
		if B747DR_afds_ra_valid[i] > 0.5 then ra = ra + 1 end
	end
	local gs_used = afds.pitch ~= "FLARE" and not afds.letdown
	afds_ils_rx_read()
	local l = afds_loc_rx(0) and (not gs_used or afds_gs_rx(0))
	local r = afds_loc_rx(1) and (not gs_used or afds_gs_rx(1))
	local ils = (l and 2 or 0) + (r and 1 or 0)
	-- (2026-11-11 review) the ILS's count and the others' too: the AFDS
	-- model confirms the ILS's loss for the autoland status
	return math.min(iru, ra, ils), ils, math.min(iru, ra)
end
-- LOC's inputs to the roll laws (step 2b): NAV 1's deviation (X-Plane's
-- dots), both receivers' localizer, the course and the track (magnetic),
-- the ground speed, the radio altitude; no LOC in NORM's polar areas
local function afds_loc_inputs(r)
	local valid1, dots1 = afds_loc_rx(0)
	r.loc_dots = dots1
	r.loc_valid = valid1 and (afds_loc_rx(1))
	r.course = simDR_radio_nav_obs_deg[0]
	r.trk_mag = simDR_afds_track_mag
	r.gs = simDR_groundspeed * 1.94384
	r.ra = simDR_radarAlt1
	r.hdg_valid = not (B747DR_ap_hdg_ref_true > 0.5 and B747DR_ap_toggle_sw[30] < 0.5)
end
-- the TO/GA switches (step 1e): the engines module counts their pushes
-- (its command handler, with the A/T's part); the F/Ds shown, a switch ON
-- or TO/GA's display with them OFF (FCOM p.661), for the panel's command
-- bars and the AFDS status
B747DR_ap_toga_pushes = find_dataref("laminar/B747/autopilot/toga_pushes")
B747DR_ap_fd_shown_capt = find_dataref("laminar/B747/autopilot/fd/capt/shown")
B747DR_ap_fd_shown_fo = find_dataref("laminar/B747/autopilot/fd/fo/shown")
local afdsTogaPushes = nil
-- (VNAV's sub-mode in the FMA, VNAV SPD 4, VNAV ALT 5, VNAV PTH 6: the
-- VNAV mode model's, the FMC's step 9i; before, afds_old_vnav_fma here)
-- the A/T (6-4, the FMC's step 9f1; notes/ATA-34-61-FMC.md §58): its
-- engage logic, AUTOTHROT DISC and modes (B747.70.at_model.lua), each
-- frame after the AFDS, the only writer of the A/T's state (before, the
-- old FMA's if chain and the A/T flags written in seven places); the
-- switches' pushes counted for it. The levers are still the EEC's by the
-- mode (step 9f2)
dofile("B747.70.at_model.lua")
simDR_at_rev_deploy = find_dataref("sim/flightmodel2/engines/thrust_reverser_deploy_ratio")
-- (2026-12-16) the reverse thrust levers (B747.01's 3D levers: 0 down, -1
-- full reverse, reverse idle -0.01) for the A/T armed ten seconds after they
-- are down (FCOM p.671)
B747DR_at_rev_lever = find_dataref("laminar/B747/engine/throttle_reversor")
-- (step 9f3) the A/T's power (ATA34_2 p.450): the servo's excitation on
-- the F/O transfer bus (FMC R's too; FMC L the APU standby bus), its drive
-- on DC buses 1 and 2 (either: estimate)
B747DR_at_bus_xfr_fo = find_dataref("laminar/B747/electrical/bus/xfr_fo")
-- (the FMC's step 9h3) the engines inoperative (B747.40.engine_start_model.lua)
B747DR_at_eng_inop = find_dataref("laminar/B747/engines/inop")
-- (step 9f2) the servo's command for the EEC; the thrust and its
-- reference (the EEC's EPR or N1 bugs) for the laws
B747DR_at_servo = deferred_dataref("laminar/B747/autothrottle/servo", "number")
B747DR_at_lever_cmd = deferred_dataref("laminar/B747/autothrottle/lever_cmd", "number")
B747DR_at_TRA = find_dataref("laminar/B747/engines/TRA")
-- (the FMC's step 9h4b) the EEC's full-forward rating (EPR, GE's % N1)
B747DR_at_EPR_max = find_dataref("laminar/B747/engines/display_EPR_max")
B747DR_at_N1_max = find_dataref("laminar/B747/engines/display_N1_max")
simDR_at_EPR_bug = find_dataref("sim/cockpit2/engine/actuators/EPR_target_bug")
simDR_at_N1_bug = find_dataref("sim/cockpit2/engine/actuators/N1_target_bug")
-- (step 9d2) the TAS (m/s) for VNAV's THR's energy's rate at the target
-- speed (the A/T model's target_vs)
simDR_at_tas = find_dataref("sim/flightmodel/position/true_airspeed")
-- (2026-11-10) SPD in the air's gusts (the A/T model's GUST_TAU): the
-- inertial acceleration along the air path (its path_accel), X-Plane's
-- OpenGL acceleration on its velocity less the wind at the airplane (the
-- IRU's flight path acceleration, ATA34_2 p.280)
simDR_at_acc_x = find_dataref("sim/flightmodel/position/local_ax")
simDR_at_acc_y = find_dataref("sim/flightmodel/position/local_ay")
simDR_at_acc_z = find_dataref("sim/flightmodel/position/local_az")
simDR_at_vel_x = find_dataref("sim/flightmodel/position/local_vx")
simDR_at_vel_y = find_dataref("sim/flightmodel/position/local_vy")
simDR_at_vel_z = find_dataref("sim/flightmodel/position/local_vz")
simDR_at_wind_x = find_dataref("sim/weather/aircraft/wind_now_x_msc")
simDR_at_wind_y = find_dataref("sim/weather/aircraft/wind_now_y_msc")
simDR_at_wind_z = find_dataref("sim/weather/aircraft/wind_now_z_msc")
simDR_at_sim_speed = find_dataref("sim/time/sim_speed")     -- (2026-11-11 review) the time acceleration
simDR_at_burning = find_dataref("sim/flightmodel2/engines/engine_is_burning_fuel")   -- (2026-11-12 review AT-7)
-- (2026-10-31) the AFDS's and the A/T's time step at most X-Plane's 0.05 s
-- a frame: below 20 fps X-Plane's time runs slower while SIM_PERIOD stays
-- real time (s145: one long frame stepped the F/D's pitch 2.5 degrees and,
-- in the SRM, the stabilizer at once). (2026-11-12 review D-1) This cap
-- never acts: XTLua's SIM_PERIOD is always 0.02 and its worker ticks on
-- while X-Plane stands still (upstream lua_helpers.cpp, xlua.cpp); the
-- plugins' init.lua now gates the ticks on X-Plane's clock. Kept as a guard
local AFDS_DT_MAX = 0.05
local function afds_dt() return math.min(SIM_PERIOD, AFDS_DT_MAX) end
local atState = B747_at_model.new()
local atIn = {}
local atIas, atAccel = nil, 0
local atPush = {spd = 0, thr = 0, disc = 0, flch = 0}
local atSeen = {spd = 0, thr = 0, disc = 0, flch = 0, toga = nil}
-- the FMC master selector and its FMC working last frame, and the master
-- FMC's failure waiting for the ARM switch (step 11d2)
local atMaster, atMasterOK, atFmcLatch = nil, false, false
local function afds_at()
	local i = atIn
	i.arm = B747DR_ap_autothrottle_armed == 1
	-- the interlocks (ATA34_2 p.644-645): three engines running (FCOM
	-- p.641: off with more than one inoperative; the FMC's step 9h3: the
	-- engines' inoperative, N2 under the ENG FAIL speed; before, N1 over
	-- 15 %, which a windmilling engine can pass), the A/T's fail (the EECs'
	-- ALTN: B747.42.xt.eec_thrust.lua), an FMC and the servo powered (step
	-- 9f3)
	local run = 0
	for e = 0, 3 do
		if B747DR_at_eng_inop[e] < 0.5 then run = run + 1 end
	end
	-- (the F/O transfer bus is FMC R's too: with it an FMC is powered)
	local power = B747DR_at_bus_xfr_fo > 0.5
		and (B747DR_afds_bus_dc[0] > 0.5 or B747DR_afds_bus_dc[1] > 0.5)
	-- the master FMC's thrust management (6-1/6-2 step 11d2; ATA34_2 p.629,
	-- p.633; FCOM p.666): its failure disconnects the A/T, which needs its
	-- ARM switch off and on again with an FMC at work; the FMC master
	-- selector turned disconnects it, again at once (FCOM p.1215)
	local master, masterOK = fmc_master(), fmc_master_ok()
	if atMasterOK and not masterOK then atFmcLatch = true end
	if not i.arm and masterOK then atFmcLatch = false end
	local turned = atMaster ~= nil and master ~= atMaster
	atMaster, atMasterOK = master, masterOK
	i.ok = run >= 3 and B747DR_autothrottle_fail == 0 and power and masterOK and not atFmcLatch and not turned
	i.ground = simDR_onGround == 1
	i.cas, i.ra = simDR_ind_airspeed_kts_pilot, simDR_radarAlt1
	i.flaps_up = simDR_flap_ratio_control < 0.01
	-- the landing flaps (25 or 30: the handle's detents at sixths) for the
	-- THR switch on GA (FCOM p.642)
	i.flaps_landing = simDR_flap_ratio_control >= 5 / 6 - 0.01
	local rev, idle, revLever = false, true, false
	for e = 0, 3 do
		if simDR_at_rev_deploy[e] > 0.01 then rev = true end
		if B747DR_throttle[e] > 0.01 then idle = false end
		-- (2026-12-16) a reverse lever up (at reverse idle or more: half of
		-- its -0.01, estimate)
		if B747DR_at_rev_lever[e] < -0.005 then revLever = true end
	end
	i.reverse, i.lever_idle = rev, idle
	-- (2026-12-16) the A/T armed after the reversers (FCOM p.671): the
	-- levers, and X-Plane's clock for its ten seconds (it stops in a pause)
	i.rev_lever, i.now = revLever, simDRTime
	local lim = B747DR_ref_thr_limit_mode
	i.limit_to = string.find(lim, "TO", 1, true) ~= nil
	i.limit_ga = lim == "GA"
	-- CLB, CLB 1, CLB 2, CRZ or CON (FCOM p.642's list; none: no limit)
	i.limit_ref = lim == "CRZ" or lim == "CON" or string.sub(lim, 1, 3) == "CLB"
	i.pitch = afds.pitch
	i.retard = afds.retard and true or false
	-- VNAV's A/T mode (the FMC's step 9i: the VNAV mode model's, SPD while
	-- levelled: FCOM p.645)
	i.vnav_at, i.vnav_level = vnavMode.out.at, vnavMode.out.level
	-- (step 9d2a) the FMC's phase: THR's HOLD latch gone with a new one;
	-- (step 9h4b) its driftdown: THR again, no HOLD at its rate
	i.vnav_phase = B747DR_ap_fvn_phase
	i.vnav_dd = B747DR_ap_fvn_dd > 0.5
	local n = B747DR_ap_toga_pushes
	i.toga = atSeen.toga ~= nil and n ~= atSeen.toga
	atSeen.toga = n
	-- (2026-11-24, review AFDS-2) the AFDS's TO/GA inhibit after a
	-- touchdown (FCOM p.673) for the A/T's push too
	i.toga_inhibit = afds.inhibit == true
	for _, k in ipairs({"spd", "thr", "disc", "flch"}) do
		i[k] = atPush[k] ~= atSeen[k]
		atSeen[k] = atPush[k]
	end
	B747_at_model.update(atState, i)
	-- the servo (step 9f2): the laws' inputs, the command out. The speed's
	-- acceleration filtered over half a second (estimate; a second before
	-- 2026-11-04: its lag kept SPD's levers swinging at flaps 20 and 170
	-- kt, B747.70.at_model.lua's K_SPD); the thrust the
	-- levers' command, the EEC's TRA (EPR for P&W and RR, N1 for GE: type
	-- 1; the highest), its reference the EEC's bug; the speed laws' target
	-- X-Plane's dial (afds_speed_ref)
	local dt = afds_dt()
	local ias = simDR_ind_airspeed_kts_pilot
	if atIas and dt > 0 then
		atAccel = atAccel + ((ias - atIas) / dt - atAccel) * math.min(1, dt / 0.5)
	end
	atIas = ias
	local n1 = B747DR_ap_engine_type == 1
	-- (2026-11-12 review AT-7) the levers as the A/T sees them: those of the
	-- engines running (estimate: the sources do not say how one lever is
	-- taken; before, the four's mean, so a stopped engine's lever closed
	-- read as the hand 8 degrees off)
	local thr, lev, tmax, levAll, nRun = 0, 0, 0, 0, 0
	for e = 0, 3 do
		thr = math.max(thr, B747DR_at_TRA[e])
		levAll = levAll + B747DR_throttle[e] / 4
		if simDR_at_burning[e] == 1 then lev, nRun = lev + B747DR_throttle[e], nRun + 1 end
		-- (step 9h4b) the full-forward rating, the highest EEC's
		tmax = math.max(tmax, n1 and B747DR_at_N1_max[e] or B747DR_at_EPR_max[e])
	end
	lev = nRun > 0 and lev / nRun or levAll
	i.thrust_max = tmax > (n1 and 10 or 0.5) and tmax or nil
	i.dt, i.ias, i.accel, i.target = dt, ias, atAccel, afds_speed_ref()
	-- (2026-11-10) SPD in the air's gusts: the TAS (kt) and the inertial
	-- acceleration along the air path (kt/s)
	i.tas = simDR_at_tas * 3600 / 1852
	-- (2026-11-13, B5) SPD's gains by the acceleration a unit of lever gives
	-- (B747.70.at_model.lua's lever_accel): the Mach and the gross weight
	i.mach, i.weight = simDR_airspeed_mach, simDR_afds_weight
	-- (2026-11-22) the engine type for the GE's G (lever_accel's GE_K)
	i.engine = B747DR_ap_engine_type
	i.accel_in = B747_at_model.path_accel(simDR_at_acc_x, simDR_at_acc_y, simDR_at_acc_z,
		simDR_at_vel_x, simDR_at_vel_y, simDR_at_vel_z, simDR_at_wind_x, simDR_at_wind_y, simDR_at_wind_z)
	-- (2026-11-11 review) X-Plane's time faster than XTLua's frames (the
	-- time acceleration): no gust complement (B747.70.at_model.lua)
	i.time_accel = simDR_at_sim_speed > 1
	i.v_max = B747DR_afds_vmax > 0 and B747DR_afds_vmax or 365
	-- (2026-11-13) as the pitch's (afds_vmin: FCOM p.675, p.973)
	i.v_min = afds_vmin()
	-- (2026-11-13) the AFDS's altitude and the inertial V/S (B747_afds_alt);
	-- before, X-Plane's Captain's altimeter and VSI
	i.vs, i.alt, i.mcp_alt = B747_afds_ivs(), B747_afds_alt(), B747DR_autopilot_altitude_ft
	-- (step 9d2a) VNAV's THR to the FMC's V/S (the early and the cruise
	-- descent) on the V/S at the target speed, its HOLD on that and the
	-- inertial V/S (the VSI's lag held the levers early)
	i.vnav_vs, i.ivs = B747DR_ap_fvn_vs, B747_afds_ivs()
	local machMode = simDR_autopilot_airspeed_is_mach == 1
	i.evs = B747_at_model.target_vs(atState, B747_afds_ivs(), simDR_at_tas,
		machMode and simDR_airspeed_mach or ias, machMode, dt)
	i.n1, i.thrust = n1, thr
	i.thrust_ref = n1 and simDR_at_N1_bug[0] or simDR_at_EPR_bug[0]
	i.lever = lev
	B747_at_model.servo(atState, i)
	local sv = atState.servo and 1 or 0
	if B747DR_at_servo ~= sv then B747DR_at_servo = sv end
	B747DR_at_lever_cmd = atState.cmd
	local act = atState.engaged and 1 or 0
	if B747DR_autothrottle_active ~= act then B747DR_autothrottle_active = act end
	local fma = B747_at_model.fma(atState)
	if B747DR_ap_FMA_autothrottle_mode ~= fma then B747DR_ap_FMA_autothrottle_mode = fma end
	-- THRUST REQUIRED (step 9f3; FCOM p.1259, p.1434: flag 45, DRindex 44
	-- + 1): VNAV's descent asking the A/T for speed with the A/T off, or the
	-- FMC's slow speed reversion (step 9e1); DRAG REQUIRED (FCOM p.1431:
	-- flag 9, DRindex 8 + 1) the FMC's (step 9e1; before, the old one's:
	-- 10 kt over the dial and gaining with the levers at idle)
	local vnav = afds.pitch == "VNAV"
	local tr = (vnav and ((B747DR_ap_fvn_phase == 3 and B747DR_ap_fvn_at == B747_at_model.SPD
		and not atState.engaged) or B747DR_ap_fvn_msg == 1)) and 1 or 0
	if B747DR_fmc_notifications[45] ~= tr then B747DR_fmc_notifications[45] = tr end
	local dr = (vnav and B747DR_ap_fvn_msg == 2) and 1 or 0
	if B747DR_fmc_notifications[9] ~= dr then B747DR_fmc_notifications[9] = dr end
	-- (TO's state for the old readers: 0.9 its THR REF, 1 its HOLD)
	local to = atState.engaged and (atState.to == "thr" and 0.9 or (atState.to == "hold" and 1)) or 0
	if B747DR_engine_TOGA_mode ~= to then B747DR_engine_TOGA_mode = to end
end
local function afds_inp()
	afdsIn.fd.L = B747DR_toggle_switch_position[23] > 0.5
	afdsIn.fd.R = B747DR_toggle_switch_position[24] > 0.5
	afdsIn.hyd[1], afdsIn.hyd[2], afdsIn.hyd[3] = B747DR_hyd_sys_pressure_1, B747DR_hyd_sys_pressure_2, B747DR_hyd_sys_pressure_3
	afdsIn.bank = simDR_AHARS_roll_deg_pilot
	afdsIn.engine = B747DR_ap_engine_type
	afdsIn.ground = simDR_onGround == 1
	-- TO/GA (step 1e): the flaps up (the handle at UP: estimate, the FCC's
	-- flaps up), the A/T in SPD (T/O's pitch reset: ATA22 p.337)
	afdsIn.flaps_up = simDR_flap_ratio_control < 0.01
	afdsIn.at_spd = B747DR_ap_FMA_autothrottle_mode == 3
	-- the roll (step 1b): the heading HDG HOLD holds (magnetic, as X-Plane's
	-- HDG SEL's target), the FMC's steering
	afdsIn.ra = simDR_radarAlt1
	afdsIn.hdg = simDR_ap_mag_psi
	-- HDG SEL valid (step 2a): no heading in NORM's polar areas (FCOM p.1046)
	afdsIn.hdg_valid = not (B747DR_ap_hdg_ref_true > 0.5 and B747DR_ap_toggle_sw[30] < 0.5)
	-- the master FMC's steering only (step 11d2): LNAV and VNAV fail with it
	-- (the AFDS model's mode failures)
	afdsIn.fmc_ok = fmc_master_ok()
	afdsIn.lnav_valid = B747DR_fms_lnav_valid == 1 and afdsIn.fmc_ok
	-- the autoland status's redundancy (step 4a), the engage interlocks
	-- (step 5a: the FCCs' power after afds_power)
	afdsIn.power = afds_power()
	afdsIn.sensors, afdsIn.ils_n, afdsIn.iru_ra_n = afds_sensors()
	afds_interlocks(afdsIn)
	afds_cap(afdsIn)
	afds_mode_inputs(afdsIn)
	-- FLARE's height (step 4b): the gear altitude, the inertial vertical
	-- speed (the VSI's lags)
	afdsIn.gear_alt = afds_gear_alt()
	afdsIn.ivs = B747_afds_ivs()
	afdsIn.dt = afds_dt()
	-- the approach (step 1d): LOC's capture by the roll laws (step 2b: the
	-- ground speed, the intercept angle and the deviation, ATA22 p.290),
	-- G/S's by the pitch laws (step 3c: the distance from the beam's centre
	-- and its rate, ATA22 p.292; before, under 1.5 dots), the track's angle
	-- to the course
	afds_loc_inputs(afdsRollIn)
	afdsIn.loc_detect = B747_afds_roll_model.loc_capture(afdsRollIn)
	afds_gs_inputs(afdsPitchIn)
	afdsIn.gs_detect = B747_afds_pitch_model.gs_capture(afdsPitchIn)
	afdsIn.course_err = getHeadingDifference(simDR_radio_nav_obs_deg[0], simDR_afds_track_mag)
	-- the pitch (step 1c): the vertical speed, the altitude, the speeds, the
	-- MCP altitude's capture by the pitch laws (step 3a: the 0.05 g level-off;
	-- before, the old window), VNAV's engage (the FMC's step 9i), the old
	-- autoland's FLARE arm
	afdsIn.vs = B747_afds_ivs()
	afdsIn.alt = B747_afds_alt()
	-- (2026-12-18) ALT HOLD's level and the AFDS's other ALTs where the
	-- airplane is, the ADC's as it is (B747_afds_adc_alt)
	afdsIn.adc_alt = B747_afds_adc_alt()
	afdsIn.ias = simDR_ind_airspeed_kts_pilot
	afdsIn.mcp_ias = B747DR_ap_ias_dial_value
	afdsIn.window_open = B747DR_ap_ias_mach_window_open == 1
	afdsIn.fmc_speed = afds.pitch == "VNAV" and simDR_autopilot_airspeed_kts or nil
	afds_pitch_inputs(afdsPitchIn)
	afdsIn.capture = B747_afds_pitch_model.capture(afdsPitchIn, simDR_autopilot_altitude_ft)
	afdsIn.capture_alt = simDR_autopilot_altitude_ft
	-- VNAV engages from its arm on FMC DATA VALID: the FMC's valid, the
	-- master FMC, above 400 ft (the FMC's step 9i: B747.70.vnav_mode_model.
	-- lua's can_engage; ATA22 p.341, ATA34_2 p.621, FCOM p.645); engaged, a
	-- latch (before, step 9c: it ended into ALT HOLD at the altitude when the
	-- FMC's valid went, and its arm was cancelled without it)
	afdsIn.vnav_valid = B747_vnav_mode_model.can_engage(B747DR_ap_fvn_valid == 1, afdsIn.fmc_ok,
		simDR_onGround == 1, simDR_radarAlt1)
	afdsIn.vnav_fma = vnavMode.out.fma
	return afdsIn
end
-- V/S as the V/S switch sets it, synced to the present vertical speed
-- (ATA22 p.282, p.344: the switch's own sync is step 1c)
local function afds_vs_default()
	-- (the A/T is the A/T model's: the FMC's step 9f1; before, V/S made it
	-- active)
	simDR_autopilot_altitude_ft = B747DR_autopilot_altitude_ft
	simDR_autopilot_hold_altitude_ft = simDR_autopilot_altitude_ft
	simDR_autopilot_alt_hold_status = 0
	simDR_autopilot_flch_status = 0
	simDR_autopilot_vs_status = 2
	B747DR_ap_thrust_mode = 0
	B747DR_ap_inVNAVdescent = 0
	B747DR_ap_flightPhase = B747DR_autopilot_altitude_ft > B747_afds_alt() and 1 or 3
	B747DR_ap_vnav_state = 0
	local vs = math.max(-8000, math.min(6000, roundToIncrement(B747_afds_ivs(), 100)))
	simDR_autopilot_vs_fpm = vs
	B747DR_autopilot_vs_fpm = vs
end
-- the modes the model asks for, on the old code's state: V/S; all off
-- (FCOM p.660) with X-Plane's heading modes (the roll modes are the
-- model's own: afds_sync)
local function afds_apply(act)
	if not act then return end
	if act.all_off then
		B747DR_ap_vnav_state = 0
		B747DR_ap_lnav_state = 0
		B747DR_ap_inVNAVdescent = 0
		B747DR_ap_approach_mode = 0
		B747DR_autopilot_gs_status = 0
		B747DR_autopilot_nav_status = 0
		B747DR_ap_ATT = 0
		simDR_autopilot_vs_status = 0
		simDR_autopilot_flch_status = 0
		simDR_autopilot_alt_hold_status = 0
		simCMD_autopilot_servos_fdir_off:once()
		simCMD_autopilot_servos2_fdir_off:once()
		simCMD_autopilot_servos3_fdir_off:once()
		return
	end
	if act.pitch == "VS" then afds_vs_default() end
end
-- (2026-11-10) a mode failure's inputs, when it begins, to
-- Output/B747_afds_mode_fail.txt (the flight tests read it): s114 at 15:30
-- failed G/S once, 8 to 16 s after its capture with the roll not failed
-- (the glide slope receivers then, not the frequency), and the airplane
-- held 1.22 degrees to a landing 2.8 km short; three runs after it did not
-- fail. In pcall: a Lua error here would stop the plugin's modules
local function afds_log_mode_fail(axis)
	pcall(function()
		local log = io and io.open("Output/B747_afds_mode_fail.txt", "a")
		if not log then return end
		log:write(string.format("%s t %.1f %s failed: roll %s pitch %s gs_rx %s loc_rx %s ils %s at capture %s ra_n %s iru_nav %s iru_hdg %s ra %.0f"
			.. " nav1 vert %s gs_flag %s horiz %s nav2 vert %s gs_flag %s horiz %s xp_fail nav1 %s nav2 %s gs %s\n",
			os.date("%Y-%m-%d %H:%M:%S"), simDRTime, axis, tostring(afds.roll), tostring(afds.pitch),
			tostring(afdsIn.gs_rx), tostring(afdsIn.loc_rx), tostring(afdsIn.ils_freq), tostring(afds.ils_freq),
			tostring(afdsIn.ra_n), tostring(afdsIn.iru_nav), tostring(afdsIn.iru_hdg), simDR_radarAlt1,
			tostring(simDR_hsi_nav1_vertical_signal), tostring(simDR_nav1_gs_flag), tostring(simDR_hsi_nav1_horizontal_signal),
			tostring(simDR_hsi_nav2_vertical_signal), tostring(simDR_nav2_gs_flag), tostring(simDR_hsi_nav2_horizontal_signal),
			tostring(simDR_afds_fail_nav1), tostring(simDR_afds_fail_nav2), tostring(simDR_afds_fail_gs)))
		log:close()
	end)
end
-- (2026-11-10) in LOC and G/S, each change of the receivers' signals and
-- glide slope flags, to the same file (how long X-Plane's flag lasts:
-- NCD_CONFIRM_S in B747.70.afds_model.lua). At most AFDS_RX_LOG_MAX lines
-- a session
local AFDS_RX_LOG_MAX = 500
local afdsRxLogged = 0
local afdsRxLast = {-1, -1, -1, -1, -1, -1}
local function afds_log_receivers()
	if afds.roll ~= "LOC" and afds.pitch ~= "GS" then
		afdsRxLast[1] = -1
		return
	end
	local a, b, c = simDR_hsi_nav1_vertical_signal, simDR_nav1_gs_flag, simDR_hsi_nav1_horizontal_signal
	local d, e, f = simDR_hsi_nav2_vertical_signal, simDR_nav2_gs_flag, simDR_hsi_nav2_horizontal_signal
	local l = afdsRxLast
	if l[1] == a and l[2] == b and l[3] == c and l[4] == d and l[5] == e and l[6] == f then return end
	l[1], l[2], l[3], l[4], l[5], l[6] = a, b, c, d, e, f
	if afdsRxLogged >= AFDS_RX_LOG_MAX then return end
	afdsRxLogged = afdsRxLogged + 1
	pcall(function()
		local log = io and io.open("Output/B747_afds_mode_fail.txt", "a")
		if not log then return end
		log:write(string.format("%s t %.2f receivers: roll %s pitch %s nav1 vert %s gs_flag %s horiz %s nav2 vert %s gs_flag %s horiz %s ra %.0f\n",
			os.date("%Y-%m-%d %H:%M:%S"), simDRTime, tostring(afds.roll), tostring(afds.pitch),
			tostring(a), tostring(b), tostring(c), tostring(d), tostring(e), tostring(f), simDR_radarAlt1))
		log:close()
	end)
end
-- the engage state on the datarefs: the channels (CMD lights), the servos
-- (and the time they came on), AUTOPILOT DISC
local function afds_sync()
	-- the SRMs' autoland (step 4c; ATA27 p.636: the rudder ratio changers at
	-- full authority, the autotrim without its delay): a multi-channel
	-- landing, LAND 3 or 2 through the rollout (before, the old autoland's
	-- below 100 ft with three channels). (2026-11-24, the stage 4 review's
	-- AFDS-3) The status's alone: G/A has none (it ends LOC, G/S and their
	-- arms: FCOM p.660). Before, the old go-around's -2 (read by nobody
	-- now) was kept until 1,500 ft or all the A/Ps off, and with it no 1:
	-- a go-around levelled under 1,500 ft left the next LAND 3 at -2
	local al = (afds.land == "LAND3" or afds.land == "LAND2") and 1 or 0
	if B747DR_ap_autoland ~= al then B747DR_ap_autoland = al end
	local L, C, R = afds.L and 1 or 0, afds.C and 1 or 0, afds.R and 1 or 0
	local on = (L + C + R) > 0 and 1 or 0
	if on == 1 and simDR_autopilot_servos_on == 0 then B747DR_switching_servos_on = simDRTime end
	if B747DR_ap_cmd_L_mode ~= L then B747DR_ap_cmd_L_mode = L end
	if B747DR_ap_cmd_C_mode ~= C then B747DR_ap_cmd_C_mode = C end
	if B747DR_ap_cmd_R_mode ~= R then B747DR_ap_cmd_R_mode = R end
	-- the channels armed for multi-channel (step 4a): their CMD lights
	for i, ch in ipairs(B747_afds_model.CHANNELS) do
		local a = afds.arm[ch] and 1 or 0
		if B747DR_ap_cmd_armed[i - 1] ~= a then B747DR_ap_cmd_armed[i - 1] = a end
	end
	if simDR_autopilot_servos_on ~= on then simDR_autopilot_servos_on = on end
	local w = afds.disc and 1 or 0
	if B747DR_CAS_warning_status[0] ~= w then B747DR_CAS_warning_status[0] = w end
	-- the roll modes (step 1b) on the old code's state: LNAV's (0 off, 1
	-- armed, 2 engaged: the FMC's LNAV reads it), ATT's bank; the roll laws
	-- are the new model's (step 2a: afds_roll_law)
	local ln = afds.lnav_arm and 1 or (afds.roll == "LNAV" and 2 or 0)
	if B747DR_ap_lnav_state ~= ln then B747DR_ap_lnav_state = ln end
	-- the pitch modes (step 1c) on the old code's state: VNAV's (1 armed,
	-- 2 engaged), the old law's flags for V/S, ALT (its altitude) and FLCH
	-- (the old G/S and TO/GA laws go by the FMA)
	if afds.pitch == "VNAV" then
		-- VNAV engaged (step 9c: the FMC's VNAV flies it, afds_pitch_inputs):
		-- at the engage the A/T active with its ARM switch on (FCOM p.645),
		-- TO/GA's thrust and the old laws' flags off; the FMC's phase for
		-- the EEC's thrust reference (CLB, CRZ), TO kept below 1,000 ft as
		-- the old THR REF kept it (an estimate until step 9f's THR
		-- REDUCTION)
		if B747DR_ap_vnav_state ~= 2 then
			B747DR_ap_vnav_state = 2
			-- the IAS/MACH window shut: a speed intervention of before ends
			-- (the A/T engages with VNAV in the A/T model: step 9f1)
			setVNAVState("manualVNAVspd", 0)
			B747DR_ap_inVNAVdescent = 0
			B747DR_mcp_hold = 0
			simDR_autopilot_vs_status = 0
			simDR_autopilot_alt_hold_status = 0
			simDR_autopilot_flch_status = 0
		end
		local ph = B747DR_ap_fvn_phase
		if ph >= 1 and ph <= 3 and B747DR_ap_flightPhase ~= ph
			and not (B747DR_ap_flightPhase == 0 and simDR_radarAlt1 < 1000) then
			B747DR_ap_flightPhase = ph
		end
	else
		local vn = afds.vnav_arm and 1 or 0
		if B747DR_ap_vnav_state ~= vn then B747DR_ap_vnav_state = vn end
		local p = afds.pitch
		local vs, al, fl = p == "VS" and 2 or 0, p == "ALT" and 2 or 0, p == "FLCH" and 2 or 0
		if p then
			if simDR_autopilot_vs_status ~= vs then simDR_autopilot_vs_status = vs end
			if simDR_autopilot_alt_hold_status ~= al then simDR_autopilot_alt_hold_status = al end
			if simDR_autopilot_flch_status ~= fl then simDR_autopilot_flch_status = fl end
			if p == "ALT" and afds.hold_alt and simDR_autopilot_hold_altitude_ft ~= afds.hold_alt then
				simDR_autopilot_hold_altitude_ft = afds.hold_alt
			end
		end
	end
	local att = afds.roll == "ATT" and afds.att_bank or 0
	if B747DR_ap_ATT ~= att then B747DR_ap_ATT = att end
	-- the approach (step 1d) on the old code's state: the approach mode (-1
	-- LOC, 1 APP), LOC's and G/S's status (1 armed, 2 engaged) for the old
	-- laws, lights and autoland, the MCP's heading to the course at LOC's
	-- capture (ATA22 p.290; the old APP switch set it at once)
	local nav = afds.roll == "LOC" and 2 or (afds.loc_arm and 1 or 0)
	local gs = afds.pitch == "GS" and 2 or (afds.gs_arm and 1 or 0)
	local app = gs > 0 and 1 or (nav > 0 and -1 or 0)
	if B747DR_ap_approach_mode ~= app then B747DR_ap_approach_mode = app end
	if simDR_autopilot_nav_status ~= nav then simDR_autopilot_nav_status = nav end
	if B747DR_autopilot_nav_status ~= nav then B747DR_autopilot_nav_status = nav end
	if simDR_autopilot_gs_status ~= gs then simDR_autopilot_gs_status = gs end
	if B747DR_autopilot_gs_status ~= gs then B747DR_autopilot_gs_status = gs end
	if B747_afds_model.loc_engaged_now(afds) then
		B747DR_ap_heading_deg = roundToIncrement(simDR_radio_nav_obs_deg[0], 1)
	end
	-- TO/GA (step 1e) on the old code's state: its TO/GA flag (its laws and
	-- A/T go by the FMA), the F/Ds shown (FCOM p.661)
	local tg = B747_afds_model.toga_active(afds) and 1 or 0
	if B747DR_autopilot_TOGA_status ~= tg then B747DR_autopilot_TOGA_status = tg end
	local auto = B747_afds_model.fd_auto(afds)
	local fc = (B747DR_toggle_switch_position[23] > 0.5 or auto) and 1 or 0
	local ff = (B747DR_toggle_switch_position[24] > 0.5 or auto) and 1 or 0
	if B747DR_ap_fd_shown_capt ~= fc then B747DR_ap_fd_shown_capt = fc end
	if B747DR_ap_fd_shown_fo ~= ff then B747DR_ap_fd_shown_fo = ff end
	-- the mode failures (step 5c; FCOM p.660): the FMA's amber lines; the
	-- F/Ds' bars with a mode on the FMA, not failed (the 109's and 405's
	-- bar of the failed axis goes, the 570's both: RR as PW, an estimate);
	-- AUTOPILOT (caution [4]: before, an undefined X-Plane failure's)
	local rf, pf = afds.roll_fail, afds.pitch_fail
	afds_log_receivers()
	if rf and B747DR_ap_FMA_roll_fail == 0 then afds_log_mode_fail("roll") end
	if pf and B747DR_ap_FMA_pitch_fail == 0 then afds_log_mode_fail("pitch") end
	local both = afdsIn.engine == B747_afds_model.ENGINE_GE and (rf or pf)
	local v = rf and 1 or 0
	if B747DR_ap_FMA_roll_fail ~= v then B747DR_ap_FMA_roll_fail = v end
	v = pf and 1 or 0
	if B747DR_ap_FMA_pitch_fail ~= v then B747DR_ap_FMA_pitch_fail = v end
	v = (B747DR_ap_FMA_active_roll_mode >= 1 and not (rf or both)) and 1 or 0
	if B747DR_ap_fd_roll_bar ~= v then B747DR_ap_fd_roll_bar = v end
	v = (B747DR_ap_FMA_active_pitch_mode >= 1 and not (pf or both)) and 1 or 0
	if B747DR_ap_fd_pitch_bar ~= v then B747DR_ap_fd_pitch_bar = v end
	v = B747_afds_model.caution(afds) and 1 or 0
	if B747DR_CAS_caution_status[4] ~= v then B747DR_CAS_caution_status[4] = v end
	-- ILS TUNE INHIBIT and RA TEST INHIBIT (step 5d; ATA22 p.212; FCOM p.1305)
	v = B747_afds_model.ils_inhibit(afds, afdsIn) and 1 or 0
	if B747DR_ap_ils_tune_inhibit ~= v then B747DR_ap_ils_tune_inhibit = v end
	v = B747_afds_model.ra_test_inhibit(afds, afdsIn) and 1 or 0
	if B747DR_ap_ra_test_inhibit ~= v then B747DR_ap_ra_test_inhibit = v end
	-- the bus isolation request to BCU 1 (ELEC-18; ATA22 p.192)
	v = B747_afds_model.bus_isolate_request(afds) and 1 or 0
	if B747DR_ap_bus_isolate_req ~= v then B747DR_ap_bus_isolate_req = v end
end
-- the roll law (step 2a), each frame after the modes: the heading in the
-- reference (true north by the switch or in the polar areas, where NORM
-- gives HDG SEL and HDG HOLD no reference: FCOM p.1046), the track true
local function afds_roll_law()
	local r = afdsRollIn
	-- a failed roll mode holds the bank of then (step 5c: ATT's law)
	r.mode = afds.roll_fail and "ATT" or afds.roll
	r.active = B747_afds_model.engaged(afds) > 0 or B747DR_ap_fd_shown_capt == 1 or B747DR_ap_fd_shown_fo == 1
	r.ground = simDR_onGround == 1
	r.bank = simDR_AHARS_roll_deg_pilot
	r.ref_true = B747DR_ap_hdg_ref_true > 0.5
	r.hdg = r.ref_true and simDR_true_heading or simDR_ap_mag_psi
	r.hdg_valid = not (r.ref_true and B747DR_ap_toggle_sw[30] < 0.5)
	r.trk = (simDR_afds_track_mag + simDR_true_heading - simDR_ap_mag_psi) % 360
	r.sel = B747DR_ap_heading_deg
	r.held = afds.hold_hdg ~= nil
	r.att_bank = afds.roll_fail and afds.fail_bank or afds.att_bank
	r.lnav_bank = B747DR_fms_lnav_roll
	r.selector = B747DR_ap_bank_limit_sel_dial_pos
	r.tas = B747_afds_tas()
	r.ias = simDR_ind_airspeed_kts_pilot
	r.flaps_up = simDR_flap_ratio_control < 0.01
	r.v2 = B747DR_airspeed_V2
	afds_loc_inputs(r)
	-- runway align (step 4d): the AFDS model's, the heading magnetic
	r.rwy_align = afds.rwy_align and not afds.roll_fail
	r.hdg_mag = simDR_ap_mag_psi
	-- (2026-11-24, the stage 4 review's AFDS-5) an A/P engaged (no channel
	-- before): the law's command starts from the bank (ATA22 p.348;
	-- B747.70.afds_roll_model.lua's sync), as the pitch law's; a second
	-- channel engaging does not sync again
	local engaged = (afds.L or afds.C or afds.R) and true or false
	if engaged and not afdsRollEngaged then B747_afds_roll_model.sync(afdsRoll) end
	afdsRollEngaged = engaged
	local cmd = B747_afds_roll_model.update(afdsRoll, r, afds_dt())
	local law, valid = cmd and 1 or 0, (cmd and afdsRoll.valid) and 1 or 0
	if B747DR_ap_roll_law ~= law then B747DR_ap_roll_law = law end
	if B747DR_ap_roll_valid ~= valid then B747DR_ap_roll_valid = valid end
	B747DR_ap_roll_cmd = cmd or 0
	-- ROLLOUT's and runway align's rudder with more than one channel (steps
	-- 4c and 4d; FCOM p.659, p.670)
	local rud = (afdsRoll.rudder and B747_afds_model.engaged(afds) >= 2) and afdsRoll.rudder or 0
	if B747DR_ap_rudder_cmd ~= rud then B747DR_ap_rudder_cmd = rud end
end
-- the pitch laws (steps 3a and 3b), each frame after the roll law
local function afds_pitch_law()
	local p = afdsPitchIn
	p.mode = afds.pitch
	p.active = afdsRollIn.active
	p.ground = simDR_onGround == 1
	p.hold_alt = afds.hold_alt
	-- a failed pitch mode holds the pitch of then (step 5c)
	p.att_pitch = afds.pitch_fail and afds.fail_pitch or nil
	afds_pitch_inputs(p)
	-- (2026-11-12 review AFDS-5) an A/P engaged (no channel before): the law
	-- starts from the attitude (ATA22 p.332; B747.70.afds_pitch_model.lua's
	-- sync); a second channel engaging does not sync again
	local engaged = (afds.L or afds.C or afds.R) and true or false
	if engaged and not afdsPitchEngaged then B747_afds_pitch_model.sync(afdsPitch) end
	afdsPitchEngaged = engaged
	-- (2026-11-26) the F/Ds alone: the integrator at the attitude, the F/D's
	-- command the attitude and the law's command input (ATA22 p.332-333;
	-- the pitch model's FD_S)
	p.fd_only = not engaged
	local cmd = B747_afds_pitch_model.update(afdsPitch, p, afds_dt())
	local law = cmd and 1 or 0
	if B747DR_ap_pitch_law ~= law then B747DR_ap_pitch_law = law end
	B747DR_ap_pitch_cmd = cmd or 0
	-- (the FMC's step 9h3b) the speed law's target for the flight tests
	local tgt = (afdsPitch.law == "SPD" and afdsPitch.target) or 0
	if B747DR_ap_pitch_target ~= tgt then B747DR_ap_pitch_target = tgt end
end
-- the roll switches (step 1b)
function B747_afds_hdg_sel()
	B747_afds_model.hdg_sel(afds, afds_inp())
	afds_sync()
end
function B747_afds_hdg_hold(default)
	B747_afds_model.hdg_hold(afds, afds_inp(), default)
	afds_sync()
end
-- the approach switches (step 1d)
function B747_afds_loc()
	B747_afds_model.loc(afds, afds_inp())
	afds_sync()
end
function B747_afds_app()
	B747_afds_model.app(afds, afds_inp())
	afds_sync()
end
function B747_afds_lnav()
	B747_afds_model.lnav(afds, afds_inp())
	afds_sync()
end
-- the FMA's roll: the AFDS's modes only, no inputs made (2026-11-05 review
-- 4: the FMA's roll and pitch made the whole inputs again each frame, after
-- B747_afds_update's: three times a frame)
function B747_afds_roll_fma()
	return B747_afds_model.roll_fma(afds, nil)
end
-- the pitch switches (step 1c): the old code's own parts kept (the A/T,
-- its flight phase, its targets)
function B747_afds_vs()
	local sync = B747_afds_model.vs(afds, afds_inp())
	if not sync then return end
	simDR_autopilot_altitude_ft = B747DR_autopilot_altitude_ft
	B747DR_ap_thrust_mode = 0
	B747DR_ap_inVNAVdescent = 0
	B747DR_ap_flightPhase = B747DR_autopilot_altitude_ft > B747_afds_alt() and 1 or 3
	simDR_autopilot_vs_fpm = sync
	B747DR_autopilot_vs_fpm = sync
	afds_sync()
end
function B747_afds_alt_hold()
	if not B747_afds_model.alt_hold(afds, afds_inp()) then return end
	B747DR_ap_thrust_mode = 0
	B747DR_ap_inVNAVdescent = 0
	B747DR_ap_flightPhase = 2
	afds_sync()
end
function B747_afds_flch()
	local ok, speed = B747_afds_model.flch(afds, afds_inp())
	if not ok then return end
	-- (2026-11-13) a push to the A/T: THR again in FLCH too (FCOM p.646)
	atPush.flch = atPush.flch + 1
	simDR_autopilot_altitude_ft = B747DR_autopilot_altitude_ft
	if speed and simDR_autopilot_airspeed_is_mach == 0 then
		B747DR_ap_ias_dial_value = math.floor(speed + 0.5)
	end
	B747DR_ap_inVNAVdescent = 0
	B747DR_ap_flightPhase = B747DR_autopilot_altitude_ft > B747_afds_alt() and 1 or 3
	B747DR_ap_thrust_mode = 2
	afds_sync()
end
-- the VNAV switch: true when the push armed VNAV (the FMC's step 9i: the
-- FMC's PERF/VNAV UNAVAILABLE then)
function B747_afds_vnav()
	local was = afds.vnav_arm
	B747_afds_model.vnav(afds, afds_inp())
	afds_sync()
	return afds.vnav_arm and not was
end
function B747_afds_spd_works()
	return B747_afds_model.spd_works(afds, nil)
end
-- the FMA's pitch: VNAV's own FMA its only input
local afdsFmaIn = {}
function B747_afds_pitch_fma()
	afdsFmaIn.vnav_fma = vnavMode.out.fma
	return B747_afds_model.pitch_fma(afds, afdsFmaIn)
end
-- the roll mode is HDG SEL (the HDG REF switch's default)
function B747_afds_roll_is(mode)
	return afds.roll == mode
end
-- a CMD switch pushed
local function afds_cmd(ch)
	B747CMD_fdr_log_apon:once()
	afds_apply(B747_afds_model.cmd(afds, ch, afds_inp()))
	afds_sync()
end
-- the old code's part of a disengage: X-Plane's servos (the A/T is not
-- the A/P's: before, a reset and re-engage 0.5 s later)
local function afds_disengaged()
	B747CMD_ap_reset:once()
	simCMD_autopilot_servos_off:once()
end
-- a control wheel A/P disengage switch pushed
local function afds_wheel()
	B747CMD_fdr_log_apdisconnect:once()
	local was = B747_afds_model.engaged(afds)
	B747_afds_model.wheel(afds)
	if was > 0 then afds_disengaged() end
	afds_sync()
end
-- the old code's go-around on G/A's engage, as its TO/GA switch did in the
-- air: its A/T's debounce. (2026-11-24, the stage 4 review's AFDS-3: its
-- autoland's -2 is gone, afds_sync)
local function afds_go_around()
	B747DR_ap_lastCommand = simDRTime
end
-- (6-1/6-2 step 9i; notes/ATA-34-61-FMC.md §150) VNAV's sub-mode, its law
-- and the A/T mode it asks for (B747.70.vnav_mode_model.lua), once a frame
-- after the AFDS model (its engage this frame) and before the pitch law:
-- the FMC's VNAV (laminar/B747/fms/vnav/*), the MCP altitude, the
-- selector's pushes, the pitch laws' captures of the MCP and FMC altitudes
-- (B747.70.afds_pitch_model.lua's capture: the 0.05 g level-off, on this
-- frame's pitch inputs). Before (steps 9a-9e), afds_vnav_level in the
-- pitch inputs and afds_old_vnav_fma.
-- The MCP altitude settled (VNAV's new VNAV ALT and its captures of the MCP
-- altitude wait for it: the VNAV mode model's `settled`): the window
-- unchanged VNAV_MCP_SETTLE_S s (real time: SIM_PERIOD), or since the
-- altitude selector's push (the reset done). The knob's 100 ft steps
-- through the airplane's altitude: steps 9a-9e captured one of them and held
-- it, and on approach the missed approach altitude set as FCTM p.187 (5.41)
-- has it (from DA(H), 300 ft or more below it) levelled the airplane in
-- VNAV ALT (FCOM p.1261: the descent goes on). Unsettled,
-- no new level of the MCP altitude (the knob's passing values not the
-- crew's); the levels held, their ends and the FMC go by the window's value
-- at once. VNAV_MCP_SETTLE_S as X-Plane's altitude for the V/S and FLCH
-- captures (setSimAlt, 3 s after the knob); estimate
local VNAV_MCP_SETTLE_S = 3
local vnavMcpDial, vnavMcpAge, vnavMcpPushes, vnavMcpSettled = nil, 0, nil, false
local function afds_vnav_mcp_settled()
	local dial, n = B747DR_autopilot_altitude_ft, B747DR_ap_alt_sel_pushes
	if dial ~= vnavMcpDial then
		vnavMcpDial, vnavMcpAge, vnavMcpSettled = dial, 0, vnavMcpPushes == nil
	else
		vnavMcpAge = vnavMcpAge + SIM_PERIOD
	end
	if vnavMcpAge >= VNAV_MCP_SETTLE_S or (vnavMcpPushes ~= nil and n ~= vnavMcpPushes) then vnavMcpSettled = true end
	vnavMcpPushes = n
	return vnavMcpSettled
end
local function afds_vnav_mode()
	local i, p = vnavModeIn, afdsPitchIn
	i.engaged = afds.pitch == "VNAV"
	i.valid = B747DR_ap_fvn_valid == 1
	i.phase, i.mode = B747DR_ap_fvn_phase, B747DR_ap_fvn_mode
	i.fmc_alt, i.vs, i.at = B747DR_ap_fvn_alt, B747DR_ap_fvn_vs, B747DR_ap_fvn_at
	i.path_dev = B747DR_ap_fvn_path_dev
	i.td_hold = B747DR_ap_fvn_td_hold == 1
	i.hold_lvl = B747DR_ap_fvn_hold_lvl == 1
	i.on_app = B747DR_ap_fvn_on_app == 1
	i.mcp, i.alt = B747DR_autopilot_altitude_ft, B747_afds_alt()
	-- (2026-12-18) VNAV's levels where the airplane is, the ADC's as it is
	-- (B747_afds_adc_alt)
	i.adc_alt = B747_afds_adc_alt()
	i.settled = afds_vnav_mcp_settled()
	i.pushes = B747DR_ap_alt_sel_pushes
	i.cap_mcp = i.engaged and B747_afds_pitch_model.capture(p, i.mcp)
	i.cap_fmc = i.engaged and B747_afds_pitch_model.capture(p, i.fmc_alt)
	B747_vnav_mode_model.update(vnavMode, i)
end
-- each frame, first: a TO/GA push (step 1e), the F/Ds, the hydraulics, the
-- defaults asked for
function B747_afds_update()
	local inp = afds_inp()
	local n = B747DR_ap_toga_pushes
	if afdsTogaPushes ~= nil and n ~= afdsTogaPushes and B747_afds_model.toga(afds, inp) then afds_go_around() end
	afdsTogaPushes = n
	afds_apply(B747_afds_model.update(afds, inp))
	afds_vnav_mode()
	afds_sync()
	afds_roll_law()
	afds_pitch_law()
end
-- a new flight: the FCCs anew
function B747_afds_reset()
	afds = B747_afds_model.new()
	afdsRoll = B747_afds_roll_model.new()
	afdsRollEngaged = false
	afdsPitch = B747_afds_pitch_model.new()
	afdsPitchEngaged = false
	vnavMode = B747_vnav_mode_model.new()
	vnavMcpDial, vnavMcpAge, vnavMcpPushes, vnavMcpSettled = nil, 0, nil, false
end
function B747_ap_thrust_mode_CMDhandler(phase, duration) -- INOP, NO CORRESPONDING FUNCTIONALITY IN X-PLANE
	if phase == 0 then
		B747_ap_button_switch_position_target[0] = 1
		-- a push to the A/T (the FMC's step 9f1: its THR REF; before, it
		-- disengaged the A/T)
		atPush.thr = atPush.thr + 1
		B747DR_ap_thr_pushes = B747DR_ap_thr_pushes + 1
		B747DR_ap_lastCommand = simDRTime
		if simDR_radarAlt1 > 400 then
			B747DR_ap_thrust_mode = 3
		end
	elseif phase == 2 then
		B747_ap_button_switch_position_target[0] = 0
	end
end

function B747_ap_switch_speed_mode_CMDhandler(phase, duration)
	print("B747_ap_switch_speed_mode_CMDhandler "..phase.." "..duration)
	if phase == 0 then
		B747CMD_fdr_log_spd:once()
		B747_ap_button_switch_position_target[1] = 1 -- SET THE SPEED SWITCH ANIMATION TO "IN"
		-- inactive in VNAV, FLCH SPD and TO/GA (FCOM p.642: the AFDS model,
		-- 6-3 step 1c; the old one ended VNAV and FLCH into V/S)
		if not B747_afds_spd_works() then return end
		B747DR_ap_lastCommand = simDRTime
		-- a push to the A/T (the FMC's step 9f1: its SPD)
		atPush.spd = atPush.spd + 1
		--B747DR_ap_flightPhase = 2
		if B747DR_autopilot_altitude_ft > B747_afds_alt() then
			B747DR_ap_flightPhase = 1
		else
			B747DR_ap_flightPhase = 3
		end
		--print("B747DR_ap_thrust_mode " .. B747DR_ap_thrust_mode)
		B747DR_ap_thrust_mode = 0
		--print("B747DR_ap_thrust_mode " .. B747DR_ap_thrust_mode)
		if B747DR_switchingIASMode == 0 then
			if simDR_autopilot_airspeed_is_mach == 0 then
				simDR_autopilot_airspeed_kts = B747DR_ap_ias_dial_value
			elseif simDR_autopilot_airspeed_is_mach == 1 and B747DR_ap_ias_dial_value * 0.01 then
				simDR_autopilot_airspeed_kts_mach = B747DR_ap_ias_dial_value * 0.01 ---roundToIncrement(B747DR_ap_ias_dial_value, 1) * 0.01
			end
		end
	elseif phase == 2 then
		B747_ap_button_switch_position_target[1] = 0 -- SET THE SPEED SWITCH ANIMATION TO "OUT"
	end
end
function B747_ap_switch_vnavspeed_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_spdmod:once()
		-- the knob's animation "IN", or "OUT" for a press while it shows IN
		-- (a press without its release); the push's own work on each press
		-- (2026-11-08: before, a press while IN only put the knob OUT, so a
		-- command once, the Web API's or another plugin's, lost every other
		-- push)
		B747_ap_button_switch_position_target[15] = B747_ap_button_switch_position_target[15] == 1 and 0 or 1
		-- with VNAV, the window opened or shut: speed intervention (FCOM
		-- p.643; step 9d3: the FMC told by laminar/B747/autopilot/
		-- spd_intervention, the window shut on the FMC's speed again by
		-- afds_fmc_vnav; before, the old VNAV's speed set once)
		if B747DR_ap_vnav_state == 2 and B747DR_switchingIASMode==0 then
			setVNAVState("manualVNAVspd", 1 - getVNAVState("manualVNAVspd"))
		end
	elseif phase == 2 then
		B747_ap_button_switch_position_target[15] = 0 -- SET THE SPEED KNOB ANIMATION TO "OUT"
	end
end

-- the MCP altitude selector's push (6-1/6-2 step 9d1; FCOM p.649): counted
-- for the FMC (laminar/B747/autopilot/alt_sel_pushes: the next constraint
-- between the airplane and the MCP altitude deleted, CRZ ALT reset in the
-- climb and the cruise) and the AFDS (VNAV ALT continued: the VNAV mode
-- model's, the FMC's step 9i).
-- Before, the old VNAV's: CRZ ALT from the MCP above it, its resume
function B747_ap_switch_vnavalt_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_altmod:once()
		B747DR_ap_lastCommand = simDRTime
		-- the knob's animation "IN", or "OUT" for a press while it shows IN
		-- (a press without its release); the push counted on each press
		-- (2026-11-08: before, a press while IN only put the knob OUT, so a
		-- command once, the Web API's or another plugin's, lost every other
		-- push: s264's push after the MCP reset, VNAV ALT kept)
		B747_ap_button_switch_position_target[16] = B747_ap_button_switch_position_target[16] == 1 and 0 or 1
		B747DR_ap_alt_sel_pushes = B747DR_ap_alt_sel_pushes + 1
	elseif phase == 2 then
		B747_ap_button_switch_position_target[16] = 0 -- SET THE ALT KNOB ANIMATION TO "OUT"
	end
end

function B747_ap_ias_mach_sel_button_CMDhandler(phase, duration) -- INOP, NO CORRESPONDING FUNCTIONALITY IN X-PLANE
	-- print("B747_ap_ias_mach_sel_button_CMDhandler")
	if phase == 0 then
		if simDR_autopilot_airspeed_is_mach == 0 then
			B747DR_ap_ias_dial_value = math.floor(simDR_ind_airspeed_kts_pilot)
		else
			B747DR_ap_ias_dial_value = math.floor(simDR_airspeed_mach * 100)
		end

	-- TODO: IN VNAV THIS ALTERNATELY OPENS AND CLOSES IAS/MACH WINDOW AND CONTROLS VNAV INTERACTION (FCOM Pg 643)
	-- TODO: CURRENTLY INOP - THE CURRENT XP FMS DOES NOT ALLOW THIS OPTION
	end
end

function B747_ap_switch_flch_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_flch:once()
		B747_ap_button_switch_position_target[4] = 1
		B747DR_ap_lastCommand = simDRTime
		-- the AFDS model (6-3 step 1c; the old one ended TO/GA's roll too)
		B747_afds_flch()
	elseif phase == 2 then
		B747_ap_button_switch_position_target[4] = 0
	end
end

function B747_ap_switch_vs_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_vs:once()
		B747_ap_button_switch_position_target[6] = 1
		-- the AFDS model (6-3 step 1c): synced to the present vertical speed
		-- (the old one set 0, and ended TO/GA's roll too)
		B747_afds_vs()
	elseif phase == 2 then
	--for autpilot
	end
end

function B747_ap_alt_hold_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_alt:once()
		B747_ap_button_switch_position_target[7] = 1
		-- the AFDS model (6-3 step 1c; the old one ended TO/GA's roll too)
		B747_afds_alt_hold()
	elseif phase == 2 then
		B747_ap_button_switch_position_target[7] = 0
	end
end


-- the CMD switches (6-3 step 1a): the AFDS model engages on the push
-- (the old code engaged L on the push, C and R on the release, and only
-- above 400 ft)
function B747_ap_switch_cmd_L_CMDhandler(phase, duration)
	if phase == 0 then
		B747_ap_button_switch_position_target[10] = 1 -- SET THE BUTTON ANIMATION TO "DOWN"
		afds_cmd("L")
	elseif phase == 2 then
		B747_ap_button_switch_position_target[10] = 0 -- SET THE BUTTON ANIMATION TO "UP"
	end
end

function B747_ap_switch_cmd_C_CMDhandler(phase, duration)
	if phase == 0 then
		B747_ap_button_switch_position_target[11] = 1 -- SET THE BUTTON ANIMATION TO "DOWN"
		afds_cmd("C")
	elseif phase == 2 then
		B747_ap_button_switch_position_target[11] = 0 -- SET THE BUTTON ANIMATION TO "UP"
	end
end

function B747_ap_switch_cmd_R_CMDhandler(phase, duration)
	if phase == 0 then
		B747_ap_button_switch_position_target[12] = 1 -- SET THE BUTTON ANIMATION TO "DOWN"
		afds_cmd("R")
	elseif phase == 2 then
		B747_ap_button_switch_position_target[12] = 0 -- SET THE BUTTON ANIMATION TO "UP"
	end
end

-- the disengage bar: down disengages all A/Ps and keeps them off, the F/Ds
-- keep their modes (FCOM p.640); lifting it does not reset AUTOPILOT DISC
-- (ATA22 p.380)
function B747_ap_switch_disengage_bar_CMDhandler(phase, duration) --disengage bar
	if phase == 0 then
		B747CMD_fdr_log_apdisconnect:once()
		B747_ap_button_switch_position_target[14] = 1.0 - B747_ap_button_switch_position_target[14]
		local down = B747_ap_button_switch_position_target[14] == 1.0
		local was = B747_afds_model.engaged(afds)
		B747_afds_model.bar(afds, down)
		if down and was > 0 then afds_disengaged() end
		afds_sync()
	end
end

-- the control wheel A/P disengage switches (FCOM p.655)
function B747_ap_switch_yoke_disengage_capt_CMDhandler(phase, duration)
	if phase == 0 then afds_wheel() end
end

function B747_ap_switch_yoke_disengage_fo_CMDhandler(phase, duration)
	if phase == 0 then afds_wheel() end
end

-- the control wheel stab trim switches with a single A/P engaged (the SRMs,
-- B747.45.xt.srm.lua, 4-1 step 2b): the A/P disengages (FCOM p.945; ATA22
-- p.142), an automatic disengagement, so AUTOPILOT DISC shows (FCOM 4.20)
function B747_ap_trim_disengage_CMDhandler(phase, duration)
	if phase == 0 then
		if B747_afds_model.engaged(afds) == 0 then return end
		B747CMD_fdr_log_apdisconnect:once()
		B747_afds_model.disengage(afds)
		afds_disengaged()
		afds_sync()
	end
end

-- the A/T disconnect switches: a push to the A/T (the FMC's step 9f1:
-- off with AUTOTHROT DISC, else its reset; before, they flipped its fail)
function B747_ap_switch_autothrottle_disco_L_CMDhandler(phase, duration)
	if phase == 0 then atPush.disc = atPush.disc + 1 end
end

function B747_ap_switch_autothrottle_disco_R_CMDhandler(phase, duration)
	if phase == 0 then atPush.disc = atPush.disc + 1 end
end

function B747_ap_att_mode_CMDhandler(phase, duration)
	--[[if phase == 0 then
		if simDR_AHARS_roll_deg_pilot > 30.0 then
			simDR_autopilot_roll_sync_degrees = 30.0 -- LIMIT TO 30 DEGREES
			simCMD_autopilot_roll_right_sync_mode:once() -- ACTIVATE ROLL SYNC (RIGHT) MODE
		elseif simDR_AHARS_roll_deg_pilot < -30.0 then
			simDR_autopilot_roll_sync_degrees = -30.0 -- LIMIT TO 30 DEGREES
			simCMD_autopilot_roll_left_sync_mode:once() -- ACTIVATE ROLL SYNC (LEFT) MODE
		end
	end]]--
end

function B747_ap_reset_CMDhandler(phase, duration)
	print("B747_ap_reset_CMDhandler")
	if phase == 0 then
		--simCMD_autopilot_pitch_sync:once()
		-- (the A/T's TO is the A/T model's: the FMC's step 9f1)
		B747_ap_all_cmd_modes_off() --B747_ap_reset_CMDhandler
		B747DR_ap_ias_mach_window_open = 0
	end
end

function B747_ai_ap_quick_start_CMDhandler(phase, duration)
	if phase == 0 then
		B747_set_ap_all_modes()
		B747_set_ap_CD()
		B747_set_ap_ER()
	end
end

function B747_ap_VNAV_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_vnav:once()
		B747_ap_button_switch_position_target[3] = 1
		-- the AFDS model (6-3 step 1c): the arm, the second push; the active
		-- mode stays while it is armed (the old one forced ALT HOLD). (The
		-- FMC's step 9i) armed without the FMC's data too, waiting for it
		-- (ATA22 p.340: VNAV ARM until FMC DATA VALID), with PERF/VNAV
		-- UNAVAILABLE without the gross weight, the cost index or CRZ ALT, or
		-- in the descent without its path (FCOM p.645, p.1433; before, step
		-- 9c: no arm then)
		if B747_afds_vnav() and B747_vnav_mode_model.unavailable(B747DR_ap_fvn_perf == 1,
				B747DR_ap_fvn_valid == 1, B747DR_ap_fvn_phase) then
			B747DR_fmc_notifications[30] = 1
		end
	elseif phase == 2 then
		B747_ap_button_switch_position_target[3] = 0
	end
end
function B747_ap_LNAV_mode_afterCMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_lnav:once();
		B747_ap_button_switch_position_target[2] = 1
		B747_afds_lnav()
	elseif phase == 2 then
		B747_ap_button_switch_position_target[2] = 0
	end
end
function B747_ap_switch_hdg_sel_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_headsel:once()
		B747_afds_hdg_sel()
		
	end
end
--*************************************************************************************--
--** 				             CREATE CUSTOM COMMANDS              			     **--
--*************************************************************************************--

B747CMD_ap_thrust_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/thrust_mode",
	"Autopilot THR Mode",
	B747_ap_thrust_mode_CMDhandler
)
B747DR_ap_thrust_mode = deferred_dataref("laminar/B747/autopilot/thrust_mode", "number")
B747DR_ap_lastCommand = deferred_dataref("laminar/B747/autopilot/lastCommand", "number")
B747CMD_ap_switch_speed_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/speed_mode",
	"A/P Speed Mode Switch",
	B747_ap_switch_speed_mode_CMDhandler
)
B747CMD_ap_press_airspeed =
	deferred_command(
	"laminar/B747/button_switch/press_airspeed",
	"Airspeed Dial Press",
	B747_ap_switch_vnavspeed_mode_CMDhandler
)
B747CMD_ap_press_altitude =
	deferred_command(
	"laminar/B747/button_switch/press_altitude",
	"Altitude Dial Press",
	B747_ap_switch_vnavalt_mode_CMDhandler
)
B747CMD_ap_ias_mach_sel_button =
	deferred_command(
	"laminar/B747/autopilot/ias_mach/sel_button",
	"Autopilot IAS/Mach Selector Button",
	B747_ap_ias_mach_sel_button_CMDhandler
)
B747CMD_ap_switch_flch_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/flch_mode",
	"Autopilot Fl CH Mode Switch",
	B747_ap_switch_flch_mode_CMDhandler
)
B747CMD_ap_switch_vs_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/vs_mode",
	"A/P V/S Mode Switch",
	B747_ap_switch_vs_mode_CMDhandler
)
B747CMD_ap_switch_alt_hold_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/alt_hold_mode",
	"A/P Altitude Hold Mode Switch",
	B747_ap_alt_hold_mode_CMDhandler
)
B747CMD_autopilot_VNAV_mode =
	deferred_command("laminar/B747/autopilot/button_switch/VNAV", "A/P VNAV Mode Switch", B747_ap_VNAV_mode_CMDhandler)
B747CMD_autopilot_LNAV_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/LNAV",
	"A/P LNAV Mode Switch",
	B747_ap_LNAV_mode_afterCMDhandler
)
B747CMD_ap_switch_hdg_sel_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/heading_select",
	"A/P Heading Select Mode Switch",
	B747_ap_switch_hdg_sel_mode_CMDhandler
)
--B747CMD_ap_switch_hdg_hold_mode			= deferred_command("laminar/B747/autopilot/button_switch/hdg_hold_mode", "A/P Heading Hold Mode Switch", B747_ap_switch_hdg_hold_mode_CMDhandler)

B747CMD_ap_switch_cmd_L =
	deferred_command("laminar/B747/autopilot/button_switch/cmd_L", "A/P CMD L Switch", B747_ap_switch_cmd_L_CMDhandler)
B747CMD_ap_switch_cmd_C =
	deferred_command("laminar/B747/autopilot/button_switch/cmd_C", "A/P CMD C Switch", B747_ap_switch_cmd_C_CMDhandler)
B747CMD_ap_switch_cmd_R =
	deferred_command("laminar/B747/autopilot/button_switch/cmd_R", "A/P CMD R Switch", B747_ap_switch_cmd_R_CMDhandler)

B747CMD_ap_switch_disengage_bar =
	deferred_command(
	"laminar/B747/autopilot/slide_switch/disengage_bar",
	"A/P Disenage Bar",
	B747_ap_switch_disengage_bar_CMDhandler
)
B747CMD_ap_switch_yoke_disengage_capt =
	deferred_command(
	"laminar/B747/autopilot/button_switch/yoke_disengage_capt",
	"A/P Capt Yoke Disengage Switch",
	B747_ap_switch_yoke_disengage_capt_CMDhandler
)
B747CMD_ap_switch_yoke_disengage_fo =
	deferred_command(
	"laminar/B747/autopilot/button_switch/yoke_disengage_fo",
	"A/P F/O Yoke Disengage Switch",
	B747_ap_switch_yoke_disengage_fo_CMDhandler
)
B747CMD_ap_trim_disengage =
	deferred_command(
	"laminar/B747/autopilot/trim_disengage",
	"A/P Disengage by the Stab Trim Switches",
	B747_ap_trim_disengage_CMDhandler
)
B747CMD_ap_switch_autothrottle_disco_L =
	deferred_command(
	"laminar/B747/autopilot/button_switch/autothrottle_disco_L",
	"A/P Autothrottle Disco Left",
	B747_ap_switch_autothrottle_disco_L_CMDhandler
)
B747CMD_ap_switch_autothrottle_disco_R =
	deferred_command(
	"laminar/B747/autopilot/button_switch/autothrottle_disco_R",
	"A/P Autothrottle Disco Right",
	B747_ap_switch_autothrottle_disco_R_CMDhandler
)

--B747CMD_ap_att_mode =
--	deferred_command("laminar/B747/autopilot/att_mode", "Set Autopilot ATT Mode", B747_ap_att_mode_CMDhandler)
B747CMD_ap_reset =
	deferred_command("laminar/B747/autopilot/mode_reset", "Autopilot Mode Reset", B747_ap_reset_CMDhandler)

--B747CMD_reverseThrust 						= find_command("sim/engines/thrust_reverse_toggle")

-- AI
B747CMD_ai_ap_quick_start =
	deferred_command("laminar/B747/ai/autopilot_quick_start", "Autopilot Quick Start", B747_ai_ap_quick_start_CMDhandler)

--*************************************************************************************--
--** 				          REPLACE X-PLANE COMMAND HANDLERS             	    	 **--
--*************************************************************************************--
--[[local lastap_dial_airspeed = simDR_autopilot_airspeed_kts
local max_dial_machspeed = 0.95
local target_descentAlt = 0.0
local target_descentSpeed = 0.0
local descentSpeedGradient = 0.0
local switchingIASMode=0]]
-- (2026-11-06) the standard atmosphere's static pressure over the sea
-- level's at a pressure altitude (ft), and the CAS (kt) of a Mach there: the
-- impact pressure over the static, then over the sea level's (M.85 at
-- FL350: 291 kt, M.90: 310); (2026-11-07) and the Mach of a CAS
local function ap_isa_delta(ft)
	if ft <= 36089 then return (1 - 6.87559e-6 * math.max(ft, -2000)) ^ 5.25588 end
	return 0.22336 * math.exp(-4.80634e-5 * (ft - 36089))
end
local function ap_mach_cas(mach, ft)
	local qc = ap_isa_delta(ft) * ((1 + 0.2 * mach * mach) ^ 3.5 - 1)
	return 661.4786 * math.sqrt(5 * ((qc + 1) ^ (2 / 7) - 1))
end
local function ap_cas_mach(kt, ft)
	local qc = (1 + 0.2 * (kt / 661.4786) ^ 2) ^ 3.5 - 1
	return math.sqrt(5 * ((qc / ap_isa_delta(ft) + 1) ^ (2 / 7) - 1))
end
-- (2026-11-07) the window after IAS/MACH changes its units, by the switch
-- or by itself (FCOM p.643, 4.10.4: "Displays selected speed"; in climb from
-- IAS to Mach at about .840, in descent from Mach to IAS at about 310 kt):
-- the speed selected before, in the new units, the CAS of the window's Mach
-- at the pressure altitude or the Mach of its CAS. The original aircraft's
-- code wrote the speed flown (the IAS or the Mach, cut down), the same only
-- on speed: after an air start at FL310 with M.85 (318 kt) the descent's
-- change came in the capture's dip while the A/T still came back from the
-- set-up's slowdown, and the window and the target became 301 kt (M.81),
-- held for good (PERF_SIMBRIEF, notes/ATA-22.md §54). A window out of the
-- MCP's range (FCOM p.643: 100 to 399 kt, .400 to .950) keeps the speed
-- flown, as before. (2026-11-11 review) The new value kept in that range
-- too: before, M.80 at 15,000 ft became 410 kt and 320 kt at FL370 .96
function B747_updateIASWindow()
	local w, ft = B747DR_ap_ias_dial_value, simDR_ap_mach_press_alt
	local v
	if simDR_autopilot_airspeed_is_mach == 0 then
		if w >= 40 and w <= 95 then
			v = math.floor(ap_mach_cas(w * 0.01, ft) + 0.5)
		else
			v = math.floor(simDR_ind_airspeed_kts_pilot)
		end
		B747DR_ap_ias_dial_value = math.max(100, math.min(399, v))
	else
		if w >= 100 and w <= 399 then
			v = math.floor(ap_cas_mach(w, ft) * 100 + 0.5)
		else
			v = math.floor(simDR_airspeed_mach * 100)
		end
		B747DR_ap_ias_dial_value = math.max(40, math.min(95, v))
	end
	simDR_autopilot_airspeed_kts = B747DR_lastap_dial_airspeed
	B747DR_ap_ias_mach_window_open = 1
	B747DR_switchingIASMode = 0
end
function B747_updateIAS()
	--simDR_autopilot_airspeed_kts = lastap_dial_airspeed
	B747DR_switchingIASMode = 0
end
function confirm_B747_updateIASSpeed()
	simDR_autopilot_airspeed_kts_mach = B747DR_lastap_dial_airspeed
	print("confirm set kts_mach to " .. B747DR_lastap_dial_airspeed)
end
function B747_updateIASSpeed()
	simDR_autopilot_airspeed_kts_mach = B747DR_lastap_dial_airspeed
	print("set kts_mach to " .. B747DR_lastap_dial_airspeed)
	B747DR_switchingIASMode = 0
	run_after_time(confirm_B747_updateIASSpeed, 1)
end
function B747_updateIASMaxSpeed()
	B747DR_max_dial_machspeed = simDR_autopilot_airspeed_kts_mach
	print("set max kts_mach to " .. B747DR_max_dial_machspeed)
	B747DR_switchingIASMode = 0
end
function B747_ap_knots_mach_toggle_CMDhandler(phase, duration)
	if phase == 0 then
		B747_ap_button_switch_position_target[13] = 1
		if B747DR_ap_ias_mach_window_open == 1 then
			if simDR_airspeed_mach > 0.4 then
				B747DR_lastap_dial_airspeed = simDR_autopilot_airspeed_kts -- READ THE CURRENT AIRSPEED SETTING
				simDR_autopilot_airspeed_is_mach = 1 - simDR_autopilot_airspeed_is_mach -- SWAP THE MACH/KNOTS STATE
				B747DR_ap_ias_mach_window_open = 0 -- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_switchingIASMode = 1
				run_after_time(B747_updateIASWindow, 0.25) --update target
			elseif simDR_airspeed_mach <= 0.4 and simDR_autopilot_airspeed_is_mach == 1 then
				B747DR_lastap_dial_airspeed = simDR_autopilot_airspeed_kts -- READ THE CURRENT AIRSPEED SETTING
				simDR_autopilot_airspeed_is_mach = 0 -- SWAP THE MACH/KNOTS STATE
				B747DR_ap_ias_mach_window_open = 0 -- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_switchingIASMode = 1
				run_after_time(B747_updateIASWindow, 0.25) --update target
			end
		end
	elseif phase == 2 then
		B747_ap_button_switch_position_target[13] = 0
	end
end

function B747_ap_airspeed_up_CMDhandler(phase, duration)
	if phase == 0 then
		if B747DR_ap_ias_mach_window_open == 1 then
			if simDR_autopilot_airspeed_is_mach == 0 then
				--simDR_autopilot_airspeed_kts = math.min(399.0, simDR_autopilot_airspeed_kts + 1)
				B747DR_ap_ias_dial_value = math.floor(math.min(399.0, B747DR_ap_ias_dial_value + 1))
			elseif simDR_autopilot_airspeed_is_mach == 1 then
				--simDR_autopilot_airspeed_kts_mach = math.min(0.950, simDR_autopilot_airspeed_kts_mach + 0.01)
				B747DR_ap_ias_dial_value = math.floor(math.min(95.0, B747DR_ap_ias_dial_value + 1))
			end
		end
	elseif phase == 1 then
		if duration > 0.5 then
			if B747DR_ap_ias_mach_window_open == 1 then
				if simDR_autopilot_airspeed_is_mach == 0 then
					--simDR_autopilot_airspeed_kts = math.min(399.0, simDR_autopilot_airspeed_kts + 1)
					B747DR_ap_ias_dial_value = math.floor(math.min(399.0, B747DR_ap_ias_dial_value + 1))
				elseif simDR_autopilot_airspeed_is_mach == 1 then
					B747DR_ap_ias_dial_value = math.floor(math.min(95.0, B747DR_ap_ias_dial_value + 1))
				--simDR_autopilot_airspeed_kts_mach = math.min(0.950, simDR_autopilot_airspeed_kts_mach + 0.01)
				end
			end
		end
	end
end

function B747_ap_airspeed_down_CMDhandler(phase, duration)
	if phase == 0 then
		if B747DR_ap_ias_mach_window_open == 1 then
			if simDR_autopilot_airspeed_is_mach == 0 then
				--simDR_autopilot_airspeed_kts = math.max(100.0, simDR_autopilot_airspeed_kts - 1)
				B747DR_ap_ias_dial_value = math.floor(math.max(100.0, B747DR_ap_ias_dial_value - 1))
			elseif simDR_autopilot_airspeed_is_mach == 1 then
				--simDR_autopilot_airspeed_kts_mach = math.max(0.400, simDR_autopilot_airspeed_kts_mach - 0.01)
				B747DR_ap_ias_dial_value = math.floor(math.max(40.0, B747DR_ap_ias_dial_value - 1))
			end
		end
	elseif phase == 1 then
		if duration > 0.5 then
			if B747DR_ap_ias_mach_window_open == 1 then
				if simDR_autopilot_airspeed_is_mach == 0 then
					--simDR_autopilot_airspeed_kts = math.max(100.0, simDR_autopilot_airspeed_kts - 1)
					B747DR_ap_ias_dial_value = math.floor(math.max(100.0, B747DR_ap_ias_dial_value - 1))
				elseif simDR_autopilot_airspeed_is_mach == 1 then
					B747DR_ap_ias_dial_value = math.floor(math.max(40.0, B747DR_ap_ias_dial_value - 1))
				--simDR_autopilot_airspeed_kts_mach = math.max(0.400, simDR_autopilot_airspeed_kts_mach - 0.01)
				end
			end
		end
	end
end

function B747_ap_heading_up_CMDhandler(phase, duration)
	if phase == 0 then
		--if B747DR_ap_hdg_sel_mode == 1 then simDR_autopilot_heading_deg = B747DR_ap_heading_deg end
		--simDR_autopilot_heading_deg =	math.floor(math.fmod((simDR_autopilot_heading_deg + 1), 360.0)	)
		B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg + 1), 360.0))
		if not (B747DR_ap_approach_mode ~= 0 and simDR_autopilot_nav_status ~= 2 and B747DR_ap_lnav_state > 0) then
			simDR_autopilot_heading_deg = ap_hdg_target(B747DR_ap_heading_deg)
		end
	elseif phase == 1 then
		if duration > 0.5 then
			--simDR_autopilot_heading_deg =	math.floor(math.fmod((simDR_autopilot_heading_deg + 1), 360.0)	)
			B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg + 1), 360.0))
			if not (B747DR_ap_approach_mode ~= 0 and simDR_autopilot_nav_status ~= 2 and B747DR_ap_lnav_state > 0) then
				simDR_autopilot_heading_deg = ap_hdg_target(B747DR_ap_heading_deg)
			end
		--if B747DR_ap_hdg_sel_mode == 1 then simDR_autopilot_heading_deg = B747DR_ap_heading_deg end
		end
	end
end

function B747_ap_heading_down_CMDhandler(phase, duration)
	if phase == 0 then
		--if B747DR_ap_hdg_sel_mode == 1 then simDR_autopilot_heading_deg = B747DR_ap_heading_deg end
		--simDR_autopilot_heading_deg =	math.floor(math.fmod((simDR_autopilot_heading_deg - 1), 360.0)	)
		--if simDR_autopilot_heading_deg < 0.0 then simDR_autopilot_heading_deg = simDR_autopilot_heading_deg + 360.0 end
		B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg - 1), 360.0))
		if B747DR_ap_heading_deg < 0.0 then
			B747DR_ap_heading_deg = B747DR_ap_heading_deg + 360.0
		end
		if not (B747DR_ap_approach_mode ~= 0 and simDR_autopilot_nav_status ~= 2 and B747DR_ap_lnav_state > 0) then
			simDR_autopilot_heading_deg = ap_hdg_target(B747DR_ap_heading_deg)
		end
	elseif phase == 1 then
		if duration > 0.5 then
			--simDR_autopilot_heading_deg =	math.floor(math.fmod((simDR_autopilot_heading_deg - 1), 360.0)	)
			--if simDR_autopilot_heading_deg < 0.0 then simDR_autopilot_heading_deg = simDR_autopilot_heading_deg + 360.0 end
			B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg - 1), 360.0))
			if B747DR_ap_heading_deg < 0.0 then
				B747DR_ap_heading_deg = B747DR_ap_heading_deg + 360.0
			end
			if not (B747DR_ap_approach_mode ~= 0 and simDR_autopilot_nav_status ~= 2 and B747DR_ap_lnav_state > 0) then
				simDR_autopilot_heading_deg = ap_hdg_target(B747DR_ap_heading_deg)
			end
		--if B747DR_ap_hdg_sel_mode == 1 then simDR_autopilot_heading_deg = B747DR_ap_heading_deg end
		end
	end
end

function B747_ap_bank_limit_up_CMDhandler(phase, duration)
	if phase == 0 then
		B747DR_ap_bank_limit_sel_dial_pos = math.min(B747DR_ap_bank_limit_sel_dial_pos + 1, 5)
		if B747DR_ap_bank_limit_sel_dial_pos == 0 then
			simDR_autopilot_bank_limit = 4
		else
			simDR_autopilot_bank_limit = B747DR_ap_bank_limit_sel_dial_pos
		end
	end
end

function B747_ap_bank_limit_down_CMDhandler(phase, duration)
	if phase == 0 then
		B747DR_ap_bank_limit_sel_dial_pos = math.max(B747DR_ap_bank_limit_sel_dial_pos - 1, 0)
		if B747DR_ap_bank_limit_sel_dial_pos == 0 then
			simDR_autopilot_bank_limit = 4
		else
			simDR_autopilot_bank_limit = B747DR_ap_bank_limit_sel_dial_pos
		end
	end
end

function B747_ap_vertical_speed_up_CMDhandler(phase, duration)
	if phase == 0 then
		if B747DR_ap_vs_window_open == 1 then
			simDR_autopilot_vs_fpm = math.min(6000.0, simDR_autopilot_vs_fpm + 100.0)
			B747DR_autopilot_vs_fpm = simDR_autopilot_vs_fpm
		end
		if B747DR_autopilot_vs_fpm > 0 then
			B747DR_ap_flightPhase = 1
		else
			B747DR_ap_flightPhase = 3
		end
	elseif phase == 1 then
		if duration > 0.5 then
			if B747DR_ap_vs_window_open == 1 then
				simDR_autopilot_vs_fpm = math.min(6000.0, simDR_autopilot_vs_fpm + 100.0)
				B747DR_autopilot_vs_fpm = simDR_autopilot_vs_fpm
			end
		end
	end
end
function B747_ap_vertical_speed_down_CMDhandler(phase, duration)
	if phase == 0 then
		if B747DR_ap_vs_window_open == 1 then
			simDR_autopilot_vs_fpm = math.max(-8000.0, simDR_autopilot_vs_fpm - 100.0)
			B747DR_autopilot_vs_fpm = simDR_autopilot_vs_fpm

			if B747DR_autopilot_vs_fpm > 0 then
				B747DR_ap_flightPhase = 1
			else
				B747DR_ap_flightPhase = 3
			end
		end
	elseif phase == 1 then
		if duration > 0.5 then
			if B747DR_ap_vs_window_open == 1 then
				simDR_autopilot_vs_fpm = math.max(-8000.0, simDR_autopilot_vs_fpm - 100.0)
				B747DR_autopilot_vs_fpm = simDR_autopilot_vs_fpm
			end
		end
	end
end

function setSimAlt()
	--if B747DR_ap_vnav_state == 0 then
		simDR_autopilot_altitude_ft = B747DR_autopilot_altitude_ft
		print("set sim alt")
	--end
end

function B747_ap_altitude_up_CMDhandler(phase, duration)
	if phase == 0 then
		B747DR_autopilot_altitude_ft = math.min(50000.0, B747DR_autopilot_altitude_ft + 100)
		B747DR_ap_lastCommand = simDRTime + 1
		--if B747DR_ap_vnav_state == 0 then
			if is_timer_scheduled(setSimAlt) then
				stop_timer(setSimAlt)
			end
			run_after_time(setSimAlt, 3.0)
		--end
	elseif phase == 1 then
		if duration > 0.5 then
			B747DR_autopilot_altitude_ft = math.min(50000.0, B747DR_autopilot_altitude_ft + 100)
			B747DR_ap_lastCommand = simDRTime + 1
			--if B747DR_ap_vnav_state == 0 then
				if is_timer_scheduled(setSimAlt) then
					stop_timer(setSimAlt)
				end
				run_after_time(setSimAlt, 3.0)
			--end
		end
	end
end

function B747_ap_altitude_down_CMDhandler(phase, duration)
	if phase == 0 then
		B747DR_autopilot_altitude_ft = math.max(0.0, B747DR_autopilot_altitude_ft - 100)
		B747DR_ap_lastCommand = simDRTime + 1
		--if B747DR_ap_vnav_state == 0 then
			if is_timer_scheduled(setSimAlt) then
				stop_timer(setSimAlt)
			end
			run_after_time(setSimAlt, 3.0)
		--end
	elseif phase == 1 then
		if duration > 0.5 then
			B747DR_autopilot_altitude_ft = math.max(0.0, B747DR_autopilot_altitude_ft - 100)
			B747DR_ap_lastCommand = simDRTime + 1
			--if B747DR_ap_vnav_state == 0 then
				if is_timer_scheduled(setSimAlt) then
					stop_timer(setSimAlt)
				end
				run_after_time(setSimAlt, 3.0)
			--end
		end
	end
end
--[[function B747CMD_ap_heading_up_CMDhandler(phase, duration)
end
function B747CMD_ap_heading_down_CMDhandler(phase, duration)
end]]--

--*************************************************************************************--
--** 				            REPLACE X-PLANE COMMANDS                  	    	 **--
--*************************************************************************************--

simCMD_ap_knots_mach_toggle = replace_command("sim/autopilot/knots_mach_toggle", B747_ap_crew(B747_ap_knots_mach_toggle_CMDhandler))

simCMD_ap_airspeed_up = replace_command("sim/autopilot/airspeed_up", B747_ap_crew(B747_ap_airspeed_up_CMDhandler))
simCMD_ap_airspeed_down = replace_command("sim/autopilot/airspeed_down", B747_ap_crew(B747_ap_airspeed_down_CMDhandler))
simCMD_ap_heading_up = replace_command("sim/autopilot/heading_up", B747_ap_crew(B747_ap_heading_up_CMDhandler))
simCMD_ap_heading_down = replace_command("sim/autopilot/heading_down", B747_ap_crew(B747_ap_heading_down_CMDhandler))
simCMD_ap_bank_limit_up = replace_command("sim/autopilot/bank_limit_up", B747_ap_crew(B747_ap_bank_limit_up_CMDhandler))
simCMD_ap_bank_limit_down = replace_command("sim/autopilot/bank_limit_down", B747_ap_crew(B747_ap_bank_limit_down_CMDhandler))
simCMD_ap_vertical_speed_up = replace_command("sim/autopilot/vertical_speed_up", B747_ap_crew(B747_ap_vertical_speed_up_CMDhandler))
simCMD_ap_vertical_speed_down =
	replace_command("sim/autopilot/vertical_speed_down", B747_ap_crew(B747_ap_vertical_speed_down_CMDhandler))
simCMD_ap_altitude_up = replace_command("sim/autopilot/altitude_up", B747_ap_crew(B747_ap_altitude_up_CMDhandler))
simCMD_ap_altitude_down = replace_command("sim/autopilot/altitude_down", B747_ap_crew(B747_ap_altitude_down_CMDhandler))
--B747CMD_ap_heading_up = replace_command("laminar/B747/autopilot/heading_up", B747CMD_ap_heading_up_CMDhandler)
--B747CMD_ap_heading_down = replace_command("laminar/B747/autopilot/heading_down", B747CMD_ap_heading_down_CMDhandler)

--*************************************************************************************--
--** 				          WRAP X-PLANE COMMAND HANDLERS               	    	 **--
--*************************************************************************************-

-- the MCP's heading for X-Plane's heading mode (magnetic): the MCP heading
-- is in the heading reference (5-2 step 5d; FCOM p.1046, ATA22 p.358: the
-- heading modes on the airplane's magnetic or true heading), so true north
-- makes it magnetic with the variation
function ap_hdg_target(sel)
	if B747DR_ap_hdg_ref_true < 0.5 then return sel end
	return (sel + ((simDR_ap_mag_psi - simDR_true_heading + 180) % 360 - 180)) % 360
end
-- the HDG REF switch moved while in HDG SEL: HDG HOLD (FCOM p.1046, ATA22
-- p.352)
local lastHdgRefSwitch=nil
function ap_hdg_ref_hold()
	local sw=B747DR_ap_toggle_sw[30] > 0.5
	if lastHdgRefSwitch~=nil and sw~=lastHdgRefSwitch and B747_afds_roll_is("HDG_SEL") then
		B747_afds_hdg_hold(true)
	end
	lastHdgRefSwitch=sw
end

----- ROUND TO INCREMENT ----------------------------------------------------------------
function roundToIncrement(numberToRound, increment)
	local y = numberToRound / increment
	local q = math.floor(y + 0.5)
	local z = q * increment

	return z
end

-- the HDG HOLD switch (6-3 step 1b): the model
function B747_ap_heading_hold_mode_CMDhandler(phase, duration)
	if phase == 0 then
		B747CMD_fdr_log_headhold:once()
		B747_ap_button_switch_position_target[5] = 1
		B747_afds_hdg_hold(false)
	elseif phase == 2 then
		B747_ap_button_switch_position_target[5] = 0
	end
end

dofile("json/json.lua")
simDR_variation = find_dataref("sim/flightmodel/position/magnetic_variation")
simDR_nav1Freq = find_dataref("sim/cockpit/radios/nav1_freq_hz")
simDR_nav2Freq = find_dataref("sim/cockpit/radios/nav2_freq_hz")
--simDR_nav1crs=find_dataref("sim/cockpit/radios/nav1_course_degm")
--simDR_nav2crs=find_dataref("sim/cockpit/radios/nav2_course_degm")
simDR_radio_nav_obs_deg = find_dataref("sim/cockpit2/radios/actuators/nav_obs_deg_mag_pilot")
simDR_radio_nav1_obs_deg = find_dataref("sim/cockpit/radios/nav1_obs_degt")
simDR_radio_nav2_obs_deg = find_dataref("sim/cockpit/radios/nav2_obs_degt")
simDR_radio_nav1_bearing_deg = find_dataref("sim/cockpit2/radios/indicators/nav1_bearing_deg_mag")
simDR_radio_nav2_bearing_deg = find_dataref("sim/cockpit2/radios/indicators/nav2_bearing_deg_mag")

navAidsJSON = find_dataref("xtlua/navaids")
fmsJSON = find_dataref("xtlua/fms")
function getHeading(lat1, lon1, lat2, lon2)
	b10 = math.rad(lat1)
	b11 = math.rad(lon1)
	b12 = math.rad(lat2)
	b13 = math.rad(lon2)
	retVal =
		math.atan2(
		math.sin(b13 - b11) * math.cos(b12),
		math.cos(b10) * math.sin(b12) - math.sin(b10) * math.cos(b12) * math.cos(b13 - b11)
	)
	return math.deg(retVal)
end
function getHeadingDifference(desireddirection, current_heading)
	error = current_heading - desireddirection
	if (error > 180) then
		error = error - 360
	end
	if (error < -180) then
		error = error + 360
	end
	return error
end

function getDistance(lat1, lon1, lat2, lon2)
	if lat1 == lat2 and lon1 == lon2 then
		return 0
	end
	alat = math.rad(lat1)
	alon = math.rad(lon1)
	blat = math.rad(lat2)
	blon = math.rad(lon2)
	av = math.sin(alat) * math.sin(blat) + math.cos(alat) * math.cos(blat) * math.cos(blon - alon)
	if av > 1 then
		av = 1
	end
	retVal = math.acos(av) * 3440
	return retVal
end

function movePoint(lat1,lon1,distanceInNM,bearing)
	local brngRad = math.rad(bearing)
	local latRad = math.rad(lat1)
	local lonRad = math.rad(lon1)
	local distFrac = distanceInNM / 3440;
	local latitudeResult = math.asin(math.sin(latRad) * math.cos(distFrac) + math.cos(latRad) * math.sin(distFrac) * math.cos(brngRad))
	local a = math.atan2(math.sin(brngRad) * math.sin(distFrac) * math.cos(latRad), math.cos(distFrac) - math.sin(latRad) * math.sin(latitudeResult))
	local longitudeResult = (lonRad + a + 3 * math.pi) % (2 * math.pi) - math.pi;
	lat2 = math.deg(latitudeResult)
    lon2 = math.deg(longitudeResult)

    return lat2, lon2							   
end

function round(x)
	return x >= 0 and math.floor(x + 0.5) or math.ceil(x - 0.5)
end
function int(x)
	return x >= 0 and math.floor(x) or math.ceil(x)
end
-- (6-1/6-2 step 10c) the ILS's tuning is the FMC's (B747.68.xt.fms.lua's
-- update_ils, B747.68.tune_model.lua: the route's destination runway, PARK,
-- A, M, laminar/B747/autopilot/ils_dots); before, B747_fltmgmt_setILS here
-- tuned an ILS near the destination from X-Plane's flight plan's geometry

--*************************************************************************************--
--** 				              WRAP X-PLANE COMMANDS                  	    	 **--
--*************************************************************************************--
simCMD_autopilot_gpss_mode = find_command("sim/autopilot/gpss")

simCMD_autopilot_FMS_mode = find_command("sim/autopilot/FMS")
simCMD_autopilot_heading_hold_mode =
	replace_command("sim/autopilot/heading_hold", B747_ap_crew(B747_ap_heading_hold_mode_CMDhandler))
simCMD_autopilot_appr_mode = find_command("sim/autopilot/approach")

--*************************************************************************************--
--** 					           OBJECT CONSTRUCTORS         	    	    		 **--
--*************************************************************************************--

--*************************************************************************************--
--** 				                 CREATE OBJECTS        	         				 **--
--*************************************************************************************--

--*************************************************************************************--
--** 				                SYSTEM FUNCTIONS             	    			 **--
--*************************************************************************************--

----- TERNARY CONDITIONAL ---------------------------------------------------------------
function B747_ternary(condition, ifTrue, ifFalse)
	if condition then
		return ifTrue
	else
		return ifFalse
	end
end

----- ANIMATION UNILITY -----------------------------------------------------------------
function B747_set_ap_animation_position(current_value, target, min, max, speed)
	if target >= (max - 0.001) and current_value >= (max - 0.01) then
		return max
	elseif target <= (min + 0.001) and current_value <= (min + 0.01) then
		return min
	else
		return current_value + ((target - current_value) * (speed * SIM_PERIOD))
	end
end

---- BUTTON SWITCH POSITION ANIMATION ---------------------------------------------------
function B747_ap_button_switch_animation()
	for i = 0, NUM_AUTOPILOT_BUTTONS - 1 do
		B747DR_ap_button_switch_position[i] =
			B747_set_ap_animation_position(
			B747DR_ap_button_switch_position[i],
			B747_ap_button_switch_position_target[i],
			0.0,
			1.0,
			30.0
		)
	end
end

----- VERTICAL SPEED MODE ---------------------------------------------------------------
function B747_ap_vs_mode()
	----- WINDOW
	B747DR_ap_vs_window_open = B747_ternary(simDR_autopilot_vs_status >= 1 and B747DR_ap_vnav_state < 2 and simDR_autopilot_alt_hold_status<2 and B747DR_autopilot_gs_status < 2, 1, 0)

	----- VVI FOR ANIMATION

	B747DR_ap_vvi_fpm = math.abs(simDR_autopilot_vs_fpm)

	----- THOUSANDS DIGIT HIDE/SHOW
	B747DR_ap_vs_show_thousands = B747_ternary(B747DR_ap_vs_window_open == 1 and B747DR_ap_vvi_fpm >= 1000, 1, 0)
end

-- (the standard atmosphere's CAS of a Mach, ap_mach_cas: above
-- B747_updateIASWindow)

----- IAS/MACH MODE ---------------------------------------------------------------------
function B747_ap_ias_mach_mode()
	-- (2026-11-24, the stage 4 review's AFDS-3: the old go-around's -2 is
	-- gone, so its end above 1,500 ft too: afds_sync)
	----- SET THE IAS/MACH WINDOW STATUS
	if B747DR_switchingIASMode == 0 and (B747DR_ap_vnav_state < 2 or getVNAVState("manualVNAVspd") == 1) then --inop until we know speed!
		B747DR_ap_ias_mach_window_open = 1
	else
		B747DR_ap_ias_mach_window_open = 0
	end
	-- (6-1/6-2 step 9d3) speed intervention for the FMC (ATA34_2 p.623: a
	-- discrete to the FMC): the window opened with VNAV engaged; not dropped
	-- while the IAS/MACH units switch (the window shut for that quarter
	-- second)
	local spdInt = (B747DR_ap_vnav_state == 2 and getVNAVState("manualVNAVspd") == 1) and 1 or 0
	if B747DR_ap_spd_intervention ~= spdInt then B747DR_ap_spd_intervention = spdInt end
	local ap_dial_airspeed = simDR_autopilot_airspeed_kts -- READ THE CURRENT AIRSPEED SETTING
	local ap_simDR_autopilot_airspeed_is_mach = simDR_autopilot_airspeed_is_mach -- READ THE CURRENT mach SETTING

	----- AUTO-SWITCH AUTOPILOT IAS/MACH WINDOW AIRSPEED MODE
	-- (2026-11-07, step 9i's review, finding 4) with VNAV off or armed (the
	-- MCP's speed flown: vnav_state under 2); before, off only, and the arm
	-- waiting for the FMC's data can last. (2026-11-11 review) In VNAV's
	-- speed intervention too: the window open, its speed flown (FCOM p.643:
	-- the window changes from IAS to Mach at about M.840 in the climb, back
	-- at about 310 kt in the descent); before, the window kept IAS climbing
	-- through M.86. (2026-11-13) Climbing or descending on the inertial V/S
	-- (B747_afds_alt); before, X-Plane's Captain's VSI
	local mcpSpd = B747DR_ap_vnav_state < 2 or getVNAVState("manualVNAVspd") == 1
	if simDR_airspeed_mach < 0.40 and B747DR_switchingIASMode == 0 and mcpSpd then
		if B747_afds_ivs() < -250.0 then
			if ap_simDR_autopilot_airspeed_is_mach == 1 then
				--simDR_autopilot_airspeed_kts = ap_dial_airspeed								-- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_lastap_dial_airspeed = simDR_autopilot_airspeed_kts
				simDR_autopilot_airspeed_is_mach = 0 -- CHANGE TO KNOTS
				B747DR_ap_ias_mach_window_open = 0 -- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_switchingIASMode = 1
				print("AUTO-SWITCH AUTOPILOT IAS/MACH WINDOW AIRSPEED MODE")
				run_after_time(B747_updateIASWindow, 0.25) --update target
			end
		end
	end
    --D6-30151-481 4.10.4/5
	if simDR_airspeed_mach > 0.84 and B747DR_switchingIASMode == 0 and mcpSpd then
		if B747_afds_ivs() > 250.0 then
			if ap_simDR_autopilot_airspeed_is_mach == 0 then
				B747DR_lastap_dial_airspeed = simDR_autopilot_airspeed_kts
				--simDR_autopilot_airspeed_kts = ap_dial_airspeed								-- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				simDR_autopilot_airspeed_is_mach = 1 -- CHANGE TO KNOTS
				B747DR_ap_ias_mach_window_open = 0 -- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_switchingIASMode = 1
				run_after_time(B747_updateIASWindow, 0.25) --update target
			end
		end
	end
	if simDR_autopilot_airspeed_kts > 310 and B747DR_switchingIASMode == 0 and mcpSpd then
		if B747_afds_ivs() < -250.0 then
			if ap_simDR_autopilot_airspeed_is_mach == 1 then
				B747DR_lastap_dial_airspeed = simDR_autopilot_airspeed_kts
				--simDR_autopilot_airspeed_kts = ap_dial_airspeed								-- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				simDR_autopilot_airspeed_is_mach = 0 -- CHANGE TO KNOTS
				B747DR_ap_ias_mach_window_open = 0 -- WRITE THE NEW VALUE TO FORCE CONVERSION TO CORRECT UNITS
				B747DR_switchingIASMode = 1
				run_after_time(B747_updateIASWindow, 0.25) --update target
			end
		end
	end
	----- SET THE IAS/MACH TUMBLER VALUE
	if B747DR_ap_ias_mach_window_open == 1 and simDR_autopilot_airspeed_is_mach == 1 then
		B747DR_ap_mach_decimal_visibiilty = 1
	else
		B747DR_ap_mach_decimal_visibiilty = 0
	end

	local minSafeSpeed = B747DR_airspeed_Vmc + 10
	local maxSafeSpeed = B747DR_airspeed_Vmo

	if simDR_flap_ratio_control > 0 then
		if simDR_flap_ratio_control <= 0.168 then --flaps 1
			maxSafeSpeed =275
		elseif simDR_flap_ratio_control <= 0.34 then --flaps 5
			maxSafeSpeed = 255
		elseif simDR_flap_ratio_control <= 0.5 then --flaps 10
			maxSafeSpeed = 235
			minSafeSpeed = minSafeSpeed - 5
		elseif simDR_flap_ratio_control <= 0.668 then --flaps 20
			maxSafeSpeed = 225
			minSafeSpeed = minSafeSpeed - 5
		elseif simDR_flap_ratio_control <= 0.84 then --flaps 25
			maxSafeSpeed = 200
			minSafeSpeed = minSafeSpeed - 9
		elseif simDR_flap_ratio_control <= 1.0 then --flaps 30
			maxSafeSpeed = 175
			minSafeSpeed = minSafeSpeed - 9
		end
	end
	local maxmach = B747DR_airspeed_Mms

	if B747DR_switchingIASMode == 0 then
		if simDR_autopilot_airspeed_is_mach == 0 then
			B747DR_ap_ias_bug_value = B747DR_ap_ias_dial_value
			if B747DR_ap_ias_dial_value < minSafeSpeed then
				simDR_autopilot_airspeed_kts = minSafeSpeed
			else
				simDR_autopilot_airspeed_kts = math.min(B747DR_ap_ias_dial_value, maxSafeSpeed)
			end
		elseif simDR_autopilot_airspeed_is_mach == 1 and B747DR_ap_ias_dial_value * 0.01 > 0.4 then
			B747DR_ap_ias_mach_dial_value = B747DR_ap_ias_dial_value * 0.01

			-- (2026-11-06) the window's Mach is the command speed, and the
			-- maximum speed only limits it (FCOM p.642: the A/T holds the IAS
			-- or Mach in the window "subject to minimum and maximum speed
			-- limits"; p.675). The original aircraft's code compared the
			-- target already set: once at the limit (Vmo - 10 kt: M.899 at
			-- FL310, M.901 at FL350), the window's Mach was never taken again,
			-- a lower one too, until FLCH or IAS/MACH pushed twice. Every air
			-- start ended there: the FMC's in-flight set-up winds the window
			-- in knots, 259 read as M2.59 (the perf kit, PERF_SIMBRIEF).
			-- The margins (10 kt, 20 in FLCH and VNAV's descent) are the
			-- original's; FCOM p.675 gives the FMC's as 5 kt. maxkts is no
			-- longer written: no module reads it, and writing it decoded and
			-- wrote the FMC's whole data (setFMSData) from this module.
			local mach = math.min(B747DR_ap_ias_dial_value * 0.01, maxmach - 0.01) ---roundToIncrement(B747DR_ap_ias_dial_value, 1) * 0.01
			local cap = maxSafeSpeed - 10
			if simDR_autopilot_flch_status ~= 0 or B747DR_ap_inVNAVdescent ~= 0 then
				cap = maxSafeSpeed - 20 --flch/descent overspeed
			end
			if ap_mach_cas(mach, simDR_ap_mach_press_alt) > cap then
				B747DR_ap_ias_bug_value = cap
				simDR_autopilot_airspeed_kts = cap
			else
				B747DR_ap_ias_bug_value = simDR_autopilot_airspeed_kts
				simDR_autopilot_airspeed_kts_mach = mach
			end
		end
	end
	if simDR_ind_airspeed_kts_pilot < B747DR_ap_ias_bug_value then
		if B747DR_ap_ias_bug_value - simDR_ind_airspeed_kts_pilot > 60 then
			B747DR_ap_ias_bug_value_pfd = simDR_ind_airspeed_kts_pilot + 60
		else
			B747DR_ap_ias_bug_value_pfd = B747DR_ap_ias_bug_value
		end
	else
		if simDR_ind_airspeed_kts_pilot - B747DR_ap_ias_bug_value > 57.5 then
			B747DR_ap_ias_bug_value_pfd = simDR_ind_airspeed_kts_pilot - 57.5
		else
			B747DR_ap_ias_bug_value_pfd = B747DR_ap_ias_bug_value
		end
	end
end


-- (2026-11-24, stage 4 review FMC-9; notes/ATA-34-61-FMC.md §177.6) the old
-- AP's setDistances (its T/D as (CRZ ALT - E/D) / 290 NM, the remaining
-- distance, the T/D's position) taken out: nothing called it (its
-- datarefs stayed 0); the FMC's T/D is VNAV's (B747_fms_vnav_td)

----- ALTITUDE SELECTED -----------------------------------------------------------------
function B747_getCurrentWayPoint(fmsO)
	if table.getn(fmsO)<B747DR_fmscurrentIndex then
		simDR_override_fms_progress=0
		B747_getCurrentWayPoint_default(fmsO)
	else
		B747_getCurrentWayPoint_function(fmsO)
	end
end

function B747_getCurrentWayPoint_function(fmsO)
	
	if simDR_radarAlt1<1000 and simDR_vvi_fpm_pilot < 500.0 then return end --surpress during final/on ground
	if (B747DR_fmscurrentIndex>1 and fmsO[B747DR_fmscurrentIndex-1][8]=="PPOS") then
		simDR_override_fms_progress=0
		--print("simDR_override_fms_progress B747DR_fmscurrentIndex="..B747DR_fmscurrentIndex)
		B747_getCurrentWayPoint_default(fmsO)
		return
	end
	simDR_override_fms_progress=1
	local best=0
	local bestOffTrack=100 --can offset 99 miles
	local bestheadingDiff=180
	local minPhaseLeg=2
	local maxPhaseLeg=(table.getn(fmsO)-2)
	if B747DR_fmscurrentIndex<3 then bestheadingDiff=110 end
	local dToAP=100
	if maxPhaseLeg>3 and fmsO[table.getn(fmsO)][2] == 1 and B747DR_fmscurrentIndex>1 then
		dToAP=getDistance(simDR_latitude,simDR_longitude,fmsO[table.getn(fmsO)][5],fmsO[table.getn(fmsO)][6])
		local dToAP2=getDistance(fmsO[B747DR_fmscurrentIndex][5],fmsO[B747DR_fmscurrentIndex][6],fmsO[table.getn(fmsO)][5],fmsO[table.getn(fmsO)][6])
		if dToAP<40 and dToAP2<40 then
			--print("dToAP "..dToAP)
			minPhaseLeg=math.max(B747DR_fmscurrentIndex-1,3)
			maxPhaseLeg=math.min(minPhaseLeg+4,(table.getn(fmsO)-2))
			bestheadingDiff=120
		end
	end
	local canNew=true
	if B747DR_fmscurrentIndex>1 then
		local dToNext=getDistance(simDR_latitude,simDR_longitude,fmsO[B747DR_fmscurrentIndex][5],fmsO[B747DR_fmscurrentIndex][6])
		dFromLast=getDistance(simDR_latitude,simDR_longitude,fmsO[B747DR_fmscurrentIndex-1][5],fmsO[B747DR_fmscurrentIndex-1][6])
		trackLength=getDistance(fmsO[B747DR_fmscurrentIndex-1][5],fmsO[B747DR_fmscurrentIndex-1][6],fmsO[B747DR_fmscurrentIndex][5],fmsO[B747DR_fmscurrentIndex][6])
		local track=getTriSpaceSolver(trackLength,dFromLast,dToNext)
		if track[1]<math.max(trackLength-5,trackLength*2/3) then
			canNew=false
			--print("In current track "..B747DR_fmscurrentIndex.." "..minPhaseLeg.."->"..maxPhaseLeg)
		end
		-- UNABLE RNP: the FMC's ANP over its RNP (6-1/6-2 step 10a:
		-- B747.68.xt.fms.lua's update_navperf), not the cross-track
	end
	--print("Start Track Data "..minPhaseLeg.."->"..maxPhaseLeg)
	if canNew then
		for i = minPhaseLeg, maxPhaseLeg, 1 do --last is always the airport, never go past last track

			local dFromLast=0.1
			local trackLength=1
			local dToNext=getDistance(simDR_latitude,simDR_longitude,fmsO[i][5],fmsO[i][6])

			if i>1 then
				dFromLast=getDistance(simDR_latitude,simDR_longitude,fmsO[i-1][5],fmsO[i-1][6])
				trackLength=getDistance(fmsO[i-1][5],fmsO[i-1][6],fmsO[i][5],fmsO[i][6])
			else
				trackLength=dToNext+0.11
			end

			
			
			if trackLength>0.1 then
				local track=getTriSpaceSolver(trackLength,dFromLast,dToNext)
				
				local thisHeading=0
				if i>1 then
					thisHeading=getHeading(fmsO[i-1][5],fmsO[i-1][6],fmsO[i][5],fmsO[i][6])
				else
					thisHeading=getHeading(simDR_latitude,simDR_longitude,fmsO[i][5],fmsO[i][6])
					track[2]=dToNext
				end
				local headingmatch=math.abs(getHeadingDifference(simDR_true_heading,thisHeading))
				--[[if headingmatch>45 then
					track[1]=track[1]-3
				end]]--
				--print("Track Data "..fmsO[i][8].." "..track[1].." "..track[2].." "..dFromLast.." "..dToNext.." "..trackLength.." "..headingmatch)
				if track[1]>0 and track[1]<trackLength and track[2]<100 and (headingmatch<bestheadingDiff) then
					--print("In Track to waypoint="..i)
					if track[2]<bestOffTrack then
						bestOffTrack=track[2]
						
						local nextHeading=getHeading(fmsO[i][5],fmsO[i][6],fmsO[i+1][5],fmsO[i+1][6])
						local headingChange=math.abs(getHeadingDifference(nextHeading,thisHeading))
						local pemptNext=B747_rescale(0,1,160,20,headingChange)
						pemptNext=math.min( pemptNext,8)
						pemptNext=B747_rescale(120,pemptNext/5,320,pemptNext,simDR_groundspeed)
						if track[1]>math.max((trackLength-pemptNext),0.5) then
							--print("End of Track to waypoint "..headingChange.." "..pemptNext)
							best=i+1
							bestheadingDiff=headingmatch
						else
							--print("End of Track to waypoint "..headingChange.." "..pemptNext)
							best=i
							bestheadingDiff=headingmatch
						end
					end
				end
			end
		end
		--if best==1 then best=2 end
		
		B747DR_ap_lnav_xtk_error=bestOffTrack
		--print("best Track to waypoint="..best.." / "..bestOffTrack)
		if best>0 and (best>B747DR_fmscurrentIndex or best<B747DR_fmscurrentIndex-1) and B747DR_fmscurrentIndex ~=best then
			B747_set_fms_current(best)
			B747DR_fmscurrentIndex = best
			if B747DR_ap_lnav_state == 2 then
				B747DR_ap_lnavHeading_mode = best
			end
			
			print("B747DR_fmscurrentIndex="..best)
			setVNAVState("recalcAfter", best)
		elseif B747DR_fmscurrentIndex == 0 and maxPhaseLeg>2 and fmsO[2][2]~=2048 then
			B747DR_fmscurrentIndex = 2
			B747_set_fms_current(2)
			B747DR_ap_lnav_xtk_target=0 --target no track offset
			--print("B747DR_fmscurrentIndex="..1)
			setVNAVState("recalcAfter", 1)
		end
	end
	if B747DR_ap_lnavHeading_mode>0 and best<B747DR_ap_lnavHeading_mode then
		best=B747DR_ap_lnavHeading_mode
	elseif B747DR_ap_lnavHeading_mode ~=B747DR_fmscurrentIndex and B747DR_fmscurrentIndex>1 and B747DR_ap_lnav_state == 2 then
		B747DR_ap_lnavHeading_mode = B747DR_fmscurrentIndex
	end
end

function B747_getCurrentWayPoint_default(fmsO)
	B747DR_ap_lnavHeading_mode = 0
	for i = 1, table.getn(fmsO), 1 do
		--print("FMS j="..fmsJSON)

		if fmsO[i][10] == true then
			B747DR_fmscurrentIndex = i
			B747DR_ap_lnavHeading_mode = B747DR_fmscurrentIndex
			if i>1 then
				local dFromLast=getDistance(simDR_latitude,simDR_longitude,fmsO[i-1][5],fmsO[i-1][6])
				local dToNext=getDistance(simDR_latitude,simDR_longitude,fmsO[i][5],fmsO[i][6])
				local trackLength=getDistance(fmsO[i-1][5],fmsO[i-1][6],fmsO[i][5],fmsO[i][6])
				local track=getTriSpaceSolver(trackLength,dFromLast,dToNext)
				B747DR_ap_lnav_xtk_error=track[2]
				--print("Track Data "..track[1].." "..track[2].." "..dFromLast.." "..dToNext.." "..trackLength)
			end
			setVNAVState("recalcAfter", i)
			break
		end
	end
end

function B747_ap_altitude(fms)
	local currentapAlt = simDR_autopilot_altitude_ft
	B747DR_ap_alt_show_thousands = B747_ternary(B747DR_autopilot_altitude_ft > 999.9, 1.0, 0.0)
	B747DR_ap_alt_show_tenThousands = B747_ternary(B747DR_autopilot_altitude_ft > 9999.99, 1.0, 0.0)
	local vvi_status = simDR_autopilot_vs_status
	local servoStatus = simDR_autopilot_servos_on
	local numAPengaged = B747DR_ap_cmd_L_mode + B747DR_ap_cmd_C_mode + B747DR_ap_cmd_R_mode

	-- (2026-11-13) on the inertial V/S and the Captain's PFD altitude (the
	-- Captain's selected ADC: B747_afds_alt); before, X-Plane's Captain's
	-- VSI and altimeter
	B747DR_alt_capture_window = B747_rescale(0,200,3000,1000,math.abs(B747_afds_ivs()))
	local pfdAlt = B747DR_afds_alt_capt
	if pfdAlt < B747DR_autopilot_altitude_ft then
		if B747DR_autopilot_altitude_ft - pfdAlt > 400 then
			B747DR_autopilot_altitude_ft_pfd = pfdAlt + 400
		else
			B747DR_autopilot_altitude_ft_pfd = B747DR_autopilot_altitude_ft
		end
	else
		if pfdAlt - B747DR_autopilot_altitude_ft > 380 then
			B747DR_autopilot_altitude_ft_pfd = pfdAlt - 380
		else
			B747DR_autopilot_altitude_ft_pfd = B747DR_autopilot_altitude_ft
		end
	end

	--print("B747_ap_altitude")
	--local fms = json.decode(fmsJSON)
	-- 	if table.getn(fms)<2 or fms[table.getn(fms)][2] ~= 1 then
	-- 	  B747DR_ap_vnav_state=0
	-- 	  return
	-- 	end --no nav
	-- (2026-11-24, stage 4 review FMC-9) SIM CONFIG's CONFIG PAUSE (vnav_pause)
	-- the FMC's now, with VNAV's T/D (B747.68.xt.fms.lua's
	-- B747_fms_simopts_update): the old AP's T/D and remaining distance here
	-- stayed 0 (setDistances never called), the pause never came
	-- (the FMC's VNAV not valid no longer cancels VNAV's arm nor ends it:
	-- the FMC's step 9i, ATA22 p.340-341; before, step 9c, here)
end
--OLD button functions
--[[

]]
function B747_ap_appr_mode_beforeCMDhandler(phase, duration)
	if phase == 0 then
		--simCMD_autopilot_appr_mode:once()
		B747CMD_fdr_log_app:once()
		B747_ap_button_switch_position_target[9] = 1
		-- the AFDS model (6-3 step 1d): LOC and G/S armed, the second push;
		-- with no ILS too (the old one posted RW/ILS CRS ERROR, the FMC's
		-- message for an ILS course not the runway's); the MCP's heading to
		-- the course at LOC's capture (the old switch set it at once); with a
		-- channel engaged the others armed for multi-channel (step 4a; before,
		-- all engaged at once)
		B747_afds_app()
		B747DR_ap_lastCommand = simDRTime
	elseif phase == 2 then
		B747_ap_button_switch_position_target[9] = 0 -- SET THE LOC SWITCH ANIMATION TO "OUT"
	end
end

function B747_ap_switch_loc_mode_CMDhandler(phase, duration)
	if phase == 0 then
		--simCMD_autopilot_nav_mode:once()
		B747CMD_fdr_log_loc:once()
		B747_ap_button_switch_position_target[8] = 1
		-- the AFDS model (6-3 step 1d): armed, the second push, a localizer
		-- approach from APP; with no ILS too (the old one posted RW/ILS CRS
		-- ERROR)
		B747_afds_loc()
		B747DR_ap_lastCommand = simDRTime
	elseif phase == 2 then
		B747_ap_button_switch_position_target[8] = 0 -- SET THE LOC SWITCH ANIMATION TO "OUT"
	end
end

B747CMD_autopilot_appr_mode =
	deferred_command("laminar/B747/autopilot/approach", "APP Switch", B747_ap_appr_mode_beforeCMDhandler)
B747CMD_ap_switch_loc_mode =
	deferred_command(
	"laminar/B747/autopilot/button_switch/loc_mode",
	"A/P Localizer Mode Switch",
	B747_ap_switch_loc_mode_CMDhandler
)
----- APPROACH MODE ---------------------------------------------------------------------

function B747_ap_appr_mode()
	-- the approach's modes and channels are the AFDS model's (6-3 steps 1d
	-- and 4a)
end



----- FLIGHT MODE ANNUNCIATORS ----------------------------------------------------------

-- (the old autoland, B747.autoland.lua, is gone: 6-3 step 4c)
dofile("B747.70.xt.autopilot.monitor.lua")
function fma_rollModes()
	local numAPengaged = B747DR_ap_cmd_L_mode + B747DR_ap_cmd_C_mode + B747DR_ap_cmd_R_mode
	if numAPengaged>0 or B747DR_ap_fd_shown_capt == 1 or B747DR_ap_fd_shown_fo == 1 then
		B747BR_showFMA=1
	else
		B747BR_showFMA=0
	end
	-- everything off with neither the A/P nor a F/D (FCOM p.660; the AFDS
	-- model clears the old state as it happens: 6-3 step 1a)
	if numAPengaged == 0 and B747DR_ap_fd_shown_capt == 0 and B747DR_ap_fd_shown_fo == 0 then
		B747DR_ap_FMA_armed_roll_mode = 0
		B747DR_ap_FMA_active_roll_mode = 0
		return
	end
	-- the AFDS model's roll modes (6-3 step 1b), the old LOC and TO/GA
	-- first, the old arms of LOC and ROLLOUT after LNAV's
	B747DR_ap_FMA_active_roll_mode, B747DR_ap_FMA_armed_roll_mode = B747_afds_roll_fma()
end
local restoreAlt=0
function restoreAltFunc()
	simDR_autopilot_altitude_ft=restoreAlt
end
-- the approach's states are the AFDS model's (6-3 step 1d: its sync
-- writes them; the old latch with a F/D ON and its "recover" are gone)
function glideSlopeLOCProgress()
end
function fma_PitchModes()
	local numAPengaged = B747DR_ap_cmd_L_mode + B747DR_ap_cmd_C_mode + B747DR_ap_cmd_R_mode
	-- everything off with neither the A/P nor a F/D (FCOM p.660; the old
	-- capture window showed ALT near the MCP altitude without a mode)
	if numAPengaged == 0 and B747DR_ap_fd_shown_capt == 0 and B747DR_ap_fd_shown_fo == 0 then
		B747DR_ap_FMA_armed_pitch_mode = 0
		B747DR_ap_FMA_active_pitch_mode = 0
		return
	end
	-- the old G/S (until 6-3 step 1d) ends VNAV
	if B747DR_autopilot_gs_status == 2 then
		B747DR_ap_vnav_state = 0
		B747DR_ap_inVNAVdescent = 0
		B747DR_ap_flightPhase = 4
		B747DR_ap_thrust_mode = 0
	end
	-- the AFDS model's pitch modes (6-3 step 1c), the old G/S and TO/GA
	-- first, VNAV's sub-mode the old VNAV's
	local active, armed = B747_afds_pitch_fma()
	-- on the ground only TO/GA: the old pitch law goes by this number and
	-- would move the elevator for V/S or ALT with the A/P engaged on the
	-- ground (as the old FMA did, until 6-3 step 3)
	if simDR_onGround == 1 and active ~= 1 then active = 0 end
	B747DR_ap_FMA_active_pitch_mode, B747DR_ap_FMA_armed_pitch_mode = active, armed
end

function B747_ap_fma(fms)
	-- the flight directors' roll: the roll laws' command (6-3 steps 2a and
	-- 2b; NCD centred until the mode failures, step 5), else X-Plane's (none
	-- of the modes now)
	local fdRoll = B747DR_ap_target_roll
	if B747DR_ap_roll_law == 1 then
		fdRoll = B747DR_ap_roll_valid == 1 and B747DR_ap_roll_cmd or simDR_capt_roll
	end
	B747DR_capt_ap_roll = B747_animate_value(B747DR_capt_ap_roll, fdRoll - simDR_capt_roll, -25, 25, 10)
	B747DR_fo_ap_roll = B747_animate_value(B747DR_fo_ap_roll, fdRoll - simDR_fo_roll, -25, 25, 10)
	--B747DR_capt_ap_roll=B747DR_ap_target_roll-simDR_capt_roll
	--B747DR_fo_ap_roll=B747DR_ap_target_roll-simDR_fo_roll
	glideSlopeLOCProgress()
	-- (the old autoland is gone, 6-3 step 4c: FLARE, NOSE LETDOWN, the
	-- retard and ROLLOUT are the AFDS model's; before, with LAND 3 or 2 it
	-- returned here and the FMAs froze at the LAND's engage)
	local numAPengaged = B747DR_ap_cmd_L_mode + B747DR_ap_cmd_C_mode + B747DR_ap_cmd_R_mode
	-- the A/T and its FMA (the FMC's step 9f1: afds_at; before, an if chain
	-- here over the flags the A/T's writers had left)
	afds_at()

	-- (LNAV engages in the AFDS model: 6-3 step 1b)

	if B747DR_ap_fd_shown_capt == 0 and B747DR_ap_fd_shown_fo == 0 and numAPengaged == 0 then
		B747DR_ap_approach_mode = 0
	end
	fma_rollModes()
	fma_PitchModes()
end

function ap_reset()
	print("full reset AP in B747_ap_afds")
	B747CMD_ap_reset:once()
	B747DR_ap_lastCommand=simDRTime
end

local B747_ap_AFDS_status_annun = 0
-- (N19-WARN-05) the STATUS slots (B747.87.xt.warning.lua): G/S ANTENNA L, C,
-- R 148-150, NO LAND 3 166, NO AUTOLAND 167; the G/S antenna switch watch
-- below 700 ft RA (ATA22 p.216)
local AP_STATUS_GS_ANTENNA, AP_STATUS_NO_LAND3, AP_STATUS_NO_AUTOLAND = 148, 166, 167
local AP_GS_SWITCH_RA = 700
function set_afds_status(value)
	if value ~= B747_ap_AFDS_status_annun then
		print("Set AFDS=" .. value .. " @ " .. simDR_radarAlt1 .. "feet")
	end
	B747_ap_AFDS_status_annun = value
	if value == 1 then
		if B747DR_ap_fd_shown_capt == 1 then
			B747DR_ap_AFDS_status_annun_pilot = value
		else
			B747DR_ap_AFDS_status_annun_pilot = 0
		end
		if B747DR_ap_fd_shown_fo == 1 then
			B747DR_ap_AFDS_status_annun_copilot = value
		else
			B747DR_ap_AFDS_status_annun_copilot = 0
		end
	else
		B747DR_ap_AFDS_status_annun_pilot = value
		B747DR_ap_AFDS_status_annun_copilot = value
	end
end
---- AFDS STATUS -------------------------------------------------------------------------
function B747_ap_afds()
	local numAPengaged = B747DR_ap_cmd_L_mode + B747DR_ap_cmd_C_mode + B747DR_ap_cmd_R_mode
	-- (the engage state is the AFDS model's: 6-3 step 1a)
	if numAPengaged == 0 then
		B747DR_ap_autoland = 0
	end
	-- the AFDS model's status (6-3 step 4a): FD, CMD, or below 1,500 ft in
	-- a multi-channel approach LAND 3, LAND 2 or NO AUTOLAND (before, LAND
	-- 3 and 2 by the channels engaged only, and NO AUTOLAND for a single
	-- channel approach below 1,500 ft)
	local status = B747_afds_model.status(afds)
	set_afds_status(status)
	-- the autoland capability's EICAS message (step 5b) at the model's level:
	-- NO AUTOLAND caution [49] or advisory [246], NO LAND 3 caution [50] or
	-- advisory [248] (B747.87.xt.warning.lua). Before, the advisory [246]
	-- came with the PFD's NO AUTOLAND and nothing else
	local a, lv = afds.alert, afds.alert_level
	local function put(arr, i, on)
		local v = on and 1 or 0
		if arr[i] ~= v then arr[i] = v end
	end
	put(B747DR_CAS_caution_status, 49, a == "NO_AUTOLAND" and lv == "caution")
	put(B747DR_CAS_caution_status, 50, a == "NO_LAND3" and lv == "caution")
	put(B747DR_CAS_advisory_status, 246, a == "NO_AUTOLAND" and lv == "advisory")
	put(B747DR_CAS_advisory_status, 248, a == "NO_LAND3" and lv == "advisory")
	-- (N19-WARN-05) STATUS NO LAND 3 [166] and NO AUTOLAND [167]: the FCCs'
	-- watch on the G/S antenna switch, active with multi-channel engaged
	-- below 700 ft RA: one switch failed NO LAND 3, two or more NO AUTOLAND
	-- (ATA22 p.216). The switches failed as the EIUs' STATUS G/S ANTENNA L,
	-- C, R [148-150] show them (the nav module's ILS antenna model: the
	-- FCCs' watch on the same relays, estimate); shown while the watch is
	-- active (how long it stays: no source, estimate)
	local gs_fail = 0
	if B747_afds_model.engaged(afds) >= 2 and simDR_radarAlt1 < AP_GS_SWITCH_RA then
		for i = 0, 2 do
			if B747DR_ap_CAS_status[AP_STATUS_GS_ANTENNA + i] > 0.5 then gs_fail = gs_fail + 1 end
		end
	end
	put(B747DR_ap_CAS_status, AP_STATUS_NO_LAND3, gs_fail == 1)
	put(B747DR_ap_CAS_status, AP_STATUS_NO_AUTOLAND, gs_fail >= 2)
end

----- FLIGHT MODE ANNUNCIATORS MODE CHANGE BOX ------------------------------------------
function B747_AFDS_status_mode_chg_timeout()
	B747DR_ap_AFDS_mode_box_status_pilot = 0
	B747DR_ap_AFDS_mode_box_status_copilot = 0
end

function B747_AFDS_status_mode_chg2_timeout()
	B747DR_ap_AFDS_mode_box2_status_pilot = 0
	B747DR_ap_AFDS_mode_box2_status_copilot = 0
end

function B747_at_mode_chg_timeout()
	B747DR_ap_FMA_autothrottle_mode_box_status = 0
end

function B747_roll_mode_chg_timeout()
	B747DR_ap_roll_mode_box_status = 0
end

function B747_pitch_mode_chg_timeout()
	B747DR_ap_pitch_mode_box_status = 0
end

function B747_ap_afds_fma_mode_change()
	-- AFDS STATUS
	if B747_ap_AFDS_status_annun ~= B747_ap_last_AFDS_status then
		if B747_ap_AFDS_status_annun == 0 then -- MODE IS "NONE"
			if is_timer_scheduled(B747_AFDS_status_mode_chg2_timeout) == true then -- TEST IF TIMER IS RUNNING
				stop_timer(B747_AFDS_status_mode_chg2_timeout) -- KILL THE TIMER
			end
			B747DR_ap_AFDS_mode_box_status_pilot = 0
			B747DR_ap_AFDS_mode_box_status_copilot = 0
			B747DR_ap_AFDS_mode_box2_status_pilot = 0
			B747DR_ap_AFDS_mode_box2_status_copilot = 0
		elseif B747_ap_AFDS_status_annun > 0 and B747_ap_AFDS_status_annun < 5 then -- MODE IS NOT "NONE" AND NOT "NO AUTOLAND"
			if B747DR_ap_fd_shown_capt == 1 then
				B747DR_ap_AFDS_mode_box_status_pilot = 1
			else
				B747DR_ap_AFDS_mode_box2_status_pilot = 0
			end -- SHOW THE MODE CHANGE BOX
			if B747DR_ap_fd_shown_fo == 1 then
				B747DR_ap_AFDS_mode_box_status_copilot = 1
			else
				B747DR_ap_AFDS_mode_box2_status_copilot = 0
			end -- SHOW THE MODE CHANGE BOX                                          -- SHOW THE MODE CHANGE BOX
			if is_timer_scheduled(B747_AFDS_status_mode_chg_timeout) == false then -- CHECK TIMEOUT STATUS
				run_after_time(B747_AFDS_status_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			else
				stop_timer(B747_AFDS_status_mode_chg_timeout) -- STOP PREVIOUS TIMER
				run_after_time(B747_AFDS_status_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			end
		elseif B747_ap_AFDS_status_annun == 5 then -- MODE IS "NO AUTOLAND"
			B747DR_ap_AFDS_mode_box_status_pilot = 0
			B747DR_ap_AFDS_mode_box_status_copilot = 0
			if B747DR_ap_fd_shown_capt == 1 then
				B747DR_ap_AFDS_mode_box2_status_pilot = 1
			end -- SHOW THE MODE CHANGE BOX
			if B747DR_ap_fd_shown_fo == 1 then
				B747DR_ap_AFDS_mode_box2_status_copilot = 1
			end -- SHOW THE MODE CHANGE BOX
			if is_timer_scheduled(B747_AFDS_status_mode_chg2_timeout) == false then -- CHECK TIMEOUT STATUS
				run_after_time(B747_AFDS_status_mode_chg2_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			else
				stop_timer(B747_AFDS_status_mode_chg2_timeout) -- STOP PREVIOUS TIMER
				run_after_time(B747_AFDS_status_mode_chg2_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			end
		end
	end
	B747_ap_last_AFDS_status = B747_ap_AFDS_status_annun -- RESET LAST MODE

	-- AUTOTHROTTLE MODE
	if B747DR_ap_FMA_autothrottle_mode ~= B747_ap_last_FMA_autothrottle_mode then -- THE MODE HAS CHANGED
		if B747DR_ap_FMA_autothrottle_mode == 0 then -- MODE IS "NONE"
			if is_timer_scheduled(B747_at_mode_chg_timeout) == true then -- TEST IF TIMER IS RUNNING
				stop_timer(B747_at_mode_chg_timeout) -- KILL THE TIMER
			end
			B747DR_ap_FMA_autothrottle_mode_box_status = 0
		elseif B747DR_ap_FMA_autothrottle_mode > 0 then -- MODE IS NOT "NONE"
			B747DR_ap_FMA_autothrottle_mode_box_status = 1 -- SHOW THE MODE CHANGE BOX
			if is_timer_scheduled(B747_at_mode_chg_timeout) == false then -- CHECK TIMEOUT STATUS
				run_after_time(B747_at_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			else
				stop_timer(B747_at_mode_chg_timeout) -- STOP PREVIOUS TIMER
				run_after_time(B747_at_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			end
		end
	end
	B747_ap_last_FMA_autothrottle_mode = B747DR_ap_FMA_autothrottle_mode -- RESET LAST MODE

	-- ROLL MODE
	if B747DR_ap_FMA_active_roll_mode ~= B747_ap_last_FMA_roll_mode then -- THE MODE HAS CHANGED
		if B747DR_ap_FMA_active_roll_mode == 0 then -- MODE IS "NONE"
			if is_timer_scheduled(B747_roll_mode_chg_timeout) == true then -- TEST IF TIMER IS RUNNING
				stop_timer(B747_roll_mode_chg_timeout) -- KILL THE TIMER
			end
			B747DR_ap_roll_mode_box_status = 0
		elseif B747DR_ap_FMA_active_roll_mode > 0 then -- MODE IS NOT "NONE"
			B747DR_ap_roll_mode_box_status = 1 -- SHOW THE MODE CHANGE BOX
			if is_timer_scheduled(B747_roll_mode_chg_timeout) == false then -- CHECK TIMEOUT STATUS
				run_after_time(B747_roll_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			else
				stop_timer(B747_roll_mode_chg_timeout) -- STOP PREVIOUS TIMER
				run_after_time(B747_roll_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			end
		end
	end
	B747_ap_last_FMA_roll_mode = B747DR_ap_FMA_active_roll_mode -- RESET LAST MODE

	-- PITCH MODE
	if B747DR_ap_FMA_active_pitch_mode ~= B747_ap_last_FMA_pitch_mode then -- THE MODE HAS CHANGED
		if B747DR_ap_FMA_active_pitch_mode == 0 then -- MODE IS "NONE"
			if is_timer_scheduled(B747_pitch_mode_chg_timeout) == true then -- TEST IF TIMER IS RUNNING
				stop_timer(B747_pitch_mode_chg_timeout) -- KILL THE TIMER
			end
			B747DR_ap_pitch_mode_box_status = 0
		elseif B747DR_ap_FMA_active_pitch_mode > 0 then -- MODE IS NOT "NONE"
			B747DR_ap_pitch_mode_box_status = 1 -- SHOW THE MODE CHANGE BOX
			if is_timer_scheduled(B747_pitch_mode_chg_timeout) == false then -- CHECK TIMEOUT STATUS
				run_after_time(B747_pitch_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			else
				stop_timer(B747_pitch_mode_chg_timeout) -- STOP PREVIOUS TIMER
				run_after_time(B747_pitch_mode_chg_timeout, 10.0) -- SET TO TIMEOUT IN 10 SECONDS
			end
		end
	end
	B747_ap_last_FMA_pitch_mode = B747DR_ap_FMA_active_pitch_mode -- RESET LAST MODE
end

----- TURN AUTOPILOT COMMAND MODES OFF --------------------------------------------------
function B747_ap_all_cmd_modes_off()
	print("B747_ap_all_cmd_modes_off")
	B747_afds_model.disengage(afds, true)
	B747DR_ap_cmd_L_mode = 0
	B747DR_ap_cmd_C_mode = 0
	B747DR_ap_cmd_R_mode = 0
	--B747DR_ap_approach_mode = 0
	B747DR_switching_servos_on = simDRTime
end

local last_target_heading = 0
function B747_interpolate_value(current_value, target, min, max, speed)--speed in sex min->max

    --[[if math.abs(current_value-target) <0.01 then
      return target
    end]]

    local change = ((max-min)/speed)*(SIM_PERIOD)
    newValue=current_value

    if newValue<=target then
      newValue=newValue+change
      --print(current_value.." ->newValue<= "..newValue)
      if newValue >= target then
        newValue = B747_animate_value(current_value,target,-100,100,100)
      end
    elseif newValue>target then
      newValue=newValue-change
      --print(current_value.." ->newValue>= "..newValue)
      if newValue <= target then
        newValue = B747_animate_value(current_value,target,-100,100,100)
      end
    end
    if newValue <= min+0.001 and newValue >= min-0.001 then
        newValue = min
    elseif newValue >= max-0.001 and newValue <= max+0.001 then
        newValue = max
    elseif newValue <= min then
      newValue = B747_animate_value(current_value,min,-100,100,100)
    elseif newValue >= max then
      newValue = B747_animate_value(current_value,max,-100,100,100)
    else
      --print(current_value.." ->newValue== "..newValue)
      --newValue = newValue
      if math.abs(current_value-target) < change then
        newValue = B747_animate_value(current_value,target,-100,100,100)
      --  print(current_value.." ->newValue== "..newValue)
      --else
      --  print(current_value.." ->newValue=== "..newValue)
      end


    end
    return newValue
  end
function B747_ap_target_flaps()
	if B747DR_ap_target_flaps == -1 then
		return
	end
	local diff = simDRTime - last_target_heading --set by next function
	if diff < 0.05 then
		return
	end
	local cFlaps=0
	local fTarget=0
	if B747DR_ap_target_flaps==0 then --flaps 1
		fTarget=0.0
	elseif B747DR_ap_target_flaps==1 then --flaps 1
		fTarget=0.167
	 elseif B747DR_ap_target_flaps== 5 then --flaps 5
		fTarget=0.333
	 elseif B747DR_ap_target_flaps==10 then --flaps 10
		fTarget=0.50
	 elseif B747DR_ap_target_flaps==20 then --flaps 20
		fTarget=0.667
	 elseif B747DR_ap_target_flaps==25 then --flaps 25
		fTarget=0.833
	 elseif B747DR_ap_target_flaps==30 then --flaps 30
		fTarget=1.0
	 else
		B747DR_ap_target_flaps=-1
		return
	 end
	 if fTarget<simDR_flap_ratio_control+0.01 and fTarget>simDR_flap_ratio_control-0.01 then
		B747DR_ap_target_flaps = -1
		print("set flaps")
		return
	 end
	 if simDR_flap_ratio_control>fTarget then
		simDR_flap_ratio_control=B747_interpolate_value(simDR_flap_ratio_control,0,0,1,8)
	 else
		simDR_flap_ratio_control=B747_interpolate_value(simDR_flap_ratio_control,1,0,1,8)
	 end
end
function B474_ap_target_vspeed()
	if B747DR_ap_target_vertspeed == -1 then
		return
	end
	if B747DR_ap_target_vertspeed == B747DR_autopilot_vs_fpm then
		B747DR_ap_target_vertspeed = -1
		return
	end
	if B747DR_ap_target_vertspeed<-8000 then
		B747DR_ap_target_vertspeed=-1
		return
	end
	if B747DR_ap_target_vertspeed>8000 then
		B747DR_ap_target_vertspeed=-1
		return
	end
	if B747DR_ap_vs_window_open==0 then
		B747CMD_ap_switch_vs_mode:once()
		return
	end
	--B747DR_ap_target_heading_deg = math.floor(B747DR_ap_target_speed)
	local vspd_diff = B747DR_autopilot_vs_fpm - B747DR_ap_target_vertspeed
	if vspd_diff<100 and vspd_diff>-100 then
		B747DR_ap_target_vertspeed = -1
		print("set vspeed")
		return
	 end
	print("target spd " .. B747DR_autopilot_vs_fpm .. " " .. B747DR_ap_target_vertspeed .. " " .. vspd_diff)
	if vspd_diff < 0 then
		simCMD_ap_vertical_speed_up:once()
	else
		simCMD_ap_vertical_speed_down:once()
	end


end

function B474_ap_target_altitude()
	if B747DR_ap_target_altitude == -1 then
		return
	end
	if B747DR_ap_target_altitude == B747DR_autopilot_altitude_ft then
		B747DR_ap_target_altitude = -1
		return
	end
	local diff = simDRTime - last_target_heading
	if diff < 0.05 then
		return
	end
	if B747DR_ap_target_altitude<100 then
		B747DR_ap_target_altitude=-1
		return
	end
	if B747DR_ap_target_speed>40000 then
		B747DR_ap_target_altitude=-1
		return
	end

	--B747DR_ap_target_heading_deg = math.floor(B747DR_ap_target_speed)
	local alt_diff = B747DR_autopilot_altitude_ft - B747DR_ap_target_altitude
	if alt_diff<100 and alt_diff>-100 then
		B747DR_autopilot_altitude_ft=B747DR_ap_target_altitude
		B747DR_ap_target_altitude = -1
		print("set altitude")
		return
	 end
	print("target alt " .. B747DR_autopilot_altitude_ft .. " " .. B747DR_ap_target_speed .. " " .. alt_diff)
	if alt_diff < 0 then
		B747DR_autopilot_altitude_ft = math.floor(B747DR_autopilot_altitude_ft + 100)
	else
		B747DR_autopilot_altitude_ft = math.floor(B747DR_autopilot_altitude_ft - 100)
	end
end

-- (2026-11-06) the window's value for the in-flight set-up's target (kt):
-- with the MCP in Mach, that speed's Mach x 100 here. Before, the window
-- was wound to the knots in either unit: after an air start the MCP had
-- turned to Mach (the auto switch above M.84), and 259 kt became M2.59
-- (the perf kit, PERF_SIMBRIEF)
local function ap_target_dial(kts)
	if simDR_autopilot_airspeed_is_mach ~= 1 then return kts end
	local qc = ((1 + 0.2 * (kts / 661.4786) ^ 2) ^ 3.5 - 1) / ap_isa_delta(simDR_ap_mach_press_alt)
	return math.floor(100 * math.sqrt(5 * ((qc + 1) ^ (2 / 7) - 1)) + 0.5)
end

function B474_ap_target_speed()
	if B747DR_ap_target_speed == -1 then
		return
	end
	local target = ap_target_dial(B747DR_ap_target_speed)
	if B747DR_ap_ias_dial_value == target then
		B747DR_ap_target_speed = -1
		return
	end
	local diff = simDRTime - last_target_heading
	if diff < 0.05 then
		return
	end
	if B747DR_ap_target_speed<100 then
		B747DR_ap_target_speed=-1
		return
	end
	if B747DR_ap_target_speed>350 then
		B747DR_ap_target_speed=-1
		return
	end
	--B747DR_ap_target_heading_deg = math.floor(B747DR_ap_target_speed)
	local speed_diff = B747DR_ap_ias_dial_value - target
	print("target speed " .. B747DR_ap_ias_dial_value .. " " .. B747DR_ap_target_speed .. " " .. speed_diff)
	if speed_diff < 0 then
		B747DR_ap_ias_dial_value = math.floor(B747DR_ap_ias_dial_value + 1)
	else
		B747DR_ap_ias_dial_value = math.floor(B747DR_ap_ias_dial_value - 1)
	end
end
function B474_ap_target_heading()
	if B747DR_ap_activate_target_heading_deg==1 then
		B747DR_ap_activate_target_heading_deg=0
		B747_afds_hdg_sel()
	end
	if B747DR_ap_target_heading_deg == -1 then
		return
	end
	if B747DR_ap_heading_deg == B747DR_ap_target_heading_deg then
		B747DR_ap_target_heading_deg = -1
		return
	end
	local diff = simDRTime - last_target_heading
	if diff < 0.05 then
		return
	end
	last_target_heading = simDRTime

	B747DR_ap_target_heading_deg = math.floor(B747DR_ap_target_heading_deg)
	local heading_diff = getHeadingDifference(B747DR_ap_target_heading_deg, B747DR_ap_heading_deg)
	print("target heading " .. B747DR_ap_target_heading_deg .. " " .. B747DR_ap_heading_deg .. " " .. heading_diff)
	if heading_diff < 0 then
		B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg + 1), 360.0))
	else
		B747DR_ap_heading_deg = math.floor(math.fmod((B747DR_ap_heading_deg - 1), 360.0))
		if B747DR_ap_heading_deg < 0.0 then
			B747DR_ap_heading_deg = B747DR_ap_heading_deg + 360.0
		end
	end
end
----- EICAS MESSAGES --------------------------------------------------------------------
function B747_ap_EICAS_msg()
	-- >AUTOPILOT: the AFDS model's (6-3 step 5c, afds_sync)

	--print("test drag required".. B747DR_speedbrake_lever .. " " .. simDR_all_wheels_on_ground .. " " .. simDR_autopilot_vs_fpm .. " " .. simDR_autopilot_vs_status .. " " )
	-- >AUTOTHROT DISC: the A/T's latch (the FMC's step 9f1; before, its
	-- fail flag: every reverse landing, any disconnect push)
	local disc = atState.disc and 1 or 0
	if B747DR_CAS_caution_status[5] ~= disc then B747DR_CAS_caution_status[5] = disc end

	-- DRAG REQUIRED: the FMC's (the FMC's step 9e1: afds_at)
end

----- MONITOR AI FOR AUTO-BOARD CALL ----------------------------------------------------
function B747_ap_monitor_AI()
	if B747DR_init_autopilot_CD == 1 then
		B747_set_ap_all_modes()
		B747_set_ap_CD()
		B747DR_init_autopilot_CD = 2
	end
end

----- SET STATE FOR ALL MODES -----------------------------------------------------------
function B747_set_ap_all_modes()
	B747DR_init_autopilot_CD = 0

	simDR_autopilot_airspeed_is_mach = 0
	B747DR_ap_alt_show_thousands = 1

	simDR_autopilot_airspeed_kts_mach = 0.76 --200.0
	B747DR_ap_ias_dial_value = 200
	simDR_autopilot_heading_deg = 0.0
	simDR_autopilot_vs_fpm = 0.0
	simDR_autopilot_altitude_ft = 10000.0
	B747DR_autopilot_altitude_ft = 10000.0
	-- no flap target: the dataref is made at 0, flaps UP to B747_ap_target_flaps,
	-- which took the handle of a flight starting with flaps out to UP
	B747DR_ap_target_flaps = -1
end

----- SET STATE TO COLD & DARK ----------------------------------------------------------
function B747_set_ap_CD()
end

----- SET STATE TO ENGINES RUNNING ------------------------------------------------------
function B747_set_ap_ER()
end

----- FLGHT START -----------------------------------------------------------------------
function B747_flight_start_autopilot()
	-- ALL MODES ------------------------------------------------------------------------
	B747_set_ap_all_modes()
	simCMD_autopilot_set_nav1_as_nav_source:once()
	simDR_autopilot_bank_limit = 4
	B747DR_ap_approach_mode=0
	-- COLD & DARK ----------------------------------------------------------------------
	if simDR_startup_running == 0 then
		-- ENGINES RUNNING ------------------------------------------------------------------
		B747_set_ap_CD()
	elseif simDR_startup_running == 1 then
		B747_set_ap_ER()
	end
end

--*************************************************************************************--
--** 				                 EVENT CALLBACKS           	        			 **--
--*************************************************************************************--

--function aircraft_load() end

--function aircraft_unload() end

-- (2026-11-05 review 3) a new flight: the A/T and this glue's latches anew
-- with the AFDS. Before, B747_afds_reset made the AFDS only: an A/T engaged
-- at the end of a flight stayed engaged in the model and, the ARM switch off
-- in the new flight, disengaged there (AUTOTHROT DISC); its TO/GA, retard,
-- holds and acceleration filter, VNAV's level-off, the push counts and the
-- FMC master's latch went on too
local function B747_at_reset()
	atState = B747_at_model.new()
	atIas, atAccel = nil, 0
	atPush = {spd = 0, thr = 0, disc = 0, flch = 0}
	atSeen = {spd = 0, thr = 0, disc = 0, flch = 0, toga = nil}
	atMaster, atMasterOK, atFmcLatch = nil, false, false
	-- (VNAV's levels: the VNAV mode model's, anew in B747_afds_reset)
	afdsTogaPushes = nil
	lastHdgRefSwitch = nil
end

function flight_start()
	B747_afds_reset()
	B747_at_reset()
	B747_flight_start_autopilot()
	simDR_elevator = 0
	simDR_rudder = 0
	simDR_pitch = 0
	B747DR_ap_vnav_system = 2
	simDR_disabled_autopilot_altitude_ft=150000
	B747BR_vnavProfile="[]"
	
end

--function flight_crash() end

--function before_physics() end
debug_autopilot = deferred_dataref("laminar/B747/debug/autopilot", "number")
-- the config taken (set), and (2026-11-11) the seconds this module waited
-- for its first config without the pulse and how long it waits before it
-- takes the one published (late_s, estimate: the pulse comes within about
-- 5 s of the plugins' start); one local, as the FMC's
local simConfigGot = {set = false, wait = 0, late_s = 10}
function hasSimConfig()
	if B747DR_newsimconfig_data == 1 then
		if string.len(B747DR_simconfig_data) > 1 then
			simConfigData["data"] = json.decode(B747DR_simconfig_data)
			simConfigGot.set = true
		else
			return false
		end
	elseif not simConfigGot.set then
		-- (2026-11-11) the simconfig module (plugin xtlua) holds newsimconfig
		-- at 1 for about 4 s when it publishes the livery's config; started
		-- after that (the user's cold start of the release), this module never
		-- saw it and returned in after_physics for good: the MCP's IAS/MACH
		-- window dark. Without a config after late_s, the one published
		-- once it decodes to a config
		-- (tests/fms/simconfig_late_start_test.lua). Not at once: a usual
		-- start still takes it with the pulse, at the moment it always did
		-- (right after an aircraft's reload the previous flight's config can
		-- still be published)
		simConfigGot.wait = simConfigGot.wait + (SIM_PERIOD or 0)
		local s = simConfigGot.wait >= simConfigGot.late_s and B747DR_simconfig_data or ""
		if string.len(s) > 1 then
			local d = json.decode(s)
			if type(d) == "table" and d.PLANE ~= nil then
				simConfigData["data"] = d
				simConfigGot.set = true
			end
		end
	end
	return simConfigGot.set
end
-- the last strings decoded and X-Plane's flight plan decoded (locals: a
-- table in a global would be copied by XTLua)
local lastFMSdataSTR, lastFMSSTR, lastFMS
function after_physics()
	if hasSimConfig() == false then
		return
	end
	if debug_autopilot > 0 then
		return
	end
	simDR_allThrottle=math.max(B747DR_throttle[0],B747DR_throttle[1],B747DR_throttle[2],B747DR_throttle[3])
	ap_hdg_ref_hold()
	B747_afds_update()
	local cHeading = simDR_AHARS_heading_deg_pilot --constant refresh of data
	local tHeading = simDR_autopilot_heading_deg --constant refresh of data
	local headingStatus = simDR_autopilot_heading_hold_status --constant refresh of data
	local groundspeed = simDR_groundspeed
	 --constant refresh of dat
	local latitude = simDR_latitude
	 --constant refresh of dat
	local longitude = simDR_longitude
	 --constant refresh of dat
	local vsi = B744_fpm
	local isMachSpd = simDR_autopilot_airspeed_is_mach
	local machSpd = simDR_autopilot_airspeed_kts_mach
	local flch_status = simDR_autopilot_flch_status
	local vs_status =simDR_autopilot_vs_status
	local onGround = simDR_onGround
	local cruiseAlt = B747BR_cruiseAlt
	local tDist = B747BR_totalDistance
	local tod = B747BR_tod
	-- the FMC's data and X-Plane's flight plan decoded when they change, not
	-- every frame, and no full garbage collection every frame (FMC-40, 6-1
	-- step 1); nothing here changes the decoded tables
	local fmsDataSTR = B747DR_FMSdata
	if fmsDataSTR ~= lastFMSdataSTR then
		lastFMSdataSTR = fmsDataSTR
		fmsData = json.decode(string.len(fmsDataSTR) > 0 and fmsDataSTR or "[]")
	end
	local fmsSTR = fmsJSON
	if fmsSTR ~= lastFMSSTR then
		lastFMSSTR = fmsSTR
		lastFMS = json.decode(fmsSTR)
	end
	local fms = lastFMS
	-- the FMC sequences its active route and sets the current waypoints
	-- itself (6-1/6-2 step 6c): X-Plane's FMS does not advance. (step 6d2)
	-- Without an active route too: X-Plane's current waypoint is its plan's
	-- last row (its map draws no line) and fmscurrentIndex the FMC's; the
	-- old best track (B747_getCurrentWayPoint) took it from X-Plane's
	if simDR_override_fms_progress ~= 1 then simDR_override_fms_progress = 1 end
	B747_monitorAP(fms)
	B747_ap_fma(fms)
	B747_ap_button_switch_animation()
	B747_ap_vs_mode()
	B747_ap_ias_mach_mode()
	B747_ap_altitude(fms)
	afds_fmc_vnav()
	B747_ap_appr_mode()
	B747_ap_afds()
	B747_ap_afds_fma_mode_change()
	B747_ap_EICAS_msg()
	B747_ap_target_flaps()
	B474_ap_target_vspeed()
	B474_ap_target_speed()
	B474_ap_target_altitude()
	B474_ap_target_heading()

	B747_ap_monitor_AI()
end

--function after_replay() end

--*************************************************************************************--
--** 				               SUB-MODULE PROCESSING       	        			 **--
--*************************************************************************************--

-- dofile("")
