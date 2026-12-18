--[[
(2026-12-18; PROGRESS.md's noticed item on the FMC's long frames, notes/
ATA-34-61-FMC.md §215) The FMS module's long frames, part by part, for the
FMS module (B747.68.xt.fms.lua loads this file). XTLua's init.lua writes a
callout taking over 0.2 s of wall time to Output/B747_hitches.txt: the
FMC's after_physics took 0.2 to 2.5 s 128 times from 2026-12-15 to 12-18
(72 of them while X-Plane's own frames, the FMS bridge's lines in the same
file, stayed short), while the same events took no more than 0.03 s a frame
in tests/lib/xtlua.lua on the real navigation data. after_physics marks its
parts (B747_fms_part after each): when the whole took over PARTS_S, the
parts over PART_MIN_S go to the same file, each with the change of the
plugin's Lua memory in it, and the memory before and after the whole (the
plugin's modules share one Lua state and its collector: a part in which
the collector swept shows a drop, a part's own allocations a rise), at
most PARTS_MAX lines a load. In tests/lib/xtlua.lua on the real data the
parts together took about 0.2 ms a frame (D:/b747_review/arr_hitch/
parts_share.lua): a long part with no drop is a wait, not the part's work.
os.clock: the wall clock on Windows (the C library's clock(), 1 ms steps),
a file's or a page's wait included.
]]
local clock = os and os.clock
local PARTS_S, PART_MIN_S, PARTS_MAX = 0.2, 0.03, 60
local t0, tLast, kb0, kbLast = 0, 0, 0, 0
local names, times, kbs = {}, {}, {}
local n, written = 0, 0

-- at after_physics's start
function B747_fms_parts_start()
  if not clock then return end
  t0 = clock()
  tLast = t0
  kb0 = collectgarbage("count")
  kbLast = kb0
  n = 0
end

-- after a part: its name, the time since the mark before and the change of
-- the Lua memory (KB) since then
function B747_fms_part(name)
  if not clock then return end
  local t, kb = clock(), collectgarbage("count")
  local d = t - tLast
  tLast = t
  if d >= PART_MIN_S then
    n = n + 1
    names[n], times[n], kbs[n] = name, d, kb - kbLast
  end
  kbLast = kb
end

-- at after_physics's end: the line, when the whole was long
function B747_fms_parts_end()
  if not clock then return end
  local all = clock() - t0
  if all <= PARTS_S or written >= PARTS_MAX then return end
  written = written + 1
  local s = {}
  for i = 1, n do s[i] = string.format("%s %.2f (%+.1f MB)", names[i], times[i], kbs[i] / 1024) end
  local log = io and io.open("Output/B747_hitches.txt", "a")
  if log then
    log:write((os.date and os.date("%Y-%m-%d %H:%M:%S ")) or "", "xtlua B747.68.xt.fms.lua after_physics's parts: ",
      n > 0 and table.concat(s, ", ") or string.format("none over %.2f s", PART_MIN_S),
      string.format(" (all %.2f s; Lua %.0f to %.0f MB)", all, kb0 / 1024, collectgarbage("count") / 1024), "\n")
    log:close()
  end
end
