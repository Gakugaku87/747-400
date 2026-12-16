-- the title: the FMC's flight number from the RTE page (FCOM p.1371;
-- 6-1/6-2 step 3c). (2026-12-01, MOD audit group 6) in FCOM's columns
-- (B747_cdu_model.title: "  TBC12345 PROGRESS 1/3 ", FCOM p.1371, p.1374,
-- p.1377, p.1380; FMSPG p.146's "NW73" from column 4 the same); before,
-- the flight number right-aligned in columns 1-8 (TBC12345 PROGRESS 1-17)
local function progress_title()
  local fltno=string.gsub(fmsModules["data"]["fltno"],"%s+$","")
  if fltno=="" or string.find(fltno,"^%-+$") then return B747_cdu_model.title("PROGRESS") end
  return B747_cdu_model.title(fltno.." PROGRESS")
end
-- (6-1/6-2 step 9h5a) the pages: the 109's three with RTA PROGRESS 3/3,
-- the 570's two (FCOM p.1375's PROGRESS 1/2: no RTA)
local function prog_pages() return B747DR_fms_engine_type == 1 and 2 or 3 end
local function lr(l, r) return l .. string.rep(" ", math.max(1, 24 - string.len(l) - string.len(r))) .. r end
-- RTA PROGRESS's title: (2026-12-01, MOD audit group 6) in FCOM's columns
-- ("  ACT RTA PROGRESS", 3-18: FCOM p.1383; B747_cdu_model.title); before,
-- centred in the 22 columns before the page number (4-19; s158's 24 had
-- run ACT RTA PROGRESS into 3/3)
local function centre(t)
  return B747_cdu_model.title(t)
end
-- (step 9h5a) RTA PROGRESS (FCOM p.1383-1385; FMSPG p.3.4-52~55; before,
-- fixed text): ACT, MOD or no word in the title; 1L FIX (boxes with a
-- route, blank with ENG OUT), 1R RTA (boxes after the FIX, its title
-- then), 2R ALT/ETA (the predictions' at the FIX in the active route; the
-- route's modification's with one: 2026-12-01, 2-7),
-- 5L MAX SPD (.880 small by default; 2026-12-01, the MOD audit 2-6: FCOM
-- p.1383 (11.42.39)'s figure has it on the line above the dashes, item 3
-- at the fifth key, FMSPG p.181 "5L MAX SPD"; before, 3L), 6L <ERASE with
-- a modification, 6R PRIOR RTA>; 2L RTA SPD's speed with step 9h5b. Its
-- large lines or (small) its small ones; the keys' functions set with the
-- large
local function rta_page(small)
  local R = B747_rta_model
  local s = B747_fms_rta()
  local avail = B747_fms_rta_avail()
  local r = avail and R.shown(s) or nil
  local L, S = {}, {}
  for i = 1, 13 do L[i], S[i] = string.rep(" ", 24), string.rep(" ", 24) end
  local word = (avail and s.mod) and "MOD " or ((avail and s.active) and "ACT " or "")
  L[1] = centre(word .. "RTA PROGRESS")
  S[1] = "                    3/3 "
  local route = B747_fmc_route.active or B747_fmc_route.mod ~= nil
  S[2] = lr(" FIX", r and "RTA" or "")
  L[3] = lr(r and r.fix or ((avail and route) and "*****" or ""),
    r and (r.time and R.time_text(r.time, r.suffix) or "*******") or "")
  -- ALT/ETA: the predictions' altitude (FL at or above the transition
  -- altitude) and ETA (a tenth of a minute) at the FIX. (2026-12-01, the
  -- MOD audit 2-7) with a modification of the active route, its own
  -- predictions at the FIX on it (B747_fms_mod_preds; blank while they are
  -- being made): FCOM p.1383 (11.42.39) the FIX a waypoint "in the active
  -- or pending active route", p.1384 ALT/ETA "predicted altitude and ETA
  -- at RTA fix"; the modified route's as PROGRESS's MOD line (FCOM p.1372
  -- (11.42.28)) is an estimate. Before, the active route's index alone: a
  -- FIX only on the modification blank, one on both the active route's
  local altEta = ""
  local pred = B747_fms_preds()
  local i = r and B747_fms_rta_leg(r.fix)
  local st = B747_fmc_route
  if r and st.active and st.mod then
    pred, i = (B747_fms_mod_preds()), B747_fms_rta_leg(r.fix, st.mod)
  end
  local p = (pred and i) and pred.pts[i] or nil
  if p then
    local _, h, m, frac = get_ETA_for_Distance(0, p.t)
    local ta = tonumber(fmsModules["data"]["transalt"]) or 18000
    local alt = p.h >= ta - 1 and string.format("FL%03d", math.floor(p.h / 100 + 0.5))
      or string.format("%d", math.floor(p.h / 10 + 0.5) * 10)
    altEta = string.format("%s/%02d%02d.%dz", alt, h, m, math.min(9, math.floor(frac * 10)))
  end
  S[4] = lr(" RTA SPD", r and "ALT/ETA" or "")
  -- (step 9h5b) RTA SPD: the active RTA's cruise Mach
  local rm = B747_fms_rta_mach()
  -- (2026-12-01, MOD audit group 6) ALT/ETA ending at column 23 under
  -- the RTA's time, column 24 blank (".878      FL370/1734.5z ": FCOM
  -- p.1383's figure, small there, large in FMSPG p.181: the font kept);
  -- before, to column 24
  L[5] = lr((rm and s.mod == nil) and string.format(".%03d", math.floor(rm * 1000 + 0.5)) or "", altEta ~= "" and (altEta .. " ") or "")
  S[10] = lr(" MAX SPD", "")
  local mach = string.format(".%03d", math.floor(R.max(s) * 1000 + 0.5))
  if s.max then L[11] = lr(mach, "") else S[11] = lr(mach, "") end
  L[12] = "------------------------"
  local erase = B747_fmc_route.mod ~= nil or B747_fms_eo().mod ~= nil or s.mod ~= nil
  local prior = avail and R.prior_shown(s, B747_fms_rta_in_route)
  L[13] = lr(erase and "<ERASE" or "", prior and "PRIOR RTA>" or "")
  if not small then
    local defs = fmsFunctionsDefs["PROGRESS"]
    defs["L1"], defs["R1"], defs["L5"] = {"rtafix", ""}, {"rtatime", ""}, {"rtamax", ""}
    defs["L6"] = erase and {"rteerase", ""} or nil
    defs["R6"] = prior and {"rtaprior", ""} or nil
  end
  return small and S or L
