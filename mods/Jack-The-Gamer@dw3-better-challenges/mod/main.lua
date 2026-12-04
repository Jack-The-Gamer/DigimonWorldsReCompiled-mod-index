-- DW3 Better Challenges: Square challenges a character to a card battle, X
-- (the talk button: Circle on the Japanese disc) to a Digimon battle.
--
-- How the game picks what a character does: each character of a field has a
-- list of talks, {conditions, actions, text} (12 bytes each), ended by
-- {0, 0, 0}. Talking to it runs the first talk whose conditions all hold (a
-- talk without conditions always does), shows its text and then runs its
-- actions. Conditions and actions are (code, value) pairs of halfwords
-- ending with 0xFFFF; code >> 8 & 0xFE is the kind: 0x00-0x40 flags, 0x60
-- story point, 0x70 special, 0x72 the party's strength, 0x80-0x8E items,
-- 0x92 cards; as actions, 0x74 starts a Digimon battle and 0x76/0x78 a card
-- battle (two decks). The tamers who do both pick by the party's strength:
-- too weak, they turn you down; middling, a card battle; strong, a Digimon
-- battle once (a "fought" flag set by that talk), then card battles again.
--
-- The mod lets the button choose instead. When you press Square or X at a
-- character whose talks can start a battle, and the talk the game picks
-- doesn't start the kind you asked for, the mod has the game pick again among
-- the talks that do, with some conditions counted as met:
--   1. the field's own "talked to" flags (flags 0x00-0x0F of group 0, cleared
--      on every new field) and the flags the talk's own actions set (a
--      Digimon battle's "fought" flag, so it can be fought again);
--   2. if no talk of that kind holds then, also the party's strength being
--      *under* a threshold (0x72 with value 0), which only sends a strong
--      party on from the first card battle to the Digimon battle or the
--      stronger deck.
-- The party's strength being *at least* a threshold always counts, as in the
-- original game: too weak, and the tamer turns you down; the Digimon battle
-- and the stronger deck need a strong party. So do items, story points,
-- cards, champions already beaten and a card battle's result still to be
-- told. If no talk of that kind qualifies, the game's own pick stands (X with
-- a party strong enough for a card battle but not for the Digimon battle:
-- the card battle, as in the original game).
--
--   Square, at a character with a card battle: that card battle.
--   X, at a character with both: the Digimon battle.
--   X, at a character with card battles only: the card battle.
--   Anything else: as before (Square does nothing at other characters).
--
-- The field overlay's code (at 0x8008xxxx-0x8009xxxx, the same on all three
-- discs but at other addresses), found by the patterns below:
--
-- CONTROL, the player's control: the pad's pressed buttons are in v0 at
--   `srl s0, v0, 13` (the talk button, logical bit 13; Square is bit 15).
--   Square alone also counts as the talk button here.
-- HIDDEN, the same function: `addu s0, v0, zero` after looking for a hidden
--   item ahead; zero for Square, which doesn't search.
-- TALK, the start of talking to the character ahead: `addu s0, v0, zero`
--   after finding it (v0 = its Actor; Actor +0x7C = its FieldActorEntry,
--   whose +4 is its talk list). Zero for Square when it has no card battle.
-- LOOP, the talk's choice (in the actor's update, s0 = the actor):
--     lui v0, 0x8005; addiu s4, v0, <FLAGS_00>   the flags and their checks
--     lw v0, 124(s0); li s3, 1; lw s1, 4(v0)      the talk list
--   next:
--     lw a0, 0(s1); beq a0, zero, done            no conditions: this one
--     lw v0, 8(s4); jalr v0                       checkConditions(a0)
--     beq v0, s3, done                            all hold: this one
--     j next; addiu s1, s1, 12
--   done:
--     lw v0, 4(s1); ...; sw v0, 252(s0)           the talk's actions
--   At `done` the mod looks at the game's pick (s1) and, if it isn't the
--   kind asked for, starts the loop again (step 1, then step 2 above); in
--   those passes, at the call (`lw v0, 8(s4)`) it notes which talk is
--   checked, after it (`beq v0, s3`) it fails every talk of the other kind,
--   and at `done` it keeps the new pick, or tries the next step, or puts back
--   the game's own pick once a pass ends at a talk of the other kind.
-- COND, in the executable's checkConditions: `jal checkCondition` with a0 =
--   code, a1 = value. During those passes the mod returns 1 at once from
--   checkCondition for the conditions it counts as met.
--
-- The game's FLAGS_00 (from LOOP) holds flag 0x11, "a card battle ended,
-- its result not told yet" (the mod leaves the character alone then, so its
-- result talk and any prize come as usual), and flag 0x12, "talk to the
-- character ahead" (set after a card battle; that talk is the game's own).

