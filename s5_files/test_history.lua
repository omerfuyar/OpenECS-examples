-- the files panel's keys and its history: Delete deletes the file chosen in the grid, or the folder chosen in the tree, after asking, and
-- F2 renames it; each New, rename, move and delete is a record of the history that the tool gives, so Ctrl+Z takes it back and Ctrl+Y makes
-- it again: an undone delete comes back from the copy that the panel kept, and an undone New goes away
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
    -- a folder of this test's own, beside the notes' folder, as the example's other tests change that one while this one runs
    local folder = test.panel(idOf("notes.opened")).state.folder:gsub("folder/$", "history/")
    test.call("fs.remove", folder)
    assert(test.call("fs.write", folder .. "apples.txt", "Red.\n"))
    assert(test.call("fs.write", folder .. "plumber.txt", "Pipes.\n"))
    assert(test.call("fs.write", folder .. "fruit/kiwi.txt", "Green.\n"))
    test.call("files.setFolder", folder)
    local function exists(path)
      return test.call("fs.info", folder .. path) ~= nil
    end
    local function read(path)
      return test.call("fs.read", folder .. path)
    end
    -- the labels of the history's records, the oldest first, and how many are done
    local function records()
      local kept = test.call("history.state", test.call("history.open", "notes"))
      local labels = {}
      for i, record in ipairs(kept.records) do
        labels[i] = record.label
      end
      return labels, kept.position
    end
    -- the tree's rows and the grid's tiles, as test.lua places them
    local function row(i)
      return panel.x + 60, panel.y + 49 + 22 * (i - 1)
    end
    local function tile(i)
      return panel.x + 216 + 88 * (i - 1), panel.y + 96
    end
    local besideTiles = { panel.x + 300, panel.y + panel.height - 20 }
    -- waits until the grid has a tile of a file, by its path in the folder, or none: the panel follows the folder through fs's watch
    local function waitForTile(path, there)
      test.waitUntil(function()
        return (state().icons[path] ~= nil) == there
      end, 5, path .. (there and " in the grid" or " gone from the grid"))
    end

    waitForTile("plumber.txt", true)
    local plumber = read("plumber.txt")

    -- the copies that other runs of the tool kept for their undo, each run's in a folder named by its process id: the id of the system's first
    -- program stands for a run that goes on, and one that no program has for a run that ended
    local kept = test.panel(idOf("notes.opened")).state.data .. "files/kept/"
    local goesOn, ended = kept .. (package.config:sub(1, 1) == "\\" and "4/" or "1/"), kept .. "999999999/"
    assert(test.call("fs.write", goesOn .. "1/note.txt", "Kept.\n"))
    assert(test.call("fs.write", ended .. "1/note.txt", "Left.\n"))

    -- Delete, while the grid has the keys, deletes the chosen file after asking, as the menu's Delete does; Ctrl+Z brings it back as it was,
    -- and Ctrl+Y deletes it again
    test.click(tile(3))
    test.match(state(), { selected = "plumber.txt" }, "plumber.txt is chosen")
    test.key("Delete")
    test.match(test.dialog(), { title = "Delete plumber.txt" }, "Delete asks")
    test.key("Return")
    test.waitUntil(function()
      return not exists("plumber.txt")
    end, 5, "Delete deletes the chosen file")
    test.match(records(), { "Delete plumber.txt" }, "the delete is a record of the tool's history")
    test.match({ test.call("fs.info", goesOn .. "1/note.txt") ~= nil, test.call("fs.info", ended) ~= nil }, { true, false },
      "the first copy leaves those of a run that goes on, and removes those of one that ended")
    test.call("fs.remove", goesOn)
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("plumber.txt")
    end, 5, "Ctrl+Z brings the file back")
    test.match(read("plumber.txt"), plumber, "as it was")
    test.key("Ctrl+Y")
    test.waitUntil(function()
      return not exists("plumber.txt")
    end, 5, "Ctrl+Y deletes it again")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("plumber.txt")
    end, 5, "and Ctrl+Z brings it back again")
    waitForTile("plumber.txt", true)

    -- F2 renames the chosen file through the name field; Ctrl+Z gives it its name back
    test.click(tile(2))
    test.match(state(), { selected = "apples.txt" }, "apples.txt is chosen")
    test.key("F2")
    test.wait()
    test.key("Ctrl+A")
    test.text("pears.txt")
    test.key("Return")
    test.waitUntil(function()
      return exists("pears.txt") and not exists("apples.txt")
    end, 5, "F2 renames the chosen file")
    -- a change drops the records that were undone, as the delete is
    test.match(records(), { "Rename apples.txt to pears.txt" }, "the rename is a record, in place of the delete undone")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("apples.txt") and not exists("pears.txt")
    end, 5, "Ctrl+Z renames it back")
    test.key("Ctrl+Y")
    test.waitUntil(function()
      return exists("pears.txt") and not exists("apples.txt")
    end, 5, "Ctrl+Y renames it again")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("apples.txt")
    end, 5, "and back")
    waitForTile("apples.txt", true)

    -- New makes a note with the tool's make, which adds its ending; Ctrl+Z takes the note away, and Ctrl+Y brings it back with what it held
    test.click(besideTiles[1], besideTiles[2], 3)
    test.choose("New") test.choose("Note")
    test.wait()
    test.text("milk")
    test.key("Return")
    test.waitUntil(function()
      return exists("milk.txt")
    end, 5, "New makes a note")
    test.match(records(), { "New note milk" }, "New is a record")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return not exists("milk.txt")
    end, 5, "Ctrl+Z takes the new note away")
    test.key("Ctrl+Y")
    test.waitUntil(function()
      return exists("milk.txt")
    end, 5, "Ctrl+Y brings it back")
    test.match(read("milk.txt"), "A new note.\n", "with what it held")
    test.call("fs.remove", folder .. "milk.txt")
    waitForTile("milk.txt", false)

    -- a tile dragged onto a folder's tile in the grid moves its file into the folder; Ctrl+Z moves it back
    test.click(tile(2))
    local x, y = tile(2)
    local tx, ty = tile(1)
    test.drag(x, y, tx, ty)
    test.waitUntil(function()
      return exists("fruit/apples.txt") and not exists("apples.txt")
    end, 5, "a tile dragged onto fruit's tile moves apples.txt into it")
    test.match(records(), { "New note milk", "Move apples.txt into fruit" }, "the move is a record")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("apples.txt") and not exists("fruit/apples.txt")
    end, 5, "Ctrl+Z moves it back")
    waitForTile("apples.txt", true)

    -- New folder, then a file in it; Delete on the folder chosen in the tree deletes it with all in it, and Ctrl+Z brings both back
    test.click(besideTiles[1], besideTiles[2], 3)
    test.choose("New") test.choose("Folder")
    test.wait()
    test.text("box")
    test.key("Return")
    test.waitUntil(function()
      return exists("box")
    end, 5, "New folder makes box")
    assert(test.call("fs.write", folder .. "box/inside.txt", "Inside.\n"))
    waitForTile("box", true)
    -- box is the tree's second row, before fruit
    test.click(row(2))
    test.match(state(), { treeChosen = "box" }, "a click chooses box in the tree")
    test.key("Delete")
    test.match(test.dialog(), { title = "Delete box" }, "Delete asks about the folder that the tree chose")
    test.key("Return")
    test.waitUntil(function()
      return not exists("box")
    end, 5, "Delete deletes the folder")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("box/inside.txt")
    end, 5, "Ctrl+Z brings the folder back, with the file in it")
    -- F2 renames the folder that the tree chose
    test.click(row(2))
    test.key("F2")
    test.wait()
    test.key("Ctrl+A")
    test.text("crate")
    test.key("Return")
    test.waitUntil(function()
      return exists("crate/inside.txt") and not exists("box")
    end, 5, "F2 renames the folder that the tree chose")
    test.key("Ctrl+Z")
    test.waitUntil(function()
      return exists("box/inside.txt") and not exists("crate")
    end, 5, "Ctrl+Z gives it its name back")
    test.call("files.setFolder", "")
    test.call("fs.remove", folder)
  end,
}
