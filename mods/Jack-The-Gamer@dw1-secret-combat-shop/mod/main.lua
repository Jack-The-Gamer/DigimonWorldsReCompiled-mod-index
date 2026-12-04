-- DW1 Extra Shops (id dw1-secret-combat-shop: the mod was DW1 Secret Combat
-- Shop until 1.2.0, and keeps its id so installed copies update): shops that
-- open on maps of the game, each kept by a Digimon of DW1 Expanded Roster's
-- when it runs, otherwise by one of the game's own, with the game's shop.
-- * The secret combat shop: once the Arena is open (Greymon joined the city),
--   Wizardmon (Devimon) stands in the Drill Tunnel and sells battle items,
--   among them Super MP, a new item that restores all of the partner's MP
--   (lib/items.lua).
-- * The fish shop: once the player has the Amazing Rod, Ikkakumon (Seadramon)
--   stands on the tip of the ice shelf in Freezeland where Penguinmon waits
--   by its cave, and sells every fish.
-- * File City's own shops sell Giant Meat and Sirloin beside Meat once the
--   Meat farm grows them (see Meat from the farm below).
--
-- Names are dw_decomp's (include/dw/script.h, src/main/script_common.c).
--
-- The combat shop: map 28 (TUNN05, the Drill Tunnel's round floor by the
-- water, where Drimogemon digs), DG.SCN script 29 (Europe DG0.SCN, same
-- number). The Arena: File City's map is one of 24 layouts (180..203, picked
-- by who has joined); those with trigger 205 (Greymon, recruit triggers are
-- 200 + type) have the Arena ring and its door (script 163 section 57, to
-- maps 208/223).
--
-- The fish shop: map 134 (FRZL15), DG.SCN script 129. MAPHEAD places
-- Penguinmon (type 57, slot 0, script id 6, at (1792, 1185) by the cave) until
-- it has joined (trigger 257) and the trading Mojyamon (170, slot 1, script id
-- 7) until its trades are done (107); nothing else, so slot 7 is free. The
-- shopkeeper stands at the shelf's back right edge, (3510, -695), where the
-- user marked it on a screenshot (the camera looks along +x: right on screen
-- is -z, and +x mostly makes things smaller; GsWSMATRIX with the tamer at
-- (2736, 207), projection 772 and drawing offset (260, 113) put that spot at
-- (262, 132)); the tamer walks up to him from the front. The Amazing Rod: trigger 46
-- (TRIGGER_HAVE_AMAZING_ROD). Fish: items 62..67 (Digianchovy, Digisnapper,
-- DigiTrout, Black trout, Digicatfish, Digiseabass) at the game's prices.
--
-- The shopkeepers. Wizardmon and Ikkakumon: DW1 has no model of their own.
-- DW1 Expanded Roster builds them from the player's Digimon World 2 disc as
-- new Digimon types, each with a map copy of its model (NAME.NPC) that its
-- own hooks load for any map script. The type is found by its model's name
-- (WIZA, IKKA) in PTR_DIGIMON_FILE_NAMES (moved by Expanded Roster; its
-- address read from the code that uses it, as DW1 Wild Digimon Randomizer
-- does). A new type's entry: name, 0; kept technique slots (u16 +6); "NPC", 0
-- (+8); the map copy's size (+12). Without Expanded Roster (not installed,
-- switched off, or it couldn't start) the shopkeepers are the game's own
-- story Digimon, checked by their models' names: Devimon, type 130 (Grey
-- Lord's Mansion, EDEV.MMD), and Seadramon, type 134 (ESEA.MMD, 21,956 bytes
-- on both releases). The mod has no dependency on Expanded Roster, and the
-- load order doesn't matter: which one stands there is decided in the game,
-- when the map loads.
--
-- Placing one (as Expanded Roster places its challengers, lib/fights.lua):
-- * When a map has loaded and its head has placed the map's own Digimon, the
--   game asks getScriptSection(map script, 254). On a shop's map that is
--   answered with LOAD_DIGIMON and SET_DIGIMON for the shopkeeper in slot 7,
--   then a JUMP_TO into the script's own section 254, or END_SECTION when it
--   has none.
-- * SET_DIGIMON(type, slot) does nothing unless MAP_DIGIMON_TABLE[slot] names
--   the type, so the record (and NPC_ENTITIES[slot]) is written as
--   scriptSetDigimon starts: standing still (follow mode 1), scriptId TALK.
-- * Talking to him asks the map script for section TALK (no script has one),
--   answered with the shop.
-- * Only when the map's Digimon left room in the heap (his model, its bone
--   data and 3 KB: see need) and a model slot (a map holds four NPC models);
--   otherwise he stays away and the log says why. Map 134 is tight: the
--   game's Penguinmon there is the raisable one's 86 KB model, so the game's
--   heap keeps 65 KB free on USA and 29 KB on Europe (whose heap is 37 KB
--   smaller); Seadramon takes 26 KB. Ikkakumon (72 KB) fits there because
--   Expanded Roster 0.39.0 and up moves the heap into the 8 MiB console's
--   extra RAM, as DW1 Wild Digimon Randomizer does; with an older one he
--   comes once Penguinmon has joined or Mojyamon's trades are done.
--
-- The pieces of script: the map's script is read whole into the 16 KiB
-- MAP_SCRIPT_BUFFER (getScript reads its slot, offsets[n] .. offsets[n + 1],
-- 4 KiB), so the buffer's rest is unused while it is the active script. The
-- pieces are written there, after the slot, each time they are asked for; jump
-- offsets are from the script's start, so they can go back into it. Nothing on
-- the disc changes (other mods edit script 29: DW1 Better EXP).
--
-- The shop: the game's (openShop, CALL_ROUTINE 8, as Coelamon's in File City,
-- script 177): items for sale are the set triggers 0x180 + item, PStat 254 the
-- shopkeeper's scriptId, trigger 3 clear (set: the recycle shop). Neither map
-- is one of SHOP_MAPS, so SHOP_REL.BIN is loaded first: CALL_ROUTINE 35
-- (loadShopLibrary) and WAIT_FOR_ENTITY 214 until it has loaded (script 212
-- does the same). What the shopkeeper says comes from MAPHEAD.SCN by the
-- shopkeeper's type (getShopkeeperLine): a type not in SHOPKEEP_DIGIMON_TYPES
-- gets section 0x4C4, the game's plain shop lines, in the disc's language.
--
-- The rumour (the combat shop's): Yuramon tells File City the rumours (script
-- 162 section 5: the first that applies of a list ordered by the story, else a
-- tour of the island). While the shop is open, talking to it is answered with
-- a copy of its section, in the same buffer room, with the shop's rumour after
-- whichever rumour it tells, or on its own when it has none (see with_rumor);
-- everything else it says is the game's own. Early on Yuramon also stands
-- outside Jijimon's house (script 164 section 9, the tour alone): that one is
-- left as it is.
--
-- The combat shop's items (ITEM_PARA order): 3 Super Recovery Floppy, 8
-- Various, 9 Omnipotent, 12 Super Restore Floppy, 18 Omni Disk, at the game's
-- prices, and Super MP (item 207, 5,000 bits) where Large MP (6) would be: the
-- shop lists items by trigger 0x180 + item, 0..127 only, so the script sets
-- Large MP's and the list's Large MP becomes Super MP (lib/items.lua).
--
-- Meat from the farm: File City's shops sell Meat (item 38) and no other meat:
-- the stall in the square (script 163, File City's 24 layouts, sections 7 and
-- 81) and the General Store (map 216, script 176, section 81) list it with
-- SET_TRIGGER 422 (0x180 + 38) before openShop and clear it with UNSET_TRIGGER
-- 422 after. The Meat farm (script 207 section 11) grows Giant Meat (39) once
-- Palmon has joined the city (trigger 246; its farmer even offers to sell it,
-- for 500 bits each, but nothing does) and Sirloin (40) once Vegiemon has
-- (225), which it checks first, as the farm's next step. So while script 163
-- or 176 is the map's script, setTrigger(422) also sets Giant Meat's trigger
-- (423) once either has joined and Sirloin's (424) once Vegiemon has, and
-- unsetTrigger(422) clears both (only shop lists use triggers 0x180 + item).
-- Prices are the game's (500 and 1,500 bits). Hooks on the functions' first
-- words, so no script is touched and the game's own shop does the rest.
--
-- Nothing is remembered outside the game's RAM, so save states and resets need
-- no care. If anything isn't as expected, nothing happens.

