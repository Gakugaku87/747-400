-- The CMC's present leg faults (N19-CMC-02 stage 1; B747.68.cmc_model.lua,
-- docs/overhaul/notes/ATA-31-warning.md §21) in the FMS module: the FDEs
-- from the warning system's file (its tables: read once the .acf's path is
-- known), their state from the warning system's datarefs (another
-- plugin's: laminar/B747/CAS/warning_status, caution_status,
-- advisory_status as the systems raise them; a STATUS by
-- laminar/B747/CAS/status_nvm, the EIUs' shown or latched), a few each
-- frame (SCAN_N: the whole list in some 15 frames), the flight phase from
-- the PSEU's air/ground and the groundspeed, a new leg at liftoff.
-- B747.68.xt.fms.lua loads it after the pages (B744.fms.pages.cmc.lua
-- shows the list: B747_cmc_plf) and calls B747_cmc_update every frame and
-- B747_cmc_flight_start at a new flight.
dofile("B747.68.cmc_model.lua")
local math = math  -- an upvalue: XTLua finds a global through init.lua's namespace_read (notes section 217)
local CM = B747_cmc_model

B747DR_cmcg_warning = find_dataref("laminar/B747/CAS/warning_status")
B747DR_cmcg_caution = find_dataref("laminar/B747/CAS/caution_status")
B747DR_cmcg_advisory = find_dataref("laminar/B747/CAS/advisory_status")
B747DR_cmcg_status_nvm = find_dataref("laminar/B747/CAS/status_nvm")
B747DR_cmcg_pri_gnd = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
simDR_cmcg_groundspeed = find_dataref("sim/flightmodel/position/groundspeed")
simDR_cmcg_acf_path = find_dataref("sim/aircraft/view/acf_relative_path")
local WARNING_FILE = "plugins/xtlua/scripts/B747.87.xt.warning/B747.87.xt.warning.lua"
local SCAN_N = 40
local MS_TO_KT = 1.94384449

local cmcState = CM.new()
local cmcFdes = nil             -- the FDE list (CM.parse), once read
local cmcArr = {}               -- per FDE: its dataref (an array)
local cmcScan = 1
local cmcWasAir = nil
local cmcList = {}

local function text_of(v) return type(v) == "string" and (string.match(v, "^[^%z]*")) or "" end

-- the warning system's file in the aircraft's folder (the .acf's, relative
-- to X-Plane's folder, the scripts' working folder). XTLua gives a string
-- read the value fetched at the read before: the path is read until it
-- comes
local function load_fdes()
    local acf = text_of(simDR_cmcg_acf_path)
    if acf == "" then return end
    local folder = string.match(acf, "^(.*[/\\])") or ""
    local f = io.open(folder .. WARNING_FILE, "rb")
    local text = ""
    if f then
        text = f:read("*a") or ""
        f:close()
    end
    cmcFdes = CM.parse(text)
    local by_level = {WARNING = B747DR_cmcg_warning, CAUTION = B747DR_cmcg_caution,
        ADVISORY = B747DR_cmcg_advisory, STATUS = B747DR_cmcg_status_nvm}
    for k, fde in ipairs(cmcFdes) do cmcArr[k] = by_level[fde.level] end
end

-- every frame
function B747_cmc_update()
    if cmcFdes == nil then
        load_fdes()
        if cmcFdes == nil then return end
    end
    local air = B747DR_cmcg_pri_gnd < 0.5
    if air and cmcWasAir == false then CM.new_leg(cmcState) end
    cmcWasAir = air
    local n = #cmcFdes
    if n == 0 then return end
    local storable = CM.storable(air, simDR_cmcg_groundspeed * MS_TO_KT)
    for _ = 1, math.min(SCAN_N, n) do
        local fde = cmcFdes[cmcScan]
        CM.observe(cmcState, cmcScan, fde, cmcArr[cmcScan][fde.slot] > 0.5, storable)
        cmcScan = cmcScan % n + 1
    end
end

-- a new flight in the sim: none stored (the EIUs' NVM starts empty too:
-- B747.87.xt.warning.lua)
function B747_cmc_flight_start()
    cmcState = CM.new()
    cmcWasAir = nil
end

-- the PRESENT LEG FAULTS page's list (a table reused) and its length
function B747_cmc_plf()
    return CM.plf(cmcState, cmcList)
end
