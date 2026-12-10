local peachy = require("lib/peachy/peachy")
local gamera = require("lib/gamera/gamera")

Player = {}
Player.__index = Player

-- the camera starts following a player once their head gets closer than this
-- (as a fraction of the screen height) to the top of the screen
CAMERA_TOP_MARGIN = 0.25

-- A player who has been to space may be anywhere across the sky, so their camera follows
-- them sideways as well, catching up at this rate (per second)
CAMERA_PAN_RATE = 4

-- Box2D limits how far a body may move in one physics step. At 60 steps per second
-- that capped players at 3600 px/s, and the jumps were tuned with that cap, so it's
-- kept explicitly now that physics runs in smaller steps.
MAX_PLAYER_SPEED = 3600

-- Out in space players slowly tumble: each flight picks a random direction and a speed
-- in this range (radians per second).
SPIN_SPEED_MIN, SPIN_SPEED_MAX = 0.3, 0.7

-- the tumbling sets in gently: it takes this long (seconds) to reach its full speed
SPIN_UP_TIME = 3

-- ... and this long to fade out again once out of space
SPIN_DOWN_TIME = 1

-- how quickly a tumbling player turns upright again once out of space, or turns their
-- feet towards the moon when it pulls on them (per second)
UPRIGHT_RATE = 3

-- the moon turns a player's feet towards it well before they land: fully from this
-- fraction of its pull on
MOON_GRIP = 1 / 3

-- Standing on the moon, the jump key works like on the trampoline: hold it to crouch,
-- let go to jump straight up from the surface. A full crouch gives this much speed
-- (pixels per second), enough to get away from the moon; a quick tap is just a hop.
MOON_JUMP_SPEED = 700

-- Swimming: floating in space the jump key (or a touch) makes a swimming stroke
-- instead. With the key, players swim wherever their tumbling happens to point them;
-- a touch pushes them towards the touched spot, and they slowly turn to face it. The player tucks in for a moment, then kicks off and gains this much speed
-- (pixels per second) towards wherever their head points just then, and glides.
SWIM_SPEED = 160
SWIM_TUCK_TIME = 0.12
SWIM_GLIDE_TIME = 0.4

-- how quickly a swimmer turns to face the way a touch sent them (per second), and how
-- long after the touch they keep facing that way before they start to tumble again
SWIM_TURN_RATE = 2.5
SWIM_AIM_TIME = 1.5

-- A player who swam back down out of space is steered over a trampoline while falling
-- (a spring, critically damped: this is its frequency), since they may have swum far
-- off to the side and there is nothing else to land on. It is the nearest trampoline,
-- see Player:pickHome.
HOMING_RATE = 2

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
    self.camX = nil -- world x at the centre of the strip; set by the first updateCamera
    self.camShift = 0 -- how far the camera has moved sideways from its place on the ground
    self.grounded = false
    self.angle = 0
    self.spin = nil -- tumbling speed, picked at random on entering space
    self.spinAmount = 0 -- 0 upright, 1 tumbling at full speed
    self.floating = false -- in space, without gravity
    self.fromSpace = false -- has been in space since the last landing
    self.swimTime = nil -- seconds into the current swimming stroke
    self.swimKicked = false
    self.swimAim = nil -- the angle a touch aimed the swimmer at, while it lasts
    self.swimAimTime = 0 -- seconds until they stop facing that way
    self.moonSolid = false -- whether the moon stops this player (see physicsStep)
    self.moonPull = 0 -- how strongly the moon pulls: 0 out of reach, 1 standing on it
    self.moonAngle = 0 -- the angle that points this player's feet at the moon
    self.onMoon = false -- standing on the moon
    self.moonCrouch = false -- crouching there, about to jump off

    if self.collider then
        self.collider:destroy()
    end

    -- main.lua hands out the trampoline (self.trampoline), the place to start on it
    -- (self.startX), the spot to keep to (self.homeOffset) and the way to face
    -- (self.dir) before calling this
    self.collider = world:newRectangleCollider(
        self.startX - self.width/2,
        self.trampoline.y - 100 - self.height/2,
        self.width, 
        self.height, 
        { collision_class = "player" })

    self.collider.fixture:setDensity(self.density)
    self.collider.body:resetMassData()

    self.collider:setFixedRotation(true)

    -- continuous collision against the (moving) trampoline mat, so fast players can't skip through it
    self.collider:setBullet(true)

    self.collider:setPreSolve(function(_, other, contact)
        if other.collision_class == 'moon' and not self.moonSolid then
            contact:setEnabled(false)
        end
    end)
