-- /bin/x.lua: stone's windowing system (a small X). Needs a tier 2+ screen and a mouse.
-- Menu button opens apps from /apps. Drag a window by its title bar. [x] closes it.
-- Menu > Exit X / Reboot / Shutdown, or Ctrl+C quits.
-- Only the parts of the screen that changed are redrawn, so there is no flicker.
local sys = ...
local gpu, W, H = sys.gpu, sys.W, sys.H

local C = {
  desktop = 0x2D4A6B, bar = 0x1B1B1B, barText = 0xFFFFFF, button = 0x444444,
  title = 0x555555, titleFocus = 0x2A6BD1, titleText = 0xFFFFFF, close = 0xC83232,
  body = 0xEFEFEF, bodyText = 0x000000, menu = 0x333333, hilite = 0x2A6BD1,
}

-- UTF-8 aware helpers
local function ulen(s) return utf8.len(s) or #s end
local function usub(s, i, j)
  local a = utf8.offset(s, i) or (#s + 1)
  local b = (utf8.offset(s, j + 1) or (#s + 1)) - 1
  return s:sub(a, b)
end
local function cut(s, n) return usub(s, 1, math.max(0, n)) end

-- ---------- state ----------
local clipR = nil            -- when set, drawing is limited to this rectangle
local wins = {}              -- back to front, the last one has focus
local apps = {}              -- entries found in /apps
local menuOpen, menu = false, nil
local dragging, notice = nil, nil
local nextX, nextY = 4, 2

-- ---------- clipped drawing ----------
local function gset(x, y, s)
  if not clipR then gpu.set(x, y, s) return end
  if y < clipR.y1 or y > clipR.y2 then return end
  local x2 = x + ulen(s) - 1
  if x2 < clipR.x1 or x > clipR.x2 then return end
  local from, to = math.max(x, clipR.x1), math.min(x2, clipR.x2)
  gpu.set(from, y, usub(s, from - x + 1, to - x + 1))
end

local function gfill(x, y, w, h, ch)
  if clipR then
    local x1, y1 = math.max(x, clipR.x1), math.max(y, clipR.y1)
    local x2, y2 = math.min(x + w - 1, clipR.x2), math.min(y + h - 1, clipR.y2)
    if x2 < x1 or y2 < y1 then return end
    x, y, w, h = x1, y1, x2 - x1 + 1, y2 - y1 + 1
  end
  gpu.fill(x, y, w, h, ch)
end

local function put(x, y, s, fg, bg)
  if fg then gpu.setForeground(fg) end
  if bg then gpu.setBackground(bg) end
  gset(x, y, s)
end

local function rect(x, y, w, h, color)
  gpu.setBackground(color)
  gfill(x, y, w, h, " ")
end

-- ---------- windows ----------
-- A window has a title bar at row win.y and a content area of win.w x win.h below it.
-- Apps draw with win:set / win:fill / win:clear using content coordinates (1,1 = top left).
-- An app with noclear = true must paint every cell of its content itself (no flicker)
local Window = {}
Window.__index = Window

function Window:set(x, y, text, fg, bg)
  if not clipR and wins[#wins] ~= self then return end
  if y < 1 or y > self.h or x > self.w then return end
  if x < 1 then
    text = usub(text, 2 - x, ulen(text))
    x = 1
  end
  text = usub(text, 1, self.w - x + 1)
  if text == "" then return end
  gpu.setForeground(fg or C.bodyText)
  gpu.setBackground(bg or C.body)
  gset(self.x + x - 1, self.y + y, text)
end

function Window:fill(x, y, w, h, ch, bg)
  if not clipR and wins[#wins] ~= self then return end
  local x1, y1 = math.max(1, x), math.max(1, y)
  local x2, y2 = math.min(self.w, x + w - 1), math.min(self.h, y + h - 1)
  if x2 < x1 or y2 < y1 then return end
  gpu.setBackground(bg or C.body)
  gpu.setForeground(C.bodyText)
  gfill(self.x + x1 - 1, self.y + y1, x2 - x1 + 1, y2 - y1 + 1, ch or " ")
end

function Window:clear(bg)
  self:fill(1, 1, self.w, self.h, " ", bg)
end

-- Calls an app handler safely. Returns true if the window must be redrawn
local function call(win, name, ...)
  local f = win.app[name]
  if not f then return false end
  local ok, res = pcall(f, win, ...)
  if not ok then
    if type(res) == "table" then error(res, 0) end  -- interrupts pass through
    win.error = tostring(res)
    return true
  end
  return res
end

local function drawTitle(win, focused)
  local tc = focused and C.titleFocus or C.title
  rect(win.x, win.y, win.w, 1, tc)
  put(win.x + 1, win.y, cut(win.title, win.w - 6), C.titleText, tc)
  put(win.x + win.w - 3, win.y, "[x]", C.titleText, C.close)
end

local function drawWindow(win, focused, contentOnly)
  if not contentOnly then drawTitle(win, focused) end
  if not win.app.noclear then win:clear() end
  call(win, "draw")
  if win.error then win:set(1, 1, win.error, 0xCC0000) end
end

-- ---------- taskbar and menu ----------
local function clockText() return os.date("%H:%M") end

local function drawClock()
  local clock = clockText()
  put(W - #clock, H, clock, C.barText, C.bar)
end

local function drawBar()
  rect(1, H, W, 1, C.bar)
  put(1, H, " Menu ", C.barText, menuOpen and C.hilite or C.button)
  local x = 8
  for i, win in ipairs(wins) do
    local label = " " .. cut(win.title, 10) .. " "
    put(x, H, label, C.barText, (i == #wins) and C.hilite or C.button)
    win.tbx, win.tbw = x, ulen(label)
    x = x + ulen(label) + 1
  end
  if notice then put(x + 1, H, cut(notice, W - x - 8), 0xFF8080, C.bar) end
  drawClock()
end

local function drawMenu()
  if not menuOpen then return end
  local items = {}
  for _, a in ipairs(apps) do items[#items + 1] = a end
  items[#items + 1] = { name = "Exit X", exit = true }
  items[#items + 1] = { name = "Reboot", power = "reboot" }
  items[#items + 1] = { name = "Shutdown", power = "shutdown" }
  local w = 14
  for _, it in ipairs(items) do w = math.max(w, ulen(it.name) + 4) end
  local top = H - #items
  for i, it in ipairs(items) do
    put(1, top + i - 1, " " .. it.name .. string.rep(" ", w - ulen(it.name) - 1), C.barText, C.menu)
  end
  menu = { x = 1, y = top, w = w, items = items }
end

-- ---------- redrawing ----------
-- Redraws only the rectangle x1,y1 - x2,y2: desktop, windows that touch it, bar, menu
local function redrawRegion(x1, y1, x2, y2)
  x1, y1 = math.max(1, x1), math.max(1, y1)
  x2, y2 = math.min(W, x2), math.min(H, y2)
  if x2 < x1 or y2 < y1 then return end
  clipR = { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }
  rect(1, 1, W, H - 1, C.desktop)
  for i, win in ipairs(wins) do
    if win.x <= x2 and win.x + win.w - 1 >= x1 and win.y <= y2 and win.y + win.h >= y1 then
      drawWindow(win, i == #wins)
    end
  end
  if y2 >= H then drawBar() end
  drawMenu()
  clipR = nil
end

local function redraw() redrawRegion(1, 1, W, H) end

-- Redraws one window. The top window is drawn directly, without touching what is behind it
local function redrawWindow(win)
  if wins[#wins] == win and not menuOpen then
    drawWindow(win, true, true)
  else
    redrawRegion(win.x, win.y, win.x + win.w - 1, win.y + win.h)
  end
end

-- ---------- apps and window management ----------
local function scanApps()
  apps = {}
  local names = sys.list("/apps") or {}
  table.sort(names)
  for _, n in ipairs(names) do
    local name = n:match("^(.+)%.lua$")
    if name then apps[#apps + 1] = { name = name, file = "/apps/" .. n } end
  end
end

-- Opens an app window. param is passed to the app's init(win, param). Returns the window
local function openApp(entry, param)
  local fn, err = sys.loadfile(entry.file)
  if not fn then return nil, err end
  local ok, app = pcall(fn, sys)
  if not ok or type(app) ~= "table" then return nil, tostring(app) end
  local w = math.max(12, math.min(app.w or 30, W))
  local h = math.max(2, math.min(app.h or 10, H - 3))
  local x = math.max(1, math.min(nextX, W - w + 1))
  local y = math.max(1, math.min(nextY, H - 1 - h))
  nextX, nextY = nextX + 3, nextY + 2
  if nextX > W - 20 then nextX = 3 end
  if nextY > H - 10 then nextY = 2 end
  local win = setmetatable({
    app = app, title = app.title or entry.name,
    x = x, y = y, w = w, h = h, state = {},
  }, Window)
  if app.init then
    local okI, eI = pcall(app.init, win, param)
    if not okI then
      if type(eI) == "table" then error(eI, 0) end
      win.error = tostring(eI)
    end
  end
  local prev = wins[#wins]
  wins[#wins + 1] = win
  if prev then drawTitle(prev, false) end
  drawWindow(win, true)
  return win
end

local function windowAt(x, y)
  for i = #wins, 1, -1 do
    local w = wins[i]
    if x >= w.x and x < w.x + w.w and y >= w.y and y <= w.y + w.h then return w, i end
  end
end

local function bringToFront(i)
  local prev = wins[#wins]
  local win = table.remove(wins, i)
  wins[#wins + 1] = win
  if prev ~= win then drawTitle(prev, false) end
  redrawRegion(win.x, win.y, win.x + win.w - 1, win.y + win.h)
  drawBar()
end

local function closeWin(win)
  for i, w in ipairs(wins) do
    if w == win then table.remove(wins, i) break end
  end
  redrawRegion(win.x, win.y, win.x + win.w - 1, win.y + win.h)
  local top = wins[#wins]
  if top then drawTitle(top, true) end
  drawBar()
end

local function closeWin(win)
  for i, w in ipairs(wins) do
    if w == win then table.remove(wins, i) break end
  end
  redrawRegion(win.x, win.y, win.x + win.w - 1, win.y + win.h)
  local top = wins[#wins]
  if top then drawTitle(top, true) end
  drawBar()
end

-- The parts of rectangle o that are not covered by rectangle n
local function exposed(o, n)
  if n.x1 > o.x2 or n.x2 < o.x1 or n.y1 > o.y2 or n.y2 < o.y1 then return { o } end
  local out = {}
  if n.y1 > o.y1 then out[#out + 1] = { x1 = o.x1, y1 = o.y1, x2 = o.x2, y2 = n.y1 - 1 } end
  if n.y2 < o.y2 then out[#out + 1] = { x1 = o.x1, y1 = n.y2 + 1, x2 = o.x2, y2 = o.y2 } end
  local my1, my2 = math.max(o.y1, n.y1), math.min(o.y2, n.y2)
  if n.x1 > o.x1 then out[#out + 1] = { x1 = o.x1, y1 = my1, x2 = n.x1 - 1, y2 = my2 } end
  if n.x2 < o.x2 then out[#out + 1] = { x1 = n.x2 + 1, y1 = my1, x2 = o.x2, y2 = my2 } end
  return out
end

-- ---------- API for apps (sys.x) ----------
-- Runs fn on the raw screen (for full-screen or interactive programs), then brings X back
local function fullscreen(fn)
  local wasInterruptible = sys.term.interruptible
  gpu.setBackground(0x000000)
  gpu.setForeground(0xFFFFFF)
  sys.term.clear()
  local ok, err = pcall(fn)
  if not ok and not (type(err) == "table" and (err.interrupted or err.exit ~= nil)) then
    sys.term.print("error: " .. tostring(err))
  end
  sys.term.print("[press any key]")
  pcall(function()
    repeat local ev = computer.pullSignal() until ev == "key_down"
  end)
  sys.term.interruptible = wasInterruptible
  sys.term.clear()
  redraw()
end

local X = {}
sys.x = X

-- sys.x.open("editor", "/path/file.txt") opens an app by name
function X.open(name, param)
  for _, a in ipairs(apps) do
    if a.name == name then return openApp(a, param) end
  end
  return nil, "no such app: " .. name
end

-- sys.x.run("/bin/pong.lua", {"2"}) runs a program full screen
function X.run(file, args)
  fullscreen(function()
    local prog, err = sys.loadfile(file)
    if not prog then error("load error: " .. tostring(err), 0) end
    prog(sys, args or {})
  end)
end

-- ---------- events ----------
local function onTouch(x, y, button)
  if menuOpen then
    menuOpen = false
    local m = menu
    redrawRegion(m.x, m.y, m.x + m.w - 1, m.y + #m.items - 1)
    drawBar()
    if x >= m.x and x < m.x + m.w and y >= m.y and y < m.y + #m.items then
      local it = m.items[y - m.y + 1]
      if it.exit then return "exit" end
      if it.power then return it.power end
      local ok, err = openApp(it)
      if not ok then notice = it.name .. ": " .. tostring(err) end
      drawBar()
    end
    return
  end
  if y == H then
    if x <= 6 then
      menuOpen = true
      drawBar()
      drawMenu()
    else
      for i, win in ipairs(wins) do
        if win.tbx and x >= win.tbx and x < win.tbx + win.tbw then
          if i ~= #wins then bringToFront(i) end
          break
        end
      end
    end
    return
  end
  local win, i = windowAt(x, y)
  if not win then return end
  if i ~= #wins then bringToFront(i) end
  if y == win.y then
    if x >= win.x + win.w - 3 then
      closeWin(win)
    else
      dragging = { win = win, dx = x - win.x, dy = y - win.y }
    end
    return
  end
  if call(win, "click", x - win.x + 1, y - win.y, button) then redrawWindow(win) end
end

local function onDrag(x, y, button)
  if dragging then
    local win = dragging.win
    local ox, oy = win.x, win.y
    win.x = math.max(1, math.min(W - win.w + 1, x - dragging.dx))
    win.y = math.max(1, math.min(H - 1 - win.h, y - dragging.dy))
    if win.x ~= ox or win.y ~= oy then
      local old = { x1 = ox, y1 = oy, x2 = ox + win.w - 1, y2 = oy + win.h }
      local new = { x1 = win.x, y1 = win.y, x2 = win.x + win.w - 1, y2 = win.y + win.h }
      for _, r in ipairs(exposed(old, new)) do redrawRegion(r.x1, r.y1, r.x2, r.y2) end
      drawWindow(win, true)
    end
    return
  end
  local win = wins[#wins]
  if win and x >= win.x and x < win.x + win.w and y > win.y and y <= win.y + win.h then
    if call(win, "drag", x - win.x + 1, y - win.y, button) then redrawWindow(win) end
  end
end

local function main()
  scanApps()
  redraw()
  local lastClock = clockText()
  while true do
    local ev, _, a, b, c = computer.pullSignal(0.5)
    if ev then notice = nil end
    if ev == "touch" then
      local r = onTouch(a, b, c)
      if r then return r end
    elseif ev == "drag" then
      onDrag(a, b, c)
    elseif ev == "drop" then
      dragging = nil
    elseif ev == "key_down" then
      local win = wins[#wins]
      if win and not menuOpen and call(win, "key", a, b) then redrawWindow(win) end
    elseif ev == "clipboard" then
      local win = wins[#wins]
      if win and not menuOpen and call(win, "paste", a) then redrawWindow(win) end
    elseif ev == "scroll" then
      local win = windowAt(a, b)
      if win and not menuOpen and call(win, "scroll", a - win.x + 1, b - win.y, c) then
        redrawWindow(win)
      end
    elseif ev == nil and not menuOpen then
      for _, win in ipairs(wins) do
        if call(win, "tick") then redrawWindow(win) end
      end
      local ct = clockText()
      if ct ~= lastClock then lastClock = ct; drawClock() end
    end
  end
end

local ok, res = pcall(main)
gpu.setBackground(0x000000)
gpu.setForeground(0xFFFFFF)
sys.term.clear()
sys.x = nil
if not ok then error(res, 0) end
if res == "reboot" then sys.shutdown(true) elseif res == "shutdown" then sys.shutdown(false) end
