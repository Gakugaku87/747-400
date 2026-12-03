-- Run from the repository root with LuaJIT: luajit tests/engines/engine_display_module_test.lua
-- The engine indications in the engine module as XTLua runs it
-- (tests/lib/xtlua.lua): the displayed EGT, FUEL CONTROL, the running
-- engines, the TO/GA command and X-Plane's oil values in; the EGT flags the
-- upper EICAS draws with and the secondary EICAS's oil and vibration
-- out, through the glue (B747.40.xt.engine_display.lua). The model's
-- behaviour is tested in engine_display_model_test.lua; this checks the
-- wiring.
local T = dofile("tests/lib/check.lua")("engine_display_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua")
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 0)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local EGT = "laminar/B747/engines/EGT/"
local FUEL_CONTROL = "laminar/B747/fuel/fuel_control/toggle_sw_pos"
local function flags(i)
    return {white = rt:get(EGT .. "white_on", i), amber = rt:get(EGT .. "amber_on", i),
        red = rt:get(EGT .. "red_on", i), line = rt:get(EGT .. "start_limit_on", i)}
end

-- P&W, all four at CUTOFF: the start limit line, red from 535 °C
for i = 0, 3 do rt:set(FUEL_CONTROL, i, 0) end
rt:set("laminar/B747/engines/display_EGT", 0, 300)
rt:set("laminar/B747/engines/display_EGT", 1, 540)
frames(1)
local f = flags(0)
T.equal(f.line, 1, "CUTOFF: start limit line")
T.equal(f.white, 1, "CUTOFF, EGT 300: white")
-- (2026-11-11 review) not starting: white (ATA70_80 p.356: red at the
-- start limit during starting)
T.equal(flags(1).white, 1, "CUTOFF, EGT 540, not starting: white (before: red at the start limit)")
T.equal(rt:get(EGT .. "amber_inhibit", 0), 0, "the amber band is always shown")

-- running at RUN: no line; amber in the band, white after a TO/GA push, red at the red line
for i = 0, 3 do
    rt:set(FUEL_CONTROL, i, 1)
    rt:set("sim/flightmodel/engine/ENGN_running", i, 1)
end
rt:set("laminar/B747/engines/display_EGT", 0, 640)
rt:set("laminar/B747/engines/display_EGT", 1, 660)
frames(1)
f = flags(0)
T.equal(f.line, 0, "running at RUN: no start limit line")
T.equal(f.amber, 1, "EGT 640: amber (P&W continuous limit)")
T.equal(f.white, 0, "EGT 640: not white")
T.equal(flags(1).red, 1, "EGT 660: red (P&W takeoff limit)")
rt:command("sim/engines/TOGA_power")
frames(1)
T.equal(flags(0).white, 1, "after the TO/GA switch: white in the amber band")
T.equal(flags(0).amber, 0, "after the TO/GA switch: no amber")
T.equal(flags(1).red, 1, "after the TO/GA switch: still red at the red line")

-- the oil and vibration: X-Plane's oil values in, the secondary EICAS's
-- indications and ENG n OIL PRESS, ENG n OIL TEMP out
local ADV = "laminar/B747/CAS/advisory_status"
local OIL = "sim/cockpit2/engine/indicators/"
local ENG = "laminar/B747/engines/"
for i = 0, 3 do
    rt:set(ENG .. "display_N1", i, 30)
    rt:set(ENG .. "display_N2", i, 70)
    rt:set(OIL .. "oil_pressure_psi", i, 150)
    rt:set(OIL .. "oil_temperature_deg_C", i, 100)
    rt:set(OIL .. "oil_quantity_ratio", i, 1)
