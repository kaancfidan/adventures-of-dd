-- Procedurally generated sky decorations: clouds in the blue sky; stars and a moon in
-- space; planets and galaxies only beyond the moon. Everything lives in world
-- coordinates and is generated in chunks (one screen tall) from a fixed seed, so every
-- split-screen strip sees the same sky and it never runs out, however high someone jumps.

SkyDecor = {}
SkyDecor.__index = SkyDecor

local lg = love.graphics

local SEED = 20261203
local CLOUD_SPRITES = 12
local CLOUDS_PER_CHUNK = 7
local STARS_PER_CHUNK = 90
-- chances for a planet or galaxy. Plenty of them: each strip is only a slice of the
-- width, and a player floating above the moon sees just the lowest part of their sky.
local BODIES_PER_CHUNK = 10
local BODY_CHANCE = 0.3

local PLANET_PALETTES = {
    {{0.85, 0.55, 0.30}, {0.95, 0.75, 0.50}}, -- sandy bands
    {{0.30, 0.55, 0.85}, {0.50, 0.78, 0.95}}, -- icy blue
    {{0.75, 0.32, 0.28}, {0.92, 0.52, 0.40}}, -- red
    {{0.55, 0.40, 0.80}, {0.75, 0.60, 0.95}}, -- purple
    {{0.30, 0.68, 0.55}, {0.55, 0.85, 0.65}}, -- green
    {{0.90, 0.80, 0.45}, {0.98, 0.92, 0.65}}, -- yellow
}

local GALAXY_COLORS = {
    {0.75, 0.60, 1.00},
    {0.60, 0.75, 1.00},
    {1.00, 0.65, 0.85},
}

local STAR_TINTS = {
    {1.00, 1.00, 1.00},
    {1.00, 1.00, 1.00},
    {0.80, 0.88, 1.00},
    {1.00, 0.92, 0.75},
}

local function clamp(x, a, b)
    return math.max(a, math.min(b, x))
end

-- builds pixel-art image data; pixel(x, y) returns r, g, b, a or nil for transparent
local function makeImageData(w, h, pixel)
    local data = love.image.newImageData(w, h)
    data:mapPixel(function(x, y)
        local r, g, b, a = pixel(x + 0.5, y + 0.5)
        if not r then
            return 0, 0, 0, 0
        end
        return r, g, b, a or 1
    end)
    return data
end

local function makeImage(w, h, pixel)
    return lg.newImage(makeImageData(w, h, pixel))
end

-- Packs several image datas side by side into one texture. Sprites sharing a texture
-- are drawn in a single batch, which matters in the browser where every draw call is
-- expensive (and each split-screen strip draws the whole sky again).
local function makeAtlas(datas)
    local width, height = 0, 0
    for _, data in ipairs(datas) do
        width = width + data:getWidth() + 1 -- 1px gap so neighbours never bleed
        height = math.max(height, data:getHeight())
    end

    local atlasData = love.image.newImageData(width, height)
    local sprites, x = {}, 0
    for i, data in ipairs(datas) do
        local w, h = data:getWidth(), data:getHeight()
        atlasData:paste(data, x, 0, 0, 0, w, h)
        sprites[i] = {x = x, w = w, h = h}
        x = x + w + 1
    end

    local atlas = lg.newImage(atlasData)
    for _, sprite in ipairs(sprites) do
        sprite.image = atlas
        sprite.quad = lg.newQuad(sprite.x, 0, sprite.w, sprite.h, width, height)
    end
    return sprites
end

-- simple pixel shading for a sphere lit from the upper left
local function sphereLight(nx, ny)
    local nz = math.sqrt(math.max(0, 1 - nx * nx - ny * ny))
    return -0.55 * nx - 0.45 * ny + 0.7 * nz
end

local function shade(r, g, b, light)
    if light < 0.1 then
        return r * 0.5, g * 0.52, b * 0.68
    elseif light < 0.4 then
        return r * 0.78, g * 0.78, b * 0.85
    end
    return r, g, b
end

