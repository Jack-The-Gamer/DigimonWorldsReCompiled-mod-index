-- The first partner of a new game: Jijimon's questions pick one of four
-- Rookies instead of Agumon or Gabumon.
--   Do you have a Digivice? Yes -> day or night? Day: Patamon, Night: Renamon
--                           No  -> friends? Yes: ToyAgumon, No: DemiDevimon
-- How the game does it (dw_decomp: newGameStateMachine, main): the second
-- answer of either branch writes PStat 254 (0 or 1, states 8/9 for both), and
-- main, after newGameScene, makes it type 3 or 0x11 in s0, then calls
-- initializePartner(s0) and setDigimonRaised(s0). The branch itself is kept
-- nowhere, so it is read while the questions are asked: the state machine
-- waits in state 1 with SCRIPT_NEXT_STATE_2 = the state after the box (6/7
-- around the day or night question, 10/11 around the friends one).
-- * Where s0 is set for both types (R.starter.at), it becomes the new type.
-- * initializePartner gives only Agumon and Gabumon a first technique
--   (Agumon slot 0, Spit Fire; Gabumon slot 2, Sonic Jab: each one's cheapest
--   technique that does damage, of its first specialty); right after it
--   returns the new partner gets the same: moves[0] (PartnerEntity +0x44) = its
--   slot's animation, and the technique learned (learnedMoves +0x58, as
--   learnMove sets it, twins included).
-- A starter whose Digimon wasn't built (Renamon without a Digimon World 2003
-- disc) leaves that answer's partner the game's own.

local R = require("lib.release")
local tables = require("lib.tables")

local M = {}

local S = R.starter
local P = R.para
local MOVES, LEARNED = 0x44, 0x58 -- PartnerEntity: stats.base.moves[4], learnedMoves[2]

-- the first answer -> {second answer 0, second answer 1}
M.PICKS = { yes = { "Patamon", "Renamon" }, no = { "ToyAgumon", "DemiDevimon" } }

-- word(addr): the executable's instruction there
function M.check(word)
  for i, w in ipairs(S.words) do
    local a = S.at + 4 * (i - 1)
    if word(a) ~= w then return false, string.format("%08X: %08X, not %08X", a, word(a), w) end
  end
  if word(S.after) ~= S.after_word then return false, string.format("%08X: %08X, not %08X", S.after, word(S.after), S.after_word) end
  return true
end

-- The technique a new partner of type t starts with: its cheapest one that
-- does damage, of its first specialty (else of any); its slot and number.
local function first_technique(ctx, t)
  local data = tables.entry("DIGIMON_DATA", t)
  local first = ctx:read8(data + P.special)
  local best, best_any
  for k = 0, 15 do
    local m = ctx:read8(data + P.moves + k)
    if m < 0x3A then
      local mv = tables.entry("MOVE_DATA", m)
      local power, mp, kind = ctx:read_s16(mv + 4), ctx:read8(mv + 6), ctx:read8(mv + 9)
      if power > 0 then
        if kind == first and (not best or mp < best[3]) then best = { k, m, mp } end
        if not best_any or mp < best_any[3] then best_any = { k, m, mp } end
      end
    end
  end
  best = best or best_any
  if best then return best[1], best[2] end
end

-- learnMove: Dynamite Kick and its twin 0x30, Horizontal Kick and its twin 0x39 set both
local function learn(ctx, m)
  local function set(bit)
    local at = R.partner_entity + LEARNED + 4 * (bit // 32)
    ctx:write32(at, ctx:read32(at) | (1 << (bit % 32)))
  end
  if m == 0x2C or m == 0x30 then set(0x2C); set(0x30)
  elseif m == 0x37 or m == 0x39 then set(0x37); set(0x39)
  else set(m) end
end

-- type_of(name): the type of that name, or nil
function M.install(type_of)
  local types = {}
  for path, names in pairs(M.PICKS) do
    types[path] = {}
    for i, name in ipairs(names) do
      types[path][i] = type_of(name)
      if not types[path][i] then dwrc.log("new game: no " .. name .. ", that answer's partner stays the game's own") end
    end
  end
  -- (watched always, not only from newGameScene on: a state made during the
  -- questions works too; nothing else waits on 6/7/10/11 before the next
  -- newGameScene starts over)
  local path, chosen = nil, nil
  dwrc.on_exec(R.new_game_scene, function()
    path, chosen = nil, nil
    return false
  end)
  dwrc.on_frame(function(ctx)
    local n = ctx:read16(S.next_state)
    if n == 6 or n == 7 then path = "yes" elseif n == 10 or n == 11 then path = "no" end
  end)
  dwrc.on_exec(S.at, function(ctx)
    local s0 = ctx:reg("s0")
    if s0 ~= 3 and s0 ~= 0x11 then return false end
    local t = types[path or "yes"][s0 == 0x11 and 2 or 1]
    if not t then return false end
    dwrc.log(string.format("new game: %s, %s -> type %d", path or "yes (not seen)", s0 == 0x11 and "second" or "first", t))
    ctx:set_reg("s0", t)
    chosen = t
    return false
  end)
  dwrc.on_exec(S.after, function(ctx)
    if not chosen or ctx:reg("s0") ~= chosen then return false end
    local k, m = first_technique(ctx, chosen)
    chosen = nil
    ctx:write8(R.partner_entity + MOVES, k and 0x2E + k or 0xFF)
    if m then learn(ctx, m) end
    return false
  end)
end

return M
