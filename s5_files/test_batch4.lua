-- Batch 4 features of the files panel: grid multi-selection (Ctrl+Click, Shift+Click, Ctrl+A, marquee drag, click collapse,
-- multi-drag move, atomic multi-delete undo), external drop target highlights, and folder navigation history (toolbar buttons, Alt+Left/Right,
-- MouseBack/MouseForward).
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
    -- the middle of an element of the top row, by its name in the panel's bar
    local function barAt(name)
      local rect = state().bar[name]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end

    -- Own temporary folder beside notes' folder so tests running in parallel never collide.
    local folder = test.panel(idOf("notes.opened")).state.folder:gsub("folder/$", "batch4/")
    test.call("fs.remove", folder)
    assert(test.call("fs.write", folder .. "alpha.txt", "A.\n"))
    assert(test.call("fs.write", folder .. "beta.txt", "B.\n"))
    assert(test.call("fs.write", folder .. "gamma.txt", "G.\n"))
    assert(test.call("fs.write", folder .. "box/in_box.txt", "In box.\n"))
    assert(test.call("fs.write", folder .. "sub/inside.txt", "Inside.\n"))
    assert(test.call("fs.write", folder .. "sub/deep/bottom.txt", "Bottom.\n"))
    assert(test.call("fs.write", folder .. "sub/other/side.txt", "Side.\n"))
    test.call("files.setFolder", folder)
    -- box, sub and the three files; the panel follows the folder through fs's watch
    local function waitForTiles()
      test.waitUntil(function()
        return state().count == 5
      end, 5, "the grid's five tiles")
    end
    waitForTiles()

    -- waits until files are where a test expects them, by their paths in the folder, and where they are not
    local function waitForFiles(there, gone, message)
      test.waitUntil(function()
        local right = true
        for _, path in ipairs(there) do
          right = right and test.call("fs.info", folder .. path) ~= nil
        end
        for _, path in ipairs(gone) do
          right = right and test.call("fs.info", folder .. path) == nil
        end
        return right
      end, 5, message)
    end

    local function row(i)
      return panel.x + 60, panel.y + 49 + 22 * (i - 1)
    end
    local function tile(i)
      return panel.x + 216 + 88 * (i - 1), panel.y + 96
    end
    local beside = { panel.x + 220, panel.y + panel.height - 24 }
    local topCrumb = { panel.x + 210, panel.y + 50 }

    local function clickTile(i, button, mod)
      local x, y = tile(i)
      test.click(x, y, button or 1, mod)
    end
    local function openTile(i)
      clickTile(i)
      clickTile(i)
    end

    -- Tiles sorted: folders first (box, sub), then files (alpha.txt, beta.txt, gamma.txt).
    -- 1. Ctrl+Click toggles selection, Shift+Click selects a range, clicking empty space clears it, Ctrl+A selects all.
    clickTile(3) -- alpha.txt
    test.match(state().chosen, { "alpha.txt" }, "plain click chooses alpha.txt alone")
    clickTile(5, 1, "Ctrl") -- gamma.txt
    test.match(state().chosen, { "alpha.txt", "gamma.txt" }, "Ctrl+Click adds gamma.txt")
    clickTile(3, 1, "Ctrl") -- toggle alpha.txt off
    test.match(state().chosen, { "gamma.txt" }, "Ctrl+Click toggles alpha.txt off")
    clickTile(3) -- set anchor = alpha.txt
    clickTile(5, 1, "Shift") -- gamma.txt
    test.match(state().chosen, { "alpha.txt", "beta.txt", "gamma.txt" }, "Shift+Click chooses contiguous range")

    -- Plain click on an already-selected tile collapses to that tile on release without dragging.
    clickTile(4) -- beta.txt
    test.match(state().chosen, { "beta.txt" }, "plain click on selected tile collapses selection on release")

    -- Plain click on empty grid space clears selection.
    test.click(beside[1], beside[2])
    test.match(state().chosen, {}, "clicking empty grid clears selection")

    -- Ctrl+A in the grid selects all tiles; Ctrl+A while focused in search keeps editing search instead of grid.
    test.key("Ctrl+A")
    test.match(state().chosen, { "box", "sub", "alpha.txt", "beta.txt", "gamma.txt" }, "Ctrl+A selects every tile in grid")
    test.click(barAt("search"))
    test.text("alp")
    test.wait()
    test.key("Ctrl+A")
    test.key("Backspace")
    test.wait()
    test.click(beside[1], beside[2])

    -- 2. Marquee drag on empty grid space: plain replace, Shift add, Ctrl toggle.
    local x3, y3 = tile(3)
    local x4 = tile(4)
    test.drag(x3 - 10, y3 + 48, x4 + 10, y3 - 10)
    test.match(state().chosen, { "alpha.txt", "beta.txt" }, "marquee replaces selection with intersected tiles")
    local x5, y5 = tile(5)
    test.drag(x5 + 20, y5 + 48, x5 - 10, y5 - 10, "Shift")
    test.match(state().chosen, { "alpha.txt", "beta.txt", "gamma.txt" }, "Shift marquee adds intersected tile")
    test.drag(x4 - 10, y3 + 48, x5 + 10, y3 - 10, "Ctrl")
    test.match(state().chosen, { "alpha.txt" }, "Ctrl marquee toggles intersected tiles")

    -- 3. Multi-drag moves all chosen items into a folder tile, and Ctrl+Z undoes atomically.
    clickTile(3)
    clickTile(4, 1, "Shift") -- alpha.txt, beta.txt
    local x1, y1 = tile(1) -- box folder tile
    test.drag(x3, y3, x1, y1)
    waitForFiles({ "box/alpha.txt", "box/beta.txt" }, { "alpha.txt", "beta.txt" }, "dragging selected tile moves all selected items into folder")
    test.key("Ctrl+Z")
    waitForFiles({ "alpha.txt", "beta.txt" }, { "box/alpha.txt", "box/beta.txt" }, "Ctrl+Z undoes multi-item move together")
    waitForTiles()

    -- 4. Atomic multi-file Delete + single Ctrl+Z undo.
    clickTile(4)
    clickTile(5, 1, "Shift") -- beta.txt, gamma.txt
    test.key("Delete")
    test.match(test.dialog(), { title = "Delete 2 items" }, "Delete asks once for 2 items")
    test.key("Return")
    waitForFiles({}, { "beta.txt", "gamma.txt" }, "both files deleted together")
    test.key("Ctrl+Z")
    waitForFiles({ "beta.txt", "gamma.txt" }, {}, "Ctrl+Z restores both deleted files together")
    waitForTiles()
    -- one of the two is gone before the answer, so only the other can go to the trash; its undo brings that one back
    clickTile(4)
    clickTile(5, 1, "Shift")
    test.key("Delete")
    test.match(test.dialog(), { title = "Delete 2 items" }, "Delete asks for both")
    test.call("fs.remove", folder .. "gamma.txt")
    test.key("Return")
    waitForFiles({}, { "beta.txt", "gamma.txt" }, "the file that was still there is deleted")
    test.match(type(state().message), "string", "the panel says why the other could not go")
    test.key("Ctrl+Z")
    waitForFiles({ "beta.txt" }, { "gamma.txt" }, "Ctrl+Z restores what the delete took")
    assert(test.call("fs.write", folder .. "gamma.txt", "G.\n"))
    waitForTiles()
    -- a change that works takes the message away, whose line moved the tiles down
    test.click(beside[1], beside[2], 3)
    test.choose("New") test.choose("File")
    test.wait()
    test.text("last.txt")
    test.key("Return")
    waitForFiles({ "last.txt" }, {}, "a new file")
    test.call("fs.remove", folder .. "last.txt")
    waitForTiles()

    -- 5. External DragOver / DragLeave target feedback across folder tile, file tile, empty grid, tree row, and breadcrumb.
    test.dropOver(tile(2)) -- sub folder tile
    test.match(state().dropTarget, "tile:sub", "dropOver folder tile highlights tile:sub")
    test.dropOver(tile(3)) -- alpha.txt file tile -> falls through to grid
    test.match(state().dropTarget, "grid", "dropOver file tile highlights grid")
    test.dropOver(beside[1], beside[2])
    test.match(state().dropTarget, "grid", "dropOver empty grid highlights grid")
    test.dropOver(row(3)) -- sub in tree (1=top, 2=box, 3=sub)
    test.match(state().dropTarget, "tree:sub", "dropOver tree folder highlights tree:sub")
    test.dropOver(topCrumb[1], topCrumb[2])
    test.match(state().dropTarget, "crumb:", "dropOver root crumb highlights crumb:")
    test.dropLeave()
    test.match(state().dropTarget, nil, "dropLeave clears dropTarget")

    -- 6. Navigation history: double click into sub -> deep, then Back/Forward via mouse buttons, Alt keys, and toolbar buttons.
    openTile(2) -- sub/
    test.match(state(), { dir = "sub/", canBack = true, canForward = false }, "entered sub/")
    openTile(1) -- sub/deep/ (folders sorted: deep, other)
    test.match(state(), { dir = "sub/deep/", canBack = true, canForward = false }, "entered sub/deep/")

    -- MouseBack (button 4) and MouseForward (button 5) go back/forward, including when search field has focus.
    test.click(barAt("search"))
    test.click(beside[1], beside[2], 4)
    test.match(state(), { dir = "sub/", canBack = true, canForward = true }, "button 4 navigates back while search had focus")
    test.click(beside[1], beside[2], 5)
    test.match(state(), { dir = "sub/deep/", canBack = true, canForward = false }, "button 5 navigates forward")

    -- Alt+Left / Alt+Right and MouseBack / MouseForward key helper.
    test.key("Alt+Left")
    test.match(state(), { dir = "sub/", canForward = true }, "Alt+Left steps back")
    test.key("MouseForward")
    test.match(state(), { dir = "sub/deep/", canForward = false }, "MouseForward steps forward")

    -- Toolbar Back / Forward buttons + branching history truncation.
    test.call("files.back")
    test.match(state().dir, "sub/", "files.back steps back to sub/")
    -- Enter other/ to truncate forward history (sub/deep/).
    openTile(2) -- other/
    test.match(state(), { dir = "sub/other/", canBack = true, canForward = false }, "entering other/ drops stale forward history")

    -- Toolbar Back button click; its tooltip names the key of files.back, the first of the two that run it, and the search's the key of ui.find.
    test.move(barAt("search"))
    test.wait(0.8)
    test.match(test.tooltip(), { text = "Filter by typed words", keys = "Ctrl+F" }, "the search's tooltip")
    test.move(barAt("back"))
    test.wait(0.8)
    test.match(test.tooltip(), { text = "Back", keys = "Alt+Left" }, "the Back button's tooltip")
    test.click(barAt("back"))
    test.match(state(), { dir = "sub/", canBack = true, canForward = true }, "toolbar Back button navigates to sub/")
    test.click(barAt("forward"))
    test.match(state(), { dir = "sub/other/", canBack = true, canForward = false }, "toolbar Forward button navigates to sub/other/")

    -- Back to root.
    test.key("MouseBack")
    test.key("MouseBack")
    test.match(state(), { dir = "", canBack = false, canForward = true }, "back to root folder")

    -- Clean up temporary folder.
    test.call("fs.remove", folder)
  end,
}
