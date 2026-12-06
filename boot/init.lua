-- /boot/init.lua: PID 1. Sets up require and the terminal, then starts the shell.
local sys = ...

-- require: loads /lib/<name>.lua once and caches it. A module gets sys as its argument
local loaded = {}
function require(name)
  if loaded[name] ~= nil then return loaded[name] end
  local fn, err = sys.loadfile("/lib/" .. name .. ".lua")
  if not fn then error("require '" .. name .. "': " .. tostring(err), 2) end
  local result = fn(sys, name)
  if result == nil then result = true end
  loaded[name] = result
  return result
end
sys.require = require

local termfn, err = sys.loadfile("/boot/term.lua")
if not termfn then error("term: " .. tostring(err)) end
local term = termfn(sys)
sys.term = term
loaded.term = term -- require("term") returns the terminal

-- print and say are the same function
local out = term.say or term.print
term.say, term.print = out, out
print, say = out, out

-- Automatic interrupt for EVERY program: Ctrl+C, Ctrl+W and Ctrl+Alt+C stop a program
-- as soon as it waits for a signal through computer.pullSignal. On by default.
-- A program turns it off itself with:  sys.term.interruptible = false
local initCo = coroutine.running()
local realPull = computer.pullSignal

local function watch(...)
  local ev, _, char, code = ...
  if ev == "key_down" then
    term.lastKey = "char=" .. tostring(char) .. " code=" .. tostring(code)
  end
  -- only throw inside our own coroutine, never in the kernel's loop
  if term.interrupt(...) and term.interruptible ~= false
     and initCo and coroutine.status(initCo) == "running" then
    error({ interrupted = true, exit = 130 }, 0)
  end
  return ...
end

local patched = function(...) return watch(realPull(...)) end
computer.pullSignal = patched
term.hooked = (computer.pullSignal == patched)

term.clear()
say("stone's 1.1")
say(("RAM: %d of %d bytes free"):format(sys.free(), sys.total()))

-- The shell lives in /bin/sh.lua. If it crashes, restart it
while true do
  local shell, serr = sys.loadfile("/bin/sh.lua")
  if not shell then error("no /bin/sh.lua: " .. tostring(serr)) end
  local ok, e = pcall(shell, sys)
  if not ok then say("sh crashed: " .. tostring(e)) end
end
