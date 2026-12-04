-- Run from the repository root with LuaJIT: luajit tests/elec/elec_module_test.lua
-- The electrical module as XTLua runs it (tests/lib/xtlua.lua): the panel and
-- engine datarefs in, the bus, breaker, light, EICAS and X-Plane datarefs
-- out, through the glue (B747.03.xt.elec_buses.lua). The model's behaviour
-- itself is tested in elec_model_test.lua; this checks the wiring and the
-- names other parts of the aircraft read (docs/overhaul/notes/ATA-24.md §6).
local T = dofile("tests/lib/check.lua")("elec_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.03.xt.electrical/B747.03.xt.electrical.lua")
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("sim/operation/prefs/startup_running", 0)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local SW = "laminar/B747/button_switch/position"
local CAUTION = "laminar/B747/CAS/caution_status"
local ADVISORY = "laminar/B747/CAS/advisory_status"

-- the first frame runs the module's cold-and-dark flight start (STANDBY
-- POWER OFF); then the panel as the before-start flows leave it: BATTERY ON,
-- STANDBY POWER AUTO, UTILITY, BUS TIE AUTO, GEN CONT ON
frames(0.1)
T.equal(get("laminar/B747/electrical/standby_power/sel_dial_pos"), 0, "cold and dark: STANDBY POWER OFF")
for _, i in ipairs({11, 12, 13, 18, 19, 20, 21, 22, 23, 24, 25}) do rt:set(SW, i, 1) end
rt:set("laminar/B747/electrical/standby_power/sel_dial_pos", 1)
frames(1)
T.equal(get("laminar/B747/electrical/bus/stby_main"), 1, "battery: main standby bus")
T.equal(get("laminar/B747/electrical/bus/stby_apu"), 1, "battery: APU standby bus")
T.equal(get("laminar/B747/electrical/bus/ac", 0), 0, "battery: AC 1 dead")
for i = 15, 18 do T.equal(get(CAUTION, i), 1, "battery: ELEC AC BUS caution " .. i) end
T.equal(get("laminar/B747/electrical/capt_display_power"), 0, "battery: captain's displays powered (APU standby)")
T.equal(get("laminar/B747/electrical/fo_display_power"), 6, "battery: F/O's displays off (F/O XFR dead)")
T.equal(get("laminar/B747/electrical/display_has_power", 8), 6, "battery: left CDU on main standby")
T.equal(get("sim/cockpit2/electrical/battery_on", 0), 1, "battery: X-Plane battery follows the switch")
T.equal(get("laminar/B747/electrical/light/drive", 0), 1, "battery: DRIVE light")
-- the STAT page's battery values (custom acf): the model's volts and the
-- current without its sign (FCOM p.793)
local amps = get("laminar/B747/electrical/battery/amps", 0)
T.check(amps > 0, "battery: the main battery discharges (+)")
T.equal(get("laminar/B747/electrical/battery/stat_amps", 0), amps, "battery: STAT A-DC is the discharge current")
T.check(get("laminar/B747/electrical/battery/volts", 0) > 20, "battery: STAT V-DC from the model")

