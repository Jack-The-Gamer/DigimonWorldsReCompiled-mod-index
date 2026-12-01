-- A partner's Digimon ("entries", PartnerEntry, 0x14 bytes). The game keeps
-- 44 a partner, one for each of its 44 forms, so the three new ones go in
-- extra entries in the mod's RAM: 512 bytes at the end of the heap, freed by
-- ending it there (initHeap). They are kept with each save (dwrc.save_ram),
-- the save itself stays the game's; save states have them as RAM.
--
-- The game reaches the entries only through partner.c's functions, which
-- answer for the new forms here and run as they are for everything else.

local disc = require("lib.disc")
local forms = require("lib.forms")
local R = require("lib.release")

local M = {}

local SIZE, PARTNERS = 0x14, 8
local EXTRA = 0x801FEE00                         -- [8 partners][3] PartnerEntry
local LENGTH = PARTNERS * #forms.LIST * SIZE
local P_INFO = 0xC                               -- Partner.info (PartnerStats)
local P_STATS = P_INFO + 0x1C                    -- s16 stats[19]: 12-18 the resistances, 18 Dark
local P_SLOTS = P_INFO + 0x48                    -- s16 slots[4] (3 used)
local P_ENTRIES = P_INFO + 0x50
local ENTRY_COUNT, FIRST_ID = 44, 3
local DARK_STAT = 18
local EXVEEMON_LEVEL, DARK_TOLERANCE, DELTAMON_LEVEL, KIMERAMON_LEVEL = 30, 200, 50, 99

