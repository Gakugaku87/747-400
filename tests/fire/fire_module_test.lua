-- Run from the repository root with LuaJIT: luajit tests/fire/fire_module_test.lua
-- The fire module as XTLua runs it (tests/lib/xtlua.lua), with the lighting
-- module for the BTL DISCH lights: X-Plane's engine and APU fires, the
-- failure datarefs, the fire switch and test commands, FUEL CONTROL, the
-- buses and the air/ground relay in; the switches' animation, the bottles,
-- X-Plane's extinguishers and APU fire, the APU shutdown, the lights and
-- the EICAS slots out. The model's behaviour is tested in
-- fire_model_test.lua; this checks the wiring and the names
-- (docs/overhaul/notes/ATA-26.md).
local T = dofile("tests/lib/check.lua")("fire_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.35.xt.fire/B747.35.xt.fire.lua")
rt:load("plugins/xtlua_keysystems/scripts/B747.90.xt.lighting/B747.90.xt.lighting.lua")
rt:set("sim/operation/prefs/startup_running", 1)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local FIRE = "laminar/B747/fire/"
local WARNING = "laminar/B747/CAS/warning_status"
local CAUTION = "laminar/B747/CAS/caution_status"
local ADVISORY = "laminar/B747/CAS/advisory_status"
local STATUS = "laminar/B747/CAS/status_status"
local LIGHTS = "laminar/B747/annunciators/engine_fires"
local EXT = "sim/cockpit2/engine/actuators/fire_extinguisher_on"
local ANNUN = "laminar/B747/annunciator/brightness_ratio"

-- power (APU battery bus, main hot battery bus), on the ground, engines in RUN
rt:set("laminar/B747/electrical/bus/bat_apu", 1)
rt:set("laminar/B747/electrical/bus/hot_bat_main", 1)
rt:set("laminar/B747/electrical/bus/ac", 1, 1)          -- the wheel well card: AC bus 2
rt:set("laminar/B747/electrical/bus/dc", 1, 1)          -- the leading edge loops: DC bus 2
rt:set("laminar/B747/air/duct_pressure_C", 30)          -- the cargo detectors' venturi
for i = 0, 3 do rt:set("sim/flightmodel/engine/ENGN_running", i, 1) end
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
for i = 0, 3 do rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", i, 1) end
rt:set("laminar/B747/electrical/bus/dc", 0, 1)          -- the indicator lights: DC bus 1 (7-2c)
frames(4)
T.equal(get(FIRE .. "engine01_02A/ext_bottle/psi"), 600, "bottle L A: 600 psi")
T.equal(get(FIRE .. "apu/ext_bottle/psi"), 600, "APU bottle: 600 psi")
for i = 0, 4 do T.equal(get(LIGHTS, i), 0, "no fire: fire light " .. i .. " out") end
T.equal(get(WARNING, 11), 0, "no FIRE ENG 1")
T.equal(get(FIRE .. "apu_shutdown"), 0, "no APU shutdown")
T.near(get(ANNUN, 113), 0, 0.01, "BTL DISCH L A out")

-- the fire switches are locked in: no fire, RUN
rt:command(FIRE .. "engine02/ext_switch_arm")
frames(1)
T.equal(get(FIRE .. "engine02/ext_switch/pos_arm"), 0, "no fire, RUN: fire switch 2 stays in (FCOM p.905)")
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 1, 0)
rt:command(FIRE .. "engine02/ext_switch_arm")
frames(1)
T.near(get(FIRE .. "engine02/ext_switch/pos_arm"), 1, 0.01, "FUEL CONTROL 2 CUTOFF: fire switch 2 pulled (FCOM p.916)")
rt:command(FIRE .. "engine02/ext_switch_arm")
frames(1)
T.near(get(FIRE .. "engine02/ext_switch/pos_arm"), 0, 0.01, "fire switch 2 pushed back in")
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 1, 1)
rt:command(FIRE .. "engine03/ext_switch_override")
frames(1)
T.near(get(FIRE .. "engine03/ext_switch/pos_arm"), 1, 0.01, "Fire Override 3: fire switch 3 pulled (FCOM p.906)")
rt:command(FIRE .. "engine03/ext_switch_arm")
frames(1)

