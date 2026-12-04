-- Guardromon Transmission Network: once the save screen of a
-- Guardromon closes, Guardromon asks whether you would like to use the
-- Transmission Network, and on yes transports you to any other Guardromon
-- you have spoken to (opened the save screen with).
--
-- Made for Digimon World 2003 (SLES-03936), Digimon World 3 (USA,
-- SLUS-01436) and Digimon World 3 (Japan, SLPS-03446), with names and
-- addresses from ReGame-Labs/dw3_decomp (config/<eu|us|jp>/symbols*.txt).
--
-- How the game saves: talking to a Guardromon starts an event of its stage
-- (script SCRIPT_WALK(2, x, y, dir) ... FIELD_COMMAND_PLAY_SAVEDEMO ...
-- SCRIPT_LEAVE(0xC00 + n)): the player walks to a spot beside him, he
-- plays his animation and the field leaves for the save screen, mode
-- 0xC00 + n, n being the save point (1-25, STGMCARD_places[n] the name it
-- shows: string 42 + n of the shop names text, which tells the servers'
-- twins apart, "Asuka Forest Inn" / "Amaterasu Forest Inn"). When the save
-- screen closes it asks for the mode it came from, and the field, started
-- from other than a field, puts the player back at GAME.fieldPos/fieldDir:
-- the spot of the walk.
--
-- What the mod does:
-- * While the save screen of save point n is up (GAME.mode 0xC00 + n, the
--   previous mode n's stage), n joins the network. The network is kept in
--   the save itself: GAME.pad10 (GAME + 0x10, 24 bytes the game never reads
--   or writes, inside the part of GAME a save holds) gets a mark, the save
--   points spoken to (a bit each; the European and Japanese extra chapter,
--   whose stages share their modes with the Amaterasu server's, has a set of
--   its own) and n, as the one whose offer is due.
-- * Back in the field (FIELDSTG_updateField, the field's main task, idle in
--   substate 0, with the previous mode 0xC00 + n): the mod's task opens
--   the way the field menu (START) does: a task in FieldChildren.menu,
--   FieldState.menuOpen and busy set, the player standing, the field task in
--   substate 1, where it waits for the menu to end and then gives the player
--   back control. The menu task is the game's own kind of task (createTask),
--   with its windows and cursor as its children, so the game runs, draws and
--   frees them; its update is taskSetCounter (a setter only battle code
--   uses, harmless on this task), and a hook there runs the menu for a task
--   marked with MENU_MAGIC. Everything the menu knows is in its task's
--   block, so save states taken while it is up load back as they were.
-- * First a question, the way the story asks its yes/no questions
--   (FIELDSTG_runChoice: the panel sprite 0x45 along the bottom of the
--   screen, the question and Yes/No under it, the cursor on Yes). Up/Down,
--   Cross; Triangle answers No.
-- * On Yes, the menu: the field menu's panels (sprites 0x18 and 0x1B/0x1C of
--   FILE_MENU_SPRITES, opening and closing the same way), a title, the
--   other Guardromon of the network (this server's first, then the other
--   server's) and "Stay here", six rows at a time. Up/Down, Cross to go,
--   Triangle to stay.
-- * Going: Guardromon plays his save animation (pose 0x36 with the
--   SAVEDEMO sound, then 0x37 and 90 frames, as at the end of every save
--   event), then the field is left the way a door leaves it
--   (FIELDSTG_leaveField: the field closes as for any exit) for the chosen
--   Guardromon's stage and the spot of his save walk. No warp effect. That
--   is a small event script of the mod's own, run by the game's event code.
-- * The story's locks (see CLOSED and cut_off below): no question while a
--   scene on the way out of a city moves the story on, and no trips to or
--   from a place the story has closed to you.
--
-- Calls into the game come from hooks: each call returns to the hooked
-- address, where the hook makes the next one (a coroutine per hook), and
-- afterwards every register is put back and the hooked code runs as usual.

local MENU_MAGIC = 0x4D4E5447          -- "GTNM" at +0x50 of the menu's task
local SAVE_MAGIC = 0x314E5447          -- "GTN1" at GAME + 0x10

-- GAME.pad10 (GAME + 0x10 .. 0x27)
local G_MAGIC, G_SPOKEN, G_SPOKEN_EXTRA, G_DUE = 0x10, 0x14, 0x18, 0x1C

local STORY_EXTRA = 0x2D                -- GAME.progress in the extra chapter (Europe, Japan)
local LAYER = 0x1002                    -- FIELD_LAYER_MAP
local ONE = 0x1000
local ROWS = 6                          -- rows of the field menu's bigger options panel
local SOUND_SELECT, SOUND_CANCEL, SOUND_CURSOR = 0x8004503C, 0x800450BD, 0x8004513E
local SOUND_MENU_OPEN, SOUND_MENU_CLOSE = 0x40019, 0x4001A
local PAD_UP, PAD_DOWN, PAD_CROSS, PAD_TRIANGLE = 4, 6, 13, 14

local RELEASES = {
  ["SLES-03936"] = {
    name = "Digimon World 2003 (Europe)",
    GAME = 0x80048D34, MODE = 0x26C4, PREV_MODE = 0x26CC, FLAGS1C = 0x2681, FLAGS20 = 0x268C, FLAGS40 = 0x26AA, LANGUAGE = 0x8005CCA8,
    FILE_CACHE = 0x80044B38, SOUND = 0x800519EC, PAD = 0x8004B7D0, FIELD_STATE = 0x80099D80,
    createTask = 0x80014504, createTextWindow = 0x8001AE38, createCursor = 0x8001B364,
    initSpriteDrawer = 0x8001F648, taskSetCounter = 0x800142A4,
    updateField = 0x8008AA10, leaveFieldAfter = 0x8008B6D4, runEvent = 0x80084ECC, OVERLAY_VRAM = 0x80082CB0, FILE_FIELDSTG = 0x166,
    FILE_SECTORS = 0x80044F6C, FILE_SECTOR_COUNTS = 0x800474A4, FILE_COUNT = 2382,
    FILE_MENU_SPRITES = 0x286,
    -- the shop names text: one copy per LANGUAGE (2 English, 3 French, 4 Italian, 5 German, 6 Spanish)
    names = { [2] = { 0x96, "en" }, [3] = { 0x97, "fr" }, [4] = { 0x98, "it" }, [5] = { 0x99, "de" }, [6] = { 0x9A, "es" } },
    extra = true,
  },
  ["SLUS-01436"] = {
    name = "Digimon World 3 (USA)",
    GAME = 0x800484E8, MODE = 0x26BC, PREV_MODE = 0x26C4, FLAGS1C = 0x2677, FLAGS20 = 0x2682, FLAGS40 = 0x26A0,
    FILE_CACHE = 0x80044744, SOUND = 0x80051194, PAD = 0x8004AF78, FIELD_STATE = 0x800990B4,
    createTask = 0x800144DC, createTextWindow = 0x8001AAB4, createCursor = 0x8001AFE0,
    initSpriteDrawer = 0x8001F22C, taskSetCounter = 0x8001427C,
    updateField = 0x8008A154, leaveFieldAfter = 0x8008AE18, runEvent = 0x80084654, OVERLAY_VRAM = 0x80082448, FILE_FIELDSTG = 0x158,
    FILE_SECTORS = 0x80044B78, FILE_SECTOR_COUNTS = 0x80046DD4, FILE_COUNT = 2199,
    FILE_MENU_SPRITES = 0x277,
    names = { [0] = { 0x95, "en" } },
    extra = false,
  },
  ["SLPS-03446"] = {
    name = "Digimon World 3 (Japan)",
    GAME = 0x80048AF0, MODE = 0x26C4, PREV_MODE = 0x26CC, FLAGS1C = 0x2681, FLAGS20 = 0x268C, FLAGS40 = 0x26AA,
    FILE_CACHE = 0x80044964, SOUND = 0x800517A8, PAD = 0x8004B58C, FIELD_STATE = 0x80099A94,
    createTask = 0x80014488, createTextWindow = 0x8001ACD4, createCursor = 0x8001B200,
    initSpriteDrawer = 0x8001F44C, taskSetCounter = 0x80014228,
    updateField = 0x8008A76C, leaveFieldAfter = 0x8008B430, runEvent = 0x80084C64, OVERLAY_VRAM = 0x80082A60, FILE_FIELDSTG = 0x158,
    FILE_SECTORS = 0x80044D98, FILE_SECTOR_COUNTS = 0x80047284, FILE_COUNT = 2363,
    FILE_MENU_SPRITES = 0x277,
    names = { [0] = { 0x94, "ja" } },
    extra = true,
  },
}

-- The first two words of each function the mod calls or hooks: the same on
-- all three discs.
local CODE = {
  createTask = { 0x27BDFFE8, 0xAFBF0010 }, createTextWindow = { 0x27BDFFD8, 0xAFB20018 },
  createCursor = { 0x27BDFFD8, 0xAFB00010 }, initSpriteDrawer = { 0x27BDFFE8, 0xAFB00010 },
  taskSetCounter = { 0x03E00008, 0xAC850018 },                -- jr ra; sw a1, 24(a0)
}
local OVERLAY_CODE = {
  updateField = { 0x27BDFFC0, 0xAFB40030 }, leaveFieldAfter = { 0x27BDFFD8, 0xAFB00010 }, runEvent = { 0x27BDFFC8, 0xAFB40028 },
}

-- The save points: the stage's mode (the same on every disc; the extra
-- chapter's Amaterasu Inn, Forest Inn and Qing Long Tower, WSTAG928/946/958,
-- run as 633, 658 and 670 too), where the save event's walk leaves the
-- player, in pixels, facing `dir`, and the way Guardromon (actor 0x15 on
-- every stage) faces for his save animation. From each stage's save script.
local POINTS = {
  [0x01] = { 522, 0xCF, 0xD0, 3, 7 },      -- Asuka Inn (WSTAG235)
  [0x02] = { 560, 0x178, 0x1AC, 5, 1 },    -- Seiryu Tower (WSTAG430)
  [0x03] = { 568, 0xA0, 0x148, 3, 7 },     -- Asuka Swamp Inn (WSTAG470)
  [0x04] = { 575, 0x2D0, 0x1A0, 5, 1 },    -- Suzaku Inn (WSTAG505)
  [0x05] = { 583, 0x190, 0xE0, 3, 7 },     -- AS South Badland (WSTAG550)
  [0x06] = { 605, 0x43E, 0x204, 5, 1 },    -- Byakko City (WSTAG660)
  [0x07] = { 617, 0x1AD, 0xCE, 5, 3 },     -- AS Kulon Smith Shop (WSTAG730)
  [0x08] = { 621, 0x100, 0x1C8, 3, 7 },    -- Chamber Room (WSTAG750)
  [0x09] = { 623, 0x4B0, 0x381, 5, 1 },    -- Genbu City (WSTAG760)
  [0x0A] = { 633, 0xCF, 0xD0, 3, 7 },      -- Amaterasu Inn (WSTAG236; extra chapter WSTAG928)
  [0x0B] = { 658, 0x99, 0xB5, 3, 7 },      -- Amaterasu Forest Inn (WSTAG361; WSTAG946)
  [0x0C] = { 670, 0x178, 0x1AC, 5, 1 },    -- Qing Long Tower (WSTAG431; WSTAG958)
  [0x0D] = { 684, 0x2D0, 0x1A0, 5, 1 },    -- Zhu Que Inn (WSTAG506)
  [0x0E] = { 689, 0x190, 0xE0, 3, 7 },     -- AM South Badland (WSTAG551)
  [0x0F] = { 710, 0x43E, 0x204, 5, 1 },    -- Bai Hu City (WSTAG661)
  [0x10] = { 721, 0x1AD, 0xCE, 5, 3 },     -- AM Kulon Smith Shop (WSTAG731)
  [0x11] = { 726, 0x4B0, 0x381, 5, 1 },    -- Xuan Wu City (WSTAG761)
  [0x12] = { 547, 0x99, 0xB5, 3, 7 },      -- Asuka Forest Inn (WSTAG360)
  [0x13] = { 603, 0xD7, 0x129, 3, 7 },     -- Asuka Mirage Hall (WSTAG650)
  [0x14] = { 585, 0x117, 0x133, 3, 7 },    -- Asuka Pelche Oasis (WSTAG560)
  [0x15] = { 611, 0x13B, 0x10B, 3, 7 },    -- Asuka Mountain Inn (WSTAG700)
  [0x16] = { 677, 0xA0, 0x148, 3, 7 },     -- AM Swamp Inn (WSTAG471)
  [0x17] = { 708, 0xD7, 0x129, 3, 7 },     -- AM Mirage Hall (WSTAG651)
  [0x18] = { 691, 0x117, 0x133, 3, 7 },    -- AM Pelche Oasis (WSTAG561)
  [0x19] = { 715, 0x13B, 0x10B, 3, 7 },    -- AM Mountain Inn (WSTAG701)
}
-- The order of the list, a server at a time: the city, then the sectors in
-- the order the story goes through them (East, South, West, North).
local SERVERS = {
  { 0x01, 0x02, 0x12, 0x03, 0x04, 0x05, 0x14, 0x13, 0x06, 0x15, 0x07, 0x09, 0x08 },   -- Asuka
  { 0x0A, 0x0C, 0x0B, 0x16, 0x0D, 0x0E, 0x18, 0x17, 0x0F, 0x19, 0x10, 0x11 },         -- Amaterasu
}
local SERVER_OF = {}
for s, list in ipairs(SERVERS) do for _, n in ipairs(list) do SERVER_OF[n] = s end end

