-- Hand-drawn bitmap fonts for logos and on-screen text, rendered into pixel-art images
-- with a banded gradient fill, a top highlight, an outline and an optional 3D extrude.

local utf8 = require("utf8")

PixelFont = {}

-- A glyph is a list of rows ('X' = filled) starting at row y of the font's cell.

-- big, bold mixed-case font: caps/ascenders on rows 0-10, x-height from row 3,
-- descenders down to row 13; accents sit on rows 0-1
PixelFont.big = {
    height = 14, spacing = 2, space = 5,
    gradTop = 0, gradBottom = 10,
    glyphs = {
        ["D"] = {y = 0, rows = {
            "XXXXXXX..",
            "XXXXXXXX.",
            "XX....XXX",
            "XX.....XX",
            "XX.....XX",
            "XX.....XX",
            "XX.....XX",
            "XX.....XX",
            "XX....XXX",
            "XXXXXXXX.",
            "XXXXXXX..",
        }},
        ["o"] = {y = 3, rows = {
            ".XXXXXX.",
            "XXXXXXXX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XXXXXXXX",
            ".XXXXXX.",
        }},
        ["ğ"] = {y = 0, rows = {
            ".XX..XX.",
            "..XXXX..",
            "........",
            ".XXXXXXX",
            "XXXXXXXX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XXXXXXXX",
            ".XXXXXXX",
            "......XX",
            "......XX",
            "XXXXXXXX",
            ".XXXXXX.",
        }},
        ["a"] = {y = 3, rows = {
            ".XXXXXX.",
            "XXXXXXXX",
            "......XX",
            ".XXXXXXX",
            "XXXXXXXX",
            "XX....XX",
            "XXXXXXXX",
            ".XXXXXXX",
        }},
        ["n"] = {y = 3, rows = {
            "XXXXXXX.",
            "XXXXXXXX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
        }},
        ["d"] = {y = 0, rows = {
            "......XX",
            "......XX",
            "......XX",
            ".XXXXXXX",
            "XXXXXXXX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XX....XX",
            "XXXXXXXX",
            ".XXXXXXX",
        }},
        ["e"] = {y = 3, rows = {
            ".XXXXXX.",
            "XXXXXXXX",
            "XX....XX",
            "XXXXXXXX",
            "XXXXXXXX",
            "XX......",
            "XXXXXXXX",
            ".XXXXXX.",
        }},
        ["i"] = {y = 0, rows = {
            "XX",
            "XX",
            "..",
            "XX",
            "XX",
            "XX",
            "XX",
            "XX",
            "XX",
            "XX",
            "XX",
        }},
        ["z"] = {y = 3, rows = {
            "XXXXXXXX",
            "XXXXXXXX",
            "....XXX.",
            "...XXX..",
            "..XXX...",
            ".XXX....",
            "XXXXXXXX",
            "XXXXXXXX",
        }},
    }
}

