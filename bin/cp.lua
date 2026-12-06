-- /bin/cp.lua: cp <src...> <dst>  (also: copy)
-- Folders are copied recursively. The shell expands * itself, so these all work:
--   cp /bin/* /mnt/119/bin     cp *.lua /mnt/119     cp /* /mnt/119     cp a b c /mnt/119
-- The last argument is always the destination. With several sources it must be a folder.
local sys, args = ...
local path = sys.require("path")
local copy = sys.require("copy")

if #args < 2 then say("usage: cp <src...> <dst>   (also: copy; wildcards: *.lua, /dir/*)") return end

local function log(s) say(s) end

local dst = path.resolve(sys.cwd, args[#args])
local sources = {}
for i = 1, #args - 1 do sources[#sources + 1] = path.resolve(sys.cwd, args[i]) end

local dstIsDir = sys.isDirectory(dst)
if #sources > 1 and not dstIsDir then
  say("cp: destination must be a folder when copying several items")
  return
end

local count = 0
for _, from in ipairs(sources) do
  if from == "/" then
    say("cp: cannot copy the root (use: cp /* <dst>)")
  else
    local to = dst
    if dstIsDir then to = copy.join(dst, from:match("([^/]+)$")) end
    if from == to then
      say("cp: " .. from .. ": source and destination are the same")
    elseif to:sub(1, #from + 1) == from .. "/" then
      say("cp: " .. from .. ": cannot copy a folder into itself")
    else
      local ok, err = copy.tree(from, to, log)
      if ok then count = count + 1 else say("cp: " .. from .. ": " .. tostring(err)) end
    end
  end
end
if #sources > 1 then say("copied " .. count .. " of " .. #sources) end