local function makeCloudData(rng)
    local w, h = rng:random(28, 56), rng:random(12, 20)
    local base = h - 1

    local blobs = {}
    local n = rng:random(3, 5)
    local minR = h
    for i = 1, n do
        local cx = w * (0.15 + 0.7 * (i - 0.5) / n) + (rng:random() - 0.5) * 4
        local r = math.min(h * (0.35 + 0.35 * rng:random()), cx, w - cx)
        local cy = math.max(r, base - r * (0.2 + 0.6 * rng:random()))
        blobs[i] = {cx, cy, r}
        minR = math.min(minR, r)
    end

    local left, right = blobs[1][1], blobs[n][1]

    return makeImageData(w, h, function(x, y)
        if y > base then
            return nil
        end

        local inside = x >= left and x <= right and y >= base - minR * 0.8
        local lit = false

        for _, blob in ipairs(blobs) do
            local dx, dy = x - blob[1], y - blob[2]
            if dx * dx + dy * dy <= blob[3] * blob[3] then
                inside = true
                lit = lit or dy < blob[3] * 0.3
            end
        end

        if not inside then
            return nil
        end

        if lit and y < base - 1 then
            return 1, 1, 1, 1
        end
        return 0.84, 0.90, 0.98, 1
    end)
end

local function makeMoon(rng, R)
    local size = 2 * R + 2
    local c = size / 2

    local craters = {}
    for i = 1, 8 do
        local angle, dist = rng:random() * 2 * math.pi, rng:random() * R * 0.75
        craters[i] = {c + math.cos(angle) * dist, c + math.sin(angle) * dist, R * (0.08 + 0.15 * rng:random())}
    end

    return makeImage(size, size, function(x, y)
        local dx, dy = x - c, y - c
        if dx * dx + dy * dy > R * R then
            return nil
        end

        local r, g, b = 0.92, 0.92, 0.84

        for _, cr in ipairs(craters) do
            local ex, ey = x - cr[1], y - cr[2]
            local d2 = ex * ex + ey * ey
            if d2 <= cr[3] * cr[3] then
                if d2 > (cr[3] * 0.6) ^ 2 and ex + ey > 0 then
                    r, g, b = 0.97, 0.97, 0.9 -- lit rim
                else
                    r, g, b = 0.72, 0.72, 0.66 -- crater floor
                end
            end
        end

        return shade(r, g, b, sphereLight(dx / R, dy / R))
    end)
end

