-- Run from the repository root with LuaJIT: luajit tests/engines/engine_display_model_test.lua
-- The engine indication model (plugins/xtlua/scripts/B747.40.xt.engines/
-- B747.40.engine_display_model.lua) against FCOM p.837-838, p.846-850,
-- p.872, p.879, p.890, p.901 and ATA70_80 p.356-357, p.395, p.522: the EGT
-- colours, the amber inhibit after a TO/GA push (5 minutes; P&W 10 with an
-- engine out) and the start limit line; the oil pressure, temperature and
-- quantity, their colours and messages, each engine type's own limits
-- (2026-12-04: PW_PPM p.374, p.482, p.486, TCDS_PW4000 p.3, TCDS_RB211
-- p.17, p.20, p.21); the vibration and its source.
local T = dofile("tests/lib/check.lua")("engine_display_model")
local D = dofile("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.engine_display_model.lua")

local DT = 0.1
local function run(s, inp, seconds)
    local out
    for _ = 1, math.floor(seconds / DT + 0.5) do
        out = D.update(s, inp, DT)
        inp.toga = false
    end
    return out
end
local function all(t, v)
    for n = 1, 4 do if t[n] ~= v then return false end end
    return true
end

-- the limits: CF6-80C2 from ATA70_80 p.395
T.equal(D.EGT.GE.red, 960, "CF6 EGT takeoff limit 960 °C")
T.equal(D.EGT.GE.amber, 925, "CF6 EGT continuous limit 925 °C")
T.equal(D.EGT.GE.start, 750, "CF6 EGT start limit 750 °C")

-- running engines: white below the amber band, amber in it, red at the red line
do
    local s, inp = D.new(), D.inputs()
    inp.type = "GE"
    inp.cutoff = {false, false, false, false}
    inp.running = {true, true, true, true}
    inp.egt = {800, 925, 959, 960}
    local o = D.update(s, inp, DT)
    T.check(all(o.start_limit, false), "running: no start limit line")
    T.check(o.white[1] and not o.amber[1] and not o.red[1], "EGT 800: white")
    T.check(o.amber[2] and not o.white[2], "EGT 925 (the continuous limit): amber")
    T.check(o.amber[3], "EGT 959: amber")
    T.check(o.red[4] and not o.amber[4] and not o.white[4], "EGT 960 (the takeoff limit): red")
    -- TO/GA pushed: amber held off for 5 minutes, red is not
    inp.toga = true
    o = run(s, inp, 1)
    T.check(o.inhibit, "TO/GA: inhibit on")
    T.check(o.white[2] and o.white[3], "TO/GA: white in the amber band")
    T.check(o.red[4], "TO/GA: still red at the red line")
    o = run(s, inp, 298)
    T.check(o.white[2], "TO/GA: white just before 5 minutes")
    o = run(s, inp, 2)
    T.check(o.amber[2] and not o.inhibit, "amber again 5 minutes after the TO/GA push")
    -- GE: an engine out does not lengthen it
    inp.toga = true
    inp.running[4] = false
    run(s, inp, 1)
    o = run(s, inp, 300)
    T.check(o.amber[2], "GE: 5 minutes even with an engine out")
end

-- P&W: 10 minutes with an engine failed or shut down
do
    local s, inp = D.new(), D.inputs()
    inp.type = "PW"
    inp.cutoff = {false, false, false, false}
    inp.running = {true, true, true, true}
    inp.egt = {640, 640, 640, 640}
    local o = D.update(s, inp, DT)
    T.check(all(o.amber, true), "P&W EGT 640: amber (continuous limit 629)")
    inp.toga = true
    o = run(s, inp, 100)
    inp.running[2] = false                 -- engine 2 fails during the takeoff
    o = run(s, inp, 250)
    T.check(o.white[1] and o.inhibit, "P&W, engine out: still white after 6 minutes")
    o = run(s, inp, 260)
    T.check(o.amber[1] and not o.inhibit, "P&W, engine out: amber after 10 minutes")
    -- a second push starts the window again
    inp.toga = true
    o = run(s, inp, 1)
    T.check(o.white[1], "a second TO/GA push holds amber off again")
end

