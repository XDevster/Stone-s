-- /apps/clock.lua: digital clock
local last
return {
  title = "Clock",
  w = 22, h = 5,
  draw = function(win)
    last = os.date("%H:%M:%S")
    win:set(math.floor((win.w - #last) / 2) + 1, 2, last)
    win:set(math.floor((win.w - 10) / 2) + 1, 4, os.date("%d.%m.%Y"), 0x555555)
  end,
  tick = function(win)
    local t = os.date("%H:%M:%S")
    if t ~= last then
      last = t
      win:set(math.floor((win.w - #t) / 2) + 1, 2, t)  -- draws only the digits
    end
  end,
}