-- The mod's own strings.
local TEXT = {
  en = { ask = "Would you like to use the Transmission Network?", yes = "Yes", no = "No",
         title = "Transport to where?", stay = "Stay here" },
  fr = { ask = "Utiliser le Réseau de Transmission ?", yes = "Oui", no = "Non",
         title = "Transport vers où ?", stay = "Rester ici" },
  it = { ask = "Vuoi usare la Rete di Trasmissione?", yes = "Sì", no = "No",
         title = "Dove vuoi andare?", stay = "Resta qui" },
  de = { ask = "Das Übertragungsnetz benutzen?", yes = "Ja", no = "Nein",
         title = "Wohin soll es gehen?", stay = "Hierbleiben" },
  es = { ask = "¿Quieres usar la Red de Transmisión?", yes = "Sí", no = "No",
         title = "¿Adónde quieres ir?", stay = "Quedarse aquí" },
  ja = { ask = "てんそうネットワークをつかいますか？", yes = "はい", no = "いいえ",
         title = "どこへてんそうしますか？", stay = "ここにのこる" },
}

-- The menu's task: the header (0x50 bytes), then
local M_MAGIC, M_PHASE, M_LEVEL, M_SEL, M_TOP, M_COUNT, M_RESULT = 0x50, 0x54, 0x58, 0x5C, 0x60, 0x64, 0x68
local M_FIELD, M_ANSWER = 0x6C, 0x70      -- the field's children; the question's cursor (0 yes, 1 no)
local M_LIST = 0x74                       -- 32 bytes: the rows' save points, 0 = stay here
local M_FROM = 0x94                       -- the save point the menu opened at
local M_DRAWER = 0xA4                     -- a SpriteDrawer (0xA0 bytes)
local M_TEXT = 0x144                      -- a string on its way to a window (0x40 bytes)
local M_SCRIPT = 0x184                    -- the leaving event's script (22 halfwords)
local M_SIZE = 0x1B0
-- its children: the menu's title, six rows and cursor, then the question's
-- question, two answers and cursor
local C_TITLE, C_ROWS, C_CURSOR = 0, 4, 28
local C_ASK, C_ANSWERS, C_ASK_CURSOR = 32, 36, 44
local C_EVENT, C_SIZE = 48, 52            -- and the leaving event
-- phases: the question opening, up, closing; the menu opening, up, closing; done
local P_NEW, P_ASK_OPEN, P_ASK, P_ASK_CLOSE, P_OPEN, P_CHOOSE, P_CLOSE, P_DONE = 0, 1, 2, 3, 4, 5, 6, 7

