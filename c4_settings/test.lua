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

    -- a value that the setting's own check refuses is not set, from Lua and in C, and the one who set it gets why
    test.match(pcall(test.setSetting, "greeter.name", " "), false, "a name of spaces")
    test.match(test.setting("greeter.name"), "OpenECS", "a refused name changes nothing")
    test.click(panel.x + 50, panel.y + 50)
    test.match(test.session().workspaces[1].windows[1].panels[1].state.renamed, "a greeting needs a name", "why the name is refused")
    test.match(pcall(test.setSetting, "guests_c.names", { "Ada", 5 }), false, "a guest without a name")
    test.match(test.setting("guests_c.names"), { "Ada", "Grace", "Katherine" }, "a refused list changes nothing")

    -- a size outside the limits is refused, and the value stays; the greatest is taken, and the wheel stops there
    test.match(pcall(test.setSetting, "greeter.size", 97), false, "97 is above the max")
    test.match(pcall(test.setSetting, "greeter.size", 7), false, "7 is below the min")
    test.match(test.setting("greeter.size"), 32, "a refused size changes nothing")
    test.setSetting("greeter.size", 96)
    test.wheel(panel.x + 50, panel.y + 50, 1)
    test.match(test.panel(1), { title = "Hello, OpenECS (96)" }, "the wheel stops at the max")
    test.setSetting("greeter.size", nil)

    -- a middle click keeps the size for this tool alone, above the user's for every tool: the wheel goes on from there, and setting nil takes both away
    local function sizeLayer()
      return test.session().workspaces[1].windows[1].panels[1].state.sizeLayer
    end
    test.setSetting("greeter.size", 40)
    test.match({ sizeLayer(), test.setting("greeter.size") }, { "user", 40 }, "the size for every tool")
    test.click(panel.x + 50, panel.y + 50, 2)
    test.match({ sizeLayer(), test.setting("greeter.size") }, { "tool", 40 }, "the size for this tool")
    test.wheel(panel.x + 50, panel.y + 50, 1)
    test.match({ sizeLayer(), test.setting("greeter.size") }, { "tool", 42 }, "a change where the setting is")
    test.click(panel.x + 50, panel.y + 50, 3)
    test.match({ sizeLayer(), test.setting("greeter.size") }, { "default", 32 }, "neither has the size now")

    -- a C plugin's list has a default too, a value; N greets each guest, over the preset's name, for this run only
    test.match(test.setting("guests_c.names"), { "Ada", "Grace", "Katherine" }, "the list's default")
    test.key("N")
    test.match(test.panel(1), { title = "Hello, Ada (32)" }, "the first guest")
    test.setSetting("guests_c.names", { "Ada", "Annie" })
    test.key("N")
    test.match(test.panel(1), { title = "Hello, Annie (32)" }, "the second of the user's guests")

    -- Shift+N keeps the guest for this tool, below the run's value, which it takes away; so N still greets the next one, and nil brings the preset's name
    test.key("Shift+N")
    test.match(test.panel(1), { title = "Hello, Annie (32)" }, "the guest that is kept")
    test.key("N")
    test.match(test.panel(1), { title = "Hello, Ada (32)" }, "the first of them again")
    test.key("Shift+N")
    test.setSetting("greeter.name", nil)
    test.match(test.panel(1), { title = "Hello, OpenECS (32)" }, "the preset's name")
  end,
}
