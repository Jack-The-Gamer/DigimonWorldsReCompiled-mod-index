-- Super MP: a new item, number 207 (the game has 128: 0..127, u8 numbers,
-- 0xFF = none), that restores all of the partner's MP. Names are dw_decomp's.
--
-- The item tables. The game indexes ITEM_PARA (USA: name[20], value, merit,
-- sorting, color, droppable; Europe: the same without the name, which is in
-- ITEM_NAMES), ITEM_DESCS (char *; Europe two lines, two pointers) and
-- ITEM_FUNCTIONS by number, each sized for 128. Item 207 needs room after
-- them, so the tables are used where they are found, read from the code
-- that reaches them (a lui and its low half, `REFS`):
-- * DW1 Expanded Roster (0.38.1 on) moves them on the virtual disc with room
--   for 208 items; its own items are 128..204 (128 + type - 180 for types
--   under 255, then Numemon's and Sukamon's), so 205..207 are left for other
--   mods. Its item bank already keeps every item from 128 on (BANK, kept with
--   each save), and its state check takes an item another mod set up.
-- * Otherwise (not installed, switched off, or it couldn't start) this mod
--   copies them to NEW, room for 208 like Expanded Roster's, and points the
--   code at the copies in RAM (lib/sites.lua: the same scan as Expanded
--   Roster's lib/reloc.lua, the executable when it is found as the game
--   left it, an overlay whenever it is loaded as the game left it). Nothing
--   on the disc changes, so the load order doesn't matter: which tables are
--   used is decided in the game, every frame. The old tables stay as they
--   are (a missed reference reads the same data for the game's items).
--   NEW is the bottom of the 64 KiB between the heap's end (0x801EFF00 on
--   both releases) and the stack top, where only the stack ever goes (never
--   deeper than ~4.3 KiB; Expanded Roster's notes, lib/tables.lua); without
--   Expanded Roster nothing else uses it (DW1 Wild Digimon Randomizer's
--   packet buffer goes into the old heap, below 0x801EFF00).
-- What else assumes 128 (Expanded Roster's lib/items.lua has the list):
-- * setItemTexture(prim, item): picture = a 16 x 16 cell of texture page
--   (320, 0) by number, CLUT = ITEM_CLUT_DATA[item] (128 bytes) + row 488.
--   For 207: Large MP's cell with a CLUT of its own, Large MP's with the
--   label blue: the MP floppies share their grey body and differ in the label
--   (MP grey, Medium MP yellow, Large MP green: entries 1, 3, 8, 12, 15 of
--   Large MP's CLUT), and none of the 24 item CLUTs has Large MP's greys with
--   another label. It goes to VRAM (368, 255), beside Expanded Roster's item
--   CLUTs (352, 240..255; the item page's bottom right), with the game's
--   LoadImage and DrawSync called from the hook, again in each frame it is
--   drawn (a map or a battle can draw over that part of VRAM).
-- * handleMPHealingItem(item): HEALING_VALUES[item - 4] (500, 1500, 5000 for
--   items 4..6; 9999 at index 3 is Super Recovery's, limited to the maximum):
--   207 asks as item 7, so it restores 9999 up to the partner's maximum MP and
--   shows Super Recovery's bigger sparkle, as Super Recovery does for HP.
-- * partnerWillRefuseItem(): its checks by number (a discipline roll for
--   0..0x25, ...) see Large MP (6) for 207: s0 after the item is loaded.
-- * The item bank: 128 counts in the saved script state at SCRIPT_STATE + 84;
--   207 would land in the triggers. Without Expanded Roster its nine accesses
--   take items from 128 on from BANK (128 counts, kept with each save), and
--   the list's loop goes on to 255 (lib/sites.lua's `extra`), as Expanded
--   Roster does; with it, Expanded Roster's own do the same.
-- * The shop's buy list (shopFillBuyItemList): items 0..127 by trigger 0x180 +
--   item. The Secret Combat Shop sets Large MP's trigger; at the list's end
--   (`jr ra`) Large MP's entry becomes Super MP's, with the game's rule for
--   whether it can be bought (price, a full stack, room), and the result
--   (whether anything can be bought) worked out again.
--
-- Without this mod, a Super MP that was bought reads past the game's tables
-- (as Expanded Roster's items do without it).

local M = {}

M.ITEM = 207
local LARGE_MP = 6
local PRICE = 5000          -- Large MP 2000; Super Recovery 2500 = 2.5 x Large Recovery's 1000
-- Super MP's CLUT: Large MP's (row 488 + 6, the same on both releases) with
-- green and blue swapped in its label's five entries, where it goes in VRAM
local CLUT = { 0x0000, 0x4CA2, 0x1B04, 0x2841, 0x25E8, 0x2108, 0x14A5, 0x2AA9,
  0x3860, 0x294A, 0x3A0D, 0x1F65, 0x34A3, 0x31AC, 0x0C63, 0x4061 }
local CLUT_X, CLUT_Y = 368, 255
local COUNT = 208           -- entries of the tables' copies (as Expanded Roster's)
local NEW = 0x801EFF00      -- the copies, without Expanded Roster
local SMALL = 0x801FBFF0    -- BANK (128) and the texts: 16 KiB below the stack top, under the stack Expanded Roster keeps
local BANK, TEXT, UPLOAD = SMALL, SMALL + 128, SMALL + 208 -- UPLOAD: LoadImage's RECT and the CLUT

local SITES = require("lib.sites")

-- tables: name -> {the game's address, entry size, {lui, low half} of a reference};
-- order: as the copies are laid out from NEW (and lib/sites.lua was made);
-- the functions' addresses, with their first words where they're hooked;
-- the item bank's accesses {address, the item's register, the base register,
-- the instruction there} and the list's loop (Expanded Roster's, lib/release.lua).
local RELEASES = {
  ["SLUS-01032"] = {
    exe = "SLUS_010.32",
    tables = {
      para = { 0x801269DC, 32, { 0x800AA3AC, 0x800AA3B0 } },
      descs = { 0x801279DC, 4, { 0x800DC648, 0x800DC64C } },
      functions = { 0x80127C88, 4, { 0x800DE1D8, 0x800DE1DC } },
    },
    order = { "para", "descs", "functions" },
    handle_evo = 0x800C3860,                                 -- ITEM_FUNCTIONS[127]
    set_texture = { 0x800E5DFC, 0x27BDFFD8 }, mp_heal = { 0x800C4A08, 0x27BDFFD8 },
    load_image = 0x800948A8, draw_sync = 0x800947B0,
    refuse = { 0x800A72F8, 0x2A010073 },                     -- slti at, s0, 115 (s0 = TAMER_ITEM's type)
    buy_list_end = { 0x800FAA60, 0x03E00008 },               -- shopFillBuyItemList's jr ra
    item_menu_left = 0x80134F68, money = 0x80134EB8, inventory = 0x8013D474, freep = 0x80115A24,
    bank = {
      { 0x801075F0, "a0", "v1", 0x00831821 }, { 0x80108784, "s0", "v0", 0x02021821 }, { 0x80108850, "s0", "v0", 0x02021821 },
      { 0x80108958, "s0", "v0", 0x02021821 }, { 0x80108A20, "s0", "v0", 0x02021021 }, { 0x80108A54, "s1", "v0", 0x02221821 },
      { 0x80108B54, "s1", "v0", 0x02221821 }, { 0x80108C08, "s1", "v0", 0x02221021 }, { 0x80108C40, "s2", "v0", 0x02421821 },
    },
    bank_list = { at = 0x801074AC, word = 0x90870000, item = "a2", pointer = "a0" },
  },
  ["SLES-02914"] = {
    exe = "SLES_029.14",
    tables = {
      para = { 0x80130458, 12, { 0x800E3974, 0x800E3978 } },
      names = { 0x80130A58, 4, { 0x800ABD04, 0x800ABD08 } },
      descs = { 0x80130C58, 8, { 0x800E5A90, 0x800E5A94 } },
      functions = { 0x80131104, 4, { 0x800E7B58, 0x800E7B5C } },
    },
    order = { "para", "names", "descs", "functions" },
    handle_evo = 0x800CB464,
    set_texture = { 0x80101604, 0x27BDFFD0 }, mp_heal = { 0x800CC60C, 0x27BDFFE0 },
    load_image = 0x80094550, draw_sync = 0x80094458,
    refuse = { 0x800A8548, 0x2A010073 },
    buy_list_end = { 0x800F60DC, 0x03E00008 },
    item_menu_left = 0x8013BFB8, money = 0x8013C08C, inventory = 0x80144A3C, freep = 0x8011B968,
    -- (SHOP_REL.BIN: checked before each use)
    bank = {
      { 0x80081454, "s1", "v0", 0x00511021 }, { 0x80082A78, "s0", "v0", 0x00501821 }, { 0x80082B94, "s0", "v0", 0x00501821 },
      { 0x80082CFC, "s0", "v0", 0x00501821 }, { 0x80082E08, "s0", "v0", 0x00501021 }, { 0x80082E50, "s0", "v0", 0x00501821 },
      { 0x80082FAC, "s1", "v0", 0x00511821 }, { 0x800830A0, "s1", "v0", 0x00511021 }, { 0x800830F0, "s1", "v0", 0x00511821 },
    },
    bank_list = { at = 0x8008128C, word = 0x8FA30018, item = "s2", stack = 24 },
  },
}
local R = RELEASES[dwrc.serial]
if not R then return nil end
local SITE = SITES[dwrc.serial]

-- The copies' places, and their end (lib/sites.lua's words assume these).
local copy_at = {}
do
  local at = NEW
  for _, name in ipairs(R.order) do
    copy_at[name] = at
    at = at + COUNT * R.tables[name][2]
  end
  assert(at <= SMALL - 0x8000, "the tables' copies reach the stack")
end

-- --- text ------------------------------------------------------------------------
-- USA: ASCII, as the game's ("Large MP", "Lrg. MP: recover +5000 MP", "Super
-- Recovery: full HP"). Europe: full-width Shift-JIS, as its names and
-- descriptions are ("Ｌａｒｇｅ　ＭＰ"); its second line is the game's empty one.
local function fullwidth(s)
  return (s:gsub(".", function(c)
    if c == " " then return "\x81\x40" end
    if c == ":" then return "\x81\x46" end
    if c:match("%u") then return string.char(0x82, c:byte() + 0x1F) end
    if c:match("%l") then return string.char(0x82, c:byte() + 0x20) end
    error("no letter for " .. c)
  end))
end
local NAME, DESC = "Super MP", "Super MP: full MP"
local EU = R.tables.names ~= nil
local TEXTS                                 -- {address, bytes}
if EU then
  TEXTS = { { TEXT, fullwidth(NAME) .. "\0\0" }, { TEXT + 32, fullwidth(DESC) .. "\0\0" } }
else
  TEXTS = { { TEXT, DESC .. "\0" } }
end
assert(TEXT + 32 + #TEXTS[#TEXTS][2] <= UPLOAD and UPLOAD + 8 + 32 <= SMALL + 256)

-- --- the tables --------------------------------------------------------------------
local function sext16(v) return v >= 0x8000 and v - 0x10000 or v end
local function in_ram(ctx, a) return a >= 0x80000000 and a < 0x80000000 + ctx:ram_size() end

-- The address a reference builds: lui rX, hi; then an I-type instruction with base rX.
local function ref(ctx, r)
  local lui, lo = ctx:read32(r[1]), ctx:read32(r[2])
  if (lui >> 26) ~= 0x0F or ((lui >> 16) & 31) ~= ((lo >> 21) & 31) then return nil end
  return (((lui & 0xFFFF) << 16) + sext16(lo & 0xFFFF)) & 0xFFFFFFFF
end

-- The tables in use (name -> address) and whose they are: "game" (where the
-- game has them), "mine" (this mod's copies) or "moved" (Expanded Roster's);
-- nil when the code isn't as expected.
local function current(ctx)
  local t, game, mine = {}, 0, 0
  local n = #R.order
  for _, name in ipairs(R.order) do
    local spec = R.tables[name]
    local a = ref(ctx, spec[3])
    if not a or not in_ram(ctx, a) then return nil end
    t[name] = a
    if a == spec[1] then game = game + 1
    elseif a == copy_at[name] then mine = mine + 1
    elseif a >= spec[1] and a < spec[1] + 128 * spec[2] then return nil end
  end
  if game == n then return t, "game" end
  if mine == n then return t, "mine" end
  if game == 0 and mine == 0 then return t, "moved" end
  return nil
end
M.current = current

local function is_mine(ctx)
  return ref(ctx, R.tables.para[3]) == copy_at.para
end

-- Whether every word of a list is the game's (true), the new one (false), or neither (nil).
local function state(ctx, list)
  local game, new = true, true
  for _, s in ipairs(list) do
    local w = ctx:read32(s[1])
    if w ~= s[2] then game = false end
    if w ~= s[3] then new = false end
    if not game and not new then return nil end
  end
  if game then return true end
  if new then return false end
end

local function file_sites(file)
  local list = {}
  for _, s in ipairs(SITE[file] or {}) do list[#list + 1] = s end
  for _, s in ipairs(SITE.extra[file] or {}) do list[#list + 1] = s end
  return list
end
local EXE_SITES = file_sites(R.exe)
local OVERLAYS = {}
for file in pairs(SITE) do
  if file ~= "extra" and file ~= R.exe then OVERLAYS[#OVERLAYS + 1] = file_sites(file) end
end
for file in pairs(SITE.extra) do
  if file ~= R.exe and not SITE[file] then OVERLAYS[#OVERLAYS + 1] = file_sites(file) end
end

local warned = {}
local function warn(key, msg)
  if not warned[key] then warned[key] = true dwrc.log("Secret Combat Shop: " .. msg) end
end

-- The game's tables, complete in RAM, the heap set up (the game is running):
-- copy them, point the executable at the copies, empty the bank.
local function move(ctx, t)
  local freep = ctx:read32(R.freep)
  if freep == 0 or not in_ram(ctx, freep) then return false end
  local f = R.tables.functions[1]
  if ctx:read32(f + 4 * LARGE_MP) ~= R.mp_heal[1] or ctx:read32(f + 4 * 127) ~= R.handle_evo then return false end
  if state(ctx, EXE_SITES) ~= true then
    warn("exe", "the game's code isn't as expected; Super MP isn't set up")
    return false
  end
  for _, name in ipairs(R.order) do
    local spec = R.tables[name]
    local bytes = 128 * spec[2]
    ctx:write_bytes(copy_at[name], ctx:read_bytes(spec[1], bytes) .. string.rep("\0", (COUNT - 128) * spec[2]))
  end
  for _, s in ipairs(EXE_SITES) do ctx:write32(s[1], s[3]) end
  ctx:write_bytes(BANK, string.rep("\0", 128))
  return true
end

local function put(ctx, at, bytes)
  if ctx:read_bytes(at, #bytes) ~= bytes then ctx:write_bytes(at, bytes) end
end

-- Super MP's entries: Large MP's, with its own name, price, description and
-- the texts they point at.
local function write_entry(ctx, t)
  for _, x in ipairs(TEXTS) do put(ctx, x[1], x[2]) end
  local size = R.tables.para[2]
  local large = ctx:read_bytes(t.para + size * LARGE_MP, size)
  local para
  if EU then
    para = string.pack("<i4", PRICE) .. large:sub(5)
    put(ctx, t.names + 4 * M.ITEM, string.pack("<I4", TEXT))
    put(ctx, t.descs + 8 * M.ITEM, string.pack("<I4I4", TEXT + 32, ctx:read32(t.descs + 8 * LARGE_MP + 4)))
  else
    para = NAME .. string.rep("\0", 20 - #NAME) .. string.pack("<i4", PRICE) .. large:sub(25)
    put(ctx, t.descs + 4 * M.ITEM, string.pack("<I4", TEXT))
  end
  put(ctx, t.para + size * M.ITEM, para)
  put(ctx, t.functions + 4 * M.ITEM, string.pack("<I4", ctx:read32(t.functions + 4 * LARGE_MP)))
end

-- Every frame: the tables in use, Super MP's entries in them, overlays pointed
-- at this mod's copies when it made them.
local frame = 0                        -- (hooks' ctx:frame() is always 0)
function M.frame(ctx)
  frame = ctx:frame()
  if ctx:read32(R.mp_heal[1]) ~= R.mp_heal[2] then return end -- (the executable isn't there yet)
  local t, whose = current(ctx)
  if whose == "game" then
    if not move(ctx, t) then return end
    t, whose = current(ctx)
  end
  if not whose then
    warn("tables", "the item tables aren't where the game's code should find them; Super MP isn't set up")
    return
  end
  if whose == "mine" then
    for _, list in ipairs(OVERLAYS) do
      if ctx:read32(list[1][1]) == list[1][2] and state(ctx, list) == true then
        for _, s in ipairs(list) do ctx:write32(s[1], s[3]) end
      end
    end
  end
  write_entry(ctx, t)
end

-- --- hooks -------------------------------------------------------------------------
local function at(ctx, h) return ctx:read32(h[1]) == h[2] end

-- in_shop(ctx): whether the buy list being made is the Secret Combat Shop's.
function M.install(in_shop)
  -- The picture: Large MP's cell (u = 96, v = 0) with Super MP's CLUT. The
  -- CLUT is uploaded at the first picture of each frame (something else may
  -- have drawn over it since): LoadImage(&RECT, data), then
  -- DrawSync(0), called from the hook with the registers kept and put back
  -- (as Expanded Roster's lib/items.lua does); the calls return to the
  -- function's second word, where nothing else is hooked, so only this hook
  -- sees them come back. POLY_FT4: uv0 clut at +12, uv1 +20, uv2 +28, uv3 +36.
  local entry, back = R.set_texture[1], R.set_texture[1] + 4
  local call, uploaded = nil, nil      -- {registers, step} while calling; the frame of the last upload
  local function picture(ctx)
    local prim = ctx:reg("a0")
    local u, v = (LARGE_MP % 16) * 16, (LARGE_MP // 16) * 16
    ctx:write8(prim + 12, u) ctx:write8(prim + 13, v)
    ctx:write16(prim + 14, (CLUT_Y << 6) | (CLUT_X >> 4))
    ctx:write8(prim + 20, u + 16) ctx:write8(prim + 21, v)
    ctx:write8(prim + 28, u) ctx:write8(prim + 29, v + 16)
    ctx:write8(prim + 36, u + 16) ctx:write8(prim + 37, v + 16)
    ctx:ret(0)
  end
  local function calling(ctx, fn, a0, a1)
    ctx:set_reg("sp", (call.regs[29] - 0x60) & ~7)
    ctx:set_reg("a0", a0)
    ctx:set_reg("a1", a1)
    ctx:set_reg("ra", back)
    ctx:set_pc(fn)
  end
  dwrc.on_exec(entry, function(ctx)
    call = nil                         -- (one cut short by a reset or a loaded state)
    if (ctx:reg("a1") & 0xFF) ~= M.ITEM or not at(ctx, R.set_texture) then return false end
    if uploaded == frame then picture(ctx) return true end
    call = { regs = {}, step = 1 }
    for r = 1, 31 do call.regs[r] = ctx:reg(r) end
    ctx:write_bytes(UPLOAD, string.pack("<i2i2i2i2", CLUT_X, CLUT_Y, 16, 1) .. string.pack("<" .. string.rep("I2", 16), table.unpack(CLUT)))
    calling(ctx, R.load_image, UPLOAD, UPLOAD + 8)
    return true
  end)
  dwrc.on_exec(back, function(ctx)
    if not call or ctx:reg("ra") ~= back then return false end
    if call.step == 1 then
      call.step = 2
      calling(ctx, R.draw_sync, 0, 0)
      return true
    end
    for r = 1, 31 do ctx:set_reg(r, call.regs[r]) end
    call = nil
    uploaded = frame
    picture(ctx)
    return true
  end)

  dwrc.on_exec(R.mp_heal[1], function(ctx)
    if (ctx:reg("a0") & 0xFFFF) == M.ITEM and at(ctx, R.mp_heal) then ctx:set_reg("a0", 7) end
    return false
  end)

  dwrc.on_exec(R.refuse[1], function(ctx)
    if ctx:reg("s0") == M.ITEM and at(ctx, R.refuse) then ctx:set_reg("s0", LARGE_MP) end
    return false
  end)

  -- The game's rule (shopFillBuyItemList): not when it costs more than MONEY;
  -- with an empty slot, unless a stack of it is full; without one, only onto
  -- a stack of it that isn't full. Inventory: types[30], amounts[30], names[30], size.
  local function can_buy(ctx, item, price)
    if price > ctx:read32(R.money) then return false end
    local inv = R.inventory
    local size = ctx:read8(inv + 90)
    local space = false
    for slot = 0, size - 1 do
      if ctx:read8(inv + slot) == 0xFF then space = true break end
    end
    for slot = 0, size - 1 do
      if ctx:read8(inv + slot) == item then
        local n = ctx:read8(inv + 30 + slot)
        if space and n == 99 then return false end
        if not space and n ~= 99 then return true end
      end
    end
    return space
  end
  dwrc.on_exec(R.buy_list_end[1], function(ctx)
    if not at(ctx, R.buy_list_end) or not in_shop(ctx) then return false end
    local t = current(ctx)
    if not t then return false end
    local menu = ctx:read32(R.item_menu_left)
    if not in_ram(ctx, menu) then return false end
    local buf, count = ctx:read32(menu), ctx:read8(menu + 8)
    if not in_ram(ctx, buf) then return false end
    local any = false
    for k = 0, count - 1 do
      if ctx:read8(buf + 2 * k) == LARGE_MP then
        local price = ctx:read32(t.para + R.tables.para[2] * M.ITEM + (EU and 0 or 20))
        ctx:write8(buf + 2 * k, M.ITEM)
        ctx:write8(buf + 2 * k + 1, can_buy(ctx, M.ITEM, price) and 1 or 0)
      end
      if ctx:read8(buf + 2 * k + 1) ~= 0 then any = true end
    end
    ctx:set_reg("v0", any and 1 or 0)
    return false
  end)

  -- The item bank, without Expanded Roster: items from 128 on counted in BANK.
  for _, b in ipairs(R.bank) do
    dwrc.on_exec(b[1], function(ctx)
      if (ctx:reg(b[2]) & 0xFF) >= 128 and ctx:read32(b[1]) == b[4] and is_mine(ctx) then
        ctx:set_reg(b[3], BANK - 84 - 128)
      end
      return false
    end)
  end
  local L = R.bank_list
  dwrc.on_exec(L.at, function(ctx)
    if ctx:read32(L.at) ~= L.word or ctx:reg(L.item) ~= 128 or not is_mine(ctx) then return false end
    if L.pointer then ctx:set_reg(L.pointer, BANK) else ctx:write32(ctx:reg("sp") + L.stack, BANK) end
    return false
  end)
  dwrc.save_ram(BANK, 128)
  dwrc.on_save(function(ctx, info)
    if info.event == "loaded" and not info.found and is_mine(ctx) then ctx:write_bytes(BANK, string.rep("\0", 128)) end
  end)
end

return M