end
-- (step 9h5a) RTA PROGRESS's entries (FCOM p.1383-1384): FIX a waypoint
-- in the route (INVALID ENTRY else, an estimate; and with ENG OUT), the
-- time after a FIX, MAX SPD .100-.990; DELETE: an active RTA ended (FIX,
-- time), a modification's FIX dropped or its time boxes, MAX SPD .880
local function rta_done(fmsO, was)
  fmsO["scratchpad"] = ""
  -- (step 9h5b) an active RTA ended by DELETE: ECON again (FCOM p.1384)
  if was and not B747_fms_rta().active then fmsFunctions.vnavspd(fmsO, "crz") end
  B747_fms_preds_now()
end
function fmsFunctions.rtafix(fmsO, value)
  local sp = fmsO["scratchpad"]
  local R, s = B747_rta_model, B747_fms_rta()
  local was = s.active ~= nil
  if sp == "" then return end
  if not B747_fms_rta_avail() then fmsO["notify"] = "INVALID ENTRY" return end
  if sp == "DELETE" then
    if not R.shown(s) then fmsO["notify"] = "INVALID DELETE" return end
    R.delete_fix(s)
  elseif B747_fms_rta_in_route(sp) then
    R.enter_fix(s, sp)
  else
    fmsO["notify"] = "INVALID ENTRY"
    return
  end
  rta_done(fmsO, was)
end
function fmsFunctions.rtatime(fmsO, value)
  local sp = fmsO["scratchpad"]
  local R, s = B747_rta_model, B747_fms_rta()
  local was = s.active ~= nil
  if sp == "" then return end
  if not (B747_fms_rta_avail() and R.shown(s)) then fmsO["notify"] = sp == "DELETE" and "INVALID DELETE" or "INVALID ENTRY" return end
  if sp == "DELETE" then
    R.delete_time(s)
  else
    local t, suffix = R.parse_time(sp)
    if not t then fmsO["notify"] = "INVALID ENTRY" return end
    R.enter_time(s, t, suffix)
  end
  rta_done(fmsO, was)
