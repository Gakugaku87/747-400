-- Run from the repository root with LuaJIT: luajit tests/eec/eec_model_test.lua
-- The EEC model (plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.eec_model.lua)
-- against the FCOM PI tables (PW4056 p.262-263, p.283-284, CF6-80C2B1F
-- p.359-360, p.379-381) and the CF6 thrust management (ATA70_80 p.146-151,
-- p.208-209): the maximum rated thrust, its bleed adjustments, the
-- full-forward rating by altitude and speed (the maximum continuous band
-- from its tables since the FMC's step 9h1), and the lever command between
-- idle and the maximum.
local T = dofile("tests/lib/check.lua")("eec_model")
local E = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.eec_model.lua")

local PW, GE = E.TABLE.PW, E.TABLE.GE
local DT = 0.1
local s = E.new()

-- table values at their grid points (read off the FCOM pages)
T.near(E.lookup(PW.clb, 0, 30000), 1.57, 1e-9, "PW max climb EPR, TAT 0, 30,000 ft")
T.near(E.lookup(PW.clb, 20, 35000), 1.39, 1e-9, "PW max climb EPR, TAT 20, 35,000 ft")
T.near(E.lookup(PW.clb, -20, 45000), 1.58, 1e-9, "PW max climb EPR, TAT -20, 45,000 ft")
T.near(E.lookup(PW.ga, 15, 0), 1.51, 1e-9, "PW go-around EPR, TAT 15, sea level")
T.near(E.lookup(PW.ga, 10, 10000), 1.67, 1e-9, "PW go-around EPR, TAT 10, 10,000 ft")
T.near(E.lookup(PW.ga, 45, -2000), 1.46, 1e-9, "PW go-around EPR, TAT 45, -2,000 ft")
T.near(E.lookup(GE.clb, -10, 35000), 105.6, 1e-9, "GE max climb N1, TAT -10, 35,000 ft")
T.near(E.lookup(GE.clb, 25, 0), 98.2, 1e-9, "GE max climb N1, TAT 25, sea level (the old table had 98.8)")
T.near(E.lookup(GE.clb, -40, 20000), 95.2, 1e-9, "GE max climb N1, TAT -40, 20,000 ft (the old table had 95.5)")
T.near(E.lookup(GE.ga, 15, 0), 103.8, 1e-9, "GE go-around N1, TAT 15, sea level")
T.near(E.lookup(GE.ga, 57, 10000), 103.8, 1e-9, "GE go-around N1, TAT 57, 10,000 ft")

-- between grid points, and where the table is blank (too warm for the altitude)
T.near(E.lookup(PW.clb, 5, 30000), 1.545, 1e-9, "PW max climb EPR between TAT 0 and 10")
T.near(E.lookup(PW.clb, 0, 32500), 1.575, 1e-9, "PW max climb EPR between 30,000 and 35,000 ft")
T.near(E.lookup(PW.clb, 30, 35000), 1.39, 1e-9, "PW max climb EPR held at the warmest row of a column")
T.near(E.lookup(PW.clb, -40, 0), 1.25, 1e-9, "PW max climb EPR held below -20")
T.near(E.lookup(PW.ga, 54, 10000), 1.44, 1e-9, "PW go-around EPR held where TAT 54 and 50 are blank")
T.near(E.lookup(GE.ga, 20, 20000), 109.8, 1e-9, "GE go-around N1 held above 10,000 ft")

-- (the FMC's step 9h1) the maximum continuous tables (PI.13.1-13.2, PW4056
-- p.283-284: EPR, MAX TAT, EPR CORR by KIAS and Mach; PI.23.1-23.3,
-- CF6-80C2B1F p.379-381: N1 by KIAS and TAT)
T.near(E.lookup_mct(PW.mct, 0, 25000, 300), 1.53, 1e-9, "PW max continuous EPR, 25,000 ft, 300 KIAS, TAT 0 (under MAX TAT 7)")
T.near(E.lookup_mct(PW.mct, 17, 25000, 300), 1.44, 1e-9, "PW: 10 °C over MAX TAT, less EPR CORR 0.09")
T.near(E.lookup_mct(PW.mct, -1, 25000, 250), 1.62, 1e-9, "PW: 250 KIAS 1.62")
T.near(E.lookup_mct(PW.mct, -10, 26000, 300), 1.545, 1e-9, "PW: between 25,000 and 27,000 ft")
T.near(E.lookup_mct(PW.mct, -14, 20000, 280), 1.512, 1e-9, "PW: between 250 and 300 KIAS at 20,000 ft")
T.near(E.lookup_mct(PW.mct, -40, 35000, 291), 1.63, 0.005, "PW: M.85 at 35,000 ft (its CAS, about 291 kt)")
T.near(E.lookup_mct(PW.mct, 20, 0, 150), 1.37, 1e-9, "PW: sea level, 150 KIAS")
T.near(E.lookup_mct(GE.mct, -30, 35000, 240), 104.7, 1e-9, "GE max continuous N1, 35,000 ft, 240 KIAS, TAT -30")
T.near(E.lookup_mct(GE.mct, -30, 35000, 260), 103.85, 1e-9, "GE: between 240 and 280 KIAS")
T.near(E.lookup_mct(GE.mct, -60, 35000, 200), 100.4, 1e-9, "GE: held at the coldest TAT")
T.near(E.lookup_mct(GE.mct, 15, 3000, 250), E.lookup_mct(GE.mct, 15, 5000, 250), 1e-9, "GE: held below 5,000 ft (estimate)")
do
    local i = E.inputs()
    T.near(E.rating_mct(PW.mct, i, 0, 25000, 300, true), 1.495, 1e-9, "PW engine anti-ice: -0.035 at 25,000 ft")
    i.packs_on = 2
    T.near(E.rating_mct(PW.mct, i, 0, 25000, 300, false), 1.54, 1e-9, "PW 1 pack off: +0.01")
    i.packs_on = 0
    T.near(E.rating_mct(PW.mct, i, 0, 25000, 300, false), 1.55, 1e-9, "PW 3 packs off: the table's 2 packs off, +0.02")
    T.near(E.rating_mct(GE.mct, i, -30, 35000, 260, false), 104.35, 1e-9, "GE packs off: +0.5 at 35,000 ft")
    i.packs_on = 2
    T.near(E.rating_mct(GE.mct, i, -30, 35000, 260, false), 103.85, 1e-9, "GE one pack off: nothing (the table's for all three: estimate)")
    i.packs_on, i.wai = 3, true
    T.near(E.rating_mct(GE.mct, i, -30, 35000, 260, true), 103.85 - 2.1, 1e-9, "GE engine and wing anti-ice: -2.1 at 35,000 ft")
end

-- the full-forward rating by altitude and speed (ATA70_80 p.208)
local share, tla = E.rating_mix(0, 150)
T.equal(share, 1, "takeoff rating at sea level, 150 kt")
T.equal(tla, 48, "takeoff rating reached at 48° TLA")
share = E.rating_mix(17500, 250)
T.near(share, 0.5, 1e-9, "half way to maximum continuous at 17,500 ft")
share = E.rating_mix(10000, 296.5)
T.near(share, 0.5, 1e-9, "half way to maximum continuous at 296.5 kt")
share, tla = E.rating_mix(20000, 280)
T.equal(share, 0, "no takeoff rating at 20,000 ft")
T.equal(tla, 48, "maximum continuous: reached at 48° below 22,000 ft")
share, tla = E.rating_mix(23500, 300)
T.near(tla, 41.5, 1e-9, "the lever angle for the rating moves from 48° to 35° between 22,000 and 25,000 ft")
share, tla = E.rating_mix(30000, 280)
T.equal(tla, 35, "climb rating reached at 35° above 25,000 ft")

-- P&W at sea level, 15 °C: full forward gives the takeoff (go-around) EPR
local inp = E.inputs()
inp.type, inp.alt, inp.tat, inp.kias = "PW", 0, 15, 0
inp.idle = {1.0, 1.0, 1.0, 1.0}
inp.lever = {1.0, 0.96, 0.48, 0}
local out = E.update(s, inp, DT)
for n = 1, 4 do T.near(out.max[n], 1.51, 1e-9, "PW max EPR at sea level, engine " .. n) end
T.near(out.command[1], 1.51, 1e-9, "full forward commands the max EPR")
T.near(out.command[2], 1.51, 1e-9, "48° TLA commands the max EPR")
T.near(out.command[3], 1.0 + (E.lookup(PW.clb, 15, 0) - 1.0) * 22 / 36, 1e-9, "24° TLA commands 22/36 of the way from idle to the maximum climb EPR at 38° (N19-ENG-04, PW_PPM p.196: the 72° TRA knee; before 22/46 to the maximum)")
T.near(out.command[4], 1.0, 1e-9, "idle lever commands idle")
-- (2026-11-11) the flat idle: a forward TLA to 2° commands idle (ATA70_80
-- p.151), the A/T's idle (the lever at 0.12°) too; over it the command
-- rises from idle at once. The thrust control then gives idle at once
-- (before, 0.0015 EPR over idle: the loop worked the throttle down, 25 s at
-- FL250 in s202)
do
    local s2 = E.new()
    local i2 = E.inputs()
    i2.type, i2.alt, i2.tat, i2.kias = "PW", 0, 15, 0
    i2.idle = {1.0, 1.0, 1.0, 1.0}
    i2.lever = {0.0024, 0.02, 0.04, 0.06}
    local o2 = E.update(s2, i2, DT)
    T.equal(o2.command[1], 1.0, "the A/T's idle (0.12° TLA): idle")
    T.equal(o2.command[2], 1.0, "1° TLA: idle (the flat idle)")
    T.equal(o2.command[3], 1.0, "2° TLA: idle (its upper limit)")
    T.near(o2.command[4], 1.0 + (E.lookup(PW.clb, 15, 0) - 1.0) / 36, 1e-9, "3° TLA: 1/36 of the way to the maximum climb EPR (N19-ENG-04)")
    local th = E.thrust_control(E.new(), "PW", 1, o2.target[1], 1.45, 0.89, 1.0, 0.016, 1.65, 0.37, false)
    T.equal(th, 0, "at the A/T's idle the thrust control gives idle at once (from 0.89)")
end

-- (2026-11-24, ENG-2 of the 2026-11-23 review) the P&W's maximum while the
-- thrust limit is a takeoff's (inp.takeoff): the FPPM's Takeoff EPR (p.44
-- (1.2.20), 747-400F/PW4056) at the OAT, not the go-around table at the TAT;
-- in the other limits the go-around table's as before; the RB211 (rr) as
-- before
do
    local s3, i3 = E.new(), E.inputs()
    i3.type, i3.alt, i3.tat, i3.oat, i3.kias = "PW", 5000, 28, 25, 120
    i3.idle = {1.0, 1.0, 1.0, 1.0}
    i3.lever = {1, 1, 1, 1}
    i3.takeoff = true
    local o3 = E.update(s3, i3, DT)
    local ga5 = E.lookup(PW.ga, 28, 5000)
    T.near(o3.max[1], 1.56, 1e-9, string.format("P&W takeoff at 5,000 ft, OAT 25 (TAT 28): the maximum p.44's 1.56 (before, the go-around table's %.3f at the TAT)", ga5))
    T.near(o3.command[1], 1.56, 1e-9, "full forward: p.44's 1.56")
    i3.packs_on = 0
    T.near(E.update(s3, i3, DT).max[1], 1.58, 1e-9, "3 packs off: +0.02 (p.44)")
    i3.packs_on, i3.takeoff = 3, false
    T.near(E.update(s3, i3, DT).max[1], ga5, 1e-9, "not a takeoff's limit (GA, CLB...): the go-around table at the TAT, as before")
    i3.takeoff, i3.rr = true, true
    T.near(E.update(s3, i3, DT).max[1], ga5, 1e-9, "the RB211 without its takeoff table loaded (the tests): the go-around table's")
    -- (2026-11-25, the RB211's rebuild: GAP_ANALYSIS.md §8) with its takeoff
    -- EPR table (TOGA_epr_RR) and the RR model: that table on the P&W's scale
    -- (the EEC runs on it for the RB211), at the OAT
    do
        dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.epr_model.lua")
        local R = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.rr_model.lua")
        local f = io.open("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.xt.EEC.tbls.lua", "rb")
        local src = f:read("*a"):gsub("\r", ""); f:close()
        assert(loadstring(src:match("(TOGA_epr_RR = {.-\n}\n)")))()
        local rt = E.rr_to_table()
        T.check(rt ~= nil, "the RB211's takeoff table on the P&W's scale is built")
        local want = R.pw_of_display(1.73, 0)   -- TOGA_epr_RR[25][5000]
        T.near(E.update(s3, i3, DT).max[1], E.lookup(rt, 25, 5000), 1e-9, "the RB211 in a takeoff: its own table at the OAT (P&W's scale)")
        T.near(E.lookup(rt, 25, 5000), want, 1e-9, "5,000 ft, 25 C: its 1.73 on the P&W's scale")
        T.near(R.display(E.lookup(rt, 25, 5000), 0), 1.73, 1e-9, "shown back as the RB211's 1.73")
        T.near(R.display(E.lookup(rt, 15, 0), 0), 1.71, 1e-9, "sea level, 15 C: the RB211's 1.71")
        local es, ss = {}, {}
        E.pw_to_points(15, 0, es, ss, true)
        local P = B747_epr_model
        T.near(P.thrust(es[2], 1, 0) / P.thrust(es[1], 1, 0), 0.92, 1e-6, "TO 1: 92 % of its takeoff thrust (the FPPM's 8 %: estimate)")
        T.near(P.thrust(es[3], 1, 0) / P.thrust(es[1], 1, 0), 0.80, 1e-6, "TO 2: 80 %")
        T.near(P.thrust(es[4], 1, 0) / P.thrust(es[1], 1, 0), 0.75, 1e-6, "25 % less thrust at most")
        TOGA_epr_RR = nil
    end
    i3.rr, i3.oat = false, nil
    T.near(E.update(s3, i3, DT).max[1], E.lookup(PW.to, 28, 5000), 1e-9, "no OAT: p.44 at the TAT")
    i3.type, i3.idle = "GE", {25, 25, 25, 25}
    T.near(E.update(s3, i3, DT).max[1], E.lookup(GE.ga, 28, 5000), 1e-9, "the GE in a takeoff: its go-around table at the TAT, as before")
end

-- bleed: three packs off adds 0.02 to the go-around EPR; engine anti-ice on one
-- engine changes only that engine's climb EPR
inp.packs_on = 0
out = E.update(s, inp, DT)
T.near(out.max[1], 1.53, 1e-9, "PW max EPR with 3 packs off")
inp.packs_on = 3
inp.alt, inp.tat, inp.kias = 30000, -20, 280
inp.nai = {true, false, false, false}
inp.lever = {0.7, 0.7, 0.35, 1.0}
out = E.update(s, inp, DT)
-- (2026-11-02) the P&W's full-forward rating above 25,000 ft: the maximum
-- continuous, not the climb's (before, 1.57: its EPR at CLB thrust was the
-- maximum EPR and turned red, FCOM p.834). (2026-11-13, B2) The go-around's
-- carried up: above its table the maximum continuous + PW_MAX_OVER_MCT
-- (estimate), the lever's one line to it at 48°. (2026-11-20, N19-ENG-01)
-- Above about 14,100 ft the maximum continuous itself (PW_PPM p.196), not
-- under the climb's + PW_MCT_OVER_CLB
local clb30 = E.lookup(PW.clb, -20, 30000)
local mct30 = E.rating_mct(PW.mct, inp, -20, 30000, 280, false)
T.near(clb30, 1.57, 1e-9, "PW max climb EPR at 30,000 ft, TAT -20")
T.check(mct30 > clb30 + 0.01, "PW at 30,000 ft: the maximum continuous over the climb's (PI.13.1, PI.10.36): " .. mct30)
T.near(out.max[2], mct30, 1e-9, "PW max EPR at 30,000 ft: the maximum continuous (PW_PPM p.196; B2 + 0.16 before)")
T.near(out.max[1], math.max(E.rating(PW.clb, inp, -20, 30000, true) + E.PW_MCT_OVER_CLB, E.rating_mct(PW.mct, inp, -20, 30000, 280, true)), 1e-9,
    "engine anti-ice on engine 1: the maximum continuous's own adjustment")
local max30 = mct30
T.near(out.command[2], 1.0 + (clb30 - 1.0) * 33 / 36, 1e-9, "35° TLA: 33/36 of the way to the maximum climb EPR at 38° (N19-ENG-04; B2: 33/46 to the maximum)")
T.near(out.command[4], max30, 1e-9, "full forward gives the maximum EPR")
T.near(out.command[3], 1.0 + (clb30 - 1.0) * 15.5 / 36, 1e-9, "17.5° TLA commands 15.5/36 of the way from idle to the maximum climb EPR (N19-ENG-04)")
inp.wai = true
out = E.update(s, inp, DT)
T.near(out.max[1], math.max(E.rating(PW.clb, inp, -20, 30000, true) + E.PW_MCT_OVER_CLB, E.rating_mct(PW.mct, inp, -20, 30000, 280, true)), 1e-9,
    "engine and wing anti-ice: their adjustments at 30,000 ft")
T.near(out.max[2], max30, 1e-9, "wing anti-ice alone does not change an engine without engine anti-ice")
inp.wai, inp.nai = false, {false, false, false, false}

-- a type the model does not know runs on the P&W data (the glue keeps RR,
-- which has no source, on its previous thrust logic)
inp.type = "RR"
out = E.update(s, inp, DT)
T.near(out.max[1], max30, 1e-9, "an unknown type falls back to the P&W tables")

-- GE at sea level, 15 °C, then climbing through the blend to the climb rating
inp.type, inp.alt, inp.tat, inp.kias = "GE", 0, 15, 150
inp.idle = {25, 25, 25, 25}
inp.lever = {1, 1, 1, 1}
inp.nai = {false, true, false, false}
out = E.update(s, inp, DT)
T.near(out.max[1], 103.8, 1e-9, "GE max N1 at sea level, TAT 15")
T.near(out.max[2], 103.3, 1e-9, "GE engine anti-ice: -0.5 at sea level")
inp.nai = {false, false, false, false}
inp.alt, inp.tat, inp.kias = 17500, -5, 290
out = E.update(s, inp, DT)
local ga = E.lookup(GE.ga, -5, 10000)
local mct = E.lookup_mct(GE.mct, -5, 17500, 290)
T.check(mct > E.lookup(GE.clb, -5, 17500), "GE at 17,500 ft, 290 KIAS: the maximum continuous table over the climb's")
T.near(out.max[1], 0.5 * ga + 0.5 * mct, 1e-9, "GE half way between the takeoff and the maximum continuous rating at 17,500 ft (step 9h1)")
inp.alt = 23500
out = E.update(s, inp, DT)
local clb = E.lookup(GE.clb, -5, 23500)
mct = E.lookup_mct(GE.mct, -5, 23500, 290)
-- (2026-11-24, the 2026-11-23 review's ENG-6) the CF6's maximum continuous
-- band at every altitude as the P&W's (FCOM p.379-381: its Max Continuous
-- %N1 above 18,000 ft too; before, gone from 22,000 to 25,000 ft by
-- ATA70_80 p.208: half way at 23,500 ft, the climb rating at 26,000 ft)
T.near(out.max[1], math.max(clb, mct), 1e-9, "GE at 23,500 ft: the maximum continuous, not under the climb rating (before half way to the climb's)")
inp.alt = 26000
out = E.update(s, inp, DT)
local mct26 = E.lookup_mct(GE.mct, -5, 26000, 290)
T.check(mct26 > E.lookup(GE.clb, -5, 26000), "GE at 26,000 ft, 290 KIAS: the maximum continuous table over the climb's")
T.near(out.max[1], mct26, 1e-9, "GE at 26,000 ft: the maximum continuous (before the climb rating 104.5)")
-- P&W at 20,000 ft, 280 KIAS: the maximum continuous 1.512 over the climb's 1.43
inp.type, inp.alt, inp.tat, inp.kias = "PW", 20000, -14, 280
inp.idle = {1.0, 1.0, 1.0, 1.0}
out = E.update(s, inp, DT)
T.near(out.max[1], 1.512, 1e-9, "PW max EPR at 20,000 ft, 280 KIAS: the maximum continuous table's (step 9h1; N19-ENG-01, PW_PPM p.196: before + 0.16)")
inp.kias = 360
out = E.update(s, inp, DT)
T.near(out.max[1], math.max(E.lookup_mct(PW.mct, -14, 20000, 360), E.lookup(PW.clb, -14, 20000) + E.PW_MCT_OVER_CLB), 1e-9,
    "PW at 360 KIAS: the maximum continuous, not under the climb rating + 0.01 (before, the go-around's 10,000 ft held)")
-- (N19-ENG-01) below about 14,100 ft the takeoff rating as before: at
-- 12,000 ft the go-around table's 10,000 ft held (or the climb's or the
-- maximum continuous + 0.16 where higher)
inp.alt, inp.kias = 12000, 280
out = E.update(s, inp, DT)
local mct12 = E.lookup_mct(PW.mct, -14, 12000, 280)
T.near(out.max[1], math.max(E.lookup(PW.ga, -14, 10000), math.max(E.lookup(PW.clb, -14, 12000), mct12) + E.PW_MAX_OVER_MCT), 1e-9,
    "PW at 12,000 ft (under 14,100): the takeoff rating as before")
