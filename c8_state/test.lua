-- clicks add dots to the panel's saved state and mark it unsaved; the second panel starts from the preset's state
return {
  preset = "preset.lua",
  run = function(test)
    test.match(test.panel(1).test.focusedCount, 1, "the first focused panel is told at start")
    test.match(test.panel(1).unsaved, false, "a new panel")

    local left = test.rect(1)
    test.click(left.x + 10, left.y + 20)
    test.click(left.x + 30, left.y + 40)

    local session = test.session()
    local panels = session.workspaces[1].windows[1]
    test.match(panels[1].panels[1].state, { dots = { 10, 20, 30, 40 } }, "the clicked panel")
    test.match(panels[2].panels[1].state, { dots = { 40, 40, 80, 80 } }, "the panel the preset gave a state")
    test.match(session.pluginState.marks.state, { placed = 2 }, "the plugin's state")
    test.match(test.panel(1).unsaved, true, "after the clicks")

    -- closing it asks about its unsaved work in a dialog that the core draws; Return presses the chosen button, and Escape the last
    test.key("Alt+W")
    test.key("X")
    local dialog = test.dialog()
    test.match({ dialog.title, dialog.buttons, dialog.selected }, { "Unsaved work", { "Save", "Discard", "Cancel" }, 1 }, "the question")
    test.key("Escape")
    test.match(test.dialog(), nil, "the dialog after Escape")
    test.match(test.panel(1).unsaved, true, "the panel Cancel kept")

    -- a word wider than the dialog, such as a path, breaks to the dialog's width (DESIGN 7.7), so it stays inside its box
    local path = "/home/someone/projects/a-game-with-a-long-name/nodes/levels/the-first-level-of-the-game.lua"
    test.call("marks.rename", path)
    test.key("Alt+W")
    test.key("X")
    local shown = test.dialog().shown
    test.match({ shown:find(path, 1, true), (shown:gsub("\n", "")):find(path, 1, true) ~= nil }, { nil, true }, "a long path breaks into lines")
    for line in shown:gmatch("[^\n]+") do
      test.match(#line < #path, true, "each line is shorter than the path")
    end
    test.key("Escape")
    test.call("marks.rename", "Marks")

    -- Right chooses the next button, and a click on Discard closes the panel without saving
    test.key("Alt+W")
    test.key("X")
    test.key("Right")
    test.match(test.dialog().selected, 2, "the chosen button")
    local discard = test.dialog().rects[2]
    test.click(discard.x + discard.width / 2, discard.y + discard.height / 2)
    test.match(test.dialog(), nil, "the dialog after the click")
    test.match(#test.session().workspaces[1].windows[1].panels, 1, "the panels left")

    -- when the user's keyboard layout changes while a dialog waits, the tool's keys follow it after the answer (DESIGN 7.7): on a Lithuanian keyboard,
    -- the key of workspace 2 types č
    test.click(test.rect(2).x + 20, test.rect(2).y + 20)
    test.key("Alt+W")
    test.key("X")
    test.layout({ ["2"] = "č" })
    test.key("Escape")
    test.key("Alt+W")
    test.key("č")
    test.match(test.session().workspaces[2].number, 2, "the workspace that Alt+W, then č makes")
  end,
}
