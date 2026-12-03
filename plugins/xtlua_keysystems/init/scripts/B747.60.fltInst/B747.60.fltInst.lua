--[[
*****************************************************************************************
* Program Script Name	:	B747.60.fltInst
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
B747DR_flt_inst_fd_src_capt_dial_pos            = deferred_dataref("laminar/B747/flt_inst/flt_dir_src/capt/sel_dial_pos", "number")
B747DR_flt_inst_nav_src_capt_dial_pos           = deferred_dataref("laminar/B747/flt_inst/nav_src/capt/sel_dial_pos", "number")
B747DR_flt_inst_eiu_src_capt_dial_pos           = deferred_dataref("laminar/B747/flt_inst/eiu_src/capt/sel_dial_pos", "number")
B747DR_flt_inst_irs_src_capt_dial_pos           = deferred_dataref("laminar/B747/flt_inst/irs_src/capt/sel_dial_pos", "number")
B747DR_flt_inst_air_data_src_capt_dial_pos      = deferred_dataref("laminar/B747/flt_inst/air_data_src/capt/sel_dial_pos", "number")

B747DR_flt_inst_fd_src_fo_dial_pos              = deferred_dataref("laminar/B747/flt_inst/flt_dir_src/fo/sel_dial_pos", "number")
B747DR_flt_inst_nav_src_fo_dial_pos             = deferred_dataref("laminar/B747/flt_inst/nav_src/fo/sel_dial_pos", "number")
B747DR_flt_inst_eiu_src_fo_dial_pos             = deferred_dataref("laminar/B747/flt_inst/eiu_src/fo/sel_dial_pos", "number")
B747DR_flt_inst_irs_src_fo_dial_pos             = deferred_dataref("laminar/B747/flt_inst/irs_src/fo/sel_dial_pos", "number")
B747DR_flt_inst_air_data_src_fo_dial_pos        = deferred_dataref("laminar/B747/flt_inst/air_data_src/fo/sel_dial_pos", "number")

B747DR_flt_inst_eiu_src_ctr_pnl_dial_pos        = deferred_dataref("laminar/B747/flt_inst/eiu_src/ctr_pnl/sel_dial_pos", "number")
B747DR_flt_inst_fmc_master_src_ctr_pnl_sel_pos  = deferred_dataref("laminar/B747/flt_inst/fmc_master_src/ctr_pnl/sel_dial_pos", "number")

B747DR_flt_inst_inbd_disp_capt_sel_dial_pos     = deferred_dataref("laminar/B747/flt_inst/capt_inbd_display/sel_dial_pos", "number")
B747DR_flt_inst_lwr_disp_capt_sel_dial_pos      = deferred_dataref("laminar/B747/flt_inst/capt_lwr_display/sel_dial_pos", "number")

B747DR_flt_inst_capt_pfd_pos      		= deferred_dataref("laminar/B747/flt_inst/display/capt/pfd_pos", "number")
B747DR_flt_inst_fo_pfd_pos      		= deferred_dataref("laminar/B747/flt_inst/display/fo/pfd_pos", "number")
B747DR_flt_inst_capt_nd_pos      		= deferred_dataref("laminar/B747/flt_inst/display/capt/nd_pos", "number")
B747DR_flt_inst_fo_nd_pos      			= deferred_dataref("laminar/B747/flt_inst/display/fo/nd_pos", "number")
B747DR_flt_inst_eicas_pos      			= deferred_dataref("laminar/B747/flt_inst/display/eicas_pos", "number")
B747DR_flt_inst_pri_eicas_pos      		= deferred_dataref("laminar/B747/flt_inst/display/pri_eicas_pos", "number")
-- the display units and EIUs (B747.60.display_model.lua, 5-2 step 1): failures
-- of the six units (Captain outboard, Captain inboard, upper, lower, F/O
-- inboard, F/O outboard) and of the EIUs (L, C, R); the EIU each of Captain,
-- F/O and EICAS uses (1 L, 2 C, 3 R, 0 none); the unit (as above, 1-6, 0 not
-- shown) showing each display (as display_has_power: Captain PFD, F/O PFD,
-- F/O ND, Captain ND, primary EICAS, secondary EICAS)
B747DR_dsp_unit_fail            = deferred_dataref("laminar/B747/displays/fail", "array[6]")
B747DR_dsp_eiu_fail             = deferred_dataref("laminar/B747/eiu/fail", "array[3]")
B747DR_dsp_eiu_used             = deferred_dataref("laminar/B747/eiu/used", "array[3]")
B747DR_dsp_content_unit         = deferred_dataref("laminar/B747/displays/content_unit", "array[6]")
-- failures of the EFIS control panels (L, R) and the EICAS display select panel (5-2 step 2)
B747DR_dsp_efis_fail            = deferred_dataref("laminar/B747/efis/fail", "array[2]")
B747DR_dsp_dsp_fail             = deferred_dataref("laminar/B747/dsp/fail", "number")

B747DR_flt_inst_inbd_disp_fo_sel_dial_pos       = deferred_dataref("laminar/B747/flt_inst/fo_inbd_display/sel_dial_pos", "number")
B747DR_flt_inst_lwr_disp_fo_sel_dial_pos        = deferred_dataref("laminar/B747/flt_inst/fo_lwr_display/sel_dial_pos", "number")

B747DR_efis_min_ref_alt_capt_sel_dial_pos       = deferred_dataref("laminar/B747/efis/min_ref_alt/capt/sel_dial_pos", "number")
B747DR_efis_ref_alt_capt_set_dial_pos           = deferred_dataref("laminar/B747/efis/ref_alt/capt/set_dial_pos", "number")
B747DR_efis_dh_reset_capt_switch_pos            = deferred_dataref("laminar/B747/efis/dh_reset/capt/switch_pos", "number")
B747DR_efis_baro_ref_capt_sel_dial_pos          = deferred_dataref("laminar/B747/efis/baro_ref/capt/sel_dial_pos", "number")
B747DR_efis_baro_std_capt_switch_pos            = deferred_dataref("laminar/B747/efis/baro_std/capt/switch_pos", "number")
B747DR_efis_baro_std_capt_show_preselect            = deferred_dataref("laminar/B747/efis/baro_std/capt/show_preselect", "number")
B747DR_efis_baro_capt_set_dial_pos              = deferred_dataref("laminar/B747/efis/baro/capt/set_dial_pos", "number")
B747DR_efis_baro_capt_preselect                 = deferred_dataref("laminar/B747/efis/baro/capt/preselect", "number")
B747DR_efis_baro_alt_ref_capt                   = deferred_dataref("laminar/B747/efis/baro_ref/capt", "number")

B747DR_efis_min_ref_alt_fo_sel_dial_pos         = deferred_dataref("laminar/B747/efis/min_ref_alt/fo/sel_dial_pos", "number")
B747DR_efis_ref_alt_fo_set_dial_pos             = deferred_dataref("laminar/B747/efis/ref_alt/fo/set_dial_pos", "number")
B747DR_efis_dh_reset_fo_switch_pos              = deferred_dataref("laminar/B747/efis/dh_reset/fo/switch_pos", "number")
B747DR_efis_baro_ref_fo_sel_dial_pos            = deferred_dataref("laminar/B747/efis/baro_ref/fo/sel_dial_pos", "number")
B747DR_efis_baro_std_fo_switch_pos              = deferred_dataref("laminar/B747/efis/baro_std/fo/switch_pos", "number")
B747DR_efis_baro_std_fo_show_preselect              = deferred_dataref("laminar/B747/efis/baro_std/fo/show_preselect", "number")
B747DR_efis_baro_fo_set_dial_pos                = deferred_dataref("laminar/B747/efis/baro/fo/set_dial_pos", "number")
B747DR_efis_baro_fo_preselect                   = deferred_dataref("laminar/B747/efis/baro/fo/preselect", "number")
B747DR_efis_baro_alt_ref_fo                     = deferred_dataref("laminar/B747/efis/baro_ref/fo", "number")

B747DR_efis_fpv_capt_switch_pos                 = deferred_dataref("laminar/B747/efis/fpv/capt/switch_pos", "number")
B747DR_efis_fpv_capt_selected                   = deferred_dataref("laminar/B747/efis/fpv/capt/selected", "number")
B747DR_efis_meters_capt_switch_pos              = deferred_dataref("laminar/B747/efis/meters/capt/switch_pos", "number")
B747DR_efis_meters_capt_selected                = deferred_dataref("laminar/B747/efis/meters/capt/selected", "number")

B747DR_efis_fpv_fo_switch_pos                   = deferred_dataref("laminar/B747/efis/fpv/fo/switch_pos", "number")
B747DR_efis_fpv_fo_selected                     = deferred_dataref("laminar/B747/efis/fpv/fo/selected", "number")
B747DR_efis_meters_fo_switch_pos                = deferred_dataref("laminar/B747/efis/meters/fo/switch_pos", "number")
B747DR_efis_meters_fo_selected                  = deferred_dataref("laminar/B747/efis/meters/fo/selected", "number")

B747DR_pfd_mode_capt		                	= deferred_dataref("laminar/B747/pfd/capt/irs", "number")
B747DR_pfd_mode_fo		                		= deferred_dataref("laminar/B747/pfd/fo/irs", "number")
B747DR_pfd_mode_show_mins          				= deferred_dataref("laminar/B747/pfd/show_mins", "number")
-- each PFD's attitude, heading scale, track, vertical speed shown and the
-- VERT flag (5-2 step 4a: the PFD sources model in B747.60.xt.displays.lua)
B747DR_pfd_att_capt                             = deferred_dataref("laminar/B747/pfd/capt/att", "number")
B747DR_pfd_hdg_capt                             = deferred_dataref("laminar/B747/pfd/capt/hdg", "number")
B747DR_pfd_trk_capt                             = deferred_dataref("laminar/B747/pfd/capt/trk", "number")
B747DR_pfd_vsi_capt                             = deferred_dataref("laminar/B747/pfd/capt/vsi", "number")
B747DR_pfd_vert_capt                            = deferred_dataref("laminar/B747/pfd/capt/vert", "number")
B747DR_pfd_att_fo                               = deferred_dataref("laminar/B747/pfd/fo/att", "number")
B747DR_pfd_hdg_fo                               = deferred_dataref("laminar/B747/pfd/fo/hdg", "number")
B747DR_pfd_trk_fo                               = deferred_dataref("laminar/B747/pfd/fo/trk", "number")
B747DR_pfd_vsi_fo                               = deferred_dataref("laminar/B747/pfd/fo/vsi", "number")
B747DR_pfd_vert_fo                              = deferred_dataref("laminar/B747/pfd/fo/vert", "number")
-- each PFD's barometric setting boxed in amber at the transition (step 4b)
B747DR_pfd_baro_alert_capt                      = deferred_dataref("laminar/B747/pfd/capt/baro_alert", "number")
B747DR_pfd_baro_alert_fo                        = deferred_dataref("laminar/B747/pfd/fo/baro_alert", "number")
-- the pitch limit indication (step 4c): degrees above the airplane symbol,
-- shown; VR's "R" within 4 kt of V1
B747DR_pfd_pli                                  = deferred_dataref("laminar/B747/pfd/pli", "number")
B747DR_pfd_pli_show                             = deferred_dataref("laminar/B747/pfd/pli_show", "number")
B747DR_airspeed_vr_r                            = deferred_dataref("laminar/B747/airspeed/vr_r", "number")
-- (2026-11-24, DSP-4) the 570's (GE) V2 bug shown on the speed tape
B747DR_airspeed_v2_show                         = deferred_dataref("laminar/B747/airspeed/v2_show", "number")
-- the flight path vector (step 4d): shown, the FPV flag, its place on the
-- PFD (pixels from the attitude display's centre: x right, y up); the
-- PITCH and ROLL disagree flags (both PFDs)
B747DR_pfd_fpv_show_capt                        = deferred_dataref("laminar/B747/pfd/capt/fpv_show", "number")
B747DR_pfd_fpv_flag_capt                        = deferred_dataref("laminar/B747/pfd/capt/fpv_flag", "number")
B747DR_pfd_fpv_x_capt                           = deferred_dataref("laminar/B747/pfd/capt/fpv_x", "number")
B747DR_pfd_fpv_y_capt                           = deferred_dataref("laminar/B747/pfd/capt/fpv_y", "number")
B747DR_pfd_fpv_show_fo                          = deferred_dataref("laminar/B747/pfd/fo/fpv_show", "number")
B747DR_pfd_fpv_flag_fo                          = deferred_dataref("laminar/B747/pfd/fo/fpv_flag", "number")
B747DR_pfd_fpv_x_fo                             = deferred_dataref("laminar/B747/pfd/fo/fpv_x", "number")
B747DR_pfd_fpv_y_fo                             = deferred_dataref("laminar/B747/pfd/fo/fpv_y", "number")
B747DR_pfd_pitch_flag                           = deferred_dataref("laminar/B747/pfd/pitch_flag", "number")
B747DR_pfd_roll_flag                            = deferred_dataref("laminar/B747/pfd/roll_flag", "number")
-- the ILS (step 4e, B747.60.pfd_ils_model.lua): the approach reference and
-- course shown; the localizer scale (0 none, 1, 2 amber, 3 expanded, 4
-- expanded amber) and pointer (0 none or the flash's dark half, 1 filled,
-- 2 hollow, 3 on the expanded scale), the glideslope scale (0, 1, 2 amber)
-- and pointer (0, 1 filled, 2 hollow), the LOC and G/S flags, the rising
-- runway
B747DR_pfd_ils_show_capt                        = deferred_dataref("laminar/B747/pfd/capt/ils_show", "number")
B747DR_pfd_loc_scale_capt                       = deferred_dataref("laminar/B747/pfd/capt/loc_scale", "number")
B747DR_pfd_loc_ptr_capt                         = deferred_dataref("laminar/B747/pfd/capt/loc_ptr", "number")
B747DR_pfd_loc_flag_capt                        = deferred_dataref("laminar/B747/pfd/capt/loc_flag", "number")
B747DR_pfd_gs_scale_capt                        = deferred_dataref("laminar/B747/pfd/capt/gs_scale", "number")
B747DR_pfd_gs_ptr_capt                          = deferred_dataref("laminar/B747/pfd/capt/gs_ptr", "number")
B747DR_pfd_gs_flag_capt                         = deferred_dataref("laminar/B747/pfd/capt/gs_flag", "number")
B747DR_pfd_rwy_show_capt                        = deferred_dataref("laminar/B747/pfd/capt/rwy_show", "number")
B747DR_pfd_ils_show_fo                          = deferred_dataref("laminar/B747/pfd/fo/ils_show", "number")
B747DR_pfd_loc_scale_fo                         = deferred_dataref("laminar/B747/pfd/fo/loc_scale", "number")
B747DR_pfd_loc_ptr_fo                           = deferred_dataref("laminar/B747/pfd/fo/loc_ptr", "number")
B747DR_pfd_loc_flag_fo                          = deferred_dataref("laminar/B747/pfd/fo/loc_flag", "number")
B747DR_pfd_gs_scale_fo                          = deferred_dataref("laminar/B747/pfd/fo/gs_scale", "number")
B747DR_pfd_gs_ptr_fo                            = deferred_dataref("laminar/B747/pfd/fo/gs_ptr", "number")
B747DR_pfd_gs_flag_fo                           = deferred_dataref("laminar/B747/pfd/fo/gs_flag", "number")
B747DR_pfd_rwy_show_fo                          = deferred_dataref("laminar/B747/pfd/fo/rwy_show", "number")
-- step 5b: the ILS receiver each PFD and ND uses (1 L, 2 C, 3 R: the EIU
-- in use), its localizer and glideslope deviations (dots), the approach
-- reference's identifier, or the frequency until the identification
B747DR_pfd_ils_rx_capt                          = deferred_dataref("laminar/B747/pfd/capt/ils_rx", "number")
B747DR_pfd_loc_dots_capt                        = deferred_dataref("laminar/B747/pfd/capt/loc_dots", "number")
B747DR_pfd_gs_dots_capt                         = deferred_dataref("laminar/B747/pfd/capt/gs_dots", "number")
B747DR_pfd_ils_ref_capt                         = deferred_dataref("laminar/B747/pfd/capt/ils_ref", "string")
B747DR_pfd_ils_rx_fo                            = deferred_dataref("laminar/B747/pfd/fo/ils_rx", "number")
B747DR_pfd_loc_dots_fo                          = deferred_dataref("laminar/B747/pfd/fo/loc_dots", "number")
B747DR_pfd_gs_dots_fo                           = deferred_dataref("laminar/B747/pfd/fo/gs_dots", "number")
B747DR_pfd_ils_ref_fo                           = deferred_dataref("laminar/B747/pfd/fo/ils_ref", "string")
-- step 5b: each ND in APP mode on the same receiver: the localizer and
-- glideslope scales (0, 1), pointers (0 none, 1 filled, 2 hollow) and
-- flags, the course (0 none, 1 dashes, 2 shown) and its degrees, the DME
-- (0 dashes, 1 the distance, 2 the flag) and its distance, the frequency or
-- identifier ("---" without a runway course); dashes for the panel
B747DR_nd_loc_scale_capt                        = deferred_dataref("laminar/B747/nd/capt/loc_scale", "number")
B747DR_nd_loc_ptr_capt                          = deferred_dataref("laminar/B747/nd/capt/loc_ptr", "number")
B747DR_nd_loc_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/loc_flag", "number")
B747DR_nd_gs_scale_capt                         = deferred_dataref("laminar/B747/nd/capt/gs_scale", "number")
B747DR_nd_gs_ptr_capt                           = deferred_dataref("laminar/B747/nd/capt/gs_ptr", "number")
B747DR_nd_gs_flag_capt                          = deferred_dataref("laminar/B747/nd/capt/gs_flag", "number")
B747DR_nd_crs_capt                              = deferred_dataref("laminar/B747/nd/capt/crs", "number")
B747DR_nd_crs_deg_capt                          = deferred_dataref("laminar/B747/nd/capt/crs_deg", "number")
B747DR_nd_dme_capt                              = deferred_dataref("laminar/B747/nd/capt/dme", "number")
B747DR_nd_dme_nm_capt                           = deferred_dataref("laminar/B747/nd/capt/dme_nm", "number")
B747DR_nd_ils_ref_capt                          = deferred_dataref("laminar/B747/nd/capt/ils_ref", "string")
B747DR_nd_loc_scale_fo                          = deferred_dataref("laminar/B747/nd/fo/loc_scale", "number")
B747DR_nd_loc_ptr_fo                            = deferred_dataref("laminar/B747/nd/fo/loc_ptr", "number")
B747DR_nd_loc_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/loc_flag", "number")
B747DR_nd_gs_scale_fo                           = deferred_dataref("laminar/B747/nd/fo/gs_scale", "number")
B747DR_nd_gs_ptr_fo                             = deferred_dataref("laminar/B747/nd/fo/gs_ptr", "number")
B747DR_nd_gs_flag_fo                            = deferred_dataref("laminar/B747/nd/fo/gs_flag", "number")
B747DR_nd_crs_fo                                = deferred_dataref("laminar/B747/nd/fo/crs", "number")
B747DR_nd_crs_deg_fo                            = deferred_dataref("laminar/B747/nd/fo/crs_deg", "number")
B747DR_nd_dme_fo                                = deferred_dataref("laminar/B747/nd/fo/dme", "number")
B747DR_nd_dme_nm_fo                             = deferred_dataref("laminar/B747/nd/fo/dme_nm", "number")
B747DR_nd_ils_ref_fo                            = deferred_dataref("laminar/B747/nd/fo/ils_ref", "string")
B747DR_nd_dashes                                = deferred_dataref("laminar/B747/nd/dashes", "string")
-- step 5b: each ND's reference VOR in VOR mode (1 VOR L, 2 VOR R), its flag
-- (0 none, 1 VOR L, 2 VOR R), deviation bar and scale (0, 1), course (0 none,
-- 1 dashes, 2 shown) and its degrees, TO/FROM (0 none, 1 TO, 2 FROM), DME
-- (0 dashes, 1 the distance, 2 the flag) and its distance, the frequency or
-- identifier
B747DR_nd_vor_rx_capt                           = deferred_dataref("laminar/B747/nd/capt/vor_rx", "number")
B747DR_nd_vor_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/vor_flag", "number")
B747DR_nd_vor_dev_capt                          = deferred_dataref("laminar/B747/nd/capt/vor_dev", "number")
B747DR_nd_vor_crs_capt                          = deferred_dataref("laminar/B747/nd/capt/vor_crs", "number")
B747DR_nd_vor_crs_deg_capt                      = deferred_dataref("laminar/B747/nd/capt/vor_crs_deg", "number")
B747DR_nd_to_from_capt                          = deferred_dataref("laminar/B747/nd/capt/to_from", "number")
B747DR_nd_vor_dme_capt                          = deferred_dataref("laminar/B747/nd/capt/vor_dme", "number")
B747DR_nd_vor_dme_nm_capt                       = deferred_dataref("laminar/B747/nd/capt/vor_dme_nm", "number")
B747DR_nd_vor_ref_capt                          = deferred_dataref("laminar/B747/nd/capt/vor_ref", "string")
B747DR_nd_vor_rx_fo                             = deferred_dataref("laminar/B747/nd/fo/vor_rx", "number")
B747DR_nd_vor_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/vor_flag", "number")
B747DR_nd_vor_dev_fo                            = deferred_dataref("laminar/B747/nd/fo/vor_dev", "number")
B747DR_nd_vor_crs_fo                            = deferred_dataref("laminar/B747/nd/fo/vor_crs", "number")
B747DR_nd_vor_crs_deg_fo                        = deferred_dataref("laminar/B747/nd/fo/vor_crs_deg", "number")
B747DR_nd_to_from_fo                            = deferred_dataref("laminar/B747/nd/fo/to_from", "number")
B747DR_nd_vor_dme_fo                            = deferred_dataref("laminar/B747/nd/fo/vor_dme", "number")
B747DR_nd_vor_dme_nm_fo                         = deferred_dataref("laminar/B747/nd/fo/vor_dme_nm", "number")
B747DR_nd_vor_ref_fo                            = deferred_dataref("laminar/B747/nd/fo/vor_ref", "string")
-- step 5b: each ND's left and right bearing pointers (0 none, 1 VOR, 2 ADF)
-- and their directions on the display, the lower corner blocks (0 none, 1
-- VOR, 2 ADF), the receiver's flag instead of its name, the VOR block's DME
-- (0 dashes, 1 the distance, 2 the flag); the receivers' frequency or
-- identifier
B747DR_nd_ptr_l_capt                            = deferred_dataref("laminar/B747/nd/capt/ptr_l", "number")
B747DR_nd_ptr_r_capt                            = deferred_dataref("laminar/B747/nd/capt/ptr_r", "number")
B747DR_nd_brg_l_capt                            = deferred_dataref("laminar/B747/nd/capt/brg_l", "number")
B747DR_nd_brg_r_capt                            = deferred_dataref("laminar/B747/nd/capt/brg_r", "number")
B747DR_nd_rad_l_capt                            = deferred_dataref("laminar/B747/nd/capt/rad_l", "number")
B747DR_nd_rad_r_capt                            = deferred_dataref("laminar/B747/nd/capt/rad_r", "number")
B747DR_nd_rad_l_flag_capt                       = deferred_dataref("laminar/B747/nd/capt/rad_l_flag", "number")
B747DR_nd_rad_r_flag_capt                       = deferred_dataref("laminar/B747/nd/capt/rad_r_flag", "number")
B747DR_nd_rad_l_dme_capt                        = deferred_dataref("laminar/B747/nd/capt/rad_l_dme", "number")
B747DR_nd_rad_r_dme_capt                        = deferred_dataref("laminar/B747/nd/capt/rad_r_dme", "number")
B747DR_nd_ptr_l_fo                              = deferred_dataref("laminar/B747/nd/fo/ptr_l", "number")
B747DR_nd_ptr_r_fo                              = deferred_dataref("laminar/B747/nd/fo/ptr_r", "number")
B747DR_nd_brg_l_fo                              = deferred_dataref("laminar/B747/nd/fo/brg_l", "number")
B747DR_nd_brg_r_fo                              = deferred_dataref("laminar/B747/nd/fo/brg_r", "number")
B747DR_nd_rad_l_fo                              = deferred_dataref("laminar/B747/nd/fo/rad_l", "number")
B747DR_nd_rad_r_fo                              = deferred_dataref("laminar/B747/nd/fo/rad_r", "number")
B747DR_nd_rad_l_flag_fo                         = deferred_dataref("laminar/B747/nd/fo/rad_l_flag", "number")
B747DR_nd_rad_r_flag_fo                         = deferred_dataref("laminar/B747/nd/fo/rad_r_flag", "number")
B747DR_nd_rad_l_dme_fo                          = deferred_dataref("laminar/B747/nd/fo/rad_l_dme", "number")
B747DR_nd_rad_r_dme_fo                          = deferred_dataref("laminar/B747/nd/fo/rad_r_dme", "number")
B747DR_nd_vor_l_ref                             = deferred_dataref("laminar/B747/nd/vor_l_ref", "string")
B747DR_nd_vor_r_ref                             = deferred_dataref("laminar/B747/nd/vor_r_ref", "string")
B747DR_nd_adf_l_ref                             = deferred_dataref("laminar/B747/nd/adf_l_ref", "string")
B747DR_nd_adf_r_ref                             = deferred_dataref("laminar/B747/nd/adf_r_ref", "string")
-- 5-2 step 5c: the POS switch's symbols (B747.60.nd_model.lua): each IRU's position and
-- the GPS position shown; the VOR L and R raw data radials shown, their direction on the
-- display, their length and the last segment's offset (pixels), the tick mark at the DME
-- distance, the label's turn (along the line, readable), its side (1 the line to the
-- right, 2 to the left) and text (R-200)
B747DR_nd_capt_pos_iru                          = deferred_dataref("laminar/B747/nd/capt/pos_iru", "array[3]")
B747DR_nd_capt_pos_gps                          = deferred_dataref("laminar/B747/nd/capt/pos_gps", "number")
B747DR_nd_capt_pos_rad_l                        = deferred_dataref("laminar/B747/nd/capt/pos_rad_l", "number")
B747DR_nd_capt_pos_rad_l_brg                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_brg", "number")
B747DR_nd_capt_pos_rad_l_len                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_len", "number")
B747DR_nd_capt_pos_rad_l_end                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_end", "number")
B747DR_nd_capt_pos_rad_l_tick                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_tick", "number")
B747DR_nd_capt_pos_rad_l_tbrg                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_tbrg", "number")
B747DR_nd_capt_pos_rad_l_tside                  = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_tside", "number")
B747DR_nd_capt_pos_rad_l_text                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_l_text", "string")
B747DR_nd_capt_pos_rad_r                        = deferred_dataref("laminar/B747/nd/capt/pos_rad_r", "number")
B747DR_nd_capt_pos_rad_r_brg                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_brg", "number")
B747DR_nd_capt_pos_rad_r_len                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_len", "number")
B747DR_nd_capt_pos_rad_r_end                    = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_end", "number")
B747DR_nd_capt_pos_rad_r_tick                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_tick", "number")
B747DR_nd_capt_pos_rad_r_tbrg                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_tbrg", "number")
B747DR_nd_capt_pos_rad_r_tside                  = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_tside", "number")
B747DR_nd_capt_pos_rad_r_text                   = deferred_dataref("laminar/B747/nd/capt/pos_rad_r_text", "string")
B747DR_nd_fo_pos_iru                            = deferred_dataref("laminar/B747/nd/fo/pos_iru", "array[3]")
B747DR_nd_fo_pos_gps                            = deferred_dataref("laminar/B747/nd/fo/pos_gps", "number")
B747DR_nd_fo_pos_rad_l                          = deferred_dataref("laminar/B747/nd/fo/pos_rad_l", "number")
B747DR_nd_fo_pos_rad_l_brg                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_brg", "number")
B747DR_nd_fo_pos_rad_l_len                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_len", "number")
B747DR_nd_fo_pos_rad_l_end                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_end", "number")
B747DR_nd_fo_pos_rad_l_tick                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_tick", "number")
B747DR_nd_fo_pos_rad_l_tbrg                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_tbrg", "number")
B747DR_nd_fo_pos_rad_l_tside                    = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_tside", "number")
B747DR_nd_fo_pos_rad_l_text                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_l_text", "string")
B747DR_nd_fo_pos_rad_r                          = deferred_dataref("laminar/B747/nd/fo/pos_rad_r", "number")
B747DR_nd_fo_pos_rad_r_brg                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_brg", "number")
B747DR_nd_fo_pos_rad_r_len                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_len", "number")
B747DR_nd_fo_pos_rad_r_end                      = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_end", "number")
B747DR_nd_fo_pos_rad_r_tick                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_tick", "number")
B747DR_nd_fo_pos_rad_r_tbrg                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_tbrg", "number")
B747DR_nd_fo_pos_rad_r_tside                    = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_tside", "number")
B747DR_nd_fo_pos_rad_r_text                     = deferred_dataref("laminar/B747/nd/fo/pos_rad_r_text", "string")
-- the ND (5-2 step 5a, B747.60.nd_model.lua): the compass rose and the
-- digital heading or track shown; the TRK, HDG, MAP and VTK flags; the
-- current heading pointer (APP, VOR, MAP; PLN); the selected heading bug and
-- its dashed line; the wind arrow shown and its direction on the display
B747DR_nd_rose_capt                             = deferred_dataref("laminar/B747/nd/capt/rose", "number")
-- the box at the top (the 405's HDG in all modes, the 570's TRK in MAP and
-- PLAN): 1 HDG, 2 TRK, in PLAN 3 HDG, 4 TRK
B747DR_nd_box_capt                              = deferred_dataref("laminar/B747/nd/capt/box", "number")
B747DR_nd_box_fo                                = deferred_dataref("laminar/B747/nd/fo/box", "number")
B747DR_nd_trk_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/trk_flag", "number")
B747DR_nd_hdg_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/hdg_flag", "number")
B747DR_nd_map_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/map_flag", "number")
B747DR_nd_vtk_flag_capt                         = deferred_dataref("laminar/B747/nd/capt/vtk_flag", "number")
B747DR_nd_hdg_ptr_capt                          = deferred_dataref("laminar/B747/nd/capt/hdg_ptr", "number")
B747DR_nd_hdg_ptr_pln_capt                      = deferred_dataref("laminar/B747/nd/capt/hdg_ptr_pln", "number")
B747DR_nd_hdg_bug_capt                          = deferred_dataref("laminar/B747/nd/capt/hdg_bug", "number")
B747DR_nd_hdg_line_capt                         = deferred_dataref("laminar/B747/nd/capt/hdg_line", "number")
B747DR_nd_wind_capt                             = deferred_dataref("laminar/B747/nd/capt/wind", "number")
B747DR_nd_wind_deg_capt                         = deferred_dataref("laminar/B747/nd/capt/wind_deg", "number")
B747DR_nd_rose_fo                               = deferred_dataref("laminar/B747/nd/fo/rose", "number")
B747DR_nd_trk_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/trk_flag", "number")
B747DR_nd_hdg_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/hdg_flag", "number")
B747DR_nd_map_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/map_flag", "number")
B747DR_nd_vtk_flag_fo                           = deferred_dataref("laminar/B747/nd/fo/vtk_flag", "number")
-- 6-1/6-2 step 11d2b: the active waypoint's ETA and distance shown (1; the
-- FMC the NAV source selector selects working: B747.60.xt.displays.lua)
B747DR_nd_wpt_data_capt                         = deferred_dataref("laminar/B747/nd/capt/wpt_data", "number")
B747DR_nd_wpt_data_fo                           = deferred_dataref("laminar/B747/nd/fo/wpt_data", "number")
B747DR_nd_hdg_ptr_fo                            = deferred_dataref("laminar/B747/nd/fo/hdg_ptr", "number")
B747DR_nd_hdg_ptr_pln_fo                        = deferred_dataref("laminar/B747/nd/fo/hdg_ptr_pln", "number")
B747DR_nd_hdg_bug_fo                            = deferred_dataref("laminar/B747/nd/fo/hdg_bug", "number")
B747DR_nd_hdg_line_fo                           = deferred_dataref("laminar/B747/nd/fo/hdg_line", "number")
B747DR_nd_wind_fo                               = deferred_dataref("laminar/B747/nd/fo/wind", "number")
B747DR_nd_wind_deg_fo                           = deferred_dataref("laminar/B747/nd/fo/wind_deg", "number")
B747DR_nd_trk_line_capt                         = deferred_dataref("laminar/B747/nd/capt/trk_line", "number")
B747DR_nd_trk_line_fo                           = deferred_dataref("laminar/B747/nd/fo/trk_line", "number")
-- (2026-11-05) PLAN's picture (0 not PLAN, 1 the range circles, 2 the CRT's
-- MAP top portion: FCOM p.1027-1029) and the map centred (CTR, or PLAN's
-- circles: the panel's centred groups, the ND module's symbols, the FMS
-- bridge's route line); B747.60.nd_model.lua
B747DR_nd_pln_style_capt                        = deferred_dataref("laminar/B747/nd/capt/pln_style", "number")
B747DR_nd_pln_style_fo                          = deferred_dataref("laminar/B747/nd/fo/pln_style", "number")
B747DR_nd_centred_capt                          = deferred_dataref("laminar/B747/nd/capt/centred", "number")
B747DR_nd_centred_fo                            = deferred_dataref("laminar/B747/nd/fo/centred", "number")
-- MAP CTR (2026-10-28): its track line and range scale, and X-Plane's map
-- drawn at half size at 640 NM (the display glue)
B747DR_nd_trk_line_ctr_capt                     = deferred_dataref("laminar/B747/nd/capt/trk_line_ctr", "number")
B747DR_nd_trk_line_ctr_fo                       = deferred_dataref("laminar/B747/nd/fo/trk_line_ctr", "number")
B747DR_nd_xp_map_half_capt                      = deferred_dataref("laminar/B747/nd/capt/xp_map_half", "number")
B747DR_nd_xp_map_half_fo                        = deferred_dataref("laminar/B747/nd/fo/xp_map_half", "number")
B747DR_nd_fo_heading_bug            			= deferred_dataref("laminar/B747/nd/mode/fo/show_heading_bug", "number")
B747DR_nd_capt_heading_bug          			= deferred_dataref("laminar/B747/nd/mode/capt/show_heading_bug", "number")


B747DR_nd_mode_capt_sel_dial_pos                = deferred_dataref("laminar/B747/nd/mode/capt/sel_dial_pos", "number")
B747DR_nd_range_capt_sel_dial_pos               = deferred_dataref("laminar/B747/nd/range/capt/sel_dial_pos", "number")

B747DR_nd_center_capt_switch_pos                = deferred_dataref("laminar/B747/nd/center/capt/switch_pos", "number")
B747DR_nd_traffic_capt_switch_pos               = deferred_dataref("laminar/B747/nd/traffic/capt/switch_pos", "number")

B747_nd_map_center_capt                         = deferred_dataref("laminar/B747/nd/map_center/capt", "number")
B747_nd_map_center_fo                           = deferred_dataref("laminar/B747/nd/map_center/fo", "number")
B747DR_nd_mode_fo_sel_dial_pos                  = deferred_dataref("laminar/B747/nd/mode/fo/sel_dial_pos", "number")
B747DR_nd_range_fo_sel_dial_pos                 = deferred_dataref("laminar/B747/nd/range/fo/sel_dial_pos", "number")

B747DR_nd_center_fo_switch_pos                  = deferred_dataref("laminar/B747/nd/center/fo/switch_pos", "number")
B747DR_nd_traffic_fo_switch_pos                 = deferred_dataref("laminar/B747/nd/traffic/fo/switch_pos", "number")



B747DR_nd_wxr_capt_switch_pos                   = deferred_dataref("laminar/B747/nd/wxr/capt/switch_pos", "number")
B747DR_nd_sta_capt_switch_pos                   = deferred_dataref("laminar/B747/nd/sta/capt/switch_pos", "number")
B747DR_nd_wpt_capt_switch_pos                   = deferred_dataref("laminar/B747/nd/wpt/capt/switch_pos", "number")
B747DR_nd_arpt_capt_switch_pos                  = deferred_dataref("laminar/B747/nd/arpt/capt/switch_pos", "number")
B747DR_nd_data_capt_switch_pos                  = deferred_dataref("laminar/B747/nd/data/capt/switch_pos", "number")
B747DR_nd_pos_capt_switch_pos                   = deferred_dataref("laminar/B747/nd/pos/capt/switch_pos", "number")
B747DR_nd_terr_capt_switch_pos                  = deferred_dataref("laminar/B747/nd/terr/capt/switch_pos", "number")

B747DR_nd_capt_terr                          = deferred_dataref("laminar/B747/nd/data/capt/terr", "number")
B747DR_nd_fo_terr                          	= deferred_dataref("laminar/B747/nd/data/fo/terr", "number")
B747DR_nd_capt_vor_ndb                          = deferred_dataref("laminar/B747/nd/data/capt/vor_ndb", "number")
B747DR_nd_fo_vor_ndb                          	= deferred_dataref("laminar/B747/nd/data/fo/vor_ndb", "number")
B747DR_nd_capt_wpt                          = deferred_dataref("laminar/B747/nd/data/capt/wpt", "number")
B747DR_nd_fo_wpt                         	= deferred_dataref("laminar/B747/nd/data/fo/wpt", "number")
B747DR_nd_capt_apt	                        = deferred_dataref("laminar/B747/nd/data/capt/apt", "number")
B747DR_nd_fo_apt	                        = deferred_dataref("laminar/B747/nd/data/fo/apt", "number")
-- 5-2 step 5c: the EFIS control panels' DATA and POS selections (FCOM p.1040)
B747DR_nd_capt_data                             = deferred_dataref("laminar/B747/nd/data/capt/data", "number")
B747DR_nd_fo_data                               = deferred_dataref("laminar/B747/nd/data/fo/data", "number")
B747DR_nd_capt_pos                              = deferred_dataref("laminar/B747/nd/data/capt/pos", "number")
B747DR_nd_fo_pos                                = deferred_dataref("laminar/B747/nd/data/fo/pos", "number")
B747DR_nd_capt_tfc	                        = deferred_dataref("laminar/B747/nd/capt/tfc", "number")
B747DR_nd_fo_tfc	                        = deferred_dataref("laminar/B747/nd/fo/tfc", "number")

B747_nd_vorL_ID_flag_capt                       = deferred_dataref("laminar/B747/nd/vorL_id_flag/capt", "number")
B747_nd_vorR_ID_flag_capt                       = deferred_dataref("laminar/B747/nd/vorR_id_flag/capt", "number")

B747_nd_adfL_ID_flag_capt                       = deferred_dataref("laminar/B747/nd/adfL_id_flag/capt", "number")
B747_nd_adfR_ID_flag_capt                       = deferred_dataref("laminar/B747/nd/adfR_id_flag/capt", "number")

B747_exp_fo_nd_track_line_on                       = deferred_dataref("laminar/B747/nd/fo/track_line_on", "number")
B747_exp_capt_nd_track_line_on                       = deferred_dataref("laminar/B747/nd/capt/track_line_on", "number")

B747DR_nd_wxr_fo_switch_pos                     = deferred_dataref("laminar/B747/nd/wxr/fo/switch_pos", "number")
B747DR_nd_sta_fo_switch_pos                     = deferred_dataref("laminar/B747/nd/sta/fo/switch_pos", "number")
B747DR_nd_wpt_fo_switch_pos                     = deferred_dataref("laminar/B747/nd/wpt/fo/switch_pos", "number")
B747DR_nd_arpt_fo_switch_pos                    = deferred_dataref("laminar/B747/nd/arpt/fo/switch_pos", "number")
B747DR_nd_data_fo_switch_pos                    = deferred_dataref("laminar/B747/nd/data/fo/switch_pos", "number")
B747DR_nd_pos_fo_switch_pos                     = deferred_dataref("laminar/B747/nd/pos/fo/switch_pos", "number")
B747DR_nd_terr_fo_switch_pos                    = deferred_dataref("laminar/B747/nd/terr/fo/switch_pos", "number")
B747DR_nd_capt_traffic_Selected                 = deferred_dataref("laminar/B747/nd/traffic/capt/selected", "number")
B747DR_nd_fo_traffic_Selected                   = deferred_dataref("laminar/B747/nd/traffic/fo/selected", "number")
B747_nd_vorL_ID_flag_fo                         = deferred_dataref("laminar/B747/nd/vorL_id_flag/fo", "number")
B747_nd_vorR_ID_flag_fo                         = deferred_dataref("laminar/B747/nd/vorR_id_flag/fo", "number")

B747_nd_adfL_ID_flag_fo                         = deferred_dataref("laminar/B747/nd/adfL_id_flag/fo", "number")
B747_nd_adfR_ID_flag_fo                         = deferred_dataref("laminar/B747/nd/adfR_id_flag/fo", "number")

B747DR_dsp_eng_switch_pos                       = deferred_dataref("laminar/B747/dsp/eng/switch_pos", "number")
B747DR_dsp_stat_switch_pos                      = deferred_dataref("laminar/B747/dsp/stat/switch_pos", "number")
B747DR_dsp_elec_switch_pos                      = deferred_dataref("laminar/B747/dsp/elec/switch_pos", "number")
B747DR_dsp_fuel_switch_pos                      = deferred_dataref("laminar/B747/dsp/fuel/switch_pos", "number")
B747DR_dsp_ecs_switch_pos                       = deferred_dataref("laminar/B747/dsp/ecs/switch_pos", "number")
B747DR_dsp_hyd_switch_pos                       = deferred_dataref("laminar/B747/dsp/hyd/switch_pos", "number")
B747DR_dsp_drs_switch_pos                       = deferred_dataref("laminar/B747/dsp/drs/switch_pos", "number")
B747DR_dsp_gear_switch_pos                      = deferred_dataref("laminar/B747/dsp/gear/switch_pos", "number")

B747DR_dsp_canc_switch_pos                      = deferred_dataref("laminar/B747/dsp/canc/switch_pos", "number")
B747DR_dsp_rcl_switch_pos                       = deferred_dataref("laminar/B747/dsp/rcl/switch_pos", "number")

B747DR_dsp_synoptic_display                     = deferred_dataref("laminar/B747/dsp/synoptic_display", "number")

B747DR_STAT_msg_page                            = deferred_dataref("laminar/B747/STAT/msg_page", "number")
B747DR_STAT_num_msg_pages                       = deferred_dataref("laminar/B747/STAT/num_msg_pages", "number")


B747DR_RMI_left_bearing                         = deferred_dataref("laminar/B747/rmi_left/captain/bearing", "number")
B747DR_RMI_right_bearing                        = deferred_dataref("laminar/B747/rmi_right/captain/bearing", "number")

B747DR_alt_hectopascal                          = deferred_dataref("laminar/B747/altimeter/baro_hectopascal", "number")
B747DR_altimter_ft_adjusted                     = deferred_dataref("laminar/B747/altimeter/ft_adjusted", "number")

B747DR_dec_ht_display_status                    = deferred_dataref("laminar/B747/dec_height/display_status", "number")
B747DR_radio_alt_display_status                 = deferred_dataref("laminar/B747/radio_alt/display_status", "number")
-- the F/O's DH alert (the Captain's is display_status): 0 green, 1 amber, 2 the flash's dark half
B747DR_dec_ht_display_status_fo                 = deferred_dataref("laminar/B747/dec_height/display_status_fo", "number")
B747DR_radio_alt_display_status_fo              = deferred_dataref("laminar/B747/radio_alt/display_status_fo", "number")