-- X-Plane's engine 1 fire: FIRE ENG 1, the light; pull, rotate to A:
-- X-Plane's extinguisher for 1.5 s, bottle L A empty, BTL DISCH, >BTL LO
rt:set("sim/flightmodel2/engines/is_on_fire", 0, 1)
frames(0.2)
T.equal(get(WARNING, 11), 1, "X-Plane's engine 1 fire: FIRE ENG 1")
T.equal(get(LIGHTS, 0), 1, "engine 1 fire switch light")
rt:command(FIRE .. "engine01/ext_switch_arm")
frames(1)
T.near(get(FIRE .. "engine01/ext_switch/pos_arm"), 1, 0.01, "fire switch 1 pulled")
rt:command(FIRE .. "engine01/ext_switch_A")
frames(0.2)
T.equal(get(EXT, 0), 1, "rotated to A: X-Plane's engine 1 extinguisher")
T.equal(get(EXT, 1), 0, "engine 2's extinguisher off")
frames(2)
T.equal(get(EXT, 0), 0, "the agent is out")
T.near(get(FIRE .. "engine01/ext_switch/pos_disch"), -1, 0.01, "fire switch 1 rotated to A (counterclockwise)")
T.equal(get(FIRE .. "engine01_02A/ext_bottle/psi"), 0, "bottle L A empty")
T.equal(get(FIRE .. "light/btl_disch", 0), 1, "BTL DISCH L A (the model)")
T.near(get(ANNUN, 113), 0.8, 0.01, "BTL DISCH L A light (annunciator 113)")
T.equal(get(ADVISORY, 47), 1, ">BTL LO L ENG A (ATA26_28 p.78)")
T.equal(get(ADVISORY, 48), 0, "no >BTL LO L ENG B")
T.equal(get(STATUS, 59), 1, "STATUS BTL LOW L ENG A")
rt:set("sim/flightmodel2/engines/is_on_fire", 0, 0)
frames(0.2)
T.equal(get(WARNING, 11), 0, "fire out: FIRE ENG 1 cleared")
T.equal(get(LIGHTS, 0), 0, "fire out: light out")

-- an engine overheat (failure dataref): OVHT ENG 2 NAC
rt:set(FIRE .. "fail/eng_ovht", 1, 1)
frames(0.2)
T.equal(get(CAUTION, 80), 1, "overheat in nacelle 2: OVHT ENG 2 NAC (FCOM p.922)")
T.equal(get(LIGHTS, 1), 0, "overheat: no fire light")
rt:set(FIRE .. "fail/eng_ovht", 1, 0)
-- both fire loops of engine 4 failed: >DET FIRE/OHT 4; STATUS after 20 s
rt:set(FIRE .. "fail/loop_a", 3, 1)
rt:set(FIRE .. "fail/loop_b", 3, 1)
frames(0.2)
T.equal(get(ADVISORY, 62), 1, "both loops failed: >DET FIRE/OHT 4 (FCOM p.921)")
frames(20)
T.equal(get(STATUS, 46), 1, "STATUS ENG 4 FIRE LP A after 20 s")
T.equal(get(STATUS, 47), 1, "STATUS ENG 4 FIRE LP B")
rt:set(FIRE .. "fail/loop_a", 3, 0)
rt:set(FIRE .. "fail/loop_b", 3, 0)
frames(0.2)
T.equal(get(ADVISORY, 62), 0, "loops back: >DET cleared")

-- X-Plane's APU fire: FIRE APU, the APU shutdown, the horn; after 10 s below
-- 95 % on the ground the bottle discharges and puts X-Plane's fire out
rt:set("sim/operation/failures/rel_apu_fire", 6)
rt:set("sim/cockpit2/electrical/APU_N1_percent", 50)
frames(0.2)
T.equal(get(WARNING, 8), 1, "X-Plane's APU fire: FIRE APU")
T.equal(get(LIGHTS, 4), 1, "APU fire light")
T.equal(get(FIRE .. "apu_shutdown"), 1, "APU shutdown for the APU glue")
T.equal(get(FIRE .. "apu_horn"), 1, "on the ground: the APU fire horn")
rt:command(FIRE .. "apu/ext_switch_arm")
frames(0.2)
T.equal(get(FIRE .. "apu/ext_switch/pos_arm"), 1, "APU fire switch pulled (unlocked by the fire)")
T.equal(get(FIRE .. "apu_horn"), 0, "switch out: the horn stops")
frames(10)
T.equal(get("sim/operation/failures/rel_apu_fire"), 0, "10 s: the APU bottle discharged, X-Plane's APU fire out")
frames(2)
T.equal(get(FIRE .. "apu/ext_bottle/psi"), 0, "APU bottle empty")
T.near(get(ANNUN, 117), 0.8, 0.01, "APU BTL DISCH light (annunciator 117)")
T.equal(get(ADVISORY, 44), 1, ">BOTTLE LOW APU (ATA26_28 p.130)")
T.equal(get(STATUS, 63), 1, "STATUS BOTTLE LOW APU")
T.equal(get(WARNING, 8), 0, "fire out: FIRE APU cleared")
T.equal(get(FIRE .. "apu_shutdown"), 1, "the APU fire switch still out: shutdown")
rt:command(FIRE .. "apu/ext_switch_arm")
frames(0.2)
T.equal(get(FIRE .. "apu_shutdown"), 0, "APU fire switch pushed in: no shutdown")

