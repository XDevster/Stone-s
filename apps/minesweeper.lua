-- /apps/minesweeper.lua: Minesweeper for X.
-- Left click: open a cell. Right click: flag. Click a number that has enough flags
-- around it to open the rest. Click [:)] or press R for a new game. First click is safe.
local ROWS, COLS, MINES = 9, 9, 10
local FACE_X = 9

math.randomseed(math.floor(computer.uptime() * 1000))

local NUMBER_COLORS = { 0x1F4FBF, 0x2E8B2E, 0xCC2222, 0x00008B, 0x8B0000, 0x008B8B, 0x000000, 0x555555 }

local function newGame(win)
  local st = win.state
  st.g = {}
  for r = 1, ROWS do
    st.g[r] = {}
    for c = 1, COLS do
      st.g[r][c] = { mine = false, open = false, flag = false, n = 0 }
    end
  end
  st.opened, st.flags, st.time, st.t0 = 0, 0, 0, 0
  st.started, st.over, st.lost, st.won = false, false, false, false
end

local function neighbors(r, c)
  local out = {}
  for dr = -1, 1 do
    for dc = -1, 1 do
      if dr ~= 0 or dc ~= 0 then
        local nr, nc = r + dr, c + dc
        if nr >= 1 and nr <= ROWS and nc >= 1 and nc <= COLS then
          out[#out + 1] = { nr, nc }
        end
      end
    end
  end
  return out
end

-- Places the mines after the first click, keeping that cell and its neighbors safe
local function placeMines(st, sr, sc)
  local placed = 0
  while placed < MINES do
    local r, c = math.random(ROWS), math.random(COLS)
    local cell = st.g[r][c]
    if not cell.mine and not (math.abs(r - sr) <= 1 and math.abs(c - sc) <= 1) then
      cell.mine = true
      placed = placed + 1
    end
  end
  for r = 1, ROWS do
    for c = 1, COLS do
      local n = 0
      for _, p in ipairs(neighbors(r, c)) do
        if st.g[p[1]][p[2]].mine then n = n + 1 end
      end
      st.g[r][c].n = n
    end
  end
end

-- Opens a cell. Empty cells open their neighbors too
local function reveal(st, r, c)
  local stack = { { r, c } }
  while #stack > 0 do
    local p = table.remove(stack)
    local cell = st.g[p[1]][p[2]]
    if not cell.open and not cell.flag then
      cell.open = true
      st.opened = st.opened + 1
      if cell.n == 0 then
        for _, q in ipairs(neighbors(p[1], p[2])) do stack[#stack + 1] = q end
      end
    end
  end
end

local function lose(st, r, c)
  st.over, st.lost = true, true
  st.g[r][c].open = true
  st.g[r][c].boom = true
end

-- Opens the cells around a number once the right amount of flags is placed
local function chord(st, r, c)
  local ns = neighbors(r, c)
  local flags = 0
  for _, p in ipairs(ns) do
    if st.g[p[1]][p[2]].flag then flags = flags + 1 end
  end
  if flags ~= st.g[r][c].n then return end
  for _, p in ipairs(ns) do
    local nb = st.g[p[1]][p[2]]
    if not nb.flag and not nb.open then
      if nb.mine then lose(st, p[1], p[2]) return end
      reveal(st, p[1], p[2])
    end
  end
end

local function checkWin(st)
  if not st.over and st.opened == ROWS * COLS - MINES then
    st.over, st.won = true, true
    st.flags = MINES
  end
end

return {
  title = "Minesweeper",
  w = COLS * 2 + 2, h = ROWS + 2,
  noclear = true,   -- draw() paints every cell, so the window never flickers

  init = function(win)
    newGame(win)
  end,

  draw = function(win)
    local st = win.state
    -- header: mines left, face button, timer
    win:set(1, 1, string.rep(" ", win.w))
    win:set(2, 1, ("%02d"):format(math.max(0, MINES - st.flags)), 0xCC0000)
    local face = st.lost and "[:(]" or st.won and "[B)]" or "[:)]"
    win:set(FACE_X, 1, face, 0x000000, 0xC8C8C8)
    win:set(win.w - 3, 1, ("%03d"):format(st.time), 0xCC0000)
    -- field: every cell is two characters wide
    for r = 1, ROWS do
      win:set(1, r + 1, " ")
      for c = 1, COLS do
        local cell = st.g[r][c]
        local text, fg, bg
        if cell.open then
          if cell.mine then
            text, fg, bg = " *", 0xFFFFFF, 0xCC2222
          elseif cell.n > 0 then
            text, fg, bg = " " .. cell.n, NUMBER_COLORS[cell.n], 0xEFEFEF
          else
            text, fg, bg = "  ", 0x000000, 0xEFEFEF
          end
        elseif cell.flag then
          text, fg, bg = " F", 0xCC0000, 0xA8A8A8
        elseif st.over and cell.mine then
          text, fg, bg = " *", 0x000000, 0xA8A8A8
        else
          text, fg, bg = "  ", 0x000000, 0xA8A8A8
        end
        win:set(2 + (c - 1) * 2, r + 1, text, fg, bg)
      end
      win:set(2 + COLS * 2, r + 1, " ")
    end
    -- footer
    local msg = st.won and "You win!  R=new" or st.lost and "Boom!  R=new" or "L open  R flag"
    win:set(1, win.h, (" " .. msg .. string.rep(" ", win.w)):sub(1, win.w), 0x777777)
  end,

  click = function(win, x, y, button)
    local st = win.state
    if y == 1 and x >= FACE_X and x <= FACE_X + 3 then
      newGame(win)
      return true
    end
    if st.over or y < 2 or y > ROWS + 1 or x < 2 or x > COLS * 2 + 1 then return false end
    local r, c = y - 1, math.floor((x - 2) / 2) + 1
    local cell = st.g[r][c]
    if button == 1 then                          -- right click: flag
      if not cell.open then
        cell.flag = not cell.flag
        st.flags = st.flags + (cell.flag and 1 or -1)
      end
      return true
    end
    if cell.open then
      if cell.n > 0 then chord(st, r, c) end
    elseif not cell.flag then
      if not st.started then
        placeMines(st, r, c)
        st.started, st.t0 = true, computer.uptime()
      end
      if cell.mine then lose(st, r, c) else reveal(st, r, c) end
    end
    checkWin(st)
    return true
  end,

  key = function(win, char, code)
    if char == 114 or char == 82 then            -- R
      newGame(win)
      return true
    end
    return false
  end,

  tick = function(win)
    local st = win.state
    if st.started and not st.over then
      local t = math.min(999, math.floor(computer.uptime() - st.t0))
      if t ~= st.time then
        st.time = t
        win:set(win.w - 3, 1, ("%03d"):format(t), 0xCC0000)  -- draws only the digits
      end
    end
  end,
}
