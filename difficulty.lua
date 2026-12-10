-- Difficulty setting, shown as three bars of growing height in the top-left corner
-- (like a signal meter): one lit bar is easy, all three lit is hard. Click or tap a bar
-- to pick that level, or press D to step through them.
--
-- The easier the level, the harder the trampoline throws a player who lets go of the
-- jump on it, so each bounce adds more height. Hard is the original tuning.

Difficulty = {}
Difficulty.__index = Difficulty

local lg = love.graphics

-- multiplier on the trampoline's push, per level (1 easy, 2 medium, 3 hard)
local LAUNCH_BOOST = {1.8, 1.3, 1.0}
local DEFAULT_LEVEL = 2

local MARGIN = 20
local BOX_W, BOX_H = 132, 112 -- same size as the head buttons
local GAP = 24
local BAR_W, BAR_GAP = 26, 12
local BAR_HEIGHTS = {28, 52, 76}

function Difficulty:new()
    return setmetatable({level = DEFAULT_LEVEL}, Difficulty)
end

function Difficulty:launchBoost()
    return LAUNCH_BOOST[self.level]
end

function Difficulty:set(level)
    self.level = math.max(1, math.min(#LAUNCH_BOOST, level))
end

function Difficulty:cycle()
    self:set(self.level % #LAUNCH_BOOST + 1)
end

-- top of the box: in the corner, or below the head buttons on screens too narrow for
-- both (and for the trampoline setting next to it, while that is there)
function Difficulty:top()
    local right = MARGIN + BOX_W
    if trampolineMode:isShown() then
        right = trampolineMode:rightEdge()
    end

    if countPlayers() > 0 and heads:leftEdge() < right + GAP then
        return heads:bottom() + GAP / 2
    end
    return MARGIN
end

-- left edge, bottom and height of bar i, in screen (virtual) coordinates
local function barRect(i, top)
    local barsW = #BAR_HEIGHTS * BAR_W + (#BAR_HEIGHTS - 1) * BAR_GAP
    local x = MARGIN + (BOX_W - barsW) / 2 + (i - 1) * (BAR_W + BAR_GAP)
    local bottom = top + BOX_H - 18
    return x, bottom, BAR_HEIGHTS[i]
end

-- the level whose bar is at x, y (anywhere in that bar's column of the box), or nil
function Difficulty:hit(x, y)
    local top = self:top()
    if x < MARGIN or x > MARGIN + BOX_W or y < top or y > top + BOX_H then
        return nil
    end
    for i in ipairs(BAR_HEIGHTS) do
        local bx = barRect(i, top)
        if x < bx + BAR_W + BAR_GAP / 2 then
            return i
        end
    end
    return #BAR_HEIGHTS
end

-- green for easy, yellow for medium, red for hard
local LEVEL_COLORS = {
    {0.45, 0.85, 0.35},
    {1.0, 0.8, 0.25},
    {0.95, 0.35, 0.3},
}

function Difficulty:draw()
    local top = self:top()

    lg.setColor(0.07, 0.03, 0.18, 0.45)
    lg.rectangle('fill', MARGIN, top, BOX_W, BOX_H, 14, 14)

    local lit = LEVEL_COLORS[self.level]
    for i in ipairs(BAR_HEIGHTS) do
        local x, bottom, h = barRect(i, top)
        if i <= self.level then
            lg.setColor(lit[1], lit[2], lit[3], 1)
        else
            lg.setColor(1, 1, 1, 0.25)
        end
        lg.rectangle('fill', x, bottom - h, BAR_W, h, 4, 4)
    end

    lg.setColor(1, 1, 1, 1)
end
