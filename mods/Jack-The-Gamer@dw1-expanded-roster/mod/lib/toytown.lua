-- Toy Town's mansion for ToyAgumon, WaruMonzaemon and Ex-Tyrannomon as well as
-- Monzaemon. The mansion's door (map 147, script 141 section 81) opens with
-- trigger 349, which only the toy on map 146 sets (script 140 section 5, at
-- 0x910: STORE_DIGIMON_TYPE 103; IF pstat[103] == 14 and !trigger 349): it
-- tells a partner Monzaemon about WaruMonzaemon and unlocks the door. Its lines
-- take the partner for Toy Town's own Monzaemon, so the new ones get the same
-- scene with lines of their own: section 5 is answered with a JUMP_TO_FILE to
-- it while the game would come to that test (349, 350 and 270 clear: the
-- game's section looks at 270 first, and at 349 before the type).

local R = require("lib.release")
local script = require("lib.script")

local M = {}

local TOY, PLAYER = 5, 253          -- the toy is the map's slot 0
local MAP, SCRIPT, SECTION = 146, 140, 5
local UNLOCKED = 349                -- the door's trigger (350: WaruMonzaemon beaten, 270: the toys freed)

-- name -> the toy's greeting, what the tamer says to it, why this one can beat him
M.LINES = {
  ["ToyAgumon"] = { "Oh! A ToyAgumon who|can still move!", "Huh? What do you mean?",
    "He's never afraid of us toys,|so a ToyAgumon like you|could get right up to him!" },
  ["WaruMonzaemon"] = { "Eek! WaruMonzaemon!||...Huh? You're not him?", "Don't worry, he's with me.",
    "It takes a WaruMonzaemon|to beat a WaruMonzaemon!" },
  ["Ex-Tyrannomon"] = { "Wow! What a big,|strong Ex-Tyrannomon!", "What's wrong?",
    "With claws like those,|you could beat anybody!|Even him!" },
}

local function trigger(ctx, t)
  return ctx:read8(ctx:read32(R.trigger_base_ptr) + 245 + t // 8) & (1 << (t % 8)) ~= 0
end

-- by_name: name -> type of the Digimon this mod built; lba: the script file's first sector
function M.install(by_name, lba)
  local s, sections = script.new(), {}
  local n = 0
  for name, l in pairs(M.LINES) do
    local t = by_name[name]
    if t then
      n = n + 1
      sections[t] = n
      s:section(n)
      s:look(TOY, PLAYER):look(PLAYER, TOY):delay(5)
      s:on(UNLOCKED)
      s:say(TOY, l[1]):say(PLAYER, l[2])
      s:say(TOY, "A bad guy called WaruMonzaemon|kidnapped my friends.")
      s:say(TOY, l[3])
      s:animation(PLAYER, 25):delay(15)
      s:say(PLAYER, "Hmm, then we got to find that|bad guy. Where is he?")
      s:animation(PLAYER, 0)
      s:say(TOY, "He's next door. I'll unlock|the seal at the door.||So please go and see|what you can do.")
      s:say(PLAYER, "I see. Alright,|I'll help you!")
      s:done()
    end
  end
  if n == 0 then return end
  local id = script.add(lba, s)
  local stub = script.stub(8)
  script.on_section(function(ctx, which, section)
    if which ~= SCRIPT or section ~= SECTION or ctx:read16(R.script.current_screen) ~= MAP then return nil end
    if trigger(ctx, UNLOCKED) or trigger(ctx, 350) or trigger(ctx, 270) then return nil end
    local partner = ctx:read32(R.entity_table + 4)
    local k = partner ~= 0 and sections[ctx:read32(partner)]
    if not k then return nil end
    ctx:write_bytes(stub, string.pack("<I1I1I2I2", 0x17, 0, id, k))
    return stub
  end)
end

return M
