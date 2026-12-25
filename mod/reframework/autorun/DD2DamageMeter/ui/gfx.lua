-- The facade the ui files draw through. The game draws the mod with its own GUI (via.gui): native/canvas.lua keeps what
-- a frame drew, native/host.lua the screen it is put on. REFramework's imgui has the unseen windows and buttons the
-- mouse is read by, and REFramework's own menu; nothing of the mod is drawn with it on the game's picture. The ui files
-- take at their top
--
--   local Gfx = require("DD2DamageMeter/ui/gfx")
--   local imgui = Gfx.imgui
--
-- Every place and size above this file is in the pixels of the game's picture, (0, 0) its upper left corner: that is
-- the "display" and the "screen" of the ui files. For nearly everybody it is all of the game's window; with black at
-- its sides or above and below (game/picture.lua) it is a part of it, and this file alone turns the places between the
-- two. The game's GUI is stretched over the picture, so that the lists need nothing; imgui's calls and the projection
-- of a point of the world work in the window. A call that takes or gives a place and is not in IN_PICTURE below would
-- be wrong there: what the ui files begin to use has to be added.
--
--   Gfx.imgui       a stand-in for the global `imgui`: a field read gives the global's field of that moment (one it
--                   lacks is nil), but for five calls:
--                     push_font_size(px), pop_font_size()   the real ones are still called; the size is kept for the
--                                                           lists too
--                     calc_text_size(s) -> { x, y }         x: the width in the game's font, y: the font size
--                     get_window_draw_list(), get_background_draw_list()   the game's lists (native/canvas.lua)
--                   With black beside the picture the calls that take or give a place are turned.
--   Gfx.draw        the same for the global `draw`: its world_to_screen gives a place in the picture
--   Gfx.native() -> boolean   whether the game can draw this frame: its screen was ready when the frame began. Until it
--                   is, nothing is seen, but what is drawn is recorded all the same: the last frame shows as soon as
--                   the screen is ready
--   Gfx.seen() -> boolean     whether what this frame draws can be on the screen: Gfx.native(), and not so when no tick
--                   has come for IDLE_TICKS frames
--   Gfx.epoch() -> integer    grows when a text width measured before may be wrong (a glyph's or a face's widths
--                   learned, the screen ready, another display size, black beside the picture or no more): a file that
--                   keeps one drops it when this differs from the epoch it kept it with
--   Gfx.text_width(s, px, style, rest, narrow), Gfx.number_width(s, px, style, rest) -> number   the width of what the
--                   lists' `text` and `number` draw when asked so (a number has its digits in cells of one width);
--                   imgui.calc_text_size is for the default style
--   Gfx.px() -> number        the font size pushed last (the lists draw with it when none is given)
--   Gfx.display() -> w, h | nil   the size of the picture in px; nil while it cannot be asked or is none (a minimized
--                   game). Asked anew for each frame, and each time outside of one
--   Gfx.corner() -> x, y | nil    where its upper left corner is in the window; nil when it is all of the window
--   Gfx.factor() -> f, known  how large the display is against the one the sizes in px are given for (1920 x 1080), by
--                   its width or its height, whichever leaves less room, so that the sizes follow a changed display at
--                   the next frame. While Gfx.display() is nil (known: false) f is the last one known, before that 1
--   Gfx.scale(values) -> number   what every size in px is drawn times: the setting `scale` × that factor; the setting
--                   alone while it is still one in pixels (Settings.follow_display). Whatever is placed or sized by the
--                   display's height already (what goes with the game's own bars) does not take it
--   Gfx.fade(k)               everything drawn on the lists from now on, until the next Gfx.fade or the end of the
--                   frame, is `k` (0..1) of itself: a window that comes or goes
--   Gfx.empty()               what this frame has drawn on the lists so far is dropped
--   Gfx.page(spec), Gfx.page_ready() -> boolean, Gfx.cover(a)   the page of the mod's full screen, whether its parts
--                   are there, and the black over everything: the canvas's, for this frame (native/canvas.lua)
--   Gfx.page_soon()           the page may be wanted later: its files are asked for (Host:page_soon). Each frame
--   Gfx.page_refused() -> why | nil   the page is not to be had until Gfx.loaded: the game's screen failed as often as
--                   #RETRY while it, or its cover, was up (Gfx.tick). Its readiness is false then
--
-- For the entry file:
--   Gfx.begin_frame()           before the frame's drawing. The first one starts the opening of the game's screen
--   Gfx.end_frame()             after it, also after an error: hands the frame recorded over (an empty one too).
--                   What is drawn outside of the two is not shown
--   Gfx.tick()                  right before LateUpdateBehavior, the only place the game's GUI is written but for
--                   Gfx.follow: goes on opening the screen, shows the last frame handed over; hides everything when
--                   none came for IDLE_TICKS ticks. A screen that failed (it was not ready in time, or a write to it
--                   raised) is destroyed and opened anew, RETRY s after its first, second, ... failure running; after
--                   those one that was not ready in time every LATER s, any other not until Gfx.loaded: each opening
--                   leaves elements in the game's memory. One that failed with the page or its cover up is opened anew
--                   at once and does not count among those: such a failure is most likely one of the page's own writes,
--                   and the meter is not to pay for it. It has as many tries of its own (Gfx.page_refused). Never
--                   raises
--   Gfx.follow(place) -> err    right after LateUpdateBehavior, in which the game moves what is on its screen by the
--                   world: the numbers that tick showed with a `tie` (list:number) go to where place(tie) -> x, y says,
--                   the others and the ones it gives nothing for stay. Without such a number on the screen it does
--                   nothing. Never raises: err is the message of an error caught, after which it does nothing until
--                   the next scene change (the numbers are then where tick puts them); the screen goes on
--   Gfx.scene_changed()         the game changed its scene type: a screen that was not ready in time is tried again at
--                               once, one that is ready looks again for what it did not find and at the widths of the
--                               font (the world has another face than the title)
--   Gfx.loaded()                a save was loaded: a screen that failed is tried again at once, and as often as one
--                               that never did; the page too
--   Gfx.on_reset()              a script reset: hides what the game shows of the mod
--   Gfx.status() -> { state = "opening" | "ready" | "waiting", error, elements, lost = { name }, reasons, limit }
--                   "waiting": the game's screen cannot be had now, error says why: it failed, and is "waiting" until
--                   one of the next tries has it ready (for good when there are none), or no tick has come for SILENT
--                   s while it opens. elements: how
--                   many the game holds for the mod, never fewer until its screen is opened anew; lost: the pictures
--                   and looks of the game that were not found or refused, reasons[name]: why; limit: nil, or the most
--                   elements there can be once a frame needed more
--   Gfx.state() -> state, error, n, limit   the same without a table, for each frame; n: how many names lost has
--   Gfx.given_up() -> boolean   whether the tries of the screen, or those of the page, are used up: nothing more comes
--                   of itself, only after Gfx.loaded
--
-- For the tests:
--   Gfx.fake(t)     until Gfx.fake(nil): native() is true, the lists are t.window and t.back, the page, its readiness,
--                   the cover and the dropping go to t.page, t.page_ready, t.cover and t.empty, a text's width is
--                   t.width(s, px, style), or half the font size a character; the host is left alone. Each call grows
--                   the epoch
local Gfx = {}

