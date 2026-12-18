-- B747 lights probe for FlyWithLua NG+ (X-Plane 12): X-Plane's beacon and
-- strobe brightness frame by frame (sim/flightmodel2/lights/*_brightness_ratio,
-- 4 each), to see their flashes' period, length and shape (notes/ATA-33.md
-- section 17: the beacons' LWR and BOTH, LIGHT-12).
-- Part of the 747-400 overhaul flight-test kit (docs/overhaul/TESTING.md).
-- The master copy lives in the aircraft repository at tests/flight/fwl/;
-- copy it to X-Plane 12/Resources/plugins/FlyWithLua/Scripts/ to use it.
--
-- Commands (also reachable through the X-Plane Web API):
--   FlyWithLua/B747_lights_probe/record   record 40 s, one line a frame
--   FlyWithLua/B747_lights_probe/shot_beacon   X-Plane's screenshot at the
--       beacons' next flash (beacon 0 or 1 rising to full brightness)
--   FlyWithLua/B747_lights_probe/shot_strobe   the same at the strobes' (strobe 0)
-- A flash lasts about 0.065 s (5 or 6 frames), so a screenshot at a moment
-- rarely shows it: the shot commands wait for the next flash's first frame
-- and give up after 5 s without one (the kit's shot step's "via").
-- Output/B747_flighttest/lights_probe.csv gets the lines (X-Plane's running
-- time, the beacons 0-3, the strobes 0-3, strobe_flash_now, the switches
-- beacon_lights_on and strobe_lights_on, override_beacons_and_strobes, the
-- 747's BEACON and STROBE switches: laminar/B747/toggle_switch/position[8]
-- and [10]), a scenario switching the lights while it records;
-- lights_probe_done.txt the number of lines when it is done.
-- tests/flight/tools/lights_probe_read.lua reads the record.
-- It does nothing until commanded.

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true)
    or XPLMFindDataRef("laminar/B747/toggle_switch/position") == nil then
    logMsg("B747 lights probe: not the 747-400, inactive")
    return
end

local OUT_DIR = SYSTEM_DIRECTORY .. "Output/B747_flighttest/"
local RECORD_S = 40

local b747lp_beacon = dataref_table("sim/flightmodel2/lights/beacon_brightness_ratio")
local b747lp_strobe = dataref_table("sim/flightmodel2/lights/strobe_brightness_ratio")
local b747lp_flash = dataref_table("sim/flightmodel2/lights/strobe_flash_now")
local b747lp_beacon_sw = dataref_table("sim/cockpit/electrical/beacon_lights_on")
local b747lp_strobe_sw = dataref_table("sim/cockpit2/switches/strobe_lights_on")
local b747lp_override = dataref_table("sim/flightmodel2/lights/override_beacons_and_strobes")
local b747lp_time = dataref_table("sim/time/total_running_time_sec")
local b747lp_pos = dataref_table("laminar/B747/toggle_switch/position")

local b747lp_file, b747lp_t0, b747lp_lines = nil, 0, 0

function B747LP_record()
    if b747lp_file then return end
    b747lp_file = io.open(OUT_DIR .. "lights_probe.csv", "w")
    if not b747lp_file then
        logMsg("B747 lights probe: cannot write " .. OUT_DIR .. "lights_probe.csv")
        return
    end
    os.remove(OUT_DIR .. "lights_probe_done.txt")
    b747lp_file:write("t,beacon0,beacon1,beacon2,beacon3,strobe0,strobe1,strobe2,strobe3,flash_now,beacon_sw,strobe_sw,override,pos8,pos10\n")
    b747lp_t0, b747lp_lines = b747lp_time[0], 0
end

local SHOT_WAIT_S = 5
local b747lp_shot, b747lp_shot_t0, b747lp_shot_was = nil, 0, true

-- arm a screenshot at the next flash of "beacon" or "strobe": lit at the
-- arming, the next flash (a rising edge)
function B747LP_shot(which)
    b747lp_shot, b747lp_shot_t0, b747lp_shot_was = which, b747lp_time[0], true
end

local function b747lp_lit(which)
    if which == "beacon" then return math.max(b747lp_beacon[0], b747lp_beacon[1]) >= 0.99 end
    return b747lp_strobe[0] >= 0.99
end

local function b747lp_shot_frame()
    if not b747lp_shot then return end
    local lit = b747lp_lit(b747lp_shot)
    if lit and not b747lp_shot_was then
        command_once("sim/operation/screenshot")
        b747lp_shot = nil
    elseif b747lp_time[0] - b747lp_shot_t0 > SHOT_WAIT_S then
        logMsg("B747 lights probe: no " .. b747lp_shot .. " flash in " .. SHOT_WAIT_S .. " s, no screenshot")
        b747lp_shot = nil
    else
        b747lp_shot_was = lit
    end
end

function B747LP_frame()
    b747lp_shot_frame()
    if not b747lp_file then return end
    local t = b747lp_time[0] - b747lp_t0
    b747lp_file:write(string.format("%.4f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%d,%.0f,%.0f\n", t,
        b747lp_beacon[0], b747lp_beacon[1], b747lp_beacon[2], b747lp_beacon[3],
        b747lp_strobe[0], b747lp_strobe[1], b747lp_strobe[2], b747lp_strobe[3],
        b747lp_flash[0], b747lp_beacon_sw[0], b747lp_strobe_sw[0], b747lp_override[0], b747lp_pos[8], b747lp_pos[10]))
    b747lp_lines = b747lp_lines + 1
    if t >= RECORD_S then
        b747lp_file:close()
        b747lp_file = nil
        local d = io.open(OUT_DIR .. "lights_probe_done.txt", "w")
        if d then
            d:write(string.format("%d lines\n", b747lp_lines))
            d:close()
        end
    end
end

create_command("FlyWithLua/B747_lights_probe/record", "B747 lights probe: record the beacons and strobes 40 s",
    "B747LP_record()", "", "")
create_command("FlyWithLua/B747_lights_probe/shot_beacon", "B747 lights probe: a screenshot at the beacons' next flash",
    "B747LP_shot('beacon')", "", "")
create_command("FlyWithLua/B747_lights_probe/shot_strobe", "B747 lights probe: a screenshot at the strobes' next flash",
    "B747LP_shot('strobe')", "", "")
do_every_frame("B747LP_frame()")
