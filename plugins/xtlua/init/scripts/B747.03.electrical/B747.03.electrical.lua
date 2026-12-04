--[[
*****************************************************************************************
* Program Script Name	:	B747.03.electrical
* Author Name			:	Jim Gregory
*
*   Revisions:
*   -- DATE --	--- REV NO ---		--- DESCRIPTION ---
*   2016-05-03	0.01a				Start of Dev
*
*
*
*
*****************************************************************************************
*        COPYRIGHT � 2016 JIM GREGORY / LAMINAR RESEARCH - ALL RIGHTS RESERVED	    *
*****************************************************************************************
--]]

--[[

ELECTRICAL SYSTEM LOGIC DESCRIPTION:

In planemaker we set up 5 busses.  The battery is assigned to bus 5 making it essentially
the "Battery Bus".  The fifth bus will have power when the battery switch is on.
The 747 has 4 "bus-tie" switches, which can isolate each of the 4 main busses.  This cannot
be done in X-Plane so we require ALL (747) bus-tie switches to be closed in order to close the
X-Plane cross-tie (handled in the code below).  So, in X-Plane we assign the battery and
generators to bus 5.  Therefore, all of these 4 busses will have zero voltage until the
cross-tie is closed.

Since this logic means that all 4 busses either have power or they don't, the assignment of
components to busses in Planemaker is made for amp load distribution, not for power
source.  There should be no assignments made to the fifth bus.

--]]


--*************************************************************************************--
--** 				        CREATE READ-ONLY CUSTOM DATAREFS               	         **--
--*************************************************************************************--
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
B747DR_elec_standby_power_sel_pos   = deferred_dataref("laminar/B747/electrical/standby_power/sel_dial_pos", "number")
B747DR_elec_display_power   = deferred_dataref("laminar/B747/electrical/display_has_power", "array[9]")
-- Captain PFD
-- First Officer PFD
-- First Officer ND
-- Captain ND
-- Upper EIACAS
-- Lower EICAS
-- FMS C    
-- FMS R
-- FMS L
B747DR_simDR_captain_display              = deferred_dataref("laminar/B747/electrical/capt_display_power", "number")
B747DR_simDR_fo_display             = deferred_dataref("laminar/B747/electrical/fo_display_power", "number")

B747DR_elec_apu_sel_pos             = deferred_dataref("laminar/B747/electrical/apu/sel_dial_pos", "number")
B747DR_elec_stby_ignit_sel_pos      = deferred_dataref("laminar/B747/electrical/stby_ignit/sel_dial_pos", "number")
B747DR_elec_auto_ignit_sel_pos      = deferred_dataref("laminar/B747/electrical/auto_ignit/sel_dial_pos", "number")

B747DR_elec_apu_inlet_door_pos      = deferred_dataref("laminar/B747/electrical/apu_inlet_door", "number")
B747DR_elec_apu_volts      = deferred_dataref("laminar/B747/electrical/apu_volts", "number")
B747DR_elec_ext_pwr1_available      = deferred_dataref("laminar/B747/electrical/ext_pwr1_avail", "number")
B747DR_elec_ext_pwr2_available      = deferred_dataref("laminar/B747/electrical/ext_pwr2_avail", "number")
-- (2026-11-04) X-Plane's ground power truck asked for, not yet connected (1)
B747DR_elec_ext_pwr_requested       = deferred_dataref("laminar/B747/electrical/ext_pwr_requested", "number")
B747DR_elec_apu_pwr1_available      = deferred_dataref("laminar/B747/electrical/apu_pwr1_avail", "number")
B747DR_elec_apu_pwr2_available      = deferred_dataref("laminar/B747/electrical/apu_pwr2_avail", "number")
B747DR_elec_ext_pwr1_on      	= deferred_dataref("laminar/B747/electrical/ext_pwr1_on", "number")
B747DR_elec_ext_pwr2_on      	= deferred_dataref("laminar/B747/electrical/ext_pwr2_on", "number")
B747DR_elec_apu_pwr1_on      	= deferred_dataref("laminar/B747/electrical/apu_pwr1_on", "number")
B747DR_elec_apu_pwr2_on      	= deferred_dataref("laminar/B747/electrical/apu_pwr2_on", "number")