local R = RELEASES[dwrc.serial]
local enabled = R ~= nil
local function say(s) dwrc.log("Guardromon Transmission Network: " .. s) end
if not R then
  say("made for Digimon World 2003 (SLES-03936) and Digimon World 3 (SLUS-01436, SLPS-03446); this disc is " .. tostring(dwrc.serial) .. ", so it does nothing")
end

-- ---------------------------------------------------------------------
-- The disc: the executable (to check the code and find files) and the save
-- points' names in each language.

local NAMES = {}                          -- language key -> { [n] = name in font codes }
local LATIN = {}
do
  for i = 0, 9 do LATIN[48 + i] = string.char(4 + i) end
  for i = 0, 25 do LATIN[65 + i], LATIN[97 + i] = string.char(0x0E + i), string.char(0x28 + i) end
  LATIN[63], LATIN[33] = "\xE6", "\xE7"
  local icons = {   -- 01 n
    [" "] = 0x01, [","] = 0x04, ["."] = 0x05, [":"] = 0x07, ["-"] = 0x1A, ["'"] = 0x13, ["¿"] = 0x3F, ["¡"] = 0x3B,
    ["Ä"] = 0x41, ["Ç"] = 0x44, ["Ñ"] = 0x45, ["Ö"] = 0x47, ["Ü"] = 0x49, ["ß"] = 0x4A,
    ["à"] = 0x4B, ["â"] = 0x4C, ["ä"] = 0x4E, ["ç"] = 0x4F, ["è"] = 0x50, ["é"] = 0x51, ["ê"] = 0x52, ["ë"] = 0x53,
    ["ì"] = 0x54, ["î"] = 0x55, ["ï"] = 0x56, ["ñ"] = 0x57, ["ò"] = 0x58, ["ô"] = 0x59, ["ö"] = 0x5B, ["ù"] = 0x5C,
    ["û"] = 0x5D, ["ü"] = 0x5E, ["á"] = 0x5F, ["í"] = 0x60, ["ó"] = 0x61, ["ú"] = 0x62,
    ["Á"] = 0x68, ["É"] = 0x69, ["Í"] = 0x6A, ["Ó"] = 0x6B, ["Ú"] = 0x6C, ["À"] = 0x6D, ["È"] = 0x6E,
  }
  for ch, n in pairs(icons) do LATIN[utf8.codepoint(ch)] = "\1" .. string.char(n) end
  -- the Japanese font: hiragana from 0x42 and katakana from 0x93, both in
  -- JIS order (which skips ゐゑ/ヰヱ)
  for cp = 0x3041, 0x308F do LATIN[cp] = string.char(0x42 + cp - 0x3041) end   -- ぁ .. わ
  LATIN[0x3092], LATIN[0x3093] = "\x91", "\x92"                                 -- を ん
  for cp = 0x30A1, 0x30EF do LATIN[cp] = string.char(0x93 + cp - 0x30A1) end   -- ァ .. ワ
  LATIN[0x30F2], LATIN[0x30F3] = "\xE2", "\xE3"                                 -- ヲ ン
  LATIN[0x30FB], LATIN[0x30FC], LATIN[0xFF1F] = "\xE5", "\xE8", "\xE6"          -- ・ ー ？
