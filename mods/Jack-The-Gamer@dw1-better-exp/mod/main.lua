-- DW1 Better EXP: three times the stat gains from gym training (an option),
-- and battle gains by the stage of the Digimon beaten.
--
-- Both put a Digimon's stat gains in the same six-number list (HP, MP,
-- Offense, Defense, Speed, Brains) and then show the window that adds them
-- to the Digimon. The mod changes the list in between, so the window shows
-- (and adds) the new numbers.
--
-- * Battles: one function in the main program (battleStatsGainsAndDrops in
--   dw_decomp) fills the list after a win. The mod hooks the instruction
--   right after it returns and writes its own gains over the game's: every
--   stat, for each enemy a roll in its stage's range (Rookie 2-4, Champion
--   4-7, Ultimate 7-10, Mega 10-13; ten times that for HP and MP), added up.
--   The enemies' stages come from the same function's item drop loop, which
--   reads ENEMY_COUNT, COMBAT_DATA_PTR->player.entityIds[1..],
--   ENTITY_TABLE[id]->type and DIGIMON_DATA[type].dropChance; the stage
--   (`level`: 3 Rookie .. 6 Mega) is 5 bytes before dropChance on every
--   release. The addresses are read from that code at each win, since DW1
--   Expanded Roster moves DIGIMON_DATA and rewrites the code that reaches it.
-- * Training: each exercise, in both gym code files (overlays loaded when
--   you train), stores its six gains one after another and then calls the
--   window. The mod hooks that call.
-- * The battle window draws a gain as two digits (the training window draws
--   three), so it would show 170 as 17. The mod makes it three: the digits
--   argument of its number call, `li a3, 2` at 0x800EE400 (USA), 0x80114014
--   (Europe), 0x80116584 (Japan). The gain added is the same either way.
--
-- * The dirt carrying job in Drill Tunnel: a map script pays each round trip
--   with 500 Bits and the script command ADD_STAT (5 Offense, 5 Defense,
--   50 HP), then says so in words. The mod puts the training multiplier into
--   the script on the virtual disc, in the three numbers and in the text.
--   Bits and tiredness stay. (Script 29 in SCN/DG.SCN, 28 in
--   Japan's; Europe: DG0.SCN, the only one of DG0..DG4.SCN that SLES-02914
--   reads. Opcodes from dw_decomp, include/dw/script.h.)
--
-- The code is found by pattern rather than by fixed addresses, and the gains
-- list's address is read from the game's own code. The Europe and Japan
-- executables were compiled with less optimisation: their battle code sets
-- the call's argument before the call instead of in its delay slot, and one
-- of their exercises (MP) loads a value between two of the stores. Checked
-- on all three: the list is at 0x8013D468 (USA, SLUS-01032), 0x80144A30
-- (Europe, SLES-02914), 0x80147754 (Japan, SLPS-01797), with 6 exercises in
-- TRN_REL.BIN and 5 in TRN2_REL.BIN on each.

local TRAINING = tonumber(dwrc.options.training) or 3

-- Battle gains for one enemy, by its stage (DIGIMON_DATA level); a stage
-- below Rookie counts as Rookie, one above Mega as Mega.
local STAGE_GAINS = { [3] = { 2, 4 }, [4] = { 4, 7 }, [5] = { 7, 10 }, [6] = { 10, 13 } }
local HP_MP = 10 -- HP and MP gain ten times as much

-- Main program: `jal <battle gains>` followed by the window's setup; `call`
-- is the jal's offset in the pattern.
local BATTLE_CALLS = {
  { pattern = "0c?????? 27a40024 2402ffb2 a7a20028 24020036 a7a2002a", call = 0 },          -- USA
  { pattern = "27a40024 0c?????? 00000000 2402ffb2 a7a20028 24020036 a7a2002a", call = 4 }, -- Europe, Japan
}

