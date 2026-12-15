-- Run from the repository root with LuaJIT: luajit tests/nav/wxr_model_test.lua
-- The weather radar model (plugins/xtlua/scripts/B747.34.xt.nav/
-- B747.34.wxr_model.lua, 5-1 step 5c) without X-Plane: the 570 panel (modes,
-- TFR, TEST, tilt and MAP gain, GCS, R/T selection), the R/T's power and
-- failure, the stabilization IRU, the 40 nm limit of WX+T and the panel's
-- lamps. Sources: FCOM p.1040, p.1223-1224; ATA34_1 p.210, p.242, p.253-256,
-- p.260.
local T = dofile("tests/lib/check.lua")("wxr_model")
local M = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.wxr_model.lua")

local s, inp, out
local function run() out = M.update(s, inp) end
local function fresh()
    s, inp = M.new(), M.inputs()
    inp.on[1], inp.on[2] = true, true
    run()
end

-- off until an EFIS WXR switch turns the R/T on (FCOM p.1040)
s, inp = M.new(), M.inputs()
run()
T.equal(out.operating, false, "no EFIS WXR: the R/T is off")
T.equal(out.xp_mode[1], M.XP_OFF, "X-Plane's radar off (Captain)")
T.equal(out.xp_mode[2], M.XP_OFF, "and F/O")
T.equal(out.lamp_sel[1], 0, "the panel unlit without the R/T (ATA34_1 p.210)")
inp.on[2] = true
run()
T.equal(out.operating, true, "the F/O's WXR turns the R/T on")
T.equal(out.xp_mode[1], M.XP_WX, "both sides in WX")
T.equal(out.xp_mode[2], M.XP_WX, "F/O WX")
T.equal(out.lamp_sel[1], M.SEL_WX, "WX lit")
T.equal(out.lamp_rt, M.RT_L, "LR/T lit (the L R/T at the start)")

-- modes and the automatic gain (FCOM p.1223, ATA34_1 p.260)
fresh()
M.gain(s, 1, -1)
M.gain(s, 1, -1)
run()
T.near(out.gain[1], 1, 1e-9, "WX: calibrated gain whatever the MAP GAIN knob")
M.mode(s, 1, M.SEL_MAP)
run()
T.equal(out.xp_mode[1], M.XP_MAP, "MAP")
T.near(out.gain[1], 0.8, 1e-9, "MAP: the MAP GAIN knob")
T.equal(out.xp_mode[2], M.XP_WX, "the F/O's side keeps WX")
for _ = 1, 10 do M.gain(s, 1, 1) end
run()
T.near(out.gain[1], 1, 1e-9, "the knob stops at CAL")
for _ = 1, 20 do M.gain(s, 1, -1) end
run()
T.near(out.gain[1], 0, 1e-9, "and at zero")
M.mode(s, 1, M.SEL_WXT)
run()
T.equal(out.xp_mode[1], M.XP_WXT, "WX+T at 40 nm")
T.near(out.gain[1], 1, 1e-9, "WX+T: calibrated gain")

-- WX+T beyond 40 nm becomes WX (FCOM p.1224)
inp.range_nm[1] = 80
run()
T.equal(out.xp_mode[1], M.XP_WX, "80 nm: WX")
inp.range_nm[1] = 40
run()
T.equal(out.xp_mode[1], M.XP_WX, "back at 40 nm it stays WX")
T.equal(out.lamp_sel[1], M.SEL_WX, "the WX switch lit")
M.mode(s, 1, M.SEL_WXT)
inp.range_nm[2] = 160
run()
T.equal(out.xp_mode[1], M.XP_WXT, "the Captain's WX+T with the F/O's ND at 160 nm")

