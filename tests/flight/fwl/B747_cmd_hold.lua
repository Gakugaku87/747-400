-- B747 command hold for FlyWithLua NG+ (X-Plane 12): a command of the
-- aircraft held for as long as a scenario needs. Part of the 747-400
-- overhaul flight-test kit (docs/overhaul/TESTING.md). The master copy lives
-- in the aircraft repository at tests/flight/fwl/; copy it to
-- X-Plane 12/Resources/plugins/FlyWithLua/Scripts/ to use it.
-- (2026-12-19) The Web API holds a command 10 s at most (POST
-- /command/<id>/activate's duration: tests/flight/xp.ps1); s532's 40 s hold
-- of the Captain's R/T (the stuck microphone, FCOM p.715: 35 s) got HTTP 400.
-- These commands begin and end the held command (XPLMCommandBegin/End: the
-- aircraft's handler gets phase 0, phase 1 every frame, then phase 2):
--   FlyWithLua/B747_hold/<name>/begin   hold it (again while held: nothing)
--   FlyWithLua/B747_hold/<name>/end     let it go (not held: nothing)
-- <name>: capt_rt (the Captain's ACP R/T, laminar/B747/ap_L/ptt/sel_switch_up),
-- fo_rt (the F/O's, laminar/B747/ap_R/ptt/sel_switch_up), user_ptt (v2:
-- X-Plane's sim/operation/contact_atc_ptt, as the user's own PTT hardware
-- keys it: RADIO TRANSMIT, notes/ATA-23.md section 17). What is held is
-- let go when the script stops (the aircraft's unload, a reload of scripts).

local VERSION = "2"

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true) then
    logMsg("B747 command hold: not the 747-400, inactive")
    return
end

B747CH_HOLDS = {
    capt_rt = "laminar/B747/ap_L/ptt/sel_switch_up",
    fo_rt = "laminar/B747/ap_R/ptt/sel_switch_up",
    user_ptt = "sim/operation/contact_atc_ptt",
}
B747CH_held = {}

function B747CH_begin(name)
    if B747CH_held[name] then return end
    command_begin(B747CH_HOLDS[name])
    B747CH_held[name] = true
    logMsg("B747 command hold: holding " .. B747CH_HOLDS[name])
end

function B747CH_end(name)
    if not B747CH_held[name] then return end
    command_end(B747CH_HOLDS[name])
    B747CH_held[name] = nil
    logMsg("B747 command hold: let go " .. B747CH_HOLDS[name])
end

function B747CH_end_all()
    for name in pairs(B747CH_HOLDS) do B747CH_end(name) end
end

for name, cmd in pairs(B747CH_HOLDS) do
    create_command("FlyWithLua/B747_hold/" .. name .. "/begin", "B747 command hold: hold " .. cmd,
        "B747CH_begin('" .. name .. "')", "", "")
    create_command("FlyWithLua/B747_hold/" .. name .. "/end", "B747 command hold: let go " .. cmd,
        "B747CH_end('" .. name .. "')", "", "")
end
do_on_exit("B747CH_end_all()")

logMsg("B747 command hold v" .. VERSION .. " loaded")
