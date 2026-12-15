-- The custom acf's selected heading bug and its dashed line on the centred
-- compass rose (2026-12-16, DSP-22's remainder, the comparison's candidate
-- 3; panel changes allowed anywhere since 2026-10-25). FCOM p.1142
-- (10.40.34): the selected heading in all modes but PLAN, a dashed line
-- from the marker to the airplane symbol, in MAP with LNAV, LOC or ROLLOUT
-- removed 10 s after the selected heading moved; p.1009's figure (109, MAP
-- CTR): the bug outside the rose, the dashed line to the airplane symbol.
-- B747.60.nd_model.lua already shows nd/<side>/hdg_bug and hdg_line all
-- round on the centred rose; the panel had no instrument for them there.
-- Run from the repository root:
--   luajit docs/overhaul/tools/panel_nd_ctr_hdg_bug.lua <acf in> <acf out>
-- It prints every change. In the Captain's and the F/O's ND, in the centred
-- displays' rotating group (GROUP Hdg Ofst:APP/VOR/MA, turned by
-- nd/up/<side> about its POS and ROTATE_OFFSET: the pivot), before the
-- current heading pointer (drawn over the bug, as on the expanded rose), a
-- GROUP ND Hdg Bug Ctr shown with nd/<side>/hdg_bug holding copies of the
-- same side's expanded instruments (their datarefs, conditions, lighting
-- and power kept):
--  - the bug (gen_needle Heading Bug: heading_bugP, 17 rows, its base on
--    row 15, 6.5 below its middle) turned by the selected heading
--    (laminar/B747/autopilot/heading/degrees) about the pivot, its middle
--    R_BUG out: the base on the rose's outer edge (the tick marks reach 229
--    from the rose's centre: panel_nd_ctr.lua), as the expanded bug's base
--    sits on the expanded rose;
--  - the dashed line (gen_needle Heading Bug Line, nd/<side>/hdg_line):
--    make_nd_hdg_line_ctr_image.ps1's image (232 rows, row 0 at the bug's
--    end), its middle R_LINE out: from 12 pixels out (past the MAP CTR
--    airplane symbol's apex, 6.5 above the rose's centre) into the bug's
--    middle bar (231 out).
-- POS is the pivot plus OFFSET (= -NEEDLE_OFFSET_Y), so the two readings of
-- a gen_needle's offsets agree (the stock expanded bug has POS 431 above
-- its pivot and OFFSET 442).
-- Names within the panel's 19 characters. The line endings are kept.
local src, dst = arg[1], arg[2]
assert(src and dst, "usage: panel_nd_ctr_hdg_bug.lua <acf in> <acf out>")