local function s32(v) if v >= 0x80000000 then return v - 0x100000000 end return v end
local function record(p) return R.GAME_PARTNERS + p * 0x3DC end
local function extra(p, f) return EXTRA + (p * #forms.LIST + f.slot) * SIZE end

local function has(ctx, p, f) return ctx:read16(extra(p, f)) == f.id end

-- The address of partner p's entry for Digimon `id`, or nil.
local function find(ctx, p, id)
  local f = forms.by_id(id)
  if f then return has(ctx, p, f) and extra(p, f) or nil end
  if id < FIRST_ID then return nil end
  local s = ctx:read_bytes(record(p) + P_ENTRIES, ENTRY_COUNT * SIZE)
  for i = 0, ENTRY_COUNT - 1 do
    if string.unpack("<i2", s, i * SIZE + 1) == id then return record(p) + P_ENTRIES + i * SIZE end
  end
  return nil
end
M.find = find

local function level(ctx, p, id)
  local e = find(ctx, p, id)
  return e and ctx:read8(e + 2) or 0
end

local function add(ctx, p, f)
  ctx:write_bytes(extra(p, f), string.pack("<i2BB", f.id, 1, 0) .. string.rep("\0", SIZE - 4))
end

-- The new forms partner p has, in order.
local function owned(ctx, p)
  local list = {}
  for _, f in ipairs(forms.LIST) do
    if has(ctx, p, f) then list[#list + 1] = f.id end
  end
  return list
end

local function clear(ctx) ctx:write_bytes(EXTRA, string.rep("\0", LENGTH)) end

-- Whether partner p may learn form `f` now.
local function may_learn(ctx, p, f)
  local delta, kimera = forms.LIST[1], forms.LIST[2]
  if f.slot == 0 then
    return level(ctx, p, forms.EXVEEMON) >= EXVEEMON_LEVEL
      and ctx:read_s16(record(p) + P_STATS + 2 * DARK_STAT) >= DARK_TOLERANCE
  elseif f.slot == 1 then
    return level(ctx, p, delta.id) >= DELTAMON_LEVEL
  end
  return level(ctx, p, kimera.id) >= KIMERAMON_LEVEL
end

-- The overlays share their addresses: a hook in one only answers while the
-- code it was made for is there.
local overlays = {}
local function word_of(n, addr)
  overlays[n] = overlays[n] or disc.read_file(n)
  return string.unpack("<I4I4", overlays[n], addr - R.OVERLAY_VRAM + 1)
end
function M.on_overlay(n, addr, fn)
  local w1, w2 = word_of(n, addr)
  dwrc.on_exec(addr, function(ctx)
    if ctx:read32(addr) ~= w1 or ctx:read32(addr + 4) ~= w2 then return false end
    return fn(ctx)
  end)
end

function M.build()
  -- initHeap: HEAP_END 0x801FF000 and its end block 0x801FEFF4, 0x200 lower
  disc.exe_patch32(R.initHeap + 4, 0x3463F000, 0x3463EE00)
  disc.exe_patch32(R.initHeap + 12, 0x34A5EFF4, 0x34A5EDF4)
end

local function partner_hook(addr, fn)
  dwrc.on_exec(addr, function(ctx)
    local p = s32(ctx:reg("a0"))
    if p < 0 or p >= PARTNERS then return false end
    local r = fn(ctx, p, ctx:reg("a1"))
    if r == nil then return false end
    return ctx:ret(r & 0xFFFFFFFF)
  end)
end

-- Where listPartnerEntries was called from, for how much it may be given.
local function called_from(ctx, n, range)
  local ra = ctx:reg("ra")
  return ra >= range[1] and ra < range[2] and ctx:read32(range[1]) == (word_of(n, range[1]))
end

function M.install()
  -- findPartnerEntry's index is compared with -1 and used by partner.c only,
  -- whose other functions answer below: any index past the game's will do.
  partner_hook(R.findPartnerEntry, function(ctx, p, id)
    local f = forms.by_id(s32(id))
    if f then return has(ctx, p, f) and ENTRY_COUNT + f.slot or -1 end
  end)

  -- getPartnerSlots(partner, s16 *out)
  partner_hook(R.getPartnerSlots, function(ctx, p, out)
    local n = 0
    for i = 0, 2 do
      local id = ctx:read_s16(record(p) + P_SLOTS + 2 * i)
      if id >= FIRST_ID and find(ctx, p, id) then
        ctx:write16(out + 2 * n, id)
        n = n + 1
      end
    end
    for i = n, 2 do ctx:write16(out + 2 * i, 0xFFFF) end
    return n
  end)

  -- setPartnerSlots(partner, s16 *ids)
  partner_hook(R.setPartnerSlots, function(ctx, p, ids)
    local new = {}
    for i = 0, 2 do
      local id = ctx:read_s16(ids + 2 * i)
      new[i] = find(ctx, p, id) and id or -1
    end
    for i = 0, 2 do ctx:write16(record(p) + P_SLOTS + 2 * i, new[i] & 0xFFFF) end
    return 0
  end)

  -- listPartnerEntries(partner, s16 *out): the count. The Lab's panel has
  -- room for 47; its slot screen and the report only count them; the rest
  -- get the game's 44, in room for 44 (lab.lua adds to the Lab's list).
  partner_hook(R.listPartnerEntries, function(ctx, p, out)
    local mine = owned(ctx, p)
    if #mine == 0 then return nil end
    local panel = called_from(ctx, R.FILE_LAB, R.panel_list)
    local count = panel or called_from(ctx, R.FILE_LAB, R.slots_list) or called_from(ctx, R.FILE_REPORT, R.report_list)
    local s = ctx:read_bytes(record(p) + P_ENTRIES, ENTRY_COUNT * SIZE)
    local list = {}
    for i = 0, ENTRY_COUNT - 1 do
      local id = string.unpack("<i2", s, i * SIZE + 1)
      if id >= FIRST_ID then list[#list + 1] = id end
    end
    local n = #list
    if panel then table.move(mine, 1, #mine, n + 1, list) end
    local room = panel and 47 or ENTRY_COUNT
    local t = {}
    for i = 1, room do t[i] = string.pack("<i2", list[i] or 0) end
    ctx:write_bytes(out, table.concat(t))
    return count and n + #mine or n
  end)

  -- addPartnerEntry(partner, id): 0 if it has it
  partner_hook(R.addPartnerEntry, function(ctx, p, id)
    local f = forms.by_id(s32(id))
    if not f then return nil end
    if has(ctx, p, f) then return 0 end
    add(ctx, p, f)
    return 1
  end)

  -- getPartnerEntry(partner, id, PartnerEntry *out), setPartnerEntry
  partner_hook(R.getPartnerEntry, function(ctx, p, id)
    local f = forms.by_id(s32(id))
    if not f then return nil end
    if not has(ctx, p, f) then return -1 end
    local skills = forms.current_skills(f, ctx:read_bytes(extra(p, f) + 8, 12), ctx:read8(extra(p, f) + 2))
    if skills then ctx:write_bytes(extra(p, f) + 8, skills) end
    ctx:write_bytes(ctx:reg("a2"), ctx:read_bytes(extra(p, f), SIZE))
    return ENTRY_COUNT + f.slot
  end)
  partner_hook(R.setPartnerEntry, function(ctx, p, id)
    local f = forms.by_id(s32(id))
    if not f then return nil end
    if not has(ctx, p, f) then return -1 end
    ctx:write_bytes(extra(p, f), ctx:read_bytes(ctx:reg("a2"), SIZE))
    return ENTRY_COUNT + f.slot
  end)

  -- STFGTREP_learnDigimon(partner), after a battle: the Digimon it learns
  -- now, or 0; called until it gives 0. The new forms come first. A Digimon
  -- takes the first free battle slot.
  M.on_overlay(R.FILE_REPORT, R.learnDigimon, function(ctx)
    local p = s32(ctx:reg("a0"))
    if p < 0 or p >= PARTNERS then return false end
    for _, f in ipairs(forms.LIST) do
      if not has(ctx, p, f) and may_learn(ctx, p, f) then
        add(ctx, p, f)
        for i = 0, 2 do
          local at = record(p) + P_SLOTS + 2 * i
          local id = ctx:read_s16(at)
          if id < FIRST_ID or not find(ctx, p, id) then
            ctx:write16(at, f.id)
            break
          end
        end
        dwrc.log("DW3 Composite Digivolutions: partner " .. p .. " learns " .. f.name)
        return ctx:ret(f.id)
      end
    end
    return false
  end)

  dwrc.save_ram(EXTRA, LENGTH)
  dwrc.on_exec(R.newGame, function(ctx)
    clear(ctx)
    return false
  end)
  dwrc.on_save(function(ctx, info)
    if info.event == "loaded" and not info.found then clear(ctx) end
  end)
end

M.owned = owned
return M
