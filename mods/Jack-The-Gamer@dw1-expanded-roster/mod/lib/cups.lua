-- File City's Arena: new cups, and the new Digimon in the game's own.
--
-- The game has 23 cups (0..22); a cup's number has six bits on the schedule,
-- so 23.. are free. Names as in dw_decomp (tournament.c, dget.c, std_setup.c):
-- * TOURNAMENT_SCHEDULE: six cups a day for 30 days, 0xFF ends a day: the new
--   cups go into the free places. TOURNAMENT_NAMES and TOURNAMENT_GRADES (the
--   schedule's letters) move with room for 64 (lib/tables.lua).
-- * A cup's data sits in the registration script: getCupDataJumpTable(10, cup)
--   and getCupDataJumpTableEntry(table, n): its text, requirements, the
--   Digimon it's too easy for, the ones allowed, its opponents. For a new cup
--   both answer with the mod's own piece of memory.
-- * isTournamentEnabled, tournamentCheckEligible and tournamentCheckFair (the
--   schedule's overlay, DGET_REL.BIN) are answered for new cups, and for the
--   game's own when the partner is a new Digimon (their lists name types).
-- * STD_tournamentMain(cup, opponents): the cup's number picks the title
--   picture and the opponents' base stats: a new cup passes for Grade S (4),
--   whose picture's name and stats are replaced in the overlay, and gets
--   opponents of its own.
-- * After the tournament the game sets trigger 15 + cup for a win: skipped for
--   the new ones, whose numbers would reach other triggers.
-- * Prizes are script: section 51 of script 214 picks one by PStat 3. A new
--   cup's winner (and a theme cup's, whose prize may now be a new DV item) is
--   answered with a JUMP_TO_FILE into this file's own script.

local R = require("lib.release")
local tables = require("lib.tables")
local script = require("lib.script")
local text = require("lib.text")
local files = require("lib.files")
local title = require("lib.title")

local M = {}

local C = R.cup
local FIRST = 23
local MEGA_FACTOR = 28 -- a Mega opponent's stats: x2.8 (over 10), an Ultimate's x2.5

-- Who belongs to which theme (by name, the game's own too).
local THEMES = {
  { key = "dragon", name = "Dragon", grade = "d", low = "g", grade2 = "D", colour = { 230, 60, 40 }, members = { "Airdramon", "Greymon", "Tyrannomon", "Monochromon", "Seadramon", "Growlmon", "Veedramon", "ExVeemon", "Deltamon", "DarkTyrannomon", "Megadramon", "MetalGreymon", "SkullGreymon", "WarGrowlmon", "Paildramon", "AeroVeedramon", "MasterTyrannomon", "MetalTyrannomon", "Ex-Tyrannomon", "BlackWarGreymon", "AncientGreymon", "Gallantmon", "Imperialdramon", "Machinedramon" } },
  { key = "beast", name = "Beast", grade = "b", low = "a", grade2 = "B", colour = { 200, 140, 60 }, members = { "Garurumon", "Leomon", "Centarumon", "Unimon", "Mojyamon", "Frigimon", "Drimogemon", "Kyubimon", "Gatomon", "Ikkakumon", "Monzaemon", "Etemon", "WereGarurumon", "Mammothmon", "WaruMonzaemon", "Zudomon", "MetalGarurumon", "SaberLeomon", "SkullMammothmon", "KingEtemon", "MetalEtemon" } },
  { key = "holy", name = "Holy", grade = "h", low = "o", grade2 = "H", colour = { 250, 214, 80 }, members = { "Angemon", "Birdramon", "Kokatorimon", "Unimon", "Gatomon", "Starmon", "Piximon", "MagnaAngemon", "Angewomon", "Garudamon", "Taomon", "AeroVeedramon", "Seraphimon", "Phoenixmon", "Sakuyamon", "Gallantmon", "Rosemon" } },
  { key = "dark", name = "Dark", grade = "k", low = "n", grade2 = "K", colour = { 150, 70, 210 }, members = { "Devimon", "Bakemon", "Ogremon", "Wizardmon", "Raremon", "DarkTyrannomon", "Chrysalimon", "SkullGreymon", "Digitamamon", "Vademon", "LadyDevimon", "Mummymon", "Kimeramon", "WaruMonzaemon", "WaruSeadramon", "Infermon", "BlackSeraphimon", "Pharaohmon", "Armageddemon", "SkullMammothmon", "BlackWarGreymon" } },
  { key = "machine", name = "Machine", grade = "c", low = "e", grade2 = "C", colour = { 150, 170, 200 }, members = { "Clockmon", "Tankmon", "PlatinumSukamon", "Golemon", "Andromon", "Giromon", "Mamemon", "MetalMamemon", "MetalGreymon", "Megadramon", "MetalTyrannomon", "WarGrowlmon", "Paildramon", "HiAndromon", "Machinedramon", "MetalGarurumon", "MetalEtemon", "MetalSeadramon" } },
  { key = "sea", name = "Deep Sea", grade = "s", low = "w", grade2 = "S", colour = { 60, 150, 230 }, members = { "Seadramon", "Shellmon", "Coelamon", "Ikkakumon", "Tortomon", "Whamon", "MegaSeadramon", "Zudomon", "WaruSeadramon", "Plesiomon", "MetalSeadramon" } },
  { key = "jungle", name = "Jungle", grade = "p", low = "v", grade2 = "J", colour = { 70, 190, 80 }, members = { "Kabuterimon", "Kuwagamon", "Vegiemon", "Togemon", "Woodmon", "MegaKabuterimon", "Okuwamon", "Cherrymon", "Lillymon", "H-Kabuterimon", "HerculesKabuterimon", "GranKuwagamon", "Rosemon" } },
}

-- The cups: 23 Grade M, 24..30 the Mega cups, 31..37 the Ultimate cups.
-- `needs`: the trigger for the cup won before (18 Grade A, 19 Grade S).
M.cups = {}
M.cups[FIRST] = { id = FIRST, name = "Grade M", grade = "m", grade2 = "\x82\x6C", stage = 6, from = 6, needs = 19, base = 350, bits = 20000, second = { 5000, 12 },
  days = { 6, 10, 12, 15, 18, 20, 24, 30 }, title = { "GRADE", "MEGA", "THE STRONGEST OF FILE ISLAND", { 240, 70, 200 } },
  text = "- Grade M -|Contest for|Mega Digimon||Single match, three rounds|eight contestants.|Must be Grade S winner." }
local MEGA_DAYS = { { 2, 18 }, { 4, 20 }, { 6, 22 }, { 8, 24 }, { 10, 26 }, { 12, 28 }, { 15, 30 } }
local ULTIMATE_DAYS = { { 1, 16 }, { 3, 18 }, { 5, 20 }, { 9, 24 }, { 11, 25 }, { 13, 27 }, { 14, 30 } }
for i, t in ipairs(THEMES) do
  local upper = t.name:upper()
  M.cups[FIRST + i] = { id = FIRST + i, name = "Mega " .. t.name .. " Cup", grade = t.grade, grade2 = "\x82\x6C" .. t.grade2, theme = t, stage = 6, from = 5, needs = 19, base = 330,
    bits = 15000, second = { 4000, 12 }, days = MEGA_DAYS[i], title = { "MEGA", upper, "COME TOGETHER " .. upper .. " DIGIMON", t.colour },
    text = "- Mega " .. t.name .. " Cup -|Contest for Ultimate and|Mega Digimon of one kind||Single match, three rounds|eight contestants. Must be|a Digimon of the " .. t.name:lower() .. " kind." }
  M.cups[FIRST + 7 + i] = { id = FIRST + 7 + i, name = t.name .. " Cup", grade = t.low, grade2 = "\x82\x74" .. t.grade2, theme = t, stage = 5, from = 4, needs = 18, base = 220,
    bits = 10000, second = { 3000, 11 }, days = ULTIMATE_DAYS[i], title = { "ULTIMATE", upper, "COME TOGETHER " .. upper .. " DIGIMON", t.colour },
    text = "- " .. t.name .. " Cup -|Contest for Champion and|Ultimate Digimon of a kind||Single match, three rounds|eight contestants. Must be|a Digimon of the " .. t.name:lower() .. " kind." }
end

-- The game's theme cups: {bits, its own prize, specialty or a list of new names}.
-- Specialties: 0 Fire, 1 Battle, 2 Air, 3 Earth, 4 Ice, 5 Mech, 6 Filth.
local THEME_CUPS = {
  [11] = { 8000, 72, 0 }, [12] = { 8000, 79, 1 }, [13] = { 8000, 86, 2 }, [14] = { 8000, 92, 4 }, [15] = { 8000, 89, 3 }, [16] = { 8000, 101, 5 }, [17] = { 8000, 98, 6 },
  [18] = { 5000, 71, { "Guilmon", "Growlmon", "WarGrowlmon", "Deltamon", "DarkTyrannomon", "MasterTyrannomon", "MetalTyrannomon", "Ex-Tyrannomon", "Veedramon", "ExVeemon", "AncientGreymon", "BlackWarGreymon", "ToyAgumon" } },
  [19] = { 5000, 81, { "Tsukaimon", "DemiDevimon", "ExVeemon", "AeroVeedramon", "Paildramon", "Garudamon", "MagnaAngemon", "Angewomon", "LadyDevimon", "Seraphimon", "BlackSeraphimon", "Imperialdramon", "Lillymon", "Kimeramon", "MegaKabuterimon", "Okuwamon", "GranKuwagamon", "Tentomon" } },
  [20] = { 5000, 76, { "Renamon", "Kyubimon", "Gomamon", "Ikkakumon", "Zudomon", "Gatomon", "WereGarurumon", "MetalGarurumon", "SaberLeomon", "Mammothmon", "SkullMammothmon", "WaruMonzaemon", "KingEtemon", "MetalEtemon", "Tortomon" } },
  [21] = { 5000, 78, { "Goburimon", "Wizardmon", "Starmon", "Gatomon", "MagnaAngemon", "Angewomon", "LadyDevimon", "Taomon", "Sakuyamon", "WereGarurumon", "Mummymon", "Pharaohmon", "Gallantmon", "Rosemon", "Lillymon", "Seraphimon", "BlackSeraphimon", "KingEtemon", "MetalEtemon", "HiAndromon" } },
}
local INSECTS = { "Tentomon", "MegaKabuterimon", "Okuwamon", "GranKuwagamon", "Infermon", "Chrysalimon" }
-- for the game's own cups, a new Digimon passes for one of its stage
local STAND_IN = { [3] = 3, [4] = 5, [5] = 12, [6] = 12 } -- Agumon, Greymon, MetalGreymon

-- sections of the prize scripts: 100 + cup (first), 200 + cup (second)
local ME, PLAYER, R110 = 5, 253, 110

local roster, items                 -- set by prepare

-- env: {types = {type -> {name, stage, specials}} (partners and new), items}
function M.prepare(env)
  roster, items = env.types, env.items
  for _, t in ipairs(THEMES) do
    t.set = {}
    local names = {}
    for _, n in ipairs(t.members) do names[n] = true end
    for ty, d in pairs(roster) do if names[d.name] then t.set[ty] = true end end
  end
  for _, c in pairs(THEME_CUPS) do
    c.set = {}
    local names = {}
    if type(c[3]) == "table" then for _, n in ipairs(c[3]) do names[n] = true end end
    for ty, d in pairs(roster) do
      if ty >= 180 then
        if names[d.name] then c.set[ty] = true end
        if type(c[3]) == "number" then for _, s in ipairs(d.specials) do if s == c[3] then c.set[ty] = true end end end
      end
    end
  end
  M.themes = {}
  for _, t in ipairs(THEMES) do M.themes[t.key] = t.set end
  M.insects = {}
  for ty, d in pairs(roster) do for _, n in ipairs(INSECTS) do if d.name == n and ty >= 180 then M.insects[ty] = true end end end
end

-- The DV items of a set of types at a stage (sorted; not Numemon's and
-- Sukamon's, which are no prizes).
local function item_pool(set, lo, hi)
  local out = {}
  for ty, d in pairs(roster) do
    if d.stage >= lo and d.stage <= hi and (not set or set[ty]) then
      local item = items.item_for(ty)
      if item and not items.BASE[ty] then out[#out + 1] = item end
    end
  end
  table.sort(out)
  return out
end

-- --- the prizes' script --------------------------------------------------------
local function give_one(s, item)
  local ok = s:fresh()
  s:give(item, 1)
  s:unless_go(script.trigger(0, true), ok)
  s:say(ME, "You got too much stuff."):on(3):routine(0):routine(13):give(item, 1)
  s:label(ok):set(R110, item)
end
local function give_any(s, pool, after)
  if #pool == 1 then
    give_one(s, pool[1])
    return s:jump(after)
  end
  local targets = {}
  for _ = 1, #pool do targets[#targets + 1] = s:fresh() end
  s:random(R110, #pool - 1):switch(R110, targets)
  for i, item in ipairs(pool) do
    s:label(targets[i])
    give_one(s, item)
    s:jump(after)
  end
end

local function prize_scripts(lba)
  local where = {}                  -- cup -> {first = {id, section}, second = ...}
  local s, n, batch
  local function open() s, n, batch = script.new(), 0, {} end
  local function close()
    if n == 0 then return end
    s:label("got"):op(0x1B, 255):show("Victory Prize :|   {c:6}{item:110}{c:1}!"):file(204, 51)
    s:label("got2"):op(0x1B, 255):show("Second Place Prize :|   {c:6}{item:110}{c:1}!"):done()
    local id = script.add(lba, s)
    for _, b in ipairs(batch) do where[b[1]] = where[b[1]] or {}; where[b[1]][b[2]] = { id, b[3] } end
    open()
  end
  open()
  local function first(cup, bits, pool)
    s:section(100 + cup):off(37):money(bits):op(0x1B, 255):show("Victory Reward :|   " .. bits .. " bits!")
    give_any(s, pool, "got")
    batch[#batch + 1] = { cup, "first", 100 + cup }
    n = n + 1
    if s.size > 11000 then close() end
  end
  local any_mega = item_pool(nil, 6, 6)
  for id, c in pairs(M.cups) do
    local pool = c.theme and item_pool(c.theme.set, c.stage, c.stage) or any_mega
    if c.stage == 5 then pool = item_pool(c.theme.set, 4, 5) end
    if #pool == 0 then pool = any_mega end
    if #pool > 0 then
      s:section(200 + id):off(37):money(c.second[1]):op(0x1B, 255):show("Second Place Reward :|   " .. c.second[1] .. " bits!")
      give_one(s, c.second[2])
      s:jump("got2")
      batch[#batch + 1] = { id, "second", 200 + id }
      first(id, c.bits, pool)
    end
  end
  for id, c in pairs(THEME_CUPS) do
    local pool = { c[2] }
    for _, item in ipairs(item_pool(c.set, 4, 5)) do pool[#pool + 1] = item end
    if #pool > 1 then first(id, c[1], pool) end
  end
  close()
  return where
end

-- --- in the game ------------------------------------------------------------------
local function partner(ctx) return ctx:read32(R.partner_entity) & 0xFF end
local function stage_of(t) return roster[t] and roster[t].stage or 0 end
local function trigger(ctx, t)
  return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
end
local function pstat(ctx, p) return ctx:read8(ctx:read32(R.trigger_base_ptr) + 345 + p) end

-- Whether entry n (2 the Digimon it's too easy for, 3 the ones allowed) of one
-- of the game's cups lists type t, read from the script in RAM.
local function listed(ctx, id, n, t)
  local base = ctx:read32(R.script.map_ptr)
  local at = script.find(ctx, base, 10)
  if not at or not t then return false end
  at = base + ctx:read16(at + id * 4 + 2)
  at = base + ctx:read16(at + n * 4 + 2) + 2
  for k = 0, 120 do
    local v = ctx:read8(at + k)
    if v >= 0xFE then return false end
    if v == t then return true end
  end
  return false
end

local function eligible(ctx, c)
  local t = partner(ctx)
  local s = stage_of(t)
  if s < c.from or s > c.stage then return false end
  return not c.theme or c.theme.set[t] or false
end

-- Seven opponents: the cup's own kind and stage first, then its kind a stage
-- below, then anybody of its stage; none twice, not the partner's type.
local function opponents(ctx, c)
  local mine, out, taken = partner(ctx), {}, {}
  local function add(test)
    local list = {}
    for t, d in pairs(roster) do
      if not taken[t] and t ~= mine and d.fights and test(t, d) then list[#list + 1] = t end
    end
    table.sort(list)
    while #list > 0 and #out < 7 do
      local t = table.remove(list, math.random(#list))
      out[#out + 1], taken[t] = t, true
    end
  end
  local kind = c.theme and c.theme.set
  add(function(t, d) return d.stage == c.stage and (not kind or kind[t]) end)
  if kind then
    add(function(t, d) return d.stage == c.stage - 1 and kind[t] end)
    add(function(_, d) return d.stage == c.stage end)
  end
  for i = #out, 2, -1 do
    local j = math.random(i)
    out[i], out[j] = out[j], out[i]
  end
  return out
end

-- Tables written at InitHeap3 (lib/tables.lua): names, letters, schedule.
function M.setup(ctx)
  local at = tables.CUP_TEXT
  local function str(s, raw)
    if R.names and not raw then s = text.fullwidth(s) end
    local a = at
    ctx:write_bytes(a, s .. "\0\0")
    at = (at + #s + 2 + 3) & ~3
    assert(at <= tables.CUP_TEXT + tables.CUP_TEXT_SIZE, "no more room for cup names")
    return a
  end
  local ids = {}
  for id in pairs(M.cups) do ids[#ids + 1] = id end
  table.sort(ids)
  local schedule = tables.by_name.TOURNAMENT_SCHEDULE.new
  for _, id in ipairs(ids) do
    local c = M.cups[id]
    ctx:write32(tables.by_name.TOURNAMENT_NAMES.new + 4 * id, str(c.name))
    local g = c.grade
    if R.names then -- two full-width letters, "M" + the theme's or "U" + the theme's
      g = c.grade2:sub(1, 2)
      local rest = c.grade2:sub(3)
      if rest ~= "" then g = g .. text.fullwidth(rest) end
    end
    ctx:write32(tables.by_name.TOURNAMENT_GRADES.new + 4 * id, str(g, true))
    for _, day in ipairs(c.days) do
      local row = schedule + (day - 1) * 6
      for k = 0, 5 do
        if ctx:read8(row + k) == 0xFF then
          ctx:write8(row + k, id)
          break
        end
      end
    end
  end
end

function M.check(word)
  for _, c in ipairs(C.words) do
    if word(c[1], c[2]) ~= c[3] then return false, string.format("%s %08X: %08X, not %08X", c[1], c[2], word(c[1], c[2]), c[3]) end
  end
  return true
end

function M.install(lba)
  local prizes = prize_scripts(lba)
  for id, c in pairs(M.cups) do
    files.add("CUP" .. id .. ".TIM", title.tim(table.unpack(c.title)))
  end

  -- A new cup's data: {table (its address is all that matters), requirements,
  -- an empty list, the opponents' "anybody", then its text}.
  local room = script.stub(R.names and 560 or 320)
  local path = script.stub(32)
  local stub = script.stub(8)
  dwrc.on_exec(C.jump_table, function(ctx)
    local c = M.cups[ctx:reg("a1") & 0xFF]
    if not c then return false end
    ctx:write_bytes(room, "\0\0\0\0\0\0\xFE\xFE\0\0\0\xFE\xFE\0\0\0" .. "\x1A\0" .. script.text(c.text))
    ctx:ret(room)
    return true
  end)
  dwrc.on_exec(C.jump_table_entry, function(ctx)
    if ctx:reg("a0") ~= room then return false end
    local n = ctx:reg("a1") & 0xFF
    ctx:ret(n == 0 and room + 16 or room + 4 - (n == 1 and 4 or 0))
    return true
  end)

  -- hooks in the schedule's overlay (DGET_REL.BIN) and the stadium's: only
  -- while their code is there
  local function overlay(at, word, f)
    dwrc.on_exec(at, function(ctx)
      if ctx:read32(at) ~= word then return false end
      return f(ctx) or false
    end)
  end
  -- The American schedule's letters follow each other, in cells of 12 pixels:
  -- capitals are that wide, small letters and digits 8. While the schedule is
  -- drawn (routine 18, its lines at y 120.., no cup chosen yet) they get 12. (ASCII
  -- digits are the pad's buttons to the American font.)
  if C.letters then
    local L = C.letters
    dwrc.on_exec(L.at, function(ctx)
      local y = ctx:reg(L.y)
      if ctx:reg(L.width) == 8 and y >= 120 and y < 192 and ctx:read8(L.instruction) == 0x64 and ctx:read8(L.param) == 18 and pstat(ctx, 3) == 0xFF then
        ctx:set_reg(L.width, 12)
      end
      return false
    end)
  end

  local function answer(ctx, v) ctx:ret(v and 1 or 0) return true end
  overlay(C.enabled[1], C.enabled[2], function(ctx)
    local c = M.cups[ctx:reg("a0") & 0xFF]
    if c then return answer(ctx, trigger(ctx, c.needs)) end
  end)
  overlay(C.eligible[1], C.eligible[2], function(ctx)
    local id = ctx:reg("a0") & 0xFF
    local c, t = M.cups[id], partner(ctx)
    if c then return answer(ctx, eligible(ctx, c)) end
    if t < 180 then return false end
    if id >= 6 and id <= 9 then return answer(ctx, false) end -- the Version Cups
    if id == 10 then return answer(ctx, stage_of(t) >= 3) end -- "not versions one - four"
    if THEME_CUPS[id] then return answer(ctx, THEME_CUPS[id].set[t]) end
    return answer(ctx, listed(ctx, id, 3, STAND_IN[stage_of(t)])) -- a grade cup
  end)
  overlay(C.fair[1], C.fair[2], function(ctx)
    local id, t = ctx:reg("a0") & 0xFF, partner(ctx)
    if M.cups[id] then return answer(ctx, false) end
    if t >= 180 then return answer(ctx, listed(ctx, id, 2, STAND_IN[stage_of(t)])) end
  end)
  overlay(C.std_main[1], C.std_main[2], function(ctx)
    local arg = ctx:reg("a0")
    local id = ctx:read8(arg)
    local c = M.cups[id]
    if not c then return false end
    local list = opponents(ctx, c)
    for k = 1, 7 do ctx:write8(arg + k, list[(k - 1) % #list + 1]) end
    ctx:write8(arg, 4)
    ctx:write16(C.std_base_stats + 2 * 4, c.base)
    ctx:write_bytes(path, "\\STDDAT\\GRADE\\CUP" .. id .. ".TIM\0")
    ctx:write32(C.std_grades + 4 * 4, path)
    return false
  end)
  -- Megas a little stronger than Ultimates. STD_initializeOpponent gives an
  -- opponent the cup's base stats times its DIGIMON_DATA level's factor
  -- (Rookie x1, Champion x2, Ultimate x2.5 as 25 / 10; then +-30% at
  -- random, capped at 999 / 9999), and a Mega (level 6, which the patched
  -- code takes as level 5: R.mega_patches) gets the Ultimate's: x2.8 for
  -- it, in every cup (the game's, the new ones). Megas: this mod's stage 6,
  -- and the game's enemy MetalEtemon and Machinedramon (level 5).
  if C.mega then
    local G = C.mega
    local ENEMY_MEGAS = { [65] = true, [115] = true }
    overlay(G.at, G.word, function(ctx)
      local sp = ctx:reg("sp")
      local t = (G.type and ctx:reg(G.type) or ctx:read16(sp + G.type_at)) & 0xFFFF
      if stage_of(t) ~= 6 and not ENEMY_MEGAS[t] then return false end
      if G.mul then
        if ctx:reg(G.mul) == 25 then ctx:set_reg(G.mul, MEGA_FACTOR) end
      elseif ctx:read32(sp + G.mul_at) == 25 then
        ctx:write32(sp + G.mul_at, MEGA_FACTOR)
      end
      return false
    end)
  end
  -- Who wins the matches the player doesn't see (STD_setupParticipants):
  -- the first Digimon if random(100) is below STD_WIN_CHANCES[its level -
  -- 3][the other's level - 3], a 4 x 3 table whose fourth row is empty, so a
  -- Mega (level 6) always lost first and read the next row second. A match
  -- with a Mega takes WIN_CHANCES instead, the game's own steps carried on
  -- (one stage apart 80 / 20 or 85 / 15, two 95 / 5, three 98 / 2); one
  -- without keeps the game's answer.
  if C.win then
    local W = C.win
    local WIN_CHANCES = { -- [first][second], levels 3..6
      [3] = { [3] = 50, [4] = 20, [5] = 5, [6] = 2 },
      [4] = { [3] = 80, [4] = 50, [5] = 15, [6] = 5 },
      [5] = { [3] = 95, [4] = 85, [5] = 50, [6] = 15 },
      [6] = { [3] = 98, [4] = 95, [5] = 85, [6] = 50 },
    }
    for _, site in ipairs(W.sites) do
      local at, word, row = site[1], site[2], site[3]
      -- (the stadium's overlay shares its addresses with the battle's and Vs mode's)
      overlay(at, word, function(ctx)
        if ctx:read32(at + 4) ~= 0x90630000 or ctx:read32(at + 12) ~= 0x0043082A then return false end -- lbu v1, 0(v1); slt at, v0, v1
        local first = (ctx:reg(row) - W.table) // 3 + 3
        local second = (ctx:reg("v1") ~ 0x80000000) - 0x80000000 + 3 -- (signed)
        if (first ~= 6 and second ~= 6) or not WIN_CHANCES[first] or not WIN_CHANCES[first][second] then return false end
        ctx:set_reg("v1", WIN_CHANCES[first][second])
        ctx:set_pc(at + 8) -- past the table's load
        return true
      end)
    end
  end
  -- "won" is trigger 15 + cup: not for the new ones
  dwrc.on_exec(C.won.at, function(ctx)
    if ctx:reg(C.won.cup) & 0xFF < FIRST then return false end
    ctx:set_pc(C.won.skip)
    return true
  end)

  -- The Insect Cup's registration (script 102) asks for the game's insects
  -- by number: a new one passes for Kabuterimon (19) there.
  script.on_write_pstat(function(ctx, p, v)
    if p == 103 and M.insects[v] and ctx:read16(R.script.active_map_script) == 102 then return 19 end
  end)

  script.on_section(function(ctx, which, section)
    if which ~= 214 or section ~= 51 then return nil end
    local p = prizes[pstat(ctx, 3)]
    local won = pstat(ctx, 255)
    local to = p and (won == 3 and p.first or won == 2 and p.second) or nil
    if not to then return nil end
    ctx:write_bytes(stub, string.pack("<I1I1I2I2", 0x17, 0, to[1], to[2]))
    return stub
  end)
end

return M
