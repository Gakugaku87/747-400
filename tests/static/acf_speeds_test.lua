-- Run from the repository root with LuaJIT: luajit tests/static/acf_speeds_test.lua
-- (2026-12-04, N19-ACF-01) The custom acf's speed limits, which X-Plane
-- itself uses (not the 747's PFD, OVERSPEED nor AFDS: those are the plugins'
-- Vmo/Mmo, FCOM p.969, p.1557). X-Plane's uses (Plane Maker Manual, "Setting
-- V-Speeds and G Limits" and "Gear Warnings"; DataRefs.txt): not in the
-- flight model; Vne the airframe's failure at about 25 % over it (only with
-- X-Plane's "Remove flying surfaces when over speed or over G limits") and
-- over_vne; Vle the gear's extend and retract protection (_gear_extend_protect,
-- _gear_retract_protect) and over_vle; the generic airspeed indicators' arcs
-- (none on this panel). X-Plane's own alert sounds are off
-- (DISABLE_LEGACY_ALERT_SOUNDS), its autopilot is not used.
--   * _Vne_kts 365 (was 399): VMO 365 KCAS (TCDS_747 p.12; FCOM p.969)
--   * _Mmo 0.92: MMO (TCDS_747 p.12)
--   * _Vle_kts stays 270: X-Plane has one gear speed, used by its protection
--     of the gear's operation; FCOM p.429's EXTEND and RETRACT 270K-.82M
--     (EXTENDED 320K-.82M is the PFD's, B747.60.xt.fltInst02.lua)
--   * _Vno_kts stays 347: no Vno in the 747's sources (transport category:
--     VMO/MMO only); the generic airspeed arcs only
local T = dofile("tests/lib/check.lua")("acf_speeds")

local function acf_values(path)
    local f = assert(io.open(path, "rb"))
    local t = {}
    for line in f:lines() do
        local k, v = line:match("^P acf/(_[%w_]+) ([%-%d%.Ee+]+)\r?$")
        if k then t[k] = tonumber(v) end
    end
    f:close()
    return t
end

local acf = acf_values("747-400_custom.acf")
T.near(acf._Vne_kts, 365, 1e-6, "custom acf _Vne_kts 365 (VMO: TCDS_747 p.12, FCOM p.969; was 399)")
T.near(acf._Mmo, 0.92, 1e-6, "custom acf _Mmo 0.92 (MMO: TCDS_747 p.12)")
T.near(acf._Vle_kts, 270, 1e-6, "custom acf _Vle_kts 270 (X-Plane's gear protection: FCOM p.429 EXTEND/RETRACT 270K)")
T.equal(acf._gear_extend_protect, 1, "  X-Plane's gear extend protection on (it reads _Vle_kts)")
T.equal(acf._gear_retract_protect, 1, "  X-Plane's gear retract protection on (it reads _Vle_kts)")
T.near(acf._Vno_kts, 347, 1e-6, "custom acf _Vno_kts 347 kept (no Vno in the sources)")
T.check(acf._Vno_kts <= acf._Vne_kts, "  Vno not over Vne")
-- Vne in X-Plane's trim schedule (acf_stab_delinc_to_Vne: _stab_with_Vind,
-- estimate of the name) is off: Vne does not move the stabilizer
T.near(acf._stab_with_Vind, 0, 1e-9, "custom acf _stab_with_Vind 0 (no automatic trim with the speed towards Vne)")

-- the stock acf is not changed (CLAUDE.md)
local stock = acf_values("747-400.acf")
T.near(stock._Vne_kts, 399, 1e-6, "the stock acf keeps its _Vne_kts 399")
T.done()
