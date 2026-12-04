-- Room to draw. A frame's drawing goes into GS_WORK_BASES (USA 0x8015DBA8,
-- Europe 0x80174C38): two packet buffers of 0x14000 bytes (80 KB), one for
-- the frame being built and one for the frame the GPU draws, chosen each
-- frame with GsSetWorkBase(GS_WORK_BASES[ACTIVE_FRAMEBUFFER]) (75 calls on
-- USA, 66 on Europe, overlays included). Nothing checks the end: a frame with
-- more runs into the camera and the partner's animation and bone data, and
-- the next time the partner is drawn the game reads a bone's model through a
-- broken pointer and stops. A polygon takes ~23 bytes. The new Digimon are
-- far bigger than the game's own (Armageddemon 18-23 KB a frame against
-- 6-12 KB), and battles are fought on the field map, so a battle's opening
-- draws the whole field scene and the "BATTLE" banner (~16-21 KB) at once:
-- measured with Armageddemon as the partner, AncientGreymon's and Lillymon's
-- openings took 78.9 KB and 78.5 KB of the 80 KB; one more Digimon in view
-- goes past (research/dw1-roster-modding.md, "Packet buffer overflow freeze").
--
-- So the mod asks for the 8 MiB console (mod.toml [hardware]) and moves the
-- second buffer out: the first one keeps both of the old halves (160 KB).
-- GsSetWorkBase is hooked at its first word; only the second buffer's
-- address is changed. Where it goes:
-- * DW1 Wild Digimon Randomizer 0.9.2 and up moves the game's heap into the
--   extra 6 MB and the second buffer into the old heap's end (0x801CBF00),
--   leaving "ROM1" and that address at 0x807FFFF8: that is used (either mod
--   changing a0 first; the other then sees another address and does nothing).
-- * The heap moved without that mark (Wild Randomizer 0.9.1 or older): the
--   same place, once its 144 KB are seen empty (looked at every 300 calls),
--   and the mark is written.
-- * Otherwise the extra 6 MB are unused: ROOM_HIGH (0x80200000, 192 KB).
--   Since 0.39.0 that is only so in a save state made before: the mod moves
--   the heap itself (below), so the first of the cases above holds.
-- GPU DMA reads RAM with the console's RAM mask, so packets past 2 MiB draw.
--
-- The heap (0.39.0, as DW1 Wild Digimon Randomizer 0.9.2 and up does): the
-- game's is 192 KB (initializeHeap: InitHeap3(_end + 16, up to 64 KiB below
-- the stack top), USA 0x801BFB70, Europe 0x801C8CD0, to 0x801EFF00), and
-- every model a map script loads comes from it, with its bone data. The new
-- Digimon's map models are bigger than the game's own (Ikkakumon's 72 KB),
-- and some maps leave less than that: Freezeland's FRZL15 (map 134) loads
-- the raisable Penguinmon's 86 KB model and the trading Mojyamon's, leaving
-- 65 KB, so DW1 Extra Shops' Ikkakumon had no room there. So the heap moves
-- to 0x80200000..0x807FFFF0 (6 MiB; nothing else of the game's is there;
-- 0x807FFFF0..0x80800000 holds Wild Randomizer's seed and the mark above),
-- and the second packet buffer to the old heap's last 0x24000 bytes, with the
-- mark written, as Wild Randomizer does, word for word: hooked at InitHeap3's
-- third instruction (a0 and a1 untouched so far; lib/tables.lua's hook at its
-- first one has placed the tables and started the heap after them by then).
-- Wild Randomizer hooks the same instruction; hooks on one address run in
-- the mods' load order, so whichever comes first moves the heap and the
-- other sees it moved (start >= BIG_HEAP) and leaves it. Only when InitHeap3
-- runs (power on, reset): a save state made before keeps the old heap.

local R = require("lib.release")

local M = {}

local BIG_HEAP = 0x80200000         -- where Wild Randomizer moves the heap
local MARK_AT, MARK = 0x807FFFF8, 0x314D4F52 -- "ROM1", then the buffer (Wild Randomizer's)
local OLD_ROOM, OLD_ROOM_SIZE = 0x801EFF00 - 0x24000, 0x24000
local ROOM_HIGH = 0x80200000
local BIG_HEAP_END = 0x807FFFF0     -- Wild Randomizer's seed above it ("RSD1", then the seed), then MARK
local INIT_HEAP3_WORDS = { 0x10800015, 0x00000000, 0x10A00013 } -- beq a0, zero; nop; beq a1, zero (both releases)

local function empty(ctx, at, len)
  for off = 0, len - 1, 0x1000 do
    if ctx:read_bytes(at + off, 0x1000):find("[^%z]") then return false end
  end
  return true
end

function M.install()
  local H = R.init_heap3
  dwrc.on_exec(H + 8, function(ctx)
    for k = 1, 3 do
      if ctx:read32(H + 4 * (k - 1)) ~= INIT_HEAP3_WORDS[k] then return false end
    end
    if 0x80000000 + ctx:ram_size() < BIG_HEAP_END then return false end
    local start, size = ctx:reg("a0"), ctx:reg("a1")
    if start >= BIG_HEAP then return false end -- moved already (Wild Randomizer's hook ran first)
    ctx:set_reg("a0", BIG_HEAP)
    ctx:set_reg("a1", BIG_HEAP_END - BIG_HEAP)
    if start <= OLD_ROOM then
      ctx:write32(MARK_AT, MARK)
      ctx:write32(MARK_AT + 4, OLD_ROOM)
    else
      ctx:write32(MARK_AT, 0)
    end
    dwrc.log(string.format("the heap moves from %08X (%d KB) to %08X (%d KB)", start, size // 1024, BIG_HEAP, (BIG_HEAP_END - BIG_HEAP) // 1024))
    return false
  end)

  local W = R.set_work_base
  local at, second = W[1], R.work_bases + 0x14000
  local wait = 0
  dwrc.on_exec(at, function(ctx)
    if ctx:reg("a0") ~= second or ctx:ram_size() < 0x800000 then return false end
    for k = 1, 3 do
      if ctx:read32(at + 4 * (k - 1)) ~= W[k + 1] then return false end
    end
    if ctx:read32(MARK_AT) == MARK then
      ctx:set_reg("a0", ctx:read32(MARK_AT + 4))
    elseif ctx:read32(R.freep) < BIG_HEAP then
      ctx:set_reg("a0", ROOM_HIGH)
    else
      -- the heap moved by an older Wild Randomizer: its old place, if empty
      if wait > 0 then wait = wait - 1 return false end
      wait = 300
      if not empty(ctx, OLD_ROOM, OLD_ROOM_SIZE) then return false end
      ctx:write32(MARK_AT, MARK)
      ctx:write32(MARK_AT + 4, OLD_ROOM)
      ctx:set_reg("a0", OLD_ROOM)
    end
    return false
  end)
end

return M
