require "pixelfont"

-- Title screen, shown while nobody is playing: the camera starts up in space and
-- glides down to the park, under a starry logo.

Title = {}
Title.__index = Title

local lg = love.graphics

-- how long the glide down from space takes, in seconds
local DESCENT = 7
-- how high up it starts, in screen heights (the moon is at about 6)
local START_HEIGHT = 6.4
-- distance between the characters standing in the park, when the screen is wide enough
local CHARACTER_SPACING = 80

local function hex(s)
    return {
        tonumber(s:sub(2, 3), 16) / 255,
        tonumber(s:sub(4, 5), 16) / 255,
        tonumber(s:sub(6, 7), 16) / 255,
    }
end

local NAVY = hex("#1d2b53")
local NIGHT = hex("#12082e")

local function smoothstep(x)
    x = math.max(0, math.min(1, x))
    return x * x * (3 - 2 * x)
end

local function makeImage(w, h, pixel)
    local data = love.image.newImageData(w, h)
    data:mapPixel(function(x, y)
        local c = pixel(x, y)
        if not c then
            return 0, 0, 0, 0
        end
        return c[1], c[2], c[3], c[4] or 1
    end)
    return lg.newImage(data)
end

local function makeSparkle()
    local rows = {
        "...X...",
        "...X...",
        "..XYX..",
        "XXYYYXX",
        "..XYX..",
        "...X...",
        "...X...",
    }
    local outer, inner = hex("#ffe680"), {1, 1, 1}
    return makeImage(7, 7, function(x, y)
        local c = rows[y + 1]:sub(x + 1, x + 1)
        if c == "X" then
            return outer
        elseif c == "Y" then
            return inner
        end
    end)
end

local function loadSheet(name, frames)
    local image = lg.newImage("assets/" .. name .. ".png")
    local fw, fh = image:getWidth() / frames, image:getHeight()
    local quads = {}
    for i = 1, frames do
        quads[i] = lg.newQuad((i - 1) * fw, 0, fw, fh, image:getDimensions())
    end
    return {image = image, quads = quads, w = fw, h = fh}
end

-- x: centre, bottom: where the feet are; frame 1 idle, 2 crouch, 3 jump
local function drawSprite(sheet, frame, x, bottom, flip)
    lg.draw(sheet.image, sheet.quads[frame], math.floor(x), math.floor(bottom), 0, flip or 1, 1, sheet.w / 2, sheet.h)
end

