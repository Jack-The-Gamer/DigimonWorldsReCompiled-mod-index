-- The game's text: font codes and text files. A string is bytes up to a 0:
-- 0x04-0xE9 are glyphs (0-9, A-Z, a-z, a few signs), 01 n an icon of the
-- font (spaces, punctuation, accented letters), 02 c ... a control code. A
-- text file is a u32 count, a u32 offset per string, then the strings. The
-- European disc has each file once per language (release.lua's langs).

local bin = require("lib.bin")
local disc = require("lib.disc")
local R = require("lib.release")

local M = {}

local CODES = {}
for i = 0, 9 do CODES[48 + i] = string.char(4 + i) end
for i = 0, 25 do
  CODES[65 + i] = string.char(0x0E + i)
  CODES[97 + i] = string.char(0x28 + i)
end
CODES[63], CODES[33] = "\xE6", "\xE7"
local ICONS = {
  [" "] = 0x01, [","] = 0x04, ["."] = 0x05, [":"] = 0x07, ["-"] = 0x1A, ["'"] = 0x13, ["("] = 0x15, [")"] = 0x16,
  ["Ä"] = 0x41, ["Ç"] = 0x44, ["Ö"] = 0x47, ["Ü"] = 0x49, ["ß"] = 0x4A, ["à"] = 0x4B, ["â"] = 0x4C, ["ä"] = 0x4E,
  ["ç"] = 0x4F, ["è"] = 0x50, ["é"] = 0x51, ["ê"] = 0x52, ["ë"] = 0x53, ["ì"] = 0x54, ["î"] = 0x55, ["ï"] = 0x56,
  ["ñ"] = 0x57, ["ò"] = 0x58, ["ô"] = 0x59, ["ö"] = 0x5B, ["ù"] = 0x5C, ["û"] = 0x5D, ["ü"] = 0x5E, ["á"] = 0x5F,
  ["í"] = 0x60, ["ó"] = 0x61, ["ú"] = 0x62, ["É"] = 0x69, ["À"] = 0x6D, ["È"] = 0x6E,
}
for ch, n in pairs(ICONS) do CODES[utf8.codepoint(ch)] = "\1" .. string.char(n) end

function M.encode(s)
  local out = {}
  for _, cp in utf8.codes(s) do
    out[#out + 1] = assert(CODES[cp], "no glyph for a character of: " .. s)
  end
  return table.concat(out)
end

-- The length of each control code 02 c, the 02 included.
local CODE_LEN = { [0] = 1, 2, 3, 2, 5, 3, 3, 2, 3, 2, 0 }

-- Where the string at byte `o` (from 0) ends: its 0, skipping the arguments
-- of icons and control codes (which may be 0).
local function string_end(data, o)
  while true do
    local c = data:byte(o + 1)
    if c == nil or c == 0 then return o end
    if c == 1 or c == 3 then
      o = o + 2
    elseif c == 2 then
      local n = CODE_LEN[data:byte(o + 2)] or 2
      o = o + (n > 0 and n or 2)
    else
      o = o + 1
    end
  end
end

local pending = {}      -- file number -> { [index] = raw }

-- Sets string `index` of a text in every language: `base` is the Japanese
-- copy's file number, `by_lang` the text by language (en for the others).
function M.set_all(base, index, by_lang)
  for _, l in ipairs(R.langs) do
    local file = base + l[2]
    pending[file] = pending[file] or {}
    pending[file][index] = M.encode(by_lang[l[1]] or by_lang.en)
  end
end

function M.commit()
  for file, changes in pairs(pending) do
    local data = disc.read_file(file)
    local n = bin.u32(data, 0)
    local list = {}
    for k = 0, n - 1 do
      local o = bin.u32(data, 4 + 4 * k)
      list[k] = data:sub(o + 1, string_end(data, o))
    end
    for k, v in pairs(changes) do
      list[k] = v
      if k >= n then n = k + 1 end
    end
    local offs, body, pos = {}, {}, 4 + 4 * n
    for k = 0, n - 1 do
      local s = (list[k] or "") .. "\0"
      offs[#offs + 1] = string.pack("<I4", pos)
      body[#body + 1] = s
      pos = pos + #s
    end
    disc.replace_file(file, string.pack("<I4", n) .. table.concat(offs) .. table.concat(body))
  end
  pending = {}
end

return M
