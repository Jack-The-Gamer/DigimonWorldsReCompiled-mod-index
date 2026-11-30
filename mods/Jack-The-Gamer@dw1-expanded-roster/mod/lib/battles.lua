-- Battles on maps where the game has none (lib/fights.lua's):
-- * Dragon Eye Lake's shores (maps 6 and 8) keep the fishing code loaded, in
--   the RAM a battle's code goes to, and the game goes on calling it: the
--   fishing is shut down as a battle starts (deinitializeFishing, as the game
--   does when the partner dies) and set up again after it (checkFishingMap).
-- * A battle starts with everybody else on the map taking a ready stance
--   (animation 0x21) and running off the screen (0x24), and waits for that.
--   Whamon, Beetle Land's beetles and others who never see a battle have
--   neither, and their tables of motions end before them, so the game would
--   read the motions' own data as an entry: they step off the map for the
--   battle (isOnMap) and are back after it.

local R = require("lib.release")

local M = {}

local T = R.battle

-- Calls a game function at `at` (the first or a plain instruction, never one
-- whose `ra` is `at`), then goes on there with the registers as they were.
-- They wait on the stack meanwhile, so a save state made within the call (it
-- can read the disc) works in another session.
local function calling(at, want, after)
  dwrc.on_exec(at, function(ctx)
    if ctx:reg("ra") == at then
      local f = ctx:reg("sp") + 0x20
      for r = 1, 31 do ctx:set_reg(r, ctx:read32(f + 4 * r)) end
      if after then after(ctx, ctx:read32(f)) end
      return false
    end
    local fn, arg, keep = want(ctx)
    if not fn then return false end
    local sp = (ctx:reg("sp") - 0xC0) & ~7
    for r = 1, 31 do ctx:write32(sp + 0x20 + 4 * r, ctx:reg(r)) end
    ctx:write32(sp + 0x20, keep or 0)
    ctx:set_reg("sp", sp)
    ctx:set_reg("a0", arg or 0)
    ctx:set_reg("ra", at)
    ctx:set_pc(fn)
    return true
  end)
end

-- Whether an entity can run: its motion table ends where the first motion starts.
local function runs(ctx, e)
  local t = ctx:read32(e + 8)
  local first, i = 0x400, 0
  while 4 * i < first do
    local o = ctx:read32(t + 4 * i)
    if o ~= 0 and o < first then first = o end
    i = i + 1
  end
  return i > 0x24 and ctx:read32(t + 4 * 0x24) ~= 0
end

-- standing(ctx, map): the challenger on this map and its slot, or nil
function M.install(standing)
  local hidden = require("lib.script").stub(4) -- the slots that stepped aside, a bit each
  calling(T.start_battle, function(ctx)
    local f, slot = standing(ctx, ctx:read16(R.script.current_screen))
    local mask = 0
    for s = 0, f and 7 or -1 do
      local e = ctx:read32(R.entity_table + 4 * (s + 2))
      if s ~= slot and e ~= 0 and ctx:read8(e + 52) ~= 0 and not runs(ctx, e) then
        ctx:write8(e + 52, 0)
        mask = mask | (1 << s)
      end
    end
    ctx:write8(hidden, mask)
    if ctx:read32(T.fishing_data_ptr) ~= 0 then return T.deinitialize_fishing end
  end)
  calling(T.battle_over, function(ctx)
    local mask = ctx:read8(hidden)
    ctx:write8(hidden, 0)
    for s = 0, 7 do
      local e = ctx:read32(R.entity_table + 4 * (s + 2))
      if mask & (1 << s) ~= 0 and e ~= 0 then ctx:write8(e + 52, 1) end
    end
    local map = ctx:read16(R.script.current_screen)
    if (map == 6 or map == 8) and ctx:read32(T.fishing_data_ptr) == 0 then return T.check_fishing_map, map, ctx:read8(T.gametime) end
  end, function(ctx, running) -- checkFishingMap starts the clock
    ctx:write8(T.gametime, running)
  end)
end

-- word(addr): the executable's instruction there
function M.check(word)
  for a, w in pairs(T.words) do
    if word(a) ~= w then return false, string.format("%08X: %08X, not %08X", a, word(a), w) end
  end
  return true
end

return M
