-- workspaces keep their numbers, which may have gaps: switching to a number that no workspace has makes an empty one, which goes once another is
-- shown; a panel moved to such a number makes a workspace of it; a workspace left without panels goes once it is not shown, and the others keep
-- their numbers

-- the workspaces' numbers, in order, and the shown one's
local function numbers(test)
  local found = {}

  for _, workspace in ipairs(test.session().workspaces) do
    found[#found + 1] = workspace.number
  end

  local session = test.session()
  return { found, session.workspaces[session.currentWorkspace].number }
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(numbers(test), { { 1, 2, 3 }, 1 }, "the preset's three workspaces")

    -- workspace 7 does not exist: switching to it makes it, empty, and switching away removes it again
    test.call("ecs.workspace.switch7")
    test.match(numbers(test), { { 1, 2, 3, 7 }, 7 }, "an empty workspace 7")
    test.call("ecs.workspace.switch2")
    test.match(numbers(test), { { 1, 2, 3 }, 2 }, "the empty workspace 7 went")

    -- the Lua canvas and clock move to workspace 5, which the first move makes, named after the canvas; workspace 2 is left without panels while
    -- it is shown, and goes once workspace 5 is shown, so 1, 3 and 5 stay, with gaps at 2 and 4
    local ids = {}
    for _, panel in ipairs(test.panels()) do
      if panel.workspace == 2 then
        ids[#ids + 1] = panel.id
      end
    end
    for _, id in ipairs(ids) do
      test.click(test.rect(id).x + 40, test.rect(id).y + 40)
      test.call("ecs.layout.moveToWorkspace5")
    end
    test.match(numbers(test), { { 1, 2, 3, 5 }, 2 }, "workspace 5 made by a move, 2 still shown")
    test.call("ecs.workspace.switch5")
    test.match(numbers(test), { { 1, 3, 5 }, 5 }, "the emptied workspace 2 went, and the others kept their numbers")

    -- each sketch's nextWorkspace goes to the next of the numbers that ecs.workspace.list gives, over the gaps, and from the last to the first
    test.call("sketch_c.nextWorkspace")
    test.match(numbers(test), { { 1, 3, 5 }, 1 }, "the C sketch goes from the last workspace to the first")
    test.call("sketch_lua.nextWorkspace")
    test.match(numbers(test), { { 1, 3, 5 }, 3 }, "the Lua sketch goes over the gap at 2")
    test.call("sketch_c.nextWorkspace")
    test.match(numbers(test), { { 1, 3, 5 }, 5 }, "the C sketch goes over the gap at 4")

    -- a new workspace takes the lowest free number
    test.call("ecs.layout.moveToNewWorkspace")
    test.match(numbers(test), { { 1, 2, 3, 5 }, 5 }, "a new workspace at the gap, 2")
    test.call("ecs.workspace.switch2")
    test.match(numbers(test), { { 1, 2, 3, 5 }, 2 }, "workspace 5 keeps the clock, so it stays")
  end,
}
