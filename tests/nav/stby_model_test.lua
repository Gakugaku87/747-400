-- Run from the repository root with LuaJIT: luajit tests/nav/stby_model_test.lua
-- (2026-12-15, the user's 「3 つ目に進む」: GAP NAV-14) the standby attitude
-- indicator's vertical gyro (plugins/xtlua/scripts/B747.34.xt.nav/
-- B747.34.stby_model.lua; notes/ATA-34.md §27): its power and GYRO flag,
-- the erection at 3 degrees a minute, the cage after 30 s of spin, the
-- rotor's nine minutes to run down (ATA34_2 p.244, p.250, p.252; FCOM
-- p.1054), the free gyro's apparent drift, the sphere at rest.
local T = dofile("tests/lib/check.lua")("stby_model")
local S = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.stby_model.lua")

local function inputs(o)
    local inp = S.inputs()
    inp.power = true
    for k, v in pairs(o or {}) do inp[k] = v end
    return inp
end
-- `seconds` of frames of 1/30 s
local function run(s, inp, seconds)
    local out
    for _ = 1, math.floor(seconds * 30 + 0.5) do out = S.update(s, inp, 1 / 30) end
    return out
end

-- the constants (sources: the model's head)
T.equal(S.ERECT_DEG_MIN, 3, "erection 3 deg/min (ATA34_2 p.250, p.252)")
T.equal(S.CAGE_AFTER_S, 30, "the cage after 30 s of spin (p.250)")
T.equal(S.RUNDOWN_S, 540, "nine minutes to run down (p.252)")

-- a flight started running: the sphere shows the attitude, no flag
local s, inp = S.new(), inputs({pitch = 2.5, roll = -4, hdg = 120, lat = 35})
S.start(s, inp, true)
local out = run(s, inp, 1)
T.near(out.pitch, 2.5, 0.001, "started running: the pitch")
T.near(out.roll, -4, 0.001, "started running: the roll")
T.check(not out.flag, "started running, the main battery bus: no GYRO flag")
T.equal(out.rotor, 1, "started running: the rotor at speed")
-- it follows the airplane: a 30 degree bank, 10 degrees nose up, heading 200,
-- 250 m/s east: the drift stays erected away
inp.pitch, inp.roll, inp.hdg, inp.ve = 10, 30, 200, 250
out = run(s, inp, 60)
T.near(out.pitch, 10, 0.01, "a minute later: 10 degrees nose up")
T.near(out.roll, 30, 0.01, "a minute later: 30 degrees right")

-- the GYRO flag: the gyro's power (the main battery bus, the failure)
inp.power = false
out = run(s, inp, 0.1)
T.check(out.flag, "the main battery bus lost: GYRO flag")
inp.power, inp.fail = true, true
out = run(s, inp, 0.1)
T.check(out.flag, "the gyro failed: GYRO flag")
inp.fail = false
out = run(s, inp, 0.1)
T.check(not out.flag, "power back: no flag")

-- cold and dark: the sphere at rest, level in its case; power on: it erects
-- at 3 degrees a minute in pitch and in roll
s, inp = S.new(), inputs({power = false, pitch = 1, roll = -0.5, hdg = 340, lat = 90})
S.start(s, inp, false)
out = run(s, inp, 5)
T.check(out.flag and out.rotor == 0, "cold and dark: GYRO flag, the rotor stopped")
T.near(out.pitch, 0, 1e-9, "cold and dark: the sphere level in its case (pitch)")
T.near(out.roll, 0, 1e-9, "cold and dark: the sphere level in its case (roll)")
inp.power = true
out = run(s, inp, 10)
T.near(out.pitch, 0.5, 0.01, "10 s after power-up: half a degree erected in pitch")
T.near(out.roll, -0.5, 0.01, "10 s after power-up: the roll's half degree erected")
T.near(out.rotor, 10 / S.SPINUP_S, 0.01, "10 s after power-up: the rotor spinning up")
out = run(s, inp, 10)
T.near(out.pitch, 1, 0.01, "20 s after power-up: erected")

-- the cage: nothing before 30 s of spin; after, the sphere to 0 and 0 in its
-- case while held, then the erection from there
s, inp = S.new(), inputs({power = false, pitch = 2, roll = 10, hdg = 0, lat = 90})
S.start(s, inp, false)
inp.power = true
out = run(s, inp, 1)
T.near(out.roll, 1 / 20, 0.01, "1 s after power-up: erecting (roll 0.05)")
inp.cage = true
out = run(s, inp, 3)
T.near(out.roll, 0.2, 0.01, "caged at 1 s of spin: nothing, the erection goes on")
inp.cage = false
out = run(s, inp, 30)
inp.cage = true
out = run(s, inp, 3)
T.near(out.pitch, 0, 0.001, "caged after 30 s of spin: pitch 0 in the case")
T.near(out.roll, 0, 0.001, "caged after 30 s of spin: roll 0 in the case")
inp.cage = false
out = run(s, inp, 20)
T.near(out.pitch, 1, 0.01, "20 s after the cage: 1 degree erected in pitch")
T.near(out.roll, 1, 0.01, "20 s after the cage: 1 degree erected in roll")

-- the power lost in flight: the rotor runs down in nine minutes; meanwhile
-- the gyro keeps its axis (it follows the airplane) and drifts with the
-- earth's rotation and the travel: at 35 N, 250 m/s north, heading north
s, inp = S.new(), inputs({pitch = 2, roll = 0, hdg = 0, lat = 35, vn = 250})
S.start(s, inp, true)
inp.fail = true
out = run(s, inp, 270)
T.near(out.rotor, 0.5, 0.002, "270 s without power: the rotor at half speed")
local tn = -(S.EARTH_DEG_S * math.cos(35 * math.pi / 180)) * 270
local te = 250 / S.EARTH_R_M * 180 / math.pi * 270
inp.pitch, inp.roll = 5, 20
out = run(s, inp, 1 / 30)
T.near(out.pitch, 5 + te + te / 270 / 30, 0.003, "270 s: it follows the pitch, drifted (travel north) "
    .. string.format("%.3f", te))
T.near(out.roll, 20 + tn, 0.003, "270 s: it follows the roll, drifted (the earth's rate) "
    .. string.format("%.3f", tn))
out = run(s, inp, 270)
T.equal(out.rotor, 0, "540 s: the rotor stopped")
local p, r = out.pitch, out.roll
inp.pitch, inp.roll, inp.hdg = -3, -15, 90
out = run(s, inp, 5)
T.near(out.pitch, p, 1e-9, "the rotor stopped: the sphere stays in its case (pitch)")
T.near(out.roll, r, 1e-9, "the rotor stopped: the sphere stays in its case (roll)")
-- power back: it erects from there, 3 degrees a minute
inp.fail, inp.vn, inp.lat = false, 0, 90
local e0 = r - inp.roll
out = run(s, inp, 20)
T.near(out.roll - inp.roll, e0 - 1, 0.01, "power back: the roll error 1 degree less after 20 s")

-- a tilt kept in space: turning 90 degrees right makes the roll error a
-- pitch error (at the pole, standing: no drift)
s, inp = S.new(), inputs({pitch = 0, roll = 0, hdg = 0, lat = 90})
S.start(s, inp, true)
inp.power = false
s.tn = 2                -- 2 degrees about the north axis: right roll heading north
out = run(s, inp, 1 / 30)
T.near(out.roll, 2, 0.001, "heading north: the tilt is a 2 degree roll error")
inp.hdg = 90
out = run(s, inp, 1 / 30)
T.near(out.pitch, -2, 0.001, "heading east: the same tilt, 2 degrees pitch down")
T.near(out.roll, 0, 0.001, "heading east: no roll error")

-- a full roll: the sphere's roll within -180 to 180
s, inp = S.new(), inputs({pitch = 0, roll = 179, hdg = 0, lat = 90})
S.start(s, inp, true)
inp.roll = -179
out = run(s, inp, 1)
T.near(out.roll, -179, 0.001, "rolled through 180: -179")

T.done()
