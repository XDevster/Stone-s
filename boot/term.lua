-- /boot/term.lua: terminal on top of sys.gpu (output, line input, paste, interrupt, UTF-8)
local sys = ...
local gpu, W, H = sys.gpu, sys.W, sys.H
local term = {}
local x, y = 1, 1
local ctrl = false

term.running = 0          -- how many programs are running right now (set by the shell)
term.interruptible = true -- set to false to ignore Ctrl+C / Ctrl+W / Ctrl+Alt+C

function term.clear()
  gpu.fill(1, 1, W, H, " ")
  x, y = 1, 1
end

function term.getSize() return W, H end

function term.getCursor() return x, y end

function term.setCursor(nx, ny)
  x = math.max(1, math.min(W, nx))
  y = math.max(1, math.min(H, ny))
end

function term.clearLine()
  gpu.fill(1, y, W, 1, " ")
  x = 1
end

local function newline()
  x = 1
  y = y + 1
  if y > H then
    gpu.copy(1, 2, W, H - 1, 0, -1)
    gpu.fill(1, H, W, 1, " ")
    y = H
  end
end

local function put(s)
  while s ~= "" do
    if x > W then newline() end
    local cut = utf8.offset(s, W - x + 2) or (#s + 1)
    local chunk = s:sub(1, cut - 1)
    gpu.set(x, y, chunk)
    x = x + (utf8.len(chunk) or #chunk)
    s = s:sub(cut)
  end
end

function term.write(s)
  s = tostring(s)
  local pos = 1
  while true do
    local nl = s:find("\n", pos, true)
    put(s:sub(pos, (nl or #s + 1) - 1))
    if not nl then break end
    newline()
    pos = nl + 1
  end
end

function term.print(...)
  local t = {}
  for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
  term.write(table.concat(t, "\t") .. "\n")
end
term.say = term.print

-- term.interrupt(signal...) -> true if the signal is Ctrl+C, Ctrl+W or Ctrl+Alt+C.
-- Pass every signal through it so the Ctrl state stays correct
function term.interrupt(ev, _, char, code)
  if ev == "key_down" then
    if code == 29 or code == 157 then
      ctrl = true
    elseif char == 3 or char == 23 then
      return true
    elseif ctrl and (code == 46 or code == 17) then -- C or W while Ctrl is held
      return true
    end
  elseif ev == "key_up" then
    if code == 29 or code == 157 then ctrl = false end
  end
  return false
end

-- term.check(signal...) stops the running program if the signal is an interrupt
function term.check(...)
  if term.interrupt(...) then error({ interrupted = true, exit = 130 }, 0) end
end

-- Line input. Uses yield, so it works inside init and programs.
-- Ctrl+V fills sys.clipboard, middle mouse button pastes it.
-- Interrupt keys are ignored when term.interruptible is false
function term.read(prompt)
  term.write(prompt or "")
  ctrl = false
  local buf = ""
  local function add(s)
    s = (tostring(s):gsub("[\r\n].*", ""))
    buf = buf .. s
    term.write(s)
  end
  while true do
    local ev, a, b, c, d = coroutine.yield()
    local hit = term.interrupt(ev, a, b, c)
    if hit and term.interruptible ~= false then
      term.write("^C\n")
      if term.running > 0 then error({ interrupted = true, exit = 130 }, 0) end
      return ""
    end
    if ev == "key_down" then
      local char, code = b, c
      if code == 28 or code == 156 then        -- Enter
        term.write("\n")
        return buf
      elseif code == 14 then                   -- Backspace
        if buf ~= "" then
          buf = buf:sub(1, (utf8.offset(buf, -1) or 1) - 1)
          if x > 1 then x = x - 1; gpu.set(x, y, " ") end
        end
      elseif char and char >= 32 then
        add(utf8.char(char))
      end
    elseif ev == "clipboard" then
      sys.clipboard = b
      add(b)
    elseif ev == "touch" and d == 2 then       -- middle button
      add(sys.clipboard or "")
    end
  end
end

return term