end
rt:set(OIL .. "oil_pressure_psi", 1, 50)
rt:set(OIL .. "oil_temperature_deg_C", 2, 170)
rt:set(OIL .. "oil_quantity_ratio", 3, 0.5)
frames(1)
local p0 = rt:get(ENG .. "oil_press_psi", 0)
T.check(p0 > 150.6 and p0 < 154.3, "oil pressure: X-Plane's 150 psi and the spread (" .. p0 .. ")")
T.equal(rt:get(ENG .. "EICAS2_oil_press_status", 1), 1, "P&W at RUN, 50 psi: red")
T.equal(rt:get(ENG .. "EICAS2_oil_press_status", 0), 0, "150 psi: white")
T.equal(rt:get(ADV, 318), 1, "ENG 2 OIL PRESS")
T.equal(rt:get(ADV, 317), 0, "no ENG 1 OIL PRESS")
T.equal(rt:get(ADV, 120), 1, "ENG 3 OIL TEMP at 170 °C")
T.equal(rt:get(ADV, 118), 0, "no ENG 1 OIL TEMP at 100 °C")
local q0, q3 = rt:get(ENG .. "oil_qty_liters", 0), rt:get(ENG .. "oil_qty_liters", 3)
-- (2026-12-04, N19-ENG-22) the PW4056's 32.6 L tank: 29.1-32.6 L, 6.2-9.7 L in the engine
T.check(q0 >= 19.4 and q0 <= 26.4, "P&W oil quantity running: 19.4-26.4 L (" .. q0 .. ")")
T.check(q3 >= 9.7 and q3 <= 13.2, "engine 4 with its own ratio 0.5 (" .. q3 .. ")")
-- (2026-12-04, N19-ENG-15) the P&W's oil temperature colour and the
-- pointers' places on the panel's tapes
local COLOR = ENG .. "oil_temp_color"
T.check(rt:get(COLOR, 0) == 0 and rt:get(COLOR, 2) == 1, "P&W oil temperature: 100 °C white, 170 °C amber")
local t2 = rt:get(ENG .. "oil_temp_degC", 2)
T.near(rt:get(ENG .. "oil_temp_tape", 2), 160 + (t2 - 163) * 15 / 14, 1e-6,
    "P&W oil temperature 3 on the panel's tape: in the amber band, past its 163 °C mark")
T.near(rt:get(ENG .. "oil_press_tape", 0), p0, 1e-6, "P&W oil pressure on the panel's tape: as it is (red line 70)")
rt:set(OIL .. "oil_temperature_deg_C", 2, 190)
frames(0.2)
T.equal(rt:get(COLOR, 2), 2, "P&W oil temperature 190 °C: red (above 177)")
rt:set(OIL .. "oil_temperature_deg_C", 2, 170)
frames(0.2)
local v0 = rt:get(ENG .. "vibration", 0)
T.check(v0 > 0 and v0 < 0.6, "vibration at 70 % N2 (" .. v0 .. ")")
T.check(rt:get(ENG .. "sec_exceed", 0) == 0 and rt:get(ENG .. "sec_exceed", 1) == 1 and rt:get(ENG .. "sec_exceed", 2) == 0,
    "the secondary exceedances for the EICAS formats: the oil (5-2 step 6b)")
rt:set(FUEL_CONTROL, 1, 0)
frames(1)
T.equal(rt:get(ENG .. "EICAS2_oil_press_status", 1), 0, "CUTOFF: oil pressure stays white")
rt:set(FUEL_CONTROL, 1, 1)

-- GE reads its own EGT (display_GE_EGT) and limits; a new flight clears the inhibit
rt:set("laminar/B747/engines/type", 1)
rt:callout("flight_start")
rt:set("laminar/B747/engines/display_GE_EGT", 0, 930)
rt:set("laminar/B747/engines/display_GE_EGT", 1, 900)
rt:set("laminar/B747/engines/display_EGT", 1, 900)
frames(1)
T.equal(flags(0).amber, 1, "GE EGT 930: amber (continuous limit 925)")
T.equal(flags(1).white, 1, "GE EGT 900: white (the P&W limits do not apply)")

-- the red readouts and boxes (FCOM p.873): N1 at its red line red with a red
-- box that stays after N1 is back; CANC white, RCL red again; the P&W EPR
-- tape red at max EPR; a new flight clears the stored exceedances
rt:set("laminar/B747/engines/type", 0)
rt:callout("flight_start")
for i = 0, 3 do
    rt:set(ENG .. "display_N1", i, 90)
    rt:set(ENG .. "display_N2", i, 95)
    rt:set(ENG .. "display_EGT", i, 400)
    rt:set(ENG .. "display_EPR", i, 1.3)
    rt:set(ENG .. "display_EPR_max", i, 1.5)
