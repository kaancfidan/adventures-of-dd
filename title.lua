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
    t.w, t.h = lg.getWidth(), lg.getHeight()
    t.time = 0

    -- screen pixels per font pixel, tuned for an 832 px tall screen
    t.px = function(n)
        return math.max(1, math.floor(n * t.h / 832 + 0.5))
    end

    -- where the characters' feet are: on the pavement of the background art
    t.ground = math.floor(t.h * 312 / 360)

    t.doga = loadSheet("doga", 3)
    t.deniz = loadSheet("deniz", 3)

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

    t.prompt = TextLine:new({{small, "PRESS 1, 2 OR 3 TO PLAY", {
        fill = {{1, 1, 1}, hex("#dce8ff")}, outline = NAVY, extrude = 1, extrudeColor = NAVY, bold = true
    }}})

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
    drawSprite(self.doga, 1, self.w / 2 - 70, self.ground)
    drawSprite(self.deniz, 1, self.w / 2 + 70, self.ground, -1)
    lg.pop()

    local S, s = self.px(8), self.px(4)
    local y = math.floor(self.h * 0.12)
    local logoX = math.floor(self.w / 2 - self.logo.width * S / 2)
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
        self.prompt:drawCentered(self.w / 2, math.floor(self.h * 0.52), self.px(3))
    end
end
