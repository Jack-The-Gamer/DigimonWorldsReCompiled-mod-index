-- DW1 Secret Combat Shop: once the Arena is open (Greymon joined the city),
-- Wizardmon (with DW1 Expanded Roster; otherwise Devimon) stands in the Drill
-- Tunnel and sells battle items with the game's own shop, among them Super MP,
-- a new item that restores all of the partner's MP (lib/items.lua).
--
-- Names are dw_decomp's (include/dw/script.h, src/main/script_common.c).
--
-- The place: map 28 (TUNN05, the Drill Tunnel's round floor by the water,
-- where Drimogemon digs), DG.SCN script 29 (Europe DG0.SCN, same number). The
-- Arena: File City's map is one of 24 layouts (180..203, picked by who has
-- joined); those with trigger 205 (Greymon, recruit triggers are 200 + type)
-- have the Arena ring and its door (script 163 section 57, to maps 208/223).
--
-- Wizardmon: DW1 has no model of its own. DW1 Expanded Roster builds one from
-- the player's Digimon World 2 disc as a new Digimon type, with a map copy of
-- its model (NAME.NPC) that its own hooks load for any map script. The type is
-- found by its model's name, WIZA, in PTR_DIGIMON_FILE_NAMES (moved by
-- Expanded Roster; its address read from the code that uses it, as DW1 Wild
-- Digimon Randomizer does). A new type's entry: name, 0; kept technique slots
-- (u16 +6); "NPC", 0 (+8); the map copy's size (+12). Without Expanded Roster
-- (not installed, switched off, or it couldn't start) the shopkeeper is the
-- game's own story Devimon, type 130 (Grey Lord's Mansion, EDEV.MMD), checked by
-- its model's name. The mod has no dependency on Expanded Roster, and the load
-- order doesn't matter: which one stands there is decided in the game, when the
-- map loads.
--
-- Placing him (as Expanded Roster places its challengers, lib/fights.lua):
-- * When a map has loaded and its head has placed the map's own Digimon, the
--   game asks getScriptSection(map script, 254). On map 28 that is answered
--   with LOAD_DIGIMON and SET_DIGIMON for the shopkeeper in slot 7, then a JUMP_TO
--   into the script's own section 254 (the dirt job's state).
-- * SET_DIGIMON(type, slot) does nothing unless MAP_DIGIMON_TABLE[slot] names
--   the type, so the record (and NPC_ENTITIES[slot]) is written as
--   scriptSetDigimon starts: standing still (follow mode 1), scriptId TALK.
-- * Talking to him asks the map script for section TALK (no script has one),
--   answered with the shop.
-- * Only when the map's Digimon left room for the model in the heap and a
--   model slot (a map holds four NPC models); otherwise he stays away and
--   the log says why.
--
-- The pieces of script: the map's script is read whole into the 16 KiB
-- MAP_SCRIPT_BUFFER (getScript reads its slot, offsets[29] .. offsets[30],
-- 4 KiB), so the buffer's rest is unused while it is the active script. The
-- pieces are written there, after the slot, each time they are asked for; jump
-- offsets are from the script's start, so they can go back into it. Nothing on
-- the disc changes (other mods edit script 29: DW1 Better EXP).
--
-- The shop: the game's (openShop, CALL_ROUTINE 8, as Coelamon's in File City,
-- script 177): items for sale are the set triggers 0x180 + item, PStat 254 the
-- shopkeeper's scriptId, trigger 3 clear (set: the recycle shop). Map 28 isn't
-- one of SHOP_MAPS, so SHOP_REL.BIN is loaded first: CALL_ROUTINE 35
-- (loadShopLibrary) and WAIT_FOR_ENTITY 214 until it has loaded (script 212
-- does the same). What the shopkeeper says comes from MAPHEAD.SCN by the
-- shopkeeper's type (getShopkeeperLine): a type not in SHOPKEEP_DIGIMON_TYPES
-- gets section 0x4C4, the game's plain shop lines, in the disc's language.
--
-- The rumour: Yuramon tells File City the rumours (script 162 section 5: the
-- first that applies of a list ordered by the story, else a tour of the
-- island). While the shop is open, talking to it is answered with a copy of
-- its section, in the same buffer room, with the shop's rumour after whichever
-- rumour it tells, or on its own when it has none (see with_rumor); everything
-- else it says is the game's own. Early on Yuramon also stands outside Jijimon's house (script 164 section
-- 9, the tour alone): that one is left as it is.
--
-- Items (ITEM_PARA order): 3 Super Recovery Floppy, 8 Various, 9 Omnipotent,
-- 12 Super Restore Floppy, 18 Omni Disk, at the game's prices, and Super MP
-- (item 207, 5,000 bits) where Large MP (6) would be: the shop lists items by
-- trigger 0x180 + item, 0..127 only, so the script sets Large MP's and the
-- list's Large MP becomes Super MP (lib/items.lua).
--
-- Nothing is remembered outside the game's RAM, so save states and resets need
-- no care. If anything isn't as expected, nothing happens.