local Host = require("DD2DamageMeter/native/host")
local Canvas = require("DD2DamageMeter/native/canvas")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Picture = require("DD2DamageMeter/game/picture")
local Safe = require("DD2DamageMeter/game/safe")

local IDLE_TICKS = 30
local RETRY = { 1, 2, 5 }       -- seconds from a failure to the next try, by how many there were running
local LATER = 10                -- the same after those, for a screen that was not ready in time
local HELD = 60                 -- seconds a screen has to be ready for its next failure to be a first one again
local SILENT = 10               -- seconds without a tick of the game's after which an opening screen is not to be had
local BASE_W, BASE_H = 1920, 1080 -- the display the sizes in px are given for
local FONT_PX = 16 -- the current size when nothing is pushed and imgui does not tell its own

Gfx.clock = os.clock -- tests replace it

local host = Host.new({ clock = function() return Gfx.clock() end })
local fake = nil
local begun = false             -- a frame has begun since this file was loaded
local native_on, in_frame = false, false
local own_epoch = 0
local win_w, win_h              -- the window's size; nil while it is not known
local picture = nil             -- where in it the picture is (Picture.look), nil: all of it
local factor = nil              -- the last one known
local idle, unticked = 0, 0
local fonts, n_fonts = {}, 0
local follows = true            -- false: Gfx.follow raised since the last scene change
local trouble = nil             -- why the last opening failed, until the screen is ready
local failures, try_at = 0, nil -- how many running, and when the screen is opened anew
-- The same of the page's: how many since the last Gfx.loaded, the last one's error, whether this one was one.
local page_failures, page_error, page_failed = 0, nil, false
local ready_at = nil            -- since when it is ready
local ticked_at = nil           -- when the last tick came, at first when the first frame began

