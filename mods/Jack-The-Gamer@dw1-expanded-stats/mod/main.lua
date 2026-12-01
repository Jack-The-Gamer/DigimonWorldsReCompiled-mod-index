-- DW1 Expanded Stats: adds a tiredness meter, care mistakes and battles to
-- the Digimon's status screen, and lets boosts in battle go past 999.
--
-- Everything is drawn by the game's own status screen code, called from a
-- hook at the start of its drawing part (RenderStatsMenu), so it looks like
-- the rest of the screen:
--
-- * Tiredness row: a sweat drop in the style and palette of the game's own
--   sweat drops (the feelings effect texture, always in video memory),
--   "Tired" written with the same text routine and colour as "Life",
--   "Disc." and "Vir.", and a bar like the virus bar (tiredness 0-100).
--   To make room, the Life, Happiness, Disc. and Vir. rows move up one row
--   (15 pixels), which lines them up with MP, Off, Def and SPEED; Tired sits
--   next to BRAINS. The condition bubbles move up 2 pixels to clear Life.
-- * MISTAKES and BATTLES: labels in the NAME / DIGI / AGE / WEIGHT lettering
--   (one-pixel strokes, outlined), boxes and numbers like AGE and WEIGHT.
--   The game has no S, K, B or L in that lettering, so the two words are
--   drawn here in the same style. They and the drop are copied into free
--   rows of the menu text texture each frame the screen is shown; the game
--   clears those rows before writing the status screen's words.
--
-- The boosts (option "boosts", on unless switched off) are described at
-- BOOST_MAX below; they need nothing from the status screen.
--
-- Made for Digimon World (USA, SLUS-01032), (Europe, SLES-02914) and
-- (Japan, SLPS-01797). The European and Japanese executables were built
-- separately (unoptimised code, other addresses), but their status screen is
-- the same code and the same tables, so each release has its own list of
-- addresses below (Europe's matched instruction by instruction against
-- Japan's, and by dw_decomp's symbols). Every instruction and table entry the
-- mod relies on is checked first; on anything else it does nothing.

