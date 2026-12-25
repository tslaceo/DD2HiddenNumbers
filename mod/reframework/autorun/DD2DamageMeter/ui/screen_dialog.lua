-- The question before a reset on the mod's full screen (ui/screen.lua), as the game asks its own: the screen goes
-- nearly black, in the middle a leather plate whose sides melt away, the question on it and the two answers one under
-- the other. Its texts: i18n `dialog_<id>`, `dialog_yes`, `dialog_no`; every sentence of a question has a line of its own.
-- It comes as the game's does: the black, the plate and the words together over 6 frames, then at once the light under
-- the answer, at its brightest; it goes without the light, the rest over 5 frames. A new motion has it there at once.
--
--   ScreenDialog.draw(b, dialog, breath)    b: the screen's brush, whose motion keeps what is on its way; dialog: nil |
--                  { id, yes = whether "Yes" is the chosen answer }; breath(since, t) -> how strong the light is.
--                  While there is one the answers are all there is for the mouse
local SceneText = require("DD2DamageMeter/ui/scene_text")
local Wrap = require("DD2DamageMeter/ui/wrap")
local i18n = require("DD2DamageMeter/i18n")

local faded = SceneText.faded

local ScreenDialog = {}

local FRAME = 1 / 60
local COME, GO, FLY = 6 * FRAME, 5 * FRAME, 3 * FRAME
local BLACK, WHITE, GREY = 0xDE000000, 0x99F3FBFF, 0x59F3FBFF
local X, PLATE_Y, PLATE_W, PLATE_H = 960, 540, 1640, 460
local TEXT_Y, TEXT_W, TEXT_SIZE, LINE = 460, 1281, 26, 37.5
local ANSWER_SIZE, ANSWER_H, LIGHT_W, LIGHT_H = 28, 64, 807, 58
local ANSWERS = { { "yes", 620 }, { "no", 684 } }

-- The question in lines: a sentence each, one too long for the plate in as many as it needs.
local function lines_of(b, id)
    local lines = {}
    local text = i18n.t("dialog_" .. id):gsub("([%.%?!]) ", "%1\n")
    for sentence in text:gmatch("[^\n]+") do
        for _, s in ipairs(Wrap.lines(sentence, TEXT_W, 0, function(s) return b:width(s, TEXT_SIZE) end)) do
            lines[#lines + 1] = (s:gsub("\u{A0}", " ")) -- it held two words together
        end
    end
    return lines
end

-- How much of it is there, and since when its light is: d = { id, yes, since, gone (when it was answered) }.
local function strength(b, dialog)
    local m, t = b.motion, b.t
    local d = m.dialog
    if dialog ~= nil then
        if d == nil or d.gone ~= nil or d.id ~= dialog.id then
            -- a screen that is new has it whole
            d = { since = m.seen and t or -math.huge }
            m.dialog = d
        end
        d.id, d.yes = dialog.id, dialog.yes == true
        return math.min(1, (t - d.since + FRAME) / COME)
    end
    if d == nil then return 0 end
    d.gone = d.gone or t
    local k = 1 - (t - d.gone + FRAME) / GO
    if k <= 0.001 then
        m.dialog = nil
        return 0
    end
    return k
end

-- The light under the chosen answer: from the other one it flies, as under the rows.
local function light(b, d, breath)
    local to = ANSWERS[d.yes and 1 or 2][2]
    if d.y == nil then
        d.y, d.from, d.moved, d.breath, d.to = to, to, -math.huge, b.t, to
    elseif d.to ~= to then
        d.from, d.moved, d.to = d.y, b.t, to
    end
    local k = math.min(1, (b.t - d.moved + FRAME) / FLY)
    d.y = k < 1 and d.from + (to - d.from) * k or to
    local u = b.k
    b.dl:glow(b.x + (X - LIGHT_W / 2) * u, b.y + (d.y - LIGHT_H / 2) * u, b.x + (X + LIGHT_W / 2) * u,
        b.y + (d.y + LIGHT_H / 2) * u, breath(d.breath, b.t))
end

function ScreenDialog.draw(b, dialog, breath)
    local k = strength(b, dialog)
    b.motion.seen = true
    if k <= 0 then return end
    local d, u = b.motion.dialog, b.k
    -- over the whole picture, not the field alone
    b.kit:rect(0, 0, b.w, b.h, faded(BLACK, k))
    b.dl:plate(b.x + (X - PLATE_W / 2) * u, b.y + (PLATE_Y - PLATE_H / 2) * u, b.x + (X + PLATE_W / 2) * u,
        b.y + (PLATE_Y + PLATE_H / 2) * u, k)
    if dialog ~= nil and b.t - d.since >= COME - FRAME / 4 then light(b, d, breath) end
    local lines = lines_of(b, d.id)
    for i, s in ipairs(lines) do
        b:centre(X, TEXT_Y + (i - (#lines + 1) / 2) * LINE, s, TEXT_SIZE, faded(WHITE, k))
    end
    if dialog ~= nil then
        for i = #b.hits, 1, -1 do b.hits[i] = nil end
    end
    for _, a in ipairs(ANSWERS) do
        local on = (a[1] == "yes") == d.yes
        b:centre(X, a[2], i18n.t("dialog_" .. a[1]), ANSWER_SIZE, faded(on and WHITE or GREY, k), LIGHT_W)
        if dialog ~= nil then
            b:hit(a[1], X - LIGHT_W / 2, a[2] - ANSWER_H / 2, X + LIGHT_W / 2, a[2] + ANSWER_H / 2)
        end
    end
end

return ScreenDialog
