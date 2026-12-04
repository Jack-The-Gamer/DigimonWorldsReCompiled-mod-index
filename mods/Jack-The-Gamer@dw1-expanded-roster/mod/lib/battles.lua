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
-- * A challenger in any battle but its own steps off the map the same way.
--   In a wild battle handleBattleStart would otherwise let it join the wild
--   foe (FLEE_CHANCES) or run off with the rest, and come back after it where
--   it ran to (or not at all, when still in sight); and the battle's effects
--   pick targets among everybody on the map. In its own fight (PStat 250 = 1,
--   251 = its entity once the script's START_BATTLE has made the script id
--   one) the game sends everybody else in sight running, as in any scripted
--   battle, and takes those out of sight off the map until it's over. "In
--   sight" is isOnScreen, the 4:3 picture's: one in Widescreen's side strips
--   vanished instead. So whoever renderDigimon drew in the last few frames
--   counts as in sight (isOnScreen = 1 as the battle starts: in battle nothing
--   but the game's own battle code reads or writes it until it's over).
-- * They're put back once BTL_battleMain is done (startBattle), after the
--   battle's own last word on who stays on the map, for wild and scripted
--   battles alike.
-- * A challenger's own fight moves it about (and hits push it), and the game
--   leaves a scripted battle's foe wherever it ended: the next fight started
--   from there, so it wandered off its spot fight by fight, into the rock
--   beside it at times, out of the tamer's reach (BlackWarGreymon, map 85).
--   And a beaten Digimon is no obstacle (entityCheckCollision skips HP 0)
--   until BTL_deinitializeCombat gives its HP back: one beaten on top of the
--   tamer then boxed him in (entityIsInEntity, so no direction was free). So
--   it's back at its spot when BTL_battleMain is done, and should the tamer
--   stand inside it there (he talked to it from outside, so hardly ever), he
--   steps out of its box the shortest way.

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

local function pstat(ctx, p) return ctx:read8(ctx:read32(R.trigger_base_ptr) + 345 + p) end

-- An entity's location: posData->location (+120 x, +124 y, +128 z) and the
-- animation's copy in 1/32768 (+16, +20, +24).
local function move_to(ctx, e, x, y, z)
  local p = ctx:read32(e + 4)
  ctx:write_bytes(p + 120, string.pack("<i4i4i4", x, y, z))
  ctx:write_bytes(e + 16, string.pack("<i4i4i4", x << 15, y << 15, z << 15))
end
M.move_to = move_to -- (lib/king.lua)

-- The challenger in slot `slot` back at its spot after its fight, and the
-- tamer out of its box (entityIsInEntity: squares of DigimonPara.radius).
local function home(ctx, f, slot)
  local e, t = ctx:read32(R.entity_table + 4 * (slot + 2)), ctx:read32(R.entity_table)
  if e == 0 or t == 0 or ctx:read32(e) ~= f.type then return end
  local x, z = f.pos[1], f.pos[2]
  move_to(ctx, e, x, f.y or 0, z)
  ctx:write16(ctx:read32(e + 4) + 114, f.rot or 0)
  local dd = require("lib.tables").by_name.DIGIMON_DATA
  local function radius(kind) return ctx:read_s16(dd.new + kind * dd.entry + R.para.radius) end
  local reach = radius(f.type) + radius(ctx:read32(t)) + 2
  local tx, ty, tz = string.unpack("<i4i4i4", ctx:read_bytes(ctx:read32(t + 4) + 120, 12))
  local dx, dz = tx - x, tz - z
  if math.abs(dx) >= reach or math.abs(dz) >= reach then return end
  if math.abs(dx) > math.abs(dz) then tx = x + (dx < 0 and -reach or reach)
  else tz = z + (dz < 0 and -reach or reach) end
  move_to(ctx, t, tx, ty, tz)
  dwrc.log(string.format("%s back at its spot; the tamer steps out of it to %d, %d", f.name, tx, tz))
end
M.home = home -- (lib/king.lua: f = {type, name, pos, y, rot})

-- standing(ctx, map): the challenger on this map and its slot, or nil
function M.install(standing)
  local script = require("lib.script")
  local hidden = script.stub(4)  -- byte 0: the slots that stepped aside, a bit each; byte 1: 1 + the challenger's slot in its own fight
  local drawn = script.stub(40)  -- word 0: a count of vblanks; 2..9: each entity's when it was last drawn
  dwrc.on_frame(function(ctx) ctx:write32(drawn, ctx:read32(drawn) + 1) end) -- (ctx:frame() is 0 in on_exec)
  dwrc.on_exec(T.drawn, function(ctx)
    local i = ctx:reg("s1")
    if i >= 2 and i < 10 then ctx:write32(drawn + 4 * i, ctx:read32(drawn)) end
    return false
  end)
  local function in_sight(ctx, i) return (ctx:read32(drawn) - ctx:read32(drawn + 4 * i)) & 0xFFFFFFFF <= 6 end
  calling(T.start_battle, function(ctx)
    local f, slot = standing(ctx, ctx:read16(R.script.current_screen))
    local scripted = pstat(ctx, 250) == 1
    local own = f and scripted and pstat(ctx, 251) == slot + 2
    local foe = not scripted and ctx:reg("a0") or -1 -- a wild battle's foe stays, whoever it is
    local mask = 0
    for s = 0, f and 7 or -1 do
      local e = ctx:read32(R.entity_table + 4 * (s + 2))
      if e ~= 0 and s + 2 ~= foe and ctx:read8(e + 52) ~= 0 and (s == slot and not own or s ~= slot and not runs(ctx, e)) then
        ctx:write8(e + 52, 0)
        mask = mask | (1 << s)
      end
      if own and s ~= slot and e ~= 0 and ctx:read8(e + 52) ~= 0 and ctx:read8(e + 53) == 0 and in_sight(ctx, s + 2) then
        ctx:write8(e + 53, 1)
      end
    end
    ctx:write8(hidden, mask)
    ctx:write8(hidden + 1, own and slot + 1 or 0)
    if ctx:read32(T.fishing_data_ptr) ~= 0 then return T.deinitialize_fishing end
  end)
  dwrc.on_exec(T.battle_main_done, function(ctx)
    local own = ctx:read8(hidden + 1)
    if own ~= 0 then
      ctx:write8(hidden + 1, 0)
      local f, slot = standing(ctx, ctx:read16(R.script.current_screen))
      if f and slot + 1 == own then home(ctx, f, slot) end
    end
    local mask = ctx:read8(hidden)
    if mask == 0 then return false end
    ctx:write8(hidden, 0)
    for s = 0, 7 do
      local e = ctx:read32(R.entity_table + 4 * (s + 2))
      if mask & (1 << s) ~= 0 and e ~= 0 then ctx:write8(e + 52, 1) end
    end
    return false
  end)
  calling(T.battle_over, function(ctx)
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
