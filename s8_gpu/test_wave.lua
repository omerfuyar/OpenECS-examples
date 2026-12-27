-- the text's letters stand on a wave: those of its first half are above the panel's middle, where the wave is up, and those of the other half below it,
-- as no line of text would be

return {
  preset = "preset_wave.lua",
  run = function(test)
    local panel = test.rect(1)
    local middle = panel.height / 2
    local background = test.pixel(panel.x + 8, panel.y + 40)

    -- the middle of the ink between two parts of the panel's width, from the panel's middle, and how many pixels have ink
    local function ink(from, to)
      local sum, count = 0, 0

      for x = math.floor(panel.width * from), math.floor(panel.width * to), 2 do
        for y = 30, math.floor(panel.height) - 30, 2 do
          if test.pixel(panel.x + x, panel.y + y) ~= background then
            sum, count = sum + y - middle, count + 1
          end
        end
      end

      return sum / math.max(count, 1), count
    end

    local first, firstCount = ink(0, 0.5)
    local second, secondCount = ink(0.5, 1)
    assert(firstCount > 50 and secondCount > 50, ("the letters cover %d and %d places"):format(firstCount, secondCount))
    assert(second - first > 12, ("the halves of the text, at %.1f and %.1f"):format(first, second))
    test.match(test.errors(), {}, "the plugin's errors")
  end,
}
