-- gpu's text looks like draw's: in every style, with a tab, on two lines and half clear, each pixel of the panel that gpu draws has the colour that
-- it has in the panel that draw draws, but for how the GPU rounds; and so do rectangles, which go to whole pixels, also at a scale between two. The signs of a
-- font with colours keep them where they are half clear, inside and at their edges

return {
  preset = "preset_words.lua",
  run = function(test)
    local left, right

    ---@param color string "#RRGGBB"
    local function parts(color)
      return tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16)
    end

    ---@param scale number how many pixels a layout unit is
    local function compare(scale)
      left, right = test.rect(1), test.rect(2)
      local covered, different = 0, 0

      for y = 4, math.floor(200 * scale) do
        for x = 4, math.floor(280 * scale) do
          local one, other = test.pixel(left.x + x, left.y + y), test.pixel(right.x + x, right.y + y)

          if one ~= other then
            local r1, g1, b1 = parts(one)
            local r2, g2, b2 = parts(other)
            if math.max(math.abs(r1 - r2), math.abs(g1 - g2), math.abs(b1 - b2)) > 24 then different = different + 1 end
          end

          if other ~= test.pixel(right.x + 3, right.y + 3) then covered = covered + 1 end
        end
      end

      assert(covered > 2000, ("draw's text covers %d pixels"):format(covered))
      test.match(different, 0, "the pixels that gpu shows in another colour than draw")
    end

    compare(1)

    -- over white, a half clear blue is a light one, and half as strong in a half clear text; and a red edge goes to white through light reds, in which no part is
    -- darker than the red's own
    local function near(color, r, g, b, message)
      local r1, g1, b1 = parts(color)
      assert(math.max(math.abs(r1 - r), math.abs(g1 - g), math.abs(b1 - b)) <= 3, ("%s: %s"):format(message, color))
    end

    for name, panel in pairs({ gpu = left, draw = right }) do
      near(test.pixel(panel.x + 224, panel.y + 172), 0x8F, 0xAF, 0xFF, name .. ": the diamond")
      near(test.pixel(panel.x + 268, panel.y + 172), 0xC7, 0xD7, 0xFF, name .. ": the diamond of the half clear text")
      local edges = 0

      for y = 160, 184 do
        for x = 192, 212 do
          local r, g, b = parts(test.pixel(panel.x + x, panel.y + y))
          assert(r >= 0xE0 - 3 and g >= 0x30 - 3 and b >= 0x40 - 3, ("%s: a dark edge of the heart at %d, %d: #%02X%02X%02X"):format(name, x, y, r, g, b))
          edges = edges + (g > 0x40 and g < 0xF0 and 1 or 0)
        end
      end

      assert(edges > 10, ("%s: %d pixels at the heart's edge"):format(name, edges))
    end

    -- a scale at which most places in layout units are between two pixels
    test.setSetting("ecs.scale", 1.25)
    test.wait()
    compare(1.25)
    test.match(test.errors(), {}, "the plugins' errors")
  end,
}
