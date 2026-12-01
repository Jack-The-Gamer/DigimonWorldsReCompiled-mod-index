-- Battle scripts: the lists of commands (s16s) a fighter's techniques play.
-- An enemy has its reactions (0-4), its attack (5) and perhaps a magic
-- technique (9), all seen from the enemy's side. A partner needs more: the
-- attack's variants (6-8), magic (9, 13), items and fields (10, 14-17) and a
-- signature (11). They are made here from the enemy's own scripts on the
-- player's disc, turned around to the partner's side.
--
-- Commands: 1 hits (0 the last, 5 the next), 2 model (cmd, whose, ...),
-- 3 sprite effect (1 load / 0 start at x, y, z; 9999 the technique's own),
-- 4 stage (1 load / 0 change; 56 the technique's own), 5 camera, 6 effect
-- model, 7 white flash, 10 sound, 11 wait, 255 the end.

local M = {}

function M.parse(data)
  local p, list = 1, {}
  local function rd()
    local v = string.unpack("<i2", data, p)
    p = p + 2
    return v
  end
  while true do
    local c = { rd() }
    local op = c[1]
    local function take(n) for _ = 1, n do c[#c + 1] = rd() end end
    if op == 0 or op == 255 then break end
    if op == 1 or op == 11 then
      take(1)
    elseif op == 2 then
      take(2)
      local cmd = c[2]
      if cmd == 3 or cmd == 4 then take(4)
      elseif cmd == 7 or cmd == 8 then take(1)
      elseif cmd ~= 1 and cmd ~= 2 and cmd ~= 9 then
        take(1)
        if cmd == 5 and c[4] == 4 then take(1) end
      end
    elseif op == 3 then
      take(2)
      if c[2] == 0 then take(3) end
    elseif op == 4 then
      take(2)
      if c[2] == 0 then take(2) end
    elseif op == 5 then
      take(2)
      take(c[3] == 1 and 14 or 1)
    elseif op == 6 then
      take(2)
      if c[2] == 0 then take(6) end
    elseif op == 7 or op == 10 then
      take(2)
    else
      error("a battle script with command " .. op)
    end
    list[#list + 1] = c
  end
  return list
end

function M.build(list)
  local out = {}
  for _, c in ipairs(list) do
    for _, v in ipairs(c) do out[#out + 1] = string.pack("<i2", v) end
  end
  out[#out + 1] = string.pack("<i2", 255)
  return table.concat(out)
end

local function round(v) return math.floor(v + 0.5) end

-- An enemy's script as a partner plays it. `place` turns a point of the
-- enemy's side (x, y, z in the battle's space, y down) into the partner's.
-- Effects at z 32767 and -1 are on the other fighter and on this one.
function M.mirror(list, place)
  local out = {}
  for i, c in ipairs(list) do
    local n = table.move(c, 1, #c, 1, {})
    local op = c[1]
    if op == 2 then
      -- the models by slot: the partner's 1, the enemy's 4
      if c[3] == 1 then n[3] = 4 elseif c[3] == 4 then n[3] = 1 end
    elseif op == 3 then
      if c[3] == 1013 then n[3] = 1012 end             -- the muzzle flash, from the partner's side
      if c[2] == 0 and c[6] ~= 32767 and c[6] ~= -1 then
        local x, y, z = place(c[4], c[5], c[6])
        n[4], n[5], n[6] = round(x), round(y), round(z)
      end
    elseif op == 5 and c[3] == 0 then
      -- views: 1-4 the partner's, 5-7 the enemy's
      local v = c[4]
      if v >= 5 then n[4] = v - 4 elseif v >= 1 then n[4] = math.min(v + 4, 7) end
    elseif op == 6 and c[2] == 0 then
      -- given with y and z negated; it faces the other way
      local x, y, z = place(c[4], -c[5], -c[6])
      n[4], n[5], n[6] = round(x), round(-y), round(-z)
      n[8] = (c[8] + 2048) & 4095
    end
    out[i] = n
  end
  return out
end

local function is_load(c) return (c[1] == 3 or c[1] == 4 or c[1] == 6) and c[2] == 1 end

-- A mirrored attack -> what it loads, what plays until it looks at the
-- enemy, and from there on.
local function split(list)
  local loads, cast, impact = {}, {}, {}
  local into = cast
  for _, c in ipairs(list) do
    if c[1] == 5 and c[3] == 0 and c[4] == 5 then into = impact end
    if is_load(c) then loads[#loads + 1] = c else into[#into + 1] = c end
  end
  assert(#impact > 0, "an attack that never looks at its target")
  return loads, cast, impact
end

local function join(...)
  local out = {}
  for _, l in ipairs({ ... }) do
    for _, c in ipairs(l) do out[#out + 1] = c end
  end
  return out
end

-- The end of an attack with `n` hits of sprite effect `effect` (the
-- technique's own unless given).
local function hits(n, gap, effect)
  local out = { { 5, 0, 0, 5 }, { 2, 2, 0 }, { 11, 10 } }
  for k = 1, n do
    out[#out + 1] = { 3, 0, 2, 0, 0, 32767 }
    out[#out + 1] = { 10, k == n and 99 or 98, 0 }
    out[#out + 1] = { 3, 0, effect or 9999, 0, 0, 32767 }
    out[#out + 1] = { 1, k == n and 0 or 5 }
    out[#out + 1] = { 11, k == n and 100 or gap }
  end
  return join(out, { { 2, 1, 0 }, { 5, 0, 0, 0 }, { 2, 0, 0, 1 }, { 4, 0, 0, 15, 15 } })
end

local OWN = { { 3, 1, 9999 }, { 3, 1, 2 }, { 4, 1, 56 } }
local OWN_STAGE = { { 4, 0, 56, 15, 15 } }

-- The pose a magic technique is cast in: the fighter alone, its entrance
-- (motion 12) and a glow.
local CAST_LOADS = { { 3, 1, 46 } }
local CAST = { { 5, 60, 0, 3 }, { 11, 30 }, { 2, 2, 4 }, { 11, 30 }, { 2, 0, 0, 12 }, { 10, 39, 0 }, { 11, 45 },
  { 3, 0, 46, 0, 0, 32767 }, { 10, 26, 0 }, { 11, 60 }, { 2, 1, 4 } }

-- A signature's opening: the stage goes dark around the fighter.
local OPEN_LOADS = { { 4, 1, 55 }, { 3, 1, 1009 } }
local OPEN = { { 2, 2, 4 }, { 5, 0, 0, 1 }, { 11, 20 }, { 3, 0, 1020, 0, 0, -1 }, { 11, 10 }, { 3, 0, 1009, 0, 0, 32767 },
  { 4, 0, 55, 1, 1 }, { 10, 28, 0 }, { 10, 89, 0 }, { 11, 60 }, { 2, 1, 4 }, { 5, 0, 0, 0 } }

-- The enemy's magic script with the technique's own effect and stage in
-- place of the one it was made for.
local function own_effects(list, effect, stage)
  local out = {}
  for i, c in ipairs(list) do
    local n = table.move(c, 1, #c, 1, {})
    if c[1] == 3 and c[3] == effect then n[3] = 9999 end
    if c[1] == 4 and c[3] == stage then n[3] = 56 end
    out[i] = n
  end
  return out
end

-- A partner's scripts (index from 1: script + 1; false = absent) from the
-- enemy's and a partner's of the game (`template`), which lends the ones
-- that don't depend on the model. `f`, the form: magic is { effect, stage } of
-- the enemy's magic technique, when it has one; hit_effect the enemy's hit, for
-- a signature with more hits than the enemy's attack.
function M.partner(enemy, template, place, f)
  local magic = f.magic
  local out = {}
  for i = 1, math.max(#enemy, #template) do out[i] = false end
  for s = 0, 4 do out[s + 1] = enemy[s + 1] end
  local attack = M.mirror(M.parse(assert(enemy[6], "an enemy without an attack")), place)
  local loads, cast, impact = split(attack)
  local function put(s, ...) out[s + 1] = M.build(join(...)) end

  put(5, attack)
  put(6, loads, OWN, OWN_STAGE, cast, hits(1))
  put(7, loads, OWN, OWN_STAGE, cast, hits(2, 60))
  put(8, loads, OWN, OWN_STAGE, cast, hits(3, 40))
  if magic and enemy[10] then
    local spell = own_effects(M.mirror(M.parse(enemy[10]), place), magic[1], magic[2])
    local l, c = split(spell)
    put(9, l, OWN, c, hits(1))
    put(13, l, OWN, c, hits(3, 20))
  else
    put(9, OWN, CAST_LOADS, OWN_STAGE, CAST, hits(1))
    put(13, OWN, CAST_LOADS, OWN_STAGE, CAST, hits(3, 20))
  end
  local finish = f.hit_effect and hits(f.hits, 40, f.hit_effect) or impact
  put(11, loads, OPEN_LOADS, OPEN, cast, finish, { { 10, 91, 0 }, { 4, 0, 0, 15, 15 }, { 11, 60 } })
  for _, s in ipairs({ 10, 14, 15, 16, 17 }) do out[s + 1] = assert(template[s + 1], "the template has no script " .. s) end
  return out
end

return M
