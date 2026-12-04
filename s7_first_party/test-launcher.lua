-- a test without a preset starts from the launcher, which lists the presets; here, the ones in user/. A tool keeps one session, its last,
-- so the launcher lists no saved sessions (OpenECS DESIGN 13.4). The tools of a test have no last session, so the presets are by name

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

    -- a click chooses the entry under it and opens it; a test cannot open one, so the launcher stays
    local panel = test.rect(1)
    test.click(panel.x + 100, panel.y + 116)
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

    -- under the tools, the Folders section holds the folders of OpenECS that there are: in a test, the presets' that it names and the
    -- program's, as OpenECS's own are not there; Return opens one in the file manager, which a test only logs
    test.key("Down")
    test.key("Down")
    test.match(chosen(test), { folder = "presets" }, "the presets' folder, under the tools")
    test.key("Down")
    test.match(chosen(test), { folder = "install" }, "the program's folder")
    test.key("Return")
    test.match(chosen(test), { folder = "install" }, "the launcher stays")
  end,
}
