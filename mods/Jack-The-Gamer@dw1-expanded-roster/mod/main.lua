-- DW1 Expanded Roster (work in progress): the roster core.
--
-- So far:
-- * the game's per-Digimon tables move to a bigger home (room for
--   tables.CAPACITY types instead of 180) and every piece of code that reads
--   them is pointed there (lib/tables.lua, lib/reloc.lua);
-- * the checks against 180 types are raised (lib/limits.lua);
-- * new files can be added by name, and ALLTIM.TIM (one texture per type) is
--   rebuilt with entries for the new types (lib/files.lua).
-- The executable and its 16 overlays are patched on the virtual disc while
-- the mod loads (Re:Compiled 1.6: dwrc.disc); the player's disc is never
-- changed and the mod ships nothing of the game's.
-- The new Digimon (lib/backports.lua) are built from the player's Digimon
-- World 2003 and Digimon World 2 discs while the mod loads (lib/dw3model.lua,
-- lib/dw2model.lua, lib/convert.lua),
-- with their chart icons (lib/icon.lua), finishers (lib/limits.lua) and
-- evolutions (lib/tree.lua, lib/evolution.lua, lib/chart.lua).
-- It runs on Digimon World (USA, SLUS-01032) and (Europe, SLES-02914):
-- lib/release.lua holds what differs between them (addresses, the hooks'
-- code, DigimonPara's layout: Europe keeps names in a table of their own,
-- in full-width text, lib/text.lua).

local bin = require("lib.bin")
local iso = require("lib.iso")
local reloc = require("lib.reloc")
local tables = require("lib.tables")
local limits = require("lib.limits")
local states = require("lib.states")
local vram = require("lib.vram")
local walls = require("lib.walls")
local room = require("lib.room")
local files = require("lib.files")
local evolution = require("lib.evolution")
local backports = require("lib.backports")
local dw3model = require("lib.dw3model")
local dw2model = require("lib.dw2model")
local dw1source = require("lib.dw1source")
local convert = require("lib.convert")
local chart = require("lib.chart")
local tree = require("lib.tree")
local icon = require("lib.icon")
local flat = require("lib.flat")
local sprites = require("lib.sprites") -- chart icons and flattened pictures (sprites provided by Tortoiseshel on With the Will)
local techniques = require("lib.techniques")
local training = require("lib.training")
local special = require("lib.special")
local names = require("lib.names")
local arena = require("lib.arena")
local items = require("lib.items")
local script = require("lib.script")
local fights = require("lib.fights")
local fightlist = require("lib.fightlist")
local veemon = require("lib.veemon")
local cups = require("lib.cups")
local pools = require("lib.pools")
local R = require("lib.release")
local text = require("lib.text")

if not R then
  dwrc.log("DW1 Expanded Roster works with Digimon World (USA, SLUS-01032) and (Europe, SLES-02914), not " .. dwrc.serial)
  return
end

local EXE = R.exe
local EXE_CODE = R.exe_code                   -- the executable's first byte after its 2 KiB header
local REL_BIN_OFFSETS = R.rel_bin_offsets     -- the overlays' load addresses (16 words)
local REL_BIN_FILES = R.rel_bin_files         -- and their names (16 pointers)
local FILE_OFFSET_TABLE = R.file_offset_table -- every file: {sector, size, name*}, up to size 0
local P = R.para                              -- DigimonPara: its size and fields' offsets
local TEXTURE_SIZE = 0x4800          -- ALLTIM.TIM: one 9-sector TIM per type

local t0 = os.clock()
local exe, exe_lba, exe_size = iso.read(EXE)
assert(exe:sub(1, 8) == "PS-X EXE", EXE .. " is not an executable")
local function exe_off(addr) return addr - EXE_CODE + 0x800 end

-- A file by name, as the game finds it: its first sector and size.
local function game_file(name)
  local e = FILE_OFFSET_TABLE
  while true do
    local size = bin.u32(exe, exe_off(e + 4))
    if size == 0 then error(name .. " is not in the game's file table") end
    if bin.cstr(exe, exe_off(bin.u32(exe, exe_off(e + 8)))) == name then return bin.u32(exe, exe_off(e)), size end
    e = e + 12
  end
