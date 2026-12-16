-- Run from the repository root with LuaJIT: luajit tests/fms/fmcpos_model_test.lua
-- The FMC's position (plugins/xtlua_keysystems/scripts/B747.68.xt.fms/
-- B747.68.fmcpos_model.lua; the comparison's candidate 13, notes/
-- ATA-34-61-FMC.md §206; FCOM p.1240-1241, p.1435; FMSPG p.28, p.75,
-- p.108; ATA34_2 p.601-602): the IRUs' mix, their rejection, the bias held
-- without updating, the updating (GPS, radio, LOC alone), PURGE, the TO/GA
-- switch's update, VERIFY POSITION.
local T = dofile("tests/lib/check.lua")("fmcpos_model")
local M = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.fmcpos_model.lua")

local s, inp, out
local function fresh()
    s = M.new()
    inp = M.inputs()
    for i = 1, 3 do inp.iru[i].nav = true end
    inp.ground = false
    inp.src = "IRS"
end
local function err(i, n, e) inp.iru[i].en, inp.iru[i].ee = n, e end
local function vel(i, n, e) inp.iru[i].vn, inp.iru[i].ve = n, e end
local function run(seconds, dt)
    dt = dt or 1
    for _ = 1, math.floor(seconds / dt + 0.5) do
        inp.dt = dt
        out = M.update(s, inp)
        inp.purge, inp.toga = false, nil
    end
end

-- the IRS position: the three's mix
fresh()
err(1, 1.2, 0)
err(2, 0, 0.9)
err(3, -0.3, 0.3)
run(1)
T.check(out.valid, "an FMC position with the IRS")
T.equal(out.irs, "3", "the three's mix")
T.near(out.mix_n, 0.3, 1e-9, "the mix: the average north")
T.near(out.mix_e, 0.4, 1e-9, "and east")
T.near(out.off_n, 0.3, 1e-9, "a new FMC position: the IRS position's")
-- IRS only: the FMC position drifts with the IRS position (FMSPG p.28)
err(1, 2.2, 0)
err(2, 1.0, 0.9)
err(3, 0.7, 0.3)
run(1)
T.near(out.off_n, 1.3, 1e-9, "IRS only: 1 NM more north with the IRUs")
T.check(not out.updating, "not updating")

-- GPS: to the airplane's position (time constant M.TAU_S: estimate)
inp.src = "GPS"
run(M.TAU_S)
T.near(out.off_n, 1.3 * math.exp(-1), 0.01, "GPS: the error down to 1/e in the time constant")
T.check(out.updating, "updating")
run(10 * M.TAU_S)
T.near(out.off_n, 0, 1e-3, "then gone")
T.near(out.off_e, 0, 1e-3, "east too")
-- IRS only again: the bias held, the FMC position drifts from there
inp.src = "IRS"
err(1, 3.2, 0)
err(2, 2.0, 0.9)
err(3, 1.7, 0.3)
run(1)
T.near(out.off_n, 1.0, 1e-3, "the IRUs 1 NM more north: the FMC position 1 NM off")
T.near(out.off_e, 0, 1e-3, "none east")
-- PURGE's CONFIRM: the mixed IRS position (FCOM p.1240)
inp.purge = true
run(1)
T.near(out.off_n, 2.3, 1e-9, "PURGE: the mixed IRS position (2.3 NM north)")
T.near(out.off_e, 0.4, 1e-9, "and its error east")

-- radio updating: DME-DME in the air, not on the ground (FCOM p.1240)
inp.src = "DD"
inp.ground = true
run(60)
T.near(out.off_n, 2.3, 1e-9, "on the ground DME-DME does not update")
inp.src = "GPS"
run(1)
T.check(out.off_n < 2.3, "GPS does")
inp.ground = false
inp.src = "DD"
run(10 * M.TAU_S)
T.near(out.off_n, 0, 1e-3, "in the air DME-DME does")

-- LOC alone: across the localizer's course only (east course 090)
inp.src = "IRS"
inp.purge = true
run(1)
T.near(out.off_n, 2.3, 1e-9, "PURGE again: 2.3 NM north, 0.4 east")
inp.src, inp.loc_crs = "LOC", 90
run(10 * M.TAU_S)
T.near(out.off_n, 0, 1e-3, "LOC 090: the error across it (north) gone")
T.near(out.off_e, 0.4, 1e-9, "along it (east) kept")
inp.loc_crs = 0
inp.purge = true
run(1)
run(10 * M.TAU_S)
T.near(out.off_e, 0, 1e-3, "LOC 360: the error east gone")
T.near(out.off_n, 2.3, 1e-9, "north kept")

