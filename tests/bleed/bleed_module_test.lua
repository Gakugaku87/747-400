-- Run from the repository root with LuaJIT: luajit tests/bleed/bleed_module_test.lua
-- The air conditioning module as XTLua runs it (tests/lib/xtlua.lua), with
-- the bleed air model through its glue (B747.55.xt.bleed.lua): the P5 bleed
-- panel, START, N2, the APU and the buses in; the valve positions, engine
-- and duct pressures, lights, EICAS slots and X-Plane's bleed air mode out.
-- The model's behaviour itself is tested in bleed_model_test.lua; this
-- checks the wiring and the names the panel, the engines, anti-ice and the
-- hydraulics read (docs/overhaul/notes/ATA-36.md §6).
local T = dofile("tests/lib/check.lua")("bleed_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.55.xt.air/B747.55.xt.air.lua")
rt:set("sim/operation/prefs/startup_running", 0)
-- on the ground by the PSEU (2026-11-04: the APU's air in flight is one
-- pack's, FCOM p.895)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local AIR = "laminar/B747/air/"
local SW = "laminar/B747/button_switch/position"
local PACK = "laminar/B747/air/pack_ctrl/sel_dial_pos"
local ADVISORY = "laminar/B747/CAS/advisory_status"

-- power, bleed switches ON, AUTOSTART, APU running with its bleed
frames(0.5)
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
end
for i = 75, 81 do rt:set(SW, i, 1) end
rt:set(SW, 45, 1)
for i = 0, 2 do rt:set(PACK, i, 1) end
rt:set("laminar/B747/electrical/apu/sel_dial_pos", 1)
rt:set("sim/cockpit2/electrical/APU_N1_percent", 100)
frames(6)
T.equal(get(AIR .. "apu/bleed_valve_pos"), 1, "APU: bleed valve open")
T.equal(get(AIR .. "isolation_valve_L_pos"), 1, "APU: ISLN L open")
T.check(get(AIR .. "duct_pressure_L") > 25 and get(AIR .. "duct_pressure_R") > 25, "APU, three packs: L and R ducts")
T.check(get(AIR .. "duct_pressure_C") > 25, "APU, three packs: centre duct")
T.equal(get("sim/cockpit2/pressurization/actuators/bleed_air_mode"), 5, "APU: X-Plane bleed air auto (its valves open)")
T.equal(get(AIR .. "light/apu_valve"), 0, "APU: no VALVE light")
-- (2026-11-04) the APU's air failed (laminar/B747/air/fail/apu_air): the
-- valve stays open, the ducts empty (notes/ATA-36.md §10)
rt:set(AIR .. "fail/apu_air", 1)
frames(4)
T.check(get(AIR .. "duct_pressure_C") < 5, "APU air failed: centre duct empty")
T.equal(get(AIR .. "apu/bleed_valve_pos"), 1, "APU air failed: valve stays open")
rt:set(AIR .. "fail/apu_air", 0)
frames(4)
T.check(get(AIR .. "duct_pressure_C") > 25, "APU air back")
-- (2026-11-12 review HA-7) the APU fire switch pulled closes the APU bleed
-- valve with the APU still at speed (LH36 p.88-89); before, not passed:
-- the valve stayed open until the APU's N1 fell
rt:set("laminar/B747/fire/apu/ext_switch/pos_arm", 1)
frames(3)
T.equal(get(AIR .. "apu/bleed_valve_pos"), 0, "APU fire switch pulled, N1 still 100 %: APU bleed valve closed")
rt:set("laminar/B747/fire/apu/ext_switch/pos_arm", 0)
frames(6)
T.equal(get(AIR .. "apu/bleed_valve_pos"), 1, "the switch back in: open again")

-- (2026-11-11 review) the wiring of the APU's air: the packs' alone without
-- a start signalled; with START 4 pulled the APU controller's start air
-- (ATA70_80 p.556) by the outside air from X-Plane's barometer and
-- temperature; ADP 1's air by its load from the demand pump's pressure.
-- (2026-12-18) The start valve opens with the three packs on too (no wait
-- for the start's air): the duct the APU's start air less the starter's
-- flow, weak (about 24.5 psi; without the start air about 13)
rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
rt:set("sim/weather/aircraft/temperature_ambient_deg_c", 15)
frames(3)
local packs_only = get(AIR .. "duct_pressure_C")
rt:set("laminar/B747/hydraulics/dem_pressure_1", 2850)
frames(4)
local adp_loaded = get(AIR .. "duct_pressure_C")
rt:set("laminar/B747/hydraulics/dem_pressure_1", 2997.7)
frames(4)
local adp_idle = get(AIR .. "duct_pressure_C")
T.check(adp_idle > adp_loaded + 1.5 and adp_idle < packs_only,
    string.format("ADP 1 unloaded takes less air than at its rated flow (%.1f, %.1f, none %.1f psi)", adp_idle, adp_loaded, packs_only))
rt:set("laminar/B747/hydraulics/dem_pressure_1", 0)
rt:set("laminar/B747/toggle_switch/position", 19, 1)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 3, 1)
rt:set("laminar/B747/engines/start_valve_cmd", 3, 1)
frames(4)
local start_isa = get(AIR .. "duct_pressure_C")
T.check(start_isa > 20 and start_isa < packs_only - 3,
    string.format("START 4 signalled: the APU's start air with the starter's flow over it (%.1f psi; the packs alone %.1f)", start_isa, packs_only))
T.equal(get(AIR .. "engine4/bleed_start_valve_pos"), 1, "START 4 with three packs: the start valve opens (no wait for air)")
rt:set("sim/weather/aircraft/barometer_current_pas", 90000)
frames(4)
T.check(get(AIR .. "duct_pressure_C") < start_isa - 0.5, "the APU's start air: less at 900 hPa (X-Plane's barometer)")
rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
rt:set("sim/weather/aircraft/temperature_ambient_deg_c", 45)
frames(4)
T.check(get(AIR .. "duct_pressure_C") < start_isa - 0.2, "the APU's start air: less at 45 °C (X-Plane's temperature)")
rt:set("sim/weather/aircraft/temperature_ambient_deg_c", 15)
rt:set("laminar/B747/toggle_switch/position", 19, 0)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 3, 0)
rt:set("laminar/B747/engines/start_valve_cmd", 3, 0)
frames(6)
T.near(get(AIR .. "duct_pressure_C"), packs_only, 0.1, "START 4 released: the packs' air again")
T.equal(get(AIR .. "engine4/bleed_start_valve_pos"), 0, "START 4 released: the start valve closed")