B747DR_radio_altitude                           = deferred_dataref("laminar/B747/efis/radio_altitude", "number")

B747DR_vertical_speed_fpm                       = deferred_dataref("laminar/B747/vsi/fpm", "number")

B747DR_airspeed_debugspeed                             = deferred_dataref("laminar/B747/airspeed/debugspeed", "number")
B747DR_airspeed_flapsRef                              = deferred_dataref("laminar/B747/airspeed/flapsRef", "number")
B747DR_airspeed_V1                              = deferred_dataref("laminar/B747/airspeed/V1", "number")
B747DR_airspeed_Vr                              = deferred_dataref("laminar/B747/airspeed/Vr", "number")
B747DR_airspeed_V2                              = deferred_dataref("laminar/B747/airspeed/V2", "number")
-- the FMC's computed takeoff speeds (6-1/6-2 step 3b), before selection
B747DR_airspeed_V1_ref                          = deferred_dataref("laminar/B747/airspeed/V1_ref", "number")
B747DR_airspeed_Vr_ref                          = deferred_dataref("laminar/B747/airspeed/Vr_ref", "number")
B747DR_airspeed_V2_ref                          = deferred_dataref("laminar/B747/airspeed/V2_ref", "number")
B747DR_airspeed_Va                              = deferred_dataref("laminar/B747/airspeed/Va", "number")
B747DR_airspeed_Vf0                             = deferred_dataref("laminar/B747/airspeed/Vf0", "number")
B747DR_airspeed_Vf1                             = deferred_dataref("laminar/B747/airspeed/Vf1", "number")
B747DR_airspeed_Vf5                             = deferred_dataref("laminar/B747/airspeed/Vf5", "number")
B747DR_airspeed_Vf10                            = deferred_dataref("laminar/B747/airspeed/Vf10", "number")
B747DR_airspeed_Vf20                            = deferred_dataref("laminar/B747/airspeed/Vf20", "number")
B747DR_airspeed_Vf25                            = deferred_dataref("laminar/B747/airspeed/Vf25", "number")
B747DR_airspeed_Vf30                            = deferred_dataref("laminar/B747/airspeed/Vf30", "number")
B747DR_airspeed_Vfe0                            = deferred_dataref("laminar/B747/airspeed/Vfe0", "number")
B747DR_airspeed_Vfe1                            = deferred_dataref("laminar/B747/airspeed/Vfe1", "number")
B747DR_airspeed_Vfe5                            = deferred_dataref("laminar/B747/airspeed/Vfe2", "number")
B747DR_airspeed_Vfe10                           = deferred_dataref("laminar/B747/airspeed/Vfe10", "number")
B747DR_airspeed_Vfe20                           = deferred_dataref("laminar/B747/airspeed/Vfe20", "number")
B747DR_airspeed_Vfe25                           = deferred_dataref("laminar/B747/airspeed/Vfe25", "number")
B747DR_airspeed_Vfe30                           = deferred_dataref("laminar/B747/airspeed/Vfe30", "number")
B747DR_airspeed_Vlo                             = deferred_dataref("laminar/B747/airspeed/Vlo", "number")
B747DR_airspeed_Mlo                             = deferred_dataref("laminar/B747/airspeed/Mlo", "number")
B747DR_airspeed_Vle                             = deferred_dataref("laminar/B747/airspeed/Vle", "number")
B747DR_airspeed_Mle                             = deferred_dataref("laminar/B747/airspeed/Mle", "number")
B747DR_airspeed_Vmo                             = deferred_dataref("laminar/B747/airspeed/Vmo", "number")
B747DR_airspeed_Mmo                             = deferred_dataref("laminar/B747/airspeed/Mmo", "number")
B747DR_airspeed_Mms                             = deferred_dataref("laminar/B747/airspeed/Mms", "number")
B747DR_airspeed_Vmc                             = deferred_dataref("laminar/B747/airspeed/Vmc", "number")
B747DR_airspeed_Vne                             = deferred_dataref("laminar/B747/airspeed/Vne", "number")
B747DR_airspeed_Mne                             = deferred_dataref("laminar/B747/airspeed/Mne", "number")
B747DR_airspeed_Vref30                          = deferred_dataref("laminar/B747/airspeed/Vref30", "number")
B747DR_airspeed_Vref                          = deferred_dataref("laminar/B747/airspeed/Vref", "number")
B747DR_airspeed_VrefFlap                          = deferred_dataref("laminar/B747/airspeed/VrefFlap", "number")
B747DR_airspeed_showVf25                            = deferred_dataref("laminar/B747/airspeed/showVf25", "number")
B747DR_airspeed_showVf30                            = deferred_dataref("laminar/B747/airspeed/showVf30", "number")
-- which flap maneuver speed bugs show: [0] UP, 1, 5, 10, 20, 25, [6] 30 (5-2 step 3a)
B747DR_airspeed_show_vf                             = deferred_dataref("laminar/B747/airspeed/show_vf", "array[7]")

