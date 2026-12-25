package.path = "mod/reframework/autorun/?.lua;tests/?.lua;" .. package.path

local T = require("testlib")
local test, eq, near = T.test, T.eq, T.near
local R = require("stubs/reframework")
local GuildSkills = require("DD2DamageMeter/game/guild_skills")

local PLAYER_ID = 2891076981
local PICKPOCKET, THUNDERMINE = 20, 64
-- app.ui040101_00.FlowId: the steps with a weapon skill's card, those with a core skill's, and all the others
local WEAPON, CORE = { 10, 11, 12, 20, 22 }, { 8, 9, 19 }
local OTHERS = { 0, 1, 2, 3, 4, 5, 6, 7, 13, 14, 15, 16, 17, 18, 21, 23, 24 }

local w -- the current fake world, read live: flow, form (DispLvIndex), movie (MovieSkillId), level (MovieSkillLv), list
        -- (the list's chosen one: { type, id, core }), hint, name and the panels' places, lines, box (get_DisplaySize),
        -- visible
local s -- the screen as game/hidden_screens.lua keeps it

local function live(obj, fields)
    setmetatable(obj.fields, { __index = function(_, k)
        local f = fields[k]
        return f and f()
    end })
    return obj
end

local function element(name, o, children)
    local first, prev
    for _, c in ipairs(children or {}) do
        if prev then prev.next = c else first = c end
        prev = c
    end
    local el
    el = R.object("via.gui.Control", {}, {
        get_Name = function() return name end,
        get_Child = function() return first end,
        get_Next = function() return el.next end,
        get_GlobalPosition = function()
            w.placed = w.placed + 1
            return o.x and { x = o.x + w.slid, y = o.y, z = 0 }
        end,
        get_Size = function() return o.w and { w = o.w, h = o.h or 3 } end,
        get_ActualVisible = function() return o.visible end,
        get_LineCount = function() return o.lines end,
        get_DisplaySize = function() return o.box and { w = o.box[1], h = o.box[2] } end,
    })
    return el
end

-- The guild's screen as it stands on 3440 x 1440: the canvas's x 1234 is 1164 there.
local function world(o)
    R.new({ containers = true })
    w = { flow = 10, form = 0, movie = THUNDERMINE, level = 1, chara = PLAYER_ID, slid = 0, placed = 0,
        list = { type = 3, id = THUNDERMINE },
        hint = { x = 1164, y = 495, lines = 2, box = { 480, 58 } }, name = { x = 1164, y = 319, box = { 150, 29 } },
        core_hint = { x = 1164, y = 495, lines = 1, box = { 300, 28 } },
        core_name = { x = 1164, y = 319, box = { 180, 29 } },
        line = { x = 1164, y = 485, w = 520 }, header = { x = 1164, y = 631 },
        core_line = { x = 1164, y = 485, w = 520 }, foot = { x = 825.2, y = 631, w = 900 } }
    for k, v in pairs(o or {}) do w[k] = v end
    local core = R.object("app.ui040101_00.NormalSkillInfo", {})
    live(core, { SkillID = function() return w.list.core end })
    local info = R.object("app.ui040101_00.MainContentsInfo", {})
    live(info, { ContenstsType = function() return w.list.type end, Id = function() return w.list.id end,
        NormalSkill = function() return w.list.core and core end })
    local ctrl = R.object("app.ui040101_00.ListCtrl", {}, { get_SelectedInfo = function()
        w.asked = (w.asked or 0) + 1
        return w.list and info
    end })
    local els = { _TxtCustomKeyInfo = element("txt_Info2", w.hint),
        _TxtCustomInfoName = element("txt_SkillName", w.name),
        _TxtNormalKeyInfo = element("txt_Info2", w.core_hint),
        _TxtNormalInfoName = element("txt_SkillName", w.core_name) }
    local fields = { _FlowNow = function() return w.flow end, DispLvIndex = function() return w.form end,
        MovieSkillId = function() return w.movie end, MovieSkillLv = function() return w.level end,
        _Main_ContentsListCtrl = function() return ctrl end }
    for name, el in pairs(els) do fields[name] = function() return not w.no_texts and el or nil end end
    local comp = live(R.object("app.ui040101_00", {}), fields)
    local control = element("PNL_Control", {}, {
        element("PNL_CustomSet", {}, { element("mat_Line01", w.line), element("PNL_TitleBG", w.header) }),
        element("PNL_NormalSet", {}, { element("mat_Line01", w.core_line), element("mat_Line02", w.foot) }),
    })
    local view = R.object("via.gui.View", {}, { get_Child = function()
        w.searched = (w.searched or 0) + 1
        return not w.no_view and element("PNL_Main", {}, { control }) or nil
    end })
    s = { screen = "augments", comp = comp, els = {}, gui = R.object("via.gui.GUI", {}, {
        get_View = function() return view end }) }
end

local function chara(screen)
    assert(screen == s, "asked of the screen")
    return w.chara
end
local function hover(t) return GuildSkills.current(s, t or 0, chara) end

test("a weapon skill: the one its card shows, the form shown and whose", function()
    world()
    local h = hover()
    eq(h.kind, "skill", "kind"); eq(h.id, THUNDERMINE, "id"); eq(h.form, 1, "form"); eq(h.chara_id, PLAYER_ID, "whose")
    eq(h.screen, "augments", "the guild's screen")
    -- a third form's card has the level of a form before it: 1 or 2, by the skill
    for _, c in ipairs({ { 0, 1, 1 }, { 1, 2, 2 }, { 2, 1, 3 }, { 2, 2, 3 } }) do
        w.form, w.level = c[1], c[2]
        eq(hover().form, c[3], "index " .. c[1] .. ", level " .. c[2])
    end
    w.chara = nil
    eq(hover().chara_id, nil, "nobody known"); eq(hover().id, THUNDERMINE, "the skill all the same")
    -- in a slot of the equipped ones the card shows that slot's skill, and the list its own
    w.flow, w.list = 22, { type = 3, id = 5 }
    eq(hover().id, THUNDERMINE, "the equipped one under the cursor")
    w.movie = 0
    eq(hover(), nil, "an empty slot")
end)

test("the form is the one the card's text is of, also after the index went back to the row's own", function()
    -- leafed to the first form of a skill whose second one is to be bought
    world({ form = 0, level = 1 })
    eq(hover().form, 1, "leafed to")
    w.flow, w.form = 11, 1
    eq(hover().form, 1, "the question whether to buy: the card is not filled anew")
    w.flow = 10
    eq(hover().form, 1, "back in the list without having bought it")
    w.level = 2
    eq(hover().form, 2, "filled anew")
end)

test("a core skill: the id of the skill in the list's chosen row, not the row's own", function()
    world({ flow = 8, movie = THUNDERMINE, form = 1, list = { type = 2, id = -1, core = PICKPOCKET } })
    local h = hover()
    eq(h.kind, "core", "kind"); eq(h.id, PICKPOCKET, "id"); eq(h.form, 1, "a core skill has one form")
    w.list = { type = 3, id = 5, core = PICKPOCKET }
    eq(hover(), nil, "a row of another tab")
    w.list = { type = 2, id = -1 }
    eq(hover(), nil, "no skill in it")
    w.list = { type = 2, id = -1, core = 0 }
    eq(hover(), nil, "an id of none")
    w.list = nil
    eq(hover(), nil, "no row chosen")
end)

test("only in the steps with a skill's card: none in the tabs, the other menus and on the way out", function()
    world({ list = { type = 2, id = -1, core = PICKPOCKET } })
    for _, flow in ipairs(WEAPON) do
        w.flow = flow
        eq(hover().kind, "skill", "step " .. flow)
    end
    for _, flow in ipairs(CORE) do
        w.flow = flow
        eq(hover().kind, "core", "step " .. flow)
    end
    for _, flow in ipairs(OTHERS) do
        w.flow, w.asked, w.placed = flow, nil, 0
        eq(hover(), nil, "step " .. flow); eq(w.asked, nil, "the list is not asked"); eq(w.placed, 0, "nor a place")
    end
    w.flow = nil
    eq(hover(), nil, "a step that cannot be read")
end)

test("what cannot be told is nothing: a hidden card, a form or an id unread", function()
    world()
    w.hint.visible = false
    eq(hover(), nil, "the card is hidden")
    w.hint.visible = true
    eq(hover().id, THUNDERMINE, "shown")
    for _, form in ipairs({ -1, 3, 0.5, "1" }) do
        w.form = form
        eq(hover(), nil, "form index " .. form)
    end
    w.form = nil
    eq(hover(), nil, "no form")
    w.form = 0
    for _, level in ipairs({ -1, 0, 3, 1.5, "1" }) do
        w.level = level
        eq(hover(), nil, "level " .. level)
    end
    w.level = nil
    eq(hover(), nil, "no level")
    w.level = 1
    for _, id in ipairs({ -1, "x" }) do
        w.movie = id
        eq(hover(), nil, "id " .. id)
    end
end)

local function place(p)
    local function n(v) return v and string.format("%g", v) or "-" end
    return table.concat({ n(p.x), n(p.y), n(p.lines), n(p.line and p.line.x), n(p.line and p.line.w), n(p.bottom),
        n(p.name.x), n(p.name.y), n(p.name.w) }, " ")
end

test("the place: the hint and its lines, the line over it, what is under them and the name, as the game has them",
    function()
    world()
    eq(place(hover().place), "1164 495 2 1164 520 631 1164 319 150", "a weapon skill's")
    w.hint.lines = 1
    eq(hover().place.lines, 1, "the lines are read on every call")
    w.flow, w.list = 8, { type = 2, id = -1, core = PICKPOCKET }
    eq(place(hover().place), "1164 495 1 1164 520 631 1164 319 180", "a core skill's")
end)

test("what stays apart from the hint is looked for once, and goes with it", function()
    world()
    hover(0)
    local searched = w.searched
    w.slid = -12.5
    eq(place(hover(0.01).place), "1151.5 495 2 1151.5 520 631 1151.5 319 150", "the whole card slides")
    eq(w.searched, searched, "without a search")
    -- numbers alone are kept: nothing of the game's
    local function plain(v, path)
        eq(type(v) == "userdata" or type(v) == "table" and v.type_name ~= nil, false, path .. " is the game's")
        if type(v) == "table" then for k, x in pairs(v) do plain(x, path .. "." .. tostring(k)) end end
    end
    plain(s.skills, "skills")
    -- the other tab's card has its own
    w.flow, w.list = 8, { type = 2, id = -1, core = PICKPOCKET }
    hover(0.02)
    eq(w.searched > searched, true, "looked for once more")
end)

test("a part that cannot be read is left out, and looked for again twice a second", function()
    world({ no_view = true })
    eq(place(hover(0).place), "1164 495 2 - - - 1164 319 150", "no panels")
    local searched = w.searched
    hover(0.3)
    eq(w.searched, searched, "not at once")
    w.no_view = nil
    eq(place(hover(0.6).place), "1164 495 2 1164 520 631 1164 319 150", "found")
    w.name.box, w.hint.lines = nil, nil
    eq(place(hover(0.7).place), "1164 495 2 1164 520 631 1164 319 -", "the lines by how high the text is")
    for h, lines in pairs({ [22] = 1, [30] = 1, [50] = 2, [60] = 2, [80] = 3, [90] = 3, [120] = 4 }) do
        w.hint.box = { 480, h }
        eq(hover(0.7).place.lines, lines, h .. " high")
    end
    w.hint.box = nil
    eq(hover(0.7).place.lines, nil, "neither")
    w.hint.lines = 0
    eq(hover(0.7).place.lines, nil, "a text not laid out yet")
    w.hint.x = nil
    eq(place(hover(0.8).place), "- - - - - - 1164 319 -", "nothing hangs on a hint that is nowhere")
    world({ no_texts = true })
    eq(place(hover(0).place), "- - - - - - - - -", "no texts at all")
    eq(hover(0).id, THUNDERMINE, "the skill is known")
end)

test("a screen that raises gives no skill, and nothing raises", function()
    world()
    s.comp = R.object("app.ui040101_00", {})
    setmetatable(s.comp.fields, { __index = function() error("gone") end })
    eq(hover(), nil, "every field raises")
    s.comp = nil
    eq(hover(), nil, "no component")
end)

T.finish()
