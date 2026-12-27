-- the settings window lists every setting of the tool's plugins, and changes them in the user's settings file

-- the settings window's panel, if it is open, and its id
local function window(test)
  for _, panel in ipairs(test.session().workspaces[1].windows[1].panels or {}) do
    if panel.type == "settings.window" then
      return test.panel(panel.id), panel.id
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

    -- a setting shows its name in words, whose tooltip is the name that a preset gives it; capitals beside each other are one word
    for name, words in pairs({ ["ecs.fontSize"] = "Font size", ["ecs.colorTextDim"] = "Color text dim", ["ecs.vsync"] = "Vsync", ["shapes.folder"] = "Folder" }) do
      test.call("settings.show", name)
      test.wait()
      local shown, id = window(test)
      test.match(shown.test, { selected = name, name = words }, "the name of " .. name)
      local box, row = test.rect(id), shown.test.row
      test.move(box.x + row.x + 20, box.y + row.y + 14)
      test.waitUntil(function() return test.tooltip() ~= nil end, 4, "the tooltip of " .. name)
      test.match(test.tooltip().text, name, "the tooltip of " .. name)
    end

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

    -- an owner's settings are listed in the order that it declared them: the core puts first what users look for most, and its colours last
    local listed = {}
    test.call("settings.show", "ecs.theme")

    for i = 1, 5 do
      listed[i] = window(test).test.selected
      test.key("Down")
    end

    test.match(listed, { "ecs.theme", "ecs.font", "ecs.fontSize", "ecs.scale", "ecs.windowWidth" }, "the core's first settings")
    test.call("settings.show", "ecs.colorBackground")
    test.key("Up")
    test.match(window(test).test.selected:match("^ecs%.color") == nil, true, "a setting that is no colour stands above the first colour")
    test.call("settings.show", "ecs.colorInfo")
    test.key("Down")
    test.match(window(test).test.selected:match("^ecs%.") == nil, true, "the last colour ends the core's settings")

    -- the window's keys go from one section to the next, and choose a setting of any
    local function reach(key)
      for _ = 1, 100 do
        if window(test).test.selected == "shapes.color" then
          return true
        end

        test.key(key)
      end
    end

    test.match(reach("Down") or reach("Up"), true, "the keys reach shapes.color")

    -- Return edits the value: a colour's opens its picker, as in every panel, whose field Tab reaches; the colour is typed there as an input
    -- method gives text, and Return sets it
    test.key("Return")
    test.key("Tab")
    test.key("Ctrl+A")
    test.text("#BF616A")
    test.key("Return")
    test.match(test.panel(1), { title = "Square, #BF616A" }, "the square after the setting changed")
    test.key("Escape")

    -- a value that a setting's own check refuses leaves it as it was, and the row says why; typing goes on, and Escape leaves the field
    test.call("settings.show", "ecs.font")
    test.wait()
    local font = test.setting("ecs.font")
    test.key("Return")
    test.key("Ctrl+A")
    test.text("resources/settings.lua")
    test.key("Return")
    test.match({ test.setting("ecs.font"), window(test).test.problem }, { font, "'resources/settings.lua' is no font" }, "a file that is no font")
    test.key("Ctrl+A")
    test.text("gone.ttf")
    test.match(window(test).test.problem == nil, true, "typing takes the reason away")
    test.key("Return")
    test.match({ test.setting("ecs.font"), window(test).test.problem }, { font, "'gone.ttf' is not there" }, "a font that is not there")
    test.key("Escape")

    -- the prefix is a key, whose row takes the next key press, also the prefix itself, which changes nothing; a key that runs something is asked about
    test.call("settings.show", "ecs.prefix")
    test.wait()
    test.key("Return")
    test.key("Alt+W")
    test.match({ test.setting("ecs.prefix"), (pcall(test.popup, 1)), window(test).test.question or false }, { "Alt+W", false, false }, "the prefix, pressed for itself")
    test.key("Return")
    test.key("Ctrl+F")
    test.match({ test.setting("ecs.prefix"), window(test).test.question }, { "Alt+W", 'Ctrl+F runs "Search in the focused panel".' }, "a key that runs something")
    test.match(window(test).test.inView, true, "the row with its question, which the list scrolls to")
    test.key("Ctrl+Space")
    test.match({ test.setting("ecs.prefix"), window(test).test.question or false }, { "Ctrl+Space", false }, "a key that runs nothing")
    test.setSetting("ecs.prefix", nil)
    test.call("settings.show", "shapes.color")
    test.wait()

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

    -- a number that the setting's own check refuses keeps the field typing too, with why; another number takes the reason away
    test.call("settings.show", "shapes.grid")
    test.wait()
    test.key("Return")
    test.key("Ctrl+A")
    test.text("12")
    test.key("Return")
    test.match({ test.setting("shapes.grid"), window(test).test.problem }, { 8, "it must be a power of two" }, "a number that the check refuses")
    test.key("Ctrl+A")
    test.text("16")
    test.match(window(test).test.problem == nil, true, "typing another number takes the reason away")
    test.key("Return")
    test.match(test.setting("shapes.grid"), 16, "a number that the check takes")

    -- a drag holds the pointer; when a search takes the number away meanwhile, the next move gives it back, so what is under it lights again
    local panel = test.rect((select(2, window(test))))
    local control, scope = window(test).test.control, window(test).test.scope
    local x, y = panel.x + control.x + control.width / 2, panel.y + control.y + control.height / 2
    local overX, overY = panel.x + scope.x + scope.width - 6, panel.y + scope.y + scope.height / 2
    local unlit = test.pixel(overX, overY)
    test.press(x, y)
    test.move(x + 10, y)
    test.key("Ctrl+F")
    test.text("nothing has this name")
    test.move(overX, overY)
    test.move(overX, overY + 1)
    test.match(test.pixel(overX, overY) ~= unlit, true, "the pointer is free once the dragged number is gone")
    test.release(overX, overY + 1)
    test.key("Escape")
    test.setSetting("shapes.grid", nil)

    -- a setting's limits hold for what is typed, and its control's tooltip names them
    test.call("settings.show", "ecs.fontSize")
    test.wait()
    test.key("Return")
    test.key("Ctrl+A")
    test.text("-20")
    test.key("Return")
    test.match(test.setting("ecs.fontSize"), 6, "-20 is kept to the least font size")
    test.setSetting("ecs.fontSize", nil)

    -- Left and Right change a setting by its step, to a number as a user would type it, and stop at its limits
    test.call("settings.show", "ecs.scale")
    test.wait()

    for _ = 1, 3 do
      test.key("Right")
    end

    test.match(test.setting("ecs.scale"), 1.15, "three steps of 0.05 up")
    test.setSetting("ecs.scale", 0.55)

    for _ = 1, 3 do
      test.key("Left")
    end

    test.match(test.setting("ecs.scale"), 0.5, "the least scale")
    test.setSetting("ecs.scale", nil)
    test.wait()

    -- a drag of a few units changes the scale by a few steps, so a slip leaves the window usable, and the longest drag stops at the max
    local function dragControl(distance)
      test.call("settings.show", "ecs.scale")
      test.wait()
      local view, id = window(test)
      local box, control, scale = test.rect(id), view.test.control, test.setting("ecs.scale")
      local x, y = box.x + (control.x + control.width / 2) * scale, box.y + (control.y + control.height / 2) * scale
      test.drag(x, y, x + distance, y)
      return test.setting("ecs.scale")
    end

    test.match(dragControl(6), 1.3, "a drag of six units is six steps")
    test.match(dragControl(400), 4, "a long drag stops at the greatest scale")
    -- at that scale, the window still shows the setting's control, which takes the scale back
    test.match(dragControl(-400), 0.5, "a drag back, at the greatest scale")
    test.setSetting("ecs.scale", nil)
    test.wait()

    -- the bar says what a change is for: every tool, or this one alone, whose value wins and says "this tool", which a search finds
    local function click(part, across)
      local view, id = window(test)
      local box, rect = test.rect(id), view.test[part]
      test.click(box.x + rect.x + rect.width * (across or 0.5), box.y + rect.y + rect.height / 2)
    end

    local function limit(value)
      test.call("settings.show", "ecs.reopenLimit")
      test.wait()
      test.key("Return")
      test.key("Ctrl+A")
      test.text(tostring(value))
      test.key("Return")
      return test.setting("ecs.reopenLimit"), window(test).test.reset ~= nil
    end

    local EVERY_TOOL, THIS_TOOL = 0.25, 0.75
    test.match({ limit(12) }, { 12, true }, "a value for every tool")
    click("scope", THIS_TOOL)
    test.match({ window(test).state.forTool, window(test).test.reset }, { true }, "a value for every tool has no Reset now")
    test.match({ limit(20) }, { 20, true }, "a value for this tool, above it")
    click("reset")
    test.match({ test.setting("ecs.reopenLimit"), window(test).test.reset }, { 12 }, "Reset leaves the value for every tool")

    -- a change for every tool is for this one too, so its own value goes; Reset takes away the one that is in effect
    limit(20)
    click("scope", EVERY_TOOL)
    test.match({ limit(30) }, { 30, true }, "a value for every tool, this one among them")
    click("reset")
    test.match({ test.setting("ecs.reopenLimit"), window(test).test.reset }, { oldReopen }, "no value of the user's is left")
    limit(12)
    click("scope", THIS_TOOL)
    limit(20)
    click("scope", EVERY_TOOL)
    click("reset")
    test.match(test.setting("ecs.reopenLimit"), 12, "Reset takes this tool's own first")
    click("reset")
    test.match(test.setting("ecs.reopenLimit"), oldReopen, "then the one for every tool")

    -- a table of texts has a row for each entry: Return on the setting is Add, whose new row takes a name, then a value, and then Add has the keys again
    local function add(...)
      test.key("Return")

      for _, text in ipairs({ ... }) do
        test.text(text)
        test.key("Return")
      end
    end

    local function show(name)
      test.call("settings.show", name)
      test.wait()
      test.key("Return")
    end

    show("shapes.titles")
    test.text("square")
    test.key("Return")
    test.text("Box")
    test.key("Return")
    add("frame", "Border")
    test.match(test.setting("shapes.titles"), { square = "Box", frame = "Border" }, "two entries added with the keys alone")
    test.match(test.panel(1), { title = "Box, #BF616A" }, "the square's title is the user's")

    -- a name that is there already is refused, and typing goes on; × takes the new row away
    add("frame", "Second")
    test.match(window(test).test, { problem = "'frame' is there already", inView = true }, "a name that is taken, with the reason in view")
    test.match(test.setting("shapes.titles"), { square = "Box", frame = "Border" }, "nothing changed")

    -- a click on a part of an entry's row, or without a name on one of the row that Add puts there
    local function clickEntry(name, part)
      local view, id = window(test)
      local box, rect = test.rect(id), (name and view.test.entries[name] or view.test.adding)[part]
      test.click(box.x + rect.x + rect.width / 2, box.y + rect.y + rect.height / 2)
    end

    clickEntry(nil, "remove")
    test.match({ window(test).test.problem == nil, window(test).test.adding.name == nil }, { true, true }, "the new row is gone")

    -- an entry's fields rename it and change its value, leaving a field sets it too, and × removes the entry
    clickEntry("frame", "name")
    test.key("Ctrl+A")
    test.text("circle")
    clickEntry("square", "value")
    test.key("Ctrl+A")
    test.text("Plot")
    test.key("Return")
    test.match(test.setting("shapes.titles"), { square = "Plot", circle = "Border" }, "one renamed, and one with another value")
    clickEntry("square", "value")
    test.key("Ctrl+A")
    test.key("Backspace")
    test.key("Return")
    test.match({ window(test).test.problem, test.setting("shapes.titles").square }, { "it needs a value", "Plot" }, "an empty value")
    test.key("Escape")

    -- an entry may have any name, such as "new", beside the row that Add puts there
    test.setSetting("shapes.titles", { square = "Plot", circle = "Border", new = "New" })
    test.wait()
    show("shapes.titles")
    test.wait()
    test.match({ window(test).fault == nil, window(test).test.entries.new.name.y ~= window(test).test.adding.name.y }, { true, true }, "an entry with the name new")
    clickEntry(nil, "remove")
    clickEntry("new", "remove")

    clickEntry("circle", "remove")
    clickEntry("square", "remove")
    test.match({ next(test.setting("shapes.titles")) == nil, test.panel(1).title }, { true, "Square, #BF616A" }, "no entry is left")

    -- a list's entries have a value alone, and stay in their order
    show("shapes.lines")
    test.text("first")
    test.key("Return")
    add("second")
    add("third")
    clickEntry(2, "remove")
    clickEntry(1, "value")
    test.key("Ctrl+A")
    test.text("start")
    test.key("Return")
    test.match(test.setting("shapes.lines"), { "start", "third" }, "a list's entries")

    -- a value with something else than texts is one field, a Lua table
    test.setSetting("shapes.lines", { 1, "two" })
    test.match(window(test).test.entries[1].value == nil, true, "a list with a number has no rows")
  end,
}
