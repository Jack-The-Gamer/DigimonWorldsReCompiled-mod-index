-- The optional fights (lib/fightlist.lua): an Ultimate or a Mega standing at
-- an out-of-the-way spot of one map on its own days of the year (the game's
-- has 30). Nothing starts by walking into it: it speaks when talked to, asks,
-- and a Yes starts the battle. It can be fought again as often as one likes
-- that day; each win gives bits and perhaps something rare.
--
-- How it's done (USA names as in dw_decomp; lib/script.lua):
-- * When a map has loaded and its head (MAPHEAD.SCN's section for it) has
--   placed the map's own Digimon, the game runs section 254 of the map's
--   script, if it has one. On a challenger's days that section is answered
--   with a piece of script in RAM: LOAD_DIGIMON and SET_DIGIMON for the
--   challenger, then a JUMP_TO into the game's section.
-- * It only comes when nothing else goes on there: not while one of the map's
--   story Digimon stands on it (one that doesn't roam: a recruit, a boss, a
--   shopkeeper; or one of the partner copies 128..179), nor before the story
--   events `when` names (triggers) are over, nor when the map's Digimon left no
--   room for its model. A story Digimon placed later takes it off the map.
-- * SET_DIGIMON places slot n only if MAP_DIGIMON_TABLE[n] names its type:
--   the record (and NPC_ENTITIES[n]: stats, techniques, bits) is written as
--   scriptSetDigimon starts. Its scriptId, TALK, is a section no map script
--   has: asked for, it's answered with a JUMP_TO_FILE to the fight's own
--   section in the new scripts.
-- * The battle is one of the game's "predefined" ones (PStat 250 = 1, 251 the
--   opponent's script id), with trigger 1 set as the game's own story fights
--   set it: no fleeing, and the opponent is still there afterwards.

local R = require("lib.release")
local tables = require("lib.tables")
local script = require("lib.script")
local vram = require("lib.vram")

local M = {}

local S = R.script
local TALK = 40                     -- the challengers' script id (the maps' own use 5..12, 51.., 81..)
local SIZE, NPC = 0xC4, 0x68        -- MapDigimonEntity, NPCEntity
local PLAYER = 253
local RESERVED = 0x5C                -- see S.map_digimon_loaded below
local R110 = 110                    -- the game's scripts' own scratch PStat for random numbers

-- --- the scripts ------------------------------------------------------------
-- One fight's section. Shared routines ("got": the item PStat 110 names was
-- given or didn't fit) follow each script's sections.
local function write_fight(s, f, section)
  s:section(section)
  s:look(TALK, PLAYER):look(PLAYER, TALK):delay(5)
  s:say(TALK, f.ask)
  s:menu(PLAYER, { { "Yes", "yes" .. section }, { "No", "no" .. section } }, "no" .. section)
  s:label("no" .. section):say(TALK, f.no or "Come back when you're ready."):done()
  s:label("yes" .. section)
  if f.go then s:say(TALK, f.go) end
  s:on(1):set(250, 1):set(251, TALK):set(252, 255):set(253, 255)
  s:hud(0):delay(1):op(0x66, 0)     -- START_BATTLE
  s:off(1):set(250, 0)
  s:look(PLAYER, TALK):look(TALK, PLAYER)
  s:say(TALK, f.beaten or "You're strong...")
  if f.bits then s:money(f.bits) end
  for _, l in ipairs(f.loot or {}) do
    local item, chance, n = l[1], l[2], l[3] or 1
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
  if f.after then s:say(TALK, f.after) end
  s:done()
end

local function shared(s)
  s:label("got"):op(0x1B, 255):show("I got a {c:6}{item:110}{c:1}!"):ret()
end

