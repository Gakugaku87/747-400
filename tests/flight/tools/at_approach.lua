-- luajit tests/flight/tools/at_approach.lua [-trace[=a-b]] [-names=n1,n2,...] <run folder> [<run folder> ...]
-- The A/T on the approach (2026-12-11, the user's "the A/T went wild at
-- the landing": GE, a strong headwind; s502 to s505), from a run's
-- session.csv and events.csv: between each two of the scenario's marks
-- (the G/S's capture, LAND 3, 500 ft, FLARE, ROLLOUT) and from the last
-- to the record's end: the levers' travel a minute on 0.6 s reads (lever_1,
-- the 3D lever's 0..1) and their range, the A/T's command's (at_cmd) turns
-- (a change of direction after 0.02 of travel) and the time between them,
-- N1 1's range, the IAS's error to the A/T's target (tgt: X-Plane's
-- dial), the pitch's and the V/S's ranges, the along-track wind (TAS - GS)
-- and its change over 5 s (rms), the frame rate's lowest. With -trace each
-- 2 s from the first mark to the fifth (-trace=a-b: from mark a to mark b).
-- -names: the segments' names in the marks' order (for scenarios with other
-- marks than s502 to s505's, such as s506 and s507's).
local function split(line)
    local t = {}
    for x in (line .. ","):gmatch("([^,]*),") do t[#t + 1] = x end
    return t
end

local function report(dir, trace, names_arg)
    local marks = {}
    for line in io.lines(dir .. "/events.csv") do
        local f = split(line)
        if f[3] == "mark" then marks[#marks + 1] = tonumber(f[2]) end
    end
    local ix, rows = nil, {}
    for line in io.lines(dir .. "/session.csv") do
        local f = split(line)
        if not ix then
            ix = {}
            for k, name in ipairs(f) do ix[name] = k end
        else
            rows[#rows + 1] = f
        end
    end
    local function col(f, name) return tonumber(f[ix[name]]) end
    print(dir)
    local last_t = col(rows[#rows], "t")
    local names = names_arg or {"level", "G/S-LAND3", "LAND3-500", "500-FLARE", "FLARE-RO", "rollout"}
    for s = 1, #marks do
        local t0, t1 = marks[s], marks[s + 1] or last_t
        local n, sum, sq, lo, hi = 0, 0, 0, 99, -99
        local travel, last_lever, next_read, first_t, end_t = 0, nil, nil, nil, nil
        local lmin, lmax, nmin, nmax, pmin, pmax, vmin, vmax, fmin = 9, -9, 999, -999, 99, -99, 99999, -99999, 999
        local turns, dir_, ext, turn_ts = 0, 0, nil, {}
        local w = {}
        for _, f in ipairs(rows) do
            local t = col(f, "t")
            if t and t >= t0 and t < t1 then
                local e = col(f, "ias") - col(f, "tgt")
                n, sum, sq = n + 1, sum + e, sq + e * e
                lo, hi = math.min(lo, e), math.max(hi, e)
                local lever = col(f, "lever_1")
                first_t, end_t = first_t or t, t
                if not next_read or t >= next_read then
                    if last_lever then travel = travel + math.abs(lever - last_lever) end
                    last_lever, next_read = lever, t + 0.6
                end
                lmin, lmax = math.min(lmin, lever), math.max(lmax, lever)
                local n1 = col(f, "n1_1")
                nmin, nmax = math.min(nmin, n1), math.max(nmax, n1)
                local p, vs = col(f, "pitch"), col(f, "vs")
                pmin, pmax = math.min(pmin, p), math.max(pmax, p)
                vmin, vmax = math.min(vmin, vs), math.max(vmax, vs)
                fmin = math.min(fmin, col(f, "frame_rate") or 999)
                -- the command's turns (0.02 of hysteresis)
                local c = col(f, "at_cmd")
                if c then
                    if not ext then
                        ext = c
                    elseif dir_ >= 0 and c > ext then
                        ext, dir_ = c, 1
                    elseif dir_ <= 0 and c < ext then
                        ext, dir_ = c, -1
                    elseif math.abs(c - ext) >= 0.02 then
                        if dir_ ~= 0 then turns, turn_ts[#turn_ts + 1] = turns + 1, t end
                        dir_, ext = c > ext and 1 or -1, c
                    end
                end
                w[#w + 1] = {t, col(f, "tas") * 1.943844 - col(f, "gs_kt")}
            end
        end
        if n > 0 then
            local mean = sum / n
            local sd = math.sqrt(math.max(0, sq / n - mean * mean))
            local span = math.max(end_t - first_t, 1)
            local j, c, cn, wsum = 1, 0, 0, 0
            for k = 1, #w do
                wsum = wsum + w[k][2]
                while j < #w and w[j][1] < w[k][1] - 5 do j = j + 1 end
                if w[k][1] - w[j][1] >= 4.5 then c, cn = c + (w[k][2] - w[j][2]) ^ 2, cn + 1 end
            end
            local period = #turn_ts >= 3 and (turn_ts[#turn_ts] - turn_ts[1]) / (#turn_ts - 1) * 2 or nil
            print(string.format("  %-10s %4.0f s: levers %.3f a minute, %.2f..%.2f (%2.0f deg); the command's turns %d%s; N1 %.1f..%.1f; IAS - target %+.2f kt (sd %.2f, %+.1f..%+.1f); pitch %.1f..%.1f; V/S %.0f..%.0f; wind %.1f kt (5 s change %.2f rms); fps >= %.0f",
                names[s] or ("mark " .. s), span, travel / span * 60, lmin, lmax, 50 * (lmax - lmin), turns,
                period and string.format(" (a cycle %.0f s)", period) or "", nmin, nmax, mean, sd, lo, hi,
                pmin, pmax, vmin, vmax, wsum / #w, cn > 0 and math.sqrt(c / cn) or 0, fmin))
        end
    end
    local from_t = trace and marks[trace[1]]
    if from_t then
        local to_t = marks[trace[2]] or last_t
        print("  t      ias    tgt   lever  cmd    n1    pitch  vs     ra     wind  fma_at")
        local next_t = from_t
        for _, f in ipairs(rows) do
            local t = col(f, "t")
            if t and t >= next_t and t <= to_t then
                print(string.format("  %6.1f %6.1f %5.0f %6.3f %6.3f %5.1f %6.2f %6.0f %6.0f %5.1f %d",
                    t, col(f, "ias"), col(f, "tgt"), col(f, "lever_1"), col(f, "at_cmd") or -1, col(f, "n1_1"),
                    col(f, "pitch"), col(f, "vs"), col(f, "ra"), col(f, "tas") * 1.943844 - col(f, "gs_kt"),
                    col(f, "fma_at") or -1))
                next_t = t + 2
            end
        end
    end
end

local trace, names = nil, nil
for _, a in ipairs(arg) do
    if a == "-trace" then
        trace = {1, 5}
    elseif a:match("^%-trace=") then
        local m1, m2 = a:match("^%-trace=(%d+)%-(%d+)$")
        trace = {tonumber(m1) or 1, tonumber(m2) or 5}
    elseif a:match("^%-names=") then
        names = {}
        for n in (a:sub(8) .. ","):gmatch("([^,]*),") do names[#names + 1] = n end
    else
        report(a, trace, names)
    end
end
