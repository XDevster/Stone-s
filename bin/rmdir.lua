-- /bin/rmdir.lua: rmdir <folder>  (removes only empty folders)
local sys, args = ...
local path = sys.require("path")

if not args[1] then say("usage: rmdir <folder>") return end
local dir = path.resolve(sys.cwd, args[1])
if not sys.isDirectory(dir) then say("rmdir: not a directory: " .. dir) return end
if #(sys.list(dir) or {}) > 0 then say("rmdir: folder is not empty") return end
local ok, err = sys.remove(dir)
if not ok then say("rmdir: " .. tostring(err)) return end
say("removed " .. dir)