end
function fmsFunctions.rtamax(fmsO, value)
  local sp = fmsO["scratchpad"]
  local R, s = B747_rta_model, B747_fms_rta()
  if sp == "" then return end
  if sp == "DELETE" then
    R.set_max(s, nil)
  else
    local d = string.match(sp, "^%.(%d%d?%d?)$")
    local mach = d and tonumber(d) / 10 ^ string.len(d)
    if not (mach and mach >= R.MAX_LO - 1e-9 and mach <= R.MAX_HI + 1e-9) then fmsO["notify"] = "INVALID ENTRY" return end
    R.set_max(s, mach)
  end
  rta_done(fmsO)
end
function fmsFunctions.rtaprior(fmsO, value)
  if B747_rta_model.prior(B747_fms_rta(), B747_fms_rta_in_route) then rta_done(fmsO) end
end
-- (6-1/6-2 step 11a) PROGRESS 2 (FCOM p.1377-1382): H/WIND or T/WIND,
-- WIND (true), X/WIND (L, R); XTK ERROR (L, R of the active route; blank
-- without one), VTK ERROR (above +, below -: the VNAV path's in the
-- descent, else blank); TAS, FUEL USED TOT, SAT; each engine's FUEL USED;
-- <USE and USE> with FUEL DISAGREE; TOTALIZER and CALCULATED (blank by
-- USE CALCULATED or a MANUAL entry, USE TOTALIZER). FUEL USED and the
-- quantities B747.68.fuel_model.lua's (B747_fms_fuel). KT, NM, FT and C
-- small, FUEL USED's TOT small (FCOM p.1380's figure). Before: KT and NM
-- large, VTK ERROR +**FT always, FUEL USED since the load, both
-- quantities the totalizer's, <USE and USE> always
local function put(line, col, text)
  return line:sub(1, col - 1) .. text .. line:sub(col + #text)
end
-- PROGRESS 2's <USE and USE> (5L, 5R) with FUEL DISAGREE; (2026-12-01,
-- the MOD audit 2-6) set at each drawing of the page, its cached lines'
-- too: RTA PROGRESS's MAX SPD is 5L now, and the keys are one table for
-- the CDUs (B744.createfms.lua's copy after each CDU's drawing)
local function prog2_keys(o)
  local defs = fmsFunctionsDefs["PROGRESS"]
  if o.disagree then
    defs["L5"], defs["R5"] = {"fueluse", "TOTALIZER"}, {"fueluse", "CALCULATED"}
  else
    defs["L5"], defs["R5"] = nil, nil
  end
