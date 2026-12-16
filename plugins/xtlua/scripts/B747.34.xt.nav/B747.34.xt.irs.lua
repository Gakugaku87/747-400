-- The IRS model (B747.34.irs_model.lua) in the aircraft: reads the IRU mode
-- selectors, the buses (each IRU's AC: L AC 3, C AC 1, R AC 2; the APU hot
-- battery bus; DC bus 3; the ground service bus), the PSEU, X-Plane's
-- position, ground speed, track and magnetic heading, its long-range navigation
-- failures (L rel_lrn1, R rel_lrn2), laminar/B747/irs/fail/iru[3] and the
-- tests' fail/drift_kt[3] (an IRU's drift east, kt), the
-- FMC's position and SET HDG entries (laminar/B747/irs/pos_entry_*,
-- set_hdg_*), the IRS source selectors and the simconfig's alignment time;
-- writes each IRU's mode (laminar/B747/flt_mgmt/iru/status: 0 off,
-- 1 aligned and waiting at ALIGN, 2 NAV, 3 ATT, 4 aligning, 5 failed) and
-- laminar/B747/irs/... (time to align, validity, position and ground speed
-- with each IRU's errors (pos_err_n, _e, NM; vel_err_n, _e, kt: the
-- model's drift, 2026-12-16, notes/ATA-34-61-FMC.md §206),
-- heading, the FMC's prompts, ON BAT), each PFD's attitude and heading
-- validity from its selected IRU (laminar/B747/pfd/capt/irs, fo/irs), the
-- EICAS messages and ENTER IRS POSITION, CYCLE IRS OFF-NAV.
-- B747.34.xt.nav.lua loads it.

dofile("B747.34.irs_model.lua")
local IR = B747_irs_model
-- (2026-12-16) a new drift at each session: the draws seeded at the module's
-- load (unseeded, LuaJIT repeats its sequence: every flight drew the same
-- drifts, s523's runs after two X-Plane starts the same to the digit)
math.randomseed(os.time())


--*************************************************************************************--
--** 				                X-PLANE DATAREFS            			    	 **--
--*************************************************************************************--

simDR_irs_lat                   = find_dataref("sim/flightmodel/position/latitude")
simDR_irs_lon                   = find_dataref("sim/flightmodel/position/longitude")
simDR_irs_gs                    = find_dataref("sim/flightmodel/position/groundspeed")
simDR_irs_mag_psi               = find_dataref("sim/flightmodel/position/mag_psi")
simDR_irs_fail_lrn1             = find_dataref("sim/operation/failures/rel_lrn1")
simDR_irs_fail_lrn2             = find_dataref("sim/operation/failures/rel_lrn2")
simDR_irs_time                  = find_dataref("sim/time/total_running_time_sec")
simDR_irs_hpath                 = find_dataref("sim/flightmodel/position/hpath")


--*************************************************************************************--
--** 				              FIND CUSTOM DATAREFS             			    	 **--
--*************************************************************************************--

B747DR_irs_msu                  = find_dataref("laminar/B747/flt_mgmt/iru/mode_sel_dial_pos")
B747DR_irs_status               = find_dataref("laminar/B747/flt_mgmt/iru/status")
B747DR_irs_src_capt             = find_dataref("laminar/B747/flt_inst/irs_src/capt/sel_dial_pos")
B747DR_irs_src_fo               = find_dataref("laminar/B747/flt_inst/irs_src/fo/sel_dial_pos")
B747DR_irs_bus_ac               = find_dataref("laminar/B747/electrical/bus/ac")
B747DR_irs_bus_dc               = find_dataref("laminar/B747/electrical/bus/dc")
B747DR_irs_bus_hot_bat          = find_dataref("laminar/B747/electrical/bus/hot_bat_apu")
B747DR_irs_bus_gnd_svc          = find_dataref("laminar/B747/electrical/bus/gnd_svc")
B747DR_irs_pri_gnd              = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
B747DR_irs_simconfig            = find_dataref("laminar/B747/simconfig")
B747DR_irs_newsimconfig         = find_dataref("laminar/B747/newsimconfig")
B747DR_irs_pos_seq              = find_dataref("laminar/B747/irs/pos_entry_seq")
B747DR_irs_pos_lat              = find_dataref("laminar/B747/irs/pos_entry_lat")
B747DR_irs_pos_lon              = find_dataref("laminar/B747/irs/pos_entry_lon")
B747DR_irs_hdg_seq              = find_dataref("laminar/B747/irs/set_hdg_seq")
B747DR_irs_hdg_entry            = find_dataref("laminar/B747/irs/set_hdg")
B747DR_irs_fail                 = find_dataref("laminar/B747/irs/fail/iru")
B747DR_irs_mode                 = find_dataref("laminar/B747/irs/mode")
B747DR_irs_time_left            = find_dataref("laminar/B747/irs/time_left")
B747DR_irs_att_valid            = find_dataref("laminar/B747/irs/att_valid")
B747DR_irs_hdg_valid            = find_dataref("laminar/B747/irs/hdg_valid")
B747DR_irs_nav_valid            = find_dataref("laminar/B747/irs/nav_valid")
B747DR_irs_out_lat              = find_dataref("laminar/B747/irs/lat")
B747DR_irs_out_lon              = find_dataref("laminar/B747/irs/lon")
B747DR_irs_out_gs               = find_dataref("laminar/B747/irs/gs")
B747DR_irs_out_hdg              = find_dataref("laminar/B747/irs/hdg")
B747DR_irs_pos_err_n            = find_dataref("laminar/B747/irs/pos_err_n")
B747DR_irs_pos_err_e            = find_dataref("laminar/B747/irs/pos_err_e")
B747DR_irs_vel_err_n            = find_dataref("laminar/B747/irs/vel_err_n")
B747DR_irs_vel_err_e            = find_dataref("laminar/B747/irs/vel_err_e")
B747DR_irs_drift_fail           = find_dataref("laminar/B747/irs/fail/drift_kt")
B747DR_irs_motion               = find_dataref("laminar/B747/irs/motion")
B747DR_irs_set_pos              = find_dataref("laminar/B747/irs/set_pos")
B747DR_irs_aligning             = find_dataref("laminar/B747/irs/aligning")
B747DR_irs_set_hdg_shown        = find_dataref("laminar/B747/irs/set_hdg_shown")
B747DR_irs_on_bat               = find_dataref("laminar/B747/irs/on_bat")
B747DR_irs_pfd_capt             = find_dataref("laminar/B747/pfd/capt/irs")
B747DR_irs_pfd_fo               = find_dataref("laminar/B747/pfd/fo/irs")
B747DR_irs_fmc_notify           = find_dataref("laminar/B747/fms/notification")
B747DR_irs_CAS_memo             = find_dataref("laminar/B747/CAS/memo_status")
B747DR_irs_CAS_advisory         = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_irs_CAS_caution          = find_dataref("laminar/B747/CAS/caution_status")
-- what the PFDs show (the panel reads X-Plane's AHRS of each side)
simDR_irs_pitch_pilot           = find_dataref("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_pilot")
simDR_irs_pitch_copilot         = find_dataref("sim/cockpit2/gauges/indicators/pitch_AHARS_deg_copilot")
simDR_irs_roll_pilot            = find_dataref("sim/cockpit2/gauges/indicators/roll_AHARS_deg_pilot")
simDR_irs_roll_copilot          = find_dataref("sim/cockpit2/gauges/indicators/roll_AHARS_deg_copilot")
simDR_irs_hdg_pilot             = find_dataref("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_pilot")
simDR_irs_hdg_copilot           = find_dataref("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_copilot")

-- EICAS slots (B747.87.xt.warning.lua), in the order L, C, R
local MEMO_ALIGN = {14, 15, 16}                 -- IRS ALIGN MODE L, C, R
local ADV_AC = {226, 225, 227}                  -- >IRS AC LEFT, CENTER, RIGHT
local ADV_DC = {230, 229, 231}                  -- >IRS DC LEFT, CENTER, RIGHT
local ADV_FAIL = {232, 228, 234}                -- IRS LEFT, CENTER, RIGHT
local ADV_MOTION = 233                          -- IRS MOTION
local ADV_SOURCE_SEL_IRS = 270                  -- >SOURCE SEL IRS
local CAU_ATTITUDE, ADV_HEADING = 3, 185        -- >ATTITUDE, >HEADING
local ATT_DISAGREE_DEG, HDG_DISAGREE_DEG = 3, 4 -- FCOM p.1197-1198
-- the FMC's messages (laminar/B747/fms/notification: B744.notifications.lua + 1)
local FMC_CYCLE_IRS, FMC_ENTER_IRS_POS = 5, 12
local AC_BUS = {2, 0, 1}                        -- L: AC 3, C: AC 1, R: AC 2 (ATA34_2 p.272-275)
local MOVING_MPS = 0.5                          -- excessive motion for an alignment: about 1 kt (estimate)
local INIT_S = 3                                -- the first reads are 0
local DRIFT_DT_MAX = 1                          -- the drift's step at most (s: a pause, a reload)

local irs_state = IR.new()
local irs_inputs = IR.inputs()
local irs_t0 = nil
local irs_started = false
local irs_last_t = nil

-- the simconfig's alignment time (SIM.irs_align_time, seconds)
local function align_time()
    local s = B747DR_irs_simconfig
    if type(s) == "string" then
        local v = tonumber(s:match('"irs_align_time"%s*:%s*([%d.]+)'))
        if v and v > 0 then return v end
    end
    return IR.ALIGN_S
end

-- a quick start (laminar/B747/irs/align_now): every IRU at NAV aligned, on
-- the next frame (the selectors may be turned in the same one)
local irs_align_pending = false
function B747_irs_align_now_CMDhandler(phase, duration)
    if phase == 0 then irs_align_pending = true end
end
B747CMD_irs_align_now           = deferred_command("laminar/B747/irs/align_now", "IRS: IRUs at NAV aligned at once (quick start)", B747_irs_align_now_CMDhandler)


--*************************************************************************************--
--** 				                 MAIN PROGRAM                 			    	 **--
--*************************************************************************************--

function B747_irs()
    local now = simDR_irs_time
    if irs_t0 == nil then irs_t0 = now end
    if now - irs_t0 < INIT_S then return end

    local inp = irs_inputs
    for i = 1, 3 do
        inp.msu[i] = math.floor(B747DR_irs_msu[i - 1] + 0.5)
        inp.ac[i] = B747DR_irs_bus_ac[AC_BUS[i]] > 0.5
    end
    inp.hot_bat = B747DR_irs_bus_hot_bat > 0.5
    inp.dc3 = B747DR_irs_bus_dc[2] > 0.5
    inp.gsb = B747DR_irs_bus_gnd_svc > 0.5
    inp.ground = B747DR_irs_pri_gnd == 1
    inp.moving = simDR_irs_gs > MOVING_MPS
    inp.lat, inp.lon = simDR_irs_lat, simDR_irs_lon
    inp.fail[1] = simDR_irs_fail_lrn1 == 6 or B747DR_irs_fail[0] > 0.5
    inp.fail[2] = B747DR_irs_fail[1] > 0.5
    inp.fail[3] = simDR_irs_fail_lrn2 == 6 or B747DR_irs_fail[2] > 0.5
    inp.pos_seq, inp.pos_lat, inp.pos_lon = B747DR_irs_pos_seq, B747DR_irs_pos_lat, B747DR_irs_pos_lon
    inp.hdg_seq, inp.hdg = B747DR_irs_hdg_seq, B747DR_irs_hdg_entry
    inp.mag_hdg = simDR_irs_mag_psi
    if not irs_started or B747DR_irs_newsimconfig == 1 then inp.align_s = align_time() end
    if not irs_started then
        -- the IRUs remember this place; a flight started with them at NAV
        -- (engines running, in the air) starts aligned
        irs_started = true
        IR.store(irs_state, inp.lat, inp.lon)
        IR.update(irs_state, inp, 0)
        irs_align_pending = true
    end
    if irs_align_pending then
        irs_align_pending = false
        IR.align_now(irs_state, inp)
    end
    for i = 1, 3 do inp.drift_fail[i] = math.max(0, B747DR_irs_drift_fail[i - 1]) end
    local out = IR.update(irs_state, inp, SIM_PERIOD)
    -- (2026-12-16; notes/ATA-34-61-FMC.md §206) the drift over X-Plane's
    -- time (SIM_PERIOD is not the frame's)
    local ddt = (irs_last_t and now > irs_last_t) and math.min(now - irs_last_t, DRIFT_DT_MAX) or 0
    irs_last_t = now
    IR.drift(irs_state, inp, ddt)

    -- the airplane's velocity (kt north, east) for each IRU's ground speed
    local gs_kt = simDR_irs_gs * 1.943844
    local trk = math.rad(simDR_irs_hpath)
    local v_n, v_e = gs_kt * math.cos(trk), gs_kt * math.sin(trk)
    local k_lon = 60 * math.max(math.cos(math.rad(inp.lat)), 0.01)
    for i = 1, 3 do
        local o = out.iru[i]
        local status = 0
        if o.mode == IR.M_ALIGN then status = o.aligned and 1 or 4
        elseif o.mode == IR.M_NAV then status = 2
        elseif o.mode == IR.M_ATT then status = 3
        elseif o.mode == IR.M_FAIL then status = 5 end
        B747_nav_put(B747DR_irs_status, i - 1, status)
        B747_nav_put(B747DR_irs_mode, i - 1, o.mode)
        B747_nav_put(B747DR_irs_time_left, i - 1, math.ceil(o.time_left))
        B747_nav_put(B747DR_irs_att_valid, i - 1, B747_nav_flag(o.att_valid))
        B747_nav_put(B747DR_irs_hdg_valid, i - 1, B747_nav_flag(o.hdg_valid))
        B747_nav_put(B747DR_irs_nav_valid, i - 1, B747_nav_flag(o.nav_valid))
        -- (2026-12-16) its position and ground speed with its errors (the
        -- model's drift: before, a fixed offset of at most 0.001 deg)
        if o.nav_valid then
            B747DR_irs_out_lat[i - 1] = inp.lat + o.en / 60
            B747DR_irs_out_lon[i - 1] = (inp.lon + o.ee / k_lon + 540) % 360 - 180
            B747DR_irs_out_gs[i - 1] = math.sqrt((v_n + o.vn) ^ 2 + (v_e + o.ve) ^ 2)
            B747DR_irs_pos_err_n[i - 1], B747DR_irs_pos_err_e[i - 1] = o.en, o.ee
            B747DR_irs_vel_err_n[i - 1], B747DR_irs_vel_err_e[i - 1] = o.vn, o.ve
        else
            B747_nav_put(B747DR_irs_out_lat, i - 1, 0)
            B747_nav_put(B747DR_irs_out_lon, i - 1, 0)
            B747_nav_put(B747DR_irs_out_gs, i - 1, 0)
            B747_nav_put(B747DR_irs_pos_err_n, i - 1, 0)
            B747_nav_put(B747DR_irs_pos_err_e, i - 1, 0)
            B747_nav_put(B747DR_irs_vel_err_n, i - 1, 0)
            B747_nav_put(B747DR_irs_vel_err_e, i - 1, 0)
        end
        B747_nav_put(B747DR_irs_out_hdg, i - 1, o.hdg_valid and o.hdg or 0)
        B747_nav_put(B747DR_irs_CAS_memo, MEMO_ALIGN[i], B747_nav_flag(o.align_memo))
        B747_nav_put(B747DR_irs_CAS_advisory, ADV_AC[i], B747_nav_flag(o.ac_fail))
        B747_nav_put(B747DR_irs_CAS_advisory, ADV_DC[i], B747_nav_flag(o.dc_fail))
        B747_nav_put(B747DR_irs_CAS_advisory, ADV_FAIL[i], B747_nav_flag(o.failed))
    end
    B747_nav_put(B747DR_irs_CAS_advisory, ADV_MOTION, B747_nav_flag(out.irs_motion))
    if B747DR_irs_motion ~= B747_nav_flag(out.irs_motion) then B747DR_irs_motion = B747_nav_flag(out.irs_motion) end
    if B747DR_irs_set_pos ~= B747_nav_flag(out.set_pos) then B747DR_irs_set_pos = B747_nav_flag(out.set_pos) end
    if B747DR_irs_aligning ~= B747_nav_flag(out.aligning) then B747DR_irs_aligning = B747_nav_flag(out.aligning) end
    if B747DR_irs_set_hdg_shown ~= B747_nav_flag(out.set_hdg) then B747DR_irs_set_hdg_shown = B747_nav_flag(out.set_hdg) end
    if B747DR_irs_on_bat ~= B747_nav_flag(out.on_bat) then B747DR_irs_on_bat = B747_nav_flag(out.on_bat) end
    B747_nav_put(B747DR_irs_fmc_notify, FMC_ENTER_IRS_POS, B747_nav_flag(out.enter_pos))
    B747_nav_put(B747DR_irs_fmc_notify, FMC_CYCLE_IRS, B747_nav_flag(out.cycle_irs))

    -- each PFD's attitude and heading from the IRU its IRS selector picks
    -- (0 L, 1 C, 2 R); >SOURCE SEL IRS with both on one IRU (FCOM p.1197)
    local sc = math.floor(B747DR_irs_src_capt + 0.5) + 1
    local sf = math.floor(B747DR_irs_src_fo + 0.5) + 1
    sc, sf = math.max(1, math.min(3, sc)), math.max(1, math.min(3, sf))
    local pc = B747_nav_flag(out.iru[sc].att_valid and out.iru[sc].hdg_valid)
    local pf = B747_nav_flag(out.iru[sf].att_valid and out.iru[sf].hdg_valid)
    if B747DR_irs_pfd_capt ~= pc then B747DR_irs_pfd_capt = pc end
    if B747DR_irs_pfd_fo ~= pf then B747DR_irs_pfd_fo = pf end
    B747_nav_put(B747DR_irs_CAS_advisory, ADV_SOURCE_SEL_IRS, B747_nav_flag(sc == sf))
    -- >ATTITUDE (caution, beeper): the two selected IRUs' attitude 3 deg
    -- apart or more; >HEADING: the displayed headings 4 deg apart or more
    -- (FCOM p.1197-1198). The PFDs show X-Plane's pilot and copilot AHRS,
    -- which stand for the two selected IRUs (estimate): on one IRU the
    -- attitudes cannot disagree
    local att, hdg = false, false
    if sc ~= sf and out.iru[sc].att_valid and out.iru[sf].att_valid then
        att = math.abs(simDR_irs_pitch_pilot - simDR_irs_pitch_copilot) >= ATT_DISAGREE_DEG
            or math.abs((simDR_irs_roll_pilot - simDR_irs_roll_copilot + 180) % 360 - 180) >= ATT_DISAGREE_DEG
    end
    if out.iru[sc].hdg_valid and out.iru[sf].hdg_valid then
        hdg = math.abs((simDR_irs_hdg_pilot - simDR_irs_hdg_copilot + 180) % 360 - 180) >= HDG_DISAGREE_DEG
    end
    B747_nav_put(B747DR_irs_CAS_caution, CAU_ATTITUDE, B747_nav_flag(att))
    B747_nav_put(B747DR_irs_CAS_advisory, ADV_HEADING, B747_nav_flag(hdg))
end

function B747_irs_flight_start()
    irs_state = IR.new()
    irs_t0 = nil
    irs_started = false
    irs_align_pending = false
    irs_last_t = nil
end
