-- DW3 Composite Digivolutions: Deltamon, Kimeramon and Machinedramon, which
-- the game only has as enemies, as forms every partner can learn:
--   ExVeemon 30 and a Dark tolerance of 200 -> Deltamon
--   Deltamon 50 -> Kimeramon
--   Kimeramon 99 -> Machinedramon
--
-- Made for Digimon World 2003 (SLES-03936) and Digimon World 3 (USA,
-- SLUS-01436), with addresses from ReGame-Labs/dw3_decomp. The mod ships
-- only code: the models, motions, stats, techniques and pictures are the
-- game's own, read from the player's disc while the mod loads and put on the
-- virtual disc (dwrc.disc) where the game looks for them.

local disc = require("lib.disc")
local entries = require("lib.entries")
local fighters = require("lib.fighters")
local forms = require("lib.forms")
local lab = require("lib.lab")
local text = require("lib.text")

-- Kimeramon's magic script was made for one technique (Dark Elemental):
-- that technique's effect and stage, which the others' replace.
forms.LIST[2].magic = { 63, 52 }

forms.build()
for _, f in ipairs(forms.LIST) do fighters.add(f) end
fighters.commit()
lab.build()
entries.build()
text.commit()
disc.commit()

disc.install_hooks()
entries.install()
lab.install()
dwrc.log("DW3 Composite Digivolutions: loaded")
