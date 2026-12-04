-- DW1 Wild Digimon Randomizer: the wild Digimon on each map become other
-- Digimon of the same stage (Megas apart from Ultimates, see MEGAS) that
-- share at least two of their specialties.
--
-- How Digimon World (USA, SLUS-01032) puts Digimon on a map (dw_decomp names):
-- loadMap reads the map's .MAP file; loadMapEntities (0x800A9A68) copies its
-- 120-byte exit table, then loadMapDigimon(data, mapId) (0x800B5D0C, called
-- from 0x800A9BD0) fills MAP_DIGIMON_TABLE (0x8013CB50, 8 x 0xC4: typeId +0,
-- followMode +0xBC) and NPC_ENTITIES (0x80155828, 8 x 0x68: Stats from +0x38,
-- moves[4] +0x44) from a list of up to 8 Digimon, when the map's MAP_ENTRIES
-- (0x801292D4, 16 bytes, flags +12) flag 0x80 is set. Slots past the list
-- keep the previous map's values (clearMapDigimon only resets the paths).
-- The map's scripts then load a model by type when they need it (script op
-- LOAD_DIGIMON -> scriptLoadModel 0x801069C0, remembered in
-- LOADED_DIGIMON_MODELS 0x801BE7EC and unloaded by scriptUnloadModel
-- 0x80106C08; every model goes at map change) and place slot n with
-- SET_DIGIMON(type, n) (scriptSetDigimon 0x800B6118), which does nothing
-- unless `type` is the slot's typeId. Battles use the placed Digimon with
-- the map's stats.
--
-- An enemy's moves[] are animation numbers 0x2E + k, k an index into its
-- DIGIMON_DATA moves[16] (technique numbers; boneCount +20, level +29,
-- special[3] +30); slot 3 is its finisher (techniques 0x3A and up, used when
-- the finisher gauge fills). MOVE_DATA's specialty is at +9.
--
-- Wild: Digimon that roam and chase (followMode 2 or 12), of a type below 128
-- (128..179 are the game's own copies of the partner Digimon, used for
-- recruits and story fights), Rookie to Ultimate with techniques. Story
-- Digimon and recruits stand still (followMode 1: the Beach's Coelamon,
-- Seadramon, Palmon) and stay. So do the few that roam like wild ones but
-- belong to the story (STORY, by map and script id: Geko Swamp's Otamamon,
-- whose talk starts the scene that opens the way to ShogunGekomon; the
-- Drill Tunnel's and the Ogre Fortress's Agumon that fight beside Ogremon), and a
-- few that stand but are wild (STANDING: say a line, then fight like the
-- others) are wild too. A type that also has a non-wild Digimon on the map
-- stays (they share one loaded model), unless STORY keeps only that slot
-- (the Ogre Fortress's guards change, its two that fight beside Ogremon don't;
-- Factorial Town's wild Guardromon change, its remodelling shop doesn't;
-- Geko Swamp's Gekomon change, the ones in the scene after Otamamon don't).
--
-- The mod: after loadMapDigimon (hook at 0x800A9BD8) it marks the wild slots
-- in typeId's padding (+2: 0x4000 | type; the game never uses it, and save
-- states keep it), the map's list length in slot 0's padding (+194, with
-- 0x5A at +195) and the map number in slot 1's (+194). When a script loads a wild type's model, it picks a
-- replacement for each slot of that type (see "One type, several Digimon"), writes it
-- to typeId, marks them 0x8000 | original type and turns their moves into
-- the new Digimon's own (the same technique where it has it, otherwise one
-- of its own of the same kind, its finisher for a finisher). With Random
-- techniques (option), every wild Digimon's regular slots, also those of one
-- that stays itself, then get techniques drawn from all its own that its
-- model can play, per Digimon and visit (per area with Fixed). Stats (unless
-- Rebalance is on, see "Rebalance"), bits and behaviour stay the map's, drops the
-- original's (plus a rare DV item: see "Drops"). LOAD_DIGIMON and UNLOAD_DIGIMON with the
-- original type then get every replacement of it, SET_DIGIMON the slot's.
--
-- One type, several Digimon: a map's scripts load a type's model once
-- (scriptLoadModel(type): LOADED_DIGIMON_MODELS[first free] = type, then
-- loadMMD, which shares one NPC_MODELS entry per type: 5 entries of 0x1C at
-- 0x80137140, useCount +0) and place each slot of that type with it. So
-- each slot gets its own pick while the NPC_MODELS entries and the heap
-- still hold them (slots after the first take a Digimon not picked yet,
-- else one of the type's picks again), and the hook on scriptLoadModel
-- calls it once per replacement: it sets a0 to the first and ra to
-- scriptLoadModel itself, so each return comes back to its first
-- instruction for the next one, the last returning to the caller.
-- scriptUnloadModel the same way. A type with a slot that stays (STORY
-- "slot") also loads its own model, last in the chain. Where the chain is (original type,
-- index, which function, caller's ra) is kept in the padding of slots 2..5
-- (+194), so a save state taken during a load (loadMMD reads the disc over
-- several frames) carries on.
--
-- Memory: NPC models (and each NPC's bone data: boneCount x 136 + 82 bytes)
-- come from the heap (malloc3; K&R free list, freep at 0x80115A24, headers
-- {next, size in 8-byte units}, taken from the top). A map's scripts load
-- only some of its listed Digimon on a visit (Gear Savanna lists six kinds
-- and loads two), and which ones isn't known in advance, so a replacement
-- may take as much heap as the original (model + bone data) did, and more
-- only when the largest free block still holds every model of the map not
-- loaded yet, every NPC's bone data and a margin. Model sizes come from
-- FILE_OFFSET_TABLE (0x8011FE1C, {sector, size, name*}). A replacement of
-- the game's own loads a light copy of its model (see "Light copies"), and
-- once a map's loads are known (see "Learning") only the models its
-- scripts loaded before are counted, plus the biggest of the others.
--
-- The 8 MiB heap (Re:Compiled 1.10, `[hardware] ram_mib = 8`): the game's
-- heap is 197 KB (initializeHeap 0x800EEBDC: InitHeap3(_end + 16, up to
-- 64 KiB below the stack top), 0x801BFB70..0x801EFF00) and every NPC model
-- and its bone data come from it. With a development console's 8 MiB, the
-- heap moves to 0x80200000..0x80800000 (6 MiB; nothing else of the game's
-- is there), so a replacement's model always fits beside the rest. Hooked
-- at InitHeap3's third instruction (0x80090F2C: a0 and a1 untouched so far)
-- rather than its first (0x80090F24), where DW1 Expanded Roster places its
-- tables and starts the heap after them: its hook runs first, whatever the
-- load order, and its tables stay where it put them. The room checks below
-- stay (the NPC_MODELS entries still count: see model_slots), they just pass.
-- DW1 Expanded Roster 0.39.0 and up moves the heap too, at the same
-- instruction and to the same place, with the same mark for the room to draw:
-- whichever mod loads first moves it, and this hook then only renews the seed.
--
-- Fixed (option) draws from a seed kept in the console's RAM above the
-- heap (SEED_AT: "RSD1", then the seed), so save states carry it, and kept
-- with each game save by dwrc.save_ram (a side file beside the memory card):
-- the game setting its heap up (power on, reset) writes a new one for a New
-- Game, a loaded save brings its own back, and a save made before 0.6.0
-- takes the seed all saves shared then (dwrc.data.seed), so its File Island
-- stays the same.
--
-- DW1 Expanded Roster: that mod moves the per-Digimon tables (and raises the
-- type limit) and rewrites the game's code to use them, so the tables are
-- read through the game's own instructions: DIGIMON_DATA (lui/addiu at
-- 0x800AA374/8), PTR_DIGIMON_FILE_NAMES (0x800A2120/8), MOVE_DATA
-- (0x800BC3F0/8) and the NPC model limit (slti at 0x800A1F98; Europe's
-- places: see "Releases"). Its new
-- Digimon join the pool (option). Its files aren't in FILE_OFFSET_TABLE: it
-- loads a smaller copy of each new Digimon's model on a map (NAME.NPC: only
-- the animations a wild Digimon plays, its finisher and up to three other
-- techniques) and describes that copy in the file name's 16 bytes (name,
-- kept technique slots u16 at +6, "NPC" at +8, size at +12); without that (versions
-- up to 0.11.0) a new Digimon counts as the largest model a partner can
-- have. None of its hooks share an address with these.
--
-- Releases: the addresses above are the USA release's. Digimon World
-- (Europe, SLES-02914) has the same code and tables at other addresses
-- (found by name in dw_decomp's config/eu symbols), but its executable was
-- compiled with less optimisation, so every hook spot and checked word was
-- found again in its own code: loadMapEntities keeps loadMapDigimon's
-- arguments on its stack (data sp+40, map sp+44) rather than in s3/s5;
-- scriptLoadModel reaches loadMMD through loadNPCModel and thunkLoadMMD as
-- real calls (each with its own frame) rather than jumps, so a map
-- script's load is told by both return addresses; loadMMD keeps the path at
-- sp+44 and the type in s2; startTournament passes sp+56. Its DigimonPara
-- has no name (32 bytes): names are full-width Shift-JIS strings behind
-- DIGIMON_NAMES, a table of its own that DW1 Expanded Roster (0.26.0 and up
-- run on Europe) moves like the others, its new Digimon's names included, so
-- there are four tables to read through the game's instructions there:
-- DIGIMON_DATA (renderDigimon), PTR_DIGIMON_FILE_NAMES and the NPC model
-- limit (loadMMD; its slti compares s2), MOVE_DATA (renderDigimonMovesView)
-- and DIGIMON_NAMES (renderDigimonStatsView). Expanded Roster's own hooks
-- there are at 0x800A18B8 (loadMMD's path, the instruction before this
-- mod's), 0x800A2E10 (lookupFileTable) and 0x80091074 (InitHeap3). Types up
-- to 255 pass: loadNPCModel and startTournament take them as unsigned bytes,
-- loadMMD and scriptSetDigimon compare whole numbers, and the stadium, which
-- draws the names here (bracket and introductions), reads them through
-- DIGIMON_NAMES too.

local RELEASES = {
  ["SLUS-01032"] = {
    name = "USA",
    -- after loadMapEntities' `jal loadMapDigimon` (data in s3, map in s5)
    post_load = 0x800A9BD8, jal_load_map_digimon = 0x0C02D743,
    map_args = function(ctx) return ctx:reg("s3"), ctx:reg("s5") & 0xFFFF end,
    script_load_model = 0x801069C0, script_unload_model = 0x80106C08, script_set_digimon = 0x800B6118,
    first_words = { 0x27BDFFE8, 0x27BDFFE8, 0x27BDFFD0 },  -- addiu sp, sp, -N of each
    map_digimon_table = 0x8013CB50, npc_entities = 0x80155828, loaded_digimon_models = 0x801BE7EC,
    npc_models = 0x80137140, map_entries = 0x801292D4, freep = 0x80115A24, file_offset_table = 0x8011FE1C,
    original_types = 0x8012A84C,  -- ORIGINAL_DIGIMON_TYPES: s16 per type below 180, -1 = itself
    -- DigimonPara: name[20] first; byte offsets of boneCount, level, special[3], moves[16]
    para = { size = 0x34, name = 0, bones = 20, level = 29, special = 30, moves = 35 },
    -- the tables, read through the game's own `lui`/`addiu` (Expanded Roster moves them)
    refs = {
      data = { 0x800AA374, 0x800AA378, 0x8012CEB4 },
      names = { 0x800A2120, 0x800A2128, 0x8011D19C },  -- PTR_DIGIMON_FILE_NAMES
      moves = { 0x800BC3F0, 0x800BC3F8, 0x8012623C },
    },
    limit_slti = { 0x800A1F98, 0x2A21 },  -- loadMMD: slti at, s1, 180
    init_heap3 = 0x80090F24,
    -- loadMMD's NPC branch: `sb v0, 49(sp)`, `jal lookupFileSize`, `addiu a0, sp, 40`
    path_built = 0x800A2190, path_words = { [0x800A218C] = 0xA3A20031, [0x800A2190] = 0x0C028CB3, [0x800A2194] = 0x27A40028 },
    path_at = 40, path_type = "s1",
    -- loadNPCModel and thunkLoadMMD are jumps: loadMMD's saved ra is scriptLoadModel's
    from_script = function(ctx, sp) return ctx:read32(sp + 36) == 0x80106A04 end,
    lookup_file_table = 0x800A31F8, lookup_words = { 0x27BDFFD8, 0xAFBF0020 }, lookup_frame = 40,
    pool_read = 0x800E6980, pool_word = 0x24540002,  -- addiu s4, v0, 2
    std_done = { 0x800E6C1C, 0x00028400 },  -- sll s0, v0, 16: STD_tournamentMain's result
    call_std = 0x800E6C14, call_std_words = { [0x800E6C14] = 0x0C015E76, [0x800E6C18] = 0x27A4003C },  -- jal STD_tournamentMain; addiu a0, sp, 60
    std_arg = 60,
    game_state = 0x80134F0A,
    trigger_base_ptr = 0x80134FB8,  -- see "Fights that come back": trigger t = bit t % 8 of [ptr] + 245 + t // 8
    current_exit = 0x80134DAA,      -- CURRENT_EXIT (u8): the exit the tamer arrives by
    -- see "Walls": checkMapCollisionX, checkMapCollisionZ (one spot per side), entityCheckCombatArea
    walls = { { 0x800C0BF0, 0x00603021, "v1" }, { 0x800C0DAC, 0x8C440000, "v1" }, { 0x800C0DC4, 0x8C440000, "v1" }, { 0x800D36D8, 0x1000004F, "v0" } },
    partner_type = 0x801557A8,  -- PARTNER_ENTITY: Entity.type (s32) first
    -- see "Room to draw": GsSetWorkBase (lui at; jr ra; sw a0, GsOUT_PACKET_P), GS_WORK_BASES, the old heap's end
    set_work_base = { 0x80098C28, 0x3C018013, 0x03E00008, 0xAC246FE4 }, work_bases = 0x8015DBA8, old_heap_end = 0x801EFF00,
    -- see "Names in their words": showTextbox, its `jr ra` and words checked there, TEXTBOX_DATA, TEXTBOX_LINES_PTR, the line size; CHAR_TO_GLYPH_TABLE, GLYPH_DATA, NUM_GLYPHS
    textbox = { entry = 0x80101688, ret = 0x80101DE0,
      words = { [0x80101688] = 0x27BDFFC8, [0x8010168C] = 0xAFBF0030, [0x80101DE0] = 0x03E00008, [0x80101DE4] = 0x27BD0038 },
      data = 0x801BE80C, lines = 0x80134FBC, line = 64, glyphs = { 0x801307E0, 0x80130880, 79 } },
    -- see "Drops": handleBattleEndBox after `jal battleStatsGainsAndDrops` (`addiu a0, sp, 36` in its
    -- delay slot), `lw a0, 0(v0)` + `jal BTL_appendItemDroppedText`, the word after them; the game's variables
    drops = { after = 0x800ED794, list = 36, text = 0x800ED808, text_done = 0x800ED810,
      words = { [0x800ED78C] = 0x0C03B3BA, [0x800ED790] = 0x27A40024, [0x800ED794] = 0x2402FFB2,
        [0x800ED804] = 0x8C440000, [0x800ED808] = 0x0C018A47, [0x800ED810] = 0x22100001 },
      enemy_count = 0x80134D6C, combat = 0x80134D4C, screen = 0x80134DA8, entities = 0x8012F344,
      evo_targets = 0x80127C5C, functions = { 0x800DE1D8, 0x800DE1DC, 0x80127C88 }, handle_evo = 0x800C3860 },
  },
  ["SLES-02914"] = {
    name = "Europe",
    -- after `lw a0, 40(sp)`, `lh a1, 44(sp)`, `jal loadMapDigimon`, nop
    post_load = 0x800AB3AC, jal_load_map_digimon = 0x0C02E78A,
    map_args = function(ctx) local sp = ctx:reg("sp") return ctx:read32(sp + 40), ctx:read16(sp + 44) end,
    script_load_model = 0x800EEB1C, script_unload_model = 0x800EEDDC, script_set_digimon = 0x800BA5F0,
    first_words = { 0x27BDFFE0, 0x27BDFFE0, 0x27BDFFE0 },
    map_digimon_table = 0x80144118, npc_entities = 0x8016C878, loaded_digimon_models = 0x8016552C,
    npc_models = 0x8013E134, map_entries = 0x801328E0, freep = 0x8011B968, file_offset_table = 0x80125F44,
    original_types = 0x8013AA8C,
    para = { size = 0x20, bones = 0, level = 9, special = 10, moves = 15 },
    refs = {
      data = { 0x8009FE64, 0x8009FE68, 0x80138B5C },
      names = { 0x800A1844, 0x800A1848, 0x80123110 },
      moves = { 0x800C2308, 0x800C230C, 0x8012FCB8 },
      shown = { 0x800C14AC, 0x800C14B0, 0x8013A1DC },  -- DIGIMON_NAMES: char * per type
    },
    limit_slti = { 0x800A1640, 0x2A41 },  -- loadMMD: slti at, s2, 180
    init_heap3 = 0x80091074,
    -- `sb v0, 53(sp)`, `addiu a0, sp, 44`, `jal lookupFileSize`
    path_built = 0x800A18BC, path_words = { [0x800A18B4] = 0xA3A20035, [0x800A18B8] = 0x27A4002C, [0x800A18BC] = 0x0C028BC1 },
    path_at = 44, path_type = "s2",
    -- loadMMD (frame 88, ra at +36) <- thunkLoadMMD (frame 24, ra at +16) <- loadNPCModel,
    -- whose one caller is scriptLoadModel
    from_script = function(ctx, sp) return ctx:read32(sp + 36) == 0x8009FD54 and ctx:read32(sp + 88 + 16) == 0x800BA508 end,
    lookup_file_table = 0x800A2E10, lookup_words = { 0x27BDFFE0, 0xAFBF001C }, lookup_frame = 32,
    pool_read = 0x80102440, pool_word = 0x24520002,  -- addiu s2, v0, 2
    std_done = { 0x801027D4, 0x00021400 },  -- sll v0, v0, 16: STD_tournamentMain's result
    call_std = 0x801027CC, call_std_words = { [0x801027C8] = 0x27A40038, [0x801027CC] = 0x0C015F1C },  -- addiu a0, sp, 56; jal STD_tournamentMain
    std_arg = 56,
    game_state = 0x8013C0DA,
    trigger_base_ptr = 0x8013BF28, current_exit = 0x8013BE83,
    walls = { { 0x800C7780, 0xA7A20016, "v0" }, { 0x800C79D4, 0xA7A20016, "v0" }, { 0x800DB490, 0xA7A20036, "v0" } },
    partner_type = 0x8016C7F8,
    set_work_base = { 0x8009788C, 0x3C018014, 0x03E00008, 0xAC24DFC4 }, work_bases = 0x80174C38, old_heap_end = 0x801EFF00,
    -- its `jr ra` comes after the stack is given back; letters 8 wide, the rest 12 (no width table)
    textbox = { entry = 0x800F1794, ret = 0x800F2184,
      words = { [0x800F1794] = 0x27BDFFD0, [0x800F1798] = 0xAFBF001C, [0x800F2180] = 0x27BD0030, [0x800F2184] = 0x03E00008 },
      data = 0x8016554C, lines = 0x8013BF34, line = 80 },
    -- `addiu a0, sp, 36` before the jal, a nop after it
    drops = { after = 0x801134B4, list = 36, text = 0x80113534, text_done = 0x8011353C,
      words = { [0x801134A8] = 0x27A40024, [0x801134AC] = 0x0C044A7B, [0x801134B4] = 0x2402FFB2,
        [0x80113530] = 0x8C440000, [0x80113534] = 0x0C019703, [0x8011353C] = 0x22100001 },
      enemy_count = 0x8013BE3C, combat = 0x8013BE1C, screen = 0x8013BE85, entities = 0x8013A4AC,
      evo_targets = 0x801310D8, functions = { 0x800E7B58, 0x800E7B5C, 0x80131104 }, handle_evo = 0x800CB464 },
  },
}
local R = RELEASES[dwrc.serial]
if not R then
  dwrc.log("DW1 Wild Randomizer: made for Digimon World (USA, SLUS-01032; Europe, SLES-02914); this disc is " .. tostring(dwrc.serial) .. ", so it does nothing")
  return
end

local POST_LOAD = R.post_load
local JAL_LOAD_MAP_DIGIMON = R.jal_load_map_digimon   -- at POST_LOAD - 8
local SCRIPT_LOAD_MODEL, SCRIPT_UNLOAD_MODEL, SCRIPT_SET_DIGIMON = R.script_load_model, R.script_unload_model, R.script_set_digimon
local FIRST_WORDS = { [SCRIPT_LOAD_MODEL] = R.first_words[1], [SCRIPT_UNLOAD_MODEL] = R.first_words[2], [SCRIPT_SET_DIGIMON] = R.first_words[3] }

local MAP_DIGIMON_TABLE, MAP_DIGIMON_SIZE, FOLLOW_MODE, LIST_LENGTH = R.map_digimon_table, 0xC4, 0xBC, 194
local NPC_ENTITIES, NPC_SIZE, NPC_MOVES, NPC_SCRIPT_ID = R.npc_entities, 0x68, 0x44, 0x65
local LOADED_DIGIMON_MODELS = R.loaded_digimon_models
local NPC_MODELS, NPC_MODEL_SIZE, NPC_MODEL_COUNT = R.npc_models, 0x1C, 5
local MAP_ENTRIES = R.map_entries
local FREEP = R.freep
local FILE_OFFSET_TABLE = R.file_offset_table
local VANILLA_ORIGINAL_TYPES = R.original_types

local REFS = R.refs
local LIMIT_SLTI, LIMIT_SLTI_HIGH, VANILLA_TYPES = R.limit_slti[1], R.limit_slti[2], 180

local PARA = R.para
local MAX_MODEL = 0x18800       -- the partner model buffer: no Digimon's model is bigger
local NPC_TAG = 0x0043504E      -- "NPC\0": Expanded Roster's map copy of a model, its size after it
local ARENA_TAG = 0x41          -- "A" at +5: Expanded Roster draws it in the Arena's bracket
local MARGIN = 0x2000           -- heap kept free beyond what the map still needs
local WILD, CHOSEN, GONE, LIST_SIGN = 0x4000, 0x8000, 0x2000, 0x5A
local CHAIN_SIGN, CHAIN_LOAD, CHAIN_UNLOAD = 0x5B, 1, 2

local EVERY_VISIT = dwrc.options.reroll ~= "Fixed"
local WITH_ROSTER = dwrc.options.expanded_roster ~= false
local RANDOM_TECHNIQUES = dwrc.options.techniques ~= "Matched"
local ARENA = dwrc.options.arena ~= false
local REBALANCE = dwrc.options.rebalance == true

if not dwrc.data.seed then
  dwrc.data.seed = math.random(1, 0x7FFFFFFF)
  dwrc.save()
end
-- The 8 MiB heap and Fixed's seed above it (see the top).
local INIT_HEAP3_ARGS_READ = R.init_heap3 + 8   -- InitHeap3: `beq a1, zero` after `beq a0, zero; nop`
local INIT_HEAP3_WORDS = { [R.init_heap3] = 0x10800015, [R.init_heap3 + 8] = 0x10A00013 }
local SEED_AT, SEED_SIGN = 0x807FFFF0, 0x31445352   -- "RSD1", then the seed
local BIG_HEAP, BIG_HEAP_END = 0x80200000, SEED_AT

local ROOM_AT, ROOM_SIGN = SEED_AT + 8, 0x314D4F52   -- "ROM1", then the second packet buffer (see "Room to draw")

local function set_seed(ctx, seed)
  ctx:write32(SEED_AT, SEED_SIGN)
  ctx:write32(SEED_AT + 4, seed)
end

-- Fixed's seed: this playthrough's (a 2 MiB console has no room above the
-- heap: the seed all saves shared before 0.6.0).
local function fixed_seed(ctx)
  if ctx:ram_size() < 0x800000 then return dwrc.data.seed end
  if ctx:read32(SEED_AT) ~= SEED_SIGN then set_seed(ctx, math.random(1, 0x7FFFFFFF)) end
  return ctx:read32(SEED_AT + 4)
end

dwrc.save_ram(SEED_AT, 8)
dwrc.on_save(function(ctx, info)
  if info.event ~= "loaded" or ctx:ram_size() < 0x800000 then return end
  -- found: dwrc.save_ram put the save's own seed back already
  if not info.found then set_seed(ctx, dwrc.data.seed) end
  dwrc.log(string.format("DW1 Wild Randomizer: %s loaded, %s", info.file, info.found and "with its own Fixed seed" or "with the seed saves shared before 0.6.0"))
end)
local room_for_drawing  -- see "Room to draw"
dwrc.on_exec(INIT_HEAP3_ARGS_READ, function(ctx)
  for a, w in pairs(INIT_HEAP3_WORDS) do
    if ctx:read32(a) ~= w then return false end
  end
  if 0x80000000 + ctx:ram_size() < BIG_HEAP_END then
    dwrc.log("DW1 Wild Randomizer: the console has 2 MiB of RAM; the heap stays the game's")
    return false
  end
  local start, size = ctx:reg("a0"), ctx:reg("a1")
  if start >= BIG_HEAP then                   -- moved already: DW1 Expanded Roster 0.39.0 and up, loaded first,
    set_seed(ctx, math.random(1, 0x7FFFFFFF)) -- moves it the same way (and writes the room's mark)
    return false
  end
  ctx:set_reg("a0", BIG_HEAP)
  ctx:set_reg("a1", BIG_HEAP_END - BIG_HEAP)
  set_seed(ctx, math.random(1, 0x7FFFFFFF))  -- a New Game's own, until a save is loaded
  room_for_drawing(ctx, start)
  dwrc.log(string.format("DW1 Wild Randomizer: the heap moves from %08X (%d KB) to %08X (%d KB)", start, size // 1024, BIG_HEAP, (BIG_HEAP_END - BIG_HEAP) // 1024))
  return false
end)
local visit = 0                            -- counts map loads (Every visit)
local session = math.random(0, 0x7FFFFFFF)  -- so each play session differs

-- Numbers ---------------------------------------------------------------------

local function mix(x)
  x = x ~ (x >> 33)
  x = x * 0xFF51AFD7ED558CCD
  x = x ~ (x >> 33)
  x = x * 0xC4CEB9FE1A85EC53
  return x ~ (x >> 33)
end

local function sext16(v) return v >= 0x8000 and v - 0x10000 or v end
local function padded(size) return (size + 0x7FF) & ~0x7FF end
local function block(bytes) return ((bytes + 7) & ~7) + 8 end  -- one malloc3 with its header

-- `lui r, hi` + `addiu r, r, lo` -> the address, or the game's own when the
-- words aren't that.
local function ref(ctx, r)
  local lui, add = ctx:read32(r[1]), ctx:read32(r[2])
  if (lui >> 26) ~= 0x0F or (add >> 26) ~= 0x09 or ((lui >> 16) & 31) ~= ((add >> 21) & 31) then return r[3] end
  return ((lui & 0xFFFF) << 16) + sext16(add & 0xFFFF)
end

local function cstring(ctx, at, max)
  if at < 0x80000000 or at >= 0x80000000 + ctx:ram_size() then return "" end
  return ctx:read_bytes(at, max or 24):match("^[^%z]*")
end

-- Models' animations ---------------------------------------------------------------
--
-- An MMD is {u32 TMD offset, u32 animation table offset}, the TMD, then the
-- table (u32 offsets from the table, 0 = none; the first is the table's
-- size). A Digimon that walks the field and fights needs the animations the
-- game's own wild Digimon all have: 0 1 2 4 19 33-37 40-44, and 0x2E + k for
-- each technique k it uses. The game's copies of the partner Digimon
-- (128..179) were cut down for their own scenes: Kuwagamon's (EKUW.MMD) has
-- 28 animations and fell apart in a battle. Read from the disc while the mod
-- loads (CHDAT\MMD0..5); Expanded Roster's models (added past the disc's end)
-- carry a partner's whole animation table.

local NEEDED_ANIMS = { 0, 1, 2, 4, 19, 33, 34, 35, 36, 37, 40, 41, 42, 43, 44 }
local anims = {}   -- "AGUM.MMD" -> { [index] = true }
local mmd_at = {}  -- "AGUM.MMD" -> its directory entry {lba, size}

local function u32(s, o) return string.unpack("<I4", s, o + 1) end

local function directory(lba, size)
  local data, out, o = dwrc.disc.read(lba, (size + 2047) // 2048), {}, 0
  while o < #data do
    local len = data:byte(o + 1)
    if len == 0 then
      o = (o // 2048 + 1) * 2048
    else
      local name = data:sub(o + 34, o + 33 + data:byte(o + 33)):gsub(";1$", "")
      out[name] = { lba = u32(data, o + 2), size = u32(data, o + 10), dir = (data:byte(o + 26) & 2) ~= 0 }
      o = o + len
    end
  end
  return out
end

local function read_animation_tables()
  local pvd = dwrc.disc.read(16, 1)
  if pvd:sub(2, 6) ~= "CD001" then return end
  local chdat = directory(u32(pvd, 156 + 2), u32(pvd, 156 + 10)).CHDAT
  if not chdat then return end
  for name, d in pairs(directory(chdat.lba, chdat.size)) do
    if d.dir and name:match("^MMD%d$") then
      for file, f in pairs(directory(d.lba, d.size)) do
        if file:match("%.MMD$") and f.size >= 16 then
          local at = u32(dwrc.disc.read(f.lba, 1), 4)
          if at < f.size then
            local s = dwrc.disc.read(f.lba + at // 2048, 2)
            local o = at % 2048
            local n = math.min(u32(s, o) // 4, (#s - o) // 4, 128)
            local present = {}
            for i = 0, n - 1 do
              if u32(s, o + 4 * i) ~= 0 then present[i] = true end
            end
            anims[file] = present
            mmd_at[file] = f
          end
        end
      end
    end
  end
end

local ok, err = pcall(read_animation_tables)
if not ok then
  anims = {}
  dwrc.log("DW1 Wild Randomizer: couldn't read the models' animations: " .. tostring(err))
end

-- Light copies -----------------------------------------------------------------------
--
-- The partner Digimon's models (Greymon's GREY.MMD: 93 KB) also hold their
-- care, training and menu motions, which a wild Digimon never plays. While
-- the mod loads, each model that can walk and fight gets a light copy
-- (NAME.WLD, added past the disc's end): the same TMD, the animations
-- above and every technique slot (0x2E..0x3D), the other motions left out,
-- when that saves at least 4 KB. A map script's load of a model only wild
-- Digimon of this map use (a replacement; no story Digimon of that type
-- there) reads the copy: loadMMD's NPC branch (0x800A1F68) has built the
-- path CHDAT\MMDn\NAME.MMD at sp+40 (type in s1) by the `jal
-- lookupFileSize` at 0x800A2190, hooked there (DW1 Expanded Roster hooks
-- 0x800A2188 for its own models), and lookupFileTable (0x800A31F8: `addiu
-- sp,sp,-40` first, so hooked at its second instruction, 0x800A31FC, after
-- Expanded Roster's at its first) answers NAME.WLD.

local SAVES_AT_LEAST = 4096
local light = {}   -- "GREY.MMD" -> { name = "GREY.WLD", lba, size }
local light_names = {}  -- "GREY.WLD" -> that entry

-- The motions no table entry plays any more left out: the rest in order,
-- each 4-aligned, the table pointed at their new places (`starts`: every
-- entry's original offset, for the motions' extents). From DW1 Expanded
-- Roster's lib/convert.lua.
local function prune_anims(anims_, count, starts)
  local table_, seen, bounds, used = {}, {}, {}, {}
  for a = 0, count - 1 do table_[a] = string.unpack("<I4", anims_, 4 * a + 1) end
  for a = 0, count - 1 do
    for _, o in ipairs({ starts[a] or 0, table_[a] }) do
      if o ~= 0 and not seen[o] then seen[o] = true; bounds[#bounds + 1] = o end
    end
    if table_[a] ~= 0 then used[table_[a]] = true end
  end
  table.sort(bounds)
  bounds[#bounds + 1] = #anims_
  local parts, len, moved = { anims_:sub(1, 4 * count) }, 4 * count, {}
  for i = 1, #bounds - 1 do
    local a, b = bounds[i], bounds[i + 1]
    if used[a] then
      local pad = (4 - len % 4) % 4
      parts[#parts + 1] = string.rep("\0", pad)
      len = len + pad
      moved[a] = len
      parts[#parts + 1] = anims_:sub(a + 1, b)
      len = len + (b - a)
    end
  end
  local out = table.concat(parts)
  local words = {}
  for a = 0, count - 1 do words[#words + 1] = string.pack("<I4", table_[a] ~= 0 and moved[table_[a]] or 0) end
  return table.concat(words) .. out:sub(4 * count + 1)
end

local function light_model(mmd)
  local anim_at = u32(mmd, 4)
  local anims_ = mmd:sub(anim_at + 1)
  local count = u32(anims_, 0) // 4
  local wanted, offs, words = {}, {}, {}
  for _, a in ipairs(NEEDED_ANIMS) do wanted[a] = true end
  for k = 0, 15 do wanted[0x2E + k] = true end
  for a = 0, count - 1 do
    offs[a] = u32(anims_, 4 * a)
    words[#words + 1] = string.pack("<I4", wanted[a] and offs[a] or 0)
  end
  return mmd:sub(1, anim_at) .. prune_anims(table.concat(words) .. anims_:sub(4 * count + 1), count, offs)
end

local function build_light_copies()
  local made, saved = 0, 0
  for file, f in pairs(mmd_at) do
    local ready = true
    for _, i in ipairs(NEEDED_ANIMS) do ready = ready and anims[file][i] == true end
    if ready then
      local mmd = dwrc.disc.read(f.lba, (f.size + 2047) // 2048):sub(1, f.size)
      local copy = light_model(mmd)
      if #copy + SAVES_AT_LEAST <= f.size then
        local entry = { name = file:sub(1, -5) .. ".WLD", size = #copy }
        entry.lba = dwrc.disc.append(copy)
        light[file], light_names[entry.name] = entry, entry
        made, saved = made + 1, saved + f.size - #copy
      end
    end
  end
  dwrc.log(string.format("DW1 Wild Randomizer: %d light copies of the game's models, %d KiB smaller in all", made, saved // 1024))
end

if next(anims) then
  local built, why = pcall(build_light_copies)
  if not built then
    light, light_names = {}, {}
    dwrc.log("DW1 Wild Randomizer: no light copies: " .. tostring(why))
  end
end

-- The game's tables -------------------------------------------------------------

local file_sizes   -- "AGUM.MMD" -> bytes (the game's own files)

local function read_file_sizes(ctx)
  file_sizes = {}
  for i = 0, 1199 do
    local e = FILE_OFFSET_TABLE + 12 * i
    local size = ctx:read32(e + 4)
    if size == 0 then break end
    file_sizes[cstring(ctx, ctx:read32(e + 8), 16)] = size
  end
end

-- Europe's names are full-width Shift-JIS (Ｂｅｔａｍｏｎ, padded with
-- full-width spaces): letters, digits, spaces and hyphens (J-Mojyamon) back
-- to ASCII.
local function ascii(s)
  return (s:gsub("[\x81\x82].", function(c)
    local a, b = c:byte(1, 2)
    if a == 0x81 and b == 0x40 then return " " end
    if a == 0x81 and b == 0x7C then return "-" end
    if a == 0x82 and b >= 0x4F and b <= 0x58 then return string.char(b - 0x4F + 48) end
    if a == 0x82 and b >= 0x60 and b <= 0x79 then return string.char(b - 0x60 + 65) end
    if a == 0x82 and b >= 0x81 and b <= 0x9A then return string.char(b - 0x81 + 97) end
  end):gsub(" +$", ""))
end

-- shown: DIGIMON_NAMES (Europe)
local function digimon_name(ctx, raw, o, t, shown)
  if PARA.name then return raw:sub(o + PARA.name + 1, o + PARA.name + 20):match("^[^%z]*") end
  return ascii(cstring(ctx, ctx:read32(shown + 4 * t), 44))
end

-- Stages: DIGIMON_DATA's level (3 Rookie, 4 Champion, 5 Ultimate) makes
-- these Digimon a stage lower than they are everywhere else (the Digimon
-- Reference Book's levels), Meteormon two. Wild Digimon and Arena opponents
-- are matched by these. The same numbers on every release.
local STAGES = {
  [67] = 4, [69] = 4, [94] = 4, [101] = 4, [102] = 4,  -- Yanmamon, Flarerizamon, Icemon, Darkrizamon, SandYanmamon
  [63] = 5, [88] = 5, [104] = 5, [113] = 5,            -- Panjyamon, Vermilimon, BlueMeramon, Meteormon
}

-- Megas: stage 6. Expanded Roster 0.37.0 and up gives its Megas (its
-- `chart_stage = 6`, the chart's Mega section, Phoenixmon and
-- HerculesKabuterimon among them) DIGIMON_DATA level 6, and the game's
-- stadium reads that level (its patches). The game's enemy MetalEtemon and
-- Machinedramon, and every Mega with an older Expanded Roster, are level 5
-- like the Ultimates: stage 6 here by name (every type of one Digimon: the
-- game's partner copies, Expanded Roster's versions), so Ultimates are only
-- matched with Ultimates and Megas with Megas. Only for matching: their
-- level 5 stays (set_levels).
local MEGAS = {}
for _, n in ipairs({ "Phoenixmon", "HerculesKabuterimon", "H-Kabuterimon", "MetalEtemon", "Machinedramon",
    "Sakuyamon", "MetalGarurumon", "SaberLeomon", "KingEtemon", "Armageddemon", "GranKuwagamon", "HiAndromon",
    "Seraphimon", "BlackSeraphimon", "AncientGreymon", "BlackWarGreymon", "Gallantmon", "Imperialdramon",
    "Pharaohmon", "SkullMammothmon", "Rosemon", "Plesiomon", "MetalSeadramon" }) do
  MEGAS[n:lower():gsub("[^%a]", "")] = true
end
local function is_mega(name) return MEGAS[name:lower():gsub("[^%a]", "")] == true end

-- Every Digimon type: name, level (the game's) and stage, specialties, techniques, bones, model
-- size, and group (one Digimon under several numbers: the game's partner
-- copies, Expanded Roster's raisable versions of the enemies).
local function read_types(ctx)
  if not file_sizes then read_file_sizes(ctx) end
  local data, names, moves = ref(ctx, REFS.data), ref(ctx, REFS.names), ref(ctx, REFS.moves)
  local shown_names = REFS.shown and ref(ctx, REFS.shown)
  local limit = VANILLA_TYPES
  local slti = ctx:read32(LIMIT_SLTI)
  if (slti >> 16) == LIMIT_SLTI_HIGH then limit = math.max(VANILLA_TYPES, math.min(slti & 0xFFFF, 400)) end

  local raw = ctx:read_bytes(data, limit * PARA.size)
  local types, by_name = {}, {}
  for t = 0, limit - 1 do
    local o = t * PARA.size
    local spec, kinds, techs, any = {}, {}, {}, false
    for i = 0, 2 do
      local s = raw:byte(o + PARA.special + 1 + i)
      if s ~= 0xFF then spec[s] = true end
    end
    -- own: this type's specialties; spec (below): the Digimon's. Each also
    -- has the kinds of its regular techniques (the enemy Goburimon: Battle,
    -- with Fire and Ice techniques; Saberdramon: Air and Ice, with Fire
    -- techniques). Before 0.12.0 only one with a single specialty did.
    for k = 0, 15 do
      local m = raw:byte(o + PARA.moves + 1 + k)
      if m ~= 0xFF then
        local kind = ctx:read8(moves + 16 * m + 9)
        techs[#techs + 1] = { k = k, tech = m, kind = kind }
        if m ~= 0 then any = true end
        if m < 0x3A and kind <= 6 then kinds[kind] = true end
      end
    end
    local name_at = ctx:read32(names + 4 * t)
    local file = cstring(ctx, name_at, 8)
    local size = file_sizes[file .. ".MMD"]
    local kept_slots   -- Expanded Roster's map copy: bit k = technique slot k there
    local arena = t >= VANILLA_TYPES and file ~= "" and ctx:read8(name_at + 5) == ARENA_TAG
    if not size and t >= VANILLA_TYPES and file ~= "" then
      -- Expanded Roster's map copy (NAME.NPC), its size and techniques beside the name
      local npc = ctx:read32(name_at + 12)
      if ctx:read32(name_at + 8) == NPC_TAG and npc > 0 and npc <= MAX_MODEL then
        size, kept_slots = npc, ctx:read16(name_at + 6)
      else
        size = MAX_MODEL
      end
    end
    if not any then techs, kinds = {}, {} end  -- the town Digimon have zeros
    for s in pairs(kinds) do spec[s] = true end
    -- able to walk and fight (see "Models' animations")
    local a, ready = anims[file .. ".MMD"], true
    if a then
      for _, i in ipairs(NEEDED_ANIMS) do ready = ready and a[i] == true end
      local usable = {}
      for _, m in ipairs(techs) do if a[0x2E + m.k] then usable[#usable + 1] = m end end
      techs = usable
    elseif t < VANILLA_TYPES then
      ready = next(anims) == nil and t < 128  -- the tables couldn't be read: no cut-down copies
    elseif kept_slots then
      local usable = {}
      for _, m in ipairs(techs) do if (kept_slots >> m.k) & 1 == 1 then usable[#usable + 1] = m end end
      techs = usable
    end
    local name, level = digimon_name(ctx, raw, o, t, shown_names), raw:byte(o + PARA.level + 1)
    types[t] = {
      t = t, name = name, level = level, stage = (level == 6 or (level == 5 and is_mega(name))) and 6 or STAGES[t] or level, own = spec,
      techs = techs, ready = ready, bones = string.unpack("<i4", raw, o + PARA.bones + 1), size = size, arena = arena,
      light = t < VANILLA_TYPES and light[file .. ".MMD"] and light[file .. ".MMD"].size or nil,
    }
  end
  -- Groups: the game's partner copies (128..179) belong to their partner,
  -- other types are their own, and Expanded Roster's join the game's Digimon
  -- of the same name.
  for t = 0, VANILLA_TYPES - 1 do
    local orig = sext16(ctx:read16(VANILLA_ORIGINAL_TYPES + 2 * t))
    local g = (t >= 128 and orig >= 0 and orig < 128) and orig or t
    types[t].group = g
    if g == t and not by_name[types[t].name] then by_name[types[t].name] = t end
  end
  for t = VANILLA_TYPES, limit - 1 do types[t].group = by_name[types[t].name] or t end
  -- Specialties: a Digimon has the ones the game shows for it, with its
  -- techniques' kinds, whichever of its types is on the map. Expanded
  -- Roster's raisable version's replace the enemy's entry (its Goburimon is
  -- Battle and Fire with its own techniques, the enemy's entry Battle with
  -- Fire and Ice techniques), else the Digimon's own (the partner copy of
  -- Garurumon has Air where Garurumon has Fire).
  local shown = {}
  for t = 0, limit - 1 do
    local g = types[t].group
    if t == g then shown[g] = shown[g] or types[t].own
    elseif t >= VANILLA_TYPES then shown[g] = types[t].own end
  end
  for t = 0, limit - 1 do types[t].spec = shown[types[t].group] end
  return types, WITH_ROSTER and limit or VANILLA_TYPES
end

-- Choosing --------------------------------------------------------------------------

local function count(set)
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

-- The same stage, and at least two shared specialties, techniques' kinds
-- included (the one it has when the wild Digimon has only one, with
-- techniques of no other kind). Since 0.14.0 the same the other way round:
-- a Digimon with one specialty and techniques of no other kind
-- (Chrysalimon: Mech, DemiDevimon and Wizardmon: Air, Gomamon: Ice) replaces
-- any wild Digimon with that specialty. Judged by the Digimon's (cand.spec),
-- also when `spec` is one type's own.
local function fits(orig, cand, spec)
  spec = spec or cand.spec
  if not cand.ready or cand.stage ~= orig.stage or cand.name == "" or not cand.size or cand.size == 0 or #cand.techs == 0 then return false end
  if cand.bones < 1 or cand.bones > 64 then return false end
  local want = orig.spec
  local need, shared = math.min(2, count(want), count(cand.spec)), 0
  for s in pairs(want) do if spec[s] then shared = shared + 1 end end
  return need > 0 and shared >= need
end

-- The model a wild Digimon of type c loads: its light copy, if it has one.
local function wild_size(c) return c.light or c.size end

-- The replacements for `orig`: one type per Digimon (group), the smallest
-- model among the types that are that Digimon under its own name; the
-- game's own before Expanded Roster's (its Gotsumon, Goburimon... are the
-- game's models on a partner's skeleton) unless the game's entry lacks the
-- shared specialties (the enemy Tentomon is Earth only, with Earth techniques).
local function candidates(types, limit, orig)
  local best = {}
  for t = 0, limit - 1 do
    local c = types[t]
    if c.group ~= orig.group and fits(orig, c) and c.name == types[c.group].name then
      local b = best[c.group]
      local function rank(x) return x.t >= VANILLA_TYPES and 2 or fits(orig, x, x.own) and 1 or 3 end
      local r, b_r = rank(c), b and rank(b)
      if not b or r < b_r or (r == b_r and wild_size(c) < wild_size(b)) then best[c.group] = c end
    end
  end
  local list = {}
  for _, c in pairs(best) do list[#list + 1] = c end
  return list
end

local function is_finisher(tech) return tech >= 0x3A end

-- The enemy's four move slots for its new type.
local function remap_moves(orig, cand, slots)
  local orig_by_k = {}
  for _, m in ipairs(orig.techs) do orig_by_k[m.k] = m end
  local regular, finisher, by_tech = {}, nil, {}
  for _, m in ipairs(cand.techs) do
    by_tech[m.tech] = m
    if is_finisher(m.tech) then finisher = finisher or m else regular[#regular + 1] = m end
  end
  local out, used, wanted = {}, {}, {}
  local function take(m)
    if not m or used[m.k] then return nil end
    used[m.k] = true
    return 0x2E + m.k
  end
  -- first the techniques the new Digimon has too, then the rest
  for j = 0, 3 do
    local a = slots[j]
    local m = (a ~= 0xFF and a >= 0x2E) and orig_by_k[a - 0x2E] or nil
    wanted[j] = m
    if m and by_tech[m.tech] and (j == 3) == is_finisher(m.tech) then out[j] = take(by_tech[m.tech]) end
  end
  for j = 0, 3 do
    local m = wanted[j]
    if m and not out[j] then
      if j == 3 and is_finisher(m.tech) then
        out[j] = take(finisher)
      else
        for _, r in ipairs(regular) do
          if r.kind == m.kind and not used[r.k] then out[j] = take(r) break end
        end
        if not out[j] then
          for _, r in ipairs(regular) do
            if not used[r.k] then out[j] = take(r) break end
          end
        end
      end
    end
    out[j] = out[j] or 0xFF
  end
  if out[0] == 0xFF and out[1] == 0xFF and out[2] == 0xFF and out[3] == 0xFF then
    out[0] = 0x2E + (regular[1] or cand.techs[1]).k
  end
  return out
end

-- Random techniques: the slots holding a regular technique get regular
-- techniques drawn at random (without repeats) from all the Digimon's own
-- that its model can play; the finisher slot keeps its finisher.
local function shuffle_moves(cand, out, seed)
  local pool, is_regular = {}, {}
  for _, m in ipairs(cand.techs) do
    if not is_finisher(m.tech) then
      pool[#pool + 1] = 0x2E + m.k
      is_regular[0x2E + m.k] = true
    end
  end
  for i = #pool, 2, -1 do
    local j = (mix(seed + i) & 0x7FFFFFFF) % i + 1
    pool[i], pool[j] = pool[j], pool[i]
  end
  local n = 0
  for j = 0, 3 do
    if is_regular[out[j]] then
      n = n + 1
      out[j] = pool[n]
    end
  end
  return out
end

-- Memory ------------------------------------------------------------------------------

local function largest_free(ctx)
  local start = ctx:read32(FREEP)
  local p, best = start, 0
  for _ = 1, 4096 do
    if p < 0x80000000 or p >= 0x80000000 + ctx:ram_size() then break end
    best = math.max(best, ctx:read32(p + 4) * 8)
    p = ctx:read32(p)
    if p == start then break end
  end
  return best
end

local function bone_data(bones) return block(bones * 136) + block(bones * 82) end

local function loaded(ctx, t)
  for i = 0, 7 do
    if ctx:read32(LOADED_DIGIMON_MODELS + 4 * i) == t then return true end
  end
  return false
end

-- The hooks --------------------------------------------------------------------------------

local function slot_at(i) return MAP_DIGIMON_TABLE + i * MAP_DIGIMON_SIZE end
local function mark(ctx, i) return ctx:read16(slot_at(i) + 2) end

local function listed(ctx)
  if ctx:read8(slot_at(0) + LIST_LENGTH + 1) ~= LIST_SIGN then return 0 end
  return math.min(ctx:read8(slot_at(0) + LIST_LENGTH), 8)
end

-- Story Digimon listed like wild ones (followMode 2): map -> { [script id] = true }.
-- Map 139 (STIC02, Geko Swamp; the same file on every release): slot 4,
-- Otamamon (type 109), script id 9. Map 25 (TUNN02, Drill Tunnel 2nd floor;
-- the same file on every release), from 0.15.1: Ogremon's two Agumon (slots
-- 4 and 5, type 3, script ids 9 and 10, beside Ogremon in slot 3), placed by
-- MAPHEAD section 25 instead of the map's Goburimon while trigger 150 is set
-- and 234 clear; DG.SCN script 26 section 51 has Ogremon block the way and
-- fights the three (PStat 251-253 = 9, 10, 8), then "I give up!" / "The boss
-- is gone." Before, they became wild replacements (a Veemon and a Gabumon).
-- "slot" instead of true keeps only that Digimon: the others of its type
-- are still wild, and its type's own model loads after their replacements'
-- (see "One type, several Digimon"). Map 48 (OGRE03, Ogre Fortress; the same
-- file on every release), from 0.15.1: MAPHEAD section 48 loads Agumon and
-- Ogremon while trigger 175 is clear; slots 0 and 1 (script ids 5 and 6)
-- are the guards on the way in, slot 3 (script id 8, standing) and slot 4
-- (script id 9) the two that fight beside Ogremon (slot 2, script id 7: DG.SCN
-- script 48 section 52, PStat 251-253 = 7, 8, 9). Map 162 (FACT10,
-- Factorial Town), from 0.15.2: slot 0, Guardromon, script id 5, standing, is
-- the remodelling shop (DG.SCN script 156 section 5: 2000 bits, a chance at
-- Giromon or MetalMamemon); slots 1 and 2 (script ids 6 and 7) are wild.
-- "gone": a slot no script places (any more); it changes nothing (mark 0x2000
-- | type). { trigger, after } is "slot" while that trigger is clear, then
-- `after` (nil: an ordinary slot). Map 139 again, from 0.15.2: Gekomon (type 110). Its night set (MAPHEAD section
-- 139: hours 7..18 load type 67 in slots 0/1, the other hours Gekomon in
-- slots 2/3) roams like any, but once Otamamon is beaten (DG.SCN script 134
-- section 9 sets trigger 309) the scene places Gekomon in slots 3, 5, 6 and 7
-- (script ids 8, 10, 11, 12; 5..7 are listed standing and placed nowhere
-- else), has script id 8 speak for them and warps to map 141. After that
-- slot 3 is wild again.
-- From 0.15.3, Digimon that roam but only talk. SET_DIGIMON's third argument
-- (scriptSetDigimon 0x800B6118) goes to the NPC's +0x66, and touching an NPC
-- (0x800AB3F4) starts its script section only when that is 1: every wild
-- Digimon is placed with 1 (434 slots), these with 0, like Otamamon and the
-- Drill Tunnel's Agumon above. Map 144 (OMOC01, Toy Town's entrance): the
-- toys freed from WaruMonzaemon, placed by MAPHEAD section 144 only once
-- trigger 350 is set; DG.SCN script 138: slot 0, ClearAgumon, script id 5,
-- the card collector; slot 2, Tankmon, script id 7, the fishing tips (slot
-- 1, ToyAgumon, stands). Map 40 (GCAN05, Great Canyon): slot 0, Agumon,
-- script id 5, Ogremon's hideout's guard (script 40 section 5: "Who are
-- you? Go away!", a fight and its scenes; placed while trigger 200 is
-- clear). Map 81 (KODA02, Ancient Glacial Region): slot 1, Saberdramon,
-- script id 6, tells what it saw from the sky (script 78 section 6). The
-- three map files are the same on every release. The others placed with 0
-- are on the debug maps 110/111 (Sukamon, "Mr. Handy").
local STORY = {
  [25] = { [9] = true, [10] = true },
  [40] = { [5] = true },
  [48] = { [8] = "slot", [9] = "slot" },
  [81] = { [6] = true },
  [139] = { [9] = true, [8] = { 309 }, [10] = { 309, "gone" }, [11] = { 309, "gone" }, [12] = { 309, "gone" } },
  [144] = { [5] = true, [7] = true },
  [162] = { [5] = "slot" },
}

-- Wild Digimon listed as standing (followMode 1, like story Digimon): map ->
-- { [script id] = true }. Each says a line when talked to, then fights like
-- the map's roaming ones of its type (same stats, bits and techniques), and
-- kept the whole type as it was before 0.15.0. Map 68 (SAIB02, Underground
-- Lab): slot 1, Darkrizamon, script id 6, beside four roaming ones. Map 69
-- (GIAS00, Gear Savanna): slot 0, ShimaUnimon, script id 5, by the water ("I
-- love the ocean."). Map 80 (KODA01, Ancient Glacial Region): slots 2 and 5,
-- Vermilimon, script ids 7 and 10,
-- one spot by the pool ("Don't stand behind me."; the map's scripts place one
-- of its two sets). Map 48's standing Agumon (script id 8) fights beside
-- Ogremon and stays (STORY).
local STANDING = { [68] = { [6] = true }, [69] = { [5] = true }, [80] = { [7] = true, [10] = true } }

-- Fights that come back (0.15.0): a wild Digimon the game fights only once,
-- by a trigger its map sets after the battle, comes back when you enter the
-- map, like the others. map -> { triggers cleared as the map loads (before
-- its MAPHEAD section, which places the map's Digimon), exits arriving by
-- which leave them as they are }. Map 68 (SAIB02, Underground Lab): Tekkamon
-- (slot 0, script id 5, at (-1895, 3543)) waits in the dark doorway at the
-- top (exit 1, to map 67; you arrive at (-1917, 3134)). MAPHEAD section 68
-- places it only `IF !trigger 130`; bumping into it or talking to it (DG.SCN
-- script 65 section 5: JUMP_TO section 51's code) has it shout "I'll get
-- you!" and starts a fight without fleeing (trigger 1, PStat 250-253: it
-- alone), then sets 130 and 290. 290 is the "fought here" flag ordinary
-- battles set too (script 186), cleared by map 60's head; 130 is read
-- nowhere else. Coming back through that doorway it stays gone: a big
-- replacement there (SkullGreymon) stands against the arrival spot, so one
-- step back up started the fight and you couldn't leave the way you came
-- without beating it again. Entering by exit 0 brings it back. The same in
-- every European language's MAPHEAD0-4.SCN / DG0-4.SCN, and the map file is
-- the same.
local RESPAWN = { [68] = { triggers = { 130 }, not_from = { [1] = true } } }

local function trigger_at(ctx, t)
  local base = ctx:read32(R.trigger_base_ptr)
  if base < 0x80000000 or base >= 0x80000000 + ctx:ram_size() then return nil end
  return base + 245 + t // 8
end

local function clear_trigger(ctx, t)
  local at = trigger_at(ctx, t)
  if at then ctx:write8(at, ctx:read8(at) & ~(1 << (t % 8)) & 0xFF) end
end

local function trigger_set(ctx, t)
  local at = trigger_at(ctx, t)
  return at ~= nil and (ctx:read8(at) >> (t % 8)) & 1 == 1
end

-- Rebalance (option). The game gives a wild Digimon the map's stats
-- (loadMapDigimon: NPC_ENTITIES[i].digimonEntity.stats, base at +0x38: off,
-- def, speed, brain, movesPrio[4], moves[4], hp +16, mp +18; current HP/MP at
-- +0x4C/+0x4E), set by area rather than by stage: wild Rookies run from 300
-- to 3100 HP, Champions from 300 to 6100, and the few wild Ultimates from
-- 1300 (the Ancient Dino Region's Vermilimon, weaker than the Tyrannomon
-- beside them) to 5900 (all USA map files; every release has the same ones).
-- With the option, a wild slot gets its stage's stats (the original's stage,
-- STAGES and MEGAS included, which its replacement shares), each stat times
-- the original's own profile: its stat over the stage's, divided by the
-- average of those six ratios, kept within PROFILE and scaled so they
-- average 1 again (Geremon stays fast, Tankmon slow and sturdy, and every
-- Digimon of a stage has the same strength overall). The stages: about the median of the game's wild
-- Rookies and Champions; Ultimates a little under the boss Ultimates
-- (Giromon, SkullGreymon, Factorial Town's MetalGreymon: ~5700 HP, ~670
-- Offense); Megas under Machinedramon (9400 HP, 999 Offense on Mt. Infinity).
-- The game has no wild Mega of its own. Bits stay the map's.
--                       hp,   mp,  off, def, spd, brn
local STAGE_STATS = {
  [3] = { 1000, 2000, 300, 170, 130, 150 },
  [4] = { 2500, 3300, 520, 280, 220, 180 },
  [5] = { 5000, 4800, 700, 400, 300, 250 },
  [6] = { 8000, 7000, 900, 550, 400, 300 },
}
local PROFILE = { 0.8, 1.2 }
local NPC_STATS = 0x38
local STAT_AT = { 16, 18, 0, 2, 4, 6 }  -- hp, mp, off, def, speed, brain in BaseStats

local function rebalance(ctx, i, stage)
  local base = STAGE_STATS[stage]
  if not base then return end
  local s = NPC_ENTITIES + i * NPC_SIZE + NPC_STATS
  local ratio, sum = {}, 0
  for k, off in ipairs(STAT_AT) do
    ratio[k] = math.max(ctx:read16(s + off), 1) / base[k]
    sum = sum + ratio[k]
  end
  local shape, total = {}, 0
  for k = 1, #STAT_AT do
    shape[k] = math.min(math.max(ratio[k] * #STAT_AT / sum, PROFILE[1]), PROFILE[2])
    total = total + shape[k]
  end
  for k, off in ipairs(STAT_AT) do
    local v = math.floor(base[k] * shape[k] * #STAT_AT / total / 10 + 0.5) * 10
    ctx:write16(s + off, math.min(v, k <= 2 and 9999 or 999))
  end
  ctx:write16(s + 0x14, ctx:read16(s + 16))  -- current HP, MP: full
  ctx:write16(s + 0x16, ctx:read16(s + 18))
end

-- Bosses (with Rebalance): every other Digimon on a map (story fights,
-- recruits, the partner copies that chase like wild ones) has its strength,
-- the average of its six stats over its stage's, brought within BOSS. One
-- already there keeps its stats; the rest are scaled whole, so each keeps
-- its own shape (Piximon fast, Etemon clever), up to 9999 HP/MP and 999 for
-- the others. Before (USA maps): Devimon 1.82, Digitamamon 1.96,
-- Angemon 1.51, Etemon 1.48; Drimogemon 0.52-0.59, the Beach's Coelamon and
-- Seadramon 0.62, Meteormon 0.62, WaruSeadramon 0.75, Tyrannomon 0.95.
-- The maps' copies for scenes (500 HP, 50 in each stat) get scaled too, but
-- are never fought. Bits stay the map's.
local BOSS = { 1.3, 1.7 }

local function rebalance_boss(ctx, i, stage)
  local base = STAGE_STATS[stage]
  if not base then return end
  local s = NPC_ENTITIES + i * NPC_SIZE + NPC_STATS
  local v, sum = {}, 0
  for k, off in ipairs(STAT_AT) do
    v[k] = ctx:read16(s + off)
    sum = sum + v[k] / base[k]
  end
  local strength = sum / #STAT_AT
  local target = math.min(math.max(strength, BOSS[1]), BOSS[2])
  if strength == 0 or target == strength then return end
  -- scaled whole; what a capped stat can't take goes to the others (the
  -- final Machinedramon: HP and Offense at their caps already)
  local scale = target / strength
  for _ = 1, 4 do
    local capped, free = 0, 0
    for k = 1, #STAT_AT do
      local cap = k <= 2 and 9999 or 999
      v[k] = math.min(v[k] * scale, cap)
      if v[k] >= cap then capped = capped + v[k] / base[k] else free = free + v[k] / base[k] end
    end
    if free == 0 then break end
    scale = (target * #STAT_AT - capped) / free
    if math.abs(scale - 1) < 0.005 then break end
  end
  for k, off in ipairs(STAT_AT) do
    ctx:write16(s + off, math.min(math.floor(v[k] / 10 + 0.5) * 10, k <= 2 and 9999 or 999))
  end
  ctx:write16(s + 0x14, ctx:read16(s + 16))  -- current HP, MP: full
  ctx:write16(s + 0x16, ctx:read16(s + 18))
end

-- After loadMapDigimon: mark the wild slots.
local function mark_wild(ctx)
  if ctx:read32(POST_LOAD - 8) ~= JAL_LOAD_MAP_DIGIMON then return end
  visit = visit + 1
  local list, map = R.map_args(ctx)
  local n = ctx:read16(list)
  for i = 0, 7 do ctx:write16(slot_at(i) + 2, 0) end
  ctx:write16(slot_at(0) + LIST_LENGTH, 0)
  ctx:write8(slot_at(5) + LIST_LENGTH, 0)  -- no model chain
  if map > 254 or n < 1 or n > 8 or (ctx:read8(MAP_ENTRIES + 16 * map + 12) & 0x80) == 0 then return end
  ctx:write8(slot_at(0) + LIST_LENGTH, n)
  ctx:write8(slot_at(0) + LIST_LENGTH + 1, LIST_SIGN)
  ctx:write8(slot_at(1) + LIST_LENGTH, map)
  local respawn = RESPAWN[map]
  if respawn and not respawn.not_from[ctx:read8(R.current_exit)] then
    for _, t in ipairs(respawn.triggers) do clear_trigger(ctx, t) end
  end

  local types = read_types(ctx)
  local wild, wild_slot, gone = {}, {}, {}
  for i = 0, n - 1 do
    local t = ctx:read16(slot_at(i))
    local follow = ctx:read8(slot_at(i) + FOLLOW_MODE)
    local ty = types[t]
    local script_id = ctx:read8(NPC_ENTITIES + i * NPC_SIZE + NPC_SCRIPT_ID)
    local story = STORY[map] and STORY[map][script_id]
    if type(story) == "table" then
      if trigger_set(ctx, story[1]) then story = story[2] else story = "slot" end
    end
    local keep_slot = story == "slot" or story == "gone"  -- without keeping its type's wild ones
    gone[i] = story == "gone"
    local standing = follow == 1 and STANDING[map] ~= nil and STANDING[map][script_id] == true  -- a boolean: nil in `wild` means "not seen yet"
    local ok = ty ~= nil and t < 128 and ty.level >= 3 and ty.level <= 6 and #ty.techs > 0
      and (follow == 2 or follow == 12 or standing) and not story
    wild_slot[i] = ok
    if keep_slot then
    elseif wild[t] == nil then wild[t] = ok else wild[t] = wild[t] and ok end
  end
  for i = 0, n - 1 do
    local t = ctx:read16(slot_at(i))
    if wild[t] and wild_slot[i] then ctx:write16(slot_at(i) + 2, WILD | t) elseif gone[i] then ctx:write16(slot_at(i) + 2, GONE | t) end
    -- a wild one that stays itself (its type shares a model with a story Digimon) is still wild
    if REBALANCE and types[t] then
      if wild_slot[i] then rebalance(ctx, i, types[t].stage) else rebalance_boss(ctx, i, types[t].stage) end
    end
  end
end

-- NPC_MODELS entries in use, LOADED_DIGIMON_MODELS entries free.
-- The fifth NPC_MODELS slot has no room of its own in VRAM: its texture lands on
-- the menus' little Digimon pictures and its palette on the HUD's and menus'
-- (they stay broken until the game is started again). The game itself never
-- has more than four different Digimon on a map, so neither do replacements;
-- three at the fishing lake (maps 6 and 8), whose rod and fish have the fourth
-- one's place. One less while DW1 Expanded Roster keeps a slot for its own
-- (from 0.30.0: RESERVED in slot 6's padding).
local MODELS, FISHING, RESERVED = 4, { [6] = 3, [8] = 3 }, 0x5C
local function model_slots(ctx, map)
  local n = FISHING[map] or MODELS
  if ctx:read8(slot_at(6) + LIST_LENGTH) == RESERVED then n = n - 1 end
  return n
end

local function model_entries(ctx)
  local used, free = 0, 0
  for i = 0, NPC_MODEL_COUNT - 1 do
    if ctx:read32(NPC_MODELS + NPC_MODEL_SIZE * i) ~= 0 then used = used + 1 end
  end
  for i = 0, 7 do
    if ctx:read32(LOADED_DIGIMON_MODELS + 4 * i) == 0xFFFFFFFF then free = free + 1 end
  end
  return used, free
end

-- A wild type's model is about to load: choose a replacement for each of its slots.
local function choose(ctx, t)
  local n = listed(ctx)
  local slots = {}
  for i = 0, n - 1 do
    if mark(ctx, i) == (WILD | t) then slots[#slots + 1] = i end
  end
  if #slots == 0 then return nil end
  local types, limit = read_types(ctx)
  local orig = types[t]

  -- what the map still needs besides this model: the other types' models
  -- not loaded yet, and every Digimon's bone data. Once a map's loads are
  -- known (see "Learning"), only the models its scripts loaded before, and
  -- room for the biggest of the others in case one comes this time.
  local map = ctx:read8(slot_at(1) + LIST_LENGTH)
  local learned = dwrc.data.loads and dwrc.data.loads[tostring(map)]
  local others, unseen, seen, taken, story = 0, 0, { [t] = true }, {}, {}
  local models_needed, model_unseen = 0, 0  -- NPC_MODELS entries the other types may still take
  for i = 0, n - 1 do
    local u, mk = ctx:read16(slot_at(i)), mark(ctx, i)
    if (mk & CHOSEN) ~= 0 then taken[u] = true end
    if (mk & (WILD | CHOSEN | GONE)) == 0 then story[u] = true end
  end
  for i = 0, n - 1 do
    local u, mk = ctx:read16(slot_at(i)), mark(ctx, i)
    if not seen[u] then
      seen[u] = true
      if not loaded(ctx, u) then
        local ty = types[u]
        local size = padded(ty and ((mk & CHOSEN) ~= 0 and not story[u] and wild_size(ty) or ty.size) or MAX_MODEL) + 8
        local scripts_load = (mk & (WILD | CHOSEN)) ~= 0 and (mk & 0x3FFF) or u  -- the type the map's scripts ask for
        if not learned or learned[tostring(scripts_load)] then others, models_needed = others + size, models_needed + 1
        else unseen, model_unseen = math.max(unseen, size), 1 end
      end
    end
    if mk ~= (WILD | t) and (mk & GONE) == 0 then others = others + bone_data(types[u] and types[u].bones or 32) end
  end
  -- a Digimon of this type that stays (STORY "slot"): its model loads too
  local keeps = story[t] == true
  if keeps then others, models_needed = others + padded(orig.size) + 8, models_needed + 1 end
  local room = largest_free(ctx) - others - unseen - MARGIN - #slots * 8
  local used, free = model_entries(ctx)
  local spare = math.min(model_slots(ctx, map) - used, free) - models_needed - model_unseen - 1  -- models beyond the first
  local spare_at_start = math.max(spare, 0)

  local nonce = EVERY_VISIT and (session + visit * 0x9E3779B9) or fixed_seed(ctx)
  local list = candidates(types, limit, orig)
  for _, c in ipairs(list) do c.order = mix(nonce * 0x100000 + map * 0x400 + t * 0x10000000 + c.t) end
  table.sort(list, function(a, b) return a.order < b.order end)
  local own = keeps and 0 or padded(orig.size) + #slots * bone_data(orig.bones)
  local function fit(bytes) return bytes <= own or bytes + 8 <= room end
  local function model(c) return padded(story[c.t] and c.size or wild_size(c)) end

  -- the first slot's pick, which every slot could share (the type's one model)
  local first, fallback
  for _, c in ipairs(list) do
    if fit(model(c) + #slots * bone_data(c.bones)) then
      if not taken[c.t] then first = c break end
      fallback = fallback or c
    end
  end
  first = first or fallback
  if keeps and spare < 0 then first = nil end  -- no NPC_MODELS entry for a model beside the type's own

  -- each further slot: a Digimon not picked yet when its model fits beside
  -- the others (the slots after it can still share the first's), else one
  -- of this type's picks again
  local picks, distinct = { first }, { first }
  if first then
    local models, bytes, bones = { [first.t] = true }, model(first), bone_data(first.bones)
    for j = 2, #slots do
      local rest = (#slots - j) * bone_data(first.bones)
      local pick
      if spare > 0 then
        for _, c in ipairs(list) do
          if not models[c.t] and not taken[c.t] and fit(bytes + model(c) + 8 + bones + bone_data(c.bones) + rest) then pick = c break end
        end
      end
      if pick then
        models[pick.t], bytes, spare = true, bytes + model(pick) + 8, spare - 1
        distinct[#distinct + 1] = pick
      else
        local again = {}
        for _, c in ipairs(distinct) do
          if fit(bytes + bones + bone_data(c.bones) + rest) then again[#again + 1] = c end
        end
        pick = again[(mix(nonce * 0x100000 + map * 0x400 + t * 0x10 + j) & 0x7FFFFFFF) % #again + 1]  -- the first always fits
      end
      picks[j], bones = pick, bones + bone_data(pick.bones)
    end
  end

  local techs, names = {}, {}
  for p, i in ipairs(slots) do
    local pick = picks[p]
    local at = NPC_ENTITIES + i * NPC_SIZE + NPC_MOVES
    local moves = {}
    for j = 0, 3 do moves[j] = ctx:read8(at + j) end
    local out = pick and remap_moves(orig, pick, moves) or moves  -- one that stays keeps its own
    if RANDOM_TECHNIQUES then out = shuffle_moves(pick or orig, out, mix(nonce * 0x100000 + map * 0x400 + t * 0x10 + i) * 0x40) end
    for j = 0, 3 do ctx:write8(at + j, out[j]) end
    if pick then
      ctx:write16(slot_at(i), pick.t)
      ctx:write16(slot_at(i) + 2, CHOSEN | t)
      names[#names + 1] = pick.name
    else
      ctx:write16(slot_at(i) + 2, 0)
    end
    local named = {}
    for j = 0, 3 do
      for _, m in ipairs((pick or orig).techs) do if out[j] == 0x2E + m.k then named[#named + 1] = string.format("%d", m.tech) end end
    end
    techs[#techs + 1] = table.concat(named, " ")
  end
  local moves_note = RANDOM_TECHNIQUES and (", techniques " .. table.concat(techs, " / ")) or ""
  if learned then moves_note = ", loads known" .. moves_note end
  if first then
    local sizes = {}
    for _, c in ipairs(distinct) do
      sizes[#sizes + 1] = (c.light and not story[c.t]) and string.format("%s light copy %d KiB", c.name, c.light // 1024) or string.format("%s %d KiB", c.name, c.size // 1024)
    end
    dwrc.log(string.format("DW1 Wild Randomizer: map %d: %s -> %s (%d candidates, %d KiB free, entries for %d more models; %s)%s", map, orig.name,
      table.concat(names, ", "), #list, room // 1024, spare_at_start, table.concat(sizes, ", "), moves_note))
  else
    dwrc.log(string.format("DW1 Wild Randomizer: map %d: %s stays (%d candidates, none fit in %d KiB%s)%s", map, orig.name, #list, room // 1024,
      keeps and spare < 0 and " or the model entries" or "", moves_note))
  end
end

-- The replacement in `slot` for an original type.
local function replacement(ctx, t, slot)
  if mark(ctx, slot) == (CHOSEN | t) then return ctx:read16(slot_at(slot)) end
  return nil
end

-- Every replacement of an original type on the map, each once, in slot order.
local function replacements(ctx, t)
  local out, seen = {}, {}
  for i = 0, listed(ctx) - 1 do
    if mark(ctx, i) == (CHOSEN | t) then
      local u = ctx:read16(slot_at(i))
      if not seen[u] then seen[u], out[#out + 1] = true, u end
    end
  end
  return out
end

-- The models a load or unload of type t stands for: its replacements, and t
-- itself last while a Digimon of type t that isn't wild stays on the map
-- (STORY "slot"). None when nothing of t was replaced.
local function models(ctx, t)
  local out = replacements(ctx, t)
  if #out == 0 then return out end
  for i = 0, listed(ctx) - 1 do
    if ctx:read16(slot_at(i)) == t and mark(ctx, i) == 0 then out[#out + 1] = t break end
  end
  return out
end

-- Model chains (see "One type, several Digimon"): `fn` (scriptLoadModel or
-- scriptUnloadModel) is at its first instruction; call it with list[at],
-- and come back to its first instruction for the next one.
local function pad16(i) return slot_at(i) + LIST_LENGTH end

local function chain_call(ctx, fn, kind, t, list, at)
  ctx:set_reg("a0", list[at])
  if at == 1 and #list > 1 then
    local ra = ctx:reg("ra")
    ctx:write16(pad16(2), ra & 0xFFFF)
    ctx:write16(pad16(3), ra >> 16)
    ctx:write8(pad16(5) + 1, kind)
    ctx:write8(pad16(5), CHAIN_SIGN)
  end
  ctx:write8(pad16(4), t)
  ctx:write8(pad16(4) + 1, at)
  if at < #list then
    ctx:set_reg("ra", fn)
  elseif at > 1 then
    ctx:set_reg("ra", ctx:read16(pad16(2)) | (ctx:read16(pad16(3)) << 16))
    ctx:write8(pad16(5), 0)
  end
end

-- `fn` was entered by its own return (ra = fn): the chain's next call. Nil
-- when it wasn't.
local function chain_next(ctx, fn, kind)
  if ctx:reg("ra") ~= fn or ctx:read8(pad16(5)) ~= CHAIN_SIGN or ctx:read8(pad16(5) + 1) ~= kind then return nil end
  local t, at = ctx:read8(pad16(4)), ctx:read8(pad16(4) + 1) + 1
  local list = models(ctx, t)
  if at > #list then  -- nothing left (the slots changed): back to the caller
    ctx:set_reg("ra", ctx:read16(pad16(2)) | (ctx:read16(pad16(3)) << 16))
    ctx:write8(pad16(5), 0)
    ctx:ret()
    return true
  end
  chain_call(ctx, fn, kind, t, list, at)
  return false
end

-- Learning: the types a map's scripts load on a visit (Gear Savanna lists
-- six kinds and loads two) are kept in dwrc.data.loads[map] once the visit
-- is over (the next map load), joined with the earlier visits'.
local visiting   -- { map, types = { ["83"] = true } }

local function end_visit()
  if not visiting then return end
  dwrc.data.loads = dwrc.data.loads or {}
  local key, known, new = tostring(visiting.map), dwrc.data.loads[tostring(visiting.map)], false
  if not known then known, new = {}, true end
  for u in pairs(visiting.types) do
    if not known[u] then known[u], new = true, true end
  end
  if new then
    dwrc.data.loads[key] = known
    dwrc.save()
  end
  visiting = nil
end

dwrc.on_exec(POST_LOAD, function(ctx)
  if ctx:read32(POST_LOAD - 8) ~= JAL_LOAD_MAP_DIGIMON then return false end
  end_visit()
  mark_wild(ctx)
  if listed(ctx) > 0 then visiting = { map = ctx:read8(slot_at(1) + LIST_LENGTH), types = {} } end
  return false
end)

dwrc.on_exec(SCRIPT_LOAD_MODEL, function(ctx)
  if ctx:read32(SCRIPT_LOAD_MODEL) ~= FIRST_WORDS[SCRIPT_LOAD_MODEL] then return false end
  local next_call = chain_next(ctx, SCRIPT_LOAD_MODEL, CHAIN_LOAD)
  if next_call ~= nil then return next_call end
  local t = ctx:reg("a0") & 0xFF
  if visiting and listed(ctx) > 0 and ctx:read8(slot_at(1) + LIST_LENGTH) == visiting.map then visiting.types[tostring(t)] = true end
  local list = models(ctx, t)
  if #list == 0 then
    choose(ctx, t)
    list = models(ctx, t)
  end
  if #list > 0 then chain_call(ctx, SCRIPT_LOAD_MODEL, CHAIN_LOAD, t, list, 1) end
  return false
end)

dwrc.on_exec(SCRIPT_UNLOAD_MODEL, function(ctx)
  if ctx:read32(SCRIPT_UNLOAD_MODEL) ~= FIRST_WORDS[SCRIPT_UNLOAD_MODEL] then return false end
  local next_call = chain_next(ctx, SCRIPT_UNLOAD_MODEL, CHAIN_UNLOAD)
  if next_call ~= nil then return next_call end
  local t = ctx:reg("a0") & 0xFF
  local list = models(ctx, t)
  if #list > 0 then chain_call(ctx, SCRIPT_UNLOAD_MODEL, CHAIN_UNLOAD, t, list, 1) end
  return false
end)

dwrc.on_exec(SCRIPT_SET_DIGIMON, function(ctx)
  if ctx:read32(SCRIPT_SET_DIGIMON) ~= FIRST_WORDS[SCRIPT_SET_DIGIMON] then return false end
  local slot = ctx:reg("a1") & 0xFF
  if slot > 7 then return false end
  local r = replacement(ctx, ctx:reg("a0") & 0xFF, slot)
  if r then ctx:set_reg("a0", r) end
  return false
end)

-- The light copies (see "Light copies") ------------------------------------------------

local PATH_BUILT = R.path_built   -- loadMMD's NPC branch: jal lookupFileSize, the path complete
local PATH_WORDS = R.path_words
local LOOKUP_FILE_TABLE = R.lookup_file_table   -- lookupFileTable(FileLookup *lookup, char *path)
local LOOKUP_WORDS = { [LOOKUP_FILE_TABLE] = R.lookup_words[1], [LOOKUP_FILE_TABLE + 4] = R.lookup_words[2] }  -- addiu sp,sp,-N; sw ra,M(sp)

-- Only wild Digimon of this map have type u, one of them a replacement.
local function only_wild(ctx, u)
  local chosen = false
  for i = 0, listed(ctx) - 1 do
    if ctx:read16(slot_at(i)) == u then
      local mk = mark(ctx, i)
      if (mk & CHOSEN) ~= 0 then chosen = true elseif (mk & (WILD | GONE)) == 0 then return false end
    end
  end
  return chosen
end

local function words_match(list)
  return function(ctx)
    for a, w in pairs(list) do if ctx:read32(a) ~= w then return false end end
    return true
  end
end
local path_code, lookup_code = words_match(PATH_WORDS), words_match(LOOKUP_WORDS)

local function bcd(v) return (v // 10) * 16 + v % 10 end

if next(light) then
  dwrc.on_exec(PATH_BUILT, function(ctx)
    if not path_code(ctx) then return false end
    local sp = ctx:reg("sp")
    if not R.from_script(ctx, sp) then return false end  -- a map script's load
    local path = cstring(ctx, sp + R.path_at, 32)
    local file = (path:match("([^\\]+)$") or path):upper()
    local copy = light[file]
    if copy and only_wild(ctx, ctx:reg(R.path_type)) then ctx:write_bytes(sp + R.path_at + #path - 4, ".WLD") end
    return false
  end)
  dwrc.on_exec(LOOKUP_FILE_TABLE + 4, function(ctx)
    if not lookup_code(ctx) then return false end
    local path = cstring(ctx, ctx:reg("a1"), 64)
    local copy = light_names[(path:match("([^\\]+)$") or path):upper()]
    if not copy then return false end
    -- FileLookup: CdlLOC {minute, second, sector (BCD), track}, then the size
    local lookup, i = ctx:reg("a0"), copy.lba + 150  -- CdIntToPos counts the 2-second pregap
    ctx:write8(lookup, bcd(i // 75 // 60))
    ctx:write8(lookup + 1, bcd(i // 75 % 60))
    ctx:write8(lookup + 2, bcd(i % 75))
    ctx:write32(lookup + 4, copy.size)
    ctx:set_reg("sp", ctx:reg("sp") + R.lookup_frame)  -- undo the first instruction
    ctx:ret(1)
    return true
  end)
end

-- Names in their words ----------------------------------------------------------------
--
-- What a Digimon says is text in the map's script (DG.SCN; Europe DG0..4.SCN),
-- so a replacement that talks before its battle said the original's name: on
-- map 76 (MAPHEAD `SET_SCRIPT 73 76`: Sharmamon in slots 3 and 4) the second
-- Sharmamon (script id 9, DG.SCN script 73 section 9) says "I'm Sharmamon. Who
-- are you?", and as Guilmon it said so under the name Guilmon. (Most wild
-- Digimon's lines name no one: map 70's, script 67, are "We're friends
-- already." and the like.) The name above the text is the speaker's type's
-- (getSpeakerName); the text is copied from the script by showTextbox(box,
-- speaker) one page at a time into the box's lines: TEXTBOX_LINES_PTR +
-- vramRow * the line size (64 bytes, Europe 80), half a line further in
-- vramMode 2 (modes 1 and 2 have half a line each), the other page's rows when
-- doubleBuffered (TEXTBOX_DATA: usedRows, then boxes of 0x34: doubleBuffered
-- +23, backPage +24, vramMode +28, vramRow +32, vramRows +36). At its `jr ra`
-- the page is complete: the speaker's row first (unless speaker 255), then
-- lines ending 0D xx, the last one ending 0, each drawn by drawString2. There
-- every whole-word name of a replaced Digimon becomes its replacement's: the
-- speaker's own (the slot whose NPC_ENTITIES scriptId, +0x65, it is, as
-- scriptIdToEntityId finds it; slot + 5 on the game's maps) when the speaker is
-- a replacement, any other Digimon of the map when all its slots became one
-- and the same Digimon.
-- A line that gets wider than the text area (a glyph from x 244 on isn't
-- drawn) gives its last words to the next line, or to a new line while the
-- page has rows. The USA release writes the name in ASCII, which drawString2
-- draws with the same glyphs (as the speaker's name), and a line still longer
-- than its bytes has its letters put in ASCII too. Widths: the USA font is
-- proportional (CHAR_TO_GLYPH_TABLE codes, GLYPH_DATA 11 rows then the width;
-- a full-width space advances by the glyph before it), Europe's letters,
-- digits and some punctuation are 8 wide, the rest 12.

local TB = R.textbox
local TEXT_LIMIT, LINE = 244, TB.line
local textbox_code = words_match(TB.words)
local EU_NARROW = { [0x8148] = true, [0x8149] = true, [0x8166] = true, [0x8143] = true, [0x8144] = true, [0x8146] = true, [0x817C] = true, [0x815E] = true, [0x8169] = true, [0x816A] = true }
local ASCII_CODES = { [0x20] = 0x8140, [0x2D] = 0x817C, [0x2E] = 0x8142, [0x2C] = 0x8143, [0x21] = 0x8149, [0x3F] = 0x8148 }
local glyph_widths   -- USA: code -> width, read from the game's table once

-- An ASCII byte's full-width code (convertAsciiToJis, as far as names need it).
local function ascii_code(b)
  if b >= 0x41 and b <= 0x5A then return 0x8260 + b - 0x41 end
  if b >= 0x61 and b <= 0x7A then return 0x8281 + b - 0x61 end
  if b >= 0x30 and b <= 0x39 then return 0x824F + b - 0x30 end
  return ASCII_CODES[b]
end

-- A full-width code's letter, digit, space or hyphen.
local function code_char(code)
  if code >= 0x8260 and code <= 0x8279 then return string.char(code - 0x8260 + 65) end
  if code >= 0x8281 and code <= 0x829A then return string.char(code - 0x8281 + 97) end
  if code >= 0x824F and code <= 0x8258 then return string.char(code - 0x824F + 48) end
  if code == 0x8140 then return " " end
  if code == 0x817C then return "-" end
  return nil
end

local function code_width(ctx, code)
  if not TB.glyphs then
    if code == 0x8140 or (code >= 0x8260 and code < 0x829B) or (code >= 0x824F and code < 0x8259) or (code >= 0x8341 and code < 0x8395) or EU_NARROW[code] then return 8 end
    return 12
  end
  if not glyph_widths then
    local codes, data, n = TB.glyphs[1], TB.glyphs[2], TB.glyphs[3]
    glyph_widths = { other = ctx:read16(data + 24 * (n - 1) + 22) }   -- the last entry: any other code
    for i = n - 2, 0, -1 do glyph_widths[ctx:read16(codes + 2 * i)] = ctx:read16(data + 24 * i + 22) end
  end
  return glyph_widths[code] or glyph_widths.other
end

-- A line's bytes (without its end) as drawString2 reads them: { s = bytes, code, c = letter, gap, tab }.
local function text_units(s)
  local units, i = {}, 1
  while i <= #s do
    local b, u = s:byte(i), nil
    if b == 3 then u = { s = s:sub(i, i + 3) }
    elseif b == 1 or b == 2 then u = { s = s:sub(i, i + 1) }
    elseif b == 0x0F then u = { s = s:sub(i, i + 1), gap = TB.glyphs and 6 or 8 }
    elseif b == 0x0C or b == 0x0E or (TB.glyphs and b >= 0x16 and b <= 0x1C) then u = { s = s:sub(i, i + 1), tab = true }
    elseif b < 0x80 and TB.glyphs then
      local code = ascii_code(b)
      u = { s = s:sub(i, i), code = code, c = code and code_char(code) }
    else
      local code = b * 256 + (s:byte(i + 1) or 0)
      u = { s = s:sub(i, i + 1), code = code, c = code_char(code) }
    end
    units[#units + 1] = u
    i = i + #u.s
  end
  return units
end

-- Width in pixels, or nil with a tab (columns the mod doesn't work out).
local function text_width(ctx, units, from, to)
  local x, adv = 0, 12
  for k = from or 1, to or #units do
    local u = units[k]
    if u.tab then return nil end
    if u.gap then x = x + u.gap
    elseif u.code == 0x8140 and TB.glyphs then x = x + adv
    elseif u.code then adv = code_width(ctx, u.code) x = x + adv
    elseif #u.s == 1 then adv = 6 x = x + adv end   -- other ASCII
  end
  return x
end

local function letter(u) return u and u.c and u.c:match("%w") ~= nil end

-- A type's name to look for (letters as ASCII) and its units to write: the
-- USA's in ASCII, Europe's full-width as the game has it.
local function text_name(ctx, t)
  if PARA.name then
    local s = cstring(ctx, ref(ctx, REFS.data) + t * PARA.size + PARA.name, 20)
    return s, text_units(s)
  end
  local raw = cstring(ctx, ctx:read32(ref(ctx, REFS.shown) + 4 * t), 44)
  while raw:sub(-2) == "\x81\x40" do raw = raw:sub(1, -3) end
  return ascii(raw), text_units(raw)
end

-- { from = a name, to = units } for this speaker on this map.
local function renames(ctx, speaker)
  local n, to, order = listed(ctx), {}, {}
  -- the speaker's slot (scriptIdToEntityId: NPC_ENTITIES[i].scriptId), when it is a replacement
  local own
  for i = 0, n - 1 do
    if speaker < 0xC8 and ctx:read8(NPC_ENTITIES + i * NPC_SIZE + NPC_SCRIPT_ID) == speaker then
      if (mark(ctx, i) & CHOSEN) ~= 0 then own = { o = mark(ctx, i) & 0x3FFF, t = ctx:read16(slot_at(i)) } end
      break
    end
  end
  for i = 0, n - 1 do
    local mk = mark(ctx, i)
    if (mk & (WILD | CHOSEN)) ~= 0 then
      local o = mk & 0x3FFF
      local now = (mk & CHOSEN) ~= 0 and ctx:read16(slot_at(i)) or o
      if to[o] == nil then to[o], order[#order + 1] = now, o elseif to[o] ~= now then to[o] = false end
    end
  end
  if own then to[own.o] = own.t end
  local out = {}
  for _, o in ipairs(order) do
    if to[o] and to[o] ~= o then
      local from = text_name(ctx, o)
      local name, units = text_name(ctx, to[o])
      if #from >= 3 and name ~= "" and name ~= from then out[#out + 1] = { from = from, to = units } end
    end
  end
  return out
end

-- Every whole-word `from` in a line's units becomes `to`.
local function rename(units, from, to)
  local out, k, changed = {}, 1, false
  while k <= #units do
    local hit = not letter(units[k - 1])
    for j = 1, #from do
      if not hit then break end
      local u = units[k + j - 1]
      hit = u ~= nil and u.c == from:sub(j, j)
    end
    if hit and not letter(units[k + #from]) then
      for _, u in ipairs(to) do out[#out + 1] = u end
      k, changed = k + #from, true
    else
      out[#out + 1] = units[k]
      k = k + 1
    end
  end
  return out, changed
end

local function joined(units, from, to)
  local t = {}
  for k = from or 1, to or #units do t[#t + 1] = units[k].s end
  return table.concat(t)
end

local function slice(units, from, to)
  local t = {}
  for k = from, to do t[#t + 1] = units[k] end
  return t
end

local function rewrite_page(ctx, box, speaker, list)
  local e = TB.data + 4 + box * 0x34
  local mode, first_row, rows = ctx:read32(e + 28), ctx:read32(e + 32), ctx:read32(e + 36)
  if rows == 0 or rows > 16 or mode > 2 then return end
  local base = ctx:read32(TB.lines) + first_row * LINE
  if mode == 2 then base = base + LINE // 2 end
  if ctx:read8(e + 23) == 1 then base = base + ((ctx:read32(e + 24) ~ 1) & 1) * rows * LINE end
  local room = mode == 0 and LINE or LINE // 2
  local limit = mode == 0 and TEXT_LIMIT or TEXT_LIMIT // 2
  local top = speaker ~= 0xFF and 1 or 0

  -- the page's lines as written: units and end (0D xx, or 0 for the last)
  local lines, any = {}, false
  for r = top, rows - 1 do
    local raw = ctx:read_bytes(base + r * LINE, room)
    local units, term = {}, nil
    for _, u in ipairs(text_units(raw)) do
      local b = u.s:byte(1)
      if b == 0 then term = "\0" break end
      if b == 0x0D then term = u.s break end
      units[#units + 1] = u
    end
    if not term then return end   -- not a page showTextbox wrote
    local orig = joined(units) .. term
    for _, rn in ipairs(list) do
      local changed
      units, changed = rename(units, rn.from, rn.to)
      any = any or changed
    end
    lines[#lines + 1] = { units = units, term = term, orig = orig }
    if term == "\0" then break end
  end
  if not any or lines[#lines].term ~= "\0" then return end

  -- too wide: the last words go on to the next line, or a new one
  local space = text_units("\x81\x40")[1]   -- a full-width space, as the game's text has
  for i = 1, #lines do
    local L = lines[i]
    local w = text_width(ctx, L.units)
    if w and w > limit then
      local cut
      for k = #L.units - 1, 2, -1 do
        if L.units[k].c == " " and (text_width(ctx, L.units, 1, k - 1) or limit + 1) <= limit then cut = k break end
      end
      if cut and (i < #lines or top + #lines < rows) then
        local rest = slice(L.units, cut + 1, #L.units)
        L.units = slice(L.units, 1, cut - 1)
        if i < #lines then
          local nxt = lines[i + 1]
          if #nxt.units > 0 then rest[#rest + 1] = space end
          for _, u in ipairs(nxt.units) do rest[#rest + 1] = u end
          nxt.units = rest
        else
          lines[i + 1] = { units = rest, term = "\0" }
          L.term = "\x0D\x00"
        end
      end
    end
  end

  -- longer than its bytes: letters in ASCII (USA), else cut
  for i, L in ipairs(lines) do
    if #joined(L.units) + #L.term > room and TB.glyphs then
      for k, u in ipairs(L.units) do
        if u.c and #u.s == 2 then L.units[k] = { s = u.c, code = u.code, c = u.c } end
      end
    end
    while #joined(L.units) + #L.term > room do L.units[#L.units] = nil end
    local bytes = joined(L.units) .. L.term
    if bytes ~= L.orig then ctx:write_bytes(base + (top + i - 1) * LINE, bytes) end
  end
end

local textbox_call   -- { box, speaker, list } between showTextbox's entry and its return
dwrc.on_exec(TB.entry, function(ctx)
  textbox_call = nil
  if listed(ctx) == 0 or not textbox_code(ctx) then return false end
  local speaker = ctx:reg("a1") & 0xFF
  local list = renames(ctx, speaker)
  if #list > 0 then textbox_call = { box = ctx:reg("a0") & 0xFF, speaker = speaker, list = list } end
  return false
end)
dwrc.on_exec(TB.ret, function(ctx)
  local call = textbox_call
  textbox_call = nil
  if call and textbox_code(ctx) and call.box < 4 then rewrite_page(ctx, call.box, call.speaker, call.list) end
  return false
end)

-- The Arena -----------------------------------------------------------------------------
--
-- File City's Arena (maps 169 and 173, scripts 209 and 213 in DG.SCN):
-- startTournament (0x800E6928) reads the cup number (PStat 3), takes the
-- cup's opponent pool from the map script (section 10: a JUMP_TO per cup,
-- each cup a JUMP_TO table; entry 4 is the pool, types to 0xFE/0xFF, or
-- 0xFE first: types 0..111) and keeps the Digimon recruited to File City
-- (trigger 200 + type), picks seven into sp+60 {cup, types[7]} and calls
-- the stadium overlay's STD_tournamentMain (STD_REL.BIN, 0x800579D8) with
-- it. Its STD_setupParticipants puts them in the bracket, and
-- STD_initializeOpponent (0x80056E2C) loads each opponent's model, gives
-- it the cup tier's stats scaled by its stage and three of its own
-- techniques at random. The bracket draws types 0..111 (a 112-picture
-- sheet; the USA release never draws the names): Expanded Roster 0.21.0
-- draws its new Digimon there too and marks them ("A" at +5 of the file
-- name's 16 bytes), and those may join the grade cups (0..5, open to every
-- Digimon of a stage), not the version or theme cups. The mod reads the pool where startTournament
-- reads it (0x800E6980, `addiu s4, v0, 2`) and replaces the seven at the
-- call (0x800E6C14) with other Digimon of the same stage sharing two
-- specialties, from the cup's pool (so a Fire Cup keeps its fire
-- Digimon; a stage with none of them sharing two takes any of that stage
-- from the pool), all different and none the partner's own. The pool is
-- used whole: being recruited is no longer needed.
--
-- The stadium reads DIGIMON_DATA's level for an opponent's stats (x1, x2,
-- x2.5) and for who wins the matches the player doesn't see, so for the
-- length of STD_tournamentMain the types in STAGES have their stage there
-- (not the partner's own type, whose dodging it also sets), and the game's
-- level again when it returns (the instruction after the call's delay slot).

local POOL_READ = R.pool_read
local POOL_WORD = R.pool_word
local CALL_STD = R.call_std
local CALL_STD_WORDS = R.call_std_words
local ARENA_TYPES = 112
local LAST_GRADE_CUP = 5         -- cups 0..5: Grade D, C, B, A, S, R (STD_GRADES); 6..10 versions, 11..22 themes
local PARTNER_TYPE = R.partner_type
local cup_pool    -- the current cup's pool (set of types), or false: any Digimon
local tournaments = 0

local std_call = words_match(CALL_STD_WORDS)

-- Every STAGES type's level in DIGIMON_DATA: its stage, or the game's again.
local function set_levels(ctx, raised, except)
  local data = ref(ctx, REFS.data)
  for t, stage in pairs(STAGES) do
    local at, game = data + t * PARA.size + PARA.level, stage - (t == 113 and 2 or 1)  -- Meteormon 3 -> 5, the rest one up
    local from, to = game, stage
    if not raised then from, to = stage, game end
    if t ~= except and ctx:read8(at) == from then ctx:write8(at, to) end
  end
end

local function arena_pick(types, limit, orig, cup, pool, used, nonce)
  local tiers = { {}, {} }  -- sharing specialties, then any of the stage
  for t = 0, limit - 1 do
    local c = types[t]
    -- the game's Digimon from the cup's pool; Expanded Roster's own new
    -- Digimon (not its versions of the game's) in the grade cups
    local allowed
    if t < ARENA_TYPES then allowed = not pool or pool[t]
    else allowed = WITH_ROSTER and cup <= LAST_GRADE_CUP and c.arena and c.group == t end
    if allowed and t ~= orig.t and not used[t] and c.name ~= "" then
      if fits(orig, c) then tiers[1][#tiers[1] + 1] = c
      elseif c.ready and c.stage == orig.stage and #c.techs > 0 then tiers[2][#tiers[2] + 1] = c end
    end
  end
  for _, list in ipairs(tiers) do
    if #list > 0 then
      for _, c in ipairs(list) do c.order = mix(nonce * 0x100000 + cup * 0x1000 + orig.t * 0x10 + c.t * 0x10000000) end
      table.sort(list, function(a, b) return a.order < b.order end)
      return list[1]
    end
  end
  return nil
end

if ARENA then
  dwrc.on_exec(POOL_READ, function(ctx)
    if ctx:read32(POOL_READ) ~= POOL_WORD then return false end
    local p = ctx:reg("v0") + 2
    if ctx:read8(p) >= 0xFE then cup_pool = false return false end
    cup_pool = {}
    for i = 0, 255 do
      local t = ctx:read8(p + i)
      if t >= 0xFE then break end
      cup_pool[t] = true
    end
    return false
  end)
  dwrc.on_exec(CALL_STD, function(ctx)
    if not std_call(ctx) then return false end
    local at = ctx:reg("sp") + R.std_arg
    local cup = ctx:read8(at)
    local types, limit = read_types(ctx)
    tournaments = tournaments + 1
    local nonce = EVERY_VISIT and (session + tournaments * 0x9E3779B9) or fixed_seed(ctx)
    local used, out, names = { [ctx:read32(PARTNER_TYPE)] = true }, {}, {}  -- not the partner's own Digimon
    for i = 1, 7 do out[i] = ctx:read8(at + i) end
    for i = 1, 7 do
      local o = types[out[i]]
      if o and out[i] < ARENA_TYPES then
        local pick = arena_pick(types, limit, o, cup, cup_pool, used, nonce)
        if pick then
          used[pick.t] = true
          ctx:write8(at + i, pick.t)
          names[#names + 1] = o.name .. " -> " .. pick.name
        else
          used[o.t] = true
          names[#names + 1] = o.name .. " stays"
        end
      end
    end
    dwrc.log(string.format("DW1 Wild Randomizer: Arena cup %d: %s", cup, table.concat(names, ", ")))
    cup_pool = nil
    set_levels(ctx, true, ctx:read32(PARTNER_TYPE))
    return false
  end)
  dwrc.on_exec(R.std_done[1], function(ctx)
    if ctx:read32(R.std_done[1]) == R.std_done[2] and std_call(ctx) then set_levels(ctx, false) end
    return false
  end)
end

-- Drops ------------------------------------------------------------------------------
--
-- After a won battle, handleBattleEndBox (USA 0x800ED710, Europe
-- 0x80113414) calls battleStatsGainsAndDrops(droppedItems), droppedItems
-- being u8[3] at its sp+36, one per enemy: 0xFF, or
-- DIGIMON_DATA[type].dropItem when DIGIMON_DATA[type].dropChance >
-- randomLimit(100) (none on CURRENT_SCREEN 0x8F), the type being the
-- enemy's Entity.type (ENTITY_TABLE[COMBAT_DATA_PTR->player.entityIds[i +
-- 1]], NPC_ENTITIES[id - 2]: map slot id - 2), so the replacement's. For each
-- enemy listed, BTL_appendItemDroppedText(entity) writes "<name> dropped
-- <item>" from DIGIMON_DATA[entity's type].dropItem again, and at the end
-- spawnDroppedItems(entity, droppedItems[i]) puts the list's item on the
-- ground. dropItem and dropChance are the bytes 4 and 5 after level.
--
-- A wild Digimon the mod picked for (CHOSEN) drops what the original would:
-- the original's dropChance and dropItem, rolled again here. Before
-- that, one time in 100 it drops the DV item of the Digimon it became, when
-- that Digimon has one (in place of the original's drop: the game has one
-- item per enemy). Its DV item: an item with handleEvoItems in ITEM_FUNCTIONS
-- whose target has its name (the game's: EVOLUTION_ITEM_TARGET for items
-- 71..114, 125 -> 64, 126 -> 63, 127 -> 65; Expanded Roster's, past 127:
-- type 180 + item - 128, Numemon 203, Sukamon 204, Moon Mirror's target
-- written into the game's table), Champion or more (the game's Moon Mirror
-- names a WereGarurumon of level 0). By name, so the game's partner copies
-- and Expanded Roster's own versions of a Digimon get its item. The text is
-- told the item at its call (`lw a0, 0(v0)`, `jal`, a nop: at the jal a0's
-- load is still in its delay slot, so the entity is read through v0):
-- DIGIMON_DATA[type].dropItem holds it during the call and gets its own byte
-- back right after. Not in the Arena or Vs mode (GAME_STATE
-- 4 and up), and only for enemies in map slots marked CHOSEN.

local DV_CHANCE = 100           -- one in this many
local DROPS = R.drops
local NAME_ALIAS = { hkabuterimon = "herculeskabuterimon" }  -- the game's name for it

local function name_key(s)
  local k = s:lower():gsub("[^%a]", "")
  return NAME_ALIAS[k] or k
end

-- Digimon name -> its DV item, read from the game's tables (Expanded Roster
-- changes them while the game starts).
local function dv_items(ctx)
  local data = ref(ctx, REFS.data)
  local shown = REFS.shown and ref(ctx, REFS.shown)
  local functions = ref(ctx, DROPS.functions)
  local slti = ctx:read32(LIMIT_SLTI)
  local limit = (slti >> 16) == LIMIT_SLTI_HIGH and math.max(VANILLA_TYPES, math.min(slti & 0xFFFF, 400)) or VANILLA_TYPES
  local targets = {}
  for k = 0, 43 do targets[#targets + 1] = { 71 + k, ctx:read8(DROPS.evo_targets + k) } end
  targets[#targets + 1] = { 125, 64 }
  targets[#targets + 1] = { 126, 63 }
  targets[#targets + 1] = { 127, 65 }
  if functions ~= DROPS.functions[3] then  -- moved: Expanded Roster's items too
    for item = 128, 254 do
      local t = item == 203 and 11 or item == 204 and 39 or 180 + item - 128
      if t < limit then targets[#targets + 1] = { item, t } end
    end
  end
  local items = {}
  for _, e in ipairs(targets) do
    local item, t = e[1], e[2]
    local raw = ctx:read_bytes(data + t * PARA.size, PARA.size)
    if ctx:read32(functions + 4 * item) == DROPS.handle_evo and raw:byte(PARA.level + 1) >= 4 then
      local key = name_key(digimon_name(ctx, raw, 0, t, shown))
      if key ~= "" and not items[key] then items[key] = item end
    end
  end
  return items, data, shown
end

local drops_words = function(ctx)
  for a, w in pairs(DROPS.words) do
    if ctx:read32(a) ~= w then return false end
  end
  return true
end

local dropped = {}     -- entity -> the item it drops (this battle's end)
local text_byte = nil  -- {address, the game's byte} while the text is written

dwrc.on_exec(DROPS.after, function(ctx)
  dropped = {}
  if not drops_words(ctx) or ctx:read8(R.game_state) >= 4 or ctx:read8(DROPS.screen) == 0x8F then return false end
  local n, combat = ctx:read_s16(DROPS.enemy_count), ctx:read32(DROPS.combat)
  if n < 1 or n > 3 or combat < 0x80000000 or combat >= 0x80000000 + ctx:ram_size() then return false end
  local list = ctx:reg("sp") + DROPS.list
  local items, data, shown
  local said = {}
  for i = 0, n - 1 do
    local id = ctx:read8(combat + 0x66D + i)
    local slot, entity = id - 2, ctx:read32(DROPS.entities + 4 * id)
    local mk = slot >= 0 and slot < 8 and mark(ctx, slot) or 0
    if (mk & CHOSEN) ~= 0 and entity == NPC_ENTITIES + slot * NPC_SIZE then
      if not items then items, data, shown = dv_items(ctx) end
      local t, o = ctx:read32(entity), mk & 0x1FFF
      local raw = ctx:read_bytes(data + t * PARA.size, PARA.size)
      local name = digimon_name(ctx, raw, 0, t, shown)
      local dv = items[name_key(name)]
      local item = 0xFF
      if dv and math.random(1, DV_CHANCE) == 1 then
        item = dv
      else
        local orig = data + o * PARA.size + PARA.level
        if ctx:read8(orig + 5) > math.random(0, 99) then item = ctx:read8(orig + 4) end
      end
      ctx:write8(list + i, item)
      dropped[entity] = item
      said[#said + 1] = string.format("%s (for %s): %s%s", name, digimon_name(ctx, ctx:read_bytes(data + o * PARA.size, PARA.size), 0, o, shown),
        item == 0xFF and "nothing" or ("item " .. item), item ~= 0xFF and item == dv and " (its DV item)" or "")
    end
  end
  if #said > 0 then dwrc.log("DW1 Wild Randomizer: drops: " .. table.concat(said, "; ")) end
  return false
end)

dwrc.on_exec(DROPS.text, function(ctx)
  local from = ctx:reg("v0")  -- &ENTITY_TABLE[id]: a0's load from it is still in its delay slot here
  if from < DROPS.entities or from >= DROPS.entities + 40 then return false end
  local entity = ctx:read32(from)
  local item = dropped[entity]
  if not item or item == 0xFF or not drops_words(ctx) then return false end
  local at = ref(ctx, REFS.data) + ctx:read32(entity) * PARA.size + PARA.level + 4
  text_byte = { at, ctx:read8(at) }
  ctx:write8(at, item)
  return false
end)

dwrc.on_exec(DROPS.text_done, function(ctx)
  if text_byte then
    ctx:write8(text_byte[1], text_byte[2])
    text_byte = nil
  end
  return false
end)

-- Walls ------------------------------------------------------------------------------
--
-- A Digimon's radius is also what the game tests against walls
-- (checkMapCollisionX/Z: the tiles at its position plus and minus the
-- radius) and, in a battle, against the battle's edges
-- (entityCheckCombatArea), so a big replacement on a narrow map, or a big
-- partner that had stopped near an edge (the partner walks through walls on
-- the field), could be shut in on every side: it couldn't move, and contact
-- techniques never came. For these tests no Digimon counts as wider than the
-- tamer, so it can go wherever he can; reach, hits and bodies in each other's
-- way keep the real radius, and the Arena and Vs mode (GAME_STATE 4 and up)
-- are left alone. Each spot is after the radius was read and before anything
-- used it. Expanded Roster does the same at the same spots, which changes
-- nothing more.

local WIDEST = 100              -- the tamer's radius
for _, spot in ipairs(R.walls) do
  local at, word, reg = spot[1], spot[2], spot[3]
  dwrc.on_exec(at, function(ctx)
    local radius = ctx:reg(reg)
    if radius > WIDEST and radius < 0x8000 and ctx:read8(R.game_state) < 4 and ctx:read32(at) == word then ctx:set_reg(reg, WIDEST) end
    return false
  end)
end

-- Room to draw ----------------------------------------------------------------------
--
-- A frame's drawing goes into GS_WORK_BASES (USA 0x8015DBA8, Europe
-- 0x80174C38): two packet buffers of 0x14000 bytes (80 KB), one for the frame
-- being built and one for the frame the GPU draws, chosen each frame with
-- GsSetWorkBase(GS_WORK_BASES[ACTIVE_FRAMEBUFFER]) (main loop, battles,
-- menus: 75 calls on USA, 66 on Europe). Nothing checks the end: a frame
-- with more goes on into GS_VIEWPOINT and the partner's animation and bone
-- data (Europe: straight into the animation data), and the next time the
-- partner is drawn the game reads a bone's model through a broken pointer
-- and stops (an address error; the kernel's exception loop). A polygon takes ~23 bytes. The game's own
-- Digimon never come near it, but with Expanded Roster's new Digimon in the
-- wild three big ones and a big partner do: a player's Kimeramon beside
-- three wild Raremon in Factorial Town (map 155) went 3.3 KB past (634 + 3 x
-- 547 polygons; the town itself takes ~32 KB).
--
-- With the heap moved (see the top) the game's own heap (USA 0x801BFB70,
-- Europe 0x801C8CD0, to 0x801EFF00) is never used, so the second buffer
-- moves to its last 0x24000 bytes (144 KB) and the first one keeps both of
-- the old halves (160 KB). GsSetWorkBase is hooked at its first word; only
-- the second buffer's address is changed. Expanded Roster may put tables at
-- the bottom of that heap (InitHeap3's start, as this mod's heap hook sees
-- it): only done when they end below the new buffer. Remembered in RAM
-- (ROOM_AT), so save states carry it; a state made before has none, and
-- takes the room when the heap was moved and that space is still empty.
-- Without the 8 MiB heap the buffers stay the game's.

local ROOM = 0x24000
local SET_WORK_BASE = R.set_work_base[1]
local SECOND = R.work_bases + 0x14000
local NEW_SECOND = R.old_heap_end - ROOM

room_for_drawing = function(ctx, heap_start)
  if heap_start > NEW_SECOND then
    dwrc.log(string.format("DW1 Wild Randomizer: the game's old heap is in use up to %08X; frames keep the game's 80 KB to draw in", heap_start))
    return
  end
  ctx:write32(ROOM_AT, ROOM_SIGN)
  ctx:write32(ROOM_AT + 4, NEW_SECOND)
end

local function empty(ctx, at, len)
  for off = 0, len - 1, 0x1000 do
    if ctx:read_bytes(at + off, 0x1000):find("[^%z]") then return false end
  end
  return true
end

local wait = 0  -- calls before an older state's RAM is looked at again (the second buffer comes every other frame)
dwrc.on_exec(SET_WORK_BASE, function(ctx)
  if ctx:reg("a0") ~= SECOND or ctx:ram_size() < 0x800000 then return false end
  for k = 1, 3 do
    if ctx:read32(SET_WORK_BASE + 4 * (k - 1)) ~= R.set_work_base[k + 1] then return false end
  end
  if ctx:read32(ROOM_AT) ~= ROOM_SIGN then
    -- a state made before: once in a while, look whether the room is there
    if wait > 0 then wait = wait - 1 return false end
    wait = 300
    if ctx:read32(FREEP) < BIG_HEAP or not empty(ctx, NEW_SECOND, ROOM) then return false end
    room_for_drawing(ctx, 0)
  end
  ctx:set_reg("a0", ctx:read32(ROOM_AT + 4))
  return false
end)

dwrc.log(string.format("DW1 Wild Randomizer (%s): %s%s", R.name, EVERY_VISIT and "new Digimon every visit" or "the same Digimon every visit",
  WITH_ROSTER and ", Expanded Roster's Digimon included when it is installed" or ""))