-- APU running (fuel in main tank 2: the APU model shuts it down without);
-- APU GEN 1 pushed (the manipulator sets switch_mode 1)
rt:set("sim/flightmodel/weight/m_fuel", 2, 30000)
rt:set("sim/cockpit2/electrical/APU_N1_percent", 100)
rt:set("sim/cockpit2/electrical/APU_running", 1)
rt:set("laminar/B747/electrical/apu/sel_dial_pos", 1)
frames(1)
T.equal(get("laminar/B747/electrical/apu_pwr1_avail"), 1, "APU: available to the switch handler")
T.equal(get("laminar/B747/electrical/light/apu_avail", 0), 1, "APU: AVAIL light")
rt:set("laminar/B747/apu_pwr_1/switch_mode", 1)
frames(1)
T.equal(get("laminar/B747/electrical/breaker/apb", 0), 1, "APU GEN 1: APB 1 closed")
T.equal(get("laminar/B747/electrical/breaker/ssb"), 1, "APU GEN 1: SSB closed")
for i = 0, 3 do T.equal(get("laminar/B747/electrical/bus/ac", i), 1, "APU GEN 1: AC bus " .. (i + 1)) end
T.equal(get("laminar/B747/electrical/apu_pwr1_on"), 1, "APU GEN 1: apu_pwr1_on (sounds, panel)")
T.equal(get("laminar/B747/electrical/bus1hot"), 1, "APU GEN 1: bus1hot (synoptic)")
T.equal(get("laminar/B747/electrical/topleftbus"), 1, "APU GEN 1: topleftbus")
T.equal(get("laminar/B747/rel_esys"), 0, "APU GEN 1: AC bus 1 not amber")
T.equal(get("sim/cockpit2/electrical/APU_generator_on"), 1, "APU GEN 1: X-Plane APU generator on")
T.equal(get("sim/cockpit2/electrical/cross_tie"), 1, "APU GEN 1: X-Plane cross tie closed")
for i = 15, 18 do T.equal(get(CAUTION, i), 0, "APU GEN 1: no ELEC AC BUS caution " .. i) end
for i = 100, 103 do T.equal(get(ADVISORY, i), 1, "APU GEN 1: ELEC GEN OFF advisory " .. i) end
T.equal(get("laminar/B747/electrical/fo_display_power"), 0, "APU GEN 1: F/O's displays powered")

-- (2026-12-04, N19-FAIL-01) the APU generators' failure (notes/ATA-24.md
-- §16): APU generator 2 failed, its switch handler's availability and its
-- AVAIL light out; APU generator 1 failed on line, APB 1 trips and its
-- request is cleared (LH24 p.146-148); cleared and pushed again, back
local FAIL = "laminar/B747/electrical/fail/"
rt:set(FAIL .. "apu_gen", 1, 1)
frames(0.5)
T.equal(get("laminar/B747/electrical/apu_pwr2_avail"), 0, "APU GEN 2 failed: not available to the switch handler")
T.equal(get("laminar/B747/electrical/light/apu_avail", 1), 0, "APU GEN 2 failed: no AVAIL 2 light")
T.equal(get("laminar/B747/electrical/apu_pwr1_avail"), 1, "APU GEN 2 failed: APU GEN 1 still available")
rt:set(FAIL .. "apu_gen", 0, 1)
frames(0.5)
T.equal(get("laminar/B747/electrical/breaker/apb", 0), 0, "APU GEN 1 failed: APB 1 trips")
T.equal(get("laminar/B747/apu_pwr_1/switch_mode"), 0, "APU GEN 1 failed: its request cleared (ON light out)")
T.equal(get("laminar/B747/electrical/apu_pwr1_avail"), 0, "APU GEN 1 failed: not available")
T.equal(get("laminar/B747/electrical/bus/ac", 0), 0, "both APU generators failed: AC bus 1 dead")
rt:set(FAIL .. "apu_gen", 0, 0)
rt:set(FAIL .. "apu_gen", 1, 0)
frames(0.5)
T.equal(get("laminar/B747/electrical/apu_pwr1_avail"), 1, "the failures cleared: APU GEN 1 available")
T.equal(get("laminar/B747/electrical/apu_pwr2_avail"), 1, "the failures cleared: APU GEN 2 available")
rt:set("laminar/B747/apu_pwr_1/switch_mode", 1)
frames(1)
T.equal(get("laminar/B747/electrical/breaker/apb", 0), 1, "APU GEN 1 again: APB 1 closed")
T.equal(get("laminar/B747/electrical/bus/ac", 3), 1, "APU GEN 1 again: AC bus 4")

-- four engines at idle: the IDGs take over, APU GEN 1 drops and its switch
-- request is cleared, X-Plane's generators follow the GCBs
for i = 0, 3 do rt:set("sim/flightmodel/engine/ENGN_N2_", i, 69) end
frames(1)
for i = 0, 3 do
    T.equal(get("laminar/B747/electrical/breaker/gcb", i), 1, "engines: GCB " .. (i + 1))
    T.equal(get("sim/cockpit2/electrical/generator_on", i), 1, "engines: X-Plane generator " .. (i + 1))
