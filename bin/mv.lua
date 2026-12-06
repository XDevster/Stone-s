-- /bin/mv.lua: mv <src> <dst>
local sys, args = ...
local path = sys.require("path")

if #args < 2 then say("usage: mv <src> <dst>") return end
local src = path.resolve(sys.cwd, args[1])
local dst = path.resolve(sys.cwd, args[2])

if sys.isDirectory(dst) then
  local name = src:match("([^/]+)$")
  dst = (dst == "/" and "" or dst) .. "/" .. name
end

local ok, err = sys.rename(src, dst)
if not ok then say("mv: " .. tostring(err)) return end
say("moved " .. src .. " -> " .. dst)