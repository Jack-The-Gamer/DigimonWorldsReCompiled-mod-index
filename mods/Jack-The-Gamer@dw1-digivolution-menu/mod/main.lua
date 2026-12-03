-- DW1 Digivolution Menu: press O in the field for a list of every Digimon
-- that can be a partner; pick one and your Digimon digivolves into it. A
-- tool for testing and debugging.
--
-- Everything on screen is the game's own (dw_decomp's names):
-- * the window is a UI box, opened with createAnimatedUIBox (its outline
--   grows from the middle, with the game's sounds) and closed with
--   removeAnimatedUIBox; renderUIBoxStatic draws its border, fill, title line
--   (feature 1) and scroll bar (feature 4, UIBoxData rowOffset / visibleRows /
--   totalRows);
-- * the words are written into the game's text area (video memory at
--   (704, 256), 256x256 4-bit texels, the one every menu and the dialogue
--   use: each clears it when it opens) with drawString, and put on screen
--   with renderString, like the item list does; the names are the game's own
--   (DigimonPara.name, or Europe's DIGIMON_NAMES), so they come in the disc's
--   language and Expanded Roster's new Digimon are listed too;
-- * the cursor is renderSelectionCursor, the item list's and the shops'.
-- With DW1 Expanded Roster the Megas are listed as Megas, after the
-- Ultimates. That mod keeps them at level 5 in DigimonPara (much of the game
-- reads that level) and puts them in the chart's sixth section, so a Mega
-- here is a level-5 Digimon that digivolves from another level-5 Digimon in
-- the game's EvolutionPath table (from[5], to[6] per type, row type - 1,
-- 0xFF none), which the mod moves and fills from its tree. HerculesKabuterimon
-- and Phoenixmon stay Ultimates when the mod leaves them so (none of the
-- Digimon they would come from built).
-- They are called from two hooks: at tickObjects (once a frame, before the
-- world's objects tick: opening, closing, writing words, sounds) and at
-- renderUIBoxStatic for this mod's box (the rows and the cursor, drawn in
-- front of the box's fill).
--
-- A choice digivolves the way the evolution items do (handleEvoItems):
-- EVOLUTION_TARGET = the type, tamerSetState(6), partnerSetState(13). The
-- partner's own code (partnerTickEvolving) then closes any menu, runs the
-- whole scene (new model, texture, voice, stat gains, "raised" flag) and
-- clears EVOLUTION_TARGET at the end.
--
-- While the menu is open the game gets no buttons and its clock waits (so
-- nothing the clock drives, such as a natural digivolution, sleep or hunger,
-- starts underneath); the world keeps moving.

local BOX = 0             -- UI box (of 6; the item list's first box)
local LAYER = 6 - BOX     -- order table entry the game gives that box
local ROWS = 12           -- rows on screen
local ROW_H = 14
local SLOTS = 20          -- name rows kept in the text area (12 pixels each)
local LABEL_U = 160       -- level names and the title sit right of the names
local BOX_RECT = { x = -130, y = -98, w = 260, h = 196 }
local NAME_W, LABEL_W = 150, 80 -- texels: u + w stays within 255 (UVs are 8-bit)
local FEATURES = 1        -- title line; + 4 (scroll bar) when the list is longer than the screen
local COLOR_NAME, COLOR_PARTNER, COLOR_LABEL = 0, 4, 2 -- TEXT_COLORS: white, gold, light blue

-- Europe's text is full-width Shift-JIS (its drawString reads two bytes a
-- letter; the names in DIGIMON_NAMES are written that way too).
local function full_width(s)
  local out = {}
  for ch in s:gmatch(".") do
    local b = ch:byte()
    local code
    if b >= 0x41 and b <= 0x5A then code = 0x8260 + b - 0x41
    elseif b >= 0x61 and b <= 0x7A then code = 0x8281 + b - 0x61
    elseif b >= 0x30 and b <= 0x39 then code = 0x824F + b - 0x30
    elseif ch == "-" then code = 0x817C
    else code = 0x8140 end
    out[#out + 1] = string.char(code >> 8, code & 0xFF)
  end
  return table.concat(out) .. "\0\0"
end

-- Each release: game functions, places, the instructions the mod checks
-- before it does anything, and its words. Names from dw_decomp's symbol
-- files (config/us, config/eu, config/jp_rev1); the executables match them.
local RELEASES = {
  ["SLUS-01032"] = {
    name = "USA",
    f = {
      render_string = 0x800E5B50, -- renderString(color, x, y, w, h, u, v, layer, shadow)
      cursor        = 0x800E5A3C, -- renderSelectionCursor(x, y, w, h, layer)
      draw_string   = 0x8010CF24, -- drawString(str, u, v): into the text area
      clear_text    = 0x8010CB90, -- clearTextArea()
      clear_sub     = 0x8010CBC4, -- clearTextSubArea(RECT *), text area coordinates
      text_color    = 0x8010CC0C, -- setTextColor(code)
      draw_sync     = 0x800947B0, -- DrawSync(0)
      box_open      = 0x800C3014, -- createAnimatedUIBox(id, color, features, RECT *final, RECT *start, tick, render)
      box_close     = 0x800C31FC, -- removeAnimatedUIBox(id, RECT *target)
      sound         = 0x800C6374, -- playSound(0, n): 2 cursor, 3 cancel, 4 confirm
    },
    tick       = 0x800A30C8, -- tickObjects
    box_render = 0x800C2998, -- renderUIBoxStatic(id)
    checks = {
      { 0x800E5B50, 0x27BDFFC0 }, { 0x800E5A3C, 0x27BDFFA8 }, { 0x8010CF24, 0x27BDFFE0 },
      { 0x8010CB90, 0x27BDFFE0 }, { 0x8010CBC4, 0x84820000 }, { 0x8010CC0C, 0x3082000F },
      { 0x800947B0, 0x3C028011 }, { 0x800C3014, 0x27BDFFC8 }, { 0x800C31FC, 0x10A0000F },
      { 0x800C6374, 0x27BDFFE8 }, { 0x800A30C8, 0x27BDFFE0 }, { 0x800C2998, 0x27BDFFA8 },
    },
    ui_boxes         = 0x8013D390, -- UIBoxData[6], 0x24 bytes each
    objects          = 0x80137418, -- WorldObject[128] {objectId, instanceId, tick, render}
    evolution_target = 0x80134E50, -- s16, -1 = none
    partner_state    = 0x80134C5B, partner_sub = 0x80134C5C,
    tamer_state      = 0x80134C91, tamer_sub   = 0x80134C92,
    game_state       = 0x80134F0A, -- 0 = field
    game_time        = 0x80134E20, -- IS_GAMETIME_RUNNING
    script_paused    = 0x80134FF4, -- IS_SCRIPT_PAUSED: 1 = no script running
    fade_protection  = 0x80134CB8, -- FADE_PROTECTION: 1 from a fade to black until the fade back in ends
    script_sync      = 0x80134E30, -- SOME_SCRIPT_SYNC_BIT: 1 unless a script waits for the partner
    entity_table     = 0x8012F344, -- Entity *[10]; [1] the partner, type at +0
    -- DIGIMON_DATA (DigimonPara: name[20], boneCount, ..., level at +29),
    -- read from a `lui / addiu` pair (tickConditions) that Expanded Roster
    -- rewrites when it moves the table: {lui, addiu, their upper halves}
    para = { ref = { 0x800AA374, 0x800AA378, 0x3C04, 0x2484 }, home = 0x8012CEB4, size = 0x34, name = 0, bones = 20, level = 29 },
    -- loadMMD's `slti at, s1, 180`: Expanded Roster raises it to its capacity
    type_limit = 0x800A1F98,
    -- EVOLUTION_PATHS, read from a `lui / addiu` pair (the chart's) that
    -- Expanded Roster rewrites when it moves the table
    evo = { ref = { 0x800E25C8, 0x800E25CC, 0x3C02, 0x2442 }, home = 0x8012B66C },
    confirm = "Cross", cancel = "Triangle",
    title = "Digivolve",
    levels = { "Fresh", "Training", "Rookie", "Champion", "Ultimate", "Mega" },
    encode = function(s) return s .. "\0" end,
  },
  -- Built with less optimisation: other addresses, same code.
  ["SLES-02914"] = {
    name = "Europe",
    f = {
      render_string = 0x801012F8, cursor = 0x801011A0, draw_string = 0x800A467C, clear_text = 0x800A4034,
      clear_sub = 0x800A4070, text_color = 0x800A410C, draw_sync = 0x80094458, box_open = 0x800CAA30,
      box_close = 0x800CAB3C, sound = 0x800CE688,
    },
    tick = 0x800A2C68, box_render = 0x800C9D14,
    checks = {
      { 0x801012F8, 0x27BDFFD8 }, { 0x801011A0, 0x27BDFFB8 }, { 0x800A467C, 0x27BDFFE0 },
      { 0x800A4034, 0x27BDFFE0 }, { 0x800A4070, 0x27BDFFE8 }, { 0x800A410C, 0xAFA40000 },
      { 0x80094458, 0x3C028012 }, { 0x800CAA30, 0x27BDFFE0 }, { 0x800CAB3C, 0x27BDFFF8 },
      { 0x800CE688, 0x27BDFFE0 }, { 0x800A2C68, 0x27BDFFE8 }, { 0x800C9D14, 0x27BDFFA0 },
    },
    ui_boxes = 0x80144958, objects = 0x8013E3F8, evolution_target = 0x8013BFE0,
    partner_state = 0x8013BD2E, partner_sub = 0x8013BD2D, -- the sub-state sits before the state here
    tamer_state = 0x8013BD64, tamer_sub = 0x8013BD68,
    game_state = 0x8013C0DA, game_time = 0x8013BEEA, script_paused = 0x8013BF3C,
    fade_protection = 0x8013BD84, script_sync = 0x8013BEFC, entity_table = 0x8013A4AC,
    -- DigimonPara without the name (boneCount at +0, level at +9); the names
    -- in DIGIMON_NAMES (char *[180]); Expanded Roster moves both
    para = { ref = { 0x8009FAD8, 0x8009FADC, 0x3C02, 0x2442 }, home = 0x80138B5C, size = 0x20, bones = 0, level = 9,
             names = { ref = { 0x800C1104, 0x800C1108, 0x3C02, 0x2442 }, home = 0x8013A1DC } },
    type_limit = 0x800A1640,
    evo = { ref = { 0x800FC9B8, 0x800FC9BC, 0x3C02, 0x2442 }, home = 0x801354B0 },
    confirm = "Cross", cancel = "Triangle",
    title = "Digivolve",
    levels = { "Fresh", "Training", "Rookie", "Champion", "Ultimate", "Mega" },
    encode = full_width,
  },
  -- Japan (Rev 1): like Europe's build; names are Shift-JIS in DigimonPara.
  ["SLPS-01797"] = {
    name = "Japan",
    f = {
      render_string = 0x8010423C, cursor = 0x801040E4, draw_string = 0x800A5B48, clear_text = 0x800A565C,
      clear_sub = 0x800A5698, text_color = 0x800A5728, draw_sync = 0x80094774, box_open = 0x800CC170,
      box_close = 0x800CC394, sound = 0x800CFF08,
    },
    tick = 0x800A429C, box_render = 0x800CB704,
    checks = {
      { 0x8010423C, 0x27BDFFD8 }, { 0x801040E4, 0x27BDFFB8 }, { 0x800A5B48, 0x27BDFFE0 },
      { 0x800A565C, 0x27BDFFE0 }, { 0x800A5698, 0x27BDFFE8 }, { 0x800A5728, 0xAFA40000 },
      { 0x80094774, 0x3C028012 }, { 0x800CC170, 0x27BDFFE0 }, { 0x800CC394, 0x27BDFFF8 },
      { 0x800CFF08, 0x27BDFFE0 }, { 0x800A429C, 0x27BDFFE8 }, { 0x800CB704, 0x27BDFFA0 },
    },
    ui_boxes = 0x8014767C, objects = 0x8014111C, evolution_target = 0x8013EC08,
    partner_state = 0x8013E94F, partner_sub = 0x8013E950,
    tamer_state = 0x8013E985, tamer_sub = 0x8013E986,
    game_state = 0x8013ED06, game_time = 0x8013EB10, script_paused = 0x8013EB80,
    fade_protection = 0x8013E9AC, script_sync = 0x8013EB20, entity_table = 0x8013D7D4,
    para = { ref = { 0x800A10EC, 0x800A10F0, 0x3C02, 0x2442 }, home = 0x8013B344, size = 0x34, name = 0, bones = 20, level = 29 },
    confirm = "Circle", cancel = "Cross",
    -- 進化 (digivolution) and the chart's stage names in the game's own kanji:
    -- 幼年期１, 幼年期２ (Fresh, In-Training), 成長期, 成熟期, 完全体
    title = "\x90\x69\x89\xBB",
    levels = { "\x97\x63\x94\x4E\x8A\xFA\x82\x50", "\x97\x63\x94\x4E\x8A\xFA\x82\x51", "\x90\xAC\x92\xB7\x8A\xFA",
               "\x90\xAC\x8F\x6E\x8A\xFA", "\x8A\xAE\x91\x53\x91\xCC" },
    encode = function(s) return s .. "\0\0" end,
  },
}

local R
local B -- dwrc.buttons masks: confirm, cancel, up, down, left, right, l1, r1

local function u32(v) return v & 0xFFFFFFFF end
local function s16(v) v = v & 0xFFFF return v >= 0x8000 and v - 0x10000 or v end

-- ---------------------------------------------------------------------
-- Calls game functions from a hook at `at`: each call returns to `at`, which
-- brings the next; afterwards every register is put back and the hooked
-- instruction runs as usual. The calls get a frame of their own below the
-- stack pointer (stack arguments at +0x10, data for them from +0x40).
local FRAME = 0x400
local DATA = 0x40
local function chain(at, build)
  local calls, i, saved
  dwrc.on_exec(at, function(c)
    -- (a reset or a loaded state in the middle of a call: it won't return)
    if calls and c:reg("ra") ~= at then calls = nil end
    if not calls then
      local sp = (c:reg("sp") - FRAME) & ~7
      calls = build(c, sp + DATA)
      if not calls or #calls == 0 then calls = nil return false end
      saved = {}
      for r = 1, 31 do saved[r] = c:reg(r) end
      c:set_reg("sp", sp)
      i = 1
    end
    local call = calls[i]
    if call then
      i = i + 1
      local sp = c:reg("sp")
      for k = 2, #call do
        if k <= 5 then c:set_reg(2 + k, u32(call[k]))           -- a0..a3
        else c:write32(sp + 0x10 + (k - 6) * 4, u32(call[k])) end -- the rest on the stack
      end
      c:set_reg("ra", at)
      c:set_pc(call[1])
      return true
    end
    for r = 1, 31 do c:set_reg(r, saved[r]) end
    calls = nil
    return false
  end)
end

-- ---------------------------------------------------------------------
-- The list: every type that can be a partner (the game's 1..65; Expanded
-- Roster's from 180), with a model and a level, by level and then type.
-- `level` is DigimonPara's, or MEGA.

local MEGA = 6
local list = {}      -- { type, level, name (address) }
local cur, top = 1, 1
local partner_type = -1

-- A table's address from its `lui / addiu` pair; where it was if they
-- aren't as expected.
local function table_at(c, ref, home)
  local hi, lo = c:read32(ref[1]), c:read32(ref[2])
  if hi >> 16 ~= ref[3] or lo >> 16 ~= ref[4] then return home end
  return u32(((hi & 0xFFFF) << 16) + s16(lo))
end

local function build_list(c)
  local p = R.para
  local base = table_at(c, p.ref, p.home)
  local names = p.names and table_at(c, p.names.ref, p.names.home)
  local count = 180
  if base ~= p.home and R.type_limit then
    local w = c:read32(R.type_limit)
    if w >> 26 == 0x0A then count = math.max(180, math.min(1000, s16(w))) end -- slti
  end
  list = {}
  for t = 1, count - 1 do
    if t < 66 or t >= 180 then
      local e = base + t * p.size
      local level, bones = c:read8(e + p.level), c:read32(e + p.bones)
      local name = names and c:read32(names + t * 4) or e + p.name
      if level >= 1 and level <= 5 and bones > 0 and bones < 100
        and name >= 0x80000000 and name < 0x80800000 and c:read8(name) ~= 0 then
        list[#list + 1] = { type = t, level = level, name = name }
      end
    end
  end
  -- Megas (only once Expanded Roster has moved the table)
  local evo = R.evo and table_at(c, R.evo.ref, R.evo.home)
  if evo and evo ~= R.evo.home then
    local level_of = {}
    for _, d in ipairs(list) do level_of[d.type] = d.level end
    for _, d in ipairs(list) do
      if d.level == 5 then
        local from = c:read_bytes(evo + (d.type - 1) * 11, 5)
        for k = 1, 5 do
          local f = from:byte(k)
          if f ~= 0xFF and f ~= d.type and (level_of[f] or c:read8(base + f * p.size + p.level)) == 5 then
            d.level = MEGA
            break
          end
        end
      end
    end
  end
  table.sort(list, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.type < b.type end)
  local e = c:read32(R.entity_table + 4)
  partner_type = (e >= 0x80000000 and e < 0x80200000) and c:read32(e) or -1
  cur = 1
  for i, d in ipairs(list) do if d.type == partner_type then cur = i end end
  top = math.max(1, math.min(cur - ROWS // 2, #list - ROWS + 1))
end

-- ---------------------------------------------------------------------
-- State: closed -> opening (box asked for) -> open -> closing -> closed

local state = "closed"
local want_open, choice, sounds = nil, nil, {} -- want_open: video frames the O press waits for the game
local slot_holds = {}   -- text area slot -> list index written there
local words_ready = false
-- Stamped into the open box's start rectangle (unused until it closes, when
-- removeAnimatedUIBox sets it again) whenever words go into the text area:
-- a save state brings its own text area back, and with it an older stamp.
local stamp = os.time() % 0x7FFFFFFF -- not the same in another session's states
local held_at_close = 0 -- buttons held when the menu closed, kept from the game until released

local function box_field(c, off) return R.ui_boxes + BOX * 0x24 + off end

-- When the game itself would open the Triangle menu (tamerTickWalkingState:
-- walking, no script running, no fade), with the partner idle, the clock
-- running, no evolution waiting, no UI box, the field drawn and its name not
-- over the picture (that name is in the text area).
local function can_open(c)
  if c:read8(R.game_state) ~= 0 or c:read8(R.tamer_state) ~= 0 or c:read8(R.partner_state) ~= 1 then return false end
  if c:read32(R.script_paused) ~= 1 or c:read32(R.fade_protection) ~= 0 then return false end
  if c:read8(R.game_time) ~= 1 or c:read_s16(R.evolution_target) ~= -1 then return false end
  for i = 0, 5 do
    if c:read16(R.ui_boxes + i * 0x24 + 18) ~= 0 or c:read16(R.ui_boxes + i * 0x24 + 16) ~= 0 then return false end
  end
  local map = false
  for i = 0, 127 do
    local id = c:read_s16(R.objects + i * 12)
    if id == 0xFA1 or id == 0xFA5 then return false end -- map name, fade
    if id == 0xFA0 then map = true end
  end
  return map
end

-- The box is this mod's: grown from a 10x10 rectangle, colour 1, no tick or
-- render function of its own (the game's boxes have them).
local function is_ours(c)
  local f = c:read8(box_field(c, 26))
  return c:read32(box_field(c, 4)) == 0x000A000A
    and (f == FEATURES or f == FEATURES + 4) and c:read8(box_field(c, 27)) == 1
    and c:read32(box_field(c, 28)) == 0 and c:read32(box_field(c, 32)) == 0
end

local function close(c, picked)
  choice = picked
  state = "closing_ask"
end

-- One row's place in the text area.
local function slot_v(i) return ((i - 1) % SLOTS) * 12 end

local function tick_calls(c, data)
  local F = R.f
  local calls = {}
  local function put(bytes)
    local at = data
    c:write_bytes(at, bytes)
    data = data + ((#bytes + 3) & ~3)
    return at
  end

  -- The box is gone without this mod closing it (a save state loaded while
  -- it was open): nothing to undo, the state brought its own clock.
  if (state == "open" or state == "opening") and c:read16(box_field(c, 18)) == 0 and c:read16(box_field(c, 16)) == 0 then
    state, choice, sounds = "closed", nil, {}
  end
  -- This mod's box open while it isn't (a save state made with the menu
  -- open): close it and start the clock again.
  if state == "closed" and is_ours(c) and c:read16(box_field(c, 18)) == 1 then
    state, choice = "closing_ask", nil
  end
  -- Open, but with a text area from a save state: write every word again.
  if state == "open" and c:read32(box_field(c, 0)) ~= stamp then
    build_list(c)
    slot_holds, words_ready = {}, false
  end

  if want_open then
    want_open = nil
    if state == "closed" then
      if not can_open(c) then
        dwrc.notify("Can't digivolve right now")
      else
        build_list(c)
        if #list > 0 then
          local r = BOX_RECT
          local final = put(string.pack("<hhhh", r.x, r.y, r.w, r.h))
          local start = put(string.pack("<hhhh", -5, -5, 10, 10))
          local features = FEATURES + (#list > ROWS and 4 or 0)
          calls[#calls + 1] = { F.box_open, BOX, 1, features, final, start, 0, 0 }
          c:write8(R.game_time, 0)
          slot_holds, words_ready = {}, false
          state = "opening"
        end
      end
    elseif state == "open" or state == "opening" then
      close(c, nil)
    end
  end

  local wrote = false
  if state == "opening" or state == "open" then
    -- The game's text area: cleared, then the title and the level names.
    if not words_ready then
      wrote = true
      calls[#calls + 1] = { F.clear_text }
      calls[#calls + 1] = { F.text_color, 1 }
      calls[#calls + 1] = { F.draw_string, put(R.encode(R.title)), LABEL_U, 0 }
      for k, s in ipairs(R.levels) do
        calls[#calls + 1] = { F.draw_string, put(R.encode(s)), LABEL_U, k * 12 }
      end
      calls[#calls + 1] = { F.draw_sync, 0 }
      words_ready = true
    end
    if state == "opening" and c:read16(box_field(c, 18)) == 1 then state, wrote = "open", true end
    -- Names coming into view are written into their slots, all in one game
    -- frame (the game runs at 20 a second: a few a frame showed as a blank
    -- page for a moment).
    for i = top, math.min(#list, top + ROWS - 1) do
      local s = (i - 1) % SLOTS
      if slot_holds[s] ~= i then
        local rect = put(string.pack("<hhhh", 0, slot_v(i), LABEL_U, 12))
        calls[#calls + 1] = { F.clear_sub, rect }
        calls[#calls + 1] = { F.draw_string, list[i].name, 0, slot_v(i) }
        calls[#calls + 1] = { F.draw_sync, 0 }
        slot_holds[s] = i
        wrote = true
      end
    end
    if wrote and state == "open" then
      stamp = (stamp % 0x7FFFFFFF) + 1
      c:write32(box_field(c, 0), stamp)
    end
    for _, s in ipairs(sounds) do calls[#calls + 1] = { F.sound, 0, s } end
    sounds = {}
  end

  if state == "closing_ask" then
    for _, s in ipairs(sounds) do calls[#calls + 1] = { F.sound, 0, s } end
    sounds = {}
    calls[#calls + 1] = { F.box_close, BOX, put(string.pack("<hhhh", -5, -5, 10, 10)) }
    state = "closing"
  elseif state == "closing" then
    if c:read16(box_field(c, 18)) == 0 then
      state = "closed"
      c:write8(R.game_time, 1)
      if choice then
        local t = choice
        choice = nil
        if can_open(c) then
          if c:read32(R.script_sync) == 0 then c:write32(R.script_sync, 1) end
          c:write16(R.evolution_target, t)
          c:write8(R.tamer_state, 6)
          c:write8(R.tamer_sub, 0)
          c:write8(R.partner_state, 13)
          c:write8(R.partner_sub, 0)
          dwrc.log(string.format("DW1 Digivolution Menu: digivolving into type %d", t))
        else
          dwrc.notify("Can't digivolve right now")
        end
      end
    end
  end
  return calls
end

-- The rows and the cursor, from renderUIBoxStatic (before it draws the box:
-- within one order table entry what is added first is drawn last, so these
-- end up in front of the fill; the cursor goes in after the words so the
-- words stay in front of it).
local function render_calls(c, data)
  if state ~= "open" or s16(c:reg("a0")) ~= BOX then return nil end
  if c:read8(box_field(c, 26)) & 1 ~= 1 or c:read32(box_field(c, 32)) ~= 0 then return nil end -- not this mod's box
  local F = R.f
  local r = BOX_RECT
  -- the scroll bar
  c:write16(box_field(c, 20), top - 1)
  c:write16(box_field(c, 22), ROWS)
  c:write16(box_field(c, 24), math.max(#list, ROWS + 1))
  local calls = {
    { F.render_string, COLOR_NAME, r.x + 10, r.y + 2, LABEL_W, 12, LABEL_U, 0, LAYER, 1 },
  }
  local y0 = r.y + 19
  for i = top, math.min(#list, top + ROWS - 1) do
    local d = list[i]
    local y = y0 + (i - top) * ROW_H + 1
    if slot_holds[(i - 1) % SLOTS] == i then
      calls[#calls + 1] = { F.render_string, d.type == partner_type and COLOR_PARTNER or COLOR_NAME, r.x + 12, y, NAME_W, 12, 0, slot_v(i), LAYER, 1 }
    end
    calls[#calls + 1] = { F.render_string, COLOR_LABEL, r.x + r.w - 18 - LABEL_W, y, LABEL_W, 12, LABEL_U, d.level * 12, LAYER, 1 }
  end
  calls[#calls + 1] = { F.cursor, r.x + 7, y0 + (cur - top) * ROW_H - 1, r.w - 7 - 17, ROW_H, LAYER }
  return calls
end

-- ---------------------------------------------------------------------
-- Buttons while the menu is open: the game gets none.

local prev, held_for = 0, {}
local function pressed_or_repeat(b, new, mask, key)
  if new & mask ~= 0 then held_for[key] = 0 return true end
  if b & mask ~= 0 then
    held_for[key] = (held_for[key] or 0) + 1
    if held_for[key] >= 15 and (held_for[key] - 15) % 4 == 0 then return true end
  end
  return false
end

local function move(to)
  to = math.max(1, math.min(#list, to))
  if to ~= cur then
    cur = to
    if cur < top then top = cur end
    if cur > top + ROWS - 1 then top = cur - ROWS + 1 end
    sounds[#sounds + 1] = 2
  end
end

-- The states the window is up in (opening, open, closing): the game gets no
-- buttons then. In any other (closed, waiting for the game, off) every
-- button goes through; 0.1.0 also held them all back while the mod was off,
-- which it was after a normal boot (no fast boot), leaving the game with no
-- controls at all.
local UP = { opening = true, open = true, closing_ask = true, closing = true }

dwrc.on_input(function(b)
  local new = b & ~prev
  prev = b
  if not UP[state] then
    held_at_close = held_at_close & b
    return b & ~held_at_close
  end
  held_at_close = b
  if state ~= "open" then return 0 end
  if new & B.confirm ~= 0 then
    sounds[#sounds + 1] = 4
    close(nil, list[cur].type)
  elseif new & B.cancel ~= 0 then
    sounds[#sounds + 1] = 3
    close(nil, nil)
  elseif pressed_or_repeat(b, new, B.up, "up") then move(cur - 1)
  elseif pressed_or_repeat(b, new, B.down, "down") then move(cur + 1)
  elseif pressed_or_repeat(b, new, B.left, "left") then
    local to = math.max(1, cur - ROWS)
    top = math.max(1, top - ROWS)
    move(to)
  elseif pressed_or_repeat(b, new, B.right, "right") then
    local to = math.min(#list, cur + ROWS)
    top = math.max(1, math.min(top + ROWS, #list - ROWS + 1))
    move(to)
  elseif new & B.l1 ~= 0 then -- the first of this level, else of the one before
    local lv = list[cur].level
    local i = cur
    if i > 1 and list[i - 1].level == lv then
      while i > 1 and list[i - 1].level == lv do i = i - 1 end
    elseif i > 1 then
      i = i - 1
      while i > 1 and list[i - 1].level == list[cur - 1].level do i = i - 1 end
    end
    move(i)
  elseif new & B.r1 ~= 0 then -- the first of the next level
    local lv = list[cur].level
    local i = cur
    while i < #list and list[i].level == lv do i = i + 1 end
    move(i)
  end
  return 0
end)

dwrc.on_key(function(ctx, key, mods)
  if key == "O" and R and state ~= "off" then want_open = 6 end
end)

-- ---------------------------------------------------------------------

local ready = false
local mismatches = 0 -- checks (every 30 frames) that found other code
dwrc.on_frame(function(c)
  -- An O press the game didn't take within a few frames (loading, a movie,
  -- a battle's own loop): not now.
  if want_open then
    want_open = want_open - 1
    if want_open <= 0 then
      want_open = nil
      dwrc.notify("Can't digivolve right now")
    end
  end
  -- The console was reset while the window was up: the game (and the box)
  -- is gone, so the buttons are its own again.
  if ready and state ~= "closed" and c:read32(R.checks[1][1]) ~= R.checks[1][2] then
    state, choice, sounds = "closed", nil, {}
    held_at_close = 0
  end
  if ready or state == "off" or c:frame() % 30 ~= 0 then return end
  if not R then
    R = RELEASES[dwrc.serial]
    if not R then
      state = "off"
      dwrc.log("DW1 Digivolution Menu: made for Digimon World (USA, SLUS-01032; Europe, SLES-02914; Japan, SLPS-01797); this disc is " .. tostring(dwrc.serial) .. ", so it does nothing")
      return
    end
  end
  -- Every checked instruction must be there. Without fast boot the game's
  -- executable arrives from the disc over several frames, so a mismatch may
  -- only mean it isn't all loaded yet: keep looking (and say so once, after
  -- ten seconds of it, in case it really is different code).
  if c:read32(R.checks[1][1]) ~= R.checks[1][2] then return end -- the game isn't loading yet (the BIOS)
  for _, k in ipairs(R.checks) do
    if c:read32(k[1]) ~= k[2] then
      mismatches = mismatches + 1
      if mismatches == 20 then
        dwrc.log(string.format("DW1 Digivolution Menu: unexpected code at %08X; the menu stays off until the game's own code is there", k[1]))
      end
      return
    end
  end
  local bt = dwrc.buttons
  B = { confirm = bt[R.confirm], cancel = bt[R.cancel], up = bt.Up, down = bt.Down, left = bt.Left, right = bt.Right, l1 = bt.L1, r1 = bt.R1 }
  chain(R.tick, tick_calls)
  chain(R.box_render, render_calls)
  ready = true
  dwrc.log("DW1 Digivolution Menu ready (" .. R.name .. "): press O in the field")
end)
