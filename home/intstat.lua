-- /bin/intstat.lua: checks the interrupt hook. Press Ctrl+C within 5 seconds.
local sys = ...
local t = sys.term
print("hook installed: " .. tostring(t.hooked))
print("interruptible:  " .. tostring(t.interruptible))
print("press Ctrl+C now (5 seconds)...")
local deadline = computer.uptime() + 5
while computer.uptime() < deadline do
  computer.pullSignal(0.5)
end
print("NOT interrupted. last key seen: " .. tostring(t.lastKey))