-- tilt and GCS
fresh()
for _ = 1, 30 do M.tilt(s, 1, 1) end
run()
T.near(out.tilt[1], 3, 1e-9, "tilt +3 in 0.1 deg steps")
T.near(out.tilt[2], 0, 1e-9, "the F/O's tilt apart")
for _ = 1, 300 do M.tilt(s, 1, 1) end
run()
T.near(out.tilt[1], 15, 1e-9, "tilt up to +15 (FCOM p.1223)")
for _ = 1, 400 do M.tilt(s, 1, -1) end
run()
T.near(out.tilt[1], -15, 1e-9, "and down to -15")
M.toggle_gcs(s, 2)
run()
T.equal(out.gcs[2], true, "GCS on the F/O's side")
T.equal(out.gcs[1], false, "not the Captain's")
T.equal(out.lamp_gcs[2], true, "the GCS switch lit")

-- TFR: the other side's display; both TFR is TEST (FCOM p.1223)
fresh()
M.mode(s, 2, M.SEL_MAP)
for _ = 1, 25 do M.tilt(s, 2, -1) end
M.gain(s, 2, -1)
M.toggle_gcs(s, 2)
M.mode(s, 1, M.SEL_TFR)
run()
T.equal(out.xp_mode[1], M.XP_MAP, "the Captain's TFR shows the F/O's MAP")
T.near(out.tilt[1], -2.5, 1e-9, "with the F/O's tilt")
T.near(out.gain[1], 0.9, 1e-9, "and gain")
T.equal(out.gcs[1], true, "and GCS")
T.equal(out.lamp_sel[1], M.SEL_TFR, "TFR lit")
M.mode(s, 2, M.SEL_TFR)
run()
T.equal(out.xp_mode[1], M.XP_TEST, "both TFR: TEST on the Captain's ND")
T.equal(out.xp_mode[2], M.XP_TEST, "and the F/O's")
T.equal(out.lamp_test, true, "TEST lit")
M.mode(s, 1, M.SEL_WX)
run()
T.equal(out.xp_mode[1], M.XP_WX, "the Captain back to WX")
T.equal(out.xp_mode[2], M.XP_WX, "the F/O's TFR now shows the Captain's WX")

-- TEST: both NDs until a mode switch or the WXR off on that side (FCOM p.1224)
fresh()
M.test(s)
run()
T.equal(out.xp_mode[1], M.XP_TEST, "TEST on the Captain's ND")
T.equal(out.xp_mode[2], M.XP_TEST, "and the F/O's")
T.near(out.gain[1], 1, 1e-9, "TEST: calibrated gain")
M.mode(s, 1, M.SEL_WXT)
run()
T.equal(out.xp_mode[1], M.XP_WXT, "a mode switch ends the test on that side")
T.equal(out.xp_mode[2], M.XP_TEST, "the F/O's ND still in TEST")
inp.on[2] = false
run()
T.equal(out.xp_mode[1], M.XP_WXT, "the Captain's side goes on")
inp.on[2] = true
run()
T.equal(out.xp_mode[2], M.XP_WX, "the F/O's WXR off and on ended its test")
s, inp = M.new(), M.inputs()
run()
M.test(s)
inp.on[1] = true
run()
T.equal(out.xp_mode[1], M.XP_WX, "TEST with the R/T off does nothing")

-- the R/T: selection, power, failure (ATA34_1 p.210, p.253, p.256)
fresh()
inp.power[1] = false
run()
T.equal(out.operating, false, "the L R/T without power: no radar")
T.equal(out.xp_mode[1], M.XP_OFF, "X-Plane's radar off")
T.equal(out.lamp_rt, 0, "the panel dark")
M.select_rt(s, M.RT_R)
run()
T.equal(out.operating, true, "RR/T: the R R/T works")
T.equal(out.lamp_rt, M.RT_R, "RR/T lit")
inp.failed = true
run()
T.equal(out.operating, false, "X-Plane's radar failure: no radar")