end
T.equal(get("laminar/B747/electrical/breaker/apb", 0), 0, "engines: APB 1 open")
T.equal(get("laminar/B747/apu_pwr_1/switch_mode"), 0, "engines: APU GEN 1 request cleared")
T.equal(get("laminar/B747/electrical/apu_pwr1_on"), 0, "engines: APU GEN 1 ON light out")
for i = 100, 103 do T.equal(get(ADVISORY, i), 0, "engines: no ELEC GEN OFF " .. i) end
for i = 71, 74 do T.equal(get(CAUTION, i), 0, "engines: ELEC GEN OFF never a caution (109) " .. i) end
T.equal(get("laminar/B747/electrical/light/drive", 0), 0, "engines: DRIVE light out")
amps = get("laminar/B747/electrical/battery/amps", 0)
T.check(amps < 0, "engines: the main battery charges (-)")
T.equal(get("laminar/B747/electrical/battery/stat_amps", 0), -amps, "engines: STAT A-DC without the sign")

-- BUS TIE 2 OFF: ISLN light and ELEC BUS ISLN 2
rt:set(SW, 19, 0)
frames(1)
T.equal(get("laminar/B747/electrical/light/isln", 1), 1, "BUS TIE 2 OFF: ISLN light")
T.equal(get(ADVISORY, 93), 1, "BUS TIE 2 OFF: ELEC BUS ISLN 2")
T.equal(get("laminar/B747/electrical/bus2hot"), 0, "BUS TIE 2 OFF: no bus tie flow bar")
rt:set(SW, 19, 1)

-- engine fire switch 3 pulled: the GCR trips, GCB 3 opens (FCOM p.905; LH24 p.108)
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 1)
frames(1)
T.equal(get("laminar/B747/electrical/breaker/gcb", 2), 0, "fire switch 3 out: GCB 3 open")
T.equal(get(ADVISORY, 102), 1, "fire switch 3 out: ELEC GEN OFF 3")
T.equal(get("laminar/B747/electrical/breaker/gcb", 1), 1, "fire switch 3 out: GCB 2 closed")
-- (2026-11-09's audit) the generator field open with the GCR: the
-- maintenance panel's FIELD OFF light (FCOM p.788; the lighting module)
T.equal(get("laminar/B747/electrical/gen_field_open", 2), 1, "fire switch 3 out: generator 3's field open (FIELD OFF 3)")
T.equal(get("laminar/B747/electrical/gen_field_open", 1), 0, "generator 2's field closed")
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 0)
frames(1)
T.equal(get("laminar/B747/electrical/breaker/gcb", 2), 0, "fire switch 3 in: the GCR stays tripped (a latching relay)")
T.equal(get("laminar/B747/electrical/gen_field_open", 2), 1, "fire switch 3 in: field 3 still open")
rt:set(SW, 24, 0)              -- GEN CONT 3 OFF and ON closes the GCR again
frames(1)
rt:set(SW, 24, 1)
frames(1)
T.equal(get("laminar/B747/electrical/breaker/gcb", 2), 1, "GEN CONT 3 OFF and ON: GCB 3 closed again (LH24 p.108)")
T.equal(get("laminar/B747/electrical/gen_field_open", 2), 0, "and its field closed again")

-- autoland isolation (ELEC-18): the FCCs' request in (the AFDS glue), the
-- breakers of configuration A, BUS ISOLATED back and the synoptic inhibit
-- out, ISLN 1-3 and ELEC BUS ISLN 1-3 not shown; the request ended, back
local BTB, DCIR = "laminar/B747/electrical/breaker/btb", "laminar/B747/electrical/breaker/dcir"
rt:set("laminar/B747/autopilot/bus_isolate_req", 1)
frames(0.5)
T.check(get(BTB, 0) == 0 and get(BTB, 2) == 0 and get(BTB, 3) == 1, "ELEC-18: the request: BTB 1-3 open, BTB 4 closed")
T.check(get(DCIR, 1) == 0 and get(DCIR, 3) == 1, "DCIR 2 open, DCIR 4 closed")
T.check(get("laminar/B747/electrical/bus_isolated") == 1 and get("laminar/B747/electrical/synoptic_inhibit") == 1,
    "BUS ISOLATED, the synoptic inhibited")
