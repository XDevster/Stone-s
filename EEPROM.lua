-- stone's kernel 0.14 (EEPROM loader, 4 KB limit)
local gaddr, saddr = component.list("gpu")(), component.list("screen")()
local gpu = gaddr and component.proxy(gaddr)
if gpu and saddr then gpu.bind(saddr) end
local W, H = 80, 25
if gpu then W, H = gpu.getResolution(); gpu.fill(1, 1, W, H, " ") end
local row = 1
local function say(s)
  if gpu and row <= H then gpu.set(1, row, tostring(s)); row = row + 1 end
end
local function panic(msg)
  say("PANIC: " .. tostring(msg))
  while true do computer.pullSignal() end
end
local bootaddr
for addr in component.list("filesystem") do
  if component.invoke(addr, "exists", "/boot/init.lua") then bootaddr = addr break end
end
if not bootaddr then panic("no disk with /boot/init.lua found") end
local fs = component.proxy(bootaddr)
local mounts, mountList = {}, {}
local function rescan()
  mounts, mountList = {}, {}
  local addrs = {}
  for addr in component.list("filesystem") do
    if addr ~= bootaddr and component.invoke(addr, "getLabel") ~= "tmpfs" then addrs[#addrs + 1] = addr end
  end
  for _, addr in ipairs(addrs) do
    local len, name = 3
    while true do
      name = addr:sub(1, len)
      local clash = false
      for _, o in ipairs(addrs) do
        if o ~= addr and o:sub(1, len) == name then clash = true end
      end
      if not clash or len >= #addr then break end
      len = len + 1
    end
    mounts[name] = component.proxy(addr)
    mountList[#mountList + 1] = name .. "/"
  end
end
rescan()
local function route(p)
  local n, rest = p:match("^/mnt/([^/]+)(.*)$")
  if n and mounts[n] then return mounts[n], (rest == "" and "/" or rest) end
  return fs, p
end
local function readfile(p)
  local d, q = route(p)
  local h, err = d.open(q)
  if not h then return nil, err or "not found: " .. p end
  local buf = {}
  while true do
    local chunk = d.read(h, math.huge)
    if not chunk then break end
    buf[#buf + 1] = chunk
  end
  d.close(h)
  return table.concat(buf)
end
local function writefile(p, data)
  local d, q = route(p)
  local h, err = d.open(q, "w")
  if not h then return nil, err end
  d.write(h, data)
  d.close(h)
  return true
end
local function loadfile(p)
  local src, err = readfile(p)
  if not src then return nil, err end
  return load(src, "=" .. p, "t", _ENV)
end
local function list(p)
  if p == "/mnt" then return mountList end
  local d, q = route(p)
  local t = d.list(q)
  if p == "/" and t then t[#t + 1] = "mnt/" end
  return t
end
local function exists(p)
  if p == "/mnt" then return true end
  local d, q = route(p)
  return d.exists(q)
end
local function isDirectory(p)
  if p == "/mnt" then return true end
  local d, q = route(p)
  return d.isDirectory(q)
end
local function remove(p)
  local d, q = route(p)
  if q == "/" then return nil, "cannot remove a disk root" end
  return d.remove(q)
end
local function rename(a, b)
  local da, qa = route(a)
  local db, qb = route(b)
  if da ~= db then return nil, "cannot move between disks" end
  return da.rename(qa, qb)
end
local function makeDirectory(p)
  local d, q = route(p)
  return d.makeDirectory(q)
end
local sys = {
  gpu = gpu, W = W, H = H,
  component = component, computer = computer, bootaddr = bootaddr,
  readfile = readfile, writefile = writefile, loadfile = loadfile,
  list = list, exists = exists, isDirectory = isDirectory,
  remove = remove, rename = rename, makeDirectory = makeDirectory,
  free = computer.freeMemory, total = computer.totalMemory,
  shutdown = computer.shutdown,
}
say("stone's kernel 0.14: loading /boot/init.lua")
local init, err = loadfile("/boot/init.lua")
if not init then panic("/boot/init.lua: " .. tostring(err)) end
local co = coroutine.create(init)
local ok, e = coroutine.resume(co, sys)
if not ok then panic("init: " .. tostring(e)) end
while coroutine.status(co) ~= "dead" do
  local sig = {computer.pullSignal(1)}
  if sig[1] == "component_added" or sig[1] == "component_removed" then rescan() end
  local ok2, e2 = coroutine.resume(co, table.unpack(sig))
  if not ok2 then panic("init: " .. tostring(e2)) end
end
computer.shutdown()
