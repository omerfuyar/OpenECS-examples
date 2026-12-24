-- a first start: with no preset of the user's, the launcher's list says how to get a tool, from the template's page, the folder of the examples
-- beside the program, or a preset's file, such as an example's. A test opens no page, no folder and no preset, so the launcher says why the
-- file that the dialog gives is not opened

-- the chosen entry, as the launcher's panel saves it
local function chosen(test)
  return test.session().workspaces[1].windows[1].panels[1].state.selected
end

return {
  run = function(test)
    test.match(chosen(test), { link = "template" }, "the first way to a tool, the template")
    test.key("Return")
    test.key("Down")
    test.match(chosen(test), { link = "examples" }, "then the examples")
    test.key("Return")
    test.match(test.panel(1).test.failure, nil, "a page and a folder that open say nothing")

    -- the last way asks for a preset's file, starting at the examples
    test.key("Down")
    test.match(chosen(test), { link = "preset" }, "then a preset's file")
    test.key("Return")
    local dialog = test.fileDialog()
    test.match(dialog, { type = "openFile", many = false, filters = { { name = "Presets", pattern = "lua" } } }, "the dialog of presets")
    test.match(dialog.location:match("examples[/\\]$") ~= nil, true, "it starts at the examples")
    test.fileDialog({})
    test.match(test.panel(1).test.failure, nil, "a cancelled dialog says nothing")

    test.key("Return")
    test.fileDialog({ dialog.location .. "c1_hello/preset.lua" })
    test.match(test.panel(1).test.failure:match("^The preset '.*c1_hello/preset%.lua' is not opened %(.+%)%.$") ~= nil, true, "why the file is not opened")

    -- the folders of OpenECS follow, as they do under the tools, and a search leaves the ways out
    test.key("Down")
    test.match(chosen(test), { folder = "install" }, "the program's folder, under the ways")
    test.key("Ctrl+F")
    test.text("template")
    test.match(chosen(test), nil, "a search finds tools and folders alone")
    test.key("Escape")
    test.match(chosen(test), { link = "template" }, "after the search is cleared")
  end,
}
