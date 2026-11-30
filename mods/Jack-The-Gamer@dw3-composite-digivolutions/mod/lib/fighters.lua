-- Partner fighters made from the enemies' battle models.
--
-- The fighters' file (SMDLDATA.PRO): { base, entries, partners, enemies }
-- offsets; entries { id s16, index u8, kind u8 } up to an id 0 (kind 0x3A
-- and up: an enemy); a partner's info is 0xC4 bytes (model, motions and
-- scripts as file << 16 | entry, face, distance, height, 12 cameras), an
-- enemy's 0x48 (3 cameras). The mod's go at the end of the file.
--
-- An enemy is far bigger than a partner, so each gets a file of its own on
-- the virtual disc: a copy of the enemy's, its meshes and keys scaled, with
-- the motions and scripts a partner needs (scripts.lua). Cameras come from a
-- form of the game's of about that size, but for the two portraits (camera 6,
-- and 7 for a tired fighter), which look at this model's own face.

local archive = require("lib.archive")
local bin = require("lib.bin")
local disc = require("lib.disc")
local R = require("lib.release")
local scripts = require("lib.scripts")

local M = {}

local PARTNER_INFO, ENEMY_INFO = 0xC4, 0x48
local PARTNER_KIND = 0x38            -- under 0x3A: a partner's

-- The motions the battle code and the borrowed scripts ask for, and the one
-- that stands in where the enemy has none (0 idle, 1 tired, 12 entrance, 14
-- the attack); every other absent one is the idle. setMotion on an absent
-- motion would read the archive's offsets as keyframes.
local STAND_INS = { [13] = 12, [20] = 14, [26] = 14, [32] = 14, [38] = 12, [44] = 12, [45] = 0, [50] = 14 }

-- The portraits' cameras in a partner's info: `f.face` is a point of the
-- model (y, z; y down, -z the front) at rest and tired. A partner stands at
-- z -(0x1400 + distance) facing +z, and cameras are given with y and z
-- negated.
local function portraits(i, f)
  local distance, height = bin.s16(i, 0x10), bin.s16(i, 0x18)
  for k = 0, 1 do
    local y = math.floor(-f.face[k + 1][1] * f.scale) + height
    local z = math.floor(f.face[k + 1][2] * f.scale) + 0x1400 + distance
    local d = f.face_distance
    i = bin.put(i, 0x1A + 6 * (6 + k), string.pack("<i2i2i2", -math.floor(0.62 * d), y - math.floor(0.12 * d), z - math.floor(0.77 * d)))
    i = bin.put(i, 0x62 + 6 * (6 + k), string.pack("<i2i2i2", 0, y, z))
    i = bin.put(i, 0xAA + 2 * (6 + k), string.pack("<i2", 280))
  end
  return i
end

local file

