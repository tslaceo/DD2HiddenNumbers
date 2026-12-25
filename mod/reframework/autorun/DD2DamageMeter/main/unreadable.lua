-- A file of the mod's own that is there but gives nothing (cut off by a game that stopped in the middle of a write,
-- with a comma too few after a hand has been in it, of another format), kept aside before the mod writes it anew: the
-- next write would lose for good what is in it.
--
--   Unreadable.keep(path, copy_path) -> bytes | nil, lost
--       the bytes of `path` copied as they are to `copy_path`, in place of an older copy. bytes: how many. nil: there is
--       nothing to keep, no such file or an empty one, the usual case. nil, true: it is there but cannot be read, or
--       the copy cannot be made: the file must not be written over. Never raises
--   Unreadable.tell(text)       a line in REFramework's log, which a player can read
--
-- Binary modes, so that no line end is changed; when one is refused, the text mode ("r", "w"), and then the copy is not
-- sure to be byte for byte: on Windows a text read turns "\r\n" into "\n" and may stop at a 0x1A byte, a text write
-- turns "\n" into "\r\n". Only io.open: os.rename and os.remove are not counted on in REFramework's sandbox. A file that
-- does not open for reading counts as none.
local Unreadable = {}

-- `path` opened in the binary mode, else in the text mode; nil when neither opens. The mod's other files are opened
-- only in "w" and "a", so a sandbox that raised on or refused a binary mode must not keep the copy from being made.
local function open_binary_or_text(path, binary, text)
    for _, mode in ipairs({ binary, text }) do
        local ok, f = pcall(io.open, path, mode)
        if ok and f ~= nil then return f end
    end
    return nil
end

local function write_copy(path, bytes)
    local out = open_binary_or_text(path, "wb", "w")
    if out == nil then error("cannot open " .. path) end
    local written = out:write(bytes)
    -- a full disk may show only when the last bytes go out, at the close
    local closed = out:close()
    if written == nil or not closed then error("cannot write " .. path) end
end

function Unreadable.keep(path, copy_path)
    local f = open_binary_or_text(path, "rb", "r")
    if f == nil then return nil end
    local read, bytes = pcall(f.read, f, "a")
    pcall(f.close, f)
    if read and bytes == "" then return nil end
    if read and type(bytes) == "string" and pcall(write_copy, copy_path, bytes) then return #bytes end
    return nil, true
end

function Unreadable.tell(text)
    if log then pcall(log.warn, "[DD2DamageMeter] " .. text) end
end

return Unreadable
