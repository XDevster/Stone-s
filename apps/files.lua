-- /apps/files.lua: file browser.
-- Left click: folder = enter, .lua = run, other file = edit.  Right click: edit.  Wheel scrolls
local sys = ...
local path = require("path")

local function entries(dir)
  local out = {}
  if dir ~= "/" then out[1] = { name = "..", dir = true } end
  local names = sys.list(dir) or {}
  table.sort(names)
  for _, n in ipairs(names) do
    out[#out + 1] = { name = (n:gsub("/$", "")), dir = n:sub(-1) == "/" }
  end
  return out
end

return {
  title = "Files",
  w = 44, h = 16,
  init = function(win)
    win.state.dir = "/"
    win.state.top = 0
    win.state.list = {}
  end,
  draw = function(win)
    local st = win.state
    st.list = entries(st.dir)
    win:fill(1, 1, win.w, 1, " ", 0x555555)
    win:set(2, 1, st.dir, 0xFFFFFF, 0x555555)
    for i = 1, win.h - 2 do
      local item = st.list[st.top + i]
      if item then
        if item.dir then
          win:set(2, i + 1, "[" .. item.name .. "]", 0x1F4FBF)
        else
          win:set(2, i + 1, item.name)
        end
      end
    end
    win:set(2, win.h, "L-click: open/run   R-click: edit", 0x777777)
  end,
  click = function(win, x, y, button)
    local st = win.state
    if y < 2 or y > win.h - 1 then return false end
    local item = st.list[st.top + y - 1]
    if not item then return false end
    local full = path.resolve(st.dir, item.name)
    if item.dir then
      st.dir = full
      st.top = 0
      return true
    end
    if button == 1 or not item.name:match("%.lua$") then
      sys.x.open("editor", full)
    else
      sys.x.run(full)
    end
    return false
  end,
  scroll = function(win, x, y, dir)
    local st = win.state
    local maxTop = math.max(0, #st.list - (win.h - 2))
    st.top = math.max(0, math.min(maxTop, st.top - dir))
    return true
  end,
}
