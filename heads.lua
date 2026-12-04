require "pixelfont"

-- Character heads in the top-right corner during play, each with its name underneath.
-- Everyone playing gets a bright head, in the same left-to-right order as on screen.
-- The characters who aren't playing share one faded head at the right end: the arrow
-- buttons beside it (or the left / right arrow keys) flip through them. Click or tap a
-- head to add that character, or to take them out again (same as the number keys).
-- When playing with a keyboard, each playing head also shows that player's jump key.

HeadButtons = {}
HeadButtons.__index = HeadButtons

local lg = love.graphics

local SCALE = 2          -- screen pixels per sprite pixel
local BOX_W, BOX_H = 132, 112
local GAP = 12
local MARGIN = 20
local ARROW_W = 34       -- the arrow buttons beside the faded head
local ARROW_GAP = 6
local NAME_GAP = 4       -- between a box and the name under it
local NAME_SCALE = 2
local KEY_GAP = 4        -- between a name and the jump key under it
local KEY_H = 30         -- height of a jump key cap

local NAME_STYLE = {
    fill = {{1, 1, 1}, {0.86, 0.91, 1}},
    outline = {0.07, 0.03, 0.18}, extrude = 1, extrudeColor = {0.07, 0.03, 0.18}, bold = true,
}

-- characters: list of player classes (with .id, .name and .headHeight), in key order
function HeadButtons:new(characters)
    local h = setmetatable({characters = characters, heads = {}, active = {}}, HeadButtons)

    for _, character in ipairs(characters) do
        local image = lg.newImage(string.format("assets/%s.png", character.id))
        local frameW = image:getWidth() / 3 -- idle, crouch, jump
        h.heads[character] = {
            image = image,
            quad = lg.newQuad(0, 0, frameW, character.headHeight, image:getDimensions()),
            w = frameW,
            h = character.headHeight,
            name = TextLine:new({{PixelFont.small, character.name, NAME_STYLE}}),
        }
    end

    h.choice = characters[1]
    h.keyLabels = {} -- text -> TextLine

    return h
end

-- the characters playing, left to right as on screen, and the names of their jump keys
-- (keys: character -> name, or nil when not playing with a keyboard); called every frame
function HeadButtons:setActive(active, keys)
    self.active = active
    self.keys = keys
    self:fixChoice(1)
end

function HeadButtons:keyLabel(text)
    if not self.keyLabels[text] then
        self.keyLabels[text] = TextLine:new({{PixelFont.small, text, NAME_STYLE}})
    end
    return self.keyLabels[text]
end

local function nameBottom()
    return MARGIN + BOX_H + NAME_GAP + PixelFont.small.height * NAME_SCALE + 4
end

-- is a jump key shown under any head
function HeadButtons:showsKeys()
    return self.keys ~= nil and #self.active > 0
end

function HeadButtons:isActive(character)
    for _, c in ipairs(self.active) do
        if c == character then
            return true
        end
    end
    return false
end

-- the characters not playing, in key order
function HeadButtons:inactive()
    local list = {}
    for _, c in ipairs(self.characters) do
        if not self:isActive(c) then
            table.insert(list, c)
        end
    end
    return list
end

-- if the faded head's character has joined the game, move on to the next one not playing
function HeadButtons:fixChoice(dir)
    if self.choice and not self:isActive(self.choice) then
        return
    end
    self:cycle(dir)
end

-- show the next (dir 1) or previous (dir -1) character who isn't playing on the faded head
function HeadButtons:cycle(dir)
    local n = #self.characters
    local start = 1
    for i, c in ipairs(self.characters) do
        if c == self.choice then
            start = i
        end
    end
    for step = 1, n do
        local c = self.characters[(start - 1 + step * dir) % n + 1]
        if not self:isActive(c) then
            self.choice = c
            return
        end
    end
    self.choice = nil -- everyone is playing
end

