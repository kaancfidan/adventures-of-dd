require "space"
require "player"
require "trampoline"
require "background"
require "title"
require "heads"
require "difficulty"
require "trampolinemode"

local gr = love.graphics

-- The game is drawn at a fixed virtual height and scaled to fit the window, so it looks
-- the same on any screen (sprites are fixed-size pixel art). 1080 is exactly 3x the
-- 640x360 background art. The virtual width follows the window's aspect ratio.
GAME_H = 1080
GAME_W = 1920

-- virtual pixels each player needs side by side: a 280px trampoline plus some room.
-- Narrow screens (tall windows, portrait phones) allow fewer players.
PLAYER_SPACING = 320

-- how much bigger a trampoline is drawn when it is the only one: a single player's, or
-- the one that several players share. Its art has 2x2 pixels, so at 1.5 they come out
-- 3x3, the same size as the background's.
BIG_TRAMPOLINE_SCALE = 1.5

-- at most this many play at once, however many characters there are and however wide
-- the screen is; there is one player slot (and jump key) for each
MAX_PLAYERS = 4

-- names of the jump keys, as printed on the keyboard
JUMP_KEY_LABELS = {space = "SPACE", ['return'] = "ENTER", tab = "TAB", backspace = "BACKSPACE"}

-- how the game is being played: 'keyboard' (jump keys) or 'touch' (each player holds
-- their own strip of the screen, so several can play at once); the last input decides
inputMode = 'keyboard'

-- after the window is resized, wait this long for it to settle before rebuilding the
-- layout, so dragging a window edge doesn't reset the players on every frame
local RESIZE_SETTLE_TIME = 0.2
local resizeTimer = nil

