require "skydecor"

Background = {}
Background.__index = Background

function Background:new()
    local b = setmetatable({}, Background)

    -- created here (not at require time) so the fullscreen size is already known
    local w = love.graphics.getWidth()
    local h = love.graphics.getHeight()

    -- read() also returns the size, which newShader would take as vertex code
    local skyShaderCode = love.filesystem.read("shaders/sky.glsl")
    b.skyShader = love.graphics.newShader(skyShaderCode)

    -- the ground is the bottom of the screen; blue sky up to 2 screens, then a long fade into space
    local groundY, skyHeight, fadeHeight = h, 2 * h, 5 * h

    b.skyShader:send("ground_y", groundY)
    b.skyShader:send("sky_height", skyHeight)
    b.skyShader:send("fade_height", fadeHeight)

    b.decor = SkyDecor:new(w, h, groundY, skyHeight, fadeHeight)

    b.groundSprite = love.graphics.newImage("assets/background.png")

    b.scaleX = w / b.groundSprite:getWidth()
    b.scaleY = h / b.groundSprite:getHeight()

    return b
end

function Background:update(cameraPos)
end

-- l, t, w, h: the world rectangle visible through the current camera
function Background:draw(l, t, w, h)
    l = l or 0
    t = t or 0
    w = w or love.graphics.getWidth()
    h = h or love.graphics.getHeight()

    self.skyShader:send("camera_top", t)
    love.graphics.setShader(self.skyShader)
    love.graphics.rectangle("fill", l, t, w, h)
    love.graphics.setShader()

    self.decor:draw(l, t, w, h)

    love.graphics.draw(self.groundSprite, 0, 0, 0, self.scaleX, self.scaleY)
end