-- FIRE/OVHT TEST held 6 s: TEST IN PROG, then FIRE TEST PASS; every fire
-- light; no FIRE message; released, all clear
local seen = {}
local function watch()
    for _, w in ipairs({{"in_prog", 24}, {"pass", 20}, {"fail", 19}, {"fire_eng", 11}}) do
        if get(WARNING, w[2]) == 1 then seen[w[1]] = true end
    end
    if get(LIGHTS, 2) == 1 and get(LIGHTS, 4) == 1 then seen.lights = true end
end
rt:command(FIRE .. "button/fire_ovht_test", 2)
watch()
T.check(seen.in_prog and not seen.pass, "test 2 s: TEST IN PROG")
T.check(seen.lights, "test: the fire lights")
T.check(not seen.fire_eng, "test: no FIRE ENG message (FCOM p.919)")
seen = {}
rt.commands[FIRE .. "button/fire_ovht_test"].handler(0, 0)
frames(5.5)
watch()
T.check(seen.pass and not seen.in_prog and not seen.fail, "test 5.5 s: FIRE TEST PASS")
rt.commands[FIRE .. "button/fire_ovht_test"].handler(2, 5.5)
frames(0.2)
T.equal(get(WARNING, 20), 0, "released: FIRE TEST PASS cleared")
T.equal(get(LIGHTS, 2), 0, "released: the lights out")
-- with a loop failed: FIRE TEST FAIL
rt:set(FIRE .. "fail/loop_b", 8, 1)
rt.commands[FIRE .. "button/fire_ovht_test"].handler(0, 0)
frames(5.5)
T.equal(get(WARNING, 19), 1, "APU loop B failed: FIRE TEST FAIL")
rt.commands[FIRE .. "button/fire_ovht_test"].handler(2, 5.5)
rt:set(FIRE .. "fail/loop_b", 8, 0)
frames(0.2)
-- no power for the detection: STATUS FIRE/OVHT SYS after 20 s
rt:set("laminar/B747/electrical/bus/bat_apu", 0)
frames(21)
T.equal(get(STATUS, 58), 1, "no APU battery bus: STATUS FIRE/OVHT SYS (ATA26_28 p.34)")
rt:set("laminar/B747/electrical/bus/bat_apu", 1)

