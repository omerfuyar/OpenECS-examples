-- the controls in Lua, on workspace 1: each control changes the panel's state, as the checks that the C plugin passes too say

local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    -- the setting ui.gpu, on by default, puts ui's panels on the GPU; test_pixels.lua runs the same checks on pixels
    test.match(test.panel(1).test.surface, "gpu", "the panel draws on the GPU")
    checks(test, 1, "Controls")

    -- a tooltip stays while the pointer rests on its element, however long, so a long text can be read; once here, as the C plugin's
    -- tooltips are ui's too
    local button, corner = test.panel(1).test.rects.button, test.rect(1)
    test.move(corner.x + button.x + button.width / 2, corner.y + button.y + button.height / 2)
    test.wait(6)
    test.match(test.tooltip() ~= nil, true, "the tooltip stays while the pointer rests")
    test.move(corner.x + 5, corner.y + 5)
    test.match(test.tooltip(), nil, "the tooltip goes when the pointer leaves")

    -- an icon that ui does not know is a misuse, in an icon element and in a span, and so are a dropdown's choice that is not a text, and lines
    -- in a field that holds one: the call fails with what the check says
    local function problem(...)
      local called, said = pcall(test.call, ...)
      return not called and tostring(said) or "no misuse"
    end

    test.match({
      problem("ui.icon", "spin"):find("'spin' is not an icon: axes, button.dot, button.ring,", 1, true) ~= nil,
      problem("ui.text", { { icon = "spin" } }):find("'spin' is not an icon", 1, true) ~= nil,
      problem("ui.dropdown", 1, { { { icon = "move" } } }):find("A dropdown's choices are texts.", 1, true) ~= nil,
      problem("ui.registerIcon", "test.bad", "####\n#x.#\n#..#\n####"):find("The icon 'test.bad' cannot be read: row 2 has a character other", 1, true) ~= nil
        and problem("ui.registerIcon", "test.bad", "###\n#.#\n###"):find("not a square of 4 to 64", 1, true) ~= nil
        and problem("ui.registerIcon", "test.bad", "<svg><circle r='2'/></svg>"):find("an SVG icon needs a viewBox", 1, true) ~= nil,
    }, { true, true, true, true }, "the misuses of icons, of their registration and of a dropdown's choices")
    test.match({
      problem("ui.field", "", { id = "lines", wrap = true, secret = true }):find("A secret holds one line", 1, true) ~= nil,
      problem("ui.number", 1, { id = "lines", maxLines = 2 }):find("A number holds one line", 1, true) ~= nil,
      problem("ui.search", "", { wrap = true }):find("A search holds one line", 1, true) ~= nil,
      problem("ui.field", "", { id = "lines", maxLines = 0 }):find("maxLines is a number of lines, 1 or more", 1, true) ~= nil,
      problem("ui.list", { id = "aside", horizontal = true }, {}):find("A list does not scroll sideways", 1, true) ~= nil,
    }, { true, true, true, true, true }, "the misuses of a field's lines, and of a list that would scroll sideways")
    test.match(#test.misuses(), 11, "the misuses, each once")

    -- a number field shows the number that it is given, also one that its limits or its step leave out, as a file may hold one
    local function shown(value)
      return test.call("ui.number", value, { id = "limited", min = 0.5, max = 4, step = 0.05 }).text
    end

    test.match({ shown(9), shown(0.72), shown(0.85) }, { "9", "0.72", "0.85" }, "numbers above a field's most, between its steps and on one")

    -- the note beside a label breaks at nearly the column's width, so it takes about as many lines as the note alone, not twice as many
    local rects = test.panel(1).test.rects
    test.match(rects.beside.height < rects.note.height * 1.5, true, "wrapped text in a growing column of a row")

    -- in Lua, the tree chooses many nodes: Ctrl adds a node to the chosen ones or takes it out, and Shift chooses the shown nodes from the first
    -- chosen one to the pressed one
    local function state()
      return test.panel(1).test
    end

    local box = test.rect(1)
    local tabs = state().rects.tab
    test.click(box.x + tabs.x + tabs.width * 0.02, box.y + tabs.y + tabs.height / 2)
    test.key("Right")
    test.match(state().tab, "About", "the tab of the tree")

    -- the rows: src, its children main and lib, then readme, with src open and lib closed
    local src, lib = state().rects["tree:src"], state().rects["tree:lib"]
    local height = (lib.y - src.y) / 2
    local function row(i)
      return box.x + src.x + src.width * 0.6, box.y + src.y + src.height / 2 + height * (i - 1)
    end

    test.match(state().open, { src = true }, "src is open")
    -- a click with a modifier takes the place as two numbers, as row's two results are cut to one before another argument
    local x, y
    test.click(row(1))
    test.match(state().nodes, { "src" }, "a press chooses one node")
    x, y = row(3)
    test.click(x, y, nil, "Ctrl")
    test.match(state().nodes, { "src", "lib" }, "Ctrl adds a node")
    x, y = row(1)
    test.click(x, y, nil, "Ctrl")
    test.match(state().nodes, { "lib" }, "Ctrl takes a chosen node out")
    x, y = row(4)
    test.click(x, y, nil, "Shift")
    test.match(state().nodes, { "lib", "readme" }, "Shift chooses the nodes from the first chosen one")
    -- a press on one of the chosen nodes keeps them chosen, so a drag carries them all; a click on one of them, without a drag, chooses it
    -- alone (OpenECS-std DESIGN 5)
    x, y = row(4)
    test.press(x, y)
    test.match(state().nodes, { "lib", "readme" }, "a press on a chosen node keeps the chosen ones")
    test.move(x, y - height / 2)
    x, y = row(1)
    test.move(x, y)
    test.release(x, y)
    test.match(state().nodes, { "lib", "readme" }, "a drag of one of them keeps them chosen")
    test.click(row(3))
    test.match(state().nodes, { "lib" }, "a click on one of them chooses it alone")
    test.click(row(2))
    test.match(state().nodes, { "main" }, "a press alone chooses one again")

    -- a right click beside the elements reaches the root's onMenu, which opens the core's menu at the pointer (OpenECS DESIGN 4.7): a heading
    -- names the clicks' entries, a line sets More apart, and Reset is dimmed when there are no clicks, with why in its tooltip
    local clicks = state().clicks
    local corner = test.rect(1)
    local function open()
      test.click(corner.x + corner.width - 20, corner.y + corner.height - 20, 3)
    end
    open()
    test.choose("Add a click")
    test.match(state().clicks, clicks + 1, "the menu's entry")
    -- test.menu reads the menu's entries: the heading cannot be chosen, the first entry that can is chosen, and a line is not an entry
    open()
    test.match(test.menu(), {
      { label = "Clicks", enabled = false, chosen = false },
      { label = "Add a click", enabled = true, chosen = true },
      { label = "Reset the clicks", enabled = true, chosen = false },
      { label = "More", enabled = true, chosen = false },
    }, "the menu's entries")
    test.key("Down")
    test.match(test.menu()[3].chosen, true, "Down goes to Reset")
    test.key("Return")
    test.match(state().clicks, 0, "Return runs Reset")
    -- test.choose fails on an entry that is not enabled, as Reset is with no clicks, and on a label that no entry has
    open()
    local chose, problem = pcall(test.choose, "Reset the clicks")
    test.match({ chose, problem:find('the entry "Reset the clicks" is not enabled', 1, true) ~= nil }, { false, true }, problem)
    chose, problem = pcall(test.choose, "Nothing")
    test.match({ chose, problem:find('the menu has no entry "Nothing"', 1, true) ~= nil }, { false, true }, problem)
    -- the entries are the heading, Add, Reset and More, with the line before More, inside the menu's padding; a line is less high than an entry
    local whole, pad = test.menu().rect, 6 * test.setting("ecs.scale")
    local rowHeight = (whole.height - 2 * pad - (2 * pad + 1)) / 4
    local function rowAt(index)
      return whole.x + 10, whole.y + pad + rowHeight * (index - 0.5) + (index > 3 and 2 * pad + 1 or 0)
    end
    -- resting the pointer on the dimmed Reset shows why it is dimmed, and does not choose it
    test.move(rowAt(3))
    test.wait(0.8)
    test.match({ test.tooltip(), test.menu()[3].chosen }, { { text = "There are no clicks to reset" }, false }, "the dimmed entry's tooltip")
    -- More opens its entries beside the menu, which stays open: Up goes past the dimmed Reset to it, Right opens it, Left closes it, Return
    -- opens it again, and Return runs its first entry
    test.move(rowAt(2))
    test.match(test.tooltip(), nil, "the tooltip goes with the pointer")
    test.key("Up")
    test.match(test.menu()[4].chosen, true, "Up goes past the heading and the dimmed entry, round to More")
    test.key("Right")
    local more = test.menu().rect
    test.match(test.menu(), { { label = "Add ten clicks", chosen = true }, { label = "Even more", chosen = false } }, "the submenu takes the keys")
    test.match(more.x < whole.x, true, "the submenu beside the menu, on its left as the menu is at the window's right edge")
    test.key("Left")
    test.match({ #test.menu(), test.menu()[4] }, { 4, { label = "More", chosen = true } }, "Left closes the submenu alone")
    -- pointing at More opens it too, and pointing at another entry closes it
    test.move(rowAt(2))
    test.move(rowAt(4))
    test.match(test.menu()[1], { label = "Add ten clicks" }, "pointing opens the submenu")
    test.move(rowAt(2))
    test.match(#test.menu(), 4, "pointing at another entry closes it")
    test.move(rowAt(4))
    test.key("Escape")
    test.match(#test.menu(), 4, "Escape closes the submenu alone")
    test.key("Return")
    test.key("Return")
    test.match(state().clicks, 10, "the submenu's entry")
    -- submenus nest as deep as they are given: five levels below the menu
    open()
    for _, label in ipairs({ "More", "Even more", "Much more", "Most", "All", "Add a hundred clicks" }) do
      test.choose(label)
    end
    test.match(state().clicks, 110, "the entry five submenus deep")
    -- typing searches them all; Backspace takes a letter off the search, and Ctrl+Backspace a word
    open()
    test.text("hundred clx")
    test.key("Backspace")
    test.match(test.menu().search, "hundred cl", "Backspace takes a letter")
    test.key("Ctrl+Backspace")
    test.match({ test.menu().search, test.menu()[1].label }, { "hundred ", "Add a hundred clicks" }, "Ctrl+Backspace takes a word")
    test.key("Return")
    test.match(state().clicks, 210, "the search finds the deepest entry")
    -- the closest matches come first: the label that holds the search, then those that hold its words in any order; a word may be in a
    -- submenu's name, or in the tooltip; and the search's letters in their order find a label too (DESIGN 6.8)
    local function found(text)
      open()
      test.text(text)
      local labels = {}
      for i, entry in ipairs(test.menu() or {}) do
        labels[i] = entry.label
      end
      test.key("Escape")
      test.key("Escape")
      return labels
    end
    test.match(found("a click"), { "Add a click", "Add ten clicks", "Add a hundred clicks" }, "the label that holds the search comes first")
    test.match(found("clicks hundred"), { "Add a hundred clicks" }, "the words in any order")
    test.match(found("ten more"), { "Add ten clicks" }, "a word in a submenu's name")
    test.match(found("once"), { "Add ten clicks" }, "a word in the tooltip")
    test.match(found("rtc"), { "Reset the clicks" }, "the letters in their order")
    test.match(found("DJÀ"), { "Déjà vu" }, "the letters in their order, in any case, beyond ASCII too")

    -- a graph's bars fill its width in the given order, each as high as its share of the highest; the checks left the rows sorted by price,
    -- so the stock is 25, 40 and 12, and the line marks 20 across it
    tabs = state().rects.tab
    test.click(box.x + tabs.x + tabs.width * 0.02, box.y + tabs.y + tabs.height / 2)
    test.key("Right")
    test.key("Right")
    test.match(state().tab, "Table", "the tab of the table and the graph")
    -- a scroll element keeps room for its bar only when its children do not fit
    local scrolls = state().rects
    test.match({ scrolls.fitsColumn.width == scrolls.fits.width, scrolls.overflowsColumn.width < scrolls.overflows.width },
      { true, true }, "a scroll's bar takes its room only when its children overflow")
    -- a scroll of a fixed width, in a row, measures what it holds again beside its bar, so a text wraps at the narrower width there, in more
    -- lines than in a scroll of the same width whose content fits
    test.match(scrolls.overflowsText.height > scrolls.fitsText.height, true, "a text wraps beside a fixed-width scroll's bar")
    test.match(scrolls.fillsBar.height, scrolls.fills.height, "a growing child fills a scroll's view")
    -- a column with a height that grows takes the view of the scroll around it, and the list in it scrolls its five items there
    test.match(scrolls.inner.height, scrolls.outer.height, "a list scrolls in a column with a height, inside a scroll")
    -- the list chooses nothing, so Down scrolls it, as a scroll element
    test.click(box.x + scrolls.inner.x + 10, box.y + scrolls.inner.y + 10)
    test.key("Down")
    test.wait()
    test.match(state().rects.innerFirst.y < scrolls.innerFirst.y, true, "Down scrolls a list that chooses nothing")
    local graph = state().rects.graph
    local bar = graph.width / 3
    local function pixel(index, fromBottom)
      return test.pixel(box.x + graph.x + bar * (index - 0.5), box.y + graph.y + graph.height * (1 - fromBottom))
    end
    test.match({ pixel(1, 0.1), pixel(2, 0.1), pixel(3, 0.1) }, { "#61AFEF", "#61AFEF", "#61AFEF" }, "every bar starts at the bottom")
    test.match(pixel(2, 0.95), "#61AFEF", "the highest bar fills the graph")
    test.match(pixel(1, 0.95) ~= "#61AFEF" and pixel(3, 0.4) ~= "#61AFEF", true, "lower bars end at their share of the highest")

    -- ui's inspector outlines every element, and names the one under the pointer: the innermost element there, with its id
    local panel = test.rect(1)
    local state = test.panel(1).test
    local rect = state.rects.button
    test.call("ui.inspect")
    test.move(panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2)
    test.wait(0.2)
    state = test.panel(1).test
    test.match(state.inspected, { type = "button", id = "button" }, "the inspected element")
    test.call("ui.inspect")

    -- a list that only scrolled moves its pixels, and ui draws only what they do not show: the items that came into view, its border's
    -- top and bottom, and its scroll bar. Another tab and back draws the list whole, which shows the same pixels
    local tab = state.rects.tab
    test.click(panel.x + tab.x + tab.width * 0.02, panel.y + tab.y + tab.height / 2)
    test.key("Left")
    test.key("Left")
    local list = test.panel(1).test.rects.list
    local folder = debug.getinfo(1, "S").source:match("^@(.*[/\\])")
    local function picture(name)
      local path = folder .. name
      test.screenshot(path)
      local file = assert(io.open(path, "rb"))
      local bytes = file:read("a")
      file:close()
      os.remove(path)
      return bytes
    end

    test.wheel(panel.x + list.x + list.width / 2, panel.y + list.y + list.height / 2, -1)
    local moved = picture("scrolled.png")
    test.key("Right")
    test.key("Left")
    test.match(picture("whole.png") == moved, true, "a scrolled list's moved pixels")

    -- dragging a list's scrollbar thumb far outside the panel clamps the scroll offset, so the list never scrolls past its end and goes blank
    local function listHasPixels()
      for y = panel.y + list.y + 6, panel.y + list.y + list.height - 6, 4 do
        for x = panel.x + list.x + 8, panel.x + list.x + list.width - 20, 8 do
          if test.pixel(x, y) ~= "#303030" then
            return true
          end
        end
      end
      return false
    end

    local barX = panel.x + list.x + list.width - 4
    test.press(barX, panel.y + list.y + 8)
    test.move(barX, panel.y + list.y + list.height + 400)
    test.release(barX, panel.y + list.y + list.height + 400)
    test.match(listHasPixels(), true, "dragging the scrollbar thumb far below the panel keeps items visible")

    test.press(barX, panel.y + list.y + list.height - 8)
    test.move(barX, panel.y + list.y - 400)
    test.release(barX, panel.y + list.y - 400)
    test.match(listHasPixels(), true, "dragging the scrollbar thumb far above the panel keeps items visible")

    -- a panel whose plugin reloads shows the usual pointer, not the shape that its old code asked for
    local count = test.panel(1).test.rects.count
    test.move(panel.x + count.x + count.width / 2, panel.y + count.y + count.height / 2)
    test.match(test.panel(1).test.cursor, "resizeX", "the pointer over the number")
    test.setSetting("ecs.reloadPlugins", true)
    test.call("ecs.panel.reloadPlugin")
    test.wait()
    test.match(test.panel(1).test.cursor, "default", "the pointer after the plugin reloaded")
  end,
}
