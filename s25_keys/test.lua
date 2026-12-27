-- the key list changes keys in the user's settings, which win over the preset's: a new key for a function, Reset back to the preset's,
-- Remove, which takes a key away with false, and a key added for a function; a search shows only the rows that match it
return {
  preset = "preset.lua",
  run = function(test)
    local counter, list, listId
    for _, panel in ipairs(test.panels()) do
      if panel.type == "counter.panel" then
        counter = panel.id
      elseif panel.type == "keys.list" then
        list, listId = test.rect(panel.id), panel.id
      end
    end
    -- the middle of the shown row's key or button whose id starts with what it is, such as reset:, which the panel's test state places
    local function at(kind)
      for id, rect in pairs(test.panel(listId).test.rects) do
        if id:sub(1, #kind) == kind then
          return list.x + rect.x + rect.width / 2, list.y + rect.y + rect.height / 2
        end
      end
      error("the key list shows no " .. kind)
    end
    local function count()
      return test.panel(counter).state.count
    end
    local function press(key)
      local before = count()
      test.key(key)
      return count() - before
    end
    -- the search shows one row, whose key and buttons at() finds
    local function search(text)
      test.click(list.x + 400, list.y + 20)
      test.key("Ctrl+A")
      test.key("Backspace")
      test.text(text)
    end
    test.match(press("Ctrl+J"), 1, "the preset's key counts")

    -- the hint and the button's tooltip show the key that runs the function now, the one after the prefix before one for the whole tool
    local function hinted()
      return test.hint():match("^(.-) counts;")
    end
    local function tooltip()
      local panel, button = test.rect(counter), test.panel(counter).test.rects.count
      test.move(list.x + 5, list.y + 5) -- off the button, where the last call left the pointer, as a click moves none
      test.move(panel.x + button.x + button.width / 2, panel.y + button.y + button.height / 2)
      test.wait(0.8)
      return test.tooltip()
    end
    test.match({ hinted(), tooltip() }, { "Alt+W, C", { text = "Count one more", keys = "Alt+W, C" } }, "the key in the texts")

    -- a section's keys are sorted, with their numbers by size
    local function order()
      local found = {}
      for _, key in ipairs(test.panel(listId).test.keys) do
        found[#found + 1] = key:match("^F%d+$")
      end
      return found
    end
    test.match(order(), { "F2", "F10" }, "F2 before F10")

    -- Down and Up choose a row while the search has the keys, and Return waits for the chosen one's new key; Escape keeps the one it has. The
    -- button that clears the search only clears it: a key pressed after it is no new key
    search("counter.count")
    local function chosen()
      return test.panel(listId).test.chosen
    end
    test.key("Down")
    local first = chosen()
    test.key("Down")
    local second = chosen()
    test.key("Up")
    test.match({ first ~= nil, second ~= first, chosen() == first }, { true, true, true }, "the rows that Down and Up choose")
    test.key("Return")
    test.key("Escape")
    test.click(at("search:clear"))
    test.key("Ctrl+L")
    test.match({ chosen(), press("Ctrl+L"), press("Ctrl+J") }, { first, 0, 1 }, "no key changes")
    search("counter.count")

    for _ = 1, 10 do
      if chosen():find("Ctrl+J", 1, true) then
        break
      end

      test.key("Down")
    end

    test.key("Return")
    test.key("Ctrl+L")
    test.match(chosen():match("[^:]*$"), "Ctrl+L", "the row that stays chosen")
    test.match({ press("Ctrl+L"), press("Ctrl+J") }, { 1, 0 }, "the chosen row's new key")
    search("ctrl+l")
    test.click(at("reset:"))
    search("ctrl+j")
    test.click(at("reset:"))

    -- a click on the key, then a key press, binds the new key and takes the old one away
    search("ctrl+j")
    test.click(at("key:"))
    test.key("Ctrl+L")
    test.match({ press("Ctrl+L"), press("Ctrl+J") }, { 1, 0 }, "the new key counts, and the old one does nothing")

    -- Reset takes the user's binding away; the old key stays removed, which its own row shows, and its Reset brings it back
    search("ctrl+l")
    test.click(at("reset:"))
    test.match(press("Ctrl+L"), 0, "Reset takes the new key away")
    search("ctrl+j")
    test.click(at("reset:"))
    test.match(press("Ctrl+J"), 1, "Reset brings the preset's key back")

    -- the comma's key shows as a word, which the search finds as it does the comma, and a press of the key that a row has already changes nothing
    local function afterPrefix(key)
      local before = count()
      test.key("Alt+W")
      test.key(key)
      return count() - before
    end
    search("alt+w counter.count")
    test.click(at("key:"))
    test.key(",")
    search("comma")
    test.match({ test.panel(listId).test.keys, afterPrefix(","), afterPrefix("C") }, { { "Comma" }, 1, 0 }, "the comma's key after the prefix")
    test.click(at("key:"))
    test.key(",")
    test.match({ test.panel(listId).test.keys, afterPrefix(",") }, { { "Comma" }, 1 }, "the comma's key again")
    search("comma")
    test.click(at("reset:"))
    search("removed prefix")
    test.click(at("reset:"))
    test.match({ afterPrefix(","), afterPrefix("C") }, { 0, 1 }, "the counter's own key after the prefix")

    -- the bar says what a change is for: here, this tool alone, whose keys win over those for every tool
    local function choose(across)
      local rect = test.panel(listId).test.rects["scope"]
      test.click(list.x + rect.x + rect.width * across, list.y + rect.y + rect.height / 2)
    end
    local EVERY_TOOL, THIS_TOOL = 0.25, 0.75
    local function layers()
      local all = test.panel(counter).test.layers
      return { all["Ctrl+J"], all["Ctrl+L"] }
    end
    choose(THIS_TOOL)
    search("ctrl+j")
    test.click(at("key:"))
    test.key("Ctrl+L")
    test.match({ press("Ctrl+L"), press("Ctrl+J"), layers() }, { 1, 0, { "tool", "tool" } }, "the new key, for this tool")

    -- a change for every tool is for this one too, so its own bindings go: the key moves back to J, for every tool
    choose(EVERY_TOOL)
    search("ctrl+l")
    test.click(at("key:"))
    test.key("Ctrl+J")
    test.match({ press("Ctrl+J"), press("Ctrl+L"), layers() }, { 1, 0, { "user" } }, "the key for every tool")

    -- for this tool alone, a key for every tool has no Reset, and Remove, the cross, takes it away here; Reset, whatever the bar says, takes this tool's own away
    choose(THIS_TOOL)
    search("ctrl+j")
    test.match(pcall(at, "reset:"), false, "no Reset for a key that is for every tool")
    test.click(at("remove:"))
    test.match({ press("Ctrl+J"), layers() }, { 0, { "tool" } }, "no key in this tool")
    choose(EVERY_TOOL)
    test.click(at("reset:"))
    test.match({ press("Ctrl+J"), layers() }, { 1, { "user" } }, "the key for every tool again")
    test.click(at("reset:"))
    test.match({ press("Ctrl+J"), layers() }, { 1, { "preset" } }, "the preset's key again")

    -- Remove takes the preset's key away with false in the user's settings
    search("ctrl+j")
    test.click(at("remove:"))
    test.match(press("Ctrl+J"), 0, "Remove takes the key away")

    -- a function and a key add a binding: the dropdown opens the core's menu, whose search finds what is typed in every folder, and
    -- Return chooses
    test.click(list.x + 200, list.y + 84)
    test.text("count")
    test.key("Return")
    test.click(list.x + list.width - 96, list.y + 84)
    test.key("Ctrl+K")
    test.match(press("Ctrl+K"), 1, "the added key counts")

    -- the functions are in the menu's submenus by their names' dots: counter, the first folder, opens with Right, and Return chooses
    -- count, the first in it
    test.click(list.x + 200, list.y + 84)
    test.match(test.menu()[1], { label = "counter", chosen = true }, "the first folder")
    test.key("Right")
    test.match(test.menu()[1], { label = "count", chosen = true }, "inside counter")
    test.key("Return")
    test.click(list.x + list.width - 96, list.y + 84)
    test.key("Ctrl+M")
    test.match(press("Ctrl+M"), 1, "the key added from the folder counts")

    -- while the core waits for the key after the prefix, the key list shows the keys after it in a popup, which closes when the key comes;
    -- the counter's own key after the prefix counts
    local before = count()
    test.key("Escape")
    test.key("Alt+W")
    test.match(pcall(test.popup, 1), true, "the keys after the prefix show")
    -- the list sits at the bottom right of the window, which the close button and the lowest panel end near
    local list, bar, bottom = test.popup(1), test.titleBar(), 0
    for _, panel in ipairs(test.panels()) do
      local rect = test.rect(panel.id)
      bottom = math.max(bottom, rect.y + rect.height)
    end
    local right = bar[#bar].rect.x + bar[#bar].rect.width
    test.match({ math.abs(list.x + list.width - right) < 40, math.abs(list.y + list.height - bottom) < 40 }, { true, true }, "the list at the bottom right")
    test.key("C")
    test.match({ pcall(test.popup, 1), count() - before }, { false, 1 }, "the list closes, and the counter's key after the prefix counts")

    -- a key without a function after the prefix does nothing: the list gives way to a notice, "Alt+W, J: no function has that key", in the theme's
    -- error colour, smaller than the list, which closes by itself a moment later
    before = count()
    test.key("Alt+W")
    local keys = test.popup(1)
    test.key("J")
    local notice = test.popup(1)
    test.match({ notice.height < keys.height, notice.width < keys.width, count() - before }, { true, true, 0 }, "a notice in place of the list")
    local error, shown = test.setting("ecs.colorError"), false
    for x = notice.x, notice.x + notice.width - 1 do
      shown = shown or test.pixel(x, notice.y + notice.height / 2) == error
    end
    test.match(shown, true, "the notice in the error colour")
    test.wait(2)
    test.match(pcall(test.popup, 1), false, "the notice closes")

    -- the preset's menu Counter holds the counter's entry, labelled with its function's description, with its keys after the prefix
    local menu
    for _, part in ipairs(test.titleBar()) do
      menu = part.kind == "menu" and part.label == "Counter" and part.rect or menu
    end
    test.click(menu.x + menu.width / 2, menu.y + menu.height / 2)
    test.match(test.menu(), { { label = "Count one more", keys = "Alt+W, C", chosen = true } }, "the menu Counter")
    before = count()
    test.choose("Count one more")
    test.match(count() - before, 1, "the counter's entry counts")

    -- the core prefix comes before an open menu, closing it and running the key after the prefix
    test.click(menu.x + menu.width / 2, menu.y + menu.height / 2)
    test.match(test.menu() ~= nil, true, "the menu Counter opened")
    before = count()
    test.key("Alt+W")
    test.match({ test.menu(), (pcall(test.popup, 1)) }, { nil, true }, "Alt+W closes the open menu and shows prefix keys")
    -- the core gives every key after the prefix, and why for what cannot be done now: workspace 1 is shown, and ecs.reloadPlugins is off
    test.match(test.panel(counter).test.whyNot, {
      ["ecs.workspace.switch1"] = "Already on that workspace.",
      ["ecs.layout.moveToWorkspace1"] = "The panel is already on that workspace.",
      ["ecs.panel.reloadPlugin"] = "Plugins reload only while the setting ecs.reloadPlugins is on.",
      ["ecs.workspace.switch2"] = "",
      ["ecs.workspace.switch10"] = "",
      ["ecs.layout.moveToWorkspace10"] = "",
      ["ecs.layout.close"] = "",
      ["counter.count"] = "",
    }, "the keys after the prefix, and why some cannot run now")
    test.key("C")
    test.match(count() - before, 1, "C after prefix counts")

    -- a key whose function cannot run now runs nothing and says why, as a key without a function does, until the next prefix
    test.key("Alt+W")
    test.key("Ctrl+R")
    test.match(test.panel(counter).test.ended, { key = "Ctrl+R", why = "Plugins reload only while the setting ecs.reloadPlugins is on." }, "a reload that is off")
    test.match((pcall(test.popup, 1)), true, "a notice says why")
    test.key("Alt+W")
    test.key("J")
    test.match(test.panel(counter).test.ended, { key = "J", why = "No function has that key." }, "a key without a function")

    -- in a locked group, Close and the moves are dimmed in the list, and X says why and closes nothing
    test.key("Alt+W")
    test.key("L")
    test.key("Alt+W")
    test.match(test.panel(counter).test.whyNot, {
      ["ecs.layout.close"] = "The group is locked.", ["ecs.layout.moveLeft"] = "The group is locked.", ["ecs.layout.lock"] = "", ["ecs.layout.focusLeft"] = "",
    }, "the keys in a locked group")
    local panels = #test.panels()
    test.key("X")
    test.match(test.panel(counter).test.ended, { key = "X", why = "The group is locked." }, "X in a locked group")
    test.match(#test.panels(), panels, "the panels in a locked group stay")
    test.key("Alt+W")
    test.key("L")

    -- Ctrl+F, which the counter and ui both bind for the whole tool, runs neither; the key list shows both, and
    -- Use this one binds the key to the row's function in the user's settings
    test.match(press("Ctrl+F"), 0, "a key that two plugins bind runs neither")
    search("ctrl+f")
    test.click(at("use::Ctrl+F:counter.count"))
    test.match(press("Ctrl+F"), 1, "the key that the user chose counts")

    -- without the key after the prefix, the texts show the user's first key for the whole tool, which wins over the preset's Ctrl+;
    search("after the prefix counter.count")
    test.click(at("remove:prefix:C"))
    test.match({ hinted(), tooltip() }, { "Ctrl+K", { text = "Count one more", keys = "Ctrl+K" } }, "another key in the texts")
    search("false after the prefix")
    test.click(at("reset:prefix:C"))
    test.match({ hinted(), tooltip() }, { "Alt+W, C", { keys = "Alt+W, C" } }, "the plugin's key again")

    -- a workspace's number after the prefix goes to that workspace and makes it when there is none: an empty one goes when another is shown,
    -- and one with a panel moved to it stays
    local function numbers()
      local session, found = test.session(), {}
      for _, workspace in ipairs(session.workspaces) do
        found[#found + 1] = workspace.number
      end
      return { found, session.workspaces[session.currentWorkspace].number }
    end
    test.key("Alt+W")
    test.key("5")
    test.match(numbers(), { { 1, 5 }, 5 }, "Alt+W, then 5 makes workspace 5 and shows it")
    test.key("Alt+W")
    test.key("1")
    test.match(numbers(), { { 1 }, 1 }, "the empty workspace 5 goes")
    test.key("Alt+W")
    test.key("Shift+5")
    test.match(numbers(), { { 1, 5 }, 1 }, "Alt+W, then Shift+5 makes workspace 5 of the focused panel, and workspace 1 stays shown")
    test.key("Alt+W")
    test.key("1")
    test.match({ numbers(), test.panel(counter).test.ended }, { { { 1, 5 }, 1 }, { key = "1", why = "Already on that workspace." } },
      "the shown workspace's own key says that it is shown")
  end,
}
