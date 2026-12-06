-- /bin/help.lua: list available programs
local sys = ...
local names = {}
for _, f in ipairs(sys.list("/bin") or {}) do
  names[#names + 1] = (f:gsub("%.lua$", ""))
end
say("programs: " .. table.concat(names, " "))
say("built-in: cd")