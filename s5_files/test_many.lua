-- The files panel in a folder of many files: it builds only the rows of tiles in view and near it, so it draws a large folder as fast as a small
-- one (OpenECS-std DESIGN 29), and the keys, files.reveal and Back reach the tiles that are not built.
return {
  preset = "preset.lua",
  run = function(test)
    local function idOf(type)
      for _, panel in ipairs(test.panels()) do
        if panel.type == type then
          return panel.id
        end
      end
    end

    local files = idOf("files.tree")
    local panel = test.rect(files)
    local function state()
      return test.panel(files).test
    end
    -- a click on the grid's first tile chooses it, whatever the grid's place
    local function firstInView()
      test.click(panel.x + 216, panel.y + 96)
      return state().selected
    end

    -- a folder of its own, so the tests that run at once never meet
    local folder = test.panel(idOf("notes.opened")).state.folder:gsub("folder/$", "many/")
    test.call("fs.remove", folder)
    for i = 1, 300 do
      assert(test.call("fs.write", ("%sfile%03d.txt"):format(folder, i), ""))
      assert(test.call("fs.write", ("%sbox/note%03d.txt"):format(folder, i), ""))
    end
    test.call("files.setFolder", folder)
    test.waitUntil(function()
      return state().count == 301
    end, 5, "the panel lists the folder")
    test.wait()
    -- the tests' window on Wayland, of 1920 by 1080, builds 120 of them
    test.match(state().built > 10 and state().built < 200, true, "only the tiles in view and near it are built: " .. state().built)

    -- Page Down goes on once the pressed tile is out of view, End shows the last files, and Right goes on from a tile chosen down there
    test.match(firstInView(), "box", "the first tile is the folder")
    for _ = 1, 3 do
      test.key("PageDown")
    end
    test.match(firstInView() ~= "box", true, "Page Down scrolls the grid")
    test.key("End")
    test.key("PageUp")
    local far = firstInView()
    test.match(far > "file100.txt", true, "End scrolls it to its last files: " .. far)
    test.key("Right")
    test.match(state().selected, ("file%03d.txt"):format(tonumber(far:match("%d+")) + 1), "Right goes on from a tile far down")

    -- another folder starts at its top, though the grid was far down; Back finds the first folder where it was
    test.call("files.reveal", "box/note001.txt")
    test.wait()
    test.match({ state().dir, firstInView() }, { "box/", "box/note001.txt" }, "another folder shows from its top")
    test.key("Alt+Left")
    test.wait()
    test.match({ state().dir, firstInView() }, { "", far }, "Back shows the folder where it was")

    -- a search starts at its top too, and ends where the folder was
    test.key("Ctrl+F")
    test.text("note2")
    test.wait()
    test.match({ state().count, firstInView() }, { 100, "box/note200.txt" }, "a search shows its finds from the first")

    -- files.reveal scrolls to a tile that is not built
    test.call("files.reveal", "file150.txt")
    test.wait()
    test.wait()
    test.key("Left")
    test.key("Right")
    test.match(state().selected, "file150.txt", "the revealed file has the grid's keys")

    -- names that end as ui's own ids of places could, such as those of old logs
    for _, name in ipairs({ "log", "log.1", "log.2", "v1/log", "v1.1/log" }) do
      assert(test.call("fs.write", folder .. "logs/" .. name, ""))
    end
    test.call("files.setFolder", folder .. "logs/")
    test.waitUntil(function()
      return state().count == 5
    end, 5, "the panel lists the logs")
    test.wait()
    test.match(firstInView(), "v1", "the panel shows them")

    test.call("fs.remove", folder)
    test.match(#test.errors(), 0, "no errors")
  end,
}
