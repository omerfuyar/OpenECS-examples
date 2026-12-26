-- a test without a preset starts from the launcher, which lists the presets; here, the ones in user/. A tool keeps one session, its last,
-- so the launcher lists no saved sessions (OpenECS DESIGN 13.4). This test names no folder of tools, so none has a last session, and the
-- presets are by name; test-tools.lua names one

-- the chosen entry, as the launcher's panel saves it
local function chosen(test)
  return test.session().workspaces[1].windows[1].panels[1].state.selected
end

return {
  presets = "user/presets",
  run = function(test)
    test.match(chosen(test), { name = "drawing" }, "the first entry")

    test.key("Down")
    test.match(chosen(test), { name = "squares" }, "after Down")

    -- a row inside a section shows card at rest, hover under the pointer, and selected while pressed
    local panel = test.rect(1)
    local rowX, rowY = panel.x + panel.width - 40, panel.y + 89
    test.move(panel.x + 5, panel.y + 5)
    test.wait()
    test.match(test.pixel(rowX, rowY), test.setting("ecs.colorCard"), "unchosen row sits on card")
    test.move(rowX, rowY)
    test.wait()
    test.match(test.pixel(rowX, rowY), test.setting("ecs.colorHover"), "hovered row shows hover")
    test.press(rowX, rowY)
    test.wait()
    test.match(test.pixel(rowX, rowY), test.setting("ecs.colorAccent"), "pressed row shows press feedback")
    test.release(rowX, rowY)
    test.wait()
    test.match(chosen(test), { name = "drawing" }, "after a click on the first entry")

    -- Ctrl+F gives the keys to the search above the list, which shows only the entries that hold each word typed;
    -- Down there chooses among them, and Escape clears the search
    test.key("Ctrl+F")
    test.text("squa")
    test.key("Down")
    test.match(chosen(test), { name = "squares" }, "after a search for a tool")
    test.key("Escape")
    test.key("Up")
    test.match(chosen(test), { name = "drawing" }, "after the search is cleared")

    -- Open a preset… ends the tools, and the Folders section under them holds the folders of OpenECS that there are: in a test, the presets'
    -- that it names and the program's, as OpenECS's own are not there; Return opens one in the file manager, which a test only logs
    test.key("Down")
    test.key("Down")
    test.match(chosen(test), { link = "preset" }, "the way to another tool ends the tools")
    test.key("Down")
    test.match(chosen(test), { folder = "presets" }, "the presets' folder, under the tools")
    test.key("Down")
    test.match(chosen(test), { folder = "install" }, "the program's folder")
    test.key("Return")
    test.match(chosen(test), { folder = "install" }, "the launcher stays")

    -- a row is one line, which ends with an ellipsis where the panel is too narrow, so its tooltip has the whole path
    local folders = test.panel(1).test.rects.folders
    test.move(panel.x + folders.x + 60, panel.y + folders.y + folders.height - 12)
    test.waitUntil(test.tooltip, 3, "the folder's row has a tooltip")
    test.match(test.tooltip().text:match("^.*[/\\]$") ~= nil, true, "it is the folder's path")
  end,
}
