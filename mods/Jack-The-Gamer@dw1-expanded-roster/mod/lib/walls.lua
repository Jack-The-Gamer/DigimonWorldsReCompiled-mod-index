-- Big Digimon and walls. A Digimon's radius (DigimonPara) is also what the
-- game tests against walls (checkMapCollisionX/Z: the tiles at its position
-- plus and minus the radius) and, in a battle, against the battle's edges
-- (entityCheckCombatArea). The partner walks through walls on the field, so a
-- battle could start with a big one's edges inside walls on every side: it
-- couldn't move at all, and contact techniques, which walk up to the enemy
-- and never give up, never came (Armageddemon, 280, on Freezeland's ice
-- floes; the game's own MetalGreymon is 280 too). For these tests no Digimon
-- counts as wider than the tamer now, so it can go wherever he can. Reach,
-- hits and bodies in each other's way keep the real radius, and the Arena and
-- Vs mode (GAME_STATE 4 and up) are left alone. DW1 Wild Randomizer does the
-- same at the same spots, which changes nothing more.

local R = require("lib.release")

local M = {}

M.WIDEST = 100 -- the tamer's radius

-- Each spot ({ address, the instruction there, the register holding the
-- radius }) is after the radius was read and before anything used it.
function M.install()
  local W = R.walls
  for _, spot in ipairs(W.spots) do
    local at, word, reg = spot[1], spot[2], spot[3]
    dwrc.on_exec(at, function(ctx)
      local radius = ctx:reg(reg)
      if radius > M.WIDEST and radius < 0x8000 and ctx:read8(W.game_state) < 4 and ctx:read32(at) == word then ctx:set_reg(reg, M.WIDEST) end
      return false
    end)
  end
end

return M
