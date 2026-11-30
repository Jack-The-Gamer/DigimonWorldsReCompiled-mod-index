-- The Digimon Lab: its list of a partner's Digimon, and the Digivolve Chart.
--
-- The chart has 16 cells a partner (STGDGLAB_recipes, 4 rows of 4: { needed,
-- five ids }), some of them empty; the new line goes in an empty one, in
-- ExVeemon's row when there is room. Its icons are 32x32 8-bit parts of
-- sprite sheet FILE_LAB_SPRITES entry 1, with a palette each in the texture
-- that follows. The game has no such icon for the three, but it has their
-- cards, whose pictures are 32x32 8-bit too: they are read from the disc,
-- brought down to COLORS colours (there is no room for 256) and put in the
-- texture's unused room.

local archive = require("lib.archive")
local bin = require("lib.bin")
local disc = require("lib.disc")
local entries = require("lib.entries")
local forms = require("lib.forms")
local R = require("lib.release")

local M = {}

local COLORS = 64
local LOAD_X, LOAD_Y, CLUT_X, CLUT_Y = 0x140, 0x100, 0x280, 0      -- where the Lab puts the chart's texture and palettes
local frames = {}                                                  -- Digimon id -> frame id

-- Card pictures ----------------------------------------------------------

-- Card `id`'s 32x32 picture (indices) and palette (256 colours): the cards
-- are 64 a file, 0x62C bytes each, the TIM at 0xC.
local function card(id)
  local data = disc.read_file(R.FILE_CARDS + ((id - 1) >> 6))
  local o = ((id - 1) & 63) * 0x62C + 0xC
  assert(bin.u32(data, o) == 0x10 and bin.u32(data, o + 4) == 9, "card " .. id .. " isn't an 8-bit TIM")
  local clut = {}
  for i = 0, 255 do clut[i] = bin.u16(data, o + 8 + 12 + 2 * i) end
  local p = o + 8 + bin.u32(data, o + 8)
  assert(bin.u16(data, p + 8) == 16 and bin.u16(data, p + 10) == 32, "card " .. id .. " isn't 32x32")
  local px = {}
  for i = 0, 1023 do px[i] = data:byte(p + 12 + i + 1) end
  return px, clut
end

