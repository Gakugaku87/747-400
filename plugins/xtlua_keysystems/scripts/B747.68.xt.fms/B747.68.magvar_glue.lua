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
none), and every element's read costs as much as the whole array's length
(2026-12-18, notes/ATA-34-61-FMC.md §215: XTLua 2.4.6's xpmtdatarefs.cpp,
XTGetDatavf, copies the array's list of elements twice a read, under the
lock X-Plane's frame takes too; the 16,380 reads in one frame took the FMS
module's frame 0.3 to 1.6 s at every load, Output/B747_hitches.txt's part
"magvar" 0.58, 0.60 and 0.58 s). So the grid is read MV_CHUNK elements a frame,
twice: the first pass asks XTLua for every element, the second keeps the
values fetched since (vmodel_ok still refuses a read of zeros). After
MAGVAR_TRIES reads that do not fit, the nearest VOR's for the flight.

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

local math = math  -- an upvalue: XTLua finds a global through init.lua's namespace_read (notes section 217)
local MAGVAR_S, MAGVAR_TRIES = 2, 10
local MV_STEP, MV_NLAT, MV_NLON = 2, 91, 180
local MV_N = MV_NLAT * MV_NLON
-- (2026-12-18) the grid's elements read a frame: about 4.5 ms at the 35 us a
-- read the hitch log showed (16,380 in 0.58 s; estimate), the two passes in
-- 256 frames
local MV_CHUNK = 128
local magvarAt, magvarTries, magvarModel = nil, 0, nil
-- a read of the grid under way: its pass (0 none, 1 asking, 2 keeping), the
-- next element, the values kept
local mvPass, mvNext, mvValues = 0, 0, nil

-- each frame (after_physics): at work every MAGVAR_S seconds, and every
-- frame while the grid is being read
function B747_magvar_update()
  if mvPass == 0 then
    if magvarAt and simDRTime >= magvarAt and simDRTime - magvarAt < MAGVAR_S then return end
    magvarAt = simDRTime
    if magvarModel then
      B747DR_fms_magvar_here = B747_navdb.model_variation(magvarModel, simDR_latitude, simDR_longitude)
      return
    end
    if magvarTries >= MAGVAR_TRIES or (B747DR_fms_magvar_ready or 0) < 0.5 then return end
    mvPass, mvNext, mvValues = 1, 0, {}
  end
  -- MV_CHUNK elements of the pass: the first only reads them (XTLua fetches
  -- them after this frame), the second keeps them as the model's table
  -- (B747.68.navdb.lua's M.vmodel: from 1)
  local grid, last = B747DR_fms_magvar_grid, math.min(mvNext + MV_CHUNK, MV_N) - 1
  if mvPass == 1 then
    for i = mvNext, last do local _ = grid[i] end
  else
    local v = mvValues
    for i = mvNext, last do v[i + 1] = grid[i] or 0 end
  end
  mvNext = last + 1
  if mvNext < MV_N then return end
  if mvPass == 1 then
    mvPass, mvNext = 2, 0
    return
  end
  local m = {step = MV_STEP, nlat = MV_NLAT, nlon = MV_NLON, v = mvValues}
  mvPass, mvValues = 0, nil
  magvarAt = simDRTime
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