B747DR_airspeed_Vmax                            = deferred_dataref("laminar/B747/airspeed/Vmax", "number")
B747DR_airspeed_Vmaxm                           = deferred_dataref("laminar/B747/airspeed/Vmaxm", "number")
B747DR_airspeed_Vs                              = deferred_dataref("laminar/B747/airspeed/Vs", "number")
-- the minimum maneuvering speed (5-2 step 3b; Vmc keeps the old formula for
-- the AFDS, A/T and VNAV speed floors until their rebuild)
B747DR_airspeed_Vminm                           = deferred_dataref("laminar/B747/airspeed/Vminm", "number")
-- the stick shaker (1 on), from the minimum speed model: the sound's
-- (fmod/747-400*.snd) condition. X-Plane's own stall warning goes by the
-- acf's angle of attack and fought the plugin's (2026-11-04, notes/ATA-31.md §44)
B747DR_stick_shaker                             = deferred_dataref("laminar/B747/warning/stick_shaker", "number")
-- (N19-FAIL-01, the failure window) the column shakers' motors failed, 1:
-- [0] the captain's, [1] the first officer's (ATA27 p.694: each column has
-- its own; MMEL p.138 (27-32-1): one may be inoperative)
B747DR_stick_shaker_fail                        = deferred_dataref("laminar/B747/warning/fail/stick_shaker", "array[2]")
-- the speed tape's bands minus each PFD's airspeed, kt (5-2 step 3b): [0]
-- the minimum speed, [1] the minimum maneuvering speed, [2] the maximum
-- maneuvering speed, [3] the maximum speed; the panel's band groups stay put
B747DR_airspeed_tape_capt                       = deferred_dataref("laminar/B747/airspeed/tape_capt", "array[4]")
B747DR_airspeed_tape_fo                         = deferred_dataref("laminar/B747/airspeed/tape_fo", "array[4]")