local NAME = "Extra Shops: "
local items = require("lib.items")

-- get_script_section, set_digimon (+4: after its stack frame; DW1 Wild
-- Digimon Randomizer hooks the first word), set_trigger and unset_trigger
-- (a0 = the trigger) with the words they start with;
-- names: the lui/addiu pair that loads PTR_DIGIMON_FILE_NAMES, and the
-- game's own table.
local RELEASES = {
  ["SLUS-01032"] = {
    get_script_section = 0x8010629C, set_digimon = 0x800B6118, set_trigger = 0x801065C0, unset_trigger = 0x801065FC,
    words = { [0x8010629C] = 0x24830002, [0x800B6118] = 0x27BDFFD0, [0x800B611C] = 0xAFBF002C,
      [0x801065C0] = 0x27BDFFE0, [0x801065C4] = 0xAFBF0010, [0x801065FC] = 0x27BDFFE0, [0x80106600] = 0xAFBF0010 },
    map_ptr = 0x80134FB4, active_map_script = 0x80134FC2, current_screen = 0x80134FFE, offset_table = 0x801B7ED8,
    map_digimon_table = 0x8013CB50, npc_entities = 0x80155828, npc_models = 0x80137140, freep = 0x80115A24,
    trigger_base_ptr = 0x80134FB8, names = { 0x800A2120, 0x800A2128, 0x8011D19C },
    data = { 0x800AA374, 0x800AA378, 0x8012CEB4 }, para = { size = 0x34, bones = 20 },
  },
  ["SLES-02914"] = {
    get_script_section = 0x800EDFD8, set_digimon = 0x800BA5F0, set_trigger = 0x800EE4A8, unset_trigger = 0x800EE510,
    words = { [0x800EDFD8] = 0x27BDFFF8, [0x800BA5F0] = 0x27BDFFE0, [0x800BA5F4] = 0xAFBF0018,
      [0x800EE4A8] = 0x27BDFFE0, [0x800EE4AC] = 0xAFBF0014, [0x800EE510] = 0x27BDFFE0, [0x800EE514] = 0xAFBF0014 },
    map_ptr = 0x8013BF38, active_map_script = 0x8013BF16, current_screen = 0x8013BF62, offset_table = 0x80158BF4,
    map_digimon_table = 0x80144118, npc_entities = 0x8016C878, npc_models = 0x8013E134, freep = 0x8011B968,
    trigger_base_ptr = 0x8013BF28, names = { 0x800A1844, 0x800A1848, 0x80123110 },
    data = { 0x8009FE64, 0x8009FE68, 0x80138B5C }, para = { size = 0x20, bones = 0 },
  },
}
local R = RELEASES[dwrc.serial]
if not R then return end

