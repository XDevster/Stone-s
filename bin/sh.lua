-- /bin/sh.lua: shell. Built-in: cd. Wildcards: * matches any name, e.g. *.lua, /bin/*, /mnt/119/*
-- The shell itself cannot be interrupted. Programs it starts can (Ctrl+C, Ctrl+W, Ctrl+Alt+C)
local sys = ...
local term = sys.term
local str = sys.require("str")
local path = sys.require("path")

sys.cwd = sys.cwd or "/"
term.running = 0
term.interruptible = false

local function searchDirs()
  local dirs = { sys.cwd, "/bin" }
  for _, d in ipairs(sys.list("/mnt") or {}) do
    local disk = "/mnt/" .. (d:gsub("/$", ""))
    dirs[#dirs + 1] = disk .. "/bin"
    dirs[#dirs + 1] = disk
  end
  return dirs
end

local function findProgram(name)
  name = name:gsub("%.lua$", "")
  for _, dir in ipairs(searchDirs()) do
    local file = path.resolve("/", dir .. "/" .. name .. ".lua")
    if sys.exists(file) and not sys.isDirectory(file) then return file end
  end
  return nil
end

local builtins = {}

function builtins.cd(args)
  local target = path.resolve(sys.cwd, args[1] or "/")
  if not sys.isDirectory(target) then
    say("cd: no such directory: " .. (args[1] or "/"))
    return
  end
  sys.cwd = target
end

-- Turns a glob like *.lua into a Lua pattern
local function globToPattern(g)
  local p = g:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
  p = p:gsub("%*", ".*")
  return "^" .. p .. "$"
end

-- Expands wildcards into full paths. Returns nil if a wildcard matched nothing
local function expand(args)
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
      local dir = path.resolve(sys.cwd, dirPart)
      local lp = globToPattern(pat)
      local names = {}
      for _, n in ipairs(sys.list(dir) or {}) do
        local name = n:gsub("/$", "")
        if name:match(lp) and not (dir == "/" and name == "mnt") then
          names[#names + 1] = name
        end
      end
      if #names == 0 then say("no match: " .. w) return nil end
      table.sort(names)
      for _, name in ipairs(names) do out[#out + 1] = path.resolve(dir, name) end
    end
  end
  return out
end

while true do
  term.interruptible = false      -- the prompt itself is never interrupted
  local words = str.split(term.read(sys.cwd .. "$ "))
  local name = table.remove(words, 1)
  if name then
    local args = expand(words)
    if args then
      local builtin = builtins[name]
      if builtin then
        builtin(args)
      else
        local file = findProgram(name)
        if not file then
          say("no such program: " .. name)
        else
          local prog, err = sys.loadfile(file)
          if not prog then
            say("load error: " .. tostring(err))
          else
            term.running = term.running + 1
            term.interruptible = true   -- every program starts interruptible
            local ok, e = pcall(prog, sys, args)
            term.running = term.running - 1
            term.interruptible = false
            if not ok then
              if type(e) == "table" and e.interrupted then
                say("interrupted")
              elseif not (type(e) == "table" and e.exit ~= nil) then
                say("error: " .. tostring(e))
              end
            end
          end
        end
      end
    end
  end
end
