-- The three new forms, made from the enemies' own data on the player's disc:
-- battle stats and resistances from the enemies' battle table, the signature
-- techniques from the techniques those enemies attack with.
--
-- DIGIMON_DATA (DigimonData[55]) ends with three entries that only hold
-- placeholders (its findDigimon searches the first 52): they become the
-- three forms, and the search goes to 55. The signatures take the techniques
-- no Digimon, enemy or code uses: 129 and 130 (unnamed, identical copies of
-- each other) and 195 (Erase Confuse, which nothing learns).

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
-- stats: what its five battle stats add up to, shared as the enemy's are.
-- resist: what an element the enemy shrugs off / takes normally / is weak to
-- is worth. skills: basic attack (one of the forms' own, by power), then
-- five techniques and the levels they are learnt and kept at; the signature.
M.LIST = {
  { name = "Deltamon", id = 0x1D7, enemy = 0x8A, template = 16, card = 297,
    stats = 110, resist = { 60, 20, 0 },
    basic = 17, skills = { 137, 106, 141, 138, 0 }, levels = { 5, 10, 25, 40, 0, 60 }, known = { 15, 30, 60, 90, 0 },
    tech = 129, mp = 48, power = 240, tech_name = "Triplex Force",
    -- camera set and size; the face the portrait looks at, at rest and tired (fighters.lua)
    cameras = 0xC4, scale = 0.55, face = { { -5950, -1900 }, { -4700, -2300 } }, face_distance = 4200,
    info = { en = "Three heads, and all of them bite", fr = "Trois têtes prêtes à mordre", it = "Tre teste pronte a mordere",
      de = "Drei Köpfe, die alle beißen", es = "Tres cabezas listas para morder" },
    tech_info = { en = "Three heads fire at once.", fr = "Les trois têtes tirent.", it = "Le tre teste sparano.",
      de = "Drei Köpfe feuern zugleich.", es = "Disparan las tres cabezas." } },
  { name = "Kimeramon", id = 0x1D8, enemy = 0xED, template = 28, card = 203,
    stats = 165, resist = { 75, 25, 25 },
    basic = 29, skills = { 165, 158, 168, 166, 0 }, levels = { 10, 20, 35, 55, 0, 75 }, known = { 25, 45, 70, 90, 0 },
    tech = 130, mp = 90, tech_name = "Heat Viper",
    cameras = 0x97, scale = 0.55, face = { { -5700, -2200 }, { -4700, -3600 } }, face_distance = 3900,
    info = { en = "Built from many Digimon's parts", fr = "Fait de plusieurs Digimon", it = "Fatto con parti di vari Digimon",
      de = "Aus vielen Digimon gebaut", es = "Hecho con partes de Digimon" },
    tech_info = { en = "Hot blast that may bring sleep.", fr = "Souffle chaud qui endort.", it = "Soffio caldo che addormenta.",
      de = "Heißer Strahl, macht müde.", es = "Soplo ardiente que duerme." } },
  { name = "Machinedramon", id = 0x1D9, enemy = 0x73, template = 35, card = 195,
    stats = 190, resist = { 110, 40, 0 },
    basic = 43, skills = { 114, 160, 162, 169, 163 }, levels = { 5, 15, 30, 50, 70, 85 }, known = { 20, 40, 60, 80, 95 },
    tech = 195, mp = 170, tech_name = "Infinity Cannon",
    cameras = 0x189, scale = 0.6, face = { { -7100, -4100 }, { -5950, -4300 } }, face_distance = 4900,
    info = { en = "A machine with giant cannons", fr = "Machine aux canons géants", it = "Macchina dai cannoni giganti",
      de = "Maschine mit Riesenkanonen", es = "Máquina de cañones gigantes" },
    tech_info = { en = "Both cannons fire in turn.", fr = "Deux canons tirent à la suite.", it = "I due cannoni sparano insieme.",
      de = "Beide Kanonen feuern.", es = "Disparan los dos cañones." } },
}
for k, f in ipairs(M.LIST) do f.slot = k - 1 end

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
    local total = 0
    for _, v in ipairs(b.stats) do total = total + v end
    for i, v in ipairs(b.stats) do e = bin.put16(e, 0x02 + 2 * (i - 1), (v * f.stats + total // 2) // total) end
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

    -- the signature: the enemy's own technique, with an MP cost, played by
    -- script 11
    local t = disc.exe_read(tech_addr(b.tech), 18)
    t = bin.put16(t, 0x00, f.mp)
    if f.power then t = bin.put16(t, 0x02, f.power) end
    t = bin.put8(t, 0x10, 11)
    disc.exe_write(tech_addr(f.tech), t)
    text.set_all(R.TEXT_TECH_NAMES, f.tech, { en = f.tech_name })
    text.set_all(R.TEXT_TECH_INFO, f.tech, f.tech_info)
    text.set_all(R.TEXT_DIGIMON_INFO, b.name_id, f.info)
  end
end

return M
