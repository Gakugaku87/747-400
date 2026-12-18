-- The beacons' and strobes' flashes in the FlyWithLua lights probe's record
-- (2026-12-19, LIGHT-12: notes/ATA-33.md section 17; the probe is
-- tests/flight/fwl/B747_lights_probe.lua, its record
-- Output/B747_flighttest/lights_probe.csv, one line a frame).
--   luajit tests/flight/tools/lights_probe_read.lua <lights_probe.csv>
-- Per stretch of the same switch positions (pos8 the BEACON: 1 LWR, 0 OFF,
-- -1 BOTH; pos10 the STROBE: 0 ON), each column's flashes (brightness over
-- 0.5), their period, the time lit over 0.5 and over 0, the highest
-- brightness, and the shape of the first whole flash of beacon0, beacon1
-- and strobe0 (brightness every frame from its rise).
local path = arg[1]
local f = assert(io.open(path, "r"))
local head = f:read("*l")
local names = {}
for n in head:gmatch("[^,]+") do names[#names + 1] = n end
local rows = {}
for line in f:lines() do
    local r, i = {}, 0
    for v in line:gmatch("[^,]+") do i = i + 1 r[names[i]] = tonumber(v) end
    if r.t then rows[#rows + 1] = r end
end
f:close()
print(string.format("%d rows, %.2f s, frames %.1f a second", #rows, rows[#rows].t - rows[1].t,
    (#rows - 1) / (rows[#rows].t - rows[1].t)))

local COLS = {"beacon0", "beacon1", "beacon2", "beacon3", "strobe0", "strobe1", "strobe2", "strobe3", "flash_now"}
-- stretches of the same switches
local stretches, cur = {}, nil
for i, r in ipairs(rows) do
    local key = string.format("BEACON %s STROBE %s (beacon_sw %d strobe_sw %d override %d)",
        r.pos8 == 1 and "LWR" or r.pos8 == -1 and "BOTH" or r.pos8 == 0 and "OFF" or tostring(r.pos8),
        r.pos10 == 0 and "ON" or "OFF", r.beacon_sw, r.strobe_sw, r.override)
    if not cur or cur.key ~= key then
        cur = {key = key, first = i, last = i}
        stretches[#stretches + 1] = cur
    else
        cur.last = i
    end
end

for _, s in ipairs(stretches) do
    local t0, t1 = rows[s.first].t, rows[s.last].t
    print(string.format("\n%.2f-%.2f s (%.2f s): %s", t0, t1, t1 - t0, s.key))
    for _, c in ipairs(COLS) do
        local rises, lit_half, lit_any, top, was = {}, 0, 0, 0, false
        for i = s.first, s.last do
            local r, dt = rows[i], (i < s.last) and (rows[i + 1].t - rows[i].t) or 0
            local v = r[c]
            local on = v > 0.5
            if on and not was then rises[#rises + 1] = r.t end
            was = on
            if on then lit_half = lit_half + dt end
            if v > 0 then lit_any = lit_any + dt end
            if v > top then top = v end
        end
        local per = ""
        if #rises >= 2 then
            local gaps = {}
            for k = 2, #rises do gaps[#gaps + 1] = rises[k] - rises[k - 1] end
            local sum, lo, hi = 0, math.huge, 0
            for _, g in ipairs(gaps) do sum = sum + g lo = math.min(lo, g) hi = math.max(hi, g) end
            per = string.format(" period %.3f s (%.3f-%.3f), %.1f a minute", sum / #gaps, lo, hi, 60 * #gaps / sum)
        end
        print(string.format("  %-9s %2d flashes%s; lit >0.5 %.2f s, >0 %.2f s; top %.3f%s", c, #rises, per,
            lit_half, lit_any, top, #rises > 0 and string.format("; first rise %.3f s", rises[1] - t0) or ""))
    end
    -- the first whole flash's shape of beacon0, beacon1 and strobe0: the
    -- frames from the one before its rise above 0 to its fall to 0
    for _, c in ipairs({"beacon0", "beacon1", "strobe0"}) do
        local i, start = s.first + 1, nil
        while i <= s.last do
            if rows[i][c] > 0 and rows[i - 1][c] == 0 then start = i break end
            i = i + 1
        end
        if start then
            local parts = {}
            local k = start - 1
            while k <= s.last and (k < start or rows[k][c] > 0 or k == start) do
                parts[#parts + 1] = string.format("%.3f:%.2f", rows[k].t - rows[start].t, rows[k][c])
                k = k + 1
                if #parts > 60 then break end
            end
            if k <= s.last then parts[#parts + 1] = string.format("%.3f:%.2f", rows[k].t - rows[start].t, rows[k][c]) end
            print(string.format("  %s's first flash: %s", c, table.concat(parts, " ")))
        end
    end
end
