-- /lib/path.lua: builds paths relative to the current folder
local path = {}

function path.resolve(cwd, p)
  local full = p:sub(1, 1) == "/" and p or (cwd .. "/" .. p)
  local parts = {}
  for part in full:gmatch("[^/]+") do
    if part == ".." then
      table.remove(parts)
    elseif part ~= "." then
      parts[#parts + 1] = part
    end
  end
  return "/" .. table.concat(parts, "/")
end

return path