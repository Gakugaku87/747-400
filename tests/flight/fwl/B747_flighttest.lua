-- B747 flight-test recorder for FlyWithLua NG+ (X-Plane 12).
-- Part of the 747-400 overhaul flight-test kit (docs/overhaul/TESTING.md).
-- The master copy lives in the aircraft repository at tests/flight/fwl/;
-- copy it to X-Plane 12/Resources/plugins/FlyWithLua/Scripts/ to use it.
--
-- It records every frame while recording is on:
--   Output/B747_flighttest/session.csv  one row per frame. The first columns
--                                       match tests_old/data (t, alt, ias, vs,
--                                       pitch, thrust, tgt, flap, fma,
--                                       mcp_alt, window, weight, fd, q,
--                                       alpha, trim, elevator_ratio).
--   Output/B747_flighttest/events.csv   one row per change of the watched
--                                       states (FMA modes, A/P, air/ground,
--                                       flap handle).
--   Output/B747_flighttest/summary.txt  extremes over the recording, at stop.
-- Commands (also reachable through the X-Plane Web API):
--   FlyWithLua/B747_flighttest/start   start a new recording (overwrites)
--   FlyWithLua/B747_flighttest/stop    stop and write the summary
--   FlyWithLua/B747_flighttest/mark    add a "mark" row to events.csv
-- Does nothing unless the 747-400 is the user aircraft.

local VERSION = "17"

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true)
    or XPLMFindDataRef("laminar/B747/engines/type") == nil then
    logMsg("B747 flighttest: not the 747-400, recorder inactive")
    return
end

local OUT_DIR = SYSTEM_DIRECTORY .. "Output/B747_flighttest/"