B747DR_elec_ssb      		= deferred_dataref("laminar/B747/electrical/ssb", "number")
B747DR_elec_topleftbus      	= deferred_dataref("laminar/B747/electrical/topleftbus", "number")
B747DR_elec_toprightbus      	= deferred_dataref("laminar/B747/electrical/toprightbus", "number")
B747DR_elec_bus1hot      	= deferred_dataref("laminar/B747/electrical/bus1hot", "number")
B747DR_elec_bus2hot      	= deferred_dataref("laminar/B747/electrical/bus2hot", "number")
B747DR_elec_bus3hot      	= deferred_dataref("laminar/B747/electrical/bus3hot", "number")
B747DR_elec_bus4hot      	= deferred_dataref("laminar/B747/electrical/bus4hot", "number")
B747DR_elec_utilityleft1      	= deferred_dataref("laminar/B747/electrical/utilityleft1", "number")
B747DR_elec_utilityright1      	= deferred_dataref("laminar/B747/electrical/utilityright1", "number")
B747DR_elec_utilityleft2      	= deferred_dataref("laminar/B747/electrical/utilityleft2", "number")
B747DR_elec_utilityright2      	= deferred_dataref("laminar/B747/electrical/utilityright2", "number")
B747DR_init_elec_CD                 = deferred_dataref("laminar/B747/elec/init_CD", "number")
B747DR_simDR_esys0              = deferred_dataref("laminar/B747/rel_esys", "number")
B747DR_simDR_esys1              = deferred_dataref("laminar/B747/rel_esys2", "number")
B747DR_simDR_esys2              = deferred_dataref("laminar/B747/rel_esys3", "number")
B747DR_simDR_esys3              = deferred_dataref("laminar/B747/rel_esys4", "number")

