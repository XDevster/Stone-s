-- /bin/address.lua: computer, boot disk, and every /mnt disk with its full address and label
local sys = ...
local comp = sys.component

say("computer: " .. computer.address())
say("boot disk: " .. sys.bootaddr .. "  label: " .. tostring(comp.invoke(sys.bootaddr, "getLabel")))

local addrs = {}
for a in comp.list("filesystem") do
  if a ~= sys.bootaddr then addrs[#addrs + 1] = a end
end

for _, a in ipairs(addrs) do
  local len = 3
  while true do
    local name = a:sub(1, len)
    local clash = false
    for _, o in ipairs(addrs) do
      if o ~= a and o:sub(1, len) == name then clash = true end
    end
    if not clash or len >= #a then break end
    len = len + 1
  end
  local ok, label = pcall(comp.invoke, a, "getLabel")
  say("/mnt/" .. a:sub(1, len) .. "  " .. a .. "  label: " .. (ok and tostring(label) or "?"))
end