-- the start limit line (FCOM p.838, p.879): at CUTOFF and until the start
-- settles at idle; the EGT turns red at the start limit while starting
-- (2026-11-11 review: ATA70_80 p.356, "exceeded during starting"; before,
-- at CUTOFF too, an engine just shut down from high power red)
do
    local s, inp = D.new(), D.inputs()
    inp.type = "PW"
    local o = D.update(s, inp, DT)
    T.check(all(o.start_limit, true), "CUTOFF: start limit line shown")
    inp.egt = {534, 535, 20, 20}
    o = D.update(s, inp, DT)
    T.check(o.white[1] and o.white[2], "CUTOFF, not starting: 535 is white (just shut down)")
    inp.starting = {true, true, false, false}       -- the starter turning, CUTOFF still
    o = D.update(s, inp, DT)
    T.check(o.white[1] and o.red[2], "start limit 535: red from 535 while starting (P&W)")
    inp.starting = {false, false, false, false}
    inp.cutoff[1], inp.starting[1] = false, true   -- RUN, the start under way
    inp.egt[1] = 540
    o = D.update(s, inp, DT)
    T.check(o.start_limit[1] and o.red[1], "RUN during the start: the line stays, red past the start limit")
    inp.starting[1], inp.running[1] = false, true  -- the start settled at idle
    inp.egt[1] = 540
    o = D.update(s, inp, DT)
    T.check(not o.start_limit[1] and o.white[1], "after the start: no line, 540 is white")
    inp.type = "GE"
    inp.egt = {760, 760, 760, 760}
    inp.cutoff = {false, true, true, true}
    inp.starting = {false, true, false, false}
    o = D.update(s, inp, DT)
    T.check(o.white[1] and o.red[2] and o.white[3],
        "GE: 760 is white running, red at the 750 start limit starting, white shut down")
end

-- the oil and vibration spreads at their lowest (0) or highest (1)
local function fixed(v) return function() return v end end
local function running(inp, n2)
    for n = 1, 4 do
        inp.cutoff[n], inp.starting[n], inp.running[n] = false, false, true
        inp.n1[n], inp.n2[n] = 90, n2
    end
end

-- the CF6's oil limits: ATA70_80 p.395, p.522
T.equal(D.OIL.GE.press_red[1], 10, "CF6 oil pressure red line 10 psi at idle")
T.equal(D.OIL.GE.press_red[2], 35, "CF6 oil pressure red line 35 psi at 112 % N2")
T.equal(D.OIL.GE.press_amber[1], 15, "CF6 oil pressure amber 15 psid at low idle")
T.equal(D.OIL.GE.press_amber[2], 34, "CF6 oil pressure amber 34 psid at full power")
T.equal(D.OIL.GE.switch[1], 10, "CF6 low oil pressure switch closes at 10 psid")
T.equal(D.OIL.GE.switch[2], 15, "CF6 low oil pressure switch opens at 15 psid")
T.equal(D.OIL.GE.temp_amber, 160, "CF6 oil temperature amber 160 °C")
T.equal(D.OIL.GE.temp_red, 175, "CF6 oil temperature red 175 °C (ATA70_80 p.524)")
T.equal(D.OIL.GE.temp_low, 50, "CF6 oil temperature normal from 50 °C (ATA70_80 p.524)")
T.equal(D.OIL.GE.qty_low, 4, "CF6 oil quantity low 4 US qt")
T.equal(D.OIL.GE.qty_diff, 6, "CF6 oil quantity difference 6 US qt")
-- (2026-12-04, N19-ENG-15, 16, 22) the PW4056's and the RB211's own
T.equal(D.OIL.PW.temp_amber, 163, "PW4056 oil temperature amber above 163 °C (PW_PPM p.486, TCDS_PW4000 p.3)")
T.equal(D.OIL.PW.temp_red, 177, "PW4056 oil temperature red above 177 °C (PW_PPM p.486, TCDS_PW4000 p.3)")
T.equal(D.OIL.PW.temp_low, 50, "PW4056 oil temperature amber below 50 °C (PW_PPM p.486)")
T.equal(D.OIL.PW.press_red[1], 70, "PW4056 oil pressure red line 70 psid (TCDS_PW4000 p.3)")
T.near(D.OIL.PW.qty_full, 8.6 * 3.785411784, 0.1, "PW4056 full tank 8.6 US gal (PW_PPM p.374)")
T.equal(D.OIL.RR.temp_red, 171, "RB211-524G/H oil temperature maximum 171 °C (TCDS_RB211 p.17)")
T.equal(D.OIL.RR.temp_amber, 171, "RB211: no transient limit, the amber band at the red line (estimate)")
T.equal(D.OIL.RR.press_red[1], 25, "RB211 oil pressure 25 psi to 70 % HP (TCDS_RB211 p.20)")
T.equal(D.OIL.RR.press_red[2], 35, "RB211 oil pressure 35 psi above 70 % HP (TCDS_RB211 p.20)")
T.equal(D.OIL.RR.press_step, 70, "RB211 oil pressure step at 70 % HP (TCDS_RB211 p.20)")
T.near(D.OIL.RR.qty_full, 39.6 * 0.56826125, 0.01, "RB211 usable oil 39.6 Imp pt (TCDS_RB211 p.21)")
T.check(D.OIL.GE.filt_status and not D.OIL.PW.filt_status and not D.OIL.RR.filt_status,
    "STATUS ENG n OIL FILT: the CF6's (ATA70_80 p.522)")

