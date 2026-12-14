--[[
(2026-12-15, the user's 「磁気偏差から始める」; notes/ATA-34-61-FMC.md §201)
The FMC's magnetic variation model for the FMS module (B747.68.xt.fms.lua
loads this file): X-Plane's variation on the FMS bridge's 2-degree grid of
the whole earth (plugins/b747_fms_bridge/src/magvar.c), read once the bridge
has built it, checked against X-Plane's own variation at the airplane inside
the MAGVAR area (B747.68.navdb.lua's vmodel_ok; outside it only its values),
then B747.68.navdb.lua's variation at every
point: the LEGS pages' courses, the procedures' magnetic courses as true
(B747.68.path_model.lua's true_of, after a leg's recommended navaid's own),
FIX INFO's radials, POS INIT's, the PPOS hold's course, the ATC uploads'.
Until then, and without the bridge, the nearest VOR's as before. The NDs
(the VOR radials from the airplane's variation: FCOM p.1304) and ALTN NAV
(the IRU's variation at the present position: FCOM p.1422) keep X-Plane's at
the airplane.

XTLua gives a read the value fetched at the read before it (the first
none): the grid read at one check fits at a later one (vmodel_ok refuses a
read of zeros). After MAGVAR_TRIES reads that do not fit, the nearest VOR's
for the flight.

  laminar/B747/fms/magvar/state  0 waiting for the bridge's grid, 1 in use,
      -1 given up (its reads did not fit)
  laminar/B747/fms/magvar/here   the model's variation at the airplane,
      degrees east, every MAGVAR_S seconds once in use (X-Plane's
      sim/flightmodel/position/magnetic_variation is west positive: about
      minus it)
]]
B747DR_fms_magvar_ready = find_dataref("laminar/B747/fms/magvar/ready")
B747DR_fms_magvar_grid = find_dataref("laminar/B747/fms/magvar/grid")
B747DR_fms_magvar_state = deferred_dataref("laminar/B747/fms/magvar/state", "number")
B747DR_fms_magvar_here = deferred_dataref("laminar/B747/fms/magvar/here", "number")

local MAGVAR_S, MAGVAR_TRIES = 2, 10
local MV_STEP, MV_NLAT, MV_NLON = 2, 91, 180
local magvarAt, magvarTries, magvarModel = nil, 0, nil

-- the bridge's grid as the model's table (B747.68.navdb.lua's M.vmodel)
local function magvar_read()
  local v = {}
  for i = 0, MV_NLAT * MV_NLON - 1 do v[i + 1] = B747DR_fms_magvar_grid[i] or 0 end
  return {step = MV_STEP, nlat = MV_NLAT, nlon = MV_NLON, v = v}
end

-- each frame (after_physics), at work every MAGVAR_S seconds
function B747_magvar_update()
  if magvarAt and simDRTime >= magvarAt and simDRTime - magvarAt < MAGVAR_S then return end
  magvarAt = simDRTime
  if magvarModel then
    B747DR_fms_magvar_here = B747_navdb.model_variation(magvarModel, simDR_latitude, simDR_longitude)
    return
  end
  if magvarTries >= MAGVAR_TRIES or (B747DR_fms_magvar_ready or 0) < 0.5 then return end
  local m = magvar_read()
  -- X-Plane's variation to compare only inside the MAGVAR area (the model
  -- unused outside it, the grid's error large near the magnetic poles)
  local west = B747_navdb.in_magvar_area(simDR_latitude, simDR_longitude) and simDR_variation or nil
  if B747_navdb.vmodel_ok(m, simDR_latitude, simDR_longitude, west) then
    magvarModel = m
    B747_navdb.set_vmodel(m)
    B747DR_fms_magvar_state = 1
    B747DR_fms_magvar_here = B747_navdb.model_variation(m, simDR_latitude, simDR_longitude)
  else
    magvarTries = magvarTries + 1
    if magvarTries >= MAGVAR_TRIES then B747DR_fms_magvar_state = -1 end
  end
end
