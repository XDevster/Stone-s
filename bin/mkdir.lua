-- /bin/mkdir.lua: mkdir <folder>
local sys, args = ...
local path = sys.require("path")
if not args[1] then say("usage: mkdir <folder>") return end
local dir = path.resolve(sys.cwd, args[1])
local ok, err = sys.makeDirectory(dir)
if not ok then say("mkdir: " .. tostring(err)) end