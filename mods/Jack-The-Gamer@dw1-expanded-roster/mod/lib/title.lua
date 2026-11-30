-- The stadium's title pictures for the new cups (lib/cups.lua), drawn here: a
-- 256 x 128, 8-bit TIM like the game's own (STDDAT\GRADE\*.TIM: CLUT at
-- (0, 486), pixels at (384, 0)), block letters with a gradient, a bevel and
-- an outline.

local M = {}

local FONT = {
  A = "01110100011000111111100011000110001", B = "11110100011000111110100011000111110",
  C = "01110100011000010000100001000101110", D = "11110100011000110001100011000111110",
  E = "11111100001000011110100001000011111", F = "11111100001000011110100001000010000",
  G = "01110100011000010111100011000101111", H = "10001100011000111111100011000110001",
  I = "01110001000010000100001000010001110", J = "00111000100001000010000101001001100",
  K = "10001100101010011000101001001010001", L = "10000100001000010000100001000011111",
  M = "10001110111010110101100011000110001", N = "10001110011010110011100011000110001",
  O = "01110100011000110001100011000101110", P = "11110100011000111110100001000010000",
  Q = "01110100011000110001101011001001101", R = "11110100011000111110101001001010001",
  S = "01111100001000001110000010000111110", T = "11111001000010000100001000010000100",
  U = "10001100011000110001100011000101110", V = "10001100011000110001100010101000100",
  W = "10001100011000110101101011101110001", X = "10001100010101000100010101000110001",
  Y = "10001100010101000100001000010000100", Z = "11111000010001000100010001000011111",
  ["!"] = "00100001000010000100001000000000100",
}
local W, H = 256, 128

-- Colour indices: 0 transparent, 1 the outline, 2.. the gradients (32 steps
-- each: the theme's colour, then white for the small print).
local function rgb(r, g, b) return (r >> 3) | (g >> 3) << 5 | (b >> 3) << 10 end

-- top, name, small: the three lines; colour = {r, g, b}
function M.tim(top, name, small, colour)
  local px = {}
  local function put(x, y, c) if x >= 0 and x < W and y >= 0 and y < H then px[y * W + x] = c end end
  local function at(x, y) return px[y * W + x] or 0 end
  local function line(s, y0, zx, zy, base, slant)
    local width = #s * 6 * zx - zx
    local x0 = (W - width) // 2
    for i = 1, #s do
      local g = FONT[s:sub(i, i)]
      if g then
        for r = 0, 6 do
          for c = 0, 4 do
            if g:byte(r * 5 + c + 1) == 49 then
              for yy = 0, zy - 1 do
                for xx = 0, zx - 1 do
                  local y = y0 + r * zy + yy
                  local shade = (r * zy + yy) * 27 // (7 * zy)
                  -- a bevel: lighter above and to the left of an empty neighbour
                  if yy == 0 and (r == 0 or g:byte((r - 1) * 5 + c + 1) ~= 49) then shade = 0 end
                  if yy == zy - 1 and (r == 6 or g:byte((r + 1) * 5 + c + 1) ~= 49) then shade = 31 end
                  put(x0 + (i - 1) * 6 * zx + c * zx + xx + (slant and (7 * zy - r * zy - yy) // 6 or 0), y, base + shade)
                end
              end
            end
          end
        end
      end
    end
  end
  local zn = math.min(6, (W - 12) // (#name * 6))
  line(top, 8, 5, 4, 2, true)
  line(name, 50, zn, 6, 2, true)
  line(small, 110, math.max(1, math.min(2, (W - 8) // (#small * 6))), 1, 34, false)
  -- the outline, two pixels around every letter
  local edge = {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if at(x, y) == 0 then
        local near = false
        for dy = -2, 2 do
          for dx = -2, 2 do
            if not near and dx * dx + dy * dy <= 5 and x + dx >= 0 and x + dx < W and y + dy >= 0 and y + dy < H and at(x + dx, y + dy) > 1 then near = true end
          end
        end
        if near then edge[#edge + 1] = y * W + x end
      end
    end
  end
  for _, e in ipairs(edge) do px[e] = 1 end
  local clut = { [0] = 0, [1] = rgb(16, 16, 24) | 0x8000 }
  for k = 0, 31 do
    local t = k / 31
    local function mix(c) -- white, the colour, a dark shade of it
      if t < .35 then return math.floor(255 + (c - 255) * (t / .35)) end
      return math.floor(c * (1 - .65 * (t - .35) / .65))
    end
    clut[2 + k] = rgb(mix(colour[1]), mix(colour[2]), mix(colour[3]))
    if clut[2 + k] == 0 then clut[2 + k] = 1 end
    local v = math.floor(250 - 70 * t)
    clut[34 + k] = rgb(v, v, v)
  end
  local c = {}
  for k = 0, 255 do c[#c + 1] = string.pack("<I2", clut[k] or 0) end
  local rows = {}
  for y = 0, H - 1 do
    local row = {}
    for x = 0, W - 1 do row[#row + 1] = string.char(at(x, y)) end
    rows[#rows + 1] = table.concat(row)
  end
  return string.pack("<I4I4I4i2i2i2i2", 0x10, 9, 12 + 512, 0, 486, 256, 1) .. table.concat(c)
    .. string.pack("<I4i2i2i2i2", 12 + W * H, 384, 0, 128, 128) .. table.concat(rows)
end

return M