end
frames(0.5)
T.equal(rt:get(ENG .. "N1/box_red", 0), 0, "N1 90 %: white box")
rt:set(ENG .. "display_N1", 0, 112)
rt:set(ENG .. "display_N2", 1, 112)
rt:set(ENG .. "display_EGT", 2, 700)
rt:set(ENG .. "display_EPR", 3, 1.499)
frames(0.5)
T.equal(rt:get(ENG .. "N1/red_on", 0), 1, "P&W N1 112 %: red readout")
T.equal(rt:get(ENG .. "N1/box_red", 0), 1, "P&W N1 112 %: red box")
T.equal(rt:get(ENG .. "N2/red_on", 1), 1, "P&W N2 112 %: red")
T.equal(rt:get(ENG .. "N2/box_red", 1), 1, "P&W N2 112 %: red box")
T.equal(rt:get(ENG .. "EGT/box_red", 2), 1, "P&W EGT 700 °C: red box")
T.equal(rt:get(ENG .. "EPR/red_on", 3), 1, "EPR 1.499 at max EPR 1.5: red tape")
T.equal(rt:get(ENG .. "EPR/red_on", 0), 0, "EPR 1.3: white tape")
rt:set(ENG .. "display_N1", 0, 90)
rt:set(ENG .. "display_EGT", 2, 400)
frames(0.5)
T.equal(rt:get(ENG .. "N1/red_on", 0), 0, "N1 back to 90 %: white readout")
T.equal(rt:get(ENG .. "N1/box_red", 0), 1, "N1 back to 90 %: the box stays red")
T.equal(rt:get(ENG .. "EGT/box_red", 2), 1, "EGT back: the box stays red")
local CAS = "laminar/B747/CAS/"
rt:set(CAS .. "canc_count", rt:get(CAS .. "canc_count") + 1)
frames(0.2)
T.equal(rt:get(ENG .. "N1/box_red", 0), 0, "CANC: white box")
T.equal(rt:get(ENG .. "EGT/box_red", 2), 0, "CANC: EGT white box")
T.equal(rt:get(ENG .. "N2/box_red", 1), 1, "CANC: N2 still red, its box stays red")
rt:set(CAS .. "rcl_count", rt:get(CAS .. "rcl_count") + 1)
frames(0.2)
T.equal(rt:get(ENG .. "N1/box_red", 0), 1, "RCL: the stored N1 exceedance red again")
-- (2026-12-04, N19-ENG-14) the P&W's N1 more than 5 s above its red line
-- stays red (PW_PPM p.470)
rt:set(ENG .. "display_N1", 0, 112)
frames(6)
rt:set(ENG .. "display_N1", 0, 90)
frames(0.5)
T.equal(rt:get(ENG .. "N1/red_on", 0), 1, "P&W N1 6 s at 112 %, back to 90 %: stays red")
rt:callout("flight_start")
frames(0.2)
T.equal(rt:get(ENG .. "N1/box_red", 0), 0, "a new flight: white box")
T.equal(rt:get(ENG .. "N1/red_on", 0), 0, "a new flight: the held N1 white")

-- the panel's oil colours and vibration label: the CF6's oil pressure
-- amber band, the oil quantity magenta, the source label code (0 BB, 1 N1,
-- 2 N2, 3 FAN, 4 LPT)
local v = rt:get(ENG .. "vib_source", 0)
T.check(v == 1 or v == 2, "P&W: vibration label N1 or N2 (" .. v .. ")")
rt:set("laminar/B747/engines/type", 1)
rt:callout("flight_start")
for i = 0, 3 do
    rt:set(ENG .. "display_N1", i, 90)
    rt:set(ENG .. "display_N2", i, 65)
    rt:set(FUEL_CONTROL, i, 1)
end
rt:set(OIL .. "oil_pressure_psi", 0, 12)        -- 12.65-15.9 psi with the spread: in the amber band at 65 % N2
rt:set(OIL .. "oil_quantity_ratio", 1, 0.1)     -- 3-4 L: below the CF6's 4 qt
frames(0.5)
T.equal(rt:get(ENG .. "oil_press_amber", 0), 1, "CF6: oil pressure in the amber band")
T.equal(rt:get(ENG .. "EICAS2_oil_press_status", 0), 0, "CF6: not red")
T.equal(rt:get(ENG .. "oil_qty_magenta", 1), 1, "CF6: low oil quantity magenta")
T.equal(rt:get(ENG .. "oil_qty_magenta", 2), 0, "CF6: engine 3 white")
v = rt:get(ENG .. "vib_source", 0)
T.check(v >= 2 and v <= 4, "CF6: vibration label FAN, LPT or N2 (" .. v .. ")")

