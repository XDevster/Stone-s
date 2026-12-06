-- /bin/pastebin.lua: pastebin get <code> <file>
local sys, args = ...
local path = sys.require("path")
local http = sys.require("http")

if args[1] ~= "get" or not args[2] or not args[3] then
  say("usage: pastebin get <code> <file>")
  return
end
local body, err = http.get("https://pastebin.com/raw/" .. args[2])
if not body then say("pastebin: " .. tostring(err)) return end
local file = path.resolve(sys.cwd, args[3])
local ok, werr = sys.writefile(file, body)
if not ok then say("pastebin: " .. tostring(werr)) return end
say("saved " .. file)