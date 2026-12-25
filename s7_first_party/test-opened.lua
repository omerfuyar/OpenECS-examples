-- the launcher lists the tools whose presets are in other folders once they were opened (OpenECS DESIGN 13.7): here, two examples and one whose
-- file is gone, which is left out. A row's menu takes one out of the list again

return {
  presets = "user/presets",
  opened = { ["../c1_hello/preset.lua"] = 1766650000, ["../c2_native/preset.lua"] = 1766640000, ["gone/preset.lua"] = 1766660000, squares = 1766630000 },
  run = function(test)
    local function state()
      return test.panel(1).test
    end

    local function titles(entries)
      local found = {}

      for i, entry in ipairs(entries) do
        found[i] = entry.title
      end

      return found
    end

    -- the tools that a name finds are first, those that were opened before the others; then those of other folders, the last one first, and the
    -- way to another tool
    test.match(titles(state().entries), { "Squares", "Drawing" }, "the tools")
    test.match(titles(state().before), { "Hello", "Hello in C", "Open a preset…" }, "the tools opened before")
    test.match(state().entries[1].detail:match("^used %d+%-%d+%-%d+ %d+:%d+$") ~= nil, true, "Squares, whose name finds it, says when")
    test.match(state().entries[2].detail, "drawing", "a tool that was not opened says its preset's name")
    test.match(state().before[1].detail:match("^used %d+%-%d+%-%d+ %d+:%d+, .*/(examples/c1_hello/)$"), "examples/c1_hello/", "Hello says when it was used and where it is")

    -- a search finds the tool by its folder too, and Return opens it by its path, which a test does not
    test.key("Ctrl+F")
    test.text("c1_hello")
    test.match({ #state().entries, titles(state().before) }, { 0, { "Hello" } }, "the search finds it by its folder")
    test.key("Return")
    test.match(state().failure:match("^The preset '.*examples/c1_hello/preset%.lua' is not opened %(.+%)%.$") ~= nil, true, "Return opens it by its path")
    test.key("Ctrl+F")
    test.key("Escape")

    -- Up and Down go from the tools on to those opened before
    local function chosen()
      return test.session().workspaces[1].windows[1].panels[1].state.selected.name
    end

    test.key("Up")
    test.match(chosen(), "drawing", "Up, from the first one opened before")
    test.key("Down")
    test.match(chosen():match(".*/examples/(.*)$"), "c1_hello/preset.lua", "Down, back to it")

    -- the row's menu takes it out, and a tool that a name finds has none
    local function menuOfFirst(list)
      local panel, rect = test.rect(1), state().rects[list]
      test.click(panel.x + rect.x + 40, panel.y + rect.y + 12, 3)
      return test.menu()
    end

    test.match(menuOfFirst("tools") == nil, true, "no menu on a tool that a name finds")
    test.match(menuOfFirst("opened")[1].label, "Remove from the list", "the menu of one opened before")
    test.choose("Remove from the list")
    test.match({ titles(state().before), state().failure == nil }, { { "Hello in C", "Open a preset…" }, true }, "Hello is taken out")
  end,
}
