--[[
*****************************************************************************************
* Program Script Name	:	B747.55.air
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
*        COPYRIGHT � 2016 JIM GREGORY / LAMINAR RESEARCH - ALL RIGHTS RESERVED	    *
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



--*************************************************************************************--
--** 					            GLOBAL VARIABLES                				 **--
--*************************************************************************************--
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
B747bleedAir            = {}

B747bleedAir.engine1    = {}
B747bleedAir.engine2    = {}
B747bleedAir.engine3    = {}
B747bleedAir.engine4    = {}
B747bleedAir.apu        = {}
B747bleedAir.grnd_cart  = {}

B747bleedAir.engine1.psi    = deferred_dataref("laminar/B747/air/engine1/bleed_air_psi", "number")
B747bleedAir.engine2.psi    = deferred_dataref("laminar/B747/air/engine2/bleed_air_psi", "number")
B747bleedAir.engine3.psi    = deferred_dataref("laminar/B747/air/engine3/bleed_air_psi", "number")
B747bleedAir.engine4.psi    = deferred_dataref("laminar/B747/air/engine4/bleed_air_psi", "number")

B747bleedAir.engine1.bleed_air_valve        = {}
B747bleedAir.engine2.bleed_air_valve        = {}
B747bleedAir.engine3.bleed_air_valve        = {}
B747bleedAir.engine4.bleed_air_valve        = {}
B747bleedAir.engine1.bleed_air_start_valve  = {}
B747bleedAir.engine2.bleed_air_start_valve  = {}
B747bleedAir.engine3.bleed_air_start_valve  = {}
B747bleedAir.engine4.bleed_air_start_valve  = {}
B747bleedAir.apu.bleed_air_valve            = {}
B747bleedAir.isolation_valve_L              = {}
B747bleedAir.isolation_valve_R              = {}

B747bleedAir.engine1.bleed_air_valve.pos        = deferred_dataref("laminar/B747/air/engine1/bleed_valve_pos", "number")
B747bleedAir.engine2.bleed_air_valve.pos        = deferred_dataref("laminar/B747/air/engine2/bleed_valve_pos", "number")
B747bleedAir.engine3.bleed_air_valve.pos        = deferred_dataref("laminar/B747/air/engine3/bleed_valve_pos", "number")
B747bleedAir.engine4.bleed_air_valve.pos        = deferred_dataref("laminar/B747/air/engine4/bleed_valve_pos", "number")
B747bleedAir.engine1.bleed_air_start_valve.pos  = deferred_dataref("laminar/B747/air/engine1/bleed_start_valve_pos", "number")
B747bleedAir.engine2.bleed_air_start_valve.pos  = deferred_dataref("laminar/B747/air/engine2/bleed_start_valve_pos", "number")
B747bleedAir.engine3.bleed_air_start_valve.pos  = deferred_dataref("laminar/B747/air/engine3/bleed_start_valve_pos", "number")
B747bleedAir.engine4.bleed_air_start_valve.pos  = deferred_dataref("laminar/B747/air/engine4/bleed_start_valve_pos", "number")
B747bleedAir.apu.bleed_air_valve.pos            = deferred_dataref("laminar/B747/air/apu/bleed_valve_pos", "number")
B747bleedAir.isolation_valve_L.pos              = deferred_dataref("laminar/B747/air/isolation_valve_L_pos", "number")
B747bleedAir.isolation_valve_R.pos              = deferred_dataref("laminar/B747/air/isolation_valve_R_pos", "number")


B747DR_cabin_alt_auto_sel_pos       = deferred_dataref("laminar/B747/air/cabin_alt_auto/sel_dial_pos", "number")
B747DR_equip_cooling_sel_pos        = deferred_dataref("laminar/B747/air/equip_cooling/sel_dial_pos", "number")
B747DR_equip_cooling_state        = deferred_dataref("laminar/B747/air/equip_cooling/state", "number")
B747DR_pack_ctrl_sel_pos            = deferred_dataref("laminar/B747/air/pack_ctrl/sel_dial_pos", "array[3]")
B747DR_landing_alt_button_pos       = deferred_dataref("laminar/B747/air/landing_alt/button_pos", "number")

B747DR_outflow_valve_pos_L          = deferred_dataref("laminar/B747/air/outflow_valve_left/pos", "number")
B747DR_outflow_valve_pos_R          = deferred_dataref("laminar/B747/air/outflow_valve_right/pos", "number")

B747DR_landing_altitude             = deferred_dataref("laminar/B747/air/landing_altitude", "number")

B747_duct_pressure_C                = deferred_dataref("laminar/B747/air/duct_pressure_C", "number")
-- the bleed air model's P5 lights (B747.55.xt.bleed.lua, read by the
-- lighting module): SYS FAULT 1-4, ISLN VALVE L/R, APU VALVE (1 = on)
B747DR_bleed_light_sys_fault        = deferred_dataref("laminar/B747/air/light/sys_fault", "array[4]")
B747DR_bleed_light_isln_valve       = deferred_dataref("laminar/B747/air/light/isln_valve", "array[2]")
B747DR_bleed_light_apu_valve        = deferred_dataref("laminar/B747/air/light/apu_valve", "number")
-- the ECS synoptic's EXT AIR (1 = shown)
B747DR_bleed_ext_air                = deferred_dataref("laminar/B747/air/ext_air", "number")
-- (2026-12-19, PNEU-12) bleed air for the GE airplane's thrust reverser n
-- (1 = its engine's PRV open or opening on the reverse command: FCOM
-- p.613), read by B747.40.xt.reverser.lua
B747DR_bleed_rev_air                = deferred_dataref("laminar/B747/air/engine_rev_air", "array[4]")

-- the pack model (B747.55.xt.packs.lua): valve 0 closed .. 1 open, high
-- flow 1, the controller in use 0 none, 1 A, 2 B, the packs operating (the
-- EEC reads it), the recirculation fans (upper R, upper L, lower L, lower
-- R; 1 = running), the PACK RST SYS FAULT light (lighting)
B747DR_pack_valve_pos               = deferred_dataref("laminar/B747/air/pack/valve_pos", "array[3]")
B747DR_pack_high_flow               = deferred_dataref("laminar/B747/air/pack/high_flow", "array[3]")
B747DR_pack_ptc                     = deferred_dataref("laminar/B747/air/pack/ptc", "array[3]")
B747DR_packs_operating              = deferred_dataref("laminar/B747/air/packs_operating", "number")
B747DR_recirc_fan                   = deferred_dataref("laminar/B747/air/recirc_fan", "array[4]")
B747DR_pack_light_sys_fault         = deferred_dataref("laminar/B747/air/light/pack_sys_fault", "number")
-- the pressurization model (B747.55.xt.press.lua): mode 0 ground, 1
-- takeoff, 2 climb, 3 cruise, 4 descent, 5 after landing; the controller
-- in use 0 none, 1 A, 2 B; a positive relief valve open; the ECS card's
-- cruise clamp; the outflow valves L, R in MAN (1); the data block's
-- landing altitude shown (1; blank with both controllers failed or both
-- valves in MAN, FCOM p.586)
B747DR_press_mode                   = deferred_dataref("laminar/B747/air/press/mode", "number")
B747DR_press_cpc                    = deferred_dataref("laminar/B747/air/press/cpc", "number")
B747DR_press_relief_open            = deferred_dataref("laminar/B747/air/press/relief_open", "number")
B747DR_press_cruise_clamp           = deferred_dataref("laminar/B747/air/press/cruise_clamp", "number")
B747DR_press_valve_man              = deferred_dataref("laminar/B747/air/press/valve_man", "array[2]")
B747DR_press_ldg_alt_shown          = deferred_dataref("laminar/B747/air/press/ldg_alt_shown", "number")
-- failures X-Plane does not have (1 failed): the cabin pressure
-- controllers A, B
B747DR_air_fail_cpc                 = deferred_dataref("laminar/B747/air/fail/cpc", "array[2]")
-- (2026-11-04) the outflow valves L, R: the automatic (AC) drive fails, the
-- valve stays where it is (MAN still drives it); the positive pressure
-- relief valves UPR, LWR stuck open (notes/ATA-21.md §11)
B747DR_air_fail_outflow_auto        = deferred_dataref("laminar/B747/air/fail/outflow_auto", "array[2]")
B747DR_air_fail_relief_open         = deferred_dataref("laminar/B747/air/fail/relief_open", "array[2]")
-- (2026-11-04) the flight deck humidifier's fault (>HUMID FLT DK, the 109)
B747DR_air_fail_humidifier          = deferred_dataref("laminar/B747/air/fail/humidifier", "number")
-- (2026-11-04) the bleed air failures (1 failed; the bleed model's inputs,
-- for the failure window: docs/overhaul/notes/ATA-36.md §10): each engine's
-- bleed overheat, overpressure (the PRV's regulation), HPSOV failed closed
-- or open, PRV failed closed or open; the APU gives no air
B747DR_air_fail_bleed_ovht          = deferred_dataref("laminar/B747/air/fail/bleed_ovht", "array[4]")
B747DR_air_fail_bleed_ovpress       = deferred_dataref("laminar/B747/air/fail/bleed_ovpress", "array[4]")
B747DR_air_fail_hpsov_closed        = deferred_dataref("laminar/B747/air/fail/hpsov_closed", "array[4]")
B747DR_air_fail_hpsov_open          = deferred_dataref("laminar/B747/air/fail/hpsov_open", "array[4]")
B747DR_air_fail_prv_closed          = deferred_dataref("laminar/B747/air/fail/prv_closed", "array[4]")
B747DR_air_fail_prv_open            = deferred_dataref("laminar/B747/air/fail/prv_open", "array[4]")
B747DR_air_fail_apu_air             = deferred_dataref("laminar/B747/air/fail/apu_air", "number")
-- (2026-11-04) a start valve failed open or closed (notes/ATA-36.md §12)
B747DR_air_fail_start_open          = deferred_dataref("laminar/B747/air/fail/start_valve_open", "array[4]")
B747DR_air_fail_start_closed        = deferred_dataref("laminar/B747/air/fail/start_valve_closed", "array[4]")
-- (2026-12-04, N19-FAIL-01) the L and R isolation valves and the APU bleed
-- isolation valve stuck where they are (the bleed model's inputs, for the
-- failure window: docs/overhaul/notes/ATA-36.md §14)
B747DR_air_fail_isln                = deferred_dataref("laminar/B747/air/fail/isln", "array[2]")
B747DR_air_fail_apu_isln            = deferred_dataref("laminar/B747/air/fail/apu_isln", "number")
-- (2026-11-04) the air conditioning failures (1 failed; the models' inputs,
-- for the failure window: docs/overhaul/notes/ATA-21.md §10): a pack
-- overheat (trips it), PTC A and B, the recirculation fans (1 upper right,
-- 2 upper left, 3 lower left, 4 lower right); equipment cooling's supply
-- and exhaust fans, its overheat, low flow, flight deck low flow, smoke and
-- card; a critical ZTC failure, the master trim air valve failed closed, a
-- zone trim air valve failed open (F/D, U/D, A-E)
B747DR_air_fail_pack_ovht           = deferred_dataref("laminar/B747/air/fail/pack_ovht", "array[3]")
B747DR_air_fail_ptc                 = deferred_dataref("laminar/B747/air/fail/ptc", "array[2]")
B747DR_air_fail_recirc_fan          = deferred_dataref("laminar/B747/air/fail/recirc_fan", "array[4]")
B747DR_air_fail_eq_fan              = deferred_dataref("laminar/B747/air/fail/eq_fan", "array[2]")
B747DR_air_fail_eq_ovht             = deferred_dataref("laminar/B747/air/fail/eq_ovht", "number")
B747DR_air_fail_eq_low_flow         = deferred_dataref("laminar/B747/air/fail/eq_low_flow", "number")
B747DR_air_fail_fd_low_flow         = deferred_dataref("laminar/B747/air/fail/fd_low_flow", "number")
B747DR_air_fail_eq_smoke            = deferred_dataref("laminar/B747/air/fail/eq_smoke", "number")
B747DR_air_fail_eq_card             = deferred_dataref("laminar/B747/air/fail/eq_card", "number")
B747DR_air_fail_ztc                 = deferred_dataref("laminar/B747/air/fail/ztc", "number")
B747DR_air_fail_trim_valve          = deferred_dataref("laminar/B747/air/fail/trim_valve", "number")
B747DR_air_fail_zone_valve          = deferred_dataref("laminar/B747/air/fail/zone_valve", "array[7]")
-- (2026-11-04; PNEU-07) the ground air cart: connected (1), by the FMC's
-- GROUND SERVICES page or the command (docs/overhaul/notes/ATA-36.md §11)
B747DR_air_ground_air               = deferred_dataref("laminar/B747/air/ground_air/connected", "number")
deferred_command("laminar/B747/air/ground_air/connect", "Connect or disconnect the ground air cart", nil)
-- the temperature model (B747.55.xt.temp.lua), °C: the zones F/D, U/D,
-- A-E actual and target, the targets shown (1: a pack operating and no
-- backup, FCOM p.577), MASTER (the PASS TEMP setting), the cargo FWD, AFT,
-- the pack outlet, the master trim air valve open (1); the ZONE SYS FAULT
-- and aft cargo TEMP lights (lighting)
B747DR_temp_zone_actual             = deferred_dataref("laminar/B747/air/temp/zone_actual", "array[7]")
B747DR_temp_zone_target             = deferred_dataref("laminar/B747/air/temp/zone_target", "array[7]")
B747DR_temp_target_shown            = deferred_dataref("laminar/B747/air/temp/target_shown", "number")
B747DR_temp_master                  = deferred_dataref("laminar/B747/air/temp/master", "number")
B747DR_temp_cargo                   = deferred_dataref("laminar/B747/air/temp/cargo", "array[2]")
B747DR_temp_pack_outlet             = deferred_dataref("laminar/B747/air/temp/pack_outlet", "number")
B747DR_temp_trim_air_valve          = deferred_dataref("laminar/B747/air/temp/trim_air_valve", "number")
B747DR_temp_light_zone_fault        = deferred_dataref("laminar/B747/air/light/zone_sys_fault", "number")
B747DR_temp_light_aft_cargo         = deferred_dataref("laminar/B747/air/light/aft_cargo_temp", "number")

-- the cabin pressure is the pressurization model's (notes/ATA-21.md §6):
-- X-Plane's own is off while the aircraft is loaded
simDR_override_pressurization       = find_dataref("sim/operation/override/override_pressurization")
function aircraft_load()
    simDR_override_pressurization = 1
end
function aircraft_unload()
    simDR_override_pressurization = 0
end


B747DR_pressure_EICAS1_display_status = deferred_dataref("laminar/B747/air/pressurization/EICAS1_display_status", "number")

B747DR_init_air_CD                  = deferred_dataref("laminar/B747/air/init_CD", "number")




--*************************************************************************************--
--** 				       CREATE READ-WRITE CUSTOM DATAREFS                         **--
--*************************************************************************************--

-- LANDING ALTITUDE SELECTOR
B747DR_landing_alt_sel_rheo     = deferred_dataref("laminar/B747/air/land_alt_sel/rheostat", "number", B747DR_landing_alt_sel_rheo_DRhandler)


-- PASSENGER TEMP CONTROL
B747DR_pass_temp_ctrl__rheo     = deferred_dataref("laminar/B747/air/pass_temp_ctrl/rheostat", "number", B747DR_pass_temp_ctrl_rheo_DRhandler)


-- FLIGHT DECK TEMP CONTROL
B747DR_flt_deck_temp_ctrl_rheo  = deferred_dataref("laminar/B747/air/flt_deck_temp_ctrl/rheostat", "number", B747DR_flt_deck_temp_ctrl_rheo_DRhandler)


-- CARGO TEMP CONTROL
B747DR_cargo_temp_ctrl_rheo     = deferred_dataref("laminar/B747/air/cargo_temp_ctrl/rheostat", "number", B747DR_cargo_temp_ctrl_rheo_DRhandler)



-- CABIN ALTITUDE AUTO SELECTOR
B747CMD_cabin_alt_auto_sel_up = deferred_command("laminar/B747/air/cabin_alt_auto/sel_dial_up", "Cabin Altitude Selector Dial Up", B747_cabin_alt_auto_sel_up_CMDhandler)
B747CMD_cabin_alt_auto_sel_dn = deferred_command("laminar/B747/air/cabin_alt_auto/sel_dial_dn", "Cabin Altitude Selector Dial Down", B747_cabin_alt_auto_sel_dn_CMDhandler)



-- EQUIPMENT COOLING SELECTOR
B747CMD_equip_cooling_sel_up = deferred_command("laminar/B747/air/equip_cooling/sel_dial_up", "Equipment Coooling Selector Dial Up", B747_equip_cooling_sel_up_CMDhandler)
B747CMD_equip_cooling_sel_dn = deferred_command("laminar/B747/air/equip_cooling/sel_dial_dn", "Equipment Coooling Selector Dial Down", B747_equip_cooling_sel_dn_CMDhandler)



-- PACK CONTROL SELECTOR
B747CMD_pack_ctrl_sel_01_up = deferred_command("laminar/B747/air/pack_ctrl_01/sel_dial_up", "Equipment Coooling Selector 1 Dial Up", B747_pack_ctrl_sel_01_up_CMDhandler)
B747CMD_pack_ctrl_sel_01_dn = deferred_command("laminar/B747/air/pack_ctrl_01/sel_dial_dn", "Equipment Coooling Selector 1 Dial Down", B747_pack_ctrl_sel_01_dn_CMDhandler)

B747CMD_pack_ctrl_sel_02_up = deferred_command("laminar/B747/air/pack_ctrl_02/sel_dial_up", "Equipment Coooling Selector 2 Dial Up", B747_pack_ctrl_sel_02_up_CMDhandler)
B747CMD_pack_ctrl_sel_02_dn = deferred_command("laminar/B747/air/pack_ctrl_02/sel_dial_dn", "Equipment Coooling Selector 2 Dial Down", B747_pack_ctrl_sel_02_dn_CMDhandler)

B747CMD_pack_ctrl_sel_03_up = deferred_command("laminar/B747/air/pack_ctrl_03/sel_dial_up", "Equipment Coooling Selector 3 Dial Up", B747_pack_ctrl_sel_03_up_CMDhandler)
B747CMD_pack_ctrl_sel_03_dn = deferred_command("laminar/B747/air/pack_ctrl_03/sel_dial_dn", "Equipment Coooling Selector 3 Dial Down", B747_pack_ctrl_sel_03_dn_CMDhandler)


-- LANDING ALTITUDE SWITCH
B747CMD_landing_alt_button = deferred_command("laminar/B747/air/landing_alt/button", "Landing Altitude Button", B747_landing_alt_button_CMDhandler)


-- AI
B747CMD_ai_air_quick_start = deferred_command("laminar/B747/ai/air_quick_start", "number", B747_ai_air_quick_start_CMDhandler)





