-- /bin/wget.lua: wget <url> <file>
local sys, args = ...
local path = sys.require("path")
local http = sys.require("http")

if #args < 2 then say("usage: wget <url> <file>") return end
say("downloading " .. args[1])
local body, err = http.get(args[1])
if not body then say("wget: " .. tostring(err)) return end
local file = path.resolve(sys.cwd, args[2])
local ok, werr = sys.writefile(file, body)
if not ok then say("wget: " .. tostring(werr)) return end
say("saved " .. file .. " (" .. #body .. " bytes)")