-- Veemon at a table in File City's restaurant (maps 214 and 215, before and
-- after Giromon's jukebox): it has heard where the strong ones are today,
-- and on the two days after (lib/fightlist.lua's `place` and `hint`).
-- It's placed the way the optional fights' challengers are (lib/fights.lua).

local script = require("lib.script")

local M = {}

local ME, PLAYER = 40, 253
local DATE = 105                    -- the game's scripts' own PStats for STORE_DATE (106: the day, from 0)

-- On a stool (Y: its height), facing the table.
M.POS, M.Y, M.ROT = { 720, -755 }, -55, 2048

function M.prepare(me, list, lba)
  local s = script.new()
  s:section(1)
  s:look(ME, PLAYER):look(PLAYER, ME):delay(5)
  s:say(ME, "Psst! Wanna hear where the|strong ones hang out?||They carry rare stuff, and|things to digivolve with!")
  -- (a menu shows three lines)
  s:label("menu"):menu(PLAYER, { { "Today", "q0" }, { "The days after", "q1" }, { "Never mind", "bye" } }, "bye")
  s:label("bye"):say(ME, "Come back any time!"):turn(ME, M.ROT):delay(20):done()
  for ahead = 0, 1 do
    s:label("q" .. ahead):date(DATE)
    local targets = {}
    for day = 0, 29 do targets[#targets + 1] = ahead == 0 and "only" .. day or "after" .. day end
    s:switch(DATE + 1, targets)
  end
  local function tips(day)
    local any = false
    for _, f in ipairs(list) do
      for _, d in ipairs(f.days) do
        if d == day + 1 then
          s:show(f.place .. ":|" .. f.hint .. "...")
          any = true
        end
      end
    end
    if not any then s:show("Nobody at all, I hear.") end
    s:ret()
  end
  for day = 0, 29 do
    s:label("only" .. day):owner(ME):call("day" .. day):jump("menu")
    s:label("after" .. day):say(ME, "Tomorrow..."):call("day" .. (day + 1) % 30)
    s:say(ME, "And the day after that..."):call("day" .. (day + 2) % 30):jump("menu")
    s:label("day" .. day)
    tips(day)
  end
  local id = script.add(lba, s)
  local out = {}
  for _, map in ipairs({ 214, 215 }) do
    out[#out + 1] = { name = "Veemon", type = me.type, file = me.file, size = me.size, moves = me.moves, map = map, pos = M.POS, y = M.Y, rot = M.ROT, margin = 6 * 1024, script = id, section = 1 }
  end
  return out
end

return M