-- Everything in the corner, right to left: the faded head with its arrows, then the
-- playing heads. Each item: x, y, w, h and what clicking it does.
function HeadButtons:layout()
    local items = {}
    local x = GAME_W - MARGIN

    local function add(item)
        item.y, item.h = MARGIN, BOX_H
        x = x - item.w
        item.x = x
        table.insert(items, item)
    end

    if self.choice then
        local arrows = #self:inactive() > 1
        if arrows then
            add({w = ARROW_W, cycle = 1})
            x = x - ARROW_GAP
        end
        add({w = BOX_W, character = self.choice, playing = false})
        if arrows then
            x = x - ARROW_GAP
            add({w = ARROW_W, cycle = -1})
        end
        x = x - GAP
    end

    for i = #self.active, 1, -1 do
        add({w = BOX_W, character = self.active[i], playing = true})
        x = x - GAP
    end

    return items
end

-- left edge of the leftmost button
function HeadButtons:leftEdge()
    local left = GAME_W - MARGIN
    for _, item in ipairs(self:layout()) do
        left = math.min(left, item.x)
    end
    return left
end

-- lowest point of the buttons, their names and jump keys
function HeadButtons:bottom()
    if self:showsKeys() then
        return nameBottom() + KEY_GAP + KEY_H
    end
    return nameBottom()
end

-- What a click or tap at x, y does, or nil: {character = c} to add or remove c,
-- or {cycle = 1 / -1} to flip through the characters not playing
function HeadButtons:hit(x, y)
    for _, item in ipairs(self:layout()) do
        -- the name under a head counts as part of its button
        local bottom = item.character and nameBottom() or item.y + item.h
        if x >= item.x and x <= item.x + item.w and y >= item.y and y <= bottom then
            return item
        end
    end
end

-- a key cap with the key's name, centred on cx
function HeadButtons:drawKey(text, cx, y)
    local label = self:keyLabel(text)
    local w = label.width * NAME_SCALE + 16
    local x = math.floor(cx - w / 2)

    lg.setColor(0.07, 0.03, 0.18, 0.55)
    lg.rectangle('fill', x, y, w, KEY_H, 6, 6)
    lg.setColor(1, 1, 1, 0.9)
    lg.setLineWidth(2)
    lg.rectangle('line', x, y, w, KEY_H, 6, 6)
    lg.setLineWidth(1)

    lg.setColor(1, 1, 1, 1)
    label:drawCentered(cx, y + math.floor((KEY_H - PixelFont.small.height * NAME_SCALE) / 2) - 2, NAME_SCALE)
end

local function drawArrow(item, dir)
    lg.setColor(0.07, 0.03, 0.18, 0.35)
    lg.rectangle('fill', item.x, item.y, item.w, item.h, 10, 10)

    local cx, cy = item.x + item.w / 2, item.y + item.h / 2
    local s = 9
    lg.setColor(1, 1, 1, 0.85)
    lg.polygon('fill', cx + dir * s, cy, cx - dir * s, cy - s * 1.4, cx - dir * s, cy + s * 1.4)
end

-- canJoin: is there room to add the character on the faded head
function HeadButtons:draw(canJoin)
    for _, item in ipairs(self:layout()) do
        if item.cycle then
            drawArrow(item, item.cycle)
        else
            local head = self.heads[item.character]
            local bx, by = item.x, item.y

            lg.setColor(0.07, 0.03, 0.18, item.playing and 0.55 or 0.35)
            lg.rectangle('fill', bx, by, BOX_W, BOX_H, 14, 14)

            -- playing: full colour with a white frame; free: faded; no room left: more faded
            local tint
            if item.playing then
                tint = {1, 1, 1, 1}
            elseif canJoin then
                tint = {0.75, 0.75, 0.8, 0.7}
            else
                tint = {0.5, 0.5, 0.55, 0.35}
            end
            lg.setColor(tint)

            -- head centred horizontally, chin resting on the bottom of the box
            lg.draw(head.image, head.quad,
                math.floor(bx + BOX_W / 2), math.floor(by + BOX_H - 6),
                0, SCALE, SCALE, head.w / 2, head.h)

            head.name:drawCentered(bx + BOX_W / 2, by + BOX_H + NAME_GAP, NAME_SCALE)

            if item.playing then
                lg.setColor(1, 1, 1, 0.9)
                lg.setLineWidth(4)
                lg.rectangle('line', bx, by, BOX_W, BOX_H, 14, 14)
                lg.setLineWidth(1)

                local key = self.keys and self.keys[item.character]
                if key then
                    self:drawKey(key, bx + BOX_W / 2, nameBottom() + KEY_GAP)
                end
            end
        end
    end

    lg.setColor(1, 1, 1, 1)
end
