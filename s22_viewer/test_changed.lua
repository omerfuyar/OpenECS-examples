-- image files in the viewer: a palette's picture, which ui reads by its path, shows once its file is there, and as another program saves it again,
-- and so does the viewer's own image after viewer.reload, of the file or of its folder; a large image is read in the background at the size that it shows, so its fine lines
-- blend; one that is cut off says so; and an SVG file is as sharp at sixteen times its size as at its own
return {
  preset = "preset.lua",
  run = function(test)
    local id
    for _, panel in ipairs(test.panels()) do
      id = panel.type == "viewer.file" and panel.id or id
    end
    test.wait(0.2)
    local rect = test.rect(id)
    local folder = test.panel(id).state.path:gsub("gallery[/\\][^/\\]*$", "pictures/")
    test.call("fs.remove", folder)
    assert(test.call("fs.makeFolder", folder))

    -- a picture of width by height pixels, whose bytes are blue, green, red and alpha, saved in the folder
    local function save(name, width, height, bytes)
      assert(test.call("image.save", test.call("draw.newImage", width, height, bytes), folder .. name))
    end
    local function saveSquare(blue, green, red)
      save("square.png", 8, 8, string.char(blue, green, red, 255):rep(64))
    end

    -- a pixel's red, green and blue, from 0 to 255
    local function rgb(x, y)
      local red, green, blue = test.pixel(x, y):match("^#(%x%x)(%x%x)(%x%x)")
      return tonumber(red, 16), tonumber(green, 16), tonumber(blue, 16)
    end
    -- where a colour is in the panel, or one that a function takes, or nil
    local function find(color)
      for y = rect.y + 4, rect.y + rect.height - 4, 8 do
        for x = rect.x + 4, rect.x + rect.width - 4, 8 do
          if color == test.pixel(x, y) or type(color) == "function" and color(rgb(x, y)) then
            return x, y
          end
        end
      end
    end

    -- the palette's picture is not there at first
    assert(test.call("fs.write", folder .. "one.palette", "#61AFEF\nsquare.png\n"))
    test.call("viewer.open", folder .. "one.palette")
    test.wait(0.1)
    test.match({ find("#61AFEF") ~= nil, find("#FF0000") }, { true }, "the palette's colour, without its picture")
    saveSquare(0, 0, 255)
    test.call("viewer.reload", folder .. "one.palette")
    test.wait(0.1)
    test.match(find("#FF0000") ~= nil, true, "the picture, once its file is there")
    saveSquare(0, 255, 0)
    test.call("viewer.reload", folder .. "one.palette")
    test.wait(0.1)
    test.match({ find("#00FF00") ~= nil, find("#FF0000") }, { true }, "the picture as it was saved again")

    test.call("viewer.open", folder .. "square.png")
    test.wait(0.1)
    test.match(find("#00FF00") ~= nil, true, "the image")
    -- a wide image shows across the middle of the room below the header
    local top = rect.y + math.floor(rect.height / 2)
    saveSquare(255, 0, 0)
    test.call("viewer.reload", folder .. "square.png")
    test.wait(0.1)
    test.match({ find("#0000FF") ~= nil, find("#00FF00") }, { true }, "the image as it was saved again")
    -- a folder's path reads what is shown from it again, but no file of another folder whose name starts alike
    saveSquare(0, 0, 255)
    test.call("viewer.reload", folder:sub(1, -4))
    test.call("viewer.reload", "")
    test.wait(0.1)
    test.match({ find("#0000FF") ~= nil, find("#FF0000") }, { true }, "the image, when another folder is read again")
    test.call("viewer.reload", folder:sub(1, -2))
    test.wait(0.1)
    test.match({ find("#FF0000") ~= nil, find("#0000FF") }, { true }, "the image, when its folder is read again")

    -- columns of black and of white, one pixel wide, four thousand across: shown as wide as the panel, each pixel is made of several columns,
    -- so all of them are alike, and as light as half black and half white are to the eye
    save("columns.png", 4096, 128, (string.char(0, 0, 0, 255) .. string.char(255, 255, 255, 255)):rep(2048 * 128))
    test.call("viewer.open", folder .. "columns.png")
    test.waitUntil(function()
      return rgb(rect.x + 100, top + 10) > 100
    end, 5, "the large image, read in the background")
    for x = rect.x + 100, rect.x + 140 do
      local red = rgb(x, top + 10)
      test.match(math.abs(red - 188) < 20, true, ("the blended columns at %d, %d"):format(x, red))
    end

    -- the same file, cut off in its middle: its size is known, but not its pixels
    local file = assert(io.open(folder .. "columns.png", "rb"))
    local bytes = file:read("*a")
    file:close()
    assert(test.call("fs.write", folder .. "cut.png", bytes:sub(1, #bytes / 2)))
    test.call("viewer.open", folder .. "cut.png")
    test.waitUntil(function()
      return find(function(red, green)
        return red > green + 80
      end)
    end, 5, "why the cut image does not show, in the colour of errors")

    -- a drawing of 8 by 8 units, its left half red and its right half blue, is shown 128 pixels wide: beside its middle the colours are whole
    assert(test.call("fs.write", folder .. "halves.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8" viewBox="0 0 8 8">'
      .. '<rect width="4" height="8" fill="#FF0000"/><rect x="4" width="4" height="8" fill="#0000FF"/></svg>'))
    test.call("viewer.open", folder .. "halves.svg")
    -- the columns from the last red one to the first blue one, or nil while the drawing is not there
    local function between()
      local left, right
      for x = rect.x + math.floor(rect.width / 2) - 100, rect.x + math.floor(rect.width / 2) + 100 do
        local color = test.pixel(x, top + 10)
        left, right = color == "#FF0000" and x or left, right or color == "#0000FF" and x or nil
      end
      return left and right and right - left
    end
    test.waitUntil(function()
      return between() and between() <= 2
    end, 5, "the drawing, whose halves meet sharply")

    -- a long path's header takes two lines, and a tall image fits in the room that is left below it, as soon as it shows
    local long = ("long"):rep(40) .. ".png"
    save(long, 100, 2000, string.char(0, 255, 0, 255):rep(200000))
    test.call("viewer.open", folder .. long)
    test.wait(0.2)
    local middle = rect.x + math.floor(rect.width / 2)
    test.match({ test.pixel(middle, rect.y + rect.height - 20), test.pixel(middle, rect.y + rect.height - 4) }, { "#00FF00", "#303030" }, "a tall image below a header of two lines")

    test.call("viewer.open", folder .. "none.png")
    test.wait(0.1)
    test.call("fs.remove", folder)
  end,
}
