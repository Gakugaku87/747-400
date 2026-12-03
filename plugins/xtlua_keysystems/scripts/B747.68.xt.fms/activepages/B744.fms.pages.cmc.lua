

fmsPages["CMC"]=createPage("CMC")
fmsPages["CMC"].getPage=function(self,pgNo,fmsID)

  if pgNo==1 then 
      fmsFunctionsDefs["CMC"]["L1"]={"setpage","PLFAULTS"}
      fmsFunctionsDefs["CMC"]["L2"]={"setpage","CONFTEST"}
      fmsFunctionsDefs["CMC"]["L3"]={"setpage","EMANP"}
      fmsFunctionsDefs["CMC"]["L4"]={"setpage","GRDTEST"}
    return {
            
"     CMC-L MENU      1/2",
"                        ",
"<PRESENT LEG FAULTS     ",
"                        ",
"<CONFIDENCE TESTS       ",
"                        ",
"<EICAS MAINT PAGES      ",
"                        ",
"<GROUND TESTS           ",
"                        ",
"                        ", 
"------------------------",
"                   HELP>"
    }
  elseif pgNo==2 then
      --fmsFunctionsDefs["CMC"]["L1"]={"setpage","FAULTS"}
      --fmsFunctionsDefs["CMC"]["L2"]={"setpage","FHISTORY"}
      --fmsFunctionsDefs["CMC"]["L3"]={"setpage","OFUCNTION"}
    return {
            
"     CMC-L MENU      2/2",
"                        ",
"<EXISTING FAULTS        ",
"                        ",
"<FAULT HISTORY          ",
"                        ",
"<OTHER FUNCTIONS        ",
"                        ",
"------------------------",
"                        ",
"                  NOTES>", 
"                        ",
"                   HELP>"
    }
end
end
fmsPages["CMC"].getNumPages=function(self)
  return 2
end


-- (N19-WARN-03, N19-CMC-02 stage 1) PRESENT LEG FAULTS: the flight deck
-- effects (FDEs: EICAS warnings, cautions, advisories, STATUS messages) of
-- the present leg, from the CMC's record (B747.68.cmc_glue.lua and
-- cmc_model.lua: B747_cmc_plf(); flight phase screening, the latchable
-- STATUS messages while the EIUs show them: LH_MAN p.60), four a page on
-- 1L-4L (LH_MAN p.49): above each "*" when shown now, its type and its
-- fault code where known; its name on the line, ERASE> for a latchable
-- STATUS (LH24 p.64-65; LH_MAN p.75). ERASE> erases it from the EIUs and
-- the EICAS: one more on its ERASE counter
-- (laminar/B747/CAS/status_erase_count[slot]), which the warning system
-- reads. 6L <RETURN. Not made: the < of the correlated CMCS messages and
-- their pages, <NON-FDE FAULTS, 5L <ERASE STATUS (what it does: no source),
-- REPORT>, HELP>. Before (N19-WARN-03): the latchable STATUS messages only;
-- before that development pages (THROTTLE TESTS, STALL TESTS).
-- notes/ATA-31-warning.md §13, §21.
B747DR_cmc_status_erase_count   = find_dataref("laminar/B747/CAS/status_erase_count")
local CMC_PER_PAGE = 4
local CMC_BLANK = "                        "
local cmc_erase_sent = {}      -- slot -> the last value written to its counter

-- the present leg's FDEs (the glue's; none before it is loaded)
local function cmc_faults()
  if B747_cmc_plf == nil then return {}, 0 end
  return B747_cmc_plf()
end
local function cmc_num_pages(n) return math.max(1, math.ceil(n / CMC_PER_PAGE)) end

fmsPages["PLFAULTS"]=createPage("PLFAULTS")
fmsPages["PLFAULTS"].getNumPages=function(self)
  local _, n = cmc_faults()
  return cmc_num_pages(n)
end
fmsPages["PLFAULTS"].getPage=function(self,pgNo,fmsID)
  local list, len = cmc_faults()
  local n = cmc_num_pages(len)
  local p = math.min(math.max(pgNo or 1, 1), n)
  local out = {}
  for i = 1, 13 do out[i] = CMC_BLANK end
  out[1] = string.format("  PRESENT LEG FAULTS %d/%d", p, n)
  for k = 1, CMC_PER_PAGE do
    local r = list[(p - 1) * CMC_PER_PAGE + k]
    if r then out[1 + 2 * k] = B747_cmc_model.big_line(r) end
  end
  out[13] = "<RETURN                 "
  return out
