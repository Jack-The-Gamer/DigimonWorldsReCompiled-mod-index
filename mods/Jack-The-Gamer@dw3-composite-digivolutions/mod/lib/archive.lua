-- The game's archives (u32 offsets from the start, count = first / 4; an
-- offset of 0 is an absent entry) and its RLEN packing.

local bin = require("lib.bin")
local M = {}

function M.read(data)
  local count = bin.u32(data, 0) // 4
  local offs = {}
  for i = 0, count - 1 do offs[i] = bin.u32(data, 4 * i) end
  local list = {}
  for i = 0, count - 1 do
    local o = offs[i]
    if o == 0 then
      list[i + 1] = false
    else
      local e = #data
      for j = 0, count - 1 do
        if offs[j] > o and offs[j] < e then e = offs[j] end
      end
      list[i + 1] = data:sub(o + 1, e)
    end
  end
  return list
end

-- Entries (false = absent) -> archive bytes, entries 4-aligned.
function M.build(list)
  local offs, body, pos = {}, {}, 4 * #list
  for i, e in ipairs(list) do
    if e then
      offs[i] = string.pack("<I4", pos)
      local padded = bin.pad(e, 4)
      body[#body + 1] = padded
      pos = pos + #padded
    else
      offs[i] = string.pack("<I4", 0)
    end
  end
  return table.concat(offs) .. table.concat(body)
end

-- "RLEN", the unpacked size, then runs: 0x80|n and a byte (n copies), or n
-- and n bytes; 0 ends.
function M.rlen_unpack(e)
  local out, i = {}, 9
  while i <= #e do
    local c = e:byte(i)
    if c == 0 then break end
    if c & 0x80 ~= 0 then
      out[#out + 1] = string.rep(e:sub(i + 1, i + 1), c & 0x7F)
      i = i + 2
    else
      out[#out + 1] = e:sub(i + 1, i + c)
      i = i + 1 + c
    end
  end
  return table.concat(out)
end

function M.rlen_pack(data)
  local out = { "RLEN", string.pack("<I4", #data) }
  local from
  local function flush(upto)
    while from and from <= upto do
      local n = math.min(upto - from + 1, 127)
      out[#out + 1] = string.char(n) .. data:sub(from, from + n - 1)
      from = from + n
    end
    from = nil
  end
  local i, n = 1, #data
  while i <= n do
    local c, j = data:byte(i), i
    while j < n and j - i < 126 and data:byte(j + 1) == c do j = j + 1 end
    if j - i + 1 >= 3 then
      flush(i - 1)
      out[#out + 1] = string.char(0x80 | (j - i + 1), c)
      i = j + 1
    else
      from = from or i
      i = i + 1
    end
  end
  flush(n)
  out[#out + 1] = "\0"
  return table.concat(out)
end

return M