local function load()
  if file then return end
  file = { data = disc.read_file(R.FILE_FIGHTERS), list = {}, partner_count = 0, new = {} }
  file.base, file.entries, file.partners, file.enemies = string.unpack("<I4I4I4I4", file.data)
  local o = file.entries
  while true do
    local id, index, kind = string.unpack("<i2BB", file.data, o + 1)
    if id == 0 then break end
    file.list[#file.list + 1] = { id = id, index = index, kind = kind }
    if kind < 0x3A then file.partner_count = math.max(file.partner_count, index + 1) end
    o = o + 4
  end
end

local function info(id, enemy)
  for _, e in ipairs(file.list) do
    if e.id == id and (e.kind >= 0x3A) == enemy then
      local o = enemy and file.enemies + e.index * ENEMY_INFO or file.partners + e.index * PARTNER_INFO
      return file.data:sub(o + 1, o + (enemy and ENEMY_INFO or PARTNER_INFO))
    end
  end
  error(string.format("no fighter %x", id))
end

local function scaled(v, s)
  v = math.floor(v * s + 0.5)
  return math.max(-32768, math.min(32767, v))
end

-- A list of 6-byte vectors at `o` (its count in the first one's x), scaled.
local function scale_vectors(m, o, s)
  local out = {}
  local n = bin.s16(m, o)
  for k = 0, n - 1 do
    local x, y, z = string.unpack("<i2i2i2", m, o + 6 + 6 * k + 1)
    out[k + 1] = string.pack("<i2i2i2", scaled(x, s), scaled(y, s), scaled(z, s))
  end
  return bin.put(m, o + 6, table.concat(out))
end

-- A mesh: [0] vertices, [1] normals, [2] commands, [5] bounds.
local function scale_mesh(m, s)
  local n = bin.u32(m, 0) // 4
  m = scale_vectors(m, bin.u32(m, 0), s)
  if n > 5 and bin.u32(m, 20) ~= 0 then m = scale_vectors(m, bin.u32(m, 20), s) end
  return m
end

-- Keys: [0] positions, [1] rotations, [2] scales; x, y, z, frame each, up to
-- a frame >= 30000.
local function scale_keys(k, s)
  local o = bin.u32(k, 0)
  if o == 0 then return k end
  local out, p = {}, o
  while p + 8 <= #k do
    local x, y, z, f = string.unpack("<i2i2i2i2", k, p + 1)
    out[#out + 1] = string.pack("<i2i2i2i2", scaled(x, s), scaled(y, s), scaled(z, s), f)
    p = p + 8
    if f >= 30000 then break end
  end
  return bin.put(k, o, table.concat(out))
end

-- Adds form `f` (forms.lua) as a partner fighter.
function M.add(f)
  load()
  local einfo, tinfo = info(f.enemy, true), info(f.cameras, false)
  local model, motions, effects, face, distance = string.unpack("<I4I4I4I4i2", einfo)
  local height = bin.s16(einfo, 0x18)
  local mfile = model >> 16
  assert(motions >> 16 == mfile and effects >> 16 == mfile, "an enemy whose motions or scripts are in another file")
  local list = archive.read(disc.read_file(mfile))

  -- the bone list: texture entry, count, then parent, mesh and keys entries
  local bones = list[(model & 0xFFFF) + 1]
  local done = {}
  for b = 0, bin.u32(bones, 4) - 1 do
    local _, m, k = string.unpack("<I4I4I4", bones, 8 + 12 * b + 1)
    if not done[m] then list[m + 1] = scale_mesh(list[m + 1], f.scale); done[m] = true end
    if not done[k] then list[k + 1] = scale_keys(list[k + 1], f.scale); done[k] = true end
  end

  -- every motion slot
  local mot = list[(motions & 0xFFFF) + 1]
  local count = bin.u32(mot, 0) // 4
  local offs = {}
  for i = 0, count - 1 do offs[i] = bin.u32(mot, 4 * i) end
  local filled = {}
  for i = 0, count - 1 do
    local o = offs[i]
    if o == 0 then o = offs[STAND_INS[i] or 0] end
    if o == 0 then o = offs[0] end
    filled[i + 1] = string.pack("<I4", o)
  end
  list[(motions & 0xFFFF) + 1] = table.concat(filled) .. mot:sub(4 * count + 1)

  -- the scripts. A point of the enemy's side, from where the enemy stands
  -- (0x1400 + distance from the middle, `height` up), scaled and turned
  -- around to where the partner stands.
  local tdistance, theight = bin.s16(tinfo, 0x10), bin.s16(tinfo, 0x18)
  local s = f.scale
  local function place(x, y, z)
    return -x * s, (y + height) * s - theight, -(z - 0x1400 - distance) * s - 0x1400 - tdistance
  end
  local function scripts_of(i)
    local ef = bin.u32(i, 8)
    return archive.read(archive.read(disc.read_file(ef >> 16))[(ef & 0xFFFF) + 1])
  end
  list[(effects & 0xFFFF) + 1] = archive.build(scripts.partner(scripts_of(einfo), scripts_of(tinfo), place, f.magic))

  local n = disc.add_file(archive.build(list))
  local i = string.pack("<I4I4I4I4", (n << 16) | (model & 0xFFFF), (n << 16) | (motions & 0xFFFF), (n << 16) | (effects & 0xFFFF), face)
    .. tinfo:sub(0x10 + 1, PARTNER_INFO)
  file.new[#file.new + 1] = { id = f.id, info = portraits(i, f) }
end

function M.commit()
  local d = bin.pad(file.data, 4)
  local entries, infos = {}, {}
  for _, e in ipairs(file.list) do entries[#entries + 1] = string.pack("<i2BB", e.id, e.index, e.kind) end
  for k, n in ipairs(file.new) do
    entries[#entries + 1] = string.pack("<i2BB", n.id, file.partner_count + k - 1, PARTNER_KIND)
    infos[k] = n.info
  end
  entries[#entries + 1] = string.pack("<i2BB", 0, 0, 0)
  local o_entries = #d
  d = bin.pad(d .. table.concat(entries), 4)
  local o_partners = #d
  d = d .. file.data:sub(file.partners + 1, file.partners + file.partner_count * PARTNER_INFO) .. table.concat(infos)
  d = bin.put(d, 4, string.pack("<I4I4", o_entries, o_partners))
  disc.replace_file(R.FILE_FIGHTERS, d)
end

return M
