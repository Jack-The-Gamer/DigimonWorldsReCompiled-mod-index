-- What differs between the releases: addresses by the names of the
-- ReGame-Labs/dw3_decomp decompilation (config/eu, config/us symbols*.txt)
-- and file numbers. Everything is checked against the disc before the mod
-- changes it. DIGIMON_DATA and TECHS are the same bytes on both discs.

local EU = {
  exe_size = 923648, OVERLAY_VRAM = 0x80082CB0,
  FILE_SECTORS = 0x80044F6C, FILE_SECTOR_COUNTS = 0x800474A4, FILE_COUNT = 2382,
  fileExists = 0x800141E4, getFileSectorCount = 0x80014200, getFileSector = 0x8001421C, getFilePos = 0x80014238,
  CdIntToPos = 0x8002E10C,
  initHeap = 0x80017C5C,
  GAME_PARTNERS = 0x80049490,
  DIGIMON_DATA = 0x8003EF5C, TECHS = 0x80042BDC, findDigimon = 0x800134AC,
  newGame = 0x80016A94,
  findPartnerEntry = 0x8001764C, getPartnerSlots = 0x800176AC, setPartnerSlots = 0x800177D0,
  listPartnerEntries = 0x80017898, addPartnerEntry = 0x80017924, getPartnerEntry = 0x80017A1C,
  setPartnerEntry = 0x80017AB4,
  FILE_FIGHTERS = 0x1CC, FILE_BATTLE_TABLE = 0x1CF, FILE_LAB_SPRITES = 0x2C5, FILE_CARDS = 2038,
  FILE_REPORT = 0x1D1, FILE_LAB = 0x1EC,
  learnDigimon = 0x8008634C,                         -- STFGTREP (the battle report)
  report_list = { 0x80083E74, 0x800848E4 },          -- STFGTREP_runPartner, the function after it
  panel_list = { 0x80085DD0, 0x80087018 },           -- STGDGLAB_updateEntryPanel (the Lab)
  slots_list = { 0x80087600, 0x800885EC },           -- STGDGLAB_runSlotScreen
  createEntryListWindows = 0x8008D7CC, getItemSprite = 0x8008F3D8,
  findRecipe = 0x80083334, hasRecipeId = 0x80083484, LAB_DATA = 0x8008FD68, recipes = 0x8008F768,
  -- text files: the Japanese copy's number, then a copy per language
  TEXT_NAMES = 78, TEXT_DIGIMON_INFO = 71, TEXT_TECH_NAMES = 162, TEXT_TECH_INFO = 155,
  langs = { { "en", 1 }, { "en", 2 }, { "fr", 3 }, { "it", 4 }, { "de", 5 }, { "es", 6 } },
}

local US = {
  exe_size = 919552, OVERLAY_VRAM = 0x80082448,
  FILE_SECTORS = 0x80044B78, FILE_SECTOR_COUNTS = 0x80046DD4, FILE_COUNT = 2199,
  fileExists = 0x800141BC, getFileSectorCount = 0x800141D8, getFileSector = 0x800141F4, getFilePos = 0x80014210,
  CdIntToPos = 0x8002DD18,
  initHeap = 0x800178F8,
  GAME_PARTNERS = 0x80048C44,
  DIGIMON_DATA = 0x8003EB68, TECHS = 0x800427E8, findDigimon = 0x80013484,
  newGame = 0x80016748,
  findPartnerEntry = 0x800172E8, getPartnerSlots = 0x80017348, setPartnerSlots = 0x8001746C,
  listPartnerEntries = 0x80017534, addPartnerEntry = 0x800175C0, getPartnerEntry = 0x800176B8,
  setPartnerEntry = 0x80017750,
  FILE_FIGHTERS = 0x1BE, FILE_BATTLE_TABLE = 0xBE, FILE_LAB_SPRITES = 0x2B6, FILE_CARDS = 2023,
  FILE_REPORT = 0x1C2, FILE_LAB = 0x1DF,
  learnDigimon = 0x80085A38,
  report_list = { 0x800835FC, 0x80084028 },
  panel_list = { 0x8008568C, 0x800869A4 },
  slots_list = { 0x80086F6C, 0x80087F48 },
  createEntryListWindows = 0x8008D06C, getItemSprite = 0x8008EBFC,
  findRecipe = 0x80082ACC, hasRecipeId = 0x80082C1C, LAB_DATA = 0x8008F58C, recipes = 0x8008EF8C,
  TEXT_NAMES = 78, TEXT_DIGIMON_INFO = 71, TEXT_TECH_NAMES = 162, TEXT_TECH_INFO = 155,
  langs = { { "en", 1 } },
}

local R = assert(({ ["SLES-03936"] = EU, ["SLUS-01436"] = US })[dwrc.serial], "this mod doesn't know this release")
R.EXE_LBA = 24
R.EXE_LOAD = 0x80010000
return R
