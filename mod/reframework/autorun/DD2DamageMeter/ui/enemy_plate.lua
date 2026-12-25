-- The enemy plate in the fight (its model: plate_model.lua): what the enemy kinds near the player are weak to and shrug
-- off, and what the player's own attack gets, as a small table (a row per kind, a column per damage type) in the game's
-- own font over its soft dark backing; a thin bronze line under the header, whose words are smaller, as are the lines
-- below the table. It stands left of the boss bar when there is one (its right edge GAP px × `scale` before the bar's
-- left end, its top ABOVE GUI units × H / 1080 above the bar's middle), else at the top centre, where the boss bar
-- would be. It never covers the bar and never leaves the screen sideways: it is laid out in the room it has
-- (EnemyPlate.room, EnemyPlate.layout); its height is not limited, so a very large one (a size near its top, a long
-- list) can reach the bottom of the screen. On the background draw list (under every window), at FONT_SIZE px × the
-- setting `enemy_plate_size` (1 while it is missing) × Gfx.factor(). `scale`, of its paddings and of what it keeps from
-- the bar, is that too, but no more than at 100 %: they would take the room of the letters. That room is the one at
-- 100 % whatever the size, so a larger size never has smaller letters. No game access; the texts from i18n and the
-- journal's names of the types (Journal.type_label) and statuses (status_<name>).
--
--   Colours: "name" (the white of the pawns' speech), "weak" (a mult above ×1, green), "resist" (below, red), "immune"
--     (×0, and the beige grey of the header, "·", "?" and "нет данных"; the part labels and the immunity lines are
--     dimmed white), "you" (light blue), "plain" (×1,0, "+N").
--   EnemyPlate.rows(plate) -> { row }   the table: row = { label = seg | nil, indent = true | nil,
--     cells = { seg } | nil, note = seg | nil }, seg = { text, color, best = true | nil }; a name's label also has
--     `name`, the part of its text that is cut first (the name without its count and state).
--     The header first, when some row has cells: no label, the cells plate_col_<jt> in grey, in COLUMNS' order.
--     Then each kind, the boss's (plate.boss) first, then plate.rows in their order: its name row, the label "Гоблин
--     ×5 (в ярости)" in "name" (" ×N" when N > 1; the state when row.state is set: its word plate_state_<id>,
--     else the id itself), the cells its body's values in COLUMNS' order, the digits of I18n.mult without its "×"
--     ("0,75"), each in its direction's colour, "?" in grey for a column the body has no value of; with no body (or
--     one without a number), no cells but the note "нет данных" (plate_no_data) in grey across the columns. Then,
--     for a kind with cells, its part rows (row.part_rows, "weak" then "head" as the model gives them), indented,
--     the label plate_weak / plate_head in grey, the cells the part's values, "·" in grey for a type the part takes
--     as the body (the model leaves it out).
--     best: the cells of a row's largest value as shown, each when tied, none when all its values are equal or it
--     has none; a "·" counts with its body's value, so it is underlined when the body's value is the part's best;
--     "?" counts with none.
--     Rows that are not tables are skipped; a plate that is not a table has none.
--   EnemyPlate.lines(plate) -> { line }   the lines below the table, line = { { text, color } }: "+N ещё" (plate_more)
--     when plate.more > 0; the immunity lines, "Нёккен (ранен): не действует Сон, Заморозка" (plate_immune; the
--     kind named with its state, without the count; an unclear status's name with " ?" after it, Journal.mark_unclear:
--     "Ослепление ?") in grey, one per kind with immunities in the table's
--     order, under a boss the boss's alone, a line the same as one before it left out; then the "you" line.
--     Their joints are in their line's colour; segments of one colour side by side are one
--     segment, so each line is one segment while it fits.
--     The "you" line (plate_you, left out without plate.you): the types the player hits with, " · " between them, an
--     enchant's as plate_enchant; with a boss or a single row each with that kind's mult ("Дробящий ×1,0 · Огонь
--     (чары) ×1,5"); with more rows each with the kinds whose mult is not ×1 in parentheses after it (named
--     with their state, without the count, "Нёккен (ранен) ×4,5", so no two "×" stand side by side), and
--     "; остальные ×1,0" (plate_others) after them when some kind is ×1 ("Режущий (Огр ×0,8; остальные ×1,0) ·
--     Магия (Гоблин ×2,0, Огр ×1,3)"), or " ×1,0" alone when every kind is. A kind with no mult (the model
--     gives none it does not know) is in neither; a type no kind has a mult for stands alone.
--   EnemyPlate.wrap(plate, width, em, measure) -> { line }   those lines fitted into `width` px, measure(text) -> px
--     the width of a text: a line too wide breaks at its joints (" · ", ", ", "; ") onto continuation lines, each
--     `em` px (the font size) in, marked `line.indent = true`; a list's "," and the "you" line's ";" stay at the end
--     of the line broken (when they still fit), the other joints go; a piece (what lies between two joints) too wide
--     for its line is cut with "…" (at least the "…" itself). No line is wider than `width`.
--   EnemyPlate.layout(plate, width, px, measure, usual) -> L | nil   the plate laid out in `width` px (the room between
--     the paddings) at the set font size px, `usual` the one of 100 % (nil: px); measure(text, at) -> w, h of a text at
--     the font size `at`.
--     The table: the name column left-aligned, each label at most NAME_EM em wide (an indented one an em in and an em
--     less), a longer name cut with "…" before its count and state, which stay; then NAME_GAP px × the font's
--     factor, then the columns, each right-aligned, as wide as its widest header or cell, COL_GAP px × the factor
--     apart; a note at the columns' left. When the table is wider than `width`, the whole plate is laid out at a
--     smaller font: the largest that fits of the whole-pixel sizes and `usual` (the widths go with the font, so the
--     size that should fit, px × width / the table's width, is tried first), and px gets that one also when it fits
--     itself but is above it, so that no larger px has a smaller font; down to the floor, MIN_FIT × FONT_SIZE
--     (7 px) or MIN_FIT of px or of `usual`, whichever is the least; still wider there, the labels are cut to what the
--     columns leave (at least the "…"), and a table whose columns alone are wider stays wider. The lines below are
--     wrapped (as wrap) into `width` at that font. nil for a plate with neither.
--     L = { px, line_h, gap, w, h, lines = { { seg } } }: px the font size used; the lines one under another, line_h
--     high and gap (LINE_GAP px × px / FONT_SIZE) apart, h in all, each with its `part` ("head", "row", "below"); seg =
--     { text, color, x, w, under = true | nil, k = share | nil, label = true | nil }, x from the left of the room, w
--     its width, under for the best of a row, k: a text smaller than px, its share of it (w is the smaller one's),
--     label: a name or a part's label; w the widest line's right end.
--   EnemyPlate.room(boss, dw, dh, scale, t) -> px   the plate's largest width: from the screen's left margin
--     (MARGIN px × scale) to GAP px × scale before the boss bar's left end while there is a bar (see place), else the
--     display's width less the margin on both sides; never below 0
--   EnemyPlate.place(w, h, boss, dw, dh, scale, t) -> x, y   the top left of a w × h plate on a dw × dh display, in
--     whole pixels, x never below 0: left of the boss bar `boss` (as game/gauges.lua gives it, { x, y, width }, read
--     by EnemyBars.boss_left; any other true value is a bar that could not be read) when there is one, and for
--     HOLD s after it went (the bar's last place, so the plate does not jump when the bar blinks off for a frame);
--     else centred on dw with its top (BOSS_MIDDLE - ABOVE) units × H / 1080 down
--   EnemyPlate.draw(plate, settings, boss, t) -> err   the plate laid out in its room less the paddings, at its place;
--     the best of a row underlined, in its colour, as wide as its text. Nothing for a plate without rows or lines.
--     Never raises, whatever it is given: err = nil or the message of the error caught
--   EnemyPlate.COLUMNS   the table's columns: Slash Blow Shoot Fire Ice Thunder Light Magic
--   EnemyPlate.LINE_GAP, COL_GAP, NAME_GAP, NAME_EM, MIN_FIT, GAP, MARGIN, ABOVE, HOLD   the constants below
--   EnemyPlate.reset() forgets the held boss bar
local i18n = require("DD2DamageMeter/i18n")
local Journal = require("DD2DamageMeter/journal")
local EnemyBars = require("DD2DamageMeter/ui/enemy_bars")
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Gfx = require("DD2DamageMeter/ui/gfx")
local imgui = Gfx.imgui

local EnemyPlate = {}

local GUI_H = 1080         -- the bars' GUI space's height: a GUI unit is dh / GUI_H px
local FONT_SIZE = 14       -- px × scale
local HEAD, BELOW = 0.84, 0.92 -- the sizes of the header's words and of the lines below the table against the table's
local PAD_X, PAD_TOP, PAD_BOTTOM = 13, 12, 14 -- px × scale between the plate's edge and its text
local LINE_GAP = 12.7      -- px × the font's factor between two lines
local COL_GAP = 13         -- px × the font's factor between two columns of the table
local NAME_GAP = 20        -- px × the font's factor between the name column and the first column
local NAME_EM = 14         -- em (the font size) a label may take before it is cut
local MIN_FIT = 0.5        -- of FONT_SIZE, or of a smaller set size: the smallest the fit goes
local GAP = 24             -- px × scale between the plate's right edge and the boss bar's left end
local MARGIN = 8           -- px × scale the plate keeps from the screen's left and right edges
local ABOVE = 37           -- GUI units from the boss bar's middle up to the plate's top
local HOLD = 1             -- s the boss placement holds after the bar went
EnemyPlate.LINE_GAP, EnemyPlate.COL_GAP, EnemyPlate.NAME_GAP, EnemyPlate.NAME_EM = LINE_GAP, COL_GAP, NAME_GAP, NAME_EM
EnemyPlate.MIN_FIT, EnemyPlate.GAP, EnemyPlate.MARGIN = MIN_FIT, GAP, MARGIN
EnemyPlate.ABOVE, EnemyPlate.HOLD = ABOVE, HOLD

-- The plate's colours; the part labels and the lines below the table are HUD.dim.
local HUD = SceneText.HUD
local INK = { name = HUD.text, weak = 0xFF8ADB9F, resist = 0xFF8C96F0, immune = HUD.heading, you = 0xFFF0CDA0,
    plain = HUD.text }

-- The table's columns, in their fixed order (a column per damage type).
local COLUMNS = { "Slash", "Blow", "Shoot", "Fire", "Ice", "Thunder", "Light", "Magic" }
EnemyPlate.COLUMNS = COLUMNS

-- The joints between the pieces of a line below the table; a line breaks at them when it is too wide.
local SEP = " · "        -- between the "you" line's types
local LIST = ", "        -- between the names of a list (the immunities, a type's kinds)
local OTHERS = "; "      -- before the "you" line's other kinds at ×1, after a type's kinds
-- What of a joint stays at the end of a line broken at it (nothing of the others).
local KEEP = { [LIST] = ",", [OTHERS] = ";" }
local ELLIPSIS = "…"     -- the end of a piece cut
local TIMES = "×"        -- I18n.mult's sign, left out of a cell
local DOT = "·"          -- a part's cell where it takes what the body takes
local UNKNOWN = "?"      -- a body's cell the read gave no number for
local PART_LABEL = { weak = "plate_weak", head = "plate_head" }
local EMPTY = {}

local held, held_t -- the boss bar's place last given to EnemyPlate.place or room, and when

function EnemyPlate.reset()
    held, held_t = nil, nil
end

local function finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function round(v)
    return math.floor(v + 0.5)
end

local function list(t)
    return type(t) == "table" and t or EMPTY
end

local function color_of(mult)
    if mult <= 0 then return "immune" end
    if mult < 1 then return "resist" end
    if mult > 1 then return "weak" end
    return "plain"
end

local function name_of(row)
    local name = row.name
    if type(name) ~= "string" or name == "" then name = tostring(row.chara_id or "?") end
    return name
end

-- "Гоблин ×5": the name with the count when there are more than one, unless `no_count` (the lines below the table);
-- "Нёккен (ранен)": with the state in use when it is not Normal, its word plate_state_<id>, else the id
-- itself.
local function name_text(row, no_count)
    local name, n = name_of(row), row.count
    if not no_count and finite(n) and n > 1 then name = name .. " ×" .. i18n.num(n) end
    local state = row.state
    if type(state) == "string" and state ~= "" then
        local key = "plate_state_" .. state
        local word = i18n.t(key)
        if word == key then word = state end -- no text of that id: i18n gives the key back
        name = name .. " (" .. word .. ")"
    end
    return name
end

-- The plate's kinds: the boss's row, nil without one, and the other rows that are tables.
local function kinds_of(plate)
    local boss = type(plate.boss) == "table" and plate.boss or nil
    local rows = {}
    for _, r in ipairs(list(plate.rows)) do
        if type(r) == "table" then rows[#rows + 1] = r end
    end
    return boss, rows
end

-- The table -------------------------------------------------------------------------------------------------

-- A value as it is shown, in hundredths: what a row's best is found by.
local function shown(v)
    return math.floor(v * 100 + 0.5)
end

-- A value's cell: its digits without "×" ("0,75"), in its direction's colour.
local function value_cell(v)
    return { i18n.mult(v):sub(#TIMES + 1), color_of(v) }
end

-- A map's value of a column, nil without a finite one.
local function value(map, jt)
    local v = type(map) == "table" and map[jt] or nil
    return finite(v) and v or nil
end

-- Marks the cells of a row's largest value, values[i] the value of cell i (nil for none): each when tied, none when
-- every value is the same.
local function mark_best(cells, values)
    local hi, lo
    for i = 1, #COLUMNS do
        if values[i] then
            local v = shown(values[i])
            hi, lo = math.max(hi or v, v), math.min(lo or v, v)
        end
    end
    if hi == nil or hi == lo then return end
    for i = 1, #COLUMNS do
        if values[i] and shown(values[i]) == hi then cells[i].best = true end
    end
end

-- A kind's rows into `out`: its name row, with the body's cells or "нет данных", then its part rows.
local function kind_rows(out, row)
    local label = { name_text(row), "name", name = name_of(row) }
    local cells, values = {}, {}
    for i, jt in ipairs(COLUMNS) do
        values[i] = value(row.body, jt)
        cells[i] = values[i] and value_cell(values[i]) or { UNKNOWN, "immune" }
    end
    if next(values) == nil then
        out[#out + 1] = { label = label, note = { i18n.t("plate_no_data"), "immune" } }
        return
    end
    mark_best(cells, values)
    out[#out + 1] = { label = label, cells = cells }
    for _, p in ipairs(list(row.part_rows)) do
        if type(p) == "table" and PART_LABEL[p.kind] and type(p.mult) == "table" then
            local pc, pv = {}, {}
            for i, jt in ipairs(COLUMNS) do
                local v = value(p.mult, jt)
                pc[i] = v and value_cell(v) or { DOT, "immune" }
                pv[i] = v or values[i] -- a "·" takes what the body takes
            end
            mark_best(pc, pv)
            out[#out + 1] = { label = { i18n.t(PART_LABEL[p.kind]), "immune" }, indent = true, cells = pc }
        end
    end
end

local function table_rows(plate)
    local out = {}
    if type(plate) ~= "table" then return out end
    local boss, rows = kinds_of(plate)
    if boss then kind_rows(out, boss) end
    for _, r in ipairs(rows) do kind_rows(out, r) end
    for _, r in ipairs(out) do
        if r.cells then
            local header = {}
            for i, jt in ipairs(COLUMNS) do header[i] = { i18n.t("plate_col_" .. jt), "immune" } end
            table.insert(out, 1, { cells = header })
            break
        end
    end
    return out
end

function EnemyPlate.rows(plate)
    return table_rows(plate)
end

-- The lines below the table -----------------------------------------------------------------------------------
-- A line is first a list of pieces { text, color, joint, joint_color }, joint the separator before the piece (nil
-- for the first of a line) and joint_color its colour ("plain" unless given); EnemyPlate.lines renders them whole,
-- EnemyPlate.wrap fitted into a width.

local function piece(line, text, color, joint, joint_color)
    if text == nil or text == "" then return end
    line[#line + 1] = { text, color, #line > 0 and joint or nil, joint_color or "plain" }
end

-- `text` in `color` at the end of a rendered line: joined to the last segment when it has that colour.
local function add(line, text, color)
    if text == nil or text == "" then return end
    local last = line[#line]
    if last and last[2] == color then
        last[1] = last[1] .. text
    else
        line[#line + 1] = { text, color }
    end
end

-- "Гоблин: не действует Сон, Заморозка", joints and all in grey; nothing without an immunity.
local function immune_pieces(row)
    local out = {}
    for _, name in ipairs(list(row.immune)) do
        if type(name) == "string" then
            local text = Journal.mark_unclear(name, i18n.t("status_" .. name))
            if #out == 0 then text = i18n.t("plate_immune", name_text(row, true), text) end
            piece(out, text, "immune", LIST, "immune")
        end
    end
    return out
end

-- The "you" line's pieces, joints and all in its colour: with a boss or one row, each type with that kind's mult;
-- with more rows, the kinds whose mult is not ×1 in parentheses after it and "остальные ×1,0" after them when some
-- are ×1, or ×1,0 alone when all are. A kind with no mult is in neither.
local function you_pieces(you, boss, rows)
    local out = {}
    if type(you) ~= "table" then return out end
    local one = boss or (#rows == 1 and rows[1]) or nil
    for _, e in ipairs(list(you.types)) do
        if type(e) == "table" and e.jt ~= nil then
            local label = Journal.type_label(e.jt)
            if e.enchant then label = i18n.t("plate_enchant", label) end
            local by = list(e.by_kind)
            if one then
                local m = one.chara_id ~= nil and by[one.chara_id]
                if finite(m) then label = label .. " " .. i18n.mult(m) end
                piece(out, label, "you", SEP, "you")
            else
                local kinds, normal = {}, false -- { { text, joint } }; whether a kind is at ×1
                for _, r in ipairs(rows) do
                    local m = r.chara_id ~= nil and by[r.chara_id]
                    if finite(m) and m ~= 1 then
                        kinds[#kinds + 1] = { name_text(r, true) .. " " .. i18n.mult(m), LIST }
                    elseif finite(m) then
                        normal = true
                    end
                end
                if #kinds == 0 then
                    if normal then label = label .. " " .. i18n.mult(1) end -- alone with no kind's mult
                    piece(out, label, "you", SEP, "you")
                else
                    if normal then kinds[#kinds + 1] = { i18n.t("plate_others", i18n.mult(1)), OTHERS } end
                    kinds[#kinds][1] = kinds[#kinds][1] .. ")"
                    piece(out, label .. " (" .. kinds[1][1], "you", SEP, "you")
                    for i = 2, #kinds do piece(out, kinds[i][1], "you", kinds[i][2], "you") end
                end
            end
        end
    end
    if #out > 0 then out[1][1] = i18n.t("plate_you", out[1][1]) end
    return out
end

-- The lines below the table as lines of pieces.
local function below(plate)
    local lines = {}
    if type(plate) ~= "table" then return lines end
    local boss, rows = kinds_of(plate)
    local more = plate.more
    if finite(more) and more > 0 then
        lines[#lines + 1] = { { i18n.t("plate_more", math.floor(more)), "plain" } }
    end
    local seen = {} -- the immunity lines given, by their text
    for _, r in ipairs(boss and { boss } or rows) do -- under a boss its own alone
        local line = immune_pieces(r)
        local text = {}
        for _, p in ipairs(line) do text[#text + 1] = (p[3] or "") .. p[1] end
        text = table.concat(text)
        if #line > 0 and not seen[text] then
            seen[text] = true
            lines[#lines + 1] = line
        end
    end
    local you = you_pieces(plate.you, boss, rows)
    if #you > 0 then lines[#lines + 1] = you end
    return lines
end

function EnemyPlate.lines(plate)
    local out = {}
    for _, pl in ipairs(below(plate)) do
        local line = {}
        for _, p in ipairs(pl) do
            add(line, p[3], p[4])
            add(line, p[1], p[2])
        end
        out[#out + 1] = line
    end
    return out
end

-- `s` cut to at most max_w px with ELLIPSIS after it (the ELLIPSIS alone when nothing more fits).
local function cut(s, max_w, measure)
    local n = utf8.len(s)
    if not n then return s end
    local function at(keep) return s:sub(1, utf8.offset(s, keep + 1) - 1) .. ELLIPSIS end
    local lo, hi = 0, n - 1
    while lo < hi do
        local mid = (lo + hi + 1) // 2
        if measure(at(mid)) <= max_w then lo = mid else hi = mid - 1 end
    end
    return at(lo)
end

local function wrap_pieces(plines, width, em, measure)
    local out = {}
    for _, pl in ipairs(plines) do
        if #pl > 0 then
            local line, cw, avail
            local function open(indent)
                line, cw, avail = {}, 0, indent and width - em or width
                if indent then line.indent = true end
                out[#out + 1] = line
            end
            open(false)
            for _, p in ipairs(pl) do
                local text, color, joint, jc = p[1], p[2], p[3], p[4]
                local w = measure(text)
                if cw > 0 then
                    local jw = joint and measure(joint) or 0
                    if cw + jw + w <= avail then
                        add(line, joint, jc)
                        cw = cw + jw
                    else
                        local keep = KEEP[joint]
                        if keep and cw + measure(keep) <= avail then add(line, keep, jc) end
                        open(true)
                    end
                end
                if w > avail then
                    text = cut(text, avail, measure)
                    w = measure(text)
                end
                add(line, text, color)
                cw = cw + w
            end
        end
    end
    return out
end

function EnemyPlate.wrap(plate, width, em, measure)
    return wrap_pieces(below(plate), width, em, measure)
end

-- The layout ----------------------------------------------------------------------------------------------------

-- A label's text within max_w px: whole when it fits, else its name (the whole text without one) cut with "…" and
-- the rest of it (a name's count) after that.
local function label_text(label, max_w, measure)
    local text = label[1]
    if measure(text) <= max_w then return text end
    local name = label.name or text
    local rest = text:sub(#name + 1)
    return cut(name, max_w - (rest ~= "" and measure(rest) or 0), measure) .. rest
end

-- The table's size at the font size `at`, its labels at most name_max px wide (an indented one an em in): the
-- labels' texts by row, the name column's width, each column's, the gap after the names and the whole width.
local function size_table(trows, at, name_max, measure)
    local f = at / FONT_SIZE
    local function m(text) return (measure(text, at)) end
    local s = { at = at, labels = {}, cols = {}, name = 0, gap = NAME_GAP * f }
    local area = 0 -- the columns' width, or a note's when it is wider
    for i, r in ipairs(trows) do
        if r.label then
            local indent = r.indent and at or 0
            s.labels[i] = label_text(r.label, name_max - indent, m)
            s.name = math.max(s.name, indent + m(s.labels[i]))
        end
        local k = r.label and 1 or HEAD
        for c, cell in ipairs(r.cells or EMPTY) do s.cols[c] = math.max(s.cols[c] or 0, m(cell[1]) * k) end
        if r.note then area = math.max(area, m(r.note[1])) end
    end
    local cols = 0
    for c = 1, #s.cols do cols = cols + s.cols[c] + (c > 1 and COL_GAP * f or 0) end
    s.w = s.name + s.gap + math.max(area, cols)
    return s
end

-- The table's size at the font that fits `width`: the set size px when it fits and is no larger than the largest of
-- the whole-pixel sizes and `usual` that does, else that one, down to the floor (MIN_FIT × FONT_SIZE, or MIN_FIT of a
-- smaller px or `usual`); still too wide there, its labels cut to what the columns leave.
local function fit(trows, width, px, measure, usual)
    local s = size_table(trows, px, NAME_EM * px, measure)
    if #trows == 0 then return s end -- no table: nothing to shrink for
    local floor = MIN_FIT * math.min(px, usual, FONT_SIZE)
    local function at(size) return size_table(trows, size, NAME_EM * size, measure) end
    if s.w <= width then
        local up = px <= usual and math.min(usual, math.ceil(px)) or math.ceil(px)
        if up == px or at(up).w <= width then return s end
    end
    -- the widths go with the font: the whole size that should fit first, then a pixel up while one fits, else down
    local top = math.ceil(px) - 1 -- the largest whole size under px
    local n = math.min(top, math.floor(px * width / s.w))
    if n < floor then
        s = at(floor)
    else
        s = at(n)
        if s.w <= width then
            while n < top do
                local up = at(n + 1)
                if up.w > width then break end
                n, s = n + 1, up
            end
        else
            while s.w > width and n - 1 >= floor do
                n = n - 1
                s = at(n)
            end
            if s.w > width and n > floor then s = at(floor) end
        end
    end
    if s.at < usual and usual < px then
        local as_usual = at(usual)
        if as_usual.w <= width then s = as_usual end
    end
    if s.w > width then s = size_table(trows, s.at, width - (s.w - s.name), measure) end
    return s
end

local function layout(trows, blines, width, px, measure, usual)
    if #trows == 0 and #blines == 0 then return nil end
    local s = fit(trows, width, px, measure, usual or px)
    local at, f = s.at, s.at / FONT_SIZE
    local lines, line_h, w = {}, 0, 0
    -- k: the text's size against `at` (its width goes with it)
    local function seg(line, text, color, x, under, k)
        local sw, sh = measure(text, at)
        if k == 1 then k = nil end
        if k then sw = sw * k end
        line[#line + 1] = { text, color, x = x, w = sw, under = under, k = k }
        line_h, w = math.max(line_h, sh), math.max(w, x + sw)
        return sw
    end
    -- each column's right end
    local right, x = {}, s.name + s.gap
    for c = 1, #s.cols do
        right[c] = x + s.cols[c]
        x = right[c] + COL_GAP * f
    end
    for i, r in ipairs(trows) do
        local line = { part = (r.label or r.note) and "row" or "head" }
        if r.label then
            seg(line, s.labels[i], r.label[2], r.indent and at or 0)
            line[1].label = true
        end
        local k = r.label and 1 or HEAD
        for c, cell in ipairs(r.cells or EMPTY) do
            seg(line, cell[1], cell[2], right[c] - (measure(cell[1], at)) * k, cell.best, k)
        end
        if r.note then seg(line, r.note[1], r.note[2], s.name + s.gap) end
        lines[#lines + 1] = line
    end
    for _, wl in ipairs(wrap_pieces(blines, width, at, function(text) return (measure(text, at)) * BELOW end)) do
        local line, lx = { part = "below" }, wl.indent and at or 0
        for _, p in ipairs(wl) do lx = lx + seg(line, p[1], p[2], lx, nil, BELOW) end
        lines[#lines + 1] = line
    end
    local gap = LINE_GAP * f
    return { px = at, line_h = line_h, gap = gap, lines = lines, w = w, h = #lines * line_h + (#lines - 1) * gap }
end

function EnemyPlate.layout(plate, width, px, measure, usual)
    return layout(table_rows(plate), below(plate), width, px, measure, usual)
end

-- The place ---------------------------------------------------------------------------------------------

-- The boss bar the plate goes by: `boss` when there is one (its numbers kept), else the one held for HOLD s; nil
-- without either.
local function bar_of(boss, t)
    if boss then
        held, held_t = type(boss) == "table" and { x = boss.x, y = boss.y, width = boss.width } or {}, t
        return held
    end
    if held and finite(t) and finite(held_t) and t - held_t <= HOLD then return held end
    return nil
end

function EnemyPlate.room(boss, dw, dh, scale, t)
    local bar = bar_of(boss, t)
    local margin = MARGIN * scale
    if bar then
        local left = EnemyBars.boss_left(bar, dw, dh)
        return math.max(0, left - GAP * scale - margin)
    end
    return math.max(0, dw - 2 * margin)
end

function EnemyPlate.place(w, h, boss, dw, dh, scale, t)
    local unit = dh / GUI_H
    local bar = bar_of(boss, t)
    local x, y
    if bar then
        local left, middle = EnemyBars.boss_left(bar, dw, dh)
        x, y = left - GAP * scale - w, middle - ABOVE * unit
    else
        x, y = (dw - w) / 2, (EnemyBars.BOSS_MIDDLE - ABOVE) * unit
    end
    return math.max(0, round(x)), round(y)
end

-- The drawing -------------------------------------------------------------------------------------------

local P, Q = { 0, 0 }, { 0, 0 } -- positions handed to the draw list: filled anew for each call (the binding copies)

local function rect(dl, x0, y0, x1, y1, color)
    P[1], P[2], Q[1], Q[2] = x0, y0, x1, y1
    dl:add_rect_filled(P, Q, color, 0, 0)
end

-- The laid out plate L with its top left at (x0, y0), w × h: the backing, the texts, the bronze line under the header;
-- `thick`: a line under a best one.
local function draw_laid(L, x0, y0, w, h, scale, thick)
    local bg, x1, left, top = imgui.get_background_draw_list(), x0 + w, round(x0 + PAD_X * scale), y0 + PAD_TOP * scale
    bg:back(x0, y0, x1, y0 + h)
    local px, step = L.px, L.line_h + L.gap
    for i, line in ipairs(L.lines) do
        local y = round(top + (i - 1) * step)
        local middle = y + SceneText.MIDDLE * px
        for _, seg in ipairs(line) do
            local size, color = px * (seg.k or 1), INK[seg[2]] or INK.plain
            if line.part == "below" and seg[2] ~= "you" or seg.label and seg[2] == "immune" then color = HUD.dim end
            local x = left + seg.x
            SceneText.draw(bg, x, middle - SceneText.MIDDLE * size, seg[1], color, size)
            if seg.under then
                local uy = round(y + 1.15 * px)
                rect(bg, x, uy, x + seg.w, uy + thick, color)
            end
        end
        if line.part == "head" then bg:line(left - 2 * scale, x1 - 6 * scale, round(middle + step / 2)) end
    end
end

local function draw_plate(plate, settings, boss, t)
    local trows, blines = table_rows(plate), below(plate)
    local dw, dh = Gfx.display()
    if #trows == 0 and #blines == 0 or not dw then return end
    local size, usual = settings.values.enemy_plate_size, (Gfx.factor()) -- usual: what all is × at 100 %
    if not finite(size) then size = 1 end
    local scale, letters = usual * math.min(1, size), usual * size
    local room = EnemyPlate.room(boss, dw, dh, usual, t) - 2 * PAD_X * usual
    local L = layout(trows, blines, room, SceneText.hud_px(FONT_SIZE * letters), SceneText.size,
        SceneText.hud_px(FONT_SIZE * usual))
    local w, h = round(L.w + 2 * PAD_X * scale), round(L.h + (PAD_TOP + PAD_BOTTOM) * scale)
    local x0, y0 = EnemyPlate.place(w, h, boss, dw, dh, scale, t)
    draw_laid(L, x0, y0, w, h, scale, math.max(1, round(1.1 * letters)))
end

function EnemyPlate.draw(plate, settings, boss, t)
    local ok, err = pcall(draw_plate, plate, settings, boss, t)
    return not ok and tostring(err) or nil
end

return EnemyPlate