-- the lower cargo compartments: smoke in zone 1, FIRE CARGO FWD and the
-- FWD light; ARM FWD and DISCH in flight: A and B, the DISCH light,
-- >CGO BTL DISCH, the smoke out (estimate)
local SW = "laminar/B747/button_switch/position"
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set(FIRE .. "fail/cargo_smoke", 0, 1)
frames(0.2)
T.equal(get(WARNING, 10), 1, "smoke in cargo zone 1: FIRE CARGO FWD (FCOM p.921)")
T.near(get(ANNUN, 35), 0.8, 0.01, "CARGO FIRE FWD light (annunciator 35)")
T.equal(get(WARNING, 9), 0, "no FIRE CARGO AFT")
rt:set(SW, 84, 1)               -- ARM FWD (the manipulators' switch position)
rt:set(SW, 86, 1)               -- DISCH held
frames(0.2)
rt:set(SW, 86, 0)
frames(2)
T.equal(get(FIRE .. "cargo/ext_bottle/psi", 0), 0, "ARM FWD, DISCH: cargo bottle A empty")
T.equal(get(FIRE .. "cargo/ext_bottle/psi", 2), 360, "in flight: cargo bottle C waits 30 min")
T.near(get(ANNUN, 37), 0.8, 0.01, "CARGO FIRE DISCH light (annunciator 37)")
T.equal(get(ADVISORY, 51), 1, "in flight, A and B discharged: >CGO BTL DISCH")
T.equal(get(STATUS, 75), 1, "STATUS BTL LOW CARGO A")
T.equal(get(FIRE .. "fail/cargo_smoke", 0), 0, "the agent put the smoke out (estimate)")
T.equal(get(WARNING, 10), 0, "FIRE CARGO FWD cleared")
rt:set(SW, 84, 0)
-- no venturi airflow with the engines running: >CARGO DET AIR
rt:set("laminar/B747/air/duct_pressure_C", 0)
frames(0.2)
T.equal(get(ADVISORY, 49), 1, "no centre duct pressure: >CARGO DET AIR (ATA26_28 p.144)")
rt:set("laminar/B747/air/duct_pressure_C", 30)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
-- the wheel well, a duct leak (with air in the right duct: 2026-11-04), the
-- smoke detectors
rt:set("laminar/B747/air/duct_pressure_L", 30)
rt:set("laminar/B747/air/duct_pressure_R", 30)
rt:set(FIRE .. "fail/wheel_well", 1)
rt:set(FIRE .. "fail/duct_leak", 2, 1)
rt:set(FIRE .. "fail/lav_smoke", 1)
rt:set(FIRE .. "fail/rest_smoke", 1)
frames(0.2)
T.equal(get(WARNING, 21), 1, "FIRE WHEEL WELL (FCOM p.922)")
T.equal(get(CAUTION, 8), 1, "duct leak R: BLD DUCT LEAK R (ATA26_28 p.286)")
T.equal(get(CAUTION, 7), 0, "no BLD DUCT LEAK L")
T.equal(get(ADVISORY, 264), 1, ">SMOKE LAVATORY (FCOM p.923)")
T.equal(get(CAUTION, 52), 1, "SMOKE DR 5 REST")
T.equal(get(CAUTION, 83), 0, "no >SMOKE CREW REST on the P&W airplane (engine type 0)")
-- (2026-12-19, FIRE-16) the GE airplane follows the 570's table: >SMOKE CREW REST
-- (FCOM p.922), not the 109's SMOKE DR 5 REST
rt:set("laminar/B747/engines/type", 1)
frames(0.2)
T.equal(get(CAUTION, 83), 1, "GE: >SMOKE CREW REST (FCOM p.922)")
T.equal(get(CAUTION, 52), 0, "GE: no SMOKE DR 5 REST")
rt:set("laminar/B747/engines/type", 2)
frames(0.2)
T.equal(get(CAUTION, 52), 1, "RR (the 109's table): SMOKE DR 5 REST")
T.equal(get(CAUTION, 83), 0, "RR: no >SMOKE CREW REST")
rt:set("laminar/B747/engines/type", 0)
frames(60)
T.equal(get(STATUS, 80), 1, "STATUS BLD DUCT LEAK R after 60 s")
-- (2026-11-04; PNEU-03) the right duct isolated (no air): the switches cool
-- and the caution goes after 30 s (estimate)
rt:set("laminar/B747/air/duct_pressure_R", 0)
frames(25)
T.equal(get(CAUTION, 8), 1, "duct R without air: BLD DUCT LEAK R while the switches cool")
frames(6)
T.equal(get(CAUTION, 8), 0, "duct R without air 30 s: BLD DUCT LEAK R gone")
T.equal(get(STATUS, 80), 0, "duct R without air 30 s: STATUS BLD DUCT LEAK R gone")
rt:set(FIRE .. "fail/wheel_well", 0)
rt:set(FIRE .. "fail/duct_leak", 2, 0)
rt:set(FIRE .. "fail/lav_smoke", 0)
rt:set(FIRE .. "fail/rest_smoke", 0)
frames(0.2)
T.equal(get(WARNING, 21), 0, "FIRE WHEEL WELL cleared")
T.equal(get(CAUTION, 52) + get(CAUTION, 83), 0, "crew rest smoke cleared: neither caution")
-- the squib test: engine 1's bottle A squib was fired above
rt:command(FIRE .. "squib_test_1", 0.3)
T.near(get(ANNUN, 95), 0, 0.01, "SQUIB TEST 1: engine 1's bottle A squib fired, light dark")
T.near(get(ANNUN, 96), 0.8, 0.01, "SQUIB TEST 1: engine 2's squib light (annunciator 96)")
T.near(get(ANNUN, 102), 0, 0.01, "SQUIB TEST 1: cargo C forward squib fired at touchdown, light dark")
T.near(get(ANNUN, 100), 0, 0.01, "SQUIB TEST 1: cargo A forward squib fired, light dark")
frames(0.5)
T.near(get(ANNUN, 96), 0, 0.01, "released: the squib lights out")
rt:command(FIRE .. "squib_test_2", 0.3)
T.near(get(ANNUN, 102), 0.8, 0.01, "SQUIB TEST 2: cargo C aft squib intact (annunciator 102)")
T.near(get(ANNUN, 99), 0, 0.01, "SQUIB TEST 2: the APU squib fired by the automatic discharge, light dark")
frames(0.5)

-- the AI's cold & dark: full bottles, switches in
rt:set(FIRE .. "init_CD", 1)
frames(0.5)
T.equal(get(FIRE .. "init_CD"), 2, "init_CD done")
T.equal(get(FIRE .. "engine01_02A/ext_bottle/psi"), 600, "init_CD: bottle L A full")
T.near(get(FIRE .. "engine01/ext_switch/pos_arm"), 0, 0.01, "init_CD: fire switch 1 in")

-- (2026-11-04) a bottle leaks (the failure window, notes/ATA-26.md §13):
-- R ENG B (fire/fail/bottle_leak[3]) below its 225 psi switch within 2
-- min, BTL DISCH R B, >BTL LO R ENG B, STATUS BTL LOW R ENG B; repaired, a
-- full bottle
rt:set(FIRE .. "fail/bottle_leak", 3, 1)
frames(60)
T.equal(get(FIRE .. "light/btl_disch", 3), 0, "1 min: still above the switch")
frames(30)
T.equal(get(FIRE .. "light/btl_disch", 3), 1, "the leak: BTL DISCH R B")
T.equal(get(ADVISORY, 322), 1, "the leak: >BTL LO R ENG B")
T.equal(get(STATUS, 62), 1, "the leak: STATUS BTL LOW R ENG B")
T.equal(get(FIRE .. "light/btl_disch", 2), 0, "R A not leaking")
rt:set(FIRE .. "fail/bottle_leak", 3, 0)
frames(0.5)
T.equal(get(FIRE .. "light/btl_disch", 3), 0, "repaired: a full bottle, no BTL DISCH")
T.equal(get(ADVISORY, 322), 0, "repaired: no >BTL LO")
-- the APU bottle (fire/fail/bottle_leak[4]): >BOTTLE LOW APU
rt:set(FIRE .. "fail/bottle_leak", 4, 1)
frames(121)
T.equal(get(ADVISORY, 44), 1, "the APU bottle leaked: >BOTTLE LOW APU")
rt:set(FIRE .. "fail/bottle_leak", 4, 0)
frames(0.5)
T.equal(get(ADVISORY, 44), 0, "repaired: no >BOTTLE LOW APU")

-- (2026-12-04, N19-FAIL-01) a squib failed open (fire/fail/squib, notes/
-- ATA-26.md §14): engine 3's squib on bottle R B ([5]) dark on SQUIB TEST 2
-- (annunciator 97), engine 4's lit; the switch rotated to B, nothing into
-- engine 3 and R B full; cleared, its light back
rt:set(FIRE .. "fail/squib", 5, 1)
frames(0.1)
rt:command(FIRE .. "squib_test_2", 0.3)
T.near(get(ANNUN, 97), 0, 0.01, "squib R B for engine 3 open: SQUIB TEST 2 light 3 dark")
T.near(get(ANNUN, 98), 0.8, 0.01, "SQUIB TEST 2: light 4 lit")
frames(0.5)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 2, 0)
frames(0.2)
rt:command(FIRE .. "engine03/ext_switch_arm")
frames(1)
T.near(get(FIRE .. "engine03/ext_switch/pos_arm"), 1, 0.01, "FUEL CONTROL 3 CUTOFF: fire switch 3 pulled")
rt:command(FIRE .. "engine03/ext_switch_B")
frames(0.2)
T.equal(get(EXT, 2), 0, "engine 3 rotated to B, its squib open: no extinguisher")
frames(2)
T.equal(get(FIRE .. "engine03_04B/ext_bottle/psi"), 600, "bottle R B full")
T.equal(get(FIRE .. "light/btl_disch", 3), 0, "no BTL DISCH R B")
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 2, 1)
rt:set(FIRE .. "fail/squib", 5, 0)
frames(0.1)
rt:command(FIRE .. "squib_test_2", 0.3)
T.near(get(ANNUN, 97), 0.8, 0.01, "cleared: SQUIB TEST 2 light 3 lit")
frames(0.5)

-- every X-Plane dataref the fire module wrote is writable (DataRefs.txt)
local writable = {}
local file = assert(io.open(xtlua.xplane_root .. "/Resources/plugins/DataRefs.txt", "rb"))
for line in file:lines() do
    local name, w = line:match("^(%S+)\t%S+\t(%S+)")
    if name then writable[name] = w == "y" end
end
file:close()
file = assert(io.open("plugins/xtlua/scripts/B747.35.xt.fire/B747.35.xt.fire.lua", "rb"))
local glue = file:read("*a")
file:close()
for name in pairs(rt.written) do
    if name:sub(1, 4) == "sim/" and glue:find('"' .. name .. '"', 1, true) then
        T.check(writable[name], "the fire module writes a read-only X-Plane dataref: " .. name)
    end
end

T.done()
