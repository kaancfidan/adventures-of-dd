local peachy = require("lib/peachy/peachy")
local gamera = require("lib/gamera/gamera")

Player = {}
Player.__index = Player

-- the camera starts following a player once their head gets closer than this
-- (as a fraction of the screen height) to the top of the screen
CAMERA_TOP_MARGIN = 0.25

-- Box2D limits how far a body may move in one physics step. At 60 steps per second
-- that capped players at 3600 px/s, and the jumps were tuned with that cap, so it's
-- kept explicitly now that physics runs in smaller steps.
MAX_PLAYER_SPEED = 3600

function Player:new(id, density, slot)
    local p = setmetatable({}, Player)
    p.id = id
    p.density = density
    p.slot = slot

    local sheet = love.graphics.newImage(string.format("assets/%s.png", id))
    local sheetJson = string.format("assets/%s.json", id)

    p.animations = {
        idle = peachy.new(sheetJson, sheet, "idle"),
        crouch = peachy.new(sheetJson, sheet, "crouch"),
        jump = peachy.new(sheetJson, sheet, "jump")
    }

    p.width = p.animations.idle:getWidth()
    p.height = p.animations.idle:getHeight()

    -- the world is open upwards so the camera can follow a player into the sky
    local w, h = GAME_W, GAME_H
    p.camera = gamera.new(0, -1e7, w, h + 1e7)
    p.camTop = 0 -- world y shown at the top of the screen; 0 is ground level
    p.viewLeft, p.viewRight = 0, w

    p.holdCounter = 0

    p.best = 0

    return p
end

function Player:init()
    self.currAnimation = self.animations.idle
    self.camTop = 0
    self.grounded = false

    if self.collider then
        self.collider:destroy()
    end

    self.collider = world:newRectangleCollider(
        self.slot.x - self.width/2 - self.slot.dir * 50,
        self.slot.y - self.height/2,
        self.width, 
        self.height, 
        { collision_class = "player" })

    self.collider.fixture:setDensity(self.density)
    self.collider.body:resetMassData()

    self.collider:setFixedRotation(true)

    -- continuous collision against the (moving) trampoline mat, so fast players can't skip through it
    self.collider:setBullet(true)

    if self.trampoline then
        self.trampoline:destroy()
    end

    self.trampoline = Trampoline:new(self.slot.x, self.slot.y + 100)
end

function Player:destroy()
    self.collider:destroy()
    self.trampoline:destroy()
end

function Player:isGrounded() 
    local colliders = world:queryRectangleArea(
        self.collider:getX() - self.width / 2,
        self.collider:getY() + self.height / 2, 
        self.width, 2, {'trampoline'})

    return #colliders > 0
end

-- called before every fixed physics step
function Player:physicsStep()
    self.trampoline:applyForces()

    local px, py = self.collider:getPosition()
    local dx, dy = self.collider:getLinearVelocity()

    local speed = math.sqrt(dx * dx + dy * dy)
    if speed > MAX_PLAYER_SPEED then
        dx, dy = dx * MAX_PLAYER_SPEED / speed, dy * MAX_PLAYER_SPEED / speed
        self.collider:setLinearVelocity(dx, dy)
    end

    -- last line of defence: if a player still ends up under the mat, put them back on top
    local _, matY = self.trampoline.collider:getPosition()
    if py > matY then
        self.collider:setPosition(px, matY - 5 - self.height / 2 - 1)
        self.collider:setLinearVelocity(dx, math.min(dy, 0))
    end

    -- apply air drag in horizontal direction
    self.collider:applyForce(-5*dx, 0)
end

function Player:update(dt)
    self.trampoline:update(dt)

    self.grounded = self:isGrounded()

    local px, py = self.collider:getPosition()
    local dx, dy = self.collider:getLinearVelocity()

    -- switch animation to jump if airborne
    if not self.grounded and self.currAnimation == self.animations.idle and dy < 0 then
        self.currAnimation = self.animations.jump
    end

    -- switch animation to idle if idling on the ground
    if self.grounded and dy >= 0 and self.currAnimation ~= self.animations.crouch then
        self.currAnimation = self.animations.idle
    end

    if self.currAnimation == self.animations.crouch then
        self.holdCounter = self.holdCounter + 2*dt
        self.holdCounter = math.min(self.holdCounter, 1)
    else
        self.holdCounter = 0
    end

    self.best = math.max(self.best, self.trampoline.y - py + self.height / 2)

    self.currAnimation:update(dt)

    self:updateCamera()
end

-- Each player owns a vertical strip of the screen (set by setView). At ground level
-- every strip shows the same view, so the screen looks like one shared camera; once a
-- player gets close to the top of the screen their strip scrolls up to follow them.
function Player:setView(left, right)
    self.viewLeft, self.viewRight = left, right
    self.camera:setWorld(0, -1e7, GAME_W, GAME_H + 1e7) -- the screen width may have changed
    self.camera:setWindow(left, 0, right - left, GAME_H)
    self:updateCamera()
end

