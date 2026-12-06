-- /bin/install.lua: install [/mnt/<disk>]  copies /boot, /lib and /bin to another disk
local sys, args = ...
local term = sys.term
local path = sys.require("path")
local copy = sys.require("copy")

local SYSTEM = { "/boot", "/lib", "/bin" }

local targets = {}
for _, n in ipairs(sys.list("/mnt") or {}) do
  local name = n:gsub("/$", "")
  targets[#targets + 1] = "/mnt/" .. name
end

local target
if args[1] then
  target = path.resolve(sys.cwd, args[1])
else
  if #targets == 0 then say("install: no other disks found in /mnt") return end
  say("Choose a target disk:")
  for i, t in ipairs(targets) do say("  " .. i .. ") " .. t) end
  target = targets[tonumber(term.read("number: ")) or 0]
  if not target then say("install: cancelled") return end
end

if not target:match("^/mnt/[^/]+$") or not sys.isDirectory(target) then
  say("install: target must be a disk in /mnt, for example /mnt/119")
  return
end

say("Install system to " .. target .. "? (y/n)")
if term.read("") ~= "y" then say("install: cancelled") return end

for _, d in ipairs(SYSTEM) do
  local ok, err = copy.tree(d, target .. d, function(s) say(s) end)
  if not ok then say("install failed in " .. d .. ": " .. tostring(err)) return end
end
say("install: done")