-- the TO/GA switch's update: the place it gives
inp.src = "IRS"
inp.toga = {0.5, -0.1}
run(1)
T.near(out.off_n, 0.5, 1e-9, "TO/GA: the threshold's (0.5 NM north of the airplane)")
T.near(out.off_e, -0.1, 1e-9, "0.1 west")
err(1, 4.2, 0)
run(1)
T.near(out.off_n, 0.5 + 1 / 3, 1e-9, "then with the IRS position (IRU L 1 NM more: a third)")

-- VERIFY POSITION: updating in the air with a difference over the RNP
inp.src, inp.rnp = "GPS", 1.0
inp.toga = {1.6, 0}
run(1)
T.check(out.verify, "GPS 1.6 NM from the FMC position, RNP 1.00: VERIFY POSITION")
run(10)
T.check(out.verify, "while over the RNP")
run(10)
T.check(not out.verify, "gone as the FMC position comes in (1.6 e^-21/30 = 0.8 NM)")
inp.toga = {1.6, 0}
inp.rnp = 2.0
run(1)
T.check(not out.verify, "RNP 2.00: none")
inp.rnp = 1.0
inp.ground = true
inp.toga = {1.6, 0}
run(1)
T.check(not out.verify, "on the ground: none")
inp.ground = false

-- the IRUs' rejection: velocity (20 kt from the three's average for 5 s)
fresh()
run(1)
vel(2, 40, 0)
run(4)
T.equal(out.irs, "3", "IRU C 40 kt off (26.7 from the average): 4 s, still in the mix")
run(1)
T.check(out.rej[2], "5 s: rejected (ATA34_2 p.602)")
T.equal(out.irs, "L", "the IRS position: L alone")
vel(2, 0, 0)
run(60)
T.check(out.rej[2], "for the rest of the flight")
inp.iru[2].nav = false
run(1)
inp.iru[2].nav = true
run(1)
T.check(not out.rej[2], "aligned again: used again (estimate)")
T.equal(out.irs, "3", "the mix again")
vel(2, 30, 0)
run(10)
T.check(not out.rej[2], "30 kt off (20 from the average): not more than 20, kept")
vel(2, 0, 0)
-- position (30 NM from the last mix for 5 s)
fresh()
run(1)
err(3, 50, 0)
run(1)
local before = out.off_n
run(4)
T.check(out.rej[3], "IRU R 50 NM north (33 from the mix): rejected after 5 s")
T.equal(out.irs, "L", "L alone")
run(1)
T.near(out.off_n, before, 1e-9, "the FMC position kept where it was")
err(1, 1, 0)
run(1)
T.near(out.off_n, before + 1, 1e-9, "then with IRU L")
-- two IRUs: no checks
fresh()
inp.iru[3].nav = false
run(1)
T.equal(out.irs, "L", "two IRUs: L alone")
vel(2, 60, 0)
run(10)
T.check(not out.rej[2], "two: no rejection")
-- polar operation (ATA34_2 p.602): the IRU farthest from the three's
-- average out, each FMC its own side's, then C; the FMC position slowly
-- to its IRU's (the time constant an estimate)
fresh()
err(1, 1.0, 0)
err(2, 0.3, 0)
err(3, 0.2, 0)
run(1)
T.near(out.off_n, 0.5, 1e-9, "the three's mix")
inp.polar = true
run(1)
T.equal(out.irs, "C", "polar, L the farthest: the left FMC on C")
T.near(out.off_n, 0.3 + 0.2 * math.exp(-1 / 30), 1e-9, "where it was, going to C's")
run(299)
T.near(out.off_n, 0.3, 0.001, "C's position")
T.near(out.r_off_n, 0.2, 0.001, "the right FMC on its own R")
fresh()
err(1, 0.2, 0)
err(2, 0.3, 0)
err(3, 1.0, 0)
inp.polar = true
run(1)
T.equal(out.irs, "L", "polar, R the farthest: the left FMC on its own L")
T.near(out.r_off_n, 0.3, 1e-9, "the right on C")
-- no IRS: no FMC position
for i = 1, 3 do inp.iru[i].nav = false end
run(1)
T.check(not out.valid, "no IRU: no FMC position")
T.equal(out.irs, nil, "nor an IRS position")


