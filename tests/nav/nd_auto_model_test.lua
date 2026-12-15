-- Run from the repository root with LuaJIT: luajit tests/nav/nd_auto_model_test.lua
-- The NDs' TERR and WXR selections (plugins/xtlua/scripts/B747.34.xt.nav/
-- B747.34.nd_auto_model.lua; 2026-12-15, GAP NAV-62, notes/ATA-34.md §31)
-- without X-Plane: one of them on an ND (FCOM p.1540, p.1572; ATA34_2
-- p.210), the automatic selection for a new look-ahead terrain or PWS alert
-- (p.1542, p.1544, p.1585) and its inhibit by the immediate windshear
-- (p.1583).
local T = dofile("tests/lib/check.lua")("nd_auto_model")
local M = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.nd_auto_model.lua")

local s, inp, out
-- a frame: the selections read back as the model left them (the glue
-- writes them), the pushes and alerts given
local function frame(f)
    for i = 1, 2 do inp.terr[i], inp.wxr[i] = out.terr[i], out.wxr[i] end
    inp.ta_new, inp.pws_new, inp.ws = false, false, false
    if f then f() end
    out = M.update(s, inp)
end
local function fresh(terr1, wxr1, terr2, wxr2)
    s, inp = M.new(), M.inputs()
    out = {terr = {terr1, terr2}, wxr = {wxr1, wxr2}}
    frame()
end

-- one of them on an ND
fresh(false, true, false, false)
T.equal(out.wxr[1], true, "the Captain's WXR")
frame(function() inp.terr[1] = true end)
T.equal(out.terr[1], true, "TERR pushed: TERR (FCOM p.1540)")
T.equal(out.wxr[1], false, "its WXR deselected")
frame(function() inp.wxr[1] = true end)
T.equal(out.wxr[1], true, "WXR pushed: WXR")
T.equal(out.terr[1], false, "its TERR deselected (ATA34_2 p.210)")
frame(function() inp.terr[2] = true end)
T.equal(out.terr[2], true, "the F/O's TERR")
T.equal(out.wxr[1], true, "the Captain's WXR stays (one ND each: p.1572)")
fresh(true, true, false, false)
T.equal(out.terr[1], true, "both on at a start: TERR kept (estimate)")
T.equal(out.wxr[1], false, "WXR off")

-- a new look-ahead terrain alert
fresh(false, true, false, true)
frame(function() inp.ta_new = true end)
T.equal(out.terr[1], true, "TERR on neither ND: TERR on the Captain's (p.1542, p.1585)")
T.equal(out.terr[2], true, "and the F/O's (armed there in another mode)")
T.equal(out.wxr[1], false, "the WXR it replaces")
T.equal(out.wxr[2], false, "both sides")
frame()
frame()
T.equal(out.terr[1], true, "selected: it stays after the alert (p.1585)")
frame(function() inp.wxr[2] = true end)
T.equal(out.terr[2], false, "WXR pushed before the mode: TERR disarmed (p.1585)")
T.equal(out.wxr[2], true, "WXR")
fresh(true, false, false, true)
frame(function() inp.ta_new = true end)
T.equal(out.terr[2], false, "TERR on the Captain's ND already: the F/O's not changed (p.1542)")
T.equal(out.wxr[2], true, "its WXR stays")
fresh(false, false, false, false)
frame(function() inp.ta_new, inp.ws = true, true end)
T.equal(out.terr[1], false, "with the immediate windshear: no automatic display (p.1583)")

-- a new PWS alert
fresh(false, false, false, false)
frame(function() inp.pws_new = true end)
T.equal(out.wxr[1], true, "WXR on neither ND: WXR on the Captain's (p.1544, p.1585)")
T.equal(out.wxr[2], true, "and the F/O's")
frame()
T.equal(out.wxr[1], true, "it stays after the alert")
fresh(true, false, false, true)
frame(function() inp.pws_new = true end)
T.equal(out.wxr[1], true, "WXR on the F/O's ND, TERR on the Captain's: the returns replace the terrain (p.1544)")
T.equal(out.terr[1], false, "TERR off there")
fresh(false, false, false, true)
frame(function() inp.pws_new = true end)
T.equal(out.wxr[1], false, "WXR on the F/O's ND already, nothing on the Captain's: not changed")
fresh(true, false, true, false)
frame(function() inp.ta_new, inp.pws_new = true, true end)
T.equal(out.wxr[1], true, "a terrain and a PWS alert at once: the radar's (estimate)")
T.equal(out.terr[1], false, "TERR off")
fresh(false, false, false, false)
frame(function() inp.pws_new, inp.ws = true, true end)
T.equal(out.wxr[1], false, "with the immediate windshear: no automatic display (p.1583)")

-- a new alert: its level rising (estimate)
T.equal(M.rising(0, 1), true, "none to caution: new")
T.equal(M.rising(1, 2), true, "caution to warning: new")
T.equal(M.rising(2, 1), false, "warning to caution: not new")
T.equal(M.rising(1, 1), false, "the same: not new")
T.equal(M.rising(nil, 0), false, "none: not new")

T.done()
