-- /apps/console.lua: a terminal window. Type a command and press Enter. Up/Down = history.
-- Output of ordinary commands appears in the window. Interactive or full-screen programs
-- (edit, pong, install, your own programs...) take over the screen, then X comes back.
local sys = ...
local path = require("path")
local str = require("str")

-- Commands whose output is shown inside the window
local CAPTURED = {}
for n in ("ls cat echo mem address cp copy mv rename rm rmdir mkdir touch pwd help wget pastebin clear shutdown reboot halt"):gmatch("%S+") do
  CAPTURED[n] = true
end

local function ulen(s) return utf8.len(s) or #s end
local function usub(s, i, j)
  local a = utf8.offset(s, i) or (#s + 1)
  local b = (utf8.offset(s, j + 1) or (#s + 1)) - 1
  return s:sub(a, b)
end

-- Adds text to the window's output, wrapping long lines
local function addText(st, text, w)
  for line in (tostring(text) .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("\t", "  ")
    if line == "" then
      st.lines[#st.lines + 1] = ""
    else
      while ulen(line) > w do
        st.lines[#st.lines + 1] = usub(line, 1, w)
        line = usub(line, w + 1, ulen(line))
      end
      st.lines[#st.lines + 1] = line
    end
  end
  while #st.lines > 300 do table.remove(st.lines, 1) end
end

local function findProgram(name, cwd)
  name = name:gsub("%.lua$", "")
  local dirs = { cwd, "/bin" }
  for _, d in ipairs(sys.list("/mnt") or {}) do
    local disk = "/mnt/" .. (d:gsub("/$", ""))
    dirs[#dirs + 1] = disk .. "/bin"
    dirs[#dirs + 1] = disk
  end
  for _, dir in ipairs(dirs) do
    local f = path.resolve("/", dir .. "/" .. name .. ".lua")
    if sys.exists(f) and not sys.isDirectory(f) then return f end
  end
  return nil
end

local function globToPattern(g)
  local p = g:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
  p = p:gsub("%*", ".*")
  return "^" .. p .. "$"
end

-- Expands * wildcards into full paths. Returns nil, message if nothing matched
local function expand(args, cwd)
  local out = {}
  for _, w in ipairs(args) do
    if not w:find("*", 1, true) then
      out[#out + 1] = w
    else
      local dirPart, pat
      if w:find("/", 1, true) then
        dirPart = w:match("^(.*)/")
        if dirPart == "" then dirPart = "/" end
        pat = w:match("([^/]*)$")
      else
        dirPart, pat = ".", w
      end
      local dir = path.resolve(cwd, dirPart)
      local lp = globToPattern(pat)
      local names = {}
      for _, n in ipairs(sys.list(dir) or {}) do
        local name = n:gsub("/$", "")
        if name:match(lp) and not (dir == "/" and name == "mnt") then
          names[#names + 1] = name
        end
      end
      if #names == 0 then return nil, "no match: " .. w end
      table.sort(names)
      for _, name in ipairs(names) do out[#out + 1] = path.resolve(dir, name) end
    end
  end
  return out
end

-- Runs fn with say/print/term output redirected into the window
local function capture(st, w, fn)
  local term = sys.term
  local saved = {
    say = say, print = print, tprint = term.print, tsay = term.say,
    twrite = term.write, tclear = term.clear, tread = term.read,
  }
  local function out(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    addText(st, table.concat(t, "\t"), w)
  end
  say, print = out, out
  term.print, term.say, term.write = out, out, out
  term.clear = function() st.lines = {} end
  term.read = function() return "" end
  local ok, e = pcall(fn)
  say, print = saved.say, saved.print
  term.print, term.say, term.write = saved.tprint, saved.tsay, saved.twrite
  term.clear, term.read = saved.tclear, saved.tread
  return ok, e
end

local function runLine(win, line)
  local st = win.state
  addText(st, st.cwd .. "$ " .. line, win.w)
  local words = str.split(line)
  local name = table.remove(words, 1)
  if not name then return end
  st.hist[#st.hist + 1] = line
  if name == "x" then addText(st, "x is already running", win.w) return end
  local args, err = expand(words, st.cwd)
  if not args then addText(st, err, win.w) return end
  if name == "cd" then
    local target = path.resolve(st.cwd, args[1] or "/")
    if sys.isDirectory(target) then
      st.cwd = target
    else
      addText(st, "cd: no such directory: " .. (args[1] or "/"), win.w)
    end
    return
  end
  local file = findProgram(name, st.cwd)
  if not file then addText(st, "no such program: " .. name, win.w) return end

  local oldcwd = sys.cwd
  sys.cwd = st.cwd
  if CAPTURED[name] then
    local ok, e = capture(st, win.w, function()
      local prog, lerr = sys.loadfile(file)
      if not prog then error("load error: " .. tostring(lerr), 0) end
      prog(sys, args)
    end)
    if not ok then
      if type(e) == "table" then
        if e.interrupted then addText(st, "interrupted", win.w) end
      else
        addText(st, "error: " .. tostring(e), win.w)
      end
    end
  else
    sys.x.run(file, args)
  end
  sys.cwd = oldcwd
end

return {
  title = "Console",
  w = 54, h = 16,
  noclear = true,   -- draw() paints every cell, so the window never flickers
  init = function(win)
    local st = win.state
    st.lines, st.input, st.hist, st.hi = {}, "", {}, 1
    st.cwd = sys.cwd or "/"
    addText(st, "stone's console. Type a command.", win.w)
  end,
  draw = function(win)
    local st = win.state
    local rows = win.h - 1
    local first = math.max(1, #st.lines - rows + 1)
    for r = 1, rows do
      local s = st.lines[first + r - 1] or ""
      win:set(1, r, s .. string.rep(" ", win.w - ulen(s)))
    end
    local prompt = st.cwd .. "$ " .. st.input
    local shown = usub(prompt, math.max(1, ulen(prompt) - win.w + 2), ulen(prompt))
    win:set(1, win.h, shown .. string.rep(" ", math.max(0, win.w - ulen(shown))))
    win:set(ulen(shown) + 1, win.h, " ", 0xEFEFEF, 0x000000)  -- cursor
  end,
  key = function(win, char, code)
    local st = win.state
    if code == 28 or code == 156 then
      local line = st.input
      st.input = ""
      runLine(win, line)
      st.hi = #st.hist + 1
    elseif code == 14 then
      st.input = usub(st.input, 1, ulen(st.input) - 1)
    elseif code == 200 then
      if st.hi > 1 then
        st.hi = st.hi - 1
        st.input = st.hist[st.hi] or st.input
      end
    elseif code == 208 then
      if st.hi < #st.hist then
        st.hi = st.hi + 1
        st.input = st.hist[st.hi]
      else
        st.hi = #st.hist + 1
        st.input = ""
      end
    elseif char and char >= 32 then
      st.input = st.input .. utf8.char(char)
    else
      return false
    end
    return true
  end,
  paste = function(win, text)
    local st = win.state
    st.input = st.input .. (tostring(text):gsub("[\r\n].*", ""))
    return true
  end,
}
