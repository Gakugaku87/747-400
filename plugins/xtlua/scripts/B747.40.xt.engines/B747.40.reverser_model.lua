-- 747-400 thrust reversers without X-Plane: whether each reverser may move
-- (its power and its air/ground relay), and the ENG n REVERSER message.
-- X-Plane moves the reverser (prop mode 3 deploys it, 1 stows it) as the
-- reverse levers and commands ask; this decides when it can. Logic and
-- sources: docs/overhaul/notes/ATA-70-80.md §4.8 (FCOM p.893-894, p.901;
-- ATA70_80 p.442-475 for the CF6; ATA29_32 p.299 for the relays).
-- B747.40.xt.reverser.lua feeds it after the reverse lever logic.
--
--   local R = B747_reverser_model
--   local s = R.new()
--   local inp = R.inputs()                 -- fill it every frame
--   local out = R.update(s, inp, dt)       -- the same table every frame

-- a table with a metatable: XTLua keeps it as it is when it goes in a global
-- (a bare table would be copied there before the functions are added)
local M = setmetatable({}, {})
B747_reverser_model = M

-- the power (FCOM p.893): GE (570) pneumatic, from its own engine's bleed
-- air, so not while that engine is stopped; P&W (109, 405) hydraulic, from
-- the related system (engine n, system n), so not without its pressure (the
-- hydraulic model's level at which a load has power, estimate). RR as P&W
-- (no source).
-- (2026-12-04, GAP_ANALYSIS.md N19-ENG-25) the GE's air comes through its
-- engine's HPSOV and PRV, which the reverse command opens when the BLEED
-- switch has closed them (ATA70_80 p.452), so a PRV failed closed leaves it
-- without air; the MMEL takes the GE's reverser as inoperative with either
-- the HPSOV or the PRV secured closed (MMEL p.180, p.229-232): the HPSOV
-- failed closed too (estimate: whether the low stage's air alone could move
-- it is in no source). Before, any running engine's reverser moved.
-- (2026-12-19, PNEU-12) and its air only with the PRV open or opening on
-- the reverse command, whatever the BLEED switch: not with the PRV closed
-- by a bleed air overheat or while the start valve is not closed (FCOM
-- p.613), from the bleed air model (laminar/B747/air/engine_rev_air; the
-- fire switch and the PRV failed closed there too)
M.HYD_PSI = 1000
-- only on the ground: TR 1 and 4 on the PSEU's primary ground relays, TR 2
-- and 3 on the alternate (ATA29_32 p.299)
M.PRIMARY = {true, false, false, true}
-- (2026-12-04, N19-ENG-20) the deploy command also needs the engine's fire
-- switch in its normal position (P&W: PW_PPM p.550, p.604, the T/R control
-- power through the fire switch's NORM contact, p.615). GE: the fire switch
-- closes the HPSOV and the PRV (LH36 p.26), its reverser's air (estimate:
-- the CF6's reverser pages do not name the fire switch). RR as P&W (no
-- source). A reverser already out is no longer commanded out: the P&W's
-- stows (its system keeps its pressure from the demand pump; the
-- auto-restow, p.612), the GE's stays (no air)
-- ENG n REVERSER (FCOM p.901: a fault in the reverser system): the reverser
-- has not left its end the way it is asked to go, or X-Plane fails it, for
-- FAULT_S. (2026-12-04, N19-ENG-19) P&W (109, 405): 15 s, then the STATUS
-- message, the main EICAS's advisory only on the ground below ADVISORY_KT
-- (PW_PPM p.614-615); before, 2 s and the advisory anywhere. GE: the CF6's
-- DPV pressure against the command for 2 s, the advisory and the STATUS
-- message (ATA70_80 p.473). RR as P&W (no source). The STATUS message's
-- standby power inhibit (p.615: all AC buses off) is not modelled
M.FAULT_S = {PW = 15, GE = 2}
M.ADVISORY_KT = 80
-- (2026-12-04, N19-FAIL-01) the reverse thrust lever's interlock (the
-- actuator in the throttle quadrant: it holds the reverse lever at reverse
-- idle until the reverser is nearly out, CF6 > 60 %; ATA70_80 p.444, p.454,
-- p.456; P&W: PW_PPM p.580) failed not released, the failure window's:
-- "the associated thrust reverser will operate at idle reverse only" (MMEL
-- p.274, 78-34-1). The reverser still deploys; its reverse lever stops at
-- reverse idle, as X-Plane's lever REV_IDLE (B747.40.xt.engines.lua's
-- REV_IDLE). No message: the CF6's STATUS REV n INTERLOCK is the actuator
-- not locking again (p.456, p.473), not this. All types (the MMEL's item is
-- for all; RR as P&W)
M.REV_IDLE = -0.01
M.REV_FULL = -1
-- an unpowered reverser stays where it is: deployed past this, else stowed
-- (estimate)
M.HELD_OUT = 0.5