-- P&W oil pressure: X-Plane's value with each engine a little apart; red
-- below the red line while running, white when shut down and during a start
-- (FCOM p.846); ENG n OIL PRESS below the red line (FCOM p.901)
do
    local s, inp = D.new(fixed(0)), D.inputs()
    running(inp, 100)
    inp.oil_psi = {150, 60, 150, 150}
    local o = D.update(s, inp, DT)
    T.near(o.oil_psi[1], 151, 1e-9, "the indication: X-Plane's 150 psi and 1 psi at 100 % N2")
    T.check(not o.oil_red[1] and o.oil_red[2], "P&W: 60 psi below the 70 psi red line is red, 151 is not")
    T.check(o.oil_press_msg[2] and not o.oil_press_msg[1], "ENG 2 OIL PRESS")
    T.check(not o.oil_amber[2], "P&W: no amber band")
    inp.cutoff[2] = true
    o = D.update(s, inp, DT)
    T.check(not o.oil_red[2], "shut down: stays white")
    T.check(o.oil_press_msg[2], "shut down: the message is still asked (EICAS hides it on the ground, FCOM p.1586)")
    inp.cutoff[2], inp.starting[2] = false, true
    o = D.update(s, inp, DT)
    T.check(not o.oil_red[2], "during a start: stays white")
    s = D.new(fixed(1))
    o = D.update(s, inp, DT)
    T.near(o.oil_psi[1], 156, 1e-9, "the widest spread: 6 psi at 100 % N2")
    -- (2026-11-25) the RB211's core's speed is its N3 (X-Plane's N2; its
    -- shown N2 is the IP's): the spread along N3
    inp.type, inp.starting[2] = "RR", false
    inp.n2 = {50, 50, 50, 50}
    inp.n3 = {100, 100, 100, 100}
    o = D.update(s, inp, DT)
    T.near(o.oil_psi[1], 156, 1e-9, "RB211: the spread along N3 (100 %), not the IP's N2 (50 %)")
end

-- (2026-12-04, N19-ENG-16) the RB211's oil pressure red line: 25 psi from
-- ground idle to 70 % HP speed (its N3), 35 psi above (TCDS_RB211 p.20);
-- ENG n OIL PRESS at the red line (FCOM p.901, the 109)
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "RR"
    running(inp, 95)                       -- the IP's N2: not the step's speed
    inp.n3 = {65, 65, 80, 80}
    inp.oil_psi = {26, 24, 36, 34}         -- with the spread: 26.65, 24.65, 36.8, 34.8
    local o = D.update(s, inp, DT)
    T.check(not o.oil_red[1] and o.oil_red[2], "RB211 at 65 % N3: red below 25 psi")
    T.check(not o.oil_red[3] and o.oil_red[4], "RB211 at 80 % N3: red below 35 psi")
    T.check(o.oil_press_msg[2] and o.oil_press_msg[4] and not o.oil_press_msg[1] and not o.oil_press_msg[3],
        "RB211: ENG n OIL PRESS at the red line")
    T.check(not o.oil_amber[2] and not o.oil_amber[3], "RB211: no amber band")
    inp.n3[1], inp.n2[1] = 75, 50
    o = D.update(s, inp, DT)
    T.check(o.oil_red[1], "RB211 at 75 % N3: 26.75 psi is below the 35 psi red line")
    -- before: the P&W's 70 psi
    inp.oil_psi = {60, 60, 60, 60}
    o = D.update(s, inp, DT)
    T.check(not o.oil_red[1] and not o.oil_press_msg[1], "RB211, 60 psi: white (the P&W's 70 psi before)")
end

-- CF6 oil pressure: the red line and the amber band's top rise with N2
-- (ATA70_80 p.395, p.522); the message follows the low pressure switch
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "GE"
    running(inp, 65)
    -- at 65 % N2: red line 11.7 psi, amber to 16.3 psi; the spread adds 0.65
    inp.oil_psi = {20, 13, 10, 60}
    local o = D.update(s, inp, DT)
    T.check(not o.oil_red[1] and not o.oil_amber[1], "65 % N2, 20.65 psi: white")
    T.check(o.oil_amber[2] and not o.oil_red[2], "65 % N2, 13.65 psi: amber")
    T.check(o.oil_red[3], "65 % N2, 10.65 psi: red")
    -- at 100 % N2 the red line is 29 psi: 20 psi is red
    running(inp, 100)
    inp.oil_psi[1] = 20
    o = D.update(s, inp, DT)
    T.check(o.oil_red[1], "100 % N2, 21 psi: red (red line 29 psi)")
    -- the switch: open at 15 psid rising, closed at 10 falling
    for n = 1, 4 do inp.n2[n] = 0 end
    inp.oil_psi = {50, 50, 50, 50}
    o = D.update(s, inp, DT)
    T.check(not o.oil_press_msg[1], "50 psid: switch open, no message")
    inp.oil_psi[1] = 12
    o = D.update(s, inp, DT)
    T.check(not o.oil_press_msg[1], "12 psid falling: still open")
    inp.oil_psi[1] = 10
    o = D.update(s, inp, DT)
    T.check(o.oil_press_msg[1], "10 psid: closed, ENG 1 OIL PRESS")
    inp.oil_psi[1] = 14
    o = D.update(s, inp, DT)
    T.check(o.oil_press_msg[1], "14 psid rising: still closed")
    inp.oil_psi[1] = 15
    o = D.update(s, inp, DT)
    T.check(not o.oil_press_msg[1], "15 psid: open again")
end

-- oil temperature: ENG n OIL TEMP above the amber band (FCOM p.901), the
-- CF6's 160 °C
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "GE"
    running(inp, 90)
    inp.oil_degc = {158, 160, 100, 100}
    local o = D.update(s, inp, DT)
    T.near(o.oil_degc[1], 158.9, 1e-9, "the indication: X-Plane's 158 °C and 1 °C at 100 % N2 (0.9 at 90 %)")
    T.check(not o.oil_temp_msg[1] and o.oil_temp_msg[2], "CF6: ENG 2 OIL TEMP at 160.9 °C, not ENG 1 at 158.9")
end

-- (2026-12-04, N19-ENG-15, 16) each type's oil temperature colours (FCOM
-- p.847-848): white, amber in the amber band or below the lower edge, red at
-- the red line; and the pointer's value on the panel's tape (its marks at
-- 50, 160 and 175: M.OIL_TEMP_TAPE), each type's limits on the marks
do
    local s, inp = D.new(fixed(0)), D.inputs()
    local function at(type, degc)
        inp.type = type
        running(inp, 0)                    -- no spread at 0 % N2
        inp.n3 = {0, 0, 0, 0}
        inp.oil_degc = degc
        return D.update(s, inp, DT)
    end
    local o = at("PW", {162, 164, 176, 178})
    T.check(o.oil_temp_color[1] == 0 and not o.oil_temp_msg[1], "P&W 162 °C: white, no message")
    T.check(o.oil_temp_color[2] == 1 and o.oil_temp_msg[2], "P&W 164 °C: amber, ENG 2 OIL TEMP (PW_PPM p.486: above 163)")
    T.check(o.oil_temp_color[3] == 1, "P&W 176 °C: amber")
    T.check(o.oil_temp_color[4] == 2 and o.oil_temp_msg[4], "P&W 178 °C: red (above 177)")
    o = at("PW", {49, 51, 163, 177})
    T.check(o.oil_temp_color[1] == 1 and not o.oil_temp_msg[1], "P&W 49 °C: amber (below 50), no message")
    T.check(o.oil_temp_color[2] == 0, "P&W 51 °C: white")
    T.near(o.oil_temp_tape[3], 160, 1e-9, "P&W 163 °C on the tape's amber band mark")
    T.near(o.oil_temp_tape[4], 175, 1e-9, "P&W 177 °C on the tape's red line")
    T.near(o.oil_temp_tape[2], 50 + 1 * 110 / 113, 1e-9, "P&W 51 °C between the lower edge and the band")
    o = at("PW", {170, 200, 50, 0})
    T.near(o.oil_temp_tape[1], 160 + 7 * 15 / 14, 1e-9, "P&W 170 °C in the band, half way")
    T.near(o.oil_temp_tape[2], 198, 1e-9, "P&W 200 °C: 23 °C past the red line")
    T.near(o.oil_temp_tape[3], 50, 1e-9, "P&W 50 °C on the lower edge mark")
    T.near(o.oil_temp_tape[4], 0, 1e-9, "P&W 0 °C: as it is")
    o = at("GE", {159, 161, 175, 30})
    T.check(o.oil_temp_color[1] == 0 and o.oil_temp_color[2] == 1 and o.oil_temp_color[3] == 2 and o.oil_temp_color[4] == 1,
        "CF6: 159 white, 161 amber, 175 red, 30 amber (ATA70_80 p.524)")
    T.near(o.oil_temp_tape[1], 159, 1e-9, "CF6: the tape reads the temperature (its marks are the CF6's)")
    T.near(o.oil_temp_tape[3], 175, 1e-9, "CF6: 175 on the red line")
    o = at("RR", {165, 170.9, 171, 172})
    T.check(o.oil_temp_color[1] == 0 and o.oil_temp_color[2] == 0, "RB211: 165 and 170.9 °C white (unrestricted to 171)")
    T.check(o.oil_temp_color[3] == 2 and o.oil_temp_color[4] == 2, "RB211: red from 171 °C (TCDS_RB211 p.17)")
    T.check(not o.oil_temp_msg[2] and o.oil_temp_msg[4], "RB211: ENG 4 OIL TEMP above 171")
    T.near(o.oil_temp_tape[2], 50 + 120.9 * 110 / 121, 1e-9, "RB211 170.9 °C below the band's mark")
    T.near(o.oil_temp_tape[3], 175, 1e-9, "RB211 171 °C on the red line")
