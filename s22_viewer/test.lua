-- the viewer shows each kind of file: its panel takes the file's name, and keeps its path as its state
return {
  preset = "preset.lua",
  run = function(test)
    local function viewer()
      for _, panel in ipairs(test.panels()) do
        if panel.type == "viewer.file" then
          return test.panel(panel.id)
        end
      end
    end

    test.wait(0.2)
    local shown = viewer()
    test.match(shown, { title = "halves.png" }, "the image")
    assert(shown.state.path:match("gallery[/\\]halves%.png$"), "the panel keeps the file's path: " .. tostring(shown.state.path))
    -- an image shows whole in the middle of the panel: a small one by a whole number of times, here 16, so its red and blue halves are 64 pixels wide
    local rect
    for _, panel in ipairs(test.panels()) do
      rect = panel.type == "viewer.file" and test.rect(panel.id) or rect
    end
    local x, y = rect.x + math.floor(rect.width / 2), rect.y + math.floor(rect.height / 2) + 10
    local function halves(away)
      return { test.pixel(x - away, y), test.pixel(x + away, y) }
    end
    local away = test.pixel(rect.x + 4, y)
    test.match({ halves(40), halves(90) }, { { "#E06C75", "#61AFEF" }, { away, away } }, "the image is drawn")
    test.match(halves(1), { "#E06C75", "#61AFEF" }, "its pixels are sharp, as it is shown larger than it is")

    -- the wheel zooms it around the pointer, the middle button moves it, and F shows it whole again, as on a canvas of any plugin
    test.wheel(x, y, 3)
    test.match(halves(90), { "#E06C75", "#61AFEF" }, "the image, zoomed in")
    test.press(x, y, 2)
    test.move(x + 60, y)
    test.release(x + 60, y, 2)
    test.match(halves(40), { "#E06C75", "#E06C75" }, "the image, moved")
    test.call("viewer.reload", shown.state.path)
    test.match(halves(40), { "#E06C75", "#E06C75" }, "the image, read again, stays where it was")
    test.key("f")
    test.match({ halves(40), halves(90) }, { { "#E06C75", "#61AFEF" }, { away, away } }, "the whole image")

    -- an animated GIF plays, and Pause holds it: here a red and a blue frame, each for a fifth of a second
    do
      local function frame(code)
        return "!\249\4\0\20\0\0\0" .. ",\0\0\0\0\1\0\1\0\0" .. "\2\2" .. code .. "\1\0"
      end
      local moving = shown.state.path:gsub("[^/\\]+$", "ignore.moving.gif")
      assert(test.call("fs.write", moving, "GIF89a\1\0\1\0\128\0\0\255\0\0\0\0\255" .. frame("D") .. frame("L") .. ";"))
      test.call("viewer.open", moving)
      test.waitUntil(function()
        return viewer().test.rects.play ~= nil
      end, 5, "the GIF's frames are read")
      for _, color in ipairs({ "#0000FF", "#FF0000" }) do
        test.waitUntil(function()
          return test.pixel(x, y + 12) == color
        end, 5, "a frame of " .. color)
      end
      local play = viewer().test.rects.play
      test.click(rect.x + play.x + play.width / 2, rect.y + play.y + play.height / 2)
      test.wait()
      local held = test.pixel(x, y + 12)
      test.wait(0.5)
      test.match(test.pixel(x, y + 12), held, "Pause holds the frame")
      test.call("fs.remove", moving)
    end

    test.call("gallery.next")
    test.match(viewer(), { title = "click.wav" }, "the sound")

    -- a sound shows its wave: here 4 seconds, silent and then loud. A press on it plays from there, a line shows where, and Stop takes it away
    local function little(number, bytes)
      local text = ""
      for _ = 1, bytes do
        text, number = text .. string.char(number % 256), math.floor(number / 256)
      end
      return text
    end
    local RATE = 8000
    local half = 2 * RATE
    local data = ("\0\0"):rep(half) .. ("\255\127\1\128"):rep(half / 2)
    local wave = shown.state.path:gsub("[^/\\]+$", "ignore.wave.wav")
    assert(test.call("fs.write", wave, "RIFF" .. little(36 + #data, 4) .. "WAVEfmt " .. little(16, 4) .. little(1, 2) .. little(1, 2) .. little(RATE, 4)
      .. little(2 * RATE, 4) .. little(2, 2) .. little(16, 2) .. "data" .. little(#data, 4) .. data))
    test.call("viewer.open", wave)
    test.wait(0.2)
    local loud = rect.y + math.floor(rect.height * 0.75)
    local function bars(from, till)
      local count = 0
      for across = math.floor(rect.width * from), math.floor(rect.width * till) do
        count = count + (test.pixel(rect.x + across, loud) ~= away and 1 or 0)
      end
      return count
    end
    test.match({ bars(0.1, 0.4), bars(0.6, 0.9) > 50 }, { 0, true }, "the wave, silent and then loud")
    test.click(rect.x + rect.width * 0.25, loud)
    test.wait(0.3)
    test.match(bars(0.2, 0.45) > 0, true, "the line of where it plays")
    local stop
    for _, panel in ipairs(test.panels()) do
      stop = panel.type == "viewer.file" and test.panel(panel.id).test.rects.stop or stop
    end
    test.click(rect.x + stop.x + stop.width / 2, rect.y + stop.y + stop.height / 2)
    test.match(bars(0.2, 0.45), 0, "no line once it is stopped")
    test.call("fs.remove", wave)
    test.call("gallery.next")
    test.match(viewer(), { title = "init.lua" }, "the text")

    -- each line of a text starts with its number, dim and grey, in a column at the left, and the rows that the file's first line, a long
    -- comment, wraps into show a dim mark there instead. The comment's colour is not grey: its first row finds where the text starts
    local function channels(color)
      return tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16)
    end
    local function grey(x, y)
      local r, g, b = channels(test.pixel(x, y))
      return r == g and g == b, r
    end
    local background = select(2, grey(rect.x + 2, rect.y + 2))
    local comment, textX
    for y = rect.y + 4, rect.y + 200, 2 do
      for x = rect.x + 4, rect.x + 120, 2 do
        if not grey(x, y) then
          comment, textX = y, x
          break
        end
      end
      if comment then
        break
      end
    end
    assert(comment, "the comment is drawn")
    -- its leftmost coloured pixel, on any of its first row's rows of pixels
    for y = comment, comment + 12 do
      for x = rect.x + 4, textX - 1 do
        if not grey(x, y) then
          textX = x
          break
        end
      end
    end
    assert(textX - rect.x >= 20, "the text starts after the numbers' column, at " .. textX - rect.x)

    -- the column, up to a character before the text, holds only grey: each row's ink, a number's or the mark's, is a band of
    -- rows of pixels, and its picture is where they are bright
    local left, right = rect.x + 6, textX - 8
    local bands, band = {}, nil
    for y = rect.y + 4, math.min(rect.y + rect.height - 4, comment + 240) do
      local pixels = {}
      for x = left, right do
        local isGrey, level = grey(x, y)
        assert(isGrey, ("the numbers' column holds only grey, not at %d, %d"):format(x - rect.x, y - rect.y))
        pixels[#pixels + 1] = level >= background + 48 and "#" or "."
      end
      local picture = table.concat(pixels)
      if picture:find("#", 1, true) then
        band = band or { top = y, rows = {} }
        band.rows[#band.rows + 1] = picture
      elseif band then
        band.bottom, band.picture = y, table.concat(band.rows, "\n")
        bands[#bands + 1] = band
        band = nil
      end
    end

    -- the comment's first row shows 1, its next rows the mark, each the same, then the next lines show 2, 3 and on, each another picture
    local first
    for i, each in ipairs(bands) do
      if each.top <= comment and comment < each.bottom then
        first = i
      end
    end
    assert(first, "the comment's row has a number")
    local mark = bands[first + 1]
    assert(mark and mark.picture ~= bands[first].picture, "the comment's next row shows the mark, not a number")
    local after = first + 2
    while bands[after] and bands[after].picture == mark.picture do
      after += 1
    end
    local seen = { [bands[first].picture] = true, [mark.picture] = true }
    for i = after, after + 4 do
      assert(bands[i], "the lines after the comment have numbers")
      assert(not seen[bands[i].picture], "each line after the comment shows its own number")
      seen[bands[i].picture] = true
    end

    -- the title bar shows the tool's name, the core's menus that have functions here, then the gallery's buttons
    local function bar()
      local parts = {}
      for _, part in ipairs(test.titleBar()) do
        parts[part.label] = part
      end
      return parts
    end
    local parts = bar()
    test.match(parts, {
      Viewer = { kind = "name" },
      File = { kind = "menu" },
      ["\u{25B6}"] = { kind = "button", enabled = true },
      Slideshow = { kind = "button", on = false },
    }, "the title bar")

    local function click(label)
      local rect = bar()[label].rect
      test.click(rect.x + rect.width / 2, rect.y + rect.height / 2)
    end

    -- a click on a button runs its function: from the text to the palette, and back
    click("\u{25B6}")
    test.match(viewer(), { title = "colors.palette" }, "after Next")
    click("\u{25C0}")
    test.match(viewer(), { title = "init.lua" }, "after Previous")

    -- the slideshow's button is on while its setting is true, and the files go on by themselves
    click("Slideshow")
    test.match(bar().Slideshow, { on = true }, "the slideshow plays")
    test.wait(1.2)
    test.match(viewer(), { title = "colors.palette" }, "the slideshow showed the next file")
    click("Slideshow")
    test.match(bar().Slideshow, { on = false }, "the slideshow stopped")

    -- a file that is not there says so in place of the file before it, in the theme's error colour, below the header
    local function errors()
      local count = 0
      for y = rect.y + 20, rect.y + 60 do
        for x = rect.x + 4, rect.x + 100 do
          local r, g, b = channels(test.pixel(x, y))
          count += r > g + 60 and r > b + 60 and 1 or 0
        end
      end
      return count
    end
    click("\u{25C0}")
    test.match({ viewer().title, errors() }, { "init.lua", 0 }, "a text shows no error")
    test.call("viewer.open", (viewer().state.path:gsub("[^/\\]+$", "gone.txt")))
    test.wait()
    test.match(viewer().title, "gone.txt", "a file that is not there")
    assert(errors() > 0, "the viewer says that the file is not there")
  end,
}