-- Each release: partner values (signed 16-bit), game functions and places,
-- the words the game has at checked addresses, and the rows to move.
local RELEASES = {
  ["SLUS-01032"] = {
    name = "USA",
    tiredness = 0x80138482, care_mistakes = 0x801384b2, battles = 0x801384b4,
    f = {
      number = 0x800e5444, -- (colour, x, y, digits, value, depth)
      square = 0x800be734, -- (x, y, w, h, depth), screen coordinates
      segbar = 0x800be85c, -- (x, y, length, height, r, g, b, flags, depth)
      sprite = 0x800e5b50, -- text sprite: (colour, x, y, w, h, u, v, depth, shadow)
      rect   = 0x800b8928, -- (x, y, w, h, u, v, tpage, clut, depth, flags)
      string = 0x8010cf24, -- write text into the menu text texture: (Shift-JIS str, u, v)
    },
    draw_branch  = 0x800bb684, -- RenderStatsMenu, first instruction of its drawing part
    strings_done = 0x800bb678, -- RenderStatsMenu, just after its words were written
    work_ptr     = 0x80136fe4, -- next free byte of the frame's primitive buffer
    ot_holder    = -0x6c5c,    -- gp-relative pointer; +4 holds the order table
    scratch      = 0x38,       -- RenderStatsMenu's palette copy (sp-relative), unused in the words part
    tired        = "Tired",
    boost = {
      add = 0x800c563c, -- addWithLimit(s16 *value, amount, limit)
      add_checks = { { 0x800c563c, 0x84820000 }, { 0x800c5644, 0x00451020 }, { 0x800c5654, 0x00c2082a } },
      returns = { [0x8005cf7c] = true, [0x80064734] = true, [0x8005c33c] = true }, -- battles, Arena, Vs.: where the boost's call comes back
      disks = 0x800f0808,  -- handleBuffDisks, its three limits worked out
      disk_checks = {
        { 0x800f0748, 0x284103e8 }, { 0x800f079c, 0x286103e8 }, { 0x800f07f0, 0x28c103e8 },
        { 0x800f0710, 0x8425d614 }, { 0x800f0808, 0x3c108015 }, { 0x800f0818, 0x261057e0 },
      },
      limits = { "v0", "v1", "a2" }, -- offense, defense, speed
      initial = 0x8013d614, stats = 0x801557e0,
    },
    checks = {
      { 0x800bb684, 0x3c048012 }, { 0x800bb678, 0x24020001 }, { 0x800bb664, 0x0c02fab4 },
      { 0x800bb884, 0x0c039511 }, { 0x800bc29c, 0x0c02f9cd }, { 0x800bc264, 0x0c02fa17 },
      { 0x800bb6ec, 0x0c0396d4 }, { 0x800bb778, 0x0c02e24a }, { 0x800beb44, 0x0c0433c9 },
      { 0x800bb620, 0x3c188012 }, { 0x80098c38, 0x3c028013 }, { 0x80098c3c, 0x8c426fe4 },
      { 0x800b896c, 0x8f8293a4 },
    },
    moves = {
      -- text table (x, y, w, u, v): Life, Disc., Vir.
      { 0x80124336, 34 }, { 0x8012433e, 64 }, { 0x80124346, 79 },
      -- picture table (x, y, w, h, u, v): HAPPINES, virus icon (two layers)
      { 0x80124406, 49 }, { 0x801243ce, 79 }, { 0x8012441e, 79 },
      -- boxes behind the happiness, discipline and virus bars (screen y)
      { 0x801242ee, 171 }, { 0x801242f6, 186 }, { 0x801242fe, 201 },
      -- hearts, happiness icon and bar, discipline icon and bar, virus bar
      { 0x800bbde0, 0x22 }, { 0x800bbe20, 0x22 }, { 0x800bbea4, 0x31 }, { 0x800bbef0, 0x31 },
      { 0x800bbf78, 0x35 }, { 0x800bbfc4, 0x35 }, { 0x800bc048, 0x35 }, { 0x800bc0ac, 0x40 },
      { 0x800bc0fc, 0x40 }, { 0x800bc16c, 0x44 }, { 0x800bc1b8, 0x44 }, { 0x800bc218, 0x44 },
      { 0x800bc260, 0x52 },
    },
    -- condition bubbles: `addi s4/v0, v0/s5, -0x78`
    bubbles = { { 0x800bed8c, 0xff88 }, { 0x800bee74, 0xff88 } },
  },
  -- Same code as Japan's, instruction for instruction; English text, but
  -- written in full-width Shift-JIS letters like Japan's (its "Off" is Ｏｆｆ).
  -- The DIGI box is 10 pixels wider than on the other two (ends at 304).
  ["SLES-02914"] = {
    name = "Europe",
    tiredness = 0x8013fa4a, care_mistakes = 0x8013fa7a, battles = 0x8013fa7c,
    f = {
      number = 0x80100a34, square = 0x800c4a4c, segbar = 0x800c4b78,
      sprite = 0x801012f8, rect = 0x800bdaf0, string = 0x800a467c,
    },
    draw_branch  = 0x800c12fc,
    strings_done = 0x800c12ec,
    work_ptr     = 0x8013dfc4,
    ot_holder    = -0x6b44,
    scratch      = 0x44,
    tired        = "\x82\x73\x82\x89\x82\x92\x82\x85\x82\x84", -- Ｔｉｒｅｄ
    -- The DIGI box ends at 304 here: both boxes 5 more pixels apart, so BATTLES ends in line with it.
    mistakes_box = 201, battles_box = 278,
    boost = {
      add = 0x800cd5cc,
      add_checks = { { 0x800cd5cc, 0x27bdfff8 }, { 0x800cd5f0, 0x00621020 }, { 0x800cd600, 0x0222082a } },
      returns = { [0x8005e864] = true, [0x800678b0] = true, [0x80068748] = true },
      disks = 0x801170a4,
      disk_checks = {
        { 0x80116fdc, 0x2a4103e8 }, { 0x80117038, 0x284103e8 }, { 0x80117090, 0x284103e8 },
        { 0x80116fa0, 0x84234bdc }, { 0x801170a4, 0x3c108017 }, { 0x801170a8, 0x2610c830 },
      },
      limits = { "s2", 44, 46 },
      initial = 0x80144bdc, stats = 0x8016c830,
    },
    checks = {
      { 0x800c12fc, 0x3c048013 }, { 0x800c12ec, 0x24020001 }, { 0x800c12d8, 0x0c031389 },
      { 0x800c154c, 0x0c04028d }, { 0x800c2194, 0x0c031293 }, { 0x800c2144, 0x0c0312de },
      { 0x800c13a4, 0x0c0404be }, { 0x800c1c14, 0x0c02f6bc }, { 0x800c4e9c, 0x0c02919f },
      { 0x800c1294, 0x3c188013 }, { 0x8009789c, 0x3c028014 }, { 0x800978a0, 0x8c42dfc4 },
      { 0x800bdb14, 0x8f8294bc },
    },
    moves = {
      { 0x8012c376, 34 }, { 0x8012c37e, 64 }, { 0x8012c386, 79 },
      { 0x8012c01a, 49 }, { 0x8012bfe2, 79 }, { 0x8012c032, 79 },
      { 0x8012bf4a, 171 }, { 0x8012bf52, 186 }, { 0x8012bf5a, 201 },
      { 0x800c1c08, 0x22 }, { 0x800c1c60, 0x22 }, { 0x800c1ce8, 0x31 }, { 0x800c1d48, 0x31 },
      { 0x800c1de8, 0x35 }, { 0x800c1e3c, 0x35 }, { 0x800c1ed4, 0x35 }, { 0x800c1f40, 0x40 },
      { 0x800c1fa0, 0x40 }, { 0x800c2024, 0x44 }, { 0x800c2078, 0x44 }, { 0x800c20e8, 0x44 },
      { 0x800c213c, 0x52 },
    },
    bubbles = { { 0x800c52ac, 0xff88 }, { 0x800c5318, 0xff88 } },
  },
  -- Same layout: the data tables sit 0xc880 higher, the partner values
  -- 0xa2ec higher; the code was matched call by call.
  ["SLPS-01797"] = {
    name = "Japan",
    tiredness = 0x8014276e, care_mistakes = 0x8014279e, battles = 0x801427a0,
    f = {
      number = 0x80103968, square = 0x800c617c, segbar = 0x800c62a8,
      sprite = 0x8010423c, rect = 0x800bef40, string = 0x800a5b48,
    },
    draw_branch  = 0x800c2770,
    strings_done = 0x800c2760,
    work_ptr     = 0x80140ce8,
    ot_holder    = -0x6b60,
    scratch      = 0x44,
    tired        = "\x82\xc2\x82\xa9\x82\xea", -- つかれ, like ごきげん / しつけ / のろい
    kana = true,
    -- Numbers here are full-width (12 pixels a digit), so the boxes are
    -- wider; the weight box is followed by a "G". The two boxes end in line
    -- with the DIGI box.
    mistakes_box = 182, battles_box = 258, box_w = 38,
    boost = {
      add = 0x800cee44,
      add_checks = { { 0x800cee44, 0x27bdfff8 }, { 0x800cee68, 0x00621020 }, { 0x800cee78, 0x0222082a } },
      returns = { [0x8005e964] = true, [0x80067d60] = true, [0x8006897c] = true },
      disks = 0x801191fc,
      disk_checks = {
        { 0x80119134, 0x2a4103e8 }, { 0x80119190, 0x284103e8 }, { 0x801191e8, 0x284103e8 },
        { 0x801190f8, 0x84237900 }, { 0x801191fc, 0x3c108017 }, { 0x80119200, 0x2610c8f0 },
      },
      limits = { "s2", 44, 46 },
      initial = 0x80147900, stats = 0x8016c8f0,
    },
    checks = {
      { 0x800c2770, 0x3c048013 }, { 0x800c2760, 0x24020001 }, { 0x800c274c, 0x0c031955 },
      { 0x800c29d8, 0x0c040e5a }, { 0x800c3650, 0x0c03185f }, { 0x800c3600, 0x0c0318aa },
      { 0x800c2818, 0x0c04108f }, { 0x800c30d0, 0x0c02fbd0 }, { 0x800c65cc, 0x0c0296d2 },
      { 0x800c2708, 0x3c188013 }, { 0x80098f00, 0x3c028014 }, { 0x80098f04, 0x8c420ce8 },
      { 0x800bef64, 0x8f8294a0 },
    },
    moves = {
      { 0x80130bb6, 34 }, { 0x80130bbe, 64 }, { 0x80130bc6, 79 },
      { 0x80130c86, 49 }, { 0x80130c4e, 79 }, { 0x80130c9e, 79 },
      { 0x80130b6e, 171 }, { 0x80130b76, 186 }, { 0x80130b7e, 201 },
      { 0x800c30c4, 0x22 }, { 0x800c311c, 0x22 }, { 0x800c31a4, 0x31 }, { 0x800c3204, 0x31 },
      { 0x800c32a4, 0x35 }, { 0x800c32f8, 0x35 }, { 0x800c3390, 0x35 }, { 0x800c33fc, 0x40 },
      { 0x800c345c, 0x40 }, { 0x800c34e0, 0x44 }, { 0x800c3534, 0x44 }, { 0x800c35a4, 0x44 },
      { 0x800c35f8, 0x52 },
    },
    -- `addi v0, s1, -0x78`
    bubbles = { { 0x800c69e8, 0xff88 }, { 0x800c6a54, 0xff88 } },
  },
}
local R -- the running release, once recognised
local DEPTH = 5 -- order table entry of the status screen

