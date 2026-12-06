-- /bin/edit.lua: text editor (adapted from OpenOS edit). It cannot be interrupted.
-- Arrows, Home/End, PgUp/PgDn, Enter, Backspace, Delete, Tab
-- Ctrl+S save   Ctrl+W quit (twice if unsaved)   Ctrl+K cut line   Ctrl+U paste line
-- Ctrl+V paste (multi-line)   middle click paste at cursor   wheel scroll
local sys, args = ...
local gpu, W, H = sys.gpu, sys.W, sys.H
local path = sys.require("path")

sys.term.interruptible = false  -- Ctrl+C / Ctrl+Alt+C do nothing here, Ctrl+W is the editor's own quit

if not args[1] then say("usage: edit <file>") return end
local file = path.resolve(sys.cwd, args[1])
if sys.isDirectory(file) then say("edit: is a directory") return end

-- char-based substring (UTF-8 aware)
local function usub(s, i, j)
  local a = utf8.offset(s, i) or (#s + 1)
  local b = (utf8.offset(s, j + 1) or (#s + 1)) - 1
  return s:sub(a, b)
end
local function ulen(s) return utf8.len(s) or #s end

local buf = {}
local data = sys.readfile(file)
if data then
  for line in (data .. "\n"):gmatch("(.-)\n") do buf[#buf + 1] = line end
  if #buf > 1 and buf[#buf] == "" then buf[#buf] = nil end
else
  buf[1] = ""
end

local cx, cy = 1, 1
local scrollX, scrollY = 0, 0
local dirty, cutLine = false, nil
local quitWarned = false
local message = "Ctrl+S save  Ctrl+W quit  Ctrl+K cut  Ctrl+U paste"
local ROWS = H - 1

local function clampX()
  cx = math.min(cx, ulen(buf[cy]) + 1)
end

local function fixView()
  if cy - scrollY > ROWS then scrollY = cy - ROWS end
  if cy - scrollY < 1 then scrollY = cy - 1 end
  if cx - scrollX > W then scrollX = cx - W end
  if cx - scrollX < 1 then scrollX = cx - 1 end
end

local function drawAll()
  gpu.setBackground(0x000000)
  gpu.setForeground(0xFFFFFF)
  for r = 1, ROWS do
    local s = usub(buf[r + scrollY] or "", scrollX + 1, scrollX + W)
    gpu.set(1, r, s .. string.rep(" ", W - ulen(s)))
  end
  local left = " " .. file .. (dirty and " [+]" or "") .. "  " .. message
  local right = ("Ln %d Col %d "):format(cy, cx)
  local bar = left .. string.rep(" ", math.max(0, W - ulen(left) - ulen(right))) .. right
  bar = usub(bar, 1, W)
  gpu.setBackground(0xFFFFFF)
  gpu.setForeground(0x000000)
  gpu.set(1, H, bar .. string.rep(" ", W - ulen(bar)))
  gpu.setBackground(0x000000)
  gpu.setForeground(0xFFFFFF)
end

local function drawCursor()
  local sx, sy = cx - scrollX, cy - scrollY
  if sx < 1 or sx > W or sy < 1 or sy > ROWS then return end
  local ch = usub(buf[cy], cx, cx)
  if ch == "" then ch = " " end
  gpu.setBackground(0xFFFFFF)
  gpu.setForeground(0x000000)
  gpu.set(sx, sy, ch)
  gpu.setBackground(0x000000)
  gpu.setForeground(0xFFFFFF)
end

local function redraw()
  fixView()
  drawAll()
  drawCursor()
end

local function insertChar(c)
  local l = buf[cy]
  buf[cy] = usub(l, 1, cx - 1) .. c .. usub(l, cx, ulen(l))
  cx = cx + ulen(c)
  dirty = true
end

local function newline()
  local l = buf[cy]
  buf[cy] = usub(l, 1, cx - 1)
  table.insert(buf, cy + 1, usub(l, cx, ulen(l)))
  cy = cy + 1
  cx = 1
  dirty = true
end

local function backspace()
  if cx > 1 then
    local l = buf[cy]
    buf[cy] = usub(l, 1, cx - 2) .. usub(l, cx, ulen(l))
    cx = cx - 1
    dirty = true
  elseif cy > 1 then
    local prev = buf[cy - 1]
    cx = ulen(prev) + 1
    buf[cy - 1] = prev .. buf[cy]
    table.remove(buf, cy)
    cy = cy - 1
    dirty = true
  end
end

local function delete()
  local l = buf[cy]
  if cx <= ulen(l) then
    buf[cy] = usub(l, 1, cx - 1) .. usub(l, cx + 1, ulen(l))
    dirty = true
  elseif cy < #buf then
    buf[cy] = l .. buf[cy + 1]
    table.remove(buf, cy + 1)
    dirty = true
  end
end

local function moveLeft()
  if cx > 1 then
    cx = cx - 1
  elseif cy > 1 then
    cy = cy - 1
    cx = ulen(buf[cy]) + 1
  end
end

local function moveRight()
  if cx <= ulen(buf[cy]) then
    cx = cx + 1
  elseif cy < #buf then
    cy = cy + 1
    cx = 1
  end
end

local function moveVertical(d)
  cy = math.max(1, math.min(#buf, cy + d))
  clampX()
end

local function save()
  local ok, err = sys.writefile(file, table.concat(buf, "\n") .. "\n")
  if ok then
    dirty = false
    message = "saved"
  else
    message = "save failed: " .. tostring(err)
  end
end

local function cutRow()
  cutLine = buf[cy]
  sys.clipboard = cutLine
  if #buf > 1 then table.remove(buf, cy) else buf[1] = "" end
  cy = math.min(cy, #buf)
  cx = 1
  dirty = true
  message = "line cut"
end

local function pasteRow()
  if not cutLine then message = "nothing to paste" return end
  table.insert(buf, cy + 1, cutLine)
  cy = cy + 1
  cx = 1
  dirty = true
  message = "line pasted"
end

-- Inserts text at the cursor, splitting it into lines
local function pasteText(s)
  s = tostring(s):gsub("\r\n", "\n"):gsub("\r", "\n")
  local first = true
  for line in (s .. "\n"):gmatch("(.-)\n") do
    if not first then newline() end
    first = false
    if line ~= "" then insertChar(line) end
  end
  message = "pasted"
end

-- Returns false when the editor should exit
local function onKey(char, code)
  if char ~= 23 then quitWarned = false end

  if code == 200 then moveVertical(-1)
  elseif code == 208 then moveVertical(1)
  elseif code == 203 then moveLeft(); clampX()
  elseif code == 205 then moveRight()
  elseif code == 199 then cx = 1
  elseif code == 207 then cx = ulen(buf[cy]) + 1
  elseif code == 201 then moveVertical(-(ROWS - 1))
  elseif code == 209 then moveVertical(ROWS - 1)
  elseif code == 14 then backspace()
  elseif code == 211 then delete()
  elseif code == 28 or code == 156 then newline()
  elseif char == 19 then save()                           -- Ctrl+S
  elseif char == 23 then                                  -- Ctrl+W: the editor's own quit
    if dirty and not quitWarned then
      quitWarned = true
      message = "unsaved changes: press Ctrl+W again to quit"
    else
      return false
    end
  elseif char == 11 then cutRow()                         -- Ctrl+K
  elseif char == 21 then pasteRow()                       -- Ctrl+U
  elseif char == 9 then insertChar("  ")
  elseif char and char >= 32 then insertChar(utf8.char(char))
  end
  return true
end

redraw()
while true do
  local ev, a, b, c, d = coroutine.yield()
  if ev == "key_down" then
    if onKey(b, c) == false then break end
  elseif ev == "clipboard" then                           -- Ctrl+V
    sys.clipboard = b
    pasteText(b)
  elseif ev == "touch" and d == 2 then                    -- middle click: paste at click
    local x, y = b, c
    if y <= ROWS then
      cy = math.max(1, math.min(#buf, y + scrollY))
      cx = math.min(x + scrollX, ulen(buf[cy]) + 1)
    end
    pasteText(sys.clipboard or "")
  elseif ev == "scroll" then                              -- wheel
    moveVertical(-d * 3)
  end
  redraw()
end

sys.term.clear()
