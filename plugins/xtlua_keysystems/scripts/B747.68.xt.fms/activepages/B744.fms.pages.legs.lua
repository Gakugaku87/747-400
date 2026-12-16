-- RTE 1 LEGS and RTE 2 LEGS (6-1/6-2 step 5c, RTE 2 step 7e4;
-- notes/ATA-34-61-FMC.md §18, §40): the FMC's routes
-- (B747.68.route_model.lua) five waypoints a page (FCOM p.1330-1334):
-- each one's course and distance from the one before (from the airplane to
-- the active waypoint), its speed and altitude constraint in large font
-- (the predictions in small font with the performance, step 8); a ROUTE
-- DISCONTINUITY's boxes; the waypoints entered, deleted and their
-- constraints on the line select keys; DIRECT TO and INTC CRS on the active
-- route's first line (FMSPG p.141-144), ABEAM PTS on its modification
-- (step 7e2: FCOM p.1333-1334; FMSPG p.136-139) and RTE COPY (step 7e4:
-- FCOM p.1334; FMSPG p.135-136); <RTE 2 LEGS and <RTE 1 LEGS at 6L (FCOM
-- p.1330's figure). Before: X-Plane's LEGS page shown through. RTE LEGS
-- HOLD AT (step 7b; FCOM p.1414; FMSPG p.157-158): the active route's LEGS
-- pages with the HOLD AT boxes and PPOS> (B744.fms.pages.hold.lua). The ND's
-- PLAN centre: <CTR> and STEP (FCOM p.1333; FMSPG p.124; §42).
local R = B747_route_model
local BLANK = "                        "
local DISC_TITLE = "-- ROUTE DISCONTINUITY -"

local function pad(s) return string.sub(s .. BLANK, 1, 24) end
local function lr(l, r) return l .. string.rep(" ", math.max(1, 24 - #l - #r)) .. r end
local function leg_index(pgNo, k) return (pgNo - 1) * 5 + k end
-- the route of the page a CDU shows: LEGS RTE 1's, LEGS2 RTE 2's, LEGSHOLD
-- the active route's
local PAGE_NUM = {LEGS = 1, LEGS2 = 2}
local function st_of(fmsO)
  local n = PAGE_NUM[fmsO.targetPage]
  return n and B747_fmc_route_num(n) or B747_fmc_route
end

local function num_pages(st)
  return math.max(1, math.ceil((#R.shown(st).legs + 1) / 5))
end

-- the ND's PLAN centre (FCOM p.1333 items 9-10, p.1039; FMSPG p.124): with
-- the CDU's side ND in PLN (the right CDU the F/O's, the others the
-- captain's, as the EFIS CONTROL page), <CTR> beside the waypoint PLAN is
-- centred on and STEP> at 6R for ACTIVATE and RTE DATA, MAP CTR small at
-- the separator's end (a direct-to's INTC CRS stays: estimate). STEP: the
-- next waypoint, the page following it (none after the last: estimate);
-- the LEGS key and NEXT and PREV PAGE: the first waypoint of the page
-- shown, and PLN selected with a LEGS page up (estimate). One centre for
-- the FMC, a route's (by its number) leg: X-Plane's FMS shows one entry
-- (the real FMC's are each side's: a difference); B747.68.xt.fms.lua
-- makes it X-Plane's displayed waypoint
local ND_PLN = 3
local planCtr = {num = 0, leg = nil, i = 0}
local function plan_mode(fmsID)
  return (fmsID == "fmsR" and simDR_nd_mode_dial_fo or simDR_nd_mode_dial_capt) == ND_PLN
end
-- a waypoint PLAN can be centred on (a VECTORS leg's too: FMSPG p.124's
-- figure)
local function centrable(l) return l ~= nil and not (l.disc or l.pending) end
-- the first waypoint on page `pgNo` of route r, or nil
local function page_first(r, pgNo)
  for k = 1, 5 do
    local i = leg_index(pgNo, k)
    if centrable(r.legs[i]) then return i end
  end
  return nil
end
local function set_ctr(st, r, i)
  planCtr.num, planCtr.leg, planCtr.i = st.num, r.legs[i], i
end
-- the centre's leg in route r of st (the one shown), nil on another
-- route's: the leg itself, else the same waypoint (a modification's copy,
-- the modification gone), else the first waypoint from its place on (it
-- was passed or deleted: estimate)
local function ctr_index(st, r)
  if planCtr.num ~= st.num or planCtr.leg == nil then return nil end
  local legs = r.legs
  if legs[planCtr.i] == planCtr.leg then return planCtr.i end
  local found = nil
  for i, l in ipairs(legs) do
    if l == planCtr.leg then found = i break end
  end
  if not found then
    for i, l in ipairs(legs) do
      if centrable(l) and R.same_leg(l, planCtr.leg) then found = i break end
    end
  end
  if not found then
    for i = math.min(planCtr.i, #legs), #legs do
      if centrable(legs[i]) then found = i break end
    end
  end
  if not found then
    for i = math.min(planCtr.i, #legs), 1, -1 do
      if centrable(legs[i]) then found = i break end
    end
  end
  if found then set_ctr(st, r, found) end
  return found
end
-- (a page without one, the end of the route's dashes alone, leaves the
-- centre: estimate)
local function ctr_to_page(st, pgNo)
  local r = R.shown(st)
  local i = page_first(r, pgNo)
  if i then set_ctr(st, r, i) end
end

-- (2026-12-01, MOD audit group 6) the title in FCOM's columns
-- (B747_cdu_model.title: "  ACT RTE 1 LEGS", FCOM p.1330, p.1333, p.1414;
-- FMSPG p.125); before, centred in 24 (6-19)
local function title(st)
  local s = R.status(st)
  local t = (s ~= "" and (s .. " ") or "") .. "RTE " .. st.num .. " LEGS"
  return B747_cdu_model.title(t)
end

-- the airplane's position (the active waypoint's leg)
local function airplane() return {lat = simDR_latitude, lon = simDR_longitude} end

-- where leg `i` starts: the airplane for the active route's first leg,
-- else the waypoint before it (the origin's runway or the origin before
-- the first); nil after a discontinuity
local function leg_start(st, r, i)
  if i == 1 and st.active then return airplane() end
  return R.leg_from(r, i)
end

-- a course in the CDU's form: magnetic from the FMC's variation
-- (B747.68.navdb.lua's: the model, before it the nearest VOR's), else true
-- with T (FCOM p.1331; outside the MAGVAR area, FCOM p.1242)
local function course_text(crs, lat, lon)
  local var = B747_navdb.variation(B747_fmc_navdb, lat, lon)
  local c, t = crs, "T"
  if var then c, t = (crs - var) % 360, "" end
  local n = math.floor(c + 0.5) % 360
  return string.format("%03d`%s", n == 0 and 360 or n, t)
end

-- a leg's title line (FCOM p.1331-1332): the course into the waypoint
-- (the INTC CRS; a procedure's course, or its heading with HDG; HOLD AT
-- for a hold, PROC HOLD for a procedure's in lieu of a procedure turn
-- (HF: FCOM p.1331, p.1416), PROC TURN for a procedure turn (PI: step 7c);
-- else the great circle's from where the leg starts, dashes when
-- undefined) and the distance (none for a conditional waypoint: FMSPG
-- p.119), its last character at the 14th place (FCOM p.1330, p.1333 and
-- FMSPG p.137-139's figures: before step 7e2 at the 17th, under the
-- constraints); (step 9e4) a glide path angle's leg its angle at the right
-- ("GP  3.00`": FCOM p.1405)
local function leg_title(st, r, i)
  local l = r.legs[i]
  local pt = l.pt or ""
  if pt == "HF" then return pad(" PROC HOLD") end
  if pt == "PI" then return pad(" PROC TURN") end
  if pt == "HA" or pt == "HM" then return pad(" HOLD AT") end
  local from = leg_start(st, r, i)
  local crs, dist = "---`", ""
  if l.fix and from then
    local c, d = R.course(from.lat, from.lon, l.fix.lat, l.fix.lon)
    crs = course_text(c, from.lat, from.lon)
    dist = string.format("%dNM", math.floor(d + 0.5))
  end
  if l.crs and pt ~= "" and pt ~= "TF" and pt ~= "DF" and pt ~= "IF" then
    local n = math.floor(l.crs + 0.5) % 360
    -- a heading with HDG ("180` HDG"; an FM leg a course: FCOM p.1249);
    -- (2026-11-20, GAP N19-NAV-02) one charted in degrees true ("085T":
    -- ARINC 424 p.85) with T, as a true course (FCOM p.1331).
    -- (2026-12-01, MOD audit group 6) HDG right after the degree sign ("
    -- 130`HDG" in columns 2-8: FCOM p.1330's figure; FMSPG has no heading
    -- leg's figure); before, a space between. After a true heading's T a
    -- space (no figure: estimate)
    crs = string.format("%03d`", n == 0 and 360 or n) .. (l.crs_true and "T" or "")
      .. (pt:sub(1, 1) == "V" and (l.crs_true and " HDG" or "HDG") or "")
  end
  if not l.fix then dist = "" end
  -- the INTC CRS: the crew's magnetic course
  if l.dto and l.crs then crs = string.format("%03d`", l.crs == 0 and 360 or l.crs) end
  local left = string.format(" %-7s%6s", crs, dist)
  if l.vangle and l.vangle < 0 then
    local gp = string.format("GP %5.2f`", -l.vangle)
    if #left + 1 + #gp <= 24 then return left .. string.rep(" ", 24 - #left - #gp) .. gp end
  end
  return pad(left)
end

local function trans_alt() return tonumber(fmsModules["data"]["transalt"]) or 18000 end
local function crz_alt() return B747_cdu_model.parse_alt((string.gsub(fmsModules["data"]["crzalt"], "%s+$", ""))) end
-- the altitude above which leg i's altitudes show as flight levels: the
-- transition level in the descent (DESCENT FORECAST's TRANS LVL, FCOM
-- p.1396; step 8e2), the transition altitude else (FCOM p.1328). The
-- descent's legs: the arrival's (STAR, approach) and, on the active route,
-- those after the predicted T/D (an estimate)
local function fl_above(st, r, i)
  local l = r.legs[i]
  local des = l ~= nil and (l.proc == "STAR" or l.proc == "APPR")
  if not des and st.active and r == st.rte then
    local pred = B747_fms_preds()
    local p = pred and pred.pts[i]
    des = (pred and pred.td and p and p.x > pred.td) and true or false
  end
  if des and B747_fms_trans_lvl then return B747_fms_trans_lvl() end
  return trans_alt()
end

-- a waypoint's line: its name and constraint; PLAN's centre with <CTR> at
-- the 9th place (FCOM p.1330's and FMSPG p.124's figures: "BANDR   <CTR>"),
-- after a longer name, none where the constraint leaves no room. (2026-11-19,
-- notes/ATA-34-61-FMC.md §170 2) A speed constraint alone ("210/") stands
-- before the altitude's five places, where the predicted altitude goes in
-- small font (pred_text; FCOM p.1332: constraints large, predictions small,
-- each in its own place); the same place without a prediction (estimate).
-- Before, it stood at the end, no prediction after it.
-- (2026-12-01, MOD audit group 6) The speed/altitude field in fixed
-- columns, the constraint's (large) and the prediction's (small) alike
-- (FCOM p.1330's, p.1333's, p.1405's and p.1414's figures; FMSPG p.119,
-- p.125: "LACRE         250/ 2500A", "BANDR         346/17000 ", "ELN
-- .710/17000 ", "SXC 352/11000B"): the speed in columns 15-17 (a Mach in
-- 14-17), the slash at 18, the altitude right-aligned in 19-23, its A, B
-- or S at 24. Before, the whole text right-aligned to 24 and the altitude
-- packed ("ZZV 230/3000A", "ALPHA 284/15540"). A block ("FL220AFL240B")
-- has no figure and no room: right-aligned to 24 as before (estimate)
local function field(spd, alt, suffix)
  return string.format("%4s/%5s%1s", spd or "", alt or "", suffix or "")
end
local function block(l) return l.alt and l.akind == "AB" end
-- leg l's constraint in the field (11 characters, columns 14-24), the
-- block's text; nil without one
local function cons_field(l, fl)
  if not (l.alt or l.spd or l.step) then return nil end
  if block(l) then return R.constraint_text(l, fl) end
  local alt, suffix = "", ""
  if l.alt then
    alt, suffix = B747_cdu_model.format_alt(l.alt, fl), l.akind or ""
  elseif l.step then
    alt, suffix = B747_cdu_model.format_alt(l.step, fl), "S"
  end
  return field(l.spd and tostring(l.spd) or "", alt, suffix)
end
-- a name and the field in 24 characters (the field's column 14, blank
-- but for a Mach, may follow the name at once: "BANDR   <CTR> 346/17000":
-- FCOM p.1330), nil when they do not fit
local function join(name, cons)
  local gap = 24 - #name - #cons
  if gap < 0 or (gap == 0 and cons:sub(1, 1) ~= " ") then return nil end
  return name .. string.rep(" ", gap) .. cons
end
-- (2026-12-01, MOD audit group 6) an altitude's conditional waypoint (CA,
-- FA, VA: "(600)") with its altitude in five places ("( 1000)": FCOM
-- p.1330's figure; FMSPG has no such figure; p.1249's sketch and text
-- "(1000)" are in a proportional font). On the LEGS lines only: the leg's
-- name stays "(1000)" for X-Plane's flight plan and the ND. Before,
-- "(600)" packed
local ALT_COND = {CA = true, FA = true, VA = true}
local function shown_name(l)
  local name = R.leg_name(l)
  local a = ALT_COND[l.pt or ""] and not l.fix and name:match("^%((%d+)%)$")
  if a and #a <= 5 then name = string.format("(%5s)", a) end
  return name
end
local function leg_line(st, r, i, ctr)
  local l = r.legs[i]
  local name = shown_name(l)
  local cons = cons_field(l, fl_above(st, r, i)) or ""
  if ctr then
    local c = join(name .. string.rep(" ", math.max(1, 8 - #name)) .. "<CTR>", cons)
    if c then return c end
  end
  return join(name, cons) or lr(name, cons)
end

-- the active route's direct-to modification: the INTC CRS line at 6R
-- (boxes, or the route's course into the waypoint with its caret: FMSPG
-- p.144); none once ABEAM PTS made the abeam points (FMSPG p.139's figure)
local function dto_mod(st)
  local m = st.active and st.mod
  local l = m and m.legs[1]
  return l and l.dto and not m.abeam and l or nil
end

-- ABEAM PTS on the direct-to modification's first page (FCOM p.1333-1334;
-- FMSPG p.138-139): "ABEAM PTS>" at 4R under dashes, then ABEAM PTS
-- SELECTED, until another change (in the 4th waypoint's constraint's
-- place; the first page only: estimate)
local function abeam_state(st, pgNo)
  if pgNo ~= 1 or not st.active then return nil end
  if R.abeam_offered(st) then return "offered" end
  if R.abeam_selected(st) then return "selected" end
  return nil
end
-- RTE COPY at 5R likewise (FCOM p.1334; FMSPG p.135-136): RTE COPY>, then
-- RTE COPY COMPLETE while the modification stays as it is
local function copy_state(st, pgNo)
  if pgNo ~= 1 or not st.active then return nil end
  if R.copy_offered(st) then return "offered" end
  if st.mod and st.dto_offer == st.edits and R.copy_done(st) then return "complete" end
  return nil
end

-- the LEGS page's lines, its line select keys' functions in `defs`;
-- `hold_at`: RTE LEGS HOLD AT, the HOLD AT boxes at 6L and PPOS> at 6R
-- (FCOM p.1414); `fmsID` the CDU it is for (PLAN's centre)
local function legs_page(st, pgNo, defs, hold_at, fmsID)
  local r = R.shown(st)
  local plan = not hold_at and plan_mode(fmsID)
  local ci = plan and ctr_index(st, r)
  local lines = {title(st)}
  for k = 1, 5 do
    local i = leg_index(pgNo, k)
    local l = r.legs[i]
    defs["L" .. k] = {"legsfix", tostring(k)}
    defs["R" .. k] = {"legscons", tostring(k)}
    lines[#lines + 1] = BLANK
    if l and (l.disc or l.pending) then
      lines[#lines + 1] = pad("*****")
    elseif l then
      lines[#lines + 1] = leg_line(st, r, i, i == ci)
    elseif i == #r.legs + 1 then
      lines[#lines + 1] = pad("-----")
    else
      lines[#lines + 1] = BLANK
    end
  end
  local ab = not hold_at and abeam_state(st, pgNo)
  if ab then
    defs["R4"] = {"legsabeam", ""}
    lines[8] = ab == "offered" and string.rep(" ", 14) .. "----------" or BLANK
    lines[9] = string.sub(lines[9], 1, 14) .. (ab == "offered" and "ABEAM PTS>" or "  SELECTED")
  end
  local cp = not hold_at and copy_state(st, pgNo)
  if cp then
    defs["R5"] = {"legscopy", ""}
    lines[11] = cp == "offered" and string.sub(lines[11], 1, 15) .. "RTE COPY>" or string.sub(lines[11], 1, 16) .. "COMPLETE"
  end
  if hold_at then
    defs["L6"] = {"legsholdat", ""}
    defs["R6"] = {"legsholdppos", ""}
    -- (2026-12-01, MOD audit group 6) HOLD AT in small font between the
    -- large dashes (FCOM p.1414's figure: columns 9-15; legs_small);
    -- before, all large
    lines[12] = "--------       ---------"
    lines[13] = lr("*****", "PPOS>")
    return lines
  end
  local d = dto_mod(st)
  -- 6L: ERASE on a modification, else the other route's LEGS pages;
  -- (2026-12-01, MOD audit 1-5) on a pending activation too (FMSPG p.120
  -- (3.3-11)'s NOTE: ERASE at 6L with an activation or a modification
  -- pending; p.92 (3.2-32)): ERASE drops the activation of this page's
  -- route (rteerase: B744.fms.pages.rte.lua). Before, <RTE 2 LEGS until EXEC
  local o = 3 - st.num
  local erase = st.mod ~= nil or st.activating
  defs["L6"] = erase and {"rteerase", ""} or {"setpage", o == 2 and "LEGS2" or "LEGS"}
  local left = erase and "<ERASE" or ("<RTE " .. o .. " LEGS")
  local right = ""
  -- 6R as the CDU pressing it has it (the three CDUs share the page's keys)
  defs["R6"] = {"legsr6", ""}
  if d then
    right = d.crs and string.format("%03d`", d.crs == 0 and 360 or d.crs)
      or (d.route_crs and string.format("%03d`>", d.route_crs == 0 and 360 or d.route_crs) or "***")
  elseif plan then
    right = "STEP>"
  elseif not st.active and not st.activating then
    right = "ACTIVATE>"
  elseif st.active then
    -- RTE DATA on the active route (FCOM p.1332; step 8d2); (2026-12-01,
    -- MOD audit 1-6) on its modification's too (ATA34_2 p.577 (34-61
    -- p.151): "shown only on active or modified RTE LEGS pages and when not
    -- in PLN mode"; MOD RTE DATA: B744.fms.pages.rtedata.lua), a
    -- direct-to's INTC CRS before it (FMSPG p.144). Before, blank there.
    -- A pending activation's stays blank (FCOM p.1332 item 8's "after
    -- pushing ACTIVATE" read as after its EXEC: RTE DATA is the active
    -- route's, FCOM p.1360)
    right = "RTE DATA>"
  end
  -- (2026-12-01) INTC CRS's line: 14 dashes (FCOM p.1333's figure; before, 13)
  lines[12] = d and "--------------          " or (plan and "-----------------       " or "------------------------")
  lines[13] = lr(left, right)
  return lines
end
-- a waypoint's predicted speed and altitude in small font where its
-- constraint leaves room (6-1/6-2 step 8d; notes/ATA-34-61-FMC.md §48; FCOM
-- p.1332): the speed before an altitude constraint's slash, "speed/
-- altitude" without one (a Mach above the crossover, FL above the
-- transition altitude); dashes in the descent's region (the arrival's
-- legs) without a descent path (no E/D); the active route as it is, from
-- the trajectory predictions (step 8c). (2026-11-19, §170 2) The altitude
-- after a speed constraint alone's slash (FCOM p.1332: "Waypoint speed and
-- altitude predictions display in small font", the constraints large);
-- none under a speed and altitude constraint. Before (§48, no source), none
-- under any speed constraint. (2026-12-01; the user's flight) the active
-- route's modification its own (B747_fms_mod_preds: FCOM p.1333's MOD RTE
-- 1 LEGS with 285/ 9280), dashes while they are being made (FMSPG p.125:
-- every line's, estimate); before, none on a modification. (2026-12-01,
-- MOD audit group 6) in the field's columns (field): the speed in 15-17
-- (a Mach in 14-17), the altitude in 19-23 ("BANDR 346/17000 ", "VAMPS
-- 328/ 8000A" with 328 small: FCOM p.1330; "HUMPP 285/ 9280 ": p.1333);
-- before, right-aligned to 24
local function pred_text(st, r, i)
  if not st.active then return nil end
  local pred, making = nil, false
  if r == st.rte then
    pred = B747_fms_preds()
  elseif r == st.mod then
    pred, making = B747_fms_mod_preds()
  end
  if not (pred or making) then return nil end
  local l, p = r.legs[i], pred and pred.pts[i]
  if not (l and (p or making)) or l.disc or l.pending then return nil end
  if l.spd and (l.alt or l.step) then return nil end
  -- (none after the E/D: the missed approach's)
  if pred and pred.ed_i and i > pred.ed_i then return nil end
  local dashes = making or (not pred.ed and (l.proc == "STAR" or l.proc == "APPR"))
  local spd, alt = "---", "-----"
  if not dashes then
    spd = p.machMode and string.format(".%03d", math.floor(p.mach * 1000 + 0.5)) or string.format("%3d", math.floor(p.cas + 0.5))
    alt = p.h > fl_above(st, r, i) and string.format("FL%03d", math.floor(p.h / 100 + 0.5)) or string.format("%5d", math.floor(p.h / 10 + 0.5) * 10)
  end
  -- a speed constraint alone: the altitude after its slash
  if l.spd then
    return string.rep(" ", 18) .. string.format("%5s ", alt)
  end
  if l.alt or l.step then
    -- a block: before its text (no figure: estimate)
    if block(l) then
      local cons = R.constraint_text(l, fl_above(st, r, i)) or ""
      return string.rep(" ", math.max(0, 24 - #cons - #spd)) .. spd .. string.rep(" ", #cons)
    end
    -- an altitude constraint: the speed before its slash
    return string.rep(" ", 13) .. string.format("%4s", spd) .. string.rep(" ", 7)
  end
  return string.rep(" ", 13) .. field(spd, alt, "")
end
-- (2026-12-01, MOD audit 1-4) the RTE HOLD page's SPD/TGT ALT
-- (B744.fms.pages.hold.lua; FCOM p.1418 (11.43.30) item 7: the target
-- speed/altitude from the RTE LEGS page): leg i's constraint (large, its
-- place as on its LEGS line) and its prediction (small: pred_text), each
-- nil without one. (2026-12-01, MOD audit group 6) the constraint in the
-- LEGS field's columns 14-24 (FCOM p.1417's "BATUM 220/ 4000 ";
-- FMSPG p.158's "262/FL390"); B747_cdu_legs_field: the field of a
-- speed and an altitude text (the hold's dashes)
function B747_cdu_legs_spd_alt(st, r, i)
  local l = r.legs[i]
  if not l then return nil, nil end
  return cons_field(l, fl_above(st, r, i)), pred_text(st, r, i)
end
function B747_cdu_legs_field(spd, alt) return field(spd, alt, "") end

local function legs_small(st, pgNo, hold_at, fmsID)
  local r = R.shown(st)
  local lines = {string.format("%23s ", pgNo .. "/" .. num_pages(st))}
  local ab = not hold_at and abeam_state(st, pgNo)
  local cp = not hold_at and copy_state(st, pgNo)
  for k = 1, 5 do
    local i = leg_index(pgNo, k)
    local l = r.legs[i]
    local prev = r.legs[i - 1]
    local t = BLANK
    if l and (l.disc or l.pending) then
      t = " THEN"
    elseif l and prev and (prev.disc or prev.pending) then
      t = DISC_TITLE
    elseif l then
      t = leg_title(st, r, i)
    end
    lines[#lines + 1] = pad(t)
    -- (not under ABEAM PTS> at 4R or RTE COPY> at 5R); (2026-12-01, MOD
    -- audit 1-2) RTE LEGS HOLD AT's too (FCOM p.1414 (11.43.26)'s figure:
    -- .710/17000 on its three lines; PPOS> at 6R, under none); before, none
    local free = not (ab and k == 4) and not (cp and k == 5)
    lines[#lines + 1] = (free and pred_text(st, r, i)) or BLANK
  end
  if ab then
    lines[8] = ab == "offered" and string.sub(lines[8], 1, 14) .. "          " or string.sub(lines[8], 1, 15) .. "ABEAM PTS"
  end
  if not hold_at and copy_state(st, pgNo) == "complete" then
    lines[10] = string.sub(lines[10], 1, 16) .. "RTE COPY"
  end
  if hold_at then
    lines[12] = "        HOLD AT         "
  elseif dto_mod(st) then
    lines[12] = "                INTC CRS"
  elseif plan_mode(fmsID) then
    -- FCOM p.1330's figure: "-----------------MAP CTR"
    lines[12] = "                 MAP CTR"
  else
    lines[12] = BLANK
  end
  lines[13] = BLANK
  return lines
end
local function make_legs(name, num)
  fmsPages[name]=createPage(name)
  fmsPages[name].getNumPages=function(self)
    return num_pages(B747_fmc_route_num(num))
  end
  fmsPages[name].getPage=function(self,pgNo,fmsID)
    return legs_page(B747_fmc_route_num(num), pgNo, fmsFunctionsDefs[name], false, fmsID)
  end
  fmsPages[name].getSmallPage=function(self,pgNo,fmsID)
    return legs_small(B747_fmc_route_num(num), pgNo, false, fmsID)
  end
  fmsFunctionsDefs[name]={}
  fmsFunctionsDefs[name]["exec"]={"rteexec", ""}
  fmsFunctionsDefs[name]["next"]={"legsnext", ""}
  fmsFunctionsDefs[name]["prev"]={"legsprev", ""}
end
make_legs("LEGS", 1)
make_legs("LEGS2", 2)
-- the LEGS key (B744.createfms.lua): the active route's LEGS pages (FCOM
-- p.1330's figure), RTE 1's with none active; in PLN its first waypoint
-- PLAN's centre (FMSPG p.124)
function B747_cdu_legs_page(fmsO)
  fmsO.targetCustomFMC = true
  fmsO.targetPage = B747_fmc_route.num == 2 and "LEGS2" or "LEGS"
  fmsO.targetpgNo = 1
  if plan_mode(fmsO.id) then ctr_to_page(B747_fmc_route, 1) end
end
-- NEXT and PREV PAGE (as B744.createfms.lua's: NEXT on the last page the
-- first), in PLN the new page's first waypoint PLAN's centre (FMSPG p.124)
local function legs_turn(fmsO, pgNo)
  fmsO.targetpgNo = pgNo
  if plan_mode(fmsO.id) then ctr_to_page(st_of(fmsO), pgNo) end
end
function fmsFunctions.legsnext(fmsO, value)
  local n = num_pages(st_of(fmsO))
  legs_turn(fmsO, fmsO.pgNo < n and fmsO.pgNo + 1 or 1)
end
function fmsFunctions.legsprev(fmsO, value)
  if fmsO.pgNo > 1 then legs_turn(fmsO, fmsO.pgNo - 1) end
end
-- STEP (FCOM p.1333 item 10): PLAN's centre to the next waypoint, the page
-- following it; from another route's centre the page's first (estimate)
local function legs_step(fmsO)
  local st = st_of(fmsO)
  local r = R.shown(st)
  local i = ctr_index(st, r)
  local n = nil
  if i then
    for j = i + 1, #r.legs do
      if centrable(r.legs[j]) then n = j break end
    end
  else
    n = page_first(r, fmsO.pgNo)
  end
  if not n then return end
  set_ctr(st, r, n)
  local pgNo = math.ceil(n / 5)
  if pgNo ~= fmsO.pgNo then fmsO.targetpgNo = pgNo end
end
-- 6R: INTC CRS, STEP or ACTIVATE as legs_page shows them to this CDU
function fmsFunctions.legsr6(fmsO, value)
  local st = st_of(fmsO)
  if dto_mod(st) then
    fmsFunctions.legsintc(fmsO, value)
  elseif plan_mode(fmsO.id) then
    legs_step(fmsO)
  elseif not st.active and not st.activating then
    -- the route this page shows (FCOM p.1332); the RTE pages' rteactivate
    -- knows their pages only and took the active route (INVALID ENTRY)
    B747_fmc_route_entry(fmsO, R.activate(st))
  elseif st.active then
    -- (2026-12-01, MOD audit 1-6) MOD RTE DATA on a modification too
    -- (before, KEY/FUNCTION INOP)
    fmsFunctions.setpage(fmsO, "RTEDATA")
  else
    fmsO["notify"] = "KEY/FUNCTION INOP"
  end
end
-- PLAN's centre for X-Plane (B747.68.xt.fms.lua): its route's state, the
-- route shown and the leg's index, nil without one
function B747_cdu_plan_ctr()
  if planCtr.num == 0 then return nil end
  local st = B747_fmc_route_num(planCtr.num)
  local r = R.shown(st)
  local i = ctr_index(st, r)
  if not i then return nil end
  return st, r, i
end
-- each frame (B747.68.xt.fms.lua): a CDU's side ND turned to PLN with a
-- LEGS page up, the page's first waypoint the centre (estimate); with none
-- yet, the active route's first. True with an ND in PLN
local wasPlan = {}
local function plan_selected(fmsO)
  local id = fmsO.id
  local on = plan_mode(id)
  local n = fmsO.inCustomFMC and PAGE_NUM[fmsO.currentPage]
  if on and not wasPlan[id] and n then ctr_to_page(B747_fmc_route_num(n), fmsO.pgNo) end
  wasPlan[id] = on
end
function B747_cdu_plan_ctr_update()
  plan_selected(fmsL)
  plan_selected(fmsC)
  plan_selected(fmsR)
  local any = simDR_nd_mode_dial_capt == ND_PLN or simDR_nd_mode_dial_fo == ND_PLN
  if any and planCtr.num == 0 then ctr_to_page(B747_fmc_route, 1) end
  return any
end
fmsPages["LEGSHOLD"]=createPage("LEGSHOLD")
fmsPages["LEGSHOLD"].getNumPages=function(self)
  return num_pages(B747_fmc_route)
end
fmsPages["LEGSHOLD"].getPage=function(self,pgNo,fmsID)
  return legs_page(B747_fmc_route, pgNo, fmsFunctionsDefs["LEGSHOLD"], true)
end
fmsPages["LEGSHOLD"].getSmallPage=function(self,pgNo,fmsID)
  return legs_small(B747_fmc_route, pgNo, true)
end
fmsFunctionsDefs["LEGSHOLD"]={}
fmsFunctionsDefs["LEGSHOLD"]["exec"]={"rteexec", ""}

-- a waypoint over leg i (FMSPG p.82, p.91, p.141): an empty scratchpad
-- copies its identifier; DELETE deletes it (not the active waypoint in
-- the air, but the hold flown: FCOM p.1416); an entry on the active
-- route's first line is a DIRECT TO; HOLD AT XXXXX (a waypoint not in the
-- route: FCOM p.1414) its hold there
function fmsFunctions.legsfix(fmsO, value)
  local st = st_of(fmsO)
  local r = R.shown(st)
  local i = leg_index(fmsO.pgNo, tonumber(value))
  local l = r.legs[i]
  local sp = fmsO["scratchpad"]
  if sp == "" then
    if l and l.fix then fmsO["scratchpad"] = l.fix.ident end
    return
  end
  if sp == "DELETE" then
    if st.active and i == 1 and simDR_onGround == 0 and not R.is_hold(l) then fmsO["notify"] = "INVALID DELETE" return end
    B747_fmc_route_entry(fmsO, R.legs_delete(st, i))
    return
  end
  if st == B747_fmc_route and B747_cdu_hold_at_entry(fmsO, i) then return end
  if i > #r.legs + 1 then fmsO["notify"] = "INVALID ENTRY" return end
  local near = leg_start(st, r, i) or (i == 1 and airplane()) or r.origin
  local function dto_or_entry(p)
    if st.active and i == 1 then
      -- the route's course into it when it is later in the route
      local rc = nil
      local r = R.shown(st)
      for j = 1, #r.legs do
        local f = r.legs[j].fix
        if f and f.ident == p.ident and math.abs(f.lat - p.lat) < 1e-4 and math.abs(f.lon - p.lon) < 1e-4 then
          local from = R.leg_from(r, j)
          if from then
            local c = R.course(from.lat, from.lon, p.lat, p.lon)
            local var = B747_navdb.variation(B747_fmc_navdb, from.lat, from.lon)
            rc = math.floor((c - (var or 0)) % 360 + 0.5) % 360
          end
          break
        end
      end
      B747_fmc_route_entry(fmsO, R.direct_to(st, p, rc, airplane()))
    else
      B747_fmc_route_entry(fmsO, R.legs_entry(st, i, p))
    end
  end
  -- (2026-12-16) latitude or longitude reporting points ("W060-10": route
  -- model's parse_report; FCOM p.1251) on any line before the first:
  -- inserted from that line's leg to the destination in the route's order,
  -- on the active route's first leg only ahead of the airplane. Of that
  -- form out of range, without the first crossing from that line on or
  -- with none to add: INVALID ENTRY (estimate)
  local rp = R.parse_report(sp)
  if rp ~= nil then
    B747_fmc_route_entry(fmsO, (R.report_entry(st, i, rp, airplane())))
    return
  end
  -- (2026-12-16) an along-track waypoint (route model's parse_along: FCOM
  -- p.1251; FMSPG p.141, p.212-214) over its waypoint's line, inserted
  -- there; on the active route's first line a DIRECT TO it, its waypoint
  -- anywhere in the route. Over another line with its waypoint in the
  -- route: INVALID ENTRY (estimate); its waypoint not in the route: as
  -- before (a place/bearing/distance entry, NOT IN DATA BASE)
  local at = R.parse_along(sp)
  if at then
    local k = (l and l.fix and not l.disc and l.fix.ident == at.place) and i or nil
    if not k and st.active and i == 1 then k = R.along_place(r, at.place) end
    if k then
      local err, f = R.along_entry(st, k, at)
      if err or not (st.active and i == 1) then B747_fmc_route_entry(fmsO, err) return end
      dto_or_entry(f)
      return
    end
    if R.along_place(r, at.place) then fmsO["notify"] = "INVALID ENTRY" return end
  end
  B747_fmc_with_fix(fmsO, sp, near, dto_or_entry, st)
end

-- a speed and altitude constraint "XXX/", "XXX/ALT", "/ALT" or "ALT", ALT
-- an altitude with A, B or a block "220A240B" (either way round) (FCOM
-- p.1332; FMSPG p.125-128)
local function parse_alt_kind(s)
  local a1, a2 = s:match("^(%-?F?L?%d+)A(F?L?%d+)B$")
  local b1, b2 = s:match("^(F?L?%d+)B(%-?F?L?%d+)A$")
  if a1 or b1 then
    local lo, hi
    if a1 then lo, hi = B747_cdu_model.parse_alt(a1), B747_cdu_model.parse_alt(a2)
    else hi, lo = B747_cdu_model.parse_alt(b1), B747_cdu_model.parse_alt(b2) end
    if not (lo and hi) or lo >= hi then return nil end
    return lo, hi, "AB"
  end
  -- (2026-11-05) S: a planned step climb (FCOM p.1332)
  local a, k = s:match("^(%-?F?L?%d+)([ABS]?)$")
  local ft = a and B747_cdu_model.parse_alt(a)
  if not ft then return nil end
  return ft, nil, k
end
local function parse_constraint(s)
  local spd, alt = s:match("^(%d*)/(.*)$")
  if not spd then spd, alt = "", s end
  local c = {}
  if spd ~= "" then
    if not spd:match("^%d%d%d$") then return nil end
    c.spd = tonumber(spd)
  end
  if alt ~= "" then
    c.alt, c.alt2, c.akind = parse_alt_kind(alt)
    if not c.alt then return nil end
  end
  if not (c.spd or c.alt) then return nil end
  return c
end
-- the RTE HOLD page's SPD/TGT ALT too (step 7b)
B747_cdu_parse_constraint = parse_constraint
function fmsFunctions.legscons(fmsO, value)
  local st = st_of(fmsO)
  local i = leg_index(fmsO.pgNo, tonumber(value))
  local l = R.shown(st).legs[i]
  local sp = fmsO["scratchpad"]
  if sp == "" then
    local t = l and l.fix and R.constraint_text(l, fl_above(st, R.shown(st), i))
    if t then fmsO["scratchpad"] = t end
    return
  end
  if sp == "DELETE" then
    B747_fmc_route_entry(fmsO, R.delete_constraint(st, i))
    return
  end
  local c = parse_constraint(sp)
  if not c then fmsO["notify"] = "INVALID ENTRY" return end
  -- (2026-11-05) "XXXS": a planned step climb, no speed with it
  if c.akind == "S" then
    if c.spd then fmsO["notify"] = "INVALID ENTRY" return end
    B747_fmc_route_entry(fmsO, R.set_step(st, i, c.alt, crz_alt()))
    return
  end
  B747_fmc_route_entry(fmsO, R.set_constraint(st, i, c, crz_alt()))
end

-- ABEAM PTS> (FCOM p.1334; FMSPG p.138): the abeam points made, the
-- scratchpad as it is (a prompt)
function fmsFunctions.legsabeam(fmsO, value)
  if not R.abeam_offered(B747_fmc_route) then return end
  local err = R.abeam_points(B747_fmc_route, airplane())
  if err then fmsO["notify"] = err return end
  B747_fmc_route_changed()
end

-- INTC CRS: a course (0-360) or, with an empty scratchpad, the route's
-- course offered (FMSPG p.143-144)
-- RTE COPY> (FCOM p.1334; FMSPG p.135): the active route into the other
function fmsFunctions.legscopy(fmsO, value)
  if not R.copy_offered(B747_fmc_route) then return end
  local err = R.copy_active(B747_fmc_route, B747_fmc_route2)
  if err then fmsO["notify"] = err end
end

function fmsFunctions.legsintc(fmsO, value)
  local d = dto_mod(B747_fmc_route)
  if not d then return end
  local sp = fmsO["scratchpad"]
  local crs
  if sp == "" then
    crs = d.route_crs
  else
    crs = B747_cdu_model.parse_int(sp, 0, 360)
  end
  if not crs then fmsO["notify"] = "INVALID ENTRY" return end
  B747_fmc_route_entry(fmsO, R.intc_crs(B747_fmc_route, crs))
end