function Title:new(background)
    local t = setmetatable({}, Title)

    t.bg = background
    t.w, t.h = GAME_W, GAME_H
    t.time = 0

    -- screen pixels per font pixel, tuned for an 832 px tall screen
    t.px = function(n)
        return math.max(1, math.floor(n * t.h / 832 + 0.5))
    end

    -- where the characters' feet are: on the pavement of the background art
    t.ground = math.floor(t.h * 312 / 360)

    -- in the same order as the number keys (and playerOptions); clicking one picks it.
    -- gap: distance from the character before, in spacings (default 1); front: how many
    -- pixels lower the feet are, to stand in front of the others
    t.characters = {
        {sheet = loadSheet("doga", 3), flip = 1},
        {sheet = loadSheet("deniz", 3), flip = 1, gap = 0.65},    -- beside Doga, same way
        {sheet = loadSheet("robin", 3), flip = -1},
        {sheet = loadSheet("gloria", 3), flip = -1},
        {sheet = loadSheet("nilufer", 3), flip = -1},
        {sheet = loadSheet("levent", 3), flip = -1, gap = 0.5, front = 5}, -- in front of Nilufer
    }

    local big, small = PixelFont.big, PixelFont.small
    local ice = {
        fill = {{1, 1, 1}, hex("#d8f6ff"), hex("#9fe2ff"), hex("#62b8ff")},
        highlight = {1, 1, 1}, outline = NIGHT, extrude = 4, extrudeColor = hex("#6b34c9"),
    }
    local amber = {
        fill = {hex("#fff4c8"), hex("#ffe08a"), hex("#ffc54d")},
        outline = NIGHT, extrude = 4, extrudeColor = hex("#b06a1a"),
    }
    local lavender = {
        fill = {hex("#f0eaff"), hex("#c4b5ff")},
        outline = NIGHT, extrude = 1, extrudeColor = NIGHT, bold = true,
    }

    t.subtitle = TextLine:new({{small, "THE ADVENTURES OF", lavender}})
    t.logo = TextLine:new({{big, "Doğa", ice}, {big, "and", amber}, {big, "Deniz", ice}})

    -- the two prompts take turns: one for keyboards, one for mice and touch screens
    -- (the small font has no C, K, M or W, hence "tap" rather than "click")
    local promptStyle = {
        fill = {{1, 1, 1}, hex("#dce8ff")}, outline = NAVY, extrude = 1, extrudeColor = NAVY, bold = true
    }
    t.prompts = {
        TextLine:new({{small, "PRESS 1-" .. math.min(#t.characters, 9) .. " TO PLAY", promptStyle}}),
        TextLine:new({{small, "TAP A HERO TO PLAY", promptStyle}}),
    }

    -- sparkles twinkling around the logo, in font pixels relative to its top-left
    t.sparkle = makeSparkle()
    t.sparkles = {}
    local rng = love.math.newRandomGenerator(42)
    for i = 1, 9 do
        local side = i % 3
        table.insert(t.sparkles, {
            x = (i - 0.5) / 9 * (t.logo.width + 16) - 8 + (rng:random() - 0.5) * 6,
            y = side == 0 and -6 or (side == 1 and 19 or (rng:random() * 14 - 2)),
            phase = rng:random() * 2 * math.pi,
            speed = 1.5 + rng:random() * 2,
        })
    end

    return t
end

function Title:resize(w, h)
    self.w, self.h = w, h
    self.ground = math.floor(h * 312 / 360)
end

-- largest whole-pixel scale (at most `wanted`) at which `width` font pixels fit the screen
function Title:fitScale(wanted, width)
    return math.max(1, math.min(wanted, math.floor(self.w * 0.92 / width)))
end

-- how far character i stands from the first one, in spacings
function Title:offset(i)
    local total = 0
    for j = 2, i do
        total = total + (self.characters[j].gap or 1)
    end
    return total
end

-- distance between neighbouring characters: closer together on a narrow screen
function Title:spacing()
    return math.min(CHARACTER_SPACING, self.w * 0.95 / (self:offset(#self.characters) + 1))
end

-- where character i stands: x centre on screen
function Title:characterX(i)
    return self.w / 2 + (self:offset(i) - self:offset(#self.characters) / 2) * self:spacing()
end

-- Which character a click or tap at x, y (screen coordinates) picks, or nil. The targets
-- are generous columns around each character, since they are small on a phone. A tap
-- during the glide down from space skips it instead.
function Title:characterAt(x, y)
    if self.time < DESCENT then
        self.time = DESCENT
        return nil
    end

    if y < self.h * 0.6 then
        return nil
    end

    local best, bestDistance
    for i in ipairs(self.characters) do
        local distance = math.abs(x - self:characterX(i))
        if distance <= self:spacing() * 1.5 and (not best or distance < bestDistance) then
            best, bestDistance = i, distance
        end
    end
    return best
end

function Title:update(dt)
    self.time = self.time + dt
end

function Title:draw()
    local time = self.time

    -- world y at the top of the screen; 0 is the park
    local camTop = -START_HEIGHT * self.h * (1 - smoothstep(time / DESCENT))

    lg.push()
    lg.translate(0, -camTop)
    self.bg:draw(0, camTop, self.w, self.h)
    for i, c in ipairs(self.characters) do
        drawSprite(c.sheet, 1, self:characterX(i), self.ground + (c.front or 0), c.flip)
    end
    lg.pop()

    -- on narrow screens the logo shrinks to fit the width
    local S = self:fitScale(self.px(8), self.logo.width)
    local s = math.max(1, math.min(self.px(4), math.floor(S / 2)))
    local y = math.floor(self.h * 0.12)
    local logoX = math.floor(self.w / 2 - self.logo.width * S / 2)
    -- on narrow screens the logo reaches the left edge: keep it below the difficulty bars
    if logoX < 176 then
        y = math.max(y, 168)
    end
    local logoY = y + 13 * s

    for _, sp in ipairs(self.sparkles) do
        local k = math.sin(time * sp.speed + sp.phase)
        if k > 0 then
            local scale = (k > 0.6) and s or math.max(1, math.floor(s / 2))
            lg.draw(self.sparkle, math.floor(logoX + sp.x * S), math.floor(logoY + sp.y * S), 0, scale, scale, 3.5, 3.5)
        end
    end

    self.subtitle:drawCentered(self.w / 2, y, s)
    self.logo:draw(logoX, logoY, S)

    -- once down in the park, a blinking prompt
    if time > DESCENT and (time - DESCENT) % 1.2 < 0.8 then
        local prompt = self.prompts[math.floor((time - DESCENT) / 1.2) % #self.prompts + 1]
        prompt:drawCentered(self.w / 2, math.floor(self.h * 0.52), self:fitScale(self.px(3), prompt.width))
    end
end
