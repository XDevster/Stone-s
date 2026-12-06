-- /bin/cat.lua: cat <file>
local sys, args = ...
local path = sys.require("path")
if not args[1] then say("usage: cat <file>") return end
local data, err = sys.readfile(path.resolve(sys.cwd, args[1]))
if not data then say("cat: " .. tostring(err)) return end
say(data)