B747DR_airspeed_window_min                      = deferred_dataref("laminar/B747/airspeed_window/min", "number")

B747DR_init_inst_CD                             = deferred_dataref("laminar/B747/inst/init_CD", "number")

B747DR_loc_ptr_vis_capt                         = deferred_dataref("laminar/B747/localizer_ptr/visibility_flag_capt", "number")
B747DR_loc_scale_vis_capt                       = deferred_dataref("laminar/B747/localizer_scale/visibility_flag_capt", "number")
B747DR_glideslope_ptr_vis_capt                  = deferred_dataref("laminar/B747/glideslope_ptr/visibility_flag_capt", "number")
B747DR_loc_ptr_vis_fo                           = deferred_dataref("laminar/B747/localizer_ptr/visibility_flag_fo", "number")
B747DR_loc_scale_vis_fo                         = deferred_dataref("laminar/B747/localizer_scale/visibility_flag_fo", "number")
B747DR_glideslope_ptr_vis_fo                    = deferred_dataref("laminar/B747/glideslope_ptr/visibility_flag_fo", "number")

B747DR_airspeed_pilot                      = deferred_dataref("laminar/B747/gauges/indicators/airspeed_kts_pilot", "number")
B747DR_airspeed_copilot                      = deferred_dataref("laminar/B747/gauges/indicators/airspeed_kts_copilot", "number")
-- INSTRUMENT SOURCE SELECTORS (CAPTAIN)


