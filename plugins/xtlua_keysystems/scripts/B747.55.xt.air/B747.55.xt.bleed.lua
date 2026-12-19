-- The bleed air model (B747.55.bleed_model.lua) in the aircraft: reads the
-- P5 bleed panel, the START, AUTOSTART, FUEL CONTROL, fire and NAI switches,
-- N2, the APU, the buses, the packs, wing anti-ice and the demand pumps;
-- runs the model every frame and writes the valve positions, the engine and
-- duct pressures under their old names (notes/ATA-36.md §6), the P5 lights,
-- the EICAS messages, X-Plane's bleed air mode and, as X-Plane's
-- pressurization is taken over, its ducts' air and bleed loss. The packs'
-- flow comes from the pack glue. B747.55.xt.air.lua loads it after its
-- bindings and uses them (binding a number dataref again under the same name
-- would write 0 to it).
dofile("B747.55.bleed_model.lua")
local B = B747_bleed_model

B747DR_bleed_elec_ac            = find_dataref("laminar/B747/electrical/bus/ac")
B747DR_bleed_elec_dc            = find_dataref("laminar/B747/electrical/bus/dc")
B747DR_bleed_apu_sel_pos        = find_dataref("laminar/B747/electrical/apu/sel_dial_pos")
B747DR_bleed_wing_ai_valve_pos  = find_dataref("laminar/B747/antiice/wing/valve_pos")
B747DR_bleed_adp_1_psi          = find_dataref("laminar/B747/hydraulics/dem_pressure_1")
B747DR_bleed_adp_4_psi          = find_dataref("laminar/B747/hydraulics/dem_pressure_4")
B747DR_bleed_light_sys_fault    = find_dataref("laminar/B747/air/light/sys_fault")
B747DR_bleed_light_isln_valve   = find_dataref("laminar/B747/air/light/isln_valve")
B747DR_bleed_light_apu_valve    = find_dataref("laminar/B747/air/light/apu_valve")
simDR_bleed_fail_apu_press      = find_dataref("sim/operation/failures/rel_APU_press")
-- (2026-11-25) the RB211's core's speed is its N3 (its shown N2 is the IP's,
-- B747.42.xt.EEC.RR.lua)
B747DR_bleed_engine_type        = find_dataref("laminar/B747/engines/type")
B747DR_bleed_display_N3         = find_dataref("laminar/B747/engines/display_N3")
-- (2026-11-04) the failures (notes/ATA-36.md §10)
B747DR_bleed_fail_ovht          = find_dataref("laminar/B747/air/fail/bleed_ovht")
B747DR_bleed_fail_ovpress       = find_dataref("laminar/B747/air/fail/bleed_ovpress")
B747DR_bleed_fail_hpsov_closed  = find_dataref("laminar/B747/air/fail/hpsov_closed")
B747DR_bleed_fail_hpsov_open    = find_dataref("laminar/B747/air/fail/hpsov_open")
B747DR_bleed_fail_prv_closed    = find_dataref("laminar/B747/air/fail/prv_closed")
B747DR_bleed_fail_prv_open      = find_dataref("laminar/B747/air/fail/prv_open")
B747DR_bleed_fail_start_open    = find_dataref("laminar/B747/air/fail/start_valve_open")
B747DR_bleed_fail_start_closed  = find_dataref("laminar/B747/air/fail/start_valve_closed")
B747DR_bleed_fail_apu_air       = find_dataref("laminar/B747/air/fail/apu_air")
-- (2026-12-04, N19-FAIL-01) the isolation valves L, R and the APU bleed
-- isolation valve stuck where they are (notes/ATA-36.md §14)
B747DR_bleed_fail_isln          = find_dataref("laminar/B747/air/fail/isln")
B747DR_bleed_fail_apu_isln      = find_dataref("laminar/B747/air/fail/apu_isln")
-- a duct leak L, C, R (the fire module's failure: BLD DUCT LEAK)
B747DR_bleed_fail_duct_leak     = find_dataref("laminar/B747/fire/fail/duct_leak")
-- (2026-11-04; PNEU-07) the ground air cart (notes/ATA-36.md §11)
B747DR_bleed_ground_air         = find_dataref("laminar/B747/air/ground_air/connected")
simDR_bleed_groundspeed         = find_dataref("sim/flightmodel/position/groundspeed")
-- it gives 40 psi: the start needs 30 psi less 1 for each 1,000 ft (FCOM
-- p.183, SP.7.1) and a cart gives 30 to 45 psi (ATA70_80 p.549-550); 40 is
-- an estimate. It is taken away when the airplane moves (above 1 m/s) or
-- flies (estimate: the ground crew's)
local GROUND_AIR_PSI, GROUND_AIR_MOVING_MS = 40, 1
function B747_ground_air_connect_CMDhandler(phase, duration)
    if phase == 0 then
        if B747DR_bleed_ground_air > 0.5 then B747DR_bleed_ground_air = 0
        elseif simDR_bleed_groundspeed <= GROUND_AIR_MOVING_MS and B747DR_pack_pseu_pri_gnd == 1 then
            B747DR_bleed_ground_air = 1
        end
    end
end
B747CMD_ground_air_connect = deferred_command("laminar/B747/air/ground_air/connect",
    "Connect or disconnect the ground air cart", B747_ground_air_connect_CMDhandler)
B747DR_bleed_CAS_status         = find_dataref("laminar/B747/CAS/status_status")
B747DR_bleed_start_valve_cmd    = find_dataref("laminar/B747/engines/start_valve_cmd")
B747DR_bleed_ext_air            = find_dataref("laminar/B747/air/ext_air")
-- (2026-12-19, PNEU-12) the GE airplane's thrust reversers (X-Plane's
-- position), and the bleed air for them (read by B747.40.xt.reverser.lua)
simDR_bleed_rev_deploy          = find_dataref("sim/flightmodel2/engines/thrust_reverser_deploy_ratio")
B747DR_bleed_rev_air            = find_dataref("laminar/B747/air/engine_rev_air")
-- X-Plane's ducts (left, centre, right) and bleed loss, while the pressurization is taken over
simDR_bleed_available_L         = find_dataref("sim/cockpit2/bleedair/indicators/bleed_available_left")
simDR_bleed_available_C         = find_dataref("sim/cockpit2/bleedair/indicators/bleed_available_center")
simDR_bleed_available_R         = find_dataref("sim/cockpit2/bleedair/indicators/bleed_available_right")
simDR_engine_bleed_loss         = find_dataref("sim/cockpit2/bleedair/indicators/engine_loss_from_bleed_air_ratio")
simDR_apu_bleed_loss            = find_dataref("sim/cockpit2/bleedair/indicators/APU_loss_from_bleed_air_ratio")
local BLEED_PSI, BLEED_MAX = 27.5, 1.5  -- X-Plane's duct air: psi for 1.0, most
local ENGINE_LOSS, APU_LOSS = 1, 15     -- degC per pack of flow

local BLEED_SWITCH = 77         -- button_switch/position[77-80]: ENGINE BLEED 1-4
local NAI_SWITCH = 68           -- button_switch/position[68-71]: NAI 1-4
local START_SWITCH = 16         -- toggle_switch/position[16-19]: START 1-4
local AUTOSTART_SWITCH = 45
local VALVE_SPEED = 20          -- PRSOV and start valve animation, as before

-- EICAS message slots (laminar/B747/CAS/advisory_status, B747.87.xt.warning.lua)
local ADV_OVHT = 22             -- BLD 1-4 OVHT/PRV: 22-25
local ADV_ISLN_APU = 34         -- >BLEED ISLN APU
local ADV_ISLN = 35             -- BLEED ISLN L, R: 35-36
local ADV_OFF = 39              -- >BLEED 1-4 OFF: 39-42
local ADV_BLEED = 26            -- (2026-11-04) BLEED 1-4: 26-29
local ADV_HP_ENG = 30           -- (2026-11-04) BLEED HP ENG 1-4: 30-33
-- STATUS slots (laminar/B747/CAS/status_status, B747.87.xt.warning.lua)
local STATUS_ASCTU = 20         -- BLEED ASCTU A, B: 20-21
local STATUS_ISLN = 22          -- BLEED ISLN L, R: 22-23
local STATUS_ISLN_APU = 24      -- BLEED ISLN APU
-- (2026-11-04) BLEED HP ENG 1-4: 107-110, BLEED OVPRESS 1-4: 111-114,
-- BLEED PRV ENG 1-4: 115-118, BLEED 1-4 OVHT: 119-122
local STATUS_HP_ENG, STATUS_OVPRESS, STATUS_PRV_ENG, STATUS_OVHT = 107, 111, 115, 119

local bleed_state = B.new()
local bleed_inputs = B.inputs()
bleed_inputs.start_cmd = {false, false, false, false}     -- from laminar/B747/engines/start_valve_cmd

local function flag(v)
    if v then return 1 end
    return 0
end

-- (2026-11-11 review) a demand pump's hydraulic load from its system's
-- pressure: 3,000 psi with no flow, 2,850 at the pumps' rated flow (the
-- hydraulic model's law, B747.19.hyd_model.lua: ATA22 p.6, ATA29_32 p.26)
local function adp_load(psi)
    return math.max(0, math.min(1, (3000 - psi) / 150))
end

local function engine(n)
    if n == 1 then return B747bleedAir.engine1
    elseif n == 2 then return B747bleedAir.engine2
    elseif n == 3 then return B747bleedAir.engine3 end
    return B747bleedAir.engine4
end

local function fire_out(n)
    if n == 1 then return B747DR_engine01_fire_ext_switch_pos_arm > 0.5
    elseif n == 2 then return B747DR_engine02_fire_ext_switch_pos_arm > 0.5
    elseif n == 3 then return B747DR_engine03_fire_ext_switch_pos_arm > 0.5 end
    return B747DR_engine04_fire_ext_switch_pos_arm > 0.5
end

local function read_inputs(inp)
    for n = 1, 4 do
        inp.bleed_on[n] = B747DR_button_switch_position[BLEED_SWITCH + n - 1] > 0.95
        inp.nai_on[n] = B747DR_button_switch_position[NAI_SWITCH + n - 1] > 0.95
        inp.start_pulled[n] = B747DR_toggle_switch_position[START_SWITCH + n - 1] > 0.95
        inp.fuel_run[n] = B747DR_fuel_control_toggle_switch_pos[n - 1] > 0.95
        inp.start_cmd[n] = B747DR_bleed_start_valve_cmd[n - 1] > 0.5   -- the engine start model (manual or autostart)
        inp.fire_out[n] = fire_out(n)
        inp.rev_out[n] = B747DR_bleed_engine_type == 1 and simDR_bleed_rev_deploy[n - 1] > 0.01
        inp.n2[n] = B747DR_bleed_engine_type == 2 and B747DR_bleed_display_N3[n - 1] or B747DR_display_N2[n - 1]
        inp.dc[n] = B747DR_bleed_elec_dc[n - 1] > 0.5
        inp.ac[n] = B747DR_bleed_elec_ac[n - 1] > 0.5
    end
    inp.autostart = B747DR_button_switch_position[AUTOSTART_SWITCH] > 0.95
    inp.isln_on[1] = B747DR_button_switch_position[75] > 0.95
    inp.isln_on[2] = B747DR_button_switch_position[76] > 0.95
    inp.apu_bleed_on = B747DR_button_switch_position[81] > 0.95
    inp.apu_selector = B747DR_bleed_apu_sel_pos
    inp.apu_n1 = simDR_apu_N1_pct
    -- (2026-11-12 review HA-7) the APU fire switch pulled closes the APU
    -- bleed valve (LH36 p.88-89); before, never passed (the valve closed
    -- only when the APU's N1 fell)
    inp.apu_fire_out = B747DR_bleed_apu_fire_arm > 0.5
    -- the APU's air: X-Plane's failure (inoperative) or the aircraft's
    -- (2026-11-04); the engines' failures
    inp.apu_air_failed = simDR_bleed_fail_apu_press == 6 or B747DR_bleed_fail_apu_air > 0.5
    local f = inp.fail
    for n = 1, 4 do
        inp.overheat[n] = B747DR_bleed_fail_ovht[n - 1] > 0.5
        f.ovpress[n] = B747DR_bleed_fail_ovpress[n - 1] > 0.5
        f.hpsov_closed[n] = B747DR_bleed_fail_hpsov_closed[n - 1] > 0.5
        f.hpsov_open[n] = B747DR_bleed_fail_hpsov_open[n - 1] > 0.5
        f.prv_closed[n] = B747DR_bleed_fail_prv_closed[n - 1] > 0.5
        f.prv_open[n] = B747DR_bleed_fail_prv_open[n - 1] > 0.5
        f.start_open[n] = B747DR_bleed_fail_start_open[n - 1] > 0.5
        f.start_closed[n] = B747DR_bleed_fail_start_closed[n - 1] > 0.5
    end
    f.isln[1] = B747DR_bleed_fail_isln[0] > 0.5
    f.isln[2] = B747DR_bleed_fail_isln[1] > 0.5
    f.apu_isln = B747DR_bleed_fail_apu_isln > 0.5
    for p = 1, 3 do inp.leak[p] = B747DR_bleed_fail_duct_leak[p - 1] > 0.5 end
    for p = 1, 3 do inp.pack_flow[p] = B747_pack_out.flow[p] end      -- the pack model, last frame
    inp.wai[1] = B747DR_bleed_wing_ai_valve_pos[0] > 0.5
    inp.wai[2] = B747DR_bleed_wing_ai_valve_pos[1] > 0.5
    inp.adp[1] = B747DR_bleed_adp_1_psi > 0
    inp.adp[2] = B747DR_bleed_adp_4_psi > 0
    inp.adp_load[1] = adp_load(B747DR_bleed_adp_1_psi)
    inp.adp_load[2] = adp_load(B747DR_bleed_adp_4_psi)
    inp.altitude = simDR_indicated_altitude_pilot
    -- (2026-11-11) the outside air for the APU's air (the bleed model's
    -- APU_CAP): the static pressure (B747.55.xt.press.lua's binding) and the
    -- outside air temperature (B747.55.xt.eqcool.lua's); without a pressure
    -- yet, ISA (nil)
    local pa = simDR_press_baro_pas
    inp.amb_delta = (pa and pa > 1000) and pa / 101325 or nil
    inp.amb_theta = (simDR_eqcool_oat + 273.15) / 288.15
    -- (2026-11-04) in flight by the PSEU (the pack glue's binding: one
    -- binding of it in this module)
    inp.air = B747DR_pack_pseu_pri_gnd ~= nil and B747DR_pack_pseu_pri_gnd ~= 1
    -- (2026-11-04; PNEU-07) the ground air cart, standing on the ground
    if B747DR_bleed_ground_air > 0.5 and (inp.air or simDR_bleed_groundspeed > GROUND_AIR_MOVING_MS) then
        B747DR_bleed_ground_air = 0
    end
    inp.ground_air_psi = B747DR_bleed_ground_air > 0.5 and GROUND_AIR_PSI or 0
end

local function write_outputs(out)
    for n = 1, 4 do
        local o, e = out.eng[n], engine(n)
        e.psi = o.psi
        e.bleed_air_valve.target_pos = o.prsov_open and 1 or 0
        e.bleed_air_valve.pos = B747_set_anim_value(e.bleed_air_valve.pos, e.bleed_air_valve.target_pos, 0.0, 1.0, VALVE_SPEED)
        e.bleed_air_start_valve.target_pos = o.start_valve_open and 1 or 0
        e.bleed_air_start_valve.pos = B747_set_anim_value(e.bleed_air_start_valve.pos, e.bleed_air_start_valve.target_pos, 0.0, 1.0, VALVE_SPEED)
        B747DR_bleed_light_sys_fault[n - 1] = flag(o.sys_fault)
        B747DR_bleed_rev_air[n - 1] = flag(o.rev_air)
        B747DR_CAS_advisory_status[ADV_OVHT + n - 1] = flag(o.ovht_alert)
        B747DR_CAS_advisory_status[ADV_OFF + n - 1] = flag(o.off_alert)
        -- (2026-11-04) the failures' messages
        B747DR_CAS_advisory_status[ADV_BLEED + n - 1] = flag(o.bleed_alert)
        B747DR_CAS_advisory_status[ADV_HP_ENG + n - 1] = flag(o.hp_alert)
        B747DR_bleed_CAS_status[STATUS_HP_ENG + n - 1] = flag(o.st_hp)
        B747DR_bleed_CAS_status[STATUS_OVPRESS + n - 1] = flag(o.st_ovpress)
        B747DR_bleed_CAS_status[STATUS_PRV_ENG + n - 1] = flag(o.st_prv)
        B747DR_bleed_CAS_status[STATUS_OVHT + n - 1] = flag(o.st_ovht)
    end
    B747bleedAir.isolation_valve_L.pos = out.isln_pos[1]
    B747bleedAir.isolation_valve_R.pos = out.isln_pos[2]
    B747bleedAir.apu.bleed_air_valve.pos = out.apu_pos
    B747_duct_pressure_L = out.duct[1]
    B747_duct_pressure_C = out.duct[2]
    B747_duct_pressure_R = out.duct[3]
    B747DR_bleed_light_isln_valve[0] = flag(out.isln_light[1])
    B747DR_bleed_light_isln_valve[1] = flag(out.isln_light[2])
    B747DR_bleed_light_apu_valve = flag(out.apu_light)
    local ext = flag(out.ext_air)     -- the ECS synoptic's EXT AIR (FCOM p.578)
    if B747DR_bleed_ext_air ~= ext then B747DR_bleed_ext_air = ext end
    B747DR_CAS_advisory_status[ADV_ISLN] = flag(out.isln_alert[1])
    B747DR_CAS_advisory_status[ADV_ISLN + 1] = flag(out.isln_alert[2])
    B747DR_CAS_advisory_status[ADV_ISLN_APU] = flag(out.apu_alert)
    -- the STATUS messages of the same disagreements (ATA30_32_35_36 p.24)
    -- and of the ASCTU channels
    B747DR_bleed_CAS_status[STATUS_ISLN] = flag(out.isln_alert[1])
    B747DR_bleed_CAS_status[STATUS_ISLN + 1] = flag(out.isln_alert[2])
    B747DR_bleed_CAS_status[STATUS_ISLN_APU] = flag(out.apu_alert)
    B747DR_bleed_CAS_status[STATUS_ASCTU] = flag(out.asctu_alert[1])
    B747DR_bleed_CAS_status[STATUS_ASCTU + 1] = flag(out.asctu_alert[2])

    -- X-Plane's own bleed air feeds its pressurisation and its air starters.
    -- X-Plane ties its isolation valves to the mode (4 APU closes both, so
    -- the APU air cannot reach the starters; 5 auto opens both; 0 off closes
    -- both), so only the mode is set: auto while the ducts have air, off
    -- when they are empty. The valves the crew sees are the model's.
    -- Read first: XTLua passes on only a value that differs from the one it
    -- holds (TESTING.md §1.2).
    local mode = 0
    if out.duct[1] + out.duct[2] + out.duct[3] > 0.5 then mode = 5 end
    if simDR_bleed_air_mode ~= mode then simDR_bleed_air_mode = mode end

    -- With the pressurization taken over (override_pressurization, the air
    -- init script) X-Plane stops working out its ducts and the bleed loss
    -- of the engines and the APU; its air starters still turn with the
    -- ducts' air. The air in each duct is its pressure over 27.5 psi, at
    -- most 1.5: X-Plane's own values in the same starts (estimate measured
    -- in X-Plane, 2026-10-24, so the starts take the same time). The loss is
    -- an inlet temperature rise: 1 degC per pack of flow an engine gives, 15
    -- for the APU (estimate: X-Plane's own with three packs on four engines
    -- at idle, and with the APU turning a starter).
    local al, ac, ar = math.min(BLEED_MAX, out.duct[1] / BLEED_PSI), math.min(BLEED_MAX, out.duct[2] / BLEED_PSI),
        math.min(BLEED_MAX, out.duct[3] / BLEED_PSI)
    if simDR_bleed_available_L ~= al then simDR_bleed_available_L = al end
    if simDR_bleed_available_C ~= ac then simDR_bleed_available_C = ac end
    if simDR_bleed_available_R ~= ar then simDR_bleed_available_R = ar end
    for n = 1, 4 do
        local loss = ENGINE_LOSS * out.eng[n].flow
        if simDR_engine_bleed_loss[n - 1] ~= loss then simDR_engine_bleed_loss[n - 1] = loss end
    end
    local apu_loss = APU_LOSS * out.apu_flow
    if simDR_apu_bleed_loss ~= apu_loss then simDR_apu_bleed_loss = apu_loss end
end

-- a new flight
function B747_bleed_flight_start()
    bleed_state = B.new()
end

-- every frame
function B747_bleed()
    read_inputs(bleed_inputs)
    write_outputs(B.update(bleed_state, bleed_inputs, SIM_PERIOD))
end