end

-- (2026-12-04, N19-ENG-16) the oil pressure pointer's value on the panel's
-- tape (its red line at 70 psi, its top at 300: M.OIL_PRESS_TAPE): the
-- type's red line on the tape's
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "PW"
    running(inp, 0)
    inp.oil_psi = {70, 150, 300, 40}
    local o = D.update(s, inp, DT)
    T.near(o.oil_press_tape[1], 70, 1e-9, "P&W 70 psi on the tape's red line")
    T.near(o.oil_press_tape[2], 150, 1e-9, "P&W: the tape reads the pressure (its red line is the P&W's)")
    T.near(o.oil_press_tape[3], 300, 1e-9, "P&W 300 psi at the tape's top")
    T.near(o.oil_press_tape[4], 40, 1e-9, "P&W 40 psi below the red line")
    inp.type = "RR"
    inp.n3 = {0, 0, 0, 0}
    inp.oil_psi = {25, 162.5, 300, 20}
    o = D.update(s, inp, DT)
    T.near(o.oil_press_tape[1], 70, 1e-9, "RB211 25 psi (below 70 % N3) on the red line")
    T.near(o.oil_press_tape[2], 70 + 137.5 * 230 / 275, 1e-9, "RB211 162.5 psi half way up")
    T.near(o.oil_press_tape[3], 300, 1e-9, "RB211 300 psi at the top")
    T.near(o.oil_press_tape[4], 65, 1e-9, "RB211 20 psi below the red line")
    inp.n3 = {80, 80, 80, 80}
    inp.oil_psi = {35, 35, 35, 35}
    o = D.update(s, inp, DT)
    T.near(o.oil_press_tape[1], 70 + 0.8 * 230 / 265, 1e-6, "RB211 at 80 % N3: 35.8 psi just above the 35 psi red line")
    inp.type = "GE"
    running(inp, 112)
    inp.oil_psi = {35, 35, 35, 35}
    o = D.update(s, inp, DT)
    T.near(o.oil_press_tape[1], 70 + 1 * 230 / 265, 1e-6, "CF6 at 112 % N2: 36 psi just above its 35 psi red line")