local function four(v) return {v, v, v, v} end

function M.inputs()
    return {
        type = "PW",                        -- "PW", "GE" or "RR"
        want = four(false),                 -- the reverse lever logic puts the engine in reverse (X-Plane's prop mode 3)
        asked = four(false),                -- the levers or commands ask for reverse (also while it is kept in)
        position = four(0),                 -- X-Plane's reverser deploy ratio, 0 stowed to 1 deployed
        pri_gnd = true, alt_gnd = true,     -- PSEU ground relays
        hyd_psi = four(3000),               -- hydraulic systems 1-4
        running = four(true),               -- the engines run
        xp_fail = four(false),              -- X-Plane's reverser failure
        fire_out = four(false),             -- (N19-ENG-20) the engine's fire switch pulled
        prv_closed = four(false),           -- (N19-ENG-25) the engine's PRV failed closed (the bleed failures)
        hpsov_closed = four(false),         -- and its HPSOV
        rev_air = four(true),               -- (2026-12-19, PNEU-12) the bleed air model's: the GE's PRV open or opening for the reverse
        ias = 0,                            -- (N19-ENG-19) kt, the air data's
        interlock_fail = four(false),       -- (N19-FAIL-01) the reverse lever's interlock not released
    }
end

function M.new()
    local s = {t = four(0)}
    -- message: the main EICAS's ENG n REVERSER (advisory); status: its
    -- STATUS message (N19-ENG-19); lever_min: (N19-FAIL-01) the furthest
    -- the reverse lever goes, X-Plane's throttle_jet_rev_ratio
    s.out = {reverse = four(false), powered = four(true), can_deploy = four(true), message = four(false),
        status = four(false), lever_min = four(M.REV_FULL)}
    return s
end

function M.update(s, inp, dt)
    local out = s.out
    local ge = inp.type == "GE"
    local fault_s = ge and M.FAULT_S.GE or M.FAULT_S.PW
    for n = 1, 4 do
        local ground = inp.alt_gnd
        if M.PRIMARY[n] then ground = inp.pri_gnd end
        local fire_in = not inp.fire_out[n]
        local powered
        if ge then
            powered = inp.running[n] and fire_in and inp.rev_air[n] and not inp.prv_closed[n] and not inp.hpsov_closed[n]
        else powered = inp.hyd_psi[n] >= M.HYD_PSI end
        local commanded = ground and fire_in
        local want = inp.want[n] and commanded
        local reverse = want
        if not powered then reverse = inp.position[n] > M.HELD_OUT end
        out.reverse[n], out.powered[n], out.can_deploy[n] = reverse, powered, powered and commanded
        -- asked out and still locked in, or not in reverse and still fully out
        local asked = (inp.asked[n] or inp.want[n]) and commanded
        local stuck = (asked and inp.position[n] < 0.01) or (not want and inp.position[n] > 0.99)
        if stuck or inp.xp_fail[n] then s.t[n] = s.t[n] + dt else s.t[n] = 0 end
        local fault = s.t[n] >= fault_s
        out.status[n] = fault
        out.message[n] = fault and (ge or (ground and inp.ias < M.ADVISORY_KT))
        if inp.interlock_fail[n] then out.lever_min[n] = M.REV_IDLE else out.lever_min[n] = M.REV_FULL end
    end
    return out
end

return M
