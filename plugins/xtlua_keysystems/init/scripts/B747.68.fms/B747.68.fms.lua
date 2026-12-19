--[[
*****************************************************************************************
*        COPYRIGHT � 2020 Mark Parker/mSparks CC-BY-NC4
*****************************************************************************************
]]
 
function deferred_dataref(name,type,notifier)
	print("Deffered dataref: "..name)
	dref=XLuaCreateDataRef(name, type,"yes",notifier)
	return wrap_dref_any(dref,type) 
end
B747DR_ap_vnav_pause            = deferred_dataref("laminar/B747/autopilot/vnav_pause","number")
B747DR_fmc_notifications            = deferred_dataref("laminar/B747/fms/notification","array[56]")
ilsData=deferred_dataref("laminar/B747/radio/ilsData", "string")
acars=create_dataref("laminar/B747/comm/acars","number")  
toderate=deferred_dataref("laminar/B747/engine/derate/TO","number") 
clbderate=deferred_dataref("laminar/B747/engine/derate/CLB","number")

radioModes=deferred_dataref("laminar/B747/radio/tuningmodes", "string")
B747DR_TAS_pilot=deferred_dataref("laminar/B747/nd/TAS_pilot", "number")
radioModes="AAAMM" --ils,vor l/r,adf l/r (ADF is manual only
B747DR_FMSdata=deferred_dataref("laminar/B747/fms/data", "string")
-- 5-2 step 5c: each route entry's ETA for the ND's route data (B747.68.xt.fms.lua)
B747DR_fms_route_eta=deferred_dataref("laminar/B747/fms/route_eta", "string")
-- (2026-12-16) the FMC's own names where X-Plane's flight plan cut them to six characters, for the ND's symbols (B747.68.xt.fms.lua's B747_route_idents)
B747DR_fms_route_idents=deferred_dataref("laminar/B747/fms/route_idents", "string")
-- (2026-12-16) the FMC's position (B747.68.fmcpos_model.lua; notes/ATA-34-61-FMC.md §206): what it adds to the airplane's (degrees: LNAV, the ND's map), its error (NM north, east), the IRUs rejected (1)
B747DR_fms_pos_dlat=deferred_dataref("laminar/B747/fms/pos_dlat", "number")
B747DR_fms_pos_dlon=deferred_dataref("laminar/B747/fms/pos_dlon", "number")
B747DR_fms_pos_err_n=deferred_dataref("laminar/B747/fms/pos_err_n", "number")
B747DR_fms_pos_err_e=deferred_dataref("laminar/B747/fms/pos_err_e", "number")
B747DR_fms_irs_rejected=deferred_dataref("laminar/B747/fms/irs_rejected", "array[3]")
-- 6-1/6-2 step 11b: the landing altitude (ft) for the cabin pressure controllers, 1 with one (B747.68.xt.fms.lua)
B747DR_fms_landing_alt=deferred_dataref("laminar/B747/fms/landing_alt", "number")
B747DR_fms_landing_alt_valid=deferred_dataref("laminar/B747/fms/landing_alt_valid", "number")
-- 6-1/6-2 step 3d: VREF 25 and 30 (kt) for the gross weight and the landing altitude, for the PFDs' flap maneuver speeds (B747.68.xt.fms.lua)
B747DR_fms_vref25=deferred_dataref("laminar/B747/fms/vref25", "number")
B747DR_fms_vref30=deferred_dataref("laminar/B747/fms/vref30", "number")
-- 6-1/6-2 step 11d1: the FMCs (left, right) failed (the failure injection: 1 failed; step 11d3: 2 an internal test failed, resynchronized; 3 its resynchronization failed) and working (1), and the CDUs' (left, centre, right) FMC (0 none, 1 left, 2 right) (B747.68.xt.fms.lua)
B747DR_fms_fail=deferred_dataref("laminar/B747/fms/fail", "array[2]")
B747DR_fms_fmc_ok=deferred_dataref("laminar/B747/fms/fmc_ok", "array[2]")
B747DR_fms_cdu_link=deferred_dataref("laminar/B747/fms/cdu_link", "array[3]")
-- (WARN-20, 2026-12-19) a switch action the FMC's crew alertness monitor watches: changed at each push by
-- the module handling it (its id x 1,000,000 + its count; B747.68.xt.fms.lua's update_alertness)
B747DR_fms_crew_action=deferred_dataref("laminar/B747/fms/crew_action", "number")
-- (N19-FAIL-01, the failure window) a CDU failed, 1: [0] L, [1] C, [2] R
-- (ATA34_2 p.696: a CDU's test failure blanks its screen; B744.createfms.lua)
B747DR_fms_cdu_fail=deferred_dataref("laminar/B747/fms/cdu_fail", "array[3]")
-- (2026-11-05) the PAX/CARGO page's load for the sim's weight and balance window (b747_fms_bridge wb_window.c; B744.fms.pages.lua B747_fms_wb_update): passengers in zones A-E (a freighter's main deck freight, kg), cargo FWD, AFT, BULK (kg), kg a passenger, 1 a freighter
B747DR_wb_load_zones=deferred_dataref("laminar/B747/wb/load_zones", "array[5]")
B747DR_wb_load_cargo=deferred_dataref("laminar/B747/wb/load_cargo", "array[3]")
B747DR_wb_load_pax_kg=deferred_dataref("laminar/B747/wb/load_pax_kg", "number")
B747DR_wb_load_freighter=deferred_dataref("laminar/B747/wb/load_freighter", "number")
-- (2026-11-25) the FMC's answers to the sim's takeoff and landing performance window (b747_fms_bridge perf_window.c; B747.68.efb_glue.lua describes them): the request answered, the runway, the airport's runways, the takeoff's (landing's) results, the message, the FMC's route for the window's defaults
B747DR_efb_ans_id=deferred_dataref("laminar/B747/efb/ans_id", "number")
B747DR_efb_rwy=deferred_dataref("laminar/B747/efb/rwy", "array[16]")
B747DR_efb_rwy_list=deferred_dataref("laminar/B747/efb/rwy_list", "string")
B747DR_efb_out=deferred_dataref("laminar/B747/efb/out", "array[40]")
B747DR_efb_msg=deferred_dataref("laminar/B747/efb/msg", "string")
B747DR_efb_route=deferred_dataref("laminar/B747/efb/route", "string")
B747DR_efb_route_n=deferred_dataref("laminar/B747/efb/route_n", "array[8]")
-- (2026-12-15) the FMC's magnetic variation model (B747.68.magvar_glue.lua describes them): 0 waiting for the FMS bridge's grid, 1 in use, -1 given up; its variation at the airplane, degrees east
B747DR_fms_magvar_state=deferred_dataref("laminar/B747/fms/magvar/state", "number")
B747DR_fms_magvar_here=deferred_dataref("laminar/B747/fms/magvar/here", "number")
-- (2026-11-05) the chocks in or out, as the CDU's GROUND HANDLING L2 (B744.fms.pages.lua B747_fms_toggle_chocks), for the sim's ground handling window (b747_fms_bridge gh_window.c)
-- (created here as the other init scripts' deferred_command do; the xt script gives the handler)
local function deferred_command(name, desc)
	return XLuaCreateCommand(name, desc)
end
B747CMD_chocks_toggle=deferred_command("laminar/B747/gear/chocks_toggle", "Chocks in or out")
B747DR_FMSdata="{}"
irs_line1=deferred_dataref("laminar/B747/irs/line1", "string")
irs_line2=deferred_dataref("laminar/B747/irs/line2", "string") 
irs_line3=deferred_dataref("laminar/B747/irs/line3", "string") 
irs_line4=deferred_dataref("laminar/B747/irs/line4", "string") 
--[[irs_line1="TIME TO ALIGN"
irs_line2="L OFF"
irs_line3="C OFF"
irs_line4="R OFF"]]
irs_line1=" "
irs_line2=" "
irs_line3=" "
irs_line4=" "
function createFMSDatarefs(fmsid)
create_dataref("laminar/B747/"..fmsid.."/Line01_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line02_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line03_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line04_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line05_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line06_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line07_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line08_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line09_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line10_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line11_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line12_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line13_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line14_L", "string")
create_dataref("laminar/B747/"..fmsid.."/Line01_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line02_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line03_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line04_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line05_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line06_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line07_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line08_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line09_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line10_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line11_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line12_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line13_S", "string")
create_dataref("laminar/B747/"..fmsid.."/Line14_S", "string")
end
createFMSDatarefs("fms1")
createFMSDatarefs("fms2")
createFMSDatarefs("fms3")
--*************************************************************************************--
--** 				        CREATE READ-WRITE CUSTOM DATAREFS                        **--
--*************************************************************************************--

-- CRT BRIGHTNESS DIAL ------------------------------------------------------------------
B747DR_fms1_display_brightness      = create_dataref("laminar/B747/fms1/display_brightness", "number", B747_fms1_display_brightness_DRhandler)

--pos data
B747DR_waypoint_ata					= deferred_dataref("laminar/B747/nd/waypoint_ata", "string")
B747DR_last_waypoint				= deferred_dataref("laminar/B747/nd/last_waypoint", "string")
B747DR_destination					= deferred_dataref("laminar/B747/nd/dest", "string")
B747DR_next_waypoint_eta					= deferred_dataref("laminar/B747/nd/next_waypoint_eta", "string")
B747DR_next_waypoint_dist					= deferred_dataref("laminar/B747/nd/next_waypoint_dist", "number")
B747DR_next_waypoint				= deferred_dataref("laminar/B747/nd/next_waypoint", "string")

--Waypoint info for ND DISPLAY
B747DR_ND_waypoint_eta					= deferred_dataref("laminar/B747/nd/waypoint_eta", "string")
B747DR_ND_current_waypoint				= deferred_dataref("laminar/B747/nd/current_waypoint", "string")
B747DR_ND_waypoint_distance				= deferred_dataref("laminar/B747/nd/waypoint_distance", "string")

--ND Range DISPLAY
B747DR_ND_range_display_capt			= deferred_dataref("laminar/B747/nd/range_display_capt", "number")
B747DR_ND_range_display_fo				= deferred_dataref("laminar/B747/nd/range_display_fo", "number")

-- the CDUs' EXEC key lights (6-1/6-2 step 5): the left and centre CDUs'
-- (the 3D cockpit's "pilot" light) and the right CDU's ("copilot")
B747DR_fms_exec_light_pilot				= deferred_dataref("laminar/B747/fms/exec_light_pilot", "number")
B747DR_fms_exec_light_copilot			= deferred_dataref("laminar/B747/fms/exec_light_copilot", "number")

-- LNAV (6-1/6-2 step 6c): the FMC's lateral steering for the AFDS (valid:
-- the FCC engages LNAV on it; roll: the bank command, degrees; mode: 0
-- none, 1 the path, 2 a heading leg, 3 the heading held), the cross-track
-- error (nm, right positive), the desired track (true degrees); route: 1
-- while the FMC sequences its active route itself
B747DR_fms_lnav_valid					= deferred_dataref("laminar/B747/fms/lnav/valid", "number")
B747DR_fms_lnav_roll					= deferred_dataref("laminar/B747/fms/lnav/roll", "number")
B747DR_fms_lnav_mode					= deferred_dataref("laminar/B747/fms/lnav/mode", "number")
B747DR_fms_lnav_xtk						= deferred_dataref("laminar/B747/fms/lnav/xtk", "number")
B747DR_fms_lnav_dtk						= deferred_dataref("laminar/B747/fms/lnav/dtk", "number")
B747DR_fms_lnav_route					= deferred_dataref("laminar/B747/fms/lnav/route", "number")
-- the hold flown (step 7b): its phase (0 none, 1 to its fix, 2 direct, 3
-- teardrop, 4 parallel, 5 the entry's turn back, 6 the turn at the fix, 7
-- outbound, 8 the turn back, 9 inbound), the crossings of its fix, its
-- exit armed (1)
B747DR_fms_lnav_hold_phase				= deferred_dataref("laminar/B747/fms/lnav/hold_phase", "number")
B747DR_fms_lnav_hold_loops				= deferred_dataref("laminar/B747/fms/lnav/hold_loops", "number")
B747DR_fms_lnav_hold_exit				= deferred_dataref("laminar/B747/fms/lnav/hold_exit", "number")
-- the procedure turn flown (step 7f, estimate): its phase (0 none, 1 out
-- from its fix, 2 the turn onto the 45 degree leg and the leg, 3 the 180
-- degree turn, 4 back)
B747DR_fms_lnav_pturn_phase				= deferred_dataref("laminar/B747/fms/lnav/pturn_phase", "number")
-- the CDUs' OFST light (step 7d; FCOM p.1210): 1 while LNAV gives the
-- offset's guidance (not in the 3D cockpit yet)
B747DR_fms_ofst_light					= deferred_dataref("laminar/B747/fms/ofst_light", "number")
-- the ND's altitude profile points (6-1/6-2 step 8d3; FCOM p.1149): the
-- trajectory predictions' points ahead on the active route (kind: 0 none,
-- 1 T/C, 2 S/C, 3 T/D, 4 E/D, 5 a deceleration; their latitudes and
-- longitudes), for the ND module (B747.61.xt.nd.lua)
B747DR_fms_profile_kind					= deferred_dataref("laminar/B747/fms/profile/kind", "array[8]")
B747DR_fms_profile_lat					= deferred_dataref("laminar/B747/fms/profile/lat", "array[8]")
B747DR_fms_profile_lon					= deferred_dataref("laminar/B747/fms/profile/lon", "array[8]")
-- the ND's route line (6-1/6-2 step 6d2; FCOM p.1147-1148) for the FMS
-- bridge plugin, which draws it on each ND (B747.68.nd_line_model.lua): its
-- points (n of them), their latitudes and longitudes, and each one's pen (a
-- piece's first point its style: 1 the active route, 2 the modification, 3
-- an inactive route, 4 the lateral offset's path; 0 a line to it from the
-- point before)
B747DR_nd_line_n						= deferred_dataref("laminar/B747/nd/line/n", "number")
B747DR_nd_line_lat						= deferred_dataref("laminar/B747/nd/line/lat", "array[600]")
B747DR_nd_line_lon						= deferred_dataref("laminar/B747/nd/line/lon", "array[600]")
B747DR_nd_line_pen						= deferred_dataref("laminar/B747/nd/line/pen", "array[600]")
-- (2026-11-04) the ND's circles for the FMS bridge plugin: their number,
-- centres, radii (NM) and styles (6 FIX INFO's distances, green dashes; 7
-- OFFPATH DES's clean circle, blue dashes; 8 its drag circle, white dashes:
-- FCOM p.1150)
B747DR_nd_circle_n						= deferred_dataref("laminar/B747/nd/circle/n", "number")
B747DR_nd_circle_lat					= deferred_dataref("laminar/B747/nd/circle/lat", "array[8]")
B747DR_nd_circle_lon					= deferred_dataref("laminar/B747/nd/circle/lon", "array[8]")
B747DR_nd_circle_radius					= deferred_dataref("laminar/B747/nd/circle/radius", "array[8]")
B747DR_nd_circle_pen					= deferred_dataref("laminar/B747/nd/circle/pen", "array[8]")
-- (2026-11-04) FIX INFO's fixes and PRED ETA-ALT points for the ND module
-- (FCOM p.1149-1150, p.1358-1359): each page's (1, 2) shown (1), latitude,
-- longitude and identifier (character codes, 5 a page: page 2's from [5]),
-- its PRED point's the same with its text (the time or the altitude)
B747DR_fms_fix_show						= deferred_dataref("laminar/B747/fms/fix/show", "array[2]")
B747DR_fms_fix_lat						= deferred_dataref("laminar/B747/fms/fix/lat", "array[2]")
B747DR_fms_fix_lon						= deferred_dataref("laminar/B747/fms/fix/lon", "array[2]")
B747DR_fms_fix_ident					= deferred_dataref("laminar/B747/fms/fix/ident", "array[10]")
B747DR_fms_fix_pred_show				= deferred_dataref("laminar/B747/fms/fix/pred_show", "array[2]")
B747DR_fms_fix_pred_lat					= deferred_dataref("laminar/B747/fms/fix/pred_lat", "array[2]")
B747DR_fms_fix_pred_lon					= deferred_dataref("laminar/B747/fms/fix/pred_lon", "array[2]")
B747DR_fms_fix_pred_text				= deferred_dataref("laminar/B747/fms/fix/pred_text", "array[10]")
-- the ND's PLAN centre (6-1/6-2 step 6d2; the LEGS pages' CTR): its row in
-- X-Plane's flight plan (xtlua/fms, from 1), 0 none. X-Plane keeps its
-- displayed waypoint at or after its current one, its plan's last row now
B747DR_fms_plan_ctr_row					= deferred_dataref("laminar/B747/fms/plan_ctr_row", "number")
-- (2026-12-01; the MOD audit's 4-3) the PLAN centre's own position for the
-- ND module: [0] 1 with one, [1] its latitude, [2] its longitude (the LEGS
-- pages' centre waypoint: a modification's or the other route's own
-- waypoint has no row in X-Plane's flight plan: FCOM p.1333 (11.41.9)
-- items 9-10; FMSPG p.124 (3.3-15)); 0: the row above
B747DR_fms_plan_ctr_pos					= deferred_dataref("laminar/B747/fms/plan_ctr_pos", "array[3]")
-- (2026-12-01; the MOD audit's 4-1) the route waypoints X-Plane's flight
-- plan (the active route's) does not have, for the ND module's symbols: a
-- JSON array of [latitude, longitude, "identifier", kind], kind 1 a
-- waypoint of the active route's modification (FCOM p.1251 (11.31.17):
-- modified waypoints display in white; FMSPG p.50 (2-38)), 2 one of the
-- other, inactive route (its colour: estimate); written when it changes
B747DR_fms_nd_wpts						= deferred_dataref("laminar/B747/fms/nd_wpts", "string")
-- VNAV (6-1/6-2 step 9b): the FMC's vertical guidance for the AFDS and the
-- A/T: valid (1: VNAV may engage), the phase (1 climb, 2 cruise, 3
-- descent), the sub-mode asked for (1 VNAV SPD, 2 VNAV PTH), the target
-- speed (CAS kt, Mach, 1 in Mach), the FMC altitude (ft), PTH's vertical
-- speed (fpm, 0 level), the path's deviation (ft above it), the A/T mode
-- asked for (the FMA's numbers: 1 HOLD, 2 IDLE, 3 SPD, 4 THR, 5 THR REF)
B747DR_fms_vnav_valid					= deferred_dataref("laminar/B747/fms/vnav/valid", "number")
B747DR_fms_vnav_phase					= deferred_dataref("laminar/B747/fms/vnav/phase", "number")
B747DR_fms_vnav_mode					= deferred_dataref("laminar/B747/fms/vnav/mode", "number")
B747DR_fms_vnav_cas						= deferred_dataref("laminar/B747/fms/vnav/cas", "number")
B747DR_fms_vnav_mach					= deferred_dataref("laminar/B747/fms/vnav/mach", "number")
B747DR_fms_vnav_mach_mode				= deferred_dataref("laminar/B747/fms/vnav/mach_mode", "number")
B747DR_fms_vnav_alt						= deferred_dataref("laminar/B747/fms/vnav/alt", "number")
B747DR_fms_vnav_vs						= deferred_dataref("laminar/B747/fms/vnav/vs", "number")
B747DR_fms_vnav_path_dev				= deferred_dataref("laminar/B747/fms/vnav/path_dev", "number")
B747DR_fms_vnav_at						= deferred_dataref("laminar/B747/fms/vnav/at", "number")
-- (step 9e1) the descent's speed message (1 THRUST REQUIRED, 2 DRAG
-- REQUIRED, else 0)
B747DR_fms_vnav_msg						= deferred_dataref("laminar/B747/fms/vnav/msg", "number")
-- (step 9e2) on approach (1: FCOM p.1261)
B747DR_fms_vnav_on_app					= deferred_dataref("laminar/B747/fms/vnav/on_app", "number")
-- (step 9h4b) the engine-out driftdown (1: FCOM p.1268): the A/T's THR
-- without its HOLD at the V/S
B747DR_fms_vnav_dd						= deferred_dataref("laminar/B747/fms/vnav/dd", "number")
-- (step 9i) past the T/D, the cruise kept by the MCP altitude (1): the
-- AFDS's VNAV ALT (B747.70.vnav_mode_model.lua; FMSPG p.34 (2-22))
B747DR_fms_vnav_td_hold					= deferred_dataref("laminar/B747/fms/vnav/td_hold", "number")
-- (2026-12-18) the FMC altitude a holding pattern's level in the descent
-- (1): the AFDS captures and keeps it (B747.70.vnav_mode_model.lua; FCOM
-- p.665, FMSPG p.227)
B747DR_fms_vnav_hold_lvl					= deferred_dataref("laminar/B747/fms/vnav/hold_lvl", "number")
-- (step 9g3) the thrust limit's assumed temperature (°C, -99 none) and the
-- takeoff derate (%) for the EEC's reference (B747.42.ref_thrust_model.lua)
B747DR_fms_thrlim_sel					= deferred_dataref("laminar/B747/fms/thrlim/sel", "number")
B747DR_fms_thrlim_to_pct				= deferred_dataref("laminar/B747/fms/thrlim/to_pct", "number")
-- (step 9g4) the EICAS's thrust limit line: the mode and, with D-, the
-- assumed temperature ("D-TO 1 +38C": FCOM p.831)
B747DR_fms_thrlim_eicas					= deferred_dataref("laminar/B747/fms/thrlim/eicas", "string")
-- the thrust limit's mode as a number for the EEC (the other plugin does not
-- see this one's string writes): 10 x TO 1, CLB 2, CRZ 3, CON 4, GA 5, plus
-- the rating (TO 1: 11), plus 100 with D- (D-TO 1: 111)
B747DR_fms_thrlim_code					= deferred_dataref("laminar/B747/fms/thrlim/code", "number")
-- (step 12c1) PERF FACTORS' MNVR MARGIN (g, 1.20-1.30) for the PFDs'
-- buffet maneuvering speeds (B747.60.xt.speedtape.lua: FCOM p.969, p.973)
B747DR_fms_mnvr_margin					= deferred_dataref("laminar/B747/fms/mnvr_margin", "number")
-- (step 12d1) the ATC uplink's low chime (1 for a second as an unread one
-- comes: FCOM p.725; the .snd's cockpit chime)
B747DR_fms_atc_chime					= deferred_dataref("laminar/B747/fms/atc_chime", "number")
-- (step 9c) the performance data VNAV needs entered: gross weight, cost
-- index, CRZ ALT (1; else the VNAV switch's PERF/VNAV UNAVAILABLE, FCOM
-- p.1433)
B747DR_fms_vnav_perf					= deferred_dataref("laminar/B747/fms/vnav/perf", "number")
-- (step 9c) the distance to go to the E/D the path is looked up with (NM;
-- 0 without a path)
B747DR_fms_vnav_dist					= deferred_dataref("laminar/B747/fms/vnav/dist", "number")

--IRS ND DISPLAY
B747DR_ND_GPS_Line						= deferred_dataref("laminar/B747/irs/gps_display_line", "string")
B747DR_ND_IRS_Line						= deferred_dataref("laminar/B747/irs/irs_display_line", "string")

--SPEED ND DISPLAY
B747DR_ND_GS_TAS_Line					= deferred_dataref("laminar/B747/nd/gs_tas_line", "string")
B747DR_ND_GS_TAS_Line_Pilot				= deferred_dataref("laminar/B747/nd/gs_tas_line_pilot", "string")
B747DR_ND_GS_TAS_Line_CoPilot			= deferred_dataref("laminar/B747/nd/gs_tas_line_copilot", "string")
B747DR_ND_Wind_Line						= deferred_dataref("laminar/B747/nd/wind_line", "string")
B747DR_ND_Wind_Bearing					= deferred_dataref("laminar/B747/nd/wind_bearing", "number")

--STAB TRIM setting
B747DR_elevator_trim				    = deferred_dataref("laminar/B747/fmc/elevator_trim", "number")

--Sound Options (crazytimtimtim + Matt726)
B747DR_SNDoptions			        	= deferred_dataref("laminar/B747/fmod/options", "array[7]")
--B747DR_SNDoptions_volume				= deferred_dataref("laminar/B747/fmod/options/volume", "array[8]")
B747DR_SNDoptions_gpws					= deferred_dataref("laminar/B747/fmod/options/gpws", "array[16]")

function createFMSCommands(fmsO,cduid,fmsid,keyid,fmskeyid)
B747CMD_fms1_ls_key_L1              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L1", fmsO.." Line Select Key 1-Left")
B747CMD_fms1_ls_key_L2              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L2", fmsO.." Line Select Key 2-Left")
B747CMD_fms1_ls_key_L3              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L3", fmsO.." Line Select Key 3-Left")
B747CMD_fms1_ls_key_L4              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L4", fmsO.." Line Select Key 4-Left")
B747CMD_fms1_ls_key_L5              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L5", fmsO.." Line Select Key 5-Left")
B747CMD_fms1_ls_key_L6              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/L6", fmsO.." Line Select Key 6-Left")

B747CMD_fms1_ls_key_R1              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R1", fmsO.." Line Select Key 1-Right")
B747CMD_fms1_ls_key_R2              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R2", fmsO.." Line Select Key 2-Right")
B747CMD_fms1_ls_key_R3              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R3", fmsO.." Line Select Key 3-Right")
B747CMD_fms1_ls_key_R4              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R4", fmsO.." Line Select Key 4-Right")
B747CMD_fms1_ls_key_R5              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R5", fmsO.." Line Select Key 5-Right")
B747CMD_fms1_ls_key_R6              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/ls_key/R6", fmsO.." Line Select Key 6-Right")


-- FUNCTION KEYS ------------------------------------------------------------------------
B747CMD_fms1_func_key_index         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/index", fmsO.." Function Key INDEX")
B747CMD_fms1_func_key_fpln          = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/fpln", fmsO.." Function Key FPLN")
B747CMD_fms1_func_key_navrad        = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/navrad", fmsO.." Function Key FPLN")
B747CMD_fms1_func_key_clb           = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/clb", fmsO.." Function Key CLB")
B747CMD_fms1_func_key_crz           = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/crz", fmsO.." Function Key CRZ")
B747CMD_fms1_func_key_des           = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/des", fmsO.." Function Key DES")
B747CMD_fms1_func_key_dir_intc      = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/dir_intc", fmsO.." Function Key DIR/INTC")
B747CMD_fms1_func_key_legs          = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/legs", fmsO.." Function Key LEGS")
B747CMD_fms1_func_key_dep_arr       = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/dep_arr", fmsO.." Function Key DEP/ARR")
B747CMD_fms1_func_key_hold          = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/hold", fmsO.." Function Key HOLD")
B747CMD_fms1_func_key_prog          = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/prog", fmsO.." Function Key PROG")
B747CMD_fms1_key_execute            = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/execute", fmsO.." KEY EXEC")
B747CMD_fms1_func_key_fix           = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/fix", fmsO.." Function Key FIX")
B747CMD_fms1_func_key_prev_pg       = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/prev_pg", fmsO.." Function Key PREV PAGE")
B747CMD_fms1_func_key_next_pg       = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/func_key/next_pg", fmsO.." Function Key NEXT PAGE")


-- ALPHA-NUMERIC KEYS -------------------------------------------------------------------
B747CMD_fms1_alphanum_key_0         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/0", fmsO.." Alpha/Numeric Key 0")
B747CMD_fms1_alphanum_key_1         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/1", fmsO.." Alpha/Numeric Key 1")
B747CMD_fms1_alphanum_key_2         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/2", fmsO.." Alpha/Numeric Key 2")
B747CMD_fms1_alphanum_key_3         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/3", fmsO.." Alpha/Numeric Key 3")
B747CMD_fms1_alphanum_key_4         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/4", fmsO.." Alpha/Numeric Key 4")
B747CMD_fms1_alphanum_key_5         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/5", fmsO.." Alpha/Numeric Key 5")
B747CMD_fms1_alphanum_key_6         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/6", fmsO.." Alpha/Numeric Key 6")
B747CMD_fms1_alphanum_key_7         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/7", fmsO.." Alpha/Numeric Key 7")
B747CMD_fms1_alphanum_key_8         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/8", fmsO.." Alpha/Numeric Key 8")
B747CMD_fms1_alphanum_key_9         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/9", fmsO.." Alpha/Numeric Key 9")

B747CMD_fms1_key_period             = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/period", fmsO.." Key '.'")
B747CMD_fms1_key_minus              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/minus", fmsO.." Key '+/-'")

B747CMD_fms1_alphanum_key_A         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/A", fmsO.." Alpha/Numeric Key A")
B747CMD_fms1_alphanum_key_B         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/B", fmsO.." Alpha/Numeric Key B")
B747CMD_fms1_alphanum_key_C         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/C", fmsO.." Alpha/Numeric Key C")
B747CMD_fms1_alphanum_key_D         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/D", fmsO.." Alpha/Numeric Key D")
B747CMD_fms1_alphanum_key_E         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/E", fmsO.." Alpha/Numeric Key E")
B747CMD_fms1_alphanum_key_F         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/F", fmsO.." Alpha/Numeric Key F")
B747CMD_fms1_alphanum_key_G         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/G", fmsO.." Alpha/Numeric Key G")
B747CMD_fms1_alphanum_key_H         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/H", fmsO.." Alpha/Numeric Key H")
B747CMD_fms1_alphanum_key_I         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/I", fmsO.." Alpha/Numeric Key I")
B747CMD_fms1_alphanum_key_J         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/J", fmsO.." Alpha/Numeric Key J")
B747CMD_fms1_alphanum_key_K         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/K", fmsO.." Alpha/Numeric Key K")
B747CMD_fms1_alphanum_key_L         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/L", fmsO.." Alpha/Numeric Key L")
B747CMD_fms1_alphanum_key_M         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/M", fmsO.." Alpha/Numeric Key M")
B747CMD_fms1_alphanum_key_N         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/N", fmsO.." Alpha/Numeric Key N")
B747CMD_fms1_alphanum_key_O         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/O", fmsO.." Alpha/Numeric Key O")
B747CMD_fms1_alphanum_key_P         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/P", fmsO.." Alpha/Numeric Key P")
B747CMD_fms1_alphanum_key_Q         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/Q", fmsO.." Alpha/Numeric Key Q")
B747CMD_fms1_alphanum_key_R         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/R", fmsO.." Alpha/Numeric Key R")
B747CMD_fms1_alphanum_key_S         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/S", fmsO.." Alpha/Numeric Key S")
B747CMD_fms1_alphanum_key_T         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/T", fmsO.." Alpha/Numeric Key T")
B747CMD_fms1_alphanum_key_U         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/U", fmsO.." Alpha/Numeric Key U")
B747CMD_fms1_alphanum_key_V         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/V", fmsO.." Alpha/Numeric Key V")
B747CMD_fms1_alphanum_key_W         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/W", fmsO.." Alpha/Numeric Key W")
B747CMD_fms1_alphanum_key_X         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/X", fmsO.." Alpha/Numeric Key X")
B747CMD_fms1_alphanum_key_Y         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/Y", fmsO.." Alpha/Numeric Key Y")
B747CMD_fms1_alphanum_key_Z         = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/alphanum_key/Z", fmsO.." Alpha/Numeric Key Z")

B747CMD_fms1_key_space              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/space", fmsO.." KEY SP")
B747CMD_fms1_key_del                = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/del", fmsO.." KEY DEL")
B747CMD_fms1_key_slash              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/slash", fmsO.." Key '/'")
B747CMD_fms1_key_clear              = XLuaCreateCommand("laminar/B747/".. fmskeyid .. "/key/clear", fmsO.." KEY CLR")
end  

createFMSCommands("FMS C","cdu1","fms1","sim/FMS/","fms3")

createFMSCommands("FMS L","cdu1","fms3","sim/FMS/","fms1")
 
createFMSCommands("FMS R","cdu1","fms2","sim/FMS/","fms2")

B747CMD_netTest              = XLuaCreateCommand("laminar/B747/networking/nettest", "Networking Test")