-- the stabilization IRU (ATA34_1 p.242)
fresh()
inp.att_valid = {false, true, true}
run()
T.equal(out.stab, false, "L R/T, Captain's IRS selector at L, IRU L without attitude: unstabilized")
inp.irs_src[1] = 1
run()
T.equal(out.stab, true, "the selector at C: IRU C")
inp.irs_src[1] = 2
run()
T.equal(out.stab, true, "at R: still IRU C (not R)")
inp.att_valid = {true, false, true}
run()
T.equal(out.stab, false, "IRU C without attitude")
M.select_rt(s, M.RT_R)
inp.irs_src[2] = 2
run()
T.equal(out.stab, true, "R R/T with the F/O's selector at R: IRU R")
inp.irs_src[2] = 0
run()
T.equal(out.stab, false, "the F/O's selector at L: IRU C")

-- the ND's fault annunciations (FCOM p.1155, p.1224; ATA34_1 p.246)
fresh()
T.check(not out.nd_fail[1] and out.nd_msg[1] == M.FAULT_NONE and out.fault == M.FAULT_NONE, "no faults")
inp.fail_ant = true
run()
T.equal(out.fault, M.FAULT_ANT, "the antenna")
T.check(out.nd_fail[1] and out.nd_fail[2], "WXR FAIL on both NDs")
T.equal(out.xp_mode[1], M.XP_OFF, "no returns")
T.equal(out.operating, true, "the R/T still runs (the panel lit)")
M.test(s)
run()
T.equal(out.xp_mode[1], M.XP_TEST, "TEST runs on the R/T")
T.check(not out.nd_fail[1], "in TEST no WXR FAIL")
T.equal(out.nd_fault[1], M.FAULT_ANT, "the fault source in the tilt field (FCOM p.1224)")
M.mode(s, 1, M.SEL_WX)
M.mode(s, 2, M.SEL_WX)
inp.fail_ant, inp.fail_cont = false, true
run()
T.check(out.nd_fail[1] and out.fault == M.FAULT_CONT, "the control panel: WXR FAIL")
inp.fail_cont = false
inp.on[2] = false
inp.failed = true
run()
T.equal(out.fault, M.FAULT_RT, "X-Plane's radar failure: the R/T")
T.check(out.nd_fail[1], "WXR FAIL on the Captain's ND")
T.check(not out.nd_fail[2], "not on the F/O's: its WXR is off")
inp.failed = false
inp.on[2] = true
inp.power[1] = false
run()
T.check(out.nd_fail[1] and out.fault == M.FAULT_RT, "the selected R/T unpowered: WXR FAIL (estimate)")
inp.power[1] = true
inp.fail_weak = true
inp.att_valid = {false, false, false}
run()
T.check(not out.nd_fail[1] and out.xp_mode[1] == M.XP_WX, "WEAK: the returns stay")
T.equal(out.nd_msg[1], M.FAULT_WEAK, "WEAK before ATT (ATA34_1 p.246)")
inp.fail_weak = false
run()
T.equal(out.nd_msg[1], M.FAULT_ATT, "the stabilization IRU without attitude: ATT")
inp.att_valid = {true, true, true}
run()
T.equal(out.nd_msg[1], M.FAULT_NONE, "attitude back")

-- the gain annunciation in MAP (estimate: FCOM p.1155 CAL, ATA34_1 p.244 VAR)
fresh()
T.equal(out.nd_gain[1], M.GAIN_NONE, "WX: the automatic gain, nothing shown")
M.mode(s, 1, M.SEL_MAP)
run()
T.equal(out.nd_gain[1], M.GAIN_SHOW_CAL, "MAP with the knob at its calibrated stop: CAL")
M.gain(s, 1, -1)
run()
T.equal(out.nd_gain[1], M.GAIN_SHOW_VAR, "below the stop: VAR")
T.equal(out.nd_gain[2], M.GAIN_NONE, "the F/O in WX: nothing")
M.mode(s, 2, M.SEL_TFR)
run()
T.equal(out.nd_gain[2], M.GAIN_SHOW_VAR, "the F/O's TFR shows the Captain's MAP and gain")

