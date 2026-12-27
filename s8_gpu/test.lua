-- each GPU panel, the one in Lua and the one in C, shows its four tiles on the background, and keeps showing them after it pops out into a window of its own;
-- the panel in Lua also shows its title, which gpu draws as text; the shapes panels, in Lua and in C, show gpu's shapes, clips and styled text and an icon
-- of ui's, and the one in Lua a row of numbers that change at each draw, which pass gpu's kept texts

return {
  preset = "preset.lua",
  run = function(test)
    assert(test.panel(1).fault == nil, test.panel(1).fault)

    -- the colours at the middle of each tile, and in a corner of the panel
    local function check(id, message)
      local panel = test.rect(id)
      local side = math.floor(math.min(panel.width, panel.height) / 2)
      local left = panel.x + math.floor((panel.width - side) / 2)
      local top = panel.y + math.floor((panel.height - side) / 2)
      local a, b = side / 4, side * 3 / 4

      test.match(test.pixel(left + a, top + a), "#BF616A", message .. ": the top-left tile")
      test.match(test.pixel(left + b, top + a), "#A3BE8C", message .. ": the top-right tile")
      test.match(test.pixel(left + a, top + b), "#EBCB8B", message .. ": the bottom-left tile")
      test.match(test.pixel(left + b, top + b), "#5E81AC", message .. ": the bottom-right tile")
      -- the group's corners are rounded, so the background is read a little inside the bottom-left corner
      test.match(test.pixel(panel.x + 8, panel.y + panel.height - 8), "#1B2A4A", message .. ": the background")
    end

    check(1, "the panel in Lua")

    -- the title's letters cover part of a line through them, and the background shows between them
    local panel = test.rect(1)
    local letters, gaps = 0, 0

    for x = panel.x + 8, panel.x + 100 do
      if test.pixel(x, panel.y + 16) == "#1B2A4A" then gaps = gaps + 1 else letters = letters + 1 end
    end

    assert(letters > 10 and gaps > 10, ("the title of the panel in Lua: %d pixels of letters and %d of background"):format(letters, gaps))

    -- gpu's shapes, in Lua and in C: inside each shape its colour, and the background where a shape leaves it, inside a rounded corner,
    -- inside a ring or an outline, and outside a clip
    local BACKGROUND = "#1B2A4A"

    local function shapes(id, message)
      local panel = test.rect(id)
      assert(test.panel(id).fault == nil, test.panel(id).fault)
      -- the tests' windows have a scale of 1, so layout units are pixels
      local function at(x, y) return test.pixel(panel.x + x, panel.y + y) end
      local function is(x, y, color, what) test.match(at(x, y), color, ("%s: %s"):format(message, what)) end

      is(40, 30, "#BF616A", "the rounded rectangle's middle")
      is(11, 11, BACKGROUND, "outside the rounded rectangle's corner")
      is(110, 12, "#A3BE8C", "the rounded edge")
      is(110, 30, BACKGROUND, "inside the rounded edge")
      is(40, 80, "#EBCB8B", "the circle's middle")
      is(23, 63, BACKGROUND, "outside the circle")
      is(110, 62, "#5E81AC", "the ring")
      is(110, 80, BACKGROUND, "inside the ring")
      is(151, 30, "#88C0D0", "the outline")
      is(170, 30, BACKGROUND, "inside the outline")
      is(160, 85, "#B48EAD", "inside the clip")
      is(180, 85, BACKGROUND, "outside the clip")
      is(160, 65, "#D08770", "inside both clips")
      is(180, 65, BACKGROUND, "inside the inner clip, outside the outer one")
      is(100, 140, BACKGROUND, "below the clips")
      -- ui's icon stop, a square that fills ten of its picture's sixteen units, drawn in a square of 32
      is(96, 128, "#EBCB8B", "the icon's middle")
      is(83, 115, BACKGROUND, "the icon's corner")

      -- the panel in Lua draws a pipeline over the whole surface inside a clip, which keeps it to the clip
      if id == 3 then
        -- the shader writes 128 of 255 exactly, which every driver keeps; a half rounds either way
        is(215, 30, "#008080", "the pipeline, inside its clip")
        is(240, 30, BACKGROUND, "the pipeline, right of its clip")
        is(215, 60, BACKGROUND, "the pipeline, below its clip")
        -- a pipeline samples the sharp texture by its filter too
        is(268, 80, "#BF616A", "the pipeline's sharp texture, left of the middle")
        is(271, 80, "#5E81AC", "the pipeline's sharp texture, right of the middle")
        test.match(test.panel(3).state.filters, { "nearest", "linear" }, "the textures' filters")
      end

      -- a texture of a red and a blue pixel drawn 40 wide: with "nearest", each half is one colour up to the middle; with "linear", they blend
      -- across the middle
      is(268, 20, "#BF616A", "the sharp texture's left half, by the middle")
      is(271, 20, "#5E81AC", "the sharp texture's right half, by the middle")
      is(252, 50, "#BF616A", "the smooth texture's left edge")
      local blended = at(270, 50)
      assert(blended ~= "#BF616A" and blended ~= "#5E81AC", ("%s: the smooth texture's middle is %s, not a blend"):format(message, blended))

      -- the bold text covers more pixels than the same text in the font itself
      local function covered(top)
        local count = 0
        for y = top, top + 18 do
          for x = 10, 70 do
            if at(x, y) ~= BACKGROUND then count = count + 1 end
          end
        end
        return count
      end

      local regular, bold = covered(110), covered(130)
      assert(regular > 20 and bold > regular * 1.15, ("%s: the bold text covers %d pixels, the regular %d"):format(message, bold, regular))
    end

    -- the panel in Lua draws 16 new numbers at each draw, as the pointer moves over it; the new numbers and the texts that stay both draw
    local shapesPanel = test.rect(3)
    for i = 1, 80 do
      test.move(shapesPanel.x + 20 + i % 2, shapesPanel.y + 20)
    end
    assert(test.panel(3).state.draws > 64, ("the panel in Lua drew %d times"):format(test.panel(3).state.draws))

    -- the numbers' digits cover part of a line through them, and the background shows between them
    local digits, gaps = 0, 0
    for x = 10, 200 do
      if test.pixel(shapesPanel.x + x, shapesPanel.y + 162) == BACKGROUND then gaps = gaps + 1 else digits = digits + 1 end
    end
    assert(digits > 10 and gaps > 10, ("the numbers of the panel in Lua: %d pixels of digits and %d of background"):format(digits, gaps))

    shapes(3, "the shapes in Lua")
    shapes(4, "the shapes in C")

    -- the glyphs of an underlined text hold its line, a rectangle more, for a pipeline of a plugin's own
    local function rectangles(style)
      local glyphs = assert(test.call("gpu.glyphs", assert(test.call("draw.styledFont", "ui", style)), "Wide", 16))
      local count = 0
      for _, part in ipairs(glyphs.parts) do count = count + part.count / 6 end
      return count
    end

    test.match({ rectangles("bold"), rectangles("underline"), rectangles("underline strike") }, { 4, 5, 6 }, "the rectangles of a text's glyphs")

    -- a shader reads what a draw gives it, one uniform block and one texture at most; gpu says why it makes no other
    local shader, why = test.call("gpu.shader", { stage = "fragment", glsl = [[
#version 450
layout(set = 2, binding = 0) uniform sampler2D first;
layout(set = 2, binding = 1) uniform sampler2D second;
layout(location = 0) out vec4 color;
void main() { color = texture(first, vec2(0.0)) + texture(second, vec2(0.0)); }
]] })
    test.match(shader, nil, "a shader of two textures is not made")
    assert(why:find("one texture at most", 1, true), why)

    -- the same texture shows in the pop-out window, whose renderer is another one on the same device; the other tab shows in the main window
    test.call("ecs.layout.popOut")
    test.match(test.rect(1).window, 2, "the pop-out window")
    test.window(2)
    check(1, "the panel in Lua, in its own window")
    test.window(1)
    check(2, "the panel in C")
    assert(test.panel(2).fault == nil, test.panel(2).fault)

    -- ui draws the same icon in a panel of pixels, which opens in the focused window
    test.call("shapes.showIcon")
    local pixels = test.rect(5)
    test.window(pixels.window)
    assert(test.panel(5).fault == nil, test.panel(5).fault)
    test.match(test.pixel(pixels.x + 24, pixels.y + 24), "#EBCB8B", "the icon's middle, in pixels")
    test.match(test.pixel(pixels.x + 11, pixels.y + 11), BACKGROUND, "the icon's corner, in pixels")
  end,
}
