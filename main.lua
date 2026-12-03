require "player"
require "trampoline"
require "background"
require "title"

local gr = love.graphics

-- The game is drawn at a fixed virtual height and scaled to fit the window, so it looks
-- the same on any screen (sprites are fixed-size pixel art). 1080 is exactly 3x the
-- 640x360 background art. The virtual width follows the window's aspect ratio.
GAME_H = 1080
GAME_W = 1920

function love.load()
    -- a browser page can't go fullscreen by itself; it keeps the canvas size from conf.lua
    if love.system.getOS() ~= 'Web' then
        love.window.setFullscreen(true)
    end
    gr.setDefaultFilter('nearest', 'nearest')

    local windowW, windowH = gr.getDimensions()
    GAME_W = math.floor(GAME_H * windowW / windowH + 0.5)
    gameCanvas = gr.newCanvas(GAME_W, GAME_H)

    local wf = require("lib/windfield/windfield")

    world = wf.newWorld(0, 981)

    world:addCollisionClass('trampoline')
    world:addCollisionClass('player')

    playerOptions = {Doga, Deniz, Robin}

    playerSlots = {PlayerSlot:new(3, 'tab'), PlayerSlot:new(2, 'return'), PlayerSlot:new(1, 'space')}

    players = {}

    love.mouse.setVisible(false)
    bg = Background:new()
    title = Title:new(bg)
end

function drawEverything(camX, camY, camW, camH)
    bg:draw(camX, camY, camW, camH)

    for _, p in pairs(players) do
        if p:isVisible(camX, camY, camW, camH) then
            p:draw()
        end
    end

    if debug then
        world:draw()
    end
end

function love.draw()
    gr.setCanvas(gameCanvas)
    gr.clear(0, 0, 0, 1)
    drawGame()
    gr.setCanvas()

    local scale, offsetX, offsetY = getGameViewport()

    -- crisp pixels when scaling up, smooth when scaling down so no pixel rows get dropped
    local filter = scale < 1 and 'linear' or 'nearest'
    if gameCanvas:getFilter() ~= filter then
        gameCanvas:setFilter(filter, filter)
    end

    gr.draw(gameCanvas, offsetX, offsetY, 0, scale, scale)
end

-- where the virtual screen goes in the window: fitted and centred (letterboxed if the
-- aspect ratio changed since start-up)
function getGameViewport()
    local windowW, windowH = gr.getDimensions()
    local scale = math.min(windowW / GAME_W, windowH / GAME_H)
    return scale, (windowW - GAME_W * scale) / 2, (windowH - GAME_H * scale) / 2
end

-- window coordinates (e.g. the mouse) to virtual screen coordinates
function windowToGame(x, y)
    local scale, offsetX, offsetY = getGameViewport()
    return (x - offsetX) / scale, (y - offsetY) / scale
end

function drawGame()
    local activeSlots = getActiveSlots()

    if #activeSlots == 0 then
        title:draw()
    else
        for _, p in pairs(players) do
            p.camera:draw(drawEverything)
        end

        drawSplitLines()
    end

    if debug then
        drawCrosshair(windowToGame(love.mouse.getPosition()))
    end
end

-- Physics runs in small fixed steps, independent of the frame rate. Big steps (slow
-- frames, or just high speeds) let players pass through the thin trampoline mat.
local PHYSICS_STEP = 1 / 240
local MAX_PHYSICS_STEPS = 30 -- if a frame takes longer than this, the game slows down instead
local physicsTime = 0

function love.update(dt)
    if #getActiveSlots() == 0 then
        title:update(dt)
    end

    physicsTime = math.min(physicsTime + dt, PHYSICS_STEP * MAX_PHYSICS_STEPS)

    while physicsTime >= PHYSICS_STEP do
        -- Box2D clears forces after every step, so they are re-applied each step
        for _, p in pairs(players) do
            p:physicsStep()
        end

        world:update(PHYSICS_STEP)
        physicsTime = physicsTime - PHYSICS_STEP
    end

    for _, p in pairs(players) do
        p:update(dt)
    end

    world:setQueryDebugDrawing(debug)
end

function love.keypressed(key)
    if key >= '1' and key <= '9' then
        changePlayers(key)
        return
    end

    if key == '`' then
        debug = not debug
        return
    end

    for _, p in pairs(players) do
        p:keypressed(key)
    end
