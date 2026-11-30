-- history.json, a part of the entry file (DD2DamageMeter.lua, whose header tells when it is read and written, with the
-- setting `history_file` on): the file read into the history once per Lua state, a file that gives no history kept
-- aside first (history.unreadable.json), and the whole history written. The text is history_file.lua's. The
-- functions work on the entry file's state S and settings, and what they keep is kept in S (S.history_read,
-- S.history_locked, S.history_write_due), as when they were in that file.
--
--   HistoryJson.init(env)   at each load of the entry file, before anything else here is called. env = { S,
--     settings, log_line (the entry file's debug.log line), data (its data folder, relative to reframework/data) }
--   HistoryJson.load_history(), HistoryJson.write_history()   below
local History = require("DD2DamageMeter/history")
local HistoryFile = require("DD2DamageMeter/history_file")

local HistoryJson = {}

-- The entry file's, set by HistoryJson.init: its state, its settings, its debug.log line, and the two files:
-- history.json and history.unreadable.json (the bytes of a history.json that gave no history).
local S, settings, log_line, HISTORY_FILE, UNREADABLE_FILE

-- A line about history.json in debug.log (only with `debug` on) and in REFramework's log, which a player can read.
local function tell_history(text)
    log_line(text)
    if log then pcall(log.warn, "[DD2DamageMeter] " .. text) end
end

-- `path` opened in the binary mode, else in the text mode; nil when neither opens. The mod's other files are opened
-- only in "w" and "a", so a sandbox that raised on or refused a binary mode must not keep the copy from being made.
local function open_binary_or_text(path, binary, text)
    for _, mode in ipairs({ binary, text }) do
        local ok, f = pcall(io.open, path, mode)
        if ok and f ~= nil then return f end
    end
    return nil
end

-- A history.json that is there and not empty but gives no history (cut off by a game that stopped in the middle of a
-- write, or of another format) would be written over by the next kept fight and its fights lost for good, so its
-- bytes are first copied as they are to history.unreadable.json, in place of an older copy. Binary modes, so that no
-- line end is changed; when one is refused, the text mode ("r", "w"), and then the copy is not sure to be byte for
-- byte: on Windows a text read turns "\r\n" into "\n" and may stop at a 0x1A byte, a text write turns "\n" into "\r\n".
-- The mod's own files have neither (the encoder escapes every control byte), so they come through whole. Only
-- io.open: os.rename and os.remove are not counted on in REFramework's sandbox. A file that does not open for reading
-- counts as none, the usual case (no copy, nothing said). When it opens but cannot be read, or the copy cannot be
-- made, history.json is not written again in this Lua state (S.history_locked, write_history), so it is not lost
-- either; the line says how the player gets a new one.
local function keep_unreadable()
    local f = open_binary_or_text(HISTORY_FILE, "rb", "r")
    if f == nil then return end
    local read, bytes = pcall(f.read, f, "a")
    pcall(f.close, f)
    if read and bytes == "" then return end
    local copied = read and type(bytes) == "string" and pcall(function()
        local out = open_binary_or_text(UNREADABLE_FILE, "wb", "w")
        if out == nil then error("cannot open " .. UNREADABLE_FILE) end
        local written = out:write(bytes)
        -- a full disk may show only when the last bytes go out, at the close
        local closed = out:close()
        if written == nil or not closed then error("cannot write " .. UNREADABLE_FILE) end
    end)
    if copied then
        tell_history(string.format("history.json could not be read (%d bytes): kept as history.unreadable.json, "
            .. "a new history.json is started", #bytes))
    else
        S.history_locked = true
        tell_history("history.json could not be read nor copied to history.unreadable.json: it is left as it is "
            .. "and not written in this game session (move or delete history.json to start a new one)")
    end
end

-- Read once per Lua state, before anything is written there. The file's fights are older than those kept in this Lua
-- state, so they go after them, newest first, history_size in all. Their text is made now (the first kept fight of
-- the session writes them all again, and that must not wait for a frame). A file that gives no history is kept aside
-- first (keep_unreadable).
local function load_history()
    S.history_read = true
    local ok, decoded = pcall(json.load_file, HISTORY_FILE)
    local snaps, readable = HistoryFile.unpack(ok and decoded or nil)
    if not readable then keep_unreadable() end
    local size = settings.values.history_size
    local merged = History.new(size)
    for i = math.min(#snaps, math.max(0, size - S.history:count())), 1, -1 do
        merged:push(snaps[i])
        HistoryFile.encode_fight(snaps[i])
    end
    for i = S.history:count(), 1, -1 do merged:push(S.history:get(i)) end
    S.history = merged
    S.models_dirty, S.journal.dirty = true, true
end

-- The whole history, newest first, as far as MAX_BYTES holds. Each fight was made into text once, when it was kept.
-- Nothing in a Lua state whose unreadable history.json could not be copied (keep_unreadable told it once).
local function write_history()
    S.history_write_due = nil
    if S.history_locked then return end
    local ok = pcall(function()
        local snaps = {}
        for i = 1, S.history:count() do snaps[i] = S.history:get(i) end
        local text = HistoryFile.pack(snaps, HistoryFile.MAX_BYTES)
        local f = io.open(HISTORY_FILE, "w")
        if f == nil then error("cannot open " .. HISTORY_FILE) end
        local written = f:write(text)
        f:close()
        if written == nil then error("cannot write " .. HISTORY_FILE) end
    end)
    if not ok then log_line("history: could not write " .. HISTORY_FILE) end
end

function HistoryJson.init(env)
    S, settings, log_line = env.S, env.settings, env.log_line
    HISTORY_FILE, UNREADABLE_FILE = env.data .. "history.json", env.data .. "history.unreadable.json"
end

HistoryJson.load_history, HistoryJson.write_history = load_history, write_history

return HistoryJson
