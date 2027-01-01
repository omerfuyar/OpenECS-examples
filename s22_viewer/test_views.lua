-- views that plugins register beside the viewer's own: the gallery's palette, from Lua, and bytes_c's dump, from C, whose elements ui builds
-- from its description; a view goes when its plugin stops, and comes back with it (OpenECS-std DESIGN 30)
return {
  preset = "preset.lua",
  run = function(test)
    local function viewer()
      for _, panel in ipairs(test.panels()) do
        if panel.type == "viewer.file" then
          return test.panel(panel.id), test.rect(panel.id)
        end
      end
    end

    local function names()
      return table.concat(test.call("viewer.views"), ", ")
    end

    test.wait(0.2)
    test.match(names(), "bytes, image, palette, sound, text", "the views, by name")

    -- the palette shows a swatch of each of its colours, in a row, left to right
    test.call("gallery.next")
    test.call("gallery.next")
    test.call("gallery.next")
    local shown, rect = viewer()
    test.match(shown, { title = "colors.palette" }, "the palette")
    local function find(color)
      for y = rect.y + 4, rect.y + 160, 2 do
        for x = rect.x + 4, rect.x + 300, 2 do
          if test.pixel(x, y) == color then
            return x, y
          end
        end
      end
    end
    local redX, redY = find("#E06C75")
    local greenX, greenY = find("#98C379")
    local blueX, blueY = find("#61AFEF")
    assert(redX and greenX and blueX, "each colour has a swatch")
    assert(redX < greenX and greenX < blueX and redY == greenY and greenY == blueY, "the swatches are in a row, in the palette's order")

    -- the dump shows its first page, and Next, a button that C described, turns it, past the end to its start again
    test.call("gallery.next")
    test.match(viewer(), { title = "sample.dump" }, "the dump")
    test.wait(0.1)
    local function nextPage()
      local next = test.call("bytes_c.state").next
      assert(next, "the dump's view has a Next button")
      test.click(rect.x + next.x + next.width / 2, rect.y + next.y + next.height / 2)
      test.wait(0.1)
      return test.call("bytes_c.state").from
    end
    test.match(test.call("bytes_c.state"), { from = 0 }, "the first page")
    test.match(nextPage(), 128, "the second page")
    test.match(nextPage(), 256, "the last page")
    test.match(nextPage(), 0, "past the end, the first page again")

    -- when bytes_c stops, its view goes, and the dump shows its size; when it starts, the panel shows its view again
    test.call("gallery.stopBytes")
    test.wait(0.2)
    test.match(names(), "image, palette, sound, text", "the views without bytes_c's")
    test.match(viewer(), { title = "sample.dump" }, "the dump stays shown")
    test.call("gallery.startBytes")
    test.wait(0.2)
    test.match(names(), "bytes, image, palette, sound, text", "bytes_c's view is back")
    test.match(nextPage(), 128, "the dump shows in its view again")

    -- a plugin may take its view out while it runs, and a name that another view has is a mistake, which disables the plugin that makes it
    test.call("gallery.forgetPalette")
    test.match(names(), "bytes, image, sound, text", "the views without the palette's")
    test.match(test.errors(), {}, "the errors so far")
    test.call("gallery.takeImage")
    test.match(names(), "bytes, image, sound, text", "the views after a second image")
    test.match((test.misuses()[1] or ""):find("There is a view 'image' already", 1, true) ~= nil, true, "why it is refused")
  end,
}
