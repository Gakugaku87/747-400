-- Run from the repository root with LuaJIT: luajit tests/fms/alertness_inputs_test.lua
-- (2026-12-19, WARN-20) the switch actions the FMC's crew alertness monitor
-- watches (FCOM p.1559: the MCP, the EFIS and EICAS control panels; notes/
-- ATA-31-warning.md §25), counted by the modules handling them into
-- laminar/B747/fms/crew_action (XTLua takes one handler a command in a
-- plugin): the MCP's buttons and knobs (B747.70: 1,000,000 and its count),
-- the EFIS control panels and the display select panel (B747.60:
-- 2,000,000, its VOR/ADF switches X-Plane's commands), the MCP's F/D and
-- A/T ARM switches (B747.01: 3,000,000); not
-- the others (the control wheels' A/P disengage, the source selectors, the
-- heading reference switch). The CDU keys and the VHF/HF keying:
-- alertness_glue_test.lua, tests/com/acp_module_test.lua.
local T = dofile("tests/lib/check.lua")("alertness_inputs")
local xtlua = dofile("tests/lib/xtlua.lua")
local CREW = "laminar/B747/fms/crew_action"

local function runtime(path)
    local rt = xtlua.new()
    rt:load(path)
    rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
    rt:set("sim/operation/prefs/startup_running", 1)
    rt:callout("flight_start")
    for _ = 1, 10 do rt:frame(1 / 30) end
    rt:set(CREW, 0)
    return rt
end
local function push(rt, name)
    rt:command(name)
    rt:frame(1 / 30)
    return rt:get(CREW)
end
local function within(v, base) return v > base and v < base + 1000000 end

-- the MCP (B747.70)
do
    local rt = runtime("plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.xt.autopilot.lua")
    local a = push(rt, "laminar/B747/autopilot/button_switch/LNAV")
    T.check(within(a, 1000000), "MCP LNAV: crew_action 1,000,000 and a count")
    local b = push(rt, "laminar/B747/autopilot/button_switch/vs_mode")
    T.check(within(b, 1000000) and b ~= a, "MCP V/S: changed again")
    local c = push(rt, "sim/autopilot/heading_up")
    T.check(within(c, 1000000) and c ~= b, "MCP heading knob (X-Plane's command, replaced): changed")
    local d = push(rt, "sim/autopilot/altitude_down")
    T.check(within(d, 1000000) and d ~= c, "MCP altitude knob: changed")
    local e = push(rt, "laminar/B747/button_switch/press_altitude")
    T.check(within(e, 1000000) and e ~= d, "MCP altitude knob pushed: changed")
    local f = push(rt, "laminar/B747/autopilot/button_switch/yoke_disengage_capt")
    T.equal(f, e, "the control wheel's A/P disengage: not the MCP, unchanged")
    local g = push(rt, "laminar/B747/autopilot/button_switch/autothrottle_disco_L")
    T.equal(g, e, "the thrust lever's A/T disconnect: unchanged")
end

-- the EFIS control panels and the display select panel (B747.60)
do
    local rt = runtime("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.xt.fltInst.lua")
    local a = push(rt, "laminar/B747/nd/wxr/capt/switch")
    T.check(within(a, 2000000), "EFIS WXR: crew_action 2,000,000 and a count")
    local b = push(rt, "laminar/B747/nd/range/fo/sel_dial_up")
    T.check(within(b, 2000000) and b ~= a, "the F/O's EFIS range: changed")
    local c = push(rt, "laminar/B747/efis/baro_set/capt/sel_dial_up")
    T.check(within(c, 2000000) and c ~= b, "EFIS baro knob: changed")
    local d = push(rt, "laminar/B747/dsp/eng_switch")
    T.check(within(d, 2000000) and d ~= c, "the display select panel's ENG: changed")
    local e = push(rt, "laminar/B747/flt_inst/nav_src/capt/sel_dial_up")
    T.equal(e, d, "the NAV source selector: not watched, unchanged")
    local f = push(rt, "sim/instruments/EFIS_1_pilot_sel_up")
    T.check(within(f, 2000000) and f ~= e, "the EFIS VOR/ADF L switch (X-Plane's command, replaced): changed")
    local g = push(rt, "sim/instruments/EFIS_2_copilot_sel_dn")
    T.check(within(g, 2000000) and g ~= f, "the F/O's VOR/ADF R switch: changed")
end

-- the MCP's F/D and A/T ARM switches (B747.01, the other XTLua plugin)
do
    local rt = runtime("plugins/xtlua/scripts/B747.01.xt.manipulators/B747.01.xt.manipulators.lua")
    local a = push(rt, "laminar/B747/toggle_switch/flight_dir_L")
    T.check(within(a, 3000000), "F/D L: crew_action 3,000,000 and a count")
    local b = push(rt, "laminar/B747/toggle_switch/autothrottle")
    T.check(within(b, 3000000) and b ~= a, "A/T ARM: changed")
    local c = push(rt, "laminar/B747/toggle_switch/heading_ref")
    T.equal(c, b, "the heading reference switch: not on the MCP, unchanged")
end
T.done()
