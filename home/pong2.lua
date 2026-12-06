-- /bin/pong.lua: Pong.  "pong" = you vs computer,  "pong 2" = two players on one keyboard.
-- Left player: W/S.  Right player (2-player mode): Up/Down.  Q quits.  First to 5 wins.
local sys, args = ...
local gpu, W, H = sys.gpu, sys.W, sys.H
local two = args[1] == "2"

local BLACK, WHITE = 0x000000, 0xFFFFFF
local TOP = 2                                           -- row 1 holds the score
local PH = math.max(3, math.floor((H - TOP + 1) / 5))   -- paddle height
local FRAME = 0.05                                      -- seconds per frame
local WIN = 5
local LX, RX = 2, W - 1                                 -- paddle columns

local pl, pr = 0, 0                                     -- paddle top rows
local bx, by, vx, vy = 0, 0, 0, 0                       -- ball position and speed
local sl, sr = 0, 0                                     -- score
local running = true
local ox, oy                                            -- ball cell drawn last frame
local opl, opr                                          -- paddle rows drawn last frame

local function box(x, y, w, h, color)
  gpu.setBackground(color)
  gpu.fill(x, y, w, h, " ")
end

local function clampPaddle(p)
  return math.max(TOP, math.min(H - PH + 1, p))
end

local function serve(dir)
  bx, by = W / 2, (TOP + H) / 2
  vx = dir
  vy = (math.random() < 0.5 and -1 or 1) * (0.2 + math.random() * 0.4)
end

local function drawScore()
  gpu.setBackground(BLACK)
  gpu.setForeground(WHITE)
  local s = sl .. "  :  " .. sr
  gpu.fill(1, 1, W, 1, " ")
  gpu.set(math.floor((W - #s) / 2) + 1, 1, s)
end

local function showCentered(text)
  gpu.setBackground(BLACK)
  gpu.setForeground(WHITE)
  gpu.set(math.max(1, math.floor((W - #text) / 2) + 1), math.floor(H / 2), text)
end

local function draw()
  if ox then box(ox, oy, 1, 1, BLACK) end
  if opl and opl ~= pl then box(LX, opl, 1, PH, BLACK) end
  if opr and opr ~= pr then box(RX, opr, 1, PH, BLACK) end
  box(LX, pl, 1, PH, WHITE)
  box(RX, pr, 1, PH, WHITE)
  ox = math.max(1, math.min(W, math.floor(bx + 0.5)))
  oy = math.max(TOP, math.min(H, math.floor(by + 0.5)))
  box(ox, oy, 1, 1, WHITE)
  opl, opr = pl, pr
end

-- Bounce off a paddle: the farther from the center it hits, the steeper the angle
local function hit(p, row)
  vy = vy + (row - (p + (PH - 1) / 2)) / PH * 1.2
  if vy > 1 then vy = 1 elseif vy < -1 then vy = -1 end
  vx = -vx
  if math.abs(vx) < 1.5 then vx = vx * 1.05 end
end

-- Moves the ball. Returns "left" or "right" when that side scores
local function step()
  bx, by = bx + vx, by + vy
  if by < TOP then by, vy = TOP, -vy end
  if by > H then by, vy = H, -vy end
  local row = math.floor(by + 0.5)
  if vx < 0 and bx <= LX + 1 then
    if row >= pl and row <= pl + PH - 1 and bx > LX - 1 then
      bx = LX + 1
      hit(pl, row)
    elseif bx <= 1 then
      return "right"
    end
  elseif vx > 0 and bx >= RX - 1 then
    if row >= pr and row <= pr + PH - 1 and bx < RX + 1 then
      bx = RX - 1
      hit(pr, row)
    elseif bx >= W then
      return "left"
    end
  end
end

-- The computer's paddle follows the ball, but only every second frame so it can be beaten
local function ai(frame)
  if frame % 2 ~= 0 then return end
  local center = pr + (PH - 1) / 2
  if by < center - 1 then
    pr = clampPaddle(pr - 1)
  elseif by > center + 1 then
    pr = clampPaddle(pr + 1)
  end
end

-- Reads the keyboard for one frame
local function pollInput()
  local deadline = computer.uptime() + FRAME
  while true do
    local left = deadline - computer.uptime()
    if left <= 0 then return end
    local ev, _, char, code = computer.pullSignal(left)
    if ev == "key_down" then
      if code == 16 or char == 113 then          -- Q
        running = false
        return
      elseif code == 17 then                     -- W: left paddle up
        pl = clampPaddle(pl - 2)
      elseif code == 31 then                     -- S: left paddle down
        pl = clampPaddle(pl + 2)
      elseif code == 200 then                    -- Up: right paddle (2 players) or left paddle
        if two then pr = clampPaddle(pr - 2) else pl = clampPaddle(pl - 2) end
      elseif code == 208 then                    -- Down
        if two then pr = clampPaddle(pr + 2) else pl = clampPaddle(pl + 2) end
      end
    end
  end
end

local function waitKey()
  repeat
    local ev = computer.pullSignal()
  until ev == "key_down"
end

local function pause(t)
  local deadline = computer.uptime() + t
  while computer.uptime() < deadline do
    computer.pullSignal(deadline - computer.uptime())
  end
end

-- Start
math.randomseed(math.floor(computer.uptime() * 1000))
gpu.setBackground(BLACK)
gpu.setForeground(WHITE)
gpu.fill(1, 1, W, H, " ")
pl = clampPaddle(math.floor(H / 2))
pr = pl
serve(1)
drawScore()
if two then
  showCentered("Left: W/S   Right: Up/Down   Q - quit.  Press any key")
else
  showCentered("W/S or Up/Down - move, Q - quit.  Press any key")
end
waitKey()
gpu.fill(1, TOP, W, H - TOP + 1, " ")

local frame = 0
while running do
  pollInput()
  if not running then break end
  frame = frame + 1
  if not two then ai(frame) end
  local scorer = step()
  if scorer then
    if scorer == "left" then sl = sl + 1 else sr = sr + 1 end
    drawScore()
    serve(scorer == "left" and 1 or -1)
  end
  draw()
  if scorer then
    if sl >= WIN or sr >= WIN then
      local text
      if two then
        text = sl >= WIN and "Left player wins!" or "Right player wins!"
      else
        text = sl >= WIN and "You win!" or "Computer wins!"
      end
      showCentered(text .. " Press any key")
      waitKey()
      running = false
    else
      pause(0.7)
    end
  end
end

gpu.setBackground(BLACK)
gpu.setForeground(WHITE)
sys.term.clear()