-- The picture in `n` colours (median cut over the colours it uses).
local function reduce(px, clut, n)
  local count = {}
  for i = 0, 1023 do
    local c = clut[px[i]]
    count[c] = (count[c] or 0) + 1
  end
  local all = {}
  for c, k in pairs(count) do all[#all + 1] = { c & 31, (c >> 5) & 31, (c >> 10) & 31, k, c } end
  table.sort(all, function(a, b) return a[5] < b[5] end)
  local boxes = { all }
  while #boxes < n do
    local best, axis, widest = nil, nil, 0
    for i, b in ipairs(boxes) do
      for a = 1, 3 do
        local lo, hi = 31, 0
        for _, c in ipairs(b) do lo, hi = math.min(lo, c[a]), math.max(hi, c[a]) end
        if hi - lo > widest then best, axis, widest = i, a, hi - lo end
      end
    end
    if not best then break end
    local b = boxes[best]
    table.sort(b, function(x, y) if x[axis] ~= y[axis] then return x[axis] < y[axis] end return x[5] < y[5] end)
    local total, half = 0, 0
    for _, c in ipairs(b) do total = total + c[4] end
    local cut = 1
    for i = 1, #b - 1 do
      half = half + b[i][4]
      cut = i
      if 2 * half >= total then break end
    end
    boxes[best] = table.move(b, 1, cut, 1, {})
    boxes[#boxes + 1] = table.move(b, cut + 1, #b, 1, {})
  end
  local index, palette = {}, {}
  for i, b in ipairs(boxes) do
    local r, g, bl, k = 0, 0, 0, 0
    for _, c in ipairs(b) do
      r, g, bl, k = r + c[1] * c[4], g + c[2] * c[4], bl + c[3] * c[4], k + c[4]
      index[c[5]] = i - 1
    end
    local v = (r // k) | ((g // k) << 5) | ((bl // k) << 10)
    palette[i - 1] = v == 0 and 0x8000 or v                        -- 0 would be see-through
  end
  local out = {}
  for i = 0, 1023 do out[i] = index[clut[px[i]]] end
  return out, palette
end

-- The sprite sheet --------------------------------------------------------

-- parts {u, v, w, h, clut x, clut y, mode}, ids (bytes), frames {count, row,
-- semi, items {part, x, y}}.
local function read_sheet(s)
  local o_parts, o_ids = bin.u32(s, 0), bin.u32(s, 4)
  local offs = {}
  for i = 0, (math.min(o_parts, o_ids) - 8) // 4 - 1 do offs[i + 1] = bin.u32(s, 8 + 4 * i) end
  local sh = { parts = {}, ids = {}, frames = {} }
  local parts_end = o_ids > o_parts and o_ids or #s
  for _, o in ipairs(offs) do if o > o_parts and o < parts_end then parts_end = o end end
  for q = o_parts, parts_end - 14, 14 do sh.parts[#sh.parts + 1] = { string.unpack("<hhhhhhh", s, q + 1) } end
  local i = o_ids
  while s:byte(i + 1) ~= 0xFF do
    sh.ids[#sh.ids + 1] = s:byte(i + 1)
    i = i + 1
  end
  for _, o in ipairs(offs) do
    local n, row, semi = string.unpack("<hhh", s, o + 1)
    local items = {}
    for k = 0, n - 1 do items[k + 1] = { string.unpack("<hhh", s, o + 7 + 6 * k) } end
    sh.frames[#sh.frames + 1] = { row = row, semi = semi, items = items }
  end
  assert(#sh.ids == #sh.frames, "the chart's sprite sheet isn't as expected")
  return sh
end

local function build_sheet(sh)
  local parts, ids, offs, body = {}, {}, {}, {}
  for _, p in ipairs(sh.parts) do parts[#parts + 1] = string.pack("<hhhhhhh", table.unpack(p, 1, 7)) end
  for _, id in ipairs(sh.ids) do ids[#ids + 1] = string.char(id) end
  parts = bin.pad(table.concat(parts), 4)
  ids = bin.pad(table.concat(ids) .. "\255", 4)
  local o_parts = 8 + 4 * #sh.frames
  local o_ids = o_parts + #parts
  local pos = o_ids + #ids
  for i, f in ipairs(sh.frames) do
    local items = {}
    for k, it in ipairs(f.items) do items[k] = string.pack("<hhh", table.unpack(it, 1, 3)) end
    local rec = bin.pad(string.pack("<hhh", #f.items, f.row, f.semi) .. table.concat(items), 4)
    offs[i] = string.pack("<I4", pos)
    body[i] = rec
    pos = pos + #rec
  end
  return string.pack("<I4I4", o_parts, o_ids) .. table.concat(offs) .. parts .. ids .. table.concat(body)
end

-- The texture's TIMs as halfword grids, where the loader puts them (0x40
-- halfwords apart).
local function load_images(list)
  local imgs = {}
  for i, e in ipairs(list) do
    if not e then break end
    local packed = e:sub(1, 4) == "RLEN"
    local raw = packed and archive.rlen_unpack(e) or e
    assert(bin.u32(raw, 0) == 0x10, "the chart's texture isn't as expected")
    local p = 8
    if bin.u32(raw, 4) & 8 ~= 0 then p = p + bin.u32(raw, p) end
    local w, h = bin.u16(raw, p + 8), bin.u16(raw, p + 10)
    local hw = {}
    for k = 0, w * h - 1 do hw[k] = bin.u16(raw, p + 12 + 2 * k) end
    imgs[i] = { x = LOAD_X + 0x40 * (i - 1), y = LOAD_Y, w = w, h = h, hw = hw, raw = raw, at = p + 12, packed = packed }
  end
  return imgs
end

local function save_image(img, original)
  if not img.changed then return original end
  local t = {}
  for k = 0, img.w * img.h - 1 do t[k + 1] = string.pack("<I2", img.hw[k]) end
  local raw = bin.put(img.raw, img.at, table.concat(t))
  return img.packed and archive.rlen_pack(raw) or raw
end

-- A free w x h halfword rectangle: no part uses it, and it holds one value,
-- 0 or 0xFFFF.
local function find_room(imgs, used, w, h, align)
  for _, img in ipairs(imgs) do
    for y = 0, img.h - h do
      for x = 0, img.w - w, align do
        local fill, ok = img.hw[y * img.w + x], true
        if fill ~= 0 and fill ~= 0xFFFF then ok = false end
        for yy = y, ok and y + h - 1 or y - 1 do
          for xx = x, x + w - 1 do
            if img.hw[yy * img.w + xx] ~= fill or used[(img.y + yy) * 1024 + img.x + xx] then ok = false break end
          end
          if not ok then break end
        end
        if ok then
          for yy = y, y + h - 1 do
            for xx = x, x + w - 1 do used[(img.y + yy) * 1024 + img.x + xx] = true end
          end
          img.changed = true
          return img, x, y
        end
      end
    end
  end
  error("the chart's texture has no room left (another mod?)")
end

local function add_icons()
  local sheets = archive.read(disc.read_file(R.FILE_LAB_SPRITES))
  local sh = read_sheet(sheets[2])
  local used, taken = {}, {}
  for _, p in ipairs(sh.parts) do
    local u, v, w, h, cx, cy, mode = table.unpack(p, 1, 7)
    local per = mode == 0 and 4 or 2
    for y = LOAD_Y + v, LOAD_Y + v + h - 1 do
      for x = LOAD_X + u // per, LOAD_X + (u + w + per - 1) // per - 1 do used[y * 1024 + x] = true end
    end
    for x = CLUT_X + cx, CLUT_X + cx + (mode == 0 and 15 or 255) do used[(CLUT_Y + cy - 0x100) * 1024 + x] = true end
  end
  for _, id in ipairs(sh.ids) do taken[id] = true end

  local tex = archive.read(disc.read_file(R.FILE_LAB_SPRITES + 1))
  local list = archive.read(tex[3])
  local imgs = load_images(list)
  for _, f in ipairs(forms.LIST) do
    local pixels, clut = card(f.card)
    local px, palette = reduce(pixels, clut, COLORS)
    local ci, cx, cy = find_room(imgs, used, COLORS, 1, 16)
    for i = 0, COLORS - 1 do ci.hw[cy * ci.w + cx + i] = palette[i] or 0x8000 end
    local im, x, y = find_room(imgs, used, 16, 32, 1)
    for yy = 0, 31 do
      for xx = 0, 15 do
        im.hw[(y + yy) * im.w + x + xx] = px[yy * 32 + 2 * xx] | (px[yy * 32 + 2 * xx + 1] << 8)
      end
    end
    local id = 0xFE
    while taken[id] do id = id - 1 end
    taken[id] = true
    sh.parts[#sh.parts + 1] = { (im.x + x - LOAD_X) * 2, im.y + y - LOAD_Y, 32, 32, ci.x + cx - CLUT_X, ci.y + cy - CLUT_Y + 0x100, 1 }
    sh.ids[#sh.ids + 1] = id
    sh.frames[#sh.frames + 1] = { row = 0, semi = -1, items = { { #sh.parts - 1, 0, 0 } } }
    frames[f.id] = id
  end
  for i, img in ipairs(imgs) do list[i] = save_image(img, list[i]) end
  tex[3] = archive.build(list)
  disc.replace_file(R.FILE_LAB_SPRITES + 1, archive.build(tex))
  sheets[2] = build_sheet(sh)
  disc.replace_file(R.FILE_LAB_SPRITES, archive.build(sheets))
end

-- The chart's cells --------------------------------------------------------

local function add_recipes()
  local ovl = disc.read_file(R.FILE_LAB)
  local ids = {}
  for k, f in ipairs(forms.LIST) do ids[k] = f.id end
  for p = 0, 7 do
    local base = R.recipes - R.OVERLAY_VRAM + p * 0xC0
    local ex, empty = nil, {}
    for c = 0, 15 do
      local r = { string.unpack("<hhhhhh", ovl, base + 12 * c + 1) }
      local blank = true
      for k = 1, 6 do
        if r[k] ~= 0 then blank = false end
        if k > 1 and r[k] == forms.EXVEEMON then ex = c end
      end
      if blank then empty[#empty + 1] = c end
    end
    assert(ex and #empty > 0, "the Digivolve Chart isn't as expected")
    local cell, shift = empty[1], 0
    for _, c in ipairs(empty) do
      if c // 4 == ex // 4 and c > ex then cell, shift = c, 1 break end
    end
    local r = { 3, 0, 0, 0, 0, 0 }
    for k = 1, 3 do r[1 + shift + k] = ids[k] end
    ovl = bin.put(ovl, base + 12 * cell, string.pack("<hhhhhh", table.unpack(r)))
  end
  disc.replace_file(R.FILE_LAB, ovl)
end

function M.build()
  add_icons()
  add_recipes()
end

-- Hooks ---------------------------------------------------------------------

local S_OWNED_TABLE, S_FOUND, S_COMPLETE, S_FOUND_COUNT = 0xBC, 0xD0, 0x210, 0x220      -- LabRecipeScreen
local L_ALL, L_PARTNER, L_IDS, L_COUNT = 0x50, 0x54, 0x90, 0x15C                        -- LabEntryList

-- A cell of the chart when it is the new line's: its ids and how many the
-- partner must have.
local function new_cell(ctx, screen, row, col)
  if row > 3 or col > 3 then return nil end
  local p = ctx:read32(screen + S_OWNED_TABLE)
  if p > 7 then return nil end
  local at = ctx:read32(R.LAB_DATA + 8 + 4 * p) + (row * 4 + col) * 12
  local r = { string.unpack("<hhhhhh", ctx:read_bytes(at, 12)) }
  for k = 2, 6 do
    if forms.by_id(r[k]) then return p, r end
  end
  return nil
end

function M.install()
  entries.on_overlay(R.FILE_LAB, R.getItemSprite, function(ctx)
    local f = frames[ctx:reg("a0")]
    return f and ctx:ret(f) or false
  end)

  -- the list of a partner's Digimon (a0): the new forms after the game's
  entries.on_overlay(R.FILE_LAB, R.createEntryListWindows, function(ctx)
    local list = ctx:reg("a0")
    local p = ctx:read32(list + L_PARTNER)
    if ctx:read32(list + L_ALL) == 0 or p > 7 then return false end
    local count, there = ctx:read32(list + L_COUNT), {}
    for i = 0, math.min(count, 50) - 1 do there[ctx:read32(list + L_IDS + 4 * i)] = true end
    for _, id in ipairs(entries.owned(ctx, p)) do
      if not there[id] and count < 50 then
        ctx:write32(list + L_IDS + 4 * count, id)
        count = count + 1
      end
    end
    ctx:write32(list + L_COUNT, count)
    return false
  end)

  -- hasRecipeId(screen, row, col): whether the partner has the cell's first
  entries.on_overlay(R.FILE_LAB, R.hasRecipeId, function(ctx)
    local p, r = new_cell(ctx, ctx:reg("a0"), ctx:reg("a1"), ctx:reg("a2"))
    if not p then return false end
    for k = 2, 6 do
      if r[k] > 0 then return ctx:ret(entries.find(ctx, p, r[k]) and 1 or 0) end
    end
    return false
  end)

  -- findRecipe(screen, row, col, slot): the cell's ids the partner has
  entries.on_overlay(R.FILE_LAB, R.findRecipe, function(ctx)
    local screen, row, slot = ctx:reg("a0"), ctx:reg("a1"), ctx:reg("a3")
    local p, r = new_cell(ctx, screen, row, ctx:reg("a2"))
    if not p then return false end
    local n = 0
    for k = 0, 4 do
      local id = r[k + 2]
      local have = id > 0 and entries.find(ctx, p, id)
      ctx:write32(screen + S_FOUND + ((row * 4 + slot) * 5 + k) * 4, have and id or 0)
      if have then n = n + 1 end
    end
    ctx:write32(screen + S_FOUND_COUNT + 4 * row, n)
    if n < r[1] then ctx:write32(screen + S_COMPLETE + 4 * row, 0) end
    return ctx:ret(5)
  end)
end

return M
