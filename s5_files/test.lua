-- the files panel shows the tool's folder as a tree of its folders beside a grid of the chosen folder's files: a click on a folder of the
-- tree chooses it, a double click or Return shows it in the grid, and its arrow, Right and Left open or close it; a click on a tile chooses a file through
-- the tool's handler, and a double click opens it with its kind's open; it follows the folder's changes, and its right click's menu makes the tool's own kind of file, renames, and deletes into the
-- system's trash, a folder with all in it
return {
  preset = "preset.lua",
  run = function(test)
    -- a panel's id by its type
    local function idOf(type)
      for _, panel in ipairs(test.panels()) do
        if panel.type == type then
          return panel.id
        end
      end
    end
    local function notes()
      return test.panel(idOf("notes.opened")).state
    end
    -- the test reads and writes files with fs, through test.call, as a plugin calls it
    local function exists(path)
      return test.call("fs.info", path) ~= nil
    end
    local function write(path, text)
      assert(test.call("fs.write", path, text))
    end
    -- a test's trash is in its own data folder, which the core gives it, never the user's (OpenECS DESIGN 17.5); Windows has none, and there the
    -- trash is the Recycle Bin, which the test does not look in
    local data = os.getenv("XDG_DATA_HOME")
    local trash = data and (data .. "/Trash/")

    local folder = notes().folder
    -- files that a run that stopped early left go first
    for _, name in ipairs({ "milk.txt", "bread.txt", "banana.txt", "dropped.txt", "dropped 2.txt", "fruit/dropped.txt", "fruit/dropped 2.txt",
      "fruit/dropped note.txt", "fruit/apples.txt", "box/inside.txt", "box", "zebra crossing on a very long road.txt" }) do
      test.call("fs.remove", folder .. name)
    end
    local files = idOf("files.tree")
    local panel = test.rect(files)
    local function state()
      return test.panel(files).test
    end
    -- waits until the grid has a tile of a file, by its path in the folder, or none: the panel follows the folder through fs's watch
    local function waitForTile(path, there)
      test.waitUntil(function()
        return (state().icons[path] ~= nil) == there
      end, 5, path .. (there and " in the grid" or " gone from the grid"))
    end
    test.waitUntil(function()
      return state().count == 3
    end, 5, "the grid without the files of an earlier run")
    -- the middle of an element of the top row, by its name in the panel's bar
    local function barAt(name)
      local rect = state().bar[name]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end
    -- the tree's rows, below the top row of the switch, the search and the lock: the folder itself, then its folders by name
    local function row(i)
      return panel.x + 60, panel.y + 49 + 22 * (i - 1)
    end
    -- the grid's tiles, beside the tree and the divider, below the row of the shown folder's path: its folders, then its files, by name;
    -- the tree is 160 wide at first, and shift moves the tiles by another width
    local function tile(i, shift)
      return panel.x + 216 + 88 * (i - 1) + (shift or 0), panel.y + 96
    end
    -- the arrow that opens or closes a folder of the tree's top in it
    local function arrow(i)
      return panel.x + 34, panel.y + 49 + 22 * (i - 1)
    end
    -- the first folder of the grid's path shows the top, as a double click on the tree's top does, where a click before it would make the
    -- first of the two a double click
    local function top()
      test.click(panel.x + 210, panel.y + 50)
    end
    local besideTiles = { panel.x + 300, panel.y + panel.height - 20 }

    -- the tree shows the folders only: the folder, then fruit; below them is nothing to choose, as apples.txt and plumber.txt are in the grid
    test.match(state(), { dir = "", treeShown = true, treeWidth = 160 }, "the top folder shows, with the tree")
    -- each tile shows a picture of its kind of fs's: a folder, and a page of text for the tool's notes
    test.match(state().icons, { fruit = "folder", ["apples.txt"] = "fileText", ["plumber.txt"] = "fileText" }, "the tiles' pictures")
    test.click(row(3))
    test.match(state(), { dir = "" }, "the tree has no third row: its files are not in it")
    -- every tree's rule (OpenECS-std DESIGN 5): a click on fruit chooses it, for its menu and keys, and neither opens it nor moves the grid;
    -- Right opens it
    test.click(row(2))
    test.match({ state().dir, state().treeChosen, state().open.fruit }, { "", "fruit" }, "a click on fruit chooses it, and the grid stays")
    test.key("Right")
    test.match(state(), { dir = "", open = { fruit = true } }, "Right opens fruit")
    test.wait(0.5)
    -- a double click on fruit shows it in the grid, which fills with its folders and files, dried and kiwi.txt
    test.click(row(2))
    test.click(row(2))
    test.match(state(), { dir = "fruit/", open = { fruit = true } }, "a double click on fruit shows it in the grid")
    test.click(tile(2))
    test.match(notes(), { chosen = "fruit/kiwi.txt" }, "the grid shows fruit's files")
    -- open, fruit shows its folder dried and not kiwi.txt; a click on dried chooses it, and a double click shows it
    test.click(row(4))
    test.match(state(), { dir = "fruit/" }, "the tree has no row for kiwi.txt")
    test.click(row(3))
    test.match({ state().dir, state().treeChosen }, { "fruit/", "fruit/dried" }, "a click on dried chooses it, and the grid stays")
    test.wait(0.5)
    test.click(row(3))
    test.click(row(3))
    test.match({ state().dir, state().open["fruit/dried"] }, { "fruit/dried/" }, "a double click shows dried, below fruit, and opens nothing")
    -- fruit's arrow closes it and opens it again, and Left on the chosen fruit closes it; the grid stays
    test.click(arrow(2))
    test.match({ state().dir, state().open.fruit }, { "fruit/dried/" }, "a click on fruit's arrow closes it, and the grid stays")
    test.click(arrow(2))
    test.match(state(), { dir = "fruit/dried/", open = { fruit = true } }, "and opens it")
    test.click(row(2))
    test.key("Left")
    test.match({ state().dir, state().open.fruit }, { "fruit/dried/" }, "Left closes the chosen fruit")
    test.wait(0.5)
    -- a double click on the top shows it; then Down chooses fruit, and Return shows it, as a double click does; Up and Return show the top
    test.click(row(1))
    test.click(row(1))
    test.match(state(), { dir = "", open = { [""] = true } }, "a double click on the top shows it")
    test.key("Down")
    test.match({ state().dir, state().treeChosen }, { "", "fruit" }, "Down chooses fruit, and the grid stays")
    test.key("Return")
    test.match(state(), { dir = "fruit/" }, "Return shows fruit")
    test.key("Up")
    test.key("Return")
    test.match({ state().dir, state().open.fruit }, { "" }, "Up and Return show the top, and fruit stays closed")

    -- one click on a tile chooses a file, and a second one soon after opens it, each with the tool's handler
    local x, y = tile(2)
    test.click(x, y)
    test.match(notes(), { chosen = "apples.txt", opened = "" }, "a click chooses the file")
    -- a file that a plugin opens itself opens there, also when the user chose a program for its ending
    test.setSetting("process.programs", { txt = "openecs-no-such-program" })
    test.click(x, y)
    test.match(notes(), { chosen = "apples.txt", opened = "apples.txt" }, "a double click opens the file")
    test.setSetting("process.programs", nil)

    -- a double click on a folder's tile shows it in the grid and chooses it in the tree, with the folders above it open
    test.click(tile(1))
    test.click(tile(1))
    test.match(state(), { dir = "fruit/" }, "a double click on fruit's tile shows fruit")
    test.click(tile(1))
    test.click(tile(1))
    test.match(state(), { dir = "fruit/dried/", open = { [""] = true, fruit = true } }, "and on dried's, with fruit open in the tree")
    test.click(row(4))
    test.match(state(), { dir = "fruit/dried/" }, "the tree chose dried, below fruit")
    -- the path's first folder shows the top again
    top()
    test.match(state(), { dir = "" }, "the path's first folder shows the top")
    test.click(arrow(2))
    top()

    -- Left and Right choose the tile before or after, and Return opens it, while the grid has the keys
    test.click(tile(2))
    test.key("Right")
    test.match(state(), { selected = "plumber.txt" }, "Right chooses the next tile")
    test.key("Left")
    test.key("Left")
    test.match(state(), { selected = "fruit" }, "Left chooses the tile before")
    test.key("Return")
    test.match(state(), { dir = "fruit/" }, "Return opens the folder")
    top()
    test.wait(0.5)

    -- over the divider, the pointer shows two arrows across, as over a divider between panels, and the default shape again off it
    test.move(panel.x + 173, panel.y + 300)
    test.match(state(), { cursor = "resizeX" }, "the pointer over the divider")
    test.move(panel.x + 300, panel.y + 300)
    test.match(state(), { cursor = "default" }, "the pointer off the divider")

    -- the divider between the tree and the grid changes the tree's width at a drag, and the panel's saved state keeps it
    test.drag(panel.x + 173, panel.y + 300, panel.x + 253, panel.y + 300)
    test.match(state(), { treeWidth = 240 }, "the drag widens the tree")
    test.click(tile(2, 80))
    test.match(notes(), { chosen = "apples.txt" }, "the grid moves along")
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.match(state(), { treeWidth = 240 }, "the width stays after the panel is made again")
    test.click(tile(3, 80))
    test.match(notes(), { chosen = "plumber.txt" }, "and the grid is where it was")
    test.drag(panel.x + 253, panel.y + 300, panel.x + 173, panel.y + 300)
    test.match(state(), { treeWidth = 160 }, "the drag narrows the tree back")
    test.wait(0.5)

    -- the switch in the top row hides the tree, so the grid takes the whole panel; the saved state keeps it, and files.toggleTree shows it
    local switch = state().bar.folders
    test.click(panel.x + switch.x + 8, panel.y + switch.y + switch.height / 2)
    test.match(state(), { treeShown = false }, "the switch hides the tree")
    test.click(tile(2, -170))
    test.match(notes(), { chosen = "apples.txt" }, "the grid takes the tree's room")
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.match(state(), { treeShown = false }, "the tree stays hidden after the panel is made again")
    test.click(tile(3, -170))
    test.match(notes(), { chosen = "plumber.txt" }, "and the grid keeps its room")
    test.call("files.toggleTree")
    test.match(state(), { treeShown = true }, "files.toggleTree shows the tree")
    test.wait(0.5)

    -- a file that another program writes into the folder shows in the grid, in its place by name
    write(folder .. "banana.txt", "Yellow.\n")
    waitForTile("banana.txt", true)
    test.click(tile(3))
    test.match(notes(), { chosen = "banana.txt" }, "the panel follows the folder")
    test.call("fs.remove", folder .. "banana.txt")
    waitForTile("banana.txt", false)

    -- a right click beside the tiles opens the menu of New: a folder, the tool's note, or a file; the note's entry asks for a name in a
    -- tile of its own, whose field has the keys, and Return makes it with the tool's make
    test.click(besideTiles[1], besideTiles[2], 3)
    test.choose("New") test.choose("Note")
    -- the field shows, and takes the keys, at the panel's next draw
    test.wait()
    test.text("milk")
    test.key("Return")
    test.waitUntil(function()
      return exists(folder .. "milk.txt")
    end, 5, "New makes a note with the tool's make")

    -- a right click on a tile chooses it, and its menu's Rename asks for the new name
    waitForTile("milk.txt", true)
    x, y = tile(3)
    test.click(x, y, 3)
    test.choose("Rename")
    test.wait()
    test.key("Ctrl+A")
    test.text("bread.txt")
    test.key("Return")
    test.waitUntil(function()
      return exists(folder .. "bread.txt") and not exists(folder .. "milk.txt")
    end, 5, "Rename renames the chosen file")

    -- a long name wraps onto a second line, and is cut there with an ellipsis at its tile's width, so nothing is drawn in the gap before the
    -- next tile
    local long = "zebra crossing on a very long road.txt"
    write(folder .. long, "Long.\n")
    waitForTile("milk.txt", false)
    waitForTile("bread.txt", true)
    waitForTile(long, true)
    test.move(besideTiles[1], besideTiles[2])
    test.wait()
    local gap = test.pixel(panel.x + 528, panel.y + 70)
    for gy = panel.y + 70, panel.y + 160 do
      for gx = panel.x + 527, panel.x + 529 do
        test.match(test.pixel(gx, gy), gap, ("nothing is drawn between the tiles at %d, %d"):format(gx - panel.x, gy - panel.y))
      end
    end
    -- the long name's tile is the fifth, and its name's second line is drawn below the first
    local drawn = false
    for gy = panel.y + 144, panel.y + 154 do
      for gx = panel.x + 534, panel.x + 610 do
        drawn = drawn or test.pixel(gx, gy) ~= gap
      end
    end
    test.match(drawn, true, "the long name's second line")
    test.call("fs.remove", folder .. long)
    waitForTile(long, false)

    -- the search field in the top row shows in the grid only the files whose name holds its text, whatever its case, in every folder below
    -- the shown one
    test.click(barAt("search"))
    test.text("PLUM")
    test.wait()
    test.click(tile(1))
    test.match(notes(), { chosen = "plumber.txt" }, "the search shows only plumber.txt")
    test.click(barAt("search"))
    test.key("Ctrl+A")
    test.text("kiwi")
    test.wait()
    test.click(tile(1))
    test.match(notes(), { chosen = "fruit/kiwi.txt" }, "the search finds kiwi.txt in fruit")
    test.click(barAt("search"))
    test.key("Ctrl+A")
    test.key("Backspace")
    test.wait()

    -- Delete asks first
    x, y = tile(3)
    test.click(x, y, 3)
    test.choose("Delete")
    test.match(test.dialog(), { title = "Delete bread.txt" }, "Delete asks")
    test.key("Return")
    test.waitUntil(function()
      return not exists(folder .. "bread.txt")
    end, 5, "the answer deletes the file")
    -- it is in the trash, whose info file says where it came from, so the file manager puts it back
    if trash then
      test.match(exists(trash .. "files/bread.txt"), true, "bread.txt is in the trash")
      local info = test.call("fs.read", trash .. "info/bread.txt.trashinfo") or ""
      test.match(info:match("Path=[^\n]*bread%.txt\n") ~= nil, true, "the trash knows where bread.txt came from")
    end

    -- a file that another application drops on the panel is copied into the folder under the pointer: beside the tiles, the shown folder;
    -- on a file's tile, its folder, under a free name; on a folder's tile, or on a folder in the tree, that folder
    local outside = folder .. "../dropped.txt"
    write(outside, "From elsewhere.\n")
    test.dropFiles(besideTiles[1], besideTiles[2], { outside })
    test.waitUntil(function()
      return exists(folder .. "dropped.txt")
    end, 5, "a dropped file is copied into the folder")
    waitForTile("dropped.txt", true)
    x, y = tile(2)
    test.dropFiles(x, y, { outside })
    test.waitUntil(function()
      return exists(folder .. "dropped 2.txt")
    end, 5, "dropped on a file, into its folder, under a free name")
    x, y = tile(1)
    test.dropFiles(x, y, { outside })
    test.waitUntil(function()
      return exists(folder .. "fruit/dropped.txt")
    end, 5, "dropped on a folder's tile, into the folder")
    x, y = row(2)
    test.dropFiles(x, y, { outside })
    test.waitUntil(function()
      return exists(folder .. "fruit/dropped 2.txt")
    end, 5, "dropped on a folder in the tree, into the folder")
    -- data of another type goes to the tool's handler of that type, with the folder under the pointer: here text makes a note
    test.dropText(x, y, "Dropped words.")
    test.waitUntil(function()
      return exists(folder .. "fruit/dropped note.txt")
    end, 5, "dropped text goes to the tool's handler, with the folder")
    for _, name in ipairs({ "dropped.txt", "dropped 2.txt", "fruit/dropped.txt", "fruit/dropped 2.txt", "fruit/dropped note.txt" }) do
      test.call("fs.remove", folder .. name)
    end
    test.call("fs.remove", outside)
    waitForTile("dropped.txt", false)
    waitForTile("dropped 2.txt", false)
    top()

    -- a tile dragged onto a folder in the tree moves its file there
    x, y = tile(2)
    local tx, ty = row(2)
    test.drag(x, y, tx, ty)
    test.waitUntil(function()
      return exists(folder .. "fruit/apples.txt") and not exists(folder .. "apples.txt")
    end, 5, "a tile dragged onto fruit in the tree moves apples.txt into it")
    assert(test.call("fs.move", folder .. "fruit/apples.txt", folder .. "apples.txt"))
    waitForTile("apples.txt", true)
    top()

    -- a tile dragged onto a folder of the grid's path above it moves its file there, as with the tree hidden: kiwi.txt, in fruit, onto
    -- the path's first folder, the top
    test.click(tile(1))
    test.click(tile(1))
    test.match(state().dir, "fruit/", "fruit shows, for the drag onto its path")
    x, y = tile(2)
    test.drag(x, y, panel.x + 210, panel.y + 50)
    test.waitUntil(function()
      return exists(folder .. "kiwi.txt") and not exists(folder .. "fruit/kiwi.txt")
    end, 5, "a tile dragged onto the path's top moves kiwi.txt into it")
    assert(test.call("fs.move", folder .. "kiwi.txt", folder .. "fruit/kiwi.txt"))
    waitForTile("fruit/kiwi.txt", true)
    top()

    -- Show in Files chooses the opened note in the files panel, without the tool's choose, and shows its folder in the grid and the tree;
    -- a locked panel stays where it is
    local opened = test.rect(idOf("notes.opened"))
    x, y = tile(2)
    test.click(x, y)
    test.click(x, y)
    x, y = tile(3)
    test.click(x, y)
    test.match(state(), { selected = "plumber.txt" }, "plumber.txt is chosen")
    test.click(opened.x + 50, opened.y + 20)
    test.wait()
    test.match(state(), { selected = "apples.txt", dir = "" }, "Show in Files chooses the opened note")
    test.match(notes(), { chosen = "plumber.txt" }, "without the tool's choose")
    for _, other in ipairs(test.panels()) do
      if other.type == "files.tree" and other.workspace == 2 then
        assert(test.panel(other.id).state.selected ~= "apples.txt", "a files panel that is not shown, in another workspace, stays where it is")
      end
    end
    test.click(x, y)
    test.call("files.lock")
    test.click(opened.x + 50, opened.y + 20)
    test.wait()
    test.match(state(), { selected = "plumber.txt", locked = true }, "a locked panel stays")
    test.click(x, y)
    test.call("files.lock")
    test.match(state(), { locked = false }, "and unlocks")
    -- the Lock toggle is at the right end of the top row, as every panel that locks has it
    local bar = state().bar
    test.match(bar.lock.x > bar.forward.x and bar.lock.x > bar.search.x, true, "Lock is at the top row's right end")
    -- a note in a folder shows its folder
    test.click(row(2))
    test.click(row(2))
    test.click(tile(2))
    test.click(tile(2))
    top()
    test.click(opened.x + 50, opened.y + 20)
    test.wait()
    test.match(state(), { selected = "fruit/kiwi.txt", dir = "fruit/", open = { [""] = true } }, "Show in Files shows kiwi.txt in fruit")
    -- Show in Files again, of the file that the panel shows already, leaves the panel as it is: the top folder closed in the tree stays closed
    test.click(panel.x + 34 - 16, panel.y + 49)
    test.wait()
    assert(not state().open[""], "the arrow closes the top folder")
    test.click(opened.x + 50, opened.y + 20)
    test.wait()
    test.match(state(), { selected = "fruit/kiwi.txt", dir = "fruit/" }, "kiwi.txt stays chosen")
    assert(not state().open[""], "a file shown already leaves the panel as it is")
    top()

    -- a folder made after the panel opened is watched too: a file that another program writes into it shows when the folder shows
    test.click(besideTiles[1], besideTiles[2], 3)
    test.choose("New") test.choose("Folder")
    test.wait()
    -- the name of a folder that is there already keeps the field typing, as a file's does
    test.text("fruit")
    test.key("Return")
    test.key("Ctrl+A")
    test.text("box")
    test.key("Return")
    x, y = row(2)
    test.waitUntil(function()
      test.click(x, y)
      test.click(x, y)
      return state().dir == "box/"
    end, 5, "New folder makes a folder, first in the tree")
    write(folder .. "box/inside.txt", "Inside.\n")
    x, y = tile(1)
    test.waitUntil(function()
      test.click(x, y)
      return state().selected == "box/inside.txt"
    end, 5, "the new folder is watched")
    -- a right click on a folder in the tree opens its menu, whose Delete asks about it; the folder goes to the trash with all in it, and the
    -- grid shows the top again
    x, y = row(2)
    test.click(x, y, 3)
    test.choose("Delete")
    test.match(test.dialog(), { title = "Delete box" }, "Delete asks about the folder")
    test.key("Return")
    test.waitUntil(function()
      return not exists(folder .. "box") and state().dir == ""
    end, 5, "the folder is deleted, with the file in it")
    if trash then
      test.match(exists(trash .. "files/box/inside.txt"), true, "box is in the trash, with inside.txt")
      test.call("fs.remove", trash)
    end
  end,
}
