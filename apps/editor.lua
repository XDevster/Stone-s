-- /apps/editor.lua: text editor window. Ctrl+S saves. Mouse click moves the cursor.
-- Opened from Files (click a file) or from the menu (/untitled.txt)
local sys = ...

local function ulen(s) return utf8.len(s) or #s end
local function usub(s, i, j)
  local a = utf8.offset(s, i) or (#s + 1)
  local b = (utf8.offset(s, j + 1) or (#s + 1)) - 1
  return s:sub(a, b)
end

local function readDoc(st)
  st.lines = {}
  local data = sys.readfile(st.file)
  if data then
    for line in (data .. "\n"):gmatch("(.-)\n") do st.lines[#st.lines + 1] = line end
    if #st.lines > 1 and st.lines[#st.lines] == "" then st.lines[#st.lines] = nil end
  end
  if #st.lines == 0 then st.lines[1] = "" end
end

local function clampX(st)
  st.cx = math.min(st.cx, ulen(st.lines[st.cy]) + 1)
end

local function insert(st, c)
  local l = st.lines[st.cy]
  st.lines[st.cy] = usub(l, 1, st.cx - 1) .. c .. usub(l, st.cx, ulen(l))
  st.cx = st.cx + ulen(c)
  st.dirty = true
end

local function enter(st)
  local l = st.lines[st.cy]
  st.lines[st.cy] = usub(l, 1, st.cx - 1)
  table.insert(st.lines, st.cy + 1, usub(l, st.cx, ulen(l)))
  st.cy, st.cx = st.cy + 1, 1
  st.dirty = true
end

local function backspace(st)
  local l = st.lines[st.cy]
  if st.cx > 1 then
    st.lines[st.cy] = usub(l, 1, st.cx - 2) .. usub(l, st.cx, ulen(l))
    st.cx = st.cx - 1
    st.dirty = true
  elseif st.cy > 1 then
    local prev = st.lines[st.cy - 1]
    st.cx = ulen(prev) + 1
    st.lines[st.cy - 1] = prev .. l
    table.remove(st.lines, st.cy)
    st.cy = st.cy - 1
    st.dirty = true
  end
end

local function delete(st)
  local l = st.lines[st.cy]
  if st.cx <= ulen(l) then
    st.lines[st.cy] = usub(l, 1, st.cx - 1) .. usub(l, st.cx + 1, ulen(l))
    st.dirty = true
  elseif st.cy < #st.lines then
    st.lines[st.cy] = l .. st.lines[st.cy + 1]
    table.remove(st.lines, st.cy + 1)
    st.dirty = true
  end
end

local function save(st)
  local ok, err = sys.writefile(st.file, table.concat(st.lines, "\n") .. "\n")
  if ok then
    st.dirty, st.msg = false, "saved"
  else
    st.msg = "save failed: " .. tostring(err)
  end
end

local function fixView(win, st)
  local rows, cols = win.h - 1, win.w
  if st.cy - st.sy > rows then st.sy = st.cy - rows end
  if st.cy - st.sy < 1 then st.sy = st.cy - 1 end
  if st.cx - st.sx > cols then st.sx = st.cx - cols end
  if st.cx - st.sx < 1 then st.sx = st.cx - 1 end
end

return {
  title = "Editor",
  w = 56, h = 18,
  noclear = true,   -- draw() paints every cell, so the window never flickers
  init = function(win, file)
    local st = win.state
    st.file = file or "/untitled.txt"
    st.cx, st.cy, st.sx, st.sy = 1, 1, 0, 0
    st.dirty, st.msg = false, "Ctrl+S saves"
    readDoc(st)
    win.title = "Edit " .. (st.file:match("([^/]+)$") or st.file)
  end,
  draw = function(win)
    local st = win.state
    fixView(win, st)
    local rows, cols = win.h - 1, win.w
    for r = 1, rows do
      local s = usub(st.lines[r + st.sy] or "", st.sx + 1, st.sx + cols)
      win:set(1, r, s .. string.rep(" ", cols - ulen(s)))
    end
    local bar = " " .. st.msg .. (st.dirty and " [+]" or "") .. "  Ln " .. st.cy .. " Col " .. st.cx
    win:set(1, win.h, bar .. string.rep(" ", math.max(0, cols - ulen(bar))), 0xFFFFFF, 0x555555)
    local sx, sy = st.cx - st.sx, st.cy - st.sy
    if sx >= 1 and sx <= cols and sy >= 1 and sy <= rows then
      local ch = usub(st.lines[st.cy], st.cx, st.cx)
      if ch == "" then ch = " " end
      win:set(sx, sy, ch, 0xEFEFEF, 0x000000)
    end
  end,
  key = function(win, char, code)
    local st = win.state
    local rows = win.h - 1
    if code == 200 then st.cy = math.max(1, st.cy - 1); clampX(st)
    elseif code == 208 then st.cy = math.min(#st.lines, st.cy + 1); clampX(st)
    elseif code == 203 then
      if st.cx > 1 then st.cx = st.cx - 1
      elseif st.cy > 1 then st.cy = st.cy - 1; st.cx = ulen(st.lines[st.cy]) + 1 end
    elseif code == 205 then
      if st.cx <= ulen(st.lines[st.cy]) then st.cx = st.cx + 1
      elseif st.cy < #st.lines then st.cy = st.cy + 1; st.cx = 1 end
    elseif code == 199 then st.cx = 1
    elseif code == 207 then st.cx = ulen(st.lines[st.cy]) + 1
    elseif code == 201 then st.cy = math.max(1, st.cy - rows); clampX(st)
    elseif code == 209 then st.cy = math.min(#st.lines, st.cy + rows); clampX(st)
    elseif code == 14 then backspace(st)
    elseif code == 211 then delete(st)
    elseif code == 28 or code == 156 then enter(st)
    elseif char == 19 then save(st)                       -- Ctrl+S
    elseif char == 9 then insert(st, "  ")
    elseif char and char >= 32 then insert(st, utf8.char(char))
    else return false end
    return true
  end,
  click = function(win, x, y)
    local st = win.state
    if y > win.h - 1 then return false end
    st.cy = math.max(1, math.min(#st.lines, y + st.sy))
    st.cx = math.min(x + st.sx, ulen(st.lines[st.cy]) + 1)
    return true
  end,
  scroll = function(win, x, y, dir)
    local st = win.state
    st.cy = math.max(1, math.min(#st.lines, st.cy - dir * 3))
    clampX(st)
    return true
  end,
  paste = function(win, text)
    local st = win.state
    text = tostring(text):gsub("\r\n", "\n"):gsub("\r", "\n")
    local first = true
    for line in (text .. "\n"):gmatch("(.-)\n") do
      if not first then enter(st) end
      first = false
      if line ~= "" then insert(st, line) end
    end
    return true
  end,
}
