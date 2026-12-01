-- DW1 Continuous Music: the music plays on between screens with the same track.
--
-- How the game does it (dw_decomp's names; addresses in RELEASES below).
-- Entering a screen runs its section of MAPHEAD.SCN, which starts with
--   SET_SCRIPT script, map     resetBGM: stops the music, then loads the map
--   SET_PSTAT 245, mode        how the track is picked (0 by the clock,
--                              1 the first one, 2-10 a fixed font and track)
--   SET_BGM font               playBGM: stops the music (again), then plays
-- so the music starts over on every screen, whatever was playing. playMusic
-- itself would leave a track alone that is already playing, but stopBGM has
-- always just forgotten it.
--
-- The mod reads ahead in the script at SET_SCRIPT, the way the game will run
-- it. When the screen's track is the one playing, the call to resetBGM is left
-- out (only its "no music chosen" mark is made), and SET_BGM's playBGM marks
-- the track as chosen without stopping or starting anything. The sequence and
-- its samples have places of their own in RAM and sound RAM, and the player
-- runs on an interrupt, so it plays on while the map loads. When the track is
-- another one, or the script can't be read ahead, the game runs as shipped.
--
-- Nothing is remembered between the two hooks (both look at what is playing),
-- so save states and resets need no care.

local RELEASES = {
  ["SLUS-01032"] = {
    reset_call = 0x801028e8, reset_word = 0x0c04193c, -- `jal resetBGM` in SET_SCRIPT
    stop_call = 0x80106ac8, stop_word = 0x0c0319e1,   -- `jal stopBGM` in playBGM
    play_done = 0x80106ae0,                           -- after playBGM's playMusic
    set_bgm = 0x80103dfc,                             -- where SET_BGM's playBGM returns to
    seq_access = 0x80134d94, seq_font = 0x80134d96, seq_track = 0x80134d98, seq_buffer = 0x80148574,
    active_font = 0x80135006, state = 0x80134fb8, script = 0x80134fd8, pointer = 0x80134fdc, hour = 0x80134ebc,
  },
  ["SLES-02914"] = {
    reset_call = 0x800e9a10, reset_word = 0x0c03b8d1,
    stop_call = 0x800eec84, stop_word = 0x0c033af8,
    play_done = 0x800eec9c,
    set_bgm = 0x800eb3c0,
    seq_access = 0x8013be66, seq_font = 0x8013be64, seq_track = 0x8013be68, seq_buffer = 0x8014fb3c,
    active_font = 0x8013bf6b, state = 0x8013bf28, script = 0x8013bf58, pointer = 0x8013bf54, hour = 0x8013c08a,
  },
  ["SLPS-01797"] = { -- Rev 1
    reset_call = 0x800eca2c, reset_word = 0x0c03c4dc,
    stop_call = 0x800f1cb0, stop_word = 0x0c034118,
    play_done = 0x800f1cc8,
    set_bgm = 0x800ee3ec,
    seq_access = 0x8013ea88, seq_font = 0x8013ea8a, seq_track = 0x8013ea8c, seq_buffer = 0x80152860,
    active_font = 0x8013eb92, state = 0x8013eb44, script = 0x8013eb64, pointer = 0x8013eb68, hour = 0x8013ecb8,
  },
}
local R = RELEASES[dwrc.serial]
if not R then return end

local TRIGGERS, PSTATS = 245, 345 -- in ScriptState
local MODE = 245                  -- the pstat SET_BGM picks the track by
-- handleMusicOverride: font and track by mode.
local FIXED = {
  [2] = { 6, 2 }, [3] = { 11, 2 }, [4] = { 15, 2 }, [5] = { 21, 0 }, [6] = { 21, 1 },
  [7] = { 26, 0 }, [8] = { 26, 1 }, [9] = { 27, 0 }, [10] = { 27, 1 },
}
local PLAYED_ONCE = 0x1d -- fonts from here on hold jingles that end, and battle music
local RAM_END = 0x80200000

local function in_ram(addr) return addr >= 0x80000000 and addr < RAM_END end

-- What SET_BGM `font` plays in `mode`.
local function track_for(ctx, font, mode)
  if font == 0xff then return nil end
  if FIXED[mode] then return FIXED[mode][1], FIXED[mode][2] end
  if mode ~= 0 then return font, 0 end
  local hour = ctx:read_s16(R.hour)
  return font, (hour >= 6 and hour < 21) and 0 or 1
end

local COMPARE = {
  [0] = function(a, b) return a == b end,
  [1] = function(a, b) return a ~= b end,
  [2] = function(a, b) return a >= b end,
  [3] = function(a, b) return a <= b end,
  [4] = function(a, b) return a > b end,
  [5] = function(a, b) return a < b end,
}

-- An IF at `p` (after its two bytes), with the pstats in `set` changed by now:
-- where the script goes on, or nil for a condition this doesn't read.
local function run_if(ctx, p, state, script, set)
  local result = false
  for _ = 1, 64 do
    local op = ctx:read8(p)
    p = p + 2
    if op == 0x19 then return p end
    local kind, cond = op & 0x38, nil
    if kind == 0x10 or kind == 0x18 then -- go there if true / if false
      if result == (kind == 0x10) then return script + ctx:read16(p) end
    else
      if kind == 0 then -- an event flag
        local id = ctx:read16(p)
        local bit = (ctx:read8(state + TRIGGERS + id // 8) >> (id % 8)) & 1
        cond = (bit == 1) == ((op & 7) == 0)
      elseif kind == 8 and COMPARE[op & 7] then -- a pstat against a number
        local id = ctx:read8(p)
        cond = COMPARE[op & 7](set[id] or ctx:read8(state + PSTATS + id), ctx:read8(p + 1))
      else
        return nil
      end
      if (op & 0x80) ~= 0 then
        result = result and cond
      elseif (op & 0x40) ~= 0 then
        result = result or cond
      else
        result = cond
      end
    end
    p = p + 2
  end
  return nil
end

-- Reads the script on from SCRIPT_POINTER, without running it, for as long as
-- it is only about music: the font and track its last SET_BGM there picks.
local function read_ahead(ctx)
  local state, script, p = ctx:read32(R.state), ctx:read32(R.script), ctx:read32(R.pointer)
  if not (in_ram(state) and in_ram(script)) then return nil end
  local set, font, track = {}, nil, nil
  for _ = 1, 32 do
    if not p or not in_ram(p) or p + 8 > RAM_END then break end
    local op = ctx:read8(p)
    if op == 0x1e then -- SET_PSTAT
      set[ctx:read8(p + 2)] = ctx:read8(p + 3)
      p = p + 4
    elseif op == 0x5d then -- SET_BGM
      font, track = track_for(ctx, ctx:read8(p + 1), set[MODE] or ctx:read8(state + PSTATS + MODE))
      p = p + 2
    elseif op == 0x16 then -- JUMP_TO
      p = script + ctx:read16(p + 2)
    elseif op == 0x19 then -- IF
      p = run_if(ctx, p + 2, state, script, set)
    else
      break
    end
  end
  return font, track
end

-- Whether `font`, `track` is what is playing now.
local function is_playing(ctx, font, track)
  if not font or font == 0 or font >= PLAYED_ONCE then return false end
  local playing = ctx:read_s16(R.seq_track)
  if ctx:read_s16(R.seq_access) == -1 or playing < 0 or ctx:read_s16(R.seq_font) ~= font then return false end
  -- SEQ_BUFFER starts with a table of offsets, one per track of the font. For
  -- a track it doesn't have (a night one, mostly), seqOpen plays the first.
  if track >= ctx:read32(R.seq_buffer) >> 2 then track = 0 end
  return track == playing
end

dwrc.on_exec(R.reset_call, function(ctx)
  if ctx:read32(R.reset_call) ~= R.reset_word or ctx:read32(R.stop_call) ~= R.stop_word then return false end
  if not is_playing(ctx, read_ahead(ctx)) then return false end
  ctx:write8(R.active_font, 0xff)
  ctx:set_pc(R.reset_call + 8)
  return true
end)

dwrc.on_exec(R.stop_call, function(ctx)
  if ctx:read32(R.stop_call) ~= R.stop_word then return false end
  local sp = ctx:reg("sp")
  -- The jukebox and the end of a battle call playBGM too: they do as they did.
  if ctx:read32(sp + 16) ~= R.set_bgm then return false end
  -- A screen may pick a track and, right after, another: the last one counts.
  local font, track = read_ahead(ctx)
  if not font then font, track = ctx:read8(sp + 30), ctx:read8(sp + 31) end
  if not is_playing(ctx, font, track) then return false end
  ctx:set_pc(R.play_done)
  return true
end)