end

-- oil quantity: the oil in the engine leaves the tank once it turns; each
-- engine its own X-Plane ratio; the CF6 in US quarts (FCOM p.848). (2026-12-04,
-- N19-ENG-22) each type's full tank: the PW4056's 32.6 L tank (PW_PPM
-- p.374), the RB211's 22.5 L usable oil (TCDS_RB211 p.21); the fill and the
-- oil in the engine the previous 33-37 L and 7-11 L of the CF6's 37 L
do
    local s, inp = D.new(fixed(0)), D.inputs()
    local PW = D.OIL.PW.qty_full
    inp.oil_ratio = {1, 0.5, 1, 1}
    for n = 1, 4 do inp.n1[n] = 0 end
    local o = D.update(s, inp, DT)
    T.near(o.oil_qty[1], PW * 33 / 37, 1e-9, "P&W stopped, the least fill: 29.1 L")
    T.near(o.oil_qty[2], PW * 33 / 37 / 2, 1e-9, "engine 2's own ratio")
    inp.n1 = {20, 7.5, 0, 0}
    o = D.update(s, inp, DT)
    T.near(o.oil_qty[1], PW * 26 / 37, 1e-9, "running: 6.2 L in the engine")
    T.near(o.oil_qty[2], PW * 29.5 / 37 / 2, 1e-9, "7.5 % N1: half of it")
    T.check(not o.oil_qty_magenta[2], "P&W: no magenta (no low limit in the manuals)")
    s = D.new(fixed(1))
    inp.n1 = {0, 20, 0, 0}
    inp.oil_ratio = {1, 1, 1, 1}
    o = D.update(s, inp, DT)
    T.near(o.oil_qty[1], 32.6, 1e-9, "P&W stopped, full: the tank's 32.6 L (before 37)")
    T.near(o.oil_qty[2], 32.6 * 26 / 37, 1e-9, "P&W running, full: 22.9 L")
    inp.type = "RR"
    o = D.update(s, inp, DT)
    T.near(o.oil_qty[1], 22.5, 1e-9, "RB211 stopped, full: the usable 22.5 L (before 37)")
    T.check(o.oil_qty[2] > 15.8 and o.oil_qty[2] < 15.9, "RB211 running, full: 15.8 L (" .. o.oil_qty[2] .. ")")
    s = D.new(fixed(0))
    inp.type = "GE"
    inp.oil_ratio = {1, 1, 1, 0.75}
    inp.n1 = {20, 20, 20, 20}
    o = D.update(s, inp, DT)
    T.near(o.oil_qty[1], 26 / 0.946353, 1e-9, "CF6: 26 L shows as 27.5 US qt")
    T.check(not o.oil_qty_magenta[4], "6.9 qt below the others, not in cruise: white")
    inp.cruise = true
    o = D.update(s, inp, DT)
    T.check(o.oil_qty_magenta[4] and not o.oil_qty_magenta[1], "in cruise, the lowest 6 qt or more below: magenta (FCOM p.890)")
    inp.cruise = false
    inp.oil_ratio[4] = 0.1
    o = D.update(s, inp, DT)
    T.check(o.oil_qty_magenta[4], "2.7 qt: low, magenta")