-- column name, dataref, array index (nil for scalars), scale
local COLUMNS = {
    {"t"},
    {"alt", "sim/cockpit2/gauges/indicators/altitude_ft_pilot"},
    {"ias", "sim/cockpit2/gauges/indicators/airspeed_kts_pilot"},
    {"vs", "sim/cockpit2/gauges/indicators/vvi_fpm_pilot"},
    {"pitch", "sim/flightmodel/position/theta"},
    {"thrust"},  -- mean of the four engines' POINT_thrust (N), as in tests_old/data
    {"tgt", "sim/cockpit2/autopilot/airspeed_dial_kts"},
    {"flap", "sim/cockpit2/controls/flap_ratio"},
    {"fma", "laminar/B747/autopilot/FMA/active_pitch_mode"},
    {"mcp_alt", "laminar/B747/autopilot/heading/altitude_dial_ft"},
    {"window", "laminar/B747/autopilot/ap_monitor/alt_capture_window"},
    {"weight", "sim/flightmodel/weight/m_total"},
    {"fd", "laminar/B747/autopilot/flight_director_pitch_deg"},
    {"q", "sim/flightmodel/position/Q"},
    {"alpha", "sim/flightmodel/position/alpha"},
    {"trim", "sim/flightmodel2/controls/elevator_trim"},
    -- pitch command to the elevators, -1..1 (the A/P's sim_pitch_ratio plus the
    -- yoke), as tests_old/data recorded it
    {"elevator_ratio", "laminar/B747/flt_ctrls/custom_pitch_ratio"},
    -- additions after the tests_old columns
    {"roll", "sim/flightmodel/position/phi"},
    {"hdg_mag", "sim/flightmodel/position/mag_psi"},
    {"gs_kt", "sim/flightmodel/position/groundspeed", nil, 1.943844},
    {"ra", "sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot"},
    {"gload", "sim/flightmodel/forces/g_nrml"},
    {"n1_1", "sim/flightmodel/engine/ENGN_N1_", 0}, {"n1_2", "sim/flightmodel/engine/ENGN_N1_", 1},
    {"n1_3", "sim/flightmodel/engine/ENGN_N1_", 2}, {"n1_4", "sim/flightmodel/engine/ENGN_N1_", 3},
    {"n2_1", "sim/flightmodel/engine/ENGN_N2_", 0}, {"n2_2", "sim/flightmodel/engine/ENGN_N2_", 1},
    {"n2_3", "sim/flightmodel/engine/ENGN_N2_", 2}, {"n2_4", "sim/flightmodel/engine/ENGN_N2_", 3},
    {"epr_1", "sim/flightmodel/engine/ENGN_EPR", 0}, {"epr_2", "sim/flightmodel/engine/ENGN_EPR", 1},
    {"epr_3", "sim/flightmodel/engine/ENGN_EPR", 2}, {"epr_4", "sim/flightmodel/engine/ENGN_EPR", 3},
    {"egt_1", "sim/flightmodel/engine/ENGN_EGT_c", 0}, {"egt_2", "sim/flightmodel/engine/ENGN_EGT_c", 1},
    {"egt_3", "sim/flightmodel/engine/ENGN_EGT_c", 2}, {"egt_4", "sim/flightmodel/engine/ENGN_EGT_c", 3},
    -- fuel flow as the aircraft's fuel system and EICAS read it (kg/s); ENGN_FF_
    -- goes negative while an engine starts
    {"ff_1", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec", 0}, {"ff_2", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec", 1},
    {"ff_3", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec", 2}, {"ff_4", "sim/cockpit2/engine/indicators/fuel_flow_kg_sec", 3},
    {"thro_1", "sim/flightmodel/engine/ENGN_thro_use", 0}, {"thro_2", "sim/flightmodel/engine/ENGN_thro_use", 1},
    {"thro_3", "sim/flightmodel/engine/ENGN_thro_use", 2}, {"thro_4", "sim/flightmodel/engine/ENGN_thro_use", 3},
    {"fma_roll", "laminar/B747/autopilot/FMA/active_roll_mode"},
    {"fma_pitch_armed", "laminar/B747/autopilot/FMA/armed_pitch_mode"},
    {"fma_roll_armed", "laminar/B747/autopilot/FMA/armed_roll_mode"},
    {"fma_at", "laminar/B747/autopilot/FMA/autothrottle_mode"},
    {"servos_on", "laminar/B747/autopilot/servos_on"},
    {"on_ground", "sim/flightmodel/failures/onground_any"},
    {"frame_rate", "sim/operation/misc/frame_rate_period", nil, -1},  -- stored as frames per second
    {"sim_t", "sim/time/total_running_time_sec"},
    {"elev_deg", "laminar/B747/flt_ctrls/l_elev_inner"},  -- left inner elevator surface, deg
    -- the forces on the airframe (N, body axes: backward and upward), the
    -- aerodynamic and the engines' (v4: for the aerodynamic comparison,
    -- notes/AERO.md)
    {"faxil_aero", "sim/flightmodel/forces/faxil_aero"}, {"fnrml_aero", "sim/flightmodel/forces/fnrml_aero"},
    {"faxil_prop", "sim/flightmodel/forces/faxil_prop"}, {"fnrml_prop", "sim/flightmodel/forces/fnrml_prop"},
    {"tat", "sim/weather/aircraft/temperature_leadingedge_deg_c"},
    -- the EPR and N1 the EICAS shows (the EEC and the A/T hold these, not
    -- X-Plane's ENGN_EPR: v5)
    {"depr_1", "laminar/B747/engines/display_EPR", 0}, {"depr_2", "laminar/B747/engines/display_EPR", 1},
    {"depr_3", "laminar/B747/engines/display_EPR", 2}, {"depr_4", "laminar/B747/engines/display_EPR", 3},
    {"dn1_1", "laminar/B747/engines/display_N1", 0}, {"dn1_2", "laminar/B747/engines/display_N1", 1},
    {"dn1_3", "laminar/B747/engines/display_N1", 2}, {"dn1_4", "laminar/B747/engines/display_N1", 3},
    -- the lateral and directional motion and the A/P's rudder (runway align
    -- and ROLLOUT, 6-3 step 4d: v6)
    {"beta", "sim/flightmodel/position/beta"}, {"r", "sim/flightmodel/position/R"},
    {"p", "sim/flightmodel/position/P"},
    {"trk_mag", "sim/cockpit2/gauges/indicators/ground_track_mag_pilot"},
    {"rud_in", "laminar/B747/flt_ctrls/rudder_input"}, {"ap_rud", "laminar/B747/autopilot/rudder_cmd"},
    {"roll_ratio", "laminar/B747/flt_ctrls/custom_roll_ratio"}, {"roll_cmd", "laminar/B747/autopilot/roll_cmd"},
    {"loc_dots", "sim/cockpit2/radios/indicators/nav1_hdef_dots_pilot"},
    -- the yaw dampers' commands (ratio of their authority), the rudders
    -- (degrees), the lateral load factor and the true airspeed (m/s)
    -- (6-3 step 6b: v7)
    {"yd_upr", "laminar/B747/flt_ctrls/yaw_damper_upr"}, {"yd_lwr", "laminar/B747/flt_ctrls/yaw_damper_lwr"},
    {"rud_upr", "laminar/B747/flt_ctrls/rudder_upr_pos"}, {"rud_lwr", "laminar/B747/flt_ctrls/rudder_lwr_pos"},
    {"ny", "sim/flightmodel/forces/g_side"}, {"tas", "sim/flightmodel/position/true_airspeed"},
    -- the FMC's VNAV (6-1/6-2 step 9c: v8): the phase, the sub-mode asked
    -- for, PTH's vertical speed, the deviation from the path, the target
    -- speed, the A/T mode asked for
    {"fvn_phase", "laminar/B747/fms/vnav/phase"}, {"fvn_mode", "laminar/B747/fms/vnav/mode"},
    {"fvn_vs", "laminar/B747/fms/vnav/vs"}, {"fvn_dev", "laminar/B747/fms/vnav/path_dev"},
    {"fvn_cas", "laminar/B747/fms/vnav/cas"}, {"fvn_at", "laminar/B747/fms/vnav/at"},
    {"fvn_dist", "laminar/B747/fms/vnav/dist"},
    {"lat", "sim/flightmodel/position/latitude"}, {"lon", "sim/flightmodel/position/longitude"},
    -- the A/T's servo (the FMC's step 9f2: v9): the lever 1's position,
    -- the servo's command, excited
    {"lever_1", "laminar/B747/engine/throttle", 0}, {"at_cmd", "laminar/B747/autothrottle/lever_cmd"},
    {"at_servo", "laminar/B747/autothrottle/servo"},
    -- the FMC's LNAV (2026-11-03: v10): the cross-track error (nm, right
    -- positive), the desired track, the roll it asks for, the procedure
    -- turn's phase
    {"lnav_xtk", "laminar/B747/fms/lnav/xtk"}, {"lnav_dtk", "laminar/B747/fms/lnav/dtk"},
    {"lnav_roll", "laminar/B747/fms/lnav/roll"}, {"pturn_phase", "laminar/B747/fms/lnav/pturn_phase"},
    -- the flare and the touchdown (2026-11-04: v11): the AFDS's pitch
    -- command (degrees), the flight model's vertical speed (fpm; the "vs"
    -- column is the VSI's, which lags), the speedbrakes' deployment, the
    -- PSEU's primary ground, the gear's normal force (N)
    {"pitch_cmd", "laminar/B747/autopilot/pitch_cmd"}, {"vs_i", "sim/flightmodel/position/vh_ind_fpm"},
    {"sb_ratio", "sim/flightmodel2/controls/speedbrake_ratio"}, {"pri_gnd", "laminar/B747/gear/air_ground/pri_gnd"},
    {"fnrml_gear", "sim/flightmodel/forces/fnrml_gear"},
    -- the speed law's target (2026-11-12: v12; kt, 0 without the speed law):
    -- FLCH's, VNAV SPD's, T/O's and G/A's speed within the speed protection
    -- (the acceleration against the way: notes/ATA-22.md §62,
    -- tests/flight/tools/spd_step.lua)
    {"pitch_target", "laminar/B747/autopilot/pitch_target"},
    -- the real time (2026-11-12: v13; seconds since the recording began, the
    -- process's clock: os.clock is the elapsed time on Windows). X-Plane does
    -- not let the sim's time move more than about 1/19.9 s a frame, so a frame
    -- that took seconds shows only as frame_rate at that floor: with this
    -- column its length (tests/flight/tools/frame_jumps.lua; the jumps right
    -- after X-Plane stood still, PROGRESS.md)
    {"wall"},
    -- the pitching moments X-Plane's flight model has about the centre of
    -- gravity (N m, nose up plus): the aerodynamic, the engines' and the
    -- total; X-Plane's stabilizer (degrees, leading edge up plus) and the
    -- aerodynamic corrections' part of it (2026-11-24: v14; the thrust's
    -- pitching moment and the stabilizer's moment a degree, the 2026-11-23
    -- review's FCTL-2: notes/AERO.md §3.27, tests/flight/tools/moment_fit.lua)
    {"m_aero", "sim/flightmodel/forces/M_aero"}, {"m_prop", "sim/flightmodel/forces/M_prop"},
    {"m_total", "sim/flightmodel/forces/M_total"},
    {"stab_deg", "sim/flightmodel2/controls/stabilizer_deflection_degrees"},
    {"stab_corr", "laminar/B747/flt_ctrls/stab_corr_deg"},
    -- the lateral and directional forces and moments of X-Plane's flight
    -- model about the centre of gravity (2026-12-04: v15; N and N m, to the
    -- right, right wing down and nose right plus): the aerodynamic, the
    -- engines', the total, the gear's yaw moment and side force; the roll
    -- and yaw accelerations (deg/s2); the control surfaces as the flight
    -- model has them (degrees: the two rudders, the inboard and outboard
    -- ailerons, the spoiler panels by number) and the pilot's pedals and
    -- rudder trim. For the fit of the lateral-directional derivatives on the
    -- moments themselves (GAP N19-AERO-05: notes/AERO.md §3.33,
    -- tests/flight/tools/latdir_fit.lua)
    {"l_aero", "sim/flightmodel/forces/L_aero"}, {"n_aero", "sim/flightmodel/forces/N_aero"},
    {"fside_aero", "sim/flightmodel/forces/fside_aero"},
    {"l_prop", "sim/flightmodel/forces/L_prop"}, {"n_prop", "sim/flightmodel/forces/N_prop"},
    {"l_total", "sim/flightmodel/forces/L_total"}, {"n_total", "sim/flightmodel/forces/N_total"},
    {"n_gear", "sim/flightmodel/forces/N_gear"}, {"fside_gear", "sim/flightmodel/forces/fside_gear"},
    {"p_dot", "sim/flightmodel/position/P_dot"}, {"r_dot", "sim/flightmodel/position/R_dot"},
    {"xrud_lwr", "sim/flightmodel/controls/vstab2_rud1def"}, {"xrud_upr", "sim/flightmodel/controls/vstab2_rud2def"},
    {"xail_li", "sim/flightmodel/controls/wing2l_ail1def"}, {"xail_ri", "sim/flightmodel/controls/wing2r_ail1def"},
    {"xail_lo", "sim/flightmodel/controls/wing4l_ail2def"}, {"xail_ro", "sim/flightmodel/controls/wing4r_ail2def"},
    {"xspl_1", "sim/flightmodel/controls/wing3l_spo1def"}, {"xspl_3", "sim/flightmodel/controls/wing3l_spo2def"},
    {"xspl_4", "sim/flightmodel/controls/wing2l_spo1def"}, {"xspl_5", "sim/flightmodel/controls/wing1l_spo1def"},
    {"xspl_8", "sim/flightmodel/controls/wing1r_spo1def"}, {"xspl_9", "sim/flightmodel/controls/wing2r_spo1def"},
    {"xspl_10", "sim/flightmodel/controls/wing3r_spo2def"}, {"xspl_12", "sim/flightmodel/controls/wing3r_spo1def"},
    {"pedal", "sim/cockpit2/controls/yoke_heading_ratio"}, {"rud_trim", "sim/cockpit2/controls/rudder_trim"},
    -- the fin's ten elements, root to tip, as the flight model has them
    -- (2026-12-04: v16; part 19 of sim/flightmodel/parts, the vertical
    -- stabilizer 2, a [56][10][4] array read flat): the local angle of
    -- attack (degrees) and the lift coefficient. The fin's lift slope and
    -- the rudders' part of the lift, read directly (GAP N19-AERO-05:
    -- tests/flight/tools/fin_elements.lua)
    {"fin_a0", "sim/flightmodel/parts/alpha_el", 760}, {"fin_a1", "sim/flightmodel/parts/alpha_el", 764},
    {"fin_a2", "sim/flightmodel/parts/alpha_el", 768}, {"fin_a3", "sim/flightmodel/parts/alpha_el", 772},
    {"fin_a4", "sim/flightmodel/parts/alpha_el", 776}, {"fin_a5", "sim/flightmodel/parts/alpha_el", 780},
    {"fin_a6", "sim/flightmodel/parts/alpha_el", 784}, {"fin_a7", "sim/flightmodel/parts/alpha_el", 788},
    {"fin_a8", "sim/flightmodel/parts/alpha_el", 792}, {"fin_a9", "sim/flightmodel/parts/alpha_el", 796},
    {"fin_cl0", "sim/flightmodel/parts/cl_el_raw", 760}, {"fin_cl1", "sim/flightmodel/parts/cl_el_raw", 764},
    {"fin_cl2", "sim/flightmodel/parts/cl_el_raw", 768}, {"fin_cl3", "sim/flightmodel/parts/cl_el_raw", 772},
    {"fin_cl4", "sim/flightmodel/parts/cl_el_raw", 776}, {"fin_cl5", "sim/flightmodel/parts/cl_el_raw", 780},
    {"fin_cl6", "sim/flightmodel/parts/cl_el_raw", 784}, {"fin_cl7", "sim/flightmodel/parts/cl_el_raw", 788},
    {"fin_cl8", "sim/flightmodel/parts/cl_el_raw", 792}, {"fin_cl9", "sim/flightmodel/parts/cl_el_raw", 796},
    -- the whole fin's lift and drag as X-Plane gives them for data output
    -- (2026-12-05: v17; N, across and along the local stream): the fin's own
    -- drag in the cruise, with an engine out and in the wind on the ground
    -- (GAP N19-AERO-05: tests/flight/tools/fin_tunnel.lua)
    {"fin_nrml", "sim/flightmodel/parts/nrml_force", 19}, {"fin_axil", "sim/flightmodel/parts/axil_force", 19},
}
-- the four engines' thrust, for the "thrust" column
local THRUST = {{"sim/flightmodel/engine/POINT_thrust", 0}, {"sim/flightmodel/engine/POINT_thrust", 1},
    {"sim/flightmodel/engine/POINT_thrust", 2}, {"sim/flightmodel/engine/POINT_thrust", 3}}
