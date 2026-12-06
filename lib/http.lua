-- /lib/http.lua: downloads through an internet card
local http = {}

function http.get(url)
  local addr = component.list("internet")()
  if not addr then return nil, "no internet card" end
  local inet = component.proxy(addr)

  local ok, h, err = pcall(inet.request, url)
  if not ok then return nil, tostring(h) end
  if not h then return nil, err or "request failed" end

  -- Try each known calling style until one works
  local function call(name, ...)
    local f = h[name]
    if f then
      local ok1, r1 = pcall(f, h, ...)      -- h:name(...)
      if ok1 then return r1 end
      local ok2, r2 = pcall(f, ...)         -- h.name(...)
      if ok2 then return r2 end
    end
    f = inet[name]
    if f then
      local ok3, r3 = pcall(f, h, ...)      -- card.name(h, ...)
      if ok3 then return r3 end
    end
    error("cannot call " .. name)
  end

  local okc, hasFinish = pcall(function() return h.finishConnect ~= nil end)
  if okc and hasFinish then
    local tries = 0
    while not call("finishConnect") do
      tries = tries + 1
      if tries > 2000 then pcall(call, "close"); return nil, "timeout" end
      coroutine.yield()
    end
  end

  local parts = {}
  while true do
    local chunk = call("read", math.huge)
    if not chunk then break end
    parts[#parts + 1] = chunk
  end
  pcall(call, "close")
  return table.concat(parts)
end

return http