T.check(get("laminar/B747/electrical/light/isln", 0) == 0 and get(ADVISORY, 92) == 0, "no ISLN 1 light, no ELEC BUS ISLN 1")
rt:set("laminar/B747/autopilot/bus_isolate_req", 0)
frames(0.5)
T.check(get(BTB, 0) == 1 and get(DCIR, 1) == 1 and get("laminar/B747/electrical/bus_isolated") == 0, "the request ended: closed again")
-- (2026-12-04, N19-FAIL-01) BTB 2 and DCIR 3 failed closed (MMEL p.85-86;
-- notes/ATA-24.md §16): the request leaves them closed and BUS ISOLATED
-- out, so the AFDS gives NO LAND 3 (ATA22 p.196); BUS TIE 2 OFF, no ISLN 2
rt:set(FAIL .. "btb_closed", 1, 1)
rt:set("laminar/B747/autopilot/bus_isolate_req", 1)
frames(0.5)
T.check(get(BTB, 1) == 1 and get(BTB, 0) == 0 and get("laminar/B747/electrical/bus_isolated") == 0,
    "BTB 2 failed closed: BTB 1 opens, BTB 2 stays closed, no BUS ISOLATED")
rt:set("laminar/B747/autopilot/bus_isolate_req", 0)
rt:set(SW, 19, 0)
frames(0.5)
T.check(get(BTB, 1) == 1 and get("laminar/B747/electrical/light/isln", 1) == 0 and get(ADVISORY, 93) == 0,
    "BTB 2 failed closed, BUS TIE 2 OFF: closed, no ISLN 2, no ELEC BUS ISLN 2")
rt:set(FAIL .. "btb_closed", 1, 0)
frames(0.5)
T.check(get(BTB, 1) == 0 and get("laminar/B747/electrical/light/isln", 1) == 1, "cleared: BTB 2 opens, ISLN 2")
rt:set(SW, 19, 1)
rt:set(FAIL .. "dcir_closed", 2, 1)
rt:set("laminar/B747/autopilot/bus_isolate_req", 1)
frames(0.5)
T.check(get(DCIR, 2) == 1 and get(BTB, 2) == 0 and get("laminar/B747/electrical/bus_isolated") == 0,
    "DCIR 3 failed closed: stays closed, no BUS ISOLATED")
rt:set(FAIL .. "dcir_closed", 2, 0)
frames(0.5)
T.check(get(DCIR, 2) == 0 and get("laminar/B747/electrical/bus_isolated") == 1, "cleared: DCIR 3 opens, BUS ISOLATED")
rt:set("laminar/B747/autopilot/bus_isolate_req", 0)
frames(0.5)
T.check(get(BTB, 1) == 1 and get(DCIR, 2) == 1, "the request ended: closed again")

-- DRIVE DISC 1 pushed at idle (the manipulator sets the flag)
rt:set("laminar/B747/electrical/generator/drive_disc_status", 0, 1)
frames(1)
T.equal(get("laminar/B747/electrical/idg_connected", 0), 0, "DRIVE DISC 1: IDG 1 disconnected")
T.equal(get(ADVISORY, 83), 1, "DRIVE DISC 1: >DRIVE DISC 1")
T.equal(get("laminar/B747/CAS/status_status", 25), 1, "DRIVE DISC 1: STATUS DRIVE DISC 1 (LH24 p.64)")
T.equal(get("laminar/B747/CAS/status_status", 26), 0, "DRIVE DISC 1: no STATUS DRIVE DISC 2")
T.equal(get("sim/cockpit2/electrical/generator_on", 0), 0, "DRIVE DISC 1: X-Plane generator 1 off")

