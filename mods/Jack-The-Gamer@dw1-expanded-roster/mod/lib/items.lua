-- DV items for the new Digimon: new item numbers, 128 + (type - 180); and for
-- Numemon and Sukamon, the only Champions of the game's own without one (BASE).
--
-- The game has 128 items (u8 numbers, 0xFF = none). Their tables ITEM_PARA
-- (name, price, ...; Europe: names in ITEM_NAMES), ITEM_DESCS and
-- ITEM_FUNCTIONS move with room for ITEMS (lib/tables.lua); what else assumes
-- 128 (names as in dw_decomp):
-- * setItemTexture(prim, item): the picture, a 16 x 16 cell of texture page
--   (320, 0)'s upper half by number, with one of 24 shared CLUTs
--   (ITEM_CLUT_DATA). For a new item the hook answers: its picture
--   (lib/itemart.lua) goes into one of CELLS free cells of that page the
--   first time it's drawn, with its own CLUT (the page's bottom row). Which
--   item is in which cell is kept in RAM, so save states stay right.
-- * handleEvoItems(item), ITEM_FUNCTIONS' entry for DV items: numbers from
--   125 on set no target by themselves and go on to use the item up and start
--   the digivolution: the hook sets EVOLUTION_TARGET first.
-- * partnerWillRefuseItem(): a new DV item is refused by any Digimon that
--   isn't one stage below its Digimon (as the game's own are): a Mega's
--   (DigimonPara.level 6) is for Ultimates, Phoenixmon's and
--   HerculesKabuterimon's too, which the game would hand to Champions. A Mega
--   refuses the game's own DV items (see the hook).
-- * The item bank (Item Keeper): 128 counts in the saved script state, read
--   at SCRIPT_STATE + 84 + item. For a new item the base register is
--   pointed at BANK instead, 128 counts kept with each save (dwrc.save_ram);
--   the list's loop goes on to 255 and its buffer gets twice the room.
-- The game's own Moon Mirror (WereGarurumon) and Metal Banana (MetalEtemon)
-- are in its data without being in the game: they name the raisable ones now.
-- Numbers 205..207 are left for other mods (types stay under 255, so this
-- mod's own end at 204): DW1 Secret Combat Shop puts its Super MP at 207 in
-- these tables, and the bank keeps it (lib/states.lua takes it as an item).

local R = require("lib.release")
local tables = require("lib.tables")
local text = require("lib.text")
local art = require("lib.itemart")

local M = {}

local I = R.items
M.FIRST = 128
local BASE = { [11] = 203, [39] = 204 }            -- (after every number a type under 255 can have)
M.BASE = BASE
function M.of(t) return BASE[t] or t - 180 + M.FIRST end -- the Digimon's new DV item
M.MOON_MIRROR, M.METAL_BANANA, M.RED_RUBY, M.BEETLEPEARL = 114, 127, 111, 112

-- Free 16 x 16 cells of texture page (320, 0), {u, v}, and a CLUT for each
-- (x 352 or 368, rows 240..255: the page's empty bottom right).
local CELLS = {}
for u = 112, 192, 16 do CELLS[#CELLS + 1] = { u, 208 } end
for u = 80, 224, 16 do CELLS[#CELLS + 1] = { u, 224 } end
local function clut_at(k) return 352, 240 + k - 1 end

local items = {}                    -- item -> {type, name, level, pixels, clut}
M.items = items

local function unhex(h) return (h:gsub("%x%x", function(b) return string.char(tonumber(b, 16)) end)) end

-- built: type -> {name, level}; stage(t): a type's stage, 6 for a Mega;
-- returns how many items there are
function M.prepare(built, stage)
  M.stage = stage
  local n = 0
  for t, b in pairs(built) do
    local a = b.level >= 4 and art[t] -- (none for Rookies)
    if a then
      items[M.of(t)] = { type = t, digimon = b.name, level = b.level, name = a[1], pixels = unhex(a[2]), clut = unhex(a[3]) }
      n = n + 1
    end
  end
  for t, name in pairs({ [11] = "Numemon", [39] = "Sukamon" }) do
    local a = art[t]
    items[BASE[t]] = { type = t, digimon = name, level = 4, name = a[1], pixels = unhex(a[2]), clut = unhex(a[3]), price = 300, merit = 50 }
    n = n + 1
  end
  M.special = { [M.MOON_MIRROR] = built[202] and 202, [M.METAL_BANANA] = built[216] and 216 }
  for item, t in pairs({ [M.RED_RUBY] = 59, [M.BEETLEPEARL] = 60 }) do
    if stage(t) == 6 then M.special[item] = t end
  end
  return n
end

-- The item that digivolves into type t (nil when there is none).
function M.item_for(t)
  for item, s in pairs(M.special or {}) do
    if s == t then return item end
  end
  if t < 180 and not BASE[t] then return nil end
  return items[M.of(t)] and M.of(t) or nil
end

local PRICE = { [3] = 3000, [4] = 5000, [5] = 9999, [6] = 9999 }

-- The bytes of tables.ITEM_TEXT setup's names and descriptions take (each
-- string 4-byte aligned, as setup writes them): main.lua keeps the skeletons
-- of their own past them when the moved tables leave no other room (Europe).
function M.text_bytes()
  local n = 0
  local function str(s)
    if R.names then s = text.fullwidth(s) end
    n = (n + #s + 2 + 3) & ~3
  end
  for _, it in pairs(items) do
    if R.names then str(it.name) end
    local desc = "Digivolve to " .. it.digimon .. "!"
    if not R.names and #desc > 28 then desc = "Become " .. it.digimon .. "!" end
    str(desc)
  end
  return n
end

-- Names and descriptions (tables.ITEM_TEXT), and the tables' entries.
function M.setup(ctx)
  local at = tables.ITEM_TEXT
  local function str(s)
    if R.names then s = text.fullwidth(s) end
    local a = at
    ctx:write_bytes(a, s .. "\0\0")
    at = (at + #s + 2 + 3) & ~3
    assert(at <= tables.ITEM_TEXT + tables.ITEM_TEXT_SIZE, "no more room for item texts")
    return a
  end
  local empty = R.names and ctx:read32(tables.by_name.ITEM_DESCS.new + 8 * 71 + 4)
  local order = {}
  for item in pairs(items) do order[#order + 1] = item end
  table.sort(order)
  for _, item in ipairs(order) do
    local it = items[item]
    local para = tables.entry("ITEM_PARA", item)
    -- Champions' items are in the merit shop, at the price of the game's own there
    local rest = string.pack("<i4I2i2BBI2", it.price or PRICE[it.level] or 5000, it.merit or it.level == 4 and 500 or 0, 4, 0, 1, 0)
    if R.names then
      ctx:write_bytes(para, rest)
      ctx:write32(tables.entry("ITEM_NAMES", item), str(it.name))
    else
      ctx:write_bytes(para, it.name .. string.rep("\0", 20 - #it.name) .. rest)
    end
    local desc = "Digivolve to " .. it.digimon .. "!"
    if not R.names and #desc > 28 then desc = "Become " .. it.digimon .. "!" end
    ctx:write32(tables.entry("ITEM_DESCS", item), str(desc))
    if R.names then ctx:write32(tables.entry("ITEM_DESCS", item) + 4, empty) end
    ctx:write32(tables.entry("ITEM_FUNCTIONS", item), I.handle_evo)
  end
  if M.special[M.MOON_MIRROR] then ctx:write8(I.evo_target + M.MOON_MIRROR - 71, M.special[M.MOON_MIRROR]) end
  ctx:write_bytes(tables.ITEM_CELLS, string.rep("\0", #CELLS))
  ctx:write_bytes(tables.BANK, string.rep("\0", 128))
end

-- Calls game functions from a hook and puts the registers back (as
-- lib/arena.lua does); `finish(ctx)` when the calls are over.
local function caller(at, start)
  local co, saved, frame
  dwrc.on_exec(at, function(ctx)
    -- (a reset or a loaded state in the middle of a call: it won't return)
    if co and ctx:reg("ra") ~= at then co = nil end
    local v0
    if not co then
      local fn = start(ctx)
      if fn == nil then return false end
      if fn == true then return true end
      saved = {}
      for r = 1, 31 do saved[r] = ctx:reg(r) end
      frame = (saved[29] - 0x60) & ~7
      co = coroutine.create(fn)
    else
      v0 = ctx:reg("v0")
    end
    local ok, req = coroutine.resume(co, ctx, v0)
    if not ok then dwrc.log("items: " .. tostring(req)) req = nil end
    if req and coroutine.status(co) ~= "dead" then
      ctx:set_reg("sp", frame)
      for k = 2, #req do ctx:set_reg(2 + k, req[k] & 0xFFFFFFFF) end
      ctx:set_reg("ra", at)
      ctx:set_pc(req[1])
      return true
    end
    co = nil
    for r = 1, 31 do ctx:set_reg(r, saved[r]) end
    ctx:ret(0)
    return true
  end)
end

-- ITEM_CELLS[k] = the item in cell k (0 none), and after them when each was
-- last drawn (a byte counter).
local function find_cell(ctx, item)
  local cells = { string.byte(ctx:read_bytes(tables.ITEM_CELLS, #CELLS), 1, #CELLS) }
  for k, c in ipairs(cells) do if c == item then return k, true end end
  for k, c in ipairs(cells) do if c == 0 then return k, false end end
  local next_at = tables.ITEM_CELLS + #CELLS
  local k = ctx:read8(next_at) % #CELLS + 1
  ctx:write8(next_at, k)
  return k, false
end

-- POLY_FT4: uv0 clut at +12, uv1 +20, uv2 +28, uv3 +36
local function write_prim(ctx, prim, k)
  local u, v = CELLS[k][1], CELLS[k][2]
  local x, y = clut_at(k)
  ctx:write8(prim + 12, u) ctx:write8(prim + 13, v)
  ctx:write16(prim + 14, (y << 6) | (x >> 4))
  ctx:write8(prim + 20, u + 16) ctx:write8(prim + 21, v)
  ctx:write8(prim + 28, u) ctx:write8(prim + 29, v + 16)
  ctx:write8(prim + 36, u + 16) ctx:write8(prim + 37, v + 16)
end

-- The pictures' cells start empty again (another map: an overlay may have
-- drawn over the page).
function M.forget(ctx) ctx:write_bytes(tables.ITEM_CELLS, string.rep("\0", #CELLS + 1)) end

local function here(ctx, words)
  for a, w in pairs(words) do if ctx:read32(a) ~= w then return false end end
  return true
end

-- word(file, addr): the instruction there
function M.check(word)
  for _, c in ipairs(I.words) do
    if word(c[1], c[2]) ~= c[3] then return false, string.format("%s %08X: %08X, not %08X", c[1], c[2], word(c[1], c[2]), c[3]) end
  end
  return true
end

function M.install()
  caller(I.set_texture, function(ctx)
    local item, prim = ctx:reg("a1") & 0xFF, ctx:reg("a0")
    local it = items[item]
    if not it then return nil end
    local k, there = find_cell(ctx, item)
    if there then
      write_prim(ctx, prim, k)
      ctx:ret(0)
      return true
    end
    return function(c)
      local call = function(fn, ...) c = coroutine.yield({ fn, ... }) end
      local x, y = clut_at(k)
      local s = tables.EVL_SCRATCH
      c:write_bytes(s, string.pack("<i2i2i2i2", 320 + CELLS[k][1] // 4, CELLS[k][2], 4, 16) .. it.pixels
        .. string.pack("<i2i2i2i2", x, y, 16, 1) .. it.clut)
      call(I.load_image, s, s + 8)
      call(I.load_image, s + 8 + 128, s + 8 + 128 + 8)
      call(I.draw_sync, 0)
      c:write8(tables.ITEM_CELLS + k - 1, item)
      write_prim(c, prim, k)
    end
  end)

  local function target(item)
    return items[item] and items[item].type or M.special[item] or nil
  end
  dwrc.on_exec(I.handle_evo, function(ctx)
    local t = target(ctx:reg("a0") & 0xFF)
    if t then
      ctx:write16(R.evolution_target, t)
      ctx:set_reg("a0", 0x80) -- one that sets no target itself
    end
    return false
  end)
  dwrc.on_exec(I.will_refuse, function(ctx)
    local item = ctx:read32(I.tamer_item + 8) & 0xFF
    local t = target(item)
    -- The game's own DV items (0x47..0x72) are refused unless the item's
    -- level is the partner's + 1 or at most its - 2: a Mega (level 6) would
    -- take a Champion's and digivolve down. A Mega refuses them all.
    if not t and item >= 0x47 and item < 0x73 and M.stage(ctx:read32(R.partner_entity)) == 6 then
      ctx:ret(1)
      return true
    end
    if not t then return false end
    if M.stage(ctx:read32(R.partner_entity)) == M.stage(t) - 1 then
      ctx:write16(R.partner_para + I.refused_fav_food, 0)
      ctx:ret(0)
    else
      ctx:ret(1)
    end
    return true
  end)

  dwrc.save_ram(tables.BANK, 128)
  dwrc.on_save(function(ctx, info)
    if info.event == "loaded" and not info.found then ctx:write_bytes(tables.BANK, string.rep("\0", 128)) end
  end)
  for _, b in ipairs(I.bank) do -- {address, item register, base register}
    local words = { [b[1]] = b[4] }
    dwrc.on_exec(b[1], function(ctx)
      local item = ctx:reg(b[2]) & 0xFF
      if item >= M.FIRST and here(ctx, words) then ctx:set_reg(b[3], tables.BANK - 84 - M.FIRST) end
      return false
    end)
  end
  local L = I.bank_list
  dwrc.on_exec(L.at, function(ctx)
    if ctx:read32(L.at) ~= L.word or ctx:reg(L.item) ~= M.FIRST then return false end
    if L.pointer then ctx:set_reg(L.pointer, tables.BANK) else ctx:write32(ctx:reg("sp") + L.stack, tables.BANK) end
    return false
  end)
end

-- Code to patch: patch(file, addr, expect, value)
function M.patch_code(patch)
  assert(tables.ITEMS == 0xD0, "the merit shop's list stops at the item tables' end")
  for _, p in ipairs(I.patches) do patch(p[1], p[2], p[3], p[4]) end
end

return M