local SLOT = 7                      -- MAP_DIGIMON_TABLE slot (the maps' own Digimon use 0 and 1)
local TALK = 41                     -- the shopkeeper's scriptId (maps use 5..12, 51.., 81..; Expanded Roster's challengers 40)
-- The shops: map (and its script, checked when given), the trigger that opens
-- it, where he stands (x, z on the map) and faces (4096 = a full turn), the
-- items, and who keeps it: Expanded Roster's Digimon by its model's name, else
-- the game's own (type, model name, model size).
local SHOPS = {
  { key = "combat", map = 28, script = 29, open = 205, -- Greymon joined the city
    pos = { 2400, -450 }, rot = 3072,                  -- inside the fence's bend
    items = { 3, 6, 8, 9, 12, 18 },                    -- (6: Large MP's trigger, listed as Super MP)
    roster = { "WIZA", "Wizardmon" }, own = { 130, "EDEV", 54856, "Devimon" }, rumor = true },
  { key = "fish", map = 134, open = 46,                -- the Amazing Rod
    pos = { 3510, -695 }, rot = 1024,                  -- the ice shelf's back right edge, behind and right of Penguinmon
    items = { 62, 63, 64, 65, 66, 67 },                -- every fish
    roster = { "IKKA", "Ikkakumon" }, own = { 134, "ESEA", 21956, "Seadramon" } },
}
local COMBAT = SHOPS[1]
-- File City's shops (map scripts) and what the Meat farm grows, by the
-- recruit triggers that grow it (Palmon 246, Vegiemon 225).
local TOWN = { [163] = true, [176] = true }
local MEAT = 0x180 + 38
local FARM = { { item = 39, grown = { 246, 225 } }, { item = 40, grown = { 225 } } }
local PLAYER = 253
local SIZE, NPC = 0xC4, 0x68        -- MapDigimonEntity, NPCEntity
local RESERVE = 3 * 1024            -- heap left after the model and its bone data (the shop's menus take none)
local MODELS = 4                    -- NPC models a map can hold

-- --- script pieces -----------------------------------------------------------
local function op(...) return string.char(...) end
local function w16(code, v) return string.pack("<BBI2", code, 0, v) end -- an opcode, a zero, a u16

local function placing(t, back)
  return op(0x46, t)                -- LOAD_DIGIMON t
    .. op(0x47, t, SLOT, 0)         -- SET_DIGIMON t SLOT 0
    .. (back and w16(0x16, back) or op(0xFE, 0)) -- JUMP_TO the map's own section 254, or END_SECTION
end

for _, shop in ipairs(SHOPS) do
  local s = {
    op(0x4C, 0, TALK, PLAYER),      -- ENTITY_LOOK_AT_ENTITY
    op(0x4C, 0, PLAYER, TALK),
    w16(0x67, 5),                   -- DELAY 5
    op(0x64, 35),                   -- CALL_ROUTINE 35: loadShopLibrary
    op(0x4A, 214),                  -- WAIT_FOR_ENTITY 214: until it has loaded
  }
  for _, i in ipairs(shop.items) do s[#s + 1] = w16(0x1C, 0x180 + i) end -- SET_TRIGGER
  s[#s + 1] = w16(0x1D, 3)          -- UNSET_TRIGGER 3
  s[#s + 1] = op(0x1E, 0, 254, TALK) -- SET_PSTAT 254 TALK
  s[#s + 1] = op(0x64, 8)           -- CALL_ROUTINE 8: openShop
  for _, i in ipairs(shop.items) do s[#s + 1] = w16(0x1D, 0x180 + i) end -- UNSET_TRIGGER
  s[#s + 1] = op(0xFE, 0)           -- END_SECTION
  shop.code = table.concat(s)
end
-- Text as the game writes its English: full-width Shift-JIS in byte pairs
-- (both releases draw it); "|" starts a new line. The full stop is 81 42 in
-- the American scripts, 81 44 in the European ones (whose font also draws g
-- and p without their tails, as in all its text).
local CHARS = { ["|"] = "\x0D\0", [" "] = "\x81\x40", [","] = "\x81\x43", ["-"] = "\x81\x7C",
  ["."] = dwrc.serial == "SLES-02914" and "\x81\x44" or "\x81\x42" }
local function text(s)
  return (s:gsub(".", function(c)
    if CHARS[c] then return CHARS[c] end
    if c:match("%u") then return string.char(0x82, c:byte() + 0x1F) end
    if c:match("%l") then return string.char(0x82, c:byte() + 0x20) end
    error("no letter for " .. c)
  end)) .. "\x0D\0\0\0"
end
local RUMOR = text("I heard a shady-looking|Digimon has set up shop|in Drill Tunnel.")

local SAY_RUMOR = op(0x1A, 0) .. RUMOR -- SHOW_TEXTBOX

-- Bytes after the slot: placing (16), the shop, Yuramon's section.
local AT_SHOP, AT_RUMOR = 16, 16
for _, shop in ipairs(SHOPS) do AT_RUMOR = math.max(AT_RUMOR, (16 + #shop.code + 3) & ~3) end
local ROOM = AT_RUMOR

-- --- the game's state ----------------------------------------------------------
local function sext16(v) return v >= 0x8000 and v - 0x10000 or v end

local function ref(ctx, r)
  local lui, add = ctx:read32(r[1]), ctx:read32(r[2])
  if (lui >> 26) ~= 0x0F or (add >> 26) ~= 0x09 or ((lui >> 16) & 31) ~= ((add >> 21) & 31) then return r[3] end
  return ((lui & 0xFFFF) << 16) + sext16(add & 0xFFFF)
end

local function in_ram(ctx, a) return a >= 0x80000000 and a < 0x80000000 + ctx:ram_size() end

-- A shop's keeper: his type, his model's size and his name. Expanded Roster's
-- Digimon (and its map copy's size) when DW1 Expanded Roster runs; otherwise
-- the game's own (Devimon: CHDAT/MMD4/EDEV.MMD, 54,856 bytes on both
-- releases); nil if neither is as expected.
local function shopkeeper(ctx, shop)
  local names = ref(ctx, R.names)
  for t = 180, 255 do
    local at = ctx:read32(names + 4 * t)
    if not in_ram(ctx, at) then break end
    if ctx:read_bytes(at, 5) == shop.roster[1] .. "\0" and ctx:read32(at + 8) == 0x0043504E then -- "NPC\0"
      return t, ctx:read32(at + 12), shop.roster[2]
    end
  end
  local own = shop.own
  local at = ctx:read32(names + 4 * own[1])
  if in_ram(ctx, at) and ctx:read_bytes(at, 5) == own[2] .. "\0" then return own[1], own[3], own[4] end
end

local function trigger(ctx, t)
  return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
end

-- What placing a model takes from the heap (as DW1 Wild Digimon Randomizer
-- counts it, matching the heap: Seadramon on map 134 took 26,264 bytes):
-- the file read in whole sectors, then each NPC's bone data (bones x 136 and
-- x 82 bytes), each a malloc3 block with its 8-byte header. Bones from
-- DIGIMON_DATA (boneCount; read through the game's own lui/addiu, as
-- Expanded Roster moves the table); 32 when it doesn't look right.
local function block(bytes) return ((bytes + 7) & ~7) + 8 end
local function need(ctx, t, size)
  local bones = ctx:read32(ref(ctx, R.data) + R.para.size * t + R.para.bones)
  if bones < 1 or bones > 64 then bones = 32 end
  return ((size + 0x7FF) & ~0x7FF) + 8 + block(bones * 136) + block(bones * 82) + RESERVE
end

-- The biggest free block of the game's heap (malloc3's list: {next, size / 8}).
local function room(ctx)
  local start = ctx:read32(R.freep)
  local p, best = start, 0
  for _ = 1, 500 do
    if not in_ram(ctx, p) then break end
    best = math.max(best, ctx:read32(p + 4) * 8)
    p = ctx:read32(p)
    if p == start then break end
  end
  return best
end

local function standing(ctx, t)
  return ctx:read16(R.map_digimon_table + SIZE * SLOT) == t and ctx:read8(R.npc_entities + NPC * SLOT + 0x65) == TALK
end

-- Where the pieces go: after the active script's slot in the map script's buffer.
local function pieces(ctx, base, script, extra)
  local first, after = ctx:read32(R.offset_table + 4 * script), ctx:read32(R.offset_table + 4 * (script + 1))
  local slot = after - first
  if slot <= 0 or slot + ROOM + (extra or 0) + 4 > 0x4000 then return nil end
  return base + ((slot + 3) & ~3)
end

-- The section as the game finds it (offset from the script's start).
local function find(ctx, base, section)
  local at = base + 2
  for _ = 1, 600 do
    local s = ctx:read16(at)
    if s == section then return ctx:read16(at + 2) end
    if s == 0xFFFF then return nil end
    at = at + 4
  end
end

-- MAP_DIGIMON_TABLE and NPC_ENTITIES entries, as loadMapDigimon would fill them
-- for a Digimon standing still (follow mode 1); his stats only matter if a
-- battle's effect ever picks him.
local function write_record(ctx, t, shop)
  local pos = shop.pos
  local e = R.map_digimon_table + SIZE * SLOT
  ctx:write_bytes(e, string.rep("\0", SIZE))
  ctx:write16(e, t)
  ctx:write32(e + 4, 10)                              -- waypoint 0: wait 10
  for i = 0, 7 do ctx:write16(e + 132 + 2 * i, i == 0 and 0 or 0xFFFF) end
  ctx:write_bytes(e + 168, string.pack("<i2i2i2i2i2i2i2", pos[1], 0, pos[2], 0, shop.rot, 0, 0))
  ctx:write8(e + 188, 1)                              -- follow mode 1
  local npc = R.npc_entities + NPC * SLOT
  ctx:write_bytes(npc + 0x38, string.pack("<i2i2i2i2BBBBBBBBi2i2i2i2", 50, 50, 50, 50, 0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 500, 500, 500, 500))
  ctx:write8(npc + 0x56, 1)                           -- charge mode
  ctx:write_bytes(npc + 0x58, string.pack("<i2i2i2i2", pos[1], 0, pos[2], 0))
  ctx:write16(npc + 0x60, 0)                          -- no bits
  ctx:write8(npc + 0x62, 1)
  ctx:write8(npc + 0x64, 0)
  ctx:write8(npc + 0x65, TALK)
end

-- --- hooks -----------------------------------------------------------------------
local warned = {}
local function warn(key, msg)
  if not warned[key] then warned[key] = true dwrc.log(NAME .. msg) end
end

local function code_ok(ctx)
  for a, w in pairs(R.words) do
    if ctx:read32(a) ~= w then
      warn("code", string.format("the game's code at %08X isn't as expected (%08X); the shops stay as they are", a, ctx:read32(a)))
      return false
    end
  end
  return true
end

-- The shop of the map on screen, when a0 is its script.
local function here(ctx, a0)
  if a0 ~= ctx:read32(R.map_ptr) then return nil end
  local map = ctx:read16(R.current_screen)
  for _, shop in ipairs(SHOPS) do
    if shop.map == map and (not shop.script or ctx:read16(R.active_map_script) == shop.script) then return shop end
  end
end

-- Yuramon, the game's teller of rumours (type 43; File City's square, script
-- 162 section 5, and early on outside Jijimon's house, script 164 section 9),
-- is the map Digimon whose scriptId was asked for: the slot that holds type 43
-- with that scriptId.
local YURAMON = 43
local function yuramon(ctx, id)
  for slot = 0, 7 do
    if ctx:read16(R.map_digimon_table + SIZE * slot) == YURAMON and ctx:read8(R.npc_entities + NPC * slot + 0x65) == id then return true end
  end
  return false
end

-- Yuramon's section with the shop's rumour: Yuramon says the first rumour whose
-- IF holds, in story order, else the island tour, which ends "I'll check the
-- rumors. Come back and find out more." The story rumours come first, a long way
-- into the game (bandits, Iceberg Beach, ...), so the shop's line follows each
-- of them (before its END_SECTION); when none holds, a branch of its own says
-- it, then that last line of the tour (the game's own text). That branch goes
-- before `IF pstat[1] >= 6` (Great Canyon's Invisible Bridge, which holds for
-- good from 6 prosperity on, so the branches after it, Machinedramon's, are
-- never reached; the same IF on both releases), or before the tour when there
-- is no such IF; the story rumours are the END_SECTIONs before it. The copy's
-- jumps into the section are moved with it; one to where something goes in
-- lands on it. It is only used while the shop is open, so nothing new needs an
-- IF of its own.
-- `code`: the section's bytes, from offset `start` of the script; `to`: the
-- copy's offset. Returns the copy, or nil for code it doesn't know.
local BRIDGE = "\x19\0\x0A\0\1\6\x18\0"  -- IF pstat[1] >= 6, -> (false)
local function with_rumor(code, start, to, id)
  local function u16(p) return (string.unpack("<I2", code, p + 1)) end
  local n, p = #code, 0
  local ops = {}                      -- {from, to (exclusive), kind}
  while p < n do
    local o, q = code:byte(p + 1), nil
    if o == 0x19 then                 -- IF {op, pad, args}... 0x19
      q = p + 2
      while true do
        local c = code:byte(q + 1)
        q = q + 2
        if c == 0x19 then break end
        local k = c & 0x38
        if k == 0 or k == 8 or k == 0x10 or k == 0x18 then q = q + 2
        elseif k == 0x20 and (c & 7) <= 5 then q = q + ({ 4, 4, 2, 2, 4, 6 })[(c & 7) + 1]
        else return nil end
        if q > n then return nil end
      end
    elseif o == 0x1A then             -- SHOW_TEXTBOX: byte pairs up to 0D 00 00 00
      q = p + 2
      while true do
        if q + 2 > n then return nil end
        local c = code:byte(q + 1)
        if c == 0x0D then
          q = q + 2
          if code:byte(q + 1) == 0 then q = q + 2 break end
        elseif c == 3 then q = q + 4
        else q = q + 2 end
      end
    elseif o == 0x1B or o == 0xFE or o == 0x22 then q = p + 2 -- SET_DIALOG_OWNER, END_SECTION, STORE_DIGIMON_TYPE
    elseif o == 0x16 or o == 0x1C or o == 0x1D or o == 0x1E or o == 0x4C or o == 0x67 then q = p + 4
    else return nil end
    ops[#ops + 1] = { p, q, o }
    p = q
  end
  -- a list of rumours ends with the tour: ..., END_SECTION, [the tour], END_SECTION
  -- (not a list, as early on outside Jijimon's house: "", left as it is)
  local last = ops[#ops]
  if #ops < 3 or last[3] ~= 0xFE or ops[#ops - 1][3] ~= 0x1A then return "" end
  local tour, at = nil, nil
  for i = #ops - 1, 1, -1 do
    if ops[i][3] == 0xFE then tour = ops[i + 1][1] break end
  end
  for _, x in ipairs(ops) do
    if x[3] == 0x19 and code:sub(x[1] + 1, x[1] + #BRIDGE) == BRIDGE then at = x[1] break end
  end
  at = at or tour
  if not at then return "" end
  local signoff = code:sub(ops[#ops - 1][1] + 1, ops[#ops - 1][2])
  -- what goes in, by the offset it goes before: the branch at `at`, and the
  -- shop's line at the end of each story rumour (every END_SECTION before `at`)
  local ins = { [at] = op(0x1B, id) .. SAY_RUMOR .. signoff .. op(0xFE, 0) } -- SET_DIALOG_OWNER, the lines, END_SECTION
  for _, x in ipairs(ops) do
    if x[3] == 0xFE and x[1] < at then ins[x[1]] = op(0x1B, id) .. SAY_RUMOR end
  end
  -- new offsets of the old ones; a jump to an offset where something goes in
  -- lands on what goes in
  local function moved(rel)
    local m = rel
    for o, b in pairs(ins) do if o < rel then m = m + #b end end
    return m
  end
  local function target(t)
    local rel = t - start
    if rel >= 0 and rel <= n then return to + moved(rel) end
    return t
  end
  local out = {}
  for _, x in ipairs(ops) do
    local b = code:sub(x[1] + 1, x[2])
    if ins[x[1]] then out[#out + 1] = ins[x[1]] end
    if x[3] == 0x16 then
      b = b:sub(1, 2) .. string.pack("<I2", target(u16(x[1] + 2)))
    elseif x[3] == 0x19 then          -- the conditions' jump targets
      local parts, q = { b:sub(1, 2) }, 2
      while q < #b do
        local c = b:byte(q + 1)
        local k, len = c & 0x38, 2
        if c ~= 0x19 then
          if k == 0 or k == 8 or k == 0x10 or k == 0x18 then len = 4
          else len = 2 + ({ 4, 4, 2, 2, 4, 6 })[(c & 7) + 1] end
        end
        local e = b:sub(q + 1, q + len)
        if c ~= 0x19 and (k == 0x10 or k == 0x18) then
          e = e:sub(1, 2) .. string.pack("<I2", target((string.unpack("<I2", e, 3))))
        end
        parts[#parts + 1] = e
        q = q + len
      end
      b = table.concat(parts)
    end
    out[#out + 1] = b
  end
  return table.concat(out)
end

-- The section's end: the next section's start, or the script's end.
local function section_end(ctx, base, start, slot)
  local at, stop = base + 2, slot
  for _ = 1, 600 do
    local s, o = ctx:read16(at), ctx:read16(at + 2)
    if s == 0xFFFF then break end
    if o > start and o < stop then stop = o end
    at = at + 4
  end
  return stop
end

-- Talking to Yuramon while the combat shop is open: its section with the rumour.
local function tell(ctx, a0, section)
  if section < 5 or section > 12 or a0 ~= ctx:read32(R.map_ptr) or not trigger(ctx, COMBAT.open) or not yuramon(ctx, section) then return false end
  if not code_ok(ctx) or not shopkeeper(ctx, COMBAT) then return false end
  local script = ctx:read16(R.active_map_script)
  local start = find(ctx, a0, section)
  local at = pieces(ctx, a0, script)
  if not start or not at then return false end
  local slot = ctx:read32(R.offset_table + 4 * (script + 1)) - ctx:read32(R.offset_table + 4 * script)
  local stop = section_end(ctx, a0, start, slot)
  if stop - start > 0x1000 then return false end
  local to = at + AT_RUMOR - a0
  local copy = with_rumor(ctx:read_bytes(a0 + start, stop - start), start, to, section)
  if not copy then
    warn("yuramon", "Yuramon's lines aren't as expected; it says them without the combat shop's rumour")
    return false
  end
  if copy == "" then return false end
  if not pieces(ctx, a0, script, #copy) or to + #copy > 0xFFFF then return false end
  ctx:write_bytes(at + AT_RUMOR, copy)
  ctx:ret(at + AT_RUMOR)
  return true
end

dwrc.on_exec(R.get_script_section, function(ctx)
  local a0, section = ctx:reg("a0"), ctx:reg("a1") & 0xFFFF
  if section ~= 254 and section ~= TALK then return tell(ctx, a0, section) end
  local shop = here(ctx, a0)
  if not shop or not code_ok(ctx) then return false end
  local t, size, who = shopkeeper(ctx, shop)
  if not t then
    warn("type " .. shop.key, string.format("neither %s nor the game's %s is as expected; the %s shop stays closed", shop.roster[2], shop.own[4], shop.key))
    return false
  end
  local at = pieces(ctx, a0, ctx:read16(R.active_map_script))
  if not at then return false end
  if section == 254 then
    if not trigger(ctx, shop.open) or standing(ctx, t) then return false end
    local models = 0
    for k = 0, 4 do if ctx:read32(R.npc_models + 0x1C * k) ~= 0 then models = models + 1 end end
    if models >= MODELS then
      dwrc.log(NAME .. who .. " stays away: the map has " .. models .. " models already")
      return false
    end
    local free = room(ctx)
    local needs = need(ctx, t, size)
    if free < needs then
      dwrc.log(string.format("%s%s stays away: %d KB of room on the map, he needs %d", NAME, who, free // 1024, needs // 1024))
      return false
    end
    warn("who " .. who, who .. " keeps the " .. shop.key .. " shop" .. (who == shop.own[4] and " (DW1 Expanded Roster isn't running)" or ""))
    ctx:write_bytes(at, placing(t, find(ctx, a0, 254)))
    ctx:ret(at)
    return true
  end
  if not standing(ctx, t) then return false end
  ctx:write_bytes(at + AT_SHOP, shop.code)
  ctx:ret(at + AT_SHOP)
  return true
end)

-- Super MP: its tables' entries every frame; the shop's list is the combat
-- shop's while it is open on map 28 with PStat 254 (the shopkeeper) his scriptId.
if type(items) == "table" then
  items.install(function(ctx)
    return ctx:read16(R.current_screen) == COMBAT.map and ctx:read16(R.active_map_script) == COMBAT.script
      and ctx:read8(ctx:read32(R.trigger_base_ptr) + 345 + 254) == TALK
  end)
  dwrc.on_frame(function(ctx) items.frame(ctx) end)
end

-- scriptSetDigimon after its stack frame: a0 = type, a1 = slot
dwrc.on_exec(R.set_digimon + 4, function(ctx)
  if (ctx:reg("a1") & 0xFF) ~= SLOT then return false end
  local map = ctx:read16(R.current_screen)
  for _, shop in ipairs(SHOPS) do
    if shop.map == map then
      local t = shopkeeper(ctx, shop)
      if t and (ctx:reg("a0") & 0xFF) == t and code_ok(ctx) then write_record(ctx, t, shop) end
    end
  end
  return false
end)

-- Meat from the farm: setTrigger / unsetTrigger(422) in File City's shops.
local function farm_meat(ctx, set)
  if (ctx:reg("a0") & 0xFFFF) ~= MEAT or not TOWN[ctx:read16(R.active_map_script)] or not code_ok(ctx) then return false end
  local base = ctx:read32(R.trigger_base_ptr) + 245
  for _, f in ipairs(FARM) do
    local grown = false
    for _, t in ipairs(f.grown) do grown = grown or trigger(ctx, t) end
    local t = 0x180 + f.item
    local at, bit = base + t // 8, 1 << (t % 8)
    if set and grown then ctx:write8(at, ctx:read8(at) | bit)
    elseif not set then ctx:write8(at, ctx:read8(at) & ~bit & 0xFF) end
  end
  return false
end
dwrc.on_exec(R.set_trigger, function(ctx) return farm_meat(ctx, true) end)
dwrc.on_exec(R.unset_trigger, function(ctx) return farm_meat(ctx, false) end)
