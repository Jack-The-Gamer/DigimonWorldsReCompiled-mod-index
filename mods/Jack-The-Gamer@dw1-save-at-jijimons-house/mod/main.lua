-- DW1 Save at Jijimon's House: the keychain in Jijimon's House (the Save
-- Machine for Memory Card battles) first offers to save the game, then says
-- what it always did.
--
-- Map scripts live in SCN/DG.SCN (Europe: DG0.SCN, the only one of DG0..DG4
-- that SLES-02914 reads): u32 file offsets by script id, then each script is a
-- u16 and {u16 section, u16 offset} entries up to 0xFFFF, offsets from the
-- script's start. Names are dw_decomp's (include/dw/script.h). Jijimon's House
-- is two maps with a script each: 218 early on (script 178; Japan 163) and 205
-- once the city has grown (165; Japan 150). Section 85 is the keychain in both:
--   IF !trigger 94 -> "What's this machine?" and Jijimon's explanation, once
--   "Do you want to use the Save Machine for Memory Card Battle?"
--   Yes: FADEOUT_HUD 0, CALL_ROUTINE 48 (openSaveMachine), END_SECTION
--
-- The mod puts a question of its own into the unused end of both scripts (a
-- script's slot is loaded whole) and points section 85 at it. Yes runs
-- FADEOUT_HUD 0 and CALL_ROUTINE 48 too; every answer goes on to the old code.
--
-- openSaveMachine starts the memory card menus (tickMainMenu) at 0x3C, "Do you
-- want to register?" (0x46 for a baby, 0x44 for a game started without a card),
-- with CURRENT_MENU -2 until the first tick. For the mod's own CALL_ROUTINE,
-- known by the script bytes around SCRIPT_POINTER, a hook on tickSaveMachine
-- starts them at 0x3F instead: look for the card and the file, write the save,
-- done. It is the game's own save, the same that sleeping makes; on a card
-- error it ends up at 0x45, "Do you want to save?", to try again or not. Without a
-- card nothing is opened and the script goes on at a message saying so.
--
-- Nothing is remembered outside the game's RAM, so save states and resets need
-- no care. If anything isn't as expected, the disc is left as it is.

local NAME = "Save at Jijimon's House: "

-- open: openSaveMachine, whose first words store to the variables below.
-- tick: tickSaveMachine: addiu sp, sp, -24; sw ra, 16(sp); jal tickMainMenu.
local RELEASES = {
  ["SLUS-01032"] = {
    exe = "SLUS_010.32", scn = "DG.SCN", open = 0x8011381C, tick = 0x801138B0, menu_tick = 0x8010FF1C, gp = 0x8013BB2C,
    pointer = 0x80134FDC, current = 0x8013504C, target = 0x80135068, card = 0x80135044, slot = 0x8013503C,
    operation = 0x80135058, retry = 0x80135074, checked = 0x80135064, state = 0x80134EB4,
  },
  ["SLES-02914"] = {
    exe = "SLES_029.14", scn = "DG0.SCN", open = 0x8010E914, tick = 0x8010E99C, menu_tick = 0x8010A360, gp = 0x80142BF4,
    pointer = 0x8013BF54, current = 0x8013C048, target = 0x8013C054, card = 0x8013C034, slot = 0x8013C02C,
    operation = 0x8013C040, retry = 0x8013C058, checked = 0x8013C050, state = 0x8013C080,
  },
  ["SLPS-01797"] = { -- Rev 1
    exe = "SLPS_017.97", scn = "DG.SCN", open = 0x8011177C, tick = 0x80111814, menu_tick = 0x8010D09C, gp = 0x8014582C,
    pointer = 0x8013EB68, current = 0x8013EC64, target = 0x8013EC7C, card = 0x8013EC5C, slot = 0x8013EC54,
    operation = 0x8013EC6C, retry = 0x8013EC88, checked = 0x8013EC78, state = 0x8013ECB0,
  },
}
local R = RELEASES[dwrc.serial]
if not R then return end

local KEYCHAIN = 85                -- the section
local FRESH = 0xFFFFFFFE           -- CURRENT_MENU: just opened
local NONE = 0xFFFFFFFF
local MENU_SAVE, MENU_ASK = 0x3F, 0x45
local OP_CHECKING = 0              -- MEMORY_CARD_OPERATION: "Checking Memory Card"

-- Script code.
local OWNER_NONE = "\x1B\xFF"      -- SET_DIALOG_OWNER 255
local TEXTBOX = "\x1A\0"           -- SHOW_TEXTBOX
local CALL = "\x27\0\x64\x30"      -- FADEOUT_HUD 0, CALL_ROUTINE 48
local JUMP = "\x16\0"              -- JUMP_TO
local END_OF_CALL = CALL .. "\xFE\0" -- the keychain's own

local function le16(v) return string.pack("<I2", v) end
local function u16(s, o) return (string.unpack("<I2", s, o + 1)) end
local function u32(s, o) return (string.unpack("<I4", s, o + 1)) end

-- --- text -------------------------------------------------------------------
-- Full-width Shift-JIS in byte pairs; "|" starts a new line, "{" and "}" go to
-- the colour the game uses for the machine's name and back.
local PUNCTUATION = { ["|"] = "\x0D\0", ["{"] = "\1\4", ["}"] = "\1\1", [" "] = "\x81\x40",
  ["?"] = "\x81\x48", [","] = "\x81\x43", ["."] = "\x81\x42" }
local function text(s)
  local out = s:gsub(".", function(c)
    if PUNCTUATION[c] then return PUNCTUATION[c] end
    if c:match("%u") then return string.char(0x82, c:byte() + 0x1F) end
    if c:match("%l") then return string.char(0x82, c:byte() + 0x20) end
    error("no letter for " .. c)
  end)
  return out .. "\x0D\0\0\0"
end

local QUESTION, ANSWERS, NO_CARD
if dwrc.serial == "SLPS-01797" then
  local NL, FIN = "\x0D\0", "\x0D\0\0\0"
  local SAVE = "\x83\x5A\x81\x5B\x83\x75" -- "seebu"
  -- "Save the record of your adventure?", the question in the game's save menu
  QUESTION = "\x81\x40\1\4\x96\x60\x8C\xAF\x82\xCC\x8B\x4C\x98\x5E\1\1\x82\xF0" .. NL
    .. "\x81\x40" .. SAVE .. "\x82\xB5\x82\xDC\x82\xB7\x82\xA9\x81\x48" .. FIN
  -- "Save." / "Don't save."
  ANSWERS = "\x81\x75" .. SAVE .. "\x82\xB7\x82\xE9\x81\x42\x81\x76" .. NL
    .. "\x81\x75" .. SAVE .. "\x82\xB5\x82\xC8\x82\xA2\x81\x42\x81\x76" .. FIN
  -- "You started the game without using a memory card, so you can't save."
  NO_CARD = "\x81\x40\x83\x81\x83\x82\x83\x8A\x81\x5B\x83\x4A\x81\x5B\x83\x68\x82\xF0\x8E\x67\x82\xED\x82\xB8\x82\xC9" .. NL
    .. "\x81\x40\x83\x51\x81\x5B\x83\x80\x82\xF0\x8E\x6E\x82\xDF\x82\xBD\x82\xCC\x82\xC5" .. NL
    .. "\x81\x40" .. SAVE .. "\x82\xC5\x82\xAB\x82\xDC\x82\xB9\x82\xF1\x81\x42" .. FIN
else
  QUESTION = text("Do you want to|{save your game}?")
  ANSWERS = text("Yes|No")
  local card = dwrc.serial == "SLES-02914" and "MEMORY CARD" or "Memory Card" -- as each release writes it
  NO_CARD = text("Since you started the game|without using a " .. card .. ",|you cannot save.")
end

-- --- the disc ---------------------------------------------------------------
-- ISO 9660: the LBA and size of a file by its path's parts.
local function find_file(...)
  local pvd = dwrc.disc.read(16, 1)
  if pvd:sub(2, 6) ~= "CD001" then return nil end
  local lba, size = u32(pvd, 156 + 2), u32(pvd, 156 + 10)
  for _, want in ipairs({ ... }) do
    local dir = dwrc.disc.read(lba, (size + 2047) // 2048)
    local o, found = 0, false
    while o < #dir and not found do
      local len = dir:byte(o + 1)
      if len == 0 then
        o = (o // 2048 + 1) * 2048 -- records don't cross sectors
      else
        local entry = dir:sub(o + 34, o + 33 + dir:byte(o + 33)):gsub(";1$", "")
        if entry == want then lba, size, found = u32(dir, o + 2), u32(dir, o + 10), true end
        o = o + len
      end
    end
    if not found then return nil end
  end
  return lba, size
end

-- Whether the executable's two functions are the ones this was written for.
local function known_exe()
  local lba, size = find_file(R.exe)
  if not lba then return false end
  local exe = dwrc.disc.read(lba, (size + 2047) // 2048)
  if exe:sub(1, 8) ~= "PS-X EXE" then return false end
  local base = u32(exe, 0x18)
  local function word(addr) return u32(exe, addr - base + 0x800) end
  local function store(op, addr) return op << 16 | (addr - R.gp) & 0xFFFF end -- sw/sb v0, addr(gp)
  local open = { 0x24020010, store(0xAF82, R.checked), 0x2402FFFE, store(0xAF82, R.current),
    0x24020001, store(0xA382, R.state) }
  for i, w in ipairs(open) do
    if word(R.open + 4 * (i - 1)) ~= w then return false end
  end
  local tick = { 0x27BDFFE8, 0xAFBF0010, 0x0C000000 | (R.menu_tick >> 2) & 0x3FFFFFF }
  for i, w in ipairs(tick) do
    if word(R.tick + 4 * (i - 1)) ~= w then return false end
  end
  return true
end

-- { [section] = { at = offset, entry = where its entry is } }, or nil
local function sections(s)
  local out, o = {}, 2
  while o + 4 <= #s do
    local id, at = u16(s, o), u16(s, o + 2)
    if id == 0xFFFF then return out end
    if at >= #s or out[id] then return nil end
    out[id] = { at = at, entry = o }
    o = o + 4
  end
  return nil
end

-- The new code at `at` (even), going on to `old`.
local NO_CARD_AT = 4 -- the "no card" message, behind the call and its JUMP_TO
local function code(at, old)
  local go_on = JUMP .. le16(old)
  local ask = OWNER_NONE .. TEXTBOX .. QUESTION
  -- SET_SELECTION 2; the cancel button goes on behind it, as No does.
  local no = at + #ask + 2 + 4 + #TEXTBOX + #ANSWERS + 2
  local yes = no + #go_on
  return ask .. "\x10\2" .. le16(yes) .. le16(no) .. TEXTBOX .. ANSWERS .. "\x12\0"
    .. go_on
    .. CALL .. go_on
    .. OWNER_NONE .. TEXTBOX .. NO_CARD .. go_on
end

-- The script with the question in it, or nil and why not.
local function patched(s)
  local secs = sections(s)
  local sec = secs and secs[KEYCHAIN]
  if not sec then return nil, "no section " .. KEYCHAIN end
  local last, next_at = 0, #s
  for _, v in pairs(secs) do
    last = math.max(last, v.at)
    if v.at > sec.at then next_at = math.min(next_at, v.at) end
  end
  if not s:sub(sec.at + 1, next_at):find(END_OF_CALL, 1, true) then return nil, "section 85 isn't the keychain" end
  -- The free space: behind the END_SCRIPT that follows the last section.
  local stop = s:find("\xFE\0\xFF", last + 1, true)
  if not stop then return nil, "its end wasn't found" end
  local free = stop + 2
  free = free + free % 2
  local add = code(free, sec.at)
  if free + #add > #s then return nil, "the question doesn't fit" end
  local out = s:sub(1, free) .. add .. s:sub(free + #add + 1)
  return out:sub(1, sec.entry + 2) .. le16(free) .. out:sub(sec.entry + 5)
end

local function patch()
  if not known_exe() then return false, "this release's code isn't known" end
  local lba, size = find_file("SCN", R.scn)
  if not lba then return false, "no SCN/" .. R.scn .. " on the disc" end
  local scn = dwrc.disc.read(lba, (size + 2047) // 2048)
  -- Jijimon's rooms: the scripts holding the keychain's CALL_ROUTINE 48.
  local rooms = {}
  for id = 0, u32(scn, 0) // 4 - 2 do
    local from, to = u32(scn, 4 * id), u32(scn, 4 * id + 4)
    if to > from and to <= #scn then
      local s = scn:sub(from + 1, to)
      if s:find(END_OF_CALL, 1, true) then
        local out, why = patched(s)
        if not out then return false, string.format("script %d: %s", id, why) end
        rooms[#rooms + 1] = { id = id, from = from, s = out }
      end
    end
  end
  if #rooms ~= 2 then return false, #rooms .. " keychains found, not 2" end
  for _, r in ipairs(rooms) do
    local first, last = r.from // 2048, (r.from + #r.s - 1) // 2048
    dwrc.disc.write(lba + first, scn:sub(first * 2048 + 1, r.from) .. r.s .. scn:sub(r.from + #r.s + 1, (last + 1) * 2048))
  end
  return true, string.format("the keychain offers to save (%s, scripts %d and %d)", R.scn, rooms[1].id, rooms[2].id)
end

-- --- the save menu ----------------------------------------------------------
-- SCRIPT_POINTER behind the mod's own CALL_ROUTINE 48.
local function ours(ctx, p)
  if p < 0x80010000 or p >= 0x80800000 - 8 or p % 2 ~= 0 then return false end
  return ctx:read_bytes(p - 4, 4) == CALL and ctx:read_bytes(p, 2) == JUMP
    and ctx:read_bytes(p + NO_CARD_AT, 4) == OWNER_NONE .. TEXTBOX
end

local ran, done, what = pcall(patch)
if not (ran and done) then
  dwrc.log(NAME .. tostring(ran and what or done) .. "; the game is left as it is")
  return
end
dwrc.log(NAME .. what)

dwrc.on_exec(R.tick, function(ctx)
  if ctx:read32(R.current) ~= FRESH then return false end
  local p = ctx:read32(R.pointer)
  if not ours(ctx, p) then return false end
  if ctx:read32(R.card) == NONE or ctx:read32(R.slot) == NONE then
    ctx:write32(R.target, NONE) -- the menus close on this tick
    ctx:write32(R.pointer, p + NO_CARD_AT)
  else
    ctx:write32(R.target, MENU_SAVE)
    ctx:write32(R.retry, MENU_ASK)
    ctx:write32(R.operation, OP_CHECKING)
  end
  return false
end)
