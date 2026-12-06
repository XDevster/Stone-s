-- /bin/flash.lua: flash <file> writes a file to the EEPROM (BIOS)
--                 flash backup <file> saves the current EEPROM code to a file
local sys, args = ...
local path = sys.require("path")
local comp = sys.component

local eaddr = comp.list("eeprom")()
if not eaddr then say("flash: no EEPROM found") return end
local ee = comp.proxy(eaddr)

if args[1] == "backup" then
  if not args[2] then say("usage: flash backup <file>") return end
  local file = path.resolve(sys.cwd, args[2])
  local ok, err = sys.writefile(file, ee.get())
  if ok then say("EEPROM saved to " .. file) else say("flash: " .. tostring(err)) end
  return
end

if not args[1] then say("usage: flash <file>   or   flash backup <file>") return end

local file = path.resolve(sys.cwd, args[1])
local data, err = sys.readfile(file)
if not data then say("flash: " .. tostring(err)) return end

local size = ee.getSize()
if #data > size then
  say("flash: file is " .. #data .. " bytes, EEPROM holds " .. size)
  return
end

say("Flash EEPROM with " .. file .. " (" .. #data .. " bytes)? Type y to confirm")
if sys.term.read("") ~= "y" then say("flash: cancelled") return end

ee.set(data)
if ee.get() ~= data then
  say("flash: verify FAILED. Restore from your backup before rebooting")
  return
end
say("flash: done. Reboot to run the new BIOS")
