-- The ILS antenna switching model (B747.34.ils_ant_model.lua; 2026-11-04,
-- for the failure window) in the aircraft: reads the PSEU's air/ground and
-- nose gear down, the FCC's approach or localizer mode (the FMA: LOC armed
-- or engaged, ROLLOUT) and the failures laminar/B747/ils/fail/loc_antenna[3]
-- and gs_antenna[3]; writes STATUS G/S ANTENNA L, C, R and LOC ANTENNA L,
-- C, R and the caution ILS ANTENNA (docs/overhaul/notes/ATA-34.md §22).
-- (2026-12-15, the user's 「ILS に進む」) The ILS receivers' signal in space
-- (B747.34.ils_rx_model.lua; notes/ATA-34.md §26) for X-Plane's NAV 1 (the
-- receivers L and C) and NAV 2 (R): reads X-Plane's localizer and glide
-- slope signals, its receivers' power and failures and frequencies, the
-- airplane's position, and the station each receiver hears from the FMS
-- bridge (laminar/B747/ils/stn/*: plugins/b747_fms_bridge/src/ils_stn.c);
-- writes, for the AFDS, the displays and the GPWS (which keep X-Plane's
-- signals and needles where these are 0, and read them in the same frame:
-- these come a frame late to them):
--   laminar/B747/ils/rx/loc_lost[2]  1 no localizer here, whatever X-Plane
--       shows (outside the coverage, or waiting after a loss or a new
--       frequency; also while X-Plane's signal is away)
--   laminar/B747/ils/rx/loc_full[2]  -1 or 1: the localizer needle full
--       scale to X-Plane's minus or plus side (2.5 dots), valid without
--       X-Plane's signal (10 to 35 degrees off the course); 0 X-Plane's
--   laminar/B747/ils/rx/gs_lost[2]   1 no glide slope here, whatever X-Plane
--       shows (more than 8 degrees off the course, or waiting; also while
--       X-Plane's glide slope is away)
--   laminar/B747/ils/rx/off_deg[2], dist_nm[2]  the airplane seen from the
--       localizer antenna: degrees off the front course (plus left of it, as
--       X-Plane's dots), NM; 0 and -1 with no station known
-- B747.34.xt.nav.lua loads it.

dofile("B747.34.ils_ant_model.lua")
local IA = B747_ils_ant_model
dofile("B747.34.ils_rx_model.lua")
local IR = B747_ils_rx_model

B747DR_ils_pri_gnd              = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
B747DR_ils_nose_not_down        = find_dataref("laminar/B747/gear/air_ground/nose_not_down")
B747DR_ils_armed_roll           = find_dataref("laminar/B747/autopilot/FMA/armed_roll_mode")
B747DR_ils_active_roll          = find_dataref("laminar/B747/autopilot/FMA/active_roll_mode")
B747DR_ils_fail_loc             = find_dataref("laminar/B747/ils/fail/loc_antenna")
B747DR_ils_fail_gs              = find_dataref("laminar/B747/ils/fail/gs_antenna")
-- (2026-12-16) out, for the FCCs' antenna switch monitors (the AFDS)
B747DR_ils_loc_disagree         = find_dataref("laminar/B747/ils/ant/loc_disagree")
B747DR_ils_gs_disagree          = find_dataref("laminar/B747/ils/ant/gs_disagree")
B747DR_ils_CAS_caution          = find_dataref("laminar/B747/CAS/caution_status")
B747DR_ils_CAS_status           = find_dataref("laminar/B747/CAS/status_status")
local CAUT_ILS_ANTENNA = 47
local STATUS_GS_ANTENNA, STATUS_LOC_ANTENNA = 148, 151      -- L, C, R: 148-150 and 151-153
local ROLL_LOC, ROLL_ROLLOUT = 3, 4                         -- the FMA's roll modes

-- (2026-12-15) the receivers' signal in space
B747DR_ils_stn_freq             = find_dataref("laminar/B747/ils/stn/freq")
B747DR_ils_stn_found            = find_dataref("laminar/B747/ils/stn/found")
B747DR_ils_stn_lat              = find_dataref("laminar/B747/ils/stn/lat")
B747DR_ils_stn_lon              = find_dataref("laminar/B747/ils/stn/lon")
B747DR_ils_stn_crs              = find_dataref("laminar/B747/ils/stn/crs")
B747DR_ilsrx_loc_lost           = find_dataref("laminar/B747/ils/rx/loc_lost")
B747DR_ilsrx_loc_full           = find_dataref("laminar/B747/ils/rx/loc_full")
B747DR_ilsrx_gs_lost            = find_dataref("laminar/B747/ils/rx/gs_lost")
B747DR_ilsrx_off                = find_dataref("laminar/B747/ils/rx/off_deg")
B747DR_ilsrx_dist               = find_dataref("laminar/B747/ils/rx/dist_nm")
simDR_ils_time                  = find_dataref("sim/time/total_running_time_sec")
simDR_ils_lat                   = find_dataref("sim/flightmodel/position/latitude")
simDR_ils_lon                   = find_dataref("sim/flightmodel/position/longitude")
simDR_ils_avionics              = find_dataref("sim/cockpit/electrical/avionics_on")
simDR_ils_fail_loc              = find_dataref("sim/operation/failures/rel_loc")
simDR_ils_nav1_fail             = find_dataref("sim/operation/failures/rel_nav1")
simDR_ils_nav2_fail             = find_dataref("sim/operation/failures/rel_nav2")
simDR_ils_nav1_power            = find_dataref("sim/cockpit2/radios/actuators/nav1_power")
simDR_ils_nav2_power            = find_dataref("sim/cockpit2/radios/actuators/nav2_power")
simDR_ils_nav1_freq             = find_dataref("sim/cockpit2/radios/actuators/nav1_frequency_hz")
simDR_ils_nav2_freq             = find_dataref("sim/cockpit2/radios/actuators/nav2_frequency_hz")
simDR_ils_nav1_loc              = find_dataref("sim/cockpit2/radios/indicators/nav1_display_horizontal")
simDR_ils_nav2_loc              = find_dataref("sim/cockpit2/radios/indicators/nav2_display_horizontal")
simDR_ils_nav1_gs               = find_dataref("sim/cockpit2/radios/indicators/nav1_display_vertical")
simDR_ils_nav2_gs               = find_dataref("sim/cockpit2/radios/indicators/nav2_display_vertical")
simDR_ils_nav1_gs_flag          = find_dataref("sim/cockpit2/radios/indicators/nav1_flag_glideslope")
simDR_ils_nav2_gs_flag          = find_dataref("sim/cockpit2/radios/indicators/nav2_flag_glideslope")
local ILS_XP_FAILED = 6                                     -- X-Plane's failure: inoperative

local ils_state = IA.new()
local ils_inputs = IA.inputs()
local ils_rx = {IR.new(), IR.new()}
local ils_rx_inputs = IR.inputs()

function B747_ils_flight_start()
    ils_state = IA.new()
    ils_rx = {IR.new(), IR.new()}
end

-- the FMS bridge's station for receiver i (0 NAV 1, 1 NAV 2): found,
-- frequency, antenna latitude and longitude, front course; none without the
-- bridge (XTLua gives a dataref not there 0, not an array: indexing it would
-- stop this plugin)
local function ils_stn(i)
    local found, freq = B747DR_ils_stn_found, B747DR_ils_stn_freq
    local lat, lon, crs = B747DR_ils_stn_lat, B747DR_ils_stn_lon, B747DR_ils_stn_crs
    if type(found) ~= "table" or type(freq) ~= "table" or type(lat) ~= "table" or type(lon) ~= "table"
        or type(crs) ~= "table" then
        return 0, 0, 0, 0, 0
    end
    return found[i] or 0, freq[i] or 0, lat[i] or 0, lon[i] or 0, crs[i] or 0
end

-- X-Plane's receiver n (1 NAV 1, 2 NAV 2) through the coverage at t; the
-- bridge's values read every frame (another plugin's: a read gives the
-- value fetched at the read before)
local function ils_rx_update(n, t)
    local inp, i, nav2 = ils_rx_inputs, n - 1, n == 2
    inp.xp_loc = (nav2 and simDR_ils_nav2_loc or simDR_ils_nav1_loc) == 1
    inp.xp_gs = (nav2 and simDR_ils_nav2_gs or simDR_ils_nav1_gs) == 1
        and (nav2 and simDR_ils_nav2_gs_flag or simDR_ils_nav1_gs_flag) == 0
    inp.xp_on = simDR_ils_avionics == 1 and (nav2 and simDR_ils_nav2_power or simDR_ils_nav1_power) == 1
        and (nav2 and simDR_ils_nav2_fail or simDR_ils_nav1_fail) ~= ILS_XP_FAILED
        and simDR_ils_fail_loc ~= ILS_XP_FAILED
    local freq = nav2 and simDR_ils_nav2_freq or simDR_ils_nav1_freq
    local found, sfreq, slat, slon, scrs = ils_stn(i)
    inp.freq = freq
    inp.stn = found > 0.5 and math.abs(sfreq - freq) < 0.5
    inp.stn_lat, inp.stn_lon, inp.stn_crs = slat, slon, scrs
    inp.lat, inp.lon = simDR_ils_lat, simDR_ils_lon
    local out = IR.update(ils_rx[n], inp, t)
    B747_nav_put(B747DR_ilsrx_loc_lost, i, B747_nav_flag(out.loc_lost))
    B747_nav_put(B747DR_ilsrx_loc_full, i, out.loc_full)
    B747_nav_put(B747DR_ilsrx_gs_lost, i, B747_nav_flag(out.gs_lost))
    B747DR_ilsrx_off[i] = out.off
    B747DR_ilsrx_dist[i] = out.dist
end

function B747_ils()
    local inp = ils_inputs
    inp.on_ground = B747DR_ils_pri_gnd == 1
    inp.nose_down = B747DR_ils_nose_not_down < 0.5
    inp.fcc_app_loc = B747DR_ils_armed_roll == ROLL_LOC or B747DR_ils_active_roll == ROLL_LOC
        or B747DR_ils_active_roll == ROLL_ROLLOUT
    for n = 1, 3 do
        inp.loc_stuck[n] = B747DR_ils_fail_loc[n - 1] > 0.5
        inp.gs_stuck[n] = B747DR_ils_fail_gs[n - 1] > 0.5
    end
    local out = IA.update(ils_state, inp, SIM_PERIOD)
    for n = 1, 3 do
        B747_nav_put(B747DR_ils_CAS_status, STATUS_GS_ANTENNA + n - 1, B747_nav_flag(out.gs_status[n]))
        B747_nav_put(B747DR_ils_CAS_status, STATUS_LOC_ANTENNA + n - 1, B747_nav_flag(out.loc_status[n]))
        B747_nav_put(B747DR_ils_loc_disagree, n - 1, B747_nav_flag(out.loc_status[n]))
        B747_nav_put(B747DR_ils_gs_disagree, n - 1, B747_nav_flag(out.gs_status[n]))
    end
    B747_nav_put(B747DR_ils_CAS_caution, CAUT_ILS_ANTENNA, B747_nav_flag(out.ils_antenna))
    local t = simDR_ils_time
    ils_rx_update(1, t)
    ils_rx_update(2, t)
end
