-- The card of a skill as the mod shows it: its price in stamina and the short rows with its hidden numbers, written from
-- the words of skill_rows_data.lua and the game's own numbers (game/skill_numbers.lua). Pure Lua: no game access, no
-- drawing.
--
--   SkillRows.card(kind, id, form, raw) -> { cost = string | nil, rows = { { name, value } | { text }, ... } } | nil
--     kind: "skill" (a weapon skill, id its app.HumanCustomSkillID), "core" (a core skill, its app.HumanNormalSkillID) or
--       "action" (skill_rows_data.lua); form: 1, 2 or 3, the first one when it is none of them
--     raw: { [key] = number | { share = number } }, the numbers by the keys of SkillRows.needs; nil when nothing was read
--     In the mod's language. rows can be empty; nil when there is neither a price nor a row to show.
--   SkillRows.has(kind, id) -> boolean      whether the mod has something to say of the skill, in some form at least
--   SkillRows.needs(kind, id, form) -> { { key, build }, ... }      the numbers its card is written with, each once, and
--     what each was in the game's build 26256634 (nil: nothing can stand in for it); empty for a skill without a card
--
-- How a number is written (a Number's `as`):
--   amount: what is taken, "130"; a share of the maximum "80%"      per_second: the same of a frame's, by the second
--   least: an amount a price does not go below; 0: it has none, and the "[...]" with it is left out
--   percent: a share of the maximum, 0.09 -> "9", the % is in the text; an amount that is none is missing
--   whole_per_second: the same, whole      dec: up to 2 decimals (I18n.dec)      num: whole (I18n.num)
--   tenth: up to 1 decimal      share: 0.24 -> "24", the % is in the text      frames: frames as seconds, 600 -> "10"
--   factor: a factor in percent as the change it makes, 30 -> "-70%"; missing at 100, which changes nothing
--   and_one: the number and 1, 4.5 -> "5.5"
-- A number that is missing or not finite leaves out its whole line, never a part of it. Words before or about other rows
-- are there only with one of these.
local I18n = require("DD2DamageMeter/i18n")
local Data = require("DD2DamageMeter/skill_rows_data")

local SkillRows = {}

local FPS = 60

local function entry_of(kind, id)
    local skills = kind ~= nil and Data[kind]
    return skills and id ~= nil and skills[id] or nil
end

-- What `forms` has for the form: the last one goes for the forms after it.
local function of_form(forms, form)
    if forms == nil then return nil end
    if form ~= 2 and form ~= 3 then form = 1 end
    return forms[math.min(form, #forms)] or nil
end

-- numbers -------------------------------------------------------------------------------------------------------------

local function finite(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

-- The number of a source and whether it is a share of the maximum; nil when it is missing.
local function value_of(raw, source)
    local v = raw[source.key]
    if type(v) == "table" then return finite(v.share), true end
    return finite(v), false
end

local function amount(x, share)
    if share then return I18n.dec(x * 100) .. "%" end
    return I18n.dec(x)
end

local CONV = {
    amount = amount,
    least = function(x) return x ~= 0 and I18n.dec(x) end,
    per_second = function(x, share) return amount(x * FPS, share) end,
    percent = function(x, share) return share and I18n.dec(x * 100) or nil end,
    whole_per_second = function(x) return I18n.num(x * FPS) end,
    dec = function(x) return I18n.dec(x) end,
    num = function(x) return I18n.num(x) end,
    tenth = function(x) return I18n.dec(math.floor(x * 10 + 0.5) / 10) end,
    share = function(x) return I18n.dec(x * 100) end,
    frames = function(x) return I18n.dec(x / FPS) end,
    and_one = function(x) return I18n.dec(x + 1) end,
    factor = function(x)
        local text = I18n.dec(x - 100)
        if text == "0" then return nil end
        return (x > 100 and "+" or "") .. text .. "%"
    end,
}

-- The number as it is written, nil when it or the one it goes with is missing, false for a `least` that is none.
local function written(raw, number)
    local x, share = value_of(raw, number)
    if x == nil then return nil end
    if number.plus then
        local more, more_share = value_of(raw, number.plus)
        if more == nil or more_share ~= share then return nil end
        x = x + more
    end
    if number.times then
        local times, times_share = value_of(raw, number.times)
        if times == nil or times_share then return nil end
        x = x * times
    end
    if number.over then
        local over = value_of(raw, number.over)
        if over == nil or over == 0 then return nil end
        x = x / over
    end
    return CONV[number.as](x, share)
end

-- `text` with the line's numbers in their places, nil when one is missing; a "[...]" only when its number says more:
-- the other end of a range when it is another one, a least amount when there is one.
local function filled(text, nums, raw)
    local shown = {}
    for i, number in ipairs(nums) do
        shown[i] = written(raw, number)
        if shown[i] == nil then return nil end
    end
    text = text:gsub("%[(.-{(%d)}.-)%]", function(part, i)
        i = tonumber(i)
        if nums[i].as == "least" then return shown[i] and part or "" end
        return shown[i] ~= shown[i - 1] and part or ""
    end)
    return (text:gsub("{(%d)}", function(i) return shown[tonumber(i)] end))
end

-- the card ------------------------------------------------------------------------------------------------------------

local function rows_of(lines, raw, lang)
    local rows, over, numbered = {}, nil, false
    for _, line in ipairs(lines or {}) do
        if line.before then
            over = line
        elseif line.follows then
            if numbered then rows[#rows + 1] = { text = line[lang] } end
        else
            local value = filled(line.value[lang], line.nums, raw)
            if value ~= nil then
                if over then rows[#rows + 1] = { text = over[lang] } end
                over, numbered = nil, true
                rows[#rows + 1] = { name = line[lang], value = value }
            end
        end
    end
    return rows
end

function SkillRows.card(kind, id, form, raw)
    local entry = entry_of(kind, id)
    if entry == nil then return nil end
    raw = raw or {}
    local lang = I18n.lang()
    local price = of_form(entry.prices, form)
    local cost = price and filled(price[lang], price.nums, raw)
    local rows = rows_of(of_form(entry.rows, form), raw, lang)
    if cost == nil and #rows == 0 then return nil end
    return { cost = cost, rows = rows }
end

function SkillRows.has(kind, id) return entry_of(kind, id) ~= nil end

function SkillRows.needs(kind, id, form)
    local entry, out, known = entry_of(kind, id), {}, {}
    if entry == nil then return out end
    local function need(source)
        if source == nil or known[source.key] then return end
        known[source.key] = true
        out[#out + 1] = { key = source.key, build = source.build }
    end
    local function line_needs(line)
        for _, number in ipairs(line.nums) do
            need(number)
            need(number.plus)
            need(number.times)
            need(number.over)
        end
    end
    local price = of_form(entry.prices, form)
    if price then line_needs(price) end
    for _, line in ipairs(of_form(entry.rows, form) or {}) do line_needs(line) end
    return out
end

return SkillRows