-- --- in the game --------------------------------------------------------------
-- The techniques it fights with: the finisher and the three strongest others,
-- by animation slot (0x2E + k for DIGIMON_DATA moves[k]). moves: k -> technique,
-- power(technique); returns the four slots' animations (0xFF none).
function M.techniques(moves, power)
  local list, finisher = {}, nil
  for k = 0, 15 do
    local m = moves[k]
    if m and m ~= 0xFF then
      local p = power(m)
      if m >= 0x3A and m < 0x71 then finisher = finisher or k
      elseif m < 0x3A and p > 0 then list[#list + 1] = { k, p } end
    end
  end
  table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
  local out = {}
  for i = 1, 3 do out[i] = list[i] and 0x2E + list[i][1] or 0xFF end
  out[4] = finisher and 0x2E + finisher or 0xFF
  return out
end

local function write_stats(ctx, f, slot)
  local npc = R.npc_entities + NPC * slot
  local st = f.stats
  local m = { table.unpack(f.moves) }
  local prio = { 40, 30, 20, 10 }
  for i = 1, 4 do if m[i] == 0xFF then prio[i] = 0 end end
  ctx:write_bytes(npc + 0x38, string.pack("<i2i2i2i2BBBBBBBBi2i2i2i2", st[3], st[4], st[5], st[6],
    prio[1], prio[2], prio[3], prio[4], m[1], m[2], m[3], m[4], st[1], st[2], st[1], st[2]))
end
M.write_stats = write_stats -- (lib/king.lua)

-- MAP_DIGIMON_TABLE and NPC_ENTITIES entries, as loadMapDigimon would fill them
-- for a Digimon standing still (follow mode 1).
local function write_record(ctx, f, slot)
  local e = R.map_digimon_table + SIZE * slot
  ctx:write_bytes(e, string.rep("\0", SIZE))
  ctx:write16(e, f.type)
  ctx:write32(e + 4, 10)                              -- waypoint 0: wait 10
  for i = 0, 7 do ctx:write16(e + 132 + 2 * i, i == 0 and 0 or 0xFFFF) end
  ctx:write_bytes(e + 168, string.pack("<i2i2i2i2i2i2i2", f.pos[1], f.y or 0, f.pos[2], 0, f.rot or 0, 0, f.range or 0))
  ctx:write8(e + 188, 1)
  local npc = R.npc_entities + NPC * slot
  write_stats(ctx, f, slot)
  ctx:write8(npc + 0x56, 1)                           -- charge mode
  ctx:write_bytes(npc + 0x58, string.pack("<i2i2i2i2", f.pos[1], f.y or 0, f.pos[2], 0))
  ctx:write16(npc + 0x60, 0)                          -- its bits come from the script
  ctx:write8(npc + 0x62, 1)
  ctx:write8(npc + 0x64, 0)
  ctx:write8(npc + 0x65, TALK)
end

-- A Digimon of the mod's own that simply stands on some maps (Veemon in the
-- restaurant, lib/veemon.lua): {type, name, file, size, moves, map, pos, y, rot,
-- script, section}. A fight's and a visitor's `file` (its model's name) has a
-- copy NAME.FIT with the motions it needs: a map copy without the techniques
-- it doesn't use.
M.visitors = {}

-- fights: the list with `type` set; lba: the script file's first sector.
function M.install(fights, lba)
  local by_map, visit = {}, {}
  for _, v in ipairs(M.visitors) do
    v.stats, v.crowd, visit[v.map] = { 500, 500, 50, 50, 50, 50 }, true, v
  end
  local s, count = script.new(), 0
  local batch = {}
  local function flush()
    if count == 0 then return end
    shared(s)
    local id = script.add(lba, s)
    for _, f in ipairs(batch) do f.script = id end
    s, count, batch = script.new(), 0, {}
  end
  for i, f in ipairs(fights) do
    write_fight(s, f, 100 + i)
    f.section = 100 + i
    batch[#batch + 1] = f
    count = count + 1
    if s.size > 12000 then flush() end
    by_map[f.map] = by_map[f.map] or {}
    table.insert(by_map[f.map], f)
  end
  flush()

  local place_stub = script.stub(12)
  local placing = script.stub(4)    -- the type being placed (its model is loaded from NAME.FIT)
  require("lib.files").pick = function(ctx, name)
    local t = ctx:read8(placing)
    if t == 0 then return nil end
    local f = M.today(ctx, ctx:read16(S.current_screen))
    return f and f.type == t and f.file == name and ".FIT" or nil
  end
  local talk_stub = script.stub(8)

  -- Who is on this map today (or nil).
  local function today(ctx, map)
    if visit[map] then return visit[map] end
    if not by_map[map] then return nil end
    local day = ctx:read16(R.day) % 30 + 1
    for _, f in ipairs(by_map[map]) do
      for _, d in ipairs(f.days) do
        if d == day then return f end
      end
    end
  end
  M.today = today

  -- The challenger standing on this map (who was placed when it loaded, the
  -- day may have changed since): its fight and slot.
  local function standing(ctx, map)
    for _, f in ipairs(visit[map] and { visit[map] } or by_map[map] or {}) do
      local slot = f.slot or 7
      if ctx:read16(R.map_digimon_table + SIZE * slot) == f.type and ctx:read8(R.npc_entities + NPC * slot + 0x65) == TALK then return f, slot end
    end
  end

  -- Which slots of the map's own Digimon list are story Digimon, a bit each,
  -- worked out as loadMapDigimon ends (DW1 Wild Digimon Randomizer changes the
  -- wild ones' types after it).
  local stories = script.stub(4)
  dwrc.on_exec(S.map_digimon_loaded, function(ctx)
    if vram.step(ctx, S.map_digimon_loaded) then return true end
    local mask = 0
    for s = 0, 7 do
      local e = R.map_digimon_table + SIZE * s
      local t = ctx:read16(e)
      if ctx:read8(e + 188) == 1 or (t >= 128 and t < 180) then mask = mask | (1 << s) end
    end
    ctx:write8(stories, mask)
    -- For DW1 Wild Digimon Randomizer: whether one of the map's model slots
    -- is for somebody of this mod's (in a padding byte of slot 6's record).
    ctx:write8(R.map_digimon_table + SIZE * 6 + 194, today(ctx, ctx:read16(S.current_screen)) and RESERVED or 0)
    return false
  end)
  local function story(ctx, s) return ctx:read8(stories) & (1 << s) ~= 0 end
  local function trigger(ctx, t)
    return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
  end

  -- The biggest free block of the game's heap (malloc3's list: {next, size / 8}).
  local function room(ctx)
    local start = ctx:read32(R.freep)
    local p, best = start, 0
    for _ = 1, 500 do
      if p < 0x80000000 or p >= 0x80800000 then break end -- (8 MiB: DW1 Wild Digimon Randomizer)
      best = math.max(best, ctx:read32(p + 4) * 8)
      p = ctx:read32(p)
      if p == start then break end
    end
    return best
  end

  local function may_stand(ctx, f)
    for _, t in ipairs(f.when or {}) do
      if not trigger(ctx, t) then return false end
    end
    if not f.crowd then
      for s = 0, 7 do
        if s ~= (f.slot or 7) and ctx:read32(R.entity_table + 4 * (s + 2)) ~= 0 and story(ctx, s) then return false end
      end
    end
    local models = 0
    for k = 0, 4 do if ctx:read32(R.npc_models + 0x1C * k) ~= 0 then models = models + 1 end end
    if models >= vram.models(f.map) then
      dwrc.log(f.name .. " stays away: the map has " .. models .. " models already")
      return false
    end
    local free = room(ctx)
    if free < f.size + (f.margin or 20 * 1024) then -- (a battle needs some too)
      dwrc.log(string.format("%s stays away: %d KB of room on the map, its model is %d", f.name, free // 1024, f.size // 1024))
      return false
    end
    return true
  end

  script.on_section(function(ctx, which, section, base)
    if which == "head" then return nil end
    local map = ctx:read16(S.current_screen)
    if section == 254 and which == ctx:read16(S.current_script) then
      local f = today(ctx, map)
      if not f or standing(ctx, map) or not may_stand(ctx, f) then return nil end
      local at = script.find(ctx, base, 254)
      ctx:write8(placing, f.type)
      ctx:write_bytes(place_stub, string.char(0x46, f.type, 0x47, f.type, f.slot or 7, 0)
        .. (at and string.pack("<I1I1I2", 0x16, 0, at - base) or "\xFE\0"))
      return place_stub
    end
    if section == TALK then
      local f, slot = standing(ctx, map)
      if not f then return nil end
      write_stats(ctx, f, slot)
      ctx:write_bytes(talk_stub, string.pack("<I1I1I2I2", 0x17, 0, f.script, f.section))
      return talk_stub
    end
  end)

  require("lib.battles").install(standing)

  -- scriptSetDigimon's second instruction (DW1 Wild Digimon Randomizer hooks
  -- the first): a0 = type, a1 = slot
  dwrc.on_exec(S.set_digimon + 4, function(ctx)
    local t, slot = ctx:reg("a0") & 0xFF, ctx:reg("a1") & 0xFF
    local map = ctx:read16(S.current_screen)
    local f = today(ctx, map)
    if f and f.type == t and slot == (f.slot or 7) then
      ctx:write8(R.map_digimon_table + SIZE * 6 + 194, 0) -- its model is loaded
      write_record(ctx, f, slot)
      ctx:write8(placing, 0)
    else
      local g, gs = standing(ctx, map)
      if g and not g.crowd and slot ~= gs and ctx:read16(R.map_digimon_table + SIZE * slot) == t and story(ctx, slot) then
        local e = ctx:read32(R.entity_table + 4 * (gs + 2))
        if e ~= 0 then ctx:write8(e + 52, 0) end      -- off the map (isOnMap)
      end
    end
    return false
  end)
end

return M