end
fmsPages["PLFAULTS"].getSmallPage=function(self,pgNo,fmsID)
  local list, len = cmc_faults()
  local p = math.min(math.max(pgNo or 1, 1), cmc_num_pages(len))
  local out = {}
  for i = 1, 13 do out[i] = CMC_BLANK end
  for k = 1, CMC_PER_PAGE do
    local r = list[(p - 1) * CMC_PER_PAGE + k]
    if r then out[2 * k] = B747_cmc_model.small_line(r) end
  end
  out[10] = "------------------------"
  return out
end

for k = 1, CMC_PER_PAGE do
  fmsFunctionsDefs["PLFAULTS"]["R" .. k]={"cmcerase",k}
end
-- ERASE> next to the k-th FDE of the page shown (a latchable STATUS)
function fmsFunctions.cmcerase(fmsO, k)
  local list, len = cmc_faults()
  local p = math.min(math.max(fmsO.pgNo or 1, 1), cmc_num_pages(len))
  local r = list[(p - 1) * CMC_PER_PAGE + k]
  if not r or not r.fde.latch then return end
  local slot = r.fde.slot
  local v = math.max(cmc_erase_sent[slot] or 0, B747DR_cmc_status_erase_count[slot]) + 1
  cmc_erase_sent[slot] = v
  B747DR_cmc_status_erase_count[slot] = v
end

fmsFunctionsDefs["PLFAULTS"]["L6"]={"setpage","CMC"}
fmsPages["CONFTEST"]=createPage("CONFTEST")
fmsPages["CONFTEST"].getPage=function(self,pgNo,fmsID) 
    return {
            
"  CONFIDENCE TESTS   1/1",
"                        ",
"<STALL LEFT             ",
"                        ",
"<STALL RIGHT            ",
"                        ",
"<T/O CONFIG WARNING     ",
"                        ",
"<GPWC                   ",
"                        ",
"                        ", 
"------------------------",
"<RETURN            HELP>"
    }
  
end

fmsFunctionsDefs["CONFTEST"]["L6"]={"setpage","CMC"}
fmsPages["EMANP"]=createPage("EMANP")
fmsPages["EMANP"].getPage=function(self,pgNo,fmsID)
  
  if pgNo==1 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTCMC"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTAPU"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTENGFUEL"}
      fmsFunctionsDefs["EMANP"]["L6"]={"setpage","CMC"}
    return {
      
" EICAS MAINT PAGES   1/3",
"                        ",
"<21 ECS                 ",
"                        ",
"<24 ELECTRICAL          ",
"                        ",
"<27 FLT CONT            ",
"                        ",
"<28 FUEL                ",
"                        ",
"<29 HYDRAULIC           ",
"------------------------",
"<RETURN            HELP>"
    }
  elseif pgNo==2 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTCMC"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTAPU"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTENGFUEL"}
      fmsFunctionsDefs["EMANP"]["L6"]={"setpage","CMC"}
    return {
      
" EICAS MAINT PAGES   2/3",
"                        ",
"<31 CONFIGURATIONS      ",
"                        ",
"<31 GEAR                ",
"                        ",
"<49 APU                 ",
"                        ",
"<73 EPCS                ",
"                        ",
"<74 PERFORMANCE         ",
"------------------------",
"<RETURN            HELP>"
    }
  elseif pgNo==3 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTCMC"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTAPU"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTENGFUEL"}
      fmsFunctionsDefs["EMANP"]["L6"]={"setpage","CMC"}
    return {
      
" EICAS MAINT PAGES   3/3",
"                        ",
"<73 ENG EXCD            ",
"                        ",
"                        ",
"                        ",
"                        ",
"                        ",
"                        ",
"                        ",
"                        ",
"------------------------",
"<RETURN            HELP>"
    }  
  end
end

fmsPages["EMANP"].getNumPages=function(self)
  return 3
end

