-- /lib/str.lua: string helpers
local str = {}

function str.split(s)
  local t = {}
  for w in s:gmatch("%S+") do t[#t + 1] = w end
  return t
end

return str