require "skydecor"

Background = {}
Background.__index = Background

function Background:new()
    local b = setmetatable({}, Background)

    -- created here (not at require time) so the fullscreen size is already known
    local w, h = GAME_W, GAME_H

    -- read() also returns the size, which newShader would take as vertex code
    local skyShaderCode = love.filesystem.read("shaders/sky.glsl")
    b.skyShader = love.graphics.newShader(skyShaderCode)

    -- the ground is the bottom of the screen; blue sky up to 2 screens, then a long fade into space
    local groundY, skyHeight, fadeHeight = h, 2 * h, 5 * h

    b.skyShader:send("ground_y", groundY)
    b.skyShader:send("sky_height", skyHeight)
    b.skyShader:send("fade_height", fadeHeight)

    b.decor = SkyDecor:new(w, h, groundY, skyHeight, fadeHeight, MOON_HEIGHT)

    b.groundSprite = love.graphics.newImage("assets/background.png")
    b:resize(w, h)

    return b
end

-- The ground art always fills the screen height. On wide screens it is stretched to the
-- full width; on narrow ones (portrait phones) it keeps its proportions and the right
-- side is cut off instead of squashing the tree.
function Background:resize(w, h)
    self.scaleY = h / self.groundSprite:getHeight()
    self.scaleX = math.max(w / self.groundSprite:getWidth(), self.scaleY)
    self.decor:resize(w)
end

-- centre and radius of the moon, in world coordinates
function Background:moonCircle()
    return self.decor:moonCircle()
end

function Background:update(cameraPos)
end

-- l, t, w, h: the world rectangle visible through the current camera
function Background:draw(l, t, w, h)
    l = l or 0
    t = t or 0
    w = w or GAME_W
    h = h or GAME_H

    self.skyShader:send("camera_top", t)
    love.graphics.setShader(self.skyShader)
    love.graphics.rectangle("fill", l, t, w, h)
    love.graphics.setShader()

    self.decor:draw(l, t, w, h)

    love.graphics.draw(self.groundSprite, 0, 0, 0, self.scaleX, self.scaleY)
end
