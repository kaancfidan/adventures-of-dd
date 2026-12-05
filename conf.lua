function love.conf(t)
    debug = false
    t.console = true

    t.window.title = "The Adventures of Doğa and Deniz"
    -- The desktop build switches to fullscreen. In the browser the canvas takes the size
    -- of the browser window (web/index.html sizes it with CSS, and a resizable window
    -- follows that), so these only matter for a plain desktop window.
    t.window.width = 1280
    t.window.height = 720
    t.window.resizable = true
end
