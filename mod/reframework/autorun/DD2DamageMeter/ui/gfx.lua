-- The facade the ui files draw through: it gives them either REFramework's imgui or the game's own GUI (via.gui),
-- by the setting `renderer` ("native" | "imgui"). The ui files keep calling what they called: at their top they take
--
--   local Gfx = require("DD2DamageMeter/ui/gfx")
--   local imgui = Gfx.imgui
--
-- Every place and size above this file is in the pixels of the game's picture, (0, 0) its upper left corner: that is
-- the "display" and the "screen" of the ui files. For nearly everybody it is all of the game's window; with black at
-- its sides or above and below (game/picture.lua) it is a part of it, and this file alone turns the places between the
-- two. The game's GUI is stretched over the picture, so that the native lists need nothing; imgui's calls and lists
-- and the projection of a point of the world work in the window. A call that takes or gives a place and is not in
-- IN_PICTURE or TAKES below would be wrong there: what the ui files begin to use has to be added.
--
--   Gfx.imgui       a stand-in for the global `imgui`: a field read gives the global's field of that moment (one it
--                   lacks is nil, as before). While Gfx.native() five calls are the game's look instead:
--                     push_font_size(px), pop_font_size()   the real ones are still called; the size is kept for the
--                                                           native lists too
--                     calc_text_size(s) -> { x, y }         x: the width in the game's font, y: the font size
--                     get_window_draw_list(), get_background_draw_list()   the native lists (native/canvas.lua)
--                   Windows, buttons, hover and the cursor stay imgui's: the windows go on existing, unseen, for the
--                   mouse. With black beside the picture the calls and lists that take or give a place are turned.
--   Gfx.draw        the same for the global `draw`: its world_to_screen gives a place in the picture
--   Gfx.native() -> boolean   whether this frame is drawn by the game; the same all through a frame
--   Gfx.epoch() -> integer    grows when a text width measured before may be wrong or a call found missing may be
--                   there now (native switched on or off, a glyph's or a face's widths learned, another display
--                   size, black beside the picture or no more): a file that keeps either drops it when this differs
--                   from the epoch it kept it with
--   Gfx.text_width(s, px, style, rest), Gfx.number_width(s, px, style, rest) -> number   while Gfx.native(): the width
--                   of what the native lists' `text` and `number` draw when asked so (a number has its digits in cells
--                   of one width); imgui.calc_text_size is for the default style
--   Gfx.px() -> number        the font size pushed last (native lists draw with it when none is given)
--   Gfx.display() -> w, h | nil   the size of the picture in px; nil while it cannot be asked or is none (a minimized
--                   game). Asked anew for each frame, and each time outside of one
--   Gfx.corner() -> x, y | nil    where its upper left corner is in the window; nil when it is all of the window
--   Gfx.room() -> x0, y0, x1, y1 | nil   what can be drawn on, in the picture's pixels: imgui has all of the window,
--                   the black beside the picture too, the game its picture alone. nil as for Gfx.display()
--   Gfx.factor() -> f, known  how large the display is against the one the sizes in px are given for (1920 x 1080), by
--                   its width or its height, whichever leaves less room, so that the sizes follow a changed display at
--                   the next frame. While Gfx.display() is nil (known: false) f is the last one known, before that 1
--   Gfx.fade(k)               everything drawn on the lists from now on, until the next Gfx.fade or the end of the
--                   frame, is `k` (0..1) of itself, in both looks: a window that comes or goes. A list is asked for
--                   after it
--   Gfx.scale(values) -> number   what every size in px is drawn times, in both looks (the "scale" and "the meter's
--                   scale" of the ui files' comments): the setting `scale` × that factor; the setting alone while it is
--                   still one in pixels (Settings.follow_display). Whatever is placed or sized by the display's height
--                   already (what goes with the game's own bars) does not take it
--
-- For the entry file:
--   Gfx.begin_frame(settings)   before the frame's drawing: decides what this frame is drawn by. The first time it is
--                   to be the game, what that stands on is looked for at once: without it the state is "failed" and
--                   imgui draws from this very frame on
--   Gfx.end_frame()             after it, also after an error: hands the frame recorded over (an empty one too).
--                   What is drawn outside of the two is not shown
--   Gfx.tick()                  right before LateUpdateBehavior, the only place the game's GUI is written but for
--                   Gfx.follow: opens the host or goes on opening it, shows the last frame handed over; hides
--                   everything when none came for IDLE_TICKS ticks; destroys the host when the setting is "imgui".
--                   Never raises
--   Gfx.follow(place) -> err    right after LateUpdateBehavior, in which the game moves what is on its screen by the
--                   world: the numbers that tick showed with a `tie` (list:number) go to where place(tie) -> x, y says,
--                   the others and the ones it gives nothing for stay. Without such a number on the screen it does
--                   nothing. Never raises: err is the message of an error caught, after which it does nothing until
--                   the next scene change (the numbers are then where tick puts them); the host goes on
--   Gfx.fail(err)               a drawing part raised in this frame: when the game draws it, the host fails, and the
--                   next frame is imgui's
--   Gfx.seen() -> boolean       whether what this frame draws can be on the screen: not while the game's look is on and
--                   its screen is not ready, or no tick has come for IDLE_TICKS frames
--   Gfx.scene_changed()         the game changed its scene type: a host that did not get ready in time is tried again,
--                               one that is ready looks again for what it did not find and at the widths of the
--                               font (the world has another face than the title)
--   Gfx.on_reset()              a script reset: hides what the game shows of the mod
--   Gfx.status() -> { state = "off" | "opening" | "ready" | "failed", error, elements, lost = { name }, reasons,
--                   limit }      elements: how many the game holds for the mod, never fewer until its screen is opened
--                   anew; lost: the pictures and looks of the game that were not found or refused, reasons[name]: why;
--                   limit: nil, or the most elements there can be once a frame needed more
--   Gfx.state() -> state, error, n, limit   the same without a table, for each frame; n: how many names lost has
--   Gfx.available() -> boolean    whether the game and REFramework have what the native look stands on (asked once);
--                   without it Gfx.tick has nothing to do
--
-- For the tests:
--   Gfx.fake(t)     until Gfx.fake(nil): native() is true, the lists are t.window and t.back, a text's width is
--                   t.width(s, px, style), or half the font size a character; the host is left alone. Each call grows
--                   the epoch
local Gfx = {}

local Host = require("DD2DamageMeter/native/host")
local Canvas = require("DD2DamageMeter/native/canvas")
local KeySigns = require("DD2DamageMeter/game/key_signs")
local Picture = require("DD2DamageMeter/game/picture")
local Safe = require("DD2DamageMeter/game/safe")

local IDLE_TICKS = 30
local UNTICKED_FRAMES = 120 -- frames without a tick after which an opening host is not waited for
local BASE_W, BASE_H = 1920, 1080 -- the display the sizes in px are given for
local FONT_PX = 16 -- the current size when nothing is pushed and imgui does not tell its own

Gfx.clock = os.clock -- tests replace it

local host = Host.new({ clock = function() return Gfx.clock() end })
local fake = nil
local native_on, in_frame = false, false
local wanted = nil              -- the setting as of the last frame: true: the game draws
local own_epoch = 0
local win_w, win_h              -- the window's size; nil while it is not known
local picture = nil             -- where in it the picture is (Picture.look), nil: all of it
local factor = nil              -- the last one known
local idle, unticked = 0, 0
local fonts, n_fonts = {}, 0
local strength = 1              -- what Gfx.fade set, for imgui's lists
local follows = true            -- false: Gfx.follow raised since the last scene change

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

function Gfx.text_width(s, px, style, rest)
    if fake == nil then return canvas:text_width(s, px, style, rest) end
    return fake_width(s, px, style)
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

local NATIVE = {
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
local PLACES = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }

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

-- The arguments of a draw list's calls: how many places they begin with, and the first and the last colour.
local TAKES = {
    add_text = { 1, 2, 2 }, add_rect_filled = { 2, 3, 3 }, add_rect = { 2, 3, 3 }, add_line = { 2, 3, 3 },
    add_rect_filled_multi_color = { 2, 3, 6 }, add_quad = { 4, 5, 5 }, add_quad_filled = { 4, 5, 5 },
}

local function weaker(color)
    if math.type(color) ~= "integer" then return color end
    return (color & 0xFFFFFF) | (math.floor(((color >> 24) & 0xFF) * strength + 0.5) << 24)
end

-- One of imgui's lists whose places are the picture's and whose colours are `strength` of what is asked. A call the
-- list lacks is missing here too.
local function turned_list(real)
    return setmetatable({}, { __index = function(list, name)
        local fn, takes = real[name], TAKES[name]
        if fn == nil then return nil end
        local function call(_, ...)
            if takes == nil then return fn(real, ...) end
            local args = table.pack(...)
            if picture ~= nil then
                for i = 1, takes[1] do args[i] = in_window(args[i], i) end
            end
            if strength < 1 then
                for i = takes[2], takes[3] do args[i] = weaker(args[i]) end
            end
            return fn(real, table.unpack(args, 1, args.n))
        end
        rawset(list, name, call)
        return call
    end })
end

local LISTS = { get_window_draw_list = true, get_background_draw_list = true }

Gfx.imgui = setmetatable({}, {
    __index = function(_, name)
        if fake ~= nil or native_on then
            local fn = NATIVE[name]
            if fn ~= nil then return fn end
        end
        local real = rawget(_G, "imgui")
        local fn = real and real[name]
        if fn == nil or picture == nil and strength >= 1 then return fn end
        if LISTS[name] then
            return function()
                local list = fn()
                return list ~= nil and turned_list(list) or nil
            end
        end
        return picture ~= nil and turned[name] or fn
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
    strength = math.max(0, math.min(1, k))
    if fake ~= nil then
        if fake.fade then fake.fade(strength) end
    elseif native_on then
        canvas:fade(strength)
    end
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

function Gfx.room()
    local w, h = Gfx.display()
    if w == nil then return nil end
    if picture == nil or Gfx.native() then return 0, 0, w, h end
    return -picture.x, -picture.y, win_w - picture.x, win_h - picture.y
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

-- Whether this frame is the game's to draw.
local function decide(want)
    if want ~= wanted then
        wanted = want
        if want then host:start() end    -- also one that failed: the setting was switched
    end
    if not want or not host:usable() then return false end
    if host.state == "opening" and unticked > UNTICKED_FRAMES then return false end
    local w, h = Gfx.display()
    if w ~= nil then host:display(w, h) end
    canvas:begin(host.h)
    return true
end

function Gfx.begin_frame(settings)
    n_fonts, in_frame, strength = 0, true, 1
    look()
    if fake ~= nil then return end
    local values = type(settings) == "table" and settings.values or nil
    unticked = unticked + 1
    -- only "imgui" is the old look: the settings an older load kept in this Lua state have no such key
    local ok, on = pcall(decide, not (values and values.renderer == "imgui"))
    if not ok then
        host:fail(on)
        on = false
    end
    if on == native_on then return end
    native_on = on
    own_epoch = own_epoch + 1
    if not on then canvas:clear() end     -- imgui draws now: no earlier frame may come up beside it
end

function Gfx.end_frame()
    if not in_frame then return end
    in_frame, n_fonts = false, 0
    if fake ~= nil or not native_on then return end
    canvas:publish()
    idle = 0
end

function Gfx.fail(err)
    if fake ~= nil or not (in_frame and native_on) then return end
    host:fail(err)
end

function Gfx.seen()
    if fake ~= nil or not native_on then return true end
    return host.state == "ready" and unticked <= IDLE_TICKS
end

-- The game's side -----------------------------------------------------------------------------------

local function tick()
    if wanted == nil then return end      -- no frame yet: the setting is not known
    if not wanted then
        if host.state ~= "off" then
            host:close()
            canvas:forget()
            return                        -- what was destroyed may still be listed in this tick
        end
        host:sweep()
        return
    end
    host:step()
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
    unticked = 0
    if fake ~= nil then return end
    local ok, err = pcall(tick)
    if ok then return end
    host:fail(err)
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

function Gfx.available()
    return host:check() == nil
end

function Gfx.scene_changed()
    follows = true
    host:scene_changed()
end

function Gfx.on_reset()
    host:hide()
end

function Gfx.state()
    return host.state, host.error, #host.lost, host.limit
end

function Gfx.status()
    return { state = host.state, error = host.error, elements = host.elements, limit = host.limit,
        lost = table.move(host.lost, 1, #host.lost, 1, {}), reasons = host.reasons }
end

function Gfx.fake(t)
    fake = t
    n_fonts = 0
    own_epoch = own_epoch + 1
end

return Gfx
