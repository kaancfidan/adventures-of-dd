-- Space starts at the moon: a player who gets up there leaves gravity behind, coasts to
-- a stop and floats, slowly tumbling. From there they swim (see player.lua), and fall
-- back to the ground once they swim down below the moon again.
--
-- Heights are measured upwards from the ground (the bottom of the screen), in pixels.

-- Where the moon hangs: six screens up. A full-speed launch (MAX_PLAYER_SPEED) tops out
-- a little above this, so only the best jumps make it into space.
MOON_HEIGHT = 6480

-- With no gravity nothing would slow a player down, so space brakes them gently: this
-- much of their speed is lost per second. They come to rest a little above the moon.
SPACE_DRAG = 1.5

-- whether a player at this height has left gravity behind
function inSpace(height)
    return height > MOON_HEIGHT
end

-- The moon pulls gently on players floating near it, so they drift down onto it feet
-- first and stand there. This is the pull right at its surface (pixels per second
-- squared; gravity on the ground is 981) ...
MOON_GRAVITY = 120

-- ... and it fades to nothing this far from the surface. A single swimming stroke is
-- only a hop on the moon; it takes a few in a row to swim away from it.
MOON_PULL_RANGE = 300

-- The moon as a thing to bump into and stand on: a round, fixed body in the physics
-- world, where the sky draws the moon.
Moon = {}
Moon.__index = Moon

function Moon:new(x, y, radius)
    local m = setmetatable({x = x, y = y, radius = radius}, Moon)

    m.collider = world:newCircleCollider(x, y, radius, {collision_class = 'moon'})
    m.collider:setType('static')

    return m
end

function Moon:moveTo(x, y)
    self.x, self.y = x, y
    self.collider:setPosition(x, y)
end

-- how far a point is from the moon's surface (negative inside the moon), and the
-- direction from the moon's centre to the point
function Moon:surfaceTo(px, py)
    local dx, dy = px - self.x, py - self.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 1e-6 then
        return -self.radius, 0, -1
    end
    return dist - self.radius, dx / dist, dy / dist
end
