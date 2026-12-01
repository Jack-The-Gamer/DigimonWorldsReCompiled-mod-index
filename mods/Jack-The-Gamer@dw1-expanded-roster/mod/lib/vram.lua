-- The game's fifth NPC model slot (NPC_MODELS, loadMMD: slot k) has no VRAM of
-- its own: its texture goes to (512, 256), 64 x 128, over the little Digimon
-- pictures of the chart and the menus (SBOY.TIM), and its palette to
-- (96, 488), 16 x 16, over the menus' and HUD's (SYSTEM_W.TIM). Both are
-- loaded once, when the game starts, so from then on the HUD's bars, the
-- menus' icons and the window corners are drawn with a Digimon's colours. The
-- game itself never has five different Digimon on a map; with this mod's
-- challengers and DW1 Wild Digimon Randomizer it could (before 0.30.0 and
-- 0.9.0), and a save state keeps it. NPC_MODELS entries keep the palette's
-- place after the model is gone, so it shows: then both pictures are loaded
-- again as the next map loads.

local R = require("lib.release")
local tables = require("lib.tables")

local M = {}

M.MODELS = 4                        -- different Digimon a map has room for
-- The fishing lake's own pictures (FISHING.TIM, loaded with the rod) are in
-- the fourth slot's place.
M.FISHING = { [6] = 3, [8] = 3 }
function M.models(map) return M.FISHING[map] or M.MODELS end

local ENTRY, CLUT_PAGE = 0x1C, 18   -- ModelComponent: useCount +0, clutPage +18
local FIFTH, FIRST = 0x7A06, 0x7A02 -- its palette's place (96, 488); the first slot's

-- TIM: 8 bytes, the palette's block (12 + 512), the picture's (12 + ...)
local uploads
function M.prepare(read_game_file)
  local ok, sboy, system = pcall(function() return read_game_file("SBOY.TIM"), read_game_file("SYSTEM_W.TIM") end)
  if not ok then dwrc.log("the menus' pictures aren't on this disc") return end
  if string.unpack("<i2i2i2i2", sboy, 8 + 524 + 5) ~= 512 or string.unpack("<i2", system, 8 + 5) ~= 96 then
    dwrc.log("the menus' pictures aren't where they were expected") return
  end
  uploads = { { 96, 488, 16, 16, system:sub(21, 20 + 512) } }
  for k = 0, 3 do uploads[#uploads + 1] = { 512, 256 + 32 * k, 64, 32, sboy:sub(8 + 524 + 12 + 4096 * k + 1, 8 + 524 + 12 + 4096 * (k + 1)) } end
end

local function damaged(ctx)
  for k = 0, 4 do
    local e = R.npc_models + ENTRY * k
    if ctx:read32(e) ~= 0 then return false end -- (the old map's models are gone at that point)
  end
  for k = 0, 4 do
    if ctx:read16(R.npc_models + ENTRY * k + CLUT_PAGE) == FIFTH then return true end
  end
  return false
end

-- Called in lib/fights.lua's hook at the end of loadMapDigimon.
local co, saved, frame
function M.step(ctx, at)
  -- (a reset or a loaded state in the middle of a call: it won't return)
  if co and (ctx:reg("ra") ~= at or ctx:reg("sp") ~= frame) then co = nil end
  if not co then
    if not uploads or not damaged(ctx) then return false end
    saved = {}
    for r = 1, 31 do saved[r] = ctx:reg(r) end
    frame = (saved[29] - 0x60) & ~7
    co = coroutine.create(function(c)
      for _, u in ipairs(uploads) do
        local s = tables.EVL_SCRATCH
        c:write_bytes(s, string.pack("<i2i2i2i2", u[1], u[2], u[3], u[4]) .. u[5])
        c = coroutine.yield({ R.items.load_image, s, s + 8 })
        c = coroutine.yield({ R.items.draw_sync, 0 })
      end
      for k = 0, 4 do
        local e = R.npc_models + ENTRY * k + CLUT_PAGE
        if c:read16(e) == FIFTH then c:write16(e, FIRST) end
      end
      dwrc.log("the menus' pictures were loaded again")
    end)
  end
  local ok, req = coroutine.resume(co, ctx)
  if not ok then dwrc.log("vram: " .. tostring(req)) req = nil end
  if req and coroutine.status(co) ~= "dead" then
    ctx:set_reg("sp", frame)
    for k = 2, #req do ctx:set_reg(2 + k, req[k] & 0xFFFFFFFF) end
    ctx:set_reg("ra", at)
    ctx:set_pc(req[1])
    return true
  end
  co = nil
  for r = 1, 31 do ctx:set_reg(r, saved[r]) end
  return false
end

return M