-- states whose changes go to events.csv
local EVENTS = {"fma", "fma_roll", "fma_pitch_armed", "fma_roll_armed", "fma_at", "servos_on", "on_ground", "flap"}

-- Bind every column that exists in this X-Plane; a missing dataref leaves
-- its column empty and is logged once.
local bound = {}     -- column name -> global variable name
local scale = {}
local missing = {}
local function bind(var, name, index)
    if XPLMFindDataRef(name) == nil then return false end
    if index ~= nil then dataref(var, name, "readonly", index) else dataref(var, name, "readonly") end
    return true
end
for i, c in ipairs(COLUMNS) do
    if c[2] ~= nil then
        local var = "B747FT_c" .. i
        if bind(var, c[2], c[3]) then
            bound[c[1]] = var
            scale[c[1]] = c[4]
        else
            missing[#missing + 1] = c[2]
        end
    end
end
local thrust_vars = {}
for i, c in ipairs(THRUST) do
    local var = "B747FT_thrust" .. i
    if bind(var, c[1], c[2]) then thrust_vars[#thrust_vars + 1] = var end
end
if #missing > 0 then
    logMsg("B747 flighttest: datarefs not found, columns left empty: " .. table.concat(missing, ", "))
end

local function value(col)
    local var = bound[col]
    if var == nil then return nil end
    local v = _G[var]
    if v == nil then return nil end
    local s = scale[col]
    if s == -1 then return (v > 0) and (1 / v) or 0 end
    if s ~= nil then return v * s end
    return v
end
local function fmt(v)
    if v == nil then return "" end
    if v == math.floor(v) and math.abs(v) < 1e9 then return string.format("%d", v) end
    return string.format("%.4f", v)
end

local session, events = nil, nil
local buffer, buffered = {}, 0
local t0 = 0
local wall0 = 0
local last = {}
local ext = {}
local function track(col, v)
    if v == nil then return end
    local e = ext[col]
    if e == nil then ext[col] = {min = v, max = v} return end
    if v < e.min then e.min = v end
    if v > e.max then e.max = v end
end

local function sim_time()
    local v = value("sim_t")
    return v or os.clock()
end

local function open(name)
    local f = io.open(OUT_DIR .. name, "w")
    if f == nil then
        -- the run script creates OUT_DIR; fall back to Output/ if it does not exist
        f = io.open(SYSTEM_DIRECTORY .. "Output/B747_flighttest_" .. name, "w")
    end
    return f
end

local function flush()
    if session ~= nil and buffered > 0 then
        session:write(table.concat(buffer))
        session:flush()
        buffer, buffered = {}, 0
    end
end

function B747FT_start()
    if session ~= nil then B747FT_stop() end
    session = open("session.csv")
    events = open("events.csv")
    if session == nil or events == nil then
        logMsg("B747 flighttest: cannot open the output files under " .. OUT_DIR)
        session, events = nil, nil
        return
    end
    local names = {}
    for _, c in ipairs(COLUMNS) do names[#names + 1] = c[1] end
    session:write(table.concat(names, ",") .. "\n")
    events:write("sim_t,t,state,from,to\n")
    t0 = sim_time()
    wall0 = os.clock()
    last, ext = {}, {}
    events:write(string.format("%s,0,start,,%s\n", fmt(t0), AIRCRAFT_FILENAME or ""))
    events:flush()
    logMsg("B747 flighttest: recording v" .. VERSION .. " to " .. OUT_DIR)
end

function B747FT_stop()
    if session == nil then return end
    flush()
    session:close()
    local t = sim_time() - t0
    events:write(string.format("%s,%s,stop,,\n", fmt(sim_time()), fmt(t)))
    events:close()
    session, events = nil, nil
    local f = open("summary.txt")
    if f ~= nil then
        f:write("B747 flighttest v" .. VERSION .. "  aircraft " .. (AIRCRAFT_FILENAME or "") .. "\n")
        f:write(string.format("duration_s %.2f\n", t))
        local cols = {}
        for col in pairs(ext) do cols[#cols + 1] = col end
        table.sort(cols)
        for _, col in ipairs(cols) do
            f:write(string.format("%s min %s max %s\n", col, fmt(ext[col].min), fmt(ext[col].max)))
        end
        f:close()
    end
    logMsg("B747 flighttest: stopped")
end

function B747FT_mark()
    if events == nil then return end
    events:write(string.format("%s,%s,mark,,\n", fmt(sim_time()), fmt(sim_time() - t0)))
    events:flush()
end

function B747FT_frame()
    if session == nil then return end
    local now = sim_time()
    local row = {}
    for i, c in ipairs(COLUMNS) do
        local v
        if c[1] == "t" then
            v = now - t0
        elseif c[1] == "wall" then
            v = os.clock() - wall0
        elseif c[1] == "thrust" then
            if #thrust_vars > 0 then
                local sum = 0
                for _, var in ipairs(thrust_vars) do sum = sum + (_G[var] or 0) end
                v = sum / #thrust_vars
            end
        else
            v = value(c[1])
        end
        row[i] = fmt(v)
        if c[1] ~= "t" and c[1] ~= "sim_t" and c[1] ~= "wall" then track(c[1], v) end
    end
    buffer[#buffer + 1] = table.concat(row, ",") .. "\n"
    buffered = buffered + 1
    for _, col in ipairs(EVENTS) do
        local v = value(col)
        if v ~= nil and last[col] ~= nil and v ~= last[col] then
            events:write(string.format("%s,%s,%s,%s,%s\n", fmt(now), fmt(now - t0), col, fmt(last[col]), fmt(v)))
        end
        last[col] = v
    end
    if buffered >= 60 then
        flush()
        events:flush()
    end
end

create_command("FlyWithLua/B747_flighttest/start", "B747 flight test: start recording", "B747FT_start()", "", "")
create_command("FlyWithLua/B747_flighttest/stop", "B747 flight test: stop recording", "B747FT_stop()", "", "")
create_command("FlyWithLua/B747_flighttest/mark", "B747 flight test: mark the event log", "B747FT_mark()", "", "")
do_every_frame("B747FT_frame()")
logMsg("B747 flighttest v" .. VERSION .. ": ready (" .. #COLUMNS .. " columns, " .. #missing .. " missing)")
