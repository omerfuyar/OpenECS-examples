-- draw draws each line of a text by itself, as far as it shows, and again as it was
return {
  preset = "preset-texts.lua",
  run = function(test)
    local panel = test.rect(1)
    local widths = test.panel(1).state
    test.match({ widths.drawn, widths.measured, widths[2] < widths[1] }, { widths[1], widths[1], true }, "a text is as wide as its widest line")

    -- the strongest part of each colour in a rectangle of the panel, which is black without a text
    local function ink(left, top, width, height)
      local red, green, blue = 0, 0, 0

      for y = top, top + height - 1 do
        for x = left, left + width - 1 do
          local r, g, b = test.pixel(panel.x + x, panel.y + y):match("^#(%x%x)(%x%x)(%x%x)")
          red, green, blue = math.max(red, tonumber(r, 16)), math.max(green, tonumber(g, 16)), math.max(blue, tonumber(b, 16))
        end
      end

      return { red > 128, green > 128, blue > 128 }
    end

    local height, last = math.floor(widths.lineHeight), math.ceil(widths[2])

    local function matchTexts(first, message)
      test.match({ ink(last + 2, 0, 60, height), ink(0, height + 2, last, height - 4), ink(last + 2, height + 2, 60, height - 4) },
        { first, first, { false, false, false } }, message .. ": the second line is below the first, and shorter")
      test.match(ink(panel.width - 40, 80, 40, height), { false, true, false }, message .. ": the long text reaches the panel's edge")
      test.match(ink(0, 120, 200, height), { false, false, false }, message .. ": nothing of a colour without alpha")
      test.match(test.pixel(panel.x + 8, panel.y + 160 + math.floor(height / 2)), "#808080", message .. ": a half transparent text covers what is below it once")
    end

    matchTexts({ true, false, false }, "at first")
    test.key("Space")
    matchTexts({ false, false, true }, "in another colour")
    test.key("Space")
    matchTexts({ true, false, false }, "in the first colour again")
  end,
}