fmsPages["GRDTEST"]=createPage("GRDTEST")
fmsPages["GRDTEST"].getPage=function(self,pgNo,fmsID)

  if pgNo==1 then 
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTAC"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTCABPSI"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTECS"}
      --fmsFunctionsDefs["GRDTEST"]["L4"]={"setpage","GTAPFD"}
      --fmsFunctionsDefs["GRDTEST"]["L5"]={"setpage","GTYAW"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
            
"    GROUND TESTS     1/6",
"                        ",
"<21 AIR CONDITIONING    ",
"                        ",
"<21 CABIN PRESURE       ",
"                        ",
"<21 EQUIPMENT COOLING   ",
"                        ",
"<22 AUTOPILOT FLT DIR   ",
"                        ",
"<22 YAW DAMPER          ", 
"------------------------",
"<RETURN            HELP>"
    }
    
  elseif pgNo==2 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTCOMM"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTELEC"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTFIRE"}
      --fmsFunctionsDefs["GRDTEST"]["L4"]={"setpage","GTAIL"}
      --fmsFunctionsDefs["GRDTEST"]["L5"]={"setpage","GTRUDR"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
      
"    GROUND TESTS     2/6",
"                        ",
"<23 COMMUNICATIONS      ",
"                        ",
"<24 ELECTRICAL POWER    ",
"                        ",
"<26 FIRE PROTECTION     ",
"                        ",
"<27 AILERON LOCKOUT     ",
"                        ",
"<27 RUDDER RATIO        ", 
"------------------------",
"<RETURN            HELP>"
    }
    
  elseif pgNo==3 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTFLAP"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTSTALL"}
     --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTFUEL"}
      --fmsFunctionsDefs["GRDTEST"]["L4"]={"setpage","GTHYD"}
      --fmsFunctionsDefs["GRDTEST"]["L5"]={"setpage","GTICE"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
      
"    GROUND TESTS     3/6",
"                        ",
"<27 FLAP CONTROL        ",
"                        ",
"<27 STALL WARNING       ",
"                        ",
"<28 FUEL                ",
"                        ",
"<29 HYDRAULIC POWER     ",
"                        ",
"<30 ICE AND RAIN        ", 
"------------------------",
"<RETURN            HELP>"
    }
    
  elseif pgNo==4 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTWARN"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTREC"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTBRAKE"}
      --fmsFunctionsDefs["GRDTEST"]["L4"]={"setpage","GTPSEU"}
      --fmsFunctionsDefs["GRDTEST"]["L5"]={"setpage","GTBRKTEMP"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
      
"    GROUND TESTS     4/6",
"                        ",
"<31 INDICATING/WARNING  ",
"                        ",
"<31 RECORDING           ",
"                        ",
"<32 BRAKE CONTROL       ",
"                        ",
"<32 PSEU SYSTEM         ",
"                        ",
"<32 BRAKE TEMPERATURE   ", 
"------------------------",
"<RETURN            HELP>"
    }
    
elseif pgNo==5 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTAIRDAT"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTIR"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTNAVRAD"}
      --fmsFunctionsDefs["GRDTEST"]["L4"]={"setpage","GTFM"}
      --fmsFunctionsDefs["GRDTEST"]["L5"]={"setpage","GTPNEU"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
      
"    GROUND TESTS     5/6",
"                        ",
"<34 AIR DATA            ",
"                        ",
"<34 INERTIAL REFERENCE  ",
"                        ",
"<34 NAVIGATION RADIOS   ",
"                        ",
"<34 FLIGHT MANAGEMENT   ",
"                        ",
"<36 PNEUMATICS          ", 
"------------------------",
"<RETURN            HELP>"
    }
    
elseif pgNo==6 then
      --fmsFunctionsDefs["GRDTEST"]["L1"]={"setpage","GTCMC"}
      --fmsFunctionsDefs["GRDTEST"]["L2"]={"setpage","GTAPU"}
      --fmsFunctionsDefs["GRDTEST"]["L3"]={"setpage","GTENGFUEL"}
      fmsFunctionsDefs["GRDTEST"]["L6"]={"setpage","CMC"}
    return {
      
"    GROUND TESTS     6/6",
"                        ",
"<45 CENTRAL MAINTENANCE ",
"                        ",
"<49 APU                 ",
"                        ",
"<73 ENGINE FUEL CONTROL ",
"                        ",
"                        ",
"                        ",
"                        ",
"------------------------",
"<RETURN            HELP>"
    }
  
  end
end

fmsPages["GRDTEST"].getNumPages=function(self)
  return 6
end