local f = assert(io.open(src, "rb"))
local text = f:read("*a")
f:close()
local nl = text:find("\r\n", 1, true) and "\r\n" or "\n"
local lines = {}
for l in (text:gsub("\r\n", "\n") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = l end
if lines[#lines] == "" then lines[#lines] = nil end
assert(not text:find("Hdg Bug Ctr", 1, true), "the acf already has the centred heading bug")

local R_BUG = 235.5     -- the bug's middle from the pivot: its base 229 out
local R_LINE = 116      -- the line image's middle: its 232 rows from 232 out to the pivot
local LINE_IMAGE = "EFIS/Maps/Centered/heading_bug_line_ctr"

local function ind(i) return #lines[i]:match("^(%s*)") end
local function name(i) return lines[i]:match("^%s*(.-)%s*$") end
local function group_end(i)
    local s = lines[i]:match("^(%s*)")
    local j = i + 1
    while not lines[j]:match("^" .. s .. "END_GROUP%s*$") do j = j + 1 end
    return j
end
local function gen_end(i)
    local n, j = ind(i), i + 1
    while lines[j] and not (lines[j]:match("%S") and ind(j) <= n) do j = j + 1 end
    return j - 1
end
local function is_child(j) return lines[j]:match("^%s*GROUP ") or lines[j]:match("^%s*gen_") or lines[j]:match("^%s*EFIS_map") end
local function children(i)
    local n, out = ind(i), {}
    for j = i + 1, group_end(i) - 1 do
        if ind(j) == n + 2 and is_child(j) then out[#out + 1] = j end
    end
    return out
end
-- the child whose name is nm, or nm and " 2" (the Captain's copies)
local function child(i, nm)
    for _, j in ipairs(children(i)) do
        local n = name(j):gsub("%s+", " ")
        if n == nm or n == nm .. " 2" then return j end
    end
    error("no " .. nm .. " in " .. name(i))
end
-- a property of a gen_ block, or of a GROUP's header (before its first child)
local function prop(i, key)
    local last = lines[i]:match("^%s*GROUP ") and group_end(i) - 1 or gen_end(i)
    for j = i + 1, last do
        if lines[i]:match("^%s*GROUP ") and ind(j) == ind(i) + 2 and is_child(j) then break end
        local v = lines[j]:match("^%s*" .. key .. " (.*)$")
        if v then return v, j end
    end
    error("no " .. key .. " in " .. name(i))
end
local function xy(v)
    local x, y = v:match("^([%d.%-]+) ([%d.%-]+)")
    return tonumber(x), tonumber(y)
end
local NAME_MAX = 19
local function header(kind, nm)
    assert(#nm <= NAME_MAX, nm .. ": longer than " .. NAME_MAX)
    return kind .. " " .. nm
end
-- a copy of a gen_ block at depth with a new header, POS, OFFSET,
-- NEEDLE_OFFSET_Y and (if given) IMAGE; all else as it is
local function copy(i, depth, head, x, y, r, image)
    local n = ind(i)
    local pre = string.rep(" ", depth)
    local o, seen = {pre .. head}, {}
    for j = i + 1, gen_end(i) do
        local l = lines[j]
        local body = l:match("%S") and l:sub(n + 1) or ""
        local key = body:match("^  (%u[%u_]*)")
        if key then seen[key] = true end
        if key == "POS" then
            o[#o + 1] = pre .. string.format("  POS %.6f %.6f", x, y)
        elseif key == "IMAGE" and image then
            o[#o + 1] = pre .. "  IMAGE " .. image
        elseif key == "OFFSET" then
            o[#o + 1] = pre .. string.format("  OFFSET %.6f", r)
        elseif key == "NEEDLE_OFFSET_Y" then
            o[#o + 1] = pre .. string.format("  NEEDLE_OFFSET_Y %.6f", -r)
        else
            o[#o + 1] = body == "" and "" or pre .. body
        end
    end
    assert(seen.POS and seen.OFFSET and seen.NEEDLE_OFFSET_Y and seen.IMAGE, name(i) .. ": not a needle with offsets")
    return o
end
local function add(o, block) for _, l in ipairs(block) do o[#o + 1] = l end end

local insert = {}       -- [line] = new lines before it
local changes = 0
local NDS = {{top = "Captain ND", side = "capt"}, {top = "First Officer ND", side = "fo"}}
for _, d in ipairs(NDS) do
    local top
    for i, l in ipairs(lines) do if l == "GROUP " .. d.top then top = i break end end
    assert(top, "no " .. d.top)
    local P = "laminar/B747/nd/" .. d.side .. "/"
    local function in_nd(nm)
        local hit
        for j = top + 1, group_end(top) - 1 do
            local n = name(j):gsub("%s+", " ")
            if n == nm or n == nm .. " 2" then assert(not hit, "two " .. nm); hit = j end
        end
        return assert(hit, "no " .. nm .. " in " .. d.top)
    end
    local grp = in_nd("GROUP Hdg Ofst:APP/VOR/MA")
    assert(prop(grp, "GROUP_ANIMATE_MODE") == "ROTATE", d.top .. ": Hdg Ofst:APP/VOR/MA does not rotate")
    assert(prop(grp, "DATAREF") == "laminar/B747/nd/up/" .. d.side, d.top .. ": not turned by nd/up/" .. d.side)
    local gx, gy = xy((prop(grp, "POS")))
    local px = gx + tonumber((prop(grp, "ROTATE_OFFSET_X")))
    local py = gy + tonumber((prop(grp, "ROTATE_OFFSET_Y")))
    local ptr = child(grp, "gen_needle Hdg Ptr:APP/VOR/MAP")
    local bug = in_nd("gen_needle Heading Bug")
    local line = in_nd("gen_needle Heading Bug Line")
    assert(prop(bug, "IMAGE") == "EFIS/Maps/Expanded/heading_bugP", d.top .. ": the expanded bug's image")
    assert(prop(bug, "SHOW_GREATER") == "0.500000 " .. P .. "hdg_bug", d.top .. ": the expanded bug's condition")
    assert(prop(line, "SHOW_GREATER") == "0.500000 " .. P .. "hdg_line", d.top .. ": the expanded line's condition")
    local suffix = name(bug):match(" 2$") and " 2" or ""
    local depth = ind(ptr)
    local pre = string.rep(" ", depth)
    local o = {}
    o[#o + 1] = pre .. header("GROUP", "ND Hdg Bug Ctr" .. suffix)
    o[#o + 1] = pre .. "  SHOW_GREATER 0.500000 " .. P .. "hdg_bug"
    add(o, copy(bug, depth + 2, header("gen_needle", "Hdg Bug Ctr" .. suffix), px, py + R_BUG, R_BUG, nil))
    add(o, copy(line, depth + 2, header("gen_needle", "Hdg Bug Line Ctr" .. suffix), px, py + R_LINE, R_LINE, LINE_IMAGE))
    o[#o + 1] = pre .. "END_GROUP"
    assert(not insert[ptr], "two changes at line " .. ptr)
    insert[ptr] = o
    changes = changes + 1
    print(string.format("%s (line %d): + GROUP ND Hdg Bug Ctr%s in Hdg Ofst:APP/VOR/MA (pivot %.1f %.1f) before Hdg Ptr:APP/VOR/MAP:",
        d.top, ptr, suffix, px, py))
    print(string.format("  the bug (a copy of line %d) POS %.1f %.1f, OFFSET %.1f, NEEDLE_OFFSET_Y %.1f",
        bug, px, py + R_BUG, R_BUG, -R_BUG))
    print(string.format("  the line (a copy of line %d) POS %.1f %.1f, OFFSET %.1f, NEEDLE_OFFSET_Y %.1f, IMAGE %s",
        line, px, py + R_LINE, R_LINE, -R_LINE, LINE_IMAGE))
end
print(changes .. " changes")

local out = {}
for i = 1, #lines do
    if insert[i] then for _, a in ipairs(insert[i]) do out[#out + 1] = a end end
    out[#out + 1] = lines[i]
end
local w = assert(io.open(dst, "wb"))
w:write(table.concat(out, nl), nl)
w:close()
print("written " .. dst)
