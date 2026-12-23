-- the settings window lists every setting of the tool's plugins, and changes them in the user's settings file

-- the settings window's panel, if it is open
local function window(test)
  for _, panel in ipairs(test.session().workspaces[1].windows[1].panels or {}) do
    if panel.type == "settings.window" then
      return test.panel(panel.id)
    end
  end
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(test.panel(1), { title = "Square, #A3BE8C" }, "the square shows the default colour")

    -- settings.show opens the window at a setting: it is chosen, and the list scrolls to it, far below the core's settings
    test.call("settings.show", "shapes.color")
    test.wait()
    test.match(window(test).test, { selected = "shapes.color", inView = true }, "the window opened at shapes.color")
    -- in the open window too, and the list has the keys, so Up chooses the setting above
    test.call("settings.show", "ecs.focus")
    test.match(window(test).test, { selected = "ecs.focus", inView = true }, "the open window at ecs.focus")
    test.call("settings.show", "shapes.color")
    test.match(window(test).test, { selected = "shapes.color", inView = true }, "back at shapes.color")
    test.key("Up")
    test.match(window(test).test.selected ~= "shapes.color", true, "Up from shapes.color")
    -- folder settings show in the settings window, and hidden settings do not
    test.call("settings.show", "shapes.folder")
    test.wait()
    test.match(window(test).test, { selected = "shapes.folder", inView = true }, "the window opened at folder setting")
    test.key("Down")
    test.match(window(test).test.selected ~= "shapes.secret", true, "hidden setting is skipped by navigation")
    -- a name that no plugin declared or a hidden setting is a misuse
    local shown, problem = pcall(test.call, "settings.show", "shapes.nothing")
    test.match({ shown, tostring(problem):find("the name of a declared setting", 1, true) ~= nil }, { false, true }, tostring(problem))
    local hshown, hproblem = pcall(test.call, "settings.show", "shapes.secret")
    test.match({ hshown, tostring(hproblem):find("the name of a declared setting", 1, true) ~= nil }, { false, true }, tostring(hproblem))
    test.misuses()

    -- the settings window binds itself to Alt+W, then ","
    test.key("Alt+W")
    test.key(",")
    assert(window(test), "the settings window is open")

    -- settings are listed by name; the window's keys choose one
    for _ = 1, 100 do
      local selected = window(test).test.selected

      if selected == "shapes.color" then
        break
      end

      test.key(selected < "shapes.color" and "Down" or "Up")
    end

    -- Return edits the value: a colour's opens its picker, as in every panel, whose field Tab reaches; the colour is typed there as an input
    -- method gives text, and Return sets it
    test.key("Return")
    test.key("Tab")
    test.key("Ctrl+A")
    test.text("#BF616A")
    test.key("Return")
    test.match(test.panel(1), { title = "Square, #BF616A" }, "the square after the setting changed")
    test.key("Escape")

    -- integer and number settings use ui.number: Return edits them, invalid text keeps editing without changing the setting, and Return saves
    local oldReopen = test.setting("ecs.reopenLimit")
    test.call("settings.show", "ecs.reopenLimit")
    test.wait()
    test.key("Return")
    test.key("Ctrl+A")
    test.text("abc")
    test.key("Return")
    test.match(test.setting("ecs.reopenLimit"), oldReopen, "invalid integer text leaves the setting unchanged")
    test.key("Ctrl+A")
    test.text("12")
    test.key("Return")
    test.match(test.setting("ecs.reopenLimit"), 12, "editing an integer setting with ui.number")
    test.setSetting("ecs.reopenLimit", nil)

    local oldDrag = test.setting("ecs.dragThreshold")
    test.call("settings.show", "ecs.dragThreshold")
    test.wait()
    test.key("Return")
    test.key("Ctrl+A")
    test.text("abc")
    test.key("Return")
    test.match(test.setting("ecs.dragThreshold"), oldDrag, "invalid number text leaves the setting unchanged")
    test.key("Ctrl+A")
    test.text("6.5")
    test.key("Return")
    test.match(test.setting("ecs.dragThreshold"), 6.5, "editing a fractional number setting with ui.number")
    test.setSetting("ecs.dragThreshold", nil)
  end,
}