end

-- vibration: the highest source and its level (FCOM p.849-850)
do
    local s, inp = D.new(fixed(0)), D.inputs()
    local o = D.update(s, inp, DT)
    T.check(all(o.vib, 0) and all(o.vib_source, 0), "stopped: 0, no source (BB)")
    s.vib_units[1] = {N1 = 1.0, N2 = 0.5, FAN = 0.8, LPT = 0.3}
    inp.n1[1], inp.n2[1] = 50, 100
    o = D.update(s, inp, DT)
    T.near(o.vib[1], 0.5, 1e-9, "P&W: N2 0.5 at 100 % above N1 1.0 at 50 % (0.25)")
    T.equal(D.VIB_SOURCES.PW[o.vib_source[1]], "N2", "P&W: source N2")
    inp.n1[1] = 100
    o = D.update(s, inp, DT)
    T.equal(D.VIB_SOURCES.PW[o.vib_source[1]], "N1", "P&W: source N1 at 100 % N1")
    inp.type = "GE"
    o = D.update(s, inp, DT)
    T.near(o.vib[1], 0.8, 1e-9, "CF6: FAN 0.8")
    T.equal(D.VIB_SOURCES.GE[o.vib_source[1]], "FAN", "CF6: source FAN")
end

-- N1, N2 and N3 red at their operating limits (FCOM p.833-836, p.843-844;
-- CF6: ATA70_80 p.395 N1 117.5 %, N2 112.5 %)
T.equal(D.RPM_RED.GE.n1, 117.5, "CF6 N1 red line 117.5 %")
T.equal(D.RPM_RED.GE.n2, 112.5, "CF6 N2 red line 112.5 %")
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "GE"
    inp.n1 = {117.4, 117.5, 100, 100}
    inp.n2 = {100, 100, 112.5, 112.4}
    local o = D.update(s, inp, DT)
    T.check(not o.n1_red[1] and o.n1_red[2], "CF6: N1 red from 117.5 %")
    T.check(o.n2_red[3] and not o.n2_red[4], "CF6: N2 red from 112.5 %")
    T.check(not o.n3_red[1], "CF6: no N3")
    inp.type = "PW"
    inp.n1 = {111.4, 111.3, 100, 100}
    inp.n2 = {100, 100, 105.5, 105.4}
    o = D.update(s, inp, DT)
    T.check(o.n1_red[1] and not o.n1_red[2], "P&W: N1 red from 111.4 % (the panel's previous value)")
    T.check(o.n2_red[3] and not o.n2_red[4], "P&W: N2 red from 105.5 % (PW_PPM p.7, TCDS E24NE p.3: 10,450 rpm; before 111.4)")
    inp.type = "RR"
    inp.n2 = {109.5, 100, 100, 100}
    inp.n3 = {100, 101.5, 101.4, 100}
    o = D.update(s, inp, DT)
    T.check(o.n2_red[1], "RB211: N2 red from 109.5 %")
    T.check(o.n3_red[2] and not o.n3_red[3], "RB211: N3 red from 101.5 %")
    inp.n1 = {110.5, 110.4, 100, 100}
    o = D.update(s, inp, DT)
    T.check(o.n1_red[1] and not o.n1_red[2],
        "RB211: N1 red from 110.5 % (TCDS_RB211 p.18, of 3,900 rpm: 2026-11-25; before 111.4, P&W's)")