-- START 4 with three packs on: (2026-12-18) the start valve opens on a weak
-- duct (FCOM p.895); packs 2 and 3 OFF: the start's 30 psi (FCOM p.123,
-- p.183). Before, the valve stayed closed with three packs on
rt:set("laminar/B747/toggle_switch/position", 19, 1)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 3, 1)
rt:set("laminar/B747/engines/start_valve_cmd", 3, 1)  -- the engine start model commands it (2-3)
frames(3)
T.equal(get(AIR .. "engine4/bleed_start_valve_pos"), 1, "START 4, three packs: start valve open (no wait for air)")
T.check(get(AIR .. "duct_pressure_C") < 26, string.format("START 4, three packs: a weak duct (%.1f psi)", get(AIR .. "duct_pressure_C")))
rt:set(PACK, 1, 0)
rt:set(PACK, 2, 0)
frames(6)
T.equal(get(AIR .. "engine4/bleed_start_valve_pos"), 1, "START 4, one pack: start valve open (the engines read it)")
T.check(get(AIR .. "duct_pressure_C") > 30, string.format("START 4, one pack: the start's 30 psi (%.1f psi)", get(AIR .. "duct_pressure_C")))
-- the engine comes up and START drops out; 15 s later the PRV opens
rt:set("laminar/B747/engines/display_N2", 3, 55)
rt:set("laminar/B747/toggle_switch/position", 19, 0)
rt:set("laminar/B747/engines/start_valve_cmd", 3, 0)
frames(1)
T.equal(get(AIR .. "engine4/bleed_start_valve_pos"), 0, "starter cutout: start valve closed")
rt:set("laminar/B747/engines/display_N2", 3, 65)
frames(16)
T.check(get(AIR .. "engine4/bleed_air_psi") > 50, "engine 4 running: bleed air (anti-ice reads it)")
T.equal(get(AIR .. "engine4/bleed_valve_pos"), 1, "engine 4 running: bleed valve open (synoptic, OFF light)")
T.equal(get("sim/cockpit2/pressurization/actuators/bleed_air_mode"), 5, "engine air: X-Plane bleed air auto")
-- (2026-11-25) the RB211's core's speed is its N3 (X-Plane's N2; its shown
-- N2 is the IP's, about 40 % at idle): the bleed reads N3
do
    local psi65 = get(AIR .. "engine4/bleed_air_psi")
    rt:set("laminar/B747/engines/type", 2)
    rt:set("laminar/B747/engines/display_N2", 3, 30)
    rt:set("laminar/B747/engines/display_N3", 3, 65)
    frames(3)
    T.near(get(AIR .. "engine4/bleed_air_psi"), psi65, 1, "RB211: N3 65 % (its IP's N2 30 %): the bleed air as at 65 % N2")
    rt:set("laminar/B747/engines/display_N3", 3, 30)
    frames(5)
    T.check(get(AIR .. "engine4/bleed_air_psi") < psi65 - 5, "RB211: N3 30 %: less bleed air")
    rt:set("laminar/B747/engines/type", 0)
    rt:set("laminar/B747/engines/display_N2", 3, 65)
    rt:set("laminar/B747/engines/display_N3", 3, 0)
    frames(5)
end

-- ENGINE BLEED 4 off with the engine running: >BLEED 4 OFF
rt:set(SW, 80, 0)
frames(1)
T.equal(get(AIR .. "engine4/bleed_valve_pos"), 0, "bleed 4 off: valve closed")
T.equal(get(ADVISORY, 42), 1, "bleed 4 off: >BLEED 4 OFF")
rt:set(SW, 80, 1)
frames(2)
T.equal(get(ADVISORY, 42), 0, "bleed 4 on: no >BLEED 4 OFF")

-- ISLN L off: VALVE light while it moves, then closed
rt:set(SW, 75, 0)
frames(1)
T.equal(get(AIR .. "light/isln_valve", 0), 1, "ISLN L moving: VALVE light")
frames(2)
T.equal(get(AIR .. "isolation_valve_L_pos"), 0, "ISLN L closed")
T.equal(get(AIR .. "light/isln_valve", 0), 0, "ISLN L closed: VALVE light out")
T.equal(get(ADVISORY, 35), 0, "ISLN L closed as commanded: no BLEED ISLN L")

-- the STATUS messages (laminar/B747/CAS/status_status): ISLN R switched OFF
-- without AC bus 3 stays open: BLEED ISLN R advisory and status after 10 s
-- (ATA30_32_35_36 p.24); DC bus 1 lost for 20 s: BLEED ASCTU A (p.16)
local STATUS = "laminar/B747/CAS/status_status"
rt:set("laminar/B747/electrical/bus/ac", 2, 0)
rt:set(SW, 76, 0)
frames(11)
T.equal(get(ADVISORY, 36), 1, "ISLN R stuck: BLEED ISLN R")
T.equal(get(STATUS, 23), 1, "ISLN R stuck: STATUS BLEED ISLN R")
T.equal(get(STATUS, 22), 0, "ISLN R stuck: no STATUS BLEED ISLN L")
rt:set(SW, 76, 1)
rt:set("laminar/B747/electrical/bus/ac", 2, 1)
rt:set("laminar/B747/electrical/bus/dc", 0, 0)
frames(21)
T.equal(get(STATUS, 23), 0, "ISLN R as commanded again: STATUS gone")
T.equal(get(STATUS, 20), 1, "DC bus 1 lost 20 s: STATUS BLEED ASCTU A")
T.equal(get(STATUS, 21), 0, "DC bus 1 lost: no BLEED ASCTU B")

-- (2026-12-04, N19-FAIL-01) the failure window's stuck isolation valves
-- (laminar/B747/air/fail/isln[2], apu_isln) reach the model: ISLN L stuck
-- open, switched OFF: open, VALVE light, BLEED ISLN L and its STATUS after
-- 10 s; the APU bleed isolation valve stuck open, APU bleed switched OFF:
-- open, APU VALVE light, >BLEED ISLN APU and STATUS BLEED ISLN APU
rt:set(SW, 75, 1)
frames(3)
rt:set(AIR .. "fail/isln", 0, 1)
rt:set(SW, 75, 0)
frames(3)
T.equal(get(AIR .. "isolation_valve_L_pos"), 1, "ISLN L stuck open, switched OFF: open")
T.equal(get(AIR .. "light/isln_valve", 0), 1, "ISLN L stuck: VALVE light")
frames(8)
T.equal(get(ADVISORY, 35), 1, "ISLN L stuck: BLEED ISLN L")
T.equal(get(STATUS, 22), 1, "ISLN L stuck: STATUS BLEED ISLN L")
rt:set(AIR .. "fail/isln", 0, 0)
rt:set(SW, 75, 1)
frames(3)
T.equal(get(ADVISORY, 35), 0, "ISLN L repaired, ON: no BLEED ISLN L")
T.equal(get(AIR .. "apu/bleed_valve_pos"), 1, "APU bleed valve open")
rt:set(AIR .. "fail/apu_isln", 1)
rt:set(SW, 81, 0)
frames(11)
T.equal(get(AIR .. "apu/bleed_valve_pos"), 1, "APU isolation valve stuck open, APU bleed OFF: open")
T.equal(get(AIR .. "light/apu_valve"), 1, "APU isolation valve stuck: APU VALVE light")
T.equal(get(ADVISORY, 34), 1, "APU isolation valve stuck: >BLEED ISLN APU")
T.equal(get(STATUS, 24), 1, "APU isolation valve stuck: STATUS BLEED ISLN APU")
rt:set(AIR .. "fail/apu_isln", 0)
rt:set(SW, 81, 1)
frames(3)
T.equal(get(ADVISORY, 34), 0, "APU isolation valve repaired: no >BLEED ISLN APU")

-- (2026-11-04) the failures of engine 4 (laminar/B747/air/fail/*, index 3;
-- notes/ATA-36.md §10), the engine at idle with its bleed ON. The HPSOV
-- failed closed: BLEED HP ENG 4 (FCOM p.619)
local FAIL = AIR .. "fail/"
rt:set(FAIL .. "hpsov_closed", 3, 1)
frames(6)
T.equal(get(ADVISORY, 33), 1, "HPSOV 4 failed closed: BLEED HP ENG 4")
T.equal(get(AIR .. "light/sys_fault", 3), 0, "HPSOV 4 failed closed: no SYS FAULT")
rt:set(FAIL .. "hpsov_closed", 3, 0)
-- the HPSOV failed open at high power: BLEED 4, SYS FAULT, after 60 s STATUS
-- BLEED HP ENG 4 (ATA30_32_35_36 p.58)
rt:set("laminar/B747/engines/display_N2", 3, 90)
rt:set(FAIL .. "hpsov_open", 3, 1)
frames(62)
T.equal(get(ADVISORY, 33), 0, "HPSOV 4 repaired: no BLEED HP ENG 4")
T.equal(get(ADVISORY, 29), 1, "HPSOV 4 failed open: BLEED 4")
T.equal(get(AIR .. "light/sys_fault", 3), 1, "HPSOV 4 failed open: SYS FAULT")
T.equal(get(STATUS, 110), 1, "HPSOV 4 failed open: STATUS BLEED HP ENG 4")
rt:set(FAIL .. "hpsov_open", 3, 0)
rt:set("laminar/B747/engines/display_N2", 3, 65)
-- the PRV failed closed: BLD 4 OVHT/PRV; after 125 s STATUS BLEED PRV ENG 4
-- (ATA30_32_35_36 p.72)
rt:set(FAIL .. "prv_closed", 3, 1)
frames(127)
T.equal(get(ADVISORY, 29), 0, "HPSOV 4 repaired: no BLEED 4")
T.equal(get(STATUS, 110), 0, "HPSOV 4 repaired: no STATUS BLEED HP ENG 4")
T.equal(get(ADVISORY, 25), 1, "PRV 4 failed closed: BLD 4 OVHT/PRV")
T.equal(get(STATUS, 118), 1, "PRV 4 failed closed: STATUS BLEED PRV ENG 4")
rt:set(FAIL .. "prv_closed", 3, 0)
-- the overpressure: BLEED 4, SYS FAULT, STATUS BLEED OVPRESS 4 (p.72)
rt:set(FAIL .. "bleed_ovpress", 3, 1)
frames(7)
T.equal(get(ADVISORY, 25), 0, "PRV 4 repaired: no BLD 4 OVHT/PRV")
T.equal(get(STATUS, 118), 0, "PRV 4 repaired: no STATUS BLEED PRV ENG 4")
T.equal(get(ADVISORY, 29), 1, "overpressure 4: BLEED 4")
T.equal(get(AIR .. "light/sys_fault", 3), 1, "overpressure 4: SYS FAULT")
T.equal(get(STATUS, 114), 1, "overpressure 4: STATUS BLEED OVPRESS 4")
rt:set(FAIL .. "bleed_ovpress", 3, 0)
-- the overheat: BLD 4 OVHT/PRV, after 60 s STATUS BLEED 4 OVHT (p.90)
rt:set(FAIL .. "bleed_ovht", 3, 1)
frames(67)
T.equal(get(STATUS, 114), 0, "overpressure gone: no STATUS BLEED OVPRESS 4")
T.equal(get(ADVISORY, 25), 1, "overheat 4: BLD 4 OVHT/PRV")
T.equal(get(STATUS, 122), 1, "overheat 4: STATUS BLEED 4 OVHT")
for i = 107, 121 do
    if i ~= 122 then T.equal(get(STATUS, i), 0, "overheat 4: no other bleed STATUS " .. i) end
end

-- (2026-11-04; PNEU-03) a leak in the right duct (the fire module's failure
-- laminar/B747/fire/fail/duct_leak[2]) takes some of its air (estimate)
local before_r = get(AIR .. "duct_pressure_R")
rt:set("laminar/B747/fire/fail/duct_leak", 2, 1)
frames(5)
T.check(get(AIR .. "duct_pressure_R") < before_r - 1, "duct leak R: the right duct lower")
rt:set("laminar/B747/fire/fail/duct_leak", 2, 0)
frames(5)
T.check(math.abs(get(AIR .. "duct_pressure_R") - before_r) < 0.2, "duct leak R gone: the right duct as before")


-- (2026-11-04; PNEU-07) the ground air cart (notes/ATA-36.md §11): the APU
-- and the engines stopped, the cart connected by its command (the FMC's
-- GROUND SERVICES page) pressurizes the ducts (EXT AIR); moving takes it
-- away
rt:set("sim/cockpit2/electrical/APU_N1_percent", 0)
rt:set("laminar/B747/electrical/apu/sel_dial_pos", 0)
for i = 0, 3 do rt:set("laminar/B747/engines/display_N2", i, 0) end
rt:set(SW, 75, 1)
rt:set("sim/flightmodel/position/groundspeed", 0)
frames(10)
T.check(get(AIR .. "duct_pressure_C") < 1, "no APU, no engines: the ducts empty")
rt:command("laminar/B747/air/ground_air/connect", 0.1)
frames(5)
T.equal(get(AIR .. "ground_air/connected"), 1, "the ground air cart connected")
T.check(get(AIR .. "duct_pressure_C") > 30 and get(AIR .. "duct_pressure_L") > 30, "the cart pressurizes the ducts")
T.equal(get(AIR .. "ext_air"), 1, "the cart: EXT AIR (FCOM p.578)")
rt:set("sim/flightmodel/position/groundspeed", 3)
frames(1)
T.equal(get(AIR .. "ground_air/connected"), 0, "moving: the cart taken away")
rt:set("sim/flightmodel/position/groundspeed", 0)
rt:command("laminar/B747/air/ground_air/connect", 0.1)
frames(1)
rt:command("laminar/B747/air/ground_air/connect", 0.1)
frames(1)
T.equal(get(AIR .. "ground_air/connected"), 0, "the command again: removed")

-- (2026-11-04) a start valve failed open (laminar/B747/air/fail/
-- start_valve_open; notes/ATA-36.md §12): engine 2's valve opens with no
-- start (the engines' STARTER CUTOUT reads it)
rt:set(AIR .. "fail/start_valve_open", 1, 1)
frames(3)
T.equal(get(AIR .. "engine2/bleed_start_valve_pos"), 1, "start valve 2 failed open: open")
rt:set(AIR .. "fail/start_valve_open", 1, 0)
frames(3)
T.equal(get(AIR .. "engine2/bleed_start_valve_pos"), 0, "repaired: closed")

-- (2026-12-19, PNEU-12) the GE airplane: its thrust reverser out of its
-- stowed position (X-Plane's) opens the PRV with the ENGINE BLEED switch
-- off (engine 1's air), and the bleed air for each reverser goes to the
-- reverser glue (laminar/B747/air/engine_rev_air): none while a start valve
-- is open and 15 s after (FCOM p.613)
rt:set("laminar/B747/electrical/bus/dc", 0, 1)       -- DC bus 1 back (lost above)
rt:set("laminar/B747/engines/type", 1)
rt:set("laminar/B747/engines/display_N2", 0, 65)
rt:set(SW, 77, 0)
frames(2)
T.equal(get(AIR .. "engine1/bleed_air_psi"), 0, "PNEU-12, GE, bleed 1 off: no engine 1 air (PRV closed)")
T.equal(get(AIR .. "engine_rev_air", 0), 1, "PNEU-12: air for reverser 1 (its PRV opens for the reverse)")
rt:set("sim/flightmodel2/engines/thrust_reverser_deploy_ratio", 0, 0.5)
frames(1)
T.check(get(AIR .. "engine1/bleed_air_psi") > 20, "PNEU-12, GE, reverser 1 out with bleed 1 off: PRV open, engine 1 air")
rt:set("laminar/B747/engines/type", 0)
frames(1)
T.equal(get(AIR .. "engine1/bleed_air_psi"), 0, "PNEU-12, P&W: the reverser does not open the PRV")
rt:set("sim/flightmodel2/engines/thrust_reverser_deploy_ratio", 0, 0)
rt:set(AIR .. "fail/start_valve_open", 1, 1)
frames(1)
T.equal(get(AIR .. "engine_rev_air", 1), 0, "PNEU-12: start valve 2 failed open: no air for reverser 2")
rt:set(AIR .. "fail/start_valve_open", 1, 0)
frames(16)
T.equal(get(AIR .. "engine_rev_air", 1), 1, "PNEU-12: start valve 2 closed 15 s: air for reverser 2 again")
T.done()
