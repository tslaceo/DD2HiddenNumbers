-- Text broken into lines no wider than a given width. Pure: the caller measures.
--
--   Wrap.lines(text, width, em, measure) -> { string, ... }
--     measure(s) -> px. The first line is at most `width` px wide, the ones after it `em` px less (they stand an em
--     in; 0: all alike). Broken at spaces, as many words on a line as fit, but never inside a number grouped as
--     I18n.num groups it (a group of three digits after a digit: "2 000"), nor between a number and its unit of time
--     ("1 с", "15 min."); a word wider than a line alone is broken between UTF-8 characters, never inside one (at least
--     one character a line; a word that is not valid UTF-8 is kept whole). {} for a text of nothing but spaces.
local Wrap = {}

local UNITS = {}
for unit in ("с сек мин ч день дня дней s sec min h day days"):gmatch("%S+") do UNITS[unit] = true end

-- The longest head of `word` (at least its first character) that is at most `avail` px wide, and the rest; nil when
-- the word is not valid UTF-8 or is one character.
local function split(word, avail, measure)
    local n = utf8.len(word)
    if not n or n < 2 then return nil end
    local function head(keep) return word:sub(1, utf8.offset(word, keep + 1) - 1) end
    local lo, hi = 1, n - 1
    while lo < hi do
        local mid = (lo + hi + 1) // 2
        if measure(head(mid)) <= avail then lo = mid else hi = mid - 1 end
    end
    local h = head(lo)
    return h, word:sub(#h + 1)
end

-- Whether `word`, up to its first character that is no Latin or Cyrillic letter, is a unit.
local function is_unit(word)
    local letters, after = word:match("^([%a\xD0\xD1\x80-\xBF]+)()")
    return UNITS[letters] and not word:find("^%d", after)
end

-- The words of `text`, its runs of non-spaces; a number's groups of three digits after a digit ("2 000", as I18n.num
-- writes it) and the unit after it stay with it as one word.
local function words_of(text)
    local list = {}
    for word in text:gmatch("%S+") do
        local last = list[#list]
        if last and last:find("%d$") and (word:find("^%d%d%d%f[%D]") or is_unit(word)) then
            list[#list] = last .. " " .. word
        else
            list[#list + 1] = word
        end
    end
    return list
end

-- `text` in lines at most `width` px wide, the continuations `em` px less (they stand an em in): at spaces, as many
-- words as fit; a word too wide for a line alone broken between characters. measure(s) -> px.
function Wrap.lines(text, width, em, measure)
    local out, line = {}, nil
    local function avail() return #out == 0 and width or width - em end
    for _, word in ipairs(words_of(text)) do
        if line then
            local try = line .. " " .. word
            if measure(try) <= avail() then
                line = try
            else
                out[#out + 1] = line
                line = nil
            end
        end
        if not line then
            while measure(word) > avail() do
                local h, rest = split(word, avail(), measure)
                if not h then break end
                out[#out + 1] = h
                word = rest
            end
            line = word
        end
    end
    if line then out[#out + 1] = line end
    return out
end

return Wrap