end

function Player:destroy()
    self.collider:destroy()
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

    local mass = self.collider:getMass()

    -- the body turns with the sprite (it can't be knocked into a spin, though)
    self.collider:setAngle(self.angle)

    self.moonPull = 0
    self.onMoon = false

    if inSpace(GAME_H - py) then
        -- no gravity past the moon: whoever gets there coasts to a stop and floats
        self.collider:setGravityScale(0)
        self.collider:applyForce(-SPACE_DRAG * mass * dx, -SPACE_DRAG * mass * dy)

        -- the sky is as wide as the screen; nobody swims out of it
        local minX, maxX = self.height / 2, GAME_W - self.height / 2
        if px < minX or px > maxX then
            self.collider:setPosition(math.max(minX, math.min(maxX, px)), py)
            self.collider:setLinearVelocity((px < minX) and math.max(dx, 0) or math.min(dx, 0), dy)
        end

        -- The moon only becomes solid for a player who is floating clear of it. Someone
        -- jumping up from right underneath passes through it instead of bumping their
        -- head, and so does anyone falling back to the ground.
        local gap, ux, uy = moon:surfaceTo(px, py)
        if gap > math.sqrt(self.width * self.width + self.height * self.height) / 2 then
            self.moonSolid = true
        end

        -- the moon's own gentle gravity, strongest for someone standing on it
        if self.moonSolid then
            local feetGap = gap - self.height / 2
            self.moonPull = math.max(0, math.min(1, 1 - feetGap / MOON_PULL_RANGE))
            self.moonAngle = math.atan2(ux, -uy)
            self.onMoon = feetGap < 4

            local pull = mass * MOON_GRAVITY * self.moonPull
            self.collider:applyForce(-pull * ux, -pull * uy)
        end
    else
        self.moonSolid = false
        self.collider:setGravityScale(1)

        -- apply air drag in horizontal direction
        self.collider:applyForce(-5*dx, 0)

        if self.fromSpace then
            local pull = HOMING_RATE * HOMING_RATE * (self:homeX() - px) - 2 * HOMING_RATE * dx
            self.collider:applyForce(mass * pull, 0)
        end
    end
end

function Player:update(dt)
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

    local wasFloating = self.floating
    self.floating = inSpace(GAME_H - py)
    if self.floating then
        self.fromSpace = true
    else
        if wasFloating then
            self:pickHome()
        end
        self.moonCrouch = false
        if self.grounded then
            self.fromSpace = false
        end
    end

    self:updateSwim(dt)
    self:updateSpin(dt, self.floating)

    self:updateCamera(dt)
end

-- Floating in space, a player slowly starts to tumble in a random direction. Near the
-- moon they turn their feet towards it instead, and anywhere else they turn upright
-- again, so nobody lands on their head.
function Player:updateSpin(dt, floating)
    if floating and not self.spin then
        local speed = SPIN_SPEED_MIN + (SPIN_SPEED_MAX - SPIN_SPEED_MIN) * love.math.random()
        self.spin = (love.math.random() < 0.5) and -speed or speed
    elseif self.grounded then
        self.spin = nil -- the next trip to space tumbles its own way
    end

    -- how firmly something turns the player its way: the moon while it pulls, the
    -- ground once they are out of space, nothing while they float freely
    local grip = math.min(1, self.moonPull / MOON_GRIP)
    local tumbling = floating and grip == 0 and not self.swimAim

    local change = tumbling and dt / SPIN_UP_TIME or -dt / SPIN_DOWN_TIME
    self.spinAmount = math.max(0, math.min(1, self.spinAmount + change))

    local target, rate = 0, UPRIGHT_RATE
    if not floating then
        grip = 1 - self.spinAmount
    elseif self.swimAim then
        -- sent somewhere by a touch: slowly turn the head that way, whatever else is going on
        target, rate, grip = self.swimAim, SWIM_TURN_RATE, 1
    else
        target = self.moonAngle
    end

    -- turn the short way round
    local turn = 2 * math.pi
    target = target + math.floor((self.angle - target) / turn + 0.5) * turn
    local righting = (target - self.angle) * math.min(1, rate * dt)

    self.angle = self.angle + (self.spin or 0) * self.spinAmount * (1 - grip) * dt + grip * righting
end

-- Where on their trampoline a player belongs: the middle, or their own spot on the mat
-- when everybody shares one (self.homeOffset, handed out by main.lua).
function Player:homeX()
    return self.trampoline.x + self.homeOffset
end

-- Falling out of space, a player heads for the nearest trampoline, whoever else may
-- be using it: trampolines are shared, and some may be left empty.
function Player:pickHome()
    local px = self.collider:getX()
    local nearest = self.trampoline

    for _, t in ipairs(trampolines) do
        if math.abs(t.x - px) < math.abs(nearest.x - px) then
            nearest = t
        end
    end

    if nearest ~= self.trampoline then
        self.trampoline = nearest
        self.dir = nearest.dir
        seatPlayers()
    end
end

-- A swimming stroke: tuck in, kick off towards the head, glide. Only in space.
-- tx, ty (optional): a spot in the world to turn to and swim towards
function Player:swim(tx, ty)
    if self.swimTime then
        return
    end

    self.swimTime = 0
    self.swimKicked = false
    self.swimAim = nil

    if tx then
        local px, py = self.collider:getPosition()
        local dx, dy = tx - px, ty - py
        -- a touch right on the player points nowhere
        if dx * dx + dy * dy > 20 * 20 then
            self.swimAim = math.atan2(dx, -dy)
            self.swimAimTime = SWIM_AIM_TIME
        end
    end
end

function Player:updateSwim(dt)
    if not self.floating then
        self.swimTime, self.swimAim = nil, nil
        return
    end

    if self.swimAim then
        self.swimAimTime = self.swimAimTime - dt
        if self.swimAimTime <= 0 then
            self.swimAim = nil
        end
    end

    if not self.swimTime then
        return
    end

    self.swimTime = self.swimTime + dt

    if self.swimTime >= SWIM_TUCK_TIME and not self.swimKicked then
        self.swimKicked = true
        -- the sprite's head points up when its angle is 0, and angles turn clockwise.
        -- A touch pushes towards the touched spot, even before the swimmer faces it.
        local angle = self.swimAim or self.angle
        local push = self.collider:getMass() * SWIM_SPEED
        self.collider:applyLinearImpulse(push * math.sin(angle), -push * math.cos(angle))
    end

    if self.swimTime >= SWIM_TUCK_TIME + SWIM_GLIDE_TIME then
        self.swimTime = nil
    end
end

-- How a player in space looks: the animation to show and how much the sprite is
-- stretched along the body (negative: squashed). The stroke is made of the jumping
-- poses: crouched while tucking in, stretched out with the arms up while gliding.
function Player:swimPose()
    if self.moonCrouch then
        return self.animations.crouch, 0
    end
    if not self.swimTime then
        return self.animations.idle, 0
    end
    if self.swimTime < SWIM_TUCK_TIME then
        return self.animations.crouch, -0.1 * self.swimTime / SWIM_TUCK_TIME
    end
    local glide = (self.swimTime - SWIM_TUCK_TIME) / SWIM_GLIDE_TIME
    return self.animations.jump, 0.15 * (1 - glide)
end

-- Each player owns a vertical strip of the screen (set by setView). At ground level
-- every strip shows the same view, so the screen looks like one shared camera; once a
-- player gets close to the top of the screen their strip scrolls up to follow them.
-- In space players swim wherever they like, and their strip follows them sideways too.
-- So it does for a player whose trampoline is not in their strip, which happens when
-- several of them share one: every strip then shows the same trampoline.
function Player:setView(left, right)
    -- a strip that moved shows another part of the world: no gliding over from the old one
    if left ~= self.viewLeft or right ~= self.viewRight then
        self.camX = nil
    end

    self.viewLeft, self.viewRight = left, right
    self.camera:setWorld(0, -1e7, GAME_W, GAME_H + 1e7) -- the screen width may have changed
    self.camera:setWindow(left, 0, right - left, GAME_H)
    self:updateCamera(self.camX and 0)
end

-- dt: time since the last update, or nil to jump straight to where the camera belongs
function Player:updateCamera(dt)
    local h = GAME_H
    local px, py = self.collider:getPosition()
    local headY = py - self.height / 2

    self.camTop = math.min(0, headY - h * CAMERA_TOP_MARGIN)

    -- Normally the strip keeps its horizontal position, so neighbouring strips line up
    -- seamlessly. From space until they are back on a trampoline, it centres on the
    -- player instead, and after that on their trampoline if that is somewhere else (as
    -- far as the edges of the sky allow).
    local home = (self.viewLeft + self.viewRight) / 2
    local halfWidth = (self.viewRight - self.viewLeft) / 2
    local follow = nil
    if self.fromSpace then
        follow = px
    elseif self.trampoline.x - self.trampoline.width / 2 < self.viewLeft
        or self.trampoline.x + self.trampoline.width / 2 > self.viewRight then
        follow = self.trampoline.x
    end

    local target = home
    if follow then
        target = math.max(halfWidth, math.min(GAME_W - halfWidth, follow))
    end

    if dt and self.camX then
        self.camX = self.camX + (target - self.camX) * math.min(1, CAMERA_PAN_RATE * dt)
    else
        self.camX = target
    end
    self.camShift = self.camX - home

    self.camera:setPosition(self.camX, self.camTop + h / 2)
end

-- whether this player can show up in the world rectangle l, t, w, h; each split-screen
-- strip only draws what it can see
function Player:isVisible(l, t, w, h)
    local px = self.collider:getX()
    return px + self.height >= l and px - self.height <= l + w
end

function Player:draw()
    local px, py = self.collider:getPosition()

    local animation, stretch = self.currAnimation, 0
    if self.floating then
        animation, stretch = self:swimPose()
    end
    animation:draw(px, py, self.angle, self.dir * (1 - stretch / 2), 1 + stretch, self.width/2,  self.height/2)

    if debug then
        -- highest point reached so far
        dashLine(
            {
                x=self.trampoline.x - self.trampoline.width / 2,
                y=self.trampoline.y - self.best
            },
            {
                x=self.trampoline.x + self.trampoline.width / 2,
                y=self.trampoline.y - self.best
            },
            8, 8)

        drawCoords(px, py)
    end
end

function Player:keypressed(key)
    if key == self.slot.jumpKey then
        self:pressJump()
    end
end

-- start crouching; the longer it's held, the stronger the jump on release
-- (the jump key, or a finger / mouse button held down in this player's strip).
-- Floating in space there is nothing to jump off, so it makes a swimming stroke
-- instead; standing on the moon it is a crouch again.
-- tx, ty: for a touch, the spot in the world that was touched (swimmers head for it)
function Player:pressJump(tx, ty)
    if self.floating and not self.onMoon then
        self:swim(tx, ty)
        return
    end

    self.moonCrouch = self.onMoon

    self.currAnimation = self.animations.crouch
end

function Player:keyreleased(key)
    if key == self.slot.jumpKey then
        self:releaseJump()
    end
end

function Player:releaseJump()
    if self.moonCrouch then
        self.moonCrouch = false

        if self.onMoon then
            -- off the moon, head first; the rest of the flight looks like a swimming glide
            local push = self.collider:getMass() * MOON_JUMP_SPEED * self.holdCounter
            self.collider:applyLinearImpulse(push * math.sin(self.angle), -push * math.cos(self.angle))
            self.swimTime, self.swimKicked = SWIM_TUCK_TIME, true
        end
    elseif self.grounded and self.currAnimation == self.animations.crouch then
        local px, _ = self.collider:getPosition()
        local _, dy = self.collider:getLinearVelocity()

        local xOffsetDir = (self:homeX() - px) > 0 and 1 or -1

        -- the trampoline's push; stronger on easier difficulties
        local launch = difficulty:launchBoost() * math.min(self.holdCounter*-5000, self.holdCounter*-0.15*dy*dy)

        self.collider:applyLinearImpulse(self.holdCounter*500*math.random()*xOffsetDir, launch)
    end

    self.currAnimation = self.animations.idle
end

PlayerSlot = {}
PlayerSlot.__index = PlayerSlot

-- order: where the player's strip is on the screen, counted from the left
function PlayerSlot:new(order, jumpKey)
    local s = setmetatable({}, PlayerSlot)
    s.order = order
    s.jumpKey = jumpKey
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