end
function prog2(mult)
  local L, S = {}, {}
  for i = 1, 13 do L[i], S[i] = string.rep(" ", 24), string.rep(" ", 24) end
  L[1] = progress_title()
  S[1] = string.format("                    2/%d ", prog_pages())
  -- the wind, relative to the heading; its direction true
  local spd = simDR_wind_speed
  local wTrue = (simDR_wind_degrees - ((simDR_fms_mag_psi - simDR_fms_true_psi + 180) % 360 - 180)) % 360
  local rel = math.rad(wTrue - simDR_fms_true_psi)
  local head, cross = spd * math.cos(rel), spd * math.sin(rel)
  S[2] = (head < 0 and " T/WIND" or " H/WIND") .. "   WIND    X/WIND"
  L[3] = put(L[3], 1, string.format("%3d", math.floor(math.abs(head) + 0.5)))
  S[3] = put(S[3], 4, "KT")
  L[3] = put(L[3], 9, string.format("%03d`/%3d", math.floor(wTrue + 0.5) % 360, math.floor(spd + 0.5)))
  L[3] = put(L[3], 19, string.format("%s%3d", cross >= 0 and "R" or "L", math.floor(math.abs(cross) + 0.5)))
  S[3] = put(S[3], 23, "KT")
  -- the track errors
  S[4] = " XTK ERROR     VTK ERROR"
  if B747_fmc_route.active then
    local x = string.format("%s %.1f", B747DR_fms_lnav_xtk < 0 and "L" or "R", math.abs(B747DR_fms_lnav_xtk))
    L[5] = put(L[5], 1, x)
    S[5] = put(S[5], #x + 1, "NM")
  end
  local vtk = B747_fms_vtk()
  if vtk then
    local v = string.format("%+d", math.floor(vtk + 0.5))
    L[5] = put(L[5], 23 - #v, v)
    S[5] = put(S[5], 23, "FT")
  end
  -- TAS, FUEL USED, SAT
  local o = B747_fms_fuel().out
  S[6] = " TAS    FUEL USED    SAT"
  L[7] = put(L[7], 1, string.format("%3d", math.floor(B747DR_TAS_pilot + 0.5)))
  S[7] = put(S[7], 4, "KT")
  -- (2026-12-01, MOD audit group 6) TOT's value right-aligned in 13-17
  -- ("470KT   TOT  51.3  -25`C": FCOM p.1380's figure, FMSPG p.149's "TOT
  -- 24.7"); before, in 13-16
  if o.show_calc and o[5] then S[7] = put(S[7], 9, string.format("TOT %5.1f", o[5] * mult / 1000)) end
  local sat = string.format("%d`", math.floor(simDR_air_temp + 0.5))
  L[7] = put(L[7], 24 - #sat, sat)
  S[7] = put(S[7], 24, "C")
  S[8] = "   1     2      3     4 "
  if o.show_calc and o[1] then
    L[9] = string.format(" %4.1f  %4.1f   %4.1f  %4.1f", o[1] * mult / 1000, o[2] * mult / 1000, o[3] * mult / 1000, o[4] * mult / 1000)
  end
  -- the quantities and the prompts
  if o.disagree then L[11] = "<USE                USE>" end
  prog2_keys(o)
  S[11] = "        FUEL QTY        "
  S[12] = " TOTALIZER    CALCULATED"
  if o.fqis and o.show_totalizer then L[13] = put(L[13], 1, string.format("%5.1f", o.fqis * mult / 1000)) end
  if o.calc and o.show_calc then L[13] = put(L[13], 20, string.format("%5.1f", o.calc * mult / 1000)) end
  return L, S
end
function fmsFunctions.fueluse(fmsO, value) B747_fms_fuel_choose(value) end
-- (step 9h5a) NEXT and PREV within the pages, the last's NEXT the first and
-- the first's PREV the last (FMSPG p.3.4-52: RTA PROGRESS by PREV from 1/3;
-- before, X-Plane's own CDU's keys, PREV from 1/3 to a page 0)
function fmsFunctions.progpage(fmsO, value)
  local n = prog_pages()
  if value == "next" then
    fmsO["targetpgNo"] = fmsO["pgNo"] < n and fmsO["pgNo"] + 1 or 1
  else
    fmsO["targetpgNo"] = fmsO["pgNo"] > 1 and fmsO["pgNo"] - 1 or n
  end
end
fmsPages["PROGRESS"]=createPage("PROGRESS")
--[[
fmsPages["PROGRESS"].getPage=function(self,pgNo,fmsID)
  local l1=cleanFMSLine(B747DR_srcfms[fmsID][1])
  local page=string.sub(l1,22,22)
  local l10="                        "
  local l11="                        " 
  local l13="                        "
  if page=="1" then
        l13="                POS REF>"
	fmsFunctionsDefs["PROGRESS"]["R6"]={"setpage_no","POSINIT_2"}
	if B747BR_tod>0 and B747BR_totalDistance>B747BR_tod then
	  local dist=B747BR_totalDistance-B747BR_tod
	  l10=" TOP OF DES             "
	  l11="T/D      ".. string.format("%5d",dist) ..""
	end
  else
     
      fmsFunctionsDefs["PROGRESS"]["R6"]=nil
  end
  
  local page={
  l1,
  cleanFMSLine(B747DR_srcfms[fmsID][2]),
  cleanFMSLine(B747DR_srcfms[fmsID][3]),
  cleanFMSLine(B747DR_srcfms[fmsID][4]),
  cleanFMSLine(B747DR_srcfms[fmsID][5]),
  cleanFMSLine(B747DR_srcfms[fmsID][6]),
  cleanFMSLine(B747DR_srcfms[fmsID][7]),
  cleanFMSLine(B747DR_srcfms[fmsID][8]),
  cleanFMSLine(B747DR_srcfms[fmsID][9]),
  l10,
  l11,
  cleanFMSLine(B747DR_srcfms[fmsID][12]),
  l13,
  }
  return page 
  
end
]]--
local lastPageNum={}
local lastPage={}
function refreshPages()
  lastPageNum={}
end

-- page 1 from the trajectory predictions (6-1/6-2 step 8d; notes/
-- ATA-34-61-FMC.md §48; FCOM p.1371-1373): TO the active waypoint, NEXT
-- the one after, DEST, each with its distance to go, ETA and fuel; the
-- speed's mode; 5R the next of the T/C (in the climb), the STEP CLB, the
-- T/D and the E/D with its ETA and distance (before: the ND's distances
-- over the greater of 275 kt and the ground speed, the present fuel flow,
-- the A/P's T/D)
local progEvent, progSpdLabel = "T/D", " SEL SPD"
-- (2026-12-01, MOD audit group 6) 5R's NM in small font at 23-24 (FCOM
-- p.1371's figure ".780        1402z/  82NM": the time in 13-16, z at
-- 17, the slash at 18, the distance right-aligned in 19-22; FMSPG p.146's
-- "1313z/1129NM"); before, right-aligned to 24 with NM large. True while
-- page 1's 5R shows a time and distance
local progEvNM = false
local PROG_NM_SMALL = "                      NM"
local function progress_pred(pred, mult)
  local legs = B747_fmc_route.rte.legs
  local to, nxt
  for i, l in ipairs(legs) do
    if l.fix and pred.pts[i] then
      if not to then to = i elseif not nxt then nxt = i break end
    end
  end
  local function eta(t)
    local _, h, m = get_ETA_for_Distance(0, t)
    return string.format("%02d%02d", h, m)
  end
  -- the fuel blank with CRZ ALT at or above MAX (ATA34_2 p.611; 2026-11-05
  -- review 4)
  local function fuel(kg)
    if pred.no_fuel then return "     " end
    return string.format("%5.1f", kg * mult / 1000)
  end
  -- (2026-12-16) the name in columns 1-7 (a latitude/longitude waypoint's
  -- seven characters, N47W008: FCOM p.1250 (11.31.16)), DTG to column 12
  -- as before (FCOM p.1371 (11.42.27)'s figure); before, "%-5s   ": a
  -- seven-character name pushed the line to 26 columns
  local function row(name, p)
    if not p then return string.format("%-7s", name or "") end
    return string.format("%-7s %4d %s  %s", name, math.floor(p.x + 0.5), eta(p.t), fuel(p.fuel))
  end
  local toRow = to and row(legs[to].fix.ident, pred.pts[to]) or ""
  local nextRow = nxt and row(legs[nxt].fix.ident, pred.pts[nxt]) or ""
  -- (2026-12-01) with a modification of the active route, its destination
  -- and predictions (the line titled MOD: FCOM p.1372 (11.42.28); FMSPG
  -- p.147: relative to the modified route), dashes while they are being
  -- made or without them (FMSPG p.125); TO and NEXT the active route's
  local st = B747_fmc_route
  local dest = (st.mod or st.rte).dest
  local dp, nf = pred.dest, pred.no_fuel
  if st.mod then
    local mp = B747_fms_mod_preds()
    dp, nf = mp and mp.dest, mp and mp.no_fuel
  end
  local destRow = dp and string.format("%-4s    %4d %s  %s", dest and dest.ident or "", math.floor(dp.x + 0.5),
    eta(dp.t), nf and "     " or string.format("%5.1f", dp.fuel * mult / 1000))
    or string.format("%-4s     --- ----  ---.-", dest and dest.ident or "")
  local ex, et
  -- (step 9h4b) LEVEL AT in the engine-out driftdown, its level off (FCOM
  -- p.1373; FMSPG p.3.4-19); TO T/C on the ground and in the climb, by the
  -- FMC's phase (step 9d3; before, the AP's old flightPhase); none of them:
  -- blank (before, the last one's title stayed)
  progEvent = ""
  if pred.lvl_dd and B747_fms_vnav_dd() then
    progEvent, ex, et = "LEVEL AT", pred.lvl, pred.lvl_t
  elseif pred.tc and (B747_fms_vnav_page()) < 2 then
    progEvent, ex, et = "T/C", pred.tc, pred.tc_t
  elseif pred.sc[1] then
    progEvent, ex, et = "STEP CLB", pred.sc[1], pred.sc_t[1]
  elseif pred.td then
    progEvent, ex, et = "T/D", pred.td, pred.td_t
  elseif pred.ed then
    progEvent, ex, et = "E/D", pred.ed, pred.ed_t
  end
  local evText = ex and string.format("%sz/%4d", eta(et), math.floor(ex + 0.5)) or ""
  progEvNM = ex ~= nil
  -- the speed: the A/P's target, its mode's label by the FMC's phase (step
  -- 9d3; before, the AP's old flightPhase), MCP SPD in speed intervention
  -- (ATA34_2 p.568)
  local modeId = ({[1] = "clbspdmode", [2] = "crzspdmode", [3] = "desspdmode"})[(B747_fms_vnav_page())] or "clbspdmode"
  local mode = fmsModules["data"][modeId]
  -- (step 9h4b) E/O SPD with ENG OUT active (FCOM p.1372; FMSPG p.3.4-19);
  -- (step 9h5b) RTA SPD with an RTA active in the cruise
  progSpdLabel = B747_fms_spd_int() and " MCP SPD" or B747_fms_eo().active and " E/O SPD"
    or (B747_fms_rta_mach() and (B747_fms_vnav_page()) == 2) and " RTA SPD" or mode == "S" and " SEL SPD"
    or mode == "L" and " LRC SPD" or " ECON SPD"
  local selSpd=string.format("%3dkt ",simDR_autopilot_airspeed_kts)
  if simDR_autopilot_airspeed_is_mach==1 then
    -- (step 9h4b) a Mach as .XXX (FCOM p.1371; before, 0.827)
    selSpd=string.format(".%03d ",math.floor(simDR_autopilot_airspeed_kts_mach*1000+0.5))
  end
  return {
    progress_title(),
    "                        ",
    "                        ",
    "                        ",
    toRow,
    "                        ",
    nextRow,
    "                        ",
    destRow,
    "                        ",
    selSpd .. string.rep(" ", math.max(1, 22 - #selSpd - #evText)) .. evText .. "  ",
    "------------------------",
    "<POS REPORT     POS REF>"
  }
end
fmsPages["PROGRESS"].getPage=function(self,pgNo,fmsID)
  --print(avocatd:test())
  if simDR_onGround == 1 then
    B747DR_last_waypoint_fuel=simDR_fueL_tank_weight_total_kg
  end
  -- (step 9h5a) RTA PROGRESS's keys on page 3 only. (2026-11-24, stage 4
  -- review CDU-1) pages 1 and 2's keys before the lines kept for a second:
  -- each CDU's keys are a copy of the page's after its drawing
  -- (B744.createfms.lua), and with them set only when the lines were made
  -- PROGRESS 1/3 had RTA PROGRESS's (3/3 on the other CDU). (2026-12-01,
  -- the MOD audit 2-6) MAX SPD's 5L: page 1 none at 5L and 5R, page 2 its
  -- <USE and USE> (prog2_keys) also when its lines are the cached ones
  if pgNo~=3 then
    fmsFunctionsDefs["PROGRESS"]["L1"]=nil
    fmsFunctionsDefs["PROGRESS"]["R1"]=nil
  end
  if pgNo==1 then
    fmsFunctionsDefs["PROGRESS"]["L5"]=nil
    fmsFunctionsDefs["PROGRESS"]["R5"]=nil
    fmsFunctionsDefs["PROGRESS"]["L6"]={"setpage","POSREPORT"}
    fmsFunctionsDefs["PROGRESS"]["R6"]={"setpage","POSINIT_2"}
  elseif pgNo==2 then
    prog2_keys(B747_fms_fuel().out)
    fmsFunctionsDefs["PROGRESS"]["L6"]=nil
    fmsFunctionsDefs["PROGRESS"]["R6"]=nil
  end
  if lastPageNum[fmsID]~=nil and lastPageNum[fmsID]==pgNo then
    if is_timer_scheduled(refreshPages)==false then
      run_after_time(refreshPages,1.0)
    end
    return lastPage[fmsID]
  end
  local mult=1.0
    if simConfigData["data"].SIM.weight_display_units == "LBS" then
      mult=simConfigData["data"].SIM.kgs_to_lbs
    end
  if pgNo==1 then
    local pred = B747_fms_preds()
    if pred then
      lastPage[fmsID] = progress_pred(pred, mult)
      lastPageNum[fmsID]=1
      return lastPage[fmsID]
    end
    progEvent, progSpdLabel = nil, " SEL SPD"
    local ffkgs = (simDR_eng_fuel_flow_kg_sec[0] + simDR_eng_fuel_flow_kg_sec[1] + simDR_eng_fuel_flow_kg_sec[2] + simDR_eng_fuel_flow_kg_sec[3])
    if simDR_onGround == 1 then
      B747DR_last_waypoint_fuel=simDR_fueL_tank_weight_total_kg
      ffkgs=3.1
    end
    local toFuel="---.-"
    local nextFuel="---.-"
    local dtgTO=" ---"
    local dtgNext=" ---"
    local meters_per_second_to_kts = 1.94384449
    local default_speed = 275 -- kt (FMC-21; the predictions come in step 8)
    local actual_speed = simDR_groundspeed * meters_per_second_to_kts
    local distToNext=tonumber(string.sub(B747DR_ND_waypoint_distance,1,5))
    --print("B747DR_ND_waypoint_distance "..string.sub(B747DR_ND_waypoint_distance,1,5))
    local time_to_waypoint=0
    if B747DR_ND_current_waypoint~="-----" and distToNext~=nil then
      dtgTO=string.format("%4d",distToNext)
      
      time_to_waypoint = (distToNext / math.max(default_speed, actual_speed)) * 3600
      f_used_toNext=time_to_waypoint*ffkgs
      toFuel=string.format("%5.1f",((simDR_fueL_tank_weight_total_kg-f_used_toNext)*mult/1000))
      --print("time_to_waypoint "..time_to_waypoint)
    end
    --local distToNext2=tonumber(string.sub(B747DR_ND_waypoint_distance,1,5))
    if B747DR_next_waypoint~="-----" and B747DR_next_waypoint_dist>0 and B747DR_ND_current_waypoint~="-----" and distToNext~=nil then
      --print("B747DR_next_waypoint_dist "..B747DR_next_waypoint_dist)
      time_to_waypoint = time_to_waypoint+((B747DR_next_waypoint_dist / math.max(default_speed, actual_speed)) * 3600)
      dtgNext=string.format("%4d",distToNext+B747DR_next_waypoint_dist)
      f_used_toNext=time_to_waypoint*ffkgs
      nextFuel=string.format("%5.1f",((simDR_fueL_tank_weight_total_kg-f_used_toNext)*mult/1000))
      --print("time_next_waypoint "..time_to_waypoint)
    end
    local todText="----z/----  "
    progEvNM = true
    if B747BR_tod>0 and B747BR_totalDistance>B747BR_tod then
      local dist=B747BR_totalDistance-B747BR_tod
      -- (2026-11-09's audit) T/C by the FMC's phase, as with the
      -- predictions (before, the AP's old flightPhase, 13 writers)
      if B747BR_toc>=0 and dist > B747BR_toc and (B747_fms_vnav_page()) < 2 then
        dist=B747BR_toc
      end
      local hours = 0
      local mins = 0
      local secs = 0
      local time_to_TOD =0
      time_to_TOD,hours,mins,secs = get_ETA_for_Distance(dist,0)
      todText=string.format("%02d%02dz/%4d  ", hours, mins,dist)
    end
    local destText=" --- ----   --.-"
    if B747BR_totalDistance>0 then
      local dist=B747BR_totalDistance
      local hours = 0
      local mins = 0
      local secs = 0
      local time_to_DEST =0
      time_to_DEST,hours,mins,secs = get_ETA_for_Distance(dist,0)
      local f_used_toDest=time_to_DEST*ffkgs
      destText=string.format("%16s",string.format("%4d %02d%02d  %5.1f",dist, hours, mins,((simDR_fueL_tank_weight_total_kg-f_used_toDest)*mult/1000)))
    end
    local selSpd=string.format("%3dkt ",simDR_autopilot_airspeed_kts)
    if simDR_autopilot_airspeed_is_mach==1 then
      selSpd=string.format("%-5.3f ",simDR_autopilot_airspeed_kts_mach)
    end
    lastPage[fmsID]= {
    progress_title(),
    "                        ",
    "                        ",
    "                        ",
    string.format("%-7s ",B747DR_ND_current_waypoint)..dtgTO.." ".. string.sub(B747DR_ND_waypoint_eta,1,4).."  "..toFuel ,
    "                        ",
    string.format("%-7s ", B747DR_next_waypoint)..dtgNext.." ".. string.sub(B747DR_next_waypoint_eta,1,4).."  "..nextFuel,
    "                        ",
    B747DR_destination.."    "..destText,
    "                        ",
    selSpd.."      "..todText, 
    "------------------------",
    "<POS REPORT     POS REF>"
    }
    lastPageNum[fmsID]=1
    return lastPage[fmsID]

  elseif pgNo==2 then
    -- (step 11a) PROGRESS 2: prog2's
    lastPage[fmsID]=prog2(mult)
    lastPageNum[fmsID]=2
    return lastPage[fmsID]
  elseif pgNo==3 then
    -- (step 9h5a) RTA PROGRESS, made again each time (its entries at once)
    lastPageNum[fmsID]=nil
    return rta_page(false)
  end
end

fmsPages["PROGRESS"].getSmallPage=function(self,pgNo,fmsID)
  local mult=1.0
    if simConfigData["data"].SIM.weight_display_units == "LBS" then
      mult=simConfigData["data"].SIM.kgs_to_lbs
    end 
  if pgNo==1 then 
    local fuel_ata=string.format("%5.1f",(B747DR_last_waypoint_fuel*mult/1000))
    local toText=progEvent
    if not toText then
      toText="T/D"
      local dist=B747BR_totalDistance-B747BR_tod
      -- (2026-11-09's audit) T/C by the FMC's phase, as with the
      -- predictions (before, the AP's old flightPhase, 13 writers)
      if B747BR_toc>=0 and dist > B747BR_toc and (B747_fms_vnav_page()) < 2 then
        toText="T/C"
      end
    end
    -- (step 9h4b) LEVEL AT alone (estimate: FCOM p.1373 lists it with the
    -- TO line's titles); none: blank
    local toPart=(toText=="" and "") or (toText=="LEVEL AT" and toText) or "TO "..toText
    local label=progSpdLabel..string.rep(" ",math.max(1,24-#progSpdLabel-#toPart))..toPart
    -- (2026-12-01, the MOD audit 2-8) LAST's ALT: the altitude where it was
    -- passed (B747.68.xt.fms.lua's waypoint_eta_display), in columns 8-12
    -- (FCOM p.1371 (11.42.27)'s figure: "CYN    FL244 1332Z  53.8"; p.1374
    -- (11.42.30) and the text: "last waypoint identifier and altitude
    -- (ALT)"), FLXXX above the transition altitude (the descent's
    -- transition level when passed in the descent, as the LEGS pages'),
    -- else feet to the nearest 10 (estimate, as RTA PROGRESS's ALT/ETA);
    -- blank before a waypoint is passed. Before, no altitude. (2026-12-16)
    -- The name in columns 1-7 (seven characters, N47W008: FCOM p.1250
    -- (11.31.16)); before, five and two spaces: a longer name pushed ALT
    local last=B747DR_last_waypoint
    local altText=""
    local ft=B747DR_last_waypoint_alt
    if type(ft)=="number" and type(last)=="string" and last~="" and last~="-----" then
      local ta=(B747DR_last_waypoint_des and B747_fms_trans_lvl and B747_fms_trans_lvl()) or tonumber(fmsModules["data"]["transalt"]) or 18000
      altText=B747_cdu_model.format_alt(math.floor(ft/10+0.5)*10,ta)
    end
    return {
string.format("                    1/%d ", prog_pages()),
" LAST   ALT   ATA   FUEL",
string.format("%-7s%5s %sz %s", last, altText, string.sub(B747DR_waypoint_ata,1,4), fuel_ata),
" TO      DTG  ETA       ",
"                 Z      ",
" NEXT                   ",
"                 Z      ",
-- (2026-12-01) MOD with a modification of the active route (FCOM p.1372
-- (11.42.28): "a modification has been made on another page"), on the
-- predictions' page (progress_pred)
string.format("%-24s", (B747_fmc_route.mod and B747_fms_preds()) and " MOD" or " DEST"),
"                 Z      ",
label,
progEvNM and PROG_NM_SMALL or "                        ",
"                        ",
"                        "
}
elseif pgNo==2 then
  local _,S=prog2(mult)
  return S
	elseif pgNo==3 then return rta_page(true)
end
end
fmsPages["PROGRESS"].getNumPages=function(self)
  return prog_pages()
end

fmsFunctionsDefs["PROGRESS"]={}
-- (step 9h5a) the FMC's NEXT, PREV and EXEC (before, X-Plane's CDU's)
fmsFunctionsDefs["PROGRESS"]["next"]={"progpage","next"}
fmsFunctionsDefs["PROGRESS"]["prev"]={"progpage","prev"}
fmsFunctionsDefs["PROGRESS"]["exec"]={"rteexec",""}
--[[
fmsFunctionsDefs["PROGRESS"]["L1"]={"setdata",""}
fmsFunctionsDefs["PROGRESS"]["L2"]={"setdata",""}
fmsFunctionsDefs["PROGRESS"]["L3"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["L4"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["L5"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["L6"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["R1"]={"setdata",""}
fmsFunctionsDefs["PROGRESS"]["R2"]={"setdata",""}
fmsFunctionsDefs["PROGRESS"]["R3"]={"setdata",""}
fmsFunctionsDefs["PROGRESS"]["R4"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["R5"]={"setpage",""}
fmsFunctionsDefs["PROGRESS"]["R6"]={"setpage",""}
]]