-- Main program: the battle window's number call in its loop over the six
-- gains; `li` is the offset of `li a3, <digits>` in the pattern.
local DIGITS_CALLS = {
  { pattern = "2065008e 00543020 0c?????? 240700?? 22520001 2294000d 22730002 2a410006", li = 12 }, -- USA
  { pattern = "00623020 24040005 240700?? 0c?????? 00000000 22310001 2a210006 1420ff54", li = 8 },  -- Europe, Japan
}
local LI_2, LI_3 = 0x24070002, 0x24070003

local CODE_FROM, CODE_TO = 0x80080000, 0x80140000
local CHECK_EVERY = 20 -- frames

local buf = nil        -- the gains list, read from the battle code
local battle_hooked = false
local digits_call = nil -- the DIGITS_CALLS entry found, and where
local digits_at = nil
local training_hooked = {}

local function s16(v) return v >= 0x8000 and v - 0x10000 or v end

-- The item drop loop in the battle gains function, the same on all three
-- releases: `lh v0, ENEMY_COUNT(gp); nop; slt at, s0, v0; beq at, zero; nop;
-- lbu v0, CURRENT_SCREEN(gp); addiu at, zero, 0x8f`.
local DROPS_LOOP = "8782???? 00000000 0202082a 1020???? 00000000 9382???? 2401008f"