-- the drift over time: each IRU's error moved by its velocity error
local function fly(seconds, dt)
    dt = dt or 1
    for _ = 1, math.floor(seconds / dt + 0.5) do
        for i = 1, 3 do
            local u = inp.iru[i]
            u.en, u.ee = u.en + u.vn * dt / 3600, u.ee + u.ve * dt / 3600
        end
        inp.dt = dt
        out = M.update(s, inp)
        inp.purge, inp.toga = false, nil
    end
end
-- IRS only: the FMC's velocity the IRS's; GPS and DME-DME correct it
-- (ATA34_2 p.602; GPS an estimate), VOR/DME does not
fresh()
for i = 1, 3 do vel(i, 0, 40) end
fly(1)
T.near(out.ve, 40, 1e-9, "IRS only: the FMC's velocity error the IRS's (40 kt east)")
fly(359)
T.near(out.off_e, 4, 1e-6, "six minutes: 4 NM east")
inp.src = "GPS"
fly(1)
T.near(out.ve, 0, 1e-9, "GPS: the velocity corrected")
fly(299)
T.near(out.off_e, 0, 0.001, "the error gone, not kept up by the drift")
inp.src = "VD"
fly(300)
local kk = 1 - math.exp(-1 / 30)
T.near(out.off_e, 40 / 3600 * (1 - kk) / kk, 1e-4, "VOR/DME: the position only, a standing error (0.33 NM)")
T.near(out.ve, 40, 1e-9, "its velocity the IRS's")
inp.src = "DD"
fly(1)
T.near(out.ve, 0, 1e-9, "DME-DME: the velocity corrected")
fly(299)
T.near(out.off_e, 0, 0.001, "the error gone")
inp.ground, inp.src = true, "DD"
fly(1)
T.near(out.ve, 40, 1e-9, "DME-DME on the ground: no updating, the IRS's velocity")
inp.ground, inp.src = false, "IRS"

-- two IRUs (C lost): the left FMC on L, the right on R (ATA34_2 p.601);
-- with IRS only the two apart: VERIFY POSITION (FCOM p.1435: the left and
-- right FMC positions differ; ATA34_2 p.602: the two IRUs' positions; the
-- RNP the threshold, an estimate)
fresh()
fly(1)
inp.iru[2].nav = false
vel(1, 0, 10)
vel(3, 0, -10)
fly(1)
T.equal(out.irs, "L", "the left FMC on L")
T.check(not out.verify, "together at first")
fly(150)
T.check(not out.verify, "0.84 NM apart: under the RNP 1.00")
fly(60)
T.check(out.verify, "1.17 NM apart: VERIFY POSITION")
T.near(out.off_e - out.r_off_e, 20 * 210 / 3600, 1e-6, "the left FMC east of the right (from the change of IRUs on)")
inp.rnp = 2
fly(1)
T.check(not out.verify, "under an RNP of 2.00: none")
inp.rnp = 1
inp.src = "GPS"
fly(1)
T.check(out.verify, "GPS: still apart")
fly(119)
T.check(not out.verify, "GPS: both to the airplane's position, together again")
inp.src = "IRS"
inp.iru[3].nav = false
fly(10)
T.equal(out.irs, "L", "one IRU (L): the left FMC on it")
T.near(out.off_e - out.r_off_e, 0, 0.05, "and the right too, beside it")
T.near(out.ve, 10, 1e-9, "its velocity")
inp.ground = true
inp.iru[2].nav, inp.iru[3].nav = true, true
vel(1, 0, 0)
vel(3, 0, 0)
fly(1)
T.equal(out.irs, "3", "three again")

-- places
local la, lo = M.moved(35, 140, 6, 0)
T.near(la, 35.1, 1e-9, "6 NM north: 0.1 deg")
la, lo = M.moved(60, 179.99, 0, 3)
T.near(lo, -179.91, 1e-6, "3 NM east at 60N across 180: 0.1 deg")
local n, e = M.error_of(60, 179.99, 60.05, -179.91)
T.near(n, 3, 1e-6, "back: 3 NM north")
T.near(e, 3, 1e-6, "3 NM east")
T.done()
