-- /bin/reboot.lua: restart the computer
local sys = ...
say("rebooting...")
sys.shutdown(true)