-- The three new forms, made from the enemies' own data on the player's disc:
-- battle stats and resistances from the enemies' battle table, the signature
-- techniques from the techniques those enemies attack with (changed as a
-- form's `change` says).
--
-- DIGIMON_DATA (DigimonData[55]) ends with three entries that only hold
-- placeholders (its findDigimon searches the first 52): they become the
-- three forms, and the search goes to 55. The mod's techniques take the ones
-- no Digimon, enemy or code uses: 129 and 130 (unnamed, identical copies of
-- each other), 194 and 195 (Anti-Confuse and Erase Confuse, which nothing
-- learns; the code that knows their numbers only runs for healing techniques).

local bin = require("lib.bin")
local disc = require("lib.disc")
local R = require("lib.release")
local text = require("lib.text")

local M = {}

M.SIZE = 0x58
M.FIRST = 52
M.EXVEEMON = 0x103

-- enemy: the enemy fighter (battle table and model). template: the form
-- (DIGIMON_DATA index) whose growth, exp and knock-on fields it takes.
-- stats: what its five battle stats (attack, defense, spirit, wisdom, speed)
-- add up to, shared as the enemy's are, or the five themselves.
-- resist: what an element the enemy shrugs off / takes normally / is weak to
-- is worth. skills: basic attack (one of the forms' own, by power), then
-- five techniques and the levels they are learnt and kept at; the signature.
M.LIST = {
  { name = "Deltamon", id = 0x1D7, enemy = 0x8A, template = 16, card = 297,
    -- a slow, bulky magic attacker
    stats = { 5, 40, 40, 25, 0 }, resist = { 60, 20, 0 },
    -- Flame Lance, Ice Shower, Slow Down, Dark Fear, Magic Missile
    basic = 17, skills = { 138, 150, 207, 165, 160 }, levels = { 5, 15, 25, 35, 50, 60 }, known = { 20, 30, 50, 70, 90 },
    -- three hits of magic, no element
    tech = 129, tech_name = "Triplex Force", hit_effect = 5,
    change = { mp = 60, power = 120, icon = 3, accuracy = 100, element = 1, element_power = 1, effect = 9, chance = 1, effect_power = 1, hits = 3 },
    -- camera set and size; the face the portrait looks at, at rest and tired (fighters.lua)
    cameras = 0xC4, scale = 0.55, face = { { -5950, -1900 }, { -4700, -2300 } }, face_distance = 4200,
    info = { en = "Three heads, and all of them bite", fr = "Trois têtes prêtes à mordre", it = "Tre teste pronte a mordere",
      de = "Drei Köpfe, die alle beißen", es = "Tres cabezas listas para morder" },
    tech_info = { en = "Three heads fire at once.", fr = "Les trois têtes tirent.", it = "Le tre teste sparano.",
      de = "Drei Köpfe feuern zugleich.", es = "Disparan las tres cabezas." } },
  { name = "Kimeramon", id = 0x1D8, enemy = 0xED, template = 28, card = 203,
    stats = 165, resist = { 75, 25, 25 },
    -- Speed Up, Giga Freeze, Night Claw (TECHS below), Mega Heal
    basic = 29, skills = { 202, 152, 194, 185, 0 }, levels = { 5, 15, 25, 40, 0, 70 }, known = { 20, 40, 60, 85, 0 },
    -- fire magic
    tech = 130, tech_name = "Heat Viper",
    change = { mp = 90, power = 500, icon = 3, accuracy = 127, element = 2, element_power = 64, effect = 1, chance = 1, effect_power = 1, sound = 64, hits = 1 },
    cameras = 0x97, scale = 0.55, face = { { -5700, -2200 }, { -4700, -3600 } }, face_distance = 3900,
    info = { en = "Built from many Digimon's parts", fr = "Fait de plusieurs Digimon", it = "Fatto con parti di vari Digimon",
      de = "Aus vielen Digimon gebaut", es = "Hecho con partes de Digimon" },
    tech_info = { en = "Hot blast from the mouth.", fr = "Souffle brûlant de la gueule.", it = "Soffio ardente dalla bocca.",
      de = "Heißer Strahl aus dem Maul.", es = "Soplo ardiente de la boca." } },
  { name = "Machinedramon", id = 0x1D9, enemy = 0x73, template = 35, card = 195,
    stats = 190, resist = { 110, 40, 0 },
    -- Mechanical Bash, Double Guard, Armor Off, Lightning Bolt
    basic = 43, skills = { 114, 200, 206, 159, 0 }, levels = { 5, 15, 30, 50, 0, 80 }, known = { 20, 40, 60, 80, 0 },
    -- the enemy's two hits of Machine, as magic
    tech = 195, tech_name = "Infinity Cannon", change = { mp = 170, icon = 3 },
    cameras = 0x189, scale = 0.6, face = { { -7100, -4100 }, { -5950, -4300 } }, face_distance = 4900,
    info = { en = "A machine with giant cannons", fr = "Machine aux canons géants", it = "Macchina dai cannoni giganti",
      de = "Maschine mit Riesenkanonen", es = "Máquina de cañones gigantes" },
    tech_info = { en = "Both cannons fire in turn.", fr = "Deux canons tirent à la suite.", it = "I due cannoni sparano insieme.",
      de = "Beide Kanonen feuern.", es = "Disparan los dos cañones." } },
}
for k, f in ipairs(M.LIST) do f.slot = k - 1 end

-- A technique of the mod's own, for a kind the game has none of that a form
-- learns: a Dark blow, as Mechanical Bash is for Machine (script 6, the Dark
-- techniques' stage, effect and sound).
M.TECHS = {
  { tech = 194, name = "Night Claw", data = { 48, 180, 2, 2, 110, 8, 64, 1, 1, 1, 1, 52, 7, 64, 6, 1 },
    info = { en = "Strong dark damage.", fr = "Gros dégâts de ténèbres.", it = "Forte danno oscuro.",
      de = "Starker Dunkelschaden.", es = "Fuerte daño oscuro." } },
}

-- The form with Digimon id `id`, or nil.
function M.by_id(id)
  for _, f in ipairs(M.LIST) do
    if f.id == id then return f end
  end
  return nil
end

-- An enemy's entry of the battle table (0x46 bytes: id, item, itemChance,
-- nameId, techs[3], stats[5], resist[12] (7 elements, 5 statuses), family).
local function battle_entry(id)
  local t = disc.read_file(R.FILE_BATTLE_TABLE)
  local o = 0
  while true do
    local e = bin.s16(t, o)
    assert(e ~= 0, string.format("enemy %x isn't in the battle table", id))
    if e == id then break end
    o = o + 0x46
  end
  local b = { name_id = bin.s16(t, o + 6), tech = bin.s16(t, o + 8), stats = {}, elements = {}, status = {}, family = bin.u8(t, o + 0x30) }
  for i = 0, 4 do b.stats[i + 1] = bin.s16(t, o + 0x0E + 2 * i) end
  for i = 0, 6 do b.elements[i + 1] = bin.s16(t, o + 0x18 + 2 * i) end
  for i = 0, 4 do b.status[i + 1] = bin.s16(t, o + 0x26 + 2 * i) end
  return b
end

local function tech_addr(n) return R.TECHS + (n - 1) * 18 end

-- TechData's fields a signature may change: offset and size.
local FIELDS = {
  mp = { 0x00, 2 }, power = { 0x02, 2 }, icon = { 0x04, 1 }, accuracy = { 0x06, 1 }, element = { 0x07, 1 }, element_power = { 0x08, 1 },
  effect = { 0x0A, 1 }, chance = { 0x0B, 1 }, effect_power = { 0x0C, 1 }, sound = { 0x0F, 1 }, hits = { 0x11, 1 },
}

function M.build()
  -- findDigimon: `slti v0, v1, 52` -> 55
  disc.exe_patch32(R.findDigimon + 0x20, 0x28620034, 0x28620000 | (M.FIRST + #M.LIST))

  for k, f in ipairs(M.LIST) do
    local b = battle_entry(f.enemy)
    f.name_id = b.name_id
    local at = R.DIGIMON_DATA + (M.FIRST + k - 1) * M.SIZE
    assert(bin.u16(disc.exe_read(at, 2), 0) == 0x1D4 + k - 1, "DIGIMON_DATA's spare entries are taken (another mod?)")

    local e = disc.exe_read(R.DIGIMON_DATA + f.template * M.SIZE, M.SIZE)
    e = bin.put16(e, 0x00, f.id)
    local stats = f.stats
    if type(stats) == "number" then
      local total = 0
      for _, v in ipairs(b.stats) do total = total + v end
      stats = {}
      for i, v in ipairs(b.stats) do stats[i] = (v * f.stats + total // 2) // total end
    end
    for i, v in ipairs(stats) do e = bin.put16(e, 0x02 + 2 * (i - 1), v) end
    e = bin.put16(e, 0x0C, 1)
    -- the enemy's usual resistance is the middle of its seven
    local sorted = table.move(b.elements, 1, 7, 1, {})
    table.sort(sorted)
    local usual = sorted[4]
    if usual > 2 * sorted[1] then usual = sorted[1] end
    for i, v in ipairs(b.elements) do
      local r = f.resist[2]
      if v > usual + usual // 2 then r = f.resist[1] elseif v < usual - usual // 4 then r = f.resist[3] end
      e = bin.put16(e, 0x0E + 2 * (i - 1), r)
    end
    local s = f.skills
    e = bin.put(e, 0x1C, string.pack("<HHHHHHH", f.basic, s[1], s[2], s[3], s[4], s[5], f.tech))
    e = bin.put16(e, 0x2A, 0)                       -- no technique with another Digimon
    e = bin.put8(e, 0x3D, 0)
    for i, v in ipairs(b.status) do e = bin.put8(e, 0x2C + i - 1, v * 40 // 99) end
    e = bin.put(e, 0x31, bin.bytes(f.levels))
    e = bin.put(e, 0x37, bin.bytes(f.known))
    e = bin.put(e, 0x50, "\0\0\0\0\0")
    e = bin.put8(e, 0x55, b.name_id)
    e = bin.put8(e, 0x56, b.family)
    disc.exe_write(at, e)

    -- the signature: the enemy's own technique, changed as the form says,
    -- played by script 11
    local t = disc.exe_read(tech_addr(b.tech), 18)
    for name, v in pairs(f.change) do
      local o, size = table.unpack(FIELDS[name])
      t = size == 2 and bin.put16(t, o, v) or bin.put8(t, o, v)
    end
    f.hits = bin.u8(t, 0x11)
    t = bin.put8(t, 0x10, 11)
    disc.exe_write(tech_addr(f.tech), t)
    text.set_all(R.TEXT_TECH_NAMES, f.tech, { en = f.tech_name })
    text.set_all(R.TEXT_TECH_INFO, f.tech, f.tech_info)
    text.set_all(R.TEXT_DIGIMON_INFO, b.name_id, f.info)
  end

  for _, n in ipairs(M.TECHS) do
    disc.exe_write(tech_addr(n.tech), string.pack("<HHBBBBBBBBBBBBBB", table.unpack(n.data)))
    text.set_all(R.TEXT_TECH_NAMES, n.tech, { en = n.name })
    text.set_all(R.TEXT_TECH_INFO, n.tech, n.info)
  end
end

-- An entry's skills (PartnerEntry + 8, six s16: the technique, 0x1FFF, and
-- flags) as the form has them now: a save or state of a version whose form
-- had others keeps what was learnt, by place. The places such an entry has
-- empty are filled up to its level too: the report only gives a skill at a
-- level-up (its step 22 is skipped without one), so a form at 99 would never
-- get it. nil when nothing changes.
function M.current_skills(f, raw, level)
  local out, changed = {}, false
  for i = 1, 6 do
    local v = string.unpack("<I2", raw, 2 * i - 1)
    local id = i == 6 and f.tech or f.skills[i]
    local n = v
    if v & 0x1FFF ~= 0 and v & 0x1FFF ~= id then n = id == 0 and 0 or (v & 0xE000) | id end
    if n ~= v then changed = true end
    out[i] = n
  end
  if not changed then return nil end
  for i = 1, 5 do
    if out[i] == 0 and f.skills[i] ~= 0 and level >= f.levels[i] then out[i] = f.skills[i] end
  end
  return string.pack("<I2I2I2I2I2I2", table.unpack(out))
end

return M
