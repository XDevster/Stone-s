-- /lib/copy.lua: recursive copy through sys
local sys = ...
local copy = {}

function copy.join(a, b)
  return (a == "/" and "" or a) .. "/" .. b
end

-- Copies a file or a whole folder from src to dst. Returns true, or nil and an error
function copy.tree(src, dst, log)
  if sys.isDirectory(src) then
    if not sys.exists(dst) then
      local ok, err = sys.makeDirectory(dst)
      if not ok then return nil, err end
    end
    for _, n in ipairs(sys.list(src) or {}) do
      local name = n:gsub("/$", "")
      local ok, err = copy.tree(copy.join(src, name), copy.join(dst, name), log)
      if not ok then return nil, err end
    end
    return true
  end
  local data, err = sys.readfile(src)
  if not data then return nil, err end
  local ok, werr = sys.writefile(dst, data)
  if not ok then return nil, werr end
  if log then log(src .. " -> " .. dst) end
  return true
end

return copy
