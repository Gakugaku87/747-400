-- 747-400 bleed air without X-Plane: the valves of the four engines (HPSOV,
-- PRV, PRSOV), the start valves, the left, centre and right ducts with the
-- L and R isolation valves, the APU bleed valve and ground air, the duct
-- pressures from what the sources give and the users take, and the P5
-- lights and EICAS messages of the system. Logic and sources:
-- docs/overhaul/notes/ATA-36.md §2-§4 (FCOM 2.10-2.50, LH36, ATA30_32_35_36).
--
--   local B = B747_bleed_model             -- in XTLua, after dofile
--   local B = dofile(".../B747.55.bleed_model.lua")   -- in the tests
--   local s = B.new()
--   local inp = B.inputs()                 -- fill it every frame
--   local out = B.update(s, inp, dt)       -- the same table every frame

local M = setmetatable({}, {})
B747_bleed_model = M

M.PRSOV_REG_PSI = 45            -- PRSOV regulates the duct side (LH36 p.64)
M.PRSOV_MIN_PSI = 10            -- PRSOV needs 10 psi to open (LH36 p.74)
M.PACK_MIN_PSI = 12             -- a pack's FCSOV needs 12 psi to open (ATA21 p.40-42; the pack model's)
M.PRV_START_DELAY_S = 15        -- PRV opens 15 s after the start valve closed (LH36 p.48)
M.OVHT_DELAY_S = 5              -- overheat switch (LH36 p.100)
M.DISAGREE_S = 10               -- BLEED ISLN L/R, >BLEED ISLN APU (ATA30_32_35_36 p.22, p.28)
M.ASCTU_BUS, M.ASCTU_DELAY_S = {1, 3}, 20  -- BLEED ASCTU A, B (status): channel A on DC bus 1,
                                -- B on DC bus 3, 20 s without (ATA30_32_35_36 p.16; LH36 p.92)
M.APU_N1, M.APU_DELAY_S = 95, 2 -- APU bleed valve: N1 95 % + 2 s (LH36 p.88-89)
M.N2_RUNNING = 50               -- >BLEED n OFF with the engine above 50 % N2 (LH36 p.68)

-- estimates: the sources give no numbers for these (notes/ATA-36.md §6).
-- Flow is in "packs": one pack at high flow, as the packs run on the
-- ground, is 1.0 (normal flow is 2/3: the pack model).
M.ENG_PSI_N2 = {25, 65}         -- engine bleed (PRV side) from 0 at 25 % N2 to full at 65 %
M.ENG_FULL_PSI = 60
M.ENG_CAP_N2 = {50, 90}         -- engine flow: 0 at 50 % N2, M.ENG_CAP_MAX at 90 %
M.ENG_CAP_MAX = 4.0             -- 1.5 at idle (65 %), 2.0 at 70 %: a crossbleed start needs the
                                -- donor at about 70 % N2 (FCOM p.183)
M.APU_PSI, M.APU_CAP = 42, 3.2  -- the APU runs all three packs, not three packs and a start
                                -- (FCOM p.895)
