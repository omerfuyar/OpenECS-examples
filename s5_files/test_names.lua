-- Names in the files panel are typed where they show (OpenECS-std DESIGN 29): a file's new name in its tile, with the name selected up to its
-- ending, a folder's in its row of the tree, and a new file's in a tile of its own after the others, so nothing in the panel moves; Escape, or a press
-- elsewhere with nothing changed, leaves it, and a name that is taken keeps the field.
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
    -- the middle of a rectangle that the panel gives
    local function middle(rect)
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end
    local function press(rect, button)
      local x, y = middle(rect)
      test.click(x, y, button)
    end

    -- a folder of its own, so the tests that run at once never meet
    local folder = test.panel(idOf("notes.opened")).state.folder:gsub("folder/$", "names/")
    test.call("fs.remove", folder)
    for _, name in ipairs({ "apples.txt", "archive.tar.gz", "v1.2/old.txt", "manifest_of_everything.lua" }) do
      assert(test.call("fs.write", folder .. name, name))
    end
    test.call("files.setFolder", folder)
    test.waitUntil(function() return state().count == 4 end, 5, "the panel lists the folder")
    test.wait()
    local function exists(name)
      return test.call("fs.info", folder .. name) ~= nil
    end
    -- chooses an entry in the grid as files.reveal does, whose first tile then gives the grid the keys
    local function choose(name)
      press(state().tileRects[name])
      test.match(state().selected, name, "the tile of " .. name)
    end

    -- F2 shows a field in the file's tile, which has the keys; the tiles stay where they are, and what is typed keeps the ending
    choose("apples.txt")
    local before = state().tileRects
    test.key("F2")
    test.wait()
    local naming = state().naming
    test.match({ naming.field.x >= naming.tile.x, naming.field.x + naming.field.width <= naming.tile.x + naming.tile.width, naming.field.y > naming.tile.y + 40 },
      { true, true, true }, "the field in the tile, under its picture")
    test.match(state().tileRects["manifest_of_everything.lua"].y, before["manifest_of_everything.lua"].y, "the other tiles stay")
    test.text("pears")
    test.key("Return")
    test.waitUntil(function() return exists("pears.txt") and not exists("apples.txt") end, 5, "the name keeps its ending")
    test.waitUntil(function() return state().tileRects["pears.txt"] ~= nil end, 5, "the renamed file's tile")
    test.match({ state().naming == nil, state().selected }, { true, "pears.txt" }, "the renamed file is chosen")

    -- the last ending alone stays: archive.tar.gz is selected up to .gz
    choose("archive.tar.gz")
    test.key("F2")
    test.wait()
    test.text("backup")
    test.key("Return")
    test.waitUntil(function() return exists("backup.gz") end, 5, "the last ending stays")

    -- Escape leaves the name, and so does a press elsewhere when nothing was typed
    test.waitUntil(function() return state().tileRects["pears.txt"] ~= nil end, 5, "the tiles after the rename")
    choose("pears.txt")
    test.key("F2")
    test.wait()
    test.text("plums")
    test.key("Escape")
    test.wait()
    test.match({ state().naming == nil, exists("pears.txt"), exists("plums.txt") }, { true, true, false }, "Escape leaves the name")
    test.key("F2")
    test.wait()
    press(state().tileRects["backup.gz"])
    test.wait()
    test.match({ state().naming == nil, state().selected, exists("pears.txt") }, { true, "backup.gz", true }, "a press elsewhere leaves the name")

    -- a press elsewhere takes a changed name, and chooses what it is on
    choose("pears.txt")
    test.key("F2")
    test.wait()
    test.text("plums")
    press(state().tileRects["backup.gz"])
    test.waitUntil(function() return exists("plums.txt") end, 5, "a press elsewhere takes the changed name")
    test.match(state().selected, "backup.gz", "the pressed tile is chosen")

    -- a name that is taken keeps the field with what was typed, and the panel says why
    test.waitUntil(function() return state().tileRects["plums.txt"] ~= nil end, 5, "the tiles after the rename")
    choose("plums.txt")
    test.key("F2")
    test.wait()
    test.key("Ctrl+A")
    test.text("backup.gz")
    test.key("Return")
    test.wait()
    test.match({ state().naming ~= nil, state().message }, { true, "backup.gz is there already." }, "a name that is taken keeps the field")
    test.key("Ctrl+A")
    test.text("cherries.txt")
    test.key("Return")
    test.waitUntil(function() return exists("cherries.txt") end, 5, "another name is taken")
    test.match({ state().naming == nil, state().message == nil }, { true, true }, "the field and the reason go")

    -- a folder has no ending, so its whole name is selected: in the tree, F2 shows the field in the folder's row, and the grid stays where it is
    test.waitUntil(function() return state().treeRects["v1.2"] ~= nil end, 5, "the folder's row")
    press(state().treeRects["v1.2"])
    test.key("F2")
    test.wait()
    naming = state().naming
    local row = state().treeRects["v1.2"]
    test.match({ naming.field.y >= row.y, naming.field.y + naming.field.height <= row.y + row.height, state().dir }, { true, true, "" }, "the field in the folder's row")
    test.text("v2.0")
    test.key("Return")
    test.waitUntil(function() return exists("v2.0/old.txt") and not exists("v1.2") end, 5, "the folder's new name")

    -- New shows a tile of its own after the others, with an empty field; Escape makes nothing, and neither does a press elsewhere
    local x, y = panel.x + panel.width - 30, panel.y + panel.height - 30
    local function new(entry)
      test.click(x, y, 3)
      test.choose("New") test.choose(entry)
      test.wait()
    end
    test.waitUntil(function() return state().tileRects["v2.0"] ~= nil end, 5, "the tiles after the rename")
    before = state().tileRects
    new("File")
    naming = state().naming
    local last = before["manifest_of_everything.lua"]
    test.match({ naming.tile.y > last.y or naming.tile.x > last.x, state().tileRects["backup.gz"].x }, { true, before["backup.gz"].x }, "a new file's tile is the last")
    test.key("Escape")
    test.wait()
    new("File")
    press(state().tileRects["backup.gz"])
    test.wait()
    test.match({ state().naming == nil, state().count }, { true, 4 }, "nothing is made without a name")

    -- a new file in a folder of the tree shows that folder in the grid, and is chosen there once it has its name
    press(state().treeRects["v2.0"], 3)
    test.choose("New") test.choose("File")
    test.wait()
    test.match({ state().dir, state().naming ~= nil }, { "v2.0/", true }, "New in a folder shows the folder")
    test.text("new.txt")
    test.key("Return")
    test.waitUntil(function() return exists("v2.0/new.txt") end, 5, "New makes the file in the folder")
    test.match(state().selected, "v2.0/new.txt", "the new file is chosen")

    test.call("fs.remove", folder)
  end,
}