inp.alt = 14500
out = E.update(s, inp, DT)
T.near(out.max[1], math.max(E.lookup_mct(PW.mct, -14, 14500, 280), E.lookup(PW.clb, -14, 14500) + E.PW_MCT_OVER_CLB), 1e-9,
    "PW at 14,500 ft (over 14,100): the maximum continuous")
inp.type, inp.alt = "RR", 20000
out = E.update(s, inp, DT)
T.near(out.max[1], 1.512, 1e-9, "RR at 20,000 ft: as the P&W (no source: estimate)")
inp.type = "PW"
inp.type, inp.alt, inp.tat, inp.kias = "GE", 26000, -5, 290
inp.idle = {25, 25, 25, 25}
inp.lever = {0, 0, 0, 0}
inp.idle = {120, 120, 120, 120}
out = E.update(s, inp, DT)
T.near(out.command[1], out.max[1], 1e-9, "an idle above the maximum is held at the maximum")

-- (2026-11-13; the 2026-11-12 review AT-1, AT-2, B2) the full-forward
-- rating and the lever's line
do
    local s3, i3 = E.new(), E.inputs()
    i3.idle = {1.0, 1.0, 1.0, 1.0}
    -- the P&W at a fixed lever (the climb's 34°) through 290 to 305 KIAS at
    -- 10,000 and 15,000 ft: the command no more than 0.005 apart (before,
    -- the rating's step to the maximum continuous: -0.04). (2026-11-20) Over
    -- about 14,100 ft the full-forward rating is the maximum continuous,
    -- whose table falls with the speed (N19-ENG-01), but under the knee at
    -- 38° the line runs to the maximum climb rating (N19-ENG-04, PW_PPM
    -- p.196), which the speed does not move
    i3.type = "PW"
    for _, alt in ipairs({10000, 15000}) do
        i3.alt, i3.tat = alt, 0
        i3.lever = {34 / 50, 34 / 50, 34 / 50, 34 / 50}
        i3.kias = 290
        local a = E.update(s3, i3, DT).command[1]
        i3.kias = 305
        local b = E.update(s3, i3, DT).command[1]
        T.check(math.abs(b - a) <= 0.005, string.format("PW %d ft, the lever at 34°: 290 to 305 KIAS changes the command %.4f (before -0.04)", alt, b - a))
    end
    -- the climb at 340 kt then .84 (ISA): the maximum EPR at least 0.01 over
    -- the climb rating (before, the same from 2,000 ft up: red digits)
    local worst, at = 1, nil
    for alt = 2000, 41000, 1000 do
        local _, t = nil, 288.15 - 0.0019812 * math.min(alt, 36089)
        local d = alt <= 36089 and (1 - 6.8756e-6 * alt) ^ 5.2559 or 0.22336 * math.exp(-(alt - 36089) / 20806)
        local qc = (1 + 0.2 * (340 / 661.4786) ^ 2) ^ 3.5 - 1
        local mach = math.sqrt(5 * ((qc / d + 1) ^ (2 / 7) - 1))
        local kias = 340
        if mach > 0.84 then
            mach = 0.84
            local q2 = d * ((1 + 0.2 * mach * mach) ^ 3.5 - 1)
            kias = 661.4786 * math.sqrt(5 * ((q2 + 1) ^ (2 / 7) - 1))
        end
        i3.alt, i3.kias, i3.tat = alt, kias, t * (1 + 0.2 * mach * mach) - 273.15
        local o = E.update(s3, i3, DT)
        local clb = E.rating(PW.clb, i3, i3.tat, alt, false)
        if o.max[1] - clb < worst then worst, at = o.max[1] - clb, alt end
    end
    T.check(worst >= 0.01, string.format("PW 340 kt/.84 climb: the maximum EPR over the climb rating by %.3f at least (at %d ft; before 0)", worst, at or 0))
    -- the CF6: one line to the maximum climb N1 at the CLIMB position (35°)
    -- whatever the full-forward rating (ATA70_80 p.209): through 290 to 305
    -- KIAS at 10,000 ft (the takeoff rating to the maximum continuous) the
    -- 35° lever's command does not move; full forward follows the rating
    local s4, i4 = E.new(), E.inputs()
    i4.type, i4.alt, i4.tat = "GE", 10000, 0
    i4.idle = {25, 25, 25, 25}
    i4.lever = {35 / 50, 35 / 50, 48 / 50, 48 / 50}
    i4.kias = 280
    local a = E.update(s4, i4, DT)
    local clb10 = E.rating(GE.clb, i4, 0, 10000, false)
    T.near(a.command[1], clb10, 1e-9, "GE 35°: the maximum climb N1 at 280 KIAS")
    i4.kias = 310
    local b = E.update(s4, i4, DT)
    T.near(b.command[1], clb10, 1e-9, "GE 35°: the same at 310 KIAS (before, the line to the rating moved with it)")
    T.check(a.command[3] > b.command[3], "GE 48°: full forward follows the rating, takeoff to the maximum continuous")
end

-- idle selection (FCOM p.877-878, ATA70_80 p.210-211): approach idle in the
-- air with nacelle anti-ice, landing flaps or (405, 570) CON; held 5 s after
-- the conditions end and after touchdown; the CF6 also during reverser
-- operation
local function run(st, i, seconds)
    local o
    for _ = 1, math.floor(seconds / DT + 0.5) do o = E.update(st, i, DT) end
    return o
end
local function all(t, v)
    for n = 1, 4 do if t[n] ~= v then return false end end
    return true
end
do
    local st, i = E.new(), E.inputs()
    i.type, i.idle = "PW", {0.95, 0.95, 0.95, 0.95}
    i.nai, i.flaps_deg = {true, false, false, false}, 30
    local o = run(st, i, 1)
    T.check(all(o.approach, false), "idle: minimum idle on the ground, even with anti-ice and landing flaps")
    i.air, i.nai = true, {false, false, false, false}
    o = run(st, i, 0.1)
    T.check(all(o.approach, true), "idle: approach idle in the air with landing flaps")
    -- (2026-12-04, N19-ENG-09) P&W: minimum idle at once when the flaps
    -- come back to 20° in the air; approach idle past 20° (PW_PPM p.208-209)
    i.flaps_deg = 20
    o = run(st, i, 0.1)
    T.check(all(o.approach, false), "idle: P&W, flaps 20 in the air: minimum idle at once (no 5 s)")
    i.flaps_deg = 22
    o = run(st, i, 0.1)
    T.check(all(o.approach, true), "idle: P&W, flaps 22 (past 20): approach idle")
    i.type = "RR"
    o = run(st, i, 0.1)
    T.check(all(o.approach, true), "idle: RR as P&W, flaps 22: approach idle")
    i.type = "PW"
    -- the CF6: past 23°, and the 5 s in the air (ATA70_80 p.211, estimate)
    do
        local sg, ig = E.new(), E.inputs()
        ig.type, ig.idle, ig.air = "GE", {25, 25, 25, 25}, true
        ig.flaps_deg = 22
        local og = run(sg, ig, 0.1)
        T.check(all(og.approach, false), "idle: GE, flaps 22: minimum idle (23°)")
        ig.flaps_deg = 30
        run(sg, ig, 0.1)
        ig.flaps_deg = 20
        og = run(sg, ig, 4.8)
        T.check(all(og.approach, true), "idle: GE, approach idle kept for 5 s after the flaps leave the landing position")
        og = run(sg, ig, 0.3)
        T.check(all(og.approach, false), "idle: GE, then minimum idle")
    end
    i.flaps_deg = 20
    o = run(st, i, 0.1)
    T.check(all(o.approach, false), "idle: then minimum idle")
    i.nai = {false, true, false, false}
    o = run(st, i, 0.1)
    T.check(o.approach[2] and not o.approach[1] and not o.approach[3], "idle: nacelle anti-ice selects approach idle for its own engine")
    i.nai = {false, false, false, false}
    run(st, i, 6)
    i.con = true
    o = run(st, i, 0.1)
    T.check(all(o.approach, false), "idle: CON does not select approach idle on the 109 (P&W passenger)")
    i.freighter = true
    o = run(st, i, 0.1)
    T.check(all(o.approach, true), "idle: CON selects approach idle on the 405 (P&W freighter)")
    i.con, i.freighter = false, false
    i.flaps_deg = 30
    run(st, i, 1)
    i.air = false                            -- touchdown
    o = run(st, i, 4.8)
    T.check(all(o.approach, true), "idle: approach idle kept until 5 s after touchdown")
    o = run(st, i, 0.3)
    T.check(all(o.approach, false), "idle: minimum idle 5 s after touchdown")
    T.check(all(o.low_idle, false) and not o.idle_disagree, "idle: no idle messages without idle faults")
    -- the messages, with the engines' idle given: one stays at minimum while
    -- approach is selected, one stays at approach while minimum is selected
    i.air = true
    o = run(st, i, 0.1)
    i.at_approach = {false, true, true, true}
    o = run(st, i, 0.1)
    T.check(o.low_idle[1] and not o.low_idle[2], "ENG 1 LOW IDLE: approach idle selected, not reached")
    T.check(not o.idle_disagree, "no >IDLE DISAGREE while every engine reached what is selected or less")
    i.air, i.flaps_deg = false, 0
    run(st, i, 6)
    i.at_approach = {false, false, true, false}
    o = run(st, i, 0.1)
    T.check(o.idle_disagree, ">IDLE DISAGREE: an engine at approach idle with minimum idle selected")
    T.check(all(o.low_idle, false), "no LOW IDLE with minimum idle selected")
    -- the CF6 selects approach idle during reverser operation, also on the ground
    i.at_approach = nil
    i.type, i.idle = "GE", {25, 25, 25, 25}
    i.reverser = {true, false, false, false}
    o = run(st, i, 0.1)
    T.check(o.approach[1] and not o.approach[2], "idle: GE reverser operation selects approach idle")
    i.type = "PW"
    run(st, i, 6)
    o = run(st, i, 0.1)
    T.check(all(o.approach, false), "idle: the P&W reverser does not")
end

-- alternate mode (FCOM p.876-877, p.900; ATA70_80 p.205-207): the corner
-- point schedule without bleed adjustments, no limit at the maximum, LIM
-- PROT, and the A/T rules
T.near(E.lookup_max(PW.ga, 0), 1.51, 1e-9, "PW go-around EPR's corner point at sea level")
T.near(E.lookup_max(PW.clb, 30000), 1.57, 1e-9, "PW climb EPR's corner point at 30,000 ft")
T.near(E.lookup_max(GE.ga, 0), 107.3, 1e-9, "GE go-around N1's corner point at sea level (TAT 35)")
do
    local st, i = E.new(), E.inputs()
    i.type, i.alt, i.tat, i.kias = "GE", 0, -10, 150
    i.idle = {25, 25, 25, 25}
    i.lever = {1, 1, 0.96 * 0.5, 0}
    local o = E.update(st, i, DT)
    local max = E.lookup(GE.ga, -10, 0)
    T.near(o.max[1], max, 1e-9, "GE normal mode: max N1 at TAT -10")
    T.near(o.command[1], max, 1e-9, "GE normal mode: full forward is the max N1")
    T.check(not o.at_disconnect and not o.at_inhibit, "normal mode: no A/T disconnect")
    i.altn = {true, false, false, false}
    o = E.update(st, i, DT)
    T.check(o.altn[1] and not o.altn[2], "ALTN: engine 1 in the alternate mode")
    T.near(o.command[1], 107.3, 1e-9, "ALTN: full forward gives the corner point N1, above the max (overboost)")
    T.near(o.max[1], max, 1e-9, "ALTN: the max N1 is still worked out")
    T.check(o.lim_prot[1] and not o.lim_prot[2], ">ENG 1 LIM PROT: GE command above the max N1")
    T.check(o.at_disconnect, "ALTN: the A/T disconnects when an EEC goes to the alternate mode")
    T.check(o.at_inhibit, "ALTN: GE with some EECs in the alternate mode: no A/T")
    o = E.update(st, i, DT)
    T.check(not o.at_disconnect, "ALTN: the disconnect is the change only")
    i.lever[1] = 0.96 * 0.5
    o = E.update(st, i, DT)
    T.check(o.command[1] > o.command[3], "ALTN: the same lever gives more than the normal mode")
    T.check(not o.lim_prot[1], "no LIM PROT below the max")
    i.altn = {true, true, true, true}
    o = E.update(st, i, DT)
    T.check(not o.at_inhibit, "ALTN: GE with all four EECs in the alternate mode can use the A/T again")
    -- P&W: LIM PROT near the max, A/T only with all four in the normal mode.
    -- (2026-11-20, N19-ENG-05) its alternate mode controls N1: LIM PROT as
    -- the EPR measured comes near the max (FCOM p.900: the thrust
    -- approaching the maximum rating; before, the EPR command at full
    -- forward); the N1 mode itself in eec_altn_test.lua
    i.type, i.tat = "PW", 15
    i.idle = {0.95, 0.95, 0.95, 0.95}
    i.lever = {1, 1, 1, 1}
    i.actual = {1.4, 1.4, 1.4, 1.4}
    o = E.update(st, i, DT)
    T.check(o.at_inhibit, "ALTN: P&W with any EEC in the alternate mode: no A/T")
    T.check(not o.lim_prot[1], "no >ENG 1 LIM PROT: P&W's EPR well under the max (the N1 command beyond it)")
    i.actual = {1.505, 1.505, 1.505, 1.505}
    o = E.update(st, i, DT)
    T.check(o.lim_prot[1], ">ENG 1 LIM PROT: P&W's EPR near the max EPR (1.51)")
    i.altn = {false, false, false, false}
    o = E.update(st, i, DT)
    T.check(not o.at_inhibit and not o.lim_prot[1], "P&W: back in the normal mode")
end

-- overspeed protection (FCOM p.878, p.901; ATA70_80 p.205): the target is the
-- command until a rotor comes within the band of its red line less the
-- margin; then each limit loop allows the present value plus the gain for
-- each percent short (less when past), so the rotor settles at the red line
-- less the margin. RPM LIM: GE on N2, P&W on N1 or N2, while a limit holds
-- the engine below the command
do
    local st, i = E.new(), E.inputs()
    local M_, B = E.RPM_MARGIN, E.RPM_BAND
    i.type, i.alt, i.tat, i.kias = "GE", 0, 15, 0
    i.idle = {25, 25, 25, 25}
    i.lever = {1, 1, 1, 1}
    i.n1, i.n2, i.actual = {100, 100, 100, 100}, {100, 100, 100, 100}, {100, 100, 100, 100}
    local o = E.update(st, i, DT)
    local red, g, show = E.REDLINE.GE, E.RPM_GAIN.GE, E.RPM_LIM_SHOW.GE
    T.near(red.n1, 117.5, 1e-9, "CF6 N1 limit 117.5 % (ATA70_80 p.205)")
    T.near(red.n2, 112.5, 1e-9, "CF6 N2 limit 112.5 % (ATA70_80 p.205)")
    for n = 1, 4 do T.near(o.target[n], o.command[n], 1e-9, "GE: rotors far from their limits: target " .. n .. " is the command") end
    T.check(all(o.rpm_lim, false), "GE: no RPM LIM far from the limits")
    -- in the band: the loop allows more than the present N1, less than the command
    i.n2[2], i.actual[2] = red.n2 - M_ - 1, 100
    o = E.update(st, i, DT)
    T.near(o.target[2], 100 + g, 1e-9, "GE: N2 1 % short of the limit less the margin: target the present N1 plus the gain")
    T.check(not o.rpm_lim[2], "GE: no RPM LIM while the engine still accelerates")
    -- just short of the band: no limit
    i.n2[2] = red.n2 - M_ - B - 0.01
    o = E.update(st, i, DT)
    T.near(o.target[2], o.command[2], 1e-9, "GE: N2 short of the band: target the command")
    -- at the limit less the margin: the loop holds the present N1
    i.n2[2] = red.n2 - M_
    o = E.update(st, i, DT)
    T.near(o.target[2], 100, 1e-9, "GE: N2 at the limit less the margin: target the present N1")
    T.check(o.rpm_lim[2] and not o.rpm_lim[1], ">ENG 2 RPM LIM: GE thrust limited by N2")
    -- past it: the target falls below the present N1
    i.n2[2] = red.n2 - M_ + 1
    o = E.update(st, i, DT)
    T.near(o.target[2], 100 - g, 1e-9, "GE: N2 1 % past: target the present N1 less the gain")
    -- holding by less than the threshold below the command: no message
    i.actual[2] = o.command[2] - show / 2
    i.n2[2] = red.n2 - M_
    o = E.update(st, i, DT)
    T.near(o.target[2], o.command[2] - show / 2, 1e-9, "GE: the target still follows the N2 loop")
    T.check(not o.rpm_lim[2], "GE: no RPM LIM when the hold-back is below the threshold")
    -- the GE's own N1 past its limit: the command is capped there, no message
    -- (the GE shows N2 limiting only); the red line lowered to reach it
    i.n2[2], i.actual[2] = 100, 100
    local saved = red.n1
    red.n1 = 100
    o = E.update(st, i, DT)
    T.near(o.target[1], 100 - M_, 1e-9, "GE: the N1 limit caps the command at the limit less the margin")
    T.check(not o.rpm_lim[1], "GE: no RPM LIM for N1")
    red.n1 = saved

    -- P&W: limited by N1 or N2, both with messages
    i.type, i.idle = "PW", {0.95, 0.95, 0.95, 0.95}
    i.n1, i.n2, i.actual = {100, 100, 100, 100}, {100, 100, 100, 100}, {1.40, 1.40, 1.40, 1.40}
    o = E.update(st, i, DT)
    red, g, show = E.REDLINE.PW, E.RPM_GAIN.PW, E.RPM_LIM_SHOW.PW
    for n = 1, 4 do T.near(o.target[n], o.command[n], 1e-9, "P&W: rotors far from their limits: target " .. n .. " is the command") end
    T.check(all(o.rpm_lim, false), "P&W: no RPM LIM far from the limits")
    i.n1[1] = red.n1 - M_ + 2
    o = E.update(st, i, DT)
    T.near(o.target[1], 1.40 - 2 * g, 1e-9, "P&W: N1 2 % past the limit less the margin: target the present EPR less twice the gain")
    T.check(o.rpm_lim[1], ">ENG 1 RPM LIM: P&W thrust limited by N1")
    i.n2[4] = red.n2 - M_ + 1
    o = E.update(st, i, DT)
    T.near(o.target[4], 1.40 - g, 1e-9, "P&W: N2 1 % past: target the present EPR less the gain")
    T.check(o.rpm_lim[4] and not o.rpm_lim[2], ">ENG 4 RPM LIM: P&W thrust limited by N2")
    i.n1[4] = red.n1 - M_ + 3
    o = E.update(st, i, DT)
    T.near(o.target[4], 1.40 - 3 * g, 1e-9, "P&W: both rotors past: the lower limit wins")
    -- (2026-11-25, N19-ENG-23) the RB211 (inp.rr) on the P&W's path: its N1
    -- limit the TCDS's maximum take-off LP 110.5 % (TCDS_RB211 p.18, of
    -- 3,900 rpm, the shown N1's scale), no N2 limit (its shown N2 the IP's)
    T.equal(E.REDLINE.RR.n1, 110.5, "RB211: the N1 limit 110.5 % (TCDS_RB211 p.18)")
    i.rr = true
    i.n1, i.n2 = {110.5 - M_ + 2, 100, 110.5 - M_ - 2, 100}, {100, 100, 100, 120}
    o = E.update(st, i, DT)
    T.near(o.target[1], 1.40 - 2 * g, 1e-9, "RB211: N1 2 % past 110.5 less the margin: the target the present EPR less twice the gain")
    T.check(o.rpm_lim[1] and not o.rpm_lim[3] and not o.rpm_lim[4],
        "RB211: RPM LIM by N1 past 110.0 %; none 2 % under it, nor by its N2 (the IP's) at 120 %")
    i.rr = nil
    i.n1, i.n2 = {red.n1 - M_ + 2, 100, 100, red.n1 - M_ + 3}, {100, 100, 100, red.n2 - M_ + 1}
    -- the lever at idle: the command is below any limit, no message
    i.lever = {0, 0, 0, 0}
    o = E.update(st, i, DT)
    T.near(o.target[1], o.command[1], 1e-9, "P&W: idle lever: the target is the command (below the limit)")
    T.check(all(o.rpm_lim, false), "P&W: no RPM LIM at idle")
end

-- (2026-12-04, N19-ENG-12) the P&W's FMU overspeed solenoid (PW_PPM
-- p.206-207): N1 past 117 % or N2 past 110.4 % for 0.5 s; let go back
-- under them (estimate); not the GE's nor the RR's
do
    local st, i = E.new(), E.inputs()
    i.type, i.idle, i.air = "PW", {0.95, 0.95, 0.95, 0.95}, true
    i.lever = {1, 1, 1, 1}
    i.n1, i.n2 = {117, 117.1, 100, 100}, {100, 100, 110.4, 110.5}
    local o = run(st, i, 0.4)
    T.check(all(o.fmu_overspeed, false), "FMU overspeed: not before 0.5 s")
    o = run(st, i, 0.2)
    T.check(not o.fmu_overspeed[1] and o.fmu_overspeed[2], "FMU overspeed: N1 past 117 % for 0.5 s (117.0 not past)")
    T.check(not o.fmu_overspeed[3] and o.fmu_overspeed[4], "FMU overspeed: N2 past 110.4 % for 0.5 s (110.4 not past)")
    i.n1[2], i.n2[4] = 116.9, 110.3
    o = E.update(st, i, DT)
    T.check(all(o.fmu_overspeed, false), "FMU overspeed: let go under the trip points")
    i.n1[2] = 118
    o = run(st, i, 0.3)
    i.n1[2] = 110
    o = E.update(st, i, DT)
    i.n1[2] = 118
    o = run(st, i, 0.3)
    T.check(not o.fmu_overspeed[2], "FMU overspeed: the 0.5 s starts again after a drop")
    for _, ty in ipairs({"GE", "RR"}) do
        local s2, i2 = E.new(), E.inputs()
        if ty == "RR" then i2.type, i2.rr = "PW", true else i2.type = "GE" end
        i2.n1, i2.n2 = {118, 118, 118, 118}, {112, 112, 112, 112}
        o = run(s2, i2, 1)
        T.check(all(o.fmu_overspeed, false), ty .. ": no P&W FMU overspeed solenoid")
    end
