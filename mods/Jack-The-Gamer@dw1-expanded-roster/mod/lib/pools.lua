-- The new DV items among the game's own prizes (Numemon's and Sukamon's only
-- in the treasure hunt). A map script gives an item with GIVE_ITEM and names
-- it through PStat 110 ("I got a {item}!"): while one
-- of the scripts below is the active one, giveItem and that PStat are turned
-- to another item of the same pool. Which one depends on the day, hour and
-- money, so a "too many items, throw one away" gives the same one again.
-- (The Arena's prizes are lib/cups.lua's; the merit shop lists the Champions'
-- items, lib/items.lua.)

local R = require("lib.release")
local script = require("lib.script")

local M = {}

local I = R.items

-- env: {types, items} as lib/cups.lua's; themes: its themes by key
function M.install(env, themes)
  local function of(lo, hi, test)
    local out = {}
    for t, d in pairs(env.types) do
      if (t >= 180 or (env.items.BASE[t] and not test)) and d.stage >= lo and d.stage <= hi and (not test or test(t, d)) then
        local item = env.items.item_for(t)
        if item then out[#out + 1] = item end
      end
    end
    table.sort(out)
    return out
  end
  local function plus(list, more)
    local out = { table.unpack(list) }
    for _, x in ipairs(more) do out[#out + 1] = x end
    return out
  end
  local function cold(t, d)
    for _, s in ipairs(d.specials) do if s == 4 then return true end end
    return themes.sea[t] or themes.beast[t]
  end
  -- Drimogemon's treasure hunt (scripts 169, 205): 73, 82, 90 its DV items, and
  -- every other Super Recovery Floppy (3) is one too; the three days' plan
  -- (trigger 178) finds Champions' items, the ten days' one Ultimates' as well.
  local regular = plus({ 73, 82, 90 }, of(4, 4))
  local special = plus(regular, of(5, 5))
  -- Penguinmon's curling (script 206, 85) and MetalMamemon's (103..106)
  local penguin, mamemon = plus({ 85 }, of(4, 4, cold)), plus({ 103, 104, 105, 106 }, of(5, 5, function(t) return themes.machine[t] end))

  local function trigger(ctx, t)
    return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
  end
  local function swap(ctx, item)
    local s = ctx:read16(R.script.active_map_script)
    if s ~= 169 and s ~= 205 and s ~= 206 then return nil end
    local roll = ctx:read16(R.day) * 31 + ctx:read8(R.year) * 17 + ctx:read16(R.hour) * 7 + ctx:read32(I.money) // 10 + item
    local pool
    if s == 206 then
      pool = item == 85 and penguin or (item >= 103 and item <= 106 and mamemon) or nil
    elseif item == 73 or item == 82 or item == 90 then
      pool = trigger(ctx, 178) and regular or special
    elseif item == 3 and roll % 2 == 0 then
      pool = trigger(ctx, 178) and regular or special
      roll = roll // 2
    end
    return pool and pool[roll % #pool + 1]
  end
  dwrc.on_exec(I.give[1], function(ctx)
    local to = swap(ctx, ctx:reg("a0") & 0xFF)
    if to then ctx:set_reg("a0", to) end
    return false
  end)
  script.on_write_pstat(function(ctx, p, v)
    if p == 110 then return swap(ctx, v) end
  end)
end

return M
