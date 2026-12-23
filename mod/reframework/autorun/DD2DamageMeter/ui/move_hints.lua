-- What the keys do while the player moves the meter (main/move_meter.lua): one line of hints as the ones at the bottom
-- of the settings window and as large, over the scene on a soft dark backdrop. It stands in the middle of the bottom
-- of the screen; while the meter is there, at another place of the bottom or the top where it is not. Drawn with the
-- journal's pen in both looks; no game logic and no texts of its own.
--
-- MoveHints.draw(state, settings) -> actions, err
--   state   = { sign = function(vk) -> tag | nil, name (what the signs of the keys are now), meter = nil or { x0, y0,
--             x1, y1 }, where the meter is on the screen }
--   actions = { done, cancel = boolean, dx, dy = -1|0|1 }    what was clicked: the mouse works while the REFramework
--             menu is open, and every sign does what its key does
--   err     = nil, or the message of an error caught while drawing. draw never raises
-- Button ids: "##dd2dm_mleft", "##dd2dm_mright", "##dd2dm_mup", "##dd2dm_mdown", "##dd2dm_mdone", "##dd2dm_mcancel".
-- MoveHints.reset() forgets the imgui calls found missing and how wide the line was.
local i18n = require("DD2DamageMeter/i18n")
local Kit = require("DD2DamageMeter/ui/kit")
local Pen = require("DD2DamageMeter/ui/journal_pen")
local SettingsUI = require("DD2DamageMeter/ui/settings_window")

local MoveHints = {}

local NAME = "DD2DamageMeter move"             -- the window's for imgui
local H, SIDE = 52, 26                         -- the line's height, and the room left and right of its words, in units
local FIRST_W = 600                            -- how wide it is taken to be before it was ever drawn
local EDGE = 36 / 1440                         -- from the edge of the screen, of its height
local APART = 12                               -- units, at least, from the meter
local DARK = 0.8

local ENTER, BACK, LEFT, UP, RIGHT, DOWN = 0x0D, 0x08, 0x25, 0x26, 0x27, 0x28
local ID = "##dd2dm_m"
local CLICKS = {
    [ID .. "left"] = { "dx", -1 }, [ID .. "right"] = { "dx", 1 }, [ID .. "up"] = { "dy", -1 },
    [ID .. "down"] = { "dy", 1 }, [ID .. "done"] = { "done", true }, [ID .. "cancel"] = { "cancel", true },
}

local missing, width                           -- the line's width in units, as it was drawn last

function MoveHints.reset()
    missing, width = {}, FIRST_W
end
MoveHints.reset()

local function hints()
    return {
        { i18n.t("hint_cancel"), { ID .. "cancel", BACK } },
        { i18n.t("hint_done"), { ID .. "done", ENTER } },
        { i18n.t("hint_move"), { ID .. "left", LEFT }, { ID .. "right", RIGHT }, { ID .. "up", UP },
            { ID .. "down", DOWN } },
    }
end

-- Where a line of w x h goes: the first of the six places that the meter leaves free, else the first.
local function place(w, h, u, meter)
    local dw, dh = Kit.display_size(missing)
    if dw == nil then dw, dh = 1920, 1080 end
    local edge = EDGE * dh
    local xs, first = { (dw - w) / 2, dw - w - edge, edge }, nil
    for _, y in ipairs({ dh - h - edge, edge }) do
        for _, x in ipairs(xs) do
            first = first or { x, y }
            local far = APART * u
            if meter == nil or x + w + far <= meter[1] or x - far >= meter[3] or y + h + far <= meter[2]
                    or y - far >= meter[4] then
                return Kit.round(x), Kit.round(y)
            end
        end
    end
    return Kit.round(first[1]), Kit.round(first[2])
end

function MoveHints.draw(state, settings)
    local actions = { done = false, cancel = false, dx = 0, dy = 0 }
    local u
    local err = Kit.panel({
        name = NAME, missing = missing, actions = actions, soft = DARK,
        place = function()
            local _, scale
            _, _, _, _, u, scale = SettingsUI.place(settings, missing)
            local w, h = Kit.round(width * u), Kit.round(H * u)
            local x, y = place(w, h, u, state.meter)
            return x, y, w, h, scale
        end,
        fill = function(k)
            local p, list = Pen.new(k, u, state.sign, missing), hints()
            local wide = p:hints_width(list)
            -- in the middle of the place also in the one frame that another device's signs make it wider or narrower
            local id = p:hints((width + wide) / 2, H / 2 - Pen.HINT_MIDDLE, list)
            width = wide + 2 * SIDE
            local what = CLICKS[id]
            if what then actions[what[1]] = what[2] end
        end,
    })
    return actions, err
end

return MoveHints