B747CMD_flt_inst_fd_src_capt_dial_up        = deferred_command("laminar/B747/flt_inst/flt_dir_src/capt/sel_dial_up", "Flight Inst Flight Director Source Captain Up", B747_flt_inst_fd_src_capt_dial_up_CMDhandler)
B747CMD_flt_inst_fd_src_capt_dial_dn        = deferred_command("laminar/B747/flt_inst/flt_dir_src/capt/sel_dial_dn", "Flight Inst Flight Director Source Captain Down", B747_flt_inst_fd_src_capt_dial_dn_CMDhandler)

B747CMD_flt_inst_nav_src_capt_dial_up       = deferred_command("laminar/B747/flt_inst/nav_src/capt/sel_dial_up", "Flight Inst NAV Source Captain Up", B747_inst_src_capt_nav_up_CMDhandler)
B747CMD_flt_inst_nav_src_capt_dial_dn       = deferred_command("laminar/B747/flt_inst/nav_src/capt/sel_dial_dn", "Flight Inst NAV Source Captain Down", B747_inst_src_capt_nav_dn_CMDhandler)

B747CMD_flt_inst_eiu_src_capt_dial_up       = deferred_command("laminar/B747/flt_inst/eiu_src/capt/sel_dial_up", "Flight Inst EIU Source Captain Up", B747_inst_src_capt_eiu_up_CMDhandler)
B747CMD_flt_inst_eiu_src_capt_dial_dn       = deferred_command("laminar/B747/flt_inst/eiu_src/capt/sel_dial_dn", "Flight Inst EIU Source Captain Down", B747_inst_src_capt_eiu_dn_CMDhandler)

B747CMD_flt_inst_irs_src_capt_dial_up       = deferred_command("laminar/B747/flt_inst/irs_src/capt/sel_dial_up", "Flight Inst IRS Source Captain Up", B747_inst_src_capt_irs_up_CMDhandler)
B747CMD_flt_inst_irs_src_capt_dial_dn       = deferred_command("laminar/B747/flt_inst/irs_src/capt/sel_dial_dn", "Flight Inst IRS Source Captain Down", B747_inst_src_capt_irs_dn_CMDhandler)

B747CMD_flt_inst_air_data_src_capt_dial_up  = deferred_command("laminar/B747/flt_inst/air_data_src/capt/sel_dial_up", "Flight Inst Air Data Source Captain Up", B747_inst_src_capt_air_data_up_CMDhandler)
B747CMD_flt_inst_air_data_src_capt_dial_dn  = deferred_command("laminar/B747/flt_inst/air_data_src/capt/sel_dial_dn", "Flight Inst Air Data Source Captain Down", B747_inst_src_capt_air_data_dn_CMDhandler)




-- INSTRUMENT SOURCE SELECTORS (FIRST OFFICER)
B747CMD_flt_inst_fd_src_fo_dial_up          = deferred_command("laminar/B747/flt_inst/flt_dir_src/fo/sel_dial_up", "Flight Inst Flight Director Source First Officer Up", B747_flt_inst_fd_src_fo_dial_up_CMDhandler)
B747CMD_flt_inst_fd_src_fo_dial_dn          = deferred_command("laminar/B747/flt_inst/flt_dir_src/fo/sel_dial_dn", "Flight Inst Flight Director Source First Officer Down", B747_flt_inst_fd_src_fo_dial_dn_CMDhandler)

B747CMD_flt_inst_nav_src_fo_dial_up         = deferred_command("laminar/B747/flt_inst/nav_src/fo/sel_dial_up", "Flight Inst NAV Source First Officer Up", B747_inst_src_fo_nav_up_CMDhandler)
B747CMD_flt_inst_nav_src_fo_dial_dn         = deferred_command("laminar/B747/flt_inst/nav_src/fo/sel_dial_dn", "Flight Inst NAV Source First Officer Down", B747_inst_src_fo_nav_dn_CMDhandler)

B747CMD_flt_inst_eiu_src_fo_dial_up         = deferred_command("laminar/B747/flt_inst/eiu_src/fo/sel_dial_up", "Flight Inst EIU Source First Officer Up", B747_inst_src_fo_eiu_up_CMDhandler)
B747CMD_flt_inst_eiu_src_fo_dial_dn         = deferred_command("laminar/B747/flt_inst/eiu_src/fo/sel_dial_dn", "Flight Inst EIU Source First Officer Down", B747_inst_src_fo_eiu_dn_CMDhandler)

