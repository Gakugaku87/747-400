-- 747-400 standby attitude indicator without X-Plane (2026-12-15, the user's
-- 「3 つ目に進む」: GAP NAV-14): the vertical gyro of the 3D cockpit's
-- standby attitude indicator (109, 405: FCOM p.1053-1054 (10.10.91-92)),
-- an independent source of attitude (before, the 3D sphere showed X-Plane's
-- AHRS). Logic, sources and estimates: docs/overhaul/notes/ATA-34.md §27.
--
-- From ATA34_2 34-24 (p.244, p.248, p.250, p.252):
--   - power: 28 V DC from the main battery bus (a circuit breaker on the
--     overhead panel), to the gyro motor through an inverter; a current
--     sensing circuit shows the GYRO flag when the gyro's power is not right
--     (FCOM p.1054: "attitude information unreliable"). This model's failure
--     is that: the gyro's power lost.
--   - erection: from power-up, at ERECT_DEG_MIN in pitch and in roll; the
--     cage (pull and hold for a few seconds, after the gyro has spun
--     CAGE_AFTER_S) brings the sphere to 0 pitch and 0 roll in its case
--     (FCOM p.1054: "levels horizon with airplane symbol").
--   - the rotor needs RUNDOWN_S to run down after the power is lost.
-- Estimates (no source gives them): the rotor's spin-up time (SPINUP_S;
--   only how long it runs down after a short power-up depends on it); the
--   cage's speed (CAGE_DEG_S: "a few seconds"); the cage before CAGE_AFTER_S
--   does nothing; the erection toward the true vertical (no turn error, no
--   erection cut-out); a spinning rotor keeps the gyro's axis in space,
--   whatever its speed: the earth's rotation and the airplane's travel turn
--   the vertical under it (a free gyro's apparent drift, physics: up to
--   about 15 deg/h, the transport rate about 8 deg/h at 480 kt); a stopped
--   rotor holds nothing: the sphere stays where it is in its case (moves
--   with the airplane); at rest before the first power-up, the sphere
--   level in its case (0 pitch, 0 roll).
-- Not in this cockpit's 3D (no geometry): the GYRO flag, the cage knob (the
--   command laminar/B747/flt_inst/stby/att_cage stands in), the approach
--   selector with the ILS pointers and their G/P and LAT flags.
--
--   local S = B747_stby_model               -- in XTLua, after dofile
--   local S = dofile(".../B747.34.stby_model.lua")     -- in the tests
--   local s = S.new()
--   local inp = S.inputs()                  -- fill it every frame
--   S.start(s, inp, running)                -- the first frame of a flight
--   local out = S.update(s, inp, dt)        -- the same table every frame
--   out.pitch, out.roll   degrees the sphere shows (pitch up, roll right +)
--   out.flag              the GYRO flag in view
--   out.rotor             the rotor's speed, 0 to 1

local M = setmetatable({}, {})
B747_stby_model = M

M.ERECT_DEG_MIN = 3         -- the automatic erection (p.250, p.252)
M.CAGE_AFTER_S = 30         -- the cage works once the gyro has spun this long (p.250)
M.RUNDOWN_S = 540           -- about nine minutes to run down (p.252)
M.SPINUP_S = 60             -- estimate
M.CAGE_DEG_S = 20           -- estimate ("a few seconds", p.250, p.252)
M.EARTH_DEG_S = 360 / 86164.1           -- the earth's rotation (sidereal day)
M.EARTH_R_M = 6371000

local D2R = math.pi / 180
local R2D = 180 / math.pi

function M.inputs()
    return {
        power = false,      -- the main battery bus (28 V DC)
        fail = false,       -- the gyro's power lost (the failure window)
        cage = false,       -- the cage pulled (held)
        pitch = 0,          -- the airplane's attitude, degrees: pitch up +,
        roll = 0,           --   roll right +, true heading
        hdg = 0,
        lat = 0,            -- degrees
        vn = 0, ve = 0,     -- the ground speed north and east, m/s
    }
end

function M.new()
    return {
        rotor = 0,          -- 0 stopped, 1 at speed
        spun_s = 0,         -- seconds with the gyro's power, since it came
        tn = 0, te = 0,     -- the gyro's tilt from the true vertical, degrees,
                            --   about the north and the east axes
        out = {pitch = 0, roll = 0, flag = true, rotor = 0},
    }
end

local function toward(v, target, step)
    if v < target then return math.min(target, v + step) end
    return math.max(target, v - step)
end

local function wrap180(a)
    return (a + 180) % 360 - 180
end

-- the tilt (north, east) as errors in the case's pitch and roll at heading
-- hdg: a tilt about the right wing's axis is pitch, about the nose's roll
local function to_case(tn, te, hdg)
    local c, s = math.cos(hdg * D2R), math.sin(hdg * D2R)
    return -tn * s + te * c, tn * c + te * s
end

local function from_case(ep, er, hdg)
    local c, s = math.cos(hdg * D2R), math.sin(hdg * D2R)
    return -ep * s + er * c, ep * c + er * s
end

-- the first frame of a flight: started running (an engine running), the gyro
-- at speed and erected long since; else at rest, the sphere level in its
-- case (estimate)
function M.start(s, inp, running)
    if running then
        s.rotor, s.spun_s, s.tn, s.te = 1, M.CAGE_AFTER_S, 0, 0
        s.out.pitch, s.out.roll = inp.pitch, wrap180(inp.roll)
    else
        s.rotor, s.spun_s = 0, 0
        s.out.pitch, s.out.roll = 0, 0
        s.tn, s.te = from_case(-inp.pitch, -wrap180(inp.roll), inp.hdg)
    end
end

function M.update(s, inp, dt)
    local out = s.out
    local powered = inp.power and not inp.fail
    if powered then
        s.rotor = math.min(1, s.rotor + dt / M.SPINUP_S)
        s.spun_s = s.spun_s + dt
    else
        s.rotor = math.max(0, s.rotor - dt / M.RUNDOWN_S)
        s.spun_s = 0
    end
    if s.rotor <= 0 then
        -- no rigidity: the sphere stays in its case; the tilt follows, for
        -- the next spin to start from there
        s.tn, s.te = from_case(out.pitch - inp.pitch, wrap180(out.roll - inp.roll), inp.hdg)
    else
        -- the axis kept in space: the vertical turns under it (the earth's
        -- rate about the north axis and the transport rate)
        local lat = inp.lat * D2R
        s.tn = s.tn - (M.EARTH_DEG_S * math.cos(lat) + inp.ve / M.EARTH_R_M * R2D) * dt
        s.te = s.te + inp.vn / M.EARTH_R_M * R2D * dt
        if powered then
            local ep, er = to_case(s.tn, s.te, inp.hdg)
            if inp.cage and s.spun_s >= M.CAGE_AFTER_S then
                -- caged: the sphere to 0 pitch and 0 roll in its case
                local step = M.CAGE_DEG_S * dt
                ep = toward(ep, -inp.pitch, step)
                er = toward(er, -wrap180(inp.roll), step)
            else
                local step = M.ERECT_DEG_MIN / 60 * dt
                ep, er = toward(ep, 0, step), toward(er, 0, step)
            end
            s.tn, s.te = from_case(ep, er, inp.hdg)
        end
        local ep, er = to_case(s.tn, s.te, inp.hdg)
        out.pitch, out.roll = inp.pitch + ep, wrap180(inp.roll + er)
    end
    out.flag = not powered
    out.rotor = s.rotor
    return out
end

return M
