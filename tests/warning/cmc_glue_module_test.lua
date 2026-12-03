-- Run from the repository root with LuaJIT: luajit tests/warning/cmc_glue_module_test.lua
-- (N19-CMC-02 stage 1) The CMC's record of the present leg's FDEs in the FMS
-- module as XTLua runs it (B747.68.cmc_glue.lua; tests/lib/xtlua.lua): the
-- warning system's tables read from its file once the .acf's path comes
-- (here the repository's root), the warning system's datarefs scanned a few
-- each frame, flight phase screening (in the air or above 50 kt: estimate),
-- a latchable STATUS shown on the ground, a new leg at liftoff, a new
-- flight; the PRESENT LEG FAULTS page's lines from it.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("cmc_glue_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new{types = {["xtlua/loadtoFMS"] = "string", ["sim/aircraft/view/acf_relative_path"] = "string"}}
local fms = rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},'
    .. '"PLANE":{"thrust_ref":"EPR","engines":"PW4056","model":"747-400"},'
    .. '"FMC":{"INIT":{"active":"","op_program":"TEST","drag_ff":"+0.0/-0.0"}}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:callout("flight_start")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local ns = fms.ns
local function plf()
    local list, n = ns.B747_cmc_plf()
    local names = {}
    for i = 1, n do names[i] = list[i].fde.name .. (list[i].active and "*" or "") end
    return table.concat(names, ",")
end
local CAUTION, STATUS_NVM = "laminar/B747/CAS/caution_status", "laminar/B747/CAS/status_nvm"

-- no .acf path yet: nothing read
frames(1)
T.equal(plf(), "", "no path: none")
rt:set("sim/aircraft/view/acf_relative_path", "./747-400_custom.acf")
-- on the ground, stopped: HYD PRESS SYS 1 (caution 40) not stored; DRIVE
-- DISC 1 (STATUS 25, latchable) shown by the EIUs: listed
rt:set(CAUTION, 40, 1)
rt:set(STATUS_NVM, 25, 2)
frames(1)
T.equal(plf(), "DRIVE DISC 1*", "on the ground: the latchable STATUS only (LH_MAN p.60)")
-- the takeoff roll at 60 kt: stored (estimate: above 50 kt)
rt:set("sim/flightmodel/position/groundspeed", 60 / 1.94384449)
frames(1)
T.equal(plf(), "DRIVE DISC 1*,HYD PRESS SYS 1*", "60 kt on the ground: HYD PRESS SYS 1 stored")
local page = ns.fmsPages.PLFAULTS:getPage(1, 1)
local small = ns.fmsPages.PLFAULTS:getSmallPage(1, 1)
T.equal(page[5], "HYD PRESS SYS 1         ", "the page: 2L HYD PRESS SYS 1")
T.equal(small[4], "*CAUTION: 29 11 29 00   ", "above it: *, the type and code")
rt:set(CAUTION, 40, 0)
frames(1)
T.equal(plf(), "DRIVE DISC 1*,HYD PRESS SYS 1", "gone: still listed, without *")
-- liftoff: a new leg; the latched STATUS again, HYD PRESS SYS 1 not
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
frames(1)
T.equal(plf(), "DRIVE DISC 1*", "liftoff: a new leg")
rt:set("laminar/B747/CAS/advisory_status", 4, 1)
frames(1)
T.equal(plf(), "DRIVE DISC 1*,ALT ALERT SYS*", "in the air: an advisory stored")
-- a new flight: none
rt:set("laminar/B747/CAS/advisory_status", 4, 0)
rt:set(STATUS_NVM, 25, 0)
rt:callout("flight_start")
frames(1)
T.equal(plf(), "", "a new flight: none")
T.done()