local NAME = "Secret Combat Shop: "
local items = require("lib.items")

-- get_script_section, set_digimon (+4: after its stack frame; DW1 Wild
-- Digimon Randomizer hooks the first word) with the words they start with;
-- names: the lui/addiu pair that loads PTR_DIGIMON_FILE_NAMES, and the
-- game's own table.
local RELEASES = {
  ["SLUS-01032"] = {
    get_script_section = 0x8010629C, set_digimon = 0x800B6118,
    words = { [0x8010629C] = 0x24830002, [0x800B6118] = 0x27BDFFD0, [0x800B611C] = 0xAFBF002C },
    map_ptr = 0x80134FB4, active_map_script = 0x80134FC2, current_screen = 0x80134FFE, offset_table = 0x801B7ED8,
    map_digimon_table = 0x8013CB50, npc_entities = 0x80155828, npc_models = 0x80137140, freep = 0x80115A24,
    trigger_base_ptr = 0x80134FB8, names = { 0x800A2120, 0x800A2128, 0x8011D19C },
  },
  ["SLES-02914"] = {
    get_script_section = 0x800EDFD8, set_digimon = 0x800BA5F0,
    words = { [0x800EDFD8] = 0x27BDFFF8, [0x800BA5F0] = 0x27BDFFE0, [0x800BA5F4] = 0xAFBF0018 },
    map_ptr = 0x8013BF38, active_map_script = 0x8013BF16, current_screen = 0x8013BF62, offset_table = 0x80158BF4,
    map_digimon_table = 0x80144118, npc_entities = 0x8016C878, npc_models = 0x8013E134, freep = 0x8011B968,
    trigger_base_ptr = 0x8013BF28, names = { 0x800A1844, 0x800A1848, 0x80123110 },
  },
}
local R = RELEASES[dwrc.serial]
if not R then return end