-- Rows move up by DY: 16-bit values in tables and in `addiu a1, zero, y`
-- (or the bubbles' `addi ..., -0x78`), each with its original value.
local DY = -15
local BUBBLE_DY = -2

-- ---------------------------------------------------------------------
-- USA: lettering in the NAME / DIGI / AGE / WEIGHT style: one-pixel strokes,
-- eight rows tall, one column between letters, outlined all round.
local LETTERS = {
  A = { ".##.", "#..#", "#..#", "####", "#..#", "#..#", "#..#", "#..#" },
  B = { "###.", "#..#", "#..#", "###.", "#..#", "#..#", "#..#", "###." },
  E = { "###", "#..", "#..", "###", "#..", "#..", "#..", "###" },
  I = { "#", "#", "#", "#", "#", "#", "#", "#" },
  K = { "#..#", "#..#", "#.#.", "##..", "#.#.", "#..#", "#..#", "#..#" },
  L = { "#..", "#..", "#..", "#..", "#..", "#..", "#..", "###" },
  M = { "#...#", "##.##", "#####", "#.#.#", "#...#", "#...#", "#...#", "#...#" },
  S = { ".###", "#...", "#...", ".##.", "...#", "...#", "...#", "###." },
  T = { "###", ".#.", ".#.", ".#.", ".#.", ".#.", ".#.", ".#." },
}

-- Japan: the same labels are bold kana (なまえ / タイプ / とし / おもさ):
-- two-pixel strokes, a lighter shade on some left and top edges, outlined.
-- The game has none of the kana for ミス (care mistakes; the row has no
-- room for せわミス next to full-width numbers) and バトル (battles), so they
-- are drawn here in that style. "=" is the stroke colour, "+" the lighter one.
local KANA = {
  mi = { "+==....", "..+===.", ".......", "+==....", "..+===.", ".......", "+===...", "..+====" },
  su = { "+=====.", ".+====.", "....==.", "...==..", "..===..", ".==+==.", "==...==", "=.....=" },
  ba = { "..==...=.=", "..==....=.", "..==..==..", ".+==...==.", ".==....==.", "+==.....==", "==......==", "=........=" },
  to = { "+==....", ".==....", ".====..", ".==+==.", ".==..=.", ".==....", ".==....", ".==...." },
  ru = { "..==.+==..", "..==..==..", "..==..==..", "..==..==..", "..==..==.=", ".+==..====", ".==...===.", "==....==.." },
}

-- 10 rows of palette indices (0 clear, 1 outline, 2 stroke, 3 lighter
-- stroke) and the width, from a list of glyphs.
local function word(glyphs)
  local w = 1
  for _, g in ipairs(glyphs) do w = w + #g[1] + 1 end
  local px = {}
  for y = 0, 9 do px[y] = {} for x = 0, w - 1 do px[y][x] = 0 end end
  local x0 = 1
  for _, g in ipairs(glyphs) do
    for r = 1, 8 do
      for c = 1, #g[r] do
        local ch = g[r]:sub(c, c)
        if ch == "#" or ch == "=" then px[r][x0 + c - 1] = 2 elseif ch == "+" then px[r][x0 + c - 1] = 3 end
      end
    end
    x0 = x0 + #g[1] + 1
  end
  for y = 0, 9 do
    for x = 0, w - 1 do
      if px[y][x] == 0 then
        for dy = -1, 1 do for dx = -1, 1 do
          local r = px[y + dy]
          if r and (r[x + dx] or 0) > 1 then px[y][x] = 1 end
        end end
      end
    end
  end
  return px, w
end

local function letters(text)
  local t = {}
  for i = 1, #text do t[i] = LETTERS[text:sub(i, i)] end
  return t
end

-- Sweat drop, 7 x 11, in the colours of the feelings effect texture's
-- blue palette (272, 481). The game's own drops are 7 x 9 and 5 x 12; this
-- one sits between the two. It gets a one-pixel near-black outline (palette
-- index 1) around its sides, like the status screen's other icons, which
-- makes it 9 x 13.
local DROP_SHAPE = {
  "...6...",
  "..545..",
  "..a74..",
  ".a9745.",
  ".797a6.",
  "5797a65",
  "77ab767",
  "9abb763",
  "44b5462",
  "9344629",
  ".59335.",
}
local DROP_CLUT = 0x7851

-- Rows of palette indices: the shape plus its outline (every clear pixel
-- next to the shape above, below, left or right of it).
local function outlined(shape)
  local h, w = #shape + 2, #shape[1] + 2
  local px = {}
  for y = 0, h - 1 do px[y] = {} for x = 0, w - 1 do px[y][x] = 0 end end
  for y, row in ipairs(shape) do
    for x = 1, #row do
      local ch = row:sub(x, x)
      if ch ~= "." then px[y][x] = tonumber(ch, 16) end
    end
  end
  local inside = function(y, x) return px[y] and (px[y][x] or 0) > 1 end
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if px[y][x] == 0 and (inside(y - 1, x) or inside(y + 1, x) or inside(y, x - 1) or inside(y, x + 1)) then
        px[y][x] = 1
      end
    end
  end
  return px, w, h
end
local DROP, DROP_W, DROP_H = outlined(DROP_SHAPE)

-- The menu text texture: page at video memory (704, 256), 4-bit. The game
-- writes the status screen's words in rows 24-83 and clears rows 24-223
-- first; the mod uses rows 200-219.
local TEXT_TPAGE = 0x1b
local TIRED_U, TIRED_V = 0, 200
local GLYPH_U, GLYPH_V, GLYPH_W, GLYPH_H = 128, 200, 52, 20
local DROP_U, DROP_V = GLYPH_U + 40, GLYPH_V
local LABEL_CLUT = 0x7c46 -- the NAME / DIGI palette, (96, 497)

local labels = {}
local upload -- GP0 "copy to video memory" command and pixels, after the tag word
local function build_upload()
  local t = {}
  for y = 0, GLYPH_H - 1 do t[y] = {} for x = 0, GLYPH_W - 1 do t[y][x] = 0 end end
  local v = 0
  local glyphs = R.kana and {
    mistakes = { KANA.mi, KANA.su },
    battles = { KANA.ba, KANA.to, KANA.ru },
  } or { mistakes = letters("MISTAKES"), battles = letters("BATTLES") }
  for _, name in ipairs({ "mistakes", "battles" }) do
    local px, w = word(glyphs[name])
    for y = 0, 9 do for x = 0, w - 1 do t[v + y][x] = px[y][x] end end
    labels[name] = { u = GLYPH_U, v = GLYPH_V + v, w = w }
    v = v + 10
  end
  for y = 0, DROP_H - 1 do
    for x = 0, DROP_W - 1 do t[DROP_V - GLYPH_V + y][DROP_U - GLYPH_U + x] = DROP[y][x] end
  end
  local vx, vy = 704 + GLYPH_U // 4, 256 + GLYPH_V
  local words = { 0xA0000000, (vy << 16) | vx, (GLYPH_H << 16) | (GLYPH_W // 4) }
  local hw = {}
  for y = 0, GLYPH_H - 1 do
    for x = 0, GLYPH_W - 1, 4 do
      hw[#hw + 1] = t[y][x] | (t[y][x + 1] << 4) | (t[y][x + 2] << 8) | (t[y][x + 3] << 12)
    end
  end
  for i = 1, #hw, 2 do words[#words + 1] = hw[i] | ((hw[i + 1] or 0) << 16) end
  local parts = {}
  for i, w in ipairs(words) do parts[i] = string.pack("<I4", w) end
  upload = table.concat(parts)
end

-- Adds the copy to this frame's order table, ahead of everything already in
-- the status screen's entry, so the labels drawn there find their pixels.
local function link_upload(c)
  local ot = c:read32(c:read32(c:reg("gp") + R.ot_holder) + 4) + DEPTH * 4
  local p = c:read32(R.work_ptr)
  c:write_bytes(p + 4, upload)
  local head = c:read32(ot)
  c:write32(p, ((#upload // 4) << 24) | (head & 0xFFFFFF))
  c:write32(ot, (head & 0xFF000000) | (p & 0xFFFFFF))
  c:write32(R.work_ptr, p + 4 + #upload)
end

-- ---------------------------------------------------------------------
-- Calls game functions from a hook: ra points back at the hook, so each
-- return brings the next call; afterwards every register is put back.
local function call_chain(at, build, finish)
  local calls, i, saved
  dwrc.on_exec(at, function(c)
    -- (a reset or a loaded state in the middle of a call: it won't return)
    if calls and c:reg("ra") ~= at then calls = nil end
    if not calls then
      calls = build(c)
      if not calls then return false end
      saved = {}
      for r = 1, 31 do saved[r] = c:reg(r) end
      i = 1
    end
    local call = calls[i]
    if call then
      i = i + 1
      for k = 2, #call do
        if k <= 5 then c:set_reg(2 + k, call[k])                    -- a0..a3
        else c:write32(saved[29] + 0x10 + (k - 6) * 4, call[k]) end -- stack arguments
      end
      c:set_reg("ra", at)
      c:set_pc(call[1])
      return true
    end
    if finish then finish(c) end
    for r = 1, 31 do c:set_reg(r, saved[r]) end
    calls = nil
    return false
  end)
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Moves the rows (again, if something put the original values back).
local function ensure_moved(c)
  local last = R.moves[#R.moves]
  if c:read16(last[1]) ~= last[2] then return end
  for _, m in ipairs(R.moves) do c:write16(m[1], (m[2] + DY) & 0xFFFF) end
  for _, b in ipairs(R.bubbles) do c:write16(b[1], (b[2] + BUBBLE_DY) & 0xFFFF) end
end

-- Layout. x is relative to the screen centre, except for boxes (screen x).
local TIRED_BAR = { 0x40, 0x98, 0xe8 }
local MISTAKES_BOX, BATTLES_BOX = 196, 268 -- screen x; labels end 2 pixels before their box
local ROW_Y, BOX_Y = -34, 84 -- AGE / WEIGHT row
local TIRED_Y = 79           -- the old virus row

local function install()
  build_upload()
  local F = R.f
  call_chain(R.strings_done, function(c)
    local at = c:reg("sp") + R.scratch
    c:write_bytes(at, R.tired .. "\0")
    return { { F.string, at, TIRED_U, TIRED_V } }
  end)

  call_chain(R.draw_branch, function(c)
    ensure_moved(c)
    local t = clamp(c:read_s16(R.tiredness), 0, 100)
    local m = clamp(c:read_s16(R.care_mistakes), 0, 999)
    local b = clamp(c:read_s16(R.battles), 0, 999)
    local ml, bl = labels.mistakes, labels.battles
    local mbox, bbox = R.mistakes_box or MISTAKES_BOX, R.battles_box or BATTLES_BOX
    local bw = R.box_w or 26
    -- Within one depth the game draws what was added last first, so numbers
    -- go in before their boxes and bars before theirs.
    return {
      { F.rect, -137, TIRED_Y - 1, DROP_W, DROP_H, DROP_U, DROP_V, TEXT_TPAGE, DROP_CLUT, DEPTH, 0 },
      { F.sprite, 3, -126, TIRED_Y + 1, 40, 12, TIRED_U, TIRED_V, DEPTH, 1 },
      { F.segbar, -84, TIRED_Y + 3, t // 2, 6, TIRED_BAR[1], TIRED_BAR[2], TIRED_BAR[3], 0, DEPTH },
      { F.square, 75, 201, 50, 8, DEPTH },
      { F.number, 0, mbox - 160 + 2, ROW_Y, 3, m, DEPTH },
      { F.number, 0, bbox - 160 + 2, ROW_Y, 3, b, DEPTH },
      { F.rect, mbox - 2 - ml.w - 160, ROW_Y, ml.w, 10, ml.u, ml.v, TEXT_TPAGE, LABEL_CLUT, DEPTH, 0 },
      { F.rect, bbox - 2 - bl.w - 160, ROW_Y, bl.w, 10, bl.u, bl.v, TEXT_TPAGE, LABEL_CLUT, DEPTH, 0 },
      { F.square, mbox, BOX_Y, bw, 14, DEPTH },
      { F.square, bbox, BOX_Y, bw, 14, DEPTH },
    }
  end, link_upload)
end

-- ---------------------------------------------------------------------
-- Boosts in battle. The game raises offense, defense and speed there through
-- one function (BTL_/STD_/VS_buffStats, for the disks and the techniques that
-- power a Digimon up), which adds with a limit of 999; that limit becomes
-- BOOST_MAX, for every fighter. The six single-stat disks have a limit of
-- their own as well: 30% over the stat the battle began with, and 999. The
-- 30% stays, the 999 becomes BOOST_MAX, and a stat that is past the disk's
-- limit already stays where it is (the game would lower it to the limit).
-- The game puts the stats back when the battle ends, so nothing here lasts.
-- Nothing is written into the code: both are hooks, so a save state holds
-- no trace of it. 1998 is twice the game's 999: the chance to hit is worked out
-- against speed in steps of 999 and reaches 0 not much further on.
local STAT_MAX, BOOST_MAX = 999, 1998

local function s16(v) v = v & 0xFFFF return v >= 0x8000 and v - 0x10000 or v end

-- Why the boosts can't be lifted, or nil.
local function boost_mismatch(c, B)
  for _, list in ipairs({ B.add_checks, B.disk_checks }) do
    for _, k in ipairs(list) do
      if c:read32(k[1]) ~= k[2] then return k[1] end
    end
  end
end

local function install_boosts()
  local B = R.boost
  dwrc.on_exec(B.add, function(c)
    if s16(c:reg("a2")) == STAT_MAX and B.returns[c:reg("ra")] then c:set_reg("a2", BOOST_MAX) end
    return false
  end)
  dwrc.on_exec(B.disks, function(c)
    for i, where in ipairs(B.limits) do
      local first = c:read_s16(B.initial + 2 * (i - 1))
      local limit = math.min(BOOST_MAX, first + first * 3 // 10)
      limit = math.max(limit, c:read_s16(B.stats + 2 * (i - 1)))
      if type(where) == "string" then c:set_reg(where, limit) else c:write16(c:reg("sp") + where, limit) end
    end
    return false
  end)
end

local state = "waiting" -- waiting / on / off
local mismatches = 0 -- checks (every 30 frames) that found something else
-- Something isn't as expected. Without fast boot the executable arrives from
-- the disc over many frames, so it may only not be all there yet: keep
-- looking, and say so once, after ten seconds of it. (Before 1.2.1 the first
-- such look switched the mod off, so it never worked on a normal start-up.)
local function not_yet(what, at)
  mismatches = mismatches + 1
  if mismatches == 20 then
    dwrc.log(string.format("DW1 Expanded Stats: unexpected %s at %08x; the status screen stays as it is until the game's own is there", what, at))
  end
end
dwrc.on_frame(function(c)
  if state ~= "waiting" or c:frame() % 30 ~= 0 then return end
  if not R then
    R = RELEASES[dwrc.serial]
    if not R then
      state = "off"
      dwrc.log("DW1 Expanded Stats: made for Digimon World (USA, SLUS-01032; Europe, SLES-02914; Japan, SLPS-01797); this disc is " .. tostring(dwrc.serial) .. ", so it does nothing")
      return
    end
  end
  if c:read32(R.checks[1][1]) ~= R.checks[1][2] then return end -- program not loaded yet
  for _, k in ipairs(R.checks) do
    if c:read32(k[1]) ~= k[2] then
      return not_yet("code", k[1])
    end
  end
  -- A save state made with the mod brings the rows already moved.
  for _, m in ipairs(R.moves) do
    local v = c:read16(m[1])
    if v ~= m[2] and v ~= (m[2] + DY) & 0xFFFF then
      return not_yet("value", m[1])
    end
  end
  for _, b in ipairs(R.bubbles) do
    local v = c:read16(b[1])
    if v ~= b[2] and v ~= (b[2] + BUBBLE_DY) & 0xFFFF then return not_yet("value", b[1]) end
  end
  ensure_moved(c)
  install()
  if dwrc.options.boosts ~= false then
    local at = boost_mismatch(c, R.boost)
    if at then
      dwrc.log(string.format("DW1 Expanded Stats: unexpected code at %08x; boosts in battle stop at 999 as usual", at))
    else
      install_boosts()
    end
  end
  state = "on"
  dwrc.log("DW1 Expanded Stats ready (" .. R.name .. ")")
end)
