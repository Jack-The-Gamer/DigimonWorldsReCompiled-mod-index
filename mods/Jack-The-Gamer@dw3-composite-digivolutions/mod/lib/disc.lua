-- The game's files, as the mod changes them while it loads. Changes go to
-- the virtual disc (dwrc.disc); the player's image is never touched, and
-- nothing of the game's is shipped with the mod.
--
-- The game reads every file by number through the executable's file table
-- (FILE_SECTORS, FILE_SECTOR_COUNTS). A file that grows past its sectors is
-- appended after the end of the disc and its table entry rewritten; new
-- files get the numbers after the game's, which the four functions that
-- read the table are made to answer for (install_hooks).

local bin = require("lib.bin")
local R = require("lib.release")

local M = {}

local exe, exe_dirty = nil, false
local extra = {}                 -- number -> { lba, sectors } for the new files
local next_file = R.FILE_COUNT
local cache = {}                 -- number -> contents, as changed so far

local function exe_off(addr) return addr - R.EXE_LOAD + 0x800 end

function M.exe()
  if not exe then
    exe = dwrc.disc.read(R.EXE_LBA, (R.exe_size + 2047) // 2048):sub(1, R.exe_size)
    assert(exe:sub(1, 8) == "PS-X EXE", "the executable isn't where this release has it")
  end
  return exe
end

function M.exe_read(addr, n) return M.exe():sub(exe_off(addr) + 1, exe_off(addr) + n) end
function M.exe_read32(addr) return bin.u32(M.exe(), exe_off(addr)) end

function M.exe_write(addr, data)
  M.exe()
  exe = bin.put(exe, exe_off(addr), data)
  exe_dirty = true
end

-- Writes a word of the executable, after checking that it holds `expect`.
function M.exe_patch32(addr, expect, value)
  local v = M.exe_read32(addr)
  if v ~= expect then
    error(string.format("unexpected code at %08x: %08x, not %08x (another mod, or another release?)", addr, v, expect))
  end
  M.exe_write(addr, string.pack("<I4", value))
end

function M.file(n)
  if extra[n] then return extra[n].lba, extra[n].sectors end
  assert(n >= 0 and n < R.FILE_COUNT, "no file " .. n)
  local e = M.exe()
  return bin.s32(e, exe_off(R.FILE_SECTORS) + 4 * n), bin.u16(e, exe_off(R.FILE_SECTOR_COUNTS) + 2 * n)
end

local function set_file(n, lba, sectors)
  if n >= R.FILE_COUNT then
    extra[n] = { lba = lba, sectors = sectors }
  else
    M.exe_write(R.FILE_SECTORS + 4 * n, string.pack("<i4", lba))
    M.exe_write(R.FILE_SECTOR_COUNTS + 2 * n, string.pack("<I2", sectors))
  end
end

-- A file's bytes, whole sectors.
function M.read_file(n)
  if not cache[n] then
    local lba, count = M.file(n)
    cache[n] = dwrc.disc.read(lba, count)
  end
  return cache[n]
end

-- Gives file `n` new contents: in its place if they fit, else after the end
-- of the disc.
function M.replace_file(n, data)
  local lba, count = M.file(n)
  local need = math.max(1, (#data + 2047) // 2048)
  if need <= count then
    dwrc.disc.write(lba, data)
  else
    set_file(n, dwrc.disc.append(data), need)
  end
  cache[n] = bin.pad(data, 2048)
end

-- Adds a file; returns its number.
function M.add_file(data)
  local n = next_file
  next_file = next_file + 1
  set_file(n, dwrc.disc.append(data), math.max(1, (#data + 2047) // 2048))
  return n
end

function M.commit()
  if exe_dirty then
    dwrc.disc.write(R.EXE_LBA, exe)
    exe_dirty = false
  end
end

-- The file table's readers answer for the new files' numbers.
function M.install_hooks()
  local function answer(addr, field)
    dwrc.on_exec(addr, function(ctx)
      local f = extra[ctx:reg("a0")]
      if not f then return false end
      return ctx:ret(field and f[field] or 1)
    end)
  end
  answer(R.fileExists, nil)
  answer(R.getFileSectorCount, "sectors")
  answer(R.getFileSector, "lba")
  -- getFilePos(file, offset, pos) is CdIntToPos(sector + offset, pos).
  dwrc.on_exec(R.getFilePos, function(ctx)
    local f = extra[ctx:reg("a0")]
    if not f then return false end
    ctx:set_reg("a0", f.lba + ctx:reg("a1"))
    ctx:set_reg("a1", ctx:reg("a2"))
    ctx:set_pc(R.CdIntToPos)
    return true
  end)
end

return M