B747CMD_flt_inst_irs_src_fo_dial_up         = deferred_command("laminar/B747/flt_inst/irs_src/fo/sel_dial_up", "Flight Inst IRS Source First Officer Up", B747_inst_src_fo_irs_up_CMDhandler)
B747CMD_flt_inst_irs_src_fo_dial_dn         = deferred_command("laminar/B747/flt_inst/irs_src/fo/sel_dial_dn", "Flight Inst IRS Source First Officer Down", B747_inst_src_fo_irs_dn_CMDhandler)

B747CMD_flt_inst_air_data_src_fo_dial_up    = deferred_command("laminar/B747/flt_inst/air_data_src/fo/sel_dial_up", "Flight Inst Air Data Source First Officer Up", B747_inst_src_fo_air_data_up_CMDhandler)
B747CMD_flt_inst_air_data_src_fo_dial_dn    = deferred_command("laminar/B747/flt_inst/air_data_src/fo/sel_dial_dn", "Flight Inst Air Data Source First Officer Down", B747_inst_src_fo_air_data_dn_CMDhandler)





-- INSTRUMENT SOURCE SELECTORS (CENTER PANEL)
B747CMD_flt_inst_eiu_src_ctr_pnl_dial_up    = deferred_command("laminar/B747/flt_inst/eiu_src/ctr_pnl/sel_dial_up", "Flight Inst Center Panel EIU Up", B747_flt_inst_eiu_src_ctr_pnl_dial_up_CMDhandler)
B747CMD_flt_inst_eiu_src_ctr_pnl_dial_dn    = deferred_command("laminar/B747/flt_inst/eiu_src/ctr_pnl/sel_dial_dn", "Flight Inst Center Panel EIU Down", B747_flt_inst_eiu_src_ctr_pnl_dial_dn_CMDhandler)

B747CMD_flt_inst_fmc_master_src_ctr_pnl_sel = deferred_command("laminar/B747/flt_inst/fmc_master_src/ctr_pnl/sel_dial", "Flight Instr Center Panel FMC Master Selector", B747_flt_inst_fmc_master_src_ctr_pnl_sel_CMDhandler)






-- DISPLAY SELECTORS (CAPTAIN)
B747CMD_flt_inst_inbd_disp_capt_sel_dial_up = deferred_command("laminar/B747/flt_inst/capt_inbd_display/sel_dial_up", "Flight Inst Captain Inboard Display Selector Up", B747_flt_inst_inbd_disp_capt_sel_dial_up_CMDhandler)
B747CMD_flt_inst_inbd_disp_capt_sel_dial_dn = deferred_command("laminar/B747/flt_inst/capt_inbd_display/sel_dial_dn", "Flight Inst Captain Inboard Display Selector Down", B747_flt_inst_inbd_disp_capt_sel_dial_dn_CMDhandler)

B747CMD_flt_inst_lwr_disp_capt_sel_dial_up  = deferred_command("laminar/B747/flt_inst/capt_lwr_display/sel_dial_up", "Flight Inst Captain Lower Display Selector Up", B747_flt_inst_lwr_disp_capt_sel_dial_up_CMDhandler)
B747CMD_flt_inst_lwr_disp_capt_sel_dial_dn  = deferred_command("laminar/B747/flt_inst/capt_lwr_display/sel_dial_dn", "Flight Inst Captain Lower Display Selector Down", B747_flt_inst_lwr_disp_capt_sel_dial_dn_CMDhandler)



-- DISPLAY SELECTORS (FIRST OFFICER)
B747CMD_flt_inst_inbd_disp_fo_sel_dial_up   = deferred_command("laminar/B747/flt_inst/fo_inbd_display/sel_dial_up", "Flight Inst First Officer Inboard Display Selector Up", B747_flt_inst_inbd_disp_fo_sel_dial_up_CMDhandler)
B747CMD_flt_inst_inbd_disp_fo_sel_dial_dn   = deferred_command("laminar/B747/flt_inst/fo_inbd_display/sel_dial_dn", "Flight Inst First Officer Inboard Display Selector Down", B747_flt_inst_inbd_disp_fo_sel_dial_dn_CMDhandler)

B747CMD_flt_inst_lwr_disp_fo_sel_dial_up    = deferred_command("laminar/B747/flt_inst/fo_lwr_display/sel_dial_up", "Flight Inst First Officer Lower Display Selector Up", B747_flt_inst_lwr_disp_fo_sel_dial_up_CMDhandler)
B747CMD_flt_inst_lwr_disp_fo_sel_dial_dn    = deferred_command("laminar/B747/flt_inst/fo_lwr_display/sel_dial_dn", "Flight Inst First Officer Lower Display Selector Down", B747_flt_inst_lwr_disp_fo_sel_dial_dn_CMDhandler)




-- EFIS CONTROLS (CAPTAIN)
B747CMD_efis_min_ref_alt_capt_sel_dial_up   = deferred_command("laminar/B747/efis/min_ref_alt/capt/sel_dial_up", "EFIS Altitude Minimums Ref Selector Up", B747_efis_min_ref_alt_capt_sel_dial_up_CMDhandler)
B747CMD_efis_min_ref_alt_capt_sel_dial_dn   = deferred_command("laminar/B747/efis/min_ref_alt/capt/sel_dial_dn", "EFIS Altitude Minimums Ref Selector Down", B747_efis_min_ref_alt_capt_sel_dial_dn_CMDhandler)

B747CMD_efis_ref_alt_capt_set_dial_up       = deferred_command("laminar/B747/efis/ref_alt/capt/set_dial_up", "EFIS Altitude Ref Set Dial Up", B747_efis_ref_alt_capt_set_dial_up_CMDhandler)
B747CMD_efis_ref_alt_capt_set_dial_dn       = deferred_command("laminar/B747/efis/ref_alt/capt/set_dial_dn", "EFIS Altitude Ref Set Dial Down", B747_efis_ref_alt_capt_set_dial_dn_CMDhandler)

B747DR_efis_min_alt_ctrl_fo_rheo            = deferred_dataref("laminar/B747/efis/min_alt_ctrl/fo/rheostat", "number", B747_efis_min_alt_ctrl_fo_rheo)

B747CMD_efis_dh_capt_reset_switch           = deferred_command("laminar/B747/efis/dh/capt/reset_switch", "EFIS Decision Height Reset Switch", B747_efis_dh_capt_reset_switch_CMDhandler)

B747CMD_efis_baro_ref_capt_sel_dial_up      = deferred_command("laminar/B747/efis/baro_ref/capt/sel_dial_up", "EFIS BARO Ref Selector Up", B747_efis_baro_ref_capt_sel_dial_up_CMDhandler)
B747CMD_efis_baro_ref_capt_sel_dial_dn      = deferred_command("laminar/B747/efis/baro_ref/capt/sel_dial_dn", "EFIS BARO Ref Selector Down", B747_efis_baro_ref_capt_sel_dial_dn_CMDhandler)
B747CMD_efis_baro_set_capt_sel_dial_up      = deferred_command("laminar/B747/efis/baro_set/capt/sel_dial_up", "EFIS BARO Set Selector Up", B747_efis_baro_set_capt_sel_dial_up_CMDhandler)
B747CMD_efis_baro_set_capt_sel_dial_dn      = deferred_command("laminar/B747/efis/baro_set/capt/sel_dial_dn", "EFIS BARO Set Selector Down", B747_efis_baro_set_capt_sel_dial_dn_CMDhandler)
B747CMD_efis_baro_std_capt_switch           = deferred_command("laminar/B747/efis/baro_std/capt/switch", "EFIS BARO STD Switch", B747_efis_baro_std_capt_switch_CMDhandler)
-- 5-2 step 5c: the CDU's STD and DH RESET (EFIS CONTROL page, FCOM p.1062)
B747CMD_cdu_baro_std_capt                   = deferred_command("laminar/B747/efis/baro_std/capt/cdu", "CDU EFIS CONTROL BARO STD", B747_cdu_baro_std_capt_CMDhandler)
B747CMD_cdu_dh_reset_capt                   = deferred_command("laminar/B747/efis/dh/capt/cdu_reset", "CDU EFIS CONTROL DH RESET", B747_cdu_dh_reset_capt_CMDhandler)

B747CMD_efis_fpv_capt_switch                = deferred_command("laminar/B747/efis/fpv/capt/switch", "EFIS FPV Switch", B747_efis_fpv_capt_switch_CMDhandler)
B747CMD_efis_meters_capt_switch             = deferred_command("laminar/B747/efis/meters/capt/switch", "EFIS Meters Switch", B747_efis_meters_capt_switch_CMDhandler)




-- EFIS CONTROLS (FIRST OFFICER)
B747CMD_efis_min_ref_alt_fo_sel_dial_up     = deferred_command("laminar/B747/efis/min_ref_alt/fo/sel_dial_up", "EFIS Altitude Minimums Ref Selector Up", B747_efis_min_ref_alt_fo_sel_dial_up_CMDhandler)
B747CMD_efis_min_ref_alt_fo_sel_dial_dn     = deferred_command("laminar/B747/efis/min_ref_alt/fo/sel_dial_dn", "EFIS Altitude Minimums Ref Selector Down", B747_efis_min_ref_alt_fo_sel_dial_dn_CMDhandler)

B747CMD_efis_ref_alt_fo_set_dial_up         = deferred_command("laminar/B747/efis/ref_alt/fo/set_dial_up", "EFIS Altitude Ref Set Dial Up", B747_efis_ref_alt_fo_set_dial_up_CMDhandler)
B747CMD_efis_ref_alt_fo_set_dial_dn         = deferred_command("laminar/B747/efis/ref_alt/fo/set_dial_dn", "EFIS Altitude Ref Set Dial Down", B747_efis_ref_alt_fo_set_dial_dn_CMDhandler)

B747CMD_efis_dh_fo_reset_switch             = deferred_command("laminar/B747/efis/dh/fo/reset_switch", "EFIS Decision Height Reset Switch", B747_efis_dh_fo_reset_switch_CMDhandler)

B747CMD_efis_baro_ref_fo_sel_dial_up        = deferred_command("laminar/B747/efis/baro_ref/fo/sel_dial_up", "EFIS BARO Ref Selector Up", B747_efis_baro_ref_fo_sel_dial_up_CMDhandler)
B747CMD_efis_baro_ref_fo_sel_dial_dn        = deferred_command("laminar/B747/efis/baro_ref/fo/sel_dial_dn", "EFIS BARO Ref Selector Down", B747_efis_baro_ref_fo_sel_dial_dn_CMDhandler)
B747CMD_efis_baro_set_fo_sel_dial_up        = deferred_command("laminar/B747/efis/baro_set/fo/sel_dial_up", "EFIS BARO Set Selector Up", B747_efis_baro_set_fo_sel_dial_up_CMDhandler)
B747CMD_efis_baro_set_fo_sel_dial_dn        = deferred_command("laminar/B747/efis/baro_set/fo/sel_dial_dn", "EFIS BARO Set Selector Down", B747_efis_baro_set_fo_sel_dial_dn_CMDhandler)
B747CMD_efis_baro_std_fo_switch             = deferred_command("laminar/B747/efis/baro_std/fo/switch", "EFIS BARO STD Switch", B747_efis_baro_std_fo_switch_CMDhandler)
B747CMD_cdu_baro_std_fo                     = deferred_command("laminar/B747/efis/baro_std/fo/cdu", "CDU EFIS CONTROL BARO STD", B747_cdu_baro_std_fo_CMDhandler)
B747CMD_cdu_dh_reset_fo                     = deferred_command("laminar/B747/efis/dh/fo/cdu_reset", "CDU EFIS CONTROL DH RESET", B747_cdu_dh_reset_fo_CMDhandler)