end

-- the thrust control (FCOM p.875-876): X-Plane's throttle that brings the
-- controlled value to the target. Tried here on a stand-in engine: the
-- displayed value follows the throttle through the X-Plane maps (the slope
-- tables), with a one-second lag.
local function engine_map(g, th)
    -- the controlled value at a throttle: the slope table integrated from its first point
    local y, t = g.at[1], 0
    for k = 2, #g.at do
        local dth = (g.at[k] - g.at[k - 1]) / ((g.slope[k] + g.slope[k - 1]) / 2)
        if th <= t + dth then return y + (th - t) * (g.at[k] - g.at[k - 1]) / dth end
        y, t = g.at[k], t + dth
    end
    return y + (th - t) * g.slope[#g.slope]
end
local function fly(key, target, seconds, s, y0)
    local g = E.THRUST[key]
    s = s or E.new()
    local th, eff = 0, nil
    local y = y0 or g.at[1]
    local peak, low = y, y
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        th = E.thrust_control(s, key, 1, target, y, th, key == "GE" and 25 or 0.95, DT)
        eff = eff or th
        eff = eff + (th - eff) * DT / 1.0
        y = engine_map(g, eff)
        peak, low = math.max(peak, y), math.min(low, y)
    end
    return y, th, peak, low, s
end
do
    local y, th, peak = fly("PW", 1.50, 30)
    T.near(y, 1.50, 0.005, "thrust control: P&W reaches the target EPR from idle")
    T.check(peak < 1.50 + 0.02, "thrust control: P&W does not overshoot (peak " .. string.format("%.3f", peak) .. ")")
    local s
    y, th, peak, _, s = fly("GE", 95, 30, nil, 40)
    T.near(y, 95, 0.3, "thrust control: GE reaches the target N1")
    T.check(peak < 95 + 1, "thrust control: GE does not overshoot (peak " .. string.format("%.1f", peak) .. ")")
    local low
    y, th, _, low = fly("GE", 60, 30, s, y)
    T.near(y, 60, 0.3, "thrust control: GE comes down to the target N1")
    T.check(low > 60 - 1, "thrust control: GE does not undershoot (low " .. string.format("%.1f", low) .. ")")
    -- the value followed moves no faster than the schedules: one frame after
    -- a big step the throttle has hardly moved
    s = E.new()
    local th0 = E.thrust_control(s, "PW", 1, 1.20, 1.20, 0.7, 0.95, DT)
    local th1 = E.thrust_control(s, "PW", 1, 1.60, 1.20, 0.7, 0.95, DT)
    -- (0.06 a 0.1 s step at the P&W slope of the 2026-10-30 EPR model, 0.93 at 1.20)
    T.check(th1 - th0 < 0.06, "thrust control: a lever slam moves the throttle gradually")
    T.near(th0, 0.7, 1e-9, "thrust control: it starts from X-Plane's throttle")
    -- the lever at its idle end: the EEC's idle
    T.equal(E.thrust_control(s, "PW", 1, 0.95, 1.40, 0.9, 0.95, DT), 0, "thrust control: idle lever, throttle 0")
    -- it never asks for more than full throttle
    s = E.new()
    for _ = 1, 300 do th = E.thrust_control(s, "PW", 1, 1.60, 1.00, 1.0, 0.95, DT) end
    T.equal(th, 1, "thrust control: an engine short of its target stays at full throttle")
    E.reset_thrust_control(s, 1)
    T.near(E.thrust_control(s, "PW", 1, 1.60, 1.00, 0.4, 0.95, DT), 0.4, 0.05, "thrust control: after a reset it starts from X-Plane's throttle")
end

-- (2026-11-10) the loop against X-Plane's engine as the open-loop test
-- measured it (tests/flight/measure/eec_steps_*.json: the P&W's EPR through
-- two lags and a dead time, its slope against the throttle), the glue's
-- slope given: a 0.05 EPR step of the target within 0.003 in 10 s and with
-- 5 % overshoot at most, also with the slope 30 % high or 25 % low (10 %).
-- With the tables' slopes and the gains before (ki 2, kp 3) the same plants
-- overshot 21 % at 11,000 ft, 35 % at FL250 and diverged at FL390 (the
-- throttle's 5.6 s swing in s277)
local PLANTS = {
    {"11,000 ft", K = 0.81, tau1 = 2.93, tau2 = 1.25, d = 0.09, delta = 0.6614},
    {"FL250", K = 1.65, tau1 = 3.21, tau2 = 1.75, d = 0.09, delta = 0.3707},
    {"FL390", K = 3.67, tau1 = 5.75, tau2 = 2.09, d = 0.21, delta = 0.1940},
}
local function step_response(p, slope_err)
    local s = E.new()
    local x1, x2 = 0, 0
    local buf = {}
    for i = 1, math.max(1, math.floor(p.d / DT + 0.5)) do buf[i] = 0.5 end
    local th, y0 = 0.5, 1.0
    local target, peak, last_out = y0, -math.huge, nil
    local t = 0
    while t < 60 do
        local ud = table.remove(buf, 1)
        buf[#buf + 1] = th
        x1 = x1 + DT / p.tau1 * (p.K * (ud - 0.5) - x1)
        x2 = x2 + DT / p.tau2 * (x1 - x2)
        local y = y0 + x2
        if t >= 1 then target = y0 + 0.05 end
        th = E.thrust_control(s, "PW", 1, target, y, th, 0.5, DT, p.K * slope_err, p.delta)
        if t >= 1 then
            peak = math.max(peak, y)
            if math.abs(y - target) > 0.003 then last_out = t end
        end
        t = t + DT
    end
    return (peak - y0 - 0.05) / 0.05, (last_out or 1) - 1
end
for _, p in ipairs(PLANTS) do
    local ov, ts = step_response(p, 1)
    T.check(ov < 0.05 and ts < 10, string.format("thrust control, %s: a 0.05 EPR step %.1f %% over, within 0.003 after %.1f s", p[1], ov * 100, ts))
    for _, e in ipairs({1.3, 0.75}) do
        local ov2, ts2 = step_response(p, e)
        T.check(ov2 < 0.10 and ts2 < 15, string.format("thrust control, %s, the slope x %.2f: %.1f %% over, within 0.003 after %.1f s", p[1], e, ov2 * 100, ts2))
    end
end
do
    local kp, ki = E.thrust_gains(E.KI_DELTA_REF)
    T.near(ki, E.KI, 1e-12, "thrust control: KI at the reference pressure ratio")
    local kp2, ki2 = E.thrust_gains(0.19)
    T.near(kp2, kp, 1e-12, "thrust control: KP the same at FL390")
    T.near(ki2, E.KI * math.sqrt(0.19 / E.KI_DELTA_REF), 1e-12, "thrust control: KI x sqrt(delta / reference) at FL390 (the plant's lags about 1 / sqrt(delta))")
    local _, ki3 = E.thrust_gains(1.0)
    T.near(ki3, 1.06, 0.01, "thrust control: KI about 1.06 at sea level (the takeoff)")
end
-- (2026-11-10) the takeoff at sea level: from idle (EPR 1.0, throttle 0)
-- to the takeoff rating 1.513 with the slope the glue gives (1.2 EPR a unit
-- of throttle at the takeoff's thrust; X-Plane's about 1.3 from s11's roll)
-- on a plant fitted to s11's records (the static EPR 1 + 0.513 (throttle /
-- 0.94)^2.5, lags 2.1 and 0.65 s, 0.1 s dead time, the spool no faster than
-- 0.25 EPR a second): within 0.005 of the rating in about 10 s, no
-- overshoot (the previous law 9.3 s; the first version, with KI's square
-- root down to sea level, 15 s, in s11 14.5 s)
do
    local s = E.new()
    local x1, x2, buf = 1.0, 1.0, {0, 0, 0}
    local th, t, reach, peak = 0, 0, nil, 0
    while t < 30 do
        local ud = table.remove(buf, 1)
        buf[#buf + 1] = th
        local ss = 1.0 + 0.513 * (ud / 0.94) ^ 2.5
        x1 = x1 + math.max(-0.3, math.min(0.25, (ss - x1) / 2.1)) * DT
        x2 = x2 + (x1 - x2) / 0.65 * DT
        th = E.thrust_control(s, "PW", 1, 1.513, x2, th, 0.95, DT, 1.2, 1.0)
        peak = math.max(peak, x2)
        if not reach and t > 3 and math.abs(x2 - 1.513) <= 0.005 then reach = t end
        t = t + DT
    end
    T.check(reach and reach < 12 and peak < 1.513 + 0.003,
        string.format("thrust control: the takeoff within 0.005 of 1.513 after %s s (peak %.4f)", tostring(reach and string.format("%.1f", reach)), peak))
end

-- (2026-11-10) the takeoff roll's thrust lapse (M.RAMP_W): the same plant
-- with the throttle it needs rising `lapse` a second from brake release at
-- 2 s, the glue's roll above 30 kt: s11, 270 t (0.0024 at about 6.3 kt a
-- second) and s281, 215 t (0.0032 at 7.9 kt/s). Without the ramp term the
-- PI settles 0.0028 under the rating (s11: 0.0028, where the EICAS's red
-- begins 0.003 under); with it within 0.0015 by 80 kt at 270 t and 0.0015
-- by 110 kt at 215 t, no more than 0.0005 over the rating
local function lapse_takeoff(lapse, use_roll, seconds, accel)
    local s = E.new()
    local x1, x2, buf = 1.0, 1.0, {0, 0, 0}
    local th, t, peak = 0, 0, 0
    local at = {}
    while t < (seconds or 22) do
        local ud = table.remove(buf, 1)
        buf[#buf + 1] = th
        local eff = math.max(0, ud - lapse * math.max(0, t - 2))
        local ss = 1.0 + 0.513 * (eff / 0.94) ^ 2.5
        x1 = x1 + math.max(-0.3, math.min(0.25, (ss - x1) / 2.1)) * DT
        x2 = x2 + (x1 - x2) / 0.65 * DT
        local kt = (accel or 6.3) * math.max(0, t - 2)
        th = E.thrust_control(s, "PW", 1, 1.513, x2, th, 0.95, DT, 1.2, 1.0, use_roll and kt > 30)
        peak = math.max(peak, x2)
        for _, v in ipairs({80, 110}) do
            if not at[v] and kt >= v then at[v] = 1.513 - x2 end
        end
        t = t + DT
    end
    return at, peak, s
end
do
    local at, peak = lapse_takeoff(0.0024, false)
    T.check(at[110] > 0.0025, string.format("thrust control: the roll's lapse without the ramp term: %.4f under the rating at 110 kt (s11 0.0028)", at[110]))
    at, peak = lapse_takeoff(0.0024, true)
    T.check(at[80] < 0.0015 and at[110] < 0.001 and peak < 1.513 + 0.0005,
        string.format("thrust control: with the ramp term %.4f under at 80 kt, %.4f at 110 kt (peak %+.4f)", at[80], at[110], peak - 1.513))
    at, peak = lapse_takeoff(0.0032, true, 24, 7.9)
    T.check(at[110] < 0.0015 and peak < 1.513 + 0.0005,
        string.format("thrust control: a lighter, quicker roll (215 t, 0.0032 a second at 7.9 kt/s): %.4f under at 110 kt (peak %+.4f)", at[110], peak - 1.513))
    -- with the brakes held (no roll) it learns nothing: as before, no overshoot
    local _, peak0, s0 = lapse_takeoff(0, false)
    T.check(peak0 < 1.513 + 0.0003 and (s0.rate[1] or 0) == 0, string.format("thrust control: no roll, no rate learned (peak %+.4f)", peak0 - 1.513))
    -- in the air the learned rate fades out; a reset clears it
    local _, _, s1 = lapse_takeoff(0.0024, true)
    local r0 = s1.rate[1]
    T.check(r0 > 0.001, string.format("thrust control: the rate learned on the roll %.4f a second (the lapse 0.0024)", r0))
    for _ = 1, 120 do E.thrust_control(s1, "PW", 1, 1.513, 1.513, 0.95, 0.95, DT, 1.2, 0.95, false) end
    T.check(math.abs(s1.rate[1]) < 0.1 * r0, string.format("thrust control: in the air the rate fades (%.5f after 12 s)", s1.rate[1]))
    E.reset_thrust_control(s1, 1)
    T.equal(s1.rate[1], nil, "thrust control: a reset clears the learned rate")
end

-- X-Plane's idle ratio (M.IDLE, measured in X-Plane against the FCOM's idle
-- descents): minimum idle in the air by pressure altitude, one value on the
-- ground, approach idle 0.5 above the air's
T.near(E.idle_ratio(true, 10000, false), 2.5, 1e-9, "idle ratio: minimum idle in the air at 10,000 ft")
T.near(E.idle_ratio(true, 25000, false), 3.5, 1e-9, "idle ratio: between 20,000 and 30,000 ft")
T.near(E.idle_ratio(true, 41000, false), 4.7, 1e-9, "idle ratio: held above 35,000 ft")
T.near(E.idle_ratio(false, 0, false), 1.07, 1e-9, "idle ratio: minimum idle on the ground")
T.near(E.idle_ratio(false, 5000, false), 1.07, 1e-9, "idle ratio: the same on a high airport")
T.near(E.idle_ratio(true, 0, true), 2.8, 1e-9, "idle ratio: approach idle in the air near the ground")
T.near(E.idle_ratio(false, 0, true), 2.8, 1e-9, "idle ratio: approach idle on the ground (after touchdown, CF6 reversers)")
do
    local above = true
    for h = -1000, 45000, 500 do
        above = above and E.idle_ratio(true, h, true) > E.idle_ratio(true, h, false)
            and E.idle_ratio(true, h, false) > E.idle_ratio(false, h, false)
    end
    T.check(above, "idle ratio: approach idle above minimum idle in the air, that above the ground's, at every height")
end

-- (ENG-31) the CF6's reverse thrust (ATA70_80 p.206, p.208-209): straight
-- with the reverse lever, 90 % of the maximum rated thrust at full reverse
-- (X-Plane's throttle as the share of the maximum thrust: estimate)
T.near(E.reverse_throttle(1), 0.9, 1e-9, "reverse: full reverse 90 % of the maximum rated thrust")
T.near(E.reverse_throttle(0), 0, 1e-9, "reverse idle: none")
T.near(E.reverse_throttle(0.5), 0.45, 1e-9, "half the reverse lever: half (a direct function of TLA)")
T.near(E.reverse_throttle(1.4), 0.9, 1e-9, "past full reverse: 90 %")
T.near(E.reverse_throttle(-0.2), 0, 1e-9, "a forward lever value: none")

-- (2026-11-20, N19-ENG-03) the PW4000's reverse: the N1 mode, 87 % N1 at
-- full reverse (PW_PPM p.204, p.250), straight from the idle end, biased by
-- Tt2 as the corrected speed (estimate)
T.near(E.pw_reverse_n1(1, 15), 87, 1e-9, "P&W reverse: full at 15 °C: 87 % N1 (PW_PPM p.250)")
T.near(E.pw_reverse_n1(0, 15), E.PW_REV.idle_n1, 1e-9, "reverse idle: the idle end")
T.near(E.pw_reverse_n1(0.5, 15), (87 + E.PW_REV.idle_n1) / 2, 1e-9, "half the lever: half way (a direct function of TLA: p.204)")
T.near(E.pw_reverse_n1(1, -15), 87 * math.sqrt(258.15 / 288.15), 1e-9, "-15 °C: the corrected speed's N1, lower")
T.check(E.pw_reverse_n1(1, 35) > 87, "35 °C: higher")
T.near(E.pw_reverse_n1(1.3, 15), 87, 1e-9, "past full: 87")
-- the loop (its own N1 loop, PWREV) on a stand-in engine (the shown N1 = 22 + 95
-- x the throttle through a 1.2 s lag and a 0.3 s one, about the ground's
-- spool in X-Plane: s341 2026-11-20, N1 46 to 99 in 3.5 s at 0.64): to 87
-- from reverse idle without much overshoot, and back down at reverse idle
do
    local s = E.new()
    local th, a, n1, dt = 0, 0, 22, 1 / 30
    local peak, t87 = 0, nil
    for k = 1, math.floor(15 / dt) do
        local target = E.pw_reverse_n1(1, 15)
        th = E.thrust_control(s, "PWREV", 2, target, n1, th, E.pw_reverse_n1(0, 15), dt, nil, 1.0, false)
        a = a + (th - a) * dt / 1.2
        n1 = n1 + (22 + 95 * a - n1) * dt / 0.3
        peak = math.max(peak, n1)
        if not t87 and n1 >= 86 then t87 = k * dt end
    end
    T.check(t87 and t87 < 6, string.format("P&W reverse loop: 86 %% N1 in %.1f s (under 6)", t87 or -1))
    T.check(peak < 90, string.format("the peak %.1f %% under 90 (87 + 3)", peak))
    T.near(n1, 87, 1, string.format("after 15 s: %.1f %% N1", n1))
    for _ = 1, math.floor(10 / dt) do
        th = E.thrust_control(s, "PWREV", 2, E.pw_reverse_n1(0, 15), n1, th, E.pw_reverse_n1(0, 15), dt, nil, 1.0, false)
        a = a + (th - a) * dt / 1.2
        n1 = n1 + (22 + 95 * a - n1) * dt / 0.3
    end
    T.equal(th, 0, "reverse idle again: throttle 0")
end

T.done()