end

-- the P&W EPR tape red when max EPR is reached (FCOM p.834, p.873), with the
-- EEC holding EPR within 0.002 of it; no max EPR (0): never red
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.epr_max = {1.50, 1.50, 1.50, 0}
    inp.epr = {1.40, 1.498, 1.51, 1.60}
    local o = D.update(s, inp, DT)
    T.check(not o.epr_red[1], "EPR 1.40 below max 1.50: white")
    T.check(o.epr_red[2], "EPR 1.498 at max (within the EEC's band): red")
    T.check(o.epr_red[3], "EPR above max (alternate mode): red")
    T.check(not o.epr_red[4], "no max EPR: not red")
    inp.epr[2] = 1.494
    o = D.update(s, inp, DT)
    T.check(o.epr_red[2], "1.494: still red (white again only 0.01 below)")
    inp.epr[2] = 1.489
    o = D.update(s, inp, DT)
    T.check(not o.epr_red[2], "1.489: white")
    -- (2026-11-24, D of the 2026-11-23 review: DSP-6 d) from white, 0.006
    -- below: white still (red within 0.003, white again 0.01 below: the
    -- hysteresis swapped passed every test)
    inp.epr[2] = 1.494
    o = D.update(s, inp, DT)
    T.check(not o.epr_red[2], "from white, 1.494 (0.006 below max): white (red only within 0.003)")
    inp.type = "GE"
    inp.epr = {1.6, 1.6, 1.6, 1.6}
    o = D.update(s, inp, DT)
    T.check(not o.epr_red[1], "CF6: no EPR")
end

-- the secondary engine exceedances for the partial format (5-2 step 6b;
-- FCOM p.852-854, p.874): N2 at its operating limit, the oil at a caution
-- range or its operating limit or magenta, the vibration at the high band
do
    local s, inp = D.new(fixed(0)), D.inputs()
    running(inp, 95)
    inp.oil_psi = {90, 90, 90, 90}
    inp.oil_degc = {100, 100, 100, 100}
    local o = D.update(s, inp, DT)
    T.check(not o.exceed_n2 and not o.exceed_oil and not o.exceed_vib, "normal: no exceedance")
    inp.n2[3] = 111.5
    o = D.update(s, inp, DT)
    T.check(o.exceed_n2 and not o.exceed_oil, "P&W N2 3 at 111.5 % (red line 111.4): N2")
    inp.n2[3] = 95
    inp.oil_psi[2] = 40
    o = D.update(s, inp, DT)
    T.check(o.exceed_oil and not o.exceed_n2, "oil pressure 2 at 40 psi (red line 70): oil")
    inp.oil_psi[2] = 90
    inp.oil_degc[4] = 162
    o = D.update(s, inp, DT)
    T.check(not o.exceed_oil, "P&W oil temperature 4 at 162.95 °C (amber band above 163): none")
    inp.oil_degc[4] = 163
    o = D.update(s, inp, DT)
    T.check(o.exceed_oil, "P&W oil temperature 4 at 163.95 °C (amber band above 163): oil")
    inp.oil_degc[4] = 100
    inp.cutoff[2], inp.running[2], inp.n2[2], inp.oil_psi[2] = true, false, 0, 0
    o = D.update(s, inp, DT)
    T.check(not o.exceed_oil, "an engine shut down at 0 psi: no exceedance (white, FCOM p.846)")
    inp.type = "GE"
    running(inp, 65)
    inp.oil_psi = {13, 30, 30, 30}
    o = D.update(s, inp, DT)
    T.check(o.exceed_oil, "CF6 oil pressure in the amber band: oil")
    inp.oil_psi[1] = 30
    inp.oil_ratio = {1, 1, 1, 0.1}
    o = D.update(s, inp, DT)
    T.check(o.exceed_oil and o.oil_qty_magenta[4], "CF6 oil quantity low (magenta): oil")
    T.equal(D.VIB_HIGH, 4.0, "the vibration's high band: 4.0 units (ATA70_80 p.395)")
    -- (2026-11-24, D of the 2026-11-23 review: DSP-6 d) the RB211's N3 at
    -- its red line brings up the partial format as N2's (FCOM p.852-854; the
    -- mutant without N3 passed every test)
    inp.type = "RR"
    inp.oil_ratio = {1, 1, 1, 1}
    inp.oil_psi = {90, 90, 90, 90}
    running(inp, 95)
    inp.n3 = {100, 101.5, 100, 100}
    o = D.update(s, inp, DT)
    T.check(o.n3_red[2] and o.exceed_n2, "RB211 N3 2 at 101.5 % (its red line): the N2 exceedance's partial format")
    inp.n3 = {100, 100, 100, 100}
    o = D.update(s, inp, DT)
    T.check(not o.exceed_n2, "N3 back: none")
