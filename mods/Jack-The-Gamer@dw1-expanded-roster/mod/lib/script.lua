-- New scripts for the game's own script interpreter (dw_decomp:
-- script_interp.c), written here in Lua and added without changing a byte of
-- the game's script files.
--
-- getScript(id) reads script `id` from DG.SCN (Europe: DG0.SCN) into the map
-- script's buffer (16 KiB): its place and size come from the offset table at
-- the file's start, 892 bytes for the game's 222 scripts. The game keeps the
-- first 8 KiB of the file in RAM for that (SCRIPT_OFFSET_TABLE; 2 KiB with
-- lib/items.lua's patch), so the rest of that buffer is free: entries FIRST.. there point at scripts appended
-- past the end of the virtual disc (the file's first sector plus the offset;
-- nothing says it must stay inside the file), and ROOM after them holds short
-- pieces of script that live in RAM.
--
-- getScriptSection(script, section) is how everything enters a script; hooked,
-- `M.on_section` can answer it: a map's own head or an entity's lines, for
-- instance a JUMP_TO_FILE into one of the new scripts.

local R = require("lib.release")
local text = require("lib.text")

local M = {}

local S = R.script
M.FIRST, M.LAST = 224, 254          -- new script ids (a script needs its entry and the next one)
M.ROOM = S.offset_table + 4 * 256   -- RAM for pieces of script, up to ROOM_END
M.ROOM_END = S.offset_table + 0x800 -- (lib/tables.lua has the rest)

-- --- text -------------------------------------------------------------------
-- The American text box draws ASCII (as its full-width letters); Europe's
-- draws full width only. The apostrophe is the game's own (81 75; Europe 81 66).
-- Codes, two bytes each: 01 n a colour, 09 p the item PStat p names, 05 the player's
-- name, 06 the partner's; here {c:6}, {item:110}, {player}, {partner}. "|"
-- starts a new line. The text box reads pairs of bytes throughout.
local APOSTROPHE = "\x81\x75"
local function letters(s)
  local out, n = {}, 0
  if R.names then
    for c in s:gmatch(".") do
      if c == "'" then out[#out + 1] = "\x81\x66"
      elseif c == "." then out[#out + 1] = "\x81\x42"
      else
        local w = text.code(c)
        if w then out[#out + 1] = string.char(w >> 8, w & 0xFF) end
      end
    end
    return table.concat(out)
  end
  for c in s:gmatch(".") do
    local b = c == "'" and APOSTROPHE or c
    out[#out + 1] = b
    n = n + #b
  end
  if n % 2 == 1 then out[#out + 1] = " " end
  return table.concat(out)
end

function M.text(s)
  local lines = {}
  for line in (s .. "|"):gmatch("(.-)|") do
    local out, at = {}, 1
    while at <= #line do
      local a, b, name, arg = line:find("{(%a+):?(%d*)}", at)
      out[#out + 1] = letters(line:sub(at, (a or #line + 1) - 1))
      if not a then break end
      local n = tonumber(arg)
      if name == "c" then out[#out + 1] = string.char(1, n)
      elseif name == "item" then out[#out + 1] = string.char(9, n)
      elseif name == "player" then out[#out + 1] = "\5\0"
      elseif name == "partner" then out[#out + 1] = "\6\0"
      else error("unknown text code " .. name) end
      at = b + 1
    end
    lines[#lines + 1] = table.concat(out)
  end
  return table.concat(lines, "\13\0") .. "\13\0\0\0"
end

-- --- an assembler -----------------------------------------------------------
-- local s = M.new(); s:section(5); s:say(5, "..."); s:done(); s:bytes()
local CMP = { ["=="] = 0, ["~="] = 1, [">="] = 2, ["<="] = 3, [">"] = 4, ["<"] = 5 }
local Script = {}
Script.__index = Script

function M.new() return setmetatable({ code = {}, size = 0, labels = {}, fixes = {}, list = {}, auto = 0 }, Script) end
function Script:raw(b) self.code[#self.code + 1] = b; self.size = self.size + #b; return self end
function Script:section(n) self.list[#self.list + 1] = { n, self.size }; return self end
function Script:label(name) self.labels[name] = self.size; return self end
function Script:fresh() self.auto = self.auto + 1; return "_" .. self.auto end
function Script:target(name) self.fixes[#self.fixes + 1] = { #self.code + 1, name }; return self:raw("\0\0") end
function Script:op(code, ...) return self:raw(string.char(code, ...)) end
function Script:w(code, ...) -- an opcode, a zero, then u16s
  self:raw(string.char(code, 0))
  for _, v in ipairs({ ... }) do self:raw(string.pack("<I2", v)) end
  return self
end
function Script:jump(name) self:raw("\x16\0"); return self:target(name) end
function Script:call(name) self:raw("\x13\0"); return self:target(name) end
function Script:ret() return self:raw("\x15\0") end
function Script:file(id, section) return self:w(0x17, id, section) end
function Script:done() return self:raw("\xFE\0") end
function Script:owner(id) return self:op(0x1B, id) end
function Script:show(s) return self:raw("\x1A\0" .. M.text(s)) end
-- what `id` says, "||" between pages
function Script:say(id, s)
  self:owner(id)
  for page in (s .. "||"):gmatch("(.-)||") do self:show(page) end
  return self
end
-- a menu: choices {{"text", label}, ...}; cancelled, it goes to `cancel`
function Script:menu(id, choices, cancel)
  self:owner(id):op(0x10, #choices)
  local t = {}
  for _, c in ipairs(choices) do self:target(c[2]); t[#t + 1] = c[1] end
  self:raw("\x1A\0" .. M.text(table.concat(t, "|"))):raw("\x12\0")
  return self:jump(cancel)
end
function M.pstat(p, op, v) return string.char(8 | CMP[op], 0, p, v) end
function M.trigger(t, set) return string.pack("<I1I1I2", set and 0 or 1, 0, t) end
-- runs on when `cond` holds, else goes to `name`
function Script:unless_go(cond, name)
  self:raw("\x19\0" .. cond):raw("\x18\0"):target(name)
  return self:raw("\x19\0")
end
function Script:when(cond, body)
  local e = self:fresh()
  self:unless_go(cond, e)
  body(self)
  return self:label(e)
end
-- goes to targets[PStat p + 1] (the last one when p is past them)
function Script:switch(p, targets)
  self:raw(string.pack("<BBI2", 0x18, p, #targets))
  for _, t in ipairs(targets) do self:target(t) end
  return self
end
function Script:date(p) return self:op(0x25, p) end -- year, day, hour, minute into PStats p..p + 3
function Script:set(p, v) return self:op(0x1E, 0, p, v) end
function Script:random(p, limit) return self:op(0x24, 0, p, limit) end
function Script:on(t) return self:w(0x1C, t) end
function Script:off(t) return self:w(0x1D, t) end
function Script:delay(n) return self:w(0x67, n) end
function Script:look(a, b) return self:op(0x4C, 0, a, b) end
function Script:turn(id, angle) return self:raw(string.pack("<BBi2", 0x4D, id, angle)) end
function Script:routine(n) return self:op(0x64, n) end
function Script:hud(n) return self:op(0x27, n) end
function Script:animation(id, n) return self:op(0x56, 0, id, n) end
function Script:money(n) return self:raw("\x2A\0" .. string.pack("<i4", n)) end
function Script:give(item, n) return self:op(0x28, 0, item, n) end

function Script:bytes()
  local head = 2 + 4 * #self.list + 4
  local out = { string.pack("<I2", head) }
  for _, s in ipairs(self.list) do out[#out + 1] = string.pack("<I2I2", s[1], head + s[2]) end
  out[#out + 1] = "\xFF\xFF\0\0"
  local code = {}
  for i, c in ipairs(self.code) do code[i] = c end
  for _, f in ipairs(self.fixes) do
    local at = self.labels[f[2]] or error("no label " .. f[2])
    code[f[1]] = string.pack("<I2", head + at)
  end
  local b = table.concat(out) .. table.concat(code)
  if #b % 2048 ~= 0 then b = b .. string.rep("\0", 2048 - #b % 2048) end
  assert(#b <= S.buffer, "a script of " .. #b .. " bytes, more than the game's buffer")
  return b
end

-- --- adding them ------------------------------------------------------------
local added = {}                    -- id -> {offset, size}
local next_id = M.FIRST

-- Adds a script; returns its id. `lba`: the script file's first sector.
function M.add(lba, s)
  local bytes = s:bytes()
  local id = next_id
  assert(id < M.LAST, "no more script numbers")
  next_id = id + 2
  added[id] = { (dwrc.disc.append(bytes) - lba) * 2048, #bytes }
  return id
end

-- Room for a piece of script in RAM.
local stub_at = M.ROOM
function M.stub(size)
  local a = (stub_at + 3) & ~3
  assert(a + size <= M.ROOM_END, "no more room for pieces of script")
  stub_at = a + size
  return a
end

local function prepare(ctx)
  for id, e in pairs(added) do
    local at = S.offset_table + 4 * id
    if ctx:read32(at) ~= e[1] or ctx:read32(at + 4) ~= e[1] + e[2] then
      ctx:write32(at, e[1])
      ctx:write32(at + 4, e[1] + e[2])
    end
  end
end

-- The section as the game finds it.
function M.find(ctx, script, section)
  local at = script + 2
  for _ = 1, 600 do
    local s = ctx:read16(at)
    if s == section then return script + ctx:read16(at + 2) end
    if s == 0xFFFF then return nil end
    at = at + 4
  end
end

-- Answers for getScriptSection: f(ctx, script, section, base) -> an address,
-- or nil. `script` is "head" (MAPHEAD.SCN) or the number of the script in the
-- map script's buffer, `base` where it is.
local answers = {}
function M.on_section(f) answers[#answers + 1] = f end

-- word(addr): the executable's instruction there
function M.check(word)
  for a, w in pairs(S.words) do
    if word(a) ~= w then return false, string.format("%08X: %08X, not %08X", a, word(a), w) end
  end
  return true
end

-- writePStat(p, v): f(ctx, p, v) -> another value, or nil.
local writes = {}
function M.on_write_pstat(f) writes[#writes + 1] = f end

function M.install()
  dwrc.on_exec(R.cup.write_pstat, function(ctx)
    for _, f in ipairs(writes) do
      local v = f(ctx, ctx:reg("a0") & 0xFF, ctx:reg("a1") & 0xFF)
      if v then ctx:set_reg("a1", v) end
    end
    return false
  end)
  dwrc.on_exec(S.get_script_section, function(ctx)
    prepare(ctx)
    local a0, section = ctx:reg("a0"), ctx:reg("a1") & 0xFFFF
    local script
    if a0 == ctx:read32(S.maphead_ptr) then script = "head"
    elseif a0 == ctx:read32(S.map_ptr) then script = ctx:read16(S.active_map_script)
    else return false end
    for _, f in ipairs(answers) do
      local at = f(ctx, script, section, a0)
      if at then
        ctx:ret(at)
        return true
      end
    end
    return false
  end)
  -- the new scripts' entries are in place before any of them is asked for
  dwrc.on_exec(S.call_script_section, function(ctx) prepare(ctx) return false end)
end

return M
