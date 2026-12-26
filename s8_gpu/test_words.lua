-- gpu's text looks like draw's: in every style, with a tab, on two lines and half clear, each pixel of the panel that gpu draws has the colour that
-- it has in the panel that draw draws, but for how the GPU rounds

return {
  preset = "preset_words.lua",
  run = function(test)
    local left, right = test.rect(1), test.rect(2)

    ---@param color string "#RRGGBB"
    local function parts(color)
      return tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16)
    end

    local covered, different = 0, 0

    for y = 4, 200 do
      for x = 4, 280 do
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
    test.match(different, 0, "the pixels that gpu's text shows in another colour than draw's")
    test.match(test.errors(), {}, "the plugins' errors")
  end,
}