local MAP, SCRIPT = 28, 29
local SLOT = 7                      -- MAP_DIGIMON_TABLE slot (the map's own Digimon use 0 and 1)
local TALK = 41                     -- his scriptId (maps use 5..12, 51.., 81..; Expanded Roster's challengers 40)
local ARENA = 205                   -- trigger: Greymon joined the city
local POS, ROT = { 2400, -450 }, 3072 -- x, z on the map (inside the fence's bend); facing (4096 = a full turn)
local ITEMS = { 3, 6, 8, 9, 12, 18 } -- (6: Large MP's trigger, listed as Super MP)
local PLAYER = 253
local SIZE, NPC = 0xC4, 0x68        -- MapDigimonEntity, NPCEntity
local MARGIN = 8 * 1024             -- heap left after the model (the shop's lists come from it)
local MODELS = 4                    -- NPC models a map can hold

-- --- script pieces -----------------------------------------------------------
local function op(...) return string.char(...) end
local function w16(code, v) return string.pack("<BBI2", code, 0, v) end -- an opcode, a zero, a u16

local function placing(t, back)
  return op(0x46, t)                -- LOAD_DIGIMON t
    .. op(0x47, t, SLOT, 0)         -- SET_DIGIMON t SLOT 0
    .. (back and w16(0x16, back) or op(0xFE, 0)) -- JUMP_TO the map's own section 254, or END_SECTION
end

local SHOP
do
  local s = {
    op(0x4C, 0, TALK, PLAYER),      -- ENTITY_LOOK_AT_ENTITY
    op(0x4C, 0, PLAYER, TALK),
    w16(0x67, 5),                   -- DELAY 5
    op(0x64, 35),                   -- CALL_ROUTINE 35: loadShopLibrary
    op(0x4A, 214),                  -- WAIT_FOR_ENTITY 214: until it has loaded
  }
  for _, i in ipairs(ITEMS) do s[#s + 1] = w16(0x1C, 0x180 + i) end -- SET_TRIGGER
  s[#s + 1] = w16(0x1D, 3)          -- UNSET_TRIGGER 3
  s[#s + 1] = op(0x1E, 0, 254, TALK) -- SET_PSTAT 254 TALK
  s[#s + 1] = op(0x64, 8)           -- CALL_ROUTINE 8: openShop
  for _, i in ipairs(ITEMS) do s[#s + 1] = w16(0x1D, 0x180 + i) end -- UNSET_TRIGGER
  s[#s + 1] = op(0xFE, 0)           -- END_SECTION
  SHOP = table.concat(s)
end
-- Text as the game writes its English: full-width Shift-JIS in byte pairs
-- (both releases draw it); "|" starts a new line. The full stop is 81 42 in
-- the American scripts, 81 44 in the European ones (whose font also draws g
-- and p without their tails, as in all its text).
local CHARS = { ["|"] = "\x0D\0", [" "] = "\x81\x40", [","] = "\x81\x43", ["-"] = "\x81\x7C",
  ["."] = dwrc.serial == "SLES-02914" and "\x81\x44" or "\x81\x42" }
local function text(s)
  return (s:gsub(".", function(c)
    if CHARS[c] then return CHARS[c] end
    if c:match("%u") then return string.char(0x82, c:byte() + 0x1F) end
    if c:match("%l") then return string.char(0x82, c:byte() + 0x20) end
    error("no letter for " .. c)
  end)) .. "\x0D\0\0\0"
end
local RUMOR = text("I heard a shady-looking|Digimon has set up shop|in Drill Tunnel.")

local SAY_RUMOR = op(0x1A, 0) .. RUMOR -- SHOW_TEXTBOX

-- Bytes after the slot: placing (16), the shop, Yuramon's section.
local AT_SHOP, AT_RUMOR = 16, (16 + #SHOP + 3) & ~3
local ROOM = AT_RUMOR

-- --- the game's state ----------------------------------------------------------
local function sext16(v) return v >= 0x8000 and v - 0x10000 or v end

local function ref(ctx, r)
  local lui, add = ctx:read32(r[1]), ctx:read32(r[2])
  if (lui >> 26) ~= 0x0F or (add >> 26) ~= 0x09 or ((lui >> 16) & 31) ~= ((add >> 21) & 31) then return r[3] end
  return ((lui & 0xFFFF) << 16) + sext16(add & 0xFFFF)
end

local function in_ram(ctx, a) return a >= 0x80000000 and a < 0x80000000 + ctx:ram_size() end

-- The shopkeeper: his type, his model's size and his name. Wizardmon (and his
-- map copy's size) when DW1 Expanded Roster runs; otherwise the game's own
-- story Devimon (type 130, Grey Lord's Mansion; CHDAT/MMD4/EDEV.MMD, 54,856
-- bytes on both releases); nil if neither is as expected.
local DEVIMON, DEVIMON_SIZE = 130, 54856
local function shopkeeper(ctx)
  local names = ref(ctx, R.names)
  for t = 180, 255 do
    local at = ctx:read32(names + 4 * t)
    if not in_ram(ctx, at) then break end
    if ctx:read_bytes(at, 5) == "WIZA\0" and ctx:read32(at + 8) == 0x0043504E then -- "NPC\0"
      return t, ctx:read32(at + 12), "Wizardmon"
    end
  end
  local at = ctx:read32(names + 4 * DEVIMON)
  if in_ram(ctx, at) and ctx:read_bytes(at, 5) == "EDEV\0" then return DEVIMON, DEVIMON_SIZE, "Devimon" end
end

local function trigger(ctx, t)
  return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
end

-- The biggest free block of the game's heap (malloc3's list: {next, size / 8}).
local function room(ctx)
  local start = ctx:read32(R.freep)
  local p, best = start, 0
  for _ = 1, 500 do
    if not in_ram(ctx, p) then break end
    best = math.max(best, ctx:read32(p + 4) * 8)
    p = ctx:read32(p)
    if p == start then break end
  end
  return best
end

local function standing(ctx, t)
  return ctx:read16(R.map_digimon_table + SIZE * SLOT) == t and ctx:read8(R.npc_entities + NPC * SLOT + 0x65) == TALK
end

-- Where the pieces go: after the active script's slot in the map script's buffer.
local function pieces(ctx, base, script, extra)
  local first, after = ctx:read32(R.offset_table + 4 * script), ctx:read32(R.offset_table + 4 * (script + 1))
  local slot = after - first
  if slot <= 0 or slot + ROOM + (extra or 0) + 4 > 0x4000 then return nil end
  return base + ((slot + 3) & ~3)
end

-- The section as the game finds it (offset from the script's start).
local function find(ctx, base, section)
  local at = base + 2
  for _ = 1, 600 do
    local s = ctx:read16(at)
    if s == section then return ctx:read16(at + 2) end
    if s == 0xFFFF then return nil end
    at = at + 4
  end
end

-- MAP_DIGIMON_TABLE and NPC_ENTITIES entries, as loadMapDigimon would fill them
-- for a Digimon standing still (follow mode 1); his stats only matter if a
-- battle's effect ever picks him.
local function write_record(ctx, t)
  local e = R.map_digimon_table + SIZE * SLOT
  ctx:write_bytes(e, string.rep("\0", SIZE))
  ctx:write16(e, t)
  ctx:write32(e + 4, 10)                              -- waypoint 0: wait 10
  for i = 0, 7 do ctx:write16(e + 132 + 2 * i, i == 0 and 0 or 0xFFFF) end
  ctx:write_bytes(e + 168, string.pack("<i2i2i2i2i2i2i2", POS[1], 0, POS[2], 0, ROT, 0, 0))
  ctx:write8(e + 188, 1)                              -- follow mode 1
  local npc = R.npc_entities + NPC * SLOT
  ctx:write_bytes(npc + 0x38, string.pack("<i2i2i2i2BBBBBBBBi2i2i2i2", 50, 50, 50, 50, 0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 500, 500, 500, 500))
  ctx:write8(npc + 0x56, 1)                           -- charge mode
  ctx:write_bytes(npc + 0x58, string.pack("<i2i2i2i2", POS[1], 0, POS[2], 0))
  ctx:write16(npc + 0x60, 0)                          -- no bits
  ctx:write8(npc + 0x62, 1)
  ctx:write8(npc + 0x64, 0)
  ctx:write8(npc + 0x65, TALK)
end

-- --- hooks -----------------------------------------------------------------------
local warned = {}
local function warn(key, msg)
  if not warned[key] then warned[key] = true dwrc.log(NAME .. msg) end
end

local function code_ok(ctx)
  for a, w in pairs(R.words) do
    if ctx:read32(a) ~= w then
      warn("code", string.format("the game's code at %08X isn't as expected (%08X); the shop stays closed", a, ctx:read32(a)))
      return false
    end
  end
  return true
end

local function here(ctx, a0)
  return ctx:read16(R.current_screen) == MAP and ctx:read16(R.active_map_script) == SCRIPT and a0 == ctx:read32(R.map_ptr)
end

-- Yuramon, the game's teller of rumours (type 43; File City's square, script
-- 162 section 5, and early on outside Jijimon's house, script 164 section 9),
-- is the map Digimon whose scriptId was asked for: the slot that holds type 43
-- with that scriptId.
local YURAMON = 43
local function yuramon(ctx, id)
  for slot = 0, 7 do
    if ctx:read16(R.map_digimon_table + SIZE * slot) == YURAMON and ctx:read8(R.npc_entities + NPC * slot + 0x65) == id then return true end
  end
  return false
end

-- Yuramon's section with the shop's rumour: Yuramon says the first rumour whose
-- IF holds, in story order, else the island tour, which ends "I'll check the
-- rumors. Come back and find out more." The story rumours come first, a long way
-- into the game (bandits, Iceberg Beach, ...), so the shop's line follows each
-- of them (before its END_SECTION); when none holds, a branch of its own says
-- it, then that last line of the tour (the game's own text). That branch goes
-- before `IF pstat[1] >= 6` (Great Canyon's Invisible Bridge, which holds for
-- good from 6 prosperity on, so the branches after it, Machinedramon's, are
-- never reached; the same IF on both releases), or before the tour when there
-- is no such IF; the story rumours are the END_SECTIONs before it. The copy's
-- jumps into the section are moved with it; one to where something goes in
-- lands on it. It is only used while the shop is open, so nothing new needs an
-- IF of its own.
-- `code`: the section's bytes, from offset `start` of the script; `to`: the
-- copy's offset. Returns the copy, or nil for code it doesn't know.
local BRIDGE = "\x19\0\x0A\0\1\6\x18\0"  -- IF pstat[1] >= 6, -> (false)
local function with_rumor(code, start, to, id)
  local function u16(p) return (string.unpack("<I2", code, p + 1)) end
  local n, p = #code, 0
  local ops = {}                      -- {from, to (exclusive), kind}
  while p < n do
    local o, q = code:byte(p + 1), nil
    if o == 0x19 then                 -- IF {op, pad, args}... 0x19
      q = p + 2
      while true do
        local c = code:byte(q + 1)
        q = q + 2
        if c == 0x19 then break end
        local k = c & 0x38
        if k == 0 or k == 8 or k == 0x10 or k == 0x18 then q = q + 2
        elseif k == 0x20 and (c & 7) <= 5 then q = q + ({ 4, 4, 2, 2, 4, 6 })[(c & 7) + 1]
        else return nil end
        if q > n then return nil end
      end
    elseif o == 0x1A then             -- SHOW_TEXTBOX: byte pairs up to 0D 00 00 00
      q = p + 2
      while true do
        if q + 2 > n then return nil end
        local c = code:byte(q + 1)
        if c == 0x0D then
          q = q + 2
          if code:byte(q + 1) == 0 then q = q + 2 break end
        elseif c == 3 then q = q + 4
        else q = q + 2 end
      end
    elseif o == 0x1B or o == 0xFE or o == 0x22 then q = p + 2 -- SET_DIALOG_OWNER, END_SECTION, STORE_DIGIMON_TYPE
    elseif o == 0x16 or o == 0x1C or o == 0x1D or o == 0x1E or o == 0x4C or o == 0x67 then q = p + 4
    else return nil end
    ops[#ops + 1] = { p, q, o }
    p = q
  end
  -- a list of rumours ends with the tour: ..., END_SECTION, [the tour], END_SECTION
  -- (not a list, as early on outside Jijimon's house: "", left as it is)
  local last = ops[#ops]
  if #ops < 3 or last[3] ~= 0xFE or ops[#ops - 1][3] ~= 0x1A then return "" end
  local tour, at = nil, nil
  for i = #ops - 1, 1, -1 do
    if ops[i][3] == 0xFE then tour = ops[i + 1][1] break end
  end
  for _, x in ipairs(ops) do
    if x[3] == 0x19 and code:sub(x[1] + 1, x[1] + #BRIDGE) == BRIDGE then at = x[1] break end
  end
  at = at or tour
  if not at then return "" end
  local signoff = code:sub(ops[#ops - 1][1] + 1, ops[#ops - 1][2])
  -- what goes in, by the offset it goes before: the branch at `at`, and the
  -- shop's line at the end of each story rumour (every END_SECTION before `at`)
  local ins = { [at] = op(0x1B, id) .. SAY_RUMOR .. signoff .. op(0xFE, 0) } -- SET_DIALOG_OWNER, the lines, END_SECTION
  for _, x in ipairs(ops) do
    if x[3] == 0xFE and x[1] < at then ins[x[1]] = op(0x1B, id) .. SAY_RUMOR end
  end
  -- new offsets of the old ones; a jump to an offset where something goes in
  -- lands on what goes in
  local function moved(rel)
    local m = rel
    for o, b in pairs(ins) do if o < rel then m = m + #b end end
    return m
  end
  local function target(t)
    local rel = t - start
    if rel >= 0 and rel <= n then return to + moved(rel) end
    return t
  end
  local out = {}
  for _, x in ipairs(ops) do
    local b = code:sub(x[1] + 1, x[2])
    if ins[x[1]] then out[#out + 1] = ins[x[1]] end
    if x[3] == 0x16 then
      b = b:sub(1, 2) .. string.pack("<I2", target(u16(x[1] + 2)))
    elseif x[3] == 0x19 then          -- the conditions' jump targets
      local parts, q = { b:sub(1, 2) }, 2
      while q < #b do
        local c = b:byte(q + 1)
        local k, len = c & 0x38, 2
        if c ~= 0x19 then
          if k == 0 or k == 8 or k == 0x10 or k == 0x18 then len = 4
          else len = 2 + ({ 4, 4, 2, 2, 4, 6 })[(c & 7) + 1] end
        end
        local e = b:sub(q + 1, q + len)
        if c ~= 0x19 and (k == 0x10 or k == 0x18) then
          e = e:sub(1, 2) .. string.pack("<I2", target((string.unpack("<I2", e, 3))))
        end
        parts[#parts + 1] = e
        q = q + len
      end
      b = table.concat(parts)
    end
    out[#out + 1] = b
  end
  return table.concat(out)
end

-- The section's end: the next section's start, or the script's end.
local function section_end(ctx, base, start, slot)
  local at, stop = base + 2, slot
  for _ = 1, 600 do
    local s, o = ctx:read16(at), ctx:read16(at + 2)
    if s == 0xFFFF then break end
    if o > start and o < stop then stop = o end
    at = at + 4
  end
  return stop
end

-- Talking to Yuramon while the shop is open: its section with the rumour.
local function tell(ctx, a0, section)
  if section < 5 or section > 12 or a0 ~= ctx:read32(R.map_ptr) or not trigger(ctx, ARENA) or not yuramon(ctx, section) then return false end
  if not code_ok(ctx) or not shopkeeper(ctx) then return false end
  local script = ctx:read16(R.active_map_script)
  local start = find(ctx, a0, section)
  local at = pieces(ctx, a0, script)
  if not start or not at then return false end
  local slot = ctx:read32(R.offset_table + 4 * (script + 1)) - ctx:read32(R.offset_table + 4 * script)
  local stop = section_end(ctx, a0, start, slot)
  if stop - start > 0x1000 then return false end
  local to = at + AT_RUMOR - a0
  local copy = with_rumor(ctx:read_bytes(a0 + start, stop - start), start, to, section)
  if not copy then
    warn("yuramon", "Yuramon's lines aren't as expected; it says them without the shop's rumour")
    return false
  end
  if copy == "" then return false end
  if not pieces(ctx, a0, script, #copy) or to + #copy > 0xFFFF then return false end
  ctx:write_bytes(at + AT_RUMOR, copy)
  ctx:ret(at + AT_RUMOR)
  return true
end

dwrc.on_exec(R.get_script_section, function(ctx)
  local a0, section = ctx:reg("a0"), ctx:reg("a1") & 0xFFFF
  if section ~= 254 and section ~= TALK then return tell(ctx, a0, section) end
  if not here(ctx, a0) or not code_ok(ctx) then return false end
  local t, size, who = shopkeeper(ctx)
  if not t then
    warn("type", "neither Wizardmon nor the game's Devimon is as expected; the shop stays closed")
    return false
  end
  local at = pieces(ctx, a0, SCRIPT)
  if not at then return false end
  if section == 254 then
    if not trigger(ctx, ARENA) or standing(ctx, t) then return false end
    local models = 0
    for k = 0, 4 do if ctx:read32(R.npc_models + 0x1C * k) ~= 0 then models = models + 1 end end
    if models >= MODELS then
      dwrc.log(NAME .. who .. " stays away: the map has " .. models .. " models already")
      return false
    end
    local free = room(ctx)
    if free < size + MARGIN then
      dwrc.log(string.format("%s%s stays away: %d KB of room on the map, his model is %d", NAME, who, free // 1024, size // 1024))
      return false
    end
    warn("who", who .. " keeps the shop" .. (who == "Devimon" and " (DW1 Expanded Roster isn't running)" or ""))
    ctx:write_bytes(at, placing(t, find(ctx, a0, 254)))
    ctx:ret(at)
    return true
  end
  if not standing(ctx, t) then return false end
  ctx:write_bytes(at + AT_SHOP, SHOP)
  ctx:ret(at + AT_SHOP)
  return true
end)

-- Super MP: its tables' entries every frame; the shop's list is this shop's
-- while it is open on map 28 with PStat 254 (the shopkeeper) his scriptId.
if type(items) == "table" then
  items.install(function(ctx)
    return ctx:read16(R.current_screen) == MAP and ctx:read16(R.active_map_script) == SCRIPT
      and ctx:read8(ctx:read32(R.trigger_base_ptr) + 345 + 254) == TALK
  end)
  dwrc.on_frame(function(ctx) items.frame(ctx) end)
end

-- scriptSetDigimon after its stack frame: a0 = type, a1 = slot
dwrc.on_exec(R.set_digimon + 4, function(ctx)
  if (ctx:reg("a1") & 0xFF) ~= SLOT or ctx:read16(R.current_screen) ~= MAP then return false end
  local t = shopkeeper(ctx)
  if t and (ctx:reg("a0") & 0xFF) == t and code_ok(ctx) then write_record(ctx, t) end
  return false
end)
