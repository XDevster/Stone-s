-- /bin/shutdown.lua: power off
local sys = ...
say("shutting down...")
sys.shutdown(false)