B747CMD_efis_fpv_fo_switch                  = deferred_command("laminar/B747/efis/fpv/fo/switch", "EFIS FPV Switch", B747_efis_fpv_fo_switch_CMDhandler)
B747CMD_efis_meters_fo_switch               = deferred_command("laminar/B747/efis/meters/fo/switch", "EFIS Meters Switch", B747_efis_meters_fo_switch_CMDhandler)




-- ND CONTROLS (CAPTAIN)
B747CMD_nd_mode_capt_sel_dial_up            = deferred_command("laminar/B747/nd/mode/capt/sel_dial_up", "ND Mode Selector Up", B747_nd_mode_capt_sel_dial_up_CMDhandler)
B747CMD_nd_mode_capt_sel_dial_dn            = deferred_command("laminar/B747/nd/mode/capt/sel_dial_dn", "ND Mode Selector Down", B747_nd_mode_capt_sel_dial_dn_CMDhandler)

B747CMD_nd_range_capt_sel_dial_up           = deferred_command("laminar/B747/nd/range/capt/sel_dial_up", "ND Range Selector Up", B747_nd_range_capt_sel_dial_up_CMDhandler)
B747CMD_nd_range_capt_sel_dial_dn           = deferred_command("laminar/B747/nd/range/capt/sel_dial_dn", "ND Range Selector Down", B747_nd_range_capt_sel_dial_dn_CMDhandler)

B747CMD_nd_center_capt_switch               = deferred_command("laminar/B747/nd/center/capt/switch", "ND Center Switch", B747_nd_center_capt_switch_CMDhandler)
B747CMD_nd_traffic_capt_switch              = deferred_command("laminar/B747/nd/traffic/capt/switch", "ND Traffic Switch", B747_nd_traffic_capt_switch_CMDhandler)

B747CMD_nd_wxr_capt_switch                  = deferred_command("laminar/B747/nd/wxr/capt/switch", "ND WXR Switch", B747_nd_wxr_capt_switch_CMDhandler)
B747CMD_nd_sta_capt_switch                  = deferred_command("laminar/B747/nd/sta/capt/switch", "ND STA Switch", B747_nd_sta_capt_switch_CMDhandler)
B747CMD_nd_wpt_capt_switch                  = deferred_command("laminar/B747/nd/wpt/capt/switch", "ND WPT Switch", B747_nd_wpt_capt_switch_CMDhandler)
B747CMD_nd_arpt_capt_switch                 = deferred_command("laminar/B747/nd/arpt/capt/switch", "ND ARPT Switch", B747_nd_arpt_capt_switch_CMDhandler)
B747CMD_nd_data_capt_switch                 = deferred_command("laminar/B747/nd/data/capt/switch", "ND DATA Switch", B747_nd_data_capt_switch_CMDhandler)
B747CMD_nd_pos_capt_switch                  = deferred_command("laminar/B747/nd/pos/capt/switch", "ND POS Switch", B747_nd_pos_capt_switch_CMDhandler)
B747CMD_nd_terr_capt_switch                 = deferred_command("laminar/B747/nd/terr/capt/switch", "ND TERR Switch", B747_nd_terr_capt_switch_CMDhandler)



-- ND CONTROLS (FIRST OFFICER)
B747CMD_nd_mode_fo_sel_dial_up              = deferred_command("laminar/B747/nd/mode/fo/sel_dial_up", "ND Mode Selector Up", B747_nd_mode_fo_sel_dial_up_CMDhandler)
B747CMD_nd_mode_fo_sel_dial_dn              = deferred_command("laminar/B747/nd/mode/fo/sel_dial_dn", "ND Mode Selector Down", B747_nd_mode_fo_sel_dial_dn_CMDhandler)

B747CMD_nd_range_fo_sel_dial_up             = deferred_command("laminar/B747/nd/range/fo/sel_dial_up", "ND Range Selector Up", B747_nd_range_fo_sel_dial_up_CMDhandler)
B747CMD_nd_range_fo_sel_dial_dn             = deferred_command("laminar/B747/nd/range/fo/sel_dial_dn", "ND Range Selector Down", B747_nd_range_fo_sel_dial_dn_CMDhandler)

B747CMD_nd_center_fo_switch                 = deferred_command("laminar/B747/nd/center/fo/switch", "ND Center Switch", B747_nd_center_fo_switch_CMDhandler)
B747CMD_nd_traffic_fo_switch                = deferred_command("laminar/B747/nd/traffic/fo/switch", "ND Traffic Switch", B747_nd_traffic_fo_switch_CMDhandler)

B747CMD_nd_wxr_fo_switch                    = deferred_command("laminar/B747/nd/wxr/fo/switch", "ND WXR Switch", B747_nd_wxr_fo_switch_CMDhandler)
B747CMD_nd_sta_fo_switch                    = deferred_command("laminar/B747/nd/sta/fo/switch", "ND STA Switch", B747_nd_sta_fo_switch_CMDhandler)
B747CMD_nd_wpt_fo_switch                    = deferred_command("laminar/B747/nd/wpt/fo/switch", "ND WPT Switch", B747_nd_wpt_fo_switch_CMDhandler)
B747CMD_nd_arpt_fo_switch                   = deferred_command("laminar/B747/nd/arpt/fo/switch", "ND ARPT Switch", B747_nd_arpt_fo_switch_CMDhandler)
B747CMD_nd_data_fo_switch                   = deferred_command("laminar/B747/nd/data/fo/switch", "ND DATA Switch", B747_nd_data_fo_switch_CMDhandler)
B747CMD_nd_pos_fo_switch                    = deferred_command("laminar/B747/nd/pos/fo/switch", "ND POS Switch", B747_nd_pos_fo_switch_CMDhandler)
B747CMD_nd_terr_fo_switch                   = deferred_command("laminar/B747/nd/terr/fo/switch", "ND TERR Switch", B747_nd_terr_fo_switch_CMDhandler)




-- DISPLAY SELECT PANEL
B747CMD_dsp_eng_switch                      = deferred_command("laminar/B747/dsp/eng_switch", "Display Select Panel ENG Switch", B747_dsp_eng_switch_CMDhandler)
B747CMD_dsp_stat_switch                     = deferred_command("laminar/B747/dsp/stat_switch", "Display Select Panel STAT Switch", B747_dsp_stat_switch_CMDhandler)
B747CMD_dsp_elec_switch                     = deferred_command("laminar/B747/dsp/elec_switch", "Display Select Panel ELEC Switch", B747_dsp_elec_switch_CMDhandler)
B747CMD_dsp_fuel_switch                     = deferred_command("laminar/B747/dsp/fuel_switch", "Display Select Panel FUEL Switch", B747_dsp_fuel_switch_CMDhandler)
B747CMD_dsp_ecs_switch                      = deferred_command("laminar/B747/dsp/ecs_switch", "Display Select Panel ECS Switch", B747_dsp_ecs_switch_CMDhandler)
B747CMD_dsp_hyd_switch                      = deferred_command("laminar/B747/dsp/hyd_switch", "Display Select Panel HYD Switch", B747_dsp_hyd_switch_CMDhandler)
B747CMD_dsp_drs_switch                      = deferred_command("laminar/B747/dsp/drs_switch", "Display Select Panel DRS Switch", B747_dsp_drs_switch_CMDhandler)
B747CMD_dsp_gear_switch                     = deferred_command("laminar/B747/dsp/gear_switch", "Display Select Panel GEAR Switch", B747_dsp_gear_switch_CMDhandler)

B747CMD_dsp_canc_switch                     = deferred_command("laminar/B747/dsp/canc_switch", "Display Select Panel CANC Switch", B747_dsp_canc_switch_CMDhandler)
B747CMD_dsp_rcl_switch                      = deferred_command("laminar/B747/dsp/rcl_switch", "Display Select Panel Recall Switch", B747_dsp_rcl_switch_CMDhandler)
B747CMD_ai_fltinst_quick_start			= deferred_command("laminar/B747/ai/fltinst_quick_start", "number", B747_ai_fltinst_quick_start_CMDhandler)


B747DR_fltInst_capt_clock_CHR_switch_pos	= deferred_dataref("laminar/B747/fltInst/capt/clock_chr_sw_pos", "number")
B747DR_fltInst_capt_clock_DATE_switch_pos	= deferred_dataref("laminar/B747/fltInst/capt/clock_date_sw_pos", "number")
B747DR_fltInst_capt_clock_ET_sel_pos		= deferred_dataref("laminar/B747/fltInst/capt/clock_et_sel_pos", "number")				-- 0=HLD, 1=RUN, 2=RESET 
B747DR_fltInst_capt_clock_SET_sel_pos		= deferred_dataref("laminar/B747/fltInst/capt/clock_set_sel_pos", "number")		
B747DR_fltInst_capt_clock_UTC_display		= deferred_dataref("laminar/B747/fltInst/capt/clock_utc_display", "number")				-- 0=TIME, 1=DATE
B747DR_fltInst_capt_clock_DATE_display_mode	= deferred_dataref("laminar/B747/fltInst/capt/clock_date_display_mode", "number")			-- 0=DAY/MONTH, 1=YEAR	
B747DR_fltInst_capt_clock_ET_CHR_display	= deferred_dataref("laminar/B747/fltInst/capt/clock_et_chr_display", "number")			-- 0=ET, 1=CHR	
B747DR_fltInst_capt_clock_ET_minutes		= deferred_dataref("laminar/B747/fltInst/capt/clock_et_minutes", "number")
B747DR_fltInst_capt_clock_ET_hours			= deferred_dataref("laminar/B747/fltInst/capt/clock_et_hours", "number")
B747DR_fltInst_capt_clock_CHR_seconds		= deferred_dataref("laminar/B747/fltInst/capt/clock_chr_seconds", "number")
B747DR_fltInst_capt_clock_CHR_minutes		= deferred_dataref("laminar/B747/fltInst/capt/clock_chr_minutes", "number")
B747DR_fltInst_capt_clock_year				= deferred_dataref("laminar/B747/fltInst/capt/clock_year", "number")


B747CMD_fltInst_capt_clock_chrono_switch	= deferred_command("laminar/B747/fltInst/capt/clock_chrono_switch", "Captain Clock Chronograph Switch", B747_capt_clock_chrono_switch_CMDhandler)
B747CMD_fltInst_capt_clock_date_switch		= deferred_command("laminar/B747/fltInst/capt/clock_date_switch", "Captain Clock Date Switch", B747_capt_clock_date_switch_CMDhandler)
B747CMD_fltInst_capt_clock_ET_sel_up		= deferred_command("laminar/B747/fltInst/capt/clock_et_sel_up", "Captain Clock ET Selector Up", B747_capt_clock_ET_sel_up_CMDhandler)
B747CMD_fltInst_capt_clock_ET_sel_dn		= deferred_command("laminar/B747/fltInst/capt/clock_et_sel_down", "Captain Clock ET Selector Down", B747_capt_clock_ET_sel_dn_CMDhandler)
B747CMD_fltInst_capt_clock_SET_sel_up		= deferred_command("laminar/B747/fltInst/capt/clock_set_sel_up", "Captain Clock SET Selector Up", B747_capt_clock_SET_sel_up_CMDhandler)
B747CMD_fltInst_capt_clock_SET_sel_dn		= deferred_command("laminar/B747/fltInst/capt/clock_set_sel_down", "Captain Clock SET Selector Down", B747_capt_clock_SET_sel_dn_CMDhandler)