-- (2026-11-04) the scavenge oil filter (laminar/B747/engines/fail/oil_filter;
-- notes/ATA-70-80.md §11): the CF6's ENG 3 OIL FILT (advisory 326) and its
-- STATUS (144)
rt:set(ENG .. "fail/oil_filter", 2, 1)
frames(0.2)
T.equal(rt:get(ADV, 326), 1, "CF6 filter clogging: ENG 3 OIL FILT")
T.equal(rt:get("laminar/B747/CAS/status_status", 144), 1, "CF6 filter clogging: STATUS ENG 3 OIL FILT")
T.equal(rt:get(ADV, 324), 0, "no ENG 1 OIL FILT")
rt:set(ENG .. "fail/oil_filter", 2, 0)
frames(0.2)
T.equal(rt:get(ADV, 326) + rt:get("laminar/B747/CAS/status_status", 144), 0, "repaired: no OIL FILT")
-- (2026-12-04, N19-ENG-17) the P&W's ENG n OIL FILT (FCOM p.901), no STATUS
rt:set("laminar/B747/engines/type", 0)
rt:set(ENG .. "fail/oil_filter", 2, 1)
frames(0.2)
T.equal(rt:get(ADV, 326), 1, "P&W filter clogging: ENG 3 OIL FILT")
T.equal(rt:get("laminar/B747/CAS/status_status", 144), 0, "P&W: no STATUS ENG 3 OIL FILT")
rt:set(ENG .. "fail/oil_filter", 2, 0)
rt:set("laminar/B747/engines/type", 1)
frames(0.2)
T.equal(rt:get(ADV, 326), 0, "repaired: no ENG 3 OIL FILT")

-- (2026-11-04) the oil overheating (laminar/B747/engines/fail/oil_temp;
-- notes/ATA-70-80.md §12): ENG 2 OIL TEMP (advisory 119) after 2 to 3 min
rt:set(ENG .. "fail/oil_temp", 1, 1)
frames(180)
T.equal(rt:get(ADV, 119), 1, "oil overheat 2: ENG 2 OIL TEMP")
T.equal(rt:get(ADV, 118), 0, "no ENG 1 OIL TEMP")
rt:set(ENG .. "fail/oil_temp", 1, 0)

-- (2026-11-24, D of the 2026-11-23 review: DSP-6 d) the glue's CUTOFF and
-- the CF6's oil differential, both passed by the review's mutants: a fuel
-- control switch partway (not RUN) is CUTOFF (the start limit line); the
-- lowest engine's quantity 6 quarts below another is magenta in cruise only,
-- in the air with the flaps up (FCOM p.849), not on the ground
rt:set(FUEL_CONTROL, 0, 0.5)
frames(0.5)
T.equal(flags(0).line, 1, "the fuel control switch partway (0.5): CUTOFF, the start limit line")
rt:set(FUEL_CONTROL, 0, 1)
frames(0.5)
T.equal(flags(0).line, 0, "at RUN: no line")
for i = 0, 3 do rt:set(OIL .. "oil_quantity_ratio", i, 1) end
rt:set(OIL .. "oil_quantity_ratio", 2, 0.5)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("laminar/B747/cablecontrols/flap_ratio", 0)
frames(0.5)
local qd = rt:get(ENG .. "oil_qty_liters", 0) - rt:get(ENG .. "oil_qty_liters", 2)
T.check(qd * 1.0566882 >= 6, string.format("(engine 3 %.1f L under engine 1)", qd))
T.equal(rt:get(ENG .. "oil_qty_magenta", 2), 0, "on the ground with the flaps up: engine 3's low quantity not magenta (no cruise)")
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
frames(0.5)
T.equal(rt:get(ENG .. "oil_qty_magenta", 2), 1, "in the air with the flaps up (cruise): engine 3 6 quarts under another, magenta")
rt:set("laminar/B747/cablecontrols/flap_ratio", 0.5)
frames(0.5)
T.equal(rt:get(ENG .. "oil_qty_magenta", 2), 0, "the flaps out: not cruise, white")
rt:set("laminar/B747/cablecontrols/flap_ratio", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set(OIL .. "oil_quantity_ratio", 2, 1)
frames(0.5)

T.done()
