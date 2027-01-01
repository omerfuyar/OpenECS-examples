-- the console keeps the entries that a plugin adds, and stacks a repeated one; a click on the place that an entry names runs
-- the command of console.editor; a click chooses an entry, a double click goes to what it is about, and Ctrl+C and its menu copy
-- it; the Show dropdown, which starts from the setting console.show, and the search filter the entries at once, and Clear empties
-- the console; every line of the log comes in, and a source's checkbox hides its entries
return {
  preset = "preset.lua",
  run = function(test)
    local runner, log, logId
    for _, panel in ipairs(test.panels()) do
      if panel.type == "runner.panel" then
        runner = panel.id
      elseif panel.type == "console.log" then
        log, logId = test.rect(panel.id), panel.id
      end
    end
    local function state()
      return test.panel(runner).state
    end
    test.match(test.panel(logId).test.show, "info", "the preset's console.show starts the console at Info")
    local mark = state().folder .. "main.lua.3"
    os.remove(mark)
    local function exists(path)
      local file = io.open(path, "rb")
      if file then
        file:close()
      end
      return file ~= nil
    end

    -- a run clears the console, as the runner chooses, and adds two entries, the second added twice, which stacks; the core's lines
    -- that came in before differ on each machine
    local button = test.rect(runner)
    test.click(button.x + 30, button.y + 24)
    test.match(state(), { entries = 2, count = 2 }, "Run adds two entries, and the repeated one stacks")
    test.wait()
    local count = test.panel(logId).test.rects.count
    assert(count, "the stacked entry shows its count, ×2")
    assert(count.height > test.panel(logId).test.rects.sort.height * 0.5, "a quarter larger than the text, so it stands out")

    -- the error's entry names main.lua at line 3, above its text: a click runs console.editor with the file's path in the
    -- console's folder; touch is a program of Linux, so the click is checked there. The program may take seconds to start on a slow machine
    if package.config:sub(1, 1) == "/" then
      test.click(log.x + 166, log.y + 151)
      test.waitUntil(function() return exists(mark) end, 20, "the click ran the command of console.editor")
      os.remove(mark)
    end

    test.click(log.x + 225, log.y + 151)
    test.match(state(), { shown = 1, followed = "robot", links = { "Show" } }, "a click on the error's own link gives its link; main.lua is no setting")

    -- a click on an entry chooses it, and Ctrl+C copies its text, with how many times it stacked
    test.click(log.x + 400, log.y + 169)
    test.match(test.panel(logId).test, { chosen = "main.lua:3: attempt to call a nil value" }, "a click chooses the entry")
    test.key("Ctrl+C")
    test.match(state(), { clipboard = "main.lua:3: attempt to call a nil value (×2)" }, "Ctrl+C copies the chosen entry")
    test.wait(0.5)

    -- a double click goes to what an entry is about: the file and line it names, or else its first link, as the info's
    -- entry names neither, and the error's runs console.editor, as a click on its place does
    test.click(log.x + 400, log.y + 102)
    test.click(log.x + 400, log.y + 102)
    test.match(test.panel(logId).test, { chosen = "Running main.lua\nstarted" }, "a double click on an entry without a place chooses it")
    test.wait(0.5)
    if package.config:sub(1, 1) == "/" then
      test.click(log.x + 400, log.y + 169)
      test.click(log.x + 400, log.y + 169)
      test.waitUntil(function() return exists(mark) end, 5, "a double click on the error ran the command of console.editor")
      os.remove(mark)
      test.wait(0.5)
    end

    -- a right click opens the entry's menu, whose Copy copies it
    test.call("runner.forget")
    test.click(log.x + 400, log.y + 102, 3)
    test.match(test.menu(), { { label = "Go to" }, { label = "Copy", keys = "Ctrl+C" } }, "a right click opens a menu, with the key of console.copy")
    test.choose("Copy")
    test.match(state(), { clipboard = "Running main.lua\nstarted" }, "the menu's Copy copies the entry")

    -- the Show dropdown shows the entries from a level up, at once, which the panel's state keeps: Error hides the info's entry,
    -- and Info shows it again; the setting console.show stays as the preset set it
    local function show(level)
      local dropdown = test.panel(logId).test.rects.show
      test.click(log.x + dropdown.x + dropdown.width / 2, log.y + dropdown.y + dropdown.height / 2)
      local levels = test.popup(1)
      assert(levels, "the Show dropdown opens its levels")
      -- Show offers only the levels that have entries, so a machine that logs no debug line has three rows (OpenECS-std DESIGN 31): the
      -- level is clicked at its place among those offered
      local offered, choice = test.panel(logId).test.offered, nil
      for i, name in ipairs(offered) do
        choice = name == level and i or choice
      end
      assert(choice, "Show offers " .. level)
      test.click(levels.x + 20, levels.y + levels.height * (choice * 2 - 1) / (#offered * 2))
      test.wait()
    end
    -- the counts are taken from the console, as a machine may log a line meanwhile, such as one that its clipboard is missing. A machine whose
    -- GPU cannot present to a popup's window logs that once, at its first popup (OpenECS DESIGN 5.3), so the dropdown opens and closes first
    local dropdown = test.panel(logId).test.rects.show
    test.click(log.x + dropdown.x + dropdown.width / 2, log.y + dropdown.y + dropdown.height / 2)
    test.key("Escape")
    test.wait()
    local all = test.panel(logId).test.shown
    show("error")
    test.match(test.panel(logId).test.show, "error", "Error is chosen")
    test.match(test.setting("console.show"), "Info", "a console's Show does not change the setting")
    assert(test.panel(logId).test.shown < all, "Error hides the info's entry, at once")
    test.match(test.panel(logId).test.sources.program, 2, "a source's checkbox counts the entries of the level shown: the error, twice")
    show("info")
    test.match(test.panel(logId).test, { show = "info", shown = all }, "and Info shows every entry again")
    test.match(test.panel(logId).test.sources.program, 3, "and the source counts the info too")

    -- the search, at the bar's start, shows only the entries that hold its text
    test.click(log.x + 100, log.y + 16)
    test.text("NIL")
    test.wait()
    test.match(test.panel(logId).test, { shown = 1 }, "the search shows the error alone")
    test.key("Ctrl+A")
    test.key("Backspace")
    test.wait()
    test.match(test.panel(logId).test, { shown = all }, "and every entry when it is empty")

    test.click(log.x + log.width - 34, log.y + 16)
    test.match(state(), { entries = 0 }, "Clear empties the console")

    -- every line of the log comes in, with its plugin as its source, whose checkbox hides its entries and shows them again
    test.call("runner.warn")
    test.match(state(), { entries = 1, source = "runner", text = "The runner warns." }, "the warning comes in, from its plugin")
    test.click(log.x + 68, log.y + 48)
    test.match(test.panel(logId).test, { hiddenSources = { runner = true }, shown = 0 }, "the source's checkbox hides its entries")
    test.click(log.x + 68, log.y + 48)
    test.match(test.panel(logId).test, { hiddenSources = {}, shown = 1 }, "and shows them again")
    test.click(log.x + log.width - 34, log.y + 16)

    -- an error in a plugin's code names its file by the plugin's name, however long the path to it is; the entry opens the file in the plugin's
    -- folder
    test.call("runner.fail")
    local line = state().text:match("^runner/init%.lua:(%d+): The runner fails%.$")
    assert(line, state().text)
    if package.config:sub(1, 1) == "/" then
      local code = state().folder .. "init.lua." .. line
      test.click(log.x + 400, log.y + 102)
      test.key("Return")
      test.waitUntil(function() return exists(code) end, 5, "Return opened the plugin's file")
      os.remove(code)
    end
    test.click(log.x + log.width - 34, log.y + 16)

    -- an entry that names a setting that a plugin declared, and a folder, gets links to them of itself
    test.call("runner.named")
    test.match(state(), { links = { "Open the setting console.editor", "Open the folder" } }, "a setting and a folder that an entry names are links")
    test.click(log.x + log.width - 34, log.y + 16)

    -- a level that is none, such as a misspelt one, is a mistake of the plugin that adds the entry, and the console says so; an empty one is info
    local called, said = pcall(test.call, "console.add", "The disk is full.", "warning", nil, "program")
    test.match({ called, tostring(said):match("console%.add takes the level debug, info, warn or error%.") ~= nil }, { false, true }, tostring(said))
    test.match(#test.misuses(), 1, "the console's check says it, once")
    test.match(state(), { entries = 0 }, "and adds nothing")
    test.call("console.add", "The disk has room.", "", nil, "program")
    test.match(test.call("console.entries")[1].level, "info", "an empty level is info")
    test.click(log.x + log.width - 34, log.y + 16)

    -- a code editor that does not start: the console says why, once, and the system opens the file, which is not there here, so no program
    -- starts; an empty command leaves the file to the system without a word on the code editor
    test.setSetting("console.editor", "openecs-no-such-program {file}")
    test.call("console.open", "no-such-file.lua", 3)
    test.call("console.open", "no-such-file.lua", 4)
    test.setSetting("console.editor", "")
    test.call("console.open", "no-such-file.lua", 5)
    local said = {}
    for _, entry in ipairs(test.call("console.entries")) do
      if entry.text:find("^The ") then
        said[#said + 1] = entry.level .. ": " .. entry.text:gsub("'/?[^']*no%-such%-file", "'no-such-file")
      end
    end
    local missing = "error: The system did not open the file either: 'no-such-file.lua' is not there"
    test.match(said, {
      "warn: The code editor did not start: no program 'openecs-no-such-program' is on the PATH. The setting console.editor names its command.",
      missing, missing, "error: The system did not open the file: 'no-such-file.lua' is not there",
    }, "why the code editor did not start, said once")
    test.setSetting("console.editor", nil)
    test.click(log.x + log.width - 34, log.y + 16)

    -- a plugin in C gives an entry links as one in Lua does: a double click on the entry, which names no file, goes to the first, whose link
    -- holds a robot's number, and the plugin's C function gets it
    test.call("runner_c.add")
    test.match(state(), { links = { "Robot 7", "Robot 9" } }, "the links that C gave")
    test.click(log.x + 400, log.y + 102)
    test.click(log.x + 400, log.y + 102)
    test.match(test.call("runner_c.followed"), 7, "C gets what the first link holds")

    -- the console keeps the C function with the entry: once its plugin is disabled, the entry has no links, as they would do nothing, and a double
    -- click on it runs nothing, also when the plugin started again, with a function of its own
    test.call("runner_c.add")
    test.match(test.call("runner_c.followed"), 0, "no link is clicked since the entry came again")
    test.wait(0.5)
    local errors = #test.errors()
    local function robots()
      for _, entry in ipairs(test.call("console.entries")) do
        if entry.text == "Two robots met." then
          return entry
        end
      end
    end
    test.match(#robots().links, 2, "the robots' links while their plugin runs")
    for _, set in ipairs({ "runner.disable", "runner.enable" }) do
      test.call(set)
      test.wait()
      test.click(log.x + 400, log.y + 102)
      test.click(log.x + 400, log.y + 102)
      test.match(test.panel(logId).test.chosen, "Two robots met.", "the entry of a plugin after " .. set)
      test.match(robots().links, nil, "the robots' links after " .. set)
      test.match(#test.errors(), errors, "the errors after " .. set)
      test.wait(0.5)
    end
    test.match(test.call("runner_c.followed"), 0, "the plugin that started again got no link")
    test.click(log.x + log.width - 34, log.y + 16)

    -- a long console builds only the entries in view, and follows the last, also after an entry that wraps into many lines; Up chooses the
    -- entries above, which were not built, and scrolls to each
    test.call("console.add", ("A long line. "):rep(100), "info", nil, "program")
    test.call("runner.many")
    test.wait(0.2)
    test.match(test.panel(logId).test.shown, 501, "the long console's entries")
    assert(test.panel(logId).test.built < 100, "a long console builds only the entries in view")
    test.click(log.x + 400, log.y + log.height - 20)
    test.match(test.panel(logId).test.chosen, "entry 500", "the long console follows its last entry")
    for _ = 1, 30 do
      test.key("Up")
    end
    test.match(test.panel(logId).test.chosen, "entry 470", "Up chooses entries that were not built")
    assert(test.panel(logId).test.built < 100, "and the console still builds only the entries in view")
  end,
}