-- STANDBY POWER OFF: >STBY BUS MAIN and APU, captain's displays off
rt:set("laminar/B747/electrical/standby_power/sel_dial_pos", 0)
frames(1)
T.equal(get(ADVISORY, 276), 1, "STBY OFF: >STBY BUS APU")
T.equal(get(ADVISORY, 277), 1, "STBY OFF: >STBY BUS MAIN")
T.equal(get("laminar/B747/electrical/capt_display_power"), 6, "STBY OFF: captain's displays off")

-- (2026-11-04) the failures through their datarefs (notes/ATA-24.md §11),
-- STANDBY POWER AUTO again: TRU 2 (STATUS ELEC TR UNIT, LH24 p.184), drive 3
-- (ELEC DRIVE 3 and its STATUS, p.72-73), the SSB failed open (>ELEC SSB
-- OPEN, FCOM p.822), the APU charger (BAT CHARGER APU after the EIUs' delay,
-- p.196), generator 4 (ELEC GEN OFF 4, AC bus 4 from the sync bus: p.102)
rt:set("laminar/B747/electrical/standby_power/sel_dial_pos", 1)
local FAIL = "laminar/B747/electrical/fail/"
local STATUS = "laminar/B747/CAS/status_status"
rt:set(FAIL .. "tru", 1, 1)
rt:set(FAIL .. "drive", 2, 1)
rt:set(FAIL .. "ssb", 1)
rt:set(FAIL .. "charger", 1, 1)
rt:set(FAIL .. "gen", 3, 1)
frames(11)
T.equal(get(STATUS, 106), 1, "TRU 2 failed: STATUS ELEC TR UNIT")
T.equal(get(ADVISORY, 98), 1, "drive 3: ELEC DRIVE 3")
T.equal(get(STATUS, 102), 1, "drive 3: STATUS ELEC DRIVE 3")
T.equal(get("laminar/B747/electrical/light/drive", 2), 1, "drive 3: DRIVE 3 light")
T.equal(get(ADVISORY, 104), 1, "SSB failed: >ELEC SSB OPEN")
T.equal(get("laminar/B747/electrical/breaker/ssb"), 0, "SSB failed: open")
T.equal(get(STATUS, 105), 1, "APU charger: STATUS BAT CHARGER APU")
T.equal(get(STATUS, 104), 0, "no BAT CHARGER MAIN")
T.equal(get(ADVISORY, 103), 1, "generator 4: ELEC GEN OFF 4")
T.equal(get("laminar/B747/electrical/breaker/gcb", 3), 0, "generator 4: GCB 4 open")
T.equal(get("laminar/B747/electrical/bus/ac", 3), 1, "generator 4: AC bus 4 from generator 3 (the BTBs)")
-- (N19-WARN-05) STATUS ELEC GEN SYS 4 (LH_MAN p.76) with generator 4
-- failed; ELEC IDG 2 VALVE (p.76, p.82) with IDG 2's cooler valve failed
T.equal(get(STATUS, 158), 1, "generator 4: STATUS ELEC GEN SYS 4")
T.equal(get(STATUS, 155) + get(STATUS, 156) + get(STATUS, 157), 0, "no ELEC GEN SYS 1-3")
T.equal(get(STATUS, 160), 0, "no ELEC IDG 2 VALVE")
rt:set(FAIL .. "idg_valve", 1, 1)
frames(0.2)
T.equal(get(STATUS, 160), 1, "IDG 2's cooler valve failed: STATUS ELEC IDG 2 VALVE")
T.equal(get(STATUS, 159) + get(STATUS, 161) + get(STATUS, 162), 0, "no ELEC IDG 1, 3, 4 VALVE")
rt:set(FAIL .. "idg_valve", 1, 0)
frames(0.2)
T.equal(get(STATUS, 160), 0, "the valve back: no ELEC IDG 2 VALVE (the EIUs' latch is the warning system's)")
for _, k in ipairs({"tru", "drive", "charger", "gen"}) do
    for i = 0, (k == "charger") and 1 or 3 do rt:set(FAIL .. k, i, 0) end
