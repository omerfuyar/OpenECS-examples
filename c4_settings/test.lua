-- the preset's value is in effect, the wheel changes the size, but not across, with Shift, and a right click resets it
return {
  preset = "preset.lua",
  run = function(test)
    test.match(test.panel(1), { title = "Hello, OpenECS (32)" })
    -- a choice's default need not be its first choice
    test.match(test.setting("greeter.color"), "green", "the choice's default")

    local panel = test.rect(1)
    test.wheel(panel.x + 50, panel.y + 50, 1)
    test.match(test.panel(1), { title = "Hello, OpenECS (34)" }, "after the wheel")
    -- with Shift, the wheel turns across, which the greeter takes for nothing
    test.wheel(panel.x + 50, panel.y + 50, 1, "Shift")
    test.match(test.panel(1), { title = "Hello, OpenECS (34)" }, "Shift and the wheel turn it across")
    test.match(test.session().workspaces[1].windows[1].panels[1].state, { heard = { ["greeter.size"] = 1 } }, "ecs.settingChanged")

    -- a right click takes the user's size away, so the default applies again
    test.click(panel.x + 50, panel.y + 50, 3)
    test.match(test.panel(1), { title = "Hello, OpenECS (32)" }, "after the reset")

    -- a test changes a setting as the user's settings file does: its owner hears of it, and nil takes the user's value away again
    test.setSetting("greeter.name", "you")
    test.match(test.panel(1), { title = "Hello, you (32)" }, "the user's name")
    test.setSetting("greeter.name", nil)
    test.match(test.panel(1), { title = "Hello, OpenECS (32)" }, "the preset's name again")

    -- folder and hidden settings preserve their metadata and runtime values
    test.match(test.session().workspaces[1].windows[1].panels[1].state,
      { folderType = "folder", folderHidden = false, secretHidden = true, sizeLimits = { 8, 96, 2 } }, "folder, hidden and limits metadata")
    test.match(test.setting("greeter.folder"), "/tmp/greetings", "the folder setting's default")
    test.setSetting("greeter.folder", "/tmp/other")
    test.match(test.setting("greeter.folder"), "/tmp/other", "the folder setting changes")
    test.setSetting("greeter.folder", nil)

    -- a size outside the limits is refused, and the value stays; the greatest is taken, and the wheel stops there
    test.match(pcall(test.setSetting, "greeter.size", 97), false, "97 is above the max")
    test.match(pcall(test.setSetting, "greeter.size", 7), false, "7 is below the min")
    test.match(test.setting("greeter.size"), 32, "a refused size changes nothing")
    test.setSetting("greeter.size", 96)
    test.wheel(panel.x + 50, panel.y + 50, 1)
    test.match(test.panel(1), { title = "Hello, OpenECS (96)" }, "the wheel stops at the max")
    test.setSetting("greeter.size", nil)

    -- a C plugin's list has a default too, a value; N greets each guest, over the preset's name, for this run only
    test.match(test.setting("guests_c.names"), { "Ada", "Grace", "Katherine" }, "the list's default")
    test.key("N")
    test.match(test.panel(1), { title = "Hello, Ada (32)" }, "the first guest")
    test.setSetting("guests_c.names", { "Ada", "Annie" })
    test.key("N")
    test.match(test.panel(1), { title = "Hello, Annie (32)" }, "the second of the user's guests")
  end,
}
