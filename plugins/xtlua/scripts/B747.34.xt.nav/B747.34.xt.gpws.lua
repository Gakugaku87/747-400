-- The GPWS model (B747.34.gpws_model.lua) in the aircraft: reads the GPWC's
-- inputs (its radio altitude from B747.34.xt.ra.lua; the L IRU's vertical
-- speed and roll, else the L ADC's rate; the ADCs' CAS; the L ILS (X-Plane's
-- NAV 1); the gear lever, the FCU's flaps, the PSEU's air/ground; the GND
-- PROX panel; X-Plane's reactive windshear; the weather radar's PWS; the
-- Captain's minimums; the CDU's GPWS sound options) and writes
-- laminar/B747/gpws/*: the voice and the callout the .snd plays, the GND
-- PROX light, PULL UP and WINDSHEAR on the PFDs, WINDSHEAR on the NDs, the
-- warning for master WARNING, and the EICAS advisories.
-- B747.34.xt.nav.lua loads it after B747.34.xt.ra.lua.
-- (2026-12-15, GAP NAV-62; notes/ATA-34.md §31) the look-ahead terrain
-- alerts and the terrain clearance floor: the FMS bridge's terrain profile
-- in (laminar/B747/gpws/ta/profile, geom: gpws_ta.c), the runways near from
-- X-Plane's navigation data (B747.34.gpws_rwy.lua), the floors of the
-- solid terrain out to the bridge (ta/floor), TERRAIN on the NDs (pws,
-- pws_text), and the alert for the NDs' automatic TERR (B747_gpws_out:
-- B747.34.xt.wxr.lua, later in the frame).

dofile("B747.34.gpws_model.lua")
local GP = B747_gpws_model
dofile("B747.34.gpws_rwy.lua")
local RW = B747_gpws_rwy

simDR_gpws_time                 = find_dataref("sim/time/total_running_time_sec")
-- (2026-12-19, notes/ATA-34.md §24's rest and §32) the L IRU's inertial
-- vertical speed (FCOM p.1581: the GPWC's vertical speed, mode 1 and 3; the
-- IRUs feed the GPWC: ATA34_2 p.266, p.281) as the TCAS's (§24) and the
-- AFDS's (B747_afds_ivs) inertial V/S: X-Plane's local y velocity with the
-- horizontal velocity along the earth's curve (the up vector (x/R, 1, z/R)
-- to first order; estimate: the sim's IRUs model no vertical channel).
-- Before, sim/flightmodel/position/vh_ind_fpm, which follows the Captain's
-- static system (0 with that port blocked): a blocked port took mode 1's
-- SINK RATE and PULL UP away with the IRU still at NAV.
simDR_gpws_vy                   = find_dataref("sim/flightmodel/position/local_vy")
simDR_gpws_vx                   = find_dataref("sim/flightmodel/position/local_vx")
simDR_gpws_vz                   = find_dataref("sim/flightmodel/position/local_vz")
simDR_gpws_px                   = find_dataref("sim/flightmodel/position/local_x")
simDR_gpws_pz                   = find_dataref("sim/flightmodel/position/local_z")
simDR_gpws_vs_baro              = find_dataref("sim/cockpit2/gauges/indicators/vvi_fpm_pilot")
simDR_gpws_elevation            = find_dataref("sim/flightmodel/position/elevation")
simDR_gpws_cas                  = find_dataref("sim/flightmodel/position/indicated_airspeed")
simDR_gpws_roll                 = find_dataref("sim/flightmodel/position/phi")
simDR_gpws_gs_dots              = find_dataref("sim/cockpit2/radios/indicators/nav1_vdef_dots_pilot")
simDR_gpws_loc_dots             = find_dataref("sim/cockpit2/radios/indicators/nav1_hdef_dots_pilot")
simDR_gpws_gs_shown             = find_dataref("sim/cockpit2/radios/indicators/nav1_display_vertical")
simDR_gpws_loc_shown            = find_dataref("sim/cockpit2/radios/indicators/nav1_display_horizontal")
-- (2026-12-15, the user's 「ILS に進む」) NAV 1's glide slope flag, and the ILS
-- coverage (B747.34.xt.ils.lua: notes/ATA-34.md §26; written after the
-- GPWS, a frame late here): no localizer or glide slope here whatever
-- X-Plane shows, the localizer needle full scale (-1, 1); 0 X-Plane's
simDR_gpws_gs_flag              = find_dataref("sim/cockpit2/radios/indicators/nav1_flag_glideslope")
B747DR_gpws_ils_loc_lost        = find_dataref("laminar/B747/ils/rx/loc_lost")
B747DR_gpws_ils_loc_full        = find_dataref("laminar/B747/ils/rx/loc_full")
B747DR_gpws_ils_gs_lost         = find_dataref("laminar/B747/ils/rx/gs_lost")
simDR_gpws_course               = find_dataref("sim/cockpit2/radios/actuators/nav1_course_deg_mag_pilot")
simDR_gpws_track                = find_dataref("sim/cockpit2/gauges/indicators/ground_track_mag_pilot")
simDR_gpws_gear_handle          = find_dataref("sim/cockpit2/controls/gear_handle_down")
simDR_gpws_windshear            = find_dataref("sim/cockpit2/annunciators/windshear_warning_systems")
simDR_gpws_dh_capt              = find_dataref("sim/cockpit2/gauges/actuators/radio_altimeter_bug_ft_pilot")
B747DR_gpws_bus_ac              = find_dataref("laminar/B747/electrical/bus/ac")
B747DR_gpws_bus_stby            = find_dataref("laminar/B747/electrical/bus/stby_main")
B747DR_gpws_irs_nav_valid       = find_dataref("laminar/B747/irs/nav_valid")
B747DR_gpws_irs_att_valid       = find_dataref("laminar/B747/irs/att_valid")
B747DR_gpws_adc_valid           = find_dataref("laminar/B747/airdata/valid")
B747DR_gpws_alt_capt            = find_dataref("laminar/B747/airdata/alt_capt")
B747DR_gpws_gps_valid           = find_dataref("laminar/B747/gps/valid")
B747DR_gpws_fcu_te_deg          = find_dataref("laminar/B747/flt_ctrls/fcu/te_deg")
B747DR_gpws_pseu_air            = find_dataref("laminar/B747/gear/air_ground/pri_air")
B747DR_gpws_button              = find_dataref("laminar/B747/button_switch/position")
B747DR_gpws_mins_sel_capt       = find_dataref("laminar/B747/efis/min_ref_alt/capt/sel_dial_pos")
B747DR_gpws_baro_mins_capt      = find_dataref("laminar/B747/efis/baro_ref/capt")
B747DR_gpws_snd_options         = find_dataref("laminar/B747/fmod/options/gpws")
B747DR_gpws_CAS_advisory        = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_gpws_gs_inhb_pushes      = find_dataref("laminar/B747/gpws/gs_inhb_pushes")
B747DR_gpws_fail                = find_dataref("laminar/B747/gpws/fail")
B747DR_gpws_voice               = find_dataref("laminar/B747/gpws/voice")
B747DR_gpws_callout             = find_dataref("laminar/B747/gpws/callout")
B747DR_gpws_last_callout        = find_dataref("laminar/B747/gpws/last_callout")
B747DR_gpws_gnd_prox_light      = find_dataref("laminar/B747/gpws/gnd_prox_light")
B747DR_gpws_pull_up             = find_dataref("laminar/B747/gpws/pull_up")
B747DR_gpws_windshear           = find_dataref("laminar/B747/gpws/windshear")
B747DR_gpws_warning             = find_dataref("laminar/B747/gpws/warning")
B747DR_gpws_alert               = find_dataref("laminar/B747/gpws/alert")
B747DR_gpws_gs_inhibited        = find_dataref("laminar/B747/gpws/gs_inhibited")
B747DR_gpws_terr_status         = find_dataref("laminar/B747/gpws/terr_status")
-- (2026-12-15, the user's 「PWSから」; notes/ATA-34.md §30) the 570's PWS
-- from the weather radar (B747.34.xt.wxr.lua's B747_wxr_pws, a frame late):
-- WINDSHEAR on the NDs and its text for the panel
B747DR_gpws_pws                 = find_dataref("laminar/B747/gpws/pws")
B747DR_gpws_pws_text            = find_dataref("laminar/B747/gpws/pws_text")
local PWS_TEXT = "WINDSHEAR"
-- (2026-12-15, NAV-62) the look-ahead terrain
simDR_gpws_lat                  = find_dataref("sim/flightmodel/position/latitude")
simDR_gpws_lon                  = find_dataref("sim/flightmodel/position/longitude")
simDR_gpws_true_track           = find_dataref("sim/flightmodel/position/hpath")
simDR_gpws_groundspeed          = find_dataref("sim/flightmodel/position/groundspeed")
B747DR_gpws_ta_profile          = find_dataref("laminar/B747/gpws/ta/profile")
B747DR_gpws_ta_geom             = find_dataref("laminar/B747/gpws/ta/geom")
B747DR_gpws_ta_floor            = find_dataref("laminar/B747/gpws/ta/floor")
local TERR_TEXT = "TERRAIN"
local TA_BINS = 40                              -- the profile's (the init script's array)
local TA_STALE_S = 2                            -- a profile older: none (the bridge's every 0.5 s)
local MS_TO_KT = 1.943844

-- EICAS slots (B747.87.xt.warning.lua)
local ADV_ALT_CALLOUTS, ADV_GND_PROX_SYS, ADV_TERR_POS, ADV_TERR_OVRD, ADV_WINDSHEAR_SYS = 6, 181, 288, 289, 298
-- button_switch/position: the GND PROX panel
local BTN_FLAP_OVRD, BTN_GEAR_OVRD, BTN_TERR_OVRD = 4, 5, 6
local FLAPS_25_DEG = 21                         -- the FCU's flaps 25 (22 deg) or 30, as CONFIG GEAR
local XP_REACTIVE_WINDSHEAR = 5
local M_TO_FT = 3.28084
-- X-Plane's glide slope deflection is negative with the airplane below it
-- (-2.5 dots far below the glide slope: s43_gpws, 2026-10-25; the PFD's
-- pointer moves up for it); the model takes + as below
local GS_SIGN = -1
-- the CDU's GPWS sound options (laminar/B747/fmod/options/gpws[n], 1 = off)
-- in the sound bank's order (fmod/warnings.bank)
local OPTION = {[2500] = 1, [1000] = 2, [500] = 3, [100] = 7, [50] = 8, [40] = 9, [30] = 10,
    [20] = 11, [10] = 12, [GP.C_MINIMUMS] = 14, [GP.C_APPROACHING_MINIMUMS] = 15}
local INIT_S = 3                                -- the first reads are 0

local gpws_state = GP.new()
local gpws_inputs = GP.inputs()
local gpws_t0 = nil
local gpws_pushes = nil
-- the runway data base: X-Plane's navigation data, Custom Data's when it
-- has them (a Navigraph cycle) else the default, as the FMC's (B747.68.
-- xt.fms.lua); B747_GPWS_RWY_FOLDER for the tests
local function rwy_folder()
    if B747_GPWS_RWY_FOLDER then return B747_GPWS_RWY_FOLDER end
    local f = io.open("Custom Data/earth_nav.dat", "rb")
    if f then f:close() return "Custom Data/" end
    return "Resources/default data/"
end
local RWY_FOLDER = rwy_folder()
local gpws_rwy = RW.new(function(name) return io.open(RWY_FOLDER .. name, "rb") end)
local gpws_rwy_out = {}
local gpws_ta_count, gpws_ta_t = nil, 0
local gpws_floor_put = {}                       -- the floors written last
local gpws_floor_tail = {0, 0, 0}               -- the alert and the floors' profiles, this frame's

-- (2026-12-15, NAV-62) the GPWS's outputs for the other glues (B747.34.
-- xt.wxr.lua: the immediate windshear and the look-ahead alert, for the
-- NDs' automatic TERR and WXR: FCOM p.1583, p.1585)
function B747_gpws_out() return gpws_state.out end

function B747_gpws()
    local now = simDR_gpws_time
    if gpws_t0 == nil then gpws_t0 = now end
    -- (NAV-62) the runway data base reads a little each frame from the start
    local lat, lon = simDR_gpws_lat, simDR_gpws_lon
    RW.step(gpws_rwy, lat, lon, now)
    if now - gpws_t0 < INIT_S then return end

    local inp = gpws_inputs
    local ra, ra_valid = B747_ra_gpwc()
    inp.power = B747DR_gpws_bus_ac[2] > 0.5 and B747DR_gpws_fail < 0.5
    inp.ra, inp.ra_valid = ra, ra_valid
    -- the L IRU's inertial vertical speed and altitude (NAV), else the L ADC
    if B747DR_gpws_irs_nav_valid[0] > 0.5 then
        inp.vs = (simDR_gpws_vy + (simDR_gpws_vx * simDR_gpws_px + simDR_gpws_vz * simDR_gpws_pz) / 6371000) * 196.850394
        inp.vs_valid = true
    elseif B747DR_gpws_adc_valid[0] > 0.5 then
        inp.vs, inp.vs_valid = simDR_gpws_vs_baro, true
    else
        inp.vs_valid = false
    end
    inp.alt = simDR_gpws_elevation * M_TO_FT
    inp.alt_valid = B747DR_gpws_irs_nav_valid[0] > 0.5 or B747DR_gpws_adc_valid[0] > 0.5
    inp.cas = simDR_gpws_cas
    inp.cas_valid = B747DR_gpws_adc_valid[0] > 0.5 or B747DR_gpws_adc_valid[2] > 0.5
    -- the L ILS: the AC standby bus (notes/ATA-34.md §2.1)
    local ils = B747DR_gpws_bus_stby > 0.5
    inp.gs_dev = GS_SIGN * simDR_gpws_gs_dots
    -- X-Plane's glide slope without its flag (display_vertical stays 1 on an
    -- ILS frequency without the station), in the coverage
    inp.gs_valid = ils and simDR_gpws_gs_shown == 1 and simDR_gpws_gs_flag == 0
        and B747DR_gpws_ils_gs_lost[0] < 0.5
    local full, lost = B747DR_gpws_ils_loc_full[0], B747DR_gpws_ils_loc_lost[0]
    if full > 0.5 or full < -0.5 then
        inp.loc_dev, inp.loc_valid = full > 0 and 2.5 or -2.5, ils
    else
        inp.loc_dev = simDR_gpws_loc_dots
        inp.loc_valid = ils and simDR_gpws_loc_shown == 1 and lost < 0.5
    end
    local d = math.abs((simDR_gpws_course - simDR_gpws_track + 540) % 360 - 180)
    inp.back_course = d > 90
    inp.roll = simDR_gpws_roll
    inp.roll_valid = B747DR_gpws_irs_att_valid[0] > 0.5
    inp.gear_down = simDR_gpws_gear_handle == 1
    local te = B747DR_gpws_fcu_te_deg
    inp.flaps_landing = math.min(te[0], te[1], te[2], te[3]) >= FLAPS_25_DEG
    inp.relay_air = B747DR_gpws_pseu_air == 1
    local pushes = B747DR_gpws_gs_inhb_pushes
    inp.gs_inhb_push = gpws_pushes ~= nil and pushes ~= gpws_pushes
    gpws_pushes = pushes
    inp.flap_ovrd = B747DR_gpws_button[BTN_FLAP_OVRD] > 0.5
    inp.gear_ovrd = B747DR_gpws_button[BTN_GEAR_OVRD] > 0.5
    inp.terr_ovrd = B747DR_gpws_button[BTN_TERR_OVRD] > 0.5
    inp.windshear = simDR_gpws_windshear == XP_REACTIVE_WINDSHEAR
    if B747_wxr_pws then
        local pw = B747_wxr_pws()
        inp.pws, inp.pws_test_master, inp.pws_sys_msg = pw.pws_alert, pw.pws_test_master, pw.pws_sys_msg
    end
    -- the Captain's minimums: RADIO (the GPWC's radio altitude) or BARO
    if B747DR_gpws_mins_sel_capt < 0.5 then
        inp.mins_ref, inp.mins = ra, simDR_gpws_dh_capt
    else
        inp.mins_ref, inp.mins = B747DR_gpws_alt_capt, B747DR_gpws_baro_mins_capt
    end
    for code, n in pairs(OPTION) do inp.callout_off[code] = B747DR_gpws_snd_options[n] > 0.5 end
    inp.gps_valid = B747DR_gpws_gps_valid[0] > 0.5 or B747DR_gpws_gps_valid[1] > 0.5
    -- (NAV-62) the look-ahead terrain and the TCF: the IRSs' positions, the
    -- ground speed, the runways near, the bridge's profile when it is current
    inp.irs_pos_valid = B747DR_gpws_irs_nav_valid[0] > 0.5 or B747DR_gpws_irs_nav_valid[1] > 0.5
        or B747DR_gpws_irs_nav_valid[2] > 0.5
    inp.gs = simDR_gpws_groundspeed * MS_TO_KT
    local rw = RW.nearest(gpws_rwy, lat, lon, simDR_gpws_true_track, gpws_rwy_out)
    inp.rwy_ready, inp.rwy_found = gpws_rwy.ready, rw.found
    inp.rwy_seg_nm, inp.rwy_elev, inp.rwy_ahead, inp.rwy_tcf_nm = rw.seg_nm, rw.elev, rw.ahead, rw.tcf_nm
    inp.apt_found, inp.apt_elev = rw.apt_found, rw.apt_elev
    -- the profile and its number and start read every frame (a read of
    -- another plugin's dataref gives the last read's fetch: these from one
    -- frame, the number naming the profile read; 2026-12-16)
    local geom = B747DR_gpws_ta_geom
    local count, bin_nm, lat0, lon0 = geom[0], geom[1], geom[3], geom[4]
    local prof = inp.ta_profile
    for k = 1, TA_BINS do prof[k] = B747DR_gpws_ta_profile[k - 1] end
    if count ~= gpws_ta_count then gpws_ta_count, gpws_ta_t = count, now end
    inp.ta_valid = count > 0 and now - gpws_ta_t < TA_STALE_S
    inp.ta_prof = count
    if inp.ta_valid then
        inp.ta_bin_nm = bin_nm
        inp.ta_off_nm = RW.distance(lat0, lon0, lat, lon)
    end

    local out = GP.update(gpws_state, inp, SIM_PERIOD)
    if B747DR_gpws_voice ~= out.voice then B747DR_gpws_voice = out.voice end
    if B747DR_gpws_callout ~= out.callout then B747DR_gpws_callout = out.callout end
    if B747DR_gpws_last_callout ~= out.last_callout then B747DR_gpws_last_callout = out.last_callout end
    local v = B747_nav_flag(out.gnd_prox_light)
    if B747DR_gpws_gnd_prox_light ~= v then B747DR_gpws_gnd_prox_light = v end
    v = B747_nav_flag(out.pull_up)
    if B747DR_gpws_pull_up ~= v then B747DR_gpws_pull_up = v end
    v = B747_nav_flag(out.windshear)
    if B747DR_gpws_windshear ~= v then B747DR_gpws_windshear = v end
    -- the NDs' WINDSHEAR or TERRAIN (NAV-62)
    if B747DR_gpws_pws ~= out.nd_alert then B747DR_gpws_pws = out.nd_alert end
    local text = out.nd_terrain and TERR_TEXT or PWS_TEXT
    if B747DR_gpws_pws_text ~= text then B747DR_gpws_pws_text = text end
    -- the floors of the solid terrain for the bridge, the changed ones
    for k = 1, TA_BINS do
        local c, w = out.ta_floor_c[k] or GP.TA_NO_FLOOR, out.ta_floor_w[k] or GP.TA_NO_FLOOR
        if gpws_floor_put[k] ~= c then gpws_floor_put[k] = c; B747DR_gpws_ta_floor[k - 1] = c end
        if gpws_floor_put[TA_BINS + k] ~= w then
            gpws_floor_put[TA_BINS + k] = w
            B747DR_gpws_ta_floor[TA_BINS + k - 1] = w
        end
    end
    -- the alert, and the numbers of the profiles the caution's and the
    -- warning's floors were set on (the bridge paints them on those)
    local tail = gpws_floor_tail
    tail[1], tail[2], tail[3] = out.ta, out.ta_prof_c, out.ta_prof_w
    for i = 1, 3 do
        if gpws_floor_put[2 * TA_BINS + i] ~= tail[i] then
            gpws_floor_put[2 * TA_BINS + i] = tail[i]
            B747DR_gpws_ta_floor[2 * TA_BINS + i - 1] = tail[i]
        end
    end
    v = B747_nav_flag(out.warning)
    if B747DR_gpws_warning ~= v then B747DR_gpws_warning = v end
    v = B747_nav_flag(out.alert)
    if B747DR_gpws_alert ~= v then B747DR_gpws_alert = v end
    v = B747_nav_flag(out.gs_inhibited)
    if B747DR_gpws_gs_inhibited ~= v then B747DR_gpws_gs_inhibited = v end
    if B747DR_gpws_terr_status ~= out.terr_status then B747DR_gpws_terr_status = out.terr_status end
    B747_nav_put(B747DR_gpws_CAS_advisory, ADV_ALT_CALLOUTS, B747_nav_flag(out.msg_alt_callouts))
    B747_nav_put(B747DR_gpws_CAS_advisory, ADV_GND_PROX_SYS, B747_nav_flag(out.msg_gnd_prox_sys))
    B747_nav_put(B747DR_gpws_CAS_advisory, ADV_TERR_POS, B747_nav_flag(out.msg_terr_pos))
    B747_nav_put(B747DR_gpws_CAS_advisory, ADV_TERR_OVRD, B747_nav_flag(out.msg_terr_ovrd))
    B747_nav_put(B747DR_gpws_CAS_advisory, ADV_WINDSHEAR_SYS, B747_nav_flag(out.msg_windshear_sys))
end

function B747_gpws_flight_start()
    gpws_state = GP.new()
    gpws_t0 = nil
    gpws_pushes = nil
    -- (NAV-62) the runways searched again where the flight starts (the
    -- airports and the runways read kept); the profile and the floors anew
    gpws_rwy.pending, gpws_rwy.search_t, gpws_rwy.ready = nil, nil, false
    gpws_ta_count, gpws_ta_t = nil, 0
    gpws_floor_put = {}
end