end
rt:set(FAIL .. "ssb", 0)
frames(1)
T.equal(get(ADVISORY, 104), 0, "the failures cleared: no >ELEC SSB OPEN")
T.equal(get(STATUS, 106), 0, "the failures cleared: no ELEC TR UNIT")
T.equal(get(STATUS, 158), 0, "the failures cleared: no ELEC GEN SYS 4")

-- (2026-11-04) the ground power cart from the FMC (laminar/B747/electrical/
-- connect_power) on X-Plane 12, without add-ons: where X-Plane cannot call
-- its truck, a cart alone (the GPU voltage overridden); the chocks first;
-- where it can, X-Plane's truck (sim/ground_ops/toggle_gpu_request) and EXT
-- PWR once its voltage comes; moving, nothing
local ELEC = "laminar/B747/electrical/"
local function truck_requests()
    local n = 0
    for _, c in ipairs(rt.command_log) do
        if c.name == "sim/ground_ops/toggle_gpu_request" and c.phase == "once" then n = n + 1 end
    end
    return n
end
rt:set("sim/version/xplane_internal_version", 124418)
rt:set("laminar/B747/gear/air_ground/pri_air", 0)
rt:set("sim/flightmodel/position/groundspeed", 0)
rt:set("laminar/B747/gear/chocked", 0)
rt:set("sim/cockpit2/electrical/GPU_can_be_called_for", 0)
frames(0.2)
T.equal(get(ELEC .. "ext_pwr1_avail"), 0, "XP12, no cart: no EXT PWR")
rt:command(ELEC .. "connect_power", 0.1)
frames(0.2)
T.equal(get("laminar/B747/gear/chocked"), 1, "the cart: the wheels chocked first")
T.equal(get(ELEC .. "ext_pwr1_avail"), 1, "no X-Plane truck here: the cart alone, EXT PWR available")
T.equal(get(ELEC .. "ext_pwr2_avail"), 1, "EXT PWR 2 available")
T.equal(get("sim/cockpit2/electrical/GPU_generator_volts"), 28, "the cart's voltage")
rt:command(ELEC .. "connect_power", 0.1)
frames(0.2)
T.equal(get(ELEC .. "ext_pwr1_avail"), 0, "the command again: the cart removed")
T.equal(get("sim/operation/override/override_GPU_volts"), 0, "removed: X-Plane's GPU no longer overridden")
-- X-Plane can call its truck here: requested, EXT PWR when its voltage comes
local before = truck_requests()
rt:set("sim/cockpit2/electrical/GPU_can_be_called_for", 1)
rt:command(ELEC .. "connect_power", 0.1)
frames(0.2)
T.equal(truck_requests() - before, 1, "X-Plane's ground power truck called for")
T.equal(get(ELEC .. "ext_pwr_requested"), 1, "the truck on its way: requested")
T.equal(get(ELEC .. "ext_pwr1_avail"), 0, "the truck not there yet: no EXT PWR")
rt:set("sim/cockpit2/electrical/GPU_generator_volts", 28)        -- X-Plane's truck connected
frames(0.2)
T.equal(get(ELEC .. "ext_pwr1_avail"), 1, "the truck's power: EXT PWR available")
T.equal(get(ELEC .. "ext_pwr_requested"), 0, "connected: no longer requested")
rt:command(ELEC .. "connect_power", 0.1)
frames(0.2)
T.equal(truck_requests() - before, 2, "removed: the truck sent away")
T.equal(get(ELEC .. "ext_pwr1_avail"), 0, "removed: no EXT PWR")
-- moving: the ground crew does not come
rt:set("sim/cockpit2/electrical/GPU_generator_volts", 0)
rt:set("laminar/B747/gear/chocked", 0)
rt:set("sim/flightmodel/position/groundspeed", 3)
rt:command(ELEC .. "connect_power", 0.1)
frames(0.2)
T.equal(get(ELEC .. "ext_pwr1_avail") + get("laminar/B747/gear/chocked") + get(ELEC .. "ext_pwr_requested"), 0,
    "moving: no cart, no chocks")

T.done()
