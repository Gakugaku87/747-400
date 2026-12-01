-- The alternate navigation's pages (6-1/6-2 step 11e; notes/ATA-34-61-FMC.md
-- §102): with no FMC to connect to (the MENU page without <FMC: FCOM
-- p.1275), the LEGS key shows the CDU's own ACT IRS LEGS (step 11e1: FCOM
-- p.1421-1424; FMSPG p.248-249; ATA34_2 p.589): the CDU's copy of the
-- active route (B747.68.altn_nav_model.lua, the FMS's B747_fms_altn) five
-- waypoints a page, each one's course (the active leg's by the heading
-- reference, M or T; the others T) and distance from the one before (none
-- for the active leg) in small font, its identifier and coordinates; the
-- entries and DELETE on 1L-5L, MOD IRS LEGS with <ERASE at 6L, EXEC.
local AN = B747_altn_nav_model
local BLANK = "                        "
local DISC_TITLE = "-- ROUTE DISCONTINUITY -"
local function pad(s) return string.sub(s .. BLANK, 1, 24) end
local function leg_index(pgNo, k) return (pgNo - 1) * AN.ROWS + k end

local function num_pages(s)
  return math.max(1, math.ceil((#AN.shown(s).legs + 1) / AN.ROWS))
end

-- the course in the CDU's form: the active leg's magnetic (the IRU's
-- variation: X-Plane's) unless the heading reference is TRUE, the others
-- true (FCOM p.1422-1423; FMSPG p.249)
local function crs_text(crs, active)
  if not crs then return "---`" end
  local c, ref = crs, "T"
  if active and B747DR_fms_hdg_ref_true <= 0.5 then
    c, ref = (crs + simDR_variation) % 360, "M"
  end
  local n = math.floor(c + 0.5) % 360
  return string.format("%03d`%s", n == 0 and 360 or n, ref)
end

-- (2026-12-01, MOD audit group 6) a latitude or longitude as the IRS
-- pages show it: degrees and whole minutes large, the minutes' tenth small
-- after them, no point ("N39`13" and a small 9: FCOM p.1423's and p.1425's
-- figures, FMSPG p.248, p.249). The large text with the tenth's place
-- blank, the small with the tenth alone
local function dms_parts(value, isLat)
  local s = toDMS(value, isLat)
  local big = s:sub(1, -3)
  return big .. " ", string.rep(" ", #big) .. s:sub(-1)
end
-- the coordinates' large and small texts: the latitude, a space, the
-- longitude (16 characters)
local function coord_parts(lat, lon)
  local aL, aS = dms_parts(lat, true)
  local oL, oS = dms_parts(lon, false)
  return aL .. " " .. oL, aS .. " " .. oS
end
-- a waypoint's line: its identifier and coordinates in columns 9-24 (FCOM
-- p.1423: "ENO     N39`139 W075`310", the tenths small); the large and the
-- small lines. Before, "N35`30.0 E140`30.0" right-aligned, all large. A
-- longer identifier than 8 characters cut (none in the route: estimate)
local function wpt_line(ident, lat, lon)
  local cL, cS = coord_parts(lat, lon)
  return string.format("%-8s", string.sub(ident, 1, 8)) .. cL, string.rep(" ", 8) .. cS
end

local function title(s)
  local t = (s.mod and "MOD" or "ACT") .. " IRS LEGS"
  return pad(string.rep(" ", math.floor((24 - #t) / 2)) .. t)
end

fmsPages["IRSLEGS"] = createPage("IRSLEGS")
fmsPages["IRSLEGS"].getNumPages = function(self, fmsID)
  return num_pages(B747_fms_altn(fmsID or "fmsL"))
end
fmsPages["IRSLEGS"].getPage = function(self, pgNo, fmsID)
  local s = B747_fms_altn(fmsID)
  local r = AN.shown(s)
  local first = leg_index(pgNo, 1)
  local rows = AN.rows(s, first, AN.ROWS)
  local lines = {title(s)}
  for k = 1, AN.ROWS do
    local i = first + k - 1
    local row = rows[k]
    lines[#lines + 1] = BLANK
    if row and row.disc then
      lines[#lines + 1] = pad("*****")
    elseif row then
      lines[#lines + 1] = (wpt_line(row.ident, row.lat, row.lon))
    elseif i == #r.legs + 1 then
      lines[#lines + 1] = pad("-----")
    else
      lines[#lines + 1] = BLANK
    end
  end
  lines[12] = s.mod and BLANK or "------------------------"
  lines[13] = s.mod and pad("<ERASE") or BLANK
  return lines
end
fmsPages["IRSLEGS"].getSmallPage = function(self, pgNo, fmsID)
  local s = B747_fms_altn(fmsID)
  local r = AN.shown(s)
  local first = leg_index(pgNo, 1)
  local rows = AN.rows(s, first, AN.ROWS)
  -- (2026-12-01, MOD audit group 6) no page number (FCOM p.1423's and
  -- FMSPG p.248's ACT IRS LEGS); before, 1/1 and on. NEXT and PREV PAGE
  -- still turn the pages
  local lines = {BLANK}
  for k = 1, AN.ROWS do
    local i = first + k - 1
    local row = rows[k]
    local prev = r.legs[i - 1]
    local t = BLANK
    if row and row.disc then
      t = " THEN"
    elseif row and prev and prev.disc then
      t = DISC_TITLE
    elseif row then
      local dist = row.dist and string.format("%dNM", math.floor(row.dist + 0.5)) or ""
      t = pad(string.format(" %-7s%6s", crs_text(row.crs, i == 1), dist))
    end
    lines[#lines + 1] = pad(t)
    local _, cS = nil, BLANK
    if row and not row.disc then _, cS = wpt_line(row.ident, row.lat, row.lon) end
    lines[#lines + 1] = cS
  end
  lines[12] = BLANK
  lines[13] = BLANK
  return lines
end
fmsFunctionsDefs["IRSLEGS"] = {}
for k = 1, AN.ROWS do fmsFunctionsDefs["IRSLEGS"]["L" .. k] = {"altnlegsfix", tostring(k)} end
fmsFunctionsDefs["IRSLEGS"]["L6"] = {"altnerase", ""}

-- the airplane's position by the CDU's own IRU (nil without one)
local function irs_pos(fmsO) return B747_fms_altn_pos(fmsO.id) end

function fmsFunctions.altnlegsfix(fmsO, value)
  local s = B747_fms_altn(fmsO.id)
  local i = leg_index(fmsO.pgNo, tonumber(value))
  local l = AN.shown(s).legs[i]
  local sp = fmsO["scratchpad"]
  if sp == "" then
    if l and l.ident then fmsO["scratchpad"] = l.ident end
    return
  end
  local err
  if sp == "DELETE" then
    err = AN.delete(s, i)
  else
    err = AN.enter(s, i, sp, B747_route_model.parse_latlon(sp), irs_pos(fmsO))
  end
  if err then fmsO["notify"] = err return end
  fmsO["scratchpad"] = ""
end
function fmsFunctions.altnerase(fmsO, value)
  local s = B747_fms_altn(fmsO.id)
  if s.mod then AN.erase(s) end
end

-- IRS PROGRESS (step 11e2; FCOM p.1425-1426; FMSPG p.250-251): LAST and
-- its crossing altitude; TO, NEXT and DEST (MOD, ENROUTE WPT, DIR TO
-- ALTERNATE) with their distance and time to go at the IRU's ground speed
-- (blank without it); the CDU's IRU's position and ground speed; XTK
-- ERROR, DTK and TK by the heading reference (TK X-Plane's ground track:
-- the F/O's for the right CDU, estimate). 4L takes an alternate, gone
-- when the page is left
local function ttg_text(d, gs)
  if not d or not gs or gs < 1 then return "" end
  local m = math.floor(d / gs * 60 + 0.5)
  return string.format("%02d:%02d", math.floor(m / 60), m % 60)
end
-- a true course by the heading reference: its degrees ("250`") and M or T
local function ref_crs(c)
  if not c then return "", "" end
  local ref = "T"
  if B747DR_fms_hdg_ref_true <= 0.5 then c, ref = (c + simDR_variation) % 360, "M" end
  local n = math.floor(c + 0.5) % 360
  return string.format("%03d`", n == 0 and 360 or n), ref
end
local function trans_alt() return tonumber(fmsModules["data"]["transalt"]) or 18000 end
-- (2026-12-01, MOD audit group 6) the columns and fonts of FCOM p.1425's
-- figure (FMSPG p.249 the same):
--  - LAST in small font, its ALT right-aligned to column 14 ("CYN
--    FL240"); before, large and to 16;
--  - TO, NEXT, DEST: DTG right-aligned to column 13, NM small at 14-15,
--    TTG to 24 ("ENO        81NM    00:16"; the labels " TO       DTG
--    TTG" and " LAST     ALT"); before, DTG with a large NM to 16;
--  - the position: the minutes' tenths small, no point ("N45`372
--    W119`185", the latitude in 1-7, the longitude in 9-16), GS to 22
--    with KT small; before, "N45`37.2 W119`18.5" and KT large;
--  - XTK ERROR's NM small; DTK's degrees in 13-16 with its M or T small
--    at 17, TK's in 20-23 with its M or T small at 24; before, all large
--    and DTK one column left.
-- The large and the small lines (prog_lines); the page's own state (the
-- alternate's) in getPage
local function dtg_row(ident, dtg, gs)
  local d = dtg and tostring(math.floor(dtg + 0.5)) or ""
  return string.format("%-7s%6s  %9s", ident or "", d, ttg_text(dtg, gs)),
    dtg and (string.rep(" ", 13) .. "NM" .. string.rep(" ", 9)) or BLANK
end
local function prog_lines(s, fmsID)
  local pos = B747_fms_altn_pos(fmsID)
  local gs = pos and pos.gs or nil
  local p = AN.progress(s, pos)
  local L, S = {}, {}
  for n = 1, 13 do L[n], S[n] = BLANK, BLANK end
  L[1] = pad("      IRS PROGRESS")
  local alt = s.last_alt and B747_cdu_model.format_alt(math.floor(s.last_alt + 0.5), trans_alt()) or ""
  S[2] = pad(" LAST     ALT")
  S[3] = pad(string.format("%-7s%7s", s.last and s.last.ident or "", alt))
  S[4] = " TO       DTG        TTG"
  if p.to then L[5], S[5] = dtg_row(p.to.ident, p.to.dtg, gs) end
  S[6] = pad(" NEXT")
  if p.next then L[7], S[7] = dtg_row(p.next.ident, p.next.dtg, gs) end
  S[8] = pad(" " .. (p.dest and p.dest.title or "DEST"))
  if p.dest then L[9], S[9] = dtg_row(p.dest.ident, p.dest.dtg, gs) end
  local h = " IRS " .. B747_fms_altn_iru(fmsID)
  S[10] = h .. string.rep(" ", 24 - #h - 2) .. "GS"
  if pos then
    local cL, cS = coord_parts(pos.lat, pos.lon)
    L[11] = cL .. string.format("%6d  ", math.floor(gs + 0.5))
    S[11] = cS .. string.rep(" ", 6) .. "KT"
  end
  S[12] = string.format("%-10s%6s%8s", " XTK ERROR", "DTK", "TK")
  local xtk = p.xtk and string.format("%s %.1f", p.xtk < 0 and "L" or "R", math.abs(p.xtk)) or ""
  local tk = B747_fms_altn_track(fmsID)
  if tk and B747DR_fms_hdg_ref_true > 0.5 then tk = (tk - simDR_variation) % 360 end
  local tkDeg, tkRef = "", ""
  if tk and pos then
    local n = math.floor(tk + 0.5) % 360
    tkDeg, tkRef = string.format("%03d`", n == 0 and 360 or n), B747DR_fms_hdg_ref_true > 0.5 and "T" or "M"
  end
  local dtkDeg, dtkRef = ref_crs(p.dtk)
  L[13] = string.format("%-12s%4s   %4s ", xtk, dtkDeg, tkDeg)
  S[13] = string.format("%-12s", xtk ~= "" and (string.rep(" ", #xtk) .. "NM") or "")
    .. string.format("    %1s      %1s", dtkRef, tkRef)
  return L, S
end

fmsPages["IRSPROG"] = createPage("IRSPROG")
fmsPages["IRSPROG"].getNumPages = function(self) return 1 end
fmsPages["IRSPROG"].getPage = function(self, pgNo, fmsID)
  local s = B747_fms_altn(fmsID)
  -- the page left since its last drawing (not drawn the frame before):
  -- its alternate gone (FMSPG p.251)
  local f = B747_fms_frame_no()
  if s.prog_f and f - s.prog_f > 1 then s.alt = nil end
  s.prog_f = f
  return (prog_lines(s, fmsID))
end
fmsPages["IRSPROG"].getSmallPage = function(self, pgNo, fmsID)
  local _, S = prog_lines(B747_fms_altn(fmsID), fmsID)
  return S
end
fmsFunctionsDefs["IRSPROG"] = {}
fmsFunctionsDefs["IRSPROG"]["L4"] = {"altnprogdest", ""}
function fmsFunctions.altnprogdest(fmsO, value)
  local s = B747_fms_altn(fmsO.id)
  local sp = fmsO["scratchpad"]
  if sp == "" then return end
  if sp == "DELETE" then fmsO["notify"] = AN.INVALID_DELETE return end
  local err = AN.set_alternate(s, sp, B747_route_model.parse_latlon(sp))
  if err then fmsO["notify"] = err return end
  fmsO["scratchpad"] = ""
end

-- ALTN NAV RADIO (step 11e3; FCOM p.1427-1428; FMSPG p.252-254; ATA34_2
-- p.592; B747.68.altn_radio_model.lua through the FMS's
-- B747_fms_altn_radio): VOR with M, CRS, ADF with ANT or BFO (the three
-- blank on the centre CDU), ILS-MLS frequency/course or PARK, PRESELECT
-- 6L and 6R; an entry tunes the CDU's side at once (B747_fms_altn_tune)
local AR = B747_altn_radio_model
local TM = B747_tune_model
fmsPages["ALTNRAD"] = createPage("ALTNRAD")
fmsPages["ALTNRAD"].getNumPages = function(self) return 1 end
fmsPages["ALTNRAD"].getPage = function(self, pgNo, fmsID)
  local s = B747_fms_altn_radio(fmsID)
  local side = B747_fms_altn_side(fmsID) ~= nil
  local lines = {pad("     ALTN NAV RADIO"), BLANK}
  lines[3] = side and pad(s.vor.freq and TM.freq_text(s.vor.freq) or "------") or BLANK
  lines[4] = BLANK
  lines[5] = side and pad(s.vor.crs and string.format("%03d", s.vor.crs) or "---") or BLANK
  lines[6] = BLANK
  lines[7] = side and pad(s.adf.khz and TM.adf_text(s.adf.khz) or "------") or BLANK
  lines[8] = BLANK
  lines[9] = pad(s.ils.freq and TM.ils_text({freq = s.ils.freq, crs = s.ils.crs or 0}) or "PARK")
  lines[10], lines[11], lines[12] = BLANK, BLANK, BLANK
  local p1, p2 = s.pre[1] or "------", s.pre[2] or "------"
  lines[13] = p1 .. string.rep(" ", math.max(1, 24 - #p1 - #p2)) .. p2
  return lines
end
fmsPages["ALTNRAD"].getSmallPage = function(self, pgNo, fmsID)
  local s = B747_fms_altn_radio(fmsID)
  local side = B747_fms_altn_side(fmsID) ~= nil
  local lines = {BLANK}
  lines[2] = side and pad(" VOR") or BLANK
  -- the VOR's M after its frequency (FCOM p.1427's figure)
  lines[3] = (side and s.vor.freq) and pad(string.rep(" ", #TM.freq_text(s.vor.freq)) .. "M") or BLANK
  lines[4] = side and pad(" CRS") or BLANK
  lines[5] = BLANK
  lines[6] = side and pad(" ADF") or BLANK
  local mode = s.adf.mode ~= "ADF" and s.adf.mode or ""
  lines[7] = (side and s.adf.khz) and pad(string.rep(" ", #TM.adf_text(s.adf.khz)) .. mode) or BLANK
  lines[8] = pad(" ILS-MLS")
  lines[9], lines[10], lines[11] = BLANK, BLANK, BLANK
  lines[12] = pad("       PRESELECT")
  lines[13] = BLANK
  return lines
end
fmsFunctionsDefs["ALTNRAD"] = {}
fmsFunctionsDefs["ALTNRAD"]["L1"] = {"altnrad", "vor"}
fmsFunctionsDefs["ALTNRAD"]["L2"] = {"altnrad", "crs"}
fmsFunctionsDefs["ALTNRAD"]["L3"] = {"altnrad", "adf"}
fmsFunctionsDefs["ALTNRAD"]["L4"] = {"altnrad", "ils"}
fmsFunctionsDefs["ALTNRAD"]["L6"] = {"altnradpre", "1"}
fmsFunctionsDefs["ALTNRAD"]["R6"] = {"altnradpre", "2"}
-- the VOR, CRS and ADF lines: the left and right CDUs only
local SIDE_ONLY = {vor = true, crs = true, adf = true}
function fmsFunctions.altnrad(fmsO, value)
  local sp = fmsO["scratchpad"]
  if sp == "" then return end
  if SIDE_ONLY[value] and not B747_fms_altn_side(fmsO.id) then fmsO["notify"] = AR.INVALID return end
  local s = B747_fms_altn_radio(fmsO.id)
  local err = AR[value](s, sp, value == "ils" and B747_fms_altn_rwy_crs() or nil)
  if err then fmsO["notify"] = err return end
  fmsO["scratchpad"] = ""
  B747_fms_altn_tune(fmsO.id)
end
-- PRESELECT: an entry kept; with an empty scratchpad down-selected into it
function fmsFunctions.altnradpre(fmsO, value)
  local k = tonumber(value)
  local s = B747_fms_altn_radio(fmsO.id)
  local sp = fmsO["scratchpad"]
  if sp == "" then
    if s.pre[k] then fmsO["scratchpad"] = s.pre[k] end
    return
  end
  local err = AR.preselect(s, k, sp)
  if err then fmsO["notify"] = err return end
  fmsO["scratchpad"] = ""
end

-- the keys of a CDU without an FMC to connect to (B744.createfms.lua's
-- pageKey; FCOM p.1275): LEGS the IRS LEGS page, PROG IRS PROGRESS
-- (step 11e2), NAV RAD ALTN NAV RADIO (step 11e3), EXEC IRS LEGS's
-- modification; true when taken
local ALTN_PAGE = {legs = "IRSLEGS", prog = "IRSPROG", navrad = "ALTNRAD"}
function B747_cdu_altn_key(fmsO, key)
  if ALTN_PAGE[key] then
    fmsO.targetCustomFMC = true
    fmsO.targetPage = ALTN_PAGE[key]
    fmsO.targetpgNo = 1
    return true
  end
  if key == "exec" and fmsO.currentPage == "IRSLEGS" then
    AN.exec(B747_fms_altn(fmsO.id))
    return true
  end
  return false
end