local CONTROL = "0060f809 3054000f 00028342 32100001 24040012"
local HIDDEN = "0c?????? 24050001 00408021 1600000e 02602021 0c?????? 27a50010"
local TALK = "0c?????? afb00010 00408021 12000053 00009021 8e03000c 24020001"
local LOOP = "3c028005 2454???? 8e02007c 24130001 8c510004 00000000 8e240000 00000000 10800009 00000000 8e820008 00000000 0040f809 00000000 10530003 00000000 08?????? 2631000c 8e220004 1640000c ae0200fc"
local COND = "26100002 96050000 0c?????? 26100002 10400006"
local FIELD_FROM, FIELD_TO = 0x80080000, 0x800c0000
local EXE_FROM, EXE_TO = 0x80010000, 0x80040000

local BIT_TALK, BIT_SQUARE = 0x2000, 0x8000
local FLAG_RESULT_PENDING = 0x11
local FLAG_TALK_AHEAD = 0x12

local frames = 0
local hooked = {}
local flags00 = nil           -- FLAGS_00, from LOOP
local press = nil             -- {f, talk, square}: this frame's buttons at CONTROL
local pending = nil           -- {f, actor, want}: a challenge on its way to LOOP
local pass2 = nil             -- {actor, want, pick, step}: a rerun of LOOP (step 1 or 2)
local checking = nil          -- set of condition codes counted as met, during one check
local under_ok = false        -- step 2: "strength under a threshold" counts as met too

local function in_ram(a) return a >= 0x80000000 and a < 0x80200000 end

local function flag00(ctx, id)
  return ctx:read8(flags00 + (id >> 3)) & (1 << (id & 7)) ~= 0
end

-- What a (code, value) action list starts: "battle", "card" or nil; and the
-- flag codes it sets.
local function actions_of(ctx, list)
  local kind, sets = nil, {}
  if list == 0 or not in_ram(list) then return nil, sets end
  for i = 0, 63 do
    local code = ctx:read16(list + i * 4)
    if code == 0xffff then break end
    local group = (code >> 8) & 0xfe
    if group == 0x74 then kind = "battle"
    elseif group == 0x76 or group == 0x78 then kind = kind or "card"
    elseif group <= 0x40 then sets[code] = true end
  end
  return kind, sets
end

-- Which kinds of battle a character's talks can start.
local function kinds_of(ctx, actor)
  local entry = ctx:read32(actor + 0x7c)
  if not in_ram(entry) then return {} end
  local talks = ctx:read32(entry + 4)
  local kinds = {}
  for i = 0, 63 do
    local t = talks + i * 12
    if not in_ram(t) then break end
    local cond, acts = ctx:read32(t), ctx:read32(t + 4)
    if cond ~= 0 and not in_ram(cond) then break end
    local kind = actions_of(ctx, acts)
    if kind then kinds[kind] = true end
    if cond == 0 then break end   -- the game never looks past it
  end
  return kinds
end

local function hook(at, words, fn)
  if hooked[at] then return end
  hooked[at] = true
  dwrc.on_exec(at, function(ctx)
    for i, w in ipairs(words) do
      if ctx:read32(at + (i - 1) * 4) ~= w then return false end   -- another overlay is here now
    end
    return fn(ctx) or false
  end)
end

