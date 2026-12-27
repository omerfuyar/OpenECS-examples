-- the core's GPU functions, from C: a triangle from a buffer whose colours blend between its corners, a picture from bytes, indices and a texture, a
-- texture that changes, and a draw without vertices, a mistake that shows on the panel. A reload leaves nothing of the plugin's on the GPU, and starts anew

return {
  preset = "preset.lua",
  run = function(test)
    local panel = test.rect(1)

    -- the tests' windows have a scale of 1, so layout units are pixels
    local function at(x, y) return test.pixel(panel.x + x, panel.y + y) end

    local function check(message, first)
      assert(test.panel(1).fault == nil, test.panel(1).fault)
      -- the picture's four pixels are drawn sharp, right up to the middle
      test.match(at(230, 30), first, message .. ": the picture's first pixel")
      test.match(at(258, 58), first, message .. ": the picture's first pixel, by the middle")
      test.match(at(262, 58), "#A3BE8C", message .. ": the picture's second pixel")
      test.match(at(230, 90), "#EBCB8B", message .. ": the picture's third pixel")
      test.match(at(290, 90), "#5E81AC", message .. ": the picture's fourth pixel")
      test.match(at(30, 30), "#1B2A4A", message .. ": the background beside the triangle")
      test.match(at(200, 60), "#1B2A4A", message .. ": the background between them")
      test.match(at(320, 60), "#1B2A4A", message .. ": the background beside the picture")

      -- near a corner, the triangle has that corner's colour most
      local function rgb(x, y)
        local red, green, blue = at(x, y):match("#(%x%x)(%x%x)(%x%x)")
        return tonumber(red, 16), tonumber(green, 16), tonumber(blue, 16)
      end

      local red, green, blue = rgb(28, 176)
      assert(red > green + 40 and red > blue + 40, ("%s: the triangle's left corner is red, not %s"):format(message, at(28, 176)))
      red, green, blue = rgb(172, 176)
      assert(green > red and green > blue + 20, ("%s: the triangle's right corner is green, not %s"):format(message, at(172, 176)))
      red, green, blue = rgb(100, 30)
      assert(blue > green + 20 and blue > red + 40, ("%s: the triangle's top is blue, not %s"):format(message, at(100, 30)))
    end

    check("the first draw", "#BF616A")

    test.click(panel.x + 100, panel.y + 100)
    assert(test.call("triangle_c.paint"), "the texture changes")
    test.wait()
    check("after the texture changed", "#FFFFFF")

    -- the plugin's code starts anew, and makes what it draws with again; the core freed what it left
    test.call("ecs.panel.reloadPlugin")
    test.wait(0.2)
    test.click(panel.x + 100, panel.y + 100)
    test.wait()
    check("after a reload", "#BF616A")

    -- a draw without vertices is a mistake: the panel says so in its place, and the program goes on
    test.call("triangle_c.forget")
    test.wait()
    local said = test.misuses()
    test.match(#said, 1, "one mistake")
    assert(said[1]:find("ECSGpu_Draw needs", 1, true), said[1])
    test.match(test.panel(1).fault, said[1], "the panel shows it")
  end,
}