-- (2026-11-11, the user's "合わせて") the APU's air while a start is
-- signalled: the APU controller raises it from the START switch pulled (with
-- AUTOSTART, the FUEL CONTROL switch at RUN) until the starter cuts out at
-- 50 % N2 (ATA70_80 p.556). For two engines at once (FCOM p.123-124: "To
-- start two engines at the same time, it may be necessary to set three packs
-- off"): APU_START_CAP at ISA at sea level, times the outside air's
-- apu_air_ratio, never less than APU_CAP (estimate: the sources give no
-- figures). With demand pump 1 in AUTO, as before the start (FCOM p.119,
-- p.1483: its ADP on the APU's air, ADP_IDLE_FLOW), two starters on the
-- APU's air hold the duct at 31 psi at sea level with the packs off (22 psi
-- at 13,300 ft at ISA + 20), 25.5 psi with one pack on at ISA at sea level
-- (24.6 psi at 25 °C, 23.9 psi at 1,000 ft); one starter with three packs on
-- 23.5 psi (FCOM p.895: the APU's air runs all the packs except during an
-- engine start; FCOM p.183: the crew checks 30 psi, 1 psi less a 1,000 ft,
-- before a ground air start). Since 2026-12-18 the start valves open
-- without waiting for the start's air (below), and these pressures set how
-- fast X-Plane's air starters turn. Before, a valve waited for 25 psi (1
-- psi less a 1,000 ft): two at once with one pack on in cool air at high
-- pressure only (at sea level up to about 21 °C at 1013 hPa), three packs
-- and a start nowhere below about 12,000 ft. Before 2026-11-11, 3.2
-- whatever the air and the start: one start at a time even with the packs
-- off; then (the first 2026-11-11 change) 4.3 at all times, which raised the
-- duct's pressure on the APU's air for the packs too (the review)
M.APU_START_CAP = 4.38
-- (2026-11-04; APU-10) the APU's air in flight: one pack, up to 15,000 ft
-- (FCOM p.895: "APU bleed air is available in flight for one pack up to
-- 15,000 feet"); none above it (estimate: the sources give no fall-off)
M.APU_AIR_CAP, M.APU_AIR_ALT = 1.0, 15000
M.GND_CAP = 3.0                 -- ground air cart
M.STARTER_FLOW = 1.8
M.WAI_FLOW, M.ADP_FLOW = 0.5, 0.3
-- (2026-11-11 review) an ADP's air with its hydraulic load: ADP_IDLE_FLOW
-- unloaded (the system's leakage only, as before a start), ADP_FLOW at the
-- pump's rated flow (estimates: the sources give no turbine air; the pump
-- 32 gpm at 2,850 psi, ATA29_32 p.26). Before, ADP_FLOW whenever it ran
M.ADP_IDLE_FLOW = 0.1
M.DROOP = 0.3                   -- the duct falls by 30 % from no flow to full flow
M.DUCT_LAG_S = 1.0
M.ISLN_TRAVEL_S, M.APU_TRAVEL_S = 2, 2    -- motor valves (no value in the sources)
M.EXT_AIR_PSI = 5               -- EXT AIR: "ducts pressurized"
M.EXT_AIR_HOLD_S = 5            -- and "momentarily" after the air goes (FCOM p.578)
-- (2026-11-04) failures (notes/ATA-36.md §10): the ASCTU's delays. The
-- overpressure's 5 s is LH36 p.96; the valves' advisories have none in the
-- sources (5 s: estimate); the STATUS messages' time delays are
-- ATA30_32_35_36 p.58 (HP ENG 60 s), p.72 (PRV ENG 125 s), p.90 (OVHT 60 s)
M.OVPRESS_DELAY_S, M.FAULT_DELAY_S = 5, 5
M.ST_HP_S, M.ST_PRV_S, M.ST_OVHT_S = 60, 125, 60
-- with the HPSOV failed closed the IP stage alone: full pressure from a
-- higher N2 (estimate: the sources give the switching pressures only)
M.IP_PSI_N2 = {45, 85}
M.HP_N2 = 85                    -- the HP port used below it (the existing estimate)
-- (2026-11-04; PNEU-03) a ruptured duct (BLD DUCT LEAK L, C, R) takes air
-- from its section: half a pack (estimate: the sources give no leak flow).
-- Nothing isolates it but the crew (notes/ATA-36.md §4.7)
M.LEAK_FLOW = 0.5

-- sections: 1 left (engines 1, 2, pack 1), 2 centre (APU, ground air,
-- pack 2), 3 right (engines 3, 4, pack 3) (FCOM p.611-615)
M.ENGINE_SECTION = {1, 1, 3, 3}

-- (2026-11-11) the APU's air for the outside air (APU_START_CAP's note):
-- delta / sqrt(theta), the flow at a constant corrected speed (estimate: at
-- a governed speed a hot day's flow falls faster), at most ISA's at that
-- pressure (delta ^ 0.9049: a cold day gives no more, as a flat rating;
-- estimate. The review: capped at 1, three packs and a start opened on
-- cold days at the elevated airports); without the air given, 1
function M.apu_air_ratio(delta, theta)
    if not delta or not theta or theta <= 0 then return 1 end
    return math.max(0, math.min(delta / math.sqrt(theta), delta ^ 0.9049))
end

function M.inputs()
    return {
        amb_delta = nil,                           -- (2026-11-11) the outside air's pressure and
        amb_theta = nil,                           -- temperature ratios to ISA sea level (APU_CAP)
        bleed_on = {true, true, true, true},       -- ENGINE BLEED switches
        fire_out = {false, false, false, false},   -- engine fire switches
        n2 = {0, 0, 0, 0},                         -- %
        nai_on = {false, false, false, false},     -- NAI switches
        -- (2026-12-19, PNEU-12) the GE airplane's thrust reverser out of its
        -- stowed position (the glue gives none on the P&W and RR airplanes)
        rev_out = {false, false, false, false},
        start_pulled = {false, false, false, false},
        autostart = true,                          -- AUTOSTART switch
        fuel_run = {false, false, false, false},   -- FUEL CONTROL RUN
        start_cmd = nil,                           -- the start valve commands from the engine start model (2-3), if given
        overheat = {false, false, false, false},   -- failure: bleed overheat
        isln_on = {true, true},                    -- L, R isolation switches
        apu_bleed_on = true,
        apu_selector = 0,                          -- 0 OFF, 1 ON, 2 START
        apu_n1 = 0,                                -- %
        apu_fire_out = false,
        apu_air_failed = false,                    -- failure: the APU gives no air
        ground_air_psi = 0,                        -- a connected air cart
        dc = {true, true, true, true},             -- DC bus 1-4 (ASCTU, APU valve control)
        ac = {true, true, true, true},             -- AC bus 1-4 (ISLN, APU valve motors)
        pack_flow = {0, 0, 0},                     -- the air packs 1-3 take (the pack model)
        wai = {false, false},                      -- wing anti-ice valves L, R
        adp = {false, false},                      -- demand pumps 1 (left) and 4 (right)
        adp_load = {1, 1},                         -- (2026-11-11) their hydraulic load, 0 to 1
        altitude = 0,                              -- ft
        air = false,                               -- (2026-11-04) in flight (the PSEU)
        -- (2026-11-04) failures, true failed (laminar/B747/air/fail/*;
        -- notes/ATA-36.md §10): each engine's overpressure (the PRV's
        -- regulation), HPSOV failed closed or open, PRV failed closed or
        -- open. The overheat (above) and the APU's air too
        fail = {ovpress = {false, false, false, false}, hpsov_closed = {false, false, false, false},
            hpsov_open = {false, false, false, false}, prv_closed = {false, false, false, false},
            prv_open = {false, false, false, false},
            -- (2026-11-04) a start valve failed open or closed (STARTER
            -- CUTOUT, ENG n START VLV: notes/ATA-36.md §12)
            start_open = {false, false, false, false}, start_closed = {false, false, false, false},
            -- (2026-12-04, N19-FAIL-01) the L and R isolation valves and
            -- the APU bleed isolation valve stuck where they are
            -- (notes/ATA-36.md §14)
            isln = {false, false}, apu_isln = false},
        leak = {false, false, false},              -- (2026-11-04) a duct leak in section L, C, R
    }
end

function M.new()
    local s = {t = 0, first = true, eng = {}, isln = {1, 1}, apu_pos = 0, apu_ready_t = 0, ext_t = 0,
        duct = {0, 0, 0}, isln_disagree_t = {0, 0}, apu_disagree_t = 0, demand = {0, 0, 0},
        target = {0, 0, 0},
        -- per section, its group (index) and the group's pressure, flow and use
        grp = {1, 1, 1}, grp_psi = {0, 0, 0}, grp_cap = {0, 0, 0}, grp_use = {0, 0, 0},
        eng_cap = {0, 0, 0, 0}, asctu_t = {0, 0}}
    local out = {eng = {}, isln_pos = {1, 1}, apu_pos = 0, duct = {0, 0, 0},
        isln_alert = {false, false}, apu_alert = false, apu_valve_cmd = false,
        isln_light = {false, false}, apu_light = false, asctu_alert = {false, false}, apu_flow = 0,
        ext_air = false}
    for n = 1, 4 do
        s.eng[n] = {ovht_t = 0, ovht_latch = false, last_on = true, start_closed_t = M.PRV_START_DELAY_S,
            start_open = false, hpsov_cmd = true, prv_cmd = true, prsov_cmd = true,
            -- (2026-11-04) the failures' timers
            ovp_t = 0, hpc_t = 0, hpo_t = 0, prvc_t = 0, prvo_t = 0, st_hp_t = 0, st_prv_t = 0, st_ovht_t = 0}
        out.eng[n] = {psi = 0, prsov_open = false, prv_open = false, hpsov_open = false,
            start_valve_open = false, start_cmd = false, off_alert = false, sys_fault = false,
            ovht_alert = false, forward = false, flow = 0,
            -- (2026-12-19, PNEU-12) bleed air for the GE airplane's thrust reverser
            rev_air = true,
            -- (2026-11-04) BLEED n, BLEED HP ENG n; the STATUS messages
            bleed_alert = false, hp_alert = false,
            st_hp = false, st_ovpress = false, st_prv = false, st_ovht = false}
    end
    s.out = out
    return s
end

local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

local function ramp(x, from, to) return clamp((x - from) / (to - from), 0, 1) end

-- a condition's time in t[key], 0 when it is false; returns the time
local function tick(t, key, cond, dt)
    if cond then t[key] = t[key] + dt else t[key] = 0 end
    return t[key]
end

local function travel(pos, target, seconds, dt, powered)
    if not powered then return pos end
    local step = dt / seconds
    if pos < target then return math.min(target, pos + step) end
    return math.max(target, pos - step)
end

-- the pressure a group of sections holds: its highest source pressure,
-- falling by M.DROOP as the use reaches what the sources give, and fast
-- beyond (estimate, notes/ATA-36.md §6)
local function duct_psi(psi, cap, use)
    if cap <= 0 then return 0 end
    if use <= cap then return psi * (1 - M.DROOP * use / cap) end
    return psi * (1 - M.DROOP) * (cap / use) ^ 2
end

-- the groups of sections the isolation valves join: GROUPS[L open][R open]
local GROUPS = {
    [true] = {[true] = {{1, 2, 3}}, [false] = {{1, 2}, {3}}},
    [false] = {[true] = {{1}, {2, 3}}, [false] = {{1}, {2}, {3}}},
}

function M.update(s, inp, dt)
    s.t = s.t + dt
    local out = s.out

    -- isolation valves: the switch drives the motor (L on AC bus 1, R on AC
    -- bus 3); without power the valve stays where it is (LH36 p.86-87).
    -- (2026-12-04, N19-FAIL-01) the failure window's stuck valve (its
    -- actuator: MMEL p.229, 36-11-4) stays where it is too; the VALVE light
    -- and after 10 s BLEED ISLN L/R and their STATUS show the disagreement
    -- (below; LH36 p.86 (page 84); ATA30_32_35_36 p.24)
    local f = inp.fail
    s.isln[1] = travel(s.isln[1], inp.isln_on[1] and 1 or 0, M.ISLN_TRAVEL_S, dt, inp.ac[1] and not f.isln[1])
    s.isln[2] = travel(s.isln[2], inp.isln_on[2] and 1 or 0, M.ISLN_TRAVEL_S, dt, inp.ac[3] and not f.isln[2])

    -- APU bleed valve: switch ON with APU RUNNING (selector ON or START, N1
    -- 95 % for 2 s), no APU fire; motor on AC bus 2, control on DC bus 2
    -- (FCOM p.575, p.897; LH36 p.88-89)
    if inp.apu_n1 >= M.APU_N1 and inp.apu_selector > 0 then
        s.apu_ready_t = s.apu_ready_t + dt
    else
        s.apu_ready_t = 0
    end
    local apu_cmd = inp.apu_bleed_on and s.apu_ready_t >= M.APU_DELAY_S and not inp.apu_fire_out and inp.dc[2]
    out.apu_valve_cmd = apu_cmd
    -- (2026-12-04, N19-FAIL-01) the failure window's stuck APU bleed
    -- isolation valve (MMEL p.230, 36-11-7) stays where it is: the APU
    -- VALVE light and after 10 s >BLEED ISLN APU and its STATUS (below;
    -- FCOM p.576, p.619; ATA30_32_35_36 p.24)
    s.apu_pos = travel(s.apu_pos, apu_cmd and 1 or 0, M.APU_TRAVEL_S, dt, inp.ac[2] and not f.apu_isln)

    -- the start commands: START pulled (with AUTOSTART, once the FUEL CONTROL
    -- is RUN); the PRSOV opens backwards to let duct air to the start valve
    -- with the bleed switch ON and the fire switch in (FCOM p.612, p.862,
    -- p.879; LH36 p.64, p.74)
    local prev = s.duct
    local starting = false      -- (2026-11-11) a start signalled to the APU controller
    for n = 1, 4 do
        local se, oe = s.eng[n], out.eng[n]
        local sect = M.ENGINE_SECTION[n]
        if inp.start_cmd then oe.start_cmd = inp.start_cmd[n]
        else oe.start_cmd = inp.start_pulled[n] and (not inp.autostart or inp.fuel_run[n]) end
        if oe.start_cmd then starting = true end
        se.reverse = inp.bleed_on[n] and not inp.fire_out[n] and inp.start_pulled[n] and inp.dc[n]
            and prev[sect] >= M.PRSOV_MIN_PSI
    end

    -- duct pressure of each group of sections: the highest source pressure,
    -- falling as the users take what the sources give; an open start valve
    -- takes the starter's flow (estimate, notes/ATA-36.md §6)
    local demand = s.demand
    for p = 1, 3 do demand[p] = inp.pack_flow[p] end
    if inp.wai[1] then demand[1] = demand[1] + M.WAI_FLOW end
    if inp.wai[2] then demand[3] = demand[3] + M.WAI_FLOW end
    local load = inp.adp_load
    if inp.adp[1] then demand[1] = demand[1] + M.ADP_IDLE_FLOW + (M.ADP_FLOW - M.ADP_IDLE_FLOW) * clamp(load[1], 0, 1) end
    if inp.adp[2] then demand[3] = demand[3] + M.ADP_IDLE_FLOW + (M.ADP_FLOW - M.ADP_IDLE_FLOW) * clamp(load[2], 0, 1) end
    for p = 1, 3 do if inp.leak[p] then demand[p] = demand[p] + M.LEAK_FLOW end end
    for n = 1, 4 do
        if s.eng[n].start_open then
            demand[M.ENGINE_SECTION[n]] = demand[M.ENGINE_SECTION[n]] + M.STARTER_FLOW
        end
    end
    local target = s.target
    local eng_cap = s.eng_cap
    local apu_cap = 0
    for gi, g in ipairs(GROUPS[s.isln[1] > 0.5][s.isln[2] > 0.5]) do
        local cap, psi, use = 0, 0, 0
        for _, sect in ipairs(g) do
            use = use + demand[sect]
            for n = 1, 4 do
                local oe = out.eng[n]
                if M.ENGINE_SECTION[n] == sect then
                    eng_cap[n] = 0
                    if oe.forward then   -- last frame's valve
                        eng_cap[n] = M.ENG_CAP_MAX * ramp(inp.n2[n], M.ENG_CAP_N2[1], M.ENG_CAP_N2[2])
                        cap = cap + eng_cap[n]
                        psi = math.max(psi, math.min(M.PRSOV_REG_PSI, oe.psi))
                    end
                end
            end
            if sect == 2 then
                -- the APU's air: all the packs on the ground, more while a
                -- start is signalled (ATA70_80 p.556), one pack in flight up
                -- to 15,000 ft, none above (FCOM p.895)
                local apu_max = M.APU_CAP
                if starting then
                    apu_max = math.max(M.APU_CAP, M.APU_START_CAP * M.apu_air_ratio(inp.amb_delta, inp.amb_theta))
                end
                if inp.air then apu_max = (inp.altitude <= M.APU_AIR_ALT) and M.APU_AIR_CAP or 0 end
                if s.apu_pos > 0.5 and inp.apu_n1 > 0 and not inp.apu_air_failed and apu_max > 0 then
                    apu_cap = apu_max * s.apu_pos
                    cap = cap + apu_cap
                    psi = math.max(psi, M.APU_PSI)
                end
                if inp.ground_air_psi > 0 then
                    cap = cap + M.GND_CAP
                    psi = math.max(psi, inp.ground_air_psi)
                end
            end
        end
        -- each source gives its share of what the group takes (X-Plane's
        -- bleed loss on the engines and the APU)
        local share = 0
        if cap > 0 then share = math.min(use, cap) / cap end
        for _, sect in ipairs(g) do
            target[sect] = duct_psi(psi, cap, use)
            s.grp[sect], s.grp_psi[sect], s.grp_cap[sect], s.grp_use[sect] = gi, psi, cap, use
            for n = 1, 4 do
                if M.ENGINE_SECTION[n] == sect then out.eng[n].flow = eng_cap[n] * share end
            end
            if sect == 2 then out.apu_flow = apu_cap * share end
        end
    end
    for i = 1, 3 do
        if s.first then s.duct[i] = target[i]
        else s.duct[i] = s.duct[i] + (target[i] - s.duct[i]) * math.min(1, dt / M.DUCT_LAG_S) end
        out.duct[i] = s.duct[i]
    end

    -- EXT AIR on the ECS synoptic: a pack operating or the ducts
    -- pressurized with the APU and the engines off, and for a moment after
    -- (FCOM p.578). Off: the APU not turning, each engine below 50 % N2
    -- (estimate). (2026-11-04) With the ground air cart connected
    -- (inp.ground_air_psi) the ducts hold its pressure, so it shows with the
    -- APU and the engines off
    local air = out.duct[1] >= M.EXT_AIR_PSI or out.duct[2] >= M.EXT_AIR_PSI or out.duct[3] >= M.EXT_AIR_PSI
    for p = 1, 3 do if inp.pack_flow[p] > 0 then air = true end end
    local off = inp.apu_n1 <= 0
    for n = 1, 4 do if inp.n2[n] >= M.N2_RUNNING then off = false end end
    if air and off then s.ext_t = M.EXT_AIR_HOLD_S else s.ext_t = math.max(0, s.ext_t - dt) end
    out.ext_air = s.ext_t > 0

    -- the engine valves (notes/ATA-36.md §4.1)
    for n = 1, 4 do
        local se, oe = s.eng[n], out.eng[n]
        local sect = M.ENGINE_SECTION[n]
        local on, fire = inp.bleed_on[n], inp.fire_out[n]
        local asctu = inp.dc[n]
        -- overheat latch in the ASCTU, reset by the switch going off and ON
        -- (LH36 p.100, FCOM p.612)
        if asctu then
            if inp.overheat[n] then se.ovht_t = se.ovht_t + dt else se.ovht_t = 0 end
            if se.ovht_t >= M.OVHT_DELAY_S then se.ovht_latch = true end
            if on and not se.last_on then se.ovht_latch = false end
            se.last_on = on
        end

        -- (2026-12-18) the start valve: a butterfly valve the upstream air
        -- opens against its spring under its solenoid (ATA70_80 p.543-544,
        -- the CF6's; the P&W's and RR's taken as the same: estimate),
        -- commanded by the EEC's autostart or the START switch (FCOM p.879).
        -- It opens on the command once the PRSOV lets the duct's air back to
        -- it (the PRSOV's 10 psi: LH36 p.74), without waiting for the start's
        -- air: on a weak duct the starter turns slowly (X-Plane's air
        -- starters take the ducts' air: B747.55.xt.bleed.lua). ENG START VLV
        -- is the valve disagreeing with its command (FCOM p.902). It opens
        -- only when the duct would still hold the PRSOV's 10 psi with this
        -- starter's flow added, so that its opening does not close it again
        -- (estimate), nor take a duct whose packs take air under their
        -- valves' 12 psi (PACK_MIN_PSI: they would close and open again;
        -- estimate), and stays open until the command ends or the duct is
        -- lost. Before, it waited for the duct to hold 25 psi with the
        -- starter's flow at sea level, 1 psi less a 1,000 ft (FCOM p.183's
        -- crew check before a ground air start, 30 psi less 1 psi a 1,000 ft,
        -- taken as the valve's), and ENG START VLV came on a start waiting
        -- for air (the 2026-11-11 review: the valves open and turn slowly)
        if oe.start_cmd and se.reverse then
            local need = M.PRSOV_MIN_PSI
            for k = 1, 3 do     -- pack k on section k
                if s.grp[k] == s.grp[sect] and inp.pack_flow[k] > 0 then need = M.PACK_MIN_PSI end
            end
            if not se.start_open
                and duct_psi(s.grp_psi[sect], s.grp_cap[sect], s.grp_use[sect] + M.STARTER_FLOW) >= need then
                se.start_open = true
                for k = 1, 3 do     -- another start in this frame sees this one
                    if s.grp[k] == s.grp[sect] then s.grp_use[k] = s.grp_use[k] + M.STARTER_FLOW end
                end
            end
            if s.duct[sect] < M.PRSOV_MIN_PSI then se.start_open = false end
        else
            se.start_open = false
        end
        if inp.fail.start_closed[n] then se.start_open = false
        elseif inp.fail.start_open[n] then se.start_open = true end
        oe.start_valve_open = se.start_open
        if se.start_open then se.start_closed_t = 0 else se.start_closed_t = se.start_closed_t + dt end

        -- the ASCTU pulses the latching open and close solenoids of the HPSOV,
        -- PRV and PRSOV; without its DC bus each keeps its last position
        -- (ATA30_32_35_36 p.20, p.54, p.66; LH36 p.74). It closes them with
        -- the fire switch and the HPSOV and PRV with the overheat latch, keeps
        -- the PRV closed while the start valve is open and 15 s after, and
        -- opens the PRV for the NAI switch with the bleed switch off (FCOM
        -- p.576, p.612; LH36 p.26, p.48, p.53). Power back: they follow the
        -- switches again (simplified: the ASCTU pulses on switch changes).
        -- (2026-12-19, PNEU-12) the GE airplane (570): the thrust reverser's
        -- operation opens the HPSOV and the PRV with the bleed switch off too
        -- (FCOM p.576; ATA30_32_35_36 p.54, p.68: the reverser's deployment
        -- pulses their open solenoids, but not with the overheat latch), so
        -- that the reverser has its engine's air whatever the switch (FCOM
        -- p.613). Taken here while the reverser is out of its stowed position
        -- (estimate: the reverse command pulses them; the latching valves
        -- would then stay open with the switch off, simplified as above)
        local rev = inp.rev_out[n]
        if asctu then
            local ok = not fire and not se.ovht_latch
            se.hpsov_cmd = ok and (on or rev)
            se.prv_cmd = ok and (on or inp.nai_on[n] or rev) and se.start_closed_t >= M.PRV_START_DELAY_S
            se.prsov_cmd = on and not fire
        end
        local f = inp.fail
        local hp_cmd = se.hpsov_cmd and inp.n2[n] < M.HP_N2  -- HP port at low power (estimate)
        -- (2026-11-04) the HPSOV and PRV failed closed or open
        oe.hpsov_open = hp_cmd
        if f.hpsov_closed[n] then oe.hpsov_open = false elseif f.hpsov_open[n] then oe.hpsov_open = true end
        oe.prv_open = se.prv_cmd
        if f.prv_closed[n] then oe.prv_open = false elseif f.prv_open[n] then oe.prv_open = true end
        -- (2026-12-19, PNEU-12) bleed air for the GE airplane's thrust
        -- reverser, whose supply duct leaves the engine's manifold downstream
        -- of the precooler (ATA70_80 p.440): with the ENGINE BLEED switch ON
        -- or off, but not with the PRV failed closed, closed by a bleed air
        -- overheat, or while the start valve is not closed (FCOM p.613; the
        -- PRV's 15 s after it: p.612, ATA30_32_35_36 p.68), nor with the fire
        -- switch out (it closes the PRV: LH36 p.26). The PRV open, or opening
        -- on the reverse command; without the ASCTU's DC it keeps its position
        local prv_can = asctu and not fire and not se.ovht_latch and se.start_closed_t >= M.PRV_START_DELAY_S
        if f.prv_closed[n] then prv_can = false elseif f.prv_open[n] then prv_can = true end
        oe.rev_air = oe.prv_open or prv_can
        if oe.prv_open then
            -- the HP stage's air missing at low power: the IP stage alone (estimate)
            local band = (hp_cmd and not oe.hpsov_open) and M.IP_PSI_N2 or M.ENG_PSI_N2
            oe.psi = M.ENG_FULL_PSI * ramp(inp.n2[n], band[1], band[2])
        else
            oe.psi = 0
        end
        -- PRSOV: forward when commanded open while the engine side is above
        -- the duct (no flow back, 0.13 psi), or back to the starter
        -- (LH36 p.64-76)
        oe.forward = se.prsov_cmd and oe.psi >= M.PRSOV_MIN_PSI
            and math.min(M.PRSOV_REG_PSI, oe.psi) + 0.13 >= s.duct[sect]
        oe.prsov_open = oe.forward or se.reverse
        oe.off_alert = not on and inp.n2[n] > M.N2_RUNNING and not oe.prsov_open
        -- (2026-11-04) the ASCTU's monitoring of the valves and the
        -- pressure, with the engine running (air to work the valves): the
        -- HPSOV or PRV not where commanded, the overpressure (the PRV's
        -- regulation failed: valves unchanged, LH36 p.96, p.102). Without
        -- its DC bus the ASCTU does not monitor
        local running = asctu and inp.n2[n] > M.N2_RUNNING
        local hp_closed = tick(se, "hpc_t", running and hp_cmd and not oe.hpsov_open, dt) >= M.FAULT_DELAY_S
        local hp_open = tick(se, "hpo_t", running and not hp_cmd and oe.hpsov_open, dt) >= M.FAULT_DELAY_S
        local prv_closed = tick(se, "prvc_t", running and se.prv_cmd and not oe.prv_open, dt) >= M.FAULT_DELAY_S
        local prv_open = tick(se, "prvo_t", running and not se.prv_cmd and oe.prv_open, dt) >= M.FAULT_DELAY_S
        local ovp = tick(se, "ovp_t", running and f.ovpress[n] and oe.prv_open, dt) >= M.OVPRESS_DELAY_S
        -- SYS FAULT: overheat, overpressure, the HPSOV or PRV open when
        -- commanded closed (FCOM p.575); BLD n OVHT/PRV: overheat or the
        -- PRV failed closed; BLEED n: overpressure or the HPSOV or PRV
        -- failed to close; BLEED HP ENG n: the HPSOV failed closed (FCOM
        -- p.619). The STATUS messages (ATA30_32_35_36 p.58, p.72, p.90):
        -- BLEED HP ENG n the HPSOV open when commanded closed (60 s; the
        -- same name as the advisory, another condition), BLEED OVPRESS n,
        -- BLEED PRV ENG n the PRV not where commanded (125 s), BLEED n
        -- OVHT the overheat (60 s)
        oe.sys_fault = se.ovht_latch or ovp or hp_open or prv_open
        oe.ovht_alert = se.ovht_latch or prv_closed
        oe.bleed_alert = ovp or hp_open or prv_open
        oe.hp_alert = hp_closed
        oe.st_hp = tick(se, "st_hp_t", running and not hp_cmd and oe.hpsov_open, dt) >= M.ST_HP_S
        oe.st_ovpress = ovp
        oe.st_prv = tick(se, "st_prv_t", running and se.prv_cmd ~= oe.prv_open, dt) >= M.ST_PRV_S
        oe.st_ovht = tick(se, "st_ovht_t", se.ovht_latch, dt) >= M.ST_OVHT_S
    end

    -- VALVE lights: moving or not where commanded (FCOM p.576; LH36 p.78);
    -- after 10 s, BLEED ISLN L/R and >BLEED ISLN APU (ATA30_32_35_36 p.22, p.28)
    for i = 1, 2 do
        local want = inp.isln_on[i] and 1 or 0
        out.isln_light[i] = s.isln[i] ~= want
        if out.isln_light[i] then s.isln_disagree_t[i] = s.isln_disagree_t[i] + dt
        else s.isln_disagree_t[i] = 0 end
        out.isln_alert[i] = s.isln_disagree_t[i] >= M.DISAGREE_S
        out.isln_pos[i] = s.isln[i]
    end
    out.apu_light = s.apu_pos ~= (apu_cmd and 1 or 0)
    if out.apu_light then s.apu_disagree_t = s.apu_disagree_t + dt
    else s.apu_disagree_t = 0 end
    out.apu_alert = s.apu_disagree_t >= M.DISAGREE_S
    out.apu_pos = s.apu_pos

    -- BLEED ASCTU A, B: a channel without its DC bus for 20 s
    for c = 1, 2 do
        if inp.dc[M.ASCTU_BUS[c]] then s.asctu_t[c] = 0 else s.asctu_t[c] = s.asctu_t[c] + dt end
        out.asctu_alert[c] = s.asctu_t[c] >= M.ASCTU_DELAY_S
    end

    s.first = false
    return out
end

return M
