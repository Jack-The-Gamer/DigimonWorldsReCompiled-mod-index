-- What differs between the releases the mod runs on: Digimon World (USA,
-- SLUS-01032) and Digimon World (Europe, SLES-02914). Addresses and names
-- from the dw_decomp decompilation (config/us and config/eu symbols; the
-- European executable and overlays were compiled with less optimisation, so
-- hooks in the middle of a function were read in its own code). Every other
-- file reads its release's facts from here; `nil` means the release has no
-- such thing. Returns the table for dwrc.serial, or nil.

local US = {
  serial = "SLUS-01032",
  title = "Digimon World (USA)",
  exe = "SLUS_010.32",
  exe_code = 0x80090800,          -- the executable's first byte after its 2 KiB header
  rel_bin_offsets = 0x8012B96C,   -- the overlays' load addresses (16 words)
  rel_bin_files = 0x8012BA8C,     -- and their names (16 pointers)
  file_offset_table = 0x8011FE1C, -- every file: {sector, size, name*}, up to size 0

  -- DigimonPara: the USA one starts with name[20]
  para = { size = 0x34, name = 0, bones = 20, radius = 24, height = 26, attribute = 28, level = 29, special = 30, moves = 35 },
  -- names: in DigimonPara (USA), or DIGIMON_NAMES' char * (Europe, full-width Shift-JIS)
  names = nil,

  tables = {
    DIGIMON_DATA = 0x8012CEB4, DIGIMON_SKELETONS = 0x8011CE60, PTR_DIGIMON_FILE_NAMES = 0x8011D19C,
    ORIGINAL_DIGIMON_TYPES = 0x8012A84C, TOURNAMENT_SCHEDULE = 0x80130198, DIGIMON_VBALL_SOUND_ID = 0x80127F40,
    RAISE_DATA = 0x801225BC, ITEM_TAKE_DISTANCE = 0x80122D24, DIGIMON_VLALL_SOUND_ID = 0x80127EFC,
    CARD_DATA = 0x8012FFD8, EVOLUTION_REQS = 0x8012ABEC, EVOLUTION_STATS_GAINS = 0x8012B2D0,
    EVOLUTION_PATHS = 0x8012B66C, MOVE_NAMES = 0x80126054, MOVE_DATA = 0x8012623C,
  },
  init_heap3 = 0x80090F24,        -- InitHeap3(start, size), called by initializeHeap()
  heap_start = 0x801BFB70,        -- what initializeHeap() passes (from _end)
  heap_end = 0x801EFF00,          -- where it ends: 64 KiB below the stack top
  stack_top = 0x801FFFF0,

  -- lib/limits.lua: address, the instruction there (slti/sltiu rt, rs, limit)
  type_limits = {
    { 0x800A1F98, 0x2A2100B4 }, -- loadMMD: type < 180
    { 0x800A258C, 0x288100B4 }, -- getEntityModelComponent: type < 180
    { 0x800A2840, 0x2A0100B4 }, -- loadMMDAsync: type < 180 (the evolution's next model)
    { 0x800A2A70, 0x2A2100B4 }, -- applyMMD: type < 180
    { 0x800C64F8, 0x2A010042 }, -- loadPartnerSounds: type < 66, else the default voice 15
    { 0x800E9188, 0x2A010042 }, -- loadVLALL (the evolution's voice): type <= 65, else voice 15
  },
  finisher_checks = {
    { "SLUS_010.32", 0x800A46C8, 0x2CA10071 }, -- initializePartner
    { "SLUS_010.32", 0x800F5E34, 0x28A10071 }, -- VS__tickDigimonSenile
    { "BTL_REL.BIN", 0x80058734, 0x28A10071 }, -- BTL_tickEnemyAI
    { "BTL_REL.BIN", 0x8005A1AC, 0x28810071 }, -- BTL_tickMeleeAttack
    { "BTL_REL.BIN", 0x8005BCA4, 0x28E10071 }, -- BTL_calculateHitChance
    { "BTL_REL.BIN", 0x8005BFC4, 0x2A010071 }, -- BTL_calculateDamage
    { "BTL_REL.BIN", 0x8005C10C, 0x2A010071 }, -- BTL_calculateDamage
    { "BTL_REL.BIN", 0x8005D3D8, 0x28410071 }, -- BTL_isMoveUsable
    { "BTL_REL.BIN", 0x8005D824, 0x2A610071 }, -- BTL_startQueuedMove
    { "BTL_REL.BIN", 0x8005DB2C, 0x2A210071 }, -- BTL_setupMoveExecution
    { "BTL_REL.BIN", 0x8005DCC4, 0x2A210071 }, -- BTL_setupMoveExecution
    { "BTL_REL.BIN", 0x8005E050, 0x28410071 }, -- BTL_addFinisherProgress
    { "STD_REL.BIN", 0x8005729C, 0x28410071 }, -- STD_initializeOpponent
    { "STD_REL.BIN", 0x800574BC, 0x2C610071 }, -- STD_initializeOpponent
    { "STD_REL.BIN", 0x800601CC, 0x28A10071 }, -- STD_tickEnemyAI
    { "STD_REL.BIN", 0x80061D74, 0x28810071 }, -- STD_tickMeleeAttack
    { "STD_REL.BIN", 0x80063D6C, 0x28E10071 }, -- STD_applyPartnerStatsToFighter
    { "STD_REL.BIN", 0x80063FAC, 0x2A010071 }, -- STD_calculateDamage
    { "STD_REL.BIN", 0x800640F4, 0x2A010071 }, -- STD_calculateDamage
    { "STD_REL.BIN", 0x8006517C, 0x28410071 }, -- STD_isMoveUsable
    { "STD_REL.BIN", 0x800655C8, 0x2A610071 }, -- STD_startQueuedMove
    { "STD_REL.BIN", 0x800659AC, 0x2A010071 }, -- STD_setupMoveExecution
    { "STD_REL.BIN", 0x80065B44, 0x2A010071 }, -- STD_setupMoveExecution
    { "STD_REL.BIN", 0x80065E84, 0x28410071 }, -- STD_addFinisherProgress
    { "VS_REL.BIN",  0x8005B9F0, 0x28E10071 }, -- VS_applyPartnerStatsToFighter
    { "VS_REL.BIN",  0x8005BC20, 0x28C10071 }, -- VS_rollAttackOutcome
    { "VS_REL.BIN",  0x8005CB84, 0x28410071 }, -- VS_isMoveUsable
    { "VS_REL.BIN",  0x8005CF80, 0x2A610071 }, -- VS_startFighterMove
    { "VS_REL.BIN",  0x8005D364, 0x2A210071 }, -- VS_playMoveEffect
    { "VS_REL.BIN",  0x8005D384, 0x2A210071 }, -- VS_playMoveEffect
    { "VS_REL.BIN",  0x8005D868, 0x28410071 }, -- VS_addFinisherProgress
    { "EVL_REL.BIN", 0x80063A0C, 0x2C810071 }, -- EVL_applyEvolution
  },
  generic_attack = {
    { "BTL_REL.BIN", 0x8005B7B8, 0x24020079 },
    { "STD_REL.BIN", 0x800638AC, 0x24020079 },
    { "VS_REL.BIN",  0x8005B530, 0x24020079 },
    { "BTL_REL.BIN", 0x800596DC, 0x24070079 }, -- BTL_tickFlatState
    { "STD_REL.BIN", 0x8006133C, 0x24070079 }, -- STD_tickFlatState
    { "SLUS_010.32", 0x800F53D0, 0x24070079 }, -- VS__tickDigimonFlat
  },
  name_check = { "SLUS_010.32", 0x8010FC0C, 0x28410079 }, -- drawMoveName
  has_digimon_raised = 0x800FF824,
  set_digimon_raised = 0x800FF7F8,
  new_game_scene = 0x800EF1E0,
  -- lib/starters.lua: main's new game, where both partner types meet in s0
  -- (sw zero,16(sp) ... addu a0,s0,zero), right after initializePartner
  -- returns (jal setDigimonRaised), and newGameStateMachine's next state
  starter = { at = 0x800EE9DC, words = { 0xAFA00010, 0xAFA00014, 0xAFA00018, 0x02002021 },
    after = 0x800EE9FC, after_word = 0x0C03FDFE, next_state = 0x80135014 },
  get_original_type = 0x800D9A3C,
  get_efedat_entry = 0x800AEFF4,
  -- initializeDigimonObject: both paths meet here; where the type and the
  -- root PositionData are ({reg} or {stack offset})
  root_scale = { at = 0x800A1094, type = { reg = "s4" }, root = "s1" },
  setup_loaded_efe = { { "BTL_REL.BIN", 0x800650EC }, { "STD_REL.BIN", 0x8006D7D4 }, { "VS_REL.BIN", 0x800638A4 } },
  check_tech = { { "BTL_REL.BIN", 0x8006D8FC }, { "STD_REL.BIN", 0x80075ED8 }, { "VS_REL.BIN", 0x8006BFA8 } },
  evl_set_scratch_top = 0x800601B0,
  efe_data_stack = 0x80134CC8,
  efe_script_context = 0x80134CE8,

  -- lib/files.lua
  lookup_file_table = 0x800A31F8,
  add_file_read_request_path = 0x800E3938,
  add_file_read_request_lookup = 0x800E3BB4,
  -- loadMMD's NPC branch with its path built: the instructions there, the
  -- path's place on the stack, and the return addresses that say the load
  -- comes from a map script ({stack offset, value} each)
  npc_path = { at = 0x800A2188, words = { 0x20420030, 0xA3A20031, 0x0C028CB3, 0x27A40028 }, path = 40, from_script = { { 36, 0x80106A04 } } },

  -- lib/evolution.lua, lib/special.lua
  pickers = { in_training = 0x800E2598, rookie = 0x800E2BB4, champion = 0x800E2F08 },
  partner_tick = 0x800DD7AC,
  -- tickConditions where its level checks meet again: the registers with the level and evoTimer
  ultimate_check = { at = 0x800A9254, level = "s0", timer = "s1" },
  evolution_target = 0x80134E50,
  partner_entity = 0x801557A8,
  partner_para = 0x80138460,
  partner_state = 0x80134C5B,
  trigger_base_ptr = 0x80134FB8,
  special = {
    virus_sukamon = { 0x800A92AC, 0x24020027 },   -- addiu v0, zero, 39
    conditions_tail = { 0x800A9328, 0x87829324 }, -- lh v0, -27868(gp)
    poop_sukamon_test = { 0x800A7EE4, 0x24010027 }, -- addiu at, zero, 39
    poop_search = { 0x800A7EF0, 0x3C018015 },     -- lui at, 0x8015
    eat_poop = { 0x800A8244, 0x9383913C },        -- lbu v1, -28356(gp)
  },

  -- lib/names.lua
  long_names = {
    draw_string = { 0x8010CF24, 0x27BDFFE0 },     -- addiu sp, sp, -32
    glyph_advance = { 0x8010D004, 0x02221021 },   -- addu v0, s1, v0: s1 the glyph's x, v0 its width
    glyph_regs = { x = "s1", w = "v0" },
    draw_string_end = { 0x8010D01C, 0x8FBF001C }, -- lw ra, 28(sp): s2 y
    end_y = { reg = "s2" },
    name_call = { 0x800BB85C, 0x0C0396D4 },       -- jal renderString (the name)
    name_done = { 0x800BB864, 0x3C018014 },       -- lui at, 0x8014
    render_string = { 0x800E5B50, 0x27BDFFC0 },   -- addiu sp, sp, -64
  },

  -- the Digivolution Chart (lib/chart.lua)
  chart = {
    render_chart = 0x800BD940, chart_tick = 0x800B9654, chart_tick_end = 0x800B9B88,
    render_border_box = 0x800BE990, is_key_down = 0x800FC054, play_sound = 0x800C6374,
    is_ui_box_available = 0x800BA1D4, create_animated_ui_box = 0x800C3014, remove_animated_ui_box = 0x800C31FC,
    render_chart_detail = 0x800BA930, load_image = 0x800948A8, draw_sync = 0x800947B0,
    draw_line_3p = 0x800E3D14, draw_line_2p = 0x800E3E7C, draw_chart_strings = 0x800C0718,
    render_string = 0x800E5B50, draw_string = 0x8010CF24, render_inset_box = 0x800BE734,
    menu_sub_state = 0x80134D35, ascii_to_sjis = 0x800F18C8, sjis_to_font = 0x800F1AB0,
    font_codes = 0x801307E0, font_glyphs = 0x80130880,
    evo_chart_detail_colors = 0x80123E6C, chart_to_line_colors = 0x80124A84,
    menu_state = 0x80134D34, player_menu_state = 0x80134D37, chart_selected_digimon = 0x80134D40,
    main_d_80134d46 = 0x80134D46, changed_input = 0x80134EEC, playtime_frames = 0x80134F00,
    evo_chart_boxes = 0x80124544, evo_chart_view_colors = 0x80123E1C,
    gs_out_packet_p = 0x80136FE4, active_ordering_table = 0x80134ED0,
  },

  -- File City's Arena (lib/arena.lua, STD_REL.BIN)
  arena = {
    participant_types = 0x80135150,
    add_bracket = 0x8005DEEC, add_bracket_words = { 0x27BDFFE8, 0x3C018013, 0xAFBF0014 },
    render_tile = 0x8005D5B0, render_words = { [0x8005D578] = 0x90510000, [0x8005D5B0] = 0x0220A021, [0x8005D5FC] = 0x0C024AAF },
    get_clut = 0x80092ABC, from_render = 0x8005D604, load_image = 0x800948A8, draw_sync = 0x800947B0,
  },

  -- lib/cups.lua
  cup = {
    names = 0x801300E0, grades = 0x8013013C, jump_table = 0x800E6F50, jump_table_entry = 0x800E6F9C, write_pstat = 0x80106474,
    -- DGET_REL.BIN, STD_REL.BIN: {address, the instruction there}
    enabled = { 0x80080FEC, 0x27BDFFD0 },
    eligible = { 0x8008121C, 0x27BDFFE8 },
    fair = { 0x80080F7C, 0x27BDFFE8 },
    std_main = { 0x800579D8, 0x27BDFFC8 }, std_base_stats = 0x800799B4, std_grades = 0x80079C24,
    -- STD_initializeOpponent once it has its stage's multiplier and divisor
    -- (Ultimate 25 / 10): the instruction there, the type's and multiplier's registers
    mega = { at = 0x80056F50, word = 0x26F20038, type = "s4", mul = "s1" },
    -- STD_setupParticipants' three looks into STD_WIN_CHANCES (u8[4][3], rows
    -- by the first one's level - 3, columns the second's): `addu v1, v1, row`
    -- there, v1 the column, `row` the row's address
    win = { table = 0x8007A58C, sites = { { 0x8005DB48, 0x00651821, "a1" }, { 0x8005DC64, 0x00681821, "t0" }, { 0x8005DD24, 0x00681821, "t0" } } },
    -- drawTextboxStrings, where a letter's width is added: its and its line's
    -- registers; ACTIVE_INSTRUCTION, SCRIPT_PARAM_1
    letters = { at = 0x80100DFC, word = 0x00161400, width = "s6", y = "s7", instruction = 0x80134FE8, param = 0x80134FF8 },
    -- startTournament's setTrigger(15 + cup) for a win: the cup's register there, and where it goes on
    won = { at = 0x800E6C8C, cup = "s2", skip = 0x800E6C98 },
    words = {
      { "SLUS_010.32", 0x800E6F50, 0x27BDFFE0 },
      { "SLUS_010.32", 0x800E6F9C, 0x27BDFFE0 },
      { "SLUS_010.32", 0x80106474, 0x8F82948C },
      { "SLUS_010.32", 0x800E6C8C, 0x2242000F },
    },
  },
  -- lib/items.lua: the item tables (moved), and its hooks
  items = {
    para = 0x801269DC, names = nil, descs = 0x801279DC, desc_size = 4, functions = 0x80127C88, evo_target = 0x80127C5C,
    set_texture = 0x800E5DFC, handle_evo = 0x800C3860, will_refuse = 0x800A72B0, tamer_item = 0x8013D4D0, refused_fav_food = 0x44,
    load_image = 0x800948A8, draw_sync = 0x800947B0,
    give = { 0x800C5240, 0x27BDFFC0 }, money = 0x80134EB8, -- giveItem(item, amount)
    -- the item bank: {address, the item's register, the base register, the instruction there}
    bank = {
      { 0x801075F0, "a0", "v1", 0x00831821 },
      { 0x80108784, "s0", "v0", 0x02021821 },
      { 0x80108850, "s0", "v0", 0x02021821 },
      { 0x80108958, "s0", "v0", 0x02021821 },
      { 0x80108A20, "s0", "v0", 0x02021021 },
      { 0x80108A54, "s1", "v0", 0x02221821 },
      { 0x80108B54, "s1", "v0", 0x02221821 },
      { 0x80108C08, "s1", "v0", 0x02221021 },
      { 0x80108C40, "s2", "v0", 0x02421821 },
    },
    bank_list = { at = 0x801074AC, word = 0x90870000, item = "a2", pointer = "a0" }, -- the list's loop, top
    patches = {
      { "SLUS_010.32", 0x80107574, 0x2CC10080, 0x2CC100FF }, -- itemKeeperFillItemList: j < 128
      { "SLUS_010.32", 0x80107430, 0x2CA10080, 0x2CA100D0 }, -- shopFillMeritItemList: item < 128 (tables.ITEMS now)
      { "SLUS_010.32", 0x8010BFD4, 0x24050100, 0x24050200 }, -- its list's buffer
      { "SLUS_010.32", 0x80105A30, 0x24072000, 0x24070800 }, -- initializeScripts: the offset table's bytes (892 used), lib/tables.lua
    },
    words = {
      { "SLUS_010.32", 0x800E5DFC, 0x27BDFFD8 },
      { "SLUS_010.32", 0x800C3860, 0x27BDFFE8 },
      { "SLUS_010.32", 0x800A72B0, 0x27BDFFD8 },
    },
  },
  -- lib/script.lua: new scripts; `words` the code its hooks expect
  script = {
    file = "DG.SCN", get_script_section = 0x8010629C, call_script_section = 0x80105B14, set_digimon = 0x800B6118, map_digimon_loaded = 0x800B6108,
    offset_table = 0x801B7ED8, maphead_ptr = 0x80134FAC, map_ptr = 0x80134FB4, active_map_script = 0x80134FC2,
    current_script = 0x80134FC0, current_screen = 0x80134FFE, buffer = 0x4000,
    words = { [0x8010629C] = 0x24830002, [0x80105B14] = 0x27BDFFE0, [0x800B6118] = 0x27BDFFD0, [0x800B611C] = 0xAFBF002C, [0x800B6108] = 0x03E00008 },
  },
  -- lib/walls.lua: checkMapCollisionX, checkMapCollisionZ (one spot per side), entityCheckCombatArea
  walls = {
    game_state = 0x80134F0A,
    spots = { { 0x800C0BF0, 0x00603021, "v1" }, { 0x800C0DAC, 0x8C440000, "v1" }, { 0x800C0DC4, 0x8C440000, "v1" }, { 0x800D36D8, 0x1000004F, "v0" } },
  },
  entity_table = 0x8012F344, npc_models = 0x80137140, freep = 0x80115A24,
  -- lib/room.lua: GsSetWorkBase (lui at; jr ra; sw a0, GsOUT_PACKET_P) and GS_WORK_BASES
  set_work_base = { 0x80098C28, 0x3C018013, 0x03E00008, 0xAC246FE4 }, work_bases = 0x8015DBA8,
  map_digimon_table = 0x8013CB50, npc_entities = 0x80155828, day = 0x80134F04, year = 0x80134F02, hour = 0x80134EBC,

  -- lib/battles.lua
  battle = {
    start_battle = 0x800ABA50, battle_over = 0x80104624, gametime = 0x80134E20,
    deinitialize_fishing = 0x800E4EB4, check_fishing_map = 0x800E4EE4, fishing_data_ptr = 0x80134E6C,
    battle_main_done = 0x800ABACC, -- startBattle, right after BTL_battleMain (0x800ABAC4: jal 0x8005B5F4)
    drawn = 0x800A1214,             -- renderDigimon, past its isOnScreen branch (0x800A120C); s1 = entity
    words = { [0x800ABA50] = 0x27BDFFE0, [0x80104618] = 0x0C02AE94, [0x80104624] = 0x00108403, [0x800E4EB4] = 0x27BDFFE8, [0x800E4EE4] = 0x27BDFFD0,
      [0x800ABAC4] = 0x0C016D7D, [0x800ABACC] = 0x00028600, [0x800A11C8] = 0x00808821, [0x800A120C] = 0x1060007E, [0x800A1214] = 0x8CA40000 },
  },

  -- Sukamon's hint in File City: section 6 of script 162 in each language's script file
  sukamon_hint = { { file = "DG.SCN", at = 0x740C6 } },

  -- Megas at DigimonPara.level 6 (main.lua): the game's checks of level 5
  -- that a Mega passes too. {file, address, the instruction there, the new one}
  mega_patches = {
    -- STD_initializeOpponent: `beq v0, at(5)` to the Ultimate's x2.5 (s1 25,
    -- s3 10; lib/cups.lua makes a Mega's x2.8) -> level >= 5 (a level 6 met
    -- no case and kept whatever s1/s3 held)
    { "STD_REL.BIN", 0x80056F10, 0x1041000D, 0x0041082A }, -- slt at, v0, at
    { "STD_REL.BIN", 0x80056F14, 0x00000000, 0x1020000C }, -- beq at, zero, 0x80056F48
    -- EVL_applyEvolution: addTamerLevel(100, 1) into level 5 -> 5 and up
    { "EVL_REL.BIN", 0x80063744, 0x14410004, 0x0041082B }, -- sltu at, v0, at (at = 5)
    { "EVL_REL.BIN", 0x80063748, 0x00000000, 0x14200003 }, -- bne at, zero, 0x80063758 (its delay slot: a0 = 100, unused there)
    -- and 96 hours of life into level 5 -> 5 and up (the branch's delay
    -- slot moves into the load's, which v0 isn't used in)
    { "EVL_REL.BIN", 0x800637B0, 0x00000000, 0x00609021 }, -- addu s2, v1, zero
    { "EVL_REL.BIN", 0x800637B4, 0x14410009, 0x0041082B }, -- sltu at, v0, at (at = 5 since 0x8006377C)
    { "EVL_REL.BIN", 0x800637B8, 0x00609021, 0x14200008 }, -- bne at, zero, 0x800637DC (delay slot: the evolution-item flag's load)
  },
}

local EU = {
  serial = "SLES-02914",
  title = "Digimon World (Europe)",
  exe = "SLES_029.14",
  exe_code = 0x80090800,
  rel_bin_offsets = 0x801357B4,
  rel_bin_files = 0x801358D4,
  file_offset_table = 0x80125F44,

  -- Where each overlay's bss starts in its file (dw_decomp config/eu/*.yaml):
  -- the European files carry leftover bytes there, code-shaped ones too
  -- (MOV_REL.BIN's buffers hold 261 lui/addiu pairs that look like table
  -- references, STD 18, KAR 16, FISH 3), so the scan stops there.
  code_end = {
    ["BTL_REL.BIN"] = 0x29A8C, ["DOO2_REL.BIN"] = 0x27EC, ["DOOA_REL.BIN"] = 0x629C, ["EAB_REL.BIN"] = 0x1E70,
    ["ENDI_REL.BIN"] = 0x12BC, ["EVL_REL.BIN"] = 0x54A4, ["FISH_REL.BIN"] = 0xEB88, ["KAR_REL.BIN"] = 0xA3C0,
    ["MOV_REL.BIN"] = 0xC04, ["MURD_REL.BIN"] = 0x21FC, ["STD_REL.BIN"] = 0x3246C, ["TRN_REL.BIN"] = 0x7CF4,
    ["TRN2_REL.BIN"] = 0x61CC, ["VS_REL.BIN"] = 0x31B88,
  },

  -- DigimonPara without the name (0x20 bytes)
  para = { size = 0x20, bones = 0, radius = 4, height = 6, attribute = 8, level = 9, special = 10, moves = 15 },
  names = 0x8013A1DC,             -- DIGIMON_NAMES: char *[180]

  tables = {
    DIGIMON_DATA = 0x80138B5C, DIGIMON_SKELETONS = 0x80122DD4, PTR_DIGIMON_FILE_NAMES = 0x80123110,
    ORIGINAL_DIGIMON_TYPES = 0x8013AA8C, TOURNAMENT_SCHEDULE = 0x801348BC, DIGIMON_VBALL_SOUND_ID = 0x801313BC,
    RAISE_DATA = 0x80129A2C, ITEM_TAKE_DISTANCE = 0x8012A194, DIGIMON_VLALL_SOUND_ID = 0x80131378,
    CARD_DATA = 0x801346FC, EVOLUTION_REQS = 0x80134A30, EVOLUTION_STATS_GAINS = 0x80135114,
    EVOLUTION_PATHS = 0x801354B0, MOVE_NAMES = 0x8012FAD0, MOVE_DATA = 0x8012FCB8,
    DIGIMON_NAMES = 0x8013A1DC,
  },
  init_heap3 = 0x80091074,
  heap_start = 0x801C8CD0,
  heap_end = 0x801EFF00,
  stack_top = 0x801FFFF0,

  type_limits = {
    { 0x800A1640, 0x2A4100B4 }, -- loadMMD
    { 0x800A1D4C, 0x2A2100B4 }, -- getEntityModelComponent
    { 0x800A20DC, 0x284100B4 }, -- loadMMDAsync
    { 0x800A23C8, 0x2A4100B4 }, -- applyMMD
    { 0x800CE8B0, 0x2A010042 }, -- loadPartnerSounds
    { 0x80105900, 0x2A410042 }, -- loadVLALL
  },
  finisher_checks = {
    { "SLES_029.14", 0x800A52C8, 0x2C410071 }, -- initializePartner
    { "VS_REL.BIN",  0x80065544, 0x28410071 }, -- VS__tickDigimonSenile (in the overlay here)
    { "BTL_REL.BIN", 0x80058EB8, 0x28410071 }, -- BTL_tickEnemyAI
    { "BTL_REL.BIN", 0x8005B014, 0x28410071 }, -- BTL_tickMeleeAttack
    { "BTL_REL.BIN", 0x8005D110, 0x28410071 }, -- BTL_calculateHitChance
    { "BTL_REL.BIN", 0x8005D500, 0x2A410071 }, -- BTL_calculateDamage
    { "BTL_REL.BIN", 0x8005D674, 0x2A410071 }, -- BTL_calculateDamage
    { "BTL_REL.BIN", 0x8005EE28, 0x2A210071 }, -- BTL_isMoveUsable
    { "BTL_REL.BIN", 0x8005F3AC, 0x28410071 }, -- BTL_startQueuedMove
    { "BTL_REL.BIN", 0x8005F764, 0x28410071 }, -- BTL_setupMoveExecution
    { "BTL_REL.BIN", 0x8005F964, 0x28410071 }, -- BTL_setupMoveExecution
    { "BTL_REL.BIN", 0x8005FDF0, 0x2A410071 }, -- BTL_addFinisherProgress
    { "STD_REL.BIN", 0x800573E4, 0x28410071 }, -- STD_initializeOpponent
    { "STD_REL.BIN", 0x800576B8, 0x2C410071 }, -- STD_initializeOpponent
    { "STD_REL.BIN", 0x80062208, 0x28410071 }, -- STD_tickEnemyAI
    { "STD_REL.BIN", 0x80064478, 0x28410071 }, -- STD_tickMeleeAttack
    { "STD_REL.BIN", 0x80066C28, 0x28410071 }, -- STD_applyPartnerStatsToFighter
    { "STD_REL.BIN", 0x80066F10, 0x2A410071 }, -- STD_calculateDamage
    { "STD_REL.BIN", 0x80067084, 0x2A410071 }, -- STD_calculateDamage
    { "STD_REL.BIN", 0x80068510, 0x2A210071 }, -- STD_isMoveUsable
    { "STD_REL.BIN", 0x80068A94, 0x28410071 }, -- STD_startQueuedMove
    { "STD_REL.BIN", 0x80068F5C, 0x28410071 }, -- STD_setupMoveExecution
    { "STD_REL.BIN", 0x8006915C, 0x28410071 }, -- STD_setupMoveExecution
    { "STD_REL.BIN", 0x800695B8, 0x2A410071 }, -- STD_addFinisherProgress
    { "VS_REL.BIN",  0x80067B20, 0x28410071 }, -- VS_applyPartnerStatsToFighter
    { "VS_REL.BIN",  0x80067E08, 0x2A410071 }, -- VS_rollAttackOutcome
    { "VS_REL.BIN",  0x80069140, 0x2A410071 }, -- VS_isMoveUsable
    { "VS_REL.BIN",  0x80069660, 0x28410071 }, -- VS_startFighterMove
    { "VS_REL.BIN",  0x80069B20, 0x2A410071 }, -- VS_playMoveEffect
    { "VS_REL.BIN",  0x80069B40, 0x2A410071 }, -- VS_playMoveEffect
    { "VS_REL.BIN",  0x8006A170, 0x2A410071 }, -- VS_addFinisherProgress
    { "EVL_REL.BIN", 0x80064D98, 0x2C410071 }, -- EVL_applyEvolution
  },
  generic_attack = {
    { "BTL_REL.BIN", 0x8005CC0C, 0x24020079 },
    { "STD_REL.BIN", 0x80066740, 0x24020079 },
    { "VS_REL.BIN",  0x80067638, 0x24020079 },
    { "BTL_REL.BIN", 0x8005A2F4, 0x24070079 }, -- BTL_tickFlatState
    { "STD_REL.BIN", 0x8006380C, 0x24070079 }, -- STD_tickFlatState
    { "VS_REL.BIN",  0x800648A4, 0x24070079 }, -- VS__tickDigimonFlat
  },
  name_check = { "SLES_029.14", 0x80109FE0, 0x2A010079 },
  has_digimon_raised = 0x800FC610,
  set_digimon_raised = 0x800FC5D0,
  new_game_scene = 0x801154EC,
  starter = { at = 0x80114B9C, words = { 0xAFA00010, 0xAFA00014, 0xAFA00018, 0x02002021 },
    after = 0x80114BC0, after_word = 0x3204FFFF, next_state = 0x8013BF76 },
  get_original_type = 0x80118800,
  get_efedat_entry = 0x800B1F20,
  -- the type is a local (sp + 56) here, the root in s0
  root_scale = { at = 0x800A03D8, type = { stack = 56 }, root = "s0" },
  setup_loaded_efe = { { "BTL_REL.BIN", 0x80069020 }, { "STD_REL.BIN", 0x8007361C }, { "VS_REL.BIN", 0x80072B00 } },
  check_tech = { { "BTL_REL.BIN", 0x80074A38 }, { "STD_REL.BIN", 0x8007EE64 }, { "VS_REL.BIN", 0x8007E348 } },
  evl_set_scratch_top = 0x800613AC,
  efe_data_stack = 0x8013BD98,
  efe_script_context = 0x8013BDB8,

  lookup_file_table = 0x800A2E10,
  add_file_read_request_path = 0x800FE1DC,
  add_file_read_request_lookup = 0x800FE4BC,
  -- addiu a0,sp,44; jal lookupFileSize; nop. No tail calls here: loadMMD's
  -- ra is thunkLoadMMD's, whose is loadNPCModel's, whose is scriptLoadModel's.
  npc_path = { at = 0x800A18B8, words = { 0x27A4002C, 0x0C028BC1, 0x00000000 }, path = 44,
    from_script = { { 36, 0x8009FD54 }, { 88 + 16, 0x800BA508 }, { 88 + 24 + 16, 0x800EEB7C } } },

  pickers = { in_training = 0x800FC97C, rookie = 0x800FD144, champion = 0x800FD568 },
  partner_tick = 0x800E6FE4,
  ultimate_check = { at = 0x800AA84C, level = "s1", timer = "s0" },
  evolution_target = 0x8013BFE0,
  partner_entity = 0x8016C7F8,
  partner_para = 0x8013FA28,
  partner_state = 0x8013BD2E,
  trigger_base_ptr = 0x8013BF28,
  special = {
    virus_sukamon = { 0x800AA8B0, 0x24020027 },     -- addiu v0, zero, 39
    conditions_tail = { 0x800AA93C, 0x878293EC },   -- lh v0, -27668(gp)
    poop_sukamon_test = { 0x800A9294, 0x24010027 }, -- addiu at, zero, 39
    poop_search = { 0x800A92A0, 0x00008021 },       -- addu s0, zero, zero
    eat_poop = { 0x800A96C0, 0x27BDFFE0 },          -- addiu sp, sp, -32
  },

  long_names = {
    draw_string = { 0x800A467C, 0x27BDFFE0 },     -- addiu sp, sp, -32
    glyph_advance = { 0x800A46D0, 0x02221021 },   -- addu v0, s1, v0 (x += drawGlyph(...))
    glyph_regs = { x = "s1", w = "v0" },
    draw_string_end = { 0x800A46E8, 0x8FBF001C }, -- lw ra, 28(sp)
    end_y = { stack = 40 },                       -- y kept at sp + 40 here
    name_call = { 0x800C151C, 0x0C0404BE },       -- jal renderString (width = letters * 8)
    name_done = { 0x800C1524, 0x3C018014 },       -- lui at, 0x8014
    render_string = { 0x801012F8, 0x27BDFFD8 },   -- addiu sp, sp, -40
    name_x = -0x6D, name_y = -0x33, box = 116,
  },

  chart = {
    render_chart = 0x800C3AF8, chart_tick = 0x800BE228, chart_tick_end = 0x800BE934,
    render_border_box = 0x800C4CF4, is_key_down = 0x800F7C60, play_sound = 0x800CE688,
    is_ui_box_available = 0x800BF934, create_animated_ui_box = 0x800CAA30, remove_animated_ui_box = 0x800CAB3C,
    render_chart_detail = 0x800C03AC, load_image = 0x80094550, draw_sync = 0x80094458,
    draw_line_3p = 0x800FE640, draw_line_2p = 0x800FE800, draw_chart_strings = 0x800C70F8,
    render_string = 0x801012F8, draw_string = 0x800A467C, render_inset_box = 0x800C4A4C,
    menu_sub_state = 0x8013BE05, -- (no ASCII here: text is full width, lib/text.lua measures it)
    evo_chart_detail_colors = 0x8012BAC8, chart_to_line_colors = 0x8012C6E0,
    menu_state = 0x8013BE06, player_menu_state = 0x8013BE04, chart_selected_digimon = 0x8013BE18,
    main_d_80134d46 = 0x8013BE16, changed_input = 0x8013C0B4, playtime_frames = 0x8013C0D0,
    evo_chart_boxes = 0x8012C100, evo_chart_view_colors = 0x8012BA78,
    gs_out_packet_p = 0x8013DFC4, active_ordering_table = 0x8013C0B0,
    -- the page's text area: the stage names are 48-pixel cells ("Traini",
    -- "Traini", "Rookie" in row 0x18 from u 0x30; "Champi", "Ultima" in row
    -- 0x48), "Chart" in the title's place, names up to 160 pixels
    stage_text = { { 0x30, 0x30, 0x18 }, { 0x30, 0x60, 0x18 }, { 0x30, 0x90, 0x18 }, { 0x30, 0, 0x48 }, { 0x30, 0x30, 0x48 } },
    title_text = { -0x19, 0x30 },
    name_max = 0xA0,
    mega_text = { 0x60, 0x48 },  -- after "Ultima"
    -- drawEvoChartStrings reads its int8 type back from the stack: lb v0,
    -- 40(sp); nop; sll v1, v0, 2 (the DIGIMON_NAMES index)
    name_index = { 0x800C7214, 0x00021880, "v0" },
    first_icon_slot = 4,         -- the chart icons' first row starts past "Mega"
  },

  arena = {
    participant_types = 0x8013C1CC,
    add_bracket = 0x8005F524, add_bracket_words = { 0x27BDFFE8, 0xAFBF0010, 0xAFA40018 },
    -- the tile stays in s1 all through STD_renderBracketDigimon here: hooked
    -- where it is first used (sra t9, s1, 6)
    render_tile = 0x8005E8F0, render_words = { [0x8005E8B0] = 0x305100FF, [0x8005E8F0] = 0x0011C983, [0x8005E958] = 0x0C025541 },
    get_clut = 0x80095504, from_render = 0x8005E960, load_image = 0x80094550, draw_sync = 0x80094458,
  },

  -- lib/cups.lua
  cup = {
    names = 0x80134804, grades = 0x80134860, jump_table = 0x80102BC0, jump_table_entry = 0x80102C24, write_pstat = 0x800EE25C,
    -- DGET_REL.BIN, STD_REL.BIN: {address, the instruction there}
    enabled = { 0x80081208, 0x27BDFFD0 },
    eligible = { 0x80081524, 0x27BDFFD8 },
    fair = { 0x8008114C, 0x27BDFFD8 },
    std_main = { 0x80057C70, 0x27BDFFD0 }, std_base_stats = 0x8008384C, std_grades = 0x80083ABC,
    -- STD_initializeOpponent once it has its stage's multiplier and divisor
    -- (Ultimate 25 / 10): the instruction there; type and multiplier on its stack
    mega = { at = 0x80056FCC, word = 0x87A3005C, type_at = 88, mul_at = 48 },
    win = { table = 0x80083E04, sites = { { 0x8005F0F8, 0x00651821, "a1" }, { 0x8005F21C, 0x00651821, "a1" }, { 0x8005F2DC, 0x00651821, "a1" } } },
    -- startTournament's setTrigger(15 + cup) for a win: the cup's register there, and where it goes on
    won = { at = 0x8010286C, cup = "v0", skip = 0x8010287C },
    words = {
      { "SLES_029.14", 0x80102BC0, 0x27BDFFE0 },
      { "SLES_029.14", 0x80102C24, 0x27BDFFE0 },
      { "SLES_029.14", 0x800EE25C, 0x27BDFFF8 },
      { "SLES_029.14", 0x8010286C, 0x2042000F },
    },
  },
  -- lib/items.lua: the item tables (moved), and its hooks
  items = {
    para = 0x80130458, names = 0x80130A58, descs = 0x80130C58, desc_size = 8, functions = 0x80131104, evo_target = 0x801310D8,
    set_texture = 0x80101604, handle_evo = 0x800CB464, will_refuse = 0x800A84F4, tamer_item = 0x80144B48, refused_fav_food = 0x44,
    load_image = 0x80094550, draw_sync = 0x80094458,
    give = { 0x800CD06C, 0x27BDFFB0 }, money = 0x8013C08C, -- giveItem(item, amount)
    -- the item bank: {address, the item's register, the base register, the instruction there}
    bank = {
      { 0x80081454, "s1", "v0", 0x00511021 },
      { 0x80082A78, "s0", "v0", 0x00501821 },
      { 0x80082B94, "s0", "v0", 0x00501821 },
      { 0x80082CFC, "s0", "v0", 0x00501821 },
      { 0x80082E08, "s0", "v0", 0x00501021 },
      { 0x80082E50, "s0", "v0", 0x00501821 },
      { 0x80082FAC, "s1", "v0", 0x00511821 },
      { 0x800830A0, "s1", "v0", 0x00511021 },
      { 0x800830F0, "s1", "v0", 0x00511821 },
    },
    bank_list = { at = 0x8008128C, word = 0x8FA30018, item = "s2", stack = 24 }, -- the list's loop, top
    patches = {
      { "SHOP_REL.BIN", 0x800813AC, 0x2E410080, 0x2E4100FF }, -- itemKeeperFillItemList: j < 128
      { "SHOP_REL.BIN", 0x800811B8, 0x2E410080, 0x2E4100D0 }, -- shopFillMeritItemList: item < 128 (tables.ITEMS now)
      { "SHOP_REL.BIN", 0x80087224, 0x24050100, 0x24050200 }, -- its list's buffer
      { "SLES_029.14", 0x800ED604, 0x24072000, 0x24070800 }, -- initializeScripts: the offset table's bytes (892 used), lib/tables.lua
    },
    words = {
      { "SLES_029.14", 0x80101604, 0x27BDFFD0 },
      { "SLES_029.14", 0x800CB464, 0x27BDFFE0 },
      { "SLES_029.14", 0x800A84F4, 0x27BDFFD0 },
    },
  },
  script = {
    file = "DG0.SCN", get_script_section = 0x800EDFD8, call_script_section = 0x800ED714, set_digimon = 0x800BA5F0, map_digimon_loaded = 0x800BA4E4,
    offset_table = 0x80158BF4, maphead_ptr = 0x8013BF30, map_ptr = 0x8013BF38, active_map_script = 0x8013BF16,
    current_script = 0x8013BF18, current_screen = 0x8013BF62, buffer = 0x4000,
    words = { [0x800EDFD8] = 0x27BDFFF8, [0x800ED714] = 0x27BDFFE0, [0x800BA5F0] = 0x27BDFFE0, [0x800BA5F4] = 0xAFBF0018, [0x800BA4E4] = 0x03E00008 },
  },
  -- lib/walls.lua: checkMapCollisionX, checkMapCollisionZ, entityCheckCombatArea (each stores the radius first)
  walls = {
    game_state = 0x8013C0DA,
    spots = { { 0x800C7780, 0xA7A20016, "v0" }, { 0x800C79D4, 0xA7A20016, "v0" }, { 0x800DB490, 0xA7A20036, "v0" } },
  },
  entity_table = 0x8013A4AC, npc_models = 0x8013E134, freep = 0x8011B968,
  set_work_base = { 0x8009788C, 0x3C018014, 0x03E00008, 0xAC24DFC4 }, work_bases = 0x80174C38,
  map_digimon_table = 0x80144118, npc_entities = 0x8016C878, day = 0x8013C0D4, year = 0x8013C0D2, hour = 0x8013C08A,

  battle = {
    start_battle = 0x800AD904, battle_over = 0x800EBD94, gametime = 0x8013BEEA,
    deinitialize_fishing = 0x801002FC, check_fishing_map = 0x80100330, fishing_data_ptr = 0x8013BFFC,
    battle_main_done = 0x800AD9AC, -- (0x800AD9A4: jal 0x8005C9EC)
    drawn = 0x8009FE24,             -- (branch 0x8009FE1C)
    words = { [0x800AD904] = 0x27BDFFE0, [0x800EBD88] = 0x0C02B641, [0x800EBD94] = 0x00129403, [0x801002FC] = 0x27BDFFE8, [0x80100330] = 0x27BDFFD0,
      [0x800AD9A4] = 0x0C01727B, [0x800AD9AC] = 0x00021600, [0x8009FE1C] = 0x104000A3, [0x8009FE24] = 0x00111880 },
  },

  -- one script file per language: English, French, German, Italian, Spanish
  sukamon_hint = { { file = "DG0.SCN", at = 0x740C2 } },

  mega_patches = {
    -- STD_initializeOpponent (stack: mul at sp+48, div at sp+44)
    { "STD_REL.BIN", 0x80056F6C, 0x10410013, 0x0041082A }, -- slt at, v0, at
    { "STD_REL.BIN", 0x80056F70, 0x00000000, 0x10200012 }, -- beq at, zero, 0x80056FBC
    -- EVL_applyEvolution: tamer level
    { "EVL_REL.BIN", 0x800648C8, 0x14410005, 0x0041082B }, -- sltu at, v0, at
    { "EVL_REL.BIN", 0x800648CC, 0x00000000, 0x14200004 }, -- bne at, zero, 0x800648E0 (delay slot: a0 = 100)
    -- lifetime (level as a halfword at sp+96)
    { "EVL_REL.BIN", 0x80064960, 0x1441000B, 0x0041082A }, -- slt at, v0, at
    { "EVL_REL.BIN", 0x80064964, 0x00000000, 0x1420000A }, -- bne at, zero, 0x80064990 (delay slot: the evolution-item flag's load)
  },
}

local R = ({ ["SLUS-01032"] = US, ["SLES-02914"] = EU })[dwrc.serial]
return R
