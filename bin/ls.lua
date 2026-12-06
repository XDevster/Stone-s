-- /bin/ls.lua: ls [path]
local sys, args = ...
local path = sys.require("path")
local dir = path.resolve(sys.cwd, args[1] or ".")
local list, err = sys.list(dir)
if not list then say("ls: " .. tostring(err)) return end
for _, name in ipairs(list) do say(name) end