end


-- (2026-11-04) the scavenge oil filter (notes/ATA-70-80.md §11): ENG n OIL
-- FILT with its switch closed and the engine turning, the CF6 only
-- (ATA70_80 p.522; FCOM p.891, the 570)
do
    local s, inp = D.new(), D.inputs()
    inp.type = "GE"
    for n = 1, 4 do inp.n2[n], inp.cutoff[n], inp.running[n] = 65, false, true end
    inp.oil_filter[3] = true
    local o = D.update(s, inp, DT)
    T.check(o.oil_filt_msg[3] and not o.oil_filt_msg[1], "CF6 filter clogging: ENG 3 OIL FILT")
    T.check(o.oil_filt_status[3] and not o.oil_filt_status[1], "CF6: STATUS ENG 3 OIL FILT with it (ATA70_80 p.522)")
    inp.n2[3] = 0
    o = D.update(s, inp, DT)
    T.check(not o.oil_filt_msg[3] and not o.oil_filt_status[3], "engine 3 not turning: no oil flow, no ENG 3 OIL FILT")
    -- (2026-12-04, N19-ENG-17) the 109's too (FCOM p.901; PW_PPM p.482: an
    -- advisory, no STATUS in the manuals); the RB211's oil flowing by its N3
    inp.type, inp.n2[3] = "PW", 65
    o = D.update(s, inp, DT)
    T.check(o.oil_filt_msg[3] and not o.oil_filt_msg[1], "P&W filter clogging: ENG 3 OIL FILT (before: the CF6's only)")
    T.check(not o.oil_filt_status[3], "P&W: no STATUS ENG 3 OIL FILT")
    inp.type = "RR"
    inp.n2[3], inp.n3 = 9, {65, 65, 15, 65}
    o = D.update(s, inp, DT)
    T.check(o.oil_filt_msg[3] and not o.oil_filt_status[3], "RB211 at 15 % N3 (IP's N2 9 %): ENG 3 OIL FILT, no STATUS")
    inp.n3[3] = 5
    o = D.update(s, inp, DT)
    T.check(not o.oil_filt_msg[3], "RB211 at 5 % N3: not turning, none")
end

-- (2026-11-04) the oil overheating (notes/ATA-70-80.md §12): with the oil
-- flowing, past the amber band (ENG n OIL TEMP) in about 100 s from 80 °C;
-- repaired, it cools back
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "PW"
    running(inp, 65)
    for n = 1, 4 do inp.oil_degc[n] = 80 end
    local o = run(s, inp, 10)
    T.check(not o.oil_temp_msg[2], "oil 80 °C: no ENG 2 OIL TEMP")
    inp.oil_hot[2] = true
    o = run(s, inp, 60)
    T.check(not o.oil_temp_msg[2], "oil overheat 2 after 60 s: not yet (" .. o.oil_degc[2] .. " °C)")
    o = run(s, inp, 60)
    T.check(o.oil_temp_msg[2] and not o.oil_temp_msg[1], "oil overheat 2 after 120 s: ENG 2 OIL TEMP (" .. o.oil_degc[2] .. " °C)")
    inp.oil_hot[2] = false
    o = run(s, inp, 240)
    T.check(not o.oil_temp_msg[2], "repaired: cooled, no ENG 2 OIL TEMP (" .. o.oil_degc[2] .. " °C)")
end

-- (2026-11-25) the RB211's oil flowing by its core's speed, N3 (X-Plane's
-- N2), as the others' by their N2: in a start's first seconds its IP's
-- shown N2 (between N1 and N3) is still under the 10 % the N3 is past
do
    local s, inp = D.new(fixed(0)), D.inputs()
    inp.type = "RR"
    running(inp, 65)
    inp.n1 = {3, 3, 3, 3}
    inp.n2 = {9.6, 9.6, 9.6, 9.6}
    inp.n3 = {15, 15, 15, 15}
    for n = 1, 4 do inp.oil_degc[n] = 80 end
    inp.oil_hot[2] = true
    local o = run(s, inp, 120)
    T.check(o.oil_degc[2] > o.oil_degc[1] + 50, string.format(
        "RB211: the oil flowing by N3 (15 %%), its IP's N2 at 9.6 %%: overheat 2 heats it (%.0f against %.0f °C)", o.oil_degc[2], o.oil_degc[1]))
end
T.done()
