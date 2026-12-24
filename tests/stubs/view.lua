-- The game's main view (via.SceneView), laid over tests/stubs/reframework.lua: where in its window the game puts its
-- picture, and where on the window what is drawn is seen.
--
--   R.new(); ui.install(); local V = require("stubs/view").install(R)
--
--   V.rect = { l, t, r, b } | nil    the picture in the window, in px; nil (at first): it is all of the window
--   V.says               nil, or what get_PresentRect gives in place of it: a table is a rectangle again, whatever is
--                        in it, any other value comes as it is
--   V.window = { w, h } | nil        the window as the view has it; nil: as large as imgui's display (ui.display)
--   V.gone = true        there is no main view (a load)
--   V.poison = true      the view raises, whatever is asked
--   V.asked              how often it was asked for its rectangle
--   V.put(w, h, pw, ph)  a window of w x h with a picture of pw x ph in the middle; without pw it is all of it
--   V.project(x, y) -> { x, y }   what draw.world_to_screen gives for the point seen at (x, y) of the picture (0..1 of
--                        its width and height): the game's worldPos2ScreenPos is told the window's size and nothing of
--                        the bars, so it is that share of the window
--   V.seen(x, y, w, h) -> x, y    where on the window the game shows the point (x, y) of a GUI whose ScreenSize is
--                        w x h: it stretches that over its picture
local M = {}

local ui = require("stubs/ui")

function M.install(R)
    local V = { asked = 0 }

    local function window()
        if V.window then return V.window[1], V.window[2] end
        return ui.display.x, ui.display.y
    end
    local function rect()
        if V.rect then return V.rect[1], V.rect[2], V.rect[3], V.rect[4] end
        return 0, 0, window()
    end

    R.native("via.SceneManager", {})
    R.method("via.SceneManager", "get_MainView()", function()
        if V.gone then return nil end
        local view = R.object("via.SceneView") -- another wrapper each time: whoever keeps one keeps an old one
        view.poison = V.poison
        return view
    end, { static = true })
    R.method("via.SceneView", "get_PresentRect()", function()
        V.asked = V.asked + 1
        if V.says ~= nil and type(V.says) ~= "table" then return V.says end
        local l, t, r, b = rect()
        if V.says then l, t, r, b = V.says[1], V.says[2], V.says[3], V.says[4] end
        return { l = l, t = t, r = r, b = b }
    end)
    R.method("via.SceneView", "get_WindowSize()", function()
        local w, h = window()
        return { w = w, h = h }
    end)

    function V.put(w, h, pw, ph)
        ui.display = { x = w, y = h }
        V.rect = pw and { (w - pw) / 2, (h - ph) / 2, (w + pw) / 2, (h + ph) / 2 } or nil
    end

    function V.project(x, y)
        local w, h = window()
        return { x = x * w, y = y * h }
    end

    function V.seen(x, y, w, h)
        local l, t, r, b = rect()
        return l + x * (r - l) / w, t + y * (b - t) / h
    end

    return V
end

return M
