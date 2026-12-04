-- Save states and the mod's data in RAM.
--
-- A save state holds the game's code as it was patched, and the moved tables
-- where they were, by the version of the mod that made it; the hooks and every
-- piece of code loaded from the disc from then on are this version's. When a
-- version moves things (0.29.0 moved nearly every table), playing on with an
-- older state mixes the two, and worse, what lies in this version's places
-- gets saved with the game: the flags of raised Digimon and the item bank's
-- counts were read from the old version's tables (Digimon on the chart nobody
-- raised, a bank full of DV items), and every load of that save brought them
-- back. So a state is refused when the executable in RAM isn't patched the
-- way this version patches it (dwrc.on_state, Re:Compiled 1.13), and data
-- that can't be right is cleared.

local R = require("lib.release")
local tables = require("lib.tables")

local M = {}

-- Set by main.lua: the executable's patched words (address -> word), and
-- words of it nobody changes, to tell whether it is in RAM at all.
M.patched = {}
M.anchor = {}
-- item -> true, for the items past 127 that exist (lib/items.lua)
M.is_item = function() return true end
M.FREE = 205                         -- from here to the tables' end: other mods' items (lib/items.lua)
-- What a state made before this version lacks (main.lua: skeletons): whether
-- something is missing, looked at every frame (programs before 1.13 have no
-- on_state), and what writes it.
M.lacks = function() return false end
M.restore = function() end

local TOLERATED = 4 -- words another mod may have changed

-- Whether the executable is in RAM, and patched by this version.
local function ours(ctx)
  for a, w in pairs(M.anchor) do if ctx:read32(a) ~= w then return nil end end
  local other = 0
  for a, w in pairs(M.patched) do
    if ctx:read32(a) ~= w then other = other + 1 end
    if other > TOLERATED then return false end
  end
  return true
end

local function partner_raised(ctx)
  local t = ctx:read32(R.partner_entity)
  if t < 180 or t >= tables.CAPACITY then return false end
  ctx:write8(tables.RAISED + t - 180, 1)
  return true
end

-- Bytes that can't be what they should: a flag is 0 or 1, a count at most 99
-- and of an item there is. Of the flags only the partner's can be known.
local wait                           -- frames until the loaded save's partner is there
function M.heal(ctx, loading)
  for _, b in ipairs({ string.byte(ctx:read_bytes(tables.RAISED, tables.CAPACITY - 180), 1, -1) }) do
    if b > 1 then
      ctx:write_bytes(tables.RAISED, string.rep("\0", tables.CAPACITY - 180))
      dwrc.log("the raised Digimon's flags weren't flags: cleared")
      if loading then wait = 900 else partner_raised(ctx) end
      break
    end
  end
  -- Numbers M.FREE.. are other mods' items (DW1 Secret Combat Shop's Super MP
  -- is 207): theirs count too, and while their mod isn't running (no function
  -- in ITEM_FUNCTIONS) only they are taken out, as they couldn't be used.
  local bank = { string.byte(ctx:read_bytes(tables.BANK, 128), 1, -1) }
  for i, n in ipairs(bank) do
    local item = 127 + i
    if n > 99 or (n > 0 and not M.is_item(item) and not (item >= M.FREE and item < tables.ITEMS)) then
      ctx:write_bytes(tables.BANK, string.rep("\0", 128))
      dwrc.log("the item bank's counts of DV items weren't counts: cleared")
      return
    end
  end
  for item = M.FREE, tables.ITEMS - 1 do
    local n = bank[item - 127]
    if n > 0 and ctx:read32(tables.entry("ITEM_FUNCTIONS", item)) == 0 then
      ctx:write8(tables.BANK + item - 128, 0)
      dwrc.log(string.format("the item bank held %d of item %d, another mod's, which isn't running: taken out", n, item))
    end
  end
end

function M.install()
  if dwrc.on_state then
    dwrc.on_state(function(ctx)
      local o = ours(ctx)
      if o == false then return "This state is from another version of Expanded Roster: load your memory card save instead" end
      wait = nil
      if o then M.heal(ctx) end
    end)
  end
  dwrc.on_save(function(ctx, info)
    if info.event == "loaded" then
      wait = nil
      if ours(ctx) then M.heal(ctx, true) end
    end
  end)
  dwrc.on_frame(function(ctx)
    if M.lacks(ctx) and ours(ctx) then M.restore(ctx) end
    if not wait then return end
    wait = wait - 1
    if wait <= 0 then
      wait = nil
      if ours(ctx) then partner_raised(ctx) end
    end
  end)
end

return M
