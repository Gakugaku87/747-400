--[[
*****************************************************************************************
* Program Script Name	:	B747.87.warning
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


--#####################################################################################--
--#                   EICAS MESSAGE FUNCTIONALITY & DESCRIPTION                       #--
--#####################################################################################--
--[[

IN ANY SCRIPT THE MESSAGE STATUS DATAREFS "B747DR_CAS_warning_status[X]", 'B747DR_CAS_caution_status[X]",
"B747DR_CAS_advisory_status[X]", OR "B747DR_CAS_memo_status[X]" SHOULD BE SET = 1 (ONE) OR 0 (ZERO),
WHICH INDICATES THAT THE EICAS MESSAGE SHOULD BE ACTIVATED OR DE-ACTIVATED.

THEN, THE SYSTEM AUTOMATICALLY COMPARES THE STATUS DATAREFS WITH THE APPROPRIATE MESSAGE
DATABASE TABLE AND DETERMINES IF THE MESSAGE HAS CHANGED.

IF THE MESSAGE HAS BEEN CHANGED IT IS ADDED OR REMOVED FROM THE DISPLAY "QUEUE" APPROPRIATELY.

FINALLY, THE DISPLAY QUEUE IS ITERATED AND THE DISPLAY PAGES ARE BUILT TO SET UP THE VALUES
FOR THE GENERIC TEXT INSTRUMENTS.

THE ORDER, THE PAGES, CANC/RCL, THE MASTER LIGHTS, THE AURALS AND THE INHIBITS OF FCOM
15.10-15.20 ARE IN B747.87.alert_model.lua, RUN BY B747.87.xt.alerts.lua.

--]]



--*************************************************************************************--
--** 					              XLUA GLOBALS              				     **--
--*************************************************************************************--

--[[

SIM_PERIOD - this contains the duration of the current frame in seconds (so it is alway a
fraction).  Use this to normalize rates,  e.g. to add 3 units of fuel per second in a
per-frame callback you’d do fuel = fuel + 3 * SIM_PERIOD.

--]]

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
--*************************************************************************************--
--** 					               CONSTANTS                    				 **--
--*************************************************************************************--

local NUM_ALERT_MESSAGES = 109

-- The message tables. DRindex is the slot the systems set in
-- laminar/B747/CAS/<table>_status. level, where given, is the level FCOM
-- gives a message whose slot is in another table (ENG FAIL p.899, ELEC GEN
-- OFF p.822, FUEL PRES STB p.1476, DOOR U/D FLT LK p.546; the others
-- notes/EICAS-MESSAGES.md §2); the alert model shows it at that level
-- (B747.87.xt.alerts.lua).
local B747_CASmemoMsg ={}
local B747_CASadvisoryMsg={}
local B747_CAScautionMsg={}
local B747_CASwarningMsg={}
B747_CASwarningMsg   = {
    {DRindex = 0, name = ">AUTOPILOT DISC", status = 0},        --
    {DRindex = 1, name = "CABIN ALTITUDE", status = 0},         --
    {DRindex = 2, name = ">CONFIG FLAPS", status = 0},          --
    {DRindex = 3, name = ">CONFIG GEAR", status = 0},           --
    {DRindex = 4, name = ">CONFIG GEAR CTR", status = 0},
    {DRindex = 5, name = ">CONFIG PARK BRK", status = 0},       --
    {DRindex = 6, name = ">CONFIG SPOILERS", status = 0},       --
    {DRindex = 7, name = ">CONFIG STAB", status = 0},           --
    {DRindex = 8, name = "FIRE APU", status = 0},
    {DRindex = 9, name = "FIRE CARGO AFT", status = 0},
    {DRindex = 10, name = "FIRE CARGO FWD", status = 0},
    {DRindex = 11, name = "FIRE ENG 1", status = 0},            --
    {DRindex = 12, name = "FIRE ENG 2", status = 0},            --
    {DRindex = 13, name = "FIRE ENG 3", status = 0},            --
    {DRindex = 14, name = "FIRE ENG 4", status = 0},            --
    {DRindex = 15, name = "FIRE MAIN DECK", status = 0},
    {DRindex = 16, name = "FIRE MN DK FWD", status = 0},
    {DRindex = 17, name = "FIRE MN DK MID", status = 0},
    {DRindex = 18, name = "FIRE MN DK AFT", status = 0},
    {DRindex = 19, name = ">FIRE TEST FAIL", status = 0},
    {DRindex = 20, name = ">FIRE TEST PASS", status = 0},
    {DRindex = 21, name = "FIRE WHEEL WELL", status = 0},
    {DRindex = 22, name = ">OVERSPEED", status = 0},            --
    {DRindex = 23, name = ">PILOT RESPONSE", status = 0},
    {DRindex = 24, name = ">TEST IN PROG", status = 0},
    {DRindex = 25, name = ">VALVE TEST FAIL", status = 0},
    {DRindex = 26, name = ">VALVE TEST PASS", status = 0},
    {DRindex = 27, name = ">VLV TST IN PROG", status = 0},
    {DRindex = 28, name = "ENG 1 FAIL", status = 0, level = "caution"},            --
    {DRindex = 29, name = "ENG 2 FAIL", status = 0, level = "caution"},            --
    {DRindex = 30, name = "ENG 3 FAIL", status = 0, level = "caution"},            --
    {DRindex = 31, name = "ENG 4 FAIL", status = 0, level = "caution"}            --
}

B747_CAScautionMsg   = {
    {DRindex = 0, name = ">AIRSPEED LOW", status = 0},          --
    {DRindex = 1, name = "ALT DISAGREE", status = 0},
    {DRindex = 2, name = ">ALTITUDE ALERT", status = 0},
    {DRindex = 3, name = ">ATTITUDE", status = 0},
    {DRindex = 4, name = ">AUTOPILOT", status = 0},             --
    {DRindex = 5, name = ">AUTOTHROT DISC", status = 0},
    {DRindex = 6, name = "BLD DUCT LEAK C", status = 0},
    {DRindex = 7, name = "BLD DUCT LEAK L", status = 0},
    {DRindex = 8, name = "BLD DUCT LEAK R", status = 0},
    {DRindex = 9, name = ">BRAKE SOURCE", status = 0},          --
    {DRindex = 10, name = "CABIN ALT AUTO", status = 0},        --
    {DRindex = 11, name = "DOOR AFT CARGO", status = 0},
    {DRindex = 12, name = "DOOR FWD CARGO", status = 0},
    {DRindex = 13, name = "DOOR SIDE CARGO", status = 0},
    {DRindex = 14, name = "DOOR U/D FLT LK", status = 0},
    {DRindex = 15, name = "ELEC AC BUS 1", status = 0},
    {DRindex = 16, name = "ELEC AC BUS 2", status = 0},
    {DRindex = 17, name = "ELEC AC BUS 3", status = 0},
    {DRindex = 18, name = "ELEC AC BUS 4", status = 0},
    {DRindex = 19, name = "ENG 1 AUTOSTART", status = 0},
    {DRindex = 20, name = "ENG 2 AUTOSTART", status = 0},
    {DRindex = 21, name = "ENG 3 AUTOSTART", status = 0},
    {DRindex = 22, name = "ENG 4 AUTOSTART", status = 0},
    {DRindex = 23, name = ">ENG 1 SHUTDOWN", status = 0},       --
    {DRindex = 24, name = ">ENG 2 SHUTDOWN", status = 0},       --
    {DRindex = 25, name = ">ENG 3 SHUTDOWN", status = 0},       --
    {DRindex = 26, name = ">ENG 4 SHUTDOWN", status = 0},       --
    {DRindex = 27, name = "EQUIP COOLING", status = 0},
    {DRindex = 28, name = "FLAPS CONTROL", status = 0},         --
    {DRindex = 29, name = "FLAPS DRIVE", status = 0},
    {DRindex = 30, name = "FLAPS PRIMARY", status = 0},
    {DRindex = 31, name = "FUEL JETT SYS", status = 0},         --
    {DRindex = 32, name = "FUEL PRESS ENG 1", status = 0},
    {DRindex = 33, name = "FUEL PRESS ENG 2", status = 0},
    {DRindex = 34, name = "FUEL PRESS ENG 3", status = 0},
    {DRindex = 35, name = "FUEL PRESS ENG 4", status = 0},
    {DRindex = 36, name = "FUEL QTY LOW", status = 0},          --
    {DRindex = 37, name = "FUEL STAB XFR", status = 0},
    {DRindex = 38, name = "GEAR DISAGREE", status = 0},
    {DRindex = 39, name = "GEAR TILT", status = 0},
    {DRindex = 40, name = "HYD PRESS SYS 1", status = 0},       --
    {DRindex = 41, name = "HYD PRESS SYS 2", status = 0},       --
    {DRindex = 42, name = "HYD PRESS SYS 3", status = 0},       --
    {DRindex = 43, name = "HYD PRESS SYS 4", status = 0},       --
    {DRindex = 44, name = "IAS DISAGREE", status = 0},
    {DRindex = 45, name = ">ICING", status = 0},                --
    {DRindex = 46, name = ">ICING NAC", status = 0},
    {DRindex = 47, name = "ILS ANTENNA", status = 0},
    {DRindex = 48, name = "MLS ANTENNA", status = 0},
    {DRindex = 49, name = ">NO AUTOLAND", status = 0},
    {DRindex = 50, name = ">NO LAND 3", status = 0},
    {DRindex = 51, name = ">PILOT RESPONSE", status = 0},
    {DRindex = 52, name = "SMOKE DR 5 REST", status = 0},
    {DRindex = 53, name = ">SMOKE LAVATORY", status = 0, level = "advisory"},
    {DRindex = 54, name = ">SMOKE LAV/COMP", status = 0},
    {DRindex = 55, name = ">SMOKE ZN B REST", status = 0},
    {DRindex = 56, name = ">SMOKE ZN F REST", status = 0},
    {DRindex = 57, name = ">SNGL SOURCE ILS", status = 0},
    {DRindex = 58, name = ">SNGL SOURCE MLS", status = 0},
    {DRindex = 59, name = ">SPEEDBRAKES EXT", status = 0},      --
    {DRindex = 60, name = "STAB TRIM UNSCHD", status = 0},
    {DRindex = 61, name = "STARTER CUTOUT 1", status = 0},      --
    {DRindex = 62, name = "STARTER CUTOUT 2", status = 0},      --
    {DRindex = 63, name = "STARTER CUTOUT 3", status = 0},      --
    {DRindex = 64, name = "STARTER CUTOUT 4", status = 0},      --
    {DRindex = 65, name = ">TIRE PRESSURE", status = 0, level = "advisory"},
    {DRindex = 66, name = "UNABLE RNP", status = 0},
    {DRindex = 67, name = "FUEL PRES STB L", status = 0, level = "advisory"},
    {DRindex = 68, name = "FUEL PRES STB R", status = 0, level = "advisory"},
    {DRindex = 69, name = "FUEL PRESS CTR L", status = 0},
    {DRindex = 70, name = "FUEL PRESS CTR R", status = 0},
    {DRindex = 71, name = "ELEC GEN OFF 1", status = 0, level = "advisory"},
    {DRindex = 72, name = "ELEC GEN OFF 2", status = 0, level = "advisory"},
    {DRindex = 73, name = "ELEC GEN OFF 3", status = 0, level = "advisory"},
    {DRindex = 74, name = "ELEC GEN OFF 4", status = 0, level = "advisory"},
    {DRindex = 75, name = ">ENG 1 LIM PROT", status = 0},     -- FCOM p.900 (2-3)
    {DRindex = 76, name = ">ENG 2 LIM PROT", status = 0},
    {DRindex = 77, name = ">ENG 3 LIM PROT", status = 0},
    {DRindex = 78, name = ">ENG 4 LIM PROT", status = 0},
    {DRindex = 79, name = "OVHT ENG 1 NAC", status = 0},     -- FCOM p.922 (3-4)
    {DRindex = 80, name = "OVHT ENG 2 NAC", status = 0},
    {DRindex = 81, name = "OVHT ENG 3 NAC", status = 0},
    {DRindex = 82, name = "OVHT ENG 4 NAC", status = 0},
    {DRindex = 83, name = ">SMOKE CREW REST", status = 0}     -- FCOM p.922, the 570's: the GE airplane's (2026-12-19, FIRE-16)
}

B747_CASadvisoryMsg   = {
    {DRindex = 0, name = ">ADC CENTRE", status = 0},
    {DRindex = 1, name = ">ADC LEFT", status = 0},
    {DRindex = 2, name = ">ADC RIGHT", status = 0},
    {DRindex = 3, name = "AILERON LOCKOUT", status = 0},
    {DRindex = 4, name = ">ALT ALERT SYS", status = 0},     -- never set: ALT ALERT SYS is a STATUS (ATA34_1 p.194, p.196; LH_MAN p.49: status_status[154], N19-WARN-04)
    {DRindex = 5, name = "AIR/GND SYSTEM", status = 0},
    {DRindex = 6, name = ">ALT CALLOUTS", status = 0},
    {DRindex = 7, name = ">ANTI-ICE", status = 0},              --
    {DRindex = 8, name = ">ANTI-ICE NAC", status = 0},
    {DRindex = 9, name = ">ANTI ICE WING", status = 0},
    {DRindex = 10, name = "ANTISKID", status = 0},
    {DRindex = 11, name = "ANTISKID OFF", status = 0},
    {DRindex = 12, name = ">AOA RIGHT", status = 0},            --
    {DRindex = 13, name = "APU", status = 0},                   --
    {DRindex = 14, name = "APU DOOR", status = 0},              --
    {DRindex = 15, name = "APU FUEL", status = 0},              --
    {DRindex = 16, name = ">APU GEN 1", status = 0},
    {DRindex = 17, name = "AUTOBRAKES", status = 0},
    {DRindex = 18, name = ">BARO DISAGREE", status = 0},        --
    {DRindex = 19, name = ">BAT DISCH APU", status = 0},
    {DRindex = 20, name = ">BAT DISCH MAIN", status = 0},
    {DRindex = 21, name = ">BATTERY OFF", status = 0},
    {DRindex = 22, name = "BLD 1 OVHT/PRV", status = 0},
    {DRindex = 23, name = "BLD 2 OVHT/PRV", status = 0},
    {DRindex = 24, name = "BLD 3 OVHT/PRV", status = 0},
    {DRindex = 25, name = "BLD 4 OVHT/PRV", status = 0},
    {DRindex = 26, name = "BLEED 1", status = 0},
    {DRindex = 27, name = "BLEED 2", status = 0},
    {DRindex = 28, name = "BLEED 3", status = 0},
    {DRindex = 29, name = "BLEED 4", status = 0},
    {DRindex = 30, name = "BLEED HP ENG 1", status = 0},
    {DRindex = 31, name = "BLEED HP ENG 2", status = 0},
    {DRindex = 32, name = "BLEED HP ENG 3", status = 0},
    {DRindex = 33, name = "BLEED HP ENG 4", status = 0},
    {DRindex = 34, name = ">BLEED ISLN APU", status = 0},
    {DRindex = 35, name = "BLEED ISLN L", status = 0},
    {DRindex = 36, name = "BLEED ISLN R", status = 0},
    {DRindex = 37, name = "BLEED LOSS L", status = 0},
    {DRindex = 38, name = "BLEED LOSS R", status = 0},
    {DRindex = 39, name = ">BLEED 1 OFF", status = 0},          --
    {DRindex = 40, name = ">BLEED 2 OFF", status = 0},          --
    {DRindex = 41, name = ">BLEED 3 OFF", status = 0},          --
    {DRindex = 42, name = ">BLEED 4 OFF", status = 0},          --
    {DRindex = 43, name = ">BODY GEAR STRG", status = 0},
    {DRindex = 44, name = ">BOTTLE LOW APU", status = 0},
    {DRindex = 45, name = "BRAKE LIMITER", status = 0},
    {DRindex = 46, name = "BRAKE TEMP", status = 0},
    {DRindex = 47, name = ">BTL LO L ENG A", status = 0},     -- ATA26_28 p.78 (3-4)
    {DRindex = 48, name = ">BTL LO L ENG B", status = 0},
    {DRindex = 49, name = ">CARGO DET AIR", status = 0},
    {DRindex = 50, name = ">CDU MENU", status = 0},
    {DRindex = 51, name = ">CGO BTL DISCH", status = 0},
    {DRindex = 52, name = ">CONFIG WARN SY", status = 0},
    {DRindex = 53, name = ">CREW OXY LOW", status = 0},
    {DRindex = 54, name = "CREW RST OXY ON", status = 0},
    {DRindex = 55, name = ">DATALINK AVAIL", status = 0},
    {DRindex = 56, name = ">DATALINK LOST", status = 0},
    {DRindex = 57, name = ">DATALINK SYS", status = 0},
    {DRindex = 58, name = ">DET FIRE APU", status = 0},
    {DRindex = 59, name = ">DET FIRE/OHT 1", status = 0},
    {DRindex = 60, name = ">DET FIRE/OHT 2", status = 0},
    {DRindex = 61, name = ">DET FIRE/OHT 3", status = 0},
    {DRindex = 62, name = ">DET FIRE/OHT 4", status = 0},
    {DRindex = 63, name = "DOOR BULK CARGO", status = 0},
    {DRindex = 64, name = "DOOR ELEC CTR", status = 0},
    {DRindex = 65, name = "DOOR ELEC MAIN", status = 0},
    {DRindex = 66, name = "DOOR ENTRY L1", status = 0},         --
    {DRindex = 67, name = "DOOR ENTRY L2", status = 0},
    {DRindex = 68, name = "DOOR ENTRY L3", status = 0},
    {DRindex = 69, name = "DOOR ENTRY L4", status = 0},
    {DRindex = 70, name = "DOOR ENTRY L5", status = 0},
    {DRindex = 71, name = "DOOR ENTRY R1", status = 0},
    {DRindex = 72, name = "DOOR ENTRY R2", status = 0},
    {DRindex = 73, name = "DOOR ENTRY R3", status = 0},
    {DRindex = 74, name = "DOOR ENTRY R4", status = 0},
    {DRindex = 75, name = "DOOR ENTRY R5", status = 0},
    {DRindex = 76, name = "DOOR L UPPER DK", status = 0},       --
    {DRindex = 77, name = "DOOR R UPPER DK", status = 0},
    {DRindex = 78, name = "DOOR U/D FLT LK", status = 0, level = "caution"},
    {DRindex = 79, name = "DOORS ELEC", status = 0},
    {DRindex = 80, name = "DOORS ENTRY L", status = 0},
    {DRindex = 81, name = "DOORS ENTRY R", status = 0},
    {DRindex = 82, name = "DOORS UPR DECK", status = 0},
    {DRindex = 83, name = ">DRIVE DISC 1", status = 0},         --
    {DRindex = 84, name = ">DRIVE DISC 2", status = 0},         --
    {DRindex = 85, name = ">DRIVE DISC 3", status = 0},         --
    {DRindex = 86, name = ">DRIVE DISC 4", status = 0},         --
    {DRindex = 87, name = ">E/E CLNG CARD", status = 0},
    {DRindex = 88, name = ">EFIS CONTROL L", status = 0},
    {DRindex = 89, name = ">EFIS CONTROL R", status = 0},
    {DRindex = 90, name = ">EFIS/EICAS C/P", status = 0},
    {DRindex = 91, name = ">EIU LEFT", status = 0},
    {DRindex = 92, name = "ELEC BUS ISLN 1", status = 0},
    {DRindex = 93, name = "ELEC BUS ISLN 2", status = 0},
    {DRindex = 94, name = "ELEC BUS ISLN 3", status = 0},
    {DRindex = 95, name = "ELEC BUS ISLN 4", status = 0},
    {DRindex = 96, name = "ELEC DRIVE 1", status = 0},
    {DRindex = 97, name = "ELEC DRIVE 2", status = 0},
    {DRindex = 98, name = "ELEC DRIVE 3", status = 0},
    {DRindex = 99, name = "ELEC DRIVE 4", status = 0},
    {DRindex = 100, name = "ELEC GEN OFF 1", status = 0}, --should be caution
    {DRindex = 101, name = "ELEC GEN OFF 2", status = 0},--should be caution
    {DRindex = 102, name = "ELEC GEN OFF 3", status = 0},--should be caution
    {DRindex = 103, name = "ELEC GEN OFF 4", status = 0},--should be caution
    {DRindex = 104, name = ">ELEC SSB OPEN", status = 0},
    {DRindex = 105, name = "ELEC UTIL BUS L", status = 0},      --
    {DRindex = 106, name = "ELEC UTIL BUS R", status = 0},      --
    {DRindex = 107, name = ">ELT ON", status = 0},
    {DRindex = 108, name = ">EMER LIGHTS", status = 0},
    {DRindex = 109, name = "ENG IGNITION", status = 0},
    {DRindex = 110, name = ">ENG 1 CONTROL", status = 0},
    {DRindex = 111, name = ">ENG 2 CONTROL", status = 0},
    {DRindex = 112, name = ">ENG 3 CONTROL", status = 0},
    {DRindex = 113, name = ">ENG 4 CONTROL", status = 0},
    {DRindex = 114, name = "ENG 1 FUEL FILT", status = 0},      --
    {DRindex = 115, name = "ENG 2 FUEL FILT", status = 0},      --
    {DRindex = 116, name = "ENG 3 FUEL FILT", status = 0},      --
    {DRindex = 117, name = "ENG 4 FUEL FILT", status = 0},      --
    {DRindex = 118, name = "ENG 1 OIL TEMP", status = 0},       --
    {DRindex = 119, name = "ENG 2 OIL TEMP", status = 0},       --
    {DRindex = 120, name = "ENG 3 OIL TEMP", status = 0},       --
    {DRindex = 121, name = "ENG 4 OIL TEMP", status = 0},       --
    {DRindex = 122, name = "ENG 1 REV LIMTD", status = 0},
    {DRindex = 123, name = "ENG 2 REV LIMTD", status = 0},
    {DRindex = 124, name = "ENG 3 REV LIMTD", status = 0},
    {DRindex = 125, name = "ENG 4 REV LIMTD", status = 0},
    {DRindex = 126, name = "ENG 1 REVERSER", status = 0},       --
    {DRindex = 127, name = "ENG 2 REVERSER", status = 0},       --
    {DRindex = 128, name = "ENG 3 REVERSER", status = 0},       --
    {DRindex = 129, name = "ENG 4 REVERSER", status = 0},       --
    {DRindex = 130, name = ">ENG 1 REVERSER", status = 0},
    {DRindex = 131, name = ">ENG 2 REVERSER", status = 0},
    {DRindex = 132, name = ">ENG 3 REVERSER", status = 0},
    {DRindex = 133, name = ">ENG 4 REVERSER", status = 0},
    {DRindex = 134, name = ">ENG 1 RPM LIM", status = 0},       --
    {DRindex = 135, name = ">ENG 2 RPM LIM", status = 0},       --
    {DRindex = 136, name = ">ENG 3 RPM LIM", status = 0},       --
    {DRindex = 137, name = ">ENG 4 RPM LIM", status = 0},       --
    {DRindex = 138, name = "ENG 1 START VLV", status = 0},
    {DRindex = 139, name = "ENG 2 START VLV", status = 0},
    {DRindex = 140, name = "ENG 3 START VLV", status = 0},
    {DRindex = 141, name = "ENG 4 START VLV", status = 0},
    {DRindex = 142, name = ">FLAP RELIEF", status = 0},
    {DRindex = 143, name = ">FLT CONT VLVS", status = 0},
    {DRindex = 144, name = "FMC LEFT", status = 0},
    {DRindex = 145, name = ">FMC MESSAGE", status = 0},
    {DRindex = 146, name = "FMC RIGHT", status = 0},
    {DRindex = 147, name = ">FMC STATUS", status = 0},
    {DRindex = 148, name = "FUEL IMBALANCE", status = 0},       --
    {DRindex = 149, name = "FUEL IMBAL 1-4", status = 0},       --
    {DRindex = 150, name = "FUEL IMBAL 2-3", status = 0},       --
    {DRindex = 151, name = ">FUEL JETT A", status = 0},
    {DRindex = 152, name = ">FUEL JETT B", status = 0},
    {DRindex = 153, name = ">FUEL OVD CTR L", status = 0},      --
    {DRindex = 154, name = ">FUEL OVD CTR R", status = 0},      --
    {DRindex = 155, name = "FUEL OVRD 2 AFT", status = 0},      --
    {DRindex = 156, name = "FUEL OVRD 3 AFT", status = 0},      --
    {DRindex = 157, name = "FUEL OVRD 2 FWD", status = 0},      --
    {DRindex = 158, name = "FUEL OVRD 3 FWD", status = 0},      --
    {DRindex = 159, name = ">FUEL PMP STB L", status = 0},      --
    {DRindex = 160, name = ">FUEL PMP STB R", status = 0},      --
    {DRindex = 161, name = "FUEL PUMP 1 AFT", status = 0},      --
    {DRindex = 162, name = "FUEL PUMP 2 AFT", status = 0},      --
    {DRindex = 163, name = "FUEL PUMP 3 AFT", status = 0},      --
    {DRindex = 164, name = "FUEL PUMP 4 AFT", status = 0},      --
    {DRindex = 165, name = "FUEL PUMP 1 FWD", status = 0},      --
    {DRindex = 166, name = "FUEL PUMP 2 FWD", status = 0},      --
    {DRindex = 167, name = "FUEL PUMP 3 FWD", status = 0},      --
    {DRindex = 168, name = "FUEL PUMP 4 FWD", status = 0},      --
    {DRindex = 169, name = "FUEL RES XFR 2", status = 0},
    {DRindex = 170, name = "FUEL RES XFR 3", status = 0},
    {DRindex = 171, name = ">FUEL TANK/ENG", status = 0},       --
    {DRindex = 172, name = "FUEL TEMP LOW", status = 0},       --
    {DRindex = 173, name = "FUEL TEMP SYS", status = 0},
    {DRindex = 174, name = ">FUEL WING ISOL", status = 0},
    {DRindex = 175, name = "FUEL X FEED 1", status = 0},
    {DRindex = 176, name = "FUEL X FEED 2", status = 0},
    {DRindex = 177, name = "FUEL X FEED 3", status = 0},
    {DRindex = 178, name = "FUEL X FEED 4", status = 0},
    {DRindex = 179, name = ">FUEL XFER 1+4", status = 0},       --
    {DRindex = 180, name = "GEAR DOOR", status = 0},
    {DRindex = 181, name = "GND PROX SYS", status = 0},
    {DRindex = 182, name = ">GPS", status = 0},
    {DRindex = 183, name = ">GPS LEFT", status = 0},
    {DRindex = 184, name = ">GPS RIGHT", status = 0},
    {DRindex = 185, name = ">HEADING", status = 0},
    {DRindex = 186, name = "HEAT L AOA", status = 0},           --
    {DRindex = 187, name = "HEAT L TAT", status = 0},
    {DRindex = 188, name = "HEAT P/S CAPT", status = 0},        --
    {DRindex = 189, name = "HEAT P/S F/O", status = 0},         --
    {DRindex = 190, name = "HEAT P/S L AUX", status = 0},
    {DRindex = 191, name = "HEAT P/S R AUX", status = 0},
    {DRindex = 192, name = "HEAT R AOA", status = 0},           --
    {DRindex = 193, name = "HEAT R TAT", status = 0},
    {DRindex = 194, name = "HEAT WINDOW L", status = 0},
    {DRindex = 195, name = "HEAT WINDOW R", status = 0},
    {DRindex = 196, name = ">HUMID DOOR 5", status = 0},
    {DRindex = 197, name = ">HUMID FLT DK", status = 0},
    {DRindex = 198, name = ">HUMID MAIN CAB", status = 0},
    {DRindex = 199, name = ">HUMID ZONE F", status = 0},
    {DRindex = 200, name = "HYD CONTROL 1", status = 0},
    {DRindex = 201, name = "HYD CONTROL 4", status = 0},
    {DRindex = 202, name = "HYD OVHT SYS 1", status = 0},
    {DRindex = 203, name = "HYD OVHT SYS 2", status = 0},
    {DRindex = 204, name = "HYD OVHT SYS 3", status = 0},
    {DRindex = 205, name = "HYD OVHT SYS 4", status = 0},
    {DRindex = 206, name = "HYD PRESS DEM 1", status = 0},
    {DRindex = 207, name = "HYD PRESS DEM 2", status = 0},
    {DRindex = 208, name = "HYD PRESS DEM 3", status = 0},
    {DRindex = 209, name = "HYD PRESS DEM 4", status = 0},
    {DRindex = 210, name = "HYD PRESS ENG 1", status = 0},
    {DRindex = 211, name = "HYD PRESS ENG 2", status = 0},
    {DRindex = 212, name = "HYD PRESS ENG 3", status = 0},
    {DRindex = 213, name = "HYD PRESS ENG 4", status = 0},
    {DRindex = 214, name = ">HYD QTY HALF 1", status = 0},
    {DRindex = 215, name = ">HYD QTY HALF 2", status = 0},
    {DRindex = 216, name = ">HYD QTY HALF 3", status = 0},
    {DRindex = 217, name = ">HYD QTY HALF 4", status = 0},
    {DRindex = 218, name = ">HYD QTY LOW 1", status = 0},       --
    {DRindex = 219, name = ">HYD QTY LOW 2", status = 0},       --
    {DRindex = 220, name = ">HYD QTY LOW 3", status = 0},       --
    {DRindex = 221, name = ">HYD QTY LOW 4", status = 0},       --
    {DRindex = 222, name = ">ICE DETECTORS", status = 0},
    {DRindex = 223, name = ">IDLE DISAGREE", status = 0},
    {DRindex = 224, name = ">IFF MODE 4", status = 0},
    {DRindex = 225, name = ">IRS AC CENTER", status = 0},
    {DRindex = 226, name = ">IRS AC LEFT", status = 0},
    {DRindex = 227, name = ">IRS AC RIGHT", status = 0},
    {DRindex = 228, name = "IRS CENTER", status = 0},
    {DRindex = 229, name = ">IRS DC CENTER", status = 0},
    {DRindex = 230, name = ">IRS DC LEFT", status = 0},
    {DRindex = 231, name = ">IRS DC RIGHT", status = 0},
    {DRindex = 232, name = "IRS LEFT", status = 0},
    {DRindex = 233, name = "IRS MOTION", status = 0},
    {DRindex = 234, name = "IRS RIGHT", status = 0},
    {DRindex = 235, name = ">JETT NOZ ON", status = 0},         --
    {DRindex = 236, name = ">JETT NOZ ON L", status = 0},       --
    {DRindex = 237, name = ">JETT NOZ ON R", status = 0},       --
    {DRindex = 238, name = ">JETT NOZZLE L", status = 0},
    {DRindex = 239, name = ">JETT NOZZLE R", status = 0},
    {DRindex = 240, name = "LANDING ALT", status = 0},
    {DRindex = 241, name = ">LE FLAPS DIS", status = 0},
    {DRindex = 242, name = "NAI VALVE 1", status = 0},
    {DRindex = 243, name = "NAI VALVE 2", status = 0},
    {DRindex = 244, name = "NAI VALVE 3", status = 0},
    {DRindex = 245, name = "NAI VALVE 4", status = 0},
    {DRindex = 246, name = ">NO AUTOLAND", status = 0},
    {DRindex = 247, name = ">NO ICING", status = 0},
    {DRindex = 248, name = ">NO LAND 3", status = 0},
    {DRindex = 249, name = "OUTFLOW VLV L", status = 0},
    {DRindex = 250, name = "OUTFLOW VLV R", status = 0},
    {DRindex = 251, name = "PACK CONTROL", status = 0},
    {DRindex = 252, name = "PACK 1", status = 0},
    {DRindex = 253, name = "PACK 2", status = 0},
    {DRindex = 254, name = "PACK 3", status = 0},
    {DRindex = 255, name = ">PASS OXY LOW", status = 0},
    {DRindex = 256, name = "PASS OXYGEN ON", status = 0},
    {DRindex = 257, name = ">PILOT RESPONSE", status = 0},
    {DRindex = 258, name = "PRESS RELIEF", status = 0},
    {DRindex = 259, name = ">PVD SYS CAPT", status = 0},
    {DRindex = 260, name = ">PVD SYS F/O", status = 0},
    {DRindex = 261, name = "RUD RATIO DUAL", status = 0},
    {DRindex = 262, name = "RUD RATIO SNGL", status = 0},
    {DRindex = 263, name = ">SCAV PUMP ON", status = 0},
    {DRindex = 264, name = ">SMOKE LAVATORY", status = 0},
    {DRindex = 265, name = ">SMOKE LAV/COMP", status = 0},
    {DRindex = 266, name = ">SNGL SOURCE RA", status = 0},
    {DRindex = 267, name = ">SOURCE SEL ADC", status = 0},
    {DRindex = 268, name = ">SOURCE SEL EIU", status = 0},
    {DRindex = 269, name = ">SOURCE SEL F/D", status = 0},
    {DRindex = 270, name = ">SOURCE SEL IRS", status = 0},
    {DRindex = 271, name = ">SOURCE SEL NAV", status = 0},
    {DRindex = 272, name = "SPEEDBRAKE AUTO", status = 0},
    {DRindex = 273, name = ">STAB GREENBAND", status = 0},
    {DRindex = 274, name = ">STAB TRIM 2", status = 0},
    {DRindex = 275, name = ">STAB TRIM 3", status = 0},
    {DRindex = 276, name = ">STBY BUS APU", status = 0},
    {DRindex = 277, name = ">STBY BUS MAIN", status = 0},
    {DRindex = 278, name = ">STBY POWER OFF", status = 0},     -- 405 only (FCOM p.823): never set for the 109 and the 570 (2026-11-05 review 4)
    {DRindex = 279, name = ">TCAS OFF", status = 0},
    {DRindex = 280, name = ">TCAS RA CAPTAIN", status = 0},
    {DRindex = 281, name = ">TCAS RA F/O", status = 0},
    {DRindex = 282, name = ">TCAS SYSTEM", status = 0},
    {DRindex = 283, name = ">TEMP CARGO A/C", status = 0},
    {DRindex = 284, name = "TEMP CARGO HEAT", status = 0},
    {DRindex = 285, name = "TEMP DEV CGO HI", status = 0},
    {DRindex = 286, name = "TEMP DEV CGO LO", status = 0},
    {DRindex = 287, name = "TEMP ZONE", status = 0},
    {DRindex = 288, name = "TERR POS", status = 0},
    {DRindex = 289, name = ">TERR OVRD", status = 0},
    {DRindex = 290, name = ">TIRE PRESSURE", status = 0},
    {DRindex = 291, name = ">TRACK", status = 0},
    {DRindex = 292, name = ">TRANSPONDER L", status = 0},
    {DRindex = 293, name = ">TRANSPONDER R", status = 0},
    {DRindex = 294, name = ">TRIM AIR OFF", status = 0},
    {DRindex = 295, name = "UNABLE RNP", status = 0},
    {DRindex = 296, name = "WAI VALVE LEFT", status = 0},
    {DRindex = 297, name = "WAI VALVE RIGHT", status = 0},
    {DRindex = 298, name = "WINDSHEAR SYS", status = 0},
    {DRindex = 299, name = ">X FEED CONFIG", status = 0},       --
    {DRindex = 300, name = ">YAW DAMPER LWR", status = 0},      --
    {DRindex = 301, name = ">YAW DAMPER UPR", status = 0},      --
    {DRindex = 302, name = ">FUEL LOW CTR L", status = 0},      --
    {DRindex = 303, name = ">FUEL LOW CTR R", status = 0},      --
    {DRindex = 304, name = ">AUTOSTART OFF", status = 0},       -- FCOM p.899 (2-3)
    {DRindex = 305, name = "ENG 1 FUEL VLV", status = 0},       -- FCOM p.900 (2-3)
    {DRindex = 306, name = "ENG 2 FUEL VLV", status = 0},
    {DRindex = 307, name = "ENG 3 FUEL VLV", status = 0},
    {DRindex = 308, name = "ENG 4 FUEL VLV", status = 0},
    {DRindex = 309, name = "ENG 1 LOW IDLE", status = 0},       -- FCOM p.900 (2-3)
    {DRindex = 310, name = "ENG 2 LOW IDLE", status = 0},
    {DRindex = 311, name = "ENG 3 LOW IDLE", status = 0},
    {DRindex = 312, name = "ENG 4 LOW IDLE", status = 0},
    {DRindex = 313, name = "ENG 1 EEC MODE", status = 0},       -- FCOM p.899 (2-3)
    {DRindex = 314, name = "ENG 2 EEC MODE", status = 0},
    {DRindex = 315, name = "ENG 3 EEC MODE", status = 0},
    {DRindex = 316, name = "ENG 4 EEC MODE", status = 0},
    {DRindex = 317, name = "ENG 1 OIL PRESS", status = 0},      -- FCOM p.901 (2-3)
    {DRindex = 318, name = "ENG 2 OIL PRESS", status = 0},
    {DRindex = 319, name = "ENG 3 OIL PRESS", status = 0},
    {DRindex = 320, name = "ENG 4 OIL PRESS", status = 0},
    {DRindex = 321, name = ">BTL LO R ENG A", status = 0},     -- ATA26_28 p.78 (3-4)
    {DRindex = 322, name = ">BTL LO R ENG B", status = 0},
    {DRindex = 323, name = ">ENG CONTROLS", status = 0},       -- FCOM p.899 (2026-11-04: the EEC failures)
    {DRindex = 324, name = "ENG 1 OIL FILT", status = 0},      -- ATA70_80 p.522, FCOM p.891 (2026-11-04)
    {DRindex = 325, name = "ENG 2 OIL FILT", status = 0},
    {DRindex = 326, name = "ENG 3 OIL FILT", status = 0},
    {DRindex = 327, name = "ENG 4 OIL FILT", status = 0},
    {DRindex = 328, name = "RADIO TRANSMIT", status = 0}       -- FCOM p.775, the 570's: the GE airplane's (2026-12-19, WARN-08)
}

B747_CASmemoMsg   = {
    {DRindex = 0, name = "ACARS MESSAGE", status = 0},
    {DRindex = 1, name = "APU RUNNING", status = 0},            --
    {DRindex = 2, name = "AUTOBRAKES 1", status = 0},           --
    {DRindex = 3, name = "AUTOBRAKES 2", status = 0},           --
    {DRindex = 4, name = "AUTOBRAKES 3", status = 0},           --
    {DRindex = 5, name = "AUTOBRAKES 4", status = 0},           --
    {DRindex = 6, name = "AUTOBRAKES MAX", status = 0},
    {DRindex = 7, name = "AUTOBRAKES RTO", status = 0},         --
    {DRindex = 8, name = "CON IGNITION ON", status = 0},        --
    {DRindex = 9, name = "DOORS AUTO", status = 0},
    {DRindex = 10, name = "DOORS AUTO/MAN", status = 0},
    {DRindex = 11, name = "DOORS MANUAL", status = 0},
    {DRindex = 12, name = "HF DATA OFF", status = 0},
    {DRindex = 13, name = "HIGH ALT LDG", status = 0},
    {DRindex = 14, name = "IRS ALIGN MODE L", status = 0},
    {DRindex = 15, name = "IRS ALIGN MODE C", status = 0},
    {DRindex = 16, name = "IRS ALIGN MODE R", status = 0},
    {DRindex = 17, name = "NO SMOKING ON", status = 0},         --
    {DRindex = 18, name = "PACK 1 OFF", status = 0},            --
    {DRindex = 19, name = "PACK 2 OFF", status = 0},            --
    {DRindex = 20, name = "PACK 3 OFF", status = 0},            --
    {DRindex = 21, name = "PACKS 1 + 2 OFF", status = 0},       --
    {DRindex = 22, name = "PACKS 1 + 3 OFF", status = 0},       --
    {DRindex = 23, name = "PACKS 2 + 3 OFF", status = 0},       --
    {DRindex = 24, name = "PACKS HIGH FLOW", status = 0},	--
    {DRindex = 25, name = "PACKS OFF", status = 0},             --
    {DRindex = 26, name = "PARK BRAKE SET", status = 0},        --
    {DRindex = 27, name = "PASS SIGNS ON", status = 0},
    {DRindex = 28, name = "PRINTER MESSAGE", status = 0},
    {DRindex = 29, name = "PVD BOTH ON", status = 0},
    {DRindex = 30, name = "PVD CAPT ON", status = 0},
    {DRindex = 31, name = "PVD F/O ON", status = 0},
    {DRindex = 32, name = "SATCOM MESSAGE", status = 0},
    {DRindex = 33, name = "SEATBELTS ON", status = 0},
    {DRindex = 34, name = "STBY IGNITION ON", status = 0},
    {DRindex = 35, name = "STROBE LIGHT OFF", status = 0},
    {DRindex = 36, name = "THERAP OXYGEN ON", status = 0},
    {DRindex = 37, name = "VHF DATA OFF", status = 0},
    {DRindex = 38, name = "VMO GEAR DOWN", status = 0},
    {DRindex = 39, name = "VMO SPARE ENGINE", status = 0},
    {DRindex = 40, name = "ACARS NO COMM", status = 0},
    {DRindex = 41, name = "ACARS CALL", status = 0},
    -- (2026-11-05 review 3) ACARS VOICE its own slot (before, 41 with ACARS
    -- CALL), PRINTER MESSAGE once (28; before, also 42); this table and the
    -- init script's the same (B747.87.warning.lua)
    {DRindex = 42, name = "ACARS VOICE", status = 0},
    {DRindex = 43, name = "ACARS ALERT", status = 0},
    {DRindex = 44, name = "ACARS VOICE BUSY", status = 0},
    {DRindex = 45, name = "SPEEDBRAKE ARMED", status = 0},
    {DRindex = 46, name = "ATC MESSAGE", status = 0},          -- (6-1/6-2 step 12d1) 405, 570: an unread ATC uplink (FCOM p.776)
}

-- STATUS messages, on the secondary EICAS STATUS page (FCOM p.1545, p.1549).
-- FCOM has no list (they are in the DDG); these come from the maintenance
-- manuals. The systems raise them in laminar/B747/CAS/status_status[DRindex].
-- (N19-WARN-03) latch: the class of a message the EIUs latch in their
-- non-volatile memory until the CMC's ERASE (NVM in the air or on the
-- ground, NVM-A in the air, NVM-G on the ground: LH_MAN p.52, p.78), given
-- only where a source says it latches in the EIUs; the others go with their
-- condition (B747.87.status_nvm_model.lua; notes/ATA-31-warning.md §13).
-- The CMC's PRESENT LEG FAULTS page lists the latchable ones by slot and
-- name (B744.fms.pages.cmc.lua: keep the two the same)
local B747_CASstatusMsg = {
    {DRindex = 0, name = "HYD PRESS ENG 1"},      -- ATA29_32 p.137
    {DRindex = 1, name = "HYD PRESS ENG 2"},
    {DRindex = 2, name = "HYD PRESS ENG 3"},
    {DRindex = 3, name = "HYD PRESS ENG 4"},
    {DRindex = 4, name = "HYD PRESS DEM 1"},
    {DRindex = 5, name = "HYD PRESS DEM 2"},
    {DRindex = 6, name = "HYD PRESS DEM 3"},
    {DRindex = 7, name = "HYD PRESS DEM 4"},
    {DRindex = 8, name = "HYD OVHT SYS 1", latch = "NVM-A"},   -- in NVM in the air (ATA29_32 p.100)
    {DRindex = 9, name = "HYD OVHT SYS 2", latch = "NVM-A"},
    {DRindex = 10, name = "HYD OVHT SYS 3", latch = "NVM-A"},
    {DRindex = 11, name = "HYD OVHT SYS 4", latch = "NVM-A"},
    {DRindex = 12, name = "HYD RSVR PRESS 1"},
    {DRindex = 13, name = "HYD RSVR PRESS 2"},
    {DRindex = 14, name = "HYD RSVR PRESS 3"},
    {DRindex = 15, name = "HYD RSVR PRESS 4"},
    {DRindex = 16, name = "HYDIM 1"},
    {DRindex = 17, name = "HYDIM 2"},
    {DRindex = 18, name = "HYDIM 3"},
    {DRindex = 19, name = "HYDIM 4"},
    {DRindex = 20, name = "BLEED ASCTU A"},       -- ATA30_32_35_36 p.16
    {DRindex = 21, name = "BLEED ASCTU B"},
    {DRindex = 22, name = "BLEED ISLN L"},        -- ATA30_32_35_36 p.24
    {DRindex = 23, name = "BLEED ISLN R"},
    {DRindex = 24, name = "BLEED ISLN APU"},
    {DRindex = 25, name = "DRIVE DISC 1", latch = "NVM"},  -- LH24 p.64 (stored in the EIUs; class not named: estimate)
    {DRindex = 26, name = "DRIVE DISC 2", latch = "NVM"},
    {DRindex = 27, name = "DRIVE DISC 3", latch = "NVM"},
    {DRindex = 28, name = "DRIVE DISC 4", latch = "NVM"},
    {DRindex = 29, name = "CABIN ALT AUTO A"},    -- ATA21 p.454
    {DRindex = 30, name = "CABIN ALT AUTO B"},
    {DRindex = 31, name = "OUTFLOW VLV L"},       -- ATA21 p.444
    {DRindex = 32, name = "OUTFLOW VLV R"},
    {DRindex = 33, name = "UPR PRESS RELIEF"},    -- ATA21 p.470
    {DRindex = 34, name = "LWR PRESS RELIEF"},
    {DRindex = 35, name = "CPCS AIR/GND"},        -- ATA21 p.454
    {DRindex = 36, name = "ZONE TEMP"},           -- ATA21 p.350
    {DRindex = 37, name = "ICE DETECTOR L"},      -- ATA30_32_35_36 p.164
    {DRindex = 38, name = "ICE DETECTOR R"},
    {DRindex = 39, name = "PASS OXYGEN ON"},      -- ATA30_32_35_36 p.376
    {DRindex = 40, name = "ENG 1 FIRE LP A"},     -- ATA26_28 p.46 (3-4)
    {DRindex = 41, name = "ENG 1 FIRE LP B"},
    {DRindex = 42, name = "ENG 2 FIRE LP A"},
    {DRindex = 43, name = "ENG 2 FIRE LP B"},
    {DRindex = 44, name = "ENG 3 FIRE LP A"},
    {DRindex = 45, name = "ENG 3 FIRE LP B"},
    {DRindex = 46, name = "ENG 4 FIRE LP A"},
    {DRindex = 47, name = "ENG 4 FIRE LP B"},
    {DRindex = 48, name = "ENG 1 OVHT LP A"},     -- ATA26_28 p.34
    {DRindex = 49, name = "ENG 1 OVHT LP B"},
    {DRindex = 50, name = "ENG 2 OVHT LP A"},
    {DRindex = 51, name = "ENG 2 OVHT LP B"},
    {DRindex = 52, name = "ENG 3 OVHT LP A"},
    {DRindex = 53, name = "ENG 3 OVHT LP B"},
    {DRindex = 54, name = "ENG 4 OVHT LP A"},
    {DRindex = 55, name = "ENG 4 OVHT LP B"},
    {DRindex = 56, name = "APU FIRE LOOP A"},     -- ATA26_28 p.102
    {DRindex = 57, name = "APU FIRE LOOP B"},
    {DRindex = 58, name = "FIRE/OVHT SYS"},       -- ATA26_28 p.34
    {DRindex = 59, name = "BTL LOW L ENG A"},     -- ATA26_28 p.78
    {DRindex = 60, name = "BTL LOW L ENG B"},
    {DRindex = 61, name = "BTL LOW R ENG A"},
    {DRindex = 62, name = "BTL LOW R ENG B"},
    {DRindex = 63, name = "BOTTLE LOW APU"},      -- ATA26_28 p.130
    {DRindex = 64, name = "FWD CARGO 1 LP A"},    -- ATA26_28 p.164 (3-4 step 2)
    {DRindex = 65, name = "FWD CARGO 1 LP B"},
    {DRindex = 66, name = "FWD CARGO 2 LP A"},
    {DRindex = 67, name = "FWD CARGO 2 LP B"},
    {DRindex = 68, name = "AFT CARGO 3 LP A"},
    {DRindex = 69, name = "AFT CARGO 3 LP B"},
    {DRindex = 70, name = "AFT CARGO 4 LP A"},
    {DRindex = 71, name = "AFT CARGO 4 LP B"},
    {DRindex = 72, name = "CARGO DET FWD"},
    {DRindex = 73, name = "CARGO DET AFT"},
    {DRindex = 74, name = "CARGO DET AIR"},
    {DRindex = 75, name = "BTL LOW CARGO A"},     -- ATA26_28 p.194
    {DRindex = 76, name = "BTL LOW CARGO B"},
    {DRindex = 77, name = "BTL LOW CARGO C"},
    {DRindex = 78, name = "BTL LOW CARGO D"},
    {DRindex = 79, name = "BLD DUCT LEAK L"},     -- ATA26_28 p.286
    {DRindex = 80, name = "BLD DUCT LEAK R"},
    {DRindex = 81, name = "TE FLAPS"},            -- ATA27 p.284, p.337 (4-1)
    {DRindex = 82, name = "LE SINGLE DRIVE"},     -- ATA27 p.411
    {DRindex = 83, name = "LE MULT DRIVE"},
    {DRindex = 84, name = "FLAP CONTROL L"},      -- ATA27 p.337
    {DRindex = 85, name = "FLAP CONTROL C"},
    {DRindex = 86, name = "FLAP CONTROL R"},
    {DRindex = 87, name = "FLAP LOAD RELIEF"},
    {DRindex = 88, name = "AILERON LOCKOUT"},     -- ATA27 p.133 (4-1 step 2a)
    {DRindex = 89, name = "RUDDER RATIO"},        -- ATA27 p.685
    {DRindex = 90, name = "STAB TRIM"},           -- ATA27 p.523 (4-1 step 2b)
    {DRindex = 91, name = "STAB TRIM UNSCHD"},
    {DRindex = 92, name = "STAB AUTO TRIM"},
    {DRindex = 93, name = "STAB SPEED TRIM"},     -- ATA27 p.486, p.523 (4-1 step 2c)
    {DRindex = 94, name = "SPEEDBRAKE AUTO"},     -- ATA27 p.184, p.205 (4-1 step 3)
    {DRindex = 95, name = "BODY GR STRG SYS", latch = "NVM"},  -- ATA29_32 p.626, p.630 (4-2 step 4); in NVM, class not named (estimate)
    {DRindex = 96, name = "PEDAL STEERING"},      -- ATA29_32 p.600
    {DRindex = 97, name = "BRAKE TEMP SYS"},      -- ATA29_32 p.428 (4-2 step 5)
    {DRindex = 98, name = "TIRE PRESS SYS"},      -- ATA29_32 p.376
    {DRindex = 99, name = "FLAP SYS MONITOR"},    -- ATA27 p.320 (FCTL-12)
    {DRindex = 100, name = "ELEC DRIVE 1"},       -- LH24 p.72-73 (2026-11-04: the electrical failures)
    {DRindex = 101, name = "ELEC DRIVE 2"},
    {DRindex = 102, name = "ELEC DRIVE 3"},
    {DRindex = 103, name = "ELEC DRIVE 4"},
    {DRindex = 104, name = "BAT CHARGER MAIN"},   -- LH24 p.196
    {DRindex = 105, name = "BAT CHARGER APU"},
    {DRindex = 106, name = "ELEC TR UNIT"},       -- LH24 p.184
    {DRindex = 107, name = "BLEED HP ENG 1"},     -- ATA30_32_35_36 p.58 (2026-11-04: the bleed air failures)
    {DRindex = 108, name = "BLEED HP ENG 2"},
    {DRindex = 109, name = "BLEED HP ENG 3"},
    {DRindex = 110, name = "BLEED HP ENG 4"},
    {DRindex = 111, name = "BLEED OVPRESS 1"},    -- ATA30_32_35_36 p.72
    {DRindex = 112, name = "BLEED OVPRESS 2"},
    {DRindex = 113, name = "BLEED OVPRESS 3"},
    {DRindex = 114, name = "BLEED OVPRESS 4"},
    {DRindex = 115, name = "BLEED PRV ENG 1"},    -- ATA30_32_35_36 p.72
    {DRindex = 116, name = "BLEED PRV ENG 2"},
    {DRindex = 117, name = "BLEED PRV ENG 3"},
    {DRindex = 118, name = "BLEED PRV ENG 4"},
    {DRindex = 119, name = "BLEED 1 OVHT"},       -- ATA30_32_35_36 p.90
    {DRindex = 120, name = "BLEED 2 OVHT"},
    {DRindex = 121, name = "BLEED 3 OVHT"},
    {DRindex = 122, name = "BLEED 4 OVHT"},
    {DRindex = 123, name = "PACK 1"},             -- ATA21 p.102 (2026-11-04: the air conditioning failures)
    {DRindex = 124, name = "PACK 2"},
    {DRindex = 125, name = "PACK 3"},
    {DRindex = 126, name = "PACK CONTROL A"},
    {DRindex = 127, name = "PACK CONTROL B"},
    {DRindex = 128, name = "RECIRC FAN UPR L"},   -- ATA21 p.144
    {DRindex = 129, name = "RECIRC FAN UPR R"},
    {DRindex = 130, name = "RECIRC FAN LWR L"},
    {DRindex = 131, name = "RECIRC FAN LWR R"},
    {DRindex = 132, name = "EE CLNG SUP FAN"},    -- ATA21 p.528
    {DRindex = 133, name = "EE CLNG EXH FAN"},    -- ATA21 p.530
    {DRindex = 134, name = "EQUIPMENT TEMP"},     -- ATA21 p.578
    {DRindex = 135, name = "EQUIP LOW FLOW"},
    {DRindex = 136, name = "FLT DK LOW FLOW"},
    {DRindex = 137, name = "EQUIPMENT SMOKE"},
    {DRindex = 138, name = "E/E CLNG CARD"},      -- ATA21 p.510
    {DRindex = 139, name = "A/G DISAGREE"},       -- ATA29_32 p.338, p.341 (2026-11-04: the gear failures)
    {DRindex = 140, name = "GEAR MONITOR"},       -- ATA29_32 p.666
    {DRindex = 141, name = "GEAR TILT"},          -- ATA29_32 p.341
    {DRindex = 142, name = "ENG 1 OIL FILT"},     -- ATA70_80 p.522 (2026-11-04)
    {DRindex = 143, name = "ENG 2 OIL FILT"},
    {DRindex = 144, name = "ENG 3 OIL FILT"},
    {DRindex = 145, name = "ENG 4 OIL FILT"},
    {DRindex = 146, name = "CONFIG WARN SY"},     -- ATA31 p.270 (2026-11-04: the failure window)
    {DRindex = 147, name = "STAB GREENBAND"},     -- ATA31 p.202, p.270
    {DRindex = 148, name = "G/S ANTENNA L"},      -- ATA34_1 p.478 (2026-11-04: the failure window)
    {DRindex = 149, name = "G/S ANTENNA C"},
    {DRindex = 150, name = "G/S ANTENNA R"},
    {DRindex = 151, name = "LOC ANTENNA L"},
    {DRindex = 152, name = "LOC ANTENNA C"},
    {DRindex = 153, name = "LOC ANTENNA R"},
    -- (N19-WARN-04, -05; notes/ATA-31-warning.md §20)
    {DRindex = 154, name = "ALT ALERT SYS"},      -- ATA34_1 p.194, p.196; LH_MAN p.49 (34 16 02 00)
    {DRindex = 155, name = "ELEC GEN SYS 1"},     -- LH_MAN p.76 (3 and 4: 24 11 25 00, 27 00; 1 and 2 by them)
    {DRindex = 156, name = "ELEC GEN SYS 2"},
    {DRindex = 157, name = "ELEC GEN SYS 3"},
    {DRindex = 158, name = "ELEC GEN SYS 4"},
    {DRindex = 159, name = "ELEC IDG 1 VALVE", latch = "NVM-A"},  -- LH_MAN p.76, p.82 (24 11 29 00 - 32 00; NVM-A given for IDG 2's, the others by it)
    {DRindex = 160, name = "ELEC IDG 2 VALVE", latch = "NVM-A"},
    {DRindex = 161, name = "ELEC IDG 3 VALVE", latch = "NVM-A"},
    {DRindex = 162, name = "ELEC IDG 4 VALVE", latch = "NVM-A"},
    {DRindex = 163, name = "RADIO ALT LEFT"},     -- LH_MAN p.57 (34 33 02 00)
    {DRindex = 164, name = "RADIO ALT CENTER"},   -- LH_MAN p.57 (34 33 01 00)
    {DRindex = 165, name = "RADIO ALT RIGHT"},    -- by the left and center (estimate)
    {DRindex = 166, name = "NO LAND 3"},          -- ATA22 p.216; LH_MAN p.53 (22 10 82 00)
    {DRindex = 167, name = "NO AUTOLAND"},        -- ATA22 p.216
    {DRindex = 168, name = "ENG 1 REVERSER"},     -- PW_PPM p.614-615 (P&W: 15 s), ATA70_80 p.473 (CF6: 2 s); the engines' reverser model sets them (N19-ENG-19: B747.40.xt.reverser.lua's STS_REVERSER = 168)
    {DRindex = 169, name = "ENG 2 REVERSER"},
    {DRindex = 170, name = "ENG 3 REVERSER"},
    {DRindex = 171, name = "ENG 4 REVERSER"},
}





--*************************************************************************************--
--** 					            GLOBAL VARIABLES                				 **--
--*************************************************************************************--



--*************************************************************************************--
--** 					            LOCAL VARIABLES                 				 **--
--*************************************************************************************--




--*************************************************************************************--
--** 				                X-PLANE DATAREFS            			    	 **--
--*************************************************************************************--
-- EIU power: left EIU on the main standby bus, centre on the CAPT transfer bus,
-- right on the F/O transfer bus (FCOM p.800, p.804; the electrical model)
B747DR_warning_elec_stby_main     = find_dataref("laminar/B747/electrical/bus/stby_main")
B747DR_warning_elec_xfr_capt      = find_dataref("laminar/B747/electrical/bus/xfr_capt")
B747DR_warning_elec_xfr_fo        = find_dataref("laminar/B747/electrical/bus/xfr_fo")
-- (2026-12-19, WARN-22) the MAWEA's two power supplies, on the AC standby
-- (main standby) bus and the F/O instrument transfer bus, either keeping all
-- its functions; the aural warning speakers' amplifiers on 28 V DC, the
-- captain's on the main battery bus, the F/O's on DC bus 1 (ATA31 p.100,
-- p.101, p.146; ATA27 p.704)
B747DR_warning_elec_bat_main      = find_dataref("laminar/B747/electrical/bus/bat_main")
B747DR_warning_elec_dc            = find_dataref("laminar/B747/electrical/bus/dc")

simDR_startup_running               = find_dataref("sim/operation/prefs/startup_running")
simDR_ind_airspeed_kts_pilot        = find_dataref("laminar/B747/gauges/indicators/airspeed_kts_pilot")




--*************************************************************************************--
--** 				              FIND CUSTOM DATAREFS             			    	 **--
--*************************************************************************************--

B747DR_airspeed_Vmc                 = find_dataref("laminar/B747/airspeed/Vmc")




--*************************************************************************************--
--** 				        CREATE READ-ONLY CUSTOM DATAREFS               	         **--
--*************************************************************************************--
simDR_esys1              = find_dataref("sim/operation/failures/rel_esys2")
B747DR_CAS_warning_status       = deferred_dataref("laminar/B747/CAS/warning_status", string.format("array[%s]", #B747_CASwarningMsg))
B747DR_CAS_caution_status       = deferred_dataref("laminar/B747/CAS/caution_status", string.format("array[%s]", #B747_CAScautionMsg))
B747DR_CAS_advisory_status      = deferred_dataref("laminar/B747/CAS/advisory_status", string.format("array[%s]", #B747_CASadvisoryMsg))
B747DR_CAS_memo_status          = deferred_dataref("laminar/B747/CAS/memo_status", string.format("array[%s]", #B747_CASmemoMsg))


B747DR_CAS_gen_warning_msg = {}
for i = 0, NUM_ALERT_MESSAGES do
    B747DR_CAS_gen_warning_msg[i] = deferred_dataref(string.format("laminar/B747/CAS/gen_warning_msg_%03d", i), "string")
end

B747DR_CAS_gen_caution_msg = {}
for i = 0, NUM_ALERT_MESSAGES do
    B747DR_CAS_gen_caution_msg[i] = deferred_dataref(string.format("laminar/B747/CAS/gen_caution_msg_%03d", i), "string")
end

B747DR_CAS_gen_advisory_msg = {}
for i = 0, NUM_ALERT_MESSAGES do
    B747DR_CAS_gen_advisory_msg[i] = deferred_dataref(string.format("laminar/B747/CAS/gen_advisory_msg_%03d", i), "string")
end

B747DR_CAS_gen_memo_msg = {}
for i = 0, NUM_ALERT_MESSAGES do
    B747DR_CAS_gen_memo_msg[i] = deferred_dataref(string.format("laminar/B747/CAS/gen_memo_msg_%03d", i), "string")
end


B747DR_CAS_status_status        = deferred_dataref("laminar/B747/CAS/status_status", "array[256]")  -- 256 since 2026-11-04 (the failures' STATUS messages)
B747DR_CAS_gen_status_msg = {}
for i = 0, NUM_ALERT_MESSAGES do
    B747DR_CAS_gen_status_msg[i] = deferred_dataref(string.format("laminar/B747/CAS/gen_status_msg_%03d", i), "string")
end
B747DR_CAS_status_cue_text      = deferred_dataref("laminar/B747/CAS/status_cue_text", "string")
B747DR_CAS_recall_ind           = deferred_dataref("laminar/B747/CAS/recall_ind", "number")
B747DR_CAS_sec_eng_exceed_cue   = deferred_dataref("laminar/B747/CAS/sec_eng_exceed_cue", "number")
B747DR_CAS_status_cue           = deferred_dataref("laminar/B747/CAS/status_cue", "number")
B747DR_CAS_msg_page             = deferred_dataref("laminar/B747/CAS/msg_page", "number")
B747DR_CAS_num_msg_pages        = deferred_dataref("laminar/B747/CAS/num_msg_pages", "number")
B747DR_CAS_caut_adv_display     = deferred_dataref("laminar/B747/CAS/caut_adv_display", "number")


B747DR_master_warning           = find_dataref("laminar/B747/warning/master_warning")
B747DR_warning_bell           	= deferred_dataref("laminar/B747/warning/warning_bell")
B747DR_warning_siren           	= deferred_dataref("laminar/B747/warning/warning_siren")
B747DR_warning_wailer           = deferred_dataref("laminar/B747/warning/warning_wailer")
B747DR_master_caution           = find_dataref("laminar/B747/warning/master_caution")
B747DR_master_caution_audio     = find_dataref("laminar/B747/warning/master_caution_audio")
B747DR_fire_ovht_button_pos     = deferred_dataref("laminar/B747/fire/fire_ovht/button_pos", "number")
B747DR_engine_fire              = find_dataref("sim/cockpit2/annunciators/engine_fire")
B747DR_apu_fire                 = find_dataref("sim/operation/failures/rel_apu_fire")
B747DR_init_warning_CD          = deferred_dataref("laminar/B747/warning/init_CD", "number")

-- the crew alerting model and its glue, after the tables and the bindings.
-- The tables are locals of this file; the glue gets them here (a table with
-- a metatable is kept as it is in XTLua's namespace: ARCHITECTURE.md §9a).
B747_alert_messages = setmetatable({warning = B747_CASwarningMsg, caution = B747_CAScautionMsg,
    advisory = B747_CASadvisoryMsg, memo = B747_CASmemoMsg, status = B747_CASstatusMsg}, {})
dofile("B747.87.xt.alerts.lua")


--*************************************************************************************--
--** 				       READ-WRITE CUSTOM DATAREF HANDLERS     	        	     **--
--*************************************************************************************--



--*************************************************************************************--
--** 				       CREATE READ-WRITE CUSTOM DATAREFS                         **--
--*************************************************************************************--



--*************************************************************************************--
--** 				             X-PLANE COMMAND HANDLERS               	    	 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				                 X-PLANE COMMANDS                   	    	 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				              CUSTOM COMMAND HANDLERS            			     **--
--*************************************************************************************--

function B747_ai_warning_quick_start_CMDhandler(phase, duration)
    if phase == 0 then
		B747_set_warning_all_modes()
		B747_set_warning_CD()
		B747_set_warning_ER()	
	end 	
end	




--*************************************************************************************--
--** 				              CREATE CUSTOM COMMANDS              			     **--
--*************************************************************************************--

-- AI
B747CMD_ai_warning_quick_start			= deferred_command("laminar/B747/ai/warning_quick_start", "number", B747_ai_warning_quick_start_CMDhandler)



--*************************************************************************************--
--** 					            OBJECT CONSTRUCTORS         		    		 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				               CREATE SYSTEM OBJECTS            				 **--
--*************************************************************************************--



--*************************************************************************************--
--** 				                  SYSTEM FUNCTIONS           	    			 **--
--*************************************************************************************--

----- RESCALE FLOAT AND CLAMP TO OUTER LIMITS -------------------------------------------
function B747_rescale(in1, out1, in2, out2, x)

    if x < in1 then return out1 end
    if x > in2 then return out2 end
    return out1 + (out2 - out1) * (x - in1) / (in2 - in1)

end




----- TERNARY CONDITIONAL ---------------------------------------------------------------
function B747_ternary(condition, ifTrue, ifFalse)
    if condition then return ifTrue else return ifFalse end
end


local powered = false








----- EICAS MESSAGES --------------------------------------------------------------------
function B747_warnings_EICAS_msg()



end







----- MONITOR AI FOR AUTO-BOARD CALL ----------------------------------------------------
function B747_warning_monitor_AI()

    if B747DR_init_warning_CD == 1 then
        B747_set_warning_all_modes()
        B747_set_warning_CD()
        B747DR_init_warning_CD = 2
    end

end





----- SET STATE FOR ALL MODES -----------------------------------------------------------
function B747_set_warning_all_modes()

    B747DR_init_warning_CD = 0
    B747DR_CAS_msg_page = 1
    B747DR_CAS_caut_adv_display = 1
    B747_alerts_reset()

end





----- SET STATE TO COLD & DARK ----------------------------------------------------------
function B747_set_warning_CD()



end





----- SET STATE TO ENGINES RUNNING ------------------------------------------------------
function B747_set_warning_ER()
    -- (WARN-23) the NO SMOKING and SEAT BELTS selectors are the safety
    -- module's (B747_set_safety_ER sets them to AUTO); the assignments here
    -- went to globals this module never bound
end






----- FLIGHT START ----------------------------------------------------------------------
function B747_flight_start_warning()

    -- ALL MODES ------------------------------------------------------------------------
    B747_set_warning_all_modes()


    -- COLD & DARK ----------------------------------------------------------------------
    if simDR_startup_running == 0 then

        B747_set_warning_CD()


    -- ENGINES RUNNING ------------------------------------------------------------------
    elseif simDR_startup_running == 1 then

		B747_set_warning_ER()

    end

end







--*************************************************************************************--
--** 				                  EVENT CALLBACKS           	    			 **--
--*************************************************************************************--

--function aircraft_load() end

--function aircraft_unload() end
simDRTime=find_dataref("sim/time/total_running_time_sec")
local lastUpdate=0;
function flight_start()
    lastUpdate=simDRTime
    B747_flight_start_warning()
    -- (N19-WARN-03) a new X-Plane flight: the EIUs' latched STATUS messages
    -- go (estimate: the sim's new airplane; on the aircraft nothing but the
    -- CMC's ERASE clears them). The auto board and the quick start keep them
    B747_status_nvm_reset()

end

--function flight_crash() end

--function before_physics() end
debug_warning     = deferred_dataref("laminar/B747/debug/warning", "number")
function after_physics()
  if debug_warning>0 then return end
    -- (2026-11-13; the 2026-11-12 review SM-1, 案 14) the auto board's cold
    -- and dark flag answered with or without power: step 1 puts the airplane
    -- cold and dark, the EIUs lose their power in the same frame and the
    -- flag waited unanswered until the step timed out (AUTO-BOARD SEQUENCE
    -- ABORTED: X-Plane s305). Before, only with the EIUs powered
    B747_warning_monitor_AI()
    local diff=simDRTime-lastUpdate
    local eiu_power = B747DR_warning_elec_stby_main == 1 or B747DR_warning_elec_xfr_capt == 1 or B747DR_warning_elec_xfr_fo == 1
    if not eiu_power or simDR_esys1==6 then
      powered = false
      B747_alerts_off()

      lastUpdate=simDRTime
    elseif powered == true then
      -- (WARN-22) the master WARNING lights and the aurals are the MAWEA's
      -- (master monitor cards, aural synthesizer cards), heard through a
      -- powered speaker; the messages and master CAUTION stay the EIUs'
      local mawea = B747DR_warning_elec_stby_main == 1 or B747DR_warning_elec_xfr_fo == 1
      local speakers = B747DR_warning_elec_bat_main == 1 or B747DR_warning_elec_dc[0] == 1
      B747_alerts(mawea, speakers)

      B747_warnings_EICAS_msg()

      lastUpdate=simDRTime
    else
      -- the EIUs start 4 s after the power comes (estimate: the old value)
      B747_alerts_off()
      if diff>4 then
        powered = true
        lastUpdate=simDRTime
      end
    end
end

--function after_replay() end