end
local function read_game_file(name)
  local lba, size = game_file(name)
  return dwrc.disc.read(lba, (size + 2047) // 2048):sub(1, size)
end

-- Every file of code with its load address: the executable, then the overlays
-- as the executable lists them.
local code_files = { { name = EXE, base = EXE_CODE, skip = 0x800 } }
for i = 0, 15 do
  local name = bin.cstr(exe, exe_off(bin.u32(exe, exe_off(REL_BIN_FILES + 4 * i))))
  code_files[#code_files + 1] = { name = name, base = bin.u32(exe, exe_off(REL_BIN_OFFSETS + 4 * i)), skip = 0 }
end

-- Changes to the code besides the moved references (lib/limits.lua):
-- file -> { addr -> {expect, value} }, checked against the code below.
local extra = {}
local function patch_code(file, addr, expect, value)
  extra[file] = extra[file] or {}
  extra[file][addr] = { expect, value }
end
limits.patch_code(patch_code)
items.patch_code(patch_code)
for _, p in ipairs(R.mega_patches) do patch_code(p[1], p[2], p[3], p[4]) end -- Megas at level 6 (setup)

local total = 0
for _, f in ipairs(code_files) do
  local data, lba, size = iso.read(f.name)
  if f.name == EXE then data = exe end
  local code = data:sub(f.skip + 1, R.code_end and R.code_end[f.name] or size)
  local words = bin.words(code)
  limits.note_code(f.name, f.base, words)
  training.note_code(f.name, f.base, words, code)
  local patches, refs = reloc.scan(words, f.base, tables.move, f.name)
  for addr, p in pairs(extra[f.name] or {}) do
    local i = (addr - f.base) // 4 + 1
    if words[i] ~= p[1] then error(string.format("%s: unexpected code at %08X: %08X, not %08X", f.name, addr, words[i] or 0, p[1])) end
    if patches[i] then error(string.format("%s: %08X is both moved and patched", f.name, addr)) end
    patches[i] = p[2]
  end
  extra[f.name] = nil
  if f.name == EXE then
    for i, w in pairs(patches) do states.patched[f.base + 4 * (i - 1)] = w end
    for k = 0, 3 do states.anchor[R.init_heap3 + 4 * k] = words[(R.init_heap3 - f.base) // 4 + 1 + k] end
  end
  if next(patches) then
    -- word indices are relative to the code; shift them past the header
    local shifted = {}
    for i, w in pairs(patches) do shifted[i + f.skip // 4] = w end
    local out, n = bin.apply_words(data, shifted)
    dwrc.disc.write(lba, out)
    dwrc.log(string.format("%s: %d references moved (%d words changed)", f.name, refs, n))
    total = total + refs
  end
end
for name in pairs(extra) do error("patches for " .. name .. ", which isn't one of the game's code files") end

-- One texture per type, read at type * 9 sectors: the new types' entries go
-- after the game's 180. `textures[type]` = a TIM for a new type;
-- `replaced[type]` = one for a game Digimon whose model a backport replaces
-- (`npc`: the Misty Trees Cherrymon).
local textures, replaced = {}, {}

-- --- the Digimon from Digimon World 2003 and Digimon World 2 ---------------------
local DIGIMON_DATA = R.tables.DIGIMON_DATA           -- the game's own copy
local DIGIMON_SKELETONS = R.tables.DIGIMON_SKELETONS -- pointers to {s8 object, s8 parent}[boneCount]

-- A game Digimon's name, from the executable (Europe: DIGIMON_NAMES' full-width
-- text, read as ASCII).
local function game_name(t)
  if R.names then return text.ascii(bin.cstr(exe, exe_off(bin.u32(exe, exe_off(R.names + 4 * t))))) end
  return bin.cstr(exe, exe_off(DIGIMON_DATA + t * P.size))
end
local built = {}                     -- the backports that were built (type -> entry)
local MAP_POLYGONS = 782
local skeletons = {}                 -- those with a skeleton of their own (`rig.parents`: type -> bones)
local aliases = {}                   -- their changed motions (type -> convert's anim_alias)
local npc_models = {}                -- their NAME.NPC: type -> {size, slots (bit k = technique slot k kept)}

-- The technique slots the map copy keeps: every technique (moves[k] as the
-- table the setup below writes: DigimonPara +35), its finisher included.
-- Each is ~2 KB of motion; with the moved tables out of the heap (0.19.0),
-- copies with all of them still fit beside a map's other Digimon in about
-- three choices of four (DW1 Wild Digimon Randomizer, research notes).
local function npc_techniques(b)
  local moves = {}
  local data = DIGIMON_DATA + (b.techniques and b.techniques.from or b.donor) * P.size
  for k = 0, 15 do
    moves[k] = b.techniques and b.techniques.moves and (b.techniques.moves[k + 1] or 0xFF) or exe:byte(exe_off(data + P.moves + k) + 1)
  end
  local slots = {}
  for k = 0, 15 do
    local m = moves[k]
    if m ~= 0xFF and m ~= 0 and (m < 0x71 or (b.finisher and m == b.finisher.from)) then slots[k] = true end
  end
  return slots
end
local icons = {}                     -- their chart icons (type -> {pixels, clut})

local function fnv(s) -- a checksum to compare with research/tools/dw1convert.py
  local h = 0x811C9DC5
  for i = 1, #s do h = ((h ~ s:byte(i)) * 0x01000193) & 0xFFFFFFFF end
  return h
end

-- The other games' discs the backports come from: game -> {info, file(n)}
-- (files by number through each executable's own file table); "dw1" is this
-- disc (an NPC-only Digimon's own model on a partner's skeleton).
local sources = { dw1 = { info = { serial = "SLUS-01032", title = "Digimon World" } } } -- (DW1 sources: the same types and files on every release)
do
  local dw3 = dwrc.discs.info("dw3")
  local t3 = dw3 and backports.DW3[dw3.serial]
  if not dw3 then
    dwrc.log("no Digimon World 2003 disc in the library: the Digimon from it are left out")
  elseif not t3 then
    dwrc.log("Digimon World 2003 " .. dw3.serial .. " isn't supported yet (the European SLES-03936, American SLUS-01436 and Japanese SLPS-03446 discs are): the Digimon from it are left out")
  else
    local exe3 = iso.disc(function(lba, count) return dwrc.discs.read("dw3", lba, count) end):read(t3.exe)
    sources.dw3 = { info = dw3, file = function(n)
      local lba = string.unpack("<i4", exe3, n * 4 + t3.sectors - t3.load + 0x800 + 1)
      local count = string.unpack("<I2", exe3, n * 2 + t3.counts - t3.load + 0x800 + 1)
      return dwrc.discs.read("dw3", lba, count)
    end }
  end
  local dw2 = dwrc.discs.info("dw2")
  local t2 = dw2 and backports.DW2[dw2.serial]
  if not dw2 then
    dwrc.log("no Digimon World 2 disc in the library: the Digimon from it are left out")
  elseif not t2 then
    dwrc.log("Digimon World 2 " .. dw2.serial .. " isn't supported yet (the American SLUS-01193 and Japanese SLPS-02844 discs are): the Digimon from it are left out")
  else
    local exe2 = iso.disc(function(lba, count) return dwrc.discs.read("dw2", lba, count) end):read(t2.exe)
    sources.dw2 = { info = dw2, file = function(n)
      local lba = string.unpack("<i4", exe2, t2.lba + 4 * n + 1)
      local count = string.unpack("<I2", exe2, t2.sectors + 2 * n + 1)
      return dwrc.discs.read("dw2", lba, count)
    end }
  end
end

-- `option_off = { option, with }`: while that mod option is off, the fields
-- in `with` replace the backport's (Cherrymon's new_cherrymon: Digimon
-- World's own model instead of Digimon World 2's; `npc = false` drops the
-- NPC's model, `own_flat = false` keeps a DW1 source's own flat picture out).
for _, b in ipairs(backports.list) do
  local o = b.option_off
  if o and dwrc.options[o.option] == false then
    for k, v in pairs(o.with) do b[k] = v end
    dwrc.log(string.format("%s: option %s is off", b.name, o.option))
  end
end

do
  local alltim
  for _, b in ipairs(backports.list) do
    local game = b.game or "dw3"
    local src = sources[game]
    local spec = src and b.source[src.info.serial]
    if src and not spec then dwrc.log(b.name .. " isn't known on " .. src.info.title .. " yet: left out") end
    if spec then
      local ok, err = pcall(function()
        local t1 = os.clock()
        local function skeleton(t)
          local out, count = {}, bin.s32(exe, exe_off(DIGIMON_DATA + t * P.size + P.bones))
          local sk = bin.u32(exe, exe_off(DIGIMON_SKELETONS + 4 * t))
          for i = 0, count - 1 do out[i] = { string.unpack("<i1i1", exe, exe_off(sk + 2 * i) + 1) }; out[i][3] = nil end
          return out
        end
        local skel = skeleton(b.donor)
        alltim = alltim or read_game_file("ALLTIM.TIM")
        local m3, mats
        local mapping = b.mapping
        local read_dw1
        if game == "dw1" then
          local mmd1, skel1 = read_game_file(spec.file), skeleton(spec.type)
          -- the donor's very skeleton (the Sukamon family on Sukamon): its
          -- rest pose takes the donor's rotations, and every bone maps to itself
          local same = #skel1 == #skel
          for i = 0, #skel do
            if not skel1[i] or skel1[i][1] ~= skel[i][1] or skel1[i][2] ~= skel[i][2] then same = false end
          end
          local donor_mmd = same and read_game_file(b.donor_file) or nil
          read_dw1 = function()
            m3 = dw1source.read(mmd1, skel1, alltim:sub(spec.type * TEXTURE_SIZE + 1, (spec.type + 1) * TEXTURE_SIZE), same)
            mats = dw1source.pose(mmd1, skel1, donor_mmd, b.rest_anim, b.rest_rot)
          end
          if same and not mapping then
            mapping = {}
            for i = 1, #skel do mapping[i] = { i, "core" } end
          end
        end
        local function read_other() -- afresh for each build (convert writes to the polygons)
          if game == "dw1" then
            read_dw1()
          elseif game == "dw2" then
            m3 = dw2model.read(src.file(spec.model))
            mats = dw2model.pose(m3, src.file(spec.anim), 0, 0)
          elseif game ~= "dw1" then
            m3 = dw3model.read(src.file(spec.file), spec.bones, spec.motions, spec.order)
            mats = dw3model.pose(m3, m3.idle_frame)
          end
        end
        read_other()
        local entry = alltim:sub(b.donor * TEXTURE_SIZE + 1, (b.donor + 1) * TEXTURE_SIZE)
        -- a finisher playing another of the donor's motions (finisher.anim):
        -- technique slot k is animation 0x2E + k
        local alias
        local f = b.finisher
        -- a finisher playing another DW1 Digimon's motion, retargeted
        -- (finisher.motion.file / type: Veemon's dive from Tyrannomon's Buster Dive)
        local function other_motion()
          local mo = f.motion
          local other = mo.file and { mmd = read_game_file(mo.file), skel = skeleton(mo.type) } or nil
          return { motion = mo.anim, from = mo.from, other = other, travel = other and (mo.travel or 1) or nil }
        end
        if b.techniques and b.techniques.auto and not b.techniques.moves then
          -- techniques of its specialties (lib/techniques.lua), each on one of
          -- the donor's technique motions
          local kinds, dm = {}, {}
          for _, k in ipairs(b.specialties) do if k ~= 255 then kinds[#kinds + 1] = k end end
          for k = 0, 15 do dm[k + 1] = exe:byte(exe_off(DIGIMON_DATA + b.donor * P.size + P.moves + k) + 1) end
          b.techniques.moves, b.techniques.motions = techniques.build(function(a) return exe:byte(exe_off(a) + 1) end, dm, kinds, f.from, f.anim)
        end
        if b.techniques then
          -- another Digimon's techniques (or a list of its own, `moves`), each
          -- on one of the donor's technique motions (slot k plays animation
          -- 0x2E + k); the finisher's with its dash (lunge) or its own jump
          -- and travel made bigger (leap: KingSukamon's King Stamp), or
          -- another Digimon's motion (motion)
          alias = {}
          local data = DIGIMON_DATA + (b.techniques.from or b.donor) * P.size
          for k, m in ipairs(b.techniques.motions) do
            local slot = k - 1
            local tech = b.techniques.moves and b.techniques.moves[k] or exe:byte(exe_off(data + P.moves + slot) + 1)
            local l, leap
            if f and tech == f.from then l, leap = f.lunge, f.leap end
            if f and tech == f.from and f.motion then
              alias[0x2E + slot] = other_motion()
            elseif l or leap then
              local lp = leap and { leap.from, leap.to, leap.up, leap.forward }
              alias[0x2E + slot] = { 0x2E + m, l and l.frame or false, l and l.frames, l and l.distance, lp }
            else
              alias[0x2E + slot] = 0x2E + m
            end
          end
        elseif f and f.motion then
          -- the finisher plays one of the source's own animations, retargeted
          -- (a DW1 source: Machinedramon's Infinity Cannon)
          local data = DIGIMON_DATA + b.donor * P.size
          for k = 0, 15 do
            if exe:byte(exe_off(data + P.moves + k) + 1) == f.from then alias = { [0x2E + k] = other_motion() } end
          end
        elseif f and f.anim then
          local data, from_k, anim_k = DIGIMON_DATA + b.donor * P.size, nil, nil
          for k = 0, 15 do
            local m = exe:byte(exe_off(data + P.moves + k) + 1)
            if m == f.from then from_k = k end
            if m == f.anim then anim_k = k end
          end
          local l = f.lunge -- the dive's travel: a copy of the motion that moves it forward
          if from_k and anim_k then alias = { [0x2E + from_k] = l and { 0x2E + anim_k, l.frame, l.frames, l.distance } or 0x2E + anim_k }
          else dwrc.log(string.format("%s: its donor has no technique %d or %d; %s keeps its own motion", b.name, f.from, f.anim, f.name)) end
        end
        -- its size: `scale` times its own (PlatinumSukamon: 1), else model_height or
        -- height; `float`: its lowest point that far above the ground (Hagurumon)
        local size = { scale = b.scale, height = b.model_height or b.height, float = b.float }
        -- parts the slimming leaves alone (`keep`, DW3 bones), the donor motions
        -- nothing plays dropped (`prune`)
        local keep
        if b.keep then keep = {}; for _, k in ipairs(b.keep) do keep[k] = true end end
        -- `damp` ({donor bone = k}): those bones' motions damped (legs far longer
        -- than the donor's: Infermon, Armageddemon, GranKuwagamon)
        local alive = {} -- the bones its effects start from keep their motions
        local function starts_at(p) if type(p) == "table" and type(p[1]) == "number" then alive[p[1]] = true elseif type(p) == "table" then for _, q in pairs(p) do if type(q) == "table" then alive[q[1]] = true end end end end
        for _, i in ipairs(backports.EFFECT_BONES[b.donor] or {}) do alive[i] = true end
        starts_at(f and f.origin)
        if b.techniques then starts_at(b.techniques.points); starts_at(b.techniques.fallback); starts_at(b.techniques.bones) end
        local function build(most)
          if most then read_other() end
          return convert.convert(mapping, m3, mats, skel, read_game_file(b.donor_file), entry, size, alias, keep, b.prune, b.damp, b.rig, alive, most)
        end
        local mmd, tim, info = build()
        if #mmd > 0x18800 then error(string.format("its model is %d bytes, more than the partner's 100,352", #mmd)) end
        -- the evolution scene shatters it (lib/limits.lua: 6 bytes a vertex and a polygon)
        if 6 * (info.verts + info.prims) > tables.EVL_SCRATCH_SIZE then
          error(string.format("its %d vertices and %d polygons don't fit the evolution scene's shard buffer", info.verts, info.prims))
        end
        files.add(b.file .. ".MMD", mmd)
        -- the smaller copy a map loads (a wild Digimon: lib/files.lua)
        local slots, mask = npc_techniques(b), 0
        for k in pairs(slots) do mask = mask | (1 << k) end
        -- Wild Digimon come up to three at once, and a frame's drawing has 80 KB
        -- (GS_WORK_BASES, ~23 bytes a polygon in battle, unchecked): those that
        -- can be wild (no Megas) have at most MAP_POLYGONS on a map.
        local npc = convert.npc_model(b.chart_stage ~= 6 and game ~= "dw1" and info.prims > MAP_POLYGONS and (build(MAP_POLYGONS)) or mmd, slots)
        files.add_npc(b.file .. ".MMD", npc)
        npc_models[b.type] = { size = #npc, slots = mask, data = npc }
        textures[b.type] = tim
        built[b.type] = b
        if b.rig and (b.rig.parents or b.rig.hold) then skeletons[b.type] = convert.rigged(skel, b.rig) end
        aliases[b.type] = alias
        -- Digimon World's own of this kind fights as itself (`boss`: the King
        -- of Sukamon, lib/king.lua): this model again at that one's own size
        -- (`scale` 1: the same mesh, 2.75 times Sukamon) on the map in place of
        -- its own, with the techniques it fights with. Its own two animations
        -- (the idle 0 and the scene motion 30, on the same skeleton) stay where
        -- they were, so on the field it stands and moves as before; the battle
        -- idle (ours) waits at `battle_idle` and its own idle at `own_idle`,
        -- and lib/king.lua swaps entry 0 while it fights.
        if b.boss and game == "dw1" then
          local k = b.boss
          read_other()
          local big, big_tim = convert.convert(mapping, m3, mats, skel, read_game_file(b.donor_file), entry, { scale = 1 }, alias, keep, b.prune, b.damp, b.rig, alive)
          local moves = {}
          for i = 0, 15 do moves[i] = b.techniques.moves[i + 1] or 0xFF end
          k.moves = fights.techniques(moves, function(m) return string.unpack("<i2", exe, exe_off(R.tables.MOVE_DATA + 16 * m + 4) + 1) end)
          local kept = {}
          for i = 1, 4 do if k.moves[i] ~= 0xFF then kept[k.moves[i] - 0x2E] = true end end
          local slim = convert.npc_model(big, kept)
          local own = read_game_file(k.file)
          local own_idle = convert.anim_bytes(own, 0)
          local kmmd = convert.set_anims(slim, { [0] = own_idle, [30] = convert.anim_bytes(own, 30),
            [k.battle_idle] = convert.anim_bytes(slim, 0), [k.own_idle] = own_idle })
          files.add(k.file, kmmd)
          files.add_npc(k.file, kmmd)
          -- its texture: this build's, with the King's own flattened picture
          replaced[k.type] = flat.copy(big_tim, alltim:sub(k.type * TEXTURE_SIZE + 1, (k.type + 1) * TEXTURE_SIZE))
          k.size = #kmmd
          dwrc.log(string.format("%s: the game's own (type %d, %s) fights as itself, %d bytes (%d before; checksum %08X)",
            b.name, k.type, k.file, #kmmd, #own, fnv(kmmd)))
        end
        -- its chart icon: its sprite's (lib/sprites.lua), else drawn from its model
        local sprite = sprites[b.name]
        local pixels, clut
        if sprite then
          pixels, clut = icon.from_sprite(sprite.icon)
        else
          pixels, clut = icon.render(info.faces, info.texture, { head = b.icon_head or { 3, 4 }, head_scale = b.icon_head_scale, pivots = info.pivots, split = b.icon_split, split_factor = b.icon_split_factor, no_white = b.icon_no_white, head_from_second = b.icon_head_from_second, width = info.texture_w })
        end
        icons[b.type] = { pixels = pixels, clut = clut }
        dwrc.log(string.format("%s built from %s: %d vertices, %d polygons, %d bytes (%d on a map)%s (%.2f s; checksums %08X %08X)",
          b.name, src.info.title, info.verts, info.prims, #mmd, #npc, info.packed and string.format(", texture packed at %d%%", info.packed.scale * 5) or "",
          os.clock() - t1, fnv(mmd), fnv(tim)))
        -- its flattened picture (lib/flat.lua; after the checksum, which
        -- research/tools/dw1convert.py's texture matches): a Digimon World
        -- Digimon's own (unless `own_flat = false`: its texture has none), else
        -- its Black and White sprite's, else drawn from its model
        if game == "dw1" and b.own_flat ~= false then
          textures[b.type] = flat.copy(tim, alltim:sub(spec.type * TEXTURE_SIZE + 1, (spec.type + 1) * TEXTURE_SIZE))
        elseif sprite and sprite.flat then
          textures[b.type] = flat.from_sprite(tim, sprite.flat)
        else
          textures[b.type] = flat.draw(tim, info.faces)
        end
        -- The game's own Digimon of this kind takes the model too (`npc`): the
        -- source again (read afresh) on that Digimon's skeleton and with its
        -- own animations, at its own size. The texture is this one's: the
        -- conversion's pixels don't depend on the donor, and this entry has
        -- the 16 colour tables an NPC slot takes (uploadModelTexture loads
        -- the TIM's own CLUT rows).
        if b.npc and game ~= "dw1" then
          local n, n3, nmats = b.npc, nil, nil
          if game == "dw2" then
            n3 = dw2model.read(src.file(spec.model))
            nmats = dw2model.pose(n3, src.file(spec.anim), 0, 0)
          else
            n3 = dw3model.read(src.file(spec.file), spec.bones, spec.motions, spec.order)
            nmats = dw3model.pose(n3, n3.idle_frame)
          end
          local nmmd = convert.convert(n.mapping, n3, nmats, skeleton(n.type), read_game_file(n.file), entry, { height = n.height })
          files.add(n.file, nmmd)
          replaced[n.type] = textures[b.type]
          dwrc.log(string.format("%s: the game's own (type %d, %s) now has this model too, %d bytes (checksum %08X)", b.name, n.type, n.file, #nmmd, fnv(nmmd)))
        end
      end)
      if not ok then dwrc.log(b.name .. " couldn't be built: " .. tostring(err)) end
    end
  end
end

-- The new finishers' numbers (lib/tables.lua), given out in type order now
-- (not at boot) so the battle effect hooks know them in every session, a
-- loaded state's too: each looks like its donor finisher in battle.
local finisher_id = {}
local ORIGINAL_DIGIMON_TYPES = R.tables.ORIGINAL_DIGIMON_TYPES -- s16 per type, -1 = itself
for t, b in pairs(built) do
  local o = string.unpack("<i2", exe, exe_off(ORIGINAL_DIGIMON_TYPES + 2 * b.donor) + 1)
  limits.original_type[t] = o >= 0 and o or b.donor -- battle effects treat it as its donor
  if b.techniques then
    local from = b.techniques.from
    local f = from and string.unpack("<i2", exe, exe_off(ORIGINAL_DIGIMON_TYPES + 2 * from) + 1)
    limits.borrow[t] = { type = from and (f >= 0 and f or from), bones = b.techniques.bones or {}, fallback = b.techniques.fallback,
      points = b.techniques.points, near = b.techniques.auto }
  end
  -- a `boss` (the King of Sukamon) fights with this one's techniques and looks
  if b.boss and b.boss.size then
    limits.original_type[b.boss.type] = limits.original_type[t]
    limits.borrow[b.boss.type] = limits.borrow[t]
  end
end
do
  local types = {}
  for t, b in pairs(built) do if b.finisher then types[#types + 1] = t end end
  table.sort(types)
  local next_id = tables.FIRST_NEW_FINISHER
  for _, t in ipairs(types) do
    local b = built[t]
    if next_id >= tables.FINISHER_END then
      dwrc.log("no room for more finishers: " .. b.name .. " keeps its donor's")
    elseif #b.finisher.name >= tables.MOVE_STRING_BYTES then
      dwrc.log(b.name .. "'s finisher name is too long: " .. b.finisher.name)
    else
      local f = b.finisher
      finisher_id[t] = next_id
      -- its look: the donor finisher's effect, or another one (f.effect),
      -- started from f.origin {bone, x, y, z} if given, or from a list of
      -- them, one for each of the effect's start points in order
      limits.efe_source[next_id] = f.effect or f.from
      if f.origin then
        local points = type(f.origin[1]) == "table" and f.origin or { f.origin }
        limits.efe_origin[next_id] = { type = limits.original_type[t], points = points }
      end
      next_id = next_id + 1
    end
  end
end

-- Developer option: type 254, a copy of Agumon, for testing new type numbers
-- (an evolution target is a byte, 0xFF none: the last type, 259, can't be one).
local test_clone = dwrc.options.test_clone
local CLONE, CLONE_OF, CLONE_FILE = 254, 3, "XAGU"
if test_clone then
  local alltim = read_game_file("ALLTIM.TIM")
  textures[CLONE] = alltim:sub(CLONE_OF * TEXTURE_SIZE + 1, (CLONE_OF + 1) * TEXTURE_SIZE)
  files.add(CLONE_FILE .. ".MMD", read_game_file("AGUM.MMD"))
end

if next(textures) then
  local alltim = read_game_file("ALLTIM.TIM")
  assert(#alltim == 180 * TEXTURE_SIZE, "ALLTIM.TIM isn't 180 textures")
  for t, tim in pairs(replaced) do
    alltim = alltim:sub(1, t * TEXTURE_SIZE) .. tim .. alltim:sub((t + 1) * TEXTURE_SIZE + 1)
  end
  local extra = {}
  for t = 180, tables.CAPACITY - 1 do extra[#extra + 1] = textures[t] or string.rep("\0", TEXTURE_SIZE) end
  files.add("ALLTIM.TIM", alltim .. table.concat(extra))
end

do
  local outside = 0
  for _, p in ipairs(tables.placed) do if p[1] < tables.HEAP_START or p[1] >= tables.HEAP_END then outside = outside + p[2] end end
  dwrc.log(string.format("roster core ready: %d references moved; %d bytes outside the heap (the stack's reserve, the old tables), %d at the bottom of the heap (%.2f s)",
    total, outside, tables.BYTES, os.clock() - t0))
end

-- A new type's 4-letter file name, in the moved tables' string room (16
-- bytes each). For other mods (DW1 Wild Digimon Randomizer weighs the
-- models it can load and gives each its kept techniques), its NAME.NPC
-- follows: the technique slots it keeps (u16 at +6, bit k), "NPC" (+8) and
-- its size (+12).
-- A new type's name: in its DigimonPara (USA, name[20]) or in the mod's
-- room for names, full width, with DIGIMON_NAMES pointing there (Europe).
local function write_name(ctx, t, name)
  if R.names then
    local at = tables.NAMES + tables.NAME_BYTES * (t - 180)
    local fw = text.fullwidth(name):sub(1, tables.NAME_BYTES - 2)
    ctx:write_bytes(at, fw .. string.rep("\0", tables.NAME_BYTES - #fw))
    ctx:write32(tables.entry("DIGIMON_NAMES", t), at)
  else
    ctx:write_bytes(tables.entry("DIGIMON_DATA", t), name .. string.rep("\0", 20 - #name))
  end
end

local NPC_TAG = 0x0043504E -- "NPC\0"
local ARENA_TAG = 0x41     -- "A" at +5: it has a picture for the Arena's bracket (lib/arena.lua)
local function set_file_name(ctx, t, name)
  local at = tables.STRINGS + 16 * (t - 180)
  ctx:write_bytes(at, name .. "\0")
  local npc = npc_models[t]
  if npc then
    ctx:write16(at + 6, npc.slots)
    ctx:write32(at + 8, NPC_TAG)
    ctx:write32(at + 12, npc.size)
  end
  if icons[t] and R.arena then ctx:write8(at + 5, ARENA_TAG) end
  ctx:write32(tables.entry("PTR_DIGIMON_FILE_NAMES", t), at)
end

-- --- the evolution lists -------------------------------------------------------
-- Worked out here, when the mod loads, on a copy of the game's EvolutionPath
-- table (from[5], to[6] per type, row type - 1; 0xFF none) read from the
-- executable, so the lists past the slots (evolution.extra, .extra_from)
-- are known in every session, a save state's too; the rows are written to
-- the moved table at boot (setup).
local EVOLUTION_PATHS_EXE = R.tables.EVOLUTION_PATHS -- 62 rows in the executable
local rows = {}                        -- type -> its 11 bytes (1-based)

local function row(t)
  if not rows[t] then
    local r = {}
    for i = 1, 11 do r[i] = 0xFF end
    if t >= 1 and t <= 62 then
      local at = exe_off(EVOLUTION_PATHS_EXE + (t - 1) * 11)
      for i = 1, 11 do r[i] = exe:byte(at + i) end
    end
    rows[t] = r
  end
  return rows[t]
end

-- A list in its slots is centred the way the game's are (the chart's
-- detail page draws slot i at place i): an odd count in 5 places, an even
-- one in 4 (from) or 6 (to).
local function write_list(r, off, size, items)
  local n = #items
  local span = (n % 2 == 1) and 5 or (size == 5 and 4 or 6)
  local start = (span - n) // 2
  for i = 1, size do r[off + i] = 0xFF end
  for i, v in ipairs(items) do r[off + start + i] = v end
end

-- The lists past their slots: evolution.extra (targets the mod's pickers
-- try after the six) and evolution.extra_from; the chart's detail page
-- shows both.
local function extras(is_to) return is_to and evolution.extra or evolution.extra_from end

-- Type t's list (offset 0 from[5], 5 to[6]): the first `size` in its
-- slots, the rest as extras.
local function set_list(t, off, size, items, is_to)
  local first, rest = {}, {}
  for i, v in ipairs(items) do if i <= size then first[#first + 1] = v else rest[#rest + 1] = v end end
  write_list(row(t), off, size, first)
  extras(is_to)[t] = #rest > 0 and rest or nil
end

-- The game's own Digimon that change (backports.changes): HerculesKabuterimon
-- and Phoenixmon become Megas once a Digimon they come from is built
-- (`needs`), Whamon an Ultimate, and some requirements.
local changed = {}
local level_of = {} -- type -> its level once changed
for t, b in pairs(built) do chart.stage[t] = b.chart_stage end -- 6 = the Mega section
for _, c in ipairs(backports.changes) do
  local ok = true
  for _, n in ipairs(c.needs or {}) do if not built[n] then ok = false end end
  if not ok then
    dwrc.log(c.name .. " stays an Ultimate: none of the Digimon it would come from were built")
  else
    changed[#changed + 1] = c
    if c.chart_stage then chart.stage[c.type] = c.chart_stage end
    if c.level then level_of[c.type] = c.level end
  end
end

-- The tree (lib/tree.lua): each source's targets by name, as the game's
-- partner Digimon (types 1..61) and the built backports are named; the
-- others aren't in the mod yet and are skipped.
do
  local function level(t)
    if level_of[t] then return level_of[t] end
    if built[t] then return built[t].level end
    return exe:byte(exe_off(DIGIMON_DATA + t * P.size + P.level) + 1)
  end
  local function stage(t) return chart.stage[t] or level(t) end
  local by_name = {}
  for t = 1, 61 do by_name[game_name(t)] = t end
  for t, b in pairs(built) do by_name[b.name] = t end
  -- (Europe spells HerculesKabuterimon out, USA has the alias's H-Kabuterimon)
  local function resolve(n) return by_name[n] or by_name[tree.aliases[n]] end
  local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
  local game_to, all = {}, {}
  for t = 1, 62 do
    local r = row(t)
    game_to[t] = {}
    for i = 6, 11 do if r[i] ~= 0xFF then game_to[t][#game_to[t] + 1] = r[i] end end
    all[#all + 1] = t
  end
  local new_types = {}
  for t in pairs(built) do new_types[#new_types + 1] = t end
  table.sort(new_types)
  for _, t in ipairs(new_types) do all[#all + 1] = t end
  local to, seq, skipped = {}, {}, {}
  for _, e in ipairs(tree.tree) do
    local s = resolve(e[1])
    if s and not to[s] then
      seq[#seq + 1] = s
      to[s] = {}
      for _, n in ipairs(e[2]) do
        local x = resolve(n)
        if x then
          if not has(to[s], x) then to[s][#to[s] + 1] = x end
        elseif not skipped[n] then
          skipped[n] = true
          skipped[#skipped + 1] = n
        end
      end
    end
  end
  -- not in the tree: a Fresh keeps the game's evolutions, any other has none
  -- (Megas; Phoenixmon's row holds strays)
  for _, t in ipairs(all) do
    if not to[t] then
      to[t] = {}
      if t <= 62 and level(t) == 1 then for _, x in ipairs(game_to[t]) do to[t][#to[t] + 1] = x end end
    end
  end
  local function sourced(t)
    for _, s in ipairs(all) do if has(to[s], t) then return true end end
    return false
  end
  -- Until the whole tree is in the mod: a game Digimon nothing reaches keeps
  -- the game's sources (a stage below it), and a Champion with no Ultimate
  -- keeps the game's Ultimates.
  local interim = {}
  -- a new Digimon whose sources in the tree aren't in the mod yet comes from
  -- its stand-ins (`interim_from`: PlatinumSukamon from Tanemon's Rookies,
  -- where Gotsumon would be)
  for _, t in ipairs(new_types) do
    local b = built[t]
    if b.interim_from and not sourced(t) then
      for _, n in ipairs(b.interim_from) do
        local s = resolve(n)
        if s and not has(to[s], t) then
          to[s][#to[s] + 1] = t
          interim[#interim + 1] = n .. " -> " .. b.name
        end
      end
    end
  end
  for t = 1, 61 do
    local st = stage(t)
    if st >= 3 and st <= 5 and not sourced(t) then
      for s = 1, 61 do
        if has(game_to[s], t) and stage(s) == st - 1 then
          to[s][#to[s] + 1] = t
          interim[#interim + 1] = game_name(s) .. " -> " .. game_name(t)
        end
      end
    end
  end
  for t = 1, 61 do
    if stage(t) == 4 and #to[t] == 0 then
      for _, x in ipairs(game_to[t]) do
        if stage(x) == 5 then
          to[t][#to[t] + 1] = x
          interim[#interim + 1] = game_name(t) .. " -> " .. game_name(x)
        end
      end
    end
  end
  -- each Digimon's sources: the tree's order, then the rest by type
  local tree_sources = { table.unpack(seq) }
  local in_seq = {}
  for _, s in ipairs(seq) do in_seq[s] = true end
  for _, t in ipairs(all) do if not in_seq[t] then seq[#seq + 1] = t end end
  local from = {}
  for _, s in ipairs(seq) do
    for _, x in ipairs(to[s]) do
      from[x] = from[x] or {}
      from[x][#from[x] + 1] = s
    end
  end
  -- every row: a new type's other entries start as its donor's (setup)
  for _, t in ipairs(all) do
    if not rows[t] then
      local r = {}
      for i = 1, 11 do r[i] = 0xFF end
      rows[t] = r
    end
    set_list(t, 0, 5, from[t] or {}, false)
    set_list(t, 5, 6, to[t], true)
  end
  dwrc.log(string.format("evolution tree: %d Digimon with evolutions; not in the mod yet: %d (%s); for now (the game's routes and stand-ins): %s",
    #tree_sources, #skipped, table.concat(skipped, ", "), #interim > 0 and table.concat(interim, ", ") or "none"))
end

-- The chart icons: kept here (not in the game's RAM) and uploaded when the
-- chart opens (lib/chart.lua stages them through tables.EVL_SCRATCH), as 32 x
-- 16 slots (both frames) and a CLUT each:
--  1. the chart's text area (x 704, y 256: page 0x1B; the chart clears rows
--     12..211 when it opens and writes text only above row 72, besides
--     "Mega", which lib/chart.lua draws at its left in rows 72..83): rows
--     72..199 (8 slots a row: 256 texels), the first row from slot 2 on,
--     clear of "Mega"; four more in rows 212..227 (below the cleared area,
--     empty while the chart is open: the rename screen draws its text there
--     and redraws it), clear of the text at x 0..79 of rows 228..249; CLUTs
--     0..47 in rows 200..211 (4 a row), 48..63 in the last row's slots 6-7
--     (x 752..767, one a row): 64 icons;
--  2. then page 0x1A's lower half (x 640..703, y 256..511), empty in every
--     scene looked at but the rename screen, which fills all of it and
--     redraws it: rows 0..239 of the page for icons, 240..255 for CLUTs (4
--     a row): 64 more, 128 in all.
local icon_slots = {}
-- (Europe: from slot 4, past "Champi", "Ultima" and the mod's "Mega" in rows 72..83)
for s = R.chart and R.chart.first_icon_slot or 2, 7 do icon_slots[#icon_slots + 1] = { s * 32, 72 } end
for band = 1, 7 do
  for s = 0, 7 do
    if not (band == 7 and s >= 6) then icon_slots[#icon_slots + 1] = { s * 32, 72 + band * 16 } end
  end
end
for s = 3, 6 do icon_slots[#icon_slots + 1] = { s * 32, 212 } end
local PAGE_1B, PAGE_1A = 0x1B, 0x1A
local IN_1B = #icon_slots              -- icons in page 0x1B before 0x1A's (64; Europe 62)
do
  local types = {}
  for t in pairs(icons) do types[#types + 1] = t end
  table.sort(types)
  for i, t in ipairs(types) do
    local n = i - 1
    local tpage, x0, u, v, cx, cy
    if n < IN_1B then
      tpage, x0, u, v = PAGE_1B, 704, icon_slots[i][1], icon_slots[i][2]
      cx, cy = 704 + (n % 4) * 16, 256 + 200 + n // 4
      if n >= 48 then cx, cy = 752, 256 + 184 + (n - 48) end
    elseif n < IN_1B + 64 then
      local k = n - IN_1B
      tpage, x0, u, v = PAGE_1A, 640, (k % 8) * 32, (k // 8) * 16
      cx, cy = 640 + (k % 4) * 16, 256 + 240 + k // 4
    else
      dwrc.log("no room for more chart icons"); break
    end
    chart.icons[t] = { u = u, v = v, clut = (cy << 6) | (cx >> 4), tpage = tpage }
    chart.uploads[#chart.uploads + 1] = { rect = string.pack("<i2i2i2i2", x0 + u // 4, 256 + v, 8, 16), data = icons[t].pixels }
    chart.uploads[#chart.uploads + 1] = { rect = string.pack("<i2i2i2i2", cx, cy, 16, 1), data = icons[t].clut }
  end
end

-- A Digimon's stat gains (EvoStatsGains {hp, mp, off, def, speed, brains})
-- and requirements (EvoRequirements: 13 int16 then flags), when given.
local function write_evolution(ctx, t, b)
  local gains = tables.entry("EVOLUTION_STATS_GAINS", t)
  if b.gains then for i, v in ipairs(b.gains) do ctx:write16(gains + 2 * (i - 1), v) end end
  if b.requirements then
    local r, reqs = b.requirements, tables.entry("EVOLUTION_REQS", t)
    for i, k in ipairs({ "digimon", "hp", "mp", "offense", "defense", "speed", "brain", "care", "weight", "discipline", "happiness", "battles", "techs" }) do
      if r[k] then ctx:write16(reqs + 2 * (i - 1), r[k] & 0xFFFF) end -- only the fields given
    end
    if r.flags then ctx:write8(reqs + 26, r.flags) end
  end
end

-- The skeletons of their own ({s8 object, s8 parent}[boneCount]), together
-- in room the moved tables leave free (tables.take: nothing older used it;
-- 0.30.0-0.33.0 kept Armageddemon's in the unused file names of types
-- 256-258), each 4-byte aligned; types with the same skeleton share one copy.
-- Placed once, when they are known (place_skeletons); written at setup and
-- also when a state made before a type had one, or had it elsewhere, is
-- loaded (lib/states.lua): its model, when it is loaded next, is built for
-- this one.
local skeleton_at, skeleton_data = {}, {} -- type -> address; address -> bytes
local function place_skeletons()
  local types, by_data, list, size = {}, {}, {}, 0
  for t in pairs(skeletons) do types[#types + 1] = t end
  table.sort(types)
  for _, t in ipairs(types) do
    local sk, bytes = skeletons[t], {}
    for i = 0, #sk do bytes[#bytes + 1] = string.pack("<i1i1", sk[i][1], sk[i][2]) end
    local data = table.concat(bytes)
    if not by_data[data] then
      by_data[data] = size
      list[#list + 1] = data .. string.rep("\0", ((#data + 3) & ~3) - #data)
      size = size + #list[#list]
    end
  end
  if size == 0 then return end
  local base, where = tables.take(size, "SKELETONS"), "the moved tables' room"
  if not base then
    -- Europe's moved tables fill every free place: the end of the item texts'
    -- room, past what lib/items.lua writes there (nothing older used it either)
    local at = (tables.ITEM_TEXT + tables.ITEM_TEXT_SIZE - size) & ~7
    if at >= tables.ITEM_TEXT + items.text_bytes() then base, where = at, "the end of the item texts' room" end
  end
  if not base then dwrc.log(string.format("no room for the skeletons of their own (%d bytes): those Digimon keep their donors'", size)); return end
  skeleton_data[base] = table.concat(list)
  for _, t in ipairs(types) do
    local sk, bytes = skeletons[t], {}
    for i = 0, #sk do bytes[#bytes + 1] = string.pack("<i1i1", sk[i][1], sk[i][2]) end
    skeleton_at[t] = base + by_data[table.concat(bytes)]
  end
  dwrc.log(string.format("%d skeletons of their own for %d types: %d bytes at %08X (%s)", #list, #types, size, base, where))
end
local function write_skeletons(ctx)
  for at, data in pairs(skeleton_data) do ctx:write_bytes(at, data) end
  for t, at in pairs(skeleton_at) do ctx:write32(tables.entry("DIGIMON_SKELETONS", t), at) end
end

-- The Megas (the chart's sixth section) get DigimonPara.level 6, a stage of
-- their own to the game too. Before 0.37.0 they kept level 5, which the game
-- reads in many places; those that matter now take level 6 as well
-- (R.mega_patches: tournament opponents' stats, the tamer level and life an
-- evolution gives; lib/cups.lua: the matches the player doesn't see;
-- lib/items.lua: the game's DV items). The others read it as a stage past
-- the Ultimate's as they are (care, sleep, training: "3 and up"; a counter's
-- chance, speed / level, a little lower). With each type, its height in
-- DigimonPara, to tell a state made before 0.37.0 (level 5 there).
local megas = {}
for t, st in pairs(chart.stage) do
  if st == 6 then
    megas[t] = built[t] and built[t].height or bin.u16(exe, exe_off(DIGIMON_DATA + t * P.size + P.height))
  end
end
local function write_mega_levels(ctx)
  for t in pairs(megas) do ctx:write8(tables.entry("DIGIMON_DATA", t) + P.level, 6) end
end
-- A state made before 0.37.0: a Mega's entry as that version left it.
local function mega_levels_lack(ctx)
  for t, height in pairs(megas) do
    local data = tables.entry("DIGIMON_DATA", t)
    if ctx:read8(data + P.level) == 5 and ctx:read16(data + P.height) == height then return true end
  end
  return false
end

-- A `boss` (the King of Sukamon) has the techniques of the Digimon it was
-- built from (t; its finisher in place by then) and its specialties; its own
-- size, radius and name stay.
local function write_boss(ctx, t)
  local to, data = tables.entry("DIGIMON_DATA", built[t].boss.type), tables.entry("DIGIMON_DATA", t)
  ctx:write_bytes(to + P.moves, ctx:read_bytes(data + P.moves, 16))
  ctx:write_bytes(to + P.special, ctx:read_bytes(data + P.special, 3))
end
-- A state made before 0.38.0: the boss's entry is still the game's own, with
-- no techniques, so the battle's start (USA 0x800E79D0, getTechFromMove
-- giving 0xFF) cleared all four of his moves and he never attacked.
local function bosses_lack(ctx)
  for t, b in pairs(built) do
    if b.boss and b.boss.size then
      local at = exe_off(DIGIMON_DATA + b.boss.type * P.size + P.moves)
      if ctx:read_bytes(tables.entry("DIGIMON_DATA", b.boss.type) + P.moves, 16) == exe:sub(at + 1, at + 16) then return true end
    end
  end
  return false
end
local function write_bosses(ctx)
  for t, b in pairs(built) do
    if b.boss and b.boss.size then write_boss(ctx, t) end
  end
end

local function setup(ctx)
  -- In type order: a backport may evolve from another one (Growlmon from
  -- Guilmon), and each one's entries start as a copy of its donor's.
  local types = {}
  for t in pairs(built) do types[#types + 1] = t end
  table.sort(types)
  for _, t in ipairs(types) do
    local b = built[t]
    -- For now every table entry starts as the donor's (stats, care, voice,
    -- techniques); the Digimon's own values come next.
    tables.copy_entries(ctx, b.donor, t)
    -- another Digimon's techniques (DigimonPara.moves[16] at +35; their
    -- motions are aliased in the model, their start points translated by
    -- lib/limits.lua)
    if b.techniques and b.techniques.moves then
      local m = b.techniques.moves
      ctx:write_bytes(tables.entry("DIGIMON_DATA", t) + P.moves, string.char(table.unpack(m)) .. string.rep(string.char(0xFF), 16 - #m))
    elseif b.techniques then
      ctx:write_bytes(tables.entry("DIGIMON_DATA", t) + P.moves, ctx:read_bytes(tables.entry("DIGIMON_DATA", b.techniques.from) + P.moves, 16))
    end
    -- RaiseData (meals, sleep, poop, favourite food, training, default
    -- weight, the Digimon page's camera) from another Digimon: a Rookie on a
    -- Champion's skeleton cares like a Rookie
    if b.raise_from then
      ctx:write_bytes(tables.entry("RAISE_DATA", t), ctx:read_bytes(tables.entry("RAISE_DATA", b.raise_from), 0x1C))
    end
    -- Its voice (`voice`, a Digimon World type) in place of the donor's: that
    -- one's voice bank (DIGIMON_VBALL_SOUND_ID: VBALL.VHB, its cries in battle
    -- and on the field, also as a wild Digimon or NPC) and, from a type that can
    -- be a partner (under 66), its class of everyday voice lines (DIGIMON_VLALL_
    -- SOUND_ID: VLALL.VHB, 16 classes by kind, loaded for the partner); from an
    -- NPC-only type the donor's class stays. The donor's motions cue notes 53-55
    -- of the bank (every bank has them but Kabuterimon's and Kuwagamon's, which
    -- have 56 in place of 55) and 48-52 of the class (all 16 have them).
    if b.voice then
      ctx:write8(tables.entry("DIGIMON_VBALL_SOUND_ID", t), ctx:read8(tables.entry("DIGIMON_VBALL_SOUND_ID", b.voice)))
      if b.voice < 66 then
        ctx:write8(tables.entry("DIGIMON_VLALL_SOUND_ID", t), ctx:read8(tables.entry("DIGIMON_VLALL_SOUND_ID", b.voice)))
      end
    end
    local data = tables.entry("DIGIMON_DATA", t)
    write_name(ctx, t, b.name)
    ctx:write16(data + P.height, b.height)
    ctx:write8(data + P.level, b.level)
    set_file_name(ctx, t, b.file)
    -- DigimonPara: radius, attribute (type), specialties[3]
    if b.radius then ctx:write16(data + P.radius, b.radius) end
    if b.attribute then ctx:write8(data + P.attribute, b.attribute) end
    if b.specialties then ctx:write_bytes(data + P.special, string.char(table.unpack(b.specialties))) end
    -- Its own finisher (finisher_id): the donor finisher's stats (power,
    -- MP, range...) under its own name, in place of that one in its
    -- moves[] (DigimonPara +35, technique by animation slot: the
    -- animation stays the donor's, and so does the effect, see above)
    if finisher_id[t] then
      local f, id = b.finisher, finisher_id[t]
      local str = tables.MOVE_STRINGS + tables.MOVE_STRING_BYTES * (id - tables.FIRST_NEW_FINISHER)
      ctx:write_bytes(str, f.name .. string.rep("\0", tables.MOVE_STRING_BYTES - #f.name))
      ctx:write32(tables.entry("MOVE_NAMES", id), str)
      -- its stats: the donor finisher's, or another technique's (f.stats)
      ctx:write_bytes(tables.entry("MOVE_DATA", id), ctx:read_bytes(tables.entry("MOVE_DATA", f.stats or f.from), 16))
      -- Move {s32 distance, s16 power, ...}: its own power (a Rookie's or an
      -- Ultimate's on a donor finisher of another level)
      if f.power then ctx:write16(tables.entry("MOVE_DATA", id) + 4, f.power) end
      local found = false
      for i = 0, 15 do
        if ctx:read8(data + P.moves + i) == f.from then
          ctx:write8(data + P.moves + i, id)
          found = true
        end
      end
      if not found then dwrc.log(string.format("%s has no technique %d to replace with %s", b.name, f.from, f.name)) end
    end
    -- EvoStatsGains {hp, mp, off, def, speed, brains, targetDigimon}: the
    -- evolution target is an index here, and this names the Digimon
    ctx:write16(tables.entry("EVOLUTION_STATS_GAINS", t) + 12, t)
    write_evolution(ctx, t, b)
    -- RAISE_DATA: viewX/Y/Z at +22 (the Digimon page's camera)
    if b.view then
      local raise = tables.entry("RAISE_DATA", t)
      for i, v in ipairs(b.view) do ctx:write16(raise + 22 + 2 * (i - 1), v & 0xFFFF) end
    end
    if b.boss and b.boss.size then write_boss(ctx, t) end
  end
  write_skeletons(ctx)
  -- the game's Digimon that change (backports.changes: the Megas)
  for _, c in ipairs(changed) do
    write_evolution(ctx, c.type, c)
    if c.level then ctx:write8(tables.entry("DIGIMON_DATA", c.type) + P.level, c.level) end -- DigimonPara.level
  end
  write_mega_levels(ctx)
  -- the evolution lists worked out above
  for t, r in pairs(rows) do ctx:write_bytes(tables.entry("EVOLUTION_PATHS", t), string.char(table.unpack(r))) end
  if not test_clone then return end
  tables.copy_entries(ctx, CLONE_OF, CLONE)
  -- DigimonPara (USA): name[20] first; level at +29 (a Champion, so the
  -- clone is what Agumon evolves into)
  local data = tables.entry("DIGIMON_DATA", CLONE)
  write_name(ctx, CLONE, "Test Agumon")
  ctx:write8(data + P.level, 4)
  -- Agumon's only evolution is the clone, with requirements it meets:
  -- care mistakes >= -1, every stat (HP/10 >= 0, the one it averages) and
  -- the "from Agumon" bonus make 3 points; the weight point (-1 +- 5) is
  -- missed on purpose.
  local paths = tables.entry("EVOLUTION_PATHS", CLONE_OF) + 5
  ctx:write_bytes(paths, string.char(CLONE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF))
  local reqs = tables.entry("EVOLUTION_REQS", CLONE)
  local r = { CLONE_OF, 0, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1 }
  for i, v in ipairs(r) do ctx:write16(reqs + 2 * (i - 1), v & 0xFFFF) end
  ctx:write8(reqs + 26, 0)
  set_file_name(ctx, CLONE, CLONE_FILE)
  -- EvoStatsGains {hp, mp, off, def, speed, brains, targetDigimon}: an
  -- evolution target is an index here, and this names the Digimon
  ctx:write16(tables.entry("EVOLUTION_STATS_GAINS", CLONE) + 12, CLONE)
end

-- Phoenixmon's and HerculesKabuterimon's own models are 96 KB, too much beside
-- a map's other Digimon: their fights (lib/fights.lua) load a map copy, like
-- the new Digimon's.
for _, t in ipairs({ 59, 60 }) do
  local name = bin.cstr(exe, exe_off(bin.u32(exe, exe_off(R.tables.PTR_DIGIMON_FILE_NAMES + 4 * t)))) .. ".MMD"
  local slots = {}
  for k = 0, 15 do
    if exe:byte(exe_off(DIGIMON_DATA + t * P.size + P.moves + k) + 1) ~= 0xFF then slots[k] = true end
  end
  local npc = convert.npc_model(read_game_file(name), slots)
  files.add_npc(name, npc)
  npc_models[t] = { size = #npc, slots = 0xFFFF, data = npc }
end

-- The DV items (lib/items.lua).
do
  local n = items.prepare(built, function(t)
    return chart.stage[t] or level_of[t] or (built[t] and built[t].level) or (t < 180 and exe:byte(exe_off(DIGIMON_DATA + t * P.size + P.level) + 1)) or 0
  end)
  dwrc.log(n .. " new DV items")
end

-- The Arena's cups (lib/cups.lua): who may enter, who fights.
local arena_env
do
  local types = {}
  local function add(t, name, specials, fights)
    local out = {}
    for _, s in ipairs(specials) do if s ~= 0xFF then out[#out + 1] = s end end
    types[t] = { name = name, stage = items.stage(t), specials = out, fights = fights }
  end
  for t = 3, 61 do
    local at = exe_off(DIGIMON_DATA + t * P.size + P.special)
    add(t, game_name(t), { exe:byte(at + 1, at + 3) }, true)
  end
  for t, b in pairs(built) do
    local from = b.specialties or { exe:byte(exe_off(DIGIMON_DATA + b.donor * P.size + P.special) + 1, exe_off(DIGIMON_DATA + b.donor * P.size + P.special) + 3) }
    add(t, b.name, from, true)
  end
  arena_env = { types = types, items = items }
  cups.prepare(arena_env)
end

-- Offense training: which of its motions each new Digimon strikes with (lib/training.lua).
training.prepare(built, function(a) return exe:byte(exe_off(a) + 1) end, function(t) return aliases[t] end)
training.install()

tables.install(dwrc.options.check_relocation, function(ctx)
  setup(ctx)
  items.setup(ctx)
  cups.setup(ctx)
end)
limits.install()
files.install()
items.install()
states.is_item = function(item) return items.items[item] ~= nil end
place_skeletons()
-- A type with a skeleton of its own pointing where an older version left it:
-- at its donor's (before it had one) or elsewhere in the strings (0.30.0-0.33.0
-- placed them otherwise). Not any other value: before setup the moved
-- tables hold whatever was there.
local function skeletons_lack() return false end
if next(skeleton_at) then
  local theirs = {}
  for t in pairs(skeleton_at) do theirs[t] = bin.u32(exe, exe_off(DIGIMON_SKELETONS + 4 * built[t].donor)) end
  skeletons_lack = function(ctx)
    for t, at in pairs(skeleton_at) do
      local p = ctx:read32(tables.entry("DIGIMON_SKELETONS", t))
      if p ~= at and (p == theirs[t] or (p >= tables.STRINGS and p < tables.STRINGS + tables.STRINGS_SIZE)) then return true end
    end
    return false
  end
end
states.lacks = function(ctx) return skeletons_lack(ctx) or mega_levels_lack(ctx) or bosses_lack(ctx) end
states.restore = function(ctx)
  if skeletons_lack(ctx) then write_skeletons(ctx) end
  if mega_levels_lack(ctx) then write_mega_levels(ctx) end
  if bosses_lack(ctx) then write_bosses(ctx) end
end
walls.install() -- big Digimon near walls
room.install() -- room to draw (8 MiB)
states.install() -- after the others' on_save
vram.prepare(read_game_file)
-- Bracket pictures in File City's Arena (lib/arena.lua), from the chart
-- icons, uploaded through the evolution scene's buffer (no evolution runs
-- during a tournament).
if R.arena then arena.install(icons, tables.EVL_SCRATCH, tables.EVL_SCRATCH_SIZE) end
do
  local new_types = {}
  for t, b in pairs(built) do
    new_types[#new_types + 1] = t
    if dwrc.options.test_raised then limits.raised_new[t] = true end
  end
  if test_clone then new_types[#new_types + 1] = CLONE end
  table.sort(new_types)
  if R.chart then chart.install(new_types) else dwrc.log("the Digivolution Chart stays the game's on " .. R.title .. " for now: the new Digimon aren't on it") end
end
if dwrc.options.check_evolution then
  evolution.compare(R.partner_tick, 200) -- from partnerTick, every frame in the field
else
  evolution.install()
  evolution.numemon = special.numemon -- Numemon, or Raremon (lib/special.lua)
end
evolution.install_megas() -- Ultimates become Megas (lib/evolution.lua)

-- The special evolutions (lib/special.lua): PlatinumSukamon from the virus
-- bar, Raremon in Numemon's place, KingSukamon after 20 piles of poop.
do
  local ok, why = special.check(function(a) return bin.u32(exe, exe_off(a)) end)
  if ok then
    special.install({ platinum = built[195] and 195, king = built[196] and 196, raremon = built[197] and 197 })
  else
    dwrc.log("the special evolutions are left out: unexpected code at " .. why)
  end
end

-- Long names on the Digimon page squeezed into the box (lib/names.lua):
-- MasterTyrannomon, MetalTyrannomon and PlatinumSukamon were cut off, and a
-- 120-pixel name ran under the specialty icons.
if R.long_names then
  local ok, why = names.check(function(a) return bin.u32(exe, exe_off(a)) end)
  if ok then names.install() else dwrc.log("long names are left as they were: unexpected code at " .. why) end
end

-- Sukamon's hint in File City. Once recruited (trigger 239) he stands on map
-- 179 (MAPHEAD section 179: SET_SCRIPT 162, Sukamon in slot 1), and talking to
-- him runs section 6 of DG.SCN's script 162: two pages, "Let's see what's
-- around here." and "I don't like the toilet, but / everything else seems
-- Ok!". He keeps both and then gives the hint, in the same 182 bytes: the
-- game's text is full-width Shift-JIS (2 bytes a character), and his two
-- pages alone take 176 bytes, so the new section spells them in ASCII,
-- which the American text box also draws, with the same glyphs
-- (drawTextboxStrings: a byte below 0x80 is convertAsciiToJis'd, as the
-- speaker's name is), keeping the game's own apostrophe (81 75). Codes:
-- 0D 00 a new line, 0D 00 00 00 a page's end, 1A 00 the next page (SHOW_TEXTBOX),
-- FE 00 the end. showTextbox copies text 2 bytes at a time and looks for
-- the 0D at the start of a pair, so every line is made an even length (a
-- trailing space); bytes after FE 00 are never reached.
do
  local APOSTROPHE = "\x81\x75"
  local function sjis(s)
    local out = {}
    for c in s:gmatch(".") do
      local b = c:byte()
      local w
      if c == " " then w = 0x8140
      elseif b >= 65 and b <= 90 then w = 0x8260 + b - 65
      elseif b >= 97 and b <= 122 then w = 0x8281 + b - 97
      else w = ({ ["!"] = 0x8149, [","] = 0x8143, ["."] = 0x8142, ["'"] = 0x8175, ["?"] = 0x8148 })[c] end
      out[#out + 1] = string.char(w >> 8, w & 0xFF)
    end
    return table.concat(out)
  end
  local function ascii(s)
    s = s:gsub("'", APOSTROPHE)
    if #s % 2 == 1 then s = s .. " " end
    return s
  end
  local function pages(list, enc) -- each page a list of lines
    local out = {}
    for i, lines in ipairs(list) do
      local p = {}
      for _, l in ipairs(lines) do p[#p + 1] = enc(l) end
      out[#out + 1] = (i > 1 and "\x1A\0" or "") .. table.concat(p, "\x0D\0") .. "\x0D\0\0\0"
    end
    return table.concat(out)
  end
  -- R.sukamon_hint: section 6 of script 162 in each script file (USA DG.SCN
  -- 0x740C6, script 162 at 0x73000). Europe's text box draws full width only
  -- (no ASCII) and the script's slot is full, so there the first page ("Let's
  -- see what's around here.") makes way for a shorter hint after the second
  -- (28 characters at most: "Eating poop helps me digivolve!" didn't fit).
  -- Europe's other languages (DG1..DG4.SCN) keep his lines.
  local lines = { { "Let's see what's around here." }, { "I don't like the toilet, but", "everything else seems Ok!" } }
  local old, new
  if R.names then
    old = "\x1B\x06\x1A\0" .. pages(lines, text.fullwidth) .. "\xFE\0"
    new = "\x1B\x06\x1A\0" .. pages({ lines[2], { "Poop helps me", "digivolve!" } }, text.fullwidth) .. "\xFE\0"
  else
    old = "\x1B\x06\x1A\0" .. pages(lines, sjis) .. "\xFE\0"
    lines[#lines + 1] = { "Eating poop helps", "Sukamon digivolve!" }
    new = "\x1B\x06\x1A\0" .. pages(lines, ascii) .. "\xFE\0"
  end
  if #new < #old then new = new .. string.rep("\0", #old - #new) end
  for _, h in ipairs(R.sukamon_hint) do
    local AT = h.at
    local lba = game_file(h.file)
    local first, last = AT // 2048, (AT + #old - 1) // 2048
    local data = dwrc.disc.read(lba + first, last - first + 1)
    local o = AT - first * 2048
    if #new ~= #old then
      dwrc.log(string.format("Sukamon's lines and hint are %d bytes, more than %d: his hint is left out", #new, #old))
    elseif data:sub(o + 1, o + #old) ~= old then
      dwrc.log("Sukamon's lines in File City aren't where expected: his hint is left out")
    else
      dwrc.disc.write(lba + first, data:sub(1, o) .. new .. data:sub(o + #new + 1))
    end
  end
end

-- The optional fights (lib/fights.lua).
do
  local word = function(a) return bin.u32(exe, exe_off(a)) end
  local ok, why = script.check(word)
  if ok then ok, why = require("lib.battles").check(word) end
  if not ok then
    dwrc.log("the optional fights are left out: unexpected code at " .. why)
  else
    local by_name = {}
    for t, b in pairs(built) do by_name[b.name] = t end
    -- A fight's techniques and its NAME.FIT: the map copy with only their
    -- motions (`moves`: those, {} for a visitor).
    local function fit(f, moves)
      local b, all = built[f.type], {}
      local data = DIGIMON_DATA + (b and (b.techniques and b.techniques.from or b.donor) or f.type) * P.size
      for k = 0, 15 do
        all[k] = b and b.techniques and b.techniques.moves and (b.techniques.moves[k + 1] or 0xFF) or exe:byte(exe_off(data + P.moves + k) + 1)
      end
      f.moves = moves or fights.techniques(all, function(m) return string.unpack("<i2", exe, exe_off(R.tables.MOVE_DATA + 16 * m + 4) + 1) end)
      for i = 1, 4 do f.moves[i] = f.moves[i] or 0xFF end
      local slots = {}
      for i = 1, 4 do if f.moves[i] ~= 0xFF then slots[f.moves[i] - 0x2E] = true end end
      f.file = b and b.file or bin.cstr(exe, exe_off(bin.u32(exe, exe_off(R.tables.PTR_DIGIMON_FILE_NAMES + 4 * f.type))))
      local slim = convert.npc_model(npc_models[f.type].data, slots)
      f.size = #slim
      files.add(f.file .. ".FIT", slim)
    end
    local list = {}
    for _, f in ipairs(fightlist.list) do
      f.type = by_name[f.name] or f.type
      if f.type and f.type < 180 and chart.stage[f.type] ~= 6 then f.type = nil end -- (Phoenixmon, HerculesKabuterimon: Megas in this mod's tree)
      if f.type then
        local loot = {}
        for _, l in ipairs(f.loot) do
          local item = l[1] == "own" and items.item_for(f.type) or l[1]
          if item ~= "own" then loot[#loot + 1] = { item, l[2], l[3] } end
        end
        f.loot = loot
        fit(f)
        list[#list + 1] = f
      else
        dwrc.log("no " .. f.name .. ": its fight is left out")
      end
    end
    script.install()
    local lba = game_file(R.script.file)
    if built[183] then
      local me = { type = 183 }
      fit(me, {})
      fights.visitors = veemon.prepare(me, list, lba)
    end
    -- the King of Sukamon (lib/king.lua), when his model was built
    local boss_of, king
    for t, b in pairs(built) do if b.boss and b.boss.size then boss_of = t end end
    if boss_of then
      king = require("lib.king")
      table.insert(fights.visitors, king.prepare(built[boss_of].boss, boss_of, lba))
    end
    fights.install(list, lba)
    if king then king.install(built[boss_of].boss) end
    require("lib.toytown").install(by_name, lba)
    local cups_ok, cups_why = cups.check(function(_, a) return bin.u32(exe, exe_off(a)) end)
    if cups_ok then cups.install(lba) else dwrc.log("the new cups are left out: unexpected code at " .. cups_why) end
    pools.install(arena_env, cups.themes)
    dwrc.log(#list .. " optional fights ready")
  end
end

-- The new game's first partner (lib/starters.lua).
do
  local starters = require("lib.starters")
  local ok, why = starters.check(function(a) return bin.u32(exe, exe_off(a)) end)
  if not ok then
    dwrc.log("the new starters are left out: unexpected code at " .. why)
  else
    starters.install(function(name)
      for t, b in pairs(built) do if b.name == name then return t end end
      for t = 0, 65 do if game_name(t) == name then return t end end
    end)
  end
end
