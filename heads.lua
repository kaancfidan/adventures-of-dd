-- Character head buttons in the top-right corner during play: click or tap a head to
-- add that character to the game, or to take them out again (same as keys 1, 2, 3).

HeadButtons = {}
HeadButtons.__index = HeadButtons

local lg = love.graphics

local SCALE = 2          -- screen pixels per sprite pixel
local BOX_W, BOX_H = 132, 112
local GAP = 12
local MARGIN = 20

-- characters: list of player classes (with .id and .headHeight), in key order
function HeadButtons:new(characters)
    local h = setmetatable({heads = {}}, HeadButtons)

    for i, character in ipairs(characters) do
        local image = lg.newImage(string.format("assets/%s.png", character.id))
        local frameW = image:getWidth() / 3 -- idle, crouch, jump
        h.heads[i] = {
            character = character,
            image = image,
            quad = lg.newQuad(0, 0, frameW, character.headHeight, image:getDimensions()),
            w = frameW,
            h = character.headHeight,
        }
    end

    return h
end

-- top-left corner of button i, in screen (virtual) coordinates
function HeadButtons:boxPosition(i)
    local n = #self.heads
    local x = GAME_W - MARGIN - (n - i + 1) * BOX_W - (n - i) * GAP
    return x, MARGIN
end

-- left edge of the leftmost button
function HeadButtons:leftEdge()
    return (self:boxPosition(1))
end

-- index of the button at x, y, or nil
function HeadButtons:hit(x, y)
    for i in ipairs(self.heads) do
        local bx, by = self:boxPosition(i)
        if x >= bx and x <= bx + BOX_W and y >= by and y <= by + BOX_H then
            return i
        end
    end
end

-- playing: is this character in the game; canJoin: is there room to add them
function HeadButtons:draw(isPlaying, canJoin)
    for i, head in ipairs(self.heads) do
        local playing = isPlaying(head.character)
        local bx, by = self:boxPosition(i)

        lg.setColor(0.07, 0.03, 0.18, playing and 0.55 or 0.35)
        lg.rectangle('fill', bx, by, BOX_W, BOX_H, 14, 14)

        -- playing: full colour with a white frame; free: faded; no room left: more faded
        if playing then
            lg.setColor(1, 1, 1, 1)
        elseif canJoin then
            lg.setColor(0.75, 0.75, 0.8, 0.7)
        else
            lg.setColor(0.5, 0.5, 0.55, 0.35)
        end

        -- head centred horizontally, chin resting on the bottom of the box
        lg.draw(head.image, head.quad,
            math.floor(bx + BOX_W / 2), math.floor(by + BOX_H - 6),
            0, SCALE, SCALE, head.w / 2, head.h)

        if playing then
            lg.setColor(1, 1, 1, 0.9)
            lg.setLineWidth(4)
            lg.rectangle('line', bx, by, BOX_W, BOX_H, 14, 14)
            lg.setLineWidth(1)
        end
    end

    lg.setColor(1, 1, 1, 1)
end
