-- /apps/paint.lua: pick a color at the bottom, then click or drag in the canvas to draw
local colors = { 0x000000, 0xC83232, 0x32A852, 0x2A6BD1, 0xE6B422, 0xFFFFFF }

local function paintAt(win, x, y)
  local st = win.state
  if y >= win.h or x < 1 or x > win.w then return end
  st.cells[y] = st.cells[y] or {}
  st.cells[y][x] = st.color
  win:set(x, y, " ", nil, st.color)
end

return {
  title = "Paint",
  w = 36, h = 16,
  init = function(win)
    win.state.cells = {}
    win.state.color = colors[1]
  end,
  draw = function(win)
    local st = win.state
    win:clear(0xFFFFFF)
    for y, row in pairs(st.cells) do
      for x, c in pairs(row) do win:set(x, y, " ", nil, c) end
    end
    for i, c in ipairs(colors) do
      win:set(2 + (i - 1) * 5, win.h, st.color == c and " *** " or "     ", 0x888888, c)
    end
  end,
  click = function(win, x, y)
    if y == win.h then
      local i = math.floor((x - 2) / 5) + 1
      if colors[i] then win.state.color = colors[i] return true end
      return false
    end
    paintAt(win, x, y)
    return false
  end,
  drag = function(win, x, y)
    paintAt(win, x, y)
    return false
  end,
}