function love.load()
    -- a browser page can't go fullscreen by itself; it keeps the canvas size from conf.lua
    if love.system.getOS() ~= 'Web' then
        love.window.setFullscreen(true)
    end
    gr.setDefaultFilter('nearest', 'nearest')

    GAME_W = gameWidthForWindow()
    gameCanvas = newGameCanvas()

    local wf = require("lib/windfield/windfield")

    world = wf.newWorld(0, 981)

    world:addCollisionClass('trampoline')
    -- players pass through each other: in space they can all end up in the same spot
    world:addCollisionClass('player', {ignores = {'player'}})
    world:addCollisionClass('moon')

    playerOptions = {Doga, Deniz, Robin, Gloria, Nilufer, Levent}

    playerSlots = {
        PlayerSlot:new(4, 'backspace'), PlayerSlot:new(3, 'tab'), PlayerSlot:new(2, 'return'), PlayerSlot:new(1, 'space')
    }
    assert(#playerSlots == MAX_PLAYERS)

    players = {}
    trampolines = {} -- as many as there are players, though players can share one

    bg = Background:new()
    moon = Moon:new(bg:moonCircle())
    title = Title:new(bg)
    heads = HeadButtons:new(playerOptions)
    difficulty = Difficulty:new()
    trampolineMode = TrampolineMode:new()
end

function drawEverything(camX, camY, camW, camH)
    bg:draw(camX, camY, camW, camH)

    -- players stand inside the trampolines: behind the front of the net
    for _, t in ipairs(trampolines) do
        if t:isVisible(camX, camW) then
            t:drawBack()
        end
    end

    for _, p in pairs(players) do
        if p:isVisible(camX, camY, camW, camH) then
            p:draw()
        end
    end

    for _, t in ipairs(trampolines) do
        if t:isVisible(camX, camW) then
            t:drawFront()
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

-- The offscreen canvas the game is drawn to. In the browser (WebGL 1) LÖVE doesn't
-- offer 8-bit canvases and its default falls back to 4 bits per channel, which turns
-- the sky gradient into wide coloured bands. Use a half-float or sRGB canvas there.
local CANVAS_FORMATS = {'rgba8', 'rgba16f', 'srgba8'}

function newGameCanvas()
    local supported = gr.getCanvasFormats()
    for _, format in ipairs(CANVAS_FORMATS) do
        if supported[format] then
            return gr.newCanvas(GAME_W, GAME_H, {format = format})
        end
    end
    return gr.newCanvas(GAME_W, GAME_H)
end

-- the virtual width matching the window's aspect ratio
function gameWidthForWindow()
    local windowW, windowH = gr.getDimensions()
    return math.max(1, math.floor(GAME_H * windowW / windowH + 0.5))
end

function love.resize()
    resizeTimer = RESIZE_SETTLE_TIME
end

-- rebuild everything that depends on the screen width
function applyWindowSize()
    local width = gameWidthForWindow()
    if width == GAME_W then
        return
    end

    GAME_W = width
    gameCanvas = newGameCanvas()
    bg:resize(GAME_W, GAME_H)
    moon:moveTo(bg:moonCircle())
    title:resize(GAME_W, GAME_H)

    -- drop players that no longer fit, starting from the right
    while countPlayers() > maxPlayers() do
        local sorted = getPlayersLeftToRight()
        removePlayer(sorted[#sorted])
    end

    redistributePlayers()
end

function maxPlayers()
    return math.max(1, math.min(MAX_PLAYERS, math.floor(GAME_W / PLAYER_SPACING) - 1))
end

function countPlayers()
    local n = 0
    for _ in pairs(players) do
        n = n + 1
    end
    return n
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
        difficulty:draw()
    else
        for _, p in pairs(players) do
            p.camera:draw(drawEverything)
        end

        drawSplitLines()

        heads:draw(countPlayers() < maxPlayers() or maxPlayers() == 1)

        difficulty:draw()
        trampolineMode:draw()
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
    if resizeTimer then
        resizeTimer = resizeTimer - dt
        if resizeTimer <= 0 then
            resizeTimer = nil
            applyWindowSize()
        end
    end

    if #getActiveSlots() == 0 then
        title:update(dt)
    end

    physicsTime = math.min(physicsTime + dt, PHYSICS_STEP * MAX_PHYSICS_STEPS)

    while physicsTime >= PHYSICS_STEP do
        -- Box2D clears forces after every step, so they are re-applied each step
        for _, t in ipairs(trampolines) do
            t:applyForces()
        end
        for _, p in pairs(players) do
            p:physicsStep()
        end

        world:update(PHYSICS_STEP)
        physicsTime = physicsTime - PHYSICS_STEP
    end

    for _, t in ipairs(trampolines) do
        t:update(dt)
    end
    for _, p in pairs(players) do
        p:update(dt)
    end

    -- with a keyboard, each head shows its player's jump key
    local keys = nil
    if inputMode == 'keyboard' then
        keys = {}
        for _, c in ipairs(playerOptions) do
            local p = players[c.id]
            if p then
                keys[c] = JUMP_KEY_LABELS[p.slot.jumpKey] or p.slot.jumpKey:upper()
            end
        end
    end
    heads:setActive(getCharactersLeftToRight(), keys)

    world:setQueryDebugDrawing(debug)
end

function love.keypressed(key)
    inputMode = 'keyboard'

    if key >= '1' and key <= '9' then
        changePlayers(key)
        return
    end

    if key == '`' then
        debug = not debug
        return
    end

    if key == 'd' then
        difficulty:cycle()
        return
    end

    if key == 't' and trampolineMode:isShown() then
        trampolineMode:toggle()
        return
    end

    -- arrow keys: left / right flip through the faded head of characters not playing,
    -- up adds the one it shows
    if countPlayers() > 0 then
        if key == 'left' or key == 'right' then
            heads:cycle(key == 'left' and -1 or 1)
            return
        end
        if key == 'up' and heads.choice then
            toggleCharacter(heads.choice)
            return
        end
    end

    for _, p in pairs(players) do
        p:keypressed(key)
    end
end

-- Mouse and touch: the bars in the top-left corner set the difficulty, and the
-- trampolines next to them switch between one trampoline for everybody and one each. On the title,
-- click / tap a character to play; in the game, click a
-- head button to add or remove that character, or hold anywhere in a player's strip to
-- crouch and let go to jump (like holding their jump key). In space, a touch makes that
-- player swim towards it. Each finger (and the mouse)
-- remembers which player it is holding, so several kids can play on one touch screen.
local heldBy = {} -- pointer id -> player

function pointerPressed(id, windowX, windowY)
    local x, y = windowToGame(windowX, windowY)

    local level = difficulty:hit(x, y)
    if level then
        difficulty:set(level)
        return
    end

    if trampolineMode:hit(x, y) then
        trampolineMode:toggle()
        return
    end

    if countPlayers() == 0 then
        local index = title:characterAt(x, y)
        if index then
            changePlayers(index)
        end
        return
    end

    local button = heads:hit(x, y)
    if button then
        if button.cycle then
            heads:cycle(button.cycle)
        else
            toggleCharacter(button.character)
        end
        return
    end

    for _, p in pairs(players) do
        if x >= p.viewLeft and x < p.viewRight then
            -- a swimmer heads for the spot that was touched, as their strip shows it
            p:pressJump(p.camera:toWorld(x, y))
            heldBy[id] = p
            return
        end
    end
end

function pointerReleased(id)
    local p = heldBy[id]
    heldBy[id] = nil

    -- the player may have been removed in the meantime
    if p and players[p.id] == p then
        p:releaseJump()
    end
end

function love.mousepressed(x, y, button, istouch)
    -- touches also arrive as mouse events; they are handled by love.touchpressed
    if button == 1 and not istouch then
        pointerPressed('mouse', x, y)
    end
end

function love.mousereleased(x, y, button, istouch)
    if button == 1 and not istouch then
        pointerReleased('mouse')
    end
end

function love.touchpressed(id, x, y)
    inputMode = 'touch'
    pointerPressed(id, x, y)
end

function love.touchreleased(id)
    pointerReleased(id)
end

function love.keyreleased(key)
    for _, p in pairs(players) do
        p:keyreleased(key)
    end
end

-- toggle character number `key` (from the number keys or the title screen)
function changePlayers(key)
    local chosen = playerOptions[tonumber(key)]
    if chosen then
        toggleCharacter(chosen)
    end
end

-- add a character to the game, or take them out if they are playing
function toggleCharacter(chosen)
    if players[chosen.id] ~= nil then
        removePlayer(players[chosen.id])
    else
        if countPlayers() >= maxPlayers() then
            -- screen is full: on a one-player screen switch character, otherwise ignore
            if maxPlayers() > 1 then
                return
            end
            for _, p in pairs(players) do
                removePlayer(p)
            end
        end

        local slot = table.remove(playerSlots)
        local player = chosen:new(slot)

        players[player.id] = player
    end

    redistributePlayers()
end

function removePlayer(player)
    table.insert(playerSlots, player.slot)

    -- just so that the first available slot is always the left-most one
    table.sort(playerSlots, function(a, b)
        return a.order > b.order
    end)

    player:destroy()
    players[player.id] = nil
end

-- Start over with the players that are in the game now, in their order on the screen:
-- everybody on a trampoline of their own, or all of them side by side on a single one
-- (see trampolinemode.lua).
function redistributePlayers()
    for _, t in ipairs(trampolines) do
        t:destroy()
    end
    trampolines = {}

    local sorted = getPlayersLeftToRight()
    local n = #sorted

    -- the height of the mat is measured from the bottom, so the legs stand in the grass
    -- of the background art
    local function matY(scale)
        return GAME_H - 16 - TRAMPOLINE_LEGS * scale
    end

    if trampolineMode:isShared() then
        -- a bigger trampoline for everybody, unless the strips are too narrow to show it
        local scale = BIG_TRAMPOLINE_SCALE
        if 280 * scale > GAME_W / n then
            scale = 1
        end

        trampolines[1] = Trampoline:new(GAME_W / 2, matY(scale), 1, scale)

        -- spread over the mat, everybody facing the middle
        local spacing = math.min(110, 180 * scale / (n - 1))
        for i, p in ipairs(sorted) do
            p.trampoline = trampolines[1]
            p.dir = (i <= n / 2) and 1 or -1
            p.homeOffset = (i - (n + 1) / 2) * spacing
            p.startX = GAME_W / 2 + p.homeOffset
        end
    else
        -- spread the trampolines evenly; players start a little off centre. Somebody
        -- playing alone gets a bigger one.
        local scale = (n == 1) and BIG_TRAMPOLINE_SCALE or 1

        for i, p in ipairs(sorted) do
            trampolines[i] = Trampoline:new(i * GAME_W / (n + 1), matY(scale), (i == 1) and 1 or -1, scale)
            p.trampoline = trampolines[i]
            p.dir = trampolines[i].dir
            p.homeOffset = 0
            p.startX = trampolines[i].x - p.dir * 50
        end
    end

    for _, p in ipairs(sorted) do
        p:init()
    end

    layoutStrips()
end

-- Split the screen into one vertical strip per player. With a trampoline each, the
-- borders run halfway between the trampolines; with a shared one, which every strip
-- shows, the strips are all the same width.
-- Borders are rounded to whole pixels: the scissor truncates fractional rectangles, which
-- would otherwise leave a 1px undrawn (black) gap between neighbouring strips.
function layoutStrips()
    local sorted = getPlayersLeftToRight()
    local step = GAME_W / (#sorted + 1)

    local function border(i)
        if trampolineMode:isShared() then
            return math.floor(i * GAME_W / #sorted + 0.5)
        end
        return math.floor((i + 0.5) * step + 0.5)
    end

    for i, p in ipairs(sorted) do
        local left = (i == 1) and 0 or border(i - 1)
        local right = (i == #sorted) and GAME_W or border(i)
        p:setView(left, right)
    end
end

-- The strips are in the same order as the players' trampolines. So a player who came
-- down from space on another trampoline may move to another part of the screen, with
-- their touch area and their head button (jump keys stay with the players). Players
-- sharing a trampoline keep the order they had.
function seatPlayers()
    local sorted = getPlayersLeftToRight()

    local orders = {}
    for i, p in ipairs(sorted) do
        orders[i] = p.slot.order
    end

    table.sort(sorted, function(a, b)
        if a.trampoline.x ~= b.trampoline.x then
            return a.trampoline.x < b.trampoline.x
        end
        return a.slot.order < b.slot.order
    end)

    for i, p in ipairs(sorted) do
        p.slot.order = orders[i]
    end

    layoutStrips()
end

-- the players in the order of their strips on the screen
function getPlayersLeftToRight()
    local sorted = {}
    for _, p in pairs(players) do
        table.insert(sorted, p)
    end
    table.sort(sorted, function(a, b)
        return a.slot.order < b.slot.order
    end)
    return sorted
end

-- how far apart (in pixels, up or sideways) two neighbouring cameras must be for the split line to be fully visible
local SPLIT_LINE_FADE = 60

-- Draws a divider between neighbouring strips. It fades in as their cameras drift apart,
-- so while everyone is on the ground the screen looks like a single view.
function drawSplitLines()
    local sorted = getPlayersLeftToRight()

    for i = 2, #sorted do
        local a, b = sorted[i - 1], sorted[i]
        local apart = math.max(math.abs(a.camTop - b.camTop), math.abs(a.camShift - b.camShift))
        local alpha = math.min(1, apart / SPLIT_LINE_FADE)

        if alpha > 0 then
            -- mid grey so it stays visible against both the blue sky and black space
            gr.setColor(0.35, 0.35, 0.45, alpha)
            gr.rectangle('fill', b.viewLeft - 2, 0, 4, GAME_H)
        end
    end

    gr.setColor(1, 1, 1, 1)
end

-- the classes of the characters playing, left to right as on screen
function getCharactersLeftToRight()
    local characters = {}
    for _, p in ipairs(getPlayersLeftToRight()) do
        for _, c in ipairs(playerOptions) do
            if c.id == p.id then
                table.insert(characters, c)
            end
        end
    end
    return characters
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
