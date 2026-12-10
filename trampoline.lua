local peachy = require("lib/peachy/peachy")

Trampoline = {}
Trampoline.__index = Trampoline

-- sprite pixels from the mat up to the top of the sprite, and down to the feet
local MAT_OFFSET = 150
TRAMPOLINE_LEGS = 120

-- For a trampoline drawn at its sprite's size: how far the mat can sink, the spring
-- that pulls it back up and what slows it on the way down, and how far below where it
-- rests under whoever stands on it the mat is drawn stretched
local MAT_TRAVEL = 80
local MAT_STIFFNESS = 2500
local MAT_DAMPING = 200
local MAT_STRETCHED = 4

-- x, y: the middle of the mat
-- dir: which way players standing on it face (1 right, -1 left)
-- scale: how much bigger than its sprite it is drawn (and is); 1 if left out. A bigger
--        trampoline's mat is as heavy as a small one's, but softer: the same landing
--        sinks it that much deeper and takes that much longer, and throws the player
--        back up just as fast. It is drawn stretched that much further down, too.
function Trampoline:new(x, y, dir, scale)
    local t = setmetatable({}, Trampoline)
    t.x = x
    t.y = y
    t.dir = dir or 1
    t.scale = scale or 1

    local sheet = love.graphics.newImage("assets/trampoline.png")
    t.frontSprite = love.graphics.newImage("assets/trampoline_front.png")

    local sheetJson = "assets/trampoline.json"

    t.animations = {
        idle = peachy.new(sheetJson, sheet, "idle"),
        down = peachy.new(sheetJson, sheet, "down"),
        launch = peachy.new(sheetJson, sheet, "launch")
    }

    t.width = t.animations.idle:getWidth() * t.scale
    t.height = t.animations.idle:getHeight() * t.scale

    t.collider = world:newRectangleCollider(x - t.width / 2, y, t.width, 10, {
        collision_class = "trampoline"
    })

    for _, fixture in ipairs(t.collider.body:getFixtures()) do
        fixture:setDensity(1 / t.scale)
    end
    t.collider.body:resetMassData()

    t.stopper = world:newRectangleCollider(x - t.width / 2, y + MAT_TRAVEL * t.scale, t.width, 10, {
        collision_class = "trampoline"
    })

    t.stopper:setType('static')

    t.collider:setFixedRotation(true)

    t.currAnimation = t.animations.idle

    return t
end

function Trampoline:destroy()
    self.collider:destroy()
    self.stopper:destroy()
end

-- whether it can show up in a strip showing the world from x = l to l + w
function Trampoline:isVisible(l, w)
    return self.x + self.width / 2 >= l and self.x - self.width / 2 <= l + w
end

function Trampoline:drawBack()
    local s = self.scale
    self.currAnimation:draw(self.x, self.y, 0, s, s, self.width / s / 2, MAT_OFFSET)

    if debug then
        drawCoords(self.x, self.y)
    end
end

function Trampoline:drawFront()
    local s = self.scale
    love.graphics.draw(self.frontSprite, self.x, self.y, 0, s, s, self.width / s / 2, MAT_OFFSET - 40)
end

function Trampoline:stiffness()
    return MAT_STIFFNESS / (self.scale * self.scale)
end

-- how far the mat hangs down when it has come to rest under the players standing on it
function Trampoline:restSag()
    local load = self.collider:getMass()
    for _, p in pairs(players) do
        if p.trampoline == self and p.grounded then
            load = load + p.collider:getMass()
        end
    end

    local _, gravity = world:getGravity()
    return load * gravity / self:stiffness()
end

-- spring that pulls the mat back into place; called before every physics step
function Trampoline:applyForces()
    local px, py = self.collider:getPosition()
    local dx, dy = self.collider:getLinearVelocity()

    local fsx = 1000*(self.x - px)
    local fdx = -100*dx

    -- softer by the square of the scale, with the damping to match: the same bounce,
    -- only bigger and slower
    local fsy = self:stiffness() * (self.y - py)
    local fdy = -MAT_DAMPING / self.scale * math.max(0, dy)

    self.collider:applyForce(fsx+fdx, fsy+fdy)
end

function Trampoline:update(dt)
    local px, py = self.collider:getPosition()
    local dx, dy = self.collider:getLinearVelocity()

    if py > self.y + self:restSag() + MAT_STRETCHED * self.scale then
        self.currAnimation = self.animations.down
    elseif py < self.y - 2 and dy < 0 then
        self.currAnimation = self.animations.launch
    else
        self.currAnimation = self.animations.idle
    end

    self.currAnimation:update(dt)
end
