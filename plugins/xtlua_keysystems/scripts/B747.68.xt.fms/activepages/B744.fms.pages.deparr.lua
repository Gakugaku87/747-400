-- DEP/ARR INDEX, DEPARTURES and ARRIVALS (6-1/6-2 step 5d;
-- notes/ATA-34-61-FMC.md §18): the origin's SIDs, runways and transitions,
-- the destination's STARs, approaches, runways and transitions from its
-- CIFP (B747.68.proc_model.lua), selected into the FMC's route (FCOM
-- p.1299-1302, p.1400-1408). A selection shows <SEL> inboard of it, the
-- others of its kind no longer show and the route has a modification
-- (on the inactive route the change itself); after EXEC <SEL> is <ACT>;
-- executing or erasing the modification, or leaving the page and coming
-- back, shows all the options again with the prompts. RTE 2's from the
-- INDEX's RTE 2 lines (step 7e4; FCOM p.1299-1300). (2026-12-01) The
-- destination's runways under its approaches, a runway alone with VFR
-- APPR, RWY EXT and FPA (FCOM p.1406-1408), the approach intercept at 6R
-- in flight (FCOM p.1404-1405), the INDEX's origin ARR> and OTHER (FCOM
-- p.1299-1300), the columns of FCOM's figures. Before: X-Plane's DEP ARR
-- page.
local R = B747_route_model
local P = B747_proc_model
local BLANK = "                        "
local function pad(s) return string.sub(s .. BLANK, 1, 24) end
local function lr(l, r) return l .. string.rep(" ", math.max(1, 24 - #l - #r)) .. r end
local function short_rwy(id) return (id:gsub("^RW", "")) end
-- `s` from column `col` (1-24) of a line
local function put(line, s, col)
  col = math.max(1, col)
  line = pad(line)
  return pad(string.sub(line, 1, col - 1) .. s .. string.sub(line, col + #s))
end

-- each CDU's view: the page's options narrowed by a selection on this
-- visit (FCOM p.1301-1302, p.1401) and the modification that selection
-- made (`modref`), the route (num: 1 or 2), and (2026-12-01) `mode`: nil
-- the route's own airport, "origin" ARRIVALS for the route's origin (the
-- INDEX's 1R and 3R: FCOM p.1300), "other" OTHER's airport `apt` (FCOM
-- p.1300)
local view = {}
local function v_of(fmsID)
  local v = view[fmsID]
  if not v then v = {narrow = false}; view[fmsID] = v end
  return v
end
-- the route and the view in use, set where a page or a key starts
local curNum, curV = 1, {narrow = false}
local function use(fmsID)
  curV = v_of(fmsID)
  curNum = curV.num or B747_fmc_route.num
end
local function st_cur() return B747_fmc_route_num(curNum) end
local function route() return R.shown(st_cur()) end
-- the selections the page shows: the route's, none on a page for viewing
-- only (OTHER's and the origin's ARRIVALS: FCOM p.1300, data viewed but
-- not selected)
local NONE = {}
local function sel_route() return curV.mode and NONE or route() end
-- (2026-12-01) the selection's options narrowed until EXEC or ERASE ends
-- the modification it made (FCOM p.1302 item 5: executing a modification
-- displays all options and <SEL> or <ACT>; p.1404 item 2: ERASE displays
-- the lists). Before, until the page was left
local function narrowed()
  local v = curV
  if v.narrow and v.modref ~= nil and st_cur().mod ~= v.modref then v.narrow, v.modref = false, nil end
  return v.narrow and not v.mode
end
-- the page's airport: the route's origin or destination, OTHER's
local function airport(page)
  if curV.mode == "other" then return curV.apt end
  local r = route()
  local a = (page == "ARRIVALS" and curV.mode ~= "origin") and r.dest or r.origin
  return a and a.ident
end

-- <SEL> or <ACT>: a selection not yet executed, or one of the active
-- route. (2026-12-01, the MOD audit's A12) a runway's too: before, every
-- runway in the route showed <SEL> while any modification was pending
-- (FCOM p.1302 item 5: <SEL> is a selection not yet executed)
local function marker(get, value)
  if curV.mode or value == nil then return nil end
  local st = st_cur()
  if get(R.shown(st)) ~= value then return nil end
  if st.active and get(st.rte) == value then return "<ACT>" end
  return "<SEL>"
end
local function SID(r) return r.sid and r.sid.name end
local function SID_TRANS(r) return r.sid and r.sid.trans end
local function DEP_RWY(r) return r.runway and r.runway.ident end
local function STAR(r) return r.star and r.star.name end
local function STAR_TRANS(r) return r.star and r.star.trans end
local function APPR(r) return r.appr and not r.appr.kind and r.appr.id end
local function APPR_TRANS(r) return r.appr and not r.appr.kind and r.appr.trans end
local function ARR_RWY(r) return r.appr and r.appr.kind and r.appr.rwy end
local function VFR(r) return r.appr and r.appr.kind == "VFR" and r.appr.id end

-- the rows of a column: items five a page; an item {text, mark, act, group
-- (its title: shown over the first of its group and on each page's first
-- row), col (the right column's: the first column), endcol (the right
-- column's: the last, without col), small (small font after it)}
local function page_rows(list, pgNo)
  local out = {}
  for k = 1, 5 do out[k] = list[(pgNo - 1) * 5 + k] end
  return out
end
local function num_pages_of(left, right)
  return math.max(1, math.ceil(math.max(#left, #right) / 5))
end

-- the columns of FCOM's figures (2026-12-01; before, the right column's
-- items right-aligned with <SEL> against them, a left <SEL> against its
-- item): a left item from the 1st column, its <SEL> from the 7th (FCOM
-- p.1404: EAT    <SEL>; FMSPG p.90: SXC5  <SEL>); an approach, a
-- transition and VFRxxx from the 19th, a runway from the 22nd, the right
-- <SEL> in the 14th-18th (FCOM p.1301, p.1404, p.1407-1408); RWY EXT's
-- distance to the 22nd with NM small after it (p.1407-1408); the titles
-- small, the left's from the 2nd column, the right's to the 24th (TRANS
-- over BATUM: p.1404); "RTE 1" large in the 10th-14th of the first title
-- line (p.1301, p.1401), on every page (FMSPG p.89: page 2/2), not on
-- OTHER's (no route's: estimate). `n` the pages
local function render(title, left, right, pgNo, n)
  local L = {pad("   " .. title)}
  local S = {string.format("%23s ", pgNo .. "/" .. n)}
  local lrows, rrows = page_rows(left, pgNo), page_rows(right, pgNo)
  local base = (pgNo - 1) * 5
  local function head(list, item, k)
    if not (item and item.group) then return nil end
    local prev = list[base + k - 1]
    if k == 1 or not prev or prev.group ~= item.group then return item.group end
    return nil
  end
  for k = 1, 5 do
    local l, r = lrows[k], rrows[k]
    local lab, big, sml = BLANK, BLANK, BLANK
    local lt, rt = head(left, l, k), head(right, r, k)
    if lt then lab = put(lab, lt, 2) end
    if rt then lab = put(lab, rt, 25 - #rt) end
    if l and l.text then
      big = put(big, l.text, 1)
      if l.mark then big = put(big, l.mark, math.max(7, #l.text + 1)) end
    end
    if r and r.text then
      local start = r.col and math.min(r.col, 25 - #r.text) or ((r.endcol or 24) - #r.text + 1)
      big = put(big, r.text, start)
      if r.mark then big = put(big, r.mark, math.min(14, start - 5)) end
      if r.small then sml = put(sml, r.small, (r.endcol or 24) + 1) end
    end
    L[2 * k], L[2 * k + 1] = BLANK, big
    S[2 * k], S[2 * k + 1] = lab, sml
  end
  if curV.mode ~= "other" then L[2] = put(BLANK, "RTE " .. curNum, 10) end
  L[12], S[12], S[13] = "------------------------", BLANK, BLANK
  return L, S
end

-------------------------------------------------------------------------
-- DEPARTURES
local function dep_columns()
  local left, right = {}, {}
  local icao = airport("DEPARTURES")
  if not icao then return left, right end
  local r = sel_route()
  local narrow = narrowed()
  local sid = r.sid
  local rwy = r.runway and r.runway.ident
  if narrow and sid then
    left[#left + 1] = {text = sid.name, mark = marker(SID, sid.name), act = {"sid", sid.name}, group = "SIDS"}
    local tr = P.transitions(B747_navdb, B747_fmc_navdb, icao, P.SID, sid.name).trans
    for _, t in ipairs(tr) do
      if not sid.trans or sid.trans == t then
        left[#left + 1] = {text = t, mark = marker(SID_TRANS, t), act = {"trans", t}, group = "TRANS"}
      end
    end
  else
    for _, name in ipairs(P.list(B747_navdb, B747_fmc_navdb, icao, P.SID)) do
      local ok = not (narrow and rwy)
      if not ok then
        for _, id in ipairs(P.runways(B747_navdb, B747_fmc_navdb, icao, P.SID, name)) do
          if id == rwy then ok = true break end
        end
      end
      if ok then left[#left + 1] = {text = name, mark = marker(SID, name), act = {"sid", name}, group = "SIDS"} end
    end
  end
  local rwys
  if narrow and rwy then
    rwys = {rwy}
  elseif narrow and sid then
    rwys = P.runways(B747_navdb, B747_fmc_navdb, icao, P.SID, sid.name)
  else
    rwys = P.runways(B747_navdb, B747_fmc_navdb, icao, P.SID, nil)
  end
  for _, id in ipairs(rwys) do
    right[#right + 1] = {text = short_rwy(id), mark = marker(DEP_RWY, id), act = {"rwy", id}, group = "RUNWAYS", col = 22}
  end
  return left, right
end

-- 6L and 6R: ERASE on a modification, else INDEX (FCOM p.1302); ROUTE> on
-- DEPARTURES (p.1302); on ARRIVALS (2026-12-01) ROUTE> only on the ground
-- or for an inactive route (FCOM p.1403 item 5; FMSPG p.194's figure in
-- flight: none; before, always), in flight the approach intercept's
-- "<fix> INTC>" when the route has an approach or a runway (FCOM
-- p.1404-1405; FMSPG p.196: blank without one, and on another airport's
-- page)
local function arr_r6()
  local st = st_cur()
  if simDR_onGround == 1 or not st.active then return "route" end
  if curV.mode then return nil end
  local r = route()
  local j, crs = R.approach_intc_point(st, r)
  if j then return "intc", j, crs, r.legs[j].fix.ident end
  return nil
end
local function six(page)
  local st = st_cur()
  local defs = fmsFunctionsDefs[page]
  defs["L6"] = st.mod and {"rteerase", ""} or {"setpage", "DEPARRINDEX"}
  local right = "ROUTE>"
  if page == "DEPARTURES" then
    defs["R6"] = {"setpage", "RTE" .. curNum}
  else
    defs["R6"] = {"arrr6", ""}
    local what, _, _, ident = arr_r6()
    right = what == "route" and "ROUTE>" or (what == "intc" and (ident .. " INTC>")) or ""
  end
  return lr(st.mod and "<ERASE" or "<INDEX", right)
end

fmsPages["DEPARTURES"]=createPage("DEPARTURES")
fmsPages["DEPARTURES"].getNumPages=function(self, fmsID)
  use(fmsID)
  local left, right = dep_columns()
  return num_pages_of(left, right)
end
local function dep_page(pgNo, fmsID)
  use(fmsID)
  local left, right = dep_columns()
  return render((airport("DEPARTURES") or "----") .. " DEPARTURES", left, right, pgNo, num_pages_of(left, right))
end
fmsPages["DEPARTURES"].getPage=function(self,pgNo,fmsID)
  local L = dep_page(pgNo, fmsID)
  local defs = fmsFunctionsDefs["DEPARTURES"]
  for k = 1, 5 do
    defs["L" .. k] = {"depsel", "L" .. k}
    defs["R" .. k] = {"depsel", "R" .. k}
  end
  L[13] = six("DEPARTURES")
  return L
end
fmsPages["DEPARTURES"].getSmallPage=function(self,pgNo,fmsID)
  local _, S = dep_page(pgNo, fmsID)
  return S
end
fmsFunctionsDefs["DEPARTURES"]={}
fmsFunctionsDefs["DEPARTURES"]["exec"]={"rteexec", ""}

-- the selection made: the options narrowed until the modification ends
local function selected(fmsID)
  local v = v_of(fmsID)
  v.narrow, v.modref = true, st_cur().mod
  B747_fmc_route_changed()
end

-- a selection on DEPARTURES: a SID (its runway kept when it serves it), a
-- transition, a runway (a SID that does not serve it out); none on
-- OTHER's page (FCOM p.1300)
function fmsFunctions.depsel(fmsO, value)
  use(fmsO.id)
  if curV.mode then return end
  local st = st_cur()
  local side, k = value:sub(1, 1), tonumber(value:sub(2))
  local left, right = dep_columns()
  local item = page_rows(side == "L" and left or right, fmsO.pgNo)[k]
  if not item or not item.act then return end
  local r = route()
  local sid = r.sid
  local rwy = r.runway and r.runway.ident
  local err
  local a = item.act
  if a[1] == "sid" then
    local ok = rwy == nil
    for _, id in ipairs(P.runways(B747_navdb, B747_fmc_navdb, r.origin.ident, P.SID, a[2])) do
      if id == rwy then ok = true end
    end
    err = R.set_departure(st, a[2], ok and rwy or nil, nil)
    -- (2026-11-12 review FMC-4) a SID that does not serve the runway
    -- selected: the SID goes in, the runway out, RUNWAY N/A FOR SID (as
    -- ARRIVALS does with a STAR and an approach that do not go together:
    -- FCOM p.1435; estimate). Before, the runway stayed with the SID's legs
    -- none and no message
    if not err and not ok then
      R.edit(st).runway = nil
      fmsO["notify"] = R.RUNWAY_NA_SID
    end
  elseif a[1] == "trans" then
    err = R.set_departure(st, sid.name, rwy, a[2])
  else
    local keep = false
    if sid then
      for _, id in ipairs(P.runways(B747_navdb, B747_fmc_navdb, r.origin.ident, P.SID, sid.name)) do
        if id == a[2] then keep = true end
      end
    end
    err = R.set_departure(st, keep and sid.name or nil, a[2], keep and sid.trans or nil)
  end
  if err then fmsO["notify"] = err return end
  selected(fmsO.id)
end

-------------------------------------------------------------------------
-- ARRIVALS (the destination's; the origin's and OTHER's for viewing)
local function arr_columns()
  local left, right = {}, {}
  local icao = airport("ARRIVALS")
  if not icao then return left, right end
  local r = sel_route()
  local narrow = narrowed()
  local star, appr = r.star, r.appr
  if narrow and star then
    left[#left + 1] = {text = star.name, mark = marker(STAR, star.name), act = {"star", star.name}, group = "STARS"}
    for _, t in ipairs(P.transitions(B747_navdb, B747_fmc_navdb, icao, P.STAR, star.name).trans) do
      if not star.trans or star.trans == t then
        left[#left + 1] = {text = t, mark = marker(STAR_TRANS, t), act = {"startrans", t}, group = "TRANS"}
      end
    end
  else
    local list = P.list(B747_navdb, B747_fmc_navdb, icao, P.STAR)
    if #list == 0 then left[#left + 1] = {text = "NONE", group = "STARS"} end
    for _, name in ipairs(list) do
      left[#left + 1] = {text = name, mark = marker(STAR, name), act = {"star", name}, group = "STARS"}
    end
  end
  if narrow and appr and not appr.kind then
    right[#right + 1] = {text = P.approach_name(appr.id), mark = marker(APPR, appr.id), act = {"appr", appr.id},
      group = "APPROACHES", col = 19}
    for _, t in ipairs(P.transitions(B747_navdb, B747_fmc_navdb, icao, P.APPCH, appr.id).trans) do
      if not appr.trans or appr.trans == t then
        right[#right + 1] = {text = t, mark = marker(APPR_TRANS, t), act = {"apprtrans", t}, group = "TRANS", col = 19}
      end
    end
  elseif narrow and appr then
    -- (2026-12-01) a runway selected (FCOM p.1406-1408): the runway (its
    -- VFR approach VFRxxx once selected) under RUNWAYS, VFR APPR> at 2R
    -- while neither it nor a runway extension is entered, RWY EXT at 3R
    -- (dashes, or its distance; the VFR approach's 8.0), FPA at 4R with
    -- the VFR approach
    if appr.kind == "VFR" then
      right[1] = {text = appr.id, mark = marker(VFR, appr.id), group = "RUNWAYS", col = 19}
    else
      right[1] = {text = short_rwy(appr.rwy), mark = marker(ARR_RWY, appr.rwy), act = {"arwy", appr.rwy},
        group = "RUNWAYS", col = 22}
    end
    right[2] = (appr.kind == "RWY" and not appr.ext) and {text = "VFR APPR>", act = {"vfr"}} or {}
    local ext = appr.kind == "VFR" and R.VFR_FAF_NM or appr.ext
    right[3] = {text = ext and string.format("%4.1f", ext) or "--.-", small = "NM", act = {"rwyext"},
      group = "RWY EXT", endcol = 22}
    if appr.kind == "VFR" then
      right[4] = {text = string.format("%.1f", appr.fpa or R.VFR_FPA), act = {"fpa"}, group = "FPA"}
    end
  else
    -- the approaches, then (2026-12-01) the runways (FCOM p.1343, p.1406:
    -- RUNWAYS under the approaches; FMSPG p.195: a complete list of the
    -- runways under the approaches' header). Before, no runways
    for _, id in ipairs(P.list(B747_navdb, B747_fmc_navdb, icao, P.APPCH)) do
      right[#right + 1] = {text = P.approach_name(id), mark = marker(APPR, id), act = {"appr", id}, group = "APPROACHES", col = 19}
    end
    for _, id in ipairs(P.runways(B747_navdb, B747_fmc_navdb, icao, P.STAR, nil)) do
      right[#right + 1] = {text = short_rwy(id), mark = marker(ARR_RWY, id), act = {"arwy", id}, group = "RUNWAYS", col = 22}
    end
  end
  return left, right
end

fmsPages["ARRIVALS"]=createPage("ARRIVALS")
fmsPages["ARRIVALS"].getNumPages=function(self, fmsID)
  use(fmsID)
  local left, right = arr_columns()
  return num_pages_of(left, right)
end
local function arr_page(pgNo, fmsID)
  use(fmsID)
  local left, right = arr_columns()
  return render((airport("ARRIVALS") or "----") .. " ARRIVALS", left, right, pgNo, num_pages_of(left, right))
end
fmsPages["ARRIVALS"].getPage=function(self,pgNo,fmsID)
  local L = arr_page(pgNo, fmsID)
  local defs = fmsFunctionsDefs["ARRIVALS"]
  for k = 1, 5 do
    defs["L" .. k] = {"arrsel", "L" .. k}
    defs["R" .. k] = {"arrsel", "R" .. k}
  end
  L[13] = six("ARRIVALS")
  return L
end
fmsPages["ARRIVALS"].getSmallPage=function(self,pgNo,fmsID)
  local _, S = arr_page(pgNo, fmsID)
  return S
end
fmsFunctionsDefs["ARRIVALS"]={}
fmsFunctionsDefs["ARRIVALS"]["exec"]={"rteexec", ""}

-- (6-1/6-2 step 11c4) the runway an approach lands on: its legs' runway,
-- else its name's (D16R's MAP is the VOR NRE: 16R); nil for an approach to
-- no runway (circling)
local function appr_rwy(icao, appr)
  local _, rwy = P.approach_legs(B747_navdb, B747_fmc_navdb, icao, appr)
  if not rwy then
    local d = appr:match("^%u(%d%d[LCRT]?)")
    rwy = d and "RW" .. d or nil
  end
  return rwy
end
-- whether the STAR serves the runway; any STAR an approach to no runway
-- (estimate)
local function star_serves(icao, star, rwy)
  if not rwy then return true end
  for _, id in ipairs(P.runways(B747_navdb, B747_fmc_navdb, icao, P.STAR, star)) do
    if id == rwy then return true end
  end
  return false
end
-- (2026-12-01) RWY EXT's entry: one or two digits, tenths optional, 1.0 to
-- 25.0 nm (FMSPG p.200; FCOM p.1407); FPA's 2.4 to 3.7 degrees (FCOM
-- p.1408), tenths (the figure's 3.0)
local function parse_ext(s)
  local d = s:match("^%d%d?$") or s:match("^%d%d?%.%d$")
  local v = d and tonumber(d)
  if not v or v < R.RWY_EXT_MIN - 1e-9 or v > R.RWY_EXT_MAX + 1e-9 then return nil end
  return v
end
local function parse_fpa(s)
  local d = s:match("^%d$") or s:match("^%d?%.%d$")
  local v = d and tonumber(d)
  if not v or v < R.FPA_MIN - 1e-9 or v > R.FPA_MAX + 1e-9 then return nil end
  return math.floor(v * 10 + 0.5) / 10
end

function fmsFunctions.arrsel(fmsO, value)
  use(fmsO.id)
  if curV.mode then return end
  local st = st_cur()
  local side, k = value:sub(1, 1), tonumber(value:sub(2))
  local left, right = arr_columns()
  local item = page_rows(side == "L" and left or right, fmsO.pgNo)[k]
  if not item or not item.act then return end
  local r = route()
  local icao = r.dest.ident
  local a = item.act
  local err
  -- (step 11c4; 2026-11-12, notes/ATA-34-61-FMC.md §166) a STAR and an
  -- approach that do not go together: the one selected goes in and the
  -- other out of the route (`other` false), with ARR N/A FOR RUNWAY (FCOM
  -- p.1435: runway/approach selected not compatible with arrival selected;
  -- FMSPG p.260: selected arrival and runway not compatible). The sources
  -- write of no rejection here (FMSPG p.79 does for the RTE page's RUNWAY
  -- with RUNWAY N/A FOR SID); a selection is one of all the items the page
  -- shows again (FMSPG p.194) and deletes a previously selected procedure
  -- (FCOM p.1403; FMSPG p.195). That the other goes out of the route is an
  -- estimate: as on DEPARTURES (FCOM p.1302: a subsequent change of a
  -- runway deletes the departure procedures previously selected), and
  -- PSX's forum (no source of the airplane's) has the 744's FMC take a
  -- runway that does not go with the procedure selected, the procedure
  -- going. Before (step 11c4) the selection was rejected: where every STAR
  -- is for one end's runways alone (WSSS: the A's for 02, the B's for 20)
  -- neither a STAR nor an approach of the other end could be selected once
  -- both were in the route (the user's flight, 2026-11-12). (2026-12-01) A
  -- runway selected alone the same as an approach to it
  local other = nil
  if a[1] == "star" or a[1] == "appr" or a[1] == "arwy" then
    local star = a[1] == "star" and a[2] or (r.star and r.star.name)
    local rwy = nil
    if a[1] == "appr" then rwy = appr_rwy(icao, a[2])
    elseif a[1] == "arwy" then rwy = a[2]
    elseif r.appr then rwy = r.appr.kind and r.appr.rwy or appr_rwy(icao, r.appr.id) end
    local has_appr = a[1] ~= "star" or r.appr ~= nil
    if star and has_appr and not star_serves(icao, star, rwy) then other = false end
  end
  if a[1] == "star" then
    err = R.set_arrival(st, {name = a[2]}, other)
  elseif a[1] == "startrans" then
    err = R.set_arrival(st, {name = r.star.name, trans = a[2]}, nil)
  elseif a[1] == "appr" then
    err = R.set_arrival(st, other, {id = a[2]})
  elseif a[1] == "apprtrans" then
    err = R.set_arrival(st, nil, {id = r.appr.id, trans = a[2]})
  elseif a[1] == "arwy" then
    -- (2026-12-01) a runway: into the route, the approach selected before
    -- deleted (FCOM p.1406); its name the CDU's RW32R (FCOM p.1407)
    err = R.set_arrival(st, other, {kind = "RWY", id = a[2], rwy = a[2]})
  elseif a[1] == "vfr" then
    -- VFR APPR> (FCOM p.1407): the straight-in VFR approach after a
    -- discontinuity, FPA 3.0 (FCOM p.1408)
    if not (r.appr and r.appr.kind == "RWY" and not r.appr.ext) then return end
    err = R.set_arrival(st, nil, {kind = "VFR", id = "VFR" .. short_rwy(r.appr.rwy), rwy = r.appr.rwy, fpa = R.VFR_FPA})
  else
    -- RWY EXT (FCOM p.1407-1408; FMSPG p.200) and FPA (FCOM p.1408): the
    -- scratchpad's entry. The VFR approach's distance cannot be changed
    -- (p.1408); DELETE not accepted (the sources give it none: estimate)
    local sp = fmsO["scratchpad"]
    if sp == "" then return end
    if sp == "DELETE" then fmsO["notify"] = "INVALID DELETE" return end
    local ap = r.appr
    if a[1] == "rwyext" then
      local d = ap and ap.kind == "RWY" and parse_ext(sp)
      if not d then fmsO["notify"] = "INVALID ENTRY" return end
      err = R.set_arrival(st, nil, {kind = "RWY", id = ap.id, rwy = ap.rwy, ext = d})
    else
      local f = ap and ap.kind == "VFR" and parse_fpa(sp)
      if not f then fmsO["notify"] = "INVALID ENTRY" return end
      err = R.set_arrival(st, nil, {kind = "VFR", id = ap.id, rwy = ap.rwy, fpa = f})
    end
    if not err then fmsO["scratchpad"] = "" end
  end
  if err then fmsO["notify"] = err return end
  if other == false then fmsO["notify"] = "ARR N/A FOR RUNWAY" end
  selected(fmsO.id)
end

-- (2026-12-01) ARRIVALS' 6R as the CDU pressing it has it: ROUTE> the
-- route's RTE page; "<fix> INTC>" the approach intercept (FCOM p.1405;
-- FMSPG p.197-198): the modification with the fix the active waypoint and
-- the approach course its intercept course, the RTE LEGS page shown
function fmsFunctions.arrr6(fmsO, value)
  use(fmsO.id)
  local what, j, crs = arr_r6()
  if what == "route" then
    fmsFunctions.setpage(fmsO, "RTE" .. curNum)
  elseif what == "intc" then
    local st = st_cur()
    local err = R.approach_intc(st, j, crs, {lat = simDR_latitude, lon = simDR_longitude})
    if err then fmsO["notify"] = err return end
    B747_fmc_route_changed()
    fmsO.targetCustomFMC = true
    fmsO.targetPage = st.num == 2 and "LEGS2" or "LEGS"
    fmsO.targetpgNo = 1
  end
end

-------------------------------------------------------------------------
-- DEP/ARR INDEX (FCOM p.1299-1300): RTE 1's and RTE 2's origin (DEP and,
-- 2026-12-01, ARR: an air turnback's) and destination (ARR) (RTE 2 step
-- 7e4); (2026-12-01) DEP and ARR of OTHER airports at 6L and 6R (FCOM
-- p.1299's figure: DEP OTHER ARR over <---- ---->, large: FMSPG p.88)
fmsPages["DEPARRINDEX"]=createPage("DEPARRINDEX")
fmsPages["DEPARRINDEX"].getPage=function(self,pgNo,fmsID)
  local defs = fmsFunctionsDefs["DEPARRINDEX"]
  local function rows(n, dep_key, orig_key, arr_key)
    local r = R.shown(B747_fmc_route_num(n))
    defs[dep_key] = r.origin and {"deparrgo", "DEPARTURES:" .. n} or nil
    defs[orig_key] = r.origin and {"deparrgo", "ARRIVALS:" .. n .. ":O"} or nil
    defs[arr_key] = r.dest and {"deparrgo", "ARRIVALS:" .. n} or nil
    -- (2026-11-05) the columns of FCOM p.1299's figure: the airports from
    -- the 10th column (before, the 9th: "slightly left", the user's report)
    return lr(r.origin and ("<DEP     " .. r.origin.ident) or "", r.origin and "ARR>" or ""),
      lr(r.dest and ("         " .. r.dest.ident) or "", r.dest and "ARR>" or "")
  end
  local a1, a2 = rows(1, "L1", "R1", "R2")
  local b1, b2 = rows(2, "L3", "R3", "R4")
  defs["L6"] = {"deparrother", "DEPARTURES"}
  defs["R6"] = {"deparrother", "ARRIVALS"}
  return {
    pad("      DEP/ARR INDEX"), BLANK, a1, BLANK, a2, BLANK, b1, BLANK, b2,
    BLANK, BLANK, " DEP     OTHER      ARR ", "<----              ---->",
  }
end
fmsPages["DEPARRINDEX"].getSmallPage=function(self,pgNo,fmsID)
  local function status(n) return B747_fmc_route_num(n).active and "(ACT)" or "" end
  -- RTE n from the 9th column, (ACT) from the 16th (FCOM p.1299)
  return {"                    1/1 ", pad("        RTE 1  " .. status(1)), BLANK, BLANK, BLANK,
    pad("        RTE 2  " .. status(2)), BLANK, BLANK, BLANK, BLANK, BLANK, BLANK, BLANK}
end
fmsFunctionsDefs["DEPARRINDEX"]={}
local function go(fmsO, page)
  fmsO.targetCustomFMC = true
  fmsO.targetPage = page
  fmsO.targetpgNo = 1
end
-- "DEPARTURES:1", "ARRIVALS:2", "ARRIVALS:1:O" (the origin's)
function fmsFunctions.deparrgo(fmsO, value)
  local page, n, o = string.match(value, "^(%u+):(%d)(.*)$")
  local v = v_of(fmsO.id)
  v.narrow, v.modref, v.num, v.apt = false, nil, tonumber(n), nil
  -- (2026-12-01) the origin's ARRIVALS (FCOM p.1300, p.1343): its STARs,
  -- approaches and runways, viewed. How a selection there goes into the
  -- route the sources do not say (FCOM p.1300: may be used during an air
  -- turnback; p.1343: without changing the destination on the route
  -- page): not made, none selected (estimate)
  v.mode = o == ":O" and "origin" or nil
  go(fmsO, page)
end
-- (2026-12-01) OTHER (FCOM p.1300; FMSPG p.88; ATA34_2 p.524): the
-- scratchpad's airport (four characters, in the nav data base) at 6L its
-- DEPARTURES, at 6R its ARRIVALS, viewed but not selected; an empty
-- scratchpad nothing (estimate)
function fmsFunctions.deparrother(fmsO, value)
  local sp = fmsO["scratchpad"]
  if sp == "" then return end
  if sp == "DELETE" then fmsO["notify"] = "INVALID DELETE" return end
  if not sp:match("^[%u%d][%u%d][%u%d][%u%d]$") then fmsO["notify"] = "INVALID ENTRY" return end
  if not B747_navdb.airport(B747_fmc_navdb, sp) then fmsO["notify"] = "NOT IN DATA BASE" return end
  local v = v_of(fmsO.id)
  v.narrow, v.modref, v.num, v.mode, v.apt = false, nil, B747_fmc_route.num, "other", sp
  fmsO["scratchpad"] = ""
  go(fmsO, value)
end

-- the DEP ARR key's page (FCOM p.1299, p.1301, p.1343, p.1400; the CDU's
-- notes §4.5): the INDEX without an active route, DEPARTURES on the ground,
-- ARRIVALS in the air (the destination's: its origin's view while near the
-- origin is not made yet)
function B747_cdu_deparr_page(fmsO)
  local v = v_of(fmsO.id)
  v.narrow, v.modref, v.num, v.mode, v.apt = false, nil, B747_fmc_route.num, nil, nil
  local st = B747_fmc_route
  fmsO.targetCustomFMC = true
  fmsO.targetpgNo = 1
  if not st.active then
    fmsO.targetPage = "DEPARRINDEX"
  elseif simDR_onGround == 1 then
    fmsO.targetPage = "DEPARTURES"
  else
    fmsO.targetPage = "ARRIVALS"
  end
end