function Player:updateCamera()
    local h = GAME_H
    local _, py = self.collider:getPosition()
    local headY = py - self.height / 2

    self.camTop = math.min(0, headY - h * CAMERA_TOP_MARGIN)

    -- the strip keeps its horizontal position, so neighbouring strips line up seamlessly
    self.camera:setPosition((self.viewLeft + self.viewRight) / 2, self.camTop + h / 2)
end

-- whether anything of this player (trampoline, sprite, best-height line) can show up
-- in the world rectangle l, t, w, h; each split-screen strip only draws what it can see
function Player:isVisible(l, t, w, h)
    local px, py = self.collider:getPosition()
    local tw = self.trampoline.width / 2
    local left = math.min(self.slot.x - tw, px - self.width)
    local right = math.max(self.slot.x + tw, px + self.width)
    return right >= l and left <= l + w
end

function Player:draw()
    self.trampoline:drawBack()

    local px, py = self.collider:getPosition()
    self.currAnimation:draw(px, py, 0, self.slot.dir, 1, self.width/2,  self.height/2)

    self.trampoline:drawFront()

    if debug then
        -- highest point reached so far
        dashLine(
            {
                x=self.slot.x - self.trampoline.width / 2,
                y=self.trampoline.y - self.best
            },
            {
                x=self.slot.x + self.trampoline.width / 2,
                y=self.trampoline.y - self.best
            },
            8, 8)

        drawCoords(px, py)
        drawCoords(self.slot.x, self.slot.y, 30)
    end
end

function Player:keypressed(key)
    if key == self.slot.jumpKey then
        self:pressJump()
    end
end

-- start crouching; the longer it's held, the stronger the jump on release
-- (the jump key, or a finger / mouse button held down in this player's strip)
function Player:pressJump()
    self.currAnimation = self.animations.crouch
end

function Player:keyreleased(key)
    if key == self.slot.jumpKey then
        self:releaseJump()
    end
end

function Player:releaseJump()
    if self.grounded and self.currAnimation == self.animations.crouch then
        local px, _ = self.collider:getPosition()
        local _, dy = self.collider:getLinearVelocity()

        local xOffsetDir = (self.slot.x - px) > 0 and 1 or -1

        -- the trampoline's push; stronger on easier difficulties
        local launch = difficulty:launchBoost() * math.min(self.holdCounter*-5000, self.holdCounter*-0.15*dy*dy)

        self.collider:applyLinearImpulse(self.holdCounter*500*math.random()*xOffsetDir, launch)
    end

    self.currAnimation = self.animations.idle
end

PlayerSlot = {}
PlayerSlot.__index = PlayerSlot

function PlayerSlot:new(order, jumpKey)
    local s = setmetatable({}, PlayerSlot)
    s.order = order
    s.jumpKey = jumpKey
    -- measured from the bottom so the trampoline legs stand in the grass of the background art
    s.y = GAME_H - 236

    -- dummy values to be filled
    s.x = 0
    s.dir = 1

    return s
end

Doga = setmetatable({}, {__index = Player})
Doga.__index = Doga
Doga.id = 'doga'
Doga.name = "DOĞA" -- in capitals: the small pixel font has no lower case
Doga.headHeight = 47 -- rows of the idle frame that show the head (for the head buttons)

function Doga:new(slot)
    return Player:new(Doga.id, 1, slot)
end

Deniz = setmetatable({}, {__index = Player})
Deniz.__index = Deniz
Deniz.id = 'deniz'
Deniz.name = "DENİZ" -- in capitals: the small pixel font has no lower case
Deniz.headHeight = 40

function Deniz:new(slot)
    return Player:new(Deniz.id, 2.2, slot)
end

Robin = setmetatable({}, {__index = Player})
Robin.__index = Robin
Robin.id = 'robin'
Robin.name = "ROBIN" -- in capitals: the small pixel font has no lower case
Robin.headHeight = 42

function Robin:new(slot)
    return Player:new(Robin.id, 1.5, slot)
end

Gloria = setmetatable({}, {__index = Player})
Gloria.__index = Gloria
Gloria.id = 'gloria'
Gloria.name = "GLORIA" -- in capitals: the small pixel font has no lower case
Gloria.headHeight = 47 -- same body as Doga's sprite

function Gloria:new(slot)
    return Player:new(Gloria.id, 1, slot)
end

Nilufer = setmetatable({}, {__index = Player})
Nilufer.__index = Nilufer
Nilufer.id = 'nilufer'
Nilufer.name = "NİLÜFER" -- in capitals: the small pixel font has no lower case
Nilufer.headHeight = 47 -- same body as Doga's sprite

function Nilufer:new(slot)
    return Player:new(Nilufer.id, 1, slot)
end

Levent = setmetatable({}, {__index = Player})
Levent.__index = Levent
Levent.id = 'levent'
Levent.name = "LEVENT" -- in capitals: the small pixel font has no lower case
Levent.headHeight = 41 -- same body as Deniz's sprite

function Levent:new(slot)
    return Player:new(Levent.id, 2.2, slot)
end