function Gfx.native()
    return fake ~= nil or native_on
end

function Gfx.epoch()
    return own_epoch + host.epoch
end

function Gfx.px()
    if n_fonts > 0 then return fonts[n_fonts] end
    local real = rawget(_G, "imgui")
    local fn = real and real.get_default_font_size
    if type(fn) == "function" then
        local ok, px = pcall(fn)
        if ok and type(px) == "number" and px > 0 then return px end
    end
    return FONT_PX
end

local canvas = Canvas.new({ px = Gfx.px, width = function(s) return host:em(s) end,
    stretch = function(raster) return host:stretch(raster) end, epoch = function() return host.epoch end,
    button = KeySigns.message })

local function fake_width(s, px, style)
    if fake.width then return fake.width(s, px, style or "menu") end
    return (utf8.len(s) or #s) * px * 0.5
end

function Gfx.text_width(s, px, style, rest, narrow)
    if fake == nil then return canvas:text_width(s, px, style, rest, narrow) end
    return fake_width(s, px, style) * (narrow or 1)
end

function Gfx.number_width(s, px, style, rest)
    if fake == nil then return canvas:number_width(s, px, style, rest) end
    local cell = 0
    for digit = 0, 9 do cell = math.max(cell, fake_width(tostring(digit), px, style)) end
    local signs, digits = s:gsub("%d", "")
    return fake_width(signs, px, style) + digits * cell
end

-- imgui ---------------------------------------------------------------------------------------------

local function real_call(name, ...)
    local real = rawget(_G, "imgui")
    local fn = real and real[name]
    if fn ~= nil then fn(...) end
end

local OURS = {
    push_font_size = function(px)
        real_call("push_font_size", px)
        n_fonts = n_fonts + 1
        fonts[n_fonts] = px
    end,
    pop_font_size = function()
        if n_fonts > 0 then n_fonts = n_fonts - 1 end
        real_call("pop_font_size")
    end,
    calc_text_size = function(s)
        local px = Gfx.px()
        return { x = Gfx.text_width(s, px), y = px }
    end,
    get_window_draw_list = function()
        if fake then return fake.window end
        return canvas.window
    end,
    get_background_draw_list = function()
        if fake then return fake.back end
        return canvas.back
    end,
}

-- A place { x, y } of the picture in the window, in the `i`th of these tables: filled anew for each call (the binding
-- copies them).
local PLACES = { { 0, 0 }, { 0, 0 } }

local function in_window(place, i)
    local p = PLACES[i]
    p[1], p[2] = place[1] + picture.x, place[2] + picture.y
    return p
end

local function in_picture(place)
    return { x = place.x - picture.x, y = place.y - picture.y }
end

-- What imgui's calls that take or give a place on the screen or its size are with black beside the picture; `fn` is the
-- real one.
local IN_PICTURE = {
    get_display_size = function()
        local w, h = Gfx.display()
        return { x = w or 0, y = h or 0 }
    end,
    get_window_pos = function(fn) return in_picture(fn()) end,
    get_cursor_screen_pos = function(fn) return in_picture(fn()) end,
    set_cursor_screen_pos = function(fn, place) return fn(in_window(place, 1)) end,
    set_next_window_pos = function(fn, place, ...) return fn(in_window(place, 1), ...) end,
    item_size = function(fn, from, to, ...) return fn(in_window(from, 1), in_window(to, 2), ...) end,
}

local turned = {}
for name, turn in pairs(IN_PICTURE) do
    turned[name] = function(...) return turn(imgui[name], ...) end
end

Gfx.imgui = setmetatable({}, {
    __index = function(_, name)
        local ours = OURS[name]
        if ours ~= nil then return ours end
        local real = rawget(_G, "imgui")
        local fn = real and real[name]
        if fn == nil or picture == nil then return fn end
        return turned[name] or fn
    end,
    __newindex = function() error("Gfx.imgui is read-only", 2) end,
})

-- The point's share of the picture comes times the window's size.
local function world_to_screen(point)
    local place = draw.world_to_screen(point)
    if place == nil then return nil end
    return { x = place.x * picture.across, y = place.y * picture.down }
end

Gfx.draw = setmetatable({}, {
    __index = function(_, name)
        local real = rawget(_G, "draw")
        local fn = real and real[name]
        if fn ~= nil and picture ~= nil and name == "world_to_screen" then return world_to_screen end
        return fn
    end,
    __newindex = function() error("Gfx.draw is read-only", 2) end,
})

function Gfx.fade(k)
    k = math.max(0, math.min(1, k))
    if fake == nil then return canvas:fade(k) end
    if fake.fade then fake.fade(k) end
end

function Gfx.empty()
    if fake == nil then return canvas:begin(host.h) end
    if fake.empty then fake.empty() end
end

function Gfx.page(spec)
    if fake == nil then return canvas:page(spec) end
    if fake.page then fake.page(spec) end
end

function Gfx.page_refused()
    if fake ~= nil or page_failures < #RETRY then return nil end
    return page_error
end

function Gfx.page_ready()
    if fake == nil then return Gfx.page_refused() == nil and canvas:page_ready() end
    return fake.page_ready == nil or fake.page_ready()
end

function Gfx.page_soon()
    if fake == nil then host:page_soon() end
end

function Gfx.cover(a)
    if fake == nil then return canvas:cover(a) end
    if fake.cover then fake.cover(a) end
end

-- The display ---------------------------------------------------------------------------------------

local function window_size()
    local size = imgui.get_display_size()
    return size.x, size.y
end

local function is_size(v)
    return type(v) == "number" and v > 0 and v < math.huge
end

-- Asks for the window and the picture in it: once a frame, at its beginning, so that all of a frame goes by the same.
local function look()
    local ok, w, h = pcall(window_size)
    if not (ok and is_size(w) and is_size(h)) then
        win_w, win_h = nil, nil           -- a minimized game: the picture is where it was when it comes back
        return
    end
    win_w, win_h = w, h
    local now = Picture.look(w, h, Gfx.clock())
    if now ~= picture then picture, own_epoch = now, own_epoch + 1 end
end

function Gfx.display()
    if not in_frame then look() end
    if win_w == nil then return nil end
    if picture ~= nil then return picture.w, picture.h end
    return win_w, win_h
end

function Gfx.corner()
    if picture == nil then return nil end
    return picture.x, picture.y
end

function Gfx.factor()
    local w, h = Gfx.display()
    if w ~= nil then factor = math.min(w / BASE_W, h / BASE_H) end
    return factor or 1, w ~= nil
end

function Gfx.scale(values)
    if values.scale_by_display == false then return values.scale end
    return values.scale * (Gfx.factor())
end

-- A frame -------------------------------------------------------------------------------------------

local function begin()
    if not begun then
        begun, ticked_at = true, Gfx.clock()
        host:start()
    end
    local w, h = Gfx.display()
    if w ~= nil then host:display(w, h) end
    canvas:begin(host.h)
end

function Gfx.begin_frame()
    n_fonts, in_frame = 0, true
    look()
    if fake ~= nil then return end
    unticked = unticked + 1
    local ok, err = pcall(begin)
    if not ok then host:fail(err) end
    native_on = host.state == "ready"
end

function Gfx.end_frame()
    if not in_frame then return end
    in_frame, n_fonts = false, 0
    if fake ~= nil then return end
    canvas:publish()
    idle = 0
end

function Gfx.seen()
    if fake ~= nil then return true end
    return native_on and host.state == "ready" and unticked <= IDLE_TICKS
end

-- The game's side -----------------------------------------------------------------------------------

-- What became of the screen in this tick: one that failed is opened anew, later each time it does so again.
local function look_after(now)
    if host.state == "ready" then
        trouble, ready_at = nil, ready_at or now
        if now - ready_at >= HELD then failures = 0 end
        return
    end
    ready_at = nil
    if host.state ~= "failed" then
        try_at = nil                      -- opening: it was tried again, here or by the host at a scene change
    elseif try_at == nil and page_failed then
        try_at, trouble, page_failed = now, host.error, false
    elseif try_at == nil then
        failures, trouble = failures + 1, host.error
        try_at = now + (RETRY[failures] or host.timed_out and LATER or math.huge)
    elseif now >= try_at then
        try_at = nil
        host:start()
    end
end

local function tick()
    if not begun then return end
    host:step()
    look_after(Gfx.clock())
    if host.state ~= "ready" then return end
    idle = idle + 1
    if idle > IDLE_TICKS then
        host:show(false)
    elseif canvas:has_frame() then
        -- a screen not seen yet waits for its first whole frame
        if canvas:apply(host) or host.shown then host:show(true) end
    else
        host:show(false)
    end
end

function Gfx.tick()
    unticked, ticked_at = 0, Gfx.clock()
    if fake ~= nil then return end
    local of_page = canvas:has_page()
    local ok, err = pcall(tick)
    if ok then return end
    host:fail(err)
    if of_page then page_failures, page_error, page_failed = page_failures + 1, host.error, true end
    pcall(host.step, host)                -- what was made is destroyed at once
end

function Gfx.follow(place)
    if not follows or fake ~= nil or not native_on then return nil end
    if host.state ~= "ready" or not host.shown or not canvas:tied() then return nil end
    -- the game has run since tick asked it: the screen may be gone
    if not Safe.valid(host.go.it) then return nil end
    local ok, err = pcall(canvas.follow, canvas, host, place)
    if ok then return nil end
    follows = false
    return tostring(err)
end

function Gfx.scene_changed()
    follows = true
    host:scene_changed()
end

function Gfx.given_up()
    return fake == nil and (try_at == math.huge or Gfx.page_refused() ~= nil)
end

function Gfx.loaded()
    failures, page_failures, page_error = 0, 0, nil
    if try_at ~= nil then try_at = 0 end
end

function Gfx.on_reset()
    host:hide()
end

function Gfx.state()
    local state, err = "opening", nil
    if host.state == "ready" then
        state = "ready"
    elseif host.state == "failed" or trouble ~= nil then
        state, err = "waiting", host.error or trouble
    elseif begun and Gfx.clock() - ticked_at > SILENT then
        state, err = "waiting", "no update of the game's comes"
    end
    return state, err, #host.lost, host.limit
end

function Gfx.status()
    local state, err = Gfx.state()
    return { state = state, error = err, elements = host.elements, limit = host.limit,
        lost = table.move(host.lost, 1, #host.lost, 1, {}), reasons = host.reasons }
end

function Gfx.fake(t)
    fake = t
    n_fonts = 0
    own_epoch = own_epoch + 1
end

return Gfx