-- small caps font, 5x7 on rows 3-9; accents on rows 0-1
PixelFont.small = {
    height = 10, spacing = 1, space = 3,
    gradTop = 3, gradBottom = 9,
    glyphs = {
        ["A"] = {y = 3, rows = {".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"}},
        ["B"] = {y = 3, rows = {"XXXX.", "X...X", "X...X", "XXXX.", "X...X", "X...X", "XXXX."}},
        ["C"] = {y = 3, rows = {".XXXX", "X....", "X....", "X....", "X....", "X....", ".XXXX"}},
        ["D"] = {y = 3, rows = {"XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."}},
        ["E"] = {y = 3, rows = {"XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"}},
        ["F"] = {y = 3, rows = {"XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "X...."}},
        ["G"] = {y = 3, rows = {".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXX."}},
        ["Ğ"] = {y = 0, rows = {"X...X", ".XXX.", ".....", ".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXX."}},
        ["H"] = {y = 3, rows = {"X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"}},
        ["I"] = {y = 3, rows = {"XXX", ".X.", ".X.", ".X.", ".X.", ".X.", "XXX"}},
        ["İ"] = {y = 1, rows = {".X.", "...", "XXX", ".X.", ".X.", ".X.", ".X.", ".X.", "XXX"}},
        ["K"] = {y = 3, rows = {"X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"}},
        ["L"] = {y = 3, rows = {"X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"}},
        ["N"] = {y = 3, rows = {"X...X", "XX..X", "XX..X", "X.X.X", "X..XX", "X..XX", "X...X"}},
        ["O"] = {y = 3, rows = {".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."}},
        ["P"] = {y = 3, rows = {"XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."}},
        ["R"] = {y = 3, rows = {"XXXX.", "X...X", "X...X", "XXXX.", "X.X..", "X..X.", "X...X"}},
        ["S"] = {y = 3, rows = {".XXXX", "X....", "X....", ".XXX.", "....X", "....X", "XXXX."}},
        ["T"] = {y = 3, rows = {"XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."}},
        ["U"] = {y = 3, rows = {"X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."}},
        ["Ü"] = {y = 1, rows = {".X.X.", ".....", "X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."}},
        ["V"] = {y = 3, rows = {"X...X", "X...X", "X...X", "X...X", "X...X", ".X.X.", "..X.."}},
        ["Y"] = {y = 3, rows = {"X...X", "X...X", ".X.X.", "..X..", "..X..", "..X..", "..X.."}},
        ["Z"] = {y = 3, rows = {"XXXXX", "....X", "...X.", "..X..", ".X...", "X....", "XXXXX"}},
        ["1"] = {y = 3, rows = {"..X..", ".XX..", "..X..", "..X..", "..X..", "..X..", ".XXX."}},
        ["2"] = {y = 3, rows = {".XXX.", "X...X", "....X", "...X.", "..X..", ".X...", "XXXXX"}},
        ["3"] = {y = 3, rows = {"XXXX.", "....X", "....X", ".XXX.", "....X", "....X", "XXXX."}},
        ["4"] = {y = 3, rows = {"...X.", "..XX.", ".X.X.", "X..X.", "XXXXX", "...X.", "...X."}},
        ["5"] = {y = 3, rows = {"XXXXX", "X....", "XXXX.", "....X", "....X", "X...X", ".XXX."}},
        ["6"] = {y = 3, rows = {".XXX.", "X....", "X....", "XXXX.", "X...X", "X...X", ".XXX."}},
        ["7"] = {y = 3, rows = {"XXXXX", "....X", "...X.", "..X..", ".X...", ".X...", ".X..."}},
        ["8"] = {y = 3, rows = {".XXX.", "X...X", "X...X", ".XXX.", "X...X", "X...X", ".XXX."}},
        ["9"] = {y = 3, rows = {".XXX.", "X...X", "X...X", ".XXXX", "....X", "....X", ".XXX."}},
        [","] = {y = 8, rows = {".X", "X."}},
        ["-"] = {y = 6, rows = {"XXX"}},
    }
}

local function chars(text)
    local out = {}
    for _, code in utf8.codes(text) do
        table.insert(out, utf8.char(code))
    end
    return out
end

-- positions of the glyphs of text, in font pixels; returns the list and the total width
function PixelFont.layout(font, text, bold)
    local items, x, width = {}, 0, 0
    local extra = bold and 1 or 0

    for _, ch in ipairs(chars(text)) do
        if ch == " " then
            x = x + font.space
        else
            local glyph = font.glyphs[ch] or error("pixel font has no glyph for '" .. ch .. "'")
            local w = #glyph.rows[1] + extra
            table.insert(items, {char = ch, glyph = glyph, x = x, width = w})
            width = x + w
            x = x + w + font.spacing
        end
    end

    return items, width
end

local function maskOf(item, bold)
    local mask = {}
    for r, row in ipairs(item.glyph.rows) do
        local y = item.glyph.y + r - 1
        for c = 1, #row do
            if row:sub(c, c) == "X" then
                mask[y] = mask[y] or {}
                mask[y][c - 1] = true
                if bold then
                    mask[y][c] = true
                end
            end
        end
    end
    return mask
end

local function has(mask, x, y)
    local row = mask[y]
    return row ~= nil and row[x] == true
end

local function near(test, x, y)
    for dy = -1, 1 do
        for dx = -1, 1 do
            if test(x + dx, y + dy) then
                return true
            end
        end
    end
    return false
end

--[[
style:
  fill         list of colours, top to bottom (banded gradient over the font's cap height)
  highlight    colour for the top edge of every stroke (optional)
  outline      outline colour (optional)
  extrude      depth of the 3D extrude in pixels (optional)
  extrudeColor colour of the extrude's sides
  bold         thicken vertical strokes by one pixel
]]
local function renderGlyph(font, item, style)
    local o = style.outline and 1 or 0
    local d = style.extrude or 0
    local w, h = item.width + 2 * o, font.height + 2 * o + d

    -- glyph mask, in image coordinates
    local mask = {}
    for y, row in pairs(maskOf(item, style.bold)) do
        mask[y + o] = {}
        for x in pairs(row) do
            mask[y + o][x + o] = true
        end
    end

    local function inGlyph(x, y)
        return has(mask, x, y)
    end

    local function inExtrude(x, y)
        for k = 0, d do
            if has(mask, x, y - k) then
                return true
            end
        end
        return false
    end

    -- the counters of letters like o and D: empty pixels the outside can't reach
    local outside = {}
    local stack = {}
    for x = 0, w - 1 do
        table.insert(stack, {x, 0})
        table.insert(stack, {x, h - 1})
    end
    for y = 0, h - 1 do
        table.insert(stack, {0, y})
        table.insert(stack, {w - 1, y})
    end
    while #stack > 0 do
        local p = table.remove(stack)
        local x, y = p[1], p[2]
        if x >= 0 and y >= 0 and x < w and y < h and not inGlyph(x, y) then
            outside[y] = outside[y] or {}
            if not outside[y][x] then
                outside[y][x] = true
                table.insert(stack, {x + 1, y})
                table.insert(stack, {x - 1, y})
                table.insert(stack, {x, y + 1})
                table.insert(stack, {x, y - 1})
            end
        end
    end

    local fill = style.fill
    local span = font.gradBottom - font.gradTop + 1

    local data = love.image.newImageData(w, h)
    data:mapPixel(function(x, y)
        local c
        if inGlyph(x, y) then
            if style.highlight and not inGlyph(x, y - 1) then
                c = style.highlight
            else
                local band = math.floor((y - o - font.gradTop) / span * #fill)
                c = fill[math.max(0, math.min(#fill - 1, band)) + 1]
            end
        elseif not has(outside, x, y) then
            -- keep counters open, with just a shadow under their top edge
            if style.outline and inGlyph(x, y - 1) then
                c = style.outline
            end
        elseif o > 0 and near(inGlyph, x, y) then
            c = style.outline
        elseif d > 0 and inExtrude(x, y) then
            c = style.extrudeColor
        elseif o > 0 and d > 0 and near(inExtrude, x, y) then
            c = style.outline
        end

        if c then
            return c[1], c[2], c[3], c[4] or 1
        end
        return 0, 0, 0, 0
    end)

    return data, o
end

-- renders every glyph of text into its own image data so they can be animated separately;
-- each entry's x, y is where its image goes, in font pixels relative to the text's top-left
function PixelFont.renderGlyphs(font, text, style)
    local items, width = PixelFont.layout(font, text, style.bold)
    local glyphs = {}

    for _, item in ipairs(items) do
        local data, pad = renderGlyph(font, item, style)
        table.insert(glyphs, {data = data, x = item.x - pad, y = -pad})
    end

    return glyphs, width
end

-- Packs the glyphs' image data into one texture with a quad per glyph. Glyphs that share
-- a texture are drawn in one batch instead of one draw call each, which is expensive in
-- the browser.
local function packGlyphs(glyphs)
    local width, height = 0, 0
    for _, g in ipairs(glyphs) do
        width = width + g.data:getWidth() + 1 -- 1px gap so neighbours never bleed
        height = math.max(height, g.data:getHeight())
    end

    local atlasData = love.image.newImageData(math.max(1, width), math.max(1, height))
    local x = 0
    for _, g in ipairs(glyphs) do
        local w, h = g.data:getWidth(), g.data:getHeight()
        atlasData:paste(g.data, x, 0, 0, 0, w, h)
        g.quad = love.graphics.newQuad(x, 0, w, h, atlasData:getWidth(), atlasData:getHeight())
        g.data = nil
        x = x + w + 1
    end

    local atlas = love.graphics.newImage(atlasData)
    for _, g in ipairs(glyphs) do
        g.image = atlas
    end
end

-- A line of text made of differently styled words, e.g. {{font, "Doğa", style}, ...}.
-- Words are separated by the font's space.
TextLine = {}
TextLine.__index = TextLine

function TextLine:new(words)
    local l = setmetatable({glyphs = {}, width = 0, height = 0}, TextLine)

    for i, word in ipairs(words) do
        local font, text, style = word[1], word[2], word[3]
        if i > 1 then
            l.width = l.width + font.space
        end

        local glyphs, width = PixelFont.renderGlyphs(font, text, style)
        for _, g in ipairs(glyphs) do
            g.x = g.x + l.width
            g.word = i
            table.insert(l.glyphs, g)
        end

        l.width = l.width + width
        l.height = math.max(l.height, font.height)
    end

    packGlyphs(l.glyphs)

    return l
end

-- x, y: top-left on screen; scale: screen pixels per font pixel;
-- offset(i, glyph) can return an extra x, y (in font pixels) per glyph for animation
function TextLine:draw(x, y, scale, offset)
    for i, g in ipairs(self.glyphs) do
        local ox, oy = 0, 0
        if offset then
            ox, oy = offset(i, g)
        end
        love.graphics.draw(g.image, g.quad,
            math.floor(x + (g.x + ox) * scale + 0.5),
            math.floor(y + (g.y + oy) * scale + 0.5),
            0, scale, scale)
    end
end

-- same, centred horizontally on cx
function TextLine:drawCentered(cx, y, scale, offset)
    self:draw(math.floor(cx - self.width * scale / 2), y, scale, offset)
end
