-- a colour dragged from the palette colours the sample, which marks the pointer while the colour is over it; a colour dragged within the palette
-- moves there, and the palette shows the gap where it will land; a panel dragged by its grip shows where it lands; files dropped on the sample
-- show their names
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, "the sample")

    -- the first swatch, held over the gap between the fourth and the fifth: the palette that started the drag gets dragOver too, and draws a
    -- line in the gap
    local palette = test.rect(1)
    local gapX, y = palette.x + 4 * 48, palette.y + 10

    local function line()
      return test.pixel(gapX, y) ~= test.pixel(gapX + 10, y)
    end

    test.press(palette.x + 10, y)
    test.move(palette.x + 100, y)
    test.move(gapX + 5, y)
    test.match(line(), true, "the palette marks the gap during its own drag")
    test.release(gapX + 5, y)
    test.match(line(), false, "the palette drops its mark after the drop")

    local session = test.session().workspaces[1].windows[1]
    test.match(session[1].panels[1].state.colors, { "#D08770", "#EBCB8B", "#A3BE8C", "#BF616A", "#5E81AC", "#B48EAD" }, "the swatch moved to the gap")

    -- dragging a panel is the core's: it fills the place where the panel lands, here the palette's centre, which groups them
    local sample = test.rect(2)
    local centre = test.pixel(palette.x + palette.width / 2, palette.y + palette.height - 20)
    test.move(sample.x + sample.width / 2, sample.y + 2)
    test.press(sample.x + sample.width / 2, sample.y + 2)
    test.move(sample.x + sample.width / 2 - 40, sample.y + 40)
    test.move(palette.x + palette.width / 2, palette.y + palette.height / 2)
    test.match(test.pixel(palette.x + palette.width / 2, palette.y + palette.height - 20) ~= centre, true, "the place where a dragged panel lands")
    test.click(sample.x + sample.width / 2, sample.y + 2, 3)
    test.match(test.menu(), nil, "a right click on the grip opens no menu while its panel is dragged")
    test.key("Escape")
    test.release(palette.x + palette.width / 2, palette.y + palette.height / 2)
    test.match(#test.session().workspaces[1].windows[1], 2, "Escape keeps the panels where they were")

    test.dropFiles(sample.x + 50, sample.y + 50, { "/home/someone/notes.txt", "/home/someone/photo.png" })
    test.match(test.session().workspaces[1].windows[1][2].panels[1].state.files, { "notes.txt", "photo.png" }, "the names of the dropped files")
  end,
}
