-- /bin/rm.lua: rm <path...>  removes everything: files, folders with their contents
-- rm *, rm /*, rm / are all handled. The /mnt folder in the root is never touched
local sys, args = ...
local path = sys.require("path")

local function removeAll(p)
  if sys.isDirectory(p) then
    for _, n in ipairs(sys.list(p) or {}) do
      if not (p == "/" and n == "mnt/") then
        local ok, err = removeAll(path.resolve(p, (n:gsub("/$", ""))))
        if not ok then say("rm: " .. tostring(err)) end
      end
    end
  end
  if p == "/" then return true end
  return sys.remove(p)
end

if #args == 0 then say("usage: rm <path...>") return end

for _, a in ipairs(args) do
  local target = path.resolve(sys.cwd, a)
  local ok, err = removeAll(target)
  if ok then say("removed " .. target) else say("rm: " .. target .. ": " .. tostring(err)) end
end
