-- /bin/rename.lua: rename <file> <newname>  (changes the name, keeps the folder)
local sys, args = ...
local path = sys.require("path")

if #args < 2 then print("usage: rename <file> <newname>") return end
local old = path.resolve(sys.cwd, args[1])
local newname = args[2]
if newname:find("/") then print("rename: new name must not contain '/'") return end

local dir = old:match("^(.*)/[^/]+$")
if dir == "" then dir = "/" end
local new = (dir == "/" and "" or dir) .. "/" .. newname

local ok, err = sys.rename(old, new)
if not ok then print("rename: " .. tostring(err)) return end
print("renamed to " .. new)