local function setup_field(ctx, control, hidden, talk, loop)
  local lo = ctx:read32(loop + 4) & 0xffff
  if lo >= 0x8000 then lo = lo - 0x10000 end
  flags00 = 0x80050000 + lo

  hook(control + 8, { 0x00028342, 0x32100001 }, function(c)
    local v0 = c:reg("v0")
    press = { f = frames, talk = v0 & BIT_TALK ~= 0, square = v0 & BIT_SQUARE ~= 0 and v0 & BIT_TALK == 0 }
    if press.square then c:set_reg("v0", v0 | BIT_TALK) end
  end)

  hook(hidden + 8, { 0x00408021, 0x1600000e }, function(c)
    if press and press.f == frames and press.square then c:set_reg("v0", 0) end
  end)

  hook(talk + 8, { 0x00408021, 0x12000053 }, function(c)
    pending = nil
    if not press or press.f ~= frames or not (press.talk or press.square) then return end
    local actor = c:reg("v0")
    local square = press.square
    press = nil
    if actor == 0 or not in_ram(actor) then return end
    local kinds = kinds_of(c, actor)
    if square and not kinds.card then
      c:set_reg("v0", 0)      -- Square: nothing to do here
      return
    end
    if flag00(c, FLAG_TALK_AHEAD) or flag00(c, FLAG_RESULT_PENDING) then return end
    local want = nil
    if square then want = "card"
    elseif kinds.battle and kinds.card then want = "battle"
    elseif kinds.card then want = "card" end
    if want then pending = { f = frames, actor = actor, want = want } end
  end)

  local first = ctx:read32(loop)
  -- At the call: which talk is checked, and what counts as met for it.
  hook(loop + 40, { 0x8e820008, 0x00000000, 0x0040f809 }, function(c)
    checking = nil
    if not pass2 or pass2.actor ~= c:reg("s0") then return end
    local kind, sets = actions_of(c, c:read32(c:reg("s1") + 4))
    if kind == pass2.want then
      checking = sets
      under_ok = pass2.step == 2
    end
  end)
  -- After it: talks of the other kind don't qualify.
  hook(loop + 56, { 0x10530003 }, function(c)
    local was = checking
    checking = nil
    if not pass2 or pass2.actor ~= c:reg("s0") then return end
    if not was then c:set_reg("v0", 0) end
  end)
  -- The choice made.
  hook(loop + 72, { 0x8e220004, 0x1640000c, 0xae0200fc }, function(c)
    local actor, talk = c:reg("s0"), c:reg("s1")
    checking = nil
    if pass2 then
      local p = pass2
      pass2 = nil
      if p.actor == actor then
        if actions_of(c, c:read32(talk + 4)) == p.want then return end
        if p.step == 1 then
          p.step = 2
          pass2 = p
          c:set_pc(loop)
          return true
        end
        c:set_reg("s1", p.pick)
        return
      end
    end
    local p = pending
    pending = nil
    if not p or p.actor ~= actor or frames - p.f > 2 then return end
    if actions_of(c, c:read32(talk + 4)) == p.want then return end
    pass2 = { actor = actor, want = p.want, pick = talk, step = 1 }
    c:set_pc(loop)
    return true
  end)
  dwrc.log(string.format("DW3 Better Challenges: field code at %08x %08x %08x %08x, FLAGS_00 %08x", control, hidden, talk, loop, flags00))
end

local function setup_cond(ctx, at)
  local target = 0x80000000 | ((ctx:read32(at + 8) & 0x03ffffff) << 2)
  local words = { ctx:read32(target), ctx:read32(target + 4) }
  hook(target, words, function(c)
    if not checking then return end
    local code = c:reg("a0") & 0xffff
    local group = (code >> 8) & 0xfe
    local under = under_ok and group == 0x72 and c:reg("a1") & 0xffff == 0
    if under or (group == 0 and (code & 0x1ff) < 0x10) or checking[code] then
      return c:ret(1)
    end
  end)
  dwrc.log(string.format("DW3 Better Challenges: checkCondition at %08x", target))
end

local cond_done = false

dwrc.on_frame(function(ctx)
  frames = frames + 1
  if not cond_done and frames % 30 == 1 then
    local at = ctx:find(COND, EXE_FROM, EXE_TO)
    if at then setup_cond(ctx, at); cond_done = true end
  end
  if frames % 20 ~= 2 then return end
  local loop = ctx:find(LOOP, FIELD_FROM, FIELD_TO)
  while loop do
    if not hooked[loop + 72] then
      local control = ctx:find(CONTROL, FIELD_FROM, FIELD_TO)
      local hidden = ctx:find(HIDDEN, FIELD_FROM, FIELD_TO)
      local talk = ctx:find(TALK, FIELD_FROM, FIELD_TO)
      if control and hidden and talk then setup_field(ctx, control, hidden, talk, loop) end
    end
    loop = ctx:find(LOOP, loop + 4, FIELD_TO)
  end
end)

dwrc.on_state(function(ctx)
  press, pending, pass2, checking, under_ok = nil, nil, nil, nil, false
end)

dwrc.log("DW3 Better Challenges ready: Square for a card battle, the talk button for a Digimon battle")