local function makePlanet(rng)
    local R = rng:random(9, 24)
    local ringed = rng:random() < 0.35
    local ringA, ringB = R * 1.9, R * 0.45

    local w = ringed and math.ceil(2 * ringA) + 2 or 2 * R + 2
    local h = 2 * R + 2
    local cx, cy = w / 2, h / 2

    local palette = PLANET_PALETTES[rng:random(#PLANET_PALETTES)]
    local earthLike = rng:random() < 0.25
    local bands = rng:random(3, 7)
    local noiseSeed = rng:random() * 100
    local ringColor = {(palette[2][1] + 1) / 2, (palette[2][2] + 1) / 2, (palette[2][3] + 1) / 2}

    return makeImage(w, h, function(x, y)
        local dx, dy = x - cx, y - cy
        local inPlanet = dx * dx + dy * dy <= R * R

        if ringed then
            local rr = math.sqrt((dx / ringA) ^ 2 + (dy / ringB) ^ 2)
            -- the front half of the ring covers the planet, the back half hides behind it
            if rr > 0.68 and rr < 1 and (dy > 0 or not inPlanet) then
                local k = (rr > 0.8 and rr < 0.86) and 0.7 or 1
                return ringColor[1] * k, ringColor[2] * k, ringColor[3] * k, 1
            end
        end

        if not inPlanet then
            return nil
        end

        local nx, ny = dx / R, dy / R
        local r, g, b

        if earthLike then
            if math.abs(ny) > 0.82 then
                r, g, b = 0.95, 0.97, 1 -- ice caps
            elseif love.math.noise(nx * 2.5 + noiseSeed, ny * 2.5, noiseSeed) > 0.55 then
                r, g, b = 0.35, 0.70, 0.35 -- land
            else
                r, g, b = 0.25, 0.45, 0.85 -- ocean
            end
        else
            local wobble = (love.math.noise(nx * 3 + noiseSeed, ny * 3) - 0.5) * 1.2
            local col = math.sin((ny * bands + wobble) * math.pi) > 0 and palette[1] or palette[2]
            r, g, b = col[1], col[2], col[3]
        end

        return shade(r, g, b, sphereLight(nx, ny))
    end)
end

local function makeGalaxy(rng)
    local w = rng:random(40, 64)
    local squash = 0.35 + 0.3 * rng:random()
    local h = math.ceil(w * squash) + 2
    local R = w / 2 - 1
    local spin = rng:random() < 0.5 and 1 or -1
    local twist = 2 + 1.5 * rng:random()
    local col = GALAXY_COLORS[rng:random(#GALAXY_COLORS)]

    -- mapPixel visits pixels in a fixed order, so these sparkles are deterministic too
    return makeImage(w, h, function(x, y)
        local dx, dy = x - w / 2, (y - h / 2) / squash
        local r = math.sqrt(dx * dx + dy * dy) / R
        if r > 1 then
            return nil
        end

        local theta = math.atan2(dy, dx) * spin
        local arm = math.max(0, math.cos(2 * (theta - twist * math.log(r + 0.05))))
        local intensity = math.exp(-(r / 0.15) ^ 2) + 0.9 * arm * arm * (1 - r)

        if rng:random() < 0.03 then
            intensity = intensity + 0.5
        end

        if intensity > 0.75 then
            return 1, 1, 0.95, 1
        elseif intensity > 0.4 then
            return col[1], col[2], col[3], 0.9
        elseif intensity > 0.18 then
            return col[1] * 0.7, col[2] * 0.7, col[3] * 0.7, 0.55
        end
        return nil
    end)
end

-- groundY: world y of the ground; skyHeight/fadeHeight: where the blue sky starts
-- fading into space and over how long (the same values the sky shader uses);
-- moonHeight: how high above the ground the moon hangs
function SkyDecor:new(w, h, groundY, skyHeight, fadeHeight, moonHeight)
    local s = setmetatable({}, SkyDecor)

    s.w, s.h = w, h
    s.groundY = groundY
    s.skyHeight, s.fadeHeight = skyHeight, fadeHeight

    -- match the chunky pixels of the 640x360 background art
    s.pixelScale = math.max(1, math.floor(h / 360 + 0.5))
    s.chunkHeight = h

    -- heights above the ground where each kind of decoration shows up
    s.cloudMin, s.cloudMax = 0.45 * h, skyHeight + 0.45 * fadeHeight
    s.starMin = skyHeight + 0.1 * fadeHeight

    -- The moon is the only thing in the sky until a player gets up to it: planets and
    -- galaxies start just far enough above it to stay out of view until then (the
    -- camera shows CAMERA_TOP_MARGIN of a screen above a player's head; the rest is
    -- room for half a player and half a planet).
    s.bodyMin = moonHeight + CAMERA_TOP_MARGIN * h + 140

    local rng = love.math.newRandomGenerator(SEED)

    local cloudDatas = {}
    for i = 1, CLOUD_SPRITES do
        cloudDatas[i] = makeCloudData(rng)
    end
    s.cloudSprites = makeAtlas(cloudDatas)

    -- one big moon, off to the right: everybody has to swim over to it
    s.moon = {
        sprite = makeMoon(rng, 22),
        radius = 22, -- in pixels of the sprite
        x = 0.8 * w,
        y = groundY - moonHeight
    }

    s.chunks = {}
    s.chunkCount = 0

    return s
end

-- centre and radius of the moon, in world coordinates
function SkyDecor:moonCircle()
    return self.moon.x, self.moon.y, self.moon.radius * self.pixelScale
end

-- new screen width: decorations are spread over the width, so they are regenerated
function SkyDecor:resize(w)
    if w == self.w then
        return
    end
    self.w = w
    self.moon.x = 0.8 * w
    self.chunks = {}
    self.chunkCount = 0
end

-- how many of something to place in a chunk, keeping the density the same on any width
function SkyDecor:perChunk(count)
    return math.max(1, math.floor(count * self.w / 1920 + 0.5))
end

-- 0 in the blue sky, 1 in deep space
function SkyDecor:spaceness(y)
    return clamp((self.groundY - y - self.skyHeight) / self.fadeHeight, 0, 1)
end

function SkyDecor:generateChunk(index)
    local rng = love.math.newRandomGenerator(SEED + (index % 1000000) * 7919 + 1)
    local chunk = {clouds = {}, stars = {}, bodies = {}}
    local top = index * self.chunkHeight

    local function randomSpot()
        local y = top + rng:random() * self.chunkHeight
        return rng:random() * self.w, y, self.groundY - y
    end

    for _ = 1, self:perChunk(CLOUDS_PER_CHUNK) do
        local x, y, height = randomSpot()
        local sprite = self.cloudSprites[rng:random(#self.cloudSprites)]
        local flip = rng:random() < 0.5 and -1 or 1
        if height > self.cloudMin and height < self.cloudMax then
            table.insert(chunk.clouds, {sprite = sprite, x = x, y = y, flip = flip})
        end
    end

    for _ = 1, self:perChunk(STARS_PER_CHUNK) do
        local x, y, height = randomSpot()
        local star = {
            x = x, y = y,
            big = rng:random() < 0.12,
            tint = STAR_TINTS[rng:random(#STAR_TINTS)],
            phase = rng:random() * 2 * math.pi,
            speed = 1 + 3 * rng:random()
        }
        if height > self.starMin then
            table.insert(chunk.stars, star)
        end
    end

    for _ = 1, self:perChunk(BODIES_PER_CHUNK) do
        local x, y, height = randomSpot()
        if rng:random() < BODY_CHANCE and height > self.bodyMin then
            local sprite = (rng:random() < 0.35) and makeGalaxy(rng) or makePlanet(rng)
            table.insert(chunk.bodies, {sprite = sprite, x = x, y = y})
        end
    end

    return chunk
end

function SkyDecor:getChunk(index, now)
    local chunk = self.chunks[index]
    if not chunk then
        chunk = self:generateChunk(index)
        self.chunks[index] = chunk
        self.chunkCount = self.chunkCount + 1
    end
    chunk.lastUsed = now
    return chunk
end

-- forget chunks nobody has looked at for a while so memory stays bounded
function SkyDecor:evictOldChunks(now)
    if self.chunkCount < 64 then
        return
    end
    for index, chunk in pairs(self.chunks) do
        if chunk.lastUsed < now - 5 then
            self.chunks[index] = nil
            self.chunkCount = self.chunkCount - 1
        end
    end
end

-- sprite is either an Image or an atlas entry {image, quad, w, h}
local function spriteSize(sprite)
    if sprite.quad then
        return sprite.w, sprite.h
    end
    return sprite:getWidth(), sprite:getHeight()
end

-- skip sprites outside this strip: every draw costs, and each strip redraws the sky
function SkyDecor:isVisible(sprite, x, y, l, t, w, h)
    local sw, sh = spriteSize(sprite)
    local hw, hh = sw * self.pixelScale / 2, sh * self.pixelScale / 2
    return x + hw >= l and x - hw <= l + w and y + hh >= t and y - hh <= t + h
end

function SkyDecor:drawSprite(sprite, x, y, flip)
    local ps = self.pixelScale
    local sw, sh = spriteSize(sprite)
    if sprite.quad then
        lg.draw(sprite.image, sprite.quad, x, y, 0, (flip or 1) * ps, ps, sw / 2, sh / 2)
    else
        lg.draw(sprite, x, y, 0, (flip or 1) * ps, ps, sw / 2, sh / 2)
    end
end

-- l, t, w, h: the world rectangle visible through the current camera
function SkyDecor:draw(l, t, w, h)
    local now = love.timer.getTime()
    local ps = self.pixelScale

    -- one extra chunk on each side, since sprites can poke out of their chunk
    local chunks = {}
    for index = math.floor(t / self.chunkHeight) - 1, math.floor((t + h) / self.chunkHeight) + 1 do
        table.insert(chunks, self:getChunk(index, now))
    end

    for _, chunk in ipairs(chunks) do
        for _, star in ipairs(chunk.stars) do
            if star.x >= l - 2 * ps and star.x <= l + w + 2 * ps then
                local twinkle = 0.65 + 0.35 * math.sin(now * star.speed + star.phase)
                lg.setColor(star.tint[1], star.tint[2], star.tint[3], self:spaceness(star.y) * twinkle)
                if star.big then
                    lg.rectangle('fill', star.x - ps, star.y, 3 * ps, ps)
                    lg.rectangle('fill', star.x, star.y - ps, ps, 3 * ps)
                else
                    lg.rectangle('fill', star.x, star.y, ps, ps)
                end
            end
        end
    end

    for _, chunk in ipairs(chunks) do
        for _, body in ipairs(chunk.bodies) do
            if self:isVisible(body.sprite, body.x, body.y, l, t, w, h) then
                lg.setColor(1, 1, 1, self:spaceness(body.y))
                self:drawSprite(body.sprite, body.x, body.y)
            end
        end
    end

    local moon = self.moon
    if self:isVisible(moon.sprite, moon.x, moon.y, l, t, w, h) then
        lg.setColor(1, 1, 1, self:spaceness(moon.y))
        self:drawSprite(moon.sprite, moon.x, moon.y)
    end

    for _, chunk in ipairs(chunks) do
        for _, cloud in ipairs(chunk.clouds) do
            if self:isVisible(cloud.sprite, cloud.x, cloud.y, l, t, w, h) then
                lg.setColor(1, 1, 1, clamp(1 - 2.2 * self:spaceness(cloud.y), 0, 1))
                self:drawSprite(cloud.sprite, cloud.x, cloud.y, cloud.flip)
            end
        end
    end

    lg.setColor(1, 1, 1, 1)
    self:evictOldChunks(now)
end
