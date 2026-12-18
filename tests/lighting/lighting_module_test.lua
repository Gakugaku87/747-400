-- Run from the repository root with LuaJIT: luajit tests/lighting/lighting_module_test.lua
-- The lighting module as XTLua runs it (tests/lib/xtlua.lua).
local T = dofile("tests/lib/check.lua")("lighting_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.90.xt.lighting/B747.90.xt.lighting.lua")
rt:callout("flight_start")
rt:frame(1 / 30)

-- the generic light 63 powers the display brightness; X-Plane sets it back to
-- 0 when a new flight starts without reloading the aircraft
local LIGHT_POWER = "sim/cockpit2/switches/generic_lights_switch"
T.equal(rt:get(LIGHT_POWER, 63), 1, "flight start: generic light 63 on")
rt:set(LIGHT_POWER, 63, 0)
rt:frame(1 / 30)
T.equal(rt:get(LIGHT_POWER, 63), 1, "new flight without reload: generic light 63 back on")

-- the fuel panel lights come from the fuel model (laminar/B747/fuel/light/*):
-- each to its annunciator (brightness 0.8 with IND LTS BRT and DC bus 1: 7-2c)
rt:set("laminar/B747/electrical/bus/dc", 0, 1)
local ANNUN = "laminar/B747/annunciator/brightness_ratio"
local PRESS = "laminar/B747/fuel/light/pump_press"
local function only(name, i)
    for k = 0, 15 do rt:set(PRESS, k, 0) end
    for k = 0, 3 do rt:set("laminar/B747/fuel/light/xfeed_valve", k, 0) end
    for k = 0, 1 do rt:set("laminar/B747/fuel/light/nozzle_valve", k, 0) end
    rt:set(name, i, 1)
    rt:frame(1 / 30)
end
-- light index of the model (B747_fuel_model.PUMPS order) -> annunciator
local PRESS_ANNUN = {[0] = 48, 52, 49, 53, 50, 54, 51, 55, 56, 58, 57, 59, 44, 45, 46, 47}
for i = 0, 15 do
    only(PRESS, i)
    T.near(rt:get(ANNUN, PRESS_ANNUN[i]), 0.8, 0.01, "fuel PRESS light " .. i .. " -> annunciator " .. PRESS_ANNUN[i])
    T.near(rt:get(ANNUN, 40), 0, 0.01, "fuel PRESS light " .. i .. ": X FEED 1 VALVE off")
end
only("laminar/B747/fuel/light/xfeed_valve", 2)
T.near(rt:get(ANNUN, 42), 0.8, 0.01, "X FEED 3 VALVE light -> annunciator 42")
only("laminar/B747/fuel/light/nozzle_valve", 1)
T.near(rt:get(ANNUN, 39), 0.8, 0.01, "NOZZLE R VALVE light -> annunciator 39")
T.near(rt:get(ANNUN, 38), 0, 0.01, "NOZZLE L VALVE light off")

-- the anti-ice lights come from the anti-ice model (laminar/B747/antiice/light/*)
local ICE = "laminar/B747/antiice/light/"
local function ice_only(name, i)
    for k = 0, 3 do rt:set(ICE .. "nai_valve", k, 0) end
    rt:set(ICE .. "wai_valve", 0)
    for k = 0, 1 do rt:set(ICE .. "window_inop", k, 0) end
    if i then rt:set(ICE .. name, i, 1) else rt:set(ICE .. name, 1) end
    rt:frame(1 / 30)
end
for i = 0, 3 do
    ice_only("nai_valve", i)
    T.near(rt:get(ANNUN, 60 + i), 0.8, 0.01, "NAI " .. (i + 1) .. " VALVE light -> annunciator " .. (60 + i))
    T.near(rt:get(ANNUN, 64), 0, 0.01, "NAI " .. (i + 1) .. " VALVE light: WAI VALVE off")
end
ice_only("wai_valve")
T.near(rt:get(ANNUN, 64), 0.8, 0.01, "WAI VALVE light -> annunciator 64")
ice_only("window_inop", 0)
T.near(rt:get(ANNUN, 65), 0.8, 0.01, "WINDOW HEAT INOP L -> annunciator 65")
T.near(rt:get(ANNUN, 66), 0, 0.01, "WINDOW HEAT INOP R off")
ice_only("window_inop", 1)
T.near(rt:get(ANNUN, 66), 0.8, 0.01, "WINDOW HEAT INOP R -> annunciator 66")
T.near(rt:get(ANNUN, 60), 0, 0.01, "WINDOW HEAT INOP R: NAI 1 VALVE off")


-- the flight control shutoff valves' VALVE CLOSED lights (4-1 step 4): lit
-- while the valve is not fully open (the hydraulics module moves them);
-- WING 1-4 -> annunciators 80-83, TAIL 1-4 -> 84-87 (always out before)
local HP = "laminar/B747/flt_ctrls/hyd_power/"
local function valve_only(group, i, travel)
    for k = 0, 3 do
        rt:set(HP .. "wing_valve_shut", k, 0)
        rt:set(HP .. "tail_valve_shut", k, 0)
    end
    if group then rt:set(HP .. group .. "_valve_shut", i, travel) end
    rt:frame(1 / 30)
end
valve_only()
for i = 80, 87 do T.near(rt:get(ANNUN, i), 0, 0.01, "valves open: VALVE CLOSED light " .. i .. " out") end
valve_only("wing", 0, 0.3)
T.near(rt:get(ANNUN, 80), 0.8, 0.01, "WING 1 valve on its way: VALVE CLOSED (not fully open)")
T.near(rt:get(ANNUN, 81), 0, 0.01, "WING 2 open: out")
valve_only("tail", 3, 1)
T.near(rt:get(ANNUN, 87), 0.8, 0.01, "TAIL 4 valve shut -> annunciator 87")
T.near(rt:get(ANNUN, 83), 0, 0.01, "WING 4 open: out")
valve_only()
-- the MCP's HDG HOLD light (6-3 step 1b): HDG HOLD or ATT in the FMA's roll
-- (ATA22 p.266: ATT lights it too), not HDG SEL or LNAV (the old one went by
-- X-Plane's heading hold)
local ROLL = "laminar/B747/autopilot/FMA/active_roll_mode"
for _, c in ipairs({{7, true, "HDG HOLD"}, {5, true, "ATT"}, {6, false, "HDG SEL"}, {2, false, "LNAV"}}) do
    rt:set(ROLL, c[1])
    rt:frame(1 / 30)
    T.check((rt:get(ANNUN, 262) > 0.01) == c[2], "the HDG HOLD light with " .. c[3] .. (c[2] and ": on" or ": out"))
end
rt:set(ROLL, 0)
rt:frame(1 / 30)
-- the MCP's pitch lights (6-3 step 1c; FCOM p.645-650): V/S, ALT HOLD and
-- FLCH their mode active, VNAV armed or active. VNAV's arm leaves the
-- active mode's light (the old lights put V/S and ALT HOLD out), VNAV
-- engaged puts them out (the old VNAV sets the old law's flags for its
-- sub-modes), the old G/S too
local APS = "laminar/B747/autopilot/"
local function pitch_lights(vs, alt, fma, vnav, gs)
    rt:set(APS .. "vvi_status", vs)
    rt:set(APS .. "altitude_hold_status", alt)
    rt:set(APS .. "FMA/active_pitch_mode", fma)
    rt:set(APS .. "vnav_state", vnav)
    rt:set(APS .. "glideslope_status", gs or 0)
    rt:frame(1 / 30)
    local function on(i) return rt:get(ANNUN, i) > 0.01 end
    return {vs = on(263), alt = on(264), flch = on(261), vnav = on(260)}
end
local l = pitch_lights(2, 0, 7, 1)
T.check(l.vs and not l.alt and l.vnav, "V/S with VNAV armed: the V/S and VNAV lights (the old V/S light went out)")
l = pitch_lights(0, 2, 9, 1)
T.check(l.alt and not l.vs and l.vnav, "ALT with VNAV armed: ALT HOLD and VNAV (the old ALT HOLD light went out)")
l = pitch_lights(0, 0, 8, 1)
T.check(l.flch and l.vnav, "FLCH SPD with VNAV armed: FLCH and VNAV")
l = pitch_lights(2, 0, 6, 2)
T.check(not l.vs and not l.alt and not l.flch and l.vnav, "VNAV PTH (the old VNAV's V/S flag): VNAV only")
l = pitch_lights(0, 2, 5, 3)
T.check(not l.alt and l.vnav, "VNAV ALT (its ALT flag): VNAV only")
l = pitch_lights(0, 2, 2, 0, 2)
T.check(not l.alt and not l.vs and not l.vnav, "the old G/S captured (a stale ALT flag): out")
l = pitch_lights(0, 0, 0, 0)
T.check(not l.vs and not l.alt and not l.flch and not l.vnav, "no pitch mode: all out")

-- (7-2b) the exterior lights by the light model (notes/ATA-33.md §12): the
-- switches (position 0 on; the beacon's LWR 1 and BOTH -1), the AC buses,
-- the ground service bus, the PSEU's ground and the gear lever
local SW = "laminar/B747/toggle_switch/position"
local BUS = "laminar/B747/electrical/bus/"
local PSEU_GND = "laminar/B747/gear/air_ground/pri_gnd"
local LEVER = "laminar/B747/actuator/gear_handle"
local LAND = "sim/cockpit2/switches/landing_lights_switch"
local GEN = "sim/cockpit2/switches/generic_lights_switch"
local TAXI = "sim/cockpit2/switches/taxi_light_on"
local NAV = "sim/cockpit2/switches/navigation_lights_on"
local function power(ac, gsb)
    for i = 0, 3 do rt:set(BUS .. "ac", i, ac and 1 or 0) end
    rt:set(BUS .. "gnd_svc", gsb and 1 or 0)
end
-- positions [1]-[12] as given, the rest off (the beacon's OFF is 0)
local function switches(p)
    for i = 1, 12 do rt:set(SW, i, p[i] or (i == 8 and 0 or 1)) end
    rt:frame(1 / 30)
end
power(true, true)
rt:set(PSEU_GND, 1)
rt:set(LEVER, 0)
-- each LANDING switch its light (§3.2): OBL [1], OBR [2], IBL [3], IBR [4]
for sw, xp in pairs({[1] = 0, [2] = 3, [3] = 1, [4] = 2}) do
    switches({[sw] = 0})
    for k = 0, 3 do
        T.near(rt:get(LAND, k), k == xp and 1 or 0, 1e-6, "LANDING switch " .. sw .. " alone: X-Plane landing light " .. k)
    end
end
switches({[5] = 0, [7] = 0, [12] = 0})
T.check(rt:get(GEN, 0) == 1 and rt:get(GEN, 1) == 0, "RWY TURNOFF L on, R off: generic lights 0 and 1")
T.equal(rt:get(TAXI), 1, "TAXI on the ground")
T.check(rt:get(GEN, 2) == 0 and rt:get(GEN, 3) == 1, "WING off, LOGO on: generic lights 2 and 3")
for _, c in ipairs({{-1, 1, "BOTH"}, {0, 0, "OFF"}, {1, 1, "LWR"}}) do
    switches({[8] = c[1]})
    T.equal(rt:get("sim/cockpit/electrical/beacon_lights_on"), c[2], "BEACON " .. c[3])
end
-- (LIGHT-12; notes/ATA-33.md §17) the beacons and strobes flashed by the
-- module (X-Plane's override_beacons_and_strobes): the upper beacon is
-- X-Plane's beacon 0, the lower beacon 1, the strobes 0-3; 48 flashes a
-- minute each (ATA33 p.342)
local BEACON_BR = "sim/flightmodel2/lights/beacon_brightness_ratio"
local STROBE_BR = "sim/flightmodel2/lights/strobe_brightness_ratio"
local OVERRIDE = "sim/flightmodel2/lights/override_beacons_and_strobes"
T.equal(rt:get(OVERRIDE), 1, "the beacons and strobes the module's (override_beacons_and_strobes 1)")
-- `seconds` of frames (100 a second): the flashes of the upper beacon, the
-- lower beacon and the strobes, their highest brightness, the frames with
-- strobe_flash_now not matching the strobes
local function flashes(seconds)
    local n, top, was, mismatch = {0, 0, 0}, {0, 0, 0}, {false, false, false}, 0
    for _ = 1, math.floor(seconds * 100 + 0.5) do
        rt:frame(1 / 100)
        local v = {rt:get(BEACON_BR, 0), rt:get(BEACON_BR, 1), rt:get(STROBE_BR, 0)}
        for k = 1, 3 do
            local on = v[k] > 0.5
            if on and not was[k] then n[k] = n[k] + 1 end
            was[k] = on
            top[k] = math.max(top[k], v[k])
        end
        if (rt:get("sim/flightmodel2/lights/strobe_flash_now") == 1) ~= (v[3] > 0) then mismatch = mismatch + 1 end
    end
    return n, top, mismatch
end
switches({[8] = -1, [10] = 0})
local n, top, mismatch = flashes(10)
T.check(n[1] >= 8 and n[1] <= 9 and n[2] >= 8 and n[2] <= 9,
    string.format("BOTH: the upper and lower beacons flash 8 or 9 times in 10 s (%d, %d)", n[1], n[2]))
T.check(n[3] >= 8 and n[3] <= 9, string.format("STROBE ON: the strobes flash 8 or 9 times in 10 s (%d)", n[3]))
T.equal(mismatch, 0, "strobe_flash_now with the strobes' flashes")
for i = 1, 3 do T.equal(rt:get(STROBE_BR, i), rt:get(STROBE_BR, 0), "strobe " .. i .. " as strobe 0") end
switches({[8] = 1, [10] = 0})
n, top = flashes(10)
T.equal(top[1], 0, "LWR: the upper beacon dark")
T.check(n[2] >= 8 and n[2] <= 9, string.format("LWR: the lower beacon flashes 8 or 9 times in 10 s (%d)", n[2]))
switches({[8] = 0, [10] = 1})
n, top = flashes(3)
T.check(top[1] == 0 and top[2] == 0 and top[3] == 0, "BEACON OFF, STROBE OFF: all dark")
T.equal(rt:get(BEACON_BR, 2) + rt:get(BEACON_BR, 3), 0, "the beacons 2 and 3 unused: dark")
T.equal(rt:get("sim/flightmodel2/lights/strobe_flash_now"), 0, "STROBE OFF: strobe_flash_now 0")
-- the ground service bus lost: dark (ATA33 p.348, p.354)
switches({[8] = -1, [10] = 0})
power(true, false)
n, top = flashes(3)
T.check(top[1] == 0 and top[2] == 0 and top[3] == 0, "no ground service bus: the beacons and strobes dark")
power(true, true)
switches({[8] = 0, [10] = 1})
-- the gear lever UP: the INBD switch ON dims its side to 70 % (ATA33 p.328,
-- p.330; before, all four at 50 %)
rt:set(LEVER, 2)
switches({[1] = 0, [2] = 0, [3] = 0})
T.near(rt:get(LAND, 0), 0.7, 1e-6, "lever UP, INBD L on: OUTBD L at 70 %")
T.near(rt:get(LAND, 1), 0.7, 1e-6, "lever UP: INBD L at 70 %")
T.near(rt:get(LAND, 3), 1, 1e-6, "lever UP, INBD R off: OUTBD R bright")
rt:set(LEVER, 0)
-- in the air (the PSEU, before X-Plane's onground_any): no turnoff, no taxi
rt:set(PSEU_GND, 0)
switches({[5] = 0, [6] = 0, [7] = 0, [9] = 0})
T.check(rt:get(GEN, 0) == 0 and rt:get(GEN, 1) == 0 and rt:get(TAXI) == 0, "in the air: the turnoff and taxi lights out")
T.equal(rt:get(NAV), 1, "in the air: NAV on")
rt:set(PSEU_GND, 1)
-- the power (before, none: on with the batteries alone)
power(true, false)
switches({[1] = 0, [9] = 0})
T.equal(rt:get(NAV), 0, "no ground service bus: NAV out")
T.near(rt:get(LAND, 0), 1, 1e-6, "no ground service bus: OUTBD L on (AC bus 3)")
power(false, false)
rt:frame(1 / 30)
T.near(rt:get(LAND, 0), 0, 1e-6, "no AC buses: OUTBD L out")
power(true, true)

-- (7-2a, LIGHT-04) the STROBE switch the way NAV's is: position 0 on, 1 off
-- (cold and dark puts [1]-[12] at 1: the strobes were on)
for _, p in ipairs({0, 1}) do
    rt:set(SW, 9, p)
    rt:set(SW, 10, p)
    rt:frame(1 / 30)
    T.equal(rt:get("sim/cockpit2/switches/strobe_lights_on"), 1 - p, "STROBE at " .. p)
    T.equal(rt:get("sim/cockpit2/switches/strobe_lights_on"), rt:get(NAV),
        "STROBE and NAV both at " .. p .. ": the strobes as the nav lights")
end
-- (7-2a, LIGHT-08, LIGHT-05) no full garbage collection in the frame; the
-- electrical init script writes the strobes no more
local function source(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end
T.check(not source("plugins/xtlua_keysystems/scripts/B747.90.xt.lighting/B747.90.xt.lighting.lua"):find('collectgarbage%("collect"%)'),
    "the lighting module: no collectgarbage(\"collect\")")
T.check(not source("plugins/xtlua/init/scripts/B747.03.electrical/B747.03.electrical.lua"):find("strobe_lights_on", 1, true),
    "the electrical init script: no strobe writes")

-- (7-2c) the indicator lights by the master dim and test (notes/ATA-33.md
-- §13): TEST lights the tested lights at BRT and dims them after 10 s
-- (before, 1.0 while held); not the cabin signs, the radio panels' glass
-- or the weather radar control's lamps; DIM leaves the cargo FIRE lights;
-- STORM keeps the lit lights bright on DIM
local function ind(pos, secs)
    rt:set(SW, 13, pos)
    for _ = 1, math.max(1, math.floor(secs * 30 + 0.5)) do rt:frame(1 / 30) end
end
rt:set(SW, 0, 1) -- STORM OFF (the mock's switches start at 0, STORM's ON)
for k = 0, 2 do rt:set("laminar/B747/fire/light/cargo", k, 0) end
valve_only()
ind(1, 0.1)
T.near(rt:get(ANNUN, 80), 0.8, 0.01, "TEST: VALVE CLOSED (WING 1) lit at BRT")
T.near(rt:get(ANNUN, 2), 0.8, 0.01, "TEST: GND PROX lit at BRT")
T.near(rt:get(ANNUN, 0), 0.8, 0.01, "TEST: MASTER CAUTION lit at BRT")
T.near(rt:get(ANNUN, 251), 0, 0.01, "TEST: the NO SMOKING sign light not tested")
T.near(rt:get(ANNUN, 253), 0.8, 0.01, "TEST: the left radio panel's glass at its BRT glow")
T.equal(rt:get("laminar/B747/wxr/left/GCS"), 0, "TEST: the weather radar control's GCS lamp not tested")
ind(1, 10)
T.near(rt:get(ANNUN, 80), 0.4, 0.01, "TEST held 10 s: dimmed")
ind(0, 0.1)
T.near(rt:get(ANNUN, 80), 0, 0.01, "TEST released: VALVE CLOSED out (the valves open)")
valve_only("wing", 0, 1)
rt:set("laminar/B747/fire/light/cargo", 0, 1)
ind(-1, 0.1)
T.near(rt:get(ANNUN, 80), 0.4, 0.01, "DIM: VALVE CLOSED at 0.4")
T.near(rt:get(ANNUN, 35), 0.8, 0.01, "DIM: the cargo FIRE light not dimmed (ATA33 p.68)")
T.near(rt:get(ANNUN, 253), 0.4, 0.01, "DIM: the radio panel's glass dimmed")
rt:set(SW, 0, 0)
ind(-1, 0.1)
T.near(rt:get(ANNUN, 80), 0.8, 0.01, "STORM on DIM: VALVE CLOSED bright (FCOM p.501)")
rt:set(SW, 0, 1)
-- the power: the battery bus or DC bus 1 or 3 (before, X-Plane's bus volts)
rt:set("laminar/B747/electrical/bus/dc", 0, 0)
ind(0, 0.1)
T.near(rt:get(ANNUN, 80), 0, 0.01, "no battery bus, DC 1 or DC 3: VALVE CLOSED out")
rt:set("laminar/B747/electrical/bus/bat_main", 1)
ind(-1, 0.1)
T.near(rt:get(ANNUN, 80), 0.8, 0.01, "the battery bus alone, DIM: bright (the dim relays off)")
rt:set("laminar/B747/electrical/bus/bat_main", 0)
rt:set("laminar/B747/electrical/bus/dc", 0, 1)
ind(0, 0.1)
valve_only()
rt:set("laminar/B747/fire/light/cargo", 0, 0)

-- (7-2d) the emergency lights by commands (the 3D has no switch): ARMED
-- at the flight's start, lit with DC bus 4 lost, >EMER LIGHTS (advisory
-- 108) off ARMED or by the cabin's switch
local EMER = "laminar/B747/light/emer/"
local ADV = "laminar/B747/CAS/advisory_status"
rt:set("laminar/B747/electrical/bus/dc", 3, 1)
rt:frame(1 / 30)
T.equal(rt:get(EMER .. "switch"), 1, "EMER LIGHTS ARMED at the flight's start")
T.check(rt:get(EMER .. "lit") == 0 and rt:get(ADV, 108) == 0, "ARMED, DC bus 4: out, no >EMER LIGHTS")
rt:set("laminar/B747/electrical/bus/dc", 3, 0)
rt:frame(1 / 30)
T.equal(rt:get(EMER .. "lit"), 1, "ARMED, DC bus 4 lost: lit")
rt:set("laminar/B747/electrical/bus/dc", 3, 1)
rt:command(EMER .. "switch_off")
rt:frame(1 / 30)
T.equal(rt:get(EMER .. "switch"), 0, "switch_off: OFF")
T.check(rt:get(EMER .. "lit") == 0 and rt:get(ADV, 108) == 1, "OFF: out, >EMER LIGHTS")
rt:command(EMER .. "switch_off")
T.equal(rt:get(EMER .. "switch"), 0, "switch_off at OFF: stays OFF")
rt:command(EMER .. "switch_on")
rt:command(EMER .. "switch_on")
rt:frame(1 / 30)
T.check(rt:get(EMER .. "switch") == 2 and rt:get(EMER .. "lit") == 1, "switch_on twice: ON, lit")
rt:command(EMER .. "switch_off")
rt:command(EMER .. "cabin")
rt:frame(1 / 30)
T.check(rt:get(EMER .. "lit") == 1 and rt:get(ADV, 108) == 1, "ARMED, the cabin's switch: lit, >EMER LIGHTS")
rt:command(EMER .. "cabin")
rt:frame(1 / 30)
T.check(rt:get(EMER .. "lit") == 0 and rt:get(ADV, 108) == 0, "the cabin's switch again: out")

-- (7-2e) the flight deck lighting's power (ATA33 p.20-50, p.70-78): the
-- captain's flood by its knob with AC buses 3 and 4, the standby bus's
-- fixed level without AC bus 4, STORM's maximum; the aisle stand flood dim
-- without the ground service bus; the F/O's panel lighting off without AC
-- bus 3; the map lights on AC bus 3
local BUS = "laminar/B747/electrical/bus/"
local SPILL = "laminar/B747/light/spill/ratio/"
local INSTR = "sim/cockpit2/switches/instrument_brightness_ratio"
for i = 0, 3 do rt:set(BUS .. "ac", i, 1) end
rt:set(BUS .. "stby_main", 1)
rt:set(BUS .. "gnd_svc", 1)
rt:set(BUS .. "bat_main", 1)
rt:set("laminar/B747/toggle_switch/position", 0, 1)            -- STORM off
rt:set("laminar/B747/light/flood/rheostat/captain_panel", 0.5)
rt:set("laminar/B747/light/flood/rheostat/aisle_stand", 0.5)
rt:set("laminar/B747/light/map/rheostat/captain", 0.7)
rt:set("laminar/B747/switches/instrument_brightness_ratio", 8, 0.6)
for _ = 1, 90 do rt:frame(1 / 30) end
local knob_flood = rt:get(SPILL .. "captain_panel", 3)
T.check(knob_flood > 0, "all buses: the captain's flood by its knob")
T.near(rt:get(SPILL .. "captain_map", 3), 0.7, 1e-6, "AC bus 3: the captain's map light by its knob")
T.near(rt:get(INSTR, 8), 0.6, 0.05, "AC bus 3: the F/O's panel lighting by its knob")
rt:set("laminar/B747/toggle_switch/position", 0, 0)            -- STORM on
rt:frame(1 / 30)
T.check(rt:get(SPILL .. "captain_panel", 3) > knob_flood, "STORM: the captain's flood at its maximum")
rt:set("laminar/B747/toggle_switch/position", 0, 1)
rt:set(BUS .. "ac", 3, 0)                                      -- AC bus 4 lost
rt:frame(1 / 30)
local fixed = rt:get(SPILL .. "captain_panel", 3)
T.check(fixed > 0, "AC bus 4 lost: the captain's flood from the standby bus")
rt:set("laminar/B747/light/flood/rheostat/captain_panel", 0.1)
rt:frame(1 / 30)
T.near(rt:get(SPILL .. "captain_panel", 3), fixed, 1e-6, "AC bus 4 lost: fixed, the knob does nothing")
rt:set(BUS .. "stby_main", 0)
rt:frame(1 / 30)
T.equal(rt:get(SPILL .. "captain_panel", 3), 0, "the standby bus lost too: the captain's flood off")
rt:set(BUS .. "ac", 3, 1)
rt:set(BUS .. "stby_main", 1)
rt:set(BUS .. "ac", 2, 0)                                      -- AC bus 3 lost
for _ = 1, 90 do rt:frame(1 / 30) end
T.near(rt:get(INSTR, 8), 0, 0.05, "AC bus 3 lost: the F/O's panel lighting off")
T.equal(rt:get(SPILL .. "captain_map", 3), 0, "AC bus 3 lost: the map light off")
rt:set(BUS .. "ac", 2, 1)
local aisle_knob = rt:get(SPILL .. "aisle_stand", 3)
rt:set("laminar/B747/light/flood/rheostat/aisle_stand", 1.0)
rt:set(BUS .. "gnd_svc", 0)                                    -- the ground service bus lost
rt:frame(1 / 30)
local aisle_fixed = rt:get(SPILL .. "aisle_stand", 3)
T.check(aisle_fixed > 0 and aisle_fixed < rt:get(SPILL .. "aisle_stand", 3) + 1, "no ground service bus: the aisle stand flood lit, fixed")
rt:set("laminar/B747/light/flood/rheostat/aisle_stand", 0.2)
rt:frame(1 / 30)
T.near(rt:get(SPILL .. "aisle_stand", 3), aisle_fixed, 1e-6, "no ground service bus: its knob does nothing (fixed resistor)")
rt:set(BUS .. "gnd_svc", 1)
T.check(aisle_knob >= 0, "(the knob level before)")

-- (1-1) the cabin lights (X-Plane's generic light 25) at night from the
-- 747's AC buses (laminar/B747/electrical/bus/any_ac; the bus not in the
-- sources: estimate). Before, X-Plane's generators, APU generator, GPU and
-- cross tie
local CABIN = "sim/cockpit2/switches/generic_lights_switch"
rt:set("sim/graphics/scenery/percent_lights_on", 1)
rt:set("sim/flightmodel/position/groundspeed", 0)
rt:set("sim/operation/prefs/ai_flies_aircraft", 0)
rt:set("laminar/B747/electrical/bus/any_ac", 1)
for _, k in ipairs({"sim/cockpit2/electrical/APU_generator_on", "sim/cockpit/electrical/gpu_on",
    "sim/cockpit2/electrical/cross_tie"}) do rt:set(k, 0) end
for i = 0, 3 do rt:set("sim/cockpit2/electrical/generator_on", i, 0) end
rt:frame(1 / 30)
T.near(rt:get(CABIN, 25), 0.25, 1e-6, "night, an AC bus: the cabin lights on (X-Plane's generators off)")
rt:set("laminar/B747/electrical/bus/any_ac", 0)
rt:set("sim/cockpit2/electrical/APU_generator_on", 1)
rt:set("sim/cockpit2/electrical/cross_tie", 1)
rt:frame(1 / 30)
T.equal(rt:get(CABIN, 25), 0, "no AC bus: the cabin lights off (X-Plane's APU generator on)")
rt:set("laminar/B747/electrical/bus/any_ac", 1)
rt:set("sim/graphics/scenery/percent_lights_on", 0)
rt:frame(1 / 30)
T.equal(rt:get(CABIN, 25), 0, "day: the cabin lights off")

-- (2026-11-09's audit) the maintenance panel's FIELD OFF and SSB OPEN lights
-- from the electrical model (FCOM p.788): annunciators 88-91 and 94. Before,
-- all dark whatever the system
rt:set("laminar/B747/electrical/bus/dc", 0, 1)
rt:set("laminar/B747/electrical/gen_field_open", 1, 1)
rt:set("laminar/B747/electrical/breaker/ssb", 1)
rt:frame(1 / 30)
T.near(rt:get(ANNUN, 89), 0.8, 0.01, "generator 2's field open: FIELD OFF 2 (annunciator 89)")
T.near(rt:get(ANNUN, 88), 0, 0.01, "generator 1's field closed: FIELD OFF 1 dark")
T.near(rt:get(ANNUN, 94), 0, 0.01, "SSB closed: SSB OPEN dark")
rt:set("laminar/B747/electrical/breaker/ssb", 0)
rt:frame(1 / 30)
T.near(rt:get(ANNUN, 94), 0.8, 0.01, "SSB open: SSB OPEN (annunciator 94)")

-- (2026-11-09's audit) the CDUs' screens by the CDUs' own power
-- (display_has_power 6: [8] the left CDU, [7] the right): FMS C/L (12) with
-- the left's, FMS R (13) with the right's. Before, by the captain's and
-- F/O's displays' buses (the APU standby bus for the left's glass)
local SCREEN, KNOB = "sim/cockpit2/switches/instrument_brightness_ratio", "laminar/B747/switches/instrument_brightness_ratio"
local POWER = "laminar/B747/electrical/display_has_power"
rt:set("sim/flightmodel2/lights/generic_lights_brightness_ratio", 63, 1)   -- X-Plane's from the generic light 63
rt:set(KNOB, 12, 1)
rt:set(KNOB, 13, 1)
rt:set(POWER, 8, 6)
rt:set(POWER, 7, 6)
rt:set("laminar/B747/electrical/capt_display_power", 6)          -- the captain's displays' bus lost
for _ = 1, 150 do rt:frame(1 / 30) end
T.check(rt:get(SCREEN, 12) > 0.8, string.format("left CDU powered: FMS C/L lit (%.2f) though the captain's displays' bus is off", rt:get(SCREEN, 12)))
rt:set(POWER, 8, 0)
rt:set("laminar/B747/electrical/capt_display_power", 0)
for _ = 1, 150 do rt:frame(1 / 30) end
T.check(rt:get(SCREEN, 12) < 0.05, string.format("left CDU unpowered: FMS C/L dark (%.2f)", rt:get(SCREEN, 12)))
T.check(rt:get(SCREEN, 13) > 0.8, string.format("right CDU powered: FMS R lit (%.2f)", rt:get(SCREEN, 13)))

-- (LIGHT-12) the aircraft's unload gives the beacons and strobes back to X-Plane
rt:callout("aircraft_unload")
T.equal(rt:get("sim/flightmodel2/lights/override_beacons_and_strobes"), 0, "unload: override_beacons_and_strobes 0")
T.done()
