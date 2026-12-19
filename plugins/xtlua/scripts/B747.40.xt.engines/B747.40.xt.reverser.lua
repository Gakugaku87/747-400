-- The thrust reverser model (B747.40.reverser_model.lua) in the aircraft:
-- after the reverse lever logic (B747_prop_mode) has set X-Plane's prop
-- mode from the levers and commands, it keeps a reverser stowed, or
-- deployed, while it has no power or no ground, and writes ENG n REVERSER
-- (advisories 126-129). B747.40.xt.engines.lua loads it and calls
-- B747_reverser() every frame after B747_prop_mode().
dofile("B747.40.reverser_model.lua")
local R = B747_reverser_model

-- scalar datarefs read through their globals
B747DR_reverser_hyd_psi_1       = find_dataref("laminar/B747/hydraulics/pressure_1")
B747DR_reverser_hyd_psi_2       = find_dataref("laminar/B747/hydraulics/pressure_2")
B747DR_reverser_hyd_psi_3       = find_dataref("laminar/B747/hydraulics/pressure_3")
B747DR_reverser_hyd_psi_4       = find_dataref("laminar/B747/hydraulics/pressure_4")
-- (2026-12-04, N19-ENG-25) the bleed air model's failures (the other
-- plugin's: read a frame late, enough for a failure), 1 failed closed
B747DR_reverser_fail_prv_closed   = find_dataref("laminar/B747/air/fail/prv_closed")
B747DR_reverser_fail_hpsov_closed = find_dataref("laminar/B747/air/fail/hpsov_closed")
-- (2026-12-19, PNEU-12) the bleed air model's air for the GE's reversers
B747DR_reverser_rev_air           = find_dataref("laminar/B747/air/engine_rev_air")
-- (2026-12-04, N19-FAIL-01) the failure window's reverse lever interlock not
-- released (1 failed; created in the engines' init script), and the reverse
-- levers the 3D and the EEC read (B747.01's animation moves them after
-- X-Plane's throttle_jet_rev_ratio; this module runs after it, the EEC's
-- after this)
B747DR_reverser_fail_interlock    = find_dataref("laminar/B747/engines/fail/rev_interlock")
B747DR_reverser_lever             = find_dataref("laminar/B747/engine/throttle_reversor")
-- (2026-12-04, X-Plane s500) a reverse lever this little past its stop is
-- at it: X-Plane gives a lever written at reverse idle (-0.01) back as
-- -0.010098994
local LEVER_MARGIN = 0.001
local ADV_REVERSER = 126            -- ENG 1-4 REVERSER: 126-129
-- (2026-12-04, N19-ENG-19) STATUS ENG 1-4 REVERSER: 168-171
-- (laminar/B747/CAS/status_status; B747.87.xt.warning.lua, N19-WARN-05)
local STS_REVERSER = 168
B747DR_reverser_CAS_status      = find_dataref("laminar/B747/CAS/status_status")
local TYPES = {[0] = "PW", [1] = "GE", [2] = "RR"}
local fire_arm = {}

local reverser_state = R.new()
local reverser_inputs = R.inputs()

function B747_reverser_flight_start()
    reverser_state = R.new()
end

-- engine 0-3: the reverser may deploy (power and ground, as of the last
-- frame); the reverse commands ask X-Plane for reverse only then, so that
-- X-Plane does not start an unpowered reverser between frames
function B747_reverser_can_deploy(engine)
    return reverser_state.out.can_deploy[engine + 1]
end
-- (2026-12-04, N19-FAIL-01) engine 0-3: the furthest its reverse lever goes
-- (-1 full reverse; reverse idle with the failure window's interlock not
-- released), for the reverse hold commands (B747.40.xt.engines.lua), so that
-- they do not give X-Plane full reverse for a frame before the clamp below
function B747_reverser_full(engine)
    return reverser_state.out.lever_min[engine + 1]
end

function B747_reverser()
    local inp = reverser_inputs
    inp.type = TYPES[B747DR_engineType] or "PW"
    inp.pri_gnd = B747DR_engines_pseu_pri_gnd == 1
    inp.alt_gnd = B747DR_engines_pseu_alt_gnd == 1
    inp.hyd_psi[1], inp.hyd_psi[2] = B747DR_reverser_hyd_psi_1, B747DR_reverser_hyd_psi_2
    inp.hyd_psi[3], inp.hyd_psi[4] = B747DR_reverser_hyd_psi_3, B747DR_reverser_hyd_psi_4
    inp.xp_fail[1], inp.xp_fail[2] = simDR_thrust_rev_fail_01 == 6, simDR_thrust_rev_fail_02 == 6
    inp.xp_fail[3], inp.xp_fail[4] = simDR_thrust_rev_fail_03 == 6, simDR_thrust_rev_fail_04 == 6
    inp.ias = simDR_ind_airspeed_kts_pilot
    fire_arm[1], fire_arm[2] = B747DR_engine01_fire_ext_switch_pos_arm, B747DR_engine02_fire_ext_switch_pos_arm
    fire_arm[3], fire_arm[4] = B747DR_engine03_fire_ext_switch_pos_arm, B747DR_engine04_fire_ext_switch_pos_arm
    for n = 1, 4 do
        local i = n - 1
        inp.want[n] = simDR_prop_mode[i] == 3
        inp.asked[n] = B747_reverse_asked(i)
        inp.position[n] = simDR_thrust_rev_deploy_ratio[i]
        inp.running[n] = simDR_engine_running[i] == 1
        inp.fire_out[n] = fire_arm[n] > 0.5
        inp.prv_closed[n] = B747DR_reverser_fail_prv_closed[i] > 0.5
        inp.hpsov_closed[n] = B747DR_reverser_fail_hpsov_closed[i] > 0.5
        inp.rev_air[n] = B747DR_reverser_rev_air[i] > 0.5
        inp.interlock_fail[n] = B747DR_reverser_fail_interlock[i] > 0.5
    end
    local out = R.update(reverser_state, inp, SIM_PERIOD)
    for n = 1, 4 do
        local i = n - 1
        local mode = 1
        if out.reverse[n] then mode = 3 end
        if simDR_prop_mode[i] ~= mode then simDR_prop_mode[i] = mode end
        -- no reverse throttle for a reverser kept in: X-Plane would start moving it
        if mode == 1 and simDR_engine_throttle_jet[i] < 0 then simDR_engine_throttle_jet[i] = 0 end
        -- (N19-FAIL-01) the interlock not released: the reverse lever stops
        -- at reverse idle (X-Plane's lever and the airplane's: reverse idle
        -- thrust from the EEC). (2026-12-04, X-Plane s500) only past
        -- LEVER_MARGIN: before, X-Plane's reverse idle came back below the
        -- stop, so this wrote the lever every frame, and that write, made
        -- from the frame before's value, undid the Web API's move of the
        -- levers forward: reverser 3 never stowed
        local lever_min = out.lever_min[n]
        if simDR_engine_throttle_jet[i] < lever_min - LEVER_MARGIN then simDR_engine_throttle_jet[i] = lever_min end
        if B747DR_reverser_lever[i] < lever_min - LEVER_MARGIN then B747DR_reverser_lever[i] = lever_min end
        local msg = 0
        if out.message[n] then msg = 1 end
        if B747DR_CAS_advisory_status[ADV_REVERSER + i] ~= msg then B747DR_CAS_advisory_status[ADV_REVERSER + i] = msg end
        if STS_REVERSER then
            local sts = 0
            if out.status[n] then sts = 1 end
            if B747DR_reverser_CAS_status[STS_REVERSER + i] ~= sts then B747DR_reverser_CAS_status[STS_REVERSER + i] = sts end
        end
    end
end