-- Power of each bus, 1 powered / 0 not, from the electrical model
-- (B747.03.elec_model.lua; docs/overhaul/ARCHITECTURE.md §4.1). Other systems
-- read these instead of sim/cockpit2/electrical/bus_volts.
B747DR_elec_bus_ac              = deferred_dataref("laminar/B747/electrical/bus/ac", "array[4]")
B747DR_elec_bus_dc              = deferred_dataref("laminar/B747/electrical/bus/dc", "array[4]")
B747DR_elec_bus_utility         = deferred_dataref("laminar/B747/electrical/bus/utility", "array[4]")
B747DR_elec_bus_galley          = deferred_dataref("laminar/B747/electrical/bus/galley", "array[4]")
B747DR_elec_bus_sync            = deferred_dataref("laminar/B747/electrical/bus/sync", "array[2]")
B747DR_elec_bus_any_ac          = deferred_dataref("laminar/B747/electrical/bus/any_ac", "number")
B747DR_elec_bus_xfr_capt        = deferred_dataref("laminar/B747/electrical/bus/xfr_capt", "number")
B747DR_elec_bus_xfr_fo          = deferred_dataref("laminar/B747/electrical/bus/xfr_fo", "number")
B747DR_elec_bus_stby_main       = deferred_dataref("laminar/B747/electrical/bus/stby_main", "number")
B747DR_elec_bus_stby_apu        = deferred_dataref("laminar/B747/electrical/bus/stby_apu", "number")
B747DR_elec_bus_bat_main        = deferred_dataref("laminar/B747/electrical/bus/bat_main", "number")
B747DR_elec_bus_bat_apu         = deferred_dataref("laminar/B747/electrical/bus/bat_apu", "number")
B747DR_elec_bus_hot_bat_main    = deferred_dataref("laminar/B747/electrical/bus/hot_bat_main", "number")
B747DR_elec_bus_hot_bat_apu     = deferred_dataref("laminar/B747/electrical/bus/hot_bat_apu", "number")
B747DR_elec_bus_dc_tie          = deferred_dataref("laminar/B747/electrical/bus/dc_tie", "number")
B747DR_elec_bus_gnd_svc         = deferred_dataref("laminar/B747/electrical/bus/gnd_svc", "number")
B747DR_elec_bus_gnd_svc_util    = deferred_dataref("laminar/B747/electrical/bus/gnd_svc_util", "number")
B747DR_elec_bus_gnd_hdlg        = deferred_dataref("laminar/B747/electrical/bus/gnd_hdlg", "number")
B747DR_elec_bus_gnd_hdlg_dc     = deferred_dataref("laminar/B747/electrical/bus/gnd_hdlg_dc", "number")
-- (2026-11-04) failures, 1 failed (the electrical model's inputs, for the
-- failure window; docs/overhaul/notes/ATA-24.md §11): a generator power
-- fault (GCR trip), an AC load bus fault, the IDG drive, a TRU (1-4 each),
-- the main and APU battery chargers, the SSB failed open
B747DR_elec_fail_gen            = deferred_dataref("laminar/B747/electrical/fail/gen", "array[4]")
B747DR_elec_fail_bus            = deferred_dataref("laminar/B747/electrical/fail/bus", "array[4]")
B747DR_elec_fail_drive          = deferred_dataref("laminar/B747/electrical/fail/drive", "array[4]")
B747DR_elec_fail_tru            = deferred_dataref("laminar/B747/electrical/fail/tru", "array[4]")
B747DR_elec_fail_charger        = deferred_dataref("laminar/B747/electrical/fail/charger", "array[2]")
B747DR_elec_fail_ssb            = deferred_dataref("laminar/B747/electrical/fail/ssb", "number")
-- (N19-WARN-05) the IDG oil cooler valve not where the GCU directs it (1-4;
-- LH_MAN p.76, p.82): STATUS ELEC IDG n VALVE (notes/ATA-31-warning.md §20)
B747DR_elec_fail_idg_valve      = deferred_dataref("laminar/B747/electrical/fail/idg_valve", "array[4]")
-- (2026-12-04, N19-FAIL-01) a bus tie breaker or DC isolation relay failed
-- closed (1-4; MMEL p.85-86), an APU generator (1-2; MMEL p.85; notes/ATA-24.md §16)
B747DR_elec_fail_btb_closed     = deferred_dataref("laminar/B747/electrical/fail/btb_closed", "array[4]")
B747DR_elec_fail_dcir_closed    = deferred_dataref("laminar/B747/electrical/fail/dcir_closed", "array[4]")
B747DR_elec_fail_apu_gen        = deferred_dataref("laminar/B747/electrical/fail/apu_gen", "array[2]")
-- breakers, 1 closed
B747DR_elec_breaker_gcb         = deferred_dataref("laminar/B747/electrical/breaker/gcb", "array[4]")
B747DR_elec_breaker_btb         = deferred_dataref("laminar/B747/electrical/breaker/btb", "array[4]")
B747DR_elec_breaker_dcir        = deferred_dataref("laminar/B747/electrical/breaker/dcir", "array[4]")
B747DR_elec_breaker_xpc         = deferred_dataref("laminar/B747/electrical/breaker/xpc", "array[2]")
B747DR_elec_breaker_apb         = deferred_dataref("laminar/B747/electrical/breaker/apb", "array[2]")
B747DR_elec_breaker_ssb         = deferred_dataref("laminar/B747/electrical/breaker/ssb", "number")
-- (2026-11-09) the generator field relays open (the maintenance panel's FIELD OFF lights, FCOM p.788)
B747DR_elec_gen_field_open      = deferred_dataref("laminar/B747/electrical/gen_field_open", "array[4]")
-- IDG drive connected 1/0, BCU air mode, load shedding in progress
B747DR_elec_idg_connected       = deferred_dataref("laminar/B747/electrical/idg_connected", "array[4]")
B747DR_elec_air_mode            = deferred_dataref("laminar/B747/electrical/air_mode", "number")
B747DR_elec_load_shed           = deferred_dataref("laminar/B747/electrical/load_shed", "number")
-- autoland isolation (ELEC-18): BCU 2's BUS ISOLATED to the FCCs, and the
-- isolation in effect ("ELECTRICAL SYNOPTIC INHIBITED FOR AUTOLAND")
B747DR_elec_bus_isolated        = deferred_dataref("laminar/B747/electrical/bus_isolated", "number")
B747DR_elec_synoptic_inhibit    = deferred_dataref("laminar/B747/electrical/synoptic_inhibit", "number")
-- main [0] and APU [1] battery: volts, amps (+ discharge, - charge)
B747DR_elec_battery_volts       = deferred_dataref("laminar/B747/electrical/battery/volts", "array[2]")
B747DR_elec_battery_amps        = deferred_dataref("laminar/B747/electrical/battery/amps", "array[2]")
-- the current the custom acf's STAT page shows (A-DC, without the sign)
B747DR_elec_battery_stat_amps   = deferred_dataref("laminar/B747/electrical/battery/stat_amps", "array[2]")
-- P5 panel lights, 1 lit (before the lights test and brightness)
B747DR_elec_light_ext_avail     = deferred_dataref("laminar/B747/electrical/light/ext_avail", "array[2]")
B747DR_elec_light_apu_avail     = deferred_dataref("laminar/B747/electrical/light/apu_avail", "array[2]")
B747DR_elec_light_isln          = deferred_dataref("laminar/B747/electrical/light/isln", "array[4]")
B747DR_elec_light_gen_off       = deferred_dataref("laminar/B747/electrical/light/gen_off", "array[4]")
B747DR_elec_light_drive         = deferred_dataref("laminar/B747/electrical/light/drive", "array[4]")
B747DR_elec_light_util_off      = deferred_dataref("laminar/B747/electrical/light/util_off", "array[2]")



-- STANDBY POWER
B747CMD_connect_power          = deferred_command("laminar/B747/electrical/connect_power", "Toggle external power", B747_connect_power_CMDhandler)
B747CMD_elec_standby_power_sel_up = deferred_command("laminar/B747/electrical/standby_power/sel_dial_up", "Electrical Standby Power Selector Up", B747_elec_standby_power_sel_up_CMDhandler)
B747CMD_elec_standby_power_sel_dn = deferred_command("laminar/B747/electrical/standby_power/sel_dial_dn", "Electrical Standby Power Selector Down", B747_elec_standby_power_sel_dn_CMDhandler)



-- APU SELECTOR
B747CMD_elec_apu_sel_up = deferred_command("laminar/B747/electrical/apu/sel_dial_up", "Electrical APU Selector Dial Up", B747_elec_apu_sel_up_CMDhandler)
B747CMD_elec_apu_sel_dn = deferred_command("laminar/B747/electrical/apu/sel_dial_dn", "Electrical APU Selector Dial Down", B747_elec_apu_sel_dn_CMDhandler)



-- STANDBY IGNITION
B747CMD_stby_ign_sel_up = deferred_command("laminar/B747/electrical/stby_ignit/sel_dial_up", "Electrical Standby Ignition Selector Dial Up", B747_stby_ign_sel_up_CMDhandler)
B747CMD_stby_ign_sel_dn = deferred_command("laminar/B747/electrical/stby_ignit/sel_dial_dn", "Electrical Standby Ignition Selector Dial Down", B747_stby_ign_sel_dn_CMDhandler)



-- AUTO IGNITION
B747CMD_auto_ign_sel_up = deferred_command("laminar/B747/electrical/auto_ignit/sel_dial_up", "Electrical Auto Ignition Selector Dial Up", B747_auto_ign_sel_up_CMDhandler)
B747CMD_auto_ign_sel_dn = deferred_command("laminar/B747/electrical/auto_ignit/sel_dial_dn", "Electrical Auto Ignition Selector Dial Down", B747_auto_ign_sel_dn_CMDhandler)


-- AI
B747CMD_ai_elec_quick_start			= deferred_command("laminar/B747/ai/elec_quick_start", "number", B747_ai_elec_quick_start_CMDhandler)

-- (7-2a, LIGHT-05) the strobes are the lighting module's alone: the flashing
-- here (three flashes and 2 s off, by fs/lighting/strobes_on, which nothing
-- wrote) wrote the strobe switch off every frame; removed with that dataref