-- (2026-12-15) the 570's predictive windshear (FCOM p.1544, p.1579-1580,
-- p.1224; notes/ATA-34.md §30)
local function pws_fresh(ground)
    s, inp = M.new(), M.inputs()
    inp.pws = true
    inp.on_ground = ground
    inp.ra, inp.ra_valid = ground and 0 or 3000, true
    inp.t = 0
    run()
end
local function step(seconds)
    local n = math.floor(seconds / 0.1 + 0.5)
    for _ = 1, n do
        inp.t = inp.t + 0.1
        run()
    end
end
-- the 109 (P&W, RR) has none
s, inp = M.new(), M.inputs()
inp.on_ground, inp.ra, inp.ra_valid = false, 1000, true
inp.xp_ws = M.XP_WS_WARN_APP
step(20)
T.equal(out.xp_pws, 0, "no PWS: X-Plane's off")
T.equal(out.pws_scan, false, "no scanning")
T.equal(out.pws_alert, M.PWS_NONE, "no alert whatever X-Plane finds")
-- in flight: scanning below 2,300 ft, alerts 12 s later and below 1,200 ft (p.1579)
pws_fresh(false)
T.equal(out.xp_pws, 1, "the 570: X-Plane's PWS on (Auto)")
T.equal(out.pws_scan, false, "3,000 ft: not scanning")
inp.ra = 2299
step(0.1)
T.equal(out.pws_scan, true, "below 2,300 ft: scanning, the WXR off")
inp.ra = 1100
inp.xp_ws = M.XP_WS_CAUTION
step(11.5)
T.equal(out.pws_alert, M.PWS_NONE, "before 12 s of scanning: no alert")
step(0.6)
T.equal(out.pws_alert, M.PWS_CAUTION, "12 s: the caution (X-Plane's 2)")
inp.xp_ws = M.XP_WS_WARN_APP
step(0.1)
T.equal(out.pws_alert, M.PWS_WARN_APP, "X-Plane's 4: the approach warning")
inp.xp_ws = M.XP_WS_WARN_TO
step(0.1)
T.equal(out.pws_alert, M.PWS_WARN_TO, "X-Plane's 3: the takeoff warning")
inp.xp_ws = 1
step(0.1)
T.equal(out.pws_alert, M.PWS_NONE, "X-Plane's advisory: none (the FCOM has none)")
inp.xp_ws = 5
step(0.1)
T.equal(out.pws_alert, M.PWS_NONE, "the reactive windshear is the GPWS's")
inp.xp_ws, inp.ra = M.XP_WS_WARN_APP, 1250
step(0.1)
T.equal(out.pws_alert, M.PWS_NONE, "1,250 ft: scanning but no alert (below 1,200 ft)")
inp.ra_valid = false
step(0.1)
T.equal(out.pws_scan, false, "no radio altitude: no scanning")
inp.ra_valid, inp.ra = true, 1000
step(0.1)
T.equal(out.pws_alert, M.PWS_NONE, "scanning again: 12 s again")
step(12)
T.equal(out.pws_alert, M.PWS_WARN_APP, "then the warning")
inp.power[1] = false
step(0.1)
T.equal(out.pws_scan, false, "the selected R/T unpowered: none (estimate)")
T.equal(out.pws_alert, M.PWS_NONE, "no alert")
-- the returns shown for an alert (p.1544)
pws_fresh(false)
inp.ra = 1000
step(12.1)
inp.xp_ws = M.XP_WS_CAUTION
step(0.1)
T.equal(out.pws_show[1], true, "an alert, WXR on neither ND: the returns on the Captain's ND")
T.equal(out.pws_show[2], true, "and the F/O's")
T.equal(out.operating, true, "the R/T on")
T.equal(out.xp_mode[1], M.XP_WX, "X-Plane's radar in WX on the Captain's ND")
inp.nd_shows[2] = false
step(0.1)
T.equal(out.pws_show[2], false, "the F/O's ND in PLN or centred VOR or APP: none there")
inp.nd_shows[2] = true
inp.on[1] = true
step(0.1)
T.equal(out.pws_show[1], false, "WXR on the Captain's ND: not automatic")
T.equal(out.pws_show[2], false, "nor on the F/O's")
inp.terr[2] = true
step(0.1)
T.equal(out.pws_show[2], true, "TERR on the F/O's ND: the returns replace the terrain")
inp.on[1], inp.terr[2] = false, false
inp.xp_ws = 0
step(0.1)
T.equal(out.pws_show[1], false, "the alert over: none")
T.equal(out.operating, false, "the R/T off again")
-- on the ground: scanning with WXR or the takeoff thrust (p.1579)
pws_fresh(true)
T.equal(out.pws_scan, false, "on the ground, no WXR, no takeoff thrust: not scanning")
inp.to_thrust = true
step(0.1)
T.equal(out.pws_scan, true, "thrust lever 2 or 3 in the takeoff range: scanning")
inp.xp_ws = M.XP_WS_WARN_TO
step(12.1)
T.equal(out.pws_alert, M.PWS_WARN_TO, "on the ground: the takeoff warning (no 1,200 ft limit)")
inp.to_thrust, inp.xp_ws = false, 0
inp.on[2] = true
step(0.1)
T.equal(out.pws_scan, true, "the F/O's WXR: scanning")
-- TEST on the ground (p.1224; the steps' times estimates)
pws_fresh(true)
inp.on[1] = true
step(0.1)
M.test(s)
step(0.1)
T.equal(out.pws_test, true, "TEST with WXR on the ground: the PWS test")
T.equal(out.pws_alert, M.PWS_CAUTION, "first the caution (amber WINDSHEAR, MONITOR RADAR DISPLAY)")
T.equal(out.pws_test_master, false, "no master WARNING yet")
step(3.2)
T.equal(out.pws_test_master, true, "then the master WARNING light")
T.equal(out.pws_sys_msg, true, "and WINDSHEAR SYS")
T.equal(out.pws_alert, M.PWS_CAUTION, "the caution still")
step(3)
T.equal(out.pws_alert, M.PWS_WARN_APP, "then the warning: GO AROUND, WINDSHEAR AHEAD")
step(2.5)
T.equal(out.pws_alert, M.PWS_WARN_TO, "then WINDSHEAR AHEAD, WINDSHEAR AHEAD")
step(3.5)
T.equal(out.pws_test, false, "12 s: over")
T.equal(out.pws_alert, M.PWS_NONE, "no alert")
T.equal(out.pws_test_master, false, "no master")
T.equal(out.xp_mode[1], M.XP_TEST, "the test pattern stays")
M.test(s)
step(1)
T.equal(out.pws_test, true, "TEST again: again")
M.mode(s, 1, M.SEL_MAP)
M.mode(s, 2, M.SEL_MAP)
step(0.2)
T.equal(out.pws_test, false, "another mode: over")
M.test(s)
step(1)
inp.on[1] = false
step(0.2)
T.equal(out.pws_test, false, "WXR off: over")
inp.on[1], inp.to_thrust = true, true
step(12.1)
M.test(s)
step(1)
T.equal(out.pws_test, true, "scanning for 12 s, TEST: the test")
inp.xp_ws = M.XP_WS_CAUTION
step(0.1)
T.equal(out.pws_test, false, "an actual alert ends the test (p.1224)")
T.equal(out.pws_alert, M.PWS_CAUTION, "the alert's caution")
T.equal(out.xp_mode[1], M.XP_MAP, "the test pattern gone: MAP as selected")
-- no PWS test in flight, nor on the 109
pws_fresh(false)
inp.on[1] = true
step(0.1)
M.test(s)
step(1)
T.equal(out.pws_test, false, "TEST in flight: the pattern only")
T.equal(out.xp_mode[1], M.XP_TEST, "the pattern")
s, inp = M.new(), M.inputs()
inp.on[1] = true
step(0.1)
M.test(s)
step(1)
T.equal(out.pws_test, false, "the 109: no PWS test (p.1222)")

T.done()
