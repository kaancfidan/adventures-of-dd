-- How many trampolines a game with several players has: one for each (the default), or
-- a single one in the middle that they all share. Shown next to the difficulty bars
-- while more than one player is in the game, as a picture of what is picked now: click
-- or tap it, or press T, to switch to the other.

TrampolineMode = {}
TrampolineMode.__index = TrampolineMode

local lg = love.graphics

local MARGIN = 20
local BOX_W, BOX_H = 132, 112 -- same size as the difficulty box and the head buttons
local GAP = 12

function TrampolineMode:new()
    return setmetatable({shared = false}, TrampolineMode)
end

-- with one player there is nothing to choose
function TrampolineMode:isShown()
    return countPlayers() > 1
end

-- whether the game going on right now has everybody on one trampoline
function TrampolineMode:isShared()
    return self.shared and countPlayers() > 1
end

-- the box sits right of the difficulty box, and moves down with it on narrow screens
function TrampolineMode:left()
    return MARGIN + BOX_W + GAP
end

function TrampolineMode:rightEdge()
    return self:left() + BOX_W
end

-- changing it starts everybody over on the new trampolines
function TrampolineMode:set(shared)
    if shared ~= self.shared then
        self.shared = shared
        redistributePlayers()
    end
end

function TrampolineMode:toggle()
    self:set(not self.shared)
end

-- whether the point x, y is on the box
function TrampolineMode:hit(x, y)
    if not self:isShown() then
        return false
    end

    local left, top = self:left(), difficulty:top()
    return x >= left and x <= left + BOX_W and y >= top and y <= top + BOX_H
end

-- a little trampoline seen from the side: a mat on two legs, standing on baseY
local function drawTrampoline(cx, baseY, w, matH, legW, legH)
    lg.rectangle('fill', cx - w / 2, baseY - legH - matH, w, matH, 3, 3)
    lg.rectangle('fill', cx - w / 2 + 3, baseY - legH, legW, legH)
    lg.rectangle('fill', cx + w / 2 - 3 - legW, baseY - legH, legW, legH)
end

function TrampolineMode:draw()
    if not self:isShown() then
        return
    end

    local left, top = self:left(), difficulty:top()

    lg.setColor(0.07, 0.03, 0.18, 0.45)
    lg.rectangle('fill', left, top, BOX_W, BOX_H, 14, 14)

    -- the box shows what is picked now: one big trampoline, or several small ones
    lg.setColor(0.45, 0.75, 1.0, 1)

    local cx = left + BOX_W / 2
    if self.shared then
        drawTrampoline(cx, top + BOX_H / 2 + 22, 80, 14, 8, 28)
    else
        local baseY = top + BOX_H / 2 + 16
        drawTrampoline(cx - 27, baseY, 44, 10, 6, 18)
        drawTrampoline(cx + 27, baseY, 44, 10, 6, 18)
    end

    lg.setColor(1, 1, 1, 1)
end