B747DR_fltInst_fo_clock_CHR_switch_pos		= deferred_dataref("laminar/B747/fltInst/fo/clock_chr_sw_pos", "number")
B747DR_fltInst_fo_clock_DATE_switch_pos		= deferred_dataref("laminar/B747/fltInst/fo/clock_date_sw_pos", "number")
B747DR_fltInst_fo_clock_ET_sel_pos			= deferred_dataref("laminar/B747/fltInst/fo/clock_et_sel_pos", "number")				-- 0=HLD, 1=RUN, 2=RESET 
B747DR_fltInst_fo_clock_SET_sel_pos			= deferred_dataref("laminar/B747/fltInst/fo/clock_set_sel_pos", "number")		
B747DR_fltInst_fo_clock_UTC_display			= deferred_dataref("laminar/B747/fltInst/fo/clock_utc_display", "number")				-- 0=TIME, 1=DATE
B747DR_fltInst_fo_clock_DATE_display_mode	= deferred_dataref("laminar/B747/fltInst/fo/clock_date_display_mode", "number")		-- 0=DAY/MONTH, 1=YEAR	
B747DR_fltInst_fo_clock_ET_CHR_display		= deferred_dataref("laminar/B747/fltInst/fo/clock_et_chr_display", "number")			-- 0=ET, 1=CHR	
B747DR_fltInst_fo_clock_ET_minutes			= deferred_dataref("laminar/B747/fltInst/fo/clock_et_minutes", "number")
B747DR_fltInst_fo_clock_ET_hours			= deferred_dataref("laminar/B747/fltInst/fo/clock_et_hours", "number")
B747DR_fltInst_fo_clock_CHR_seconds			= deferred_dataref("laminar/B747/fltInst/fo/clock_chr_seconds", "number")
B747DR_fltInst_fo_clock_CHR_minutes			= deferred_dataref("laminar/B747/fltInst/fo/clock_chr_minutes", "number")
B747DR_fltInst_fo_clock_year				= deferred_dataref("laminar/B747/fltInst/fo/clock_year", "number")


B747CMD_fltInst_fo_clock_chrono_switch	= deferred_command("laminar/B747/fltInst/fo/clock_chrono_switch", "First Officer Clock Chronograph Switch", B747_fo_clock_chrono_switch_CMDhandler)
B747CMD_fltInst_fo_clock_date_switch	= deferred_command("laminar/B747/fltInst/fo/clock_date_switch", "First Officer Clock Date Switch", B747_fo_clock_date_switch_CMDhandler)
B747CMD_fltInst_fo_clock_ET_sel_up		= deferred_command("laminar/B747/fltInst/fo/clock_et_sel_up", "First Officer Clock ET Selector Up", B747_fo_clock_ET_sel_up_CMDhandler)
B747CMD_fltInst_fo_clock_ET_sel_dn		= deferred_command("laminar/B747/fltInst/fo/clock_et_sel_down", "First Officer Clock ET Selector Down", B747_fo_clock_ET_sel_dn_CMDhandler)
B747CMD_fltInst_fo_clock_SET_sel_up		= deferred_command("laminar/B747/fltInst/fo/clock_set_sel_up", "First Officer Clock SET Selector Up", B747_fo_clock_SET_sel_up_CMDhandler)
B747CMD_fltInst_fo_clock_SET_sel_dn		= deferred_command("laminar/B747/fltInst/fo/clock_set_sel_down", "First Officer Clock SET Selector Down", B747_fo_clock_SET_sel_dn_CMDhandler)

--crazytimtimtim
B747DR_v1_alert                                 = deferred_dataref("laminar/B747/fmod/callouts/v1", "number")
B747DR_vr_alert                                 = deferred_dataref("laminar/B747/fmod/callouts/vr", "number")
B747DR_appDH_alert                              = deferred_dataref("laminar/B747/fmod/callouts/appDH", "number")
B747DR_DH_alert                                 = deferred_dataref("laminar/B747/fmod/callouts/DH", "number")
B747DR_10000_callout                            = deferred_dataref("laminar/B747/fmod/callouts/10000", "number")
B747DR_fltInst_capt_clock_ET_seconds            = deferred_dataref("laminar/B747/fltInst/capt/clock_et_seconds", "number")
B747DR_fltInst_fo_clock_ET_seconds              = deferred_dataref("laminar/B747/fltInst/fo/clock_et_seconds", "number")
-- the clocks (5-2 step 6a, B747.60.xt.fltInst03.lua, B747.60.clock_model.lua):
-- the LCDs powered (the APU battery bus too), the clock's own UTC and date,
-- the ET digits shown (not blank, not the chronograph); the glareshield CHR
-- switches' animation (the 3D's spelling)
B747DR_fltInst_capt_clock_on = deferred_dataref("laminar/B747/fltInst/capt/clock_on", "number")
B747DR_fltInst_capt_clock_utc_hours = deferred_dataref("laminar/B747/fltInst/capt/clock_utc_hours", "number")
B747DR_fltInst_capt_clock_utc_minutes = deferred_dataref("laminar/B747/fltInst/capt/clock_utc_minutes", "number")
B747DR_fltInst_capt_clock_day = deferred_dataref("laminar/B747/fltInst/capt/clock_day", "number")
B747DR_fltInst_capt_clock_month = deferred_dataref("laminar/B747/fltInst/capt/clock_month", "number")
B747DR_fltInst_capt_clock_et_show = deferred_dataref("laminar/B747/fltInst/capt/clock_et_show", "number")
B747DR_fltInst_fo_clock_on = deferred_dataref("laminar/B747/fltInst/fo/clock_on", "number")
B747DR_fltInst_fo_clock_utc_hours = deferred_dataref("laminar/B747/fltInst/fo/clock_utc_hours", "number")
B747DR_fltInst_fo_clock_utc_minutes = deferred_dataref("laminar/B747/fltInst/fo/clock_utc_minutes", "number")
B747DR_fltInst_fo_clock_day = deferred_dataref("laminar/B747/fltInst/fo/clock_day", "number")
B747DR_fltInst_fo_clock_month = deferred_dataref("laminar/B747/fltInst/fo/clock_month", "number")
B747DR_fltInst_fo_clock_et_show = deferred_dataref("laminar/B747/fltInst/fo/clock_et_show", "number")
-- (6-1/6-2 step 11c3) each clock's UTC less X-Plane's (s) and 1 while it runs, for the FMC
B747DR_fltInst_capt_clock_utc_offset = deferred_dataref("laminar/B747/fltInst/capt/clock_utc_offset", "number")
B747DR_fltInst_capt_clock_valid = deferred_dataref("laminar/B747/fltInst/capt/clock_valid", "number")
B747DR_fltInst_fo_clock_utc_offset = deferred_dataref("laminar/B747/fltInst/fo/clock_utc_offset", "number")
B747DR_fltInst_fo_clock_valid = deferred_dataref("laminar/B747/fltInst/fo/clock_valid", "number")
B747DR_glrshld_captain_chrono_switch_pos = deferred_dataref("laminar/B747/glareshiled/captain/chrono_switch_pos", "number")
B747DR_glrshld_fo_chrono_switch_pos = deferred_dataref("laminar/B747/glareshiled/fo/chrono_switch_pos", "number")
-- the EICAS formats (5-2 step 6b, B747.60.xt.displays.lua,
-- B747.60.eicas_format_model.lua): the secondary engine indications on
-- secondary EICAS and their rows (N2, FF, oil, VIB), the compact format on
-- primary EICAS (0 off, 1 every row, 2 the partial rows) and its rows, the
-- secondary engine exceedance cue and its text
B747DR_eicas_sec_eng = deferred_dataref("laminar/B747/eicas/sec_eng", "number")
B747DR_eicas_sec_rows = deferred_dataref("laminar/B747/eicas/sec_rows", "array[4]")
B747DR_eicas_compact = deferred_dataref("laminar/B747/eicas/compact", "number")
B747DR_eicas_cmp_rows = deferred_dataref("laminar/B747/eicas/cmp_rows", "array[4]")
B747DR_eicas_exceed_cue = deferred_dataref("laminar/B747/eicas/exceed_cue", "number")
B747DR_eicas_exceed_cue_text = deferred_dataref("laminar/B747/eicas/exceed_cue_text", "string")
-- the heading reference (5-2 step 5d, B747.60.xt.displays.lua): 1 true north;
-- the PFDs' and NDs' labels (B747.60.hdg_ref_model.lua); each side's heading
-- and track in the reference
B747DR_hdg_ref_true = deferred_dataref("laminar/B747/efis/hdg_ref/true", "number")
B747DR_hdg_ref_nd_label = deferred_dataref("laminar/B747/efis/hdg_ref/nd_label", "number")
B747DR_hdg_ref_pfd_label = deferred_dataref("laminar/B747/efis/hdg_ref/pfd_label", "number")
B747DR_hdg_ref_nd_plan_label = deferred_dataref("laminar/B747/efis/hdg_ref/nd_plan_label", "number")
B747DR_pfd_hdg_deg_capt = deferred_dataref("laminar/B747/pfd/capt/hdg_deg", "number")
B747DR_pfd_trk_deg_capt = deferred_dataref("laminar/B747/pfd/capt/trk_deg", "number")
B747DR_pfd_hdg_deg_fo = deferred_dataref("laminar/B747/pfd/fo/hdg_deg", "number")
B747DR_pfd_trk_deg_fo = deferred_dataref("laminar/B747/pfd/fo/trk_deg", "number")
-- each ND's position trend vector (5-2 step 5e, B747.60.nd_model.lua): 9 pieces
B747DR_nd_capt_tv_show = deferred_dataref("laminar/B747/nd/capt/tv_show", "array[9]")
B747DR_nd_capt_tv_x = deferred_dataref("laminar/B747/nd/capt/tv_x", "array[9]")
B747DR_nd_capt_tv_y = deferred_dataref("laminar/B747/nd/capt/tv_y", "array[9]")
B747DR_nd_capt_tv_rot = deferred_dataref("laminar/B747/nd/capt/tv_rot", "array[9]")
B747DR_nd_capt_tv_frame = deferred_dataref("laminar/B747/nd/capt/tv_frame", "array[9]")
B747DR_nd_fo_tv_show = deferred_dataref("laminar/B747/nd/fo/tv_show", "array[9]")
B747DR_nd_fo_tv_x = deferred_dataref("laminar/B747/nd/fo/tv_x", "array[9]")
B747DR_nd_fo_tv_y = deferred_dataref("laminar/B747/nd/fo/tv_y", "array[9]")
B747DR_nd_fo_tv_rot = deferred_dataref("laminar/B747/nd/fo/tv_rot", "array[9]")
B747DR_nd_fo_tv_frame = deferred_dataref("laminar/B747/nd/fo/tv_frame", "array[9]")
