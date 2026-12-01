-- Offense training (TRN_REL.BIN: the Green Gym and map 78; TRN2_REL.BIN: map 107).
--
-- The partner strikes a post over and over: TRN_tickOffenseTraining and
-- TRN2_tickOffenseTraining look up {animation, ticks until it hits} by type in
-- a table of 67 entries (TRN_/TRN2_TRAINING_ANIM_IDS, two bytes each). A new
-- Digimon's number is past its end: the bytes there gave it any animation
-- and, when the ticks came out 0 or negative, a hit that never came, so the
-- training (which only ends after a hit) went on for ever: DemiDevimon's in
-- the Green Gym.
--
-- A new Digimon strikes with its donor's training motion, in whichever of its
-- technique slots that is (its technique list may have moved it), else with a
-- close technique's, with its donor's ticks. The table stays where it is: a
-- lookup of the animation is given a Digimon of the game's that strikes from
-- that slot, one of the ticks the donor. Nothing is kept in RAM. A state
-- saved in a training that was stuck has its counter past the ticks already
-- (the game only asks whether they are equal): the counter, in a0 by then,
-- is brought back to them, so the hit comes at once and the training goes on.
--
-- Every lookup, in both overlays and on both releases, is
--   sll v1, v0, 1; lui v0, hi; addiu v0, v0, lo; addu v0, v0, v1
-- and is found by its table (hooked at the addu: v1 is type * 2). The lb
-- after it says which it is: into a1 the animation, into v0 the ticks.

local R = require("lib.release")

local M = {}

local ENTRIES = 67
local SLL, ADDU = 0x00021840, 0x00431021
-- the table's first bytes, the same in both files on both releases
local HEAD = string.char(0x00, 0x00, 0x2E, 0x0A, 0x2E, 0x0A, 0x33, 0x0C, 0x2E, 0x14, 0x35, 0x14)
local OVERLAYS = { ["TRN_REL.BIN"] = 5, ["TRN2_REL.BIN"] = 3 } -- lookups in each

local entries                -- type -> {animation, ticks} (the game's)
local sites = {}             -- address of the addu -> {the addiu before it = true for the ticks, false for the animation}
local as_anim, as_ticks = {}, {} -- new type -> the game's type whose animation, whose ticks it takes

-- Called with every code file while the mod loads (main.lua).
function M.note_code(file, base, words, data)
  local expected = OVERLAYS[file]
  if not expected then return end
  local at, n = data:find(HEAD, 1, true), 0
  if at then
    local table_at = base + at - 1
    for i = 1, #words - 5 do
      local hi, lo = words[i + 1], words[i + 2]
      if words[i] == SLL and words[i + 3] == ADDU and hi >> 16 == 0x3C02 and lo >> 16 == 0x2442 then
        local low = lo & 0xFFFF
        local addr = ((hi & 0xFFFF) << 16) + (low >= 0x8000 and low - 0x10000 or low)
        local lb = words[i + 4] >> 21 == 0x402 and words[i + 4] or words[i + 5] -- lb rt, n(v0)
        local rt = lb >> 21 == 0x402 and (lb >> 16) & 31
        if (addr == table_at or addr == table_at + 1) and (rt == 5 or rt == 2) then
          local a = base + 4 * (i + 2)
          sites[a] = sites[a] or {}
          sites[a][lo] = rt == 2
          n = n + 1
        end
      end
    end
    if not entries then
      entries = {}
      for t = 0, ENTRIES - 1 do entries[t] = { data:byte(at + 2 * t, at + 2 * t + 1) } end
    end
  end
  if n ~= expected then dwrc.log(string.format("%s: %d of offense training's %d lookups found", file, n, expected)) end
end

-- The new Digimon's training motions. u8(addr): a byte of the executable;
-- alias(type): its model's changed motions ({animation = another animation,
-- or a table: a motion of its own}, nil for none).
function M.prepare(built, u8, alias)
  if not entries then return end
  local P = R.para
  for t, b in pairs(built) do
    local donor = entries[b.donor] and b.donor or 1
    local own = entries[donor]
    local a, tl = alias(t) or {}, b.techniques
    -- technique slot -> the donor slot whose motion it plays (those with a
    -- motion of their own left out) and its technique
    local motion, technique = {}, {}
    for k = 0, 15 do
      local x = a[0x2E + k]
      if (not tl or tl.motions[k + 1]) and type(x) ~= "table" then motion[k] = (x or 0x2E + k) - 0x2E end
      if tl and tl.moves then
        technique[k] = tl.moves[k + 1] or 0xFF
      else
        technique[k] = u8(R.tables.DIGIMON_DATA + (tl and tl.from or b.donor) * P.size + P.moves + k)
      end
    end
    local best, best_key
    for e = 1, ENTRIES - 1 do
      local k = entries[e][1] - 0x2E
      local tech = technique[k]
      if motion[k] and tech ~= 0xFF then
        local close = tech < 0x7A and u8(R.tables.MOVE_DATA + 16 * tech + 8) == 1 -- Move.range
        local key = (motion[k] == own[1] - 0x2E and 0 or close and 100000 or 200000) + 1000 * k
        if not best or key < best_key then best, best_key = e, key end
      end
    end
    as_anim[t], as_ticks[t] = best or donor, donor
  end
end

function M.install()
  for at, addius in pairs(sites) do
    dwrc.on_exec(at, function(ctx)
      -- (other overlays load at the same addresses)
      local ticks = addius[ctx:read32(at - 4)]
      if ticks == nil or ctx:read32(at) ~= ADDU then return false end
      local v = ctx:reg("v1")
      local to = v & 1 == 0 and (ticks and as_ticks or as_anim)[v >> 1]
      if not to then return false end
      ctx:set_reg("v1", 2 * to)
      if ticks then
        local n = ctx:reg("a0")
        if n > entries[to][2] and n < 0x8000 then ctx:set_reg("a0", entries[to][2]) end
      end
      return false
    end)
  end
end

return M