end
local function encode(s)
  local out = {}
  for _, cp in utf8.codes(s) do out[#out + 1] = assert(LATIN[cp], "no glyph for a character of " .. s) end
  return table.concat(out)
end
for _, t in pairs(TEXT) do
  for k, s in pairs(t) do t[k] = encode(s) end
end

-- Where the string at byte o (from 0) ends: its 0, skipping the arguments of
-- icons and control codes, which may be 0.
local CODE_LEN = { [0] = 1, 2, 3, 2, 5, 3, 3, 2, 3, 2 }
local function string_end(data, o)
  while true do
    local c = data:byte(o + 1)
    if c == nil or c == 0 then return o end
    if c == 1 or c == 3 then o = o + 2
    elseif c == 2 then o = o + math.max(CODE_LEN[data:byte(o + 2)] or 2, 2)
    else o = o + 1 end
  end
end

if enabled then
  local ok, err = pcall(function()
    local head = dwrc.disc.read(24)
    assert(head:sub(1, 8) == "PS-X EXE", "the executable isn't where it should be")
    local size = string.unpack("<I4", head, 0x1C + 1) + 0x800
    local exe = dwrc.disc.read(24, (size + 2047) // 2048)
    local function exe32(addr) return string.unpack("<I4", exe, addr - 0x80010000 + 0x800 + 1) end
    for f, words in pairs(CODE) do
      for i, w in ipairs(words) do
        if exe32(R[f] + 4 * (i - 1)) ~= w then error(string.format("unexpected code at %08X (%s)", R[f], f)) end
      end
    end
    local function read_file(n)
      assert(n < R.FILE_COUNT)
      local lba = string.unpack("<i4", exe, R.FILE_SECTORS - 0x80010000 + 0x800 + 4 * n + 1)
      local count = string.unpack("<I2", exe, R.FILE_SECTOR_COUNTS - 0x80010000 + 0x800 + 2 * n + 1)
      return dwrc.disc.read(lba, count)
    end
    local fieldstg = read_file(R.FILE_FIELDSTG)
    for f, words in pairs(OVERLAY_CODE) do
      for i, w in ipairs(words) do
        if string.unpack("<I4", fieldstg, R[f] - R.OVERLAY_VRAM + 4 * (i - 1) + 1) ~= w then
          error(string.format("unexpected code at %08X (%s)", R[f], f))
        end
      end
    end
    for _, l in pairs(R.names) do
      local data, names = read_file(l[1]), {}
      for n = 1, 25 do
        local o = string.unpack("<I4", data, 4 + 4 * (42 + n) + 1)
        names[n] = data:sub(o + 1, string_end(data, o))
      end
      NAMES[l[2]] = names
    end
  end)
  if not ok then
    enabled = false
    say("off: " .. tostring(err))
  end
end

-- ---------------------------------------------------------------------
-- Calling the game: a hook at `at` runs `start(ctx)`, which returns a
-- function to run as a coroutine, or nil. The coroutine calls game
-- functions with call(fn, a0, a1, a2, a3), which returns v0; meanwhile C is
-- the hook's current ctx. The calls get a frame of their own below the
-- stack pointer (task updates run with the stack in the scratchpad, so it
-- is kept small: what the game's own updates use).

local C                                   -- the ctx of the hook running a coroutine
local frame = 0                           -- counted in on_frame
-- (a 5th and 6th argument go on the stack, at sp + 16 and sp + 20)
local function call(fn, a0, a1, a2, a3, a4, a5) return coroutine.yield(fn, a0 or 0, a1 or 0, a2 or 0, a3 or 0, a4, a5) end

local function hook(at, start)
  local co, saved, sp, since
  local function finish(c)
    for r = 1, 31 do c:set_reg(r, saved[r]) end
    co = nil
    return false
  end
  local function step(c, v0)
    C = c
    local ok, fn, a0, a1, a2, a3, a4, a5 = coroutine.resume(co, v0)
    if not ok then
      say("error: " .. tostring(fn))
      return finish(c)
    end
    if coroutine.status(co) == "dead" then return finish(c) end
    c:set_reg("a0", a0 & 0xFFFFFFFF)
    c:set_reg("a1", a1 & 0xFFFFFFFF)
    c:set_reg("a2", a2 & 0xFFFFFFFF)
    c:set_reg("a3", a3 & 0xFFFFFFFF)
    if a4 then c:write32(sp + 16, a4 & 0xFFFFFFFF) end
    if a5 then c:write32(sp + 20, a5 & 0xFFFFFFFF) end
    c:set_reg("ra", at)
    c:set_pc(fn)
    return true
  end
  dwrc.on_exec(at, function(c)
    if co then
      if c:reg("ra") == at and c:reg("sp") == sp then return step(c, c:reg("v0")) end -- one of ours came back
      if since == frame then return false end   -- the function called from elsewhere meanwhile
      co = nil                                  -- left over from before a reset
    end
    C = c
    local body = start(c)
    if not body then return false end
    co = coroutine.create(body)
    saved = {}
    for r = 1, 31 do saved[r] = c:reg(r) end
    sp = (saved[29] - 0x20) & 0xFFFFFFFF
    c:set_reg("sp", sp)
    since = frame
    return step(c, nil)
  end)
end

local function r8(a) return C:read8(a) end
local function r16(a) return C:read16(a) end
local function r32(a) return C:read32(a) end
local function w8(a, v) C:write8(a, v) end
local function w16(a, v) C:write16(a, v & 0xFFFF) end
local function w32(a, v) C:write32(a, v & 0xFFFFFFFF) end

-- ---------------------------------------------------------------------
-- The network, in GAME.pad10.

local function game(off) return R.GAME + off end

-- Whether pad10 is the mod's (claiming it when it is still all zeros, as the
-- game leaves it).
local function own_pad(c)
  local m = c:read32(game(G_MAGIC))
  if m == SAVE_MAGIC then return true end
  for o = 0x10, 0x24, 4 do
    if c:read32(game(o)) ~= 0 then return false end
  end
  c:write32(game(G_MAGIC), SAVE_MAGIC)
  return true
end

local function progress(c) return c:read32(game(0x263C)) end
local function in_extra(c) return R.extra and progress(c) == STORY_EXTRA end
local function flag(c, groups, id) return c:read8(game(groups) + (id >> 3)) & (1 << (id & 7)) ~= 0 end

-- The story's locks. A story event waits for one exact GAME.progress, so a
-- trip can't start one early, and the stage a trip arrives at runs its own
-- events as usual; but a trip could skip a scene that waits on the way out
-- of a place, or get past a place the story has closed. From the stages'
-- scripts (dw3_decomp src/field/stages, include/engine/story.h):
-- * The whole network is off at these points of the story, when a scene on
--   the way out of a city moves the story on:
local CLOSED = {
  [0x05] = true,   -- STORY_SEIRYU_BADGE: after the Seiryu Leader (WSTAG420 event 71, which leaves you in the
                   -- Seiryu Tower) the walk out: Nick on the Wind Prairie (WSTAG395 event 80), then the fake
                   -- Blue Card at East Station (WSTAG410's trigger, event 90, STORY_FAKE_BLUE_CARD)
  [0x0B] = true,   -- STORY_SUZAKU_BADGE: on the way out of Suzaku City (WSTAG500's trigger, event 270) Kail
                   -- takes you to Asuka City's Main Lobby (event 273 there, STORY_LOOKING_FOR_TEDDY)
}
-- * A save point is out of the network (no trips to or from it) while its
--   place is closed to you:
local function cut_off(c, n)
  local p = progress(c)
  if n == 0x01 then                                      -- Asuka Inn (Asuka City)
    -- STORY_BYAKKO_LEADER_FOUGHT to STORY_GAME_MASTER_CAUGHT: the way over the Asuka Bridge is shut
    -- (WSTAG200/205's exits, SPECIAL_STORY_BYAKKO_LEADER_FOUGHT_TO_GAME_MASTER_CAUGHT), the way in is
    -- the sewers, and at STORY_GAME_MASTER_CAUGHT, after the A.o.A Headquarters (WSTAG310 event 682),
    -- the Main Lobby holds Knightmon's scene and battle (WSTAG210 event 685)
    if p >= 0x14 and p <= 0x17 then return true end
    -- STORY_FAKE_BLUE_CARD until Keith's battle on the Asuka Bridge (WSTAG205's trigger, event 100,
    -- FLAG_KEITH_BRIDGE_WIN_SEEN = GAME.flags40 bit 6) on the way back into the city
    if p == 0x06 and not flag(c, R.FLAGS40, 0x06) then return true end
  elseif n == 0x06 then                                  -- Byakko City
    -- from the Byakko Leader's first battle (WSTAG675 event 410) to STORY_KNIGHTMON_REPROGRAMMED
    -- (WSTAG210 event 685) guards turn you away at the way in (WSTAG660's trigger, event 415):
    -- flag 0x1C26 = GAME.flags1C bit 0x26
    if flag(c, R.FLAGS1C, 0x26) then return true end
  end
  return false
end
local function locked(c, n)
  if in_extra(c) then return false end                   -- the extra chapter has its own network
  return CLOSED[progress(c)] or cut_off(c, n)
end

-- The save points of the network (a set), for the chapter the game is in.
local function network(c)
  local set = {}
  local bits = c:read32(game(in_extra(c) and G_SPOKEN_EXTRA or G_SPOKEN))
  for n in pairs(POINTS) do
    if bits & (1 << n) ~= 0 then set[n] = true end
  end
  -- option: the save points of every stage the game has marked as visited
  -- (FLAGS20 bit mode - 0x200, set whenever its field starts)
  if dwrc.options.places_visited and not in_extra(c) then
    for n, p in pairs(POINTS) do
      local id = p[1] - 0x200
      if flag(c, R.FLAGS20, id) then set[n] = true end
    end
  end
  return set
end

local warned = false
dwrc.on_frame(function(c)
  frame = frame + 1
  if not enabled then return end
  local mode = c:read32(game(R.MODE))
  if mode & 0xFF00 ~= 0xC00 then return end
  local n = mode & 0xFF
  local p = POINTS[n]
  if not p or c:read32(game(R.PREV_MODE)) ~= p[1] then return end   -- the title's load screen, or a stage it doesn't know
  if not own_pad(c) then
    if not warned then say("GAME + 0x10 is in use (another mod?), so the network can't be kept") warned = true end
    return
  end
  local at = game(in_extra(c) and G_SPOKEN_EXTRA or G_SPOKEN)
  c:write32(at, c:read32(at) | (1 << n))
  c:write8(game(G_DUE), n)
end)

-- ---------------------------------------------------------------------
-- The menu.

local function language()
  if R.LANGUAGE then
    local l = R.names[r32(R.LANGUAGE)] or R.names[2]
    return l[2]
  end
  return R.names[0][2]
end

local function sound(id) call(r32(R.SOUND + 0x425C), id) end

-- Window method calls.
local function set_text(task, win, s)
  C:write_bytes(task + M_TEXT, s .. "\0")
  call(r32(win + 0x114), win, task + M_TEXT, 0xFFFFFFFF)   -- setString(win, text, -1)
end
local function set_visible(win, v) call(r32(win + 0x144), win, v) end
local function cursor_visible(cur, v) call(r32(cur + 0x80), cur, v) end
local function cursor_pos(cur, x, y) call(r32(cur + 0x84), cur, x, y) end

local function row_y(i) return 0x31 + 14 * i end

-- The rows' strings, from the list's top.
local function fill_rows(task, children)
  local lang = TEXT[language()] or TEXT.en
  local names = NAMES[language()] or NAMES.en or NAMES.ja
  local top, count = r32(task + M_TOP), r32(task + M_COUNT)
  for i = 0, ROWS - 1 do
    local k = top + i
    local s = ""
    if k < count then
      local n = r8(task + M_LIST + k)
      s = n == 0 and lang.stay or names[n]
    end
    set_text(task, r32(children + C_ROWS + 4 * i), s)
  end
end

-- The two panels, opened to `level` (stretched from the right edge, as the
-- field menu's are).
local function draw_panels(task, level)
  local d = task + M_DRAWER
  call(R.initSpriteDrawer, d)
  call(r32(d + 0x74), 0x140, 0)                     -- setTexture
  call(r32(d + 0x7C), LAYER, 1)                     -- setLayerId
  call(r32(d + 0x98), 0)                            -- setFollowScroll
  local sheet = call(r32(R.FILE_CACHE + 0x424), R.FILE_MENU_SPRITES << 16)   -- FILE_CACHE.getEntry
  local function stretch(x, y)
    if level ~= ONE then
      call(r32(d + 0x8C), level, ONE, ONE)          -- setScale
      call(r32(d + 0x94), x, y)                     -- setPivot
    else
      call(r32(d + 0x8C), ONE, ONE, ONE)
    end
  end
  stretch(0x140, 0x19)
  call(r32(d + 0x84), sheet, 0x18, 0x22, 0xD)        -- draw: the title's panel
  stretch(0x140, 0x52)
  call(r32(d + 0x84), sheet, r32(task + M_COUNT) > 5 and 0x1B or 0x1C, 0xA8, 0x28)   -- the rows' (6 or 5)
end

local function pressed(bit)
  local map = r8(R.PAD + 0x48 + 0x5C + bit)
  local p, rep = r16(R.PAD + 0x48), r16(R.PAD + 0x4A)
  return (p >> map) & 1 ~= 0, (rep >> map) & 1 ~= 0
end

-- The question's panel, opened to `level` (stretched from the left edge, as
-- the story's questions' is).
local function draw_question(task, level)
  local d = task + M_DRAWER
  call(R.initSpriteDrawer, d)
  call(r32(d + 0x7C), LAYER, 2)                     -- setLayerId
  call(r32(d + 0x74), 0x140, 0)                     -- setTexture
  call(r32(d + 0x98), 0)                            -- setFollowScroll
  if level ~= ONE then
    call(r32(d + 0x8C), level, ONE, ONE)            -- setScale
    call(r32(d + 0x94), 0, 0xC3)                    -- setPivot
  end
  local sheet = call(r32(R.FILE_CACHE + 0x424), R.FILE_MENU_SPRITES << 16)
  call(r32(d + 0x84), sheet, 0x45, 0, 0xAC)
end

local function ask_y(i) return 0xBE + 14 * i end

-- Ends the task (TASK_KILL frees it and its windows); the field then gives
-- the player back control.
local function end_task(task)
  w32(task + 0x0C, 3)
  w32(task + 0x10, 0)
  w32(task + 0x14, 0)
  w32(task + 0x18, 0)
end

-- One frame of the question and the menu (the task's update).
local function run_menu(task, children)
  local phase = r32(task + M_PHASE)
  local level = r32(task + M_LEVEL)
  local cur = r32(children + C_CURSOR)
  local ask_cur = r32(children + C_ASK_CURSOR)
  local lang = TEXT[language()] or TEXT.en
  if phase == P_NEW then
    -- the question's windows, as FIELDSTG_runChoice makes them
    for i = 0, 1 do
      local w = call(R.createTextWindow, LAYER, 1, 0x1C, ask_y(i))
      w32(children + C_ANSWERS + 4 * i, w)
      call(r32(w + 0x15C), w, 1)                    -- setDepth
    end
    ask_cur = call(R.createCursor, LAYER, 1, 0x12, ask_y(0))
    w32(children + C_ASK_CURSOR, ask_cur)
    cursor_visible(ask_cur, 0)
    w32(children + C_ASK, call(R.createTextWindow, LAYER, 1, 0x12, 0xB0))
    -- the menu's
    w32(children + C_TITLE, call(R.createTextWindow, LAYER, 1, 0x98, 0x13))
    for i = 0, ROWS - 1 do
      w32(children + C_ROWS + 4 * i, call(R.createTextWindow, LAYER, 1, 0xBD, row_y(i)))
    end
    cur = call(R.createCursor, LAYER, 0, 0xB0, row_y(0))
    w32(children + C_CURSOR, cur)
    cursor_visible(cur, 0)
    sound(SOUND_MENU_OPEN)
    phase, level = P_ASK_OPEN, 0
  end
  if phase == P_ASK_OPEN then
    level = level + ONE // 10
    if level >= ONE then
      level = ONE
      set_text(task, r32(children + C_ANSWERS), lang.yes)
      set_text(task, r32(children + C_ANSWERS + 4), lang.no)
      cursor_visible(ask_cur, 1)
      set_text(task, r32(children + C_ASK), lang.ask)
      phase = P_ASK
    end
  elseif phase == P_ASK then
    local sel = r32(task + M_ANSWER)
    local prev = sel
    local up, up_rep = pressed(PAD_UP)
    local down, down_rep = pressed(PAD_DOWN)
    if up or up_rep then
      sel = 0
    elseif down or down_rep then
      sel = 1
    end
    if sel ~= prev then
      sound(SOUND_CURSOR)
      w32(task + M_ANSWER, sel)
      cursor_pos(ask_cur, 0x12, ask_y(sel))
    else
      local answered = false
      if pressed(PAD_CROSS) then
        sound(SOUND_SELECT)
        answered = true
      elseif pressed(PAD_TRIANGLE) then
        sound(SOUND_CANCEL)
        w32(task + M_ANSWER, 1)
        answered = true
      end
      if answered then
        for i = 0, 1 do set_visible(r32(children + C_ANSWERS + 4 * i), 0) end
        cursor_visible(ask_cur, 0)
        set_visible(r32(children + C_ASK), 0)
        sound(SOUND_MENU_CLOSE)
        phase = P_ASK_CLOSE
      end
    end
  elseif phase == P_ASK_CLOSE then
    level = level - 2 * (ONE // 10)
    if level <= 0 then
      level = 0
      if r32(task + M_ANSWER) == 0 then
        sound(SOUND_MENU_OPEN)
        phase = P_OPEN
      else
        phase = P_DONE
        end_task(task)
      end
    end
  elseif phase == P_OPEN then
    level = level + ONE // 10
    if level >= ONE then
      level = ONE
      set_text(task, r32(children + C_TITLE), lang.title)
      fill_rows(task, children)
      cursor_pos(cur, 0xB0, row_y(r32(task + M_SEL) - r32(task + M_TOP)))
      cursor_visible(cur, 1)
      phase = P_CHOOSE
    end
  elseif phase == P_CHOOSE then
    local sel, top, count = r32(task + M_SEL), r32(task + M_TOP), r32(task + M_COUNT)
    local prev = sel
    local up, up_rep = pressed(PAD_UP)
    local down, down_rep = pressed(PAD_DOWN)
    if up or up_rep then
      if sel > 0 then sel = sel - 1 end
    elseif down or down_rep then
      if sel < count - 1 then sel = sel + 1 end
    end
    if sel ~= prev then
      sound(SOUND_CURSOR)
      w32(task + M_SEL, sel)
      if sel < top then top = sel elseif sel >= top + ROWS then top = sel - ROWS + 1 end
      if top ~= r32(task + M_TOP) then
        w32(task + M_TOP, top)
        fill_rows(task, children)
      end
      cursor_pos(cur, 0xB0, row_y(sel - top))
    else
      local result
      if pressed(PAD_CROSS) then
        sound(SOUND_SELECT)
        result = r8(task + M_LIST + sel)
      elseif pressed(PAD_TRIANGLE) then
        sound(SOUND_CANCEL)
        result = 0
      end
      if result then
        w32(task + M_RESULT, result)
        set_visible(r32(children + C_TITLE), 0)
        for i = 0, ROWS - 1 do set_visible(r32(children + C_ROWS + 4 * i), 0) end
        cursor_visible(cur, 0)
        sound(SOUND_MENU_CLOSE)
        phase = P_CLOSE
      end
    end
  elseif phase == P_CLOSE then
    level = level - 2 * (ONE // 10)
    if level <= 0 then
      level, phase = 0, P_DONE
      local p = POINTS[r32(task + M_RESULT)]
      local fresh = true
      for i, w in ipairs(OVERLAY_CODE.leaveFieldAfter) do
        if r32(R.leaveFieldAfter + 4 * (i - 1)) ~= w then fresh = false end
      end
      local event_code = true
      for i, w in ipairs(OVERLAY_CODE.runEvent) do
        if r32(R.runEvent + 4 * (i - 1)) ~= w then event_code = false end
      end
      local here = POINTS[r32(task + M_FROM)]
      if p and here and event_code then
        -- an event of the mod's own, run by the game's event code
        -- (FIELDSTG_runEvent) as a child of this task: the end of the save
        -- event, Guardromon's save animation and sound, then, where that
        -- event leaves for the save screen, leaving for the destination
        -- (FIELDSTG_leaveField: the field closes as for a door, and the next
        -- one puts the player at (x, y) facing dir; GAME.place and placeArg
        -- kept)
        local face = here[5]
        local script = {
          0x101, 0x15, 0x36, face,              -- SCRIPT_POSE(0x15, 0x36, face)
          0x101, 0x32D, 0x375, 2,               -- SCRIPT_COMMAND(FIELD_TASK_COMMANDS, FIELD_COMMAND_PLAY_SAVEDEMO, 2)
          0x303, 0x15,                          -- SCRIPT_WAIT_ANIM(0x15)
          0x101, 0x15, 0x37, face,              -- SCRIPT_POSE(0x15, 0x37, face)
          0x300, 0x5A,                          -- SCRIPT_WAIT(0x5A)
          0x304, p[1], p[2], p[3], p[4],        -- SCRIPT_LEAVE(mode, x, y, dir)
          0,                                    -- SCRIPT_END
        }
        for i, v in ipairs(script) do w16(task + M_SCRIPT + 2 * (i - 1), v) end
        local event = call(R.createTask, R.runEvent, 0x154, 0x38)   -- sizeof(EventTask), sizeof(EventChildren)
        if event ~= 0 then
          w32(event + 0x54, task + M_SCRIPT)                       -- pc (no id, start, end)
          w32(children + C_EVENT, event)
        else
          call(R.leaveFieldAfter, p[1], 0xFFFFFFFF, p[2] << 8, p[3] << 8, p[4], 0)
        end
      elseif p and fresh then
        -- without the event code: just leave (delay 0)
        call(R.leaveFieldAfter, p[1], 0xFFFFFFFF, p[2] << 8, p[3] << 8, p[4], 0)
      else
        end_task(task)
      end
    end
  end
  if phase == P_ASK_OPEN or phase == P_ASK or phase == P_ASK_CLOSE then
    if level ~= 0 then draw_question(task, level) end
  elseif phase == P_OPEN or phase == P_CHOOSE or phase == P_CLOSE then
    draw_panels(task, level)
  end
  w32(task + M_PHASE, phase)
  w32(task + M_LEVEL, level)
end

-- Opens the menu from the field's main task (its update's first instruction:
-- a0 the task, a1 its children).
local function open_menu(field, children, n)
  if locked(C, n) then return end                        -- no question
  local set = network(C)
  set[n] = nil
  for k in pairs(set) do
    if locked(C, k) then set[k] = nil end
  end
  local mine = SERVER_OF[n]
  local list = {}
  for _, s in ipairs({ mine, 3 - mine }) do
    for _, k in ipairs(SERVERS[s]) do
      if set[k] then list[#list + 1] = k end
    end
  end
  if #list == 0 then return end
  list[#list + 1] = 0                                    -- stay here
  local task = call(R.createTask, R.taskSetCounter, M_SIZE, C_SIZE)
  if task == 0 then return end
  w32(task + M_MAGIC, MENU_MAGIC)
  w32(task + M_COUNT, #list)
  w32(task + M_FIELD, children)
  w32(task + M_FROM, n)
  for i, k in ipairs(list) do w8(task + M_LIST + i - 1, k) end
  -- as the field menu opens
  w32(children + 0x74, task)                             -- FieldChildren.menu
  w32(R.FIELD_STATE + 0x50, 1)                           -- menuOpen
  w32(R.FIELD_STATE + 0x58, 1)                           -- busy
  local player = r32(children + 0x18)
  w32(player + 0x10, 1)                                  -- the player's substate: ACTOR_STAND
  w32(player + 0x14, 0)
  w32(player + 0x18, 0)
  w32(field + 0x10, 1)                                   -- the field: substate 1, waiting for the menu
  w32(field + 0x14, 0)
  w32(field + 0x18, 0)
end

if enabled then
  hook(R.updateField, function(c)
    local field, children = c:reg("a0"), c:reg("a1")
    if c:read32(field + 0x48) ~= R.updateField or c:read32(field + 0x24) ~= children then return nil end
    local due = c:read8(game(G_DUE))
    if due == 0 or c:read32(game(G_MAGIC)) ~= SAVE_MAGIC then return nil end
    local p = POINTS[due]
    if not p or c:read32(game(R.MODE)) ~= p[1] or c:read32(game(R.PREV_MODE)) ~= 0xC00 + due then return nil end
    for i, w in ipairs(OVERLAY_CODE.updateField) do
      if c:read32(R.updateField + 4 * (i - 1)) ~= w then return nil end
    end
    -- the field running and idle, nothing else up
    if c:read32(field + 0x0C) ~= 1 or c:read32(field + 0x10) ~= 0 then return nil end
    local fs = R.FIELD_STATE
    for off = 0x50, 0x60, 4 do                           -- menuOpen, frozen, busy, battleStarting, acting
      if c:read32(fs + off) ~= 0 then return nil end
    end
    if c:read32(children + 0x74) ~= 0 or c:read32(children + 0x0C) ~= 0 or c:read32(children + 0x18) == 0 then return nil end
    c:write8(game(G_DUE), 0)                             -- offered once
    return function() open_menu(field, children, due) end
  end)

  hook(R.taskSetCounter, function(c)
    local task = c:reg("a0")
    if task < 0x80000000 or task >= 0x80200000 then return nil end
    if c:read32(task + 0x48) ~= R.taskSetCounter or c:read32(task + M_MAGIC) ~= MENU_MAGIC then return nil end
    if c:read32(task + 0x0C) == 3 or c:read32(task + M_PHASE) == P_DONE then return nil end   -- ending, or the field is closing
    local children = c:read32(task + 0x24)
    return function() run_menu(task, children) end
  end)
  say("ready (" .. R.name .. ")")
end
