-- The King of Sukamon on Trash Mountain (map 165, the Dust Kingdom) can be
-- fought. A Sukamon of his court stands near him (placed the way Veemon is,
-- lib/fights.lua's visitors) once the kingdom's first scene is over (trigger
-- 362) and asks whether one wants to challenge the king; a Yes starts a battle
-- with the King himself, as the game's own story fights are started (PStat
-- 250 = 1, 251 = his script id 5, trigger 1: no fleeing).
-- * His model is KingSukamon's at his own size, with his own two animations
--   kept (main.lua, backports' `boss`), so on the field he stands and moves
--   as before. As the battle is set up (PStat 251 = 5 on this map with the
--   herald there) entry 0 of his table of motions (entity +8, offsets from
--   it) becomes the battle idle, his stats an Ultimate challenger's
--   (NPC_ENTITIES[0]: the four techniques main.lua picked), and once
--   BTL_battleMain is done entry 0 is his own idle again, he is back where
--   the fight started (the tamer stepping out of his box: lib/battles.lua),
--   and the script starts his idle afresh and walks him back to his throne.
-- * His type (120) has KingSukamon's techniques and specialties
--   (DIGIMON_DATA, main.lua's setup), its effects' start points (lib/limits)
--   and its finisher, King Stamp.

local R = require("lib.release")
local script = require("lib.script")
local fights = require("lib.fights")
local battles = require("lib.battles")
local fightlist = require("lib.fightlist")

local M = {}

local MAP, SLOT, KING = 165, 0, 5   -- his slot and script id there
local ME, PLAYER = 40, 253          -- the herald (lib/fights.lua's TALK)
local HERALD_SLOT = 7
local SUKAMON = 39
local SIZE, NPC = 0xC4, 0x68        -- MapDigimonEntity, NPCEntity
local R110 = 110                    -- the game's scripts' own scratch PStat for random numbers
local CAMERA = 200                  -- the camera's entity id for WAIT_FOR_ENTITY
-- His throne sits in the map's top corner, where the camera can't follow a
-- battle: he walks down off it first (WALK, the camera with him) and back to
-- it (THRONE, as MAPHEAD places him) after the fight.
local THRONE, THRONE_ROT = { -1219, 888 }, 3664
local WALK = { -950, 350 }
local HERALD = { -400, 550 }

-- HP, MP, offense, defense, speed, brains: an Ultimate challenger's, a slow
-- and sturdy one
local STATS = fightlist.scale(fightlist.ULTIMATE, 115, 100, 110, 80)
local BITS = 1500

-- The herald: a visitor of lib/fights.lua's. boss: backports' `boss` as
-- main.lua filled it (moves); own: KingSukamon's type (its DV item for the
-- loot); lba: the script file's first sector.
function M.prepare(boss, own, lba)
  local items = require("lib.items")
  local s = script.new()
  s:section(1)
  s:look(ME, PLAYER):look(PLAYER, ME):delay(5)
  s:say(ME, "Would you like to challenge|our great and stinky king?")
  s:menu(PLAYER, { { "Yes", "yes" }, { "No", "no" } }, "no")
  s:label("no"):say(ME, "Phew! He'd have squashed|you flat anyway."):done()
  s:label("yes")
  s:say(ME, "Your Majesty! Somebody|wants to fight you!")
  s:raw(string.pack("<BBhhBB", 0x52, KING, WALK[1], WALK[2], 0, 0)):op(0x4A, KING) -- ENTITY_WALK_TO_WITH_CAMERA, WAIT_FOR_ENTITY
  s:look(PLAYER, KING):look(KING, PLAYER):delay(5)
  s:say(KING, "A challenger? For me, the|King of Sukamon?||Hmph! I'll bury you in|royal stink!")
  s:on(1):set(250, 1):set(251, KING):set(252, 255):set(253, 255)
  s:hud(0):delay(1):op(0x66, 0)     -- START_BATTLE
  s:off(1):set(250, 0)
  s:animation(KING, 0)
  s:op(0x50, 0, KING, 10):op(0x4A, CAMERA) -- MOVE_CAMERA_TO_ENTITY: the battle left it with the tamer
  s:look(PLAYER, KING)
  s:say(KING, "Ugh... Not bad at all.||Take this, and get out of|my kingdom!")
  s:money(BITS)
  for _, l in ipairs(fightlist.LOOT.ultimate) do
    local item = l[1] == "own" and items.item_for(own) or l[1]
    if item ~= "own" then
      local chance, n = l[2], l[3] or 1
      local skip = s:fresh()
      s:random(R110, 99)
      s:unless_go(script.pstat(R110, "<=", chance - 1), skip)
      s:set(R110, item):give(item, n)
      s:when(script.trigger(0, true), function(s) -- no room: throw something away, then once more
        s:say(PLAYER, "I can't carry any more!")
        s:on(3):routine(0):routine(13):give(item, n)
      end)
      s:set(R110, item):call("got")
      s:label(skip)
    end
  end
  s:raw(string.pack("<BBhhBB", 0x4E, KING, THRONE[1], THRONE[2], 0, 0)):op(0x4A, KING) -- ENTITY_WALK_TO, WAIT_FOR_ENTITY
  s:turn(KING, THRONE_ROT)
  s:op(0x50, 0, PLAYER, 10):op(0x4A, CAMERA) -- MOVE_CAMERA_TO_ENTITY (back to the tamer), as the game's own scenes end
  s:done()
  s:label("got"):op(0x1B, 255):show("I got a {c:6}{item:110}{c:1}!"):ret()
  M.fight = { stats = STATS, moves = boss.moves }
  -- (size 0, margin 6 KB as Veemon's: the map's own Sukamon model serves; on
  -- Europe the heap has ~17 KB left there with the King's bigger model)
  return { name = "Sukamon (the King's herald)", type = SUKAMON, size = 0, margin = 6 * 1024, moves = { 0xFF, 0xFF, 0xFF, 0xFF },
    map = MAP, pos = HERALD, rot = 0, slot = HERALD_SLOT, when = { 362 }, script = script.add(lba, s), section = 1 }
end

local function herald_here(ctx)
  return ctx:read16(R.map_digimon_table + SIZE * HERALD_SLOT) == SUKAMON and ctx:read8(R.npc_entities + NPC * HERALD_SLOT + 0x65) == ME
end

local function pstat(ctx, p) return ctx:read8(ctx:read32(R.trigger_base_ptr) + 345 + p) end

-- His court: the map's other Sukamon (slots 1-3 on GOMI02.MAP, the same file
-- on USA and Europe), each `fn(c, md, s)` with its entity, record and slot.
local function court(ctx, fn)
  for s = 1, 6 do
    local c, md = ctx:read32(R.entity_table + 4 * (s + 2)), R.map_digimon_table + SIZE * s
    if s ~= HERALD_SLOT and c ~= 0 and ctx:read32(c) == SUKAMON and ctx:read16(md) == SUKAMON then fn(c, md, s) end
  end
end

local function king(ctx, boss)
  local e = ctx:read32(R.entity_table + 4 * (SLOT + 2))
  if e == 0 or ctx:read32(e) ~= boss.type then return nil end
  return e, ctx:read32(e + 8)
end

function M.install(boss)
  script.on_write_pstat(function(ctx, p, v)
    if p ~= 251 or v ~= KING or ctx:read16(R.script.current_screen) ~= MAP or not herald_here(ctx) then return nil end
    local e, t = king(ctx, boss)
    if not e then return nil end
    fights.write_stats(ctx, M.fight, SLOT)
    ctx:write16(R.npc_entities + NPC * SLOT + 0x60, 0) -- his bits come from the script
    ctx:write32(t, ctx:read32(t + 4 * boss.battle_idle))
    return nil
  end)
  -- His court steps off the map as his battle starts, as the herald does
  -- (lib/battles.lua), and is back once it's over. The battle would send
  -- those in sight running (BTL_handleBattleIntro) and leave them off the map
  -- (isOnMap = !isOnScreen at its end), as after the game's own scripted
  -- fights, until the map was entered again. (startBattle; PStat 251 is his
  -- entity by then.)
  dwrc.on_exec(R.battle.start_battle, function(ctx)
    if pstat(ctx, 250) ~= 1 or pstat(ctx, 251) ~= SLOT + 2 or ctx:read16(R.script.current_screen) ~= MAP or not herald_here(ctx) then return false end
    court(ctx, function(c) ctx:write8(c + 52, 0) end)
    return false
  end)
  dwrc.on_exec(R.battle.battle_main_done, function(ctx)
    if ctx:read16(R.script.current_screen) ~= MAP then return false end
    local e, t = king(ctx, boss)
    if not e then return false end
    local idle, own = ctx:read32(t + 4 * boss.battle_idle), ctx:read32(t + 4 * boss.own_idle)
    if ctx:read32(t) ~= idle or idle == own then return false end
    ctx:write32(t, own)
    battles.home(ctx, { type = boss.type, name = "The King of Sukamon", pos = WALK, y = 0, rot = THRONE_ROT }, SLOT)
    -- His court back on the map, at their places (they stand still, follow
    -- mode 1: MAP_DIGIMON_TABLE's +168 x, y, z, +176 rotation), and the tamer
    -- out of their boxes should the battle have left him in one
    court(ctx, function(c, md, s)
      local x, y, z, _, rot = string.unpack("<i2i2i2i2i2", ctx:read_bytes(md + 168, 10))
      ctx:write8(c + 52, 1)
      battles.home(ctx, { type = SUKAMON, name = "A Sukamon of the court", pos = { x, z }, y = y, rot = rot & 0xFFFF }, s)
    end)
    return false
  end)
end

return M