-- What the drop loop reads, or nil if the code there is anything else:
-- { count = ENEMY_COUNT, combat = COMBAT_DATA_PTR, entities = ENTITY_TABLE,
--   level = DIGIMON_DATA[0].level, size = DIGIMON_DATA's entry size }.
-- After the loop's start: `lw v0, COMBAT_DATA_PTR(gp)`, `lbu v0, 0x66C or
-- 0x66D(v0)` (entityIds; USA folds the +1 into it), `lui v0; addiu v0`
-- (ENTITY_TABLE), the type times the entry size (52: `sll`/`add` steps; 32:
-- `sll v1, v0, 5`, Europe), `lui v0; addiu v0` and `lbu rX, k(v0)`
-- (DIGIMON_DATA + dropChance).
local function drop_loop(ctx, fn)
  local at = ctx:find(DROPS_LOOP, fn, fn + 0x800)
  if not at then return nil end
  local gp = ctx:reg("gp")
  local L = { count = gp + s16(ctx:read32(at) & 0xFFFF) }
  local pairs_seen, size, ids = 0, 52, false
  for p = at + 28, at + 28 + 40 * 4, 4 do
    local w = ctx:read32(p)
    if w >> 16 == 0x8f82 and not L.combat then
      L.combat = gp + s16(w & 0xFFFF)
    elseif (w == 0x9042066C or w == 0x9042066D) and L.combat then
      ids = true
    elseif w == 0x00021940 then
      size = 32
    elseif w >> 16 == 0x3c02 and ids then
      local lo = ctx:read32(p + 4)
      if lo >> 16 ~= 0x2442 then return nil end
      local addr = ((w & 0xFFFF) << 16) + s16(lo & 0xFFFF)
      pairs_seen = pairs_seen + 1
      if pairs_seen == 1 then L.entities = addr end
      if pairs_seen == 2 then L.data = addr end
    elseif w >> 26 == 0x24 and (w >> 21) & 31 == 2 and L.data then -- lbu rX, k(v0)
      L.level, L.size = L.data + s16(w & 0xFFFF) - 5, size
      return L
    end
  end
  return nil
end

-- The beaten enemies' stages, or nil if anything read looks wrong.
local function enemy_stages(ctx, L)
  local n = ctx:read_s16(L.count)
  local combat = ctx:read32(L.combat)
  if n < 1 or n > 3 or combat < 0x80000000 or combat >= 0x80800000 then return nil end
  local stages = {}
  for i = 0, n - 1 do
    local id = ctx:read8(combat + 0x66D + i)
    local entity = ctx:read32(L.entities + id * 4)
    if entity < 0x80000000 or entity >= 0x80800000 then return nil end
    local t = ctx:read32(entity)
    if t < 0 or t > 0xFFFF then return nil end
    stages[#stages + 1] = ctx:read8(L.level + t * L.size)
  end
  return stages
end

-- Writes the new gains: for each stat, a roll per enemy in its stage's range.
local function battle_gains(ctx, list, stages)
  for i = 0, 5 do
    local g = 0
    for _, stage in ipairs(stages) do
      local r = STAGE_GAINS[math.max(3, math.min(6, stage))]
      g = g + math.random(r[1], r[2]) * (i <= 1 and HP_MP or 1)
    end
    ctx:write16(list + i * 2, math.min(g, 9999))
  end
end

-- Multiplies the six gains in place (only gains: nothing goes negative).
local function multiply(ctx, list, k)
  for i = 0, 5 do
    local g = ctx:read_s16(list + i * 2)
    if g > 0 then ctx:write16(list + i * 2, math.min(g * k, 9999)) end
  end
end

-- The battle gains function starts by clearing the list:
-- `lui v0, hi` / `addiu v0, v0, lo` at +0x2c.
local function find_battle(ctx)
  local at
  for _, b in ipairs(BATTLE_CALLS) do
    at = ctx:find(b.pattern, 0x80090000, CODE_TO)
    if at then at = at + b.call break end
  end
  if not at then return end
  local call = ctx:read32(at)
  local fn = 0x80000000 | ((call & 0x03FFFFFF) << 2)
  local lui, add = ctx:read32(fn + 0x2c), ctx:read32(fn + 0x30)
  if (lui >> 16) ~= 0x3c02 or (add >> 16) ~= 0x2442 then
    dwrc.log("DW1 Better EXP: battle code looks different here; battle gains unchanged")
    battle_hooked = true
    return
  end
  buf = ((lui & 0xFFFF) << 16) + s16(add & 0xFFFF)
  local after = at + 8 -- just after the call and its delay slot
  local word = ctx:read32(after)
  battle_hooked = true
  local L = drop_loop(ctx, fn)
  if not L then
    dwrc.log("DW1 Better EXP: the battle code's drop loop looks different here; battle gains unchanged")
    return
  end
  dwrc.log(string.format("DW1 Better EXP: battle code found at %08x, gains at %08x; enemy count %08x, combat data %08x, entities %08x, stages %08x (every %d bytes)",
    at, buf, L.count, L.combat, L.entities, L.level, L.size))
  dwrc.on_exec(after, function(c)
    if c:read32(after) ~= word or c:read32(at) ~= call then return false end
    -- Read again each time: DW1 Expanded Roster moves the Digimon table.
    local now = drop_loop(c, fn)
    local stages = now and enemy_stages(c, now)
    if not stages then
      dwrc.log("DW1 Better EXP: couldn't read the enemies' stages; this battle's gains are the game's own")
      return false
    end
    battle_gains(c, buf, stages)
    local g = {}
    for i = 0, 5 do g[#g + 1] = c:read_s16(buf + i * 2) end
    dwrc.log(string.format("DW1 Better EXP: enemies' stages %s, gains %s", table.concat(stages, " "), table.concat(g, " ")))
    return false
  end)
end

-- Three digits in the battle window. Looked at again now and then, since a
-- reset or a loaded state brings the game's own code back.
local function widen_number(ctx)
  if not digits_at or ctx:find(digits_call.pattern, digits_at, digits_at + 32) ~= digits_at then
    digits_at = nil
    for _, d in ipairs(DIGITS_CALLS) do
      local at = ctx:find(d.pattern, 0x80090000, CODE_TO)
      if at then digits_call, digits_at = d, at break end
    end
    if not digits_at then return end
  end
  local li = digits_at + digits_call.li
  if ctx:read32(li) == LI_2 then ctx:write32(li, LI_3) end
end

-- Training: from `lui at, hi` / `sh rX, lo(at)` storing the first gain,
-- the stores of all six gains (`lui at, hi` / `sh rX, lo(at)`, in any order,
-- with loads, `lh`/`lhu`/`lw`..., or nops between them) up to `jal <window>`.
-- Returns the jal's address, or nil if the code there is anything else.
local function training_call(ctx, at)
  local lui = 0x3c010000 | (((buf + 0x8000) >> 16) & 0xFFFF)
  local seen, at_set = 0, false
  for p = at, at + 23 * 4, 4 do
    local w = ctx:read32(p)
    local op = w >> 26
    if w == lui then
      at_set = true
    elseif op == 0x29 and (w >> 21) & 31 == 1 then -- sh rX, lo(at)
      local k = s16(w & 0xFFFF) - s16(buf & 0xFFFF)
      if not at_set or k < 0 or k > 10 or k % 2 ~= 0 then return nil end
      seen = seen | (1 << (k // 2))
    elseif op == 3 then -- jal
      return seen == 63 and p or nil
    elseif w ~= 0 and not ((op == 0x20 or op == 0x21 or op == 0x23 or op == 0x24 or op == 0x25) and (w >> 16) & 31 ~= 1) then
      return nil
    end
  end
  return nil
end

local function find_training(ctx)
  local first = string.format("3c01%04x a4??%04x", ((buf + 0x8000) >> 16) & 0xFFFF, buf & 0xFFFF)
  local at = ctx:find(first, CODE_FROM, CODE_TO)
  while at do
    local stores = at -- `at` moves on; the hook needs this match's address
    local call = training_call(ctx, stores)
    if call and not training_hooked[call] then
      training_hooked[call] = true
      dwrc.log(string.format("DW1 Better EXP: training code found at %08x", call))
      dwrc.on_exec(call, function(c)
        -- Another overlay may have been loaded here since: check first.
        if training_call(c, stores) ~= call then return false end
        multiply(c, buf, TRAINING)
        return false
      end)
    end
    at = ctx:find(first, at + 4, CODE_TO)
  end
end

-- The Drill Tunnel job. ADD_MONEY 500, ADD_STAT Offense 5, Defense 5, HP 50,
-- tiredness 10, SET_DIALOG_OWNER 255, SHOW_TEXTBOX.
local JOB_PAY = "\x2A\x00\xF4\x01\x00\x00\x35\x00\x05\x00\x35\x01\x05\x00\x35\x04\x32\x00\x35\x08\x0A\x00\x1B\xFF\x1A\x00"
local JOB_STATS = { { 8, 5 }, { 12, 5 }, { 16, 50 } } -- offset of each ADD_STAT's value in it, and the value
local JOB_TEXT = 400 -- the texts that follow are within this many bytes
local SPACE = "\x81\x40"

-- The scripts' text is full-width Shift-JIS.
local function wide(s)
  return (s:gsub(".", function(c)
    local b = c:byte()
    if c == " " then return SPACE end
    if c == "!" then return "\x81\x49" end
    if b >= 0x61 then return "\x82" .. string.char(b + 0x20) end
    return "\x82" .. string.char(b + 0x1F) -- digits and capitals
  end))
end

-- What the texts say, and what they say instead, padded with spaces to the
-- same length: after the number in English ("up by fifty!"), before it in
-- Japanese, whose numbers have a space in front and "up" after.
local HP, STAT = tostring(50 * TRAINING), tostring(5 * TRAINING)
local JA_UP = "\x8F\xE3"
local JOB_TEXTS = {
  { from = wide("fifty!"), to = wide(HP .. "!"), times = 1 },
  { from = wide("five!"), to = wide(STAT .. "!"), times = 2 },
  { from = wide(" 50") .. JA_UP, to = wide(HP) .. JA_UP, times = 1, pad_front = true },
  { from = wide(" 5") .. JA_UP, to = wide(STAT) .. JA_UP, times = 2, pad_front = true },
}

local function job_texts(s)
  local changed = 0
  for _, t in ipairs(JOB_TEXTS) do
    local pad = SPACE:rep((#t.from - #t.to) // 2)
    local to = t.pad_front and pad .. t.to or t.to .. pad
    local at = 1
    for _ = 1, t.times do
      local a, b = s:find(t.from, at, true)
      if not a then break end
      s = s:sub(1, a - 1) .. to .. s:sub(b + 1)
      at, changed = b + 1, changed + 1
    end
  end
  return s, changed
end

-- ISO 9660: the LBA and size of SCN/<name>.
local function find_scn(name)
  local function u32(s, o) return (string.unpack("<I4", s, o + 1)) end
  local pvd = dwrc.disc.read(16, 1)
  if pvd:sub(2, 6) ~= "CD001" then return nil end
  local lba, size = u32(pvd, 156 + 2), u32(pvd, 156 + 10)
  for _, want in ipairs({ "SCN", name }) do
    local dir = dwrc.disc.read(lba, (size + 2047) // 2048)
    local o, found = 0, false
    while o < #dir and not found do
      local len = dir:byte(o + 1)
      if len == 0 then
        o = (o // 2048 + 1) * 2048 -- records don't cross sectors
      else
        local entry = dir:sub(o + 34, o + 33 + dir:byte(o + 33)):gsub(";1$", "")
        if entry == want then lba, size, found = u32(dir, o + 2), u32(dir, o + 10), true end
        o = o + len
      end
    end
    if not found then return nil end
  end
  return lba, size
end

local function patch_job()
  local done = false
  for _, name in ipairs({ "DG.SCN", "DG0.SCN" }) do
    local lba, size = find_scn(name)
    local scn = lba and dwrc.disc.read(lba, (size + 2047) // 2048)
    -- The first one: the unused end of the script's slot holds a stale copy.
    local at = scn and scn:find(JOB_PAY, 1, true)
    if at then
      local pay = JOB_PAY
      for _, v in ipairs(JOB_STATS) do
        pay = pay:sub(1, v[1]) .. string.pack("<I2", v[2] * TRAINING) .. pay:sub(v[1] + 3)
      end
      local text, n = job_texts(scn:sub(at + #pay, at + #pay + JOB_TEXT - 1))
      local out = pay .. text
      -- Write back the sectors it lies in.
      local first, last = (at - 1) // 2048, (at + #out - 2) // 2048
      local from = first * 2048 -- the file offset they start at
      dwrc.disc.write(lba + first, scn:sub(from + 1, at - 1) .. out .. scn:sub(at + #out, (last + 1) * 2048))
      dwrc.log(string.format("DW1 Better EXP: Drill Tunnel job in %s: gains x%d, %d of 3 texts", name, TRAINING, n))
      done = true
    end
  end
  if not done then dwrc.log("DW1 Better EXP: the Drill Tunnel job wasn't found; its gains are unchanged") end
end

if TRAINING > 1 then
  if dwrc.disc then -- Re:Compiled 1.6 or newer
    local ok, why = pcall(patch_job)
    if not ok then dwrc.log("DW1 Better EXP: the Drill Tunnel job's gains are unchanged: " .. tostring(why)) end
  else
    dwrc.log("DW1 Better EXP: the Drill Tunnel job needs Re:Compiled 1.6 or newer; its gains are unchanged")
  end
end

dwrc.on_frame(function(ctx)
  if ctx:frame() % CHECK_EVERY ~= 0 then return end
  if not battle_hooked then find_battle(ctx) end
  if buf then
    find_training(ctx)
    widen_number(ctx)
  end
end)

dwrc.log(string.format("DW1 Better EXP ready: training gains x%d, battle gains by stage", TRAINING))
