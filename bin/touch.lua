-- /bin/touch.lua: touch <file>  (creates an empty file if it does not exist)
local sys, args = ...
local path = sys.require("path")
if not args[1] then say("usage: touch <file>") return end
local file = path.resolve(sys.cwd, args[1])
if sys.exists(file) then return end
local ok, err = sys.writefile(file, "")
if not ok then say("touch: " .. tostring(err)) end