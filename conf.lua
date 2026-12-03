function love.conf(t)
    debug = false
    t.console = true

    t.window.title = "The Adventures of Doğa and Deniz"
    -- the desktop build switches to fullscreen; in the browser this is the canvas size
    t.window.width = 1280
    t.window.height = 720
end