end

function love.keyreleased(key)
    for _, p in pairs(players) do
        p:keyreleased(key)
    end
end

function changePlayers(key)
    local num = tonumber(key)

    if num > #playerOptions then
        return
    end

    local chosen = playerOptions[num]

    if players[chosen.id] ~= nil then
        local player = players[chosen.id]
        table.insert(playerSlots, player.slot)

        -- just so that the first available slot is always the left-most one
        table.sort(playerSlots, function(a, b)
            return a.order > b.order
        end)

        player:destroy()
        players[chosen.id] = nil
    else
        local slot = table.remove(playerSlots)
        local player = playerOptions[num]:new(slot)

        players[player.id] = player
    end

    redistributePlayers()
end

function redistributePlayers()
    local activeSlots = getActiveSlots()

    if #activeSlots == 0 then
        return
    end

    table.sort(activeSlots, function(a, b)
        return a.order > b.order
    end)

    local maxOrder = activeSlots[1].order

    local coords = {}
    local step = GAME_W / (maxOrder + 1)

    for i = 1, maxOrder do
        table.insert(coords, i * step)
    end

    for _, p in pairs(players) do
        p.slot.x = coords[p.slot.order]
        p.slot.dir = (p.slot.order == 1) and 1 or -1
        p:init()
    end

    -- split the screen into one vertical strip per player, borders halfway between trampolines.
    -- Borders are rounded to whole pixels: the scissor truncates fractional rectangles, which
    -- would otherwise leave a 1px undrawn (black) gap between neighbouring strips.
    local function border(x1, x2)
        return math.floor((x1 + x2) / 2 + 0.5)
    end

    local sorted = getPlayersLeftToRight()
    for i, p in ipairs(sorted) do
        local left = (i == 1) and 0 or border(sorted[i - 1].slot.x, p.slot.x)
        local right = (i == #sorted) and GAME_W or border(p.slot.x, sorted[i + 1].slot.x)
        p:setView(left, right)
    end
end

function getPlayersLeftToRight()
    local sorted = {}
    for _, p in pairs(players) do
        table.insert(sorted, p)
    end
    table.sort(sorted, function(a, b)
        return a.slot.x < b.slot.x
    end)
    return sorted
end

-- how far apart (in pixels) two neighbouring cameras must be for the split line to be fully visible
local SPLIT_LINE_FADE = 60

-- Draws a divider between neighbouring strips. It fades in as their cameras drift apart,
-- so while everyone is on the ground the screen looks like a single view.
function drawSplitLines()
    local sorted = getPlayersLeftToRight()

    for i = 2, #sorted do
        local a, b = sorted[i - 1], sorted[i]
        local alpha = math.min(1, math.abs(a.camTop - b.camTop) / SPLIT_LINE_FADE)

        if alpha > 0 then
            -- mid grey so it stays visible against both the blue sky and black space
            gr.setColor(0.35, 0.35, 0.45, alpha)
            gr.rectangle('fill', b.viewLeft - 2, 0, 4, GAME_H)
        end
    end

    gr.setColor(1, 1, 1, 1)
end

function getActiveSlots()
    local activeSlots = {}
    for _, p in pairs(players) do
        table.insert(activeSlots, p.slot)
    end
    return activeSlots
end

function drawCoords(x, y, size)
    size = size or 10

    gr.setColor(1, 0, 0, 1)
    gr.line(x, y, x + size, y)
    gr.setColor(0, 1, 0, 1)
    gr.line(x, y, x, y + size)
    gr.setColor(1, 1, 1, 1)
end

function drawCrosshair(x, y)
    gr.line(0, y, GAME_W, y)
    gr.line(x, 0, x, GAME_H)
end

function dashLine(p1, p2, dash, gap)
    local dy, dx = p2.y - p1.y, p2.x - p1.x
    local an, st = math.atan2(dy, dx), dash + gap
    local len = math.sqrt(dx * dx + dy * dy)
    local nm = (len - dash) / st
    
    gr.push()
        gr.translate(p1.x, p1.y)
        gr.rotate(an)
        for i = 0, nm do
            gr.line(i * st, 0, i * st + dash, 0)
        end
        gr.line(nm * st, 0, nm * st + dash, 0)
    gr.pop()
end
