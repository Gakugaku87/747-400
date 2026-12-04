-- Run from the repository root with LuaJIT: luajit tests/hyd/surface_model_test.lua
-- The flight control surfaces' actuators (B747.19.surface_model.lua, GAP
-- N19-FCTL-02, 03, 04; 2026-12-04): the 747-100's average rates (NASA_SIM
-- p.42), with one of two systems lost, the yaw dampers' 15 degrees a second
-- (p.279), the spoilers' blowdown through the -100's point (p.387), the
-- clock in X-Plane's time. Through the hydraulics module's glue:
-- tests/hyd/hyd_module_test.lua.
local T = dofile("tests/lib/check.lua")("surface_model")
local S = dofile("plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.surface_model.lua")

-- the -100's table (NASA_SIM p.42): {down, up, one system lost down, up}
local want = {
    elevator = {37, 37, 30, 26},
    aileron_inner = {40, 45, 27, 35},
    aileron_outer = {45, 55, 22, 45},
    rudder = {50, 50, 40, 40},
}
for kind, w in pairs(want) do
    for i = 1, 4 do T.equal(S.RATE[kind][i], w[i], kind .. " rate " .. i) end
end
for n = 1, 12 do
    T.equal(S.SPOILER_RATE[n], (n == 6 or n == 7) and 25 or 75, "spoiler " .. n .. " rate")
end
T.equal(S.YD_RATE, 15, "the yaw dampers' 15 degrees a second (NASA_SIM p.279)")

-- the moves: at most the rate a second, no overshoot, each way its own
T.near(S.move(0, -22, 0.1, 37, 26), -2.6, 1e-9, "going negative at the negative rate")
T.near(S.move(0, 17, 0.1, 30, 26), 3, 1e-9, "going positive at the positive rate")
T.equal(S.move(-1, -1.5, 0.1, 37, 37), -1.5, "no overshoot going negative")
T.equal(S.move(1, 1.2, 0.1, 37, 37), 1.2, "no overshoot going positive")
T.equal(S.move(5, 5, 0.1, 37, 37), 5, "at the command: stays")
T.equal(S.move(3, 10, 0, 37, 37), 3, "no time: no move")

-- the rates of a surface by its systems' pressure: both, one, none
local P = {3000, 3000, 3000, 3000}
local ail_l_in = {1, 0, 1, 0}
local function rates(kind, src, gated, psi) return {S.rates(kind, src, gated, psi)} end
local r = rates("aileron_inner", ail_l_in, ail_l_in, P)
T.check(r[1] == 40 and r[2] == 45, "both systems: 40 down, 45 up")
r = rates("aileron_inner", ail_l_in, ail_l_in, {3000, 3000, 0, 3000})
T.check(r[1] == 27 and r[2] == 35, "system 3 at 0 psi: 27 down, 35 up")
r = rates("aileron_inner", ail_l_in, ail_l_in, {3000, 3000, 900, 3000})
T.check(r[1] == 27 and r[2] == 35, "system 3 at 900 psi (not above): one system")
r = rates("aileron_inner", ail_l_in, {1, 0, 0, 0}, P)
T.check(r[1] == 27 and r[2] == 35, "system 3 shut off at its valve: one system")
r = rates("aileron_inner", ail_l_in, ail_l_in, {0, 3000, 0, 3000})
T.check(r[1] == 40 and r[2] == 45, "neither: the full rates (the surface goes where its unpowered command goes)")
r = rates("aileron_inner", ail_l_in, ail_l_in, {3000, 0, 3000, 0})
T.check(r[1] == 40 and r[2] == 45, "systems 2 and 4 out: not its systems, the full rates")
local elev_l_out = {1, 0, 0, 0}
r = rates("elevator", elev_l_out, elev_l_out, P)
T.check(r[1] == 37 and r[2] == 37, "a single system surface: 37")

-- the spoilers' blowdown: through the -100's point, as 1 / q, 45 at most
local function q_eas(kt) return 0.5 * 1.225 * (kt * 0.514444) ^ 2 end
T.near(S.BLOWDOWN_Q, q_eas(358.5), 1e-6, "the point's dynamic pressure, 358.5 kt EAS")
T.near(S.BLOWDOWN_Q, 20833, 2, "about 20,833 Pa (435 psf)")
T.near(S.spoiler_max(1, q_eas(358.5)), 41.84, 1e-9, "spoiler 1 at the point: 41.84")
T.near(S.spoiler_max(12, q_eas(358.5)), 41.84, 1e-9, "spoiler 12: 41.84")
for _, n in ipairs({2, 3, 4, 9, 10, 11}) do
    T.near(S.spoiler_max(n, q_eas(358.5)), 28.29, 1e-9, "spoiler " .. n .. " at the point: 28.29")
end
for n = 5, 8 do T.equal(S.spoiler_max(n, q_eas(358.5)), 45, "spoiler " .. n .. ": no blowdown (no data)") end
T.near(S.spoiler_max(3, 2 * q_eas(358.5)), 28.29 / 2, 1e-9, "twice the dynamic pressure: half")
T.equal(S.spoiler_max(3, q_eas(280)), 45, "280 kt EAS: 45 (from about 284)")
T.check(S.spoiler_max(3, q_eas(290)) < 45, "290 kt EAS: blown down")
T.equal(S.spoiler_max(1, q_eas(340)), 45, "spoiler 1 at 340 kt EAS: 45 (from about 346)")
T.equal(S.spoiler_max(3, 0), 45, "no dynamic pressure: 45")
T.equal(S.spoiler_max(3, -5), 45, "a negative one (X-Plane at rest): 45")

-- the clock: X-Plane's time since the last call, 0 the first time, after a
-- jump back, at most DT_MAX
local c = S.clock()
T.equal(S.tick(c, 100), 0, "the first call: 0")
T.near(S.tick(c, 100.021), 0.021, 1e-9, "21 ms later: 0.021 (not SIM_PERIOD's 0.02)")
T.equal(S.tick(c, 100.021), 0, "no new frame: 0")
T.equal(S.tick(c, 50), 0, "the clock back (a new flight): 0")
T.near(S.tick(c, 50.05), 0.05, 1e-9, "then on from there")
T.equal(S.tick(c, 60), S.DT_MAX, "a jump of 10 s: at most DT_MAX")
T.check(S.DT_MAX <= 0.1, "DT_MAX at most 0.1